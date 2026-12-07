"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import { ArrowUpRight, Box, Download, Layers3, Loader2, Plus, Upload } from "lucide-react";
import ExhibitionCard from "@/components/ExhibitionCard";
import EmptyState from "@/components/EmptyState";
import Toast, { type ToastState } from "@/components/Toast";
import { api } from "@/lib/api";
import { useAuth } from "@/lib/AuthProvider";
import { HALLS } from "@/lib/halls";
import type { ExhibitionSummary } from "@/lib/types"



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
    if (!window.confirm("确定删除这场展览吗？展览关联的素材文件也会一并移除。")) return;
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
    <main className="px-5 pb-24 pt-8 md:px-8 md:pt-12">
      <div className="mx-auto max-w-[1280px]">
        <header className="relative overflow-hidden rounded-[32px] bg-ink px-6 py-9 text-paper shadow-soft md:px-10 md:py-12">
          <div className="pointer-events-none absolute inset-0 grid grid-cols-3 opacity-25">
            {[HALLS[0], HALLS[3], HALLS[2]].map((hall) => (
              <div key={hall.id} className="relative overflow-hidden">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={hall.hero} alt="" className="h-full w-full object-cover" onError={(event) => { event.currentTarget.style.display = "none"; }} />
              </div>
            ))}
          </div>
          <div className="pointer-events-none absolute inset-0 bg-gradient-to-r from-ink via-ink/85 to-ink/35" />
          <div className="pointer-events-none absolute -right-24 bottom-0 h-72 w-72 rounded-full bg-bronze/15 blur-[100px]" />
          <div className="relative flex flex-col justify-between gap-8 md:flex-row md:items-end">
            <div>
              <p className="mb-4 flex items-center gap-2 text-[10px] uppercase tracking-[0.24em] text-bronze"><Layers3 size={12} /> Project Archive</p>
              <h1 className="display text-[44px] leading-tight md:text-[58px]">我的展览</h1>
              <p className="mt-3 max-w-lg text-sm leading-7 text-white/50">创建、重新打开、导出或清理你的数字展览项目。每场展览都可以切换主题展厅并继续编辑。</p>
            </div>
            <div className="flex flex-wrap gap-2">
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
              <button onClick={() => fileRef.current?.click()} className="btn-secondary !border-white/15 !bg-white/10 !text-paper hover:!bg-white/20">
                <Upload size={14} /> 导入展览
              </button>
              <button onClick={load} className="btn-ghost !text-white/55 hover:!bg-white/10 hover:!text-white">
                <Download size={14} /> 刷新列表
              </button>
              <Link href="/create" className="btn-primary !bg-paper !text-ink hover:!bg-white"><Plus size={15} /> 新建展览</Link>
            </div>
          </div>
          <div className="relative mt-8 flex flex-wrap items-center gap-x-8 gap-y-3 border-t border-white/10 pt-5 text-[10px] text-white/40">
            <span className="inline-flex items-center gap-2"><Box size={13} /> {items.length} 场展览</span>
            <span className="inline-flex items-center gap-2"><Layers3 size={13} /> {exhibitTotal} 件展品</span>
            <span className="inline-flex items-center gap-2"><span className="h-1.5 w-1.5 rounded-full bg-jade" /> 数据保存在本机</span>
            <span className="ml-auto hidden items-center gap-1 text-white/25 sm:flex">点击卡片继续编辑或查看 <ArrowUpRight size={11} /></span>
          </div>
        </header>

        <div className="mt-8 flex justify-end border-b border-black/[0.08] pb-3">
          <span className="text-[11px] text-ink/35">共 {visible.length} 个项目</span>
        </div>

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
            <EmptyState title={items.length ? "这个分类下还没有展览" : "还没有展览项目"} description="上传一组图片、文档或 3D 模型，系统会自动组织展品并生成可参观的 Godot 场馆。" />
          )}
        </div>
      </div>
      <Toast toast={toast} onClose={() => setToast(null)} />
    </main>
  );
}
