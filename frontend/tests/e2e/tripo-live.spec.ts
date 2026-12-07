import { expect, test, type APIRequestContext, type Page } from "@playwright/test";
import path from "node:path";

const API_BASE = "http://127.0.0.1:8000";
const FIXTURE_DIR = path.resolve(__dirname, "fixtures");
const LIVE_IMAGES = ["fixture-red-cube.png", "fixture-green-bottle.png", "fixture-blue-teapot.png"];

async function getExhibition(request: APIRequestContext, id: string) {
  const response = await request.get(`${API_BASE}/api/exhibitions/${id}`);
  expect(response.ok()).toBeTruthy();
  return response.json();
}

function exhibitionIdFromUrl(page: Page): string | null {
  return page.url().match(/\/create\/review\/([a-f0-9]{32})/)?.[1] || null;
}

test.describe("Tripo live integration", () => {
  test.skip(process.env.RUN_TRIPO_E2E !== "1", "Set RUN_TRIPO_E2E=1 with TRIPO_API_KEY configured in .env.");

  test("three uploaded exhibits generate models and render in the exhibition", async ({ page, request }, testInfo) => {
    test.setTimeout(480_000);
    const images = LIVE_IMAGES.map((name) => path.join(FIXTURE_DIR, name));

    const providers = await request.get(`${API_BASE}/api/providers/status`);
    expect(providers.ok()).toBeTruthy();
    const status = await providers.json();
    expect(status.image_to_3d.configured).toBe(true);
    expect(status.image_to_3d.online).toBe(true);

    let exhibitionId: string | null = null;
    try {
      await page.goto("/create?mode=personal");
      await page.getByLabel(/展览主题/).fill("Tripo 图生 3D 三件展品验收");
      await page.locator('input[type="file"]').setInputFiles(images);
      await page.getByRole("button", { name: /开始策展/ }).click();
      await page.waitForURL(/\/create\/review\/[a-f0-9]{32}/, { timeout: 60_000 });
      exhibitionId = exhibitionIdFromUrl(page);
      expect(exhibitionId).toBeTruthy();

      const detail = await getExhibition(request, exhibitionId!);
      expect(detail.exhibits).toHaveLength(3);
      expect(detail.exhibits.every((item: { cover_asset_id: string | null }) => item.cover_asset_id)).toBe(true);

      for (const exhibit of detail.exhibits) {
        const generated = await request.post(`${API_BASE}/api/exhibits/${exhibit.id}/model/generate`, {
          data: { asset_id: exhibit.cover_asset_id },
          timeout: 360_000,
        });
        expect(generated.ok(), await generated.text()).toBeTruthy();
        const payload = await generated.json();
        expect(payload.exhibit.model.file_available).toBe(true);
        expect(payload.asset.is_ai_reconstruction).toBe(true);
        expect(payload.asset.metadata.valid).toBe(true);
        expect(payload.asset.metadata.service).toBe("tripo-openapi");
      }

      const withModels = await getExhibition(request, exhibitionId!);
      expect(withModels.exhibits.every((item: { model: { file_available: boolean } | null }) => item.model?.file_available)).toBe(true);

      const published = await request.post(`${API_BASE}/api/exhibitions/${exhibitionId}/publish`, {
        data: { room_style: "museum" },
      });
      expect(published.ok(), await published.text()).toBeTruthy();

      // The walkable WebGL hall is retired; the published exhibition opens the
      // Godot handoff page, which must never render a browser 3D surface.
      await page.goto(`/exhibitions/${exhibitionId}/view`);
      await expect(page.locator("canvas")).toHaveCount(0);
      await expect(page.getByRole("heading", { name: "Godot 桌面客户端交接" })).toBeVisible();
      await expect(page.getByTestId("exhibit-list-card")).toHaveCount(3);
      for (const card of await page.getByTestId("exhibit-list-card").all()) {
        await expect(card.getByText("3D 模型")).toBeVisible();
      }

      const godotResponse = await request.get(`${API_BASE}/api/exhibitions/${exhibitionId}/godot`);
      expect(godotResponse.ok(), await godotResponse.text()).toBeTruthy();
      const godotState = await godotResponse.json();
      expect(godotState.published).toBe(true);
      expect(typeof godotState.bundle.media.model_count).toBe("number");

      const screenshot = await page.screenshot({ fullPage: true });
      await testInfo.attach("tripo-generated-model", { body: screenshot, contentType: "image/png" });
      if (process.env.TRIPO_SCREENSHOT) {
        await page.screenshot({ path: path.resolve(process.env.TRIPO_SCREENSHOT), fullPage: true });
      }
    } finally {
      if (exhibitionId) {
        const cleanup = await request.delete(`${API_BASE}/api/exhibitions/${exhibitionId}`);
        expect(cleanup.ok()).toBeTruthy();
        expect((await cleanup.json()).file_cleanup_errors).toEqual([]);
      }
    }
  });
});
