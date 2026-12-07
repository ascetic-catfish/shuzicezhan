"use client";

import { Suspense, useEffect, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { Loader2, LogIn, UserPlus } from "lucide-react";
import clsx from "clsx";
import { useAuth } from "@/lib/AuthProvider";

function LoginCard() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const { user, ready, login, register } = useAuth();
  const [mode, setMode] = useState<"login" | "register">("login");
  const [nickname, setNickname] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const next = searchParams.get("next") || "/";

  useEffect(() => {
    if (ready && user) router.replace(next);
  }, [ready, user, next, router]);

  async function submit(event: React.FormEvent) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      if (mode === "login") await login(nickname, password);
      else await register(nickname, password);
      router.replace(next);
    } catch (err) {
      setError(err instanceof Error ? err.message : "操作失败，请重试");
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="w-full max-w-[420px]">
      <div className="rounded-[28px] border border-black/[0.07] bg-white/70 p-8 shadow-soft">
        <p className="text-[10px] uppercase tracking-[0.24em] text-bronze">Account</p>
        <h1 className="display mt-2 text-[30px] leading-tight">{mode === "login" ? "欢迎回来" : "创建账号"}</h1>
        <p className="mt-2 text-[13px] leading-6 text-ink/50">
          登录后可以把自己的展览公开到广场，让其他观众也能参观。
        </p>

        <div className="mt-6 grid grid-cols-2 gap-1 rounded-full bg-black/[0.05] p-1">
          {(["login", "register"] as const).map((value) => (
            <button
              key={value}
              onClick={() => {
                setMode(value);
                setError(null);
              }}
              className={clsx(
                "rounded-full px-4 py-2 text-[13px] transition-colors",
                mode === value ? "bg-white font-medium text-ink shadow-sm" : "text-ink/50 hover:text-ink",
              )}
            >
              {value === "login" ? "登录" : "注册"}
            </button>
          ))}
        </div>

        <form onSubmit={submit} className="mt-6 space-y-4">
          <label className="block">
            <span className="mb-1.5 block text-[12px] text-ink/55">昵称</span>
            <input
              value={nickname}
              onChange={(event) => setNickname(event.target.value)}
              maxLength={40}
              required
              placeholder="给自己起个名字"
              className="w-full rounded-xl border border-black/10 bg-white px-4 py-3 text-sm outline-none transition-colors focus:border-bronze/60"
            />
          </label>
          <label className="block">
            <span className="mb-1.5 block text-[12px] text-ink/55">密码</span>
            <input
              type="password"
              value={password}
              onChange={(event) => setPassword(event.target.value)}
              minLength={6}
              maxLength={128}
              required
              placeholder={mode === "register" ? "至少 6 位" : "输入密码"}
              className="w-full rounded-xl border border-black/10 bg-white px-4 py-3 text-sm outline-none transition-colors focus:border-bronze/60"
            />
          </label>

          {error && <p className="rounded-xl bg-red-50 px-4 py-3 text-[12px] text-red-600">{error}</p>}

          <button type="submit" disabled={busy} className="btn-primary w-full !py-3 disabled:opacity-60">
            {busy ? <Loader2 className="animate-spin" size={16} /> : mode === "login" ? <LogIn size={16} /> : <UserPlus size={16} />}
            {mode === "login" ? "登录" : "注册并登录"}
          </button>
        </form>

        <p className="mt-5 text-center text-[11px] text-ink/35">
          不登录也可以继续策展，登录只为使用广场。<Link href="/" className="underline hover:text-ink/60">先逛逛首页</Link>
        </p>
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <main className="flex min-h-[calc(100vh-72px)] items-center justify-center px-5 py-12">
      <Suspense fallback={<Loader2 className="animate-spin text-ink/35" />}>
        <LoginCard />
      </Suspense>
    </main>
  );
}
