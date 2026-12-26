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

test("a paper handoff starts at the exact round and move without changing the selected menu", async t => {
  const browser = await chromium.launch({ executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH });
  t.after(() => browser.close());
  const page = await browser.newPage({ locale: "ja-JP", offline: true, viewport: { width: 320, height: 640 } });
  page.setDefaultTimeout(3500);
  await page.goto(pathToFileURL(resolve(__dirname, "../public/index.html")).href);
  await page.getByLabel("10分", { exact: true }).check();
  await page.locator("#pocket").click();
  const sheet = page.getByRole("dialog");
  const rows = sheet.locator("li");
  assert.equal(await rows.count(), 8);
  await rows.nth(6).getByRole("button").press("Enter");
  assert.match(await sheet.locator("#bookmark").innerText(), /2周目.*デッドバグ/);
  await sheet.getByRole("button", { name: "English" }).click();
  assert.match(await sheet.locator("#bookmark").innerText(), /Round 2.*Dead bug/);
  const saving = page.waitForEvent("download");
  await sheet.locator("#take").click();
  const file = await saving;
  const text = await require("node:fs/promises").readFile(await file.path(), "utf8");
  assert.deepEqual(text.split("\n").filter(x => x.startsWith("[ ]")), [
    "[ ] 2.3 Dead bug · 8 per side",
    "[ ] 2.4 Glute bridge · 12 reps"
  ]);
  assert.equal(await sheet.evaluate(x => x.scrollWidth <= x.clientWidth), true);
  await page.keyboard.press("Escape");
  await page.getByLabel("2分", { exact: true }).check();
  await page.locator("#pocket").click();
  assert.equal(await rows.count(), 2);
  assert.match(await sheet.locator("#bookmark").innerText(), /Round 1.*Knee push-up/);
  await sheet.locator("#closePocket").click();
  await page.getByLabel("10分", { exact: true }).check();
  await page.locator("#pocket").click();
  assert.match(await sheet.locator("#bookmark").innerText(), /Round 2.*Dead bug/);
  await sheet.locator("#restart").click();
  assert.match(await sheet.locator("#bookmark").innerText(), /Round 1.*Push-up/);
  assert.equal(await page.evaluate(() => localStorage.length), 0);
});

test("all sample rounds have English names and targets in the offline pocket list", async t => {
  const browser = await chromium.launch({ executablePath: process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH });
  t.after(() => browser.close());
  const page = await browser.newPage({ locale: "en", offline: true, viewport: { width: 320, height: 600 } });
  await page.goto(pathToFileURL(resolve(__dirname, "../public/index.html")).href);
  assert.match(await page.locator("#focus").textContent(), /Chest and arms/);
  for (const duration of ["2分", "10分", "15分以上"]) {
    await page.getByLabel(duration, { exact: true }).check();
    for (const focus of ["お腹まわり", "胸と腕", "脚と体幹", "全身"]) {
      await page.locator("#focus").selectOption(focus);
      const fits = await page.locator("#focus").evaluate(select => {
        const style = getComputedStyle(select);
        const context = document.createElement("canvas").getContext("2d");
        context.font = style.font;
        const textWidth = context.measureText(select.selectedOptions[0].text).width;
        return textWidth <= select.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
      });
      assert.equal(fits, true, focus);
      await page.locator("#pocket").click();
      const count = await page.locator("#exercises > li").count();
      const total = count * ({ "2分": 1, "10分": 2, "15分以上": 3 })[duration];
      assert.equal(await page.locator("#positions > li").count(), total);
      assert.doesNotMatch(await page.locator("#positions").innerText(), /[ぁ-ヿ一-龠]|undefined/);
      await page.locator("#positions button").last().click();
      assert.match(await page.locator("#bookmark").innerText(), /1 left/);
      assert.equal(await page.locator("#positions .remaining").count(), 1);
      assert.match(await page.locator("#positions button").last().innerText(), /1 left/);
      assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
      await page.locator("#closePocket").click();
    }
  }
});
