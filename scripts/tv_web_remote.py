#!/usr/bin/env python3
"""
HCT TV — Browser-Accessible Android TV Live Preview + Virtual Remote Simulator
Serves a cinema-styled UI at http://127.0.0.1:19850 backed by ADB against emulator-5554.
Supports D-Pad remote buttons, keyboard shortcuts, and direct mouse click-to-tap on screen.
"""

from __future__ import annotations

import json
import os
import queue
import shutil
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

PORT = 19850

HTML_PAGE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width,initial-scale=1" />
<title>HCT TV · Android TV Preview &amp; Remote Simulator</title>
<style>
  :root {
    --bg: #090B10; --surface: #0E121B; --card: #151B28; --key: #1E2536;
    --border: #232B3E; --accent: #6C8CFF; --rose: #E11D48; --green: #34D399;
    --text: #FFFFFF; --muted: #94A3B8;
  }
  * { box-sizing: border-box; font-family: "Segoe UI", system-ui, sans-serif; user-select: none; }
  body {
    margin: 0; background: var(--bg); color: var(--text);
    display: flex; justify-content: center; align-items: center; min-height: 100vh; padding: 18px;
  }
  .shell {
    display: grid; grid-template-columns: minmax(640px, 1020px) 340px; gap: 18px;
    max-width: 1400px; width: 100%; align-items: stretch;
  }
  .panel {
    background: var(--surface); border: 1.5px solid var(--border); border-radius: 18px; padding: 14px;
    display: flex; flex-direction: column; gap: 10px;
  }
  .hdr { display: flex; justify-content: space-between; align-items: center; font-size: 13px; font-weight: 700; }
  .pill {
    padding: 4px 10px; border-radius: 999px; background: var(--card); border: 1px solid var(--border);
    font-size: 12px; color: var(--green); font-weight: 600;
  }
  .screen-wrap {
    position: relative; background: #05070C; border: 1px solid var(--border); border-radius: 12px;
    overflow: hidden; aspect-ratio: 16 / 9; display: flex; align-items: center; justify-content: center;
    cursor: pointer;
  }
  .screen-wrap img { width: 100%; height: 100%; object-fit: contain; display: block; pointer-events: none; }
  .hint { font-size: 12px; color: var(--muted); }
  .dpad {
    background: var(--card); border: 1px solid var(--border); border-radius: 16px; padding: 16px;
    display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px;
  }
  button {
    background: var(--key); color: var(--text); border: 1px solid var(--border); border-radius: 10px;
    padding: 12px 8px; font-size: 14px; font-weight: 600; cursor: pointer; transition: transform .08s, background .12s;
  }
  button:hover { border-color: var(--accent); background: #263048; }
  button:active { transform: scale(0.95); }
  .ok { background: var(--accent); color: #090B10; border-color: #93C5FD; font-weight: 800; font-size: 16px; }
  .ok:hover { background: #85A1FF; }
  .launch { background: var(--green); color: #090B10; border-color: var(--green); font-weight: 700; }
  .row3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
  .row2 { display: grid; grid-template-columns: repeat(2, 1fr); gap: 8px; }
  .input-box {
    display: flex; gap: 6px; background: var(--card); border: 1px solid var(--border);
    border-radius: 10px; padding: 6px;
  }
  .input-box input {
    flex: 1; background: var(--key); border: none; border-radius: 6px; padding: 8px 10px;
    color: var(--text); font-size: 13px; outline: none; user-select: text;
  }
  .status {
    margin-top: auto; background: var(--card); border: 1px solid var(--border); border-radius: 10px;
    padding: 8px 10px; font-size: 12px; color: var(--green);
  }
</style>
</head>
<body tabindex="0">
<div class="shell">
  <div class="panel">
    <div class="hdr">
      <span>HCT TV · LIVE ANDROID TV PREVIEW (Click screen or use Remote)</span>
      <span id="devPill" class="pill">Connecting...</span>
    </div>
    <div id="screenWrap" class="screen-wrap" title="Click anywhere on TV screen to tap">
      <img id="tvImg" src="/api/frame" alt="Android TV Live Screen" />
    </div>
    <div class="hint">
      Keyboard: Arrows = D-Pad · Enter / Space = OK · Esc / Backspace = Back · H = Home · M = Menu · P = Play/Pause · [ / ] = Seek ±10s
    </div>
  </div>

  <div class="panel">
    <div class="hdr">
      <span><span style="color:#E11D48">ANDROID TV</span> · REMOTE SIMULATOR</span>
    </div>

    <div class="row2">
      <button class="launch" onclick="sendAct('/api/launch')">▶ Launch HCT TV</button>
      <button onclick="forceRefresh()">↻ Refresh Screen</button>
    </div>

    <div class="dpad">
      <div></div>
      <button onclick="sendKey('KEYCODE_DPAD_UP')">▲</button>
      <div></div>
      <button onclick="sendKey('KEYCODE_DPAD_LEFT')">◀</button>
      <button class="ok" onclick="sendKey('KEYCODE_DPAD_CENTER')">OK</button>
      <button onclick="sendKey('KEYCODE_DPAD_RIGHT')">▶</button>
      <div></div>
      <button onclick="sendKey('KEYCODE_DPAD_DOWN')">▼</button>
      <div></div>
    </div>

    <div class="row3">
      <button onclick="sendKey('KEYCODE_BACK')">← Back</button>
      <button onclick="sendKey('KEYCODE_HOME')">⌂ Home</button>
      <button onclick="sendKey('KEYCODE_MENU')">☰ Menu</button>
    </div>

    <div class="row3">
      <button onclick="sendKey('KEYCODE_MEDIA_REWIND')">⏪ -10s</button>
      <button onclick="sendKey('KEYCODE_MEDIA_PLAY_PAUSE')" style="color:#6C8CFF">⏯ Play</button>
      <button onclick="sendKey('KEYCODE_MEDIA_FAST_FORWARD')">⏩ +10s</button>
    </div>

    <div class="row3">
      <button onclick="sendKey('KEYCODE_VOLUME_DOWN')">Vol -</button>
      <button onclick="sendKey('KEYCODE_VOLUME_MUTE')">Mute</button>
      <button onclick="sendKey('KEYCODE_VOLUME_UP')">Vol +</button>
    </div>

    <div class="input-box">
      <input id="txtInput" placeholder="Send URL / search / token..." onkeydown="if(event.key==='Enter'){sendText();event.stopPropagation();}" />
      <button class="ok" style="padding:8px 12px;font-size:12px" onclick="sendText()">Send</button>
    </div>

    <div id="status" class="status">Ready</div>
  </div>
</div>

<script>
const img = document.getElementById('tvImg');
const wrap = document.getElementById('screenWrap');
const statusEl = document.getElementById('status');
const devPill = document.getElementById('devPill');
let busySince = 0;

function forceRefresh() {
  busySince = 0;
  refreshFrame();
}

function refreshFrame() {
  const now = Date.now();
  if (busySince && now - busySince < 2500) return;
  busySince = now;
  const next = new Image();
  next.onload = () => { img.src = next.src; busySince = 0; };
  next.onerror = () => { busySince = 0; };
  next.src = '/api/frame?t=' + now;
}
setInterval(refreshFrame, 350);

wrap.addEventListener('click', async (ev) => {
  const rect = wrap.getBoundingClientRect();
  const x = Math.round(((ev.clientX - rect.left) / rect.width) * 1920);
  const y = Math.round(((ev.clientY - rect.top) / rect.height) * 1080);
  statusEl.textContent = `Tap (${x}, ${y})...`;
  try {
    const r = await fetch('/api/tap', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({x, y})
    });
    const j = await r.json();
    statusEl.textContent = j.message || `Tapped (${x}, ${y})`;
    devPill.textContent = j.device ? ('● ' + j.device) : 'Offline';
    setTimeout(forceRefresh, 120);
  } catch (e) {
    statusEl.textContent = 'Error: ' + e;
  }
});

async function sendKey(code) {
  statusEl.textContent = 'Sending ' + code + '...';
  try {
    const r = await fetch('/api/key', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({key: code})
    });
    const j = await r.json();
    statusEl.textContent = j.message || code;
    devPill.textContent = j.device ? ('● ' + j.device) : 'Offline';
    setTimeout(forceRefresh, 120);
  } catch (e) {
    statusEl.textContent = 'Error: ' + e;
  }
}

async function sendAct(ep) {
  try {
    const r = await fetch(ep, { method: 'POST' });
    const j = await r.json();
    statusEl.textContent = j.message || 'Done';
    devPill.textContent = j.device ? ('● ' + j.device) : 'Offline';
    setTimeout(forceRefresh, 200);
  } catch (e) {
    statusEl.textContent = 'Error: ' + e;
  }
}

async function sendText() {
  const inp = document.getElementById('txtInput');
  const text = inp.value;
  if (!text) return;
  inp.value = '';
  const r = await fetch('/api/text', {
    method: 'POST', headers: {'Content-Type': 'application/json'},
    body: JSON.stringify({text})
  });
  const j = await r.json();
  statusEl.textContent = j.message || 'Sent text';
  setTimeout(forceRefresh, 150);
}

const kMap = {
  ArrowUp: 'KEYCODE_DPAD_UP', ArrowDown: 'KEYCODE_DPAD_DOWN',
  ArrowLeft: 'KEYCODE_DPAD_LEFT', ArrowRight: 'KEYCODE_DPAD_RIGHT',
  Enter: 'KEYCODE_DPAD_CENTER', ' ': 'KEYCODE_DPAD_CENTER',
  Escape: 'KEYCODE_BACK', Backspace: 'KEYCODE_BACK',
  h: 'KEYCODE_HOME', H: 'KEYCODE_HOME',
  m: 'KEYCODE_MENU', M: 'KEYCODE_MENU',
  p: 'KEYCODE_MEDIA_PLAY_PAUSE', P: 'KEYCODE_MEDIA_PLAY_PAUSE',
  '[': 'KEYCODE_MEDIA_REWIND', ']': 'KEYCODE_MEDIA_FAST_FORWARD'
};
window.addEventListener('keydown', (e) => {
  if (document.activeElement && document.activeElement.id === 'txtInput') return;
  const mapped = kMap[e.key];
  if (mapped) { e.preventDefault(); sendKey(mapped); }
});
sendAct('/api/ping');
</script>
</body>
</html>
"""


def find_adb() -> str:
    cand = Path.home() / "AppData" / "Local" / "Android" / "Sdk" / "platform-tools" / "adb.exe"
    return str(cand) if cand.exists() else (shutil.which("adb") or "adb")


ADB = find_adb()
FLAGS = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0


class State:
    lock = threading.Lock()
    latest_png: bytes = b""
    device: str | None = None
    capture_now = threading.Event()
    cmd_queue: queue.Queue[tuple[list[str], str]] = queue.Queue()


def detect_device() -> str | None:
    try:
        r = subprocess.run([ADB, "devices"], capture_output=True, text=True, timeout=3, creationflags=FLAGS)
        for ln in r.stdout.splitlines()[1:]:
            parts = ln.strip().split()
            if len(parts) >= 2 and parts[1] == "device":
                return parts[0]
    except Exception:
        pass
    return None


def cmd_worker() -> None:
    while True:
        args, _desc = State.cmd_queue.get()
        dev = State.device or detect_device()
        if dev:
            try:
                subprocess.run([ADB, "-s", dev] + args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=4, creationflags=FLAGS)
                time.sleep(0.08)
                State.capture_now.set()
            except Exception:
                pass


def capture_loop() -> None:
    while True:
        dev = detect_device()
        State.device = dev
        if dev:
            try:
                p = subprocess.run([ADB, "-s", dev, "exec-out", "screencap", "-p"], capture_output=True, timeout=4, creationflags=FLAGS)
                if p.returncode == 0 and p.stdout.startswith(b"\x89PNG"):
                    with State.lock:
                        State.latest_png = p.stdout
            except Exception:
                pass
        State.capture_now.wait(timeout=0.30)
        State.capture_now.clear()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:
        return

    def _json(self, code: int, payload: dict) -> None:
        raw = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:
        path = urlparse(self.path).path
        if path == "/":
            raw = HTML_PAGE.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)
        elif path == "/api/frame":
            with State.lock:
                png = State.latest_png
            if not png:
                dev = detect_device()
                if dev:
                    p = subprocess.run([ADB, "-s", dev, "exec-out", "screencap", "-p"], capture_output=True, timeout=4, creationflags=FLAGS)
                    if p.returncode == 0:
                        png = p.stdout
            if png:
                self.send_response(200)
                self.send_header("Content-Type", "image/png")
                self.send_header("Cache-Control", "no-store")
                self.send_header("Content-Length", str(len(png)))
                self.end_headers()
                self.wfile.write(png)
            else:
                self.send_error(503, "No frame available")
        else:
            self.send_error(404)

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        length = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(length).decode("utf-8")) if length > 0 else {}
        dev = State.device or detect_device()
        if not dev:
            self._json(503, {"ok": False, "device": None, "message": "No Android TV device connected"})
            return
        if path == "/api/key":
            key = str(body.get("key", ""))
            State.cmd_queue.put((["shell", "input", "keyevent", key], key))
            self._json(200, {"ok": True, "device": dev, "message": f"Sent {key}"})
        elif path == "/api/tap":
            x = int(body.get("x", 0))
            y = int(body.get("y", 0))
            State.cmd_queue.put((["shell", "input", "tap", str(x), str(y)], f"tap {x},{y}"))
            self._json(200, {"ok": True, "device": dev, "message": f"Tapped ({x}, {y})"})
        elif path == "/api/text":
            txt = str(body.get("text", "")).replace(" ", "%s")
            State.cmd_queue.put((["shell", "input", "text", txt], "text"))
            self._json(200, {"ok": True, "device": dev, "message": "Sent text input"})
        elif path == "/api/launch":
            State.cmd_queue.put((["shell", "am", "start", "-n", "com.izuko.tv/.MainActivity"], "launch"))
            self._json(200, {"ok": True, "device": dev, "message": "Launched HCT TV"})
        elif path == "/api/ping":
            self._json(200, {"ok": True, "device": dev, "message": f"Connected to {dev}"})
        else:
            self.send_error(404)


if __name__ == "__main__":
    threading.Thread(target=cmd_worker, daemon=True).start()
    threading.Thread(target=capture_loop, daemon=True).start()
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
