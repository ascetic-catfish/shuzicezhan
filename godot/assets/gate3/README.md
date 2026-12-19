# Gate 3 外部资产

本目录的 PBR 贴图与 HDRI 均来自 [Poly Haven](https://polyhaven.com/)，授权为 [CC0 1.0](https://polyhaven.com/license)。逐文件来源、作者、分辨率、字节数和 SHA256 见 `ASSET_MANIFEST.json`。

贴图按 `materials/<用途>/albedo.jpg|normal.jpg|roughness.jpg|ao.jpg` 组织；HDRI 为 `hdri/evening_museum_courtyard_2k.hdr`。Godot 使用 triplanar 世界空间采样保持墙面/地面 texel density。

例外：`materials/campus_grass/` 是为校园馆制作的无缝草坪 PBR，采用项目自制的可平铺草叶与明暗变化，按 CC0 专用授权发布；生成脚本为 `scripts/generate_campus_grass.py`。它不依赖运行时网络，也不属于 Poly Haven 下载素材。
