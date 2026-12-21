# 校园文化馆（明德书院）专属素材与许可

2026-12 大改：白墙黛瓦 / 江南书院风格。本目录只服务校园文化馆（`campus`）。材质为 1K JPG（albedo / normal / roughness / ao），全部 CC0。

| 本地套件 | 上游资产 | 用途 | 来源 |
| --- | --- | --- | --- |
| `cp_plaster` | `plastered_wall_04` | 白色粉墙、天花 | https://polyhaven.com/a/plastered_wall_04 |
| `cp_grey_brick` | `brick_wall_08` | 青砖勒脚、墙裙 | https://polyhaven.com/a/brick_wall_08 |
| `cp_roof_tile` | `grey_roof_01` | 青灰瓦翘檐屋面与墙帽 | https://polyhaven.com/a/grey_roof_01 |
| `cp_stone_paving` | `large_grey_tiles` | 前院青石板、中央步道 | https://polyhaven.com/a/large_grey_tiles |
| `cp_floor_tile` | `grey_tiles` | 室内灰砖地 | https://polyhaven.com/a/grey_tiles |
| `cp_dark_wood` | `dark_planks` | 深木梁柱、门框、窗棂、栏杆 | https://polyhaven.com/a/dark_planks |
| `cp_light_wood` | `hinoki_planks` | 阅览桌、书架、书椅、展台 | https://polyhaven.com/a/hinoki_planks |
| `cp_limestone` | `white_sandstone_blocks_02` | 灰石台明、门槛、石灯、柱础 | https://polyhaven.com/a/white_sandstone_blocks_02 |
| `cp_grass` | `grass_ground` | 门前草坪、黄杨球贴图 | https://polyhaven.com/a/grass_ground |
| `cp_soil` | `grass_path_2` | 花池土壤 | https://polyhaven.com/a/grass_path_2 |
| `cp_paper` | `Paper001` | 木格窗纸、公告纸 | https://ambientcg.com/view?id=Paper001 |

天空 HDRI：`res://assets/gate3/hdri/kloofendal_48d_partly_cloudy_puresky_2k.hdr` ← `kloofendal_48d_partly_cloudy_puresky`（https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky，CC0）。按“明亮天空”验收意见从 gate3 共享亮天空套件引用，只提供蓝天、白云与环境光；原 `xiequ_yuan` 阴沉园林 HDRI 已撤掉。

远景：南门外成片的概念中式建筑群由 `_build_distant_academy()` 与 `_far_hall()` / `_far_pagoda()` 用本项目材质和 `_cp_chinese_roof()` 在现场搭建，无外部贴图；包括中轴重檐大殿、三座塔、南向四排厅堂和东/西/北三侧展厅，共五十余栋/座。全部属于静态绘景，在安全范围外，无内部结构、无碰撞、关闭阴影；大面积地面用压暗的青灰石墁地。

程序化生成、没有外部来源的几何与贴图：

- 屋面：`_cp_chinese_roof()` 生成的凹曲四坡翘檐瓦顶 + 正脊/脊兽/檐枋；
- 庭院：砚池石沿、荷叶片、石灯笼；
- 门楼：朱柱、木额枋、灯笼；
- 图书馆书架、书脊、阅览桌椅、绿罩台灯；
- 南门外远景概念中式建筑群（重檐大殿、三塔、各排厅堂、后殿）、台基、压暗石墁地与中轴石径；
- 黄杨球/绿篱（用 `cp_grass` 贴图做球体，不用叶卡）。

下载记录：`tmp/campus-rewrite/fetch_jiangnan_assets.py`、`tmp/campus-rewrite/jiangnan_asset_sources.json`。
