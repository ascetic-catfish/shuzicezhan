import { defineConfig } from "@playwright/test";
import fs from "node:fs";
import path from "node:path";

const edgePath = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const pythonPath = path.resolve(__dirname, "../.venv/Scripts/python.exe");
const runTripoLive = process.env.RUN_TRIPO_E2E === "1";

export default defineConfig({
  testDir: "./tests/e2e",
  timeout: 90_000,
  expect: { timeout: 15_000 },
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: [["list"], ["html", { outputFolder: "playwright-report", open: "never" }]],
  use: {
    baseURL: "http://127.0.0.1:3000",
    headless: true,
    trace: "retain-on-failure",
    screenshot: "only-on-failure",
    launchOptions: fs.existsSync(edgePath) ? { executablePath: edgePath } : {},
  },
  webServer: process.env.PLAYWRIGHT_SKIP_WEBSERVER === "1" ? undefined : [
    {
      command: `"${pythonPath}" -m uvicorn app.main:app --host 127.0.0.1 --port 8000`,
      cwd: path.resolve(__dirname, "../backend"),
      env: {
        ...(process.env as Record<string, string>),
        AI_MODE: "mock",
        DEEPSEEK_API_KEY: "",
        ARK_API_KEY: "",
        WEB_SEARCH_ENABLED: "false",
        IMAGE_SEARCH_ENABLED: "false",
        TRIPO_API_KEY: runTripoLive ? process.env.TRIPO_API_KEY || "" : "",
      },
      url: "http://127.0.0.1:8000/api/health",
      reuseExistingServer: false,
      timeout: 60_000,
    },
    {
      command: `"${process.execPath}" node_modules/next/dist/bin/next start -p 3000`,
      cwd: __dirname,
      url: "http://127.0.0.1:3000",
      reuseExistingServer: false,
      timeout: 60_000,
    },
  ],
});
