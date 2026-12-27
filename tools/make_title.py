# 시작(타이틀) 화면 도트 그림 만들기 (PIL)
#   python tools/make_title.py [주인공 시트 폴더]
# 만드는 것 (게임에서 3배로 그린다, 화면 1152x648 = 384x216 x3):
#   assets/title/title_bg.png      밤하늘·핏빛 달·먼 산·그림자 성·바위 땅·돌기둥 (384x216)
#   assets/title/title_logo.png    "그림자 성" 도트 로고 + SHADOW CASTLE + 칼 장식 (투명, 로고만)
#   assets/title/title_panel.png   메뉴 뒤 고딕 액자 (NinePatch, 48x48, 모서리 16)
#   assets/title/title_cursor.png  고른 줄 옆 작은 칼 (12x7)
#   assets/title/title_heroes.png  주인공 4명 서기 동작 (96x96 칸, 4열 x 4행, 행 = arden borg lisel ian)
# 주인공 그림은 PixelLab 새 그림체 시트(assets/sprites/hd/player_<id>.png)의 서기 줄을 그대로 옮긴다.
# 글자는 갈무리11 Bold (OFL, assets/fonts/Galmuri11-Bold.ttf).
# 움직이는 것(불씨, 박쥐, 안개, 횃불)은 pixelfx 시트(assets/fx/title_*)로 따로 재생한다.
import os
import sys
import random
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


# ---------------------------------------------------------------- 색
SKY = [hexc(c) for c in ["#05040b", "#090716", "#0e0b22", "#15102f", "#1d143b", "#291845", "#3a1c4b", "#4f1f4c", "#682545", "#7e2c3e"]]
MOON = [hexc(c) for c in ["#5c2a3a", "#93465a", "#c87a80", "#e8b8b0", "#f6e2d4", "#fff6ec"]]
FAR = [hexc("#1b1131"), hexc("#26173e"), hexc("#37204f")]        # 먼 산 (바탕, 윗면, 달빛 테두리)
NEAR = [hexc("#0d0919"), hexc("#150f25"), hexc("#231735")]       # 가까운 언덕
STONE = [hexc(c) for c in ["#06050c", "#0d0a18", "#151027", "#1f1836", "#2e2450", "#463a70", "#6a5c96"]]
ROOF = [hexc(c) for c in ["#07050d", "#120c20", "#1e1430", "#30204a", "#4c3270"]]
WIN = [hexc(c) for c in ["#4a1a14", "#a8421c", "#e8862c", "#ffc860", "#fff0b0"]]
GROUND = [hexc(c) for c in ["#040308", "#0a0712", "#120d1e", "#1c152c", "#2c2240", "#40325a"]]


# ---------------------------------------------------------------- 달
def draw_moon(c, cx, cy, r):
	# 핏빛 후광 (동심원 디더)
	for y in range(cy - r * 3, cy + r * 3):
		for x in range(cx - r * 3, cx + r * 3):
			d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
			if r < d < r * 2.8:
				t = 1.0 - (d - r) / (r * 1.8)
				col = c.get(x, y)
				if col is None:
					continue
				glow = mix(col, hexc("#6a2448"), 0.55 * t)
				if dith(x, y, t * 0.9):
					c.put(x, y, glow)
	rnd = random.Random(3)
	craters = [(cx - 7, cy - 5, 4), (cx + 6, cy + 4, 5), (cx - 3, cy + 9, 3), (cx + 9, cy - 8, 2), (cx - 11, cy + 3, 2)]
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			dx, dy = x - cx, y - cy
			d = (dx * dx + dy * dy) ** 0.5
			if d > r + 0.3:
				continue
			# 왼쪽 위에서 오는 빛: 오른쪽 아래가 어둡다
			lit = 1.0 - ((dx + dy) / (2.0 * r) + 0.5) * 0.75 - (d / r) ** 4 * 0.25
			k = 2 + lit * 3.2
			for (qx, qy, qr) in craters:
				cd = ((x - qx) ** 2 + (y - qy) ** 2) ** 0.5
				if cd < qr:
					k -= 1.0 if cd < qr - 1 else 0.5
			i = int(k)
			t = k - i
			i = max(1, min(5, i))
			col = MOON[min(5, i + 1)] if dith(x, y, t) else MOON[i]
			if d > r - 0.8:
				col = MOON[max(1, i - 1)]
			c.put(x, y, col)


def ridge(rnd, base, amp, rough, n=W):
	ys = []
	v = 0.0
	for x in range(n):
		v += rnd.uniform(-rough, rough)
		v *= 0.96
		ys.append(base + v)
	# 큰 봉우리
	peaks = [(rnd.randrange(n), rnd.uniform(0.5, 1.0) * amp, rnd.uniform(18, 46)) for _ in range(6)]
	out = []
	for x in range(n):
		y = ys[x]
		for (px, ph, pw) in peaks:
			y -= max(0.0, ph * (1.0 - abs(x - px) / pw))
		out.append(int(y))
	return out


# ---------------------------------------------------------------- 절벽 위에서 본 그림자 성 (2026-12-27)
# 화면 구성: 왼쪽 위 로고·메뉴, 오른쪽에 핏빛 달을 등진 그림자 성(깊은 골짜기 건너), 아래 가운데 높은 절벽 끝에 선 주인공 4명(뒷모습)
NIGHT = [hexc(c) for c in ["#020107", "#05030d", "#080514", "#0c071b", "#120a22", "#1a0c27", "#250f2a", "#33122b", "#45162b", "#5a1a2a"]]
BACKLIT = hexc("#07050d")      # 달을 등진 성 실루엣
CLIFF = [hexc(c) for c in ["#030206", "#07050c", "#0c0914", "#130e1d", "#1d1529", "#2c2038", "#463252"]]
FOG = hexc("#2a1c34")


def draw_night(c):
	n = len(NIGHT) - 1
	for y in range(H):
		f = min(1.0, y / 150.0) ** 1.25 * n
		i = int(f)
		t = f - i
		tt = 0.0 if t < 0.33 else (0.5 if t < 0.66 else 1.0)
		for x in range(W):
			# 달 쪽(오른쪽)이 조금 더 붉다
			k = i + (1 if x > 230 and y > 60 and dith(x, y, min(1.0, (x - 230) / 150.0) * 0.5) else 0)
			a = NIGHT[min(k, n)]
			b = NIGHT[min(k + 1, n)]
			c.put(x, y, b if dith(x, y, tt) else a)
	rnd = random.Random(17)
	for _ in range(110):
		x = rnd.randrange(W)
		y = int(rnd.random() ** 1.8 * 110)
		v = rnd.random()
		c.put(x, y, hexc("#4c4868") if v < 0.75 else hexc("#9894bc"))
		if v > 0.96:
			for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
				c.put(x + dx, y + dy, hexc("#3c3858"))


def far_ridges(c):
	# 골짜기 양쪽 먼 산 두 겹 (달빛 테두리는 달 쪽 비탈에만)
	for layer, (base, amp, seed, col, top) in enumerate([(132, 30, 31, hexc("#110a1c"), hexc("#241634")), (150, 18, 37, hexc("#0b0714"), hexc("#1a1028"))]):
		ys = ridge(random.Random(seed), base, amp, 1.2)
		for x in range(W):
			for y in range(ys[x], H):
				col2 = col
				if y == ys[x] and ys[x] < ys[x - 1]:
					col2 = top
				c.put(x, y, col2)


def fog_band(c, y0, y1, strength, col=FOG):
	mid = (y0 + y1) / 2.0
	half = (y1 - y0) / 2.0
	for y in range(y0, y1):
		t = 1.0 - abs(y - mid) / half
		for x in range(W):
			wob = 0.5 + 0.5 * __import__("math").sin(x * 0.07 + y * 0.3)
			if dith(x, y, t * strength * (0.6 + 0.4 * wob)):
				c.put(x, y, col)


def silhouette_castle(c, cx, base):
	# 그림자 성: 달 앞에 선 실루엣. 바위 기둥 위에 높은 첨탑과 탑들, 몇몇 창에 핏빛 불
	m = Pix(W, H)
	ink = BACKLIT

	def rect(x0, y0, x1, y1):
		for y in range(y0, y1):
			for x in range(x0, x1):
				m.put(x, y, ink)

	def spire(x0, x1, y0, h):
		cxs = (x0 + x1 - 1) / 2.0
		half = (x1 - x0) / 2.0 + 1
		for i in range(h):
			w = half * (1.0 - i / float(h)) ** 1.15
			for x in range(int(cxs - w + 0.5), int(cxs + w + 0.5) + 1):
				m.put(x, y0 - 1 - i, ink)
		m.put(int(cxs + 0.5), y0 - h - 1, ink)
		m.put(int(cxs + 0.5), y0 - h - 2, ink)

	def crenel(x0, x1, y):
		for x in range(x0, x1):
			if (x - x0) % 3 != 2:
				m.put(x, y - 1, ink)
				m.put(x, y - 2, ink)

	# 바위 기둥 (안개 속에서 솟음)
	rnd = random.Random(41)
	for y in range(base - 22, H):
		f = (y - (base - 22)) / 40.0
		half = 26 + f * 18 + rnd.uniform(-1.5, 1.5)
		for x in range(int(cx - half), int(cx + half * 0.8)):
			m.put(x, y, ink)
	rect(cx - 30, base - 44, cx + 22, base - 22)          # 성벽
	crenel(cx - 30, cx + 22, base - 44)
	rect(cx - 36, base - 66, cx - 26, base - 22); spire(cx - 36, cx - 26, base - 66, 14)
	rect(cx + 18, base - 60, cx + 27, base - 22); spire(cx + 18, cx + 27, base - 60, 12)
	rect(cx - 18, base - 78, cx + 10, base - 44)           # 본관
	crenel(cx - 18, cx + 10, base - 78)
	rect(cx - 22, base - 96, cx - 14, base - 60); spire(cx - 22, cx - 14, base - 96, 16)
	rect(cx + 6, base - 92, cx + 14, base - 60); spire(cx + 6, cx + 14, base - 92, 14)
	rect(cx - 9, base - 120, cx + 1, base - 70); spire(cx - 9, cx + 1, base - 120, 26)   # 가장 높은 첨탑
	for (bx, by) in [(cx - 13, base - 104), (cx + 2, base - 104)]:   # 첨탑 사이 버팀벽
		for i in range(8):
			m.put(bx + (i // 3 if bx < cx else -i // 3), by + i, ink)
	# 무너진 다리 (성에서 절벽 쪽으로 뻗다 끊김)
	for x in range(cx - 70, cx - 30):
		y = base - 30 + int(((x - (cx - 50)) / 20.0) ** 2)
		if x < cx - 62 and (x % 3 == 0):
			continue
		m.put(x, y, ink)
		m.put(x, y + 1, ink)
		if (x - cx) % 7 == 0:
			for k in range(2, 7):
				m.put(x, y + k, ink)
	# 테두리: 달과 가까운 가장자리일수록 밝게 (역광)
	mx, my = MOON_C
	for y in range(H):
		for x in range(W):
			if m.get(x, y) is None or m.get(x, y)[3] == 0:
				continue
			edge = False
			for dx, dy in ((1, 0), (-1, 0), (0, -1), (0, 1)):
				q = m.get(x + dx, y + dy)
				if q is not None and q[3] == 0:
					edge = True
			col = ink
			if edge:
				d = ((x - mx) ** 2 + (y - my) ** 2) ** 0.5
				t = max(0.0, 1.0 - d / 70.0)
				if t > 0.55:
					col = hexc("#b0707e")
				elif t > 0.3:
					col = hexc("#5a2c40")
				elif t > 0.08:
					col = hexc("#26142a")
			c.put(x, y, col)
	# 창: 몇 개만 핏빛·주황 불
	for (wx, wy, hot) in [(cx - 5, base - 104, 1), (cx - 5, base - 88, 0), (cx - 19, base - 84, 0), (cx + 9, base - 80, 1),
			(cx - 10, base - 62, 0), (cx - 2, base - 62, 1), (cx + 4, base - 62, 0), (cx - 32, base - 52, 0), (cx + 21, base - 48, 1),
			(cx - 24, base - 36, 0), (cx + 12, base - 34, 0)]:
		cols = (hexc("#ff9a40"), hexc("#c04020")) if hot else (hexc("#c83a2a"), hexc("#6a1418"))
		c.put(wx, wy, cols[0])
		c.put(wx, wy + 1, cols[1])
		if hot:
			c.put(wx + 1, wy, cols[1])


def draw_cliff(c):
	# 앞쪽 높은 절벽: 왼쪽 끝에서 x 290 근처까지, 오른쪽 끝은 골짜기로 뚝 떨어진다. 윗면에 달빛
	import math
	rnd = random.Random(5)
	top = []
	for x in range(W):
		y = 184 + 3.0 * math.sin(x * 0.045) + 1.5 * math.sin(x * 0.13) + rnd.uniform(-0.5, 0.5)
		if x < 60:
			y -= (60 - x) * 0.35     # 왼쪽은 조금 높은 바위
		top.append(int(y))
	edge = 292
	for x in range(W):
		if x > edge + 6:
			continue
		ty = top[x]
		if x > edge:
			ty += (x - edge) * 5       # 끝이 꺾여 내려감
		if x > edge - 14:
			ty += max(0, int((x - (edge - 14)) * 0.35))   # 끝으로 갈수록 살짝 처진 바위
		for y in range(ty, H):
			d = y - ty
			col = CLIFF[1]
			if d == 0:
				col = CLIFF[5] if x > 120 else CLIFF[4]
			elif d == 1:
				col = CLIFF[3]
			elif d < 4 and dith(x, y, 0.5):
				col = CLIFF[2]
			if x >= edge - 3 and d > 1 and dith(x, y, 0.6 - (edge + 6 - x) * 0.05):
				col = CLIFF[3] if (x + y // 3) % 3 == 0 else CLIFF[2]   # 달을 보는 절벽 면
			c.put(x, y, col)
	# 절벽 면의 금
	for _ in range(30):
		x = rnd.randrange(10, edge)
		y = rnd.randrange(top[x] + 4, H)
		for i in range(rnd.randrange(3, 8)):
			c.put(x + (i // 3), y + i, CLIFF[0])
	# 마른 풀
	for x in range(0, edge, 2):
		if rnd.random() < 0.4:
			for i in range(rnd.randrange(1, 4)):
				c.put(x + (1 if i == 2 else 0), top[x] - 1 - i, CLIFF[3] if x > 120 else CLIFF[2])
	# 절벽 왼쪽 마른 나무와 기울어진 비석
	draw_tree_dark(c, 24, top[24], 34, 1, 12)
	for (gx, h) in [(70, 8), (84, 6)]:
		for i in range(h):
			c.put(gx + (i // 4), top[gx] - 1 - i, CLIFF[4] if i > h - 3 else CLIFF[3])
			c.put(gx + 1 + (i // 4), top[gx] - 1 - i, CLIFF[2])
		for i in range(-2, 4):
			c.put(gx + 1 + i, top[gx] - h + 2, CLIFF[4])
	return top


def draw_tree_dark(c, x, y, h, flip, seed):
	import math
	rnd = random.Random(seed)

	def branch(bx, by, ang, length, width):
		for i in range(int(length)):
			px = bx + math.cos(ang) * i
			py = by - math.sin(ang) * i
			for w in range(max(1, int(width * (1 - i / length) + 0.5))):
				c.put(int(px) + w * flip, int(py), CLIFF[0])
		ex = bx + math.cos(ang) * length
		ey = by - math.sin(ang) * length
		if length > 4:
			branch(ex, ey, ang + rnd.uniform(0.3, 0.7), length * 0.62, width * 0.6)
			branch(ex, ey, ang - rnd.uniform(0.4, 0.9), length * 0.55, width * 0.6)
	branch(x, y, math.pi / 2 - 0.15 * flip, h, 4)


MOON_C = (300, 70)


def make_bg():
	c = Pix(W, H, NIGHT[0])
	draw_night(c)
	draw_moon(c, MOON_C[0], MOON_C[1], 30)
	far_ridges(c)
	fog_band(c, 130, 168, 0.55, hexc("#2a1a30"))
	silhouette_castle(c, 302, 160)
	fog_band(c, 150, 196, 0.7, hexc("#1e1428"))
	draw_cliff(c)
	return c.im


# ---------------------------------------------------------------- 주인공 4명 뒷모습 (절벽 끝에서 성을 바라봄)
# 그림 하나 = 32x40, 발밑 y 39. 4프레임: 망토·머리카락·목도리가 바람에 흔들리고 리젤 지팡이 구슬이 깜빡인다.
FIG_W, FIG_H = 32, 40
OUTL = hexc("#05030a")
RIM = hexc("#c890a0")      # 달빛 테두리 (앞쪽 달이 비추므로 윗면·바깥면)
RIM2 = hexc("#6a4058")
SHADE = hexc("#0a0712")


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
			# 달을 등져 그늘진 등 쪽: 밤빛으로 어둡게 (빛나는 구슬만 그대로)
			self.px[(x, y)] = col if (x, y) in glow else mix(col, SHADE, 0.42)
			p[x, y] = self.px[(x, y)]
		# 달빛 테두리: 위나 바깥(왼쪽 위·오른쪽 위)이 비어 있는 칸
		for (x, y) in mask:
			if (x, y) in glow:
				continue
			up = (x, y - 1) not in mask
			side = (x - 1, y) not in mask or (x + 1, y) not in mask
			if up:
				p[x, y] = mix(self.px[(x, y)], RIM, 0.65)
			elif side and y < FIG_H - 10:
				p[x, y] = mix(self.px[(x, y)], RIM2, 0.55)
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
