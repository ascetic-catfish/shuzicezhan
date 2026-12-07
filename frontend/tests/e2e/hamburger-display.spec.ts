import { expect, test } from "@playwright/test";

const API_BASE = "http://127.0.0.1:8000";

/**
 * Visual smoke test for the repaired GLB display.
 *
 * The walkable WebGL halls were retired in favour of the Godot desktop client,
 * so the only browser 3D surface left in the product is the single-model
 * preview on the curation review page. This test opens `/create/review/{id}`,
 * opens an exhibit that actually has a model, switches to the "3D 模型" tab and
 * verifies the preview mounts, can be reset and does not throw page errors.
 */
test("review drawer opens a mounted 3D model preview", async ({ page }) => {
  test.setTimeout(120_000);

  type ModelExhibit = { id: string; title: string };
  let target: { exhibitionId: string; exhibit: ModelExhibit } | null = null;
  const exhibitions = await (await page.request.get(`${API_BASE}/api/exhibitions`)).json();
  for (const item of exhibitions) {
    const response = await page.request.get(`${API_BASE}/api/exhibitions/${item.id}`);
    if (!response.ok()) continue;
    const detail = await response.json();
    const exhibit = (detail.exhibits || []).find(
      (candidate: { model: { file_available?: boolean } | null }) => candidate.model?.file_available,
    );
    if (exhibit) {
      target = { exhibitionId: detail.id, exhibit: { id: exhibit.id, title: exhibit.title } };
      break;
    }
  }
  test.skip(!target, "no exhibition with an available 3D model was found");

  const pageErrors: string[] = [];
  page.on("pageerror", (error) => pageErrors.push(String(error)));

  await page.setViewportSize({ width: 1280, height: 1000 });
  await page.goto(`/create/review/${target!.exhibitionId}`);
  await expect(page.getByRole("button", { name: "确认展品，选择展厅" })).toBeVisible();

  const card = page.locator("article").filter({ hasText: target!.exhibit.title }).first();
  await card.getByRole("button", { name: /查看与编辑/ }).click();
  await expect(page.locator("aside").getByRole("heading", { name: target!.exhibit.title })).toBeVisible();
  await page.getByRole("button", { name: "3D 模型" }).click();

  const modelCanvas = page.locator("aside canvas");
  await expect(modelCanvas).toBeVisible({ timeout: 30_000 });
  await page.waitForTimeout(2_500);

  const resetButton = page.getByRole("button", { name: "复位视角" });
  await expect(resetButton).toBeVisible();
  await resetButton.click();
  await page.waitForTimeout(600);
  await expect(modelCanvas).toBeVisible();

  await page.locator("aside").screenshot({ path: "../data/hamburger-review-model.png" });
  expect(pageErrors).toEqual([]);
});