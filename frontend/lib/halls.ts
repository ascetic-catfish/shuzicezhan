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
    id: "chinese",
    name: "中华传统",
    short: "东方",
    english: "Moon-Gate Courtyard",
    tagline: "粉墙黛瓦、朱柱青石，门外借一园山水。",
    description: "温白石灰墙、灰褐微水泥、宫墙红墙裙与青石墁地；拆去入口背后的南墙和照壁，改为三间四柱的“山水清音”南牌楼，借中式园林月门、水面与青瓦起翘作远景。",
    architecture: "粉墙黛瓦 · 南牌楼 · 月洞门 · 木构梁架",
    lighting: "天井日光 · 纸灯暖点 · 中性展灯",
    display: "青石展台 · 深木展框 · 手工纸窗",
    keywords: ["粉墙黛瓦", "南牌楼", "青石", "月门借景"],
    colors: { wall: "#ece5d8", floor: "#7f8584", accent: "#7f2e25", glow: "#ffcf9a" },
    preview: "/halls/chinese.jpg?v=13",
    hero: "/halls/chinese-wide.jpg?v=13",
  },
  {
    id: "gallery",
    name: "艺术画廊",
    short: "画廊",
    english: "Chromatic Courts",
    tagline: "温润材质、天光，与可回望的林带。",
    description: "温白石灰泥、灰褐微水泥与少量陶土/松绿重点墙；入口花园、21 米大画廊、色匣、8 米光塔大厅、玻璃光庭与阅读夹层，由真实庭园、黄铜园门与秋色林带收景。",
    architecture: "双天窗大画廊 · 玻璃网格光庭 · 夹层阅读廊 · 西沙龙",
    lighting: "双天窗光池 · 环形吊灯 · 中性轨道展灯",
    display: "画廊专属洞石展台 · 深胡桃木长凳 · 古铜细节",
    keywords: ["微水泥", "洞石", "光庭", "秋季林带"],
    colors: { wall: "#e9e0d2", floor: "#c7b79f", accent: "#3c544b", glow: "#ffd9b0" },
    preview: "/halls/gallery.jpg?v=13",
    hero: "/halls/gallery-wide.jpg?v=13",
  },
  {
    id: "museum",
    name: "博物馆纪实",
    short: "纪实",
    english: "Museum of Memory",
    tagline: "古典柱廊与黄铜画框。",
    description: "暖色石材、深色木地板、藻井天花与织物展墙，适合文物、收藏与历史叙事。",
    architecture: "古典壁柱 · 藻井天花 · 石质踢脚",
    lighting: "暖色轨道灯 · 展柜聚光 · 柔和天光",
    display: "黄铜画框 · 织物展墙 · 玻璃展柜",
    keywords: ["柱廊", "藻井", "黄铜", "织物展墙"],
    colors: { wall: "#cfc1a9", floor: "#4a382a", accent: "#c98a4b", glow: "#ffd9a0" },
    preview: "/halls/museum.jpg?v=13",
    hero: "/halls/museum-wide.jpg?v=13",
  },
  {
    id: "minimal",
    name: "现代简约",
    short: "简约",
    english: "White Cube",
    tagline: "白墙、光影与留白。",
    description: "无框白墙、抛光混凝土地面、隐藏式灯槽与悬浮展台，适合当代作品与设计收藏。",
    architecture: "无缝白墙 · 阴影缝 · 悬浮展台",
    lighting: "隐藏灯槽 · 均匀漫射 · 极简轨道",
    display: "无框画板 · 悬浮展台 · 隐藏展签",
    keywords: ["留白", "混凝土", "灯槽", "悬浮"],
    colors: { wall: "#e7e6e1", floor: "#b9b7b0", accent: "#3f5d55", glow: "#ffffff" },
    preview: "/halls/minimal.jpg?v=13",
    hero: "/halls/minimal-wide.jpg?v=13",
  },
  {
    id: "tech",
    name: "科技沉浸",
    short: "未来",
    english: "Future Immersion",
    tagline: "光带矩阵与沉浸展台。",
    description: "深空蓝黑空间、发光地缝、环形光带与体积光锥，适合科技、数字艺术与未来主题。",
    architecture: "金属墙板 · 光带矩阵 · 环形天顶",
    lighting: "冷色泛光 · 体积光锥 · 地面导光",
    display: "全息展台 · 发光展签 · 悬浮光环",
    keywords: ["光带", "全息", "沉浸", "深空"],
    colors: { wall: "#0c1520", floor: "#060a10", accent: "#4fe0d4", glow: "#6ff5ff" },
    preview: "/halls/tech.jpg?v=13",
    hero: "/halls/tech-wide.jpg?v=13",
  },
  {
    id: "campus",
    name: "中式书院",
    short: "书院",
    english: "Mingde Academy",
    tagline: "白墙黛瓦、明德书院与砚池庭院。",
    description: "白灰粉墙、青砖勒脚、青瓦翘檐与朱漆木构；南门挂“明德书院”木匾，中庭为砚池浅水，北侧原礼堂改为藏书楼阅览大厅。南门外用明亮蓝天和成片概念中式厅堂、高塔与重檐大殿收景。",
    architecture: "江南书院 · 白墙黛瓦 · 木格窗 · 四坡翘檐",
    lighting: "明亮天光 · 暖白阅读灯 · 灯笼点缀",
    display: "深木书架 · 浅木阅览桌 · 纸本展签",
    keywords: ["白墙黛瓦", "书院", "砚池", "藏书楼"],
    colors: { wall: "#e9e3d4", floor: "#9c9a91", accent: "#a82e28", glow: "#ffd9a8" },
    preview: "/halls/campus.jpg?v=13",
    hero: "/halls/campus-wide.jpg?v=13",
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
