#!/usr/bin/env python3
"""보스 동작 시트 공용 도구: 조각 자르기, 관절, 휘는 천, 핵심 자세 사이 채우기, 시트 묶기.

사람형 보스는 tools/act_humans.py, 짐승·기계형은 tools/act_beasts.py 가 이 파일을 불러 쓴다.
시트 assets/sprites/hd/boss_<번호>.png: 256x288칸 16열, 발은 칸 위에서 198 (boss.gd ACT_* 와 같아야 함)
  줄 0 서기 · 1 걷기 · 2 포효 8 + 덤 8(막기 또는 사라지기) · 3부터 공격(예고 8 + 타격 8) · 그 뒤 거두기(공격마다 8장, 한 줄에 둘)
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boss_rig import CELL, OUT, SRC, T, R, Part, biggest, hx, outline, poly_mask, shape

COLS, TALL, FOOT = 16, 288, 198
INK = hx("06050c")
S = lambda sx, sy=None: np.diag([sx, sx if sy is None else sy, 1.0])
def rot(d): return R(d, (0, 0))
def at(M, p): return tuple((M @ np.array([p[0], p[1], 1.0]))[:2])
def polar(o, deg, r): return (o[0] + math.cos(math.radians(deg)) * r, o[1] + math.sin(math.radians(deg)) * r)
def ang(a, b): return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
def dist(a, b): return math.hypot(b[0] - a[0], b[1] - a[1])


def load(name):
	a = np.array(Image.open(os.path.join(SRC, name, "base.png")).convert("RGBA"))
	return np.where(a[..., 3:] > 127, a, 0).astype(np.uint8)


def take(a, pts, hide=(), k=0.8, big=True, fill=False, line=True):
	"""다각형으로 조각을 자른다. hide 로 가려졌던 곳은 가장 가까운 보이는 색(조금 어둡게)으로 메운다.
	fill: 투명한 곳까지 다각형 전체를 메운다"""
	m = poly_mask(pts); vis = m & (a[..., 3] > 0); h = np.zeros_like(m)
	for p in hide: h |= poly_mask(p)
	src = vis & ~h; o = np.zeros_like(a); o[src] = a[src]
	gap = (m if fill else vis) & ~src
	if gap.any() and src.any():
		iy, ix = nd.distance_transform_edt(~src, return_distances=False, return_indices=True)
		c = a[iy[gap], ix[gap]].copy(); c[:, :3] = (c[:, :3] * k).astype(np.uint8); c[:, 3] = 255; o[gap] = c
	if big: o = biggest(o)
	return outline(o, INK) if line else o


def dim(a, k=0.72):
	o = a.copy(); o[..., :3] = (o[..., :3] * k).astype(np.uint8); return o


def drop(a, cols):
	"""조각에서 이 색들을 지운다 (발밑 바닥판)"""
	for c in cols: a[(a[..., :3] == np.array(hx(c) if isinstance(c, str) else c)).all(-1)] = 0
	return a


def limb(w0, w1, n, tones, bands=(), band=None):
	"""새로 그리는 마디. (64, 64) 에서 (64, 64+n) 까지, tones = 어두움→밝음 5색"""
	def f(x, y):
		if not 64 - w0 * 0.7 <= y <= 64 + n + w1 * 0.6: return None
		q = min(1.0, max(0.0, (y - 64) / n)); w = w0 + (w1 - w0) * q
		if y < 64: w *= math.sqrt(max(0.0, 1 - ((64 - y) / (w0 * 0.7)) ** 2))
		if y > 64 + n: w *= math.sqrt(max(0.0, 1 - ((y - 64 - n) / (w1 * 0.6)) ** 2))
		u = (x - 64) / max(w, 0.1)
		if abs(u) > 1: return None
		for b in bands:
			if b <= y - 64 < b + 1.6: return (band or tones)[4 if u < 0.1 else 3]
		return tones[1 if u < -0.62 else 3 if u < -0.2 else 2 if u < 0.25 else 1 if u < 0.65 else 0]
	return shape(f, col=INK), (64, 64), (64, 64 + n)


class Bone:
	"""두 관절 사이의 조각. p → q 가 a → b 에 놓이도록 돌려 그린다"""
	def __init__(self, arr, p, q, k=1.0): self.p, self.q, self.k = p, q, k; self.part = Part(arr); self.len = dist(p, q) * k; self.arr = arr
	def draw(self, c, a, b): self.part.draw(c, T(*a) @ rot(ang(a, b) - ang(self.p, self.q)) @ S(self.k) @ T(-self.p[0], -self.p[1]))
	def far(self, k=0.72): return Bone(dim(self.arr, k), self.p, self.q, self.k)


def ik(a, b, l0, l1, side):
	a, b = np.array(a, float), np.array(b, float); v = b - a; d = math.hypot(*v); u = v / max(d, 1e-6)
	d = min(max(d, abs(l0 - l1) + 3.0), l0 + l1 - 0.3); b = a + u * d
	k = (l0 * l0 - l1 * l1 + d * d) / (2 * d); h = math.sqrt(max(0.0, l0 * l0 - k * k))
	return tuple(a + u * k + np.array([-u[1], u[0]]) * h * side), tuple(b)


class Cloth:
	"""한 점에 매달린 천·꼬리·날개. 끝으로 갈수록 더 많이 휜다"""
	def __init__(self, arr, pivot):
		self.part, self.pivot, self.arr = Part(arr), pivot, arr
		ys, xs = np.nonzero(arr[..., 3]); self.dx, self.dy = xs + 0.5 - pivot[0], ys + 0.5 - pivot[1]
		self.L = float(np.hypot(self.dx, self.dy).max())

	def bent(self, r, base, curl, amp, ph):
		q = r / self.L; return np.radians(base + curl * q ** 1.4 + amp * q * np.sin(ph - 3.4 * q))

	def draw(self, c, top, base=0.0, curl=0.0, amp=0.0, ph=0.0, sx=1.0, sy=1.0, floor=False, flip=False):
		r = np.hypot(self.dx, self.dy); a = self.bent(r, base, curl, amp, ph)
		fx, fy = (self.dx * np.cos(a) - self.dy * np.sin(a)) * sx, (self.dx * np.sin(a) + self.dy * np.cos(a)) * sy
		k = 1.0
		if floor and fy.max() > FOOT - top[1]: k = max(0.3, (FOOT - top[1]) / fy.max())   # 바닥에 닿은 천은 눌린다
		fy = fy * k
		if flip: fx = -fx
		x0, x1 = max(0, int(top[0] + fx.min()) - 3), min(CELL, int(top[0] + fx.max()) + 4)
		y0, y1 = max(0, int(top[1] + fy.min()) - 3), min(TALL, int(top[1] + fy.max()) + 4)
		if x0 >= x1 or y0 >= y1: return
		gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5 - top[0], np.arange(y0, y1) + 0.5 - top[1])
		if flip: gx = -gx
		gx, gy = gx / sx, gy / (sy * k); a = -self.bent(np.hypot(gx, gy), base, curl, amp, ph)
		u = ((gx * np.cos(a) - gy * np.sin(a) + self.pivot[0]) * 8).astype(int); v = ((gx * np.sin(a) + gy * np.cos(a) + self.pivot[1]) * 8).astype(int)
		b = self.part.big; ok = (u >= 0) & (v >= 0) & (u < b.shape[1]) & (v < b.shape[0]); s = np.zeros(gx.shape + (4,), np.uint8); s[ok] = b[v[ok], u[ok]]
		m = s[..., 3] > 127; c[y0:y1, x0:x1][m] = s[m]


def glow(c, x, y, r, cols, only=True):
	"""둥근 빛 (바깥 → 안쪽 색). only: 이미 그려진 곳 위에만"""
	yy, xx = np.mgrid[0:c.shape[0], 0:c.shape[1]]; d = np.hypot(xx + 0.5 - x, yy + 0.5 - y)
	for i, col in enumerate(cols):
		m = d < r * (1 - i / len(cols))
		if only: m &= c[..., 3] > 0
		c[m] = hx(col) + (255,)


STEP = ("front", "two", "flip", "tuck")   # 켜고 끄는 값은 가까운 자세를 따른다


def tween(base, keys, n):
	"""keys = [(칸 번호, {값}, 풀림)] → n장. 풀림: 'out' 빠르게 나가 천천히 멈춤, 'in' 천천히 나가 빨라짐, '' 고르게, 없으면 부드럽게"""
	K = []
	for t, d, *e in keys:
		bad = set(d) - set(base); assert not bad, bad
		K.append((t, dict(K[-1][1] if K else base, **d), e[0] if e else "io"))
	out = []
	for i in range(n):
		j = max((j for j, k in enumerate(K) if k[0] <= i), default=0)
		if j == len(K) - 1: out.append(dict(K[j][1])); continue
		(t0, a, _), (t1, b, e) = K[j], K[j + 1]; u = (i - t0) / (t1 - t0)
		u = 1 - (1 - u) ** 2 if e == "out" else u * u if e == "in" else u if e == "" else u * u * (3 - 2 * u)
		o = {k: a[k] * (1 - u) + b[k] * u for k in a}
		for s in STEP:
			if s in o: o[s] = (a if u < 0.5 else b)[s]
		out.append(o)
	return out


def mix(a, b, u): return {k: a[k] * (1 - u) + b[k] * u if k not in STEP else (a if u < 0.5 else b)[k] for k in a}
def wave(i, n=16, d=0.0): return math.sin(math.tau * i / n - d)


class Act:
	"""공격 한 줄. wind·hit = tween 열쇠, loop = 12~15 칸을 되풀이로 바꿀 함수(i) → {값}, back = 거두는 도중 자세"""
	def __init__(self, base, wind, hit, loop=None, run=None, back=None):
		self.w = tween(base, [(-1, {})] + wind, 8); last = self.w[-1]
		self.h = tween(last, hit, 8) if hit else [dict(last)] * 8
		if loop: self.h[4:] = [dict(self.h[3], **loop(i)) for i in range(4)]
		if run: self.h[1:5] = [dict(self.h[0], **run(i)) for i in range(4)]
		e = self.h[-1]; mid = mix(e, base, 0.55)
		for k in ("ffl", "fnl"):   # 거두는 동안 발을 끌지 않고 든다
			if k in mid and mid[k] < 1.5 and abs(e[k.rstrip("l")] - base[k.rstrip("l")]) > 6: mid[k] = 3.5; break
		if back: mid.update(back)
		self.r = [mix(e, mid, (i + 1) / 4 * (2 - (i + 1) / 4)) for i in range(4)] + [mix(mid, base, u) for u in (0.3, 0.58, 0.8, 0.94)]


def pack(name, frame, idle, walk, rage, acts, prev=None, floor=True):
	rows = [idle, walk, rage] + [a.w + a.h for a in acts]
	backs = [p for a in acts for p in a.r]
	while len(backs) % COLS: backs += [None] * 8
	rows += [backs[i:i + COLS] for i in range(0, len(backs), COLS)]
	sh = Image.new("RGBA", (CELL * COLS, TALL * len(rows)))
	for y, r in enumerate(rows):
		assert len(r) == COLS, (name, y, len(r))
		pv = Image.new("RGBA", (8 * 240, 2 * 220), (84, 96, 110, 255)) if prev else None
		for x, p in enumerate(r):
			if p is None: continue
			c = np.zeros((TALL, CELL, 4), np.uint8); frame(c, p)
			if floor: c[FOOT + 1:] = 0
			f = Image.fromarray(c); sh.paste(f, (x * CELL, y * TALL))
			if (c[:, 0, 3].any() or c[:, -1, 3].any() or c[0, :, 3].any()): print("  칸 끝에 닿음:", name, y, x)
			if prev: g = f.crop((8, 0, 248, 220)); pv.alpha_composite(g, (x % 8 * 240, x // 8 * 220))
		if prev: pv.save(os.path.join(prev, "%s%02d.png" % (name, y)))
	sh.save(os.path.join(OUT, "boss_%s.png" % name)); print("시트", name, sh.size, "공격", len(acts))
