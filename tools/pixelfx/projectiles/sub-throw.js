import { Rng, hex, mix, clamp, TAU, WHITE } from "../../core/index.js";

// 그림자 성 서브웨폰(하트 공격): 던져서 날아가는 단검·도끼·성수·십자가. 오른쪽으로 난다
// 도형을 픽셀마다 안팎으로 따져 그려서, 어느 각도로 돌아도 윤곽선과 명암이 또렷하다
export const meta = {
  name: "Sub Throw",
  desc: "A thrown sub-weapon in flight: a dagger with a cold streak, a whirling axe cutting ember arcs, a tumbling flask, a cross in gold light or a wheeling shield.",
  tags: ["projectile", "throw", "dagger", "axe", "flask", "cross", "loop"],
  size: [150, 96],
  origin: [96, 48],
  duration: 0.4,
  loop: true,
  fps: 30,
  bg: "dark",
  options: { kind: "axe", seed: 4, scale: 0.6 },
};

const OUT = hex("#0c0a14");
const S = { steel: ["#2b3148", "#5a6684", "#9aa9c4", "#dfe8f6", "#ffffff"], gold: ["#5a3208", "#a8661a", "#e8a830", "#ffe07a", "#fffbe0"],
  wood: ["#2a1612", "#4c2a1c", "#77452a", "#a2683e", "#c98d58"], red: ["#3a0a14", "#6e1420", "#a82430", "#e04a40", "#ff9a78"],
  water: ["#0e2450", "#1c58a8", "#38a0e8", "#8fe0ff", "#f0fdff"], glass: ["#304868", "#6890b8", "#a8d0ec", "#e0f6ff", "#ffffff"] };
const R5 = Object.fromEntries(Object.entries(S).map(([k, v]) => [k, v.map(hex)]));

// 각 무기: (x, y) → [색 묶음, 밝기 0..4] 또는 null. y 위쪽이 음수, 기본 자세는 날이 위
const SHAPES = {
  dagger(x, y) { // 길이 방향이 x (날끝 +x)
    const a = Math.abs(y);
    if (x >= -4 && x <= 25) { const w = x > 13 ? 4.2 * (1 - (x - 13) / 12.5) : 3.4 + 0.8 * Math.sin((x + 4) / 17 * Math.PI); if (a <= w) return ["steel", a < 0.7 && x < 17 ? 1 : y < 0 ? (a > w - 1.3 ? 4 : 3) : a > w - 1.3 ? 3 : 2]; }
    if (x >= -8 && x < -4 && a <= 9 - Math.abs(x + 6) * 0.8) return ["gold", y < -5 ? 4 : y < 0 ? 3 : a > 6 ? 1 : 2];
    if (x >= -19 && x < -8 && a <= 2.4) return ["red", (Math.floor(x + 40) % 3 === 0 ? 0 : 2) + (y < 0 ? 1 : 0)];
    if (Math.hypot(x + 21, y) <= 3.3) return ["gold", y < -0.5 ? 4 : 2];
    return null;
  },
  axe(x, y) { // 자루는 세로, 양날
    const b = Math.hypot(Math.abs(x) + 6, y + 15);
    const ax = Math.abs(x);
    // 날: 바깥이 둥근 반달
    if (ax >= 2.5 && ax <= 21) { const h = 6 + (ax - 2.5) * 0.62 + (ax > 13 ? (ax - 13) * 0.5 : 0), edge = Math.sqrt(Math.max(0, 1 - Math.pow((y + 15) / 21, 2))) * 21;
      if (Math.abs(y + 15) <= h && ax <= edge) return ["steel", ax > edge - 2.6 ? 4 : ax > edge - 5 ? 3 : (y + 15 < -2 ? 2 : 1) - (ax < 6 ? 1 : 0) + (Math.abs(ax - 9) < 0.8 ? 1 : 0)]; }
    if (ax <= 4.2 && y > -22 && y < -8) return ["gold", x < -1 ? 4 : x < 1.5 ? 3 : 1];
    if (ax <= 2.2 && y >= -26 && y <= 24) return y < -8 ? ["gold", 2] : (y > 12 && Math.floor(y) % 4 < 2) ? ["red", x < 0 ? 3 : 1] : ["wood", x < -0.5 ? 4 : x < 1 ? 2 : 1];
    if (Math.hypot(x, y - 26) <= 3.4) return ["gold", x < 0 ? 3 : 1];
    return null;
  },
  flask(x, y) {
    const d = Math.hypot(x, y - 4);
    if (d <= 11) { const surf = y > 1 + Math.sin(x * 0.6) * 0.9; if (d > 9.4) return ["glass", x + y < 2 ? 3 : 1]; if (Math.hypot(x + 4.5, y + 0.5) < 2.3) return ["glass", 4]; if (surf) return ["water", d < 4 ? 4 : x < 1 ? 3 : 2]; return ["glass", 0]; }
    if (Math.abs(x) <= 3.4 && y >= -13 && y < -5) return Math.abs(x) > 2 ? ["glass", x < 0 ? 4 : 1] : ["glass", 1];
    if (Math.abs(x) <= 5 && y >= -10 && y < -7) return ["gold", x < 0 ? 4 : 2];
    if (Math.abs(x) <= 3.8 && y >= -18 && y < -13) return ["wood", x < 0 ? 4 : 2];
    return null;
  },
  shield(x, y) { // 둥근 방패: 금테, 강철 면, 가운데 금 십자와 붉은 보석
    const r = Math.hypot(x, y), lit = x + y;
    if (r > 20) return null;
    if (r > 16.4) return ["gold", r > 19 ? 1 : lit < -12 ? 4 : lit < 6 ? 3 : 2];
    if (r <= 4) return ["red", Math.hypot(x + 1.3, y + 1.3) < 1.5 ? 4 : 2];
    if (r <= 6) return ["gold", lit < 0 ? 4 : 2];
    if (Math.abs(x) <= 2.6 || Math.abs(y) <= 2.6) return ["gold", lit < 0 ? 3 : 2];
    return ["steel", lit < -14 ? 4 : lit < -3 ? 3 : lit < 10 ? 2 : 1];
  },
  cross(x, y) {
    const ax = Math.abs(x), ay = Math.abs(y);
    const arm = (l, w, L) => w <= 3.2 + (l > L - 7 ? (l - (L - 7)) * 0.62 : 0) && l <= L - (w > 3 ? 0 : -1.5);
    if (Math.hypot(x, y) <= 4.6) return ["water", Math.hypot(x + 1.4, y + 1.4) < 1.8 ? 4 : 2];
    if (arm(ay, ax, 24)) return ["gold", ax < 1 ? 4 : ax < 2.2 ? 3 : x < 0 ? 3 : 1];
    if (arm(ax, ay, 21)) return ["gold", ay < 1 ? 4 : ay < 2.2 ? 3 : y < 0 ? 3 : 1];
    const r = Math.hypot(x, y); if (r > 10.4 && r < 13.4) return ["gold", r < 12 ? 3 : 1];
    return null;
  },
};
const SPIN = { dagger: 0, axe: 1, flask: 1, cross: 0.5, shield: 0 }; // 십자가는 반 바퀴마다 같은 모양

export function draw(p0, t, o) {
  // scale: 무기 크기. 그림을 줄이는 대신 작은 크기로 다시 찍어 점이 뭉개지지 않는다
  const z = o.scale, p = { dot: (x, y, c, a) => p0.dot(x * z, y * z, c, a), px: (x, y, c) => p0.px(x * z, y * z, c),
    glow: (x, y, r, c, k) => p0.glow(x * z, y * z, r * z, c, k), glowLine: (x0, y0, x1, y1, w, c, k) => p0.glowLine(x0 * z, y0 * z, x1 * z, y1 * z, w * z, c, k) };
  const ph = (t / meta.duration) % 1, k = o.kind, f = SHAPES[k], ang = ph * TAU * SPIN[k], ca = Math.cos(ang), sa = Math.sin(ang);
  const rng = new Rng(o.seed), sq = k === "shield" ? Math.max(0.3, Math.abs(Math.cos(ph * Math.PI))) : 1, at = (px, py) => f((px / sq) * ca + py * sa, (-px / sq) * sa + py * ca);
  // ---- 뒤에 남는 빛
  if (k === "dagger") {
    for (const [oy, len, w, c0] of [[0, 74, 2.6, 0], [-5, 44, 1, 1], [5, 38, 1, 1]])
      for (let x = 0; x < len; x += 0.5) { const q = x / len, wob = Math.floor((ph * 4 + q * 3) % 2), h = w * (1 - q) + 0.2;
        if (c0 && (x + ph * 48) % 24 > 15) continue;
        for (let s = -h; s <= h; s += 0.5) p.dot(-14 - x, oy * (1 - q * 0.5) + s, R5.water[q < 0.22 ? 4 : q < 0.5 ? 3 : q < 0.75 ? 2 : 1], q > 0.6 ? 0.75 - wob * 0.2 : 1); }
    p.glowLine(-60, 0, 10, 0, 7, R5.water[2], 0.35);
  } else if (k === "shield") {
    for (const [oy, len, w] of [[-17, 52, 1.6], [-9, 66, 1.1], [0, 74, 2.2], [9, 60, 1.1], [17, 48, 1.6]])
      for (let x = 0; x < len; x += 0.5) { const q = x / len; if ((x + ph * 40 + oy * 7 + 400) % 20 > 14) continue; const h = w * (1 - q);
        for (let s = -h; s <= h; s += 0.5) p.dot(-10 * sq - x, oy * (1 - q * 0.35) + s, R5.steel[q < 0.3 ? 4 : q < 0.6 ? 3 : 2], q > 0.7 ? 0.6 : 1); }
    p.glow(-6, 0, 34, R5.steel[3], 0.25);
  } else if (k !== "flask") {
    const pal = k === "axe" ? [hex("#5a1408"), hex("#b83a10"), hex("#ff8a28"), hex("#ffe08a")] : [hex("#7a4a08"), hex("#d08a18"), hex("#ffd050"), hex("#fff8d0")];
    const R0 = k === "axe" ? 27 : 25, arms = k === "axe" ? [-Math.PI / 2 - 0.55, -Math.PI / 2 + 0.55] : [0, 1, 2, 3].map((i) => i * Math.PI / 2);
    for (const a0 of arms) { const span = k === "axe" ? 2.7 : 1.15;
      for (let u = 0; u < 1; u += 0.012) { const a = ang + a0 - 0.12 - u * span, w = (k === "axe" ? 11 : 5) * Math.pow(1 - u, 1.2) + 0.4;
        for (let s = 0; s <= w; s += 0.5) p.dot(Math.cos(a) * (R0 - s), Math.sin(a) * (R0 - s), pal[s < 1 ? (u < 0.4 ? 3 : 2) : u < 0.35 ? 2 : u < 0.7 ? 1 : 0], u > 0.75 ? 0.6 : 1); } }
    p.glow(0, 0, 40, pal[2], k === "cross" ? 0.5 : 0.25);
    if (k === "cross") for (let i = 0; i < 4; i++) { const a = i * TAU / 4 + Math.PI / 4, L = 24 + 8 * Math.abs(Math.sin(ph * TAU + i)); for (let d = 12; d < L; d += 0.5) p.dot(Math.cos(a) * d, Math.sin(a) * d, d < 20 ? pal[3] : pal[2], 1); }
  } else p.glow(0, 2, 26, R5.water[2], 0.45);
  // 흩날리는 조각 (고리처럼 되풀이)
  const n = { dagger: 6, axe: 9, flask: 9, cross: 12, shield: 8 }[k];
  for (let i = 0; i < n; i++) { const off = rng.next ? rng.next() : rng.range(0, 1), y0 = rng.range(-15, 15), len = rng.range(30, 62), u = (ph + off) % 1, x = -8 - u * len, y = y0 + (k === "flask" ? 26 * u * u - 6 * u : y0 * 0.4 * u);
    const pal = k === "axe" ? [hex("#fff0b0"), hex("#ff9a30"), hex("#b83a10")] : k === "cross" ? [WHITE, hex("#ffe07a"), hex("#d08a18")] : [WHITE, R5.water[3], R5.water[1]];
    const c = pal[u < 0.3 ? 0 : u < 0.65 ? 1 : 2]; p.px(x, y, c); if (u < 0.6) p.px(x + 1, y, c); if (u < 0.35 || k === "flask" && u < 0.7) { p.px(x, y + 1, c); p.px(x + 1, y + 1, pal[1]); } }
  // ---- 몸: 윤곽선 먼저, 그 위에 명암
  const B = Math.ceil(34 * z), q1 = 1 / z;
  for (let y = -B; y <= B; y++) for (let x = -B; x <= B; x++) {
    const X = (x + 0.5) * q1, Y = (y + 0.5) * q1, h = at(X, Y);
    if (h) p0.px(x, y, R5[h[0]][clamp(h[1], 0, 4)]);
    else if (at(X + q1, Y) || at(X - q1, Y) || at(X, Y + q1) || at(X, Y - q1)) p0.px(x, y, OUT);
  }
}
