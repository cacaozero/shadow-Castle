import { Rng, hex, clamp, TAU, WHITE } from "../../core/index.js";

// 그림자 성: 공간을 가르는 긴 칼자국 (폭풍의 여왕 바람 칼날). 기준점에서 오른쪽으로 뻗는다
export const meta = {
  name: "Cut Line",
  desc: "A long straight cut through the air: a white-hot seam tears open from the origin, swells into a thin lens with streaming edges, then splits into slivers and blows off as motes.",
  tags: ["slash", "line", "wind", "boss"],
  size: [360, 72],
  origin: [20, 36],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#14244a", "#2c5090", "#4c8cd0", "#8cccf4", "#d4f2ff", "#ffffff"], length: 320, width: 9, seed: 5 },
};

export function draw(p, t, o) {
  const c = o.palette.map(hex), L = o.length, rng = new Rng(o.seed), open = clamp(t / 0.07, 0, 1), fade = clamp((t - 0.14) / 0.34, 0, 1);
  const head = L * (1 - Math.pow(1 - open, 2)), W = o.width * (t < 0.05 ? 0.5 : 1 - Math.pow(fade, 0.7));
  for (let x = 0; x < head; x++) {
    const u = x / L, lens = Math.pow(Math.sin(Math.PI * clamp(u, 0.01, 0.99)), 0.55), w = W * lens;
    if (fade > 0.25 && Math.sin(x * 0.11 + o.seed) + Math.sin(x * 0.043) * 0.8 < fade * 3.4 - 2.2) continue;   // 조각조각 끊어진다
    const bow = Math.sin(u * Math.PI) * -3;
    for (let s = -w; s <= w; s += 0.5) {
      const e = Math.abs(s) / Math.max(w, 0.5);
      p.dot(x, bow + s, e < 0.32 ? WHITE : e < 0.55 ? c[4] : e < 0.78 ? c[3] : s < 0 ? c[2] : c[1], 1);
    }
  }
  // 위아래로 흐르는 바람 줄기
  for (let i = 0; i < 16; i++) {
    const y0 = rng.range(-1, 1), x0 = rng.range(0, L * 0.8), len = rng.range(24, 70), v = rng.range(120, 260);
    if (t < 0.03 || fade >= 1) continue;
    const x = x0 + v * t, y = y0 * (9 + 34 * t) + Math.sign(y0) * 5, n = len * (1 - fade);
    for (let k = 0; k < n; k++) if (x + k < Math.min(head + 8, L + 12)) p.px(x + k, y, c[k > n * 0.6 ? 4 : k > n * 0.25 ? 3 : 2]);
  }
  for (let i = 0; i < 34; i++) { // 흩어지는 알갱이
    const x0 = rng.range(0, L), a = rng.range(0, TAU), v = rng.range(14, 60), life = rng.range(0.25, 0.5), u = (t - 0.1) / life;
    if (u < 0 || u > 1) continue;
    const x = x0 + Math.cos(a) * v * (t - 0.1) + 20 * u, y = Math.sin(a) * v * (t - 0.1);
    if (x < L + 14 && Math.abs(y) < 32) { p.px(x, y, c[u < 0.4 ? 5 : u < 0.7 ? 4 : 2]); if (u < 0.4) p.px(x + 1, y, c[4]); }
  }
  if (fade < 1) p.glowLine(8, 0, Math.max(head - 8, 9), 0, 14, c[2], 0.55 * (1 - fade));
}
