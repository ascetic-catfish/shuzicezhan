import { expect, test } from "@playwright/test";

const API_BASE = "http://127.0.0.1:8000";

/**
 * Auth + plaza end-to-end flow.
 *
 * Covers the browser-facing half of the accounts feature: register through
 * the /login page, see the session in the header, publish one of your own
 * exhibitions to the plaza from /projects, find it on /plaza, open its view
 * page, unpublish again and finally log out.
 */
test("register, publish to plaza and unpublish", async ({ page }) => {
  test.setTimeout(120_000);
  const nickname = `广场测试_${Date.now()}`;
  const title = `公开验收展览_${Date.now()}`;

  // 1. Register through the login page (register tab).
  await page.goto("/login");
  await page.getByRole("button", { name: "注册" }).click();
  await page.getByPlaceholder("给自己起个名字").fill(nickname);
  await page.getByPlaceholder("至少 6 位").fill("hunter22");
  await page.getByRole("button", { name: "注册并登录" }).click();

  // 2. Header reflects the session.
  await expect(page.locator("header")).toContainText(nickname, { timeout: 15_000 });

  // 3. Create an exhibition as the logged-in user (API is faster than the UI).
  const token = await page.evaluate(() => window.localStorage.getItem("dcp_auth_token"));
  expect(token).toBeTruthy();
  const created = await page.request.post(`${API_BASE}/api/exhibitions`, {
    headers: { Authorization: `Bearer ${token}` },
    data: { title, mode: "personal", theme: "e2e", target_audience: "公众", visual_style: "museum", target_exhibit_count: 4 },
  });
  expect(created.status()).toBe(201);
  const exhibition = (await created.json()) as { id: string; owner_id: string | null };
  expect(exhibition.owner_id).toBeTruthy();

  // 4. The owner sees the publish toggle on /projects and flips it on.
  await page.goto("/projects");
  const card = page.locator("article").filter({ hasText: title });
  await expect(card).toBeVisible({ timeout: 15_000 });
  await card.getByRole("button", { name: "公开到广场" }).click();
  await expect(card.getByRole("button", { name: "已公开" })).toBeVisible();

  // 5. The plaza lists it with the owner nickname.
  await page.goto("/plaza");
  const plazaCard = page.locator("article").filter({ hasText: title });
  await expect(plazaCard).toBeVisible({ timeout: 15_000 });
  await expect(plazaCard).toContainText(nickname);

  // 6. The view page opens for a visitor.
  await plazaCard.getByRole("link", { name: "观看展览" }).click();
  await expect(page.locator("h1, .display").filter({ hasText: title }).first()).toBeVisible({ timeout: 15_000 });

  // 7. Unpublish from /projects; the plaza drops it.
  await page.goto("/projects");
  const ownCard = page.locator("article").filter({ hasText: title });
  await expect(ownCard).toBeVisible();
  await ownCard.getByRole("button", { name: "已公开" }).click();
  await expect(ownCard.getByRole("button", { name: "公开到广场" })).toBeVisible();

  await page.goto("/plaza");
  await expect(page.locator("article").filter({ hasText: title })).toHaveCount(0, { timeout: 15_000 });

  // 8. Log out; the header returns to the logged-out state.
  await page.locator("header").getByRole("button", { name: "退出" }).click();
  await expect(page.locator("header").getByRole("link", { name: /登录 \/ 注册/ })).toBeVisible();
});
