import { hex, TAU, Rng } from "../../core/index.js";

// 그림자 성 보스 기술 예고 표시. 색은 게임에서 입히므로 뼛빛으로 찍는다
// floor: 바닥에서 타오르는 띠 (가로 32px 되풀이) / lane: 나아가는 쪽을 가리키는 갈매기 줄 (32px 되풀이, 높이 24) / mark: 머리 위 느낌표
export const meta = {
  name: "Warn Mark", desc: "Boss attack warnings: a smouldering floor strip that tiles, a run of chevrons that tiles, and an exclamation mark that slams in and throbs.",
  tags: ["warning", "telegraph", "tile", "loop"], size: [128, 72], origin: [64, 56], duration: 0.8, loop: true, fps: 15, bg: "dark",
  options: { kind: "floor", seed: 3 },
};
const C = ["#54545a", "#84848a", "#b8b8bc", "#e4e4e6", "#ffffff"].map(hex);
const { sin, abs, floor } = Math, mod = (a, n) => ((a % n) + n) % n;

export function draw(p, t, o) {
  const ph = t / meta.duration % 1;
  if (o.kind === "floor") {
    for (let x = -64; x < 64; x++) {
      const u = mod(x, 32) / 32 * TAU;
      const h = 5 + 2.5 * sin(u * 3 + ph * TAU) + 2.5 * sin(u * 5 - ph * TAU * 2 + 1) + 1.5 * sin(u * 2 + ph * TAU * 2 + 2);
      for (let y = 0; y < h; y++) { const q = y / h; p.dot(x, -y, C[q < 0.25 ? 4 : q < 0.5 ? 3 : q < 0.75 ? 2 : 1], q < 0.5 ? 0.95 : 0.6); }
      p.dot(x, 1, C[2], 0.8);
      if (mod(x, 2) === 0) p.dot(x, 2, C[1], 0.45);
    }
    const r = new Rng(o.seed);
    for (let i = 0; i < 5; i++) { const x0 = floor(r.range(0, 32)), off = r.next(), q = (ph + off) % 1; for (let k = -2; k < 2; k++) p.dot(x0 + k * 32 + sin(q * TAU) * 1.5, -8 - q * 18, C[q < 0.4 ? 4 : 2], q < 0.7 ? 1 : 0.5); }
    p.glowLine(-64, -2, 64, -2, 9, C[3], 0.35);
  } else if (o.kind === "lane") {
    for (let x = -64; x < 64; x++) for (let y = -12; y < 12; y++) {
      const u = mod(x + abs(y + 0.5) * 0.8 - ph * 32, 32);
      if (u > 20 && abs(y + 0.5) < 10) { const e = u - 20; p.dot(x, y, C[e > 9 ? 4 : e > 5 ? 3 : 1], e > 5 ? 0.9 : 0.5); }
    }
  } else {
    const s = 1 + 0.12 * sin(ph * TAU * 2);
    for (let y = -34; y < 0; y++) for (let x = -7; x < 7; x++) {
      const X = (x + 0.5) / s, Y = (y + 17.5) / s, w = 5 - (Y + 16) * 0.13;
      const at = (a, b, m) => (b > -16 - m && b < 4 + m && abs(a) < 5 - (b + 16) * 0.13 + m) || Math.hypot(a, b - 11) < 3.6 + m;
      if (at(X, Y, 0)) p.px(x, y, C[X < -w * 0.3 ? 4 : X < w * 0.45 ? 3 : 2]); else if (at(X, Y, 1.4)) p.px(x, y, hex("#0c0a14"));
    }
    p.glow(0, -18, 24, C[3], 0.4 + 0.2 * sin(ph * TAU * 2));
  }
}
