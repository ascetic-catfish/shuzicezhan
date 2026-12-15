import Link from "next/link";
import { LogoMark } from "@/components/Logo";

export default function Footer() {
  return (
    <footer className="border-t border-black/[0.07] px-5 py-12 md:px-8">
      <div className="mx-auto max-w-[1240px]">
        <div className="flex flex-col justify-between gap-8 md:flex-row md:items-start">
          <div>
            <div className="flex items-center gap-2.5">
              <LogoMark size={32} />
              <p className="display text-[22px] leading-none tracking-[0.06em]">数字策展平台</p>
            </div>
            <p className="mt-3 pl-[42px] text-[13px] text-ink/45">把资料变成可以走进去的展览。</p>
          </div>
          <div className="flex flex-wrap items-center gap-x-7 gap-y-2 text-[13px] text-ink/55">
            <Link className="transition-colors hover:text-ink" href="/create">创建展览</Link>
            <Link className="transition-colors hover:text-ink" href="/projects">我的展览</Link>
            <Link className="transition-colors hover:text-ink" href="/plaza">广场</Link>
          </div>
        </div>
        <div className="mt-10 border-t border-black/[0.06] pt-5 text-[12px] text-ink/35">
          <span>© 2026 数字策展平台</span>
        </div>
      </div>
    </footer>
  );
}
