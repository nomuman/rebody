const assert = require("node:assert/strict");
const { resolve } = require("node:path");
const { test } = require("node:test");
const { pathToFileURL } = require("node:url");
const { chromium } = require("playwright");

test("open guides follow the exercise when time or focus changes", async (t) => {
  const browser = await chromium.launch({
    executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH,
  });
  t.after(() => browser.close());
  const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
  await page.goto(pathToFileURL(resolve(__dirname, "../public/index.html")).href);
  const opened = page.locator("#exercises details[open]");
  const names = () => opened.locator("summary span").allTextContents();
  const time = (label) => page.getByLabel(label, { exact: true });
  const focus = page.locator("#focus");
  await page.locator("summary").filter({ hasText: "デッドバグ" }).press("Enter");
  assert.equal(await opened.locator("strong").textContent(), "左右6回");
  const steps = await opened.locator("ol").textContent();

  await time("10分").check();
  assert.deepEqual(await names(), ["デッドバグ"]);
  assert.equal(await opened.locator("strong").textContent(), "左右8回");
  assert.equal(await opened.locator("ol").textContent(), steps);
  await page.locator("summary").filter({ hasText: "リバースランジ" }).click();
  await focus.selectOption("脚と体幹");
  assert.deepEqual(await names(), ["リバースランジ", "デッドバグ"]);

  await time("2分").check();
  assert.deepEqual(await names(), ["デッドバグ"]);
  await focus.selectOption("全身");
  assert.deepEqual(await names(), []);
  await focus.selectOption("お腹まわり");
  assert.deepEqual(await names(), []);
});
