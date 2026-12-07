"use client";

import clsx from "clsx";
import Link from "next/link";
import { Check } from "lucide-react";

const STEPS = [
  { index: 1, title: "主题与素材", detail: "只填写主题，上传文字与图片" },
  { index: 2, title: "识别与校对", detail: "查看展品、编辑文字、补图与 3D" },
  { index: 3, title: "选馆与规划", detail: "先定场馆，AI 再分主题、排展位" },
  { index: 4, title: "发布进入", detail: "确认方案，发布并进入 3D 场馆" },
];

export default function FlowSteps({
  current,
  exhibitionId,
  compact = false,
}: {
  current: 1 | 2 | 3 | 4;
  exhibitionId?: string;
  compact?: boolean;
}) {
  return (
    <ol className={clsx("grid gap-2", compact ? "grid-cols-4" : "sm:grid-cols-4")}>
      {STEPS.map((step) => {
        const done = step.index < current;
        const active = step.index === current;
        const href =
          step.index === 1
            ? "/create"
            : exhibitionId
              ? step.index === 2
                ? `/create/review/${exhibitionId}`
                : step.index === 3
                  ? `/create/hall/${exhibitionId}`
                  : `/create/plan/${exhibitionId}`
              : "";
        const content = (
          <>
            <span
              className={clsx(
                "flex h-7 w-7 shrink-0 items-center justify-center rounded-full border text-[10px] transition-colors",
                done
                  ? "border-jade/30 bg-jade/15 text-jade"
                  : active
                    ? "border-bronze/50 bg-bronze/15 text-bronzeDark"
                    : "border-black/10 text-ink/30",
              )}
            >
              {done ? <Check size={12} /> : String(step.index).padStart(2, "0")}
            </span>
            <span className="min-w-0">
              <span className={clsx("block truncate text-[11px]", active ? "text-ink" : done ? "text-ink/60" : "text-ink/35")}>{step.title}</span>
              {!compact && <span className="mt-0.5 block truncate text-[9px] text-ink/30">{step.detail}</span>}
            </span>
          </>
        );
        return (
          <li key={step.index}>
            {href ? (
              <Link
                href={href}
                className={clsx(
                  "flex items-center gap-2.5 rounded-2xl border px-3 py-2.5 transition-colors",
                  active ? "border-bronze/25 bg-white/70" : "border-transparent hover:bg-white/40",
                )}
              >
                {content}
              </Link>
            ) : (
              <div className={clsx("flex items-center gap-2.5 rounded-2xl border px-3 py-2.5", active ? "border-bronze/25 bg-white/70" : "border-transparent")}>
                {content}
              </div>
            )}
          </li>
        );
      })}
    </ol>
  );
}
