"use client";

import clsx from "clsx";
import { CheckCircle2, CircleAlert, X } from "lucide-react";

export interface ToastState {
  message: string;
  type?: "success" | "error";
}

export default function Toast({ toast, onClose }: { toast: ToastState | null; onClose: () => void }) {
  if (!toast) return null;
  return (
    <div className="fixed bottom-6 left-1/2 z-[90] w-[calc(100%-32px)] max-w-md -translate-x-1/2">
      <div
        className={clsx(
          "flex items-center gap-3 rounded-2xl border px-4 py-3 text-sm shadow-soft backdrop-blur-xl",
          toast.type === "error" ? "border-red-200 bg-red-50/95 text-red-800" : "border-black/10 bg-white/95 text-ink",
        )}
      >
        {toast.type === "error" ? <CircleAlert size={17} /> : <CheckCircle2 size={17} className="text-jade" />}
        <span className="flex-1">{toast.message}</span>
        <button onClick={onClose} className="text-ink/40 hover:text-ink" aria-label="关闭提示"><X size={15} /></button>
      </div>
    </div>
  );
}
