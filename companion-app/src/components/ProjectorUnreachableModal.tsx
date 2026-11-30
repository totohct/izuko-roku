import type { I18nDict } from "../i18n/en";

interface Props {
  open: boolean;
  dict: I18nDict;
  detailMessage?: string;
  onRetry: () => void;
  onRescan: () => void;
  onPlayHere: () => void;
  onCancel: () => void;
}

export function ProjectorUnreachableModal({
  open,
  dict,
  detailMessage,
  onRetry,
  onRescan,
  onPlayHere,
  onCancel,
}: Props) {
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4">
      <div className="w-full max-w-md rounded-2xl border border-slate-700 bg-[#161b26] p-6 shadow-2xl">
        <h3 className="text-lg font-bold text-amber-300">{dict.projectorUnreachableTitle}</h3>
        <p className="mt-2 text-sm text-slate-300 leading-relaxed">{dict.projectorUnreachableDesc}</p>
        {detailMessage && <p className="mt-2 text-xs text-slate-400">{detailMessage}</p>}
        <div className="mt-6 flex flex-col gap-2.5">
          <button
            onClick={onRetry}
            className="w-full rounded-xl bg-accent px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
          >
            {dict.retryWake}
          </button>
          <button
            onClick={onRescan}
            className="w-full rounded-xl bg-slate-800 px-4 py-2.5 text-sm font-semibold text-slate-100 hover:bg-slate-700"
          >
            {dict.rescanLan}
          </button>
          <button
            onClick={onPlayHere}
            className="w-full rounded-xl bg-pink px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
          >
            {dict.playOnThisDevice}
          </button>
          <button
            onClick={onCancel}
            className="w-full rounded-xl border border-slate-700 px-4 py-2 text-sm text-slate-400 hover:text-white"
          >
            {dict.cancel}
          </button>
        </div>
      </div>
    </div>
  );
}
