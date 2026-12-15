import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "服务状态",
  robots: { index: false, follow: false },
};

export default function SettingsLayout({ children }: { children: React.ReactNode }) {
  return children;
}
