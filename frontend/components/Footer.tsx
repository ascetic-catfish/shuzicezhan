import Link from "next/link";
import { ArrowUpRight } from "lucide-react";

export default function Footer() {
  return (
    <footer className="border-t border-black/[0.08] px-5 py-12 md:px-8">
      <div className="mx-auto grid max-w-[1280px] gap-10 md:grid-cols-[1.2fr_1fr]">
        <div>
          <p className="display text-3xl">数字策展平台</p>
          <p className="mt-3 max-w-md text-sm leading-7 text-ink/45">
            一个真正可运行的策展工作台：上传真实素材，生成可编辑展览，并导出到 Godot 桌面客户端完成沉浸参观。
          </p>
        </div>
        <div className="grid grid-cols-2 gap-6 text-sm">
          <div>
            <p className="mb-3 text-[10px] uppercase tracking-[0.22em] text-ink/35">产品</p>
            <Link className="mb-2 block text-ink/60 hover:text-ink" href="/create">创建展览</Link>
            <Link className="mb-2 block text-ink/60 hover:text-ink" href="/projects">我的展览</Link>
            <Link className="mb-2 block text-ink/60 hover:text-ink" href="/settings">系统状态</Link>
          </div>
          <div>
            <p className="mb-3 text-[10px] uppercase tracking-[0.22em] text-ink/35">接口</p>
            <a className="mb-2 flex items-center gap-1 text-ink/60 hover:text-ink" href="http://127.0.0.1:8000/docs" target="_blank" rel="noreferrer">
              API 文档 <ArrowUpRight size={12} />
            </a>
            <p className="mb-2 text-ink/60">本地优先 · 单用户</p>
            <p className="text-ink/60">数据保存在本机</p>
          </div>
        </div>
      </div>
      <div className="mx-auto mt-12 flex max-w-[1280px] flex-col gap-2 border-t border-black/[0.06] pt-6 text-[10px] uppercase tracking-[0.18em] text-ink/30 sm:flex-row sm:items-center sm:justify-between">
        <span>Digital Curation Platform · v1.0</span>
        <span>AI 生成内容与真实馆藏素材始终明确区分</span>
      </div>
    </footer>
  );
}
