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


# ---------------------------------------------------------------- 하늘
def draw_sky(c):
	n = len(SKY) - 1
	top, bot = 0, 150
	for y in range(H):
		f = min(1.0, max(0.0, (y - top) / float(bot - top)))
		f = f ** 1.35 * n
		i = int(f)
		t = f - i
		for x in range(W):
			a = SKY[min(i, n)]
			b = SKY[min(i + 1, n)]
			# 띠 사이를 2단계 디더로만 (매끈한 그라데이션 대신 도트 띠)
			tt = 0.0 if t < 0.33 else (0.5 if t < 0.66 else 1.0)
			c.put(x, y, b if dith(x, y, tt) else a)
	rnd = random.Random(7)
	for _ in range(150):
		x = rnd.randrange(W)
		y = int(rnd.random() ** 1.6 * 120)
		lvl = rnd.random()
		if lvl < 0.7:
			c.put(x, y, hexc("#6c6890"))
		elif lvl < 0.93:
			c.put(x, y, hexc("#b8b4dc"))
		else:
			for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
				c.put(x + dx, y + dy, hexc("#e8e6ff") if (dx, dy) == (0, 0) else hexc("#8a86b8"))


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


def draw_hills(c):
	rnd = random.Random(11)
	far = ridge(rnd, 150, 34, 1.4)
	for x in range(W):
		for y in range(far[x], H):
			col = FAR[0]
			if y == far[x]:
				col = FAR[2] if far[x] <= far[x - 1] and x > 180 else FAR[1]
			elif y == far[x] + 1 and x > 200 and far[x] < far[x - 1]:
				col = FAR[1]
			c.put(x, y, col)
	# 먼 산 아래쪽 안개 띠
	for y in range(150, 176):
		for x in range(W):
			t = 1.0 - abs(y - 163) / 13.0
			if dith(x, y, t * 0.45):
				c.put(x, y, hexc("#3a2850"))
	near = ridge(random.Random(5), 182, 14, 1.0)
	for x in range(W):
		for y in range(near[x], H):
			col = NEAR[0]
			if y == near[x]:
				col = NEAR[2] if x > 200 else NEAR[1]
			c.put(x, y, col)


# ---------------------------------------------------------------- 성
def tower(c, x0, x1, y0, y1, roof_h, wins=(), rim=True, flag=False):
	# 몸통: 가운데 어두운 돌, 오른쪽(달빛) 테두리 밝게, 왼쪽 그림자
	for y in range(y0, y1):
		for x in range(x0, x1):
			col = STONE[2]
			if x == x0:
				col = STONE[1]
			elif x == x1 - 1 and rim:
				col = STONE[5]
			elif x == x1 - 2 and rim:
				col = STONE[4] if dith(x, y, 0.5) else STONE[3]
			# 벽돌 줄 (4줄마다 살짝)
			if (y - y0) % 5 == 0 and x0 < x < x1 - 2 and dith(x, y, 0.35):
				col = STONE[1]
			c.put(x, y, col)
	# 처마 띠
	for x in range(x0 - 1, x1 + 1):
		c.put(x, y0, STONE[4] if x >= (x0 + x1) // 2 else STONE[3])
		c.put(x, y0 + 1, STONE[1])
	# 고깔 지붕
	cx = (x0 + x1 - 1) / 2.0
	half = (x1 - x0) / 2.0 + 1
	for i in range(roof_h):
		y = y0 - 1 - i
		w = half * (1.0 - i / float(roof_h))
		for x in range(int(cx - w + 0.5), int(cx + w + 0.5) + 1):
			col = ROOF[2]
			if x > cx:
				col = ROOF[3] if dith(x, y, 0.5) else ROOF[2]
				if x >= int(cx + w + 0.5) - 1:
					col = ROOF[4]
			elif x <= int(cx - w + 0.5):
				col = ROOF[1]
			# 지붕 비늘
			if i % 3 == 2 and dith(x, y, 0.5):
				col = ROOF[1]
			c.put(x, y, col)
	tip = y0 - roof_h
	c.put(int(cx + 0.5), tip - 1, ROOF[4])
	c.put(int(cx + 0.5), tip - 2, ROOF[3])
	if flag:
		px = int(cx + 0.5)
		for y in range(tip - 9, tip - 1):
			c.put(px, y, STONE[3])
		for i, row in enumerate([4, 5, 5, 4, 3]):
			for x in range(row):
				c.put(px + 1 + x, tip - 9 + i, hexc("#8a1c2a") if x < row - 1 else hexc("#4a0e1a"))
	for (wx, wy, ww, wh) in wins:
		window(c, x0 + wx, y0 + wy, ww, wh)


def window(c, x, y, w, h):
	# 아치 창: 테두리 어둡게, 안쪽 불빛 (위 밝게)
	for yy in range(-1, h + 1):
		for xx in range(-1, w + 1):
			if yy == -1 and (xx == -1 or xx == w):
				continue
			c.put(x + xx, y + yy, STONE[0])
	for yy in range(h):
		for xx in range(w):
			if yy == 0 and w >= 3 and (xx == 0 or xx == w - 1):
				continue
			k = 3 if yy < h // 2 else 2
			if w >= 3 and xx == w // 2 and yy > 0:
				col = WIN[1]   # 창살
			else:
				col = WIN[k + 1] if (yy == 1 and xx == 1) else WIN[k]
			c.put(x + xx, y + yy, col)
	# 창 아래로 번지는 불빛
	for xx in range(w):
		if dith(x + xx, y + h + 1, 0.5):
			c.put(x + xx, y + h + 1, mix(STONE[2], WIN[1], 0.6))


def wall(c, x0, x1, y0, y1):
	for y in range(y0, y1):
		for x in range(x0, x1):
			col = STONE[2] if (y - y0) % 6 else STONE[1]
			if y == y0 + 1:
				col = STONE[3]
			c.put(x, y, col)
	# 성가퀴
	for x in range(x0, x1):
		if (x - x0) % 4 < 2:
			c.put(x, y0 - 1, STONE[3] if (x - x0) % 4 == 1 else STONE[2])
			c.put(x, y0 - 2, STONE[4] if (x - x0) % 4 == 1 else STONE[2])
		c.put(x, y0, STONE[4])


def buttress(c, x, y0, y1, rightlit=True):
	for y in range(y0, y1):
		w = 1 + (y - y0) // 6
		for xx in range(w + 1):
			col = STONE[1]
			if xx == w:
				col = STONE[4] if rightlit else STONE[1]
			c.put(x + xx, y, col)


def draw_crag(c):
	# 성이 앉은 바위산
	rnd = random.Random(21)
	top = 140
	for y in range(top, H):
		f = (y - top) / float(H - top)
		half = 64 + f * 120 + rnd.uniform(-2, 2)
		x0, x1 = int(192 - half), int(192 + half)
		for x in range(x0, x1):
			col = GROUND[1]
			if x > x1 - 3:
				col = GROUND[3]
			elif x > 192 and dith(x, y, 0.25):
				col = GROUND[2]
			c.put(x, y, col)
	# 바위 금
	for _ in range(26):
		x = rnd.randrange(140, 244)
		y = rnd.randrange(146, 200)
		for i in range(rnd.randrange(3, 9)):
			c.put(x + i // 2, y + i, GROUND[0])
			if x + i // 2 > 192:
				c.put(x + i // 2 + 1, y + i, GROUND[3])


def draw_castle(c):
	draw_crag(c)
	# 뒤쪽 탑들 (조금 더 어둡게 보이도록 먼저)
	wall(c, 128, 256, 122, 146)
	for wx in range(134, 252, 14):
		window(c, wx, 130, 1, 3)
	tower(c, 120, 132, 104, 146, 14, wins=[(4, 10, 2, 4), (5, 24, 1, 3)])
	tower(c, 252, 264, 104, 146, 14, wins=[(4, 10, 2, 4), (6, 24, 1, 3)])
	tower(c, 142, 154, 84, 124, 16, wins=[(4, 8, 3, 5), (5, 22, 2, 4)], flag=True)
	tower(c, 230, 242, 84, 124, 16, wins=[(4, 8, 3, 5), (5, 22, 2, 4)], flag=True)
	# 본관
	wall(c, 158, 226, 100, 146)
	buttress(c, 158, 110, 146)
	buttress(c, 222, 110, 146)
	# 큰 장미창 (본관 가운데)
	cx, cy = 192, 116
	for y in range(cy - 7, cy + 8):
		for x in range(cx - 7, cx + 8):
			d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
			if d <= 7.2:
				col = STONE[0]
				if d <= 5.8:
					col = WIN[3] if d < 2 else (WIN[2] if (x + y) % 3 else WIN[1])
					if abs(x - cx) <= 0 or abs(y - cy) <= 0 or abs(abs(x - cx) - abs(y - cy)) <= 0:
						col = WIN[1]
				c.put(x, y, col)
	for (wx, wy) in [(166, 108), (172, 108), (210, 108), (216, 108), (166, 126), (216, 126)]:
		window(c, wx, wy, 3, 6)
	# 성문
	for y in range(132, 146):
		for x in range(185, 200):
			dx = abs(x - 192)
			if y - 132 < 4 and dx > 3 + (y - 132) * 1.4:
				continue
			col = STONE[0]
			if dx <= 6 and y > 134:
				col = hexc("#2a0c10") if (x + y) % 2 else hexc("#1a070c")
			c.put(x, y, col)
	# 가운데 첨탑 둘 + 높은 탑
	tower(c, 166, 178, 66, 100, 18, wins=[(4, 8, 3, 5), (5, 22, 2, 4)])
	tower(c, 206, 218, 66, 100, 18, wins=[(4, 8, 3, 5), (5, 22, 2, 4)])
	tower(c, 184, 200, 44, 100, 26, wins=[(6, 8, 4, 7), (6, 26, 4, 6), (7, 42, 2, 4)], flag=True)
	# 첨탑 사이 다리
	for x in range(178, 184):
		c.put(x, 82, STONE[3])
		c.put(x, 83, STONE[1])
	for x in range(200, 206):
		c.put(x, 82, STONE[4])
		c.put(x, 83, STONE[1])


# ---------------------------------------------------------------- 앞쪽 땅, 마른 나무, 돌기둥
def draw_tree(c, x, y, h, flip=1, seed=1):
	rnd = random.Random(seed)
	col = GROUND[0]

	def branch(bx, by, ang, length, width):
		import math
		for i in range(int(length)):
			px = bx + math.cos(ang) * i
			py = by - math.sin(ang) * i
			for w in range(max(1, int(width * (1 - i / length) + 0.5))):
				c.put(int(px) + w * flip, int(py), col)
		ex = bx + math.cos(ang) * length
		ey = by - math.sin(ang) * length
		if length > 4:
			branch(ex, ey, ang + rnd.uniform(0.3, 0.7), length * 0.62, width * 0.6)
			branch(ex, ey, ang - rnd.uniform(0.3, 0.8), length * 0.55, width * 0.6)

	import math
	branch(x, y, math.pi / 2 + 0.12 * flip, h, 3)


def draw_ground(c):
	rnd = random.Random(9)
	gy = [200 + int(2.5 * __import__("math").sin(x * 0.05) + rnd.uniform(-0.6, 0.6)) for x in range(W)]
	for x in range(W):
		for y in range(gy[x], H):
			col = GROUND[1] if y > gy[x] + 1 else GROUND[3]
			if y == gy[x] + 2 and dith(x, y, 0.5):
				col = GROUND[2]
			c.put(x, y, col)
	# 풀/돌 부스러기
	for x in range(0, W, 2):
		if rnd.random() < 0.35:
			h = rnd.randrange(1, 4)
			for i in range(h):
				c.put(x, gy[x] - 1 - i, GROUND[2])
	# 무덤 십자가 몇 개 (먼 쪽, 왼쪽·오른쪽 끝)
	for (x, s) in [(18, 1), (34, 0), (352, 1), (368, 0)]:
		y = gy[x]
		hh = 9 if s else 7
		for i in range(hh):
			c.put(x, y - 1 - i, GROUND[3])
			c.put(x + 1, y - 1 - i, GROUND[2])
		for i in range(-2, 4):
			c.put(x + i, y - hh + 2, GROUND[3])
	draw_tree(c, 8, 202, 26, 1, 4)
	draw_tree(c, 378, 202, 24, -1, 8)
	return gy


def draw_pillar(c, x, top, bottom):
	# 횃불을 다는 돌기둥 (가로 9칸)
	for y in range(top, bottom):
		for xx in range(9):
			col = STONE[2]
			if xx == 0:
				col = STONE[0]
			elif xx == 8:
				col = STONE[0]
			elif xx >= 6:
				col = STONE[4] if xx == 6 else STONE[3]
			elif xx == 1:
				col = STONE[1]
			if (y - top) % 7 == 0:
				col = STONE[1] if xx < 6 else STONE[3]
			c.put(x + xx, y, col)
	# 머리돌과 받침
	for xx in range(-1, 10):
		c.put(x + xx, top - 1, STONE[5] if xx > 5 else STONE[3])
		c.put(x + xx, top - 2, STONE[4] if xx > 5 else STONE[2])
		c.put(x + xx, top, STONE[1])
		c.put(x + xx, bottom - 1, STONE[3])
		c.put(x + xx, bottom - 2, STONE[2])
	for xx in range(-2, 11):
		c.put(x + xx, bottom, STONE[2] if xx < 6 else STONE[4])
		c.put(x + xx, bottom + 1, STONE[1])


def make_bg():
	c = Pix(W, H, SKY[0])
	draw_sky(c)
	draw_moon(c, 308, 46, 20)
	draw_hills(c)
	draw_castle(c)
	draw_ground(c)
	# 횃불 기둥: 캔버스 x 106~115 / 270~279 (화면 가운데 x 333 / 825), 위가 화면 y 510
	draw_pillar(c, 106, 172, 200)
	draw_pillar(c, 270, 172, 200)
	return c.im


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


# ---------------------------------------------------------------- 주인공
def make_heroes(src):
	order = ["arden", "borg", "lisel", "ian"]
	F = 96
	out = Image.new("RGBA", (F * 4, F * 4), (0, 0, 0, 0))
	for r, cid in enumerate(order):
		p = os.path.join(src, "player_%s.png" % cid)
		if not os.path.exists(p):
			print("주인공 시트 없음:", p)
			continue
		sheet = Image.open(p).convert("RGBA")
		for i in range(4):
			out.paste(sheet.crop((i * F, 0, i * F + F, F)), (i * F, r * F))
	return out


def main():
	os.makedirs(OUT, exist_ok=True)
	make_bg().save(os.path.join(OUT, "title_bg.png"))
	make_logo().save(os.path.join(OUT, "title_logo.png"))
	make_panel().save(os.path.join(OUT, "title_panel.png"))
	make_cursor().save(os.path.join(OUT, "title_cursor.png"))
	src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "sprites", "hd")
	if os.path.isdir(src):
		make_heroes(src).save(os.path.join(OUT, "title_heroes.png"))
	print("done:", OUT)


if __name__ == "__main__":
	main()
