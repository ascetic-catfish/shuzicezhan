"use client";

import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import { api } from "@/lib/api";
import { clearSession, getToken, getUser, setSession, subscribeAuth, type AuthUser } from "@/lib/auth";

interface AuthContextValue {
  user: AuthUser | null;
  ready: boolean;
  login: (nickname: string, password: string) => Promise<void>;
  register: (nickname: string, password: string) => Promise<void>;
  logout: () => void;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<AuthUser | null>(null);
  const [ready, setReady] = useState(false);

  useEffect(() => {
    setUser(getUser());
    setReady(true);
    return subscribeAuth(() => setUser(getUser()));
  }, []);

  const login = useCallback(async (nickname: string, password: string) => {
    const session = await api.authLogin(nickname, password);
    setSession(session.access_token, session.user);
    setUser(session.user);
  }, []);

  const register = useCallback(async (nickname: string, password: string) => {
    const session = await api.authRegister(nickname, password);
    setSession(session.access_token, session.user);
    setUser(session.user);
  }, []);

  const logout = useCallback(() => {
    clearSession();
    setUser(null);
  }, []);

  const value = useMemo<AuthContextValue>(
    () => ({ user, ready, login, register, logout }),
    [user, ready, login, register, logout],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext);
  if (!context) throw new Error("useAuth 必须在 AuthProvider 内使用");
  return context;
}

export function isAuthenticated(): boolean {
  return Boolean(getToken());
}
