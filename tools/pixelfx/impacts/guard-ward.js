import { Rng, fit, clamp, ease, WHITE } from "../../core/index.js";

// 그림자 성: 방어 마법이 걸린 채 맞은 순간. 몸 앞에 빛으로 된 방패가 서서 공격을 받아 내고, 금이 가며 조각으로 흩어진다
export const meta = {
  name: "Guard Ward",
  desc: "A kite shield of cold light stands up in front of the body, takes the blow with a white flash at the boss, cracks from the middle and falls apart in slivers.",
  tags: ["impact", "block", "guard", "shield", "magic", "one-shot"],
  size: [108, 96],
  origin: [36, 50],
  duration: 0.6,
  loop: false,
  fps: 30,
  bg: "dark",
  options: { palette: ["#0c1c40", "#1c4488", "#3a86d8", "#7cc8ff", "#d0f2ff", "#ffffff"], seed: 3 },
};

const CX = 24, H = 25, W = 11;   // 방패 가운데, 반높이, 반너비 (비스듬히 본 모습이라 좁다)

// 연 모양 방패: 가운데면 0, 테두리에 가까울수록 1, 밖이면 1보다 크다
function edge(x, y) {
  const v = y / H; if (v < -1 || v > 1) return 9;
  const w = v < -0.72 ? 0.8 + (v + 1) / 0.28 * 0.2 : v < 0.1 ? 1 : Math.pow(1 - (v - 0.1) / 0.9, 0.62);
  return Math.max(Math.abs(x) / (W * Math.max(w, 0.01)), v < 0 ? 1 - (y + H) * 0.09 : Math.abs(v));   // 테두리 두께를 위와 옆이 같게
}

export function draw(p, t, o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed);
  const up = clamp(0.4 + t / 0.05, 0, 1), br = clamp((t - 0.2) / 0.4, 0, 1), push = -5 * Math.exp(-t * 14) * (t > 0.03 ? 1 : 0);
  // 맞은 곳에서 뻗는 금: 각도 여섯 줄, 조각은 금 사이 부채꼴 x 안팎
  const cuts = Array.from({ length: 7 }, (_, i) => -Math.PI + (i + R.range(-0.25, 0.25)) * (Math.PI * 2 / 7));
  const drift = Array.from({ length: 14 }, () => [R.range(-14, 26), R.range(-16, 4), R.range(0, 0.3)]);
  const lit = t < 0.08;
  for (let y = -H - 2; y <= H + 2; y++) for (let x = -W - 2; x <= W + 2; x++) {
    const e = edge(x, y); if (e > 1) continue;
    if (Math.abs(y) > H * ease.outCubic(up) + 1) continue;
    const a = Math.atan2(y + 2, x * 2), d = Math.hypot(x * 1.8, y + 2);
    let k = 0; while (k < 6 && a > cuts[k + 1]) k++;
    const s = k * 2 + (d > 14 ? 1 : 0), [dx, dy, dl] = drift[s], q = clamp((br - dl) / (1 - dl), 0, 1);
    if (q >= 1) continue;
    if (q > 0.35 && ((x + y * 3 + 60) % 5) / 5 < (q - 0.35) * 1.5) continue;   // 끝에서 잘게 사라진다
    let crack = false; if (t > 0.07) for (const c of cuts) { const n = Math.abs(Math.sin(a - c)) * d; if (n < 0.75 && Math.cos(a - c) > 0) crack = true; }
    let c, al = 1;
    if (e > 0.8) c = C[x < 0 || y < -H * 0.6 ? 5 : 4];
    else if (e > 0.64) c = C[1];
    else if (crack) c = C[t < 0.16 ? 5 : 4];
    else if (Math.abs(x) <= 1 || Math.abs(y + 6) <= 1) c = C[4];   // 십자 문장
    else { c = C[x + y * 0.4 < -4 ? 3 : 2]; al = 0.62; }
    if (lit && d < 26 * (1 - t / 0.1)) { c = WHITE; al = 1; }
    p.px(CX + push + x + dx * ease.outCubic(q), y + dy * q + 26 * q * q, c, al * (1 - q * 0.4));
  }
  // 튀는 빛: 맞은 쪽(오른쪽)으로 짧은 줄기
  for (let i = 0; i < 9; i++) {
    const a = R.range(-1.15, 1.0), sp = R.range(24, 44), life = R.range(0.16, 0.34), u = (t - 0.03) / life;
    if (u <= 0 || u >= 1) continue;
    const r0 = 8 + sp * ease.outCubic(u), L = 7 * (1 - u);
    for (let s = 0; s <= L; s += 0.5) p.px(CX + 6 + Math.cos(a) * (r0 - s), -2 + Math.sin(a) * (r0 - s) + 8 * u * u, s < 2 ? C[5] : C[3]);
  }
  const g = Math.max(0, 1 - t / 0.4); if (g > 0) p.glow(CX, 0, 34, C[3], 0.35 * g);
}
