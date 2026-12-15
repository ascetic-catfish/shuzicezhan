"use client";

import clsx from "clsx";
import Link from "next/link";
import { Check } from "lucide-react";

const STEPS = [
  { index: 1, title: "主题与资料" },
  { index: 2, title: "识别与校对" },
  { index: 3, title: "选择展厅" },
  { index: 4, title: "发布展览" },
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
    <ol className={clsx("grid gap-1.5", compact ? "grid-cols-4" : "sm:grid-cols-4")}>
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
                "flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-[11px] transition-colors",
                done
                  ? "bg-jade/12 text-jade"
                  : active
                    ? "bg-ink text-paper"
                    : "bg-black/[0.05] text-ink/40",
              )}
            >
              {done ? <Check size={12} /> : step.index}
            </span>
            <span className={clsx("truncate text-[12.5px]", active ? "font-medium text-ink" : done ? "text-ink/60" : "text-ink/40")}>
              {step.title}
            </span>
          </>
        );
        const base = "flex items-center gap-2.5 rounded-xl px-3 py-2 transition-colors";
        return (
          <li key={step.index}>
            {href ? (
              <Link
                href={href}
                className={clsx(base, active ? "bg-white/80 shadow-[0_1px_2px_rgba(25,22,18,0.05)]" : "hover:bg-white/40")}
              >
                {content}
              </Link>
            ) : (
              <div className={clsx(base, active && "bg-white/80 shadow-[0_1px_2px_rgba(25,22,18,0.05)]")}>
                {content}
              </div>
            )}
          </li>
        );
      })}
    </ol>
  );
}
