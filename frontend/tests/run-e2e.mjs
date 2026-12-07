import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import process from "node:process";
import { fileURLToPath } from "node:url";

const testDir = path.dirname(fileURLToPath(import.meta.url));
const frontendDir = path.resolve(testDir, "..");
const rootDir = path.resolve(frontendDir, "..");
const backendDir = path.join(rootDir, "backend");
const dataDir = path.join(rootDir, "data");
const venvDir = path.join(rootDir, ".venv");
const venvConfig = fs.readFileSync(path.join(venvDir, "pyvenv.cfg"), "utf8");
const pythonHome = venvConfig.match(/^home\s*=\s*(.+)$/m)?.[1]?.trim();
if (!pythonHome) throw new Error("无法从 .venv/pyvenv.cfg 解析基础 Python 路径");
const python = path.join(pythonHome, process.platform === "win32" ? "python.exe" : "python");
const nextBin = path.join(frontendDir, "node_modules", "next", "dist", "bin", "next");
const playwrightBin = path.join(frontendDir, "node_modules", "playwright", "cli.js");
const children = [];

function start(command, args, cwd, env, stdio = "inherit") {
  const child = spawn(command, args, {
    cwd,
    env,
    stdio,
    windowsHide: true,
  });
  children.push(child);
  return child;
}

function startService(name, command, args, cwd, env) {
  fs.mkdirSync(dataDir, { recursive: true });
  const log = fs.openSync(path.join(dataDir, `e2e-${name}.log`), "w");
  try {
    return start(command, args, cwd, env, ["ignore", log, log]);
  } finally {
    fs.closeSync(log);
  }
}

async function waitFor(url, timeoutMs = 60_000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    try {
      const response = await fetch(url);
      if (response.ok) return;
    } catch {
      // Service is still starting.
    }
    await new Promise((resolve) => setTimeout(resolve, 400));
  }
  throw new Error(`服务未在 ${timeoutMs / 1000} 秒内就绪：${url}`);
}

function stopTree(child) {
  return new Promise((resolve) => {
    if (!child || child.exitCode !== null) {
      resolve();
      return;
    }
    const timer = setTimeout(resolve, 1_500);
    child.once("exit", () => {
      clearTimeout(timer);
      resolve();
    });
    try {
      child.kill("SIGKILL");
    } catch {
      clearTimeout(timer);
      resolve();
    }
  });
}

const pythonPath = [path.join(venvDir, "Lib", "site-packages"), process.env.PYTHONPATH]
  .filter(Boolean)
  .join(path.delimiter);
const env = {
  ...process.env,
  PYTHONPATH: pythonPath,
  AI_MODE: "mock",
  DEEPSEEK_API_KEY: "",
  ARK_API_KEY: "",
  WEB_SEARCH_ENABLED: "false",
  IMAGE_SEARCH_ENABLED: "false",
  TRIPO_API_KEY:
    process.env.RUN_TRIPO_E2E === "1"
      ? process.env.TRIPO_API_KEY || ""
      : "",
  PLAYWRIGHT_SKIP_WEBSERVER: "1",
};

let exitCode = 1;
try {
  startService(
    "backend",
    python,
    ["-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", "8000"],
    backendDir,
    env,
  );
  await waitFor("http://127.0.0.1:8000/api/health");
  startService("frontend", process.execPath, [nextBin, "start", "-p", "3000"], frontendDir, env);
  await waitFor("http://127.0.0.1:3000");

  const args = process.argv.slice(2);
  if (
    process.env.RUN_TRIPO_E2E !== "1"
    && !args.some((arg) => arg === "--grep" || arg.startsWith("--grep="))
  ) {
    args.push("--grep-invert", "Tripo live integration");
  }
  const cli = start(
    process.execPath,
    [playwrightBin, "test", ...args],
    frontendDir,
    env,
    ["inherit", "pipe", "pipe"],
  );
  let completed = false;
  let output = "";
  exitCode = await new Promise((resolve) => {
    const finish = (code) => {
      if (completed) return;
      completed = true;
      resolve(code);
    };
    const inspectOutput = (chunk, stream) => {
      stream.write(chunk);
      output = `${output}${chunk}`.slice(-8_000);
      const summary = output.match(/\b(\d+) (passed|failed)\b/);
      if (!summary) return;
      const failed = /(?:^|\s)([1-9]\d*) failed\b/.test(output);
      setTimeout(() => {
        void stopTree(cli).then(() => finish(failed ? 1 : 0));
      }, 250);
    };
    cli.stdout?.on("data", (chunk) => inspectOutput(chunk, process.stdout));
    cli.stderr?.on("data", (chunk) => inspectOutput(chunk, process.stderr));
    cli.once("exit", (code, signal) => finish(code ?? (signal ? 1 : 0)));
  });
} finally {
  for (const child of [...children].reverse()) {
    await stopTree(child);
  }
}

process.exitCode = exitCode;
