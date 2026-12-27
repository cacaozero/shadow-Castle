import { Particles, Lights, P, Rng, fit, ease, WHITE } from "../../core/index.js";
import { star, spikes } from "./_lib.js";

// 그림자 성: 받아치기로 튕겨낸 순간. 원 고리 없이, 비스듬히 선 칼날 빛에 부딪힌 힘이 온 쪽(오른쪽)으로 갈라져 튄다
export const meta = {
  name: "Deflect",
  desc: "A blow glances off a slanted blade: the edge flashes white, a star snaps at the contact point and the force splits back the way it came in long streaks and a spray of sparks.",
  tags: ["impact", "parry", "deflect", "block", "metal", "sparks", "one-shot"],
  size: [150, 120],
  origin: [46, 66],
  duration: 0.62,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2a1a08", "#6a4410", "#b07a1a", "#e8b030", "#ffe066", "#fff6c4", "#ffffff"], power: 1, seed: 5 },
};

export function create(o) {
  const C = fit(o.palette, 7), R = new Rng(o.seed), K = o.power;
  const ps = new Particles({ rng: R, sparks: [C[5], C[4], C[3], C[2]] });
  const lights = new Lights();
  const sp = spikes(R, 9, -0.35, { len: [6, 9], w: [1.3, 1.9], fwd: 1.6, back: 0.2, jag: 0.6 });
  // 튕겨 나가는 힘줄기: 위로 하나 크게, 아래로 하나 작게, 사이에 가는 것들
  const rays = [
    { a: -0.62, len: 62, w: 3.2, v: 1 }, { a: 0.34, len: 44, w: 2.4, v: 0.95 },
    { a: -0.18, len: 50, w: 1.4, v: 1.1 }, { a: -1.05, len: 38, w: 1.4, v: 0.9 }, { a: 0.75, len: 26, w: 1.1, v: 0.9 },
  ];
  lights.add(0, 0, 40 * K, C[4], 0.55, 0.3);
  lights.add(0, 0, 16, WHITE, 0.7, 0.07);
  for (let i = 0; i < 22 * K; i++) {
    const a = -0.35 + R.range(-0.95, 0.85), v = R.range(140, 330) * K;
    ps.spawn(P.SPARK, R.range(0, 4), R.range(-5, 5), Math.cos(a) * v, Math.sin(a) * v - 30, R.range(0.22, 0.5), WHITE, 1, R.range(0, 0.04));
  }
  for (let i = 0; i < 4; i++) ps.spawn(P.STAR, R.range(14, 50) * K, R.range(-34, 12) * K, 20, -6, R.range(0.16, 0.26), WHITE, R.range(1.6, 2.6), R.range(0.08, 0.24));
  // 점점 가늘어지는 줄기: 머리는 앞으로 나가고 꼬리가 뒤따라 사라진다
  const ray = (p, r, u) => {
    const head = r.len * K * ease.outCubic(Math.min(1, u * 1.5 * r.v)), tail = r.len * K * Math.pow(u, 1.6) * 1.02;
    const ca = Math.cos(r.a), sa = Math.sin(r.a);
    for (let pass = 0; pass < 3; pass++)
      for (let d = tail; d < head; d += 0.5) {
        const q = (d - tail) / Math.max(1, head - tail), body = Math.sin(Math.PI * Math.pow(q, 0.6)) * r.w * (1 - u * 0.75);
        const hw = pass === 0 ? body + 0.7 : pass === 1 ? body : body * 0.4;
        const col = pass === 0 ? C[u < 0.45 ? 3 : 2] : pass === 1 ? C[u < 0.3 ? 5 : u < 0.6 ? 4 : 3] : u < 0.5 ? WHITE : C[5];
        if (hw < 0.3) continue;
        for (let s = -hw; s <= hw; s += 0.5) p.dot(ca * d - sa * s, sa * d + ca * s, col);
      }
    if (u < 0.5) p.glowLine(ca * tail, sa * tail, ca * head, sa * head, 5, C[4], 0.3 * (1 - u / 0.5));
  };
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      // 비스듬히 세운 칼날에 흐르는 빛
      const e = t / 0.2;
      if (e < 1) {
        const L = 25 * K * (e < 0.3 ? 1 : 1 - (e - 0.3) * 0.5), a = -1.95, ca = Math.cos(a), sa = Math.sin(a);
        for (let d = -L; d <= L; d += 0.5) {
          const q = Math.abs(d) / L, hw = (1 - q) * 2.4 * (1 - e * 0.8), bow = -7 * q * q;
          for (let s = -hw - 0.6; s <= hw + 0.6; s += 0.5)
            p.dot(ca * d + bow - sa * s, sa * d + ca * s, Math.abs(s) > hw ? C[3] : e < 0.45 ? WHITE : C[5]);
        }
        p.glowLine(-ca * L, -sa * L, ca * L, sa * L, 5, C[5], 0.4 * (1 - e));
      }
      const u = (t - 0.03) / 0.34;
      if (u >= 0 && u < 1) for (const r of rays) ray(p, r, u);
      ps.draw(p);
      if (t < 0.034) star(p, 0, 0, sp, 1 * K, 1.1, [C[4], WHITE, WHITE, WHITE], 1, 3);
      else if (t < 0.1) star(p, 0, 0, sp, 1.35 * K, 0.7, [C[2], C[5], C[6], WHITE], 1, 2.6);
      else if (t < 0.14) star(p, 0, 0, sp, 1.45 * K, 0.3, [C[2], C[4], C[5], C[6]], 1, 2);
      lights.draw(p);
    },
  };
}
