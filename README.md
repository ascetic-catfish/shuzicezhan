# 数字策展平台（shuzicezhan）

网页端 AI 策展 + Godot 3D 展厅漫游的一体化数字策展平台。

- **backend/** — FastAPI 后端（SQLite 存储；AI 能力：DeepSeek 展签文案 / 豆包生图 / Tripo 图生 3D，均为云端 API）
- **frontend/** — Next.js 策展工作台（上传 → 识别清单 → 校对 → 策展规划 → 发布进入展厅）
- **godot/** — Godot 4 展厅项目（museum / gallery / tech / campus / modern / chinese 六馆）
- **scripts/** — 一键启动、Godot 构建、展览包导出等脚本
- **data/** — 运行数据（上传文件、生成结果、导出展览包），不入仓库

## 环境要求

- Windows 10/11
- Python 3.11 – 3.14
- Node.js 18+
- Git
- 可选：Godot 4.7 编辑器（仅修改展厅、构建 3D 客户端时需要）

## 快速开始

1. **克隆仓库**

   ```
   git clone https://github.com/ascetic-catfish/shuzicezhan.git
   cd shuzicezhan
   ```

2. **配置 AI 密钥**：复制 `.env.example` 为 `.env`，按需填写

   - `DEEPSEEK_API_KEY`（展签/策展文案）
   - `ARK_API_KEY`（豆包生成图片）
   - `TRIPO_API_KEY`（图生 3D 模型）

   三个 key 都不填也能启动，AI 功能自动进入 mock 模式，不会调用真实服务。

3. **一键启动**：双击 `start.bat`

   首次运行会自动创建 `.venv`、安装后端依赖和前端 `node_modules`，然后启动：

   - 后端 `http://127.0.0.1:8000`
   - 前端 `http://localhost:3000`

   停止运行 `stop.bat`。日志在 `data/backend.err.log`、`data/frontend.err.log`。

## 构建 3D 客户端（改了 Godot 场馆/代码后）

需要本机安装 Godot 4.7.2（控制台版二进制，可用 `-GodotBin` 指定路径）：

```
powershell -ExecutionPolicy Bypass -File scripts\build_godot_windows.ps1 -Import
```

产物为 `godot/build/windows/MuseumWalk.exe`（不入仓库）。

## 注意事项

- `.env` 含 API 密钥，**永不提交**（已被 .gitignore 排除，只提交 `.env.example`）
- `data/`、`godot/build/`、`godot/.godot/`、`tmp/` 均不入仓库
- 首次 clone 约 250 MB（含场馆贴图、字体、HDRI 等静态资产），请耐心等待
- 推送超大文件若卡在本机代理上，可临时绕过代理直连：
  `env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY git push`
