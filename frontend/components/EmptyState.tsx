import Link from "next/link";
import { ArrowRight, Plus } from "lucide-react";

export default function EmptyState({ title, description }: { title: string; description?: string }) {
  return (
    <div className="rounded-[22px] border border-dashed border-black/12 bg-white/30 px-6 py-16 text-center">
      <div className="mx-auto mb-4 flex h-12 w-12 items-center justify-center rounded-full border border-black/10 bg-white/60">
        <Plus size={19} className="text-ink/35" />
      </div>
      <h3 className="display text-[24px]">{title}</h3>
      {description && <p className="mx-auto mt-2 max-w-sm text-[13px] leading-6 text-ink/45">{description}</p>}
      <Link href="/create" className="btn-primary mt-6">
        新建展览 <ArrowRight size={15} />
      </Link>
    </div>
  );
}
