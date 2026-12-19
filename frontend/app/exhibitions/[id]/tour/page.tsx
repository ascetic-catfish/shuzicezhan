"use client";

import Link from "next/link";
import { useParams } from "next/navigation";
import { useEffect, useMemo, useState } from "react";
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

export default function ExhibitionTourPage() {
  const params = useParams<{ id: string }>();
  const [exhibition, setExhibition] = useState<Exhibition | null>(null);
  const [error, setError] = useState("");

  useEffect(() => {
    let alive = true;
    api
      .getExhibition(params.id)
      .then((value) => {
        if (alive) setExhibition(value);
      })
      .catch((reason: unknown) => {
        if (alive) setError(reason instanceof Error ? reason.message : "展览读取失败");
      });
    return () => {
      alive = false;
    };
  }, [params.id]);

  const venue = useMemo(() => {
    const raw = String(exhibition?.room_style ?? "");
    const resolved = VENUE_ALIASES[raw] ?? raw;
    return KNOWN_VENUES.includes(resolved) ? resolved : "museum";
  }, [exhibition?.room_style]);

  const tourUrl = useMemo(() => {
    if (!exhibition) return "";
    const back = `/exhibitions/${exhibition.id}/view`;
    const absoluteBack =
      typeof window === "undefined" ? back : `${window.location.origin}${back}`;
    return `${WEB_BASE}/${venue}/index.html?venue=${venue}&bundle=/bundles/${exhibition.id}&return=${encodeURIComponent(absoluteBack)}`;
  }, [exhibition, venue]);

  useEffect(() => {
    if (tourUrl) window.location.replace(tourUrl);
  }, [tourUrl]);

  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-4 bg-[#090807] px-6 text-center text-white">
      {error ? (
        <p className="text-[13px] text-red-300">{error}</p>
      ) : (
        <>
          <Loader2 size={18} className="animate-spin text-white/60" />
          <p className="text-[13px] text-white/60">正在进入网页展厅…</p>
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