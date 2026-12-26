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
