# 보스방 장식 도트 만들기 (PIL + numpy + scipy)
#   python3 tools/boss_decor.py
# 만드는 것: assets/decor/boss/<이름>.png (게임에서 2배로 그린다). 여러 칸짜리는 가로로 이어 붙이고
# 칸 너비와 기준점은 room.gd BOSS_DECOR 에 적는다. 깃발은 tools/hd_src/bg2/z2_mid_px.png 에서 잘라 문장을 얹었다.
import os
import sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "decor", "boss")
BG2 = os.path.join(HERE, "hd_src", "bg2")


def ramp(*hexes):
	return np.array([[int(h[i:i + 2], 16) for i in (0, 2, 4)] for h in hexes], dtype=np.uint8)


# 어두운 쪽 -> 밝은 쪽. 첫 색은 외곽선
IRON = ramp("0a0b10", "181b22", "262a34", "373d4a", "4d5565", "6e788a")
GOLD = ramp("120b05", "38230f", "5f3f18", "8a6224", "b58a38", "e2c268")
BRASS = ramp("0f0b06", "2b2010", "46351a", "655026", "8a7036", "b59a54")
STONE = ramp("0a0f0c", "19231d", "28352c", "3a4a3e", "506353", "71866f")
BONE = ramp("120f0d", "38302a", "5a4f43", "7f7260", "a59880", "cbbfa2")
WOOD = ramp("0c0709", "20131a", "341f26", "4a2e31", "63413c", "80594a")
STICK = ramp("0c0a0a", "231c1a", "3a2f28", "544538", "70604b", "938166")
PURPLE = ramp("0a0612", "1b1029", "2d1b42", "432a5e", "5f3f80", "8360a8")
VELVET = ramp("12040a", "300a18", "521226", "781d34", "9d3044", "c4525c")
PAPER = ramp("1a1410", "5c4c3a", "877353", "b09b74", "d3c096", "efe3bd")
FLESH = ramp("0c0208", "290a1c", "461230", "661c44", "8a2d5a", "b34a76")
BOOKS = [ramp("0c0709", "2c1210", "4a1d18", "6b2e22", "8d4632", "b06a48"), ramp("0a0710", "1c1535", "2c2252", "413372", "5c4a94", "8470b8"),
	ramp("080a0c", "142428", "1f393c", "2f5254", "467070", "689490"), ramp("0c0906", "2b2210", "453719", "655126", "88703a", "ad9558"),
	ramp("0c060c", "2a0f28", "461a40", "652a5a", "874178", "ab669a")]

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47


class Art:
	def __init__(self, w, h, seed=1):
		self.w, self.h = w, h
		self.px = np.zeros((h, w, 4), dtype=np.uint8)
		self.rng = np.random.default_rng(seed)

	def mask(self, fn):
		im = Image.new("1", (self.w, self.h))
		fn(ImageDraw.Draw(im))
		return np.array(im)

	def poly(self, pts):
		return self.mask(lambda d: d.polygon([tuple(p) for p in pts], fill=1))

	def rect(self, x0, y0, x1, y1):
		m = np.zeros((self.h, self.w), bool)
		m[max(y0, 0):max(y1, 0), max(x0, 0):max(x1, 0)] = True
		return m

	def disc(self, cx, cy, rx, ry=None):
		ry = rx if ry is None else ry
		y, x = np.mgrid[0:self.h, 0:self.w]
		return ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0

	# 굵기가 변하는 곡선 (뼈, 뿔, 나뭇가지)
	def limb(self, pts, r0, r1):
		pts = np.array(pts, float)
		if len(pts) > 2:   # 모서리를 두 번 깎아 매끈한 곡선으로
			for _ in range(3):
				q = [pts[0]]
				for u, v in zip(pts[:-1], pts[1:]):
					q += [u * 0.75 + v * 0.25, u * 0.25 + v * 0.75]
				pts = np.array(q + [pts[-1]])
		m = np.zeros((self.h, self.w), bool)
		n = 60
		t = np.linspace(0, len(pts) - 1, n)
		xs = np.interp(t, range(len(pts)), pts[:, 0])
		ys = np.interp(t, range(len(pts)), pts[:, 1])
		for i in range(n):
			m |= self.disc(xs[i], ys[i], max(r0 + (r1 - r0) * i / (n - 1), 0.6))
		return m

	# 덩어리 하나를 입체로 칠한다: 가장자리에서의 거리로 높이를 만들고 왼쪽 위에서 빛을 비춘다
	def fill(self, m, pal, bevel=4.0, grain=0.10, base=0.52, outline=True, power=0.42):
		if not m.any():
			return
		pad = np.pad(m, 1)
		d = nd.distance_transform_edt(pad)[1:-1, 1:-1]
		hgt = np.sqrt(np.clip(d / bevel, 0, 1)) * bevel
		hgt = nd.gaussian_filter(hgt, 0.7)
		gy, gx = np.gradient(hgt)
		lum = base + power * (gx * 0.55 + gy * 0.8)
		noise = nd.gaussian_filter(self.rng.normal(size=m.shape), 1.1)
		lum = lum + noise / max(noise.std(), 1e-6) * grain * 0.45 + BAYER[np.arange(self.h)[:, None] % 4, np.arange(self.w)[None] % 4] * 0.05
		n = len(pal) - 1
		idx = np.clip((lum * n).astype(int), 0, n - 1) + 1
		if outline:
			idx[m & (d <= 1.0)] = 0
		self.px[m, :3] = pal[idx[m]]
		self.px[m, 3] = 255

	def line(self, pts, col):
		im = Image.fromarray(self.px)
		ImageDraw.Draw(im).line([tuple(p) for p in pts], fill=tuple(int(v) for v in col) + (255,))
		self.px = np.array(im)

	def dot(self, x, y, col, a=255):
		if 0 <= x < self.w and 0 <= y < self.h:
			self.px[int(y), int(x)] = [int(v) for v in col] + [a]

	def cracks(self, m, pal, n):
		ys, xs = np.nonzero(m)
		for _ in range(n):
			k = self.rng.integers(len(xs))
			x, y = xs[k], ys[k]
			for _ in range(self.rng.integers(4, 9)):
				if 0 <= x < self.w and 0 <= y < self.h and m[y, x]:
					self.dot(x, y, pal[0])
					if x + 1 < self.w and m[y, x + 1]:
						self.dot(x + 1, y, pal[min(4, len(pal) - 1)])
				x += self.rng.integers(-1, 2)
				y += 1

	def dim(self, k):
		self.px[..., :3] = (self.px[..., :3] * k).astype(np.uint8)
		return self


def save(name, *arts, k=1.0):
	for a in arts:
		a.dim(k)
	Image.fromarray(np.concatenate([a.px for a in arts], axis=1)).save(os.path.join(OUT, name + ".png"))


# ---------------------------------------------------------------- 문지기 기사: 칼 문장이 든 군기 (62x122, 위 가운데가 기준)
def banner():
	src = np.array(Image.open(os.path.join(BG2, "z2_mid_px.png")).convert("RGB"))[134:256, 31:93]
	a = Art(62, 122, 3)
	cloth = a.poly([(12, 2), (52, 2), (52, 95), (33, 118), (32, 118), (12, 95)])
	a.px[cloth, :3] = src[cloth]
	a.px[cloth, 3] = 255
	a.fill(a.rect(1, 2, 61, 7), IRON, 2.5)
	for x in (3, 58):
		a.fill(a.disc(x, 4, 3.4), GOLD, 2.5)
	# 칼 문장
	a.fill(a.poly([(30, 32), (34, 32), (34, 74), (32, 80), (30, 74)]), GOLD, 2.0, 0.05, 0.6)
	a.fill(a.rect(23, 32, 42, 36), GOLD, 2.0, 0.05, 0.6)
	a.fill(a.rect(30, 22, 35, 33), GOLD, 2.0, 0.05, 0.5)
	a.fill(a.disc(32, 20, 3.4), GOLD, 2.5, 0.05, 0.6)
	# 해진 끝
	for x, h in ((15, 9), (21, 6), (44, 7), (49, 12)):
		a.px[a.poly([(x - 2, 121), (x, 100 - h + abs(x - 32) // 3), (x + 1, 121)]), 3] = 0
	save("banner", a, k=0.82)


# ---------------------------------------------------------------- 도적 대장: 매달린 등불 (22x36, 위 가운데)
def lantern():
	a = Art(22, 36, 5)
	a.fill(a.disc(11, 3, 3), IRON, 2)
	a.px[a.disc(11, 3, 1.2), 3] = 0
	a.fill(a.poly([(11, 5), (3, 13), (19, 13)]), IRON, 3, base=0.6)
	glass = a.rect(5, 13, 18, 28)
	y, x = np.mgrid[0:36, 0:22]
	d = np.hypot((x - 11) * 1.3, y - 21)
	fire = ramp("5a1c0a", "9a3a10", "d06a1c", "f0a040", "ffd97a", "fff6cc")
	a.px[glass, :3] = fire[np.clip(5 - (d / 2.0).astype(int), 0, 5)][glass]
	a.px[glass, 3] = 255
	for x0 in (4, 10, 17):
		a.fill(a.rect(x0, 13, x0 + 2, 28), IRON, 1.5, outline=False, base=0.4)
	a.fill(a.rect(2, 27, 20, 32), IRON, 2.5, base=0.6)
	a.fill(a.poly([(7, 31), (15, 31), (11, 35)]), IRON, 2)
	save("lantern", a)


# ---------------------------------------------------------------- 묘지기: 비석 세 가지 (한 칸 44x56, 발밑 가운데)
def graves():
	out = []
	for i in range(3):
		a = Art(44, 56, 20 + i)
		if i == 0:   # 둥근 비석
			m = a.disc(22, 22, 13) | a.rect(9, 22, 36, 50)
		elif i == 1:   # 십자가
			m = a.rect(17, 5, 27, 50) | a.rect(8, 15, 36, 24) | (a.disc(22, 19, 12) & ~a.disc(22, 19, 8))
		else:   # 뾰족하고 기운 비석
			m = a.poly([(11, 50), (8, 21), (20, 9), (34, 17), (35, 50)])
		a.fill(m, STONE, 4, 0.16)
		if i == 0:   # 해골 부조
			a.fill(a.disc(22, 23, 6.5) | a.rect(19, 27, 26, 33), STONE, 3, base=0.66)
			for x in (19, 24):
				a.px[a.disc(x, 23, 1.7), :3] = STONE[0]
			a.dot(22, 27, STONE[0])
			for y in (38, 42):
				a.line([(14, y), (30, y)], STONE[1])
		elif i == 2:
			for y in (24, 29, 34):
				a.line([(14, y), (29 - (y % 3) * 2, y)], STONE[1])
		a.cracks(m, STONE, 5)
		# 흙무더기와 풀
		hs = [51 - int(4 * np.sin(np.pi * x / 43.0) + a.rng.integers(0, 2)) for x in range(44)]
		soil = np.zeros((56, 44), bool)
		for x, y in enumerate(hs):
			soil[y:, x] = True
		a.fill(soil, ramp("080a07", "151a12", "1f2619", "2b3422", "3a4630", "50603f"), 3, 0.2)
		for _ in range(14):
			x = int(a.rng.integers(2, 42))
			for k in range(int(a.rng.integers(2, 6))):
				a.dot(x + k // 3, hs[x] - k, (52, 78, 44) if k else (36, 54, 34))
		moss = m & (nd.gaussian_filter(a.rng.normal(size=m.shape), 2.0) > 0.18)
		moss[:12 + 6 * i] &= False
		a.px[moss, :3] = (a.px[moss, :3] * 0.55 + np.array([26, 50, 22])).astype(np.uint8)
		out.append(a)
	save("grave", *out)


# 바닥 안개 띠 (256x40, 좌우로 이어짐, 3단계 투명)
def mist():
	r = np.random.default_rng(8)
	n = nd.gaussian_filter(r.normal(size=(40, 256)), (3.5, 13), mode="wrap") + 0.5 * nd.gaussian_filter(r.normal(size=(40, 256)), (1.6, 5), mode="wrap") * 0.5
	n = n / n.std()
	v = n + 1.1 - np.abs(np.linspace(-1.0, 1.0, 40))[:, None] * 3.0
	px = np.zeros((40, 256, 4), np.uint8)
	for t, al in ((0.0, 26), (0.7, 48), (1.4, 74)):
		px[v > t] = (150, 196, 160, al)
	Image.fromarray(px).save(os.path.join(OUT, "mist.png"))


# ---------------------------------------------------------------- 시계지기: 톱니바퀴 (12톱니, 한 톱니만큼 도는 8칸)
def gear(name, r, seed):
	size = int(r * 2 + 6)
	c = size / 2.0 - 0.5
	out = []
	S = 4   # 크게 그려 줄인다 (돌 때 모양이 튀지 않게)
	for f in range(8):
		a = Art(size, size, seed)
		big = Image.new("L", (size * S, size * S))
		d = ImageDraw.Draw(big)
		C = c * S + S / 2.0
		off = f / 8.0 * 2 * np.pi / 12
		body = r - 5

		def ring(rad, v):
			d.ellipse([C - rad * S, C - rad * S, C + rad * S, C + rad * S], fill=v)
		for t in range(12):
			an = off + t * 2 * np.pi / 12
			pts = []
			for rr, w in ((body - 2, 0.15), (r, 0.085), (r, -0.085), (body - 2, -0.15)):
				pts.append((C + np.cos(an + w) * rr * S, C + np.sin(an + w) * rr * S))
			d.polygon(pts, fill=255)
		ring(body, 255)
		ring(body * 0.74, 0)
		for t in range(4):
			an = off + t * np.pi / 2
			w = body * 0.09 * S
			nx, ny = -np.sin(an) * w, np.cos(an) * w
			ex, ey = C + np.cos(an) * body * 0.8 * S, C + np.sin(an) * body * 0.8 * S
			d.polygon([(C + nx, C + ny), (ex + nx, ey + ny), (ex - nx, ey - ny), (C - nx, C - ny)], fill=255)
		ring(body * 0.3, 255)
		m = np.array(big.resize((size, size), Image.BOX)) > 127
		a.fill(m, BRASS, 4.5, 0.12)
		a.fill(a.disc(c, c, body * 0.17), IRON, 4, base=0.6)
		for t in range(12):   # 둘레 못
			an = off + (t + 0.5) * 2 * np.pi / 12
			x, y = int(round(c + np.cos(an) * body * 0.87)), int(round(c + np.sin(an) * body * 0.87))
			a.dot(x, y, BRASS[5])
			a.dot(x + 1, y + 1, BRASS[0])
		out.append(a)
	save(name, *out, k=0.62)


# 시계추 (40x54, 위 가운데)
def pendulum():
	a = Art(40, 54, 4)
	a.fill(a.poly([(17, 0), (23, 0), (25, 16), (15, 16)]), BRASS, 3)
	a.fill(a.disc(20, 32, 17), BRASS, 7, 0.08)
	a.fill(a.disc(20, 32, 12), GOLD, 6, 0.08, 0.5)
	a.fill(a.disc(20, 32, 7), IRON, 3, 0.05, 0.35)
	for t in range(8):
		an = t * np.pi / 4
		a.dot(round(20 + np.cos(an) * 14), round(32 + np.sin(an) * 14), GOLD[5])
	a.line([(20, 32), (20, 27)], GOLD[5])
	a.line([(20, 32), (23, 34)], GOLD[5])
	a.fill(a.poly([(16, 48), (24, 48), (20, 53)]), GOLD, 3)
	save("pendulum", a, k=0.9)


# ---------------------------------------------------------------- 사서: 책장 (한 칸 66x150, 두 가지, 발밑 가운데)
def shelves():
	out = []
	for i in range(2):
		a = Art(66, 150, 40 + i)
		a.fill(a.rect(4, 12, 62, 147), WOOD, 3, 0.1, 0.32)
		# 위 장식
		a.fill(a.poly([(1, 14), (1, 10), (20, 9), (33, 0), (46, 9), (65, 10), (65, 14)]), WOOD, 4, 0.1, 0.6)
		a.fill(a.disc(33, 8, 3.2), GOLD, 3)
		y = 18
		for s in range(5):
			h = 22
			back = a.rect(9, y, 57, y + h)
			a.px[back, :3] = (12, 7, 12)
			x = 9
			skip = {(0, 1): "skull", (0, 3): "gap", (1, 2): "candle", (1, 4): "gap"}.get((i, s), "")
			while x < 54:
				if skip and 26 <= x < 42:
					by = y + h
					if skip == "skull":
						a.fill(a.disc(34, by - 8, 6) | a.rect(31, by - 5, 38, by), BONE, 3, base=0.6)
						for ex in (32, 36):
							a.px[a.disc(ex, by - 8, 1.5), :3] = BONE[0]
					elif skip == "candle":
						a.fill(a.rect(31, by - 10, 36, by), PAPER, 2, base=0.6)
						for k, col in enumerate(((255, 240, 255), (214, 160, 255), (150, 90, 220))):
							a.dot(33, by - 12 - k, col)
						a.dot(34, by - 12, (214, 160, 255))
					else:   # 눕혀 쌓은 책
						for k in range(3):
							a.fill(a.rect(27 + k, by - 4 * (k + 1), 42 - k, by - 4 * k), BOOKS[(k + s) % 5], 2, 0.05)
					x = 43
					continue
				w = int(a.rng.integers(4, 7))
				bh = int(a.rng.integers(14, 21))
				if x + w > 57:
					break
				pal = BOOKS[int(a.rng.integers(5))]
				by = y + h
				lean = a.rng.random() < 0.14 and x + w + 5 < 57
				if lean:
					m = a.poly([(x, by - 1), (x + 5, by - bh), (x + 5 + w - 1, by - bh + 1), (x + w - 1, by - 1)])
					a.fill(m, pal, 2, 0.05)
					x += w + 5
				else:
					a.fill(a.rect(x, by - bh, x + w, by), pal, 2, 0.05)
					for by2 in (by - bh + 3, by - 4):   # 책등 띠
						for k in range(1, w - 1):
							a.dot(x + k, by2, GOLD[4] if k < w - 2 else GOLD[2])
					x += w
			a.fill(a.rect(6, y + h, 60, y + h + 4), WOOD, 2, 0.1, 0.62)
			y += h + 4
		for x in (4, 57):   # 옆 기둥
			a.fill(a.rect(x, 12, x + 6, 147), WOOD, 3, 0.1, 0.55)
		a.fill(a.rect(1, 143, 65, 150), WOOD, 3, 0.1, 0.55)
		out.append(a)
	save("shelf", *out, k=0.64)


# 떠다니는 마법서: 책장이 넘어가는 6칸 (한 칸 34x24, 가운데)
def tome():
	out = []
	for f in range(6):
		a = Art(34, 24, 7)
		a.fill(a.poly([(2, 9), (17, 14), (31, 9), (31, 17), (17, 22), (2, 17)]), BOOKS[1], 3, base=0.6)
		a.fill(a.poly([(4, 6), (10, 5), (17, 10), (17, 19), (10, 14), (4, 15)]), PAPER, 3, 0.05, 0.6)
		a.fill(a.poly([(30, 6), (24, 5), (17, 10), (17, 19), (24, 14), (30, 15)]), PAPER, 3, 0.05, 0.45)
		for k in range(3):
			a.line([(7, 8 + k * 2), (13, 10 + k * 2)], PAPER[1])
			a.line([(21, 10 + k * 2), (27, 8 + k * 2)], PAPER[1])
		if f > 0:   # 넘어가는 한 장
			an = np.pi * f / 6.0
			tx, ty = 17 + np.cos(an) * 13, 10 - np.sin(an) * 9 - 3
			a.fill(a.poly([(17, 10), (tx, ty), (tx, ty + 9), (17, 19)]), PAPER, 2, 0.05, 0.7)
		out.append(a)
	save("tome", *out)


# ---------------------------------------------------------------- 간수장: 매달린 철창 두 가지 (한 칸 50x84, 위 가운데), 사슬 고리(7x16), 족쇄(20x22)
def cages():
	out = []
	for i in range(2):
		a = Art(50, 84, 60 + i)
		a.fill(a.disc(25, 4, 4), IRON, 2)
		a.px[a.disc(25, 4, 1.6), 3] = 0
		if i == 0:   # 갇힌 해골
			a.fill(a.limb([(25, 38), (24, 48), (25, 58)], 2.2, 2.6), BONE, 3, base=0.45)
			for k in range(4):
				a.line([(19, 42 + k * 4), (24, 40 + k * 4), (30, 42 + k * 4)], BONE[3])
			a.fill(a.limb([(19, 41), (15, 50), (18, 60)], 1.6, 1.3), BONE, 2, base=0.45)
			a.fill(a.limb([(31, 41), (38, 47), (42, 56)], 1.6, 1.3), BONE, 2, base=0.45)
			a.fill(a.limb([(23, 60), (15, 63), (17, 74)], 2.0, 1.6), BONE, 2, base=0.45)
			a.fill(a.limb([(27, 60), (35, 63), (33, 74)], 2.0, 1.6), BONE, 2, base=0.45)
			a.fill(a.disc(26, 31, 6.5) | a.rect(23, 34, 30, 40), BONE, 4, base=0.55)
			for x in (24, 28):
				a.px[a.disc(x, 32, 1.6), :3] = BONE[0]
		else:   # 흩어진 뼈와 누더기
			a.fill(a.poly([(12, 74), (17, 64), (28, 62), (38, 70), (38, 75)]), ramp("0b0a0c", "1c1a20", "2b2830", "3b3640", "4e4852", "655e68"), 3)
			a.fill(a.disc(20, 67, 5), BONE, 4, base=0.5)
			a.px[a.disc(19, 67, 1.4), :3] = BONE[0]
			a.fill(a.limb([(25, 72), (39, 66)], 1.4, 1.4), BONE, 2)
		dome = a.disc(25, 26, 20, 19) & ~a.disc(25, 26, 17, 16) & a.rect(0, 0, 50, 27)
		a.fill(dome, IRON, 2.5, base=0.6)
		for x0, bow in ((6, 0), (15, 0), (24, 0), (33, 0), (42, 0)):
			top = 27 - int(np.sqrt(max(0.0, 1 - ((x0 + 1 - 25) / 20.0) ** 2)) * 17)
			a.fill(a.rect(x0, top, x0 + 3, 78), IRON, 1.6, 0.05, 0.62)
		for y in (26, 50):
			a.fill(a.rect(4, y, 47, y + 4), IRON, 2, base=0.55)
		a.fill(a.rect(2, 75, 49, 81), IRON, 3, base=0.6)
		for x in range(6, 48, 6):
			a.dot(x, 77, IRON[5])
		rust = (a.px[..., 3] > 0) & (nd.gaussian_filter(a.rng.normal(size=(84, 50)), 1.3) > 0.33)
		a.px[rust, :3] = (a.px[rust, :3] * 0.7 + np.array([34, 14, 4])).astype(np.uint8)
		out.append(a)
	save("cage", *out, k=0.9)


def chain():
	a = Art(7, 16, 2)
	a.fill(a.disc(3, 4.5, 3.4, 5) & ~a.disc(3, 4.5, 1.2, 2.8), IRON, 1.6, 0.05, 0.6)
	a.fill(a.rect(2, 8, 5, 16), IRON, 1.5, 0.05, 0.6)
	save("chain", a)
	a = Art(20, 22, 2)
	a.fill(a.rect(8, 0, 12, 7), IRON, 2, base=0.6)
	a.fill(a.disc(10, 13, 9) & ~a.disc(10, 13, 5), IRON, 3, 0.1, 0.55)
	a.fill(a.rect(14, 11, 20, 16), IRON, 2, base=0.6)
	save("shackle", a)


# ---------------------------------------------------------------- 비룡: 거대한 갈비뼈 (150x86)와 용 머리뼈 (92x58), 발밑 가운데
def dragon():
	a = Art(150, 86, 9)
	for i in range(4, -1, -1):   # 뒤쪽 갈비 (어둡게)
		x = 22 + i * 26
		h = 62 - abs(i - 2) * 7
		a.fill(a.limb([(x + 8, 84), (x + 2, 84 - h * 0.5), (x + 10, 84 - h * 0.86), (x + 22, 84 - h)], 2.6, 1.2), BONE, 3, 0.1, 0.22, power=0.25)
	spine = a.limb([(4, 83), (60, 77), (110, 78), (146, 83)], 4.5, 3.5)
	a.fill(spine, BONE, 4, 0.14, 0.42)
	for x in range(10, 146, 11):
		a.fill(a.poly([(x - 4, 80), (x, 69), (x + 4, 80)]), BONE, 3, 0.1, 0.5)
	for i in range(5):   # 앞쪽 갈비
		x = 14 + i * 26
		h = 72 - abs(i - 2) * 8
		m = a.limb([(x, 85), (x - 7, 85 - h * 0.45), (x + 1, 85 - h * 0.82), (x + 15, 85 - h)], 4.2, 1.4)
		if i == 3:   # 부러진 갈비
			m[:85 - int(h * 0.6)] = False
		a.fill(m, BONE, 4, 0.14, 0.5)
		a.cracks(m, BONE, 2)
	a.px[a.rect(0, 84, 150, 86), 3] = 0
	save("ribs", a, k=0.72)
	a = Art(92, 58, 12)
	a.fill(a.limb([(62, 22), (76, 13), (90, 14)], 5, 1), BONE, 4, 0.12, 0.4)
	a.fill(a.poly([(24, 47), (56, 44), (72, 36), (76, 45), (60, 55), (28, 56), (8, 54)]), BONE, 5, 0.14, 0.42)   # 아래턱
	a.fill(a.poly([(3, 38), (8, 30), (24, 27), (42, 16), (60, 13), (74, 21), (78, 33), (70, 42), (52, 42), (38, 45), (8, 44)]), BONE, 7, 0.14, 0.52)
	a.fill(a.limb([(58, 16), (70, 5), (86, 1)], 5, 1), BONE, 4, 0.12, 0.55)   # 뿔
	a.fill(a.limb([(46, 16), (50, 9), (58, 5)], 3, 1), BONE, 3, 0.12, 0.55)
	hole = a.poly([(46, 24), (58, 21), (61, 28), (53, 33), (46, 30)])
	a.px[hole, :3] = BONE[0]
	a.px[a.disc(12, 33, 2.6, 1.8), :3] = BONE[0]
	for x in range(8, 44, 6):   # 이빨
		a.fill(a.poly([(x, 42), (x + 5, 42), (x + 2, 51)]), BONE, 2, 0.05, 0.75)
		a.fill(a.poly([(x + 3, 52), (x + 8, 52), (x + 6, 45)]), BONE, 2, 0.05, 0.6)
	a.cracks(a.px[..., 3] > 0, BONE, 5)
	a.px[56:, :, 3] = 0
	save("dragon_skull", a, k=0.78)


# ---------------------------------------------------------------- 왕: 옥좌 (78x142, 발밑 가운데)와 기둥 (34x: 머리 24 / 몸통 32 되풀이 / 받침 20)
def king():
	a = Art(78, 142, 15)
	a.fill(a.rect(2, 132, 76, 142), PURPLE, 3, base=0.5)   # 단
	a.fill(a.rect(9, 124, 69, 133), PURPLE, 3, base=0.6)
	back = a.poly([(17, 124), (15, 44), (22, 26), (32, 18), (39, 6), (46, 18), (56, 26), (63, 44), (61, 124)])
	a.fill(back, PURPLE, 5, 0.1, 0.45)
	inner = a.poly([(23, 100), (22, 47), (29, 34), (39, 27), (49, 34), (56, 47), (55, 100)])
	a.fill(inner, GOLD, 2, 0.08, 0.5)
	inner = nd.binary_erosion(inner, iterations=2)
	a.fill(inner, VELVET, 6, 0.06, 0.46)
	for y, xs in ((50, (31, 39, 47)), (62, (35, 43)), (74, (31, 39, 47)), (86, (35, 43))):   # 누빔 단추
		for x in xs:
			a.dot(x, y, GOLD[5])
			a.dot(x, y + 1, VELVET[0])
			for k in range(1, 6):
				a.dot(x - k, y - k, VELVET[1])
				a.dot(x + k, y - k, VELVET[1])
	# 뾰족탑과 왕관
	for x, y in ((16, 40), (62, 40)):
		a.fill(a.poly([(x - 3, y + 8), (x, y - 16), (x + 3, y + 8)]), GOLD, 3)
		a.fill(a.disc(x, y - 16, 2.6), GOLD, 2, base=0.7)
	a.fill(a.poly([(28, 20), (25, 3), (33, 11), (39, 0), (45, 11), (53, 3), (50, 20)]), GOLD, 4, 0.06, 0.55)
	a.fill(a.disc(39, 15, 3), ramp("1c0208", "5a0a18", "9a1428", "d02a3a", "ff6a60", "ffc0a8"), 2, 0.0, 0.6)
	# 앉는 곳과 팔걸이
	a.fill(a.rect(17, 98, 62, 110), VELVET, 5, 0.06, 0.6)
	a.fill(a.rect(15, 109, 64, 125), PURPLE, 4, 0.1, 0.5)
	a.fill(a.rect(20, 112, 59, 115), GOLD, 1.6, base=0.55)
	for x in (9, 59):
		a.fill(a.rect(x + 1, 88, x + 10, 125), PURPLE, 4, 0.1, 0.55)
		a.fill(a.rect(x - 1, 82, x + 12, 90), GOLD, 3, 0.08, 0.55)
		a.fill(a.disc(x + 5, 95, 5), BONE, 4, 0.05, 0.5)   # 해골 장식
		for e in (3, 7):
			a.px[a.disc(x + e, 95, 1.2), :3] = BONE[0]
	save("throne", a, k=0.85)
	a = Art(34, 76, 16)
	shaft = a.rect(6, 0, 28, 76)
	a.fill(shaft, PURPLE, 9, 0.0, 0.42)
	for y in range(24, 56):   # 몸통은 세로로 이어지게
		a.px[y] = a.px[40]
	for x in (11, 16, 17, 22):
		a.px[20:60, x, :3] = PURPLE[1]
	r = np.random.default_rng(4)
	for _ in range(10):   # 대리석 결
		x, y = int(r.integers(8, 26)), int(r.integers(0, 32))
		for k in range(7):
			a.px[24 + (y + k) % 32, min(max(x, 7), 26), :3] = PURPLE[4]
			x += int(r.integers(-1, 2))
	a.fill(a.rect(1, 0, 33, 6), GOLD, 3, base=0.55)
	a.fill(a.poly([(2, 6), (32, 6), (27, 20), (7, 20)]), GOLD, 4, 0.12, 0.5)
	for x in (6, 12, 18, 24):
		a.fill(a.poly([(x, 18), (x + 2, 8), (x + 5, 18)]), GOLD, 2, 0.05, 0.75)
	a.fill(a.rect(5, 19, 29, 24), GOLD, 2, base=0.6)
	a.fill(a.rect(4, 56, 30, 62), GOLD, 3, base=0.55)
	a.fill(a.rect(2, 61, 32, 69), PURPLE, 3, base=0.6)
	a.fill(a.rect(0, 68, 34, 76), PURPLE, 3, base=0.5)
	save("king_column", a, k=0.6)


# ---------------------------------------------------------------- 폭풍의 여왕: 나뭇가지 둥지 (128x56, 발밑 가운데)
def nest():
	a = Art(128, 56, 31)
	r = a.rng
	hexs = ramp("10151c", "2c3a4a", "465c72", "68849c", "90acc0", "c4dce8")

	def stick(x0, y0, x1, y1, w, b):
		mx, my = (x0 + x1) / 2 + r.normal() * 3, (y0 + y1) / 2 + r.normal() * 2
		a.fill(a.limb([(x0, y0), (mx, my), (x1, y1)], w, w * 0.6), STICK, 2.5, 0.12, b)
	for k in range(26):   # 뒤쪽 가지
		t = r.uniform(-1, 1)
		x = 64 + t * 50
		stick(x - t * 14, 46, x + t * 10 + r.normal() * 5, 18 + r.uniform(-10, 10) - abs(t) * 6, 1.5, 0.3)
	for x, y in ((50, 30), (66, 27), (80, 31)):   # 알
		m = a.disc(x, y, 8, 11)
		a.fill(m, hexs, 7, 0.05, 0.5)
		for _ in range(9):
			px, py = int(x + r.normal() * 4), int(y + r.normal() * 4)
			if m[min(max(py, 0), 55), px]:
				a.dot(px, py, hexs[1])
	for k in range(46):   # 앞쪽 가지
		t = r.uniform(-1, 1)
		x = 64 + t * 48
		y = 47 - (1 - abs(t)) * 2 + r.uniform(-9, 5)
		L = r.uniform(10, 21)
		an = r.normal() * 0.35 + t * -0.45
		stick(x - np.cos(an) * L, y - np.sin(an) * L, x + np.cos(an) * L, y + np.sin(an) * L, r.uniform(1.4, 2.4), r.uniform(0.35, 0.6))
	for x, y, s in ((20, 38, -1), (101, 33, 1), (88, 47, 1)):   # 깃털
		a.fill(a.poly([(x, y), (x + 5 * s, y - 14), (x + 11 * s, y - 20), (x + 9 * s, y - 8)]), hexs, 3, 0.05, 0.55)
		a.line([(x, y + 2), (x + 10 * s, y - 18)], hexs[1])
	save("nest", a, k=0.85)


# ---------------------------------------------------------------- 혼돈의 목소리: 벽에 박힌 눈 (한 칸 34x26, 감김 -> 뜸 4칸, 가운데)
def eyes():
	out = []
	iris = ramp("20040c", "7a0c2c", "c41c4c", "ff4a74", "ff9ab0", "ffe0e4")
	for f in range(4):
		a = Art(34, 26, 71)
		blob = a.disc(17, 13, 15, 10.5) | a.disc(8, 16, 6, 5) | a.disc(27, 10, 6, 5)
		a.fill(blob, FLESH, 5, 0.18, 0.4)
		for (x0, y0), (x1, y1) in (((3, 13), (0, 7)), ((8, 21), (4, 25)), ((27, 20), (31, 25)), ((30, 9), (33, 3)), ((17, 3), (15, 0))):
			a.line([(x0, y0), (x1, y1)], FLESH[3])
		o = (0.0, 2.6, 5.0, 6.6)[f]
		if f == 0:
			a.line([(6, 13), (12, 15), (22, 15), (28, 13)], FLESH[0])
			a.line([(7, 14), (12, 16), (22, 16), (27, 14)], FLESH[5])
		else:
			ball = a.disc(17, 13, 11.5, o)
			a.fill(ball, ramp("16040c", "6a4048", "a07a78", "c8a8a0", "e4ccc0", "fff0e4"), 5, 0.05, 0.62)
			for x0, y0, x1, y1 in ((7, 12, 11, 13), (26, 14, 23, 13), (9, 15, 12, 14)):
				if o > 3:
					a.line([(x0, y0), (x1, y1)], (170, 50, 70))
			m = a.disc(17, 13, 5.2) & nd.binary_erosion(ball)
			a.fill(m, iris, 4, 0.05, 0.55)
			a.px[a.disc(17, 13, 1.3, 4) & m, :3] = (12, 0, 6)
			a.dot(15, 11, (255, 255, 255))
		out.append(a)
	save("eye", *out)


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	banner(); lantern(); graves(); mist(); gear("gear_big", 52, 1); gear("gear_small", 36, 2); pendulum()
	shelves(); tome(); cages(); chain(); dragon(); king(); nest(); eyes()
	if len(sys.argv) > 1:   # 미리보기 한 장
		o = Image.new("RGB", (1900, 1300), (44, 42, 54))
		x = y = 6; row = 0
		for f in sorted(os.listdir(OUT)):
			if f.endswith(".png"):
				im = Image.open(os.path.join(OUT, f)); im = im.crop((0, 0, min(im.width, 420), im.height)); im = im.resize((im.width * 3, im.height * 3), 0)
				if x + im.width > 1890:
					x = 6; y += row + 8; row = 0
				o.paste(im, (x, y), im); x += im.width + 10; row = max(row, im.height)
		o.save(sys.argv[1])
