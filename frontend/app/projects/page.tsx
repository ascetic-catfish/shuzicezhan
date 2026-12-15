"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { Loader2, Plus, RefreshCw, Upload } from "lucide-react";
import ExhibitionCard from "@/components/ExhibitionCard";
import EmptyState from "@/components/EmptyState";
import Toast, { type ToastState } from "@/components/Toast";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/AuthProvider";
import type { ExhibitionSummary } from "@/lib/types";

export default function ProjectsPage() {
  const router = useRouter();
  const { user } = useAuth();
  const [items, setItems] = useState<ExhibitionSummary[]>([]);
  const [loading, setLoading] = useState(true);
  const [toast, setToast] = useState<ToastState | null>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  async function load() {
    setLoading(true);
    try {
      setItems(await api.listExhibitions());
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "无法读取展览列表", type: "error" });
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    load();
  }, []);

  const visible = items;
  const exhibitTotal = items.reduce((sum, item) => sum + item.exhibit_count, 0);

  async function remove(id: string) {
    if (!window.confirm("确定删除这场展览吗？关联的素材文件也会一并移除。")) return;
    try {
      await api.deleteExhibition(id);
      setItems((current) => current.filter((item) => item.id !== id));
      setToast({ message: "展览已删除" });
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "删除失败", type: "error" });
    }
  }

  async function importFile(file: File) {
    try {
      const payload = JSON.parse(await file.text()) as Record<string, unknown>;
      const exhibition = await api.importExhibition(payload);
      setToast({ message: "展览已导入，正在打开工作台" });
      window.setTimeout(() => router.push(`/studio/${exhibition.id}`), 500);
    } catch (err) {
      setToast({ message: err instanceof Error ? err.message : "导入失败", type: "error" });
    }
  }

  async function togglePublic(id: string, isPublic: boolean) {
    try {
      await api.setVisibility(id, isPublic);
      setItems((current) =>
        current.map((item) => (item.id === id ? { ...item, is_public: isPublic } : item)),
      );
      setToast({ message: isPublic ? "展览已公开到广场" : "展览已从广场撤下" });
    } catch (err) {
      setToast({
        message: err instanceof Error ? err.message : (isPublic ? "公开失败" : "取消公开失败"),
        type: "error",
      });
    }
  }

  return (
    <main className="px-5 pb-24 pt-10 md:px-8 md:pt-14">
      <div className="mx-auto max-w-[1240px]">
        <header className="flex flex-col justify-between gap-6 border-b border-black/[0.08] pb-8 md:flex-row md:items-end">
          <div>
            <h1 className="display text-[44px] leading-tight md:text-[52px]">我的展览</h1>
            <p className="mt-2 text-[14px] text-ink/50">
              {items.length} 场展览 · {exhibitTotal} 件展品
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <input
              ref={fileRef}
              type="file"
              accept="application/json,.json"
              className="hidden"
              onChange={(event) => {
                const file = event.target.files?.[0];
                if (file) importFile(file);
                event.target.value = "";
              }}
            />
            <button onClick={() => fileRef.current?.click()} className="btn-secondary">
              <Upload size={14} /> 导入展览
            </button>
            <button onClick={load} className="btn-ghost" title="刷新列表">
              <RefreshCw size={14} className={loading ? "animate-spin" : ""} /> 刷新
            </button>
            <Link href="/create" className="btn-primary">
              <Plus size={15} /> 新建展览
            </Link>
          </div>
        </header>

        <div className="mt-8">
          {loading ? (
            <div className="flex h-64 items-center justify-center text-ink/35"><Loader2 className="animate-spin" /></div>
          ) : visible.length ? (
            <div className="grid gap-5 md:grid-cols-2 lg:grid-cols-3">
              {visible.map((item) => (
                <ExhibitionCard
                  key={item.id}
                  exhibition={item}
                  onDelete={remove}
                  onTogglePublic={user && item.owner_id === user.id ? togglePublic : undefined}
                />
              ))}
            </div>
          ) : (
            <EmptyState title="还没有展览" description="上传一组资料，创建第一场展览。" />
          )}
        </div>
      </div>
      <Toast toast={toast} onClose={() => setToast(null)} />
    </main>
  );
}
