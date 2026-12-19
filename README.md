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

## 构建 Web 展馆（改了 Godot 场馆/代码后）

参观走浏览器端的 Godot Web 构建（`godot/build/web/<venue>/`，由 `scripts/serve_web.py` 在 8130 端口提供，`start.bat` 会自动拉起）。需要本机有 Godot 4.7.2 与导出模板：

```
:: 只重导某一个馆（例：museum）
tools\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path godot --export-release "Web Full Museum" godot\build\web\museum\index.html

:: 或重导全部六馆
python scripts\build_web_packs.py --full
```

产物为 `godot/build/web/<venue>/index.{html,pck,wasm,js}`（不入仓库）。旧的本机 Windows 客户端（`MuseumWalk.exe`）及其构建脚本已移除。

## 团队协作

1. **邀请队友**（仓库所有者操作）：GitHub 仓库页 → `Settings` → `Collaborators` → `Add people`，输入队友的 GitHub 用户名发送邀请。队友接受邀请后即获得读写权限（私有仓库协作者数量不限）。

2. **队友接入**：注册/登录 GitHub，接受邀请，然后克隆仓库并按上方「快速开始」配置 `.env`：

   ```
   git clone https://github.com/ascetic-catfish/shuzicezhan.git
   cd shuzicezhan
   ```

   `.env` 里的 API key 各自填写，**不要**把 key 写进任何被提交的文件。

3. **日常提交**：先开分支再改代码，不要直接往 `main` 推：

   ```
   git switch -c feat/功能名
   git add -A
   git commit -m "说清楚这次改了什么"
   git push -u origin feat/功能名
   ```

   然后在 GitHub 仓库页发起 Pull Request，经确认后合并进 `main`。

4. **同步主线**：每次开工前先 `git pull --rebase origin main`，减少合并冲突。

5. **大文件推送**：单次推送超过 100 MB 时若卡在 "Writing objects 100%" 之后，通常是本机代理扛不住长上传——绕过代理直连或换节点后重试即可。

## 注意事项

- `.env` 含 API 密钥，**永不提交**（已被 .gitignore 排除，只提交 `.env.example`）
- `data/`、`godot/build/`、`godot/.godot/`、`tmp/` 均不入仓库
- 首次 clone 约 250 MB（含场馆贴图、字体、HDRI 等静态资产），请耐心等待
- 推送超大文件若卡在本机代理上，可临时绕过代理直连：
  `env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY git push`
