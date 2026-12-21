# Museum of Quiet Forms — 三渲二庭院视觉原型

独立文件夹：`D:\szcz-godot\museum_cel`。没有接入、读取或修改当前项目；没有使用任何上传的文物图片或既有美术资源。这里的 `museum` 只是“白盒重做”的展厅场景名。

## 运行
- 用 Godot 4.7.2 打开本目录，主场景 `main.tscn`，渲染器 Forward+。
- 运行后：`Space` 或 `1 / 2 / 3` 切换 Golden Hour / High Noon / Blue Hour。
- 相机有轻微呼吸位移；幡旗、池水和中央轨道雕塑持续缓动。
- `preset.txt` 可填 `0 / 1 / 2` 作为启动光照预设。

## 截图（1440 × 900）
- `screenshots/01_golden_hour.png`
- `screenshots/02_high_noon.png`
- `screenshots/03_blue_hour.png`

## 画面方案
- **风格**：低模 + 三渲二；暖陶土、奶油白、深青、金、珊瑚的有限色板。
- **材质**：`StandardMaterial3D` 的 Toon 漫反射/高光 + Rim；圆形道具额外加反面壳描边（`next_pass` + `cull_front` + `grow`）。
- **程序化几何**：轴测感庭院、陶土墙、金环太阳徽记、轨道雕塑、柱廊与幡旗、镜面水池、陶瓶与光环球展品、几何树、云和远山。所有网格在 `main.gd` 中构建。
- **Shader**：渐变天空、瓷砖地面、日晷地毯、抽象水波、摆动幡旗、UI 暗角/渐变遮罩，全部为内嵌手写 shader。
- **光照**：单方向主光 + 硬/半硬阴影 + 冷色补光 + 环境光 + 轻度 SSAO/Glow；没有实时 GI 和体积雾。
- **UI**：SystemFont（Georgia / Segoe UI）排版，标题、图录号、展签和光照切换提示；无外部字体文件。

## 性能记录（本机实测）
- 硬件：NVIDIA GeForce RTX 4060 Laptop GPU，Vulkan 1.3，Forward+。
- 分辨率：1440 × 900，MSAA 4×，60 FPS 上限与 VSync。
- 结果：60 FPS 稳定；约 599 draw calls；约 163,040 primitives；约 1,020 render objects；284 个节点；静态内存约 72–75 MB；渲染显存约 317 MB。
- 说明：这是桌面端视觉原型。约 600 draw calls 偏高，Web/集显目标需要下一步合批：合并静态网格、减少小装饰的描边 pass、关闭小物件投影、压缩贴图/降低阴影分辨率后重新测。

## 文件
- `main.gd`：环境、灯光、程序化场景、shader、UI 与输入。
- `main.tscn`：只挂载 `main.gd` 的空场景。
- `project.godot`：窗口 1440×900、Forward+、MSAA。
- `preset.txt`：启动光照预设。
- `screenshots/`：三张最终截图。

## 当前范围
- 这是美术方向与渲染样片，不含可玩交互、碰撞、展品内容或音频。
- 展品全部是新的抽象几何形体，与既有文物/展品内容无对应关系。
