"""Replace the desktop-client handoff panel on the exhibition view page with a
single web-tour entry. Idempotent: running it twice changes nothing.
"""

from __future__ import annotations

from pathlib import Path

PAGE = Path(r"D:\szcz-godot\frontend\app\exhibitions\[id]\view\page.tsx")

NEW_PANEL = '''            <section
              className="overflow-hidden rounded-[24px] bg-[#1b1713] p-5 text-paper shadow-soft md:p-6"
              aria-label="网页参观"
              data-testid="web-tour-panel"
            >
              <div className="flex items-start justify-between gap-3">
                <h2 className="display text-[24px] leading-tight">网页参观</h2>
                <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-white/[0.08] text-white/70">
                  <MonitorPlay size={16} />
                </span>
              </div>
              <p className="mt-2 text-[12px] leading-6 text-white/45">
                用浏览器直接走进展厅：第一人称行走、馆内小地图、展品清单与 AI 讲解员都在，和桌面端同一套场馆与展品数据，不需要安装任何客户端。
              </p>

              <Link
                href={`/exhibitions/${exhibition.id}/tour`}
                className="btn-primary mt-5 w-full !bg-paper !py-3 !text-ink hover:!bg-white"
                data-testid="web-tour-panel-entry"
              >
                <Play size={15} /> 开始参观
              </Link>
              {!published && (
                <p className="mt-2 text-center text-[11px] leading-5 text-white/40">
                  展览尚未发布：现在可以自己进去看，发布后观众也能通过链接进入。
                </p>
              )}

              <div className="mt-5 rounded-2xl bg-white/[0.05] p-4">
                <p className="flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>展厅</span>
                  <span className="text-white/70">{venueName}</span>
                </p>
                <p className="mt-1.5 flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>展品</span>
                  <span className="text-white/70">{exhibits.length} 件 · {modelCount} 件 3D 模型</span>
                </p>
                <p className="mt-1.5 flex items-center justify-between gap-2 text-[12px] text-white/45">
                  <span>图片</span>
                  <span className="text-white/70">{imageCount} 张</span>
                </p>
                <p className="mt-3 rounded-xl bg-white/[0.04] px-3 py-2 text-[11px] leading-5 text-white/40">
                  进馆后按 F 呼叫讲解员，点击展品查看展签；左上角随时退出回到这页。
                </p>
              </div>
            </section>'''


def main() -> None:
    text = PAGE.read_text(encoding="utf-8")
    if 'data-testid="web-tour-panel"' in text:
        print("already converted")
        return

    marker = 'aria-label="Godot 桌面客户端交接"'
    if marker not in text:
        raise SystemExit("desktop panel marker not found")
    anchor = text.index(marker)
    start = text.rindex("            <section", 0, anchor)
    end = text.index("\n            </section>", anchor) + len("\n            </section>")
    text = text[:start] + NEW_PANEL + text[end:]

    text = text.replace(
        '{anchorCount !== null ? `${anchorCount} 个展陈位` : "Godot 场馆"}',
        '{`${exhibits.length} 件展品`}',
    )
    godot_venue_block = """                {godotVenueName && godotVenueName !== hall.name && (
                  <p className="mt-1.5 break-all text-[11px] text-ink/35">场馆：{godotVenueName}</p>
                )}
"""
    text = text.replace(godot_venue_block, "")

    PAGE.write_text(text, encoding="utf-8")
    print("converted")


if __name__ == "__main__":
    main()