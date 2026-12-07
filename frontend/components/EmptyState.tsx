import Link from "next/link";
import { ArrowRight, Plus } from "lucide-react";

export default function EmptyState({ title, description }: { title: string; description: string }) {
  return (
    <div className="rounded-[28px] border border-dashed border-black/15 bg-white/30 px-6 py-16 text-center">
      <div className="mx-auto mb-5 flex h-14 w-14 items-center justify-center rounded-full border border-black/10 bg-white/60">
        <Plus size={20} className="text-ink/35" />
      </div>
      <h3 className="display text-2xl">{title}</h3>
      <p className="mx-auto mt-2 max-w-md text-sm leading-7 text-ink/50">{description}</p>
      <Link href="/create" className="btn-primary mt-7">
        创建第一场展览 <ArrowRight size={15} />
      </Link>
    </div>
  );
}
