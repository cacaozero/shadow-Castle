#!/usr/bin/env python3
"""보스 시트를 관절 인형처럼 움직여 새로 만든다 (간수장 warden · 사서 librarian).

쓰는 법:  python3 tools/boss_rig.py [warden] [librarian]

기준 그림 tools/hd_src/boss/<보스>/base.png 를 몸·머리·팔·다리 조각으로 자르고, 무기·소매·책은 새로 그려
관절을 돌려 가며 프레임을 찍는다. 그림이 프레임마다 달라지지 않아 떨리지 않고, 발은 늘 바닥 줄에 맞는다.

시트 assets/sprites/hd/boss_<보스>.png: 256칸 16열 6행, 발은 칸 위에서 166 (boss.gd RIG_* 와 같아야 함)
  0 서기 16 · 1 걷기 16 · 2 큰 공격(예고 8 + 공격 8) · 3 뻗기 공격(8+8) · 4 휘두르기 공격(8+8) · 5 막기·사라지기 8 + 포효 8
각 보스의 sheet()는 줄마다 핵심 자세 8개만 적고, dense()가 사이 자세를 채워 16장으로 만든다
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "hd_src", "boss")
OUT = os.path.join(ROOT, "assets", "sprites", "hd")
CELL, COLS, ROWS, FOOT = 256, 16, 6, 166
INK = (4, 2, 5)


def hx(s): return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def scale2x(a):
	"""도트 모서리를 살려 2배 (돌릴 때 계단이 덜 깨지게)."""
	p = np.pad(a, ((1, 1), (1, 1), (0, 0)))
	eq = lambda m, n: (m == n).all(-1)
	E, B, D, F, H = p[1:-1, 1:-1], p[:-2, 1:-1], p[1:-1, :-2], p[1:-1, 2:], p[2:, 1:-1]
	c = ~eq(B, H) & ~eq(D, F)
	o = np.zeros((a.shape[0] * 2, a.shape[1] * 2, 4), a.dtype)
	o[0::2, 0::2] = np.where((c & eq(D, B))[..., None], D, E)
	o[0::2, 1::2] = np.where((c & eq(B, F))[..., None], F, E)
	o[1::2, 0::2] = np.where((c & eq(D, H))[..., None], D, E)
	o[1::2, 1::2] = np.where((c & eq(H, F))[..., None], F, E)
	return o


class Part:
	"""그림 조각. pivot = 부모에 붙는 점 (조각 좌표 = 기준 그림 좌표)."""
	def __init__(self, arr):
		self.src = arr
		self.big = scale2x(scale2x(scale2x(arr)))

	def draw(self, dst, M):
		"""M: 조각 좌표 → 칸 좌표 3x3"""
		h, w = self.src.shape[:2]
		ys, xs = np.nonzero(self.src[..., 3])
		if len(xs) == 0: return
		cs = M @ np.array([[xs.min(), xs.max() + 1, xs.min(), xs.max() + 1], [ys.min(), ys.min(), ys.max() + 1, ys.max() + 1], [1, 1, 1, 1]], float)
		x0, x1 = max(0, int(cs[0].min()) - 1), min(dst.shape[1], int(cs[0].max()) + 2)
		y0, y1 = max(0, int(cs[1].min()) - 1), min(dst.shape[0], int(cs[1].max()) + 2)
		if x0 >= x1 or y0 >= y1: return
		gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
		I = np.linalg.inv(M)
		u = ((I[0, 0] * gx + I[0, 1] * gy + I[0, 2]) * 8).astype(int)
		v = ((I[1, 0] * gx + I[1, 1] * gy + I[1, 2]) * 8).astype(int)
		ok = (u >= 0) & (v >= 0) & (u < w * 8) & (v < h * 8)
		s = np.zeros(gx.shape + (4,), np.uint8)
		s[ok] = self.big[v[ok], u[ok]]
		m = s[..., 3] > 127
		dst[y0:y1, x0:x1][m] = s[m]


def T(x, y): return np.array([[1, 0, x], [0, 1, y], [0, 0, 1]], float)
def R(deg, p):
	a = math.radians(deg); c, s = math.cos(a), math.sin(a)
	return T(*p) @ np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float) @ T(-p[0], -p[1])


def poly_mask(pts, size=128):
	im = Image.new("L", (size * 4, size * 4)); ImageDraw.Draw(im).polygon([(x * 4, y * 4) for x, y in pts], fill=255)
	return np.array(im)[2::4, 2::4] > 0


def cut(a, m):
	o = np.zeros_like(a); o[m] = a[m]; o[..., 3] = np.where(o[..., 3] > 127, 255, 0); o[o[..., 3] == 0] = 0
	return o


def outline(a, col=INK):
	m = a[..., 3] > 0; g = np.zeros_like(m)
	g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
	a[g & ~m] = col + (255,)
	return a


def shape(fn, w=128, h=128, col=INK):
	"""fn(x, y) → 색 또는 None 으로 조각을 새로 찍는다."""
	a = np.zeros((h, w, 4), np.uint8)
	for y in range(h):
		for x in range(w):
			c = fn(x + 0.5, y + 0.5)
			if c is not None: a[y, x] = tuple(c) + (255,)
	return outline(a, col)


def flood_ground(a, cols, y0):
	"""바닥판(그림자) 지우기: 투명한 곳에서 시작해 바닥 색으로 이어진 점만 지운다. 검은 윤곽선이 발을 지킨다."""
	h, w = a.shape[:2]; cs = {tuple(c) for c in cols}
	st = [(x, y) for y in range(y0, h) for x in range(w) if a[y, x, 3] < 128]
	seen = set(st)
	while st:
		x, y = st.pop()
		for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
			if 0 <= nx < w and y0 <= ny < h and (nx, ny) not in seen and a[ny, nx, 3] > 127 and tuple(a[ny, nx, :3]) in cs:
				seen.add((nx, ny)); a[ny, nx] = 0; st.append((nx, ny))
	return a


def biggest(a):
	from scipy import ndimage as nd
	l, n = nd.label(a[..., 3] > 0, np.ones((3, 3)))
	if n > 1:
		k = 1 + int(np.argmax(nd.sum(a[..., 3] > 0, l, range(1, n + 1)))); a[l != k] = 0
	return a


def lerp(keys, t):
	"""keys = [(때, {이름: 값})], 이름마다 부드럽게 잇는다"""
	for (t0, a), (t1, b) in zip(keys, keys[1:]):
		if t <= t1:
			u = 0 if t1 == t0 else max(0.0, (t - t0) / (t1 - t0)); u = u * u * (3 - 2 * u)
			return {k: a.get(k, 0) * (1 - u) + b.get(k, 0) * u for k in set(a) | set(b)}
	return dict(keys[-1][1])


# 핵심 자세 0~7 사이를 채우는 때. 예고는 선 자세(-1)에서 풀려나오고, 타격은 앞 자세에서 튀어나와 선 자세(8)로 돌아간다
WIND = [-0.5, 0, 0.5, 1, 1.6, 2.2, 2.7, 3]
HIT = [3.5, 4, 4.5, 5, 6, 6.5, 7, 7.6]
VANISH = [0, 0.45, 0.9, 1.3, 1.75, 2.2, 2.6, 3]
ROAR = [4, 4.4, 4.7, 5, 6, 6.35, 6.7, 7]
STEP = ("back", "over", "two", "far", "farback")   # 켜고 끄는 값은 가까운 자세를 따른다


def dense(rows, base, loop5=False):
	"""자세 8개짜리 줄 여섯 개 → 16개. base = 안 적힌 값의 기본값"""
	names = {n for r in rows for k in r for n in k}; full = lambda k: {n: k.get(n, base.get(n, 0.0)) for n in names}
	out = []
	for y, r in enumerate(rows):
		K = [full(k) for k in r]; idle = full(rows[0][0])
		for i, k in enumerate(K):   # 손 위치가 안 적힌 자세는 이웃 것을 빌린다
			for n in ("hx", "hy"):
				if n in names and n not in r[i]: k[n] = next((q[n] for q in sorted(r, key=lambda q: abs(r.index(q) - i)) if n in q), 90.0)
		def at(t):
			a = K[int(t)] if t >= 0 else idle; j = math.floor(t); b = K[j + 1] if j < 7 else idle; u = t - j
			o = {n: a[n] * (1 - u) + b[n] * u for n in names}
			for n in STEP:
				if n in names: o[n] = (a if u < 0.5 else b)[n]
			if j < 0 or j >= 7:
				for n in ("hx", "hy"):
					if n in names: o[n] = K[0 if j < 0 else 7][n]
			return o
		if y < 2:
			out.append([{n: (K[i // 2][n] + K[(i // 2 + i % 2) % 8][n]) / 2 for n in names} for i in range(16)])
		elif y < 5: out.append([at(t) for t in WIND + HIT])
		elif loop5: out.append([{n: (K[(i // 2) % 4][n] + K[(i // 2 + i % 2) % 4][n]) / 2 for n in names} for i in range(8)] + [at(t) for t in ROAR])
		else: out.append([at(t) for t in VANISH + ROAR])
	return out


# ================================================================ 간수장
STEEL = [hx("11121c"), hx("332b3f"), hx("555b6b"), hx("888d99"), hx("c4c8d4"), hx("f8f6f3")]
GOLD = [hx("5a3416"), hx("a86a28"), hx("f3cb7a"), hx("fff0c0")]


def mace_part():
	"""손잡이 끝이 (64, 20), 머리가 아래 (64, 76). 자루를 손으로 쥔 점은 (64, 30)"""
	cx, cy, r = 64, 78, 11.5
	sp = [(i * 45 + 22.5) for i in range(8)]
	def f(x, y):
		d = math.hypot(x - cx, y - cy)
		if d <= r:
			u, v = x - cx, y - cy; l = 1 - math.hypot(u + 5, v + 5) / 19   # 왼쪽 위에서 빛을 받는 공
			if math.hypot(u + 4.5, v + 4.5) < 2.2: return STEEL[4]
			for a in (75, 165, 255, 345):   # 박은 못과 찌그러진 자국
				pu, pv = u - 6.2 * math.cos(math.radians(a)), v - 6.2 * math.sin(math.radians(a))
				if math.hypot(pu, pv) < 1.5: return STEEL[3 if pu + pv < 0 else 0]
			if abs(u * 0.8 + v * 0.6 - 1) < 0.7: return STEEL[0]   # 가운데 이음매
			return STEEL[3 if l > 0.62 else 2 if l > 0.34 else 1 if l > 0.02 else 0]
		for s in sp:   # 가시
			a = math.radians(s); u = (x - cx) * math.cos(a) + (y - cy) * math.sin(a); v = -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
			if r - 1 < u < r + 8 and abs(v) < 3.4 * (1 - (u - r + 1) / 9.5): return STEEL[5] if v < 0.3 else STEEL[3]
		if abs(x - cx) < 4.2 and 60 < y < 68: return GOLD[2] if x < cx else GOLD[1]
		if abs(x - cx) < 2.1 and 18 < y < 68:
			if y < 22: return GOLD[2]
			if 26 < y < 40 and int(y) % 4 < 2: return hx("4a2030")
			return STEEL[3] if x < cx - 0.6 else STEEL[2] if x < cx + 1 else STEEL[1]
		return None
	return Part(shape(f))


FLESH = [hx("4a2c24"), (134, 88, 58), (176, 122, 70), (206, 160, 118), (240, 208, 168)]


def dim(a):
	"""먼 쪽 팔은 한 단계 어둡게"""
	o = a.copy(); o[..., :3] = (o[..., :3] * 0.8).astype(np.uint8)
	return o


def fist_part():
	"""자루를 감아쥔 주먹. 철퇴와 같은 좌표(자루는 x = 64, 쥔 점 (64, 32))라 자루와 함께 돈다"""
	def f(x, y):
		if not (57 <= x < 71 and 25 <= y < 40): return None
		if (x < 58 or x >= 70) and (y < 27 or y >= 38): return None
		if x >= 67:   # 손등
			return FLESH[3 if y < 30 else 2 if y < 36 else 1]
		k = int(y - 25)   # 손가락 넷이 자루를 가로질러 감는다
		if k % 4 == 3: return FLESH[0]
		return FLESH[4 if x < 60 and k % 4 == 0 else 3 if x < 63 else 2 if x < 66 else 1]
	return Part(shape(f))


def upper_part():
	"""윗팔: 어깨 (46, 30) → 팔꿈치 (46, 52)"""
	def f(x, y):
		if not 24 <= y <= 57: return None
		w = 7.4 - 0.9 * max(0.0, (y - 40) / 12) + (0.8 if 34 < y < 44 else 0)
		if y < 30: w *= math.sqrt(max(0.0, 1 - ((30 - y) / 6.5) ** 2))
		if y > 51: w *= math.sqrt(max(0.0, 1 - ((y - 51) / 6.5) ** 2))
		u = (x - 46) / max(w, 0.1)
		if abs(u) > 1: return None
		if 45 <= y < 48: return STEEL[4 if u < -0.2 else 3 if u < 0.5 else 1]   # 쇠고리
		if math.hypot(x - 43.5, y - 38) < 2.4: return FLESH[3]
		return FLESH[2] if u < -0.35 else FLESH[1] if u < 0.35 else STEEL[1]
	return Part(shape(f))


class Warden:
	def __init__(self):
		a = np.array(Image.open(os.path.join(SRC, "warden", "base.png")).convert("RGBA"))
		ground = [hx(c) for c in ("6d7281", "f8f6f3", "7b7f8d", "292f40", "343152", "616775", "555b6b", "888d99", "9da0ae", "49496e", "49496a", "332b3f", "393147")]
		a[113:] = flood_ground(a.copy(), ground + [(73, 73, 105)], 113)[113:]
		a[115:, :38] = 0; a[118:, 60:] = 0; a[121:] [a[121:, :, 0] > 60] = 0
		a = np.where((a[..., 3:] > 127), a, 0).astype(np.uint8)
		a = self.steelier(a)
		left = np.ones((128, 128), bool)
		def take(pts, keep=False):
			nonlocal left
			m = poly_mask(pts) & left
			if not keep: left &= ~m
			return cut(a, m)
		self.pad = take([(35, 38), (31, 38), (31, 30), (36, 29), (36, 25), (43, 13), (58, 13), (60, 20), (60, 32), (58, 39), (52, 39)])
		fore = take([(27, 54), (27, 48), (30, 45), (42, 45), (48, 50), (48, 56), (46, 62), (49, 68), (49, 76), (46, 80), (32, 80), (28, 68)])
		fore[68:] = 0   # 펴진 손은 떼고 감아쥔 주먹(fist_part)을 붙인다
		im = Image.fromarray(fore); d = ImageDraw.Draw(im); d.rectangle((35, 64, 43, 71), fill=FLESH[2] + (255,)); d.line((36, 64, 36, 71), fill=FLESH[3] + (255,)); q = np.array(im)
		m = fore[..., 3] > 0; q[m] = fore[m]
		self.fore = Part(outline(biggest(q)))
		upper = take([(33, 36), (52, 36), (53, 44), (48, 50), (33, 47)])
		self.upper = upper_part(); self.fist = fist_part(); self.upperR = Part(dim(self.upper.src)); self.fistR = Part(dim(self.fist.src)); self.pad = Part(self.pad)
		self.foreR = Part(take([(84, 63), (84, 57), (88, 48), (98, 47), (102, 60), (104, 79), (92, 80), (88, 69)]))
		head = take([(64, 14), (68, 7), (80, 7), (82, 15), (81, 20), (79, 27), (71, 27), (69, 20), (65, 17)])
		self.head = Part(head)
		legL = take([(38, 122), (38, 106), (40, 92), (47, 84), (49, 80), (56, 79), (62, 79), (64, 84), (62, 98), (56, 122)])
		legR = take([(66, 119), (66, 92), (79, 90), (79, 79), (88, 79), (89, 98), (94, 119)])
		def fill(p, box, col):
			im = Image.fromarray(p); dd = ImageDraw.Draw(im); dd.rounded_rectangle(box, 4, fill=col + (255,)); q = np.array(im); m = p[..., 3] > 0; q[m] = p[m]; return q
		legL = fill(legL, (50, 64, 63, 86), (57, 49, 71)); legR = fill(legR, (72, 64, 85, 94), (51, 43, 63))
		kL, kR = np.arange(128)[:, None] < 97, np.arange(128)[:, None] < 95
		self.thL, self.shL = Part(outline(cut(legL, np.broadcast_to(kL, (128, 128))))), Part(self.shin(legL, 97, (44, 88, 60, 100)))
		self.thR, self.shR = Part(outline(cut(legR, np.broadcast_to(kR, (128, 128))))), Part(self.shin(legR, 95, (69, 88, 83, 98)))
		self.skirt = Part(biggest(take([(49, 62), (69, 67), (80, 67), (86, 64), (87, 80), (80, 92), (66, 92), (62, 80), (49, 82)])))
		body = cut(a, left); body[70:] = 0; body[:, :49] = 0; body[:, 93:] = 0
		im = Image.fromarray(body); d = ImageDraw.Draw(im)
		d.polygon([(70, 14), (80, 16), (80, 30), (69, 30)], fill=INK + (255,)); d.polygon([(50, 18), (60, 16), (60, 40), (52, 40)], fill=(24, 21, 30, 255))
		q = np.array(im); m = body[..., 3] > 0; q[m] = body[m]
		self.body = Part(biggest(q)); self.mace = mace_part()

	@staticmethod
	def steelier(a):
		"""금빛 얼룩(살·철 구분이 안 되던 곳)을 식은 쇠와 녹 색으로 눌러 철갑 간수로. 얼굴·손은 그대로"""
		o = a.copy(); g = (a[..., :3] == (243, 203, 122)).all(-1)
		yy, xx = np.mgrid[0:128, 0:128]
		skin = ((yy < 28) & (xx > 63)) | ((yy > 63) & (yy < 80) & ((xx < 50) | (xx > 90))) | ((yy > 28) & (yy < 60) & (xx > 58) & (xx < 85))
		o[g & ~skin] = (176, 122, 70, 255); o[g & skin] = (206, 160, 118, 255)
		# 눈은 불씨
		for x, y in ((73, 16), (74, 16), (79, 17)): o[y, x] = (255, 120, 40, 255)
		return o

	@staticmethod
	def shin(leg, y, box):
		s = leg.copy(); s[:y] = 0
		im = Image.fromarray(s); ImageDraw.Draw(im).ellipse(box, fill=(51, 43, 63, 255)); q = np.array(im); m = s[..., 3] > 0; q[m] = s[m]
		return outline(q)

	def frame(self, k):
		g = lambda n: k.get(n, 0.0)
		def pose(dy):
			root = T(64 + g("x"), dy)
			tor = root @ R(g("lean"), (70, 68))
			sh = tor @ T(g("shx"), g("shy")) @ R(g("arm"), (46, 30)); el = sh @ T(6, 5) @ R(g("elb"), (40, 47))
			mc = el @ T(39, 71) @ R(g("mace"), (0, 0)) @ T(-64, -32)
			tl = root @ R(g("hipL"), (57, 72)); sl = tl @ R(g("knL"), (53, 95)); tr = root @ R(g("hipR"), (79, 72)); sr = tr @ R(g("knR"), (77, 93))
			return root, tor, sh, el, mc, tl, sl, tr, sr
		# 발이 바닥에 닿게 높이 맞춤
		P = pose(0); lo = 0
		for p, M in ((self.shL, P[6]), (self.shR, P[8])):
			ys, xs = np.nonzero(p.src[..., 3]); lo = max(lo, (M @ np.array([xs + 0.5, ys + 1.0, np.ones(len(xs))]))[1].max())
		root, tor, sh, el, mc, tl, sl, tr, sr = pose(FOOT - lo + g("y"))
		c = np.zeros((CELL, CELL, 4), np.uint8)
		front = g("back") < 0.5   # 철퇴가 등 뒤로 넘어간 자세만 몸 뒤에 그린다
		self.foreR.draw(c, tor @ R(g("elbR"), (89, 49)) @ T(g("armRx"), 0)) if g("farback") > 0.5 else None
		self.thR.draw(c, tr); self.shR.draw(c, sr); self.thL.draw(c, tl); self.shL.draw(c, sl)
		if not front: self.mace.draw(c, mc)
		self.skirt.draw(c, root @ R(g("lean") * 0.6 + g("cloth"), (70, 64)))
		self.body.draw(c, tor)
		self.head.draw(c, tor @ R(g("head"), (74, 26)))
		if g("two") > 0.5: self.far_grip(c, tor, mc)
		elif g("farback") <= 0.5: self.foreR.draw(c, tor @ T(g("armRx"), 0) @ R(g("elbR"), (89, 49)))
		if front: self.mace.draw(c, mc)
		self.upper.draw(c, sh)
		self.pad.draw(c, tor @ T(g("shx"), g("shy")) @ T(max(0, min(7, -g("arm") * 0.09)), max(0, min(3, -g("arm") * 0.035))) @ R(max(-52, min(20, g("arm") * 0.4)), (47, 28)))
		if g("over") > 0.5: self.mace.draw(c, mc)
		self.fore.draw(c, el); self.fist.draw(c, mc)
		return c

	def far_grip(self, c, tor, mc):
		"""먼 팔: 자루의 주먹 아래쪽을 함께 쥔다 (어깨 → 팔꿈치 → 손을 두 마디로 이어 계산)"""
		s = (tor @ np.array([85, 37, 1.0]))[:2]; h = (mc @ np.array([64, 48, 1.0]))[:2]
		a, b = 22.0, 25.0; d = math.hypot(*(h - s)); u = (h - s) / max(d, 0.1); d = min(d, a + b - 0.5); h = s + u * d
		k = (a * a - b * b + d * d) / (2 * d); q = math.sqrt(max(0.0, a * a - k * k)); e = s + u * k + np.array([-u[1], u[0]]) * q
		ang = lambda v: math.degrees(math.atan2(-v[0], v[1]))
		self.upperR.draw(c, T(*s) @ R(ang(e - s), (0, 0)) @ T(-46, -30))
		self.fore.draw(c, T(*e) @ R(ang(h - e), (0, 0)) @ T(-40, -47)); self.fistR.draw(c, mc @ T(0, 16))

	def sheet(self):
		"""각도: arm 은 윗팔(0 = 아래, 음수 = 앞으로 들어 올림), elb 는 팔꿈치(늘 0 이하 = 앞으로만 굽음),
		mace 는 팔뚝에서 철퇴 머리까지(-90 = 망치 쥐듯 직각). 사람 관절처럼 이 범위를 넘기지 않는다"""
		rows = []; tau = math.tau
		sn = lambda i, d=0.0: math.sin(tau * i / 8 - d)
		carry = dict(arm=4, elb=-122, mace=-98)   # 철퇴를 어깨에 걸친 자세
		wide = dict(hipL=10, knL=4, hipR=-12, knR=6)
		rows.append([dict(carry, shy=1.2 * sn(i), lean=0.8 * sn(i, 0.6), arm=4 + 2 * sn(i, 0.8), elb=-122 - 3 * sn(i, 1.2), mace=-98 + 2 * sn(i, 1.6), elbR=4 * sn(i, 1.2), head=2 * sn(i, 0.9)) for i in range(8)])
		w = []
		for i in range(8):
			p = tau * i / 8; t = math.sin(p); u = math.cos(p)
			# 땅을 딛는 다리는 앞에서 뒤로, 드는 다리는 무릎을 굽혀 앞으로 (각도 음수 = 앞)
			w.append(dict(carry, hipL=-21 * t - 2, knL=max(0, u) * 34 + 3, hipR=21 * t - 2, knR=max(0, -u) * 34 + 3, lean=4 + 1.5 * math.cos(2 * p), arm=2 + 5 * t, elb=-120 - 4 * t, mace=-98 + 3 * math.sin(2 * p - 1.0), elbR=-15 * t - 8, head=-2, shy=1.2 * math.cos(2 * p + 0.6), cloth=3 * math.sin(p - 0.7)))
		rows.append(w)
		# 내려찍기: 어깨에서 들어 머리 뒤로 넘겼다가 → 온몸으로 앞 바닥에
		rows.append([
			dict(wide, lean=-3, arm=-45, elb=-112, mace=-84, elbR=-14, x=-1, head=-2),
			dict(wide, lean=-7, arm=-105, elb=-100, mace=-78, elbR=-28, x=-3, head=-4, back=1),
			dict(wide, lean=-12, arm=-148, elb=-86, mace=-72, elbR=-46, x=-5, head=-6, knL=10, hipL=14, back=1),
			dict(wide, lean=-15, arm=-156, elb=-92, mace=-78, elbR=-54, x=-6, head=-8, knL=12, hipL=15, back=1),
			dict(lean=8, arm=-98, elb=-26, mace=-48, x=8, hipL=20, knL=6, hipR=-24, knR=16, head=2, over=1, two=1),
			dict(lean=20, arm=-60, elb=-8, mace=-6, x=13, hipL=32, knL=10, hipR=-46, knR=52, head=-4, over=1, two=1),
			dict(lean=23, arm=-60, elb=-6, mace=-2, x=14, hipL=34, knL=10, hipR=-49, knR=56, head=-6, over=1, two=1),
			dict(lean=20, arm=-55, elb=-12, mace=-4, x=13, hipL=30, knL=9, hipR=-42, knR=46, head=-4, over=1, two=1)])
		# 사슬 뻗기: 철퇴는 어깨에 걸친 채, 빈손을 뒤로 당겼다가 앞으로 쭉
		rows.append([
			dict(carry, **wide, lean=-3, elbR=30, armRx=-3, head=0),
			dict(carry, **wide, lean=-7, elbR=52, armRx=-8, x=-3, head=-2),
			dict(carry, **dict(wide, knL=10, hipL=14), lean=-11, elbR=64, armRx=-13, x=-5, head=-4),
			dict(carry, **dict(wide, knL=11, hipL=15), lean=-12, elbR=68, armRx=-14, x=-6, head=-4),
			dict(carry, lean=8, arm=16, elbR=-62, armRx=2, x=6, hipL=20, knL=5, hipR=-23, knR=17, head=-2),
			dict(carry, lean=13, arm=24, elb=-128, elbR=-94, armRx=4, x=10, hipL=25, knL=5, hipR=-29, knR=25, head=-4),
			dict(carry, lean=12, arm=22, elb=-126, elbR=-92, armRx=3, x=9, hipL=25, knL=5, hipR=-29, knR=25, head=-4),
			dict(carry, lean=3, arm=10, elbR=-66, armRx=-3, x=2, hipL=16, knL=5, hipR=-18, knR=12, head=-2)])
		# 휘두르기: 팔꿈치를 뒤로 빼 어깨 뒤에 세웠다가 → 앞으로 가로질러 후려친다
		rows.append([
			dict(wide, lean=-2, arm=16, elb=-126, mace=-88, elbR=-14, x=-1),
			dict(wide, lean=-6, arm=30, elb=-130, mace=-92, elbR=-26, x=-3),
			dict(wide, lean=-10, arm=42, elb=-132, mace=-96, elbR=-38, x=-5, knL=10, hipL=14),
			dict(wide, lean=-11, arm=46, elb=-134, mace=-98, elbR=-42, x=-6, knL=11, hipL=15),
			dict(lean=6, arm=-46, elb=-58, mace=-56, elbR=-6, x=5, hipL=20, knL=5, hipR=-23, knR=17, over=1),
			dict(lean=15, arm=-78, elb=-14, mace=-20, elbR=26, x=11, hipL=25, knL=5, hipR=-29, knR=25, head=-4, over=1),
			dict(lean=19, arm=-66, elb=-6, mace=-6, elbR=34, x=12, hipL=26, knL=5, hipR=-30, knR=27, head=-4, over=1),
			dict(lean=16, arm=-58, elb=-14, mace=-10, elbR=30, x=11, hipL=24, knL=5, hipR=-28, knR=24, head=-4, over=1)])
		# 막기 자세(철퇴를 앞에 세움) 4 + 포효 4
		rows.append([dict(wide, lean=3 + v, arm=-66, elb=-40, mace=-80 + v, elbR=-58, over=1, shy=v, head=1) for v in (0, 0.6, 1.2, 0.6)] + [
			dict(carry, **dict(wide, knL=9, knR=11), lean=9, elbR=-8, head=7), dict(carry, **dict(wide, knL=11, knR=13), lean=12, elbR=-14, head=9),
			dict(carry, **wide, lean=-11, arm=22, elbR=-72, head=-15, shy=-1), dict(carry, **wide, lean=-12, arm=24, elbR=-76, head=-12, shy=-1)])
		return [[self.frame(k) for k in r] for r in dense(rows, {}, True)]


# ================================================================ 사서
VIO = [hx("0e091a"), hx("2e2648"), hx("4e426e"), hx("645490"), hx("8674b4")]
GLOW = [hx("5a1e96"), hx("9a4ae0"), hx("cc8cff"), hx("f4e0ff")]
SKIN = [hx("565a72"), hx("9da0ae"), hx("d5d3e1"), hx("f8f6f3")]
OX, OY = 62, 46   # 기준 그림 좌표 → 칸 좌표


def paint(c, pts, col):
	"""도트 다각형 (4배로 그려 가운데 점만 씀)"""
	im = Image.new("L", (CELL * 4, CELL * 4)); ImageDraw.Draw(im).polygon([(x * 4, y * 4) for x, y in pts], fill=255)
	m = np.array(im)[2::4, 2::4] > 0; c[m] = tuple(col) + (255,)
	return m


class Librarian:
	def __init__(self):
		a = np.array(Image.open(os.path.join(SRC, "librarian", "base.png")).convert("RGBA"))
		a = np.where(a[..., 3:] > 127, a, 0).astype(np.uint8)
		for y in range(128):   # 바닥판·종이·끌리는 밑단 지우고 너덜너덜한 단으로
			for x in range(128):
				hem = 113 - (abs((x * 0.37) % 2 - 1) * 9 + abs((x * 0.13) % 2 - 1) * 5) - max(0, 34 - x) * 0.35
				if y > hem or (y > 100 and x > 82): a[y, x] = 0
		a = biggest(a)
		ramp = {(41, 47, 64): VIO[1], (68, 73, 89): VIO[2], (77, 82, 97): VIO[3], (97, 103, 117): VIO[4], (109, 114, 129): VIO[4], (10, 9, 21): VIO[0], (17, 18, 28): VIO[0], (53, 59, 75): hx("3a3058"), (18, 15, 34): hx("1a1030"), (243, 203, 122): hx("e0b45c")}
		o = a.copy()
		for k, v in ramp.items(): o[(a[..., :3] == k).all(-1) & (a[..., 3] > 0)] = tuple(v) + (255,)
		a = o; a[15, 72] = a[15, 73] = GLOW[2] + (255,); a[14, 73] = GLOW[3] + (255,)
		book = poly_mask([(69, 49), (80, 45), (98, 44), (98, 60), (80, 60), (69, 60)])
		a[poly_mask([(83, 30), (99, 30), (99, 46.5), (93, 47), (84, 46)])] = 0   # 불꽃은 프레임마다 새로 그림
		bk = cut(a, book)
		warm = (bk[..., 0] > 190) & (bk[..., 2] < 120) & (bk[..., 3] > 0); bk[warm] = GLOW[2] + (255,)
		w2 = (bk[..., 0] > 100) & (bk[..., 2] < 60) & (bk[..., 3] > 0); bk[w2] = hx("8a5a2c") + (255,)
		self.book = Part(outline(bk, VIO[0]))
		slv = poly_mask([(51, 44), (56, 41), (62, 46), (70, 49), (70, 74), (62, 73), (54, 62), (51, 54)])
		self.sleeve = Part(outline(cut(a, slv), VIO[0]))
		hd = poly_mask([(59, 0), (81, 0), (81, 24), (76, 28), (70, 29), (66, 24), (58, 20)])
		self.head = Part(cut(a, hd))
		rest = cut(a, ~(book | slv | hd)); rest[poly_mask([(78, 56), (90, 56), (90, 78), (78, 78)])] = 0
		im = Image.fromarray(rest); d = ImageDraw.Draw(im)
		d.polygon([(52, 42), (78, 42), (78, 74), (52, 74)], fill=VIO[1] + (255,)); d.polygon([(66, 16), (78, 16), (77, 32), (64, 32)], fill=VIO[0] + (255,))
		for x in (55, 60, 66, 73): d.line((x, 46, x - 1, 74), fill=VIO[0] + (255,), width=2)
		q = np.array(im); m = rest[..., 3] > 0; q[m] = rest[m]
		self.robe = outline(q, VIO[0])

	def waved(self, ph, amp, drift, flare):
		"""허리 아래 옷자락: 아래로 갈수록 크게 물결치고 뒤로 흐른다"""
		o = np.zeros_like(self.robe); xs = np.arange(128)
		for y in range(128):
			q = max(0.0, (y - 66) / 46.0); dx = amp * q ** 1.3 * math.sin(ph - q * 3.2) + drift * q ** 1.6
			k = 1 + flare * q; sx = np.round((xs - dx - 66) / k + 66).astype(int); ok = (sx >= 0) & (sx < 128)
			o[y, ok] = self.robe[y, sx[ok]]
		return Part(o)

	@staticmethod
	def tome(c, x, y, flap, tilt, s=1.0):
		"""떠도는 책: 두 날개처럼 펄럭이는 책장"""
		ca, sa = math.cos(tilt), math.sin(tilt); P = lambda u, v: (x + (u * ca - v * sa) * s, y + (u * sa + v * ca) * s)
		tmp = np.zeros_like(c)
		for sd in (-1, 1):
			h = -flap * 6
			paint(tmp, [P(0, 1), P(sd * 10, h + 1), P(sd * 10, h + 5), P(0, 6)], hx("5e2436") if sd < 0 else hx("8a3a4c"))
			paint(tmp, [P(0, -1), P(sd * 9, h - 1), P(sd * 9, h + 3), P(0, 4)], hx("b8a684") if sd < 0 else hx("e8dcb8"))
			paint(tmp, [P(sd * 2, 0.6), P(sd * 7, h + 0.6), P(sd * 7, h + 1.7), P(sd * 2, 1.7)], hx("7c6a58"))
		outline(tmp, VIO[0]); m = tmp[..., 3] > 0; c[m] = tmp[m]

	@staticmethod
	def flame(c, x, y, h, t, big=1.0):
		for i, (w, k, col) in enumerate(((6.5, 1.0, GLOW[0]), (4.8, 0.82, GLOW[1]), (3.0, 0.6, GLOW[2]), (1.5, 0.38, GLOW[3]))):
			L, Rr = [], []
			for j in range(9):
				q = j / 8; ww = w * big * (1 - q) ** 0.7 * (1 + 0.25 * math.sin(t * math.tau / 4 + q * 7)); cx = x + math.sin(q * 4.5 - t * math.tau / 8) * 2.6 * q * big
				L.append((cx - ww, y - q * h * k)); Rr.append((cx + ww, y - q * h * k))
			paint(c, L + Rr[::-1], col)

	def arm(self, c, S, H, spread, glow, t):
		"""먼 쪽 팔: 넓은 소매에서 나온 뼈마디 손. S 어깨, H 손목"""
		dx, dy = H[0] - S[0], H[1] - S[1]; L = max(1.0, math.hypot(dx, dy)); u = (dx / L, dy / L); n = (-u[1], u[0])
		if n[1] < 0: n = (-n[0], -n[1])   # n = 소매가 늘어지는 쪽
		tmp = np.zeros_like(c); P = lambda a, b: (S[0] + u[0] * a * L + n[0] * b, S[1] + u[1] * a * L + n[1] * b)
		paint(tmp, [P(0, -5), P(0.98, -3.5), P(1.0, 7), P(0.88, 17 + spread), P(0.6, 13), P(0, 9)], VIO[1])
		paint(tmp, [P(0, -5), P(0.98, -3.5), P(0.99, 1), P(0.5, 2), P(0, 2)], VIO[3])
		paint(tmp, [P(0.1, 4), P(0.8, 5), P(0.75, 7), P(0.1, 6)], VIO[2])
		paint(tmp, [P(0.93, -4), P(1.02, -4), P(1.03, 7), P(0.91, 18 + spread), P(0.86, 16 + spread), P(0.95, 6)], hx("e0b45c"))
		outline(tmp, VIO[0]); hd = np.zeros_like(c)
		paint(hd, [P(1.0, -2.6), (H[0] + u[0] * 7 - n[0] * 2.6, H[1] + u[1] * 7 - n[1] * 2.6), (H[0] + u[0] * 7 + n[0] * 3, H[1] + u[1] * 7 + n[1] * 3), P(1.0, 3)], SKIN[2])
		for f, ln in ((-0.62, 6), (-0.15, 9), (0.3, 8), (0.85, 6)):   # 손가락
			a = math.atan2(u[1], u[0]) + f; b = (H[0] + u[0] * 6, H[1] + u[1] * 6); e = (b[0] + math.cos(a) * ln, b[1] + math.sin(a) * ln); q = (-math.sin(a), math.cos(a))
			paint(hd, [(b[0] - q[0] * 1.2, b[1] - q[1] * 1.2), (e[0], e[1]), (b[0] + q[0] * 1.2, b[1] + q[1] * 1.2)], SKIN[2] if f < 0.5 else SKIN[1])
		outline(hd, VIO[0])
		for l in (tmp, hd): m = l[..., 3] > 0; c[m] = l[m]
		if glow > 0.05:
			g = (H[0] + u[0] * 17, H[1] + u[1] * 17); yy, xx = np.mgrid[0:CELL, 0:CELL]; d = np.hypot(xx + 0.5 - g[0], yy + 0.5 - g[1]); a = np.arctan2(yy - g[1], xx - g[0])
			r = 9.5 * glow * (1 + 0.14 * np.sin(a * 5 + t * 2))
			for k, col in ((1.0, GLOW[0]), (0.8, GLOW[1]), (0.55, GLOW[2]), (0.3, GLOW[3])): c[d < r * k] = col + (255,)

	def frame(self, k, t):
		g = lambda n, d=0.0: k.get(n, d)
		root = T(OX + g("x"), OY + g("y")) @ R(g("lean"), (66, 74))
		if g("thin"): root = root @ T(66, 0) @ np.diag([1 - g("thin"), 1, 1]) @ T(-66, 0)
		c = np.zeros((CELL, CELL, 4), np.uint8); at = lambda M, x, y: tuple((M @ np.array([x, y, 1.0]))[:2])
		books = []
		for i in range(3):
			a = t * math.tau / 24 + i * math.tau / 3; r = g("orbit", 1.0)
			books.append((math.sin(a), OX + 64 + g("x") + math.cos(a) * 50 * r + g("bx"), OY + 50 + g("y") * 0.5 + math.sin(a) * 15 * r + 9 * math.cos(3 * a) * r + g("by"), math.sin(t * math.tau / 4), 0.25 * math.cos(a) + g("btilt")))
		for b in books:
			if b[0] < 0: self.tome(c, *b[1:])
		if g("far") > 0:
			S = at(root, 74, 37); self.arm(c, S, at(root, g("hx"), g("hy")), g("drape"), g("glow"), t)
		self.waved(t * math.tau / 8, g("amp", 3.0), g("drift", -1.0), g("flare")).draw(c, root)
		sl = root @ R(g("slv"), (56, 47)); bk = sl @ T(g("bkx"), g("bky")) @ R(g("bkr") - g("slv") * 0.75, (74, 54))
		fx, fy = at(bk, 89, 48)
		self.flame(c, fx, fy, g("fire", 15.0) * (1 + 0.12 * math.sin(t * math.tau / 4)), t, 0.8 + g("fire", 15.0) / 60)
		self.book.draw(c, bk); self.sleeve.draw(c, sl)
		self.head.draw(c, root @ R(g("head"), (69, 25)) @ T(0, g("hdy")))
		for b in books:
			if b[0] >= 0: self.tome(c, *b[1:])
		return c

	def sheet(self):
		s8 = lambda i, o=0.0: math.sin(math.tau * i / 8 + o)
		rows = [[dict(y=2.6 * s8(i), slv=3 * s8(i, -0.8), head=1.5 * s8(i, -0.5), hdy=0.6 * s8(i, -0.4)) for i in range(8)],
			[dict(y=2.0 * s8(i), lean=8 + s8(i), amp=4.5, drift=-9, slv=-6 + 3 * s8(i, -0.8), bkx=2, head=-4, orbit=1.05, bx=-4) for i in range(8)],
			# 뻗어 쏘기: 손을 뒤로 거두며 빛을 모아 → 앞으로 내지름
			[dict(far=1, hx=88, hy=40, glow=0.35, lean=-2, slv=6, bkx=-1, fire=18),
			dict(far=1, hx=82, hy=26, glow=0.6, lean=-6, slv=12, bkx=-2, fire=21, drift=3, head=-2),
			dict(far=1, hx=78, hy=18, glow=0.9, lean=-9, slv=16, bkx=-3, fire=24, drift=5, orbit=0.85, head=-4),
			dict(far=1, hx=77, hy=15, glow=1.15, lean=-11, slv=17, bkx=-3, fire=27, drift=6, orbit=0.8, y=1, head=-4),
			dict(far=1, hx=108, hy=32, glow=1.3, lean=8, slv=-8, bkx=2, fire=32, drift=-8, x=5, drape=4, orbit=1.1),
			dict(far=1, hx=115, hy=38, glow=0.95, lean=13, slv=-14, bkx=3, fire=30, drift=-13, x=9, drape=7, orbit=1.2, head=-3),
			dict(far=1, hx=113, hy=39, glow=0.55, lean=11, slv=-11, bkx=3, fire=24, drift=-10, x=8, drape=6, orbit=1.15, head=-2),
			dict(far=1, hx=104, hy=42, glow=0.2, lean=5, slv=-4, bkx=1, fire=18, drift=-4, x=4, drape=3, orbit=1.05)],
			# 높이 들어 부르기: 책을 품고 움츠렸다가 → 두 팔을 하늘로
			[dict(lean=4, slv=5, bkx=-3, bky=2, fire=19, y=2, head=4),
			dict(lean=8, slv=10, bkx=-6, bky=3, fire=22, y=4, head=8, orbit=0.8),
			dict(lean=10, slv=13, bkx=-8, bky=4, fire=26, y=6, head=11, orbit=0.65, flare=-0.08),
			dict(lean=11, slv=14, bkx=-9, bky=4, fire=30, y=7, head=12, orbit=0.55, flare=-0.1),
			dict(far=1, hx=90, hy=10, glow=0.8, lean=-4, slv=-34, bky=-3, fire=36, y=-4, head=-8, flare=0.12, drape=4, orbit=1.1, by=-6),
			dict(far=1, hx=86, hy=0, glow=1.25, lean=-8, slv=-52, bky=-6, fire=42, y=-9, head=-14, flare=0.22, drape=8, orbit=1.25, by=-14),
			dict(far=1, hx=86, hy=1, glow=1.1, lean=-8, slv=-50, bky=-6, fire=38, y=-8, head=-13, flare=0.2, drape=8, orbit=1.25, by=-14),
			dict(far=1, hx=92, hy=14, glow=0.5, lean=-3, slv=-28, bky=-3, fire=26, y=-3, head=-7, flare=0.08, drape=4, orbit=1.1, by=-6)],
			# 옆으로 훑기: 손을 몸 앞에 감았다가 → 크게 휘둘러 뿌림
			[dict(far=1, hx=92, hy=56, glow=0.3, lean=3, slv=3, fire=18),
			dict(far=1, hx=86, hy=66, glow=0.5, lean=6, slv=6, fire=20, bkx=-2, drift=2),
			dict(far=1, hx=82, hy=71, glow=0.75, lean=8, slv=8, fire=22, bkx=-3, drift=4, head=4),
			dict(far=1, hx=81, hy=73, glow=0.9, lean=9, slv=8, fire=24, bkx=-3, drift=5, head=5),
			dict(far=1, hx=112, hy=52, glow=1.2, lean=4, slv=-6, fire=30, drift=-7, x=4, drape=5, orbit=1.15),
			dict(far=1, hx=110, hy=22, glow=1.0, lean=-4, slv=-12, fire=30, drift=-10, x=6, drape=8, flare=0.1, orbit=1.25, head=-5),
			dict(far=1, hx=106, hy=16, glow=0.7, lean=-6, slv=-12, fire=26, drift=-9, x=5, drape=8, flare=0.1, orbit=1.2, head=-6),
			dict(far=1, hx=100, hy=30, glow=0.3, lean=-2, slv=-5, fire=20, drift=-4, x=2, drape=4, orbit=1.1)],
			# 사라지기(순간이동) 4 + 포효 4
			[dict(thin=0.1 + 0.2 * i, slv=10, bkx=-5, fire=22 + 4 * i, lean=3, orbit=0.8 - 0.2 * i, amp=5, flare=-0.05 * i, y=-3 * i) for i in range(4)] +
			[dict(lean=7, slv=12, bkx=-6, fire=24, y=5, head=9, orbit=0.7), dict(lean=9, slv=14, bkx=-8, fire=28, y=6, head=11, orbit=0.6),
			dict(far=1, hx=104, hy=14, glow=1.2, lean=-10, slv=-30, bky=-4, fire=44, y=-8, head=-14, flare=0.28, amp=5, drape=9, orbit=1.35),
			dict(far=1, hx=105, hy=12, glow=1.35, lean=-10, slv=-32, bky=-4, fire=48, y=-9, head=-12, flare=0.3, amp=5, drape=9, orbit=1.4)]]
		return [[self.frame(k, i / 2) for i, k in enumerate(r)] for r in dense(rows, dict(orbit=1.0, amp=3.0, drift=-1.0, fire=15.0))]


def save(name, rows):
	sh = Image.new("RGBA", (CELL * COLS, CELL * ROWS))
	for y, r in enumerate(rows):
		for x, f in enumerate(r): sh.paste(Image.fromarray(f), (x * CELL, y * CELL))
	sh.save(os.path.join(OUT, "boss_%s.png" % name)); print("시트", name, sh.size)


# ================================================================ 발밑 그림자 지우기
# python3 tools/boss_rig.py unshadow   (한 번 지운 시트에 다시 돌려도 됨)
# 바닥판 색에서 투명한 쪽으로 이어진 점만 지운다. 발은 검은 윤곽선이 지켜 준다
PLATES = {
	"boss_captain": (192, 122), "boss_clockwarden": (192, 126), "boss_knight": (192, 126), "boss_undertaker": (192, 118), "boss_king": (192, 128),
	"boss_tempest": (192, 126), "boss_wyrm": (192, 128), "boss_commander": (192, 128), "boss_chaos": (192, 127),
}
PLATE_COLS = {
	"boss_captain": "9da0ae d5d3e1 888d99 616775 6d7281 73768a 49496e 343152 5b5f75 c4c8d4 b8bccb a6a8bb 565a72 41435c",
	"boss_clockwarden": "d5d3e1 9da0ae c4c8d4 f8f6f3 888d99",
	"boss_knight": "f8f6f3 d5d3e1 9da0ae 888d99 616775 6d7281",
	"boss_undertaker": "f3cb7a 332b3f 393147 6d7281 616775 2b2436 9da0ae 888d99 29212f e29a21 ca821b 1f1a3c",
}


def near(a, cols, tol=30):
	c = np.array([hx(x) for x in cols.split()], int); return (np.abs(a[..., None, :3].astype(int) - c).sum(-1).min(-1) <= tol) & (a[..., 3] > 127)


def flood_mask(cand, open_, y0):
	st = [(y, x) for y, x in zip(*np.nonzero(open_)) if y >= y0]; kill = np.zeros_like(cand); h, w = cand.shape
	while st:
		y, x = st.pop()
		for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
			if y0 <= ny < h and 0 <= nx < w and cand[ny, nx] and not kill[ny, nx]: kill[ny, nx] = True; st.append((ny, nx))
	return kill


def thin(c, y0, tall=3):
	"""바닥에 낮게 깔린 선: 위가 비어 있고 세로 두께가 얇으며 가로로 긴 덩어리"""
	al = c[..., 3] > 0; h, w = al.shape; m = np.zeros_like(al)
	for x in range(w):
		y = h - 1
		while y >= y0:
			if al[y, x]:
				b = y
				while y >= 0 and al[y, x]: y -= 1
				if b - y <= tall and y + 1 >= y0: m[y + 1:b + 1, x] = True
			else: y -= 1
	from scipy import ndimage as nd
	l, n = nd.label(m, np.ones((3, 3)))
	for i in range(1, n + 1):
		ys, xs = np.nonzero(l == i); br = c[ys, xs, :3].astype(int)
		if xs.max() - xs.min() < 3 or (br.max(1) - br.min(1)).max() > 70 or br.max() > 175: m[l == i] = False   # 짧은 것·색 있는 것(불꽃, 천)은 남긴다
	return m


# 규칙으로 안 지워지는 그림자 자투리: 시트 → [(칸 x, 칸 y, 왼쪽, 위, 오른쪽, 아래)] (칸 안 좌표)
LEFTOVER = {
	"boss_undertaker": [(0, 1, 80, 127, 192, 134), (0, 0, 40, 127, 80, 134), (1, 0, 40, 127, 80, 134), (2, 0, 40, 127, 80, 134),
		(0, 3, 0, 120, 70, 134), (3, 1, 0, 131, 192, 136)],
	"enemy_harpy": [(0, 3, 68, 60, 96, 68)],
}


# 발 사이 바닥에 깔린 검은 덩어리: 밝은 발 색에서 2칸 넘게 떨어진 어두운 점을 지운다
def _dark_floor(c, y0):
	from scipy import ndimage as nd
	lit = (c[..., 3] > 127) & (c[..., :3].max(2) >= 52)
	far = nd.distance_transform_cdt(~lit, "chessboard") > 1
	far[:y0] = False
	return far & ~lit


def unshadow_all():
	import glob
	from scipy import ndimage as nd
	for p in sorted(glob.glob(os.path.join(OUT, "boss_*.png")) + glob.glob(os.path.join(OUT, "enemy_*.png"))):
		n = os.path.basename(p)[:-4]; a = np.array(Image.open(p).convert("RGBA")); boss = n.startswith("boss_")
		if boss and a.shape[1] == 4096: continue   # 관절 시트(칸 256)는 처음부터 그림자가 없다
		if n in ("boss_leviathan", "enemy_shade", "enemy_specter", "enemy_turret", "enemy_bat", "enemy_firedrake"): continue
		cell, foot = (192, 134) if boss else (96, 76); before = int((a[..., 3] > 0).sum())
		for cy in range(0, a.shape[0], cell):
			for cx in range(0, a.shape[1], cell):
				c = a[cy:cy + cell, cx:cx + cell]
				if n in PLATE_COLS:
					y0 = PLATES[n][1] - 5; c[flood_mask(near(c, PLATE_COLS[n]), c[..., 3] < 128, y0)] = 0
				y0 = foot - 9 if boss else 62
				for _ in range(2): c[thin(c, y0, 5 if n in ("enemy_skeleton", "enemy_automaton") else 3)] = 0
				if n == "enemy_automaton": c[_dark_floor(c, 64)] = 0
				for (ex, ey, x0, t0, x1, t1) in LEFTOVER.get(n, []):
					if (ex, ey) == (cx // cell, cy // cell): c[t0:t1, x0:x1] = 0
				l, k = nd.label(c[..., 3] > 0, np.ones((3, 3)))   # 바닥에 남은 부스러기
				for i in range(1, k + 1):
					ys, xs = np.nonzero(l == i); br = c[ys, xs, :3].astype(int)
					if ys.min() >= y0 - (8 if n == "boss_undertaker" else 2) and len(ys) < (110 if n == "boss_undertaker" else 26) and (br.max(1) - br.min(1)).max() < 70: c[l == i] = 0
		k = before - int((a[..., 3] > 0).sum())
		if k: Image.fromarray(a).save(p)
		print(n, "지운 점", k)


if __name__ == "__main__":
	if sys.argv[1:] == ["unshadow"]: unshadow_all(); sys.exit()
	for n in sys.argv[1:] or ["warden", "librarian"]:
		save(n, {"warden": Warden, "librarian": Librarian}[n]().sheet())
