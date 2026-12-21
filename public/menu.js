const picker = document.querySelector("#picker");
const focusArea = document.querySelector("#focus");

function showMenu() {
  const duration = picker.querySelector("input:checked").value;
  const menu = menuExamples.find(
    (item) => item.duration === duration && item.focus === focusArea.value,
  );
  const count = `${menu.exercises.length}種目を${menu.rounds}周`;
  document.querySelector("#choice").textContent = menu.focus;
  document.querySelector("#duration").textContent = duration;
  document.querySelector("#route").textContent = count;
  document.querySelector("#summary").textContent = `${menu.focus} · ${count}`;
  const rows = menu.exercises.map(([exercise, target]) => {
    const row = document.createElement("li");
    const name = document.createElement("span");
    const reps = document.createElement("strong");
    name.textContent = exercise;
    reps.textContent = target;
    row.append(name, reps);
    return row;
  });
  document.querySelector("#exercises").replaceChildren(...rows);
}

showMenu();
picker.hidden = false;
picker.addEventListener("change", showMenu);
window.addEventListener("pageshow", showMenu);
