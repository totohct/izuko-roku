import type { I18nDict } from "../i18n/en";

interface Props {
  open: boolean;
  dict: I18nDict;
  onRetry: () => void;
  onStreamOnline: () => void;
  onCancel: () => void;
}

export function PhoneOfflineModal({ open, dict, onRetry, onStreamOnline, onCancel }: Props) {
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4">
      <div className="w-full max-w-md rounded-2xl border border-slate-700 bg-[#161b26] p-6 shadow-2xl">
        <h3 className="text-lg font-bold text-white">{dict.phoneOfflineTitle}</h3>
        <p className="mt-2 text-sm text-slate-300 leading-relaxed">{dict.phoneOfflineDesc}</p>
        <div className="mt-6 flex flex-col gap-2.5">
          <button
            onClick={onRetry}
            className="w-full rounded-xl bg-accent px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
          >
            {dict.retryPhone}
          </button>
          <button
            onClick={onStreamOnline}
            className="w-full rounded-xl bg-slate-800 px-4 py-2.5 text-sm font-semibold text-slate-100 hover:bg-slate-700"
          >
            {dict.streamOnlineInstead}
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
