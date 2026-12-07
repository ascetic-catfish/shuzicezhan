import { expect, test, type APIRequestContext, type Page } from "@playwright/test";
import fs from "node:fs";

const API_BASE = "http://127.0.0.1:8000";
const TEST_IMAGE = Buffer.from(
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=",
  "base64",
);
const TEST_DOCUMENT = Buffer.from(
  "这份档案记录了收藏者与玩偶相遇的经过。\n\n第二段说明：所有无法确认的年份都保持未知，不应当被模型改写为事实。",
);

async function exhibitionIdFromUrl(page: Page): Promise<string | null> {
  const match = page.url().match(/\/(?:studio|create\/review|create\/hall|exhibitions)\/([a-f0-9]{32})/);
  return match?.[1] || null;
}

async function getExhibition(request: APIRequestContext, id: string) {
  const response = await request.get(`${API_BASE}/api/exhibitions/${id}`);
  expect(response.ok()).toBeTruthy();
  return response.json();
}

async function getGodotState(request: APIRequestContext, id: string) {
  const response = await request.get(`${API_BASE}/api/exhibitions/${id}/godot`);
  expect(response.ok(), await response.text()).toBeTruthy();
  return response.json();
}

/** Drive the staged backend flow through the API (create → upload → analyze → publish). */
async function createPublishedExhibition(request: APIRequestContext, theme: string, roomStyle: string): Promise<string> {
  const created = await request.post(`${API_BASE}/api/exhibitions`, {
    data: {
      title: "未命名展览",
      mode: "personal",
      theme,
      target_audience: "对个人收藏与生活叙事感兴趣的公众",
      visual_style: roomStyle,
      description: "",
      flow: "staged",
    },
  });
  expect(created.ok(), await created.text()).toBeTruthy();
  const exhibition = await created.json();

  const uploadForm = new FormData();
  uploadForm.append("files", new File([new Uint8Array(TEST_IMAGE)], "甲熊.png", { type: "image/png" }));
  uploadForm.append("files", new File([new Uint8Array(TEST_IMAGE)], "乙熊.png", { type: "image/png" }));
  uploadForm.append("files", new File([TEST_DOCUMENT.toString()], "收藏档案.txt", { type: "text/plain" }));
  const upload = await request.post(`${API_BASE}/api/exhibitions/${exhibition.id}/uploads`, {
    multipart: uploadForm,
  });
  expect(upload.ok(), await upload.text()).toBeTruthy();
  expect((await upload.json()).count).toBe(3);

  const analyze = await request.post(`${API_BASE}/api/exhibitions/${exhibition.id}/analyze`);
  expect(analyze.ok(), await analyze.text()).toBeTruthy();
  const task = await analyze.json();
  await expect
    .poll(
      async () => {
        const response = await request.get(`${API_BASE}/api/tasks/${task.id}`);
        const payload = await response.json();
        return `${payload.status}:${payload.error || ""}`;
      },
      { timeout: 120_000, intervals: [500, 1_000, 2_000] },
    )
    .toMatch(/^succeeded:/);

  const detail = await getExhibition(request, exhibition.id);
  expect(detail.exhibits).toHaveLength(2);
  expect(detail.exhibits.every((item: { images: unknown[] }) => item.images.length > 0)).toBe(true);

  const published = await request.post(`${API_BASE}/api/exhibitions/${exhibition.id}/publish`, {
    data: { room_style: roomStyle },
  });
  expect(published.ok(), await published.text()).toBeTruthy();
  const publishedPayload = await published.json();
  expect(publishedPayload.status).toBe("published");
  expect(publishedPayload.room_style).toBe(roomStyle);
  return exhibition.id as string;
}

test("homepage and settings show real service status", async ({ page }) => {
  await page.goto("/");
  await expect(page.getByRole("heading", { name: /让收藏/ })).toBeVisible();
  await expect(page.getByText("本地服务在线")).toBeVisible();
  await expect(page.getByRole("link", { name: /开始个人策展/ }).first()).toBeVisible();
  await expect(page.getByText(/专业策展|专业模式/)).toHaveCount(0);
  const heroCopy = await page.locator("body").innerText();
  expect(heroCopy).not.toMatch(/第一人称|环视|WebGL/);

  await page.goto("/settings");
  await expect(page.getByText("SQLite 已连接")).toBeVisible();
  await expect(page.getByText(/真实模型|明确标注的模拟模式/)).toBeVisible();
  await expect(page.getByText("联网图片补全", { exact: true })).toBeVisible();
  await expect(page.getByText(/Smithsonian|Europeana/)).toHaveCount(0);
});

test("upload configuration is exposed and shown before selection", async ({ page, request }) => {
  const response = await request.get(`${API_BASE}/api/config`);
  expect(response.ok()).toBeTruthy();
  const config = await response.json();
  expect(config.max_upload_mb).toBeGreaterThanOrEqual(512);
  expect(config.max_batch_upload_mb).toBeGreaterThanOrEqual(2048);
  expect(config.max_files_per_upload).toBeGreaterThanOrEqual(100);
  expect(config.max_model_upload_mb).toBeGreaterThanOrEqual(600);
  expect(config.model_extensions).toContain(".glb");
  expect(config.allowed_extensions).toContain(".doc");

  await page.goto("/create");
  await expect(page.getByText(/单文件不超过 512MB/)).toBeVisible();
  await expect(page.getByText(/单批不超过 2048MB/)).toBeVisible();
  const accept = await page.locator('input[type="file"]').first().getAttribute("accept");
  expect(accept).toContain(".doc");
});

test("create, review, choose a hall and hand the exhibition to the Godot client", async ({ page, request }) => {
  test.setTimeout(240_000);
  let exhibitionId: string | null = null;
  try {
    await page.goto("/create");
    await page.getByLabel(/展览主题/).fill("自动化验收：两只小熊的旅行记忆");
    await page.locator('input[type="file"]').setInputFiles([
      { name: "甲熊.png", mimeType: "image/png", buffer: TEST_IMAGE },
      { name: "乙熊.png", mimeType: "image/png", buffer: TEST_IMAGE },
      { name: "收藏档案.txt", mimeType: "text/plain", buffer: TEST_DOCUMENT },
    ]);
    await page.getByRole("button", { name: /开始策展/ }).click();
    await page.waitForURL(/\/create\/review\/[a-f0-9]{32}/, { timeout: 60_000 });
    exhibitionId = await exhibitionIdFromUrl(page);
    expect(exhibitionId).toBeTruthy();

    const detail = await getExhibition(request, exhibitionId!);
    expect(detail.status).toBe("review_ready");
    expect(detail.flow_version).toBe("staged_v2");
    expect(detail.flow_stage).toBe("review");
    expect(detail.exhibits).toHaveLength(2);
    expect(detail.exhibits.every((item: { images: unknown[] }) => item.images.length > 0)).toBe(true);
    expect(detail.exhibits.every((item: { introduction: string }) => item.introduction.length > 0)).toBe(true);
    const documentAsset = detail.assets.find((item: { asset_type: string }) => item.asset_type === "document");
    expect(documentAsset?.metadata?.extracted_text).toContain("收藏者与玩偶相遇");
    expect(detail.exhibits.some((item: { detailed_description: string }) => item.detailed_description.includes("收藏者与玩偶相遇"))).toBe(true);

    await expect(page.getByRole("button", { name: "确认展品，选择展厅" })).toBeVisible();
    await page.getByRole("button", { name: /查看与编辑/ }).first().click();
    await page.getByRole("button", { name: "概览与介绍" }).click();
    const overview = page.getByLabel("概览");
    await overview.fill("这是自动化验收修改后的概览，用于确认校对页可以编辑并持久化。");
    await page.getByRole("button", { name: "保存修改" }).click();
    await expect(page.getByText("展签文字已保存")).toBeVisible();
    await expect.poll(async () => {
      const fresh = await getExhibition(request, exhibitionId!);
      return fresh.exhibits[0].introduction;
    }).toContain("自动化验收修改后的概览");
    await page.getByRole("button", { name: "关闭", exact: true }).click();

    await page.getByRole("button", { name: "确认展品，选择展厅" }).click();
    await page.waitForURL(/\/create\/hall\/[a-f0-9]{32}/);
    await page.getByRole("button", { name: "选择现代简约展厅" }).click();
    await page.getByRole("button", { name: /发布本次展览/ }).click();
    await page.waitForURL(/\/exhibitions\/[a-f0-9]{32}\/view/, { timeout: 30_000 });

    // The retired three.js hall must not come back: the handoff page has no WebGL surface.
    await expect(page.locator("canvas")).toHaveCount(0);
    await expect(page.getByRole("heading", { name: "Godot 桌面客户端交接" })).toBeVisible();
    await expect(page.getByTestId("exhibit-list-card")).toHaveCount(2);
    await expect(page.getByTestId("exhibit-count")).toContainText("2 件展品");
    await expect(page.getByText("概览", { exact: true })).toHaveCount(2);
    await expect(page.getByText("介绍", { exact: true })).toHaveCount(2);
    await expect(page.getByText(/自动化验收修改后的概览/)).toBeVisible();
    await expect(page.getByText("现代简约").first()).toBeVisible();

    // Export the local Godot bundle, then verify the bundle state is rendered.
    await page.getByRole("button", { name: "导出 Godot 展览包" }).click();
    await expect(page.getByTestId("godot-bundle-path")).toBeVisible({ timeout: 180_000 });
    await expect(page.getByTestId("godot-bundle-media")).toContainText("展品 2 件");
    await expect(page.getByTestId("godot-export-result")).toContainText("导出完成");

    const godotState = await getGodotState(request, exhibitionId!);
    expect(godotState.published).toBe(true);
    expect(godotState.room_style).toBe("minimal");
    expect(godotState.bundle.exists).toBe(true);
    expect(godotState.bundle.exhibit_count).toBe(2);
    expect(godotState.bundle.media.image_count).toBeGreaterThanOrEqual(2);
    expect(typeof godotState.client_ready).toBe("boolean");
    expect(typeof godotState.can_launch).toBe("boolean");

    // The launch action is required to exist but must not actually open a desktop window here.
    await expect(page.getByRole("button", { name: "在 Godot 客户端中打开" })).toBeVisible();

    const published = await getExhibition(request, exhibitionId!);
    expect(published.status).toBe("published");
    expect(published.room_style).toBe("minimal");

    await page.goto(`/studio/${exhibitionId}/exhibits/${published.exhibits[0].id}`);
    await expect(page.getByRole("button", { name: "概览与介绍" })).toBeVisible();
    await expect(page.getByLabel("概览")).toBeVisible();
    await expect(page.getByLabel("介绍")).toBeVisible();
    await expect(page.getByText("历史 / 创作背景")).toHaveCount(0);
    await expect(page.getByText("原始描述 / 用户资料")).toHaveCount(0);
  } finally {
    if (exhibitionId) {
      const cleanup = await request.delete(`${API_BASE}/api/exhibitions/${exhibitionId}`);
      expect(cleanup.ok()).toBeTruthy();
      expect((await cleanup.json()).file_cleanup_errors).toEqual([]);
    }
  }
});

test("published exhibition exposes the Godot handoff contract and page", async ({ page, request }) => {
  test.setTimeout(180_000);

  const statusResponse = await request.get(`${API_BASE}/api/godot/status`);
  expect(statusResponse.ok(), await statusResponse.text()).toBeTruthy();
  const status = await statusResponse.json();
  expect(typeof status.client.executable).toBe("string");
  expect(typeof status.client.exists).toBe("boolean");
  expect(typeof status.templates_version).toBe("string");
  expect(typeof status.project).toBe("string");
  expect(typeof status.bundle_root).toBe("string");
  expect(status.venues).toHaveLength(6);
  for (const venue of status.venues) {
    expect(typeof venue.room_style).toBe("string");
    expect(typeof venue.name).toBe("string");
    expect(venue.anchor_count).toBeGreaterThan(0);
    expect(typeof venue.scene).toBe("string");
  }

  let exhibitionId: string | null = null;
  try {
    // API-only staged flow: create → upload → analyze → publish → GET /godot.
    exhibitionId = await createPublishedExhibition(request, "自动化契约验收：Godot 交接接口", "gallery");

    const godotState = await getGodotState(request, exhibitionId);
    expect(godotState.exhibition_id).toBe(exhibitionId);
    expect(godotState.published).toBe(true);
    expect(godotState.room_style).toBe("gallery");
    expect(typeof godotState.updated_at).toBe("string");
    expect(godotState.updated_at).not.toBeNull();
    expect(godotState.venue.room_style).toBe("gallery");
    expect(typeof godotState.venue.name).toBe("string");
    expect(godotState.venue.name.length).toBeGreaterThan(0);
    expect(godotState.venue.anchor_count).toBeGreaterThan(0);
    expect(typeof godotState.bundle.path).toBe("string");
    expect(typeof godotState.bundle.exists).toBe("boolean");
    expect(typeof godotState.bundle.exhibition_json).toBe("string");
    // Nothing has been exported yet for this fresh exhibition, so the bundle
    // payload fields are null until POST /godot/export runs.
    expect(godotState.bundle.exists).toBe(false);
    expect(godotState.bundle.generated_at).toBeNull();
    expect(godotState.bundle.schema_version).toBeNull();
    expect(godotState.bundle.media).toBeNull();
    expect(godotState.can_export).toBe(true);
    expect(typeof godotState.bundle.stale).toBe("boolean");
    expect(typeof godotState.client_ready).toBe("boolean");
    expect(typeof godotState.can_launch).toBe("boolean");

    await page.goto(`/exhibitions/${exhibitionId}/view`);
    await expect(page.locator("canvas")).toHaveCount(0);
    await expect(page.getByRole("heading", { name: "Godot 桌面客户端交接" })).toBeVisible();
    await expect(page.getByTestId("exhibit-list-card")).toHaveCount(2);
    await expect(page.getByText("艺术画廊").first()).toBeVisible();
    await expect(page.getByRole("button", { name: "导出 Godot 展览包" })).toBeVisible();
    await expect(page.getByRole("button", { name: "在 Godot 客户端中打开" })).toBeVisible();
    await expect(page.getByTestId("exhibition-unpublished")).toHaveCount(0);
  } finally {
    if (exhibitionId) {
      const cleanup = await request.delete(`${API_BASE}/api/exhibitions/${exhibitionId}`);
      expect(cleanup.ok()).toBeTruthy();
      expect((await cleanup.json()).file_cleanup_errors).toEqual([]);
    }
  }
});

test("export from studio and import from projects restores an editable exhibition", async ({ page, request }) => {
  const response = await request.get(`${API_BASE}/api/exhibitions`);
  expect(response.ok()).toBeTruthy();
  const exhibitions = await response.json();
  const sample = exhibitions.find((item: { title: string; exhibit_count: number }) => item.title.includes("毛绒") && item.exhibit_count >= 5);
  test.skip(!sample, "sample exhibition is not available");

  let importedId: string | null = null;
  try {
    await page.goto(`/studio/${sample.id}`);
    const [download] = await Promise.all([
      page.waitForEvent("download"),
      page.getByRole("button", { name: "导出", exact: true }).click(),
    ]);
    expect(download.suggestedFilename()).toContain(".dcp.json");
    const downloadPath = await download.path();
    expect(downloadPath).toBeTruthy();
    const exported = fs.readFileSync(downloadPath!);

    await page.goto("/projects");
    await page.locator('input[type="file"]').setInputFiles({
      name: "还原验收.dcp.json",
      mimeType: "application/json",
      buffer: exported,
    });
    await page.waitForURL(/\/studio\/[a-f0-9]{32}/, { timeout: 30_000 });
    const match = page.url().match(/\/studio\/([a-f0-9]{32})/);
    importedId = match?.[1] || null;
    expect(importedId).toBeTruthy();

    const imported = await getExhibition(request, importedId!);
    expect(imported.exhibits).toHaveLength(sample.exhibit_count);
    expect(imported.assets.length).toBeGreaterThan(0);
    await expect(page.getByRole("heading", { name: imported.title })).toBeVisible();
    await expect(page.getByRole("heading", { name: "布展与排序" })).toBeVisible();
  } finally {
    if (importedId) {
      const cleanup = await request.delete(`${API_BASE}/api/exhibitions/${importedId}`);
      expect(cleanup.ok()).toBeTruthy();
      expect((await cleanup.json()).file_cleanup_errors).toEqual([]);
    }
  }
});