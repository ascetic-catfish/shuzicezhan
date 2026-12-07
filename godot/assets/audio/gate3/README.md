# Gate3「博物馆纪实」音频资产（CC0-1.0）

> 本目录全部音频由本项目脚本 [`scripts/generate_gate3_audio.py`](../../../scripts/generate_gate3_audio.py)
> 用 numpy + Python 标准库 `wave` **程序化合成**，不含任何第三方采样、录音、采样库、音乐或人声，
> 生成过程不联网。生成参数（seed / 采样率 / 时长 / 目标电平）与实测指标见 `MANIFEST.json`；
> 权利声明见 `LICENSE_CC0.txt`（CC0-1.0 公共领域贡献，可商用）。

## 1. 文件清单与实测指标

| 文件 | 用途 | 通道 | 时长 | 峰值 (dBFS) | RMS (dBFS) | seed |
|---|---|---|---|---|---|---|
| `ambient_museum_loop.wav` | 馆内常驻底噪，无缝循环 | 2 (stereo) | 40.000 s | -6.70 | -26.00 | 20260714 |
| `footstep_stone_01.wav` | 石质地面脚步 轻跟落地 + 短摩擦，中等明亮 | 1 (mono) | 0.280 s | -4.00 | -20.47 | 20260715 |
| `footstep_stone_02.wav` | 石质地面脚步 前掌轻触，干燥明亮，摩擦短 | 1 (mono) | 0.240 s | -5.50 | -21.03 | 20260716 |
| `footstep_stone_03.wav` | 石质地面脚步 脚跟 + 前掌双接触，中等摩擦 | 1 (mono) | 0.320 s | -3.20 | -19.65 | 20260717 |
| `footstep_stone_04.wav` | 石质地面脚步 沉闷、厚底、低频重 | 1 (mono) | 0.260 s | -6.40 | -22.78 | 20260718 |
| `footstep_stone_05.wav` | 石质地面脚步 急促轻快，高频颗粒感强 | 1 (mono) | 0.230 s | -4.80 | -19.63 | 20260719 |
| `footstep_stone_06.wav` | 石质地面脚步 轻扫摩擦为主，最柔和 | 1 (mono) | 0.340 s | -7.10 | -23.27 | 20260720 |

- 总大小：7840628 字节；全部为 48 kHz / 16-bit PCM RIFF/WAVE。
- 生成时间与校验：以本文件系统时间戳为准；每个文件 sha256 见 `MANIFEST.json`。

## 2. 用途

- **`ambient_museum_loop.wav`**：展厅常驻室内底噪（loop）。安静、温暖、真实的室内 room tone：
  低频 HVAC/空气流动（50 Hz 基频及谐波、极低电平）、极轻的宽带空气噪声、偶发远处低频建筑声
  （0.22 s 撞击 @ 11.7 s，带石厅混响尾）与两条远处建筑吱声。**不含**音乐、人声、明显可识别的
  室外街道声；音量低，不抢展签阅读与交互反馈。
- **`footstep_stone_01.wav` … `footstep_stone_06.wav`**：石质地面鞋底轻触 + 摩擦的 6 条差异样本
  （时长 0.23–0.34 s）。六条在音高/明亮度/摩擦量/时长/峰值上均不同，实测两两最大归一化相关仅
  0.29，可随机轮播避免重复感。单声道便于
  `AudioStreamPlayer3D` 做位置衰减与声像（立体声脚步会破坏 3D 定位）。

## 3. 循环方式（ambient）

- **构造方式：频域周期化合成，无交叉淡化。** 所有噪声床在 40 s 循环周期内以随机相位直接 IFFT
  （天然周期），低频正弦与慢速 LFO 均取整圈数；远处建筑事件及其混响尾按环绕（wrap）方式写入，
  等价于把事件按循环长度做周期延拓。因此整段在**样本级严格周期**，接缝不是“拼”出来的。
- **实测接缝数据：**
  - 首尾样本差 = **86.00 LSB**（-51.6 dBFS）；
  - 相邻样本差中位数 94.00 LSB、99.9% 分位
    462.00 LSB、最大值 750.00 LSB
    （首尾差远小于正常相邻样本跳变，接缝不可闻）；
  - 跨接缝 20 ms 窗 RMS = -28.61 dBFS，全曲 10 ms 窗 RMS 中位数
    -27.15 dBFS，差 **-1.46 dB**（无能量跳变）。
- **引擎侧建议：** Godot 4 导入该 WAV 时设置 Loop Mode = **Forward**（循环点采样级精确，
  不需要 engine 端交叉淡化）；本资产未修改任何 Godot 代码/场景，接入由 Godot 任务负责。

## 4. 格式与响度

- 采样率 **48000 Hz**，位深 **16-bit**，容器 RIFF/WAVE，PCM。
- ambient：**stereo**，40.000 s，**RMS -26.00 dBFS**（目标 -28 ~ -24），
  **峰值 -6.70 dBFS**（≤ -6 dBFS 上限，保留 ≥ 6 dB 余量）。
  左右声道 RMS 失衡 0.14 dB，L/R 相关 0.805
  （低频同相、空气感声部去相关）。
  频段能量：20–60 Hz -30.9 dBFS、60–250 Hz -29.0 dBFS、
  250–1000 Hz -37.7 dBFS、1–4 kHz -48.9 dBFS、
  4–12 kHz -51.0 dBFS（低频为主、高频极轻）。
- footsteps：**mono**，0.23–0.34 s，峰值 -7.1 ~ -3.2 dBFS（各文件见上表），无削波；
  首尾样本强制为 0，结尾快速衰减（最后 5 ms RMS 均 ≤ -55 dBFS，详见 MANIFEST）。
  频谱重心范围 2676–3952 Hz。
- 建议混音（仅供参考，最终以场景试听为准）：ambient 总线约 -18 ~ -22 dB，单次脚步约 -8 ~ -12 dB，
  相对 0 dBFS 主总线；环境音需明显低于展签/交互反馈音。

## 5. 生成 / 复现 / 验证

```powershell
# 重新生成全部音频 + MANIFEST.json + README.md + LICENSE_CC0.txt（约 10 s）
D:\szcz\.venv\Scripts\python.exe scripts\generate_gate3_audio.py

# 只验收已写盘文件（格式/时长/电平/循环接缝/sha256/文档），失败退出码 2
D:\szcz\.venv\Scripts\python.exe scripts\generate_gate3_audio.py --verify-only
```

- 依赖：numpy（其余为 Python 标准库），不联网、不读取第三方素材。
- 可复现性：固定 seed，同一 numpy 版本重复运行生成字节级一致的 WAV
  （`--verify-only` 会比对 MANIFEST 中的 sha256）。
- 六条脚步的零延迟两两归一化互相关（依次为 1-2,1-3,…,5-6）：-0.05 +0.18 -0.13 +0.09 -0.06 -0.18 +0.07 -0.02 +0.03 +0.03 +0.10 +0.07 -0.29 -0.01 -0.03
  （最大 0.29，说明六条并非同一素材的音量变体）。
- 频谱重心：`footstep_stone_01.wav` 3193 Hz; `footstep_stone_02.wav` 2676 Hz; `footstep_stone_03.wav` 3482 Hz; `footstep_stone_04.wav` 3578 Hz; `footstep_stone_05.wav` 3113 Hz; `footstep_stone_06.wav` 3952 Hz。

## 6. 许可

本目录音频为**程序化合成作品**，由本项目依 **CC0 1.0 Universal**
（<https://creativecommons.org/publicdomain/zero/1.0/>）贡献至公共领域（CC0-dedicated）：
可复制、修改、分发、商业使用，无需署名（署名欢迎但非必需）。详见 `LICENSE_CC0.txt`。

## 7. 验收边界（诚实声明）

- 已做：数值验收（采样率/位深/通道/时长/峰值/RMS/削波/循环首尾差/接缝窗能量/结尾衰减/
  两两相关），全部由脚本从磁盘读回 WAV 后计算，数字见 `MANIFEST.json` 与生成命令输出。
- **未做**：人耳主观听感验收（本任务在无监听环境下执行，不写“已听感验收”）；Godot 运行时
  音频播放/循环接入验收（由 Godot 代码任务负责，本任务未修改任何 Godot 代码或场景）。
- 程序化合成声音不等同于真实馆内录音；“博物馆纪实”指用途与风格定位，不是实录采样。
