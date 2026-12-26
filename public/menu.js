const picker = document.querySelector("#picker");
const focusArea = document.querySelector("#focus");
const template = document.querySelector("#move");
const exercises = document.querySelector("#exercises");

function exerciseRow([exercise, target], expanded) {
  const row = template.content.firstElementChild.cloneNode(true);
  const guide = exerciseGuides[exercise];
  row.querySelector("details").open = expanded.has(exercise);
  row.querySelector("span").textContent = exercise;
  row.querySelector("strong").textContent = target;
  const steps = row.querySelector("ol");
  for (const step of guide.steps) {
    const line = document.createElement("li");
    line.textContent = step;
    steps.append(line);
  }
  row.querySelector("p").textContent = guide.tip;
  return row;
}

let shown;
function showMenu() {
  const duration = picker.querySelector("input:checked").value;
  const menu = menuExamples.find(
    (item) => item.duration === duration && item.focus === focusArea.value,
  );
  if (menu === shown) return;
  shown = menu;
  document.querySelector("#choice").textContent = menu.focus;
  document.querySelector("#route").textContent = `${menu.exercises.length}種目を${menu.rounds}周`;
  const expanded = new Set(
    Array.from(exercises.querySelectorAll("details[open] summary span"), (name) => name.textContent),
  );
  exercises.replaceChildren(...menu.exercises.map((item) => exerciseRow(item, expanded)));
}

showMenu();
picker.hidden = false;
picker.addEventListener("change", showMenu);
window.addEventListener("pageshow", showMenu);

// Keep a place in each sample without saving a workout or marking earlier moves as done.
const pocket = document.querySelector("#pocket");
const sheet = document.querySelector("#sheet");
const positions = document.querySelector("#positions");
const bookmarks = new Map();
const english = {
  "お腹まわり": "Core", "胸と腕": "Chest and arms", "脚と体幹": "Legs and core", "全身": "Full body",
  "2分": "2 min", "10分": "10 min", "15分以上": "15+ min",
  "ひざつきプッシュアップ": "Knee push-up", "プッシュアップ": "Push-up",
  "デッドバグ": "Dead bug", "スクワット": "Squat", "リバースランジ": "Reverse lunge",
  "サイドプランク": "Side plank", "パイクプッシュアップ": "Pike push-up",
  "ヒップリフト": "Glute bridge", "手幅せまめプッシュアップ": "Close-grip push-up",
};
let en = navigator.language.startsWith("en");

function translated(target) {
  if (!en) return target;
  return target.replace(/^左右([0-9]+)秒$/, "$1 sec per side")
    .replace(/^左右([0-9]+)回$/, "$1 per side").replace("〜", "–").replace("回", " reps");
}

function pocketRows() {
  const rows = [];
  for (let round = 1; round <= shown.rounds; round++) {
    shown.exercises.forEach(([name, target], i) => {
      const label = (en ? english[name] || name : name) + " · " + translated(target);
      rows.push({ round, label, line: round + "." + (i + 1) + " " + label });
    });
  }
  return rows;
}

function markPosition(index) {
  const rows = pocketRows();
  const current = rows[index];
  bookmarks.set(shown, index);
  for (const count of positions.querySelectorAll(".remaining")) count.remove();
  positions.querySelector("[aria-current]")?.removeAttribute("aria-current");
  positions.children[index].firstElementChild.setAttribute("aria-current", "step");
  const round = en ? "Round " + current.round : current.round + "周目";
  const remaining = rows.length - index;
  const badge = document.createElement("small");
  badge.className = "remaining";
  badge.textContent = en ? " · " + remaining + " left" : " · 残り" + remaining + "種目";
  positions.children[index].firstElementChild.append(badge);
  sheet.querySelector("#bookmark").textContent = round + " · " + current.label +
    (en ? " (" + remaining + " left)" : "（ここから" + remaining + "種目）");
  sheet.querySelector("#take").textContent = en ? "Save remaining list (.txt)" : "ここから保存（.txt）";
}

function renderSheet() {
  sheet.lang = en ? "en" : "ja";
  const button = sheet.querySelector("#translate");
  button.lang = en ? "ja" : "en";
  button.textContent = en ? "日本語" : "English";
  sheet.querySelector("#closePocket").textContent = en ? "Close" : "閉じる";
  sheet.querySelector("#sheetTitle").textContent = en
    ? english[shown.focus] + " · " + english[shown.duration]
    : shown.focus + " · " + shown.duration;
  sheet.querySelector("#sheetHint").textContent = en
    ? "Interrupted? Pick the next move. Take only the remaining steps with you."
    : "途中で呼ばれたら、次にやる種目を選んでください。ここから先だけ、メモにできます。";
  sheet.querySelector("#restart").textContent = en ? "From the start" : "先頭に戻す";
  sheet.querySelector("#sheetNote").textContent = en
    ? "Sample only. No timer or workout log. This page forgets your place on reload. Saved files stay on your device."
    : "見本です。計測・記録はしません。再読み込みで選択は消えます。保存したファイルは端末に残ります。";
  positions.replaceChildren(...pocketRows().map(({ line }, index) => {
    const li = document.createElement("li");
    const move = document.createElement("button");
    move.type = "button";
    move.textContent = line;
    move.onclick = () => markPosition(index);
    li.append(move);
    return li;
  }));
  markPosition(bookmarks.get(shown) ?? 0);
}

pocket.hidden = false;
pocket.onclick = () => {
  renderSheet();
  sheet.showModal();
  sheet.scrollTop = 0;
};
sheet.querySelector("#translate").onclick = () => {
  en = !en;
  renderSheet();
};
sheet.querySelector("#closePocket").onclick = () => sheet.close();
sheet.querySelector("#restart").onclick = () => {
  markPosition(0);
  positions.querySelector("button").focus();
};
sheet.querySelector("#take").onclick = () => {
  const lines = pocketRows().slice(bookmarks.get(shown)).map(row => "[ ] " + row.line);
  const title = sheet.querySelector("#sheetTitle").textContent;
  const text = ["Re:Body · " + title, en ? "Sample · round.move" : "見本 · 周.種目", "", ...lines, ""].join("\n");
  const a = document.createElement("a");
  const url = URL.createObjectURL(new Blob([text], { type: "text/plain;charset=utf-8" }));
  a.href = url;
  a.download = "rebody.txt";
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30000);
};
