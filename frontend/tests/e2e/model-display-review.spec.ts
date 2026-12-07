import { expect, test } from "@playwright/test";

const API_BASE = "http://127.0.0.1:8000";

/**
 * Manual-review capture for AI-repaired inferred models.
 *
 * The walkable WebGL halls were retired in favour of the Godot desktop client;
 * browser-side model inspection now lives in the curation review drawer. The
 * test discovers an exhibition that actually contains 3D exhibits instead of
 * relying on a hard-coded demo id, then verifies each model preview mounts and
 * captures the drawer for visual inspection.
 */
test("capture repaired inferred model display in the review drawer", async ({ page }) => {
  test.setTimeout(180_000);

  type ModelExhibit = { id: string; title: string };
  let target: { exhibitionId: string; exhibits: ModelExhibit[] } | null = null;
  const exhibitions = await (await page.request.get(`${API_BASE}/api/exhibitions`)).json();
  for (const item of exhibitions) {
    const response = await page.request.get(`${API_BASE}/api/exhibitions/${item.id}`);
    if (!response.ok()) continue;
    const detail = await response.json();
    const withModel = (detail.exhibits || []).filter(
      (exhibit: { model: { file_available?: boolean } | null }) => exhibit.model?.file_available,
    );
    if (withModel.length >= 1) {
      target = {
        exhibitionId: detail.id,
        exhibits: withModel.map((exhibit: { id: string; title: string }) => ({ id: exhibit.id, title: exhibit.title })),
      };
      break;
    }
  }
  if (!target) {
    test.skip(true, "no exhibition with available 3D models was found");
    return;
  }

  await page.setViewportSize({ width: 1280, height: 1000 });
  await page.goto(`/create/review/${target.exhibitionId}`);
  await expect(page.getByRole("button", { name: "确认展品，选择展厅" })).toBeVisible();

  for (const [index, exhibit] of target.exhibits.slice(0, 3).entries()) {
    const card = page.locator("article").filter({ hasText: exhibit.title }).first();
    await card.getByRole("button", { name: /查看与编辑/ }).click();
    await expect(page.locator("aside").getByRole("heading", { name: exhibit.title })).toBeVisible();
    await page.getByRole("button", { name: "3D 模型" }).click();

    const canvas = page.locator("aside canvas");
    await expect(canvas).toBeVisible({ timeout: 30_000 });
    await page.waitForTimeout(3_000);

    const box = await canvas.boundingBox();
    if (box) {
      await page.mouse.move(box.x + box.width * 0.5, box.y + box.height * 0.5);
      for (let step = 0; step < 6; step += 1) {
        await page.mouse.wheel(0, 300);
        await page.waitForTimeout(40);
      }
    }
    await page.waitForTimeout(400);
    await page.locator("aside").screenshot({ path: `../data/model-display-review-${index}.png` });
    await page.getByRole("button", { name: "关闭", exact: true }).click();
    await expect(page.getByRole("button", { name: "确认展品，选择展厅" })).toBeVisible();
  }
});