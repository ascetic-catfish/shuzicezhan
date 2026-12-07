"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import { Menu, Plus, X } from "lucide-react";
import clsx from "clsx";

const links = [
  { href: "/", label: "首页" },
  { href: "/projects", label: "我的展览" },
  { href: "/create", label: "创建展览" },
  { href: "/settings", label: "系统状态" },
];

export default function Header() {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);
  if (pathname?.includes("/view")) return null;

  return (
    <header className="sticky top-0 z-50 border-b border-black/[0.06] bg-paper/80 backdrop-blur-xl">
      <div className="mx-auto flex h-[72px] max-w-[1280px] items-center justify-between px-5 md:px-8">
        <Link href="/" className="group flex items-center gap-3" onClick={() => setOpen(false)}>
          <span className="relative flex h-9 w-9 items-center justify-center rounded-full bg-ink text-paper transition-transform group-hover:rotate-6">
            <span className="display text-[17px] leading-none">D</span>
            <span className="absolute -right-0.5 -top-0.5 h-2.5 w-2.5 rounded-full bg-bronze" />
          </span>
          <span className="leading-tight">
            <span className="block text-[15px] font-semibold tracking-wide">数字策展平台</span>
            <span className="block text-[9px] uppercase tracking-[0.24em] text-ink/40">Digital Curation</span>
          </span>
        </Link>

        <nav className="hidden items-center gap-1 md:flex">
          {links.map((link) => {
            const active = link.href === "/" ? pathname === "/" : pathname?.startsWith(link.href);
            return (
              <Link
                key={link.href}
                href={link.href}
                className={clsx(
                  "rounded-full px-4 py-2 text-[13px] transition-colors",
                  active ? "bg-black/[0.06] font-medium text-ink" : "text-ink/55 hover:bg-black/[0.04] hover:text-ink",
                )}
              >
                {link.label}
              </Link>
            );
          })}
        </nav>

        <div className="flex items-center gap-2">
          <Link href="/create" className="btn-primary hidden !px-5 !py-2.5 md:inline-flex">
            <Plus size={15} /> 开始策展
          </Link>
          <button
            className="flex h-10 w-10 items-center justify-center rounded-full border border-black/10 md:hidden"
            onClick={() => setOpen((value) => !value)}
            aria-label="打开导航"
          >
            {open ? <X size={18} /> : <Menu size={18} />}
          </button>
        </div>
      </div>
      {open && (
        <div className="border-t border-black/[0.06] bg-paper px-5 pb-5 pt-3 md:hidden">
          {links.map((link) => (
            <Link
              key={link.href}
              href={link.href}
              onClick={() => setOpen(false)}
              className="block rounded-xl px-3 py-3 text-sm text-ink/70 hover:bg-black/[0.04]"
            >
              {link.label}
            </Link>
          ))}
          <Link href="/create" onClick={() => setOpen(false)} className="btn-primary mt-2 w-full">
            <Plus size={15} /> 开始策展
          </Link>
        </div>
      )}
    </header>
  );
}
