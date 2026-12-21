const picker = document.querySelector("#picker");
const focusArea = document.querySelector("#focus");
const template = document.querySelector("#move");

function exerciseRow([exercise, target]) {
  const row = template.content.firstElementChild.cloneNode(true);
  const guide = exerciseGuides[exercise];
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
  document.querySelector("#duration").textContent = duration;
  document.querySelector("#route").textContent = `${menu.exercises.length}種目を${menu.rounds}周`;
  document.querySelector("#exercises").replaceChildren(...menu.exercises.map(exerciseRow));
}

showMenu();
picker.hidden = false;
document.querySelector("#guide").hidden = false;
picker.addEventListener("change", showMenu);
window.addEventListener("pageshow", showMenu);
