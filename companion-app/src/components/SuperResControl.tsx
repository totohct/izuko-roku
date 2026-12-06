import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { ChevronDown, Loader2, Sparkles, X } from "lucide-react";
import type { AppConfig } from "../types";

export type SrHeight = AppConfig["srTargetHeight"];
export type SrPreset = AppConfig["srPreset"];

interface Props {
  enabled: boolean;
  preset: SrPreset;
  targetHeight: SrHeight;
  pcOnline: boolean;
  busy?: boolean;
  compact?: boolean;
  fullWidth?: boolean;
  align?: "left" | "right";
  onChange: (next: { enabled: boolean; preset: SrPreset; targetHeight: SrHeight }) => void;
}

const RESOLUTIONS: { value: SrHeight; label: string; sub: string }[] = [
  { value: 720, label: "720p", sub: "Fast" },
  { value: 1080, label: "1080p", sub: "FHD" },
  { value: 1440, label: "1440p", sub: "2K" },
  { value: 2160, label: "2160p", sub: "4K" },
];

const PRESETS: { value: SrPreset; label: string }[] = [
  { value: "fast", label: "Fast M" },
  { value: "balanced", label: "Balanced VL" },
  { value: "heavy", label: "Heavy UL" },
  { value: "ultra", label: "Ultra GAN" },
  { value: "fsrcnnx", label: "FSRCNNX" },
  { value: "fsr", label: "AMD FSR" },
  { value: "soft", label: "Soft VL" },
];

const PRESET_SHORT: Record<SrPreset, string> = {
  fast: "Fast",
  balanced: "Balanced",
  heavy: "Heavy",
  ultra: "Ultra",
  fsrcnnx: "FSRCNNX",
  fsr: "FSR",
  soft: "Soft",
  sharpen: "Sharpen",
};

export function SuperResControl({
  enabled,
  preset,
  targetHeight,
  pcOnline,
  busy = false,
  compact = false,
  fullWidth = false,
  align = "left",
  onChange,
}: Props) {
  const [open, setOpen] = useState(false);
  const [coords, setCoords] = useState<{
    top: number;
    left: number;
    width: number;
    maxWidth: number;
  }>({
    top: 0,
    left: 12,
    width: 304,
    maxWidth: 320,
  });
  const triggerRef = useRef<HTMLButtonElement | null>(null);
  const popoverRef = useRef<HTMLDivElement | null>(null);

  const updatePosition = () => {
    const btn = triggerRef.current;
    if (!btn) return;
    const rect = btn.getBoundingClientRect();
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const margin = 12;
    const maxWidth = Math.max(200, vw - margin * 2);
    const popW = Math.min(320, maxWidth);
    const maxPopH = Math.max(160, Math.floor(vh * 0.75));
    const measuredH = popoverRef.current?.getBoundingClientRect().height || 320;
    const popH = Math.min(measuredH, maxPopH);

    let left = align === "right" ? rect.right - popW : rect.left;
    left = Math.max(margin, Math.min(left, vw - popW - margin));

    const spaceBelow = vh - rect.bottom - margin;
    const spaceAbove = rect.top - margin;
    let top = rect.bottom + 8;
    if (spaceBelow < popH && spaceAbove > spaceBelow) {
      top = rect.top - popH - 8;
    }
    top = Math.max(margin, Math.min(top, vh - popH - margin));

    setCoords({ top, left, width: popW, maxWidth });
  };

  useLayoutEffect(() => {
    if (!open) return;
    updatePosition();
    const raf = window.requestAnimationFrame(updatePosition);
    const onReflow = () => updatePosition();
    window.addEventListener("resize", onReflow);
    window.addEventListener("scroll", onReflow, true);
    return () => {
      window.cancelAnimationFrame(raf);
      window.removeEventListener("resize", onReflow);
      window.removeEventListener("scroll", onReflow, true);
    };
  }, [open, align, pcOnline]);

  useEffect(() => {
    if (!open) return;
    const onDocDown = (e: MouseEvent) => {
      const target = e.target as Node | null;
      if (
        target &&
        !triggerRef.current?.contains(target) &&
        !popoverRef.current?.contains(target)
      ) {
        setOpen(false);
      }
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        e.stopPropagation();
        setOpen(false);
      }
    };
    document.addEventListener("mousedown", onDocDown);
    window.addEventListener("keydown", onKey, true);
    return () => {
      document.removeEventListener("mousedown", onDocDown);
      window.removeEventListener("keydown", onKey, true);
    };
  }, [open]);

  const active = enabled && pcOnline;

  return (
    <div
      className={`relative ${fullWidth ? "block w-full" : "inline-block shrink-0"}`}
      onClick={(e) => e.stopPropagation()}
    >
      <button
        ref={triggerRef}
        type="button"
        disabled={busy}
        onClick={() => setOpen((o) => !o)}
        className={`inline-flex items-center gap-1.5 rounded-full border font-semibold transition disabled:opacity-60 ${
          fullWidth ? "h-10 w-full justify-between rounded-xl px-3 text-xs" : ""
        } ${
          !fullWidth && compact
            ? "h-8 px-2.5 text-[11px] backdrop-blur-md sm:h-9"
            : !fullWidth
              ? "h-10 px-4 text-xs"
              : ""
        } ${
          active
            ? "border-[var(--m3-accent)] bg-[var(--m3-accent)] text-white shadow-sm"
            : !pcOnline
              ? compact
                ? "border-white/15 bg-black/55 text-slate-300"
                : "border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-muted)]"
              : compact
                ? "border-white/15 bg-black/60 text-white hover:bg-black/80"
                : "border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-text)] hover:border-[var(--m3-accent)]"
        }`}
        title={
          pcOnline
            ? "Configure PC GPU Super-Resolution output resolution and shader preset"
            : "PC GPU offline — configure default Super-Resolution settings"
        }
      >
        <span className="inline-flex min-w-0 items-center gap-1.5">
          {busy ? (
            <Loader2 className="h-3.5 w-3.5 shrink-0 animate-spin" />
          ) : (
            <Sparkles className="h-3.5 w-3.5 shrink-0" />
          )}
          <span className="truncate">
            {!pcOnline
              ? compact && !fullWidth
                ? "SR Offline"
                : "Super-Res (PC Offline)"
              : active
                ? `${targetHeight === 2160 ? "4K" : `${targetHeight}p`} · ${PRESET_SHORT[preset] || preset}`
                : "Super-Res: OFF"}
          </span>
        </span>
        <ChevronDown
          className={`h-3.5 w-3.5 shrink-0 transition-transform ${open ? "rotate-180" : ""}`}
        />
      </button>

      {open &&
        createPortal(
          <div
            ref={popoverRef}
            onClick={(e) => e.stopPropagation()}
            style={{
              position: "fixed",
              top: `${coords.top}px`,
              left: `${coords.left}px`,
              width: `${coords.width}px`,
              maxWidth: `${coords.maxWidth}px`,
            }}
            className="z-[9999] max-h-[75dvh] overflow-y-auto rounded-2xl border border-white/15 bg-[#141926]/95 p-3.5 text-left text-xs text-slate-100 shadow-2xl backdrop-blur-xl"
          >
            <div className="mb-3 flex items-center justify-between border-b border-white/10 pb-2">
              <div className="flex items-center gap-1.5 font-bold text-white">
                <Sparkles className="h-3.5 w-3.5 text-[var(--m3-accent)]" />
                PC GPU Super-Resolution
              </div>
              <button
                type="button"
                onClick={() => setOpen(false)}
                className="rounded-full p-0.5 text-slate-400 hover:bg-white/10 hover:text-white"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            </div>

            {!pcOnline && (
              <div className="mb-3 rounded-xl border border-amber-500/30 bg-amber-500/10 px-2.5 py-2 text-[11px] text-amber-200">
                PC GPU worker is offline. Settings saved below will apply once PC is online.
              </div>
            )}

            {/* ON / OFF Switch */}
            <div className="mb-3 grid grid-cols-2 gap-1.5 rounded-xl bg-black/35 p-1">
              <button
                type="button"
                onClick={() => {
                  onChange({ enabled: false, preset, targetHeight });
                  setOpen(false);
                }}
                className={`rounded-lg py-1.5 text-[11px] font-bold transition ${
                  !enabled ? "bg-slate-700 text-white" : "text-slate-400 hover:text-white"
                }`}
              >
                OFF (Direct)
              </button>
              <button
                type="button"
                onClick={() => onChange({ enabled: true, preset, targetHeight })}
                className={`rounded-lg py-1.5 text-[11px] font-bold transition ${
                  enabled ? "bg-[var(--m3-accent)] text-white" : "text-slate-400 hover:text-white"
                }`}
              >
                ON (GPU Upscale)
              </button>
            </div>

            {/* Target Resolution */}
            <div className="mb-3 space-y-1.5">
              <div className="flex items-center justify-between text-[11px] font-semibold text-slate-300">
                <span>Target Resolution</span>
                <span className="text-[10px] text-slate-400">Roku cast auto-caps 1080p</span>
              </div>
              <div className="grid grid-cols-4 gap-1.5">
                {RESOLUTIONS.map((r) => {
                  const picked = targetHeight === r.value;
                  return (
                    <button
                      key={r.value}
                      type="button"
                      onClick={() => onChange({ enabled: true, preset, targetHeight: r.value })}
                      className={`flex flex-col items-center rounded-xl border py-1.5 transition ${
                        picked
                          ? "border-[var(--m3-accent)] bg-[var(--m3-accent)]/25 text-white"
                          : "border-white/10 bg-white/5 text-slate-300 hover:border-white/25"
                      }`}
                    >
                      <span className="text-[11px] font-bold tabular-nums">{r.label}</span>
                      <span className="text-[9px] text-slate-400">{r.sub}</span>
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Shader Preset */}
            <div className="space-y-1.5">
              <div className="text-[11px] font-semibold text-slate-300">Shader Pipeline</div>
              <div className="grid grid-cols-2 gap-1.5">
                {PRESETS.map((p) => {
                  const picked = preset === p.value;
                  return (
                    <button
                      key={p.value}
                      type="button"
                      onClick={() => onChange({ enabled: true, preset: p.value, targetHeight })}
                      className={`rounded-xl border px-2.5 py-1.5 text-left text-[11px] font-semibold transition ${
                        picked
                          ? "border-[var(--m3-accent)] bg-[var(--m3-accent)]/25 text-white"
                          : "border-white/10 bg-white/5 text-slate-300 hover:border-white/25"
                      }`}
                    >
                      {p.label}
                    </button>
                  );
                })}
              </div>
            </div>
          </div>,
          document.body
        )}
    </div>
  );
}
