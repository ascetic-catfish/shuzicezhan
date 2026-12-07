import clsx from "clsx";
import { Bot, FlaskConical, Sparkles } from "lucide-react";
import { statusLabel } from "@/lib/format";

export function StatusBadge({ status }: { status: string }) {
  const item = statusLabel(status);
  return <span className={clsx("badge", item.className)}>{item.label}</span>;
}

export function AiBadge({ mode, label }: { mode: "mock" | "live"; label?: string }) {
  return (
    <span className={clsx("badge", mode === "live" ? "bg-jade/10 text-jade" : "bg-black/[0.06] text-ink/55")}>
      {mode === "live" ? <Bot size={11} /> : <FlaskConical size={11} />}
      {label || (mode === "live" ? "真实 AI" : "模拟模式")}
    </span>
  );
}

export function AssetBadge({ ai, concept }: { ai: boolean; concept: boolean }) {
  if (ai) {
    return (
      <span className="badge bg-violet-500/10 text-violet-700">
        <Sparkles size={11} /> AI 生成
      </span>
    );
  }
  if (concept) {
    return <span className="badge bg-amber-500/10 text-amber-700">概念占位图</span>;
  }
  return null;
}
