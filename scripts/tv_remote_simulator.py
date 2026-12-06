#!/usr/bin/env python3
"""
HCT TV — Desktop Android TV Live Preview + Virtual Remote Simulator
Connects via ADB to the running Android TV emulator/device (default: auto-detect),
renders a live 960x540 Cinema Stage preview alongside a full D-pad/media Remote Simulator,
and supports both mouse clicks and desktop keyboard shortcuts.
"""

from __future__ import annotations

import os
import queue
import shutil
import subprocess
import sys
import threading
import time
import tkinter as tk
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
APK_PATH = ROOT_DIR / "android-tv" / "app" / "build" / "outputs" / "apk" / "debug" / "app-debug.apk"

BG_VOID = "#090B10"
BG_SURFACE = "#0E121B"
BG_CONTAINER = "#151B28"
BG_KEYCAP = "#1E2536"
BORDER_CARD = "#232B3E"
ACCENT = "#6C8CFF"
ACCENT_TEXT = "#090B10"
ROSE = "#E11D48"
EMERALD = "#34D399"
AMBER = "#FBBF24"
TEXT_WHITE = "#FFFFFF"
TEXT_SLATE = "#94A3B8"


def find_adb() -> str:
    env_sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
    if env_sdk:
        cand = Path(env_sdk) / "platform-tools" / ("adb.exe" if os.name == "nt" else "adb")
        if cand.exists():
            return str(cand)
    local_cand = Path.home() / "AppData" / "Local" / "Android" / "Sdk" / "platform-tools" / "adb.exe"
    if local_cand.exists():
        return str(local_cand)
    return shutil.which("adb") or "adb"


def find_emulator() -> str:
    local_cand = Path.home() / "AppData" / "Local" / "Android" / "Sdk" / "emulator" / "emulator.exe"
    if local_cand.exists():
        return str(local_cand)
    return shutil.which("emulator") or "emulator"


class AdbController:
    def __init__(self, adb_bin: str) -> None:
        self.adb = adb_bin
        self.serial: str | None = None
        self.cmd_queue: queue.Queue[tuple[str, str | None]] = queue.Queue()
        self.latest_png: bytes | None = None
        self.frame_seq = 0
        self.status_text = "Connecting ADB..."
        self.online = False
        self._stop = False
        self._capture_now = threading.Event()
        self._lock = threading.Lock()

    def start(self) -> None:
        threading.Thread(target=self._command_worker, daemon=True).start()
        threading.Thread(target=self._screen_worker, daemon=True).start()

    def stop(self) -> None:
        self._stop = True
        self._capture_now.set()

    def _run_flags(self) -> int:
        return subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0

    def detect_device(self) -> str | None:
        try:
            res = subprocess.run(
                [self.adb, "devices"],
                capture_output=True,
                text=True,
                timeout=3,
                creationflags=self._run_flags(),
            )
            lines = [ln.strip() for ln in res.stdout.splitlines()[1:] if ln.strip()]
            for ln in lines:
                parts = ln.split()
                if len(parts) >= 2 and parts[1] == "device":
                    return parts[0]
        except Exception:
            pass
        return None

    def send_key(self, keycode: str) -> None:
        self.cmd_queue.put(("key", keycode))

    def send_text(self, text: str) -> None:
        if text:
            self.cmd_queue.put(("text", text))

    def launch_app(self) -> None:
        self.cmd_queue.put(("launch", None))

    def request_snapshot(self) -> None:
        self._capture_now.set()

    def _command_worker(self) -> None:
        while not self._stop:
            try:
                kind, arg = self.cmd_queue.get(timeout=0.25)
            except queue.Empty:
                continue

            serial = self.serial or self.detect_device()
            if not serial:
                self.status_text = "No Android TV device online"
                self.online = False
                continue
            self.serial = serial

            try:
                if kind == "key" and arg:
                    subprocess.run(
                        [self.adb, "-s", serial, "shell", "input", "keyevent", arg],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        timeout=4,
                        creationflags=self._run_flags(),
                    )
                    self.status_text = f"Sent {arg} -> {serial}"
                elif kind == "text" and arg:
                    safe = arg.replace(" ", "%s")
                    subprocess.run(
                        [self.adb, "-s", serial, "shell", "input", "text", safe],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        timeout=4,
                        creationflags=self._run_flags(),
                    )
                    self.status_text = f"Typed text -> {serial}"
                elif kind == "launch":
                    subprocess.run(
                        [self.adb, "-s", serial, "shell", "am", "start", "-n", "com.izuko.tv/.MainActivity"],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        timeout=5,
                        creationflags=self._run_flags(),
                    )
                    self.status_text = f"Launched HCT TV on {serial}"
                time.sleep(0.08)
                self._capture_now.set()
            except Exception as ex:
                self.status_text = f"ADB err: {ex}"

    def _screen_worker(self) -> None:
        while not self._stop:
            serial = self.detect_device()
            if not serial:
                self.online = False
                self.serial = None
                self.status_text = "Waiting for Android TV (emulator-5554)..."
                time.sleep(1.0)
                continue

            self.serial = serial
            self.online = True
            try:
                proc = subprocess.run(
                    [self.adb, "-s", serial, "exec-out", "screencap", "-p"],
                    capture_output=True,
                    timeout=5,
                    creationflags=self._run_flags(),
                )
                if proc.returncode == 0 and proc.stdout.startswith(b"\x89PNG"):
                    with self._lock:
                        self.latest_png = proc.stdout
                        self.frame_seq += 1
                    if "Waiting" in self.status_text or "Connecting" in self.status_text:
                        self.status_text = f"Connected: {serial}"
            except Exception as ex:
                self.status_text = f"Capture error: {ex}"

            self._capture_now.wait(timeout=0.45)
            self._capture_now.clear()


class RemoteSimulatorApp:
    def __init__(self) -> None:
        self.adb = AdbController(find_adb())
        self.root = tk.Tk()
        self.root.title("HCT TV · Android TV Preview & Remote Simulator")
        self.root.configure(bg=BG_VOID)
        self.root.resizable(False, False)

        self.last_frame_seq = -1
        self.preview_photo: tk.PhotoImage | None = None
        self.topmost_var = tk.BooleanVar(value=False)
        self.show_preview_var = tk.BooleanVar(value=True)
        self.text_var = tk.StringVar()

        self._build_ui()
        self._bind_keys()
        self.adb.start()
        self.root.protocol("WM_DELETE_WINDOW", self._on_close)
        self.root.after(120, self._poll_ui)

    def _build_ui(self) -> None:
        outer = tk.Frame(self.root, bg=BG_VOID, padx=14, pady=14)
        outer.pack(fill="both", expand=True)

        # Left: Live 960x540 Android TV Screen Preview
        self.preview_frame = tk.Frame(
            outer,
            bg=BG_SURFACE,
            highlightbackground=BORDER_CARD,
            highlightthickness=2,
            padx=8,
            pady=8,
        )
        self.preview_frame.pack(side="left", fill="y", padx=(0, 14))

        hdr = tk.Frame(self.preview_frame, bg=BG_SURFACE)
        hdr.pack(fill="x", pady=(0, 8))
        tk.Label(
            hdr,
            text="HCT TV · LIVE ANDROID TV PREVIEW (960x540)",
            fg=TEXT_WHITE,
            bg=BG_SURFACE,
            font=("Segoe UI", 10, "bold"),
        ).pack(side="left")

        self.conn_lbl = tk.Label(
            hdr,
            text="● Connecting...",
            fg=AMBER,
            bg=BG_SURFACE,
            font=("Segoe UI", 9, "bold"),
        )
        self.conn_lbl.pack(side="right")

        self.screen_lbl = tk.Label(
            self.preview_frame,
            text="Waiting for Android TV frame...",
            fg=TEXT_SLATE,
            bg="#05070C",
            width=118,
            height=30,
            font=("Segoe UI", 11),
        )
        self.screen_lbl.pack()

        hint_bar = tk.Frame(self.preview_frame, bg=BG_SURFACE)
        hint_bar.pack(fill="x", pady=(8, 0))
        tk.Label(
            hint_bar,
            text="Keyboard: Arrows=D-Pad · Enter/Space=OK · Esc/Bksp=Back · H=Home · M=Menu · P=Play/Pause · [ / ]=Seek",
            fg=TEXT_SLATE,
            bg=BG_SURFACE,
            font=("Segoe UI", 9),
        ).pack(side="left")

        # Right: Virtual Remote Simulator Panel
        remote = tk.Frame(
            outer,
            bg=BG_SURFACE,
            highlightbackground=BORDER_CARD,
            highlightthickness=2,
            padx=16,
            pady=14,
            width=310,
        )
        remote.pack(side="right", fill="y")

        brand = tk.Frame(remote, bg=BG_SURFACE)
        brand.pack(fill="x", pady=(0, 10))
        tk.Label(brand, text="ANDROID TV", fg=ROSE, bg=BG_SURFACE, font=("Segoe UI", 9, "bold")).pack(side="left")
        tk.Label(brand, text=" · REMOTE SIMULATOR", fg=TEXT_WHITE, bg=BG_SURFACE, font=("Segoe UI", 10, "bold")).pack(side="left")

        # Power / Launch / Capture Bar
        top_btns = tk.Frame(remote, bg=BG_SURFACE)
        top_btns.pack(fill="x", pady=(0, 12))
        self._btn(top_btns, "▶ Launch App", self.adb.launch_app, bg=EMERALD, fg=BG_VOID, bold=True).pack(side="left", fill="x", expand=True, padx=(0, 4))
        self._btn(top_btns, "↻ Refresh", self.adb.request_snapshot, bg=BG_KEYCAP, fg=TEXT_WHITE).pack(side="left", fill="x", expand=True, padx=(4, 0))

        # 5-Key D-Pad Cluster
        dpad_box = tk.Frame(remote, bg=BG_CONTAINER, highlightbackground=BORDER_CARD, highlightthickness=1, padx=14, pady=14)
        dpad_box.pack(fill="x", pady=(0, 12))
        for r in range(3):
            dpad_box.grid_rowconfigure(r, weight=1)
            dpad_box.grid_columnconfigure(r, weight=1)

        self._btn(dpad_box, "▲", lambda: self.adb.send_key("KEYCODE_DPAD_UP"), bg=BG_KEYCAP, fg=TEXT_WHITE, w=6, h=2, bold=True).grid(row=0, column=1, padx=4, pady=4)
        self._btn(dpad_box, "◀", lambda: self.adb.send_key("KEYCODE_DPAD_LEFT"), bg=BG_KEYCAP, fg=TEXT_WHITE, w=6, h=2, bold=True).grid(row=1, column=0, padx=4, pady=4)
        self._btn(dpad_box, "OK", lambda: self.adb.send_key("KEYCODE_DPAD_CENTER"), bg=ACCENT, fg=ACCENT_TEXT, w=6, h=2, bold=True).grid(row=1, column=1, padx=4, pady=4)
        self._btn(dpad_box, "▶", lambda: self.adb.send_key("KEYCODE_DPAD_RIGHT"), bg=BG_KEYCAP, fg=TEXT_WHITE, w=6, h=2, bold=True).grid(row=1, column=2, padx=4, pady=4)
        self._btn(dpad_box, "▼", lambda: self.adb.send_key("KEYCODE_DPAD_DOWN"), bg=BG_KEYCAP, fg=TEXT_WHITE, w=6, h=2, bold=True).grid(row=2, column=1, padx=4, pady=4)

        # Navigation Row: Back / Home / Menu
        nav_row = tk.Frame(remote, bg=BG_SURFACE)
        nav_row.pack(fill="x", pady=(0, 10))
        self._btn(nav_row, "← Back", lambda: self.adb.send_key("KEYCODE_BACK"), bg=BG_KEYCAP, fg=TEXT_WHITE, bold=True).pack(side="left", fill="x", expand=True, padx=(0, 4))
        self._btn(nav_row, "⌂ Home", lambda: self.adb.send_key("KEYCODE_HOME"), bg=BG_KEYCAP, fg=TEXT_WHITE).pack(side="left", fill="x", expand=True, padx=4)
        self._btn(nav_row, "☰ Menu", lambda: self.adb.send_key("KEYCODE_MENU"), bg=BG_KEYCAP, fg=TEXT_WHITE).pack(side="left", fill="x", expand=True, padx=(4, 0))

        # Media Transport Row
        media_row = tk.Frame(remote, bg=BG_SURFACE)
        media_row.pack(fill="x", pady=(0, 10))
        self._btn(media_row, "⏪ -10s", lambda: self.adb.send_key("KEYCODE_MEDIA_REWIND"), bg=BG_CONTAINER, fg=TEXT_WHITE).pack(side="left", fill="x", expand=True, padx=(0, 4))
        self._btn(media_row, "⏯ Play/Pause", lambda: self.adb.send_key("KEYCODE_MEDIA_PLAY_PAUSE"), bg=BG_CONTAINER, fg=ACCENT, bold=True).pack(side="left", fill="x", expand=True, padx=4)
        self._btn(media_row, "⏩ +10s", lambda: self.adb.send_key("KEYCODE_MEDIA_FAST_FORWARD"), bg=BG_CONTAINER, fg=TEXT_WHITE).pack(side="left", fill="x", expand=True, padx=(4, 0))

        # Volume Row
        vol_row = tk.Frame(remote, bg=BG_SURFACE)
        vol_row.pack(fill="x", pady=(0, 12))
        self._btn(vol_row, "Vol -", lambda: self.adb.send_key("KEYCODE_VOLUME_DOWN"), bg=BG_CONTAINER, fg=TEXT_SLATE).pack(side="left", fill="x", expand=True, padx=(0, 4))
        self._btn(vol_row, "Mute", lambda: self.adb.send_key("KEYCODE_VOLUME_MUTE"), bg=BG_CONTAINER, fg=TEXT_SLATE).pack(side="left", fill="x", expand=True, padx=4)
        self._btn(vol_row, "Vol +", lambda: self.adb.send_key("KEYCODE_VOLUME_UP"), bg=BG_CONTAINER, fg=TEXT_SLATE).pack(side="left", fill="x", expand=True, padx=(4, 0))

        # Direct Text Entry Helper
        txt_box = tk.Frame(remote, bg=BG_CONTAINER, highlightbackground=BORDER_CARD, highlightthickness=1, padx=8, pady=8)
        txt_box.pack(fill="x", pady=(0, 10))
        tk.Label(txt_box, text="Quick Input (URL / Search / Token)", fg=TEXT_SLATE, bg=BG_CONTAINER, font=("Segoe UI", 8)).pack(anchor="w")
        txt_row = tk.Frame(txt_box, bg=BG_CONTAINER)
        txt_row.pack(fill="x", pady=(4, 0))
        self.text_entry = tk.Entry(txt_row, textvariable=self.text_var, bg=BG_KEYCAP, fg=TEXT_WHITE, insertbackground=TEXT_WHITE, relief="flat", font=("Segoe UI", 10))
        self.text_entry.pack(side="left", fill="x", expand=True, ipady=4, padx=(0, 6))
        self._btn(txt_row, "Send", self._send_entry_text, bg=ACCENT, fg=ACCENT_TEXT, bold=True).pack(side="right")

        # Toggles + Window Emulator button
        opts = tk.Frame(remote, bg=BG_SURFACE)
        opts.pack(fill="x", pady=(0, 8))
        tk.Checkbutton(
            opts,
            text="Always on Top",
            variable=self.topmost_var,
            command=lambda: self.root.attributes("-topmost", self.topmost_var.get()),
            bg=BG_SURFACE,
            fg=TEXT_SLATE,
            selectcolor=BG_KEYCAP,
            activebackground=BG_SURFACE,
            activeforeground=TEXT_WHITE,
            font=("Segoe UI", 9),
        ).pack(side="left")

        tk.Checkbutton(
            opts,
            text="Live Preview",
            variable=self.show_preview_var,
            command=self._toggle_preview,
            bg=BG_SURFACE,
            fg=TEXT_SLATE,
            selectcolor=BG_KEYCAP,
            activebackground=BG_SURFACE,
            activeforeground=TEXT_WHITE,
            font=("Segoe UI", 9),
        ).pack(side="right")

        self.status_lbl = tk.Label(
            remote,
            text="Ready",
            fg=EMERALD,
            bg=BG_CONTAINER,
            anchor="w",
            padx=8,
            pady=6,
            font=("Segoe UI", 9),
        )
        self.status_lbl.pack(fill="x", side="bottom")

    def _btn(
        self,
        parent: tk.Widget,
        text: str,
        cmd,
        bg: str = BG_KEYCAP,
        fg: str = TEXT_WHITE,
        w: int | None = None,
        h: int | None = None,
        bold: bool = False,
    ) -> tk.Button:
        kw = dict(
            text=text,
            command=cmd,
            bg=bg,
            fg=fg,
            activebackground=ACCENT,
            activeforeground=ACCENT_TEXT,
            relief="flat",
            bd=0,
            cursor="hand2",
            font=("Segoe UI", 10, "bold" if bold else "normal"),
            padx=8,
            pady=6,
        )
        if w is not None:
            kw["width"] = w
        if h is not None:
            kw["height"] = h
        return tk.Button(parent, **kw)

    def _bind_keys(self) -> None:
        key_map = {
            "<Up>": "KEYCODE_DPAD_UP",
            "<Down>": "KEYCODE_DPAD_DOWN",
            "<Left>": "KEYCODE_DPAD_LEFT",
            "<Right>": "KEYCODE_DPAD_RIGHT",
            "<Return>": "KEYCODE_DPAD_CENTER",
            "<space>": "KEYCODE_DPAD_CENTER",
            "<Escape>": "KEYCODE_BACK",
            "<BackSpace>": "KEYCODE_BACK",
            "<Key-h>": "KEYCODE_HOME",
            "<Key-H>": "KEYCODE_HOME",
            "<Key-m>": "KEYCODE_MENU",
            "<Key-M>": "KEYCODE_MENU",
            "<Key-p>": "KEYCODE_MEDIA_PLAY_PAUSE",
            "<Key-P>": "KEYCODE_MEDIA_PLAY_PAUSE",
            "<bracketleft>": "KEYCODE_MEDIA_REWIND",
            "<bracketright>": "KEYCODE_MEDIA_FAST_FORWARD",
        }
        for sym, kc in key_map.items():
            self.root.bind(sym, lambda ev, code=kc: self._on_hotkey(ev, code))

    def _on_hotkey(self, event: tk.Event, code: str) -> str | None:
        if event.widget == self.text_entry:
            return None
        self.adb.send_key(code)
        return "break"

    def _send_entry_text(self) -> None:
        val = self.text_var.get()
        if val:
            self.adb.send_text(val)
            self.text_var.set("")
        self.root.focus_set()

    def _toggle_preview(self) -> None:
        if self.show_preview_var.get():
            self.preview_frame.pack(side="left", fill="y", padx=(0, 14))
        else:
            self.preview_frame.pack_forget()

    def _poll_ui(self) -> None:
        self.status_lbl.config(text=self.adb.status_text, fg=EMERALD if self.adb.online else AMBER)
        self.conn_lbl.config(
            text=f"● {self.adb.serial}" if self.adb.online else "● Offline",
            fg=EMERALD if self.adb.online else AMBER,
        )

        if self.show_preview_var.get():
            png: bytes | None = None
            seq = self.adb.frame_seq
            if seq != self.last_frame_seq:
                with self.adb._lock:
                    png = self.adb.latest_png
                    self.last_frame_seq = seq
            if png:
                try:
                    raw_img = tk.PhotoImage(data=png)
                    if raw_img.width() >= 1800:
                        scaled = raw_img.subsample(2, 2)
                    else:
                        scaled = raw_img
                    self.preview_photo = scaled
                    self.screen_lbl.config(image=self.preview_photo, text="", width=960, height=540)
                except Exception:
                    pass

        self.root.after(120, self._poll_ui)

    def _on_close(self) -> None:
        self.adb.stop()
        self.root.destroy()

    def run(self) -> None:
        self.root.mainloop()


if __name__ == "__main__":
    RemoteSimulatorApp().run()
