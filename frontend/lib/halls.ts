import type { RoomStyle } from "./types";

/**
 * Shared catalogue of the six reusable exhibition halls.
 *
 * This module intentionally has no 3D or rendering imports so that marketing
 * pages, the create form, the studio and the Godot handoff page can render hall
 * cards cheaply. The walkable halls themselves are built by the Godot desktop
 * client (godot/venues/<room_style>/).
 */
export interface HallInfo {
  id: RoomStyle;
  name: string;
  short: string;
  english: string;
  tagline: string;
  description: string;
  architecture: string;
  lighting: string;
  display: string;
  keywords: string[];
  colors: {
    wall: string;
    floor: string;
    accent: string;
    glow: string;
  };
  /** Screenshot captured from the real hall; the UI falls back to a gradient. */
  preview: string;
  hero: string;
}

export const HALLS: HallInfo[] = [
  {
    id: "museum",
    name: "博物馆纪实",
    short: "纪实",
    english: "Museum of Memory",
    tagline: "古典柱廊与黄铜画框，像进入一座真正的美术馆。",
    description: "暖色石材、深色木地板、藻井天花与织物展墙，适合文物、收藏与历史叙事。",
    architecture: "古典壁柱 · 藻井天花 · 石质踢脚",
    lighting: "暖色轨道灯 · 展柜聚光 · 柔和天光",
    display: "黄铜画框 · 织物展墙 · 玻璃展柜",
    keywords: ["柱廊", "藻井", "黄铜", "织物展墙"],
    colors: { wall: "#cfc1a9", floor: "#4a382a", accent: "#c98a4b", glow: "#ffd9a0" },
    preview: "/halls/museum.jpg?v=3",
    hero: "/halls/museum-wide.jpg?v=3",
  },
  {
    id: "minimal",
    name: "现代简约",
    short: "简约",
    english: "White Cube",
    tagline: "清水混凝土与留白，让每件展品自己发声。",
    description: "无框白墙、抛光混凝土地面、隐藏式灯槽与悬浮展台，适合当代作品与设计收藏。",
    architecture: "无缝白墙 · 阴影缝 · 悬浮展台",
    lighting: "隐藏灯槽 · 均匀漫射 · 极简轨道",
    display: "无框画板 · 悬浮展台 · 隐藏展签",
    keywords: ["留白", "混凝土", "灯槽", "悬浮"],
    colors: { wall: "#e7e6e1", floor: "#b9b7b0", accent: "#3f5d55", glow: "#ffffff" },
    preview: "/halls/minimal.jpg?v=3",
    hero: "/halls/minimal-wide.jpg?v=3",
  },
  {
    id: "chinese",
    name: "中华传统",
    short: "东方",
    english: "Eastern Courtyard",
    tagline: "木构梁架、月洞门与宫灯，一场东方叙事。",
    description: "深色木地板、朱砂梁柱、棂格屏风与暖黄宫灯，适合传统文化、非遗与东方美学主题。",
    architecture: "木构梁架 · 月洞门 · 棂格屏风",
    lighting: "宫灯暖光 · 灯笼阵列 · 烛色洗墙",
    display: "酸枝画框 · 宣纸展墙 · 木作展台",
    keywords: ["木构", "月洞", "棂格", "宫灯"],
    colors: { wall: "#cbbca3", floor: "#3a241c", accent: "#a63a2a", glow: "#ffb066" },
    preview: "/halls/chinese.jpg?v=3",
    hero: "/halls/chinese-wide.jpg?v=3",
  },
  {
    id: "tech",
    name: "科技沉浸",
    short: "未来",
    english: "Future Immersion",
    tagline: "发光矩阵与全息展台，走进未来的数字殿堂。",
    description: "深空蓝黑空间、发光地缝、环形光带与体积光锥，适合科技、数字艺术与未来主题。",
    architecture: "金属墙板 · 光带矩阵 · 环形天顶",
    lighting: "冷色泛光 · 体积光锥 · 地面导光",
    display: "全息展台 · 发光展签 · 悬浮光环",
    keywords: ["光带", "全息", "沉浸", "深空"],
    colors: { wall: "#0c1520", floor: "#060a10", accent: "#4fe0d4", glow: "#6ff5ff" },
    preview: "/halls/tech.jpg?v=3",
    hero: "/halls/tech-wide.jpg?v=3",
  },
  {
    id: "gallery",
    name: "艺术画廊",
    short: "画廊",
    english: "Skylight Gallery",
    tagline: "高挑天窗、拱形门洞与洗墙天光。",
    description: "纯白高挑空间、橡木地板、天窗格栅与极简画框，适合绘画、摄影与当代艺术。",
    architecture: "高挑天窗 · 拱形门洞 · 洗墙光带",
    lighting: "天光漫射 · 洗墙光 · 精准聚光",
    display: "极简画框 · 白色展墙 · 长凳",
    keywords: ["天窗", "拱门", "橡木", "洗墙光"],
    colors: { wall: "#f4f2ec", floor: "#d6ccbc", accent: "#a5875d", glow: "#fff6e5" },
    preview: "/halls/gallery.jpg?v=3",
    hero: "/halls/gallery-wide.jpg?v=3",
  },
  {
    id: "campus",
    name: "校园文化",
    short: "校园",
    english: "Campus Commons",
    tagline: "砖木拱廊与手写展签，装下共同的校园记忆。",
    description: "浅木地板、暖色砖墙、绿色导视与公告板，适合校园成果、社团与青春记忆展。",
    architecture: "砖木拱廊 · 公告墙 · 木质长凳",
    lighting: "暖白吊灯 · 柔和天光 · 展板灯",
    display: "原木展台 · 手写展签 · 软木板",
    keywords: ["砖木", "公告板", "长凳", "青春"],
    colors: { wall: "#e8e1d0", floor: "#b08355", accent: "#4f8a6b", glow: "#ffe9b8" },
    preview: "/halls/campus.jpg?v=3",
    hero: "/halls/campus-wide.jpg?v=3",
  },
];

export const HALL_MAP: Record<RoomStyle, HallInfo> = HALLS.reduce(
  (accumulator, item) => {
    accumulator[item.id] = item;
    return accumulator;
  },
  {} as Record<RoomStyle, HallInfo>,
);

export function hallInfo(id: RoomStyle | string | null | undefined): HallInfo {
  return (id && HALL_MAP[id as RoomStyle]) || HALL_MAP.museum;
}
