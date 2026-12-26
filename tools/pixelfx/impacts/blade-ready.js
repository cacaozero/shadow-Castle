import { fit, ease, WHITE } from "../../core/index.js";
import { star, spikes } from "./_lib.js";
import { Rng } from "../../core/index.js";

// 그림자 성: 받아치기 자세. 세운 칼날을 따라 빛이 훑고 올라가 끝에서 반짝인다 (0.5초 = 받아칠 수 있는 시간)
export const meta = {
  name: "Blade Ready",
  desc: "A raised blade catches the light: a gleam runs up its edge and winks at the tip, then the edge dims.",
  tags: ["parry", "stance", "blade", "glint", "one-shot"],
  size: [40, 60],
  origin: [16, 36],
  duration: 0.5,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#2a1a08", "#6a4410", "#b07a1a", "#e8b030", "#ffe066", "#fff6c4", "#ffffff"], seed: 3 },
};

export function create(o) {
  const C = fit(o.palette, 7), R = new Rng(o.seed), sp = spikes(R, 4, 0, { len: [6, 6], w: [1.1, 1.1], fwd: 0, back: 0, jit: 0 });
  let t = 0;
  return {
    update(dt) { t += dt; },
    draw(p) {
      const x0 = 0, y0 = 14, x1 = 7, y1 = -20, n = 70;
      const run = ease.outCubic(Math.min(1, t / 0.16)), fade = t < 0.34 ? 1 : 1 - (t - 0.34) / 0.13;
      if (fade <= 0) return;
      for (let i = 0; i <= n * run; i++) {
        const q = i / n, x = x0 + (x1 - x0) * q + Math.sin(q * Math.PI) * 3, y = y0 + (y1 - y0) * q, near = Math.abs(q - run) < 0.22;
        if (fade < 1 && q < 1 - fade) continue;
        p.dot(x, y, near && t < 0.2 ? WHITE : C[5]);
        p.dot(x - 1, y, near && t < 0.2 ? C[5] : C[3]);
      }
      p.glowLine(x0, y0, x0 + (x1 - x0) * run, y0 + (y1 - y0) * run, 4, C[4], 0.3 * fade);
      const g = (t - 0.12) / 0.2;
      if (g >= 0 && g < 1) star(p, x1, y1, sp, 0.6 + Math.sin(g * Math.PI) * 0.8, 1 - g * 0.6, [C[3], C[5], WHITE, WHITE], 1, 1.4);
    },
  };
}
