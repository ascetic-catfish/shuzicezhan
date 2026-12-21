"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useEffect, useState } from "react";
import { ArrowLeft, Loader2 } from "lucide-react";
import { api } from "@/lib/api";
import type { Exhibition } from "@/lib/types";

// The Godot Web build needs cross-origin isolation (SharedArrayBuffer) for its
// threaded export, and that only holds for a top-level document — an iframe
// inside this site would be denied. So the tour opens the build as its own page
// (same tab) and the build shows a return link.
const WEB_BASE = process.env.NEXT_PUBLIC_GODOT_WEB_BASE ?? "http://127.0.0.1:8130";

// Web build directories are named after the Godot-side venue id.
const VENUE_ALIASES: Record<string, string> = { minimal: "modern" };
const KNOWN_VENUES = ["museum", "gallery", "modern", "tech", "chinese", "campus"];

function webVenueFor(exhibition: Exhibition): string {
  const raw = String(exhibition.room_style ?? "");
  const resolved = VENUE_ALIASES[raw] ?? raw;
  return KNOWN_VENUES.includes(resolved) ? resolved : "museum";
}

export default function ExhibitionTourPage() {
  const params = useParams<{ id: string }>();
  const [error, setError] = useState("");
  const [message, setMessage] = useState("正在检查展厅…");

  useEffect(() => {
    let alive = true;
    (async () => {
      try {
        const exhibition = await api.getExhibition(params.id);
        if (!alive) return;
        const state = await api.godotBundle(params.id);
        if (!alive) return;
        if (!state.published) {
          throw new Error("展览尚未发布：发布后才能生成展览包并进入展厅。");
        }
        let bundle = state.bundle;
        const needsExport = !bundle?.exists || bundle.stale;
        if (needsExport) {
          if (!state.can_export) {
            throw new Error("当前展厅暂时无法生成展览包，请先在「更换展厅」里重新选择展厅。");
          }
          if (alive) setMessage("正在生成展览包（首次进入约需半分钟，请稍候）…");
          const exported = await api.exportGodotBundle(params.id);
          if (!alive) return;
          if (!exported.bundle?.exists || exported.bundle.stale) {
            throw new Error("展览包仍未准备好，请稍后重试。");
          }
          bundle = exported.bundle;
        }
        if (!bundle?.exists) {
          throw new Error("展览包尚未准备好，请稍后重试。");
        }
        if (alive) setMessage("正在进入网页展厅…");
        const venue = webVenueFor(exhibition);
        const back = `/exhibitions/${exhibition.id}/view`;
        const absoluteBack = `${window.location.origin}${back}`;
        window.location.replace(
          `${WEB_BASE}/${venue}/index.html?venue=${venue}&bundle=/bundles/${exhibition.id}&return=${encodeURIComponent(absoluteBack)}`,
        );
      } catch (reason: unknown) {
        if (!alive) return;
        setError(reason instanceof Error ? reason.message : "进入展厅失败，请稍后重试");
      }
    })();
    return () => {
      alive = false;
    };
  }, [params.id]);

  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-4 bg-[#090807] px-6 text-center text-white">
      {error ? (
        <p className="max-w-md text-[13px] leading-6 text-red-300">{error}</p>
      ) : (
        <>
          <Loader2 size={18} className="animate-spin text-white/60" />
          <p className="text-[13px] text-white/60">{message}</p>
        </>
      )}
      <Link
        href={`/exhibitions/${params.id}/view`}
        className="inline-flex items-center gap-2 rounded-full bg-white/10 px-3 py-1.5 text-[12px] text-white/70 hover:bg-white/15"
      >
        <ArrowLeft size={13} /> 返回展览
      </Link>
    </main>
  );
}
