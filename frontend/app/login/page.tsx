"use client";

import { Suspense, useEffect, useState } from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { ArrowLeft, Loader2, LogIn, UserPlus } from "lucide-react";
import clsx from "clsx";
import { useAuth } from "@/lib/AuthProvider";
import { hallInfo } from "@/lib/halls";
import { LogoMark } from "@/components/Logo";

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

  const hall = hallInfo("gallery");

  return (
    <div className="w-full max-w-[900px] overflow-hidden rounded-[26px] border border-black/[0.07] bg-white/65 shadow-soft backdrop-blur-sm">
      <div className="grid md:grid-cols-[0.92fr_1.08fr]">
        <div className="relative hidden min-h-[520px] overflow-hidden md:block">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={hall.hero} alt="" className="absolute inset-0 h-full w-full object-cover" />
          <div className="absolute inset-0 bg-gradient-to-t from-black/75 via-black/20 to-black/10" />
          <div className="absolute inset-x-0 bottom-0 p-8 text-white">
            <p className="display text-[30px] leading-snug">让收藏，<br />成为可行走的展览。</p>
            <div className="mt-5 flex items-center gap-2.5">
              <LogoMark size={30} tone="light" />
              <span className="display text-[15px] tracking-[0.1em] text-white/85">数字策展平台</span>
            </div>
          </div>
        </div>

        <div className="p-7 sm:p-10">
          <h1 className="display text-[30px] leading-tight">{mode === "login" ? "欢迎回来" : "创建账号"}</h1>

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
                className="field"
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
                className="field"
              />
            </label>

            {error && <p className="rounded-xl bg-red-50 px-4 py-3 text-[12px] text-red-600">{error}</p>}

            <button type="submit" disabled={busy} className="btn-primary w-full !py-3 disabled:opacity-60">
              {busy ? <Loader2 className="animate-spin" size={16} /> : mode === "login" ? <LogIn size={16} /> : <UserPlus size={16} />}
              {mode === "login" ? "登录" : "注册并登录"}
            </button>
          </form>

          <Link href="/" className="mt-6 inline-flex items-center gap-1.5 text-[12px] text-ink/45 transition-colors hover:text-ink">
            <ArrowLeft size={13} /> 暂不登录，返回首页
          </Link>
        </div>
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <main className="flex min-h-[calc(100vh-64px)] items-center justify-center px-5 py-12">
      <Suspense fallback={<Loader2 className="animate-spin text-ink/35" />}>
        <LoginCard />
      </Suspense>
    </main>
  );
}
