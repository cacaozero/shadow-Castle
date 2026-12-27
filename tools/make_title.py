# 시작(타이틀) 화면 도트 그림 만들기 (PIL)
#   python3 tools/make_title.py   (numpy 필요)
# 만드는 것 (게임에서 3배로 그린다, 화면 1152x648 = 384x216 x3):
#   assets/title/title_bg.png      노을 하늘·안개 골짜기·바위 언덕 위 성·단풍나무·앞 절벽 (384x216)
#   assets/title/title_logo.png    "그림자 성" 도트 로고 + SHADOW CASTLE + 칼 장식 (투명, 로고만)
#   assets/title/title_panel.png   메뉴 뒤 고딕 액자 (NinePatch, 48x48, 모서리 16)
#   assets/title/title_cursor.png  고른 줄 옆 작은 칼 (12x7)
#   assets/title/title_party.png   절벽 끝에 선 주인공 4명 뒷모습 (32x40 칸, 4프레임 x 4행, 행 = arden borg lisel ian)
# 글자는 갈무리11 Bold (OFL, assets/fonts/Galmuri11-Bold.ttf).
# 움직이는 것(불씨, 박쥐, 안개, 횃불)은 pixelfx 시트(assets/fx/title_*)로 따로 재생한다.
import os
import sys
import math
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "title")
FONT = os.path.join(ROOT, "assets", "fonts", "Galmuri11-Bold.ttf")
W, H = 384, 216

BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def hexc(h, a=255):
	h = h.lstrip("#")
	return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, t):
	return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(4))


def dith(x, y, t):
	# t(0..1) 만큼 두 번째 색을 쓰는 바이어 디더
	return (BAYER[y & 3][x & 3] + 0.5) / 16.0 < t


class Pix:
	def __init__(self, w, h, bg=None):
		self.im = Image.new("RGBA", (w, h), bg if bg else (0, 0, 0, 0))
		self.p = self.im.load()
		self.w, self.h = w, h

	def put(self, x, y, c):
		if 0 <= x < self.w and 0 <= y < self.h and c is not None:
			if len(c) == 4 and c[3] < 255:
				o = self.p[x, y]
				a = c[3] / 255.0
				self.p[x, y] = (int(o[0] + (c[0] - o[0]) * a), int(o[1] + (c[1] - o[1]) * a), int(o[2] + (c[2] - o[2]) * a), max(o[3], c[3]))
			else:
				self.p[x, y] = c

	def get(self, x, y):
		if 0 <= x < self.w and 0 <= y < self.h:
			return self.p[x, y]
		return None

	def rect(self, x0, y0, x1, y1, c):
		for y in range(y0, y1):
			for x in range(x0, x1):
				self.put(x, y, c)


# ---------------------------------------------------------------- 노을 골짜기 배경 (2026-12-27, 사용자가 준 참고 그림 두 장의 분위기)
# 보랏빛 노을 하늘과 구름, 왼쪽 큰 산, 안개 낀 골짜기의 호수와 숲, 오른쪽 바위 언덕 위 성(왼쪽 노을빛을 받음),
# 오른쪽 가장자리 단풍나무, 앞쪽 절벽(주인공 4명이 서는 자리는 cliff_top, main.gd _add_party 자리와 맞춤).
# numpy로 칠한 뒤 바이어 디더 + 72색으로 줄여 도트로 만든다.
GX, GY = 262.0, 112.0
YY, XX = np.mgrid[0:H, 0:W].astype(np.float32)
BAY = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]], np.float32)

def C(h):
	h = h.lstrip("#")
	return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)

def grad(stops, t):
	t = np.clip(t, 0, 1)
	out = np.zeros(t.shape + (3,), np.float32)
	for i in range(len(stops) - 1):
		t0, c0 = stops[i]; t1, c1 = stops[i + 1]
		m = (t >= t0) & (t <= t1)
		k = ((t - t0) / (t1 - t0))[..., None]
		out[m] = (C(c0) * (1 - k) + C(c1) * k)[m]
	return out

def noise(cx, cy, seed):
	rng = np.random.default_rng(seed)
	gw, gh = W // cx + 3, H // cy + 3
	g = (rng.random((gh, gw)) * 255).astype(np.uint8)
	im = Image.fromarray(g, "L").resize((gw * cx, gh * cy), Image.BICUBIC)
	return np.asarray(im, np.float32)[:H, :W] / 255.0

def fbm(cells, seed):
	tot = 0; s = 0
	for i, (cx, cy, w) in enumerate(cells):
		tot = tot + noise(cx, cy, seed + i * 7) * w; s += w
	return tot / s

def ss(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)

def blend(img, a, col):
	a = np.clip(a, 0, 1)[..., None]
	if np.ndim(col) == 1:
		col = col[None, None, :]
	img[:] = img * (1 - a) + col * a

def poly_mask(pts):
	from PIL import ImageDraw
	m = Image.new("L", (W, H), 0)
	ImageDraw.Draw(m).polygon([(float(x), float(y)) for x, y in pts], fill=255)
	return np.asarray(m, np.float32) / 255.0

# ---------------------------------------------------------------- 하늘
def sky(img):
	t = YY / 122.0
	base = grad([(0, "#0f0d27"), (0.3, "#1c1840"), (0.55, "#30285a"), (0.75, "#4c3a6c"), (0.9, "#74507a"), (1.0, "#9a6282")], t)
	warm = grad([(0, "#2e2552"), (0.45, "#74507e"), (0.75, "#c07c88"), (0.92, "#eea58e"), (1.0, "#ffd2a4")], t)
	g = np.exp(-(((XX - GX) / 95.0) ** 2 + ((YY - GY) / 52.0) ** 2))
	img[:] = base * (1 - g[..., None] * 0.9) + warm * (g[..., None] * 0.9)
	# 빛줄기
	ang = np.arctan2(YY - GY, XX - GX)
	rays = (np.sin(ang * 23.0) * 0.5 + 0.5) ** 6 * (np.sin(ang * 9.0 + 1.3) * 0.5 + 0.5)
	r = np.hypot(XX - GX, (YY - GY) * 1.4)
	rays *= np.exp(-r / 120.0) * (YY < GY)
	blend(img, rays * 0.22, C("#ffd8b0"))
	# 별 몇 개 (위쪽만)
	rnd = random.Random(9)
	for _ in range(40):
		x = rnd.randrange(W); y = int(rnd.random() ** 2 * 40)
		if math.hypot(x - GX, y - GY) > 120:
			img[y, x] = img[y, x] * 0.4 + C("#a8a0d0") * 0.6
	return g

def clouds(img, g):
	d = fbm([(72, 9, 1.0), (36, 6, 0.55), (16, 4, 0.3), (8, 3, 0.15)], 21)
	band = ss(4, 22, YY) * (1 - ss(96, 112, YY))
	dens = ss(0.5, 0.66, d) * band
	below = np.roll(dens, -2, axis=0)
	lit = np.clip((dens - below) * 3.5, 0, 1)        # 아래 가장자리 = 노을빛
	top = np.clip((dens - np.roll(dens, 2, axis=0)) * 3.0, 0, 1)
	dark = grad([(0, "#1a1636"), (1, "#3a2c56")], YY / 110.0)
	midc = grad([(0, "#2e2650"), (1, "#5c4470")], YY / 110.0)
	col = dark * (1 - dens[..., None] * 0.4) + midc * (dens[..., None] * 0.4)
	warm = C("#c88a94") * (1 - g[..., None]) + C("#ffd0a2") * g[..., None]
	k = (lit * (0.35 + 0.65 * g) + g * dens * 0.55)[..., None]
	col = col * (1 - np.clip(k, 0, 1)) + warm * np.clip(k, 0, 1)
	col = col * (1 - top[..., None] * 0.25)
	blend(img, dens * 0.95, col)

# ---------------------------------------------------------------- 먼 산
def ridge_line(base, amp, seed, peaks):
	rnd = random.Random(seed)
	v = 0.0; ys = np.zeros(W, np.float32)
	for x in range(W):
		v += rnd.uniform(-1.0, 1.0); v *= 0.95
		y = base + v
		for (px, ph, pw) in peaks:
			y -= max(0.0, ph * (1.0 - abs(x - px) / pw))
		ys[x] = y
	return ys

def mountains(img, g):
	# 아주 먼 산맥 (흐릿한 보랏빛)
	ys = ridge_line(124, 0, 4, [(150, 10, 40), (205, 7, 30), (360, 22, 40), (330, 14, 30), (100, 6, 30)])
	m = YY >= ys[None, :]
	far = grad([(0, "#6a5688"), (1, "#8a6a90")], g)
	blend(img, m * 0.85, far)
	edge = m & ~(np.roll(m, 1, axis=0))
	blend(img, edge * g * 1.0, C("#e8b0a0"))
	# 왼쪽 큰 산 (로고 아래로 비스듬히)
	ys2 = np.zeros(W, np.float32)
	rnd = random.Random(12); v = 0
	for x in range(W):
		v += rnd.uniform(-0.8, 0.8); v *= 0.9
		if x < 46:
			y = 66 - x * 0.35
		else:
			y = 50 + (x - 46) * 0.42 + 6 * math.sin(x * 0.08)
		ys2[x] = y + v
	m2 = YY >= ys2[None, :]
	tex = fbm([(40, 6, 1), (12, 3, 0.6), (5, 2, 0.4)], 33)
	# 비스듬한 결 (빛 받는 오른쪽 비탈)
	stri = (np.sin((XX * 0.9 - YY * 1.6) * 0.35 + tex * 6) * 0.5 + 0.5)
	depth = np.clip((YY - ys2[None, :]) / 60.0, 0, 1)
	mc = grad([(0, "#4c3e6c"), (0.5, "#3a3058"), (1, "#2e2850")], depth)
	lit = np.clip(stri * 0.6 + (tex - 0.5), 0, 1) * (1 - depth) * 0.6
	mc = mc * (1 - lit[..., None]) + C("#6c5a86") * lit[..., None]
	# 산 아래는 안개로 흐려짐
	haze = ss(95, 132, YY)
	mc = mc * (1 - haze[..., None] * 0.75) + C("#8a74a0") * (haze[..., None] * 0.75)
	blend(img, m2 * 1.0, mc)
	e2 = m2 & ~np.roll(m2, 1, axis=0)
	blend(img, e2 * 0.7, C("#8a6c96"))

def fog(img, y0, y1, a, col, seed, cx=48, cy=6):
	n = fbm([(cx, cy, 1), (cx // 2, max(2, cy // 2), 0.5)], seed)
	band = np.clip(1 - np.abs(YY - (y0 + y1) / 2) / ((y1 - y0) / 2), 0, 1)
	blend(img, ss(0.3, 0.75, n) * band * a, C(col))

# ---------------------------------------------------------------- 골짜기 (호수, 숲)
def valley(img, g):
	vm = YY >= 128
	vc = grad([(0, "#5e4c7c"), (0.4, "#3a3256"), (1, "#1e1a32")], (YY - 128) / 70.0)
	blend(img, vm * 1.0, vc)
	# 굽이치는 호수 (하늘을 비춤)
	n = fbm([(30, 5, 1), (12, 3, 0.5)], 55)
	lake = (n > 0.56) & (YY > 133) & (YY < 168) & (XX > 96) & (XX < 290)
	lake &= (np.abs(XX - 190 - (YY - 140) * 1.5) < 90)
	refl_y = np.clip(2 * 126 - YY, 0, H - 1).astype(int)
	rc = img[refl_y, XX.astype(int)] * 0.0
	sk = grad([(0, "#9a6282"), (1, "#3e3062")], (YY - 128) / 50.0)
	warm = C("#f0b090")
	gl = np.exp(-((XX - GX) / 26.0) ** 2) * np.exp(-(YY - 130) / 30.0)
	rc = sk * (1 - gl[..., None]) + warm * gl[..., None]
	rip = (np.sin(YY * 2.6 + np.sin(XX * 0.3) * 1.5) > 0.75)
	rc = rc * (1 - rip[..., None] * 0.18)
	blend(img, lake * 0.95, rc)
	return lake

def pine(img, x, y, h, col, lit, rnd):
	w = h * 0.38
	for i in range(int(h)):
		yy = int(y - i)
		half = w * (1 - i / h) * (0.75 + 0.25 * ((i % 3) == 0))
		for xx in range(int(x - half), int(x + half) + 1):
			if 0 <= xx < W and 0 <= yy < H:
				c = col
				if xx < x - half + 1.2 and lit is not None:
					c = lit
				img[yy, xx] = c
	for i in range(2):
		if 0 <= int(x) < W and 0 <= int(y + i) < H:
			img[int(y + i), int(x)] = col

def forest(img, g):
	rnd = random.Random(77)
	rows = [(142, 0.12, "#463c62", "#6a5680", 4, 7), (152, 0.25, "#36304e", "#5a4a6c", 5, 9),
		(164, 0.45, "#262a3c", "#3e4c56", 7, 13), (178, 0.65, "#1c2430", "#33464a", 9, 17), (194, 0.85, "#141a22", "#2a3c3a", 12, 22), (210, 0.9, "#10141c", "#22302e", 14, 26)]
	for (yb, dens, col, lit, h0, h1) in rows:
		cc = C(col); lc = C(lit)
		x = rnd.uniform(0, 6)
		while x < W:
			if rnd.random() < dens + 0.35:
				pine(img, x, yb + rnd.uniform(-4, 4), rnd.uniform(h0, h1), cc, lc, rnd)
			x += rnd.uniform(2.5, 6.0) * (1.0 + (1 - dens) * 0.6)
		fog(img, yb - 6, yb + 4, 0.28, "#8a78a2", int(yb))

# ---------------------------------------------------------------- 성이 선 바위 언덕
CX, BASE = 316, 124

def facets(m, npts, seed, sx=1.0, sy=1.0):
	# 바위 조각: 가까운 점끼리 나눈 면 (번호, 경계 거리, 면 안 위치)
	rng = np.random.default_rng(seed)
	ys, xs = np.nonzero(m > 0.5)
	idx = rng.choice(len(xs), npts, replace=False)
	px, py = xs[idx].astype(np.float32), ys[idx].astype(np.float32)
	d = np.hypot((XX[..., None] - px) * sx, (YY[..., None] - py) * sy)
	o = np.argsort(d, axis=2)
	n1, n2 = o[..., 0], o[..., 1]
	d1 = np.take_along_axis(d, n1[..., None], 2)[..., 0]
	d2 = np.take_along_axis(d, n2[..., None], 2)[..., 0]
	return n1, d2 - d1, XX - px[n1], YY - py[n1]

def rock_shade(m, n1, gap, ox, oy, lightx, seed, ramp, side_k=0.6):
	rng = np.random.default_rng(seed + 1)
	cell = rng.random(n1.max() + 1).astype(np.float32)
	side = np.clip(1 - (XX - lightx) / 110.0, 0, 1)
	k = side * side_k + cell[n1] * 0.45 - 0.1
	k = k + np.clip(-(ox + oy) / 14.0, -0.25, 0.25)     # 면 안에서 왼쪽 위가 밝다
	k = np.round(np.clip(k, 0, 1) * 5) / 5.0
	rc = grad(ramp, k)
	rc[gap < 1.1] *= 0.55
	hi = (gap >= 1.1) & (gap < 2.0) & (ox < 0) & (oy < 0)
	rc[hi] = rc[hi] * 0.7 + C("#b08a96") * 0.3 * side[hi][..., None] + rc[hi] * 0.3 * (1 - side[hi][..., None])
	return rc

def crag(img, g):
	rnd = random.Random(8)
	pts = [(250, 216), (258, 186), (264, 168), (270, 150), (276, 138), (284, 128), (300, 124), (340, 123), (356, 127), (366, 136), (374, 150), (384, 158), (384, 216)]
	m = poly_mask(pts)
	n1, gap, ox, oy = facets(m, 120, 3, 1.5, 0.55)
	rc = rock_shade(m, n1, gap, ox, oy, 262, 3, [(0, "#16122a"), (0.3, "#262040"), (0.55, "#3c3256"), (0.8, "#5c4c70"), (1, "#8a6a82")])
	depth = ss(150, 205, YY)
	rc = rc * (1 - depth[..., None] * 0.5) + C("#3a3252") * depth[..., None] * 0.5
	blend(img, m, rc)
	for _ in range(14):
		x = rnd.uniform(266, 384); y = rnd.uniform(134, 178)
		if m[int(y), int(min(383, x))] > 0.5:
			pine(img, x, y, rnd.uniform(6, 11), C("#151a26"), C("#2c3640"), rnd)
	return m

def castle(img, g):
	# 성: 왼쪽(노을)에서 빛을 받는 돌벽, 뾰족한 원뿔 지붕, 따뜻한 창
	L, M, D, DD = C("#4e4270"), C("#2a2444"), C("#1a1630"), C("#100c1c")
	RL, RM, RD, RIM = C("#3e3462"), C("#1c1832"), C("#110e22"), C("#e8aa9c")
	WIN, WIN2, WOFF = C("#ffc46a"), C("#d8682e"), C("#1a1628")
	rnd = random.Random(31)

	def wall(x0, y0, x1, y1, wins=True, lit_frac=0.35):
		for y in range(y0, y1):
			for x in range(x0, x1):
				if not (0 <= x < W and 0 <= y < H):
					continue
				f = (x - x0) / max(1, (x1 - x0 - 1))
				c = L if f < lit_frac else M
				if x == x1 - 1:
					c = D
				if x == x0:
					c = c * 0.5 + RIM * 0.5 if g[y, x] > 0.2 else L
				if (y - y0) % 7 == 6 and x != x0:
					c = c * 0.82
				img[y, x] = c
		if wins:
			for y in range(y0 + 4, y1 - 4, 8):
				for x in range(x0 + 2, x1 - 2, 4):
					r = rnd.random()
					if r > 0.55:
						continue
					cw = WIN if r < 0.25 else (WIN2 if r < 0.36 else WOFF)
					if 0 <= x < W:
						img[y, x] = cw; img[y + 1, x] = cw * 0.8 if r < 0.5 else WOFF

	def cone(x0, x1, ytop, ybase, flag=False):
		cx = (x0 + x1 - 1) / 2.0
		half = (x1 - x0) / 2.0 + 1.0
		h = ybase - ytop
		for i in range(h):
			y = ybase - 1 - i
			w = half * (1 - i / h) ** 1.05
			xa, xb = int(round(cx - w)), int(round(cx + w))
			for x in range(xa, xb + 1):
				if 0 <= x < W and 0 <= y < H:
					c = RL if x < cx else RM
					if x == xb:
						c = RD
					if x == xa:
						c = RL * 0.4 + RIM * 0.6
					if i % 4 == 3:
						c = c * 0.85
					img[y, x] = c
		# 처마
		for x in range(x0 - 1, x1 + 1):
			if 0 <= x < W:
				img[ybase, x] = RD
		tip = int(round(cx))
		for k in range(1, 4):
			img[ytop - k, tip] = DD
		if flag:
			for k in range(4):
				for j in range(3 - k // 2):
					img[ytop - 3 + j, tip + 1 + k] = C("#8a1c28") if j else C("#c83a3a")

	def crenels(x0, x1, y):
		for x in range(x0, x1):
			if (x - x0) % 3 != 2 and 0 <= x < W:
				img[y - 1, x] = L if x < x0 + 3 else M
				img[y - 2, x] = L if x < x0 + 3 else M

	b = BASE
	# 성벽과 아래 건물
	wall(268, b - 8, 282, b + 10, lit_frac=0.6); cone(267, 283, b - 18, b - 8)
	wall(278, b - 14, 372, b + 4, wins=False); crenels(278, 372, b - 14)
	# 가장자리 탑들
	wall(280, b - 38, 290, b - 14, lit_frac=0.5); cone(279, 291, b - 56, b - 38)
	wall(352, b - 34, 362, b - 14); cone(351, 363, b - 50, b - 34)
	wall(362, b - 24, 370, b - 14); cone(361, 371, b - 36, b - 24)
	wall(292, b - 50, 300, b - 30); cone(291, 301, b - 66, b - 50)
	# 본관
	wall(298, b - 62, 336, b - 14); crenels(298, 336, b - 62)
	wall(336, b - 50, 350, b - 14); cone(335, 351, b - 70, b - 50)
	wall(302, b - 78, 312, b - 62); cone(301, 313, b - 96, b - 78)
	wall(324, b - 74, 333, b - 62); cone(323, 334, b - 90, b - 74)
	# 가장 높은 탑
	wall(311, b - 96, 323, b - 62); crenels(311, 323, b - 96)
	cone(310, 324, b - 114, b - 98, flag=True)
	wall(312, b - 98, 322, b - 96, wins=False)
	# 성문
	for y in range(b - 6, b + 4):
		for x in range(306, 312):
			img[y, x] = DD if y > b - 5 or 307 <= x <= 310 else D
	img[b - 6, 308] = WIN2; img[b - 6, 309] = WIN2

def autumn_tree(img, g):
	# 오른쪽 가장자리 큰 단풍나무 (줄기 + 위쪽을 덮는 가지와 잎)
	rnd = random.Random(5)
	T0, T1, T2 = C("#140e1a"), C("#241a26"), C("#3a2a34")
	leaves = []

	def branch(x, y, ang, length, width, depth):
		for i in range(int(length)):
			px = x + math.cos(ang) * i; py = y - math.sin(ang) * i
			wv = max(1, int(width * (1 - 0.5 * i / length) + 0.5))
			for k in range(-wv // 2, wv - wv // 2):
				xx, yy = int(px + k * math.sin(ang)), int(py + k * math.cos(ang))
				if 0 <= xx < W and 0 <= yy < H:
					img[yy, xx] = T1 if k < 0 else T0
					if k == -wv // 2 and wv > 2:
						img[yy, xx] = T2
		ex = x + math.cos(ang) * length; ey = y - math.sin(ang) * length
		if depth > 0:
			branch(ex, ey, ang + rnd.uniform(0.25, 0.6), length * 0.68, width * 0.62, depth - 1)
			branch(ex, ey, ang - rnd.uniform(0.2, 0.55), length * 0.62, width * 0.6, depth - 1)
		else:
			leaves.append((ex, ey))
	# 줄기
	for y in range(40, H):
		w = 12 + (y - 40) * 0.06
		x0 = W - w + 3 * math.sin(y * 0.05)
		for x in range(int(x0), W):
			k = (x - x0) / w
			c = T2 if k < 0.15 else (T1 if k < 0.5 else T0)
			if (int(y * 0.7 + x * 0.3) % 9) == 0:
				c = T0
			img[y, x] = c
	branch(W - 8, 70, math.radians(104), 34, 6, 4)
	branch(W - 6, 52, math.radians(140), 24, 5, 3)
	branch(W - 10, 110, math.radians(150), 16, 4, 2)
	n = fbm([(4, 4, 1), (2, 2, 0.8)], 61)
	lm = np.zeros((H, W), np.float32)
	clumps = []
	for (lx, ly) in leaves:
		for _ in range(5):
			clumps.append((lx + rnd.uniform(-8, 8), ly + rnd.uniform(-6, 5), rnd.uniform(3.5, 6.5)))
	for (lx, ly, r) in [(372, 16, 14), (352, 6, 10), (380, 42, 10), (376, 96, 6), (380, 120, 6)]:
		for _ in range(8):
			clumps.append((lx + rnd.uniform(-r, r), ly + rnd.uniform(-r * 0.7, r * 0.7), rnd.uniform(4, 7)))
	lit = np.zeros((H, W), np.float32) - 1
	for (cx, cy, r) in clumps:
		dd = np.hypot(XX - cx, (YY - cy) * 1.2) / r
		inside = (dd + (n - 0.5) * 0.7) < 1.0
		# 덩어리마다 왼쪽 위가 밝음 (나중 것이 앞)
		v = np.clip(0.75 - ((XX - cx) + (YY - cy)) / (r * 1.6), 0, 1)
		lit = np.where(inside, v, lit)
	leaf = lit >= 0
	k = np.round(np.clip(lit, 0, 1) * 4) / 4.0
	lc = grad([(0, "#3a1218"), (0.25, "#6a201e"), (0.5, "#9c3824"), (0.75, "#cc602c"), (1, "#f09a44")], k)
	img[leaf] = lc[leaf]
	# 흩날리는 잎
	for _ in range(26):
		x = rnd.uniform(220, 380); y = rnd.uniform(20, 200)
		img[int(y), int(x)] = C("#e08a3c") if rnd.random() < 0.6 else C("#a84428")

def shrubs(img, g, x0, x1, y0, seed, scale=1.0):
	rnd = random.Random(seed)
	n = fbm([(5, 5, 1), (3, 3, 0.6)], seed)
	lm = np.zeros((H, W), np.float32)
	for _ in range(int((x1 - x0) / 8)):
		cx = rnd.uniform(x0, x1); cy = rnd.uniform(y0, y0 + 14); r = rnd.uniform(6, 12) * scale
		lm = np.maximum(lm, np.clip(1 - np.hypot(XX - cx, (YY - cy) * 1.1) / r, 0, 1))
	m = (lm * 0.9 + n * 0.5) > 0.72
	shade = lm * 0.5 + (n - 0.5) * 0.9 + np.clip((np.roll(lm, 2, axis=0) - lm) * 3, 0, 1) * 0.5
	lc = grad([(0, "#2a1016"), (0.4, "#5a1e1c"), (0.6, "#8a3420"), (0.8, "#c0602c"), (1, "#ee9a44")], shade)
	img[m] = lc[m]

# ---------------------------------------------------------------- 앞쪽 절벽
CLF = ["#0e0b16", "#17121f", "#211a2b", "#2e2438", "#40324a", "#58445c", "#7a5c6c"]

def cliff_top():
	rnd = random.Random(5)
	top = []
	for x in range(W):
		y = 184 + 3.0 * math.sin(x * 0.045) + 1.5 * math.sin(x * 0.13) + rnd.uniform(-0.5, 0.5)
		if x < 60:
			y -= (60 - x) * 0.35
		top.append(int(y))
	return top

def cliff(img, g):
	top = cliff_top()
	edge = 292
	tt = np.zeros(W, np.float32) + 999
	for x in range(W):
		if x > edge + 6:
			continue
		ty = top[x]
		if x > edge:
			ty += (x - edge) * 5
		if x > edge - 14:
			ty += max(0, int((x - (edge - 14)) * 0.35))
		tt[x] = ty
	m = YY >= tt[None, :]
	n = fbm([(12, 5, 1), (6, 3, 0.6), (3, 2, 0.4)], 101)
	d = YY - tt[None, :]
	k = np.clip(0.55 - d / 40.0 + (n - 0.5) * 0.7, 0, 1)
	strata = (np.sin(YY * 0.9 + n * 8) > 0.82)
	n1, gap, ox, oy = facets(m, 150, 13, 0.8, 1.3)
	cc = rock_shade(m, n1, gap, ox, oy, 330, 13, [(0, CLF[0]), (0.3, CLF[1]), (0.55, CLF[2]), (0.8, CLF[3]), (1, CLF[4])], 0.35)
	fade = np.clip(d / 30.0, 0, 1)
	cc = cc * (1 - fade[..., None] * 0.45) + C(CLF[0]) * fade[..., None] * 0.45
	# 오른쪽 절벽 면 (노을을 받음)
	face = np.clip(1 - (edge + 6 - XX) / 12.0, 0, 1) * (d > 2)
	cc = cc * (1 - face[..., None] * 0.5) + C(CLF[5]) * face[..., None] * 0.5
	top_e = (d >= 0) & (d < 1)
	blend(img, m * 1.0, cc)
	img[top_e] = C(CLF[6]) * 0.6 + C("#e0a090") * 0.4
	img[(d >= 1) & (d < 2)] = C(CLF[4])
	# 이끼
	moss = (n > 0.6) & (d >= 1) & (d < 5)
	img[moss] = C("#2e3a2a")
	img[moss & (d < 2.5)] = C("#4e5e36")
	# 풀과 금
	rnd = random.Random(6)
	for x in range(0, edge, 2):
		if rnd.random() < 0.45:
			hh = rnd.randrange(1, 5)
			for i in range(hh):
				c = C("#6a6a40") if i == hh - 1 else C("#3a4030")
				xx = x + (1 if i >= 2 else 0)
				img[int(tt[x]) - 1 - i, xx] = c
	for _ in range(24):
		x = rnd.randrange(10, edge)
		y = rnd.randrange(int(tt[x]) + 5, H)
		for i in range(rnd.randrange(3, 8)):
			if y + i < H:
				img[y + i, x + i // 3] = C(CLF[0])
	# 왼쪽 끝 단풍 덤불
	shrubs(img, g, 0, 26, 168, 141, 1.0)
	return tt

def foreground_rocks(img, g):
	# 오른쪽 아래 앞 바위와 단풍 덤불 (골짜기 너머가 아닌 앞쪽)
	shrubs(img, g, 300, 384, 178, 151, 1.2)
	pts = [(296, 216), (304, 204), (322, 198), (344, 200), (360, 194), (384, 192), (384, 216)]
	m = poly_mask(pts)
	n = fbm([(8, 4, 1), (4, 2, 0.5)], 161)
	k = np.clip(0.8 - (YY - 194) / 22.0 + (n - 0.5) * 0.8, 0, 1)
	rc = grad([(0, CLF[0]), (0.4, CLF[2]), (0.7, CLF[3]), (0.9, CLF[5]), (1, CLF[6])], k)
	blend(img, m, rc)

def quantize(img, ncol=72):
	b = (BAY[(YY.astype(int) & 3), (XX.astype(int) & 3)] + 0.5) / 16.0 - 0.5
	q = np.clip(img + b[..., None] * 14.0, 0, 255).astype(np.uint8)
	im = Image.fromarray(q, "RGB").quantize(colors=ncol, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
	return im.convert("RGBA")

def make_bg():
	img = np.zeros((H, W, 3), np.float32)
	g = sky(img)
	clouds(img, g)
	mountains(img, g)
	fog(img, 114, 136, 0.5, "#a08aae", 5)
	valley(img, g)
	forest(img, g)
	crag(img, g)
	castle(img, g)
	fog(img, 156, 188, 0.32, "#8c7aa6", 7, 40, 5)
	fog(img, 180, 214, 0.38, "#7a6a96", 8, 36, 5)
	autumn_tree(img, g)
	cliff(img, g)
	foreground_rocks(img, g)
	return quantize(img)


# ---------------------------------------------------------------- 주인공 4명 뒷모습 (절벽 끝에서 성을 바라봄)
# 그림 하나 = 32x40, 발밑 y 39. 4프레임: 망토·머리카락·목도리가 바람에 흔들리고 리젤 지팡이 구슬이 깜빡인다.
FIG_W, FIG_H = 32, 40
OUTL = hexc("#0a0716")
RIM = hexc("#f0b494")      # 노을빛 테두리 (성 쪽 = 오른쪽에서 빛이 옴: 윗면·오른쪽 면)
RIM2 = hexc("#a06a78")
SHADE = hexc("#140f26")


class Fig:
	def __init__(self):
		self.px = {}

	def put(self, x, y, col):
		if 0 <= x < FIG_W and 0 <= y < FIG_H:
			self.px[(x, y)] = col

	def rect(self, x0, y0, x1, y1, col):
		for y in range(y0, y1):
			for x in range(x0, x1):
				self.put(x, y, col)

	def ell(self, cx, cy, rx, ry, col):
		for y in range(int(cy - ry - 1), int(cy + ry + 2)):
			for x in range(int(cx - rx - 1), int(cx + rx + 2)):
				if ((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2 <= 1.0:
					self.put(x, y, col)

	def poly(self, pts, col):
		ys = [p[1] for p in pts]
		for y in range(int(min(ys)), int(max(ys)) + 1):
			yc = y + 0.5
			xs = []
			n = len(pts)
			for i in range(n):
				x0, y0 = pts[i]
				x1, y1 = pts[(i + 1) % n]
				if (y0 <= yc < y1) or (y1 <= yc < y0):
					xs.append(x0 + (yc - y0) * (x1 - x0) / (y1 - y0))
			xs.sort()
			for i in range(0, len(xs) - 1, 2):
				for x in range(int(round(xs[i])), int(round(xs[i + 1]))):
					self.put(x, y, col)

	def line(self, x0, y0, x1, y1, col):
		n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
		for i in range(n + 1):
			t = i / float(n)
			self.put(int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), col)

	def finish(self, glow=()):
		im = Image.new("RGBA", (FIG_W, FIG_H), (0, 0, 0, 0))
		p = im.load()
		mask = set(self.px.keys())
		for (x, y), col in self.px.items():
			# 노을을 등진 등 쪽: 저녁빛으로 어둡게 (빛나는 구슬만 그대로)
			self.px[(x, y)] = col if (x, y) in glow else mix(col, SHADE, 0.42)
			p[x, y] = self.px[(x, y)]
		# 노을빛 테두리: 위나 오른쪽이 비어 있는 칸
		for (x, y) in mask:
			if (x, y) in glow:
				continue
			up = (x, y - 1) not in mask
			right = (x + 1, y) not in mask
			if up and (x + 1, y - 1) not in mask:
				p[x, y] = mix(self.px[(x, y)], RIM, 0.7)
			elif up:
				p[x, y] = mix(self.px[(x, y)], RIM2, 0.5)
			elif right and y < FIG_H - 6:
				p[x, y] = mix(self.px[(x, y)], RIM, 0.55)
		# 바깥 외곽선
		for (x, y) in list(mask):
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				q = (x + dx, y + dy)
				if q not in mask and 0 <= q[0] < FIG_W and 0 <= q[1] < FIG_H:
					p[q[0], q[1]] = OUTL
		return im


def fig_arden(f, k):
	# 기사: 금발 뒷머리, 은빛 어깨 갑옷, 붉은 안감의 남색 망토, 왼팔(화면 왼쪽)에 방패, 오른손(화면 오른쪽)에 늘어뜨린 검
	sway = [0, 1, 1, 0][k]
	f.rect(13, 31, 15, 38, hexc("#262838")); f.rect(17, 31, 19, 38, hexc("#2c2e42"))      # 다리 (사이 틈)
	f.rect(12, 37, 15, 39, hexc("#1a1a26")); f.rect(17, 37, 20, 39, hexc("#1a1a26"))
	f.poly([(12, 13), (20, 13), (23 + sway, 33), (20 + sway, 35), (16 + sway, 34), (12 + sway, 35), (9 + sway, 33)], hexc("#18203e"))   # 망토 (아래로 퍼짐)
	f.line(9 + sway, 33, 12 + sway, 35, hexc("#6a1828")); f.line(20 + sway, 35, 23 + sway, 33, hexc("#6a1828"))
	f.line(23 + sway, 27, 23 + sway, 33, hexc("#6a1828"))
	f.line(16, 17, 16 + sway, 32, hexc("#10162e")); f.line(13, 20, 12 + sway, 31, hexc("#10162e"))
	f.ell(11.5, 14, 2.6, 2, hexc("#6a6e88")); f.ell(20.5, 14, 2.6, 2, hexc("#6a6e88"))   # 어깨 갑옷
	f.ell(16, 9, 2.8, 3, hexc("#a07e34"))          # 머리 (금발)
	for (hx, hy) in [(13, 9), (13, 11), (19, 9), (19, 11), (14, 12), (18, 12), (16 + sway, 12)]:
		f.put(hx, hy, hexc("#8a6a28"))
	f.put(15, 5, hexc("#a07e34")); f.put(17, 6, hexc("#a07e34"))
	f.rect(15, 12, 18, 13, hexc("#2a2c44"))         # 목깃
	f.poly([(5, 16), (10, 16), (10, 26), (7.5, 29), (5, 26)], hexc("#1c2648"))   # 방패 (화면 왼쪽)
	f.line(5, 16, 5, 26, hexc("#806020")); f.line(9, 16, 9, 26, hexc("#806020")); f.line(5, 16, 9, 16, hexc("#806020"))
	f.line(7, 18, 7, 25, hexc("#a8802a")); f.line(6, 20, 8, 20, hexc("#a8802a"))
	f.rect(22, 16, 24, 21, hexc("#3a3c52"))         # 오른팔
	f.rect(22, 21, 25, 22, hexc("#c09040"))          # 코등이
	f.line(23, 22, 24, 36, hexc("#9a9cb8"))          # 검날
	f.line(24, 22, 25, 36, hexc("#d0d2e8"))


def fig_borg(f, k):
	# 전사: 넓은 몸, 굽은 뿔 투구, 털 망토, 두 손으로 비스듬히 어깨에 멘 양날 도끼
	sway = [0, 0, 1, 1][k]
	f.rect(10, 31, 14, 38, hexc("#2a2018")); f.rect(18, 31, 22, 38, hexc("#2a2018"))
	f.rect(9, 37, 14, 39, hexc("#18120c")); f.rect(18, 37, 23, 39, hexc("#18120c"))
	f.poly([(9, 14), (23, 14), (25, 18), (26 + sway, 32), (22 + sway, 33), (16 + sway, 32), (10 + sway, 33), (6 + sway, 32), (7, 18)], hexc("#3a2816"))   # 털 망토
	for xx in range(7, 26, 2):
		f.put(xx + sway, 32 + (xx // 2) % 2, hexc("#2a1c10"))
	f.line(12, 18, 11 + sway, 31, hexc("#2a1c10")); f.line(19, 18, 20 + sway, 31, hexc("#2a1c10"))
	f.ell(8.5, 15, 3, 2.6, hexc("#5a4226")); f.ell(23.5, 15, 3, 2.6, hexc("#5a4226"))   # 어깨 털
	f.ell(16, 10, 3.8, 3.6, hexc("#40425a"))        # 투구
	f.line(16, 6, 16, 13, hexc("#2c2e40"))          # 투구 이음
	for (hx, hy) in [(12, 9), (11, 8), (10, 7), (9, 5), (9, 4), (10, 3)]:   # 왼쪽 뿔 (위로 굽음)
		f.put(hx, hy, hexc("#c8b890")); f.put(hx, hy + 1, hexc("#a89870"))
	for (hx, hy) in [(20, 9), (21, 8), (22, 7), (23, 5), (23, 4), (22, 3)]:
		f.put(hx, hy, hexc("#c8b890")); f.put(hx, hy + 1, hexc("#a89870"))
	f.rect(14, 13, 18, 15, hexc("#6a4420"))          # 뒤로 넘긴 붉은 수염 끝
	f.line(6, 26, 28, 5, hexc("#5a3a1e"))             # 도끼 자루 (몸 뒤에서 비스듬히)
	f.poly([(26, 2), (31, 1), (31, 9), (26, 8)], hexc("#7a7c96"))    # 양날 도끼 머리 (오른쪽 날)
	f.poly([(24, 5), (27, 3), (28, 9), (25, 10)], hexc("#7a7c96"))
	f.line(31, 1, 31, 9, hexc("#c8cadc")); f.line(26, 4, 28, 7, hexc("#4a4c62"))
	f.rect(5, 23, 8, 27, hexc("#4a4c60"))             # 아래 손 (쇠 팔목 보호대)
	f.rect(23, 15, 26, 18, hexc("#4a4c60"))           # 위 손


def fig_lisel(f, k):
	# 마법사: 끝이 꺾인 높은 마녀 모자, 등까지 내려오는 은빛 머리, 검은 망토, 오른손(화면 오른쪽) 지팡이와 푸른 구슬
	sway = [0, 1, 2, 1][k]
	f.rect(14, 32, 16, 39, hexc("#1c1a2a")); f.rect(17, 32, 19, 39, hexc("#1c1a2a"))
	f.poly([(12, 14), (20, 14), (23 + sway // 2, 35), (16, 36), (9 + sway // 2, 35)], hexc("#130f20"))    # 망토
	f.line(9 + sway // 2, 35, 23 + sway // 2, 35, hexc("#3a1e4a"))
	f.line(15, 22, 14 + sway // 2, 34, hexc("#0c0a16"))
	f.poly([(13, 10), (19, 10), (19 + sway, 25), (16, 27), (13 + sway, 25)], hexc("#8a8aa6"))   # 은빛 머리
	for yy in range(12, 25, 3):
		f.put(15 + sway // 2, yy, hexc("#6a6a88")); f.put(17 + sway // 2, yy + 1, hexc("#6a6a88"))
	f.poly([(7, 9), (25, 9), (23, 11), (9, 11)], hexc("#2a1a40"))               # 모자 챙
	f.poly([(12, 9), (20, 9), (17, 2), (15, 2)], hexc("#2a1a40"))               # 모자 꼭대기
	f.line(15, 2, 12 - sway // 2, 1, hexc("#2a1a40")); f.line(16, 3, 13 - sway // 2, 2, hexc("#2a1a40"))
	f.line(12, 8, 20, 8, hexc("#806020"))
	f.rect(21, 17, 23, 22, hexc("#1e1830"))           # 팔
	f.line(24, 5, 24, 39, hexc("#3a2818"))            # 지팡이
	f.line(23, 5, 25, 5, hexc("#5a4428"))
	orb = [hexc("#6ad8ff"), hexc("#8ae4ff"), hexc("#b8f2ff"), hexc("#8ae4ff")][k]
	f.ell(24, 3, 1.9, 1.9, orb)
	f.put(24, 2, hexc("#ffffff"))


def fig_ian(f, k):
	# 도적: 두건, 바람에 날리는 붉은 목도리, 짧은 회녹색 망토, 양손에 거꾸로 쥔 단검, 다리를 벌린 낮은 자세
	sway = [0, 1, 2, 1][k]
	f.poly([(12, 30), (14, 30), (12, 38), (9, 38)], hexc("#2a2620")); f.poly([(18, 30), (20, 30), (23, 38), (20, 38)], hexc("#2a2620"))
	f.rect(8, 37, 12, 39, hexc("#1a140e")); f.rect(20, 37, 24, 39, hexc("#1a140e"))
	f.poly([(11, 15), (21, 15), (23 + sway // 2, 31), (16, 30), (9 + sway // 2, 31)], hexc("#1e2a24"))   # 망토
	f.line(14, 18, 13, 29, hexc("#141e18")); f.line(18, 18, 19 + sway // 2, 29, hexc("#141e18"))
	f.ell(16, 11, 3.6, 4, hexc("#26322c"))            # 두건
	f.put(16, 6, hexc("#26322c")); f.put(15, 6, hexc("#26322c"))
	f.rect(12, 14, 21, 16, hexc("#8a1c22"))           # 목도리
	f.poly([(20, 14), (23 + sway, 13 + sway // 2), (27 + sway, 15 + sway), (22, 16)], hexc("#8a1c22"))   # 날리는 끝
	f.line(23 + sway, 16 + sway, 26 + sway, 18 + sway, hexc("#6a1218"))
	f.rect(8, 18, 10, 23, hexc("#2a2620")); f.rect(22, 18, 24, 23, hexc("#2a2620"))   # 팔
	f.line(8, 23, 6, 28, hexc("#c8c8dc")); f.line(23, 23, 25, 28, hexc("#c8c8dc"))   # 거꾸로 쥔 단검
	f.put(9, 23, hexc("#806020")); f.put(23, 23, hexc("#806020"))


PARTY = [fig_arden, fig_borg, fig_lisel, fig_ian]


def make_party():
	# 4행(아르덴·보르크·리젤·이안) x 4프레임, 칸 32x40
	out = Image.new("RGBA", (FIG_W * 4, FIG_H * 4), (0, 0, 0, 0))
	for r, fn in enumerate(PARTY):
		for k in range(4):
			f = Fig()
			fn(f, k)
			glow = set()
			if fn is fig_lisel:
				glow = {(x, y) for x in range(22, 27) for y in range(0, 5)}
			out.paste(f.finish(glow), (k * FIG_W, r * FIG_H))
	return out


# ---------------------------------------------------------------- 로고
LOGO_TOP = [hexc("#fff4e0"), hexc("#f0d8c8"), hexc("#d4b0c8"), hexc("#a888c8"), hexc("#8060b0"), hexc("#a02848"), hexc("#701830")]


def make_logo():
	font = ImageFont.truetype(FONT, 12)
	text = "그림자 성"
	m = Image.new("L", (120, 20), 0)
	d = ImageDraw.Draw(m)
	d.fontmode = "1"
	d.text((2, 2), text, font=font, fill=255)
	bb = m.getbbox()
	m = m.crop(bb)
	# 글자 한 도트 = 3x3 (게임에서 3배 → 9px)
	S = 3
	gw, gh = m.size[0] * S, m.size[1] * S
	PAD = 6
	LW = gw + PAD * 2
	lh = gh + PAD * 2
	sub_font = ImageFont.truetype(FONT, 12)
	c = Pix(max(LW, 160), lh + 22)
	ox = (c.w - gw) // 2
	oy = PAD
	mask = set()
	for y in range(m.size[1]):
		for x in range(m.size[0]):
			if m.getpixel((x, y)):
				for sy in range(S):
					for sx in range(S):
						mask.add((ox + x * S + sx, oy + y * S + sy))
	# 그림자 (오른쪽 아래 2칸, 짙은 보라)
	for (x, y) in mask:
		for (dx, dy) in ((2, 2), (1, 2), (2, 1)):
			if (x + dx, y + dy) not in mask:
				c.put(x + dx, y + dy, hexc("#12061a"))
	# 두 겹 외곽선
	ring1, ring2 = set(), set()
	for (x, y) in mask:
		for dx in (-1, 0, 1):
			for dy in (-1, 0, 1):
				q = (x + dx, y + dy)
				if q not in mask:
					ring1.add(q)
	for (x, y) in ring1:
		for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
			q = (x + dx, y + dy)
			if q not in mask and q not in ring1:
				ring2.add(q)
	for q in ring2:
		c.put(q[0], q[1], hexc("#2a0a22"))
	for q in ring1:
		c.put(q[0], q[1], hexc("#08030c"))
	# 글자 몸: 위는 달빛처럼 밝고 아래로 보라 → 핏빛, 윗면 하이라이트
	n = len(LOGO_TOP) - 1
	for (x, y) in mask:
		f = (y - oy) / float(gh - 1) * n
		i = int(f)
		t = f - i
		col = LOGO_TOP[min(n, i + 1)] if dith(x, y, t) else LOGO_TOP[min(n, i)]
		if (x, y - 1) not in mask:
			col = hexc("#ffffff") if y - oy < gh // 2 else LOGO_TOP[3]
		elif (x + 1, y) not in mask and (x, y + 1) in mask:
			col = mix(col, hexc("#000000"), 0.25)
		c.put(x, y, col)
	# 아래 칼 장식: 가로로 누운 칼 (손잡이 가운데, 양쪽으로 날)
	ly = oy + gh + 6
	cx = c.w // 2
	for x in range(cx - 74, cx + 75):
		dx = abs(x - cx)
		if dx < 4:
			continue
		if dx < 72:
			c.put(x, ly - 1, hexc("#c8c4dc") if dx < 66 else hexc("#8a86a8"))
			c.put(x, ly, hexc("#7a7698"))
			c.put(x, ly + 1, hexc("#3a3658"))
		elif dx < 74:
			c.put(x, ly, hexc("#7a7698"))
	for dy in range(-4, 5):
		for dx in (-1, 0, 1):
			c.put(cx + dx, ly + dy, hexc("#e0b050") if dx == 0 else hexc("#8a5a20"))
	for dx in range(-4, 5):
		c.put(cx + dx, ly - 2, hexc("#c8902c"))
		c.put(cx + dx, ly + 2, hexc("#c8902c"))
	c.put(cx, ly, hexc("#d02040"))
	# SHADOW CASTLE (작은 금빛 글자)
	sm = Image.new("L", (160, 16), 0)
	sd = ImageDraw.Draw(sm)
	sd.fontmode = "1"
	sd.text((1, 1), "SHADOW  CASTLE", font=sub_font, fill=255)
	sbb = sm.getbbox()
	sm = sm.crop(sbb)
	sx0 = (c.w - sm.size[0]) // 2
	sy0 = ly + 6
	for y in range(sm.size[1]):
		for x in range(sm.size[0]):
			if sm.getpixel((x, y)):
				c.put(sx0 + x + 1, sy0 + y + 1, hexc("#1a0812"))
				c.put(sx0 + x, sy0 + y, hexc("#f0c870") if y < sm.size[1] // 2 else hexc("#c08838"))
	return c.im.crop(c.im.getbbox())


# ---------------------------------------------------------------- 메뉴 액자 (NinePatch)
def make_panel():
	S = 48
	c = Pix(S, S)
	for y in range(S):
		for x in range(S):
			e = min(x, y, S - 1 - x, S - 1 - y)
			col = None
			if e == 0:
				col = hexc("#05030a")
			elif e == 1:
				col = hexc("#6a5c96") if (x < S // 2 and y < S // 2) else hexc("#3a3058")
			elif e == 2:
				col = hexc("#2a2244")
			elif e == 3:
				col = hexc("#05030a")
			else:
				col = hexc("#0a0716", 228)
			c.put(x, y, col)
	# 모서리 장식: 금빛 마름모와 핏빛 보석
	for (cx, cy) in ((5, 5), (S - 6, 5), (5, S - 6), (S - 6, S - 6)):
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				if abs(dx) + abs(dy) <= 4:
					col = hexc("#05030a")
					if abs(dx) + abs(dy) <= 3:
						col = hexc("#e0b050") if dx + dy < 0 else hexc("#8a5a20")
					if abs(dx) + abs(dy) <= 1:
						col = hexc("#d02040") if dx + dy < 1 else hexc("#701020")
					c.put(cx + dx, cy + dy, col)
	return c.im


def make_cursor():
	# 오른쪽을 가리키는 작은 칼 (12x7)
	c = Pix(12, 7)
	o = hexc("#08030c")
	rows = [
		"..o.........",
		".ogo........",
		"oggoossssso.",
		"ogGorwWWWWWo",
		"oggoossssso.",
		".ogo........",
		"..o.........",
	]
	pal = {"o": o, "g": hexc("#c8902c"), "G": hexc("#f0d070"), "r": hexc("#d02040"), "s": hexc("#8a86a8"), "w": hexc("#c8c4dc"), "W": hexc("#f4f2ff")}
	for y, row in enumerate(rows):
		for x, ch in enumerate(row):
			if ch in pal:
				c.put(x, y, pal[ch])
	return c.im


def main():
	os.makedirs(OUT, exist_ok=True)
	make_bg().save(os.path.join(OUT, "title_bg.png"))
	make_logo().save(os.path.join(OUT, "title_logo.png"))
	make_panel().save(os.path.join(OUT, "title_panel.png"))
	make_cursor().save(os.path.join(OUT, "title_cursor.png"))
	make_party().save(os.path.join(OUT, "title_party.png"))
	print("done:", OUT)


if __name__ == "__main__":
	main()
