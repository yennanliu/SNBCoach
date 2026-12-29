// The same drawing as SampleView.swift in the app. 0 is standing tall and 1 is low.
const upright = {
  neck: [535, 507], nose: [542, 426], lAnkle: [726, 1111], lKnee: [668, 924], lHip: [594, 742],
  lShoulder: [603, 509], lElbow: [706, 572], lWrist: [815, 594], rAnkle: [554, 1149], rKnee: [540, 953],
  rHip: [510, 761], rShoulder: [468, 540], rElbow: [421, 638], rWrist: [388, 692],
};
const low = {
  neck: [558, 598], nose: [575, 523], lAnkle: [724, 1104], lKnee: [724, 939], lHip: [589, 815],
  lShoulder: [624, 596], lElbow: [715, 647], lWrist: [817, 659], rAnkle: [556, 1156], rKnee: [598, 978],
  rHip: [505, 841], rShoulder: [491, 636], rElbow: [435, 733], rWrist: [397, 787],
};
const parts = {
  legs: ["rHip rKnee rAnkle", "lHip lKnee lAnkle"],
  arms: ["rShoulder rElbow rWrist", "lShoulder lElbow lWrist"],
  bones: ["nose neck lShoulder lElbow lWrist", "neck rShoulder rElbow rWrist", "lShoulder lHip rHip rShoulder"],
};

const svg = document.querySelector(".rider");
const slider = document.querySelector("#bend");
const caption = document.querySelector(".caption");
const [dot, words] = caption.children;
const yellow = [255, 209, 26], red = [224, 33, 51];

function draw(bend) {
  const at = {};
  for (const name in upright) at[name] = upright[name].map((v, i) => v + (low[name][i] - v) * bend);
  const line = (names) => "M" + names.split(" ").map((name) => at[name].join(" ")).join("L");
  const set = (id, d) => svg.querySelector(id).setAttribute("d", d);
  set(".legs", parts.legs.map(line).join(""));
  set(".arms", parts.arms.map(line).join(""));
  set(".body", line("lShoulder rShoulder rHip lHip") + "Z");
  set(".bones", parts.bones.map(line).join(""));
  set(".leg-bones", parts.legs.map(line).join(""));
  const [x, y] = at.nose;
  svg.querySelector(".head").setAttribute("transform", `translate(${x} ${y})`);

  const fault = Math.min(Math.max(1.4 - bend * 2, 0), 1);
  const colour = yellow.map((v, i) => Math.round(v + (red[i] - v) * fault));
  svg.querySelector(".leg-bones").style.stroke = `rgb(${colour})`;
  const good = fault < 0.5;
  dot.classList.toggle("good", good);
  dot.textContent = good ? "✓" : "1";
  words.textContent = good ? caption.dataset.good : caption.dataset.adjust;
}

let moving = !matchMedia("(prefers-reduced-motion: reduce)").matches;
slider.addEventListener("input", () => {
  moving = false;
  draw(slider.value / 100);
});
// Bends once by itself to show what the slider does.
let start;
function show(now) {
  if (!moving) return;
  start ??= now + 1200;
  const share = Math.min(Math.max((now - start) / 1400, 0), 1);
  const bend = share * share * (3 - 2 * share);
  slider.value = bend * 100;
  draw(bend);
  if (share < 1) requestAnimationFrame(show);
}
draw(slider.value / 100);
requestAnimationFrame(show);
