import { Particles, Lights, P, Rng, hex, ease, TAU, WHITE } from "../../core/index.js";
// 그림자 성: 성수 병이 깨지는 순간. 유리 조각과 물이 왕관처럼 솟고 푸른 빛이 바닥을 훑는다
export const meta = {
  name: "Flask Burst", desc: "A bottle of holy water shatters on the floor: a crown of bright water leaps up, glass shards tumble out and a blue shine runs along the ground.",
  tags: ["holy", "water", "flask", "splash", "one-shot"], size: [180, 110], origin: [90, 92], duration: 0.75, loop: false, fps: 30, bg: "ground", options: { seed: 9 },
};
export function create(o) {
  const C = ["#0e2450", "#1c58a8", "#38a0e8", "#8fe0ff", "#f0fdff"].map((c) => hex(c)), R = new Rng(o.seed);
  const ps = new Particles({ rng: R, ground: () => 0, sparks: [C[4], C[3], C[2], C[1]] }), lights = new Lights();
  lights.add(0, -8, 60, C[2], 0.7, 0.45); lights.add(0, -4, 26, WHITE, 0.7, 0.09);
  for (let i = 0; i < 26; i++) { const a = -Math.PI / 2 + R.range(-1.25, 1.25), v = R.range(110, 270); ps.spawn(P.SPARK, R.range(-5, 5), -3, Math.cos(a) * v, Math.sin(a) * v, R.range(0.3, 0.62), i % 3 ? C[3] : WHITE, 1, 0); }
  const tongues = Array.from({ length: 9 }, (_, i) => ({ x: (i - 4) * 5, a: (i - 4) * 0.21 + R.range(-0.05, 0.05), h: 44 - Math.abs(i - 4) * 4 + R.range(-5, 6), w: R.range(3.2, 4.8) }));
  let t = 0;
  return { update(dt) { t += dt; ps.update(dt); lights.update(dt); }, draw(p) {
    const u = t / 0.42;
    if (u < 1) for (const g of tongues) { // 물 왕관
      const top = g.h * Math.sin(Math.min(1, u * 1.25) * Math.PI * 0.62) , bot = g.h * Math.max(0, u - 0.35) * 1.5;
      for (let d = bot; d < top; d += 0.5) { const q = d / g.h, w = g.w * (1 - q * 0.75) * (1 - u * 0.6), cx = g.x + Math.tan(g.a) * d * (1 + u);
        for (let s = -w; s <= w; s += 0.5) p.dot(cx + s, -d, s < -w + 1.2 ? C[4] : q > 0.75 ? C[4] : Math.abs(s) > w - 1 ? C[1] : u < 0.45 ? C[3] : C[2]); } }
    const v = t / 0.5; // 바닥을 훑는 빛
    if (v < 1) { const L = 72 * ease.outCubic(v), I = 72 * Math.pow(v, 2.2); for (const s of [-1, 1]) for (let x = I; x < L; x += 0.5) { const h = 5 * (1 - x / 76) * (1 - v) + 1; for (let y = 0; y < h; y++) p.dot(s * x, -y, y < 1 ? C[4] : y < h * 0.6 ? C[3] : C[2]); } }
    if (t < 0.07) p.circle(0, -7, 13 - t * 60, WHITE);
    ps.draw(p); lights.draw(p);
  } };
}
