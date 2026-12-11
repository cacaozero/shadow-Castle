# 휴식처 석상 도트 그림 만들기 (PIL)
#   python tools/make_statues.py
# 만드는 것 (게임에서 2배로 그린다, 발밑 가운데가 기준점):
#   assets/sprites/statue_save.png    날개 달린 여신상 + 받침대 (96x136)
#   assets/sprites/statue_pillar.png  세이브 룸 양쪽 기둥 (32x48: 위 머리 16줄 / 몸통 16줄(세로로 되풀이) / 아래 받침 16줄)
#   assets/sprites/statue_warp.png    워프 아치 문 (64x92, 가운데 빈 곳에 pixelfx 포털이 들어간다)
#   assets/sprites/statue_griffin.png 워프 문 옆 그리핀 석상 (오른쪽을 본다, 40x56)
# 빛나는 것(세이브 구슬, 워프 포털)은 pixelfx 시트(assets/fx/save_orb, warp_portal)로 따로 재생한다.
import os
import random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")


def hexc(h):
	h = h.lstrip("#")
	return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), 255)


# 어두운 쪽 -> 밝은 쪽. [외곽선, 그림자, 바탕, 밝은 면, 하이라이트]
STONE = [hexc(c) for c in ["#0d0c16", "#25243a", "#3b3a55", "#57587a", "#7f82a6"]]
MARBLE = [hexc(c) for c in ["#0e0d18", "#36384f", "#555a76", "#7d84a3", "#b4bbd6"]]
BRONZE = [hexc(c) for c in ["#120c08", "#3a2a1a", "#5a4228", "#80623a", "#b08d55"]]
DARK = [hexc(c) for c in ["#08070e", "#16152a", "#221f3a", "#2f2b4e", "#403a66"]]
RUNE_BLUE = hexc("#7fd4ff")
RUNE_BLUE2 = hexc("#2f7fcc")
RUNE_VIOLET = hexc("#c9a2ff")
RUNE_VIOLET2 = hexc("#7a4fd0")


class Canvas:
	def __init__(self, w, h):
		self.w = w
		self.h = h
		self.px = [[None] * w for _ in range(h)]

	def put(self, x, y, c):
		if 0 <= x < self.w and 0 <= y < self.h:
			self.px[y][x] = c

	def get(self, x, y):
		if 0 <= x < self.w and 0 <= y < self.h:
			return self.px[y][x]
		return None

	# 마스크(칸 집합) 하나를 그린다: 왼쪽 위에서 빛, 오른쪽 아래 그림자, 둘레 외곽선, 돌결 점묘
	def shape(self, cells, pal, seed=1, grain=0.03, outline=True):
		rnd = random.Random(seed)
		s = set(cells)
		for (x, y) in s:
			c = pal[2]
			lt = (x - 1, y) not in s or (x, y - 1) not in s
			rb = (x + 1, y) not in s or (x, y + 1) not in s
			lt2 = (x - 2, y) not in s or (x, y - 2) not in s
			if lt:
				c = pal[4]
			elif rb:
				c = pal[1]
			elif lt2:
				c = pal[3]
			elif rnd.random() < grain:
				c = pal[1] if rnd.random() < 0.6 else pal[3]
			self.put(x, y, c)
		if outline:
			for (x, y) in s:
				for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
					n = (x + dx, y + dy)
					if n not in s and self.get(*n) is None:
						self.put(n[0], n[1], pal[0])

	def save(self, path):
		im = Image.new("RGBA", (self.w, self.h), (0, 0, 0, 0))
		for y in range(self.h):
			for x in range(self.w):
				if self.px[y][x] is not None:
					im.putpixel((x, y), self.px[y][x])
		im.save(path)


def rect(x0, y0, x1, y1):
	return [(x, y) for y in range(y0, y1) for x in range(x0, x1)]


def poly(pts):
	# 꼭짓점 목록 안쪽 칸 (짝홀 규칙)
	xs = [p[0] for p in pts]
	ys = [p[1] for p in pts]
	out = []
	for y in range(int(min(ys)), int(max(ys)) + 1):
		for x in range(int(min(xs)), int(max(xs)) + 1):
			cx, cy = x + 0.5, y + 0.5
			inside = False
			j = len(pts) - 1
			for i in range(len(pts)):
				xi, yi = pts[i]
				xj, yj = pts[j]
				if (yi > cy) != (yj > cy) and cx < (xj - xi) * (cy - yi) / (yj - yi) + xi:
					inside = not inside
				j = i
			if inside:
				out.append((x, y))
	return out


def disc(cx, cy, r):
	return [(x, y) for y in range(int(cy - r) - 1, int(cy + r) + 2) for x in range(int(cx - r) - 1, int(cx + r) + 2)
		if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r]


def mirror(cells, cx2):
	# cx2 = 가운데 x의 두 배 (짝수 폭 그림이면 w)
	return [(cx2 - 1 - x, y) for (x, y) in cells]


# ---------------------------------------------------------------- 세이브 여신상
def feather_layer(cv, top, bottom_y, x_in, x_out, pal, seed, cx2, side):
	# 위 가장자리 top(x->y)에서 아래 bottom_y 까지, 아래 끝은 톱니(깃털 끝)
	cells = []
	for x in range(x_out, x_in + 1):
		y0 = top(x)
		k = (x - x_out) % 6
		y1 = bottom_y(x) + (3 - abs(k - 3))   # 깃털 끝마다 뾰족
		for y in range(int(y0), int(y1)):
			cells.append((x, y))
	if side == 1:
		cells = mirror(cells, cx2)
	cv.shape(cells, pal, seed=seed, grain=0.0)
	# 깃대 줄: 깃털마다 비스듬한 어두운 선
	for x in range(x_out + 3, x_in, 6):
		y0 = int(top(x)) + 2
		y1 = int(bottom_y(x)) + 1
		for y in range(y0, y1):
			xx = x + (y - y0) // 5
			if side == 1:
				xx = cx2 - 1 - xx
			if cv.get(xx, y) not in (None, pal[0]):
				cv.put(xx, y, pal[1])


def make_save():
	W, H = 96, 136
	cv = Canvas(W, H)
	cx2 = W
	# 날개 세 겹 (뒤에서 앞으로). 위 날개는 높이 솟고 바깥으로 갈수록 올라간다
	for side in (0, 1):
		feather_layer(cv, lambda x: 6 + (x - 4) * 0.9 if x < 30 else 28 + (x - 30) * 0.6, lambda x: 40 + (x - 4) * 0.55, 44, 4, STONE, 11 + side, cx2, side)
		feather_layer(cv, lambda x: 34 + (x - 8) * 0.35, lambda x: 58 + (x - 8) * 0.45, 44, 8, MARBLE, 13 + side, cx2, side)
		feather_layer(cv, lambda x: 56 + (x - 16) * 0.2, lambda x: 72 + (x - 16) * 0.4, 44, 16, STONE, 15 + side, cx2, side)
	# 받침대 세 단
	cv.shape(rect(8, 126, 88, 136), STONE, seed=21, grain=0.03)
	cv.shape(rect(16, 116, 80, 126), STONE, seed=22, grain=0.03)
	cv.shape(rect(26, 100, 70, 116), MARBLE, seed=23, grain=0.02)
	for x in range(30, 66):
		cv.put(x, 103, MARBLE[1])
		cv.put(x, 112, MARBLE[1])
	for (x, y) in poly([(48, 104), (52, 108), (48, 112), (44, 108)]):
		cv.put(x, y, RUNE_BLUE2)
	for (x, y) in ((47, 106), (48, 106), (47, 107)):
		cv.put(x, y, RUNE_BLUE)
	# 겉옷 (아래로 퍼지고 발치에서 받침에 닿는다)
	robe = poly([(34, 100), (62, 100), (57, 78), (56, 50), (40, 50), (39, 78)])
	cv.shape(robe, MARBLE, seed=31, grain=0.0)
	for x0, x1 in ((44, 40), (48, 48), (52, 56)):
		for y in range(72, 99):
			x = int(round(x0 + (x1 - x0) * (y - 72) / 27.0))
			if cv.get(x, y) not in (None, MARBLE[0]):
				cv.put(x, y, MARBLE[1])
				if cv.get(x - 1, y) not in (None, MARBLE[0]):
					cv.put(x - 1, y, MARBLE[3])
	# 어깨와 가슴
	cv.shape(poly([(39, 54), (57, 54), (55, 42), (41, 42)]), MARBLE, seed=32, grain=0.0)
	# 두 팔: 어깨에서 내려와 가슴 앞에서 두 손을 모아 구슬을 받친다
	for side in (0, 1):
		arm = poly([(41, 44), (37, 46), (36, 56), (40, 64), (46, 66), (47, 62), (42, 58), (41, 50)])
		if side == 1:
			arm = mirror(arm, cx2)
		cv.shape(arm, MARBLE, seed=33 + side, grain=0.0)
	# 모은 손 (구슬 받침)
	cv.shape(poly([(41, 64), (55, 64), (52, 68), (44, 68)]), MARBLE, seed=35, grain=0.0)
	# 목, 머리, 두건
	cv.shape(rect(45, 38, 51, 43), MARBLE, seed=36, grain=0.0)
	cv.shape(disc(48, 33, 5.5), MARBLE, seed=37, grain=0.0)
	hood = poly([(41, 40), (41, 30), (44, 25), (48, 24), (52, 25), (55, 30), (55, 40), (53, 44), (52, 32), (50, 29), (46, 29), (44, 32), (43, 44)])
	cv.shape(hood, STONE, seed=38, grain=0.0)
	# 고개 숙인 얼굴: 감은 눈과 그림자
	cv.put(46, 34, MARBLE[1])
	cv.put(50, 34, MARBLE[1])
	cv.put(48, 37, MARBLE[1])
	os.makedirs(OUT, exist_ok=True)
	cv.save(os.path.join(OUT, "statue_save.png"))


# 세이브 룸 기둥: 위 16줄 머리, 가운데 16줄 몸통(되풀이), 아래 16줄 받침
def make_pillar():
	W, H = 32, 48
	cv = Canvas(W, H)
	cv.shape(rect(1, 2, 31, 12), STONE, seed=41, grain=0.03)     # 머리 판
	cv.shape(rect(5, 12, 27, 16), STONE, seed=42, grain=0.03)
	# 몸통: 홈이 파인 기둥 (위아래로 이어지도록 외곽선 없이 칸 전체를 채우고 둘레만 직접 그린다)
	for y in range(16, 32):
		for x in range(6, 26):
			c = STONE[2]
			if x in (6,):
				c = STONE[0]
			elif x in (25,):
				c = STONE[0]
			elif x in (7, 8):
				c = STONE[4]
			elif x in (23, 24):
				c = STONE[1]
			elif x in (12, 18):
				c = STONE[1]
			elif x in (13, 19):
				c = STONE[3]
			cv.put(x, y, c)
	cv.shape(rect(5, 32, 27, 36), STONE, seed=43, grain=0.03)    # 아래 받침
	cv.shape(rect(1, 36, 31, 47), STONE, seed=44, grain=0.03)
	cv.save(os.path.join(OUT, "statue_pillar.png"))


# ---------------------------------------------------------------- 워프 아치 문
def make_warp():
	W, H = 64, 92
	cv = Canvas(W, H)
	cx2 = W
	# 문 안쪽 어둠 (포털 뒤 배경)
	inner = poly([(14, 90), (14, 30), (18, 20), (26, 13), (32, 11), (38, 13), (46, 20), (50, 30), (50, 90)])
	for (x, y) in inner:
		cv.put(x, y, DARK[2] if (x + y) % 2 == 0 else DARK[1])
	# 양쪽 기둥
	for side in (0, 1):
		col = rect(5, 26, 14, 86)
		if side == 1:
			col = mirror(col, cx2)
		cv.shape(col, BRONZE, seed=51 + side, grain=0.04)
	# 아치 돌 (반원 띠)
	arch = []
	for (x, y) in poly([(3, 30), (6, 16), (14, 6), (24, 1), (40, 1), (50, 6), (58, 16), (61, 30), (51, 30), (49, 22), (44, 15), (37, 11), (27, 11), (20, 15), (15, 22), (13, 30)]):
		arch.append((x, y))
	cv.shape(arch, BRONZE, seed=53, grain=0.03)
	# 아치 돌 이음매
	for ang_pts in (((8, 22), (14, 24)), ((14, 10), (19, 15)), ((25, 3), (27, 10)), ((39, 3), (37, 10)), ((50, 10), (45, 15)), ((56, 22), (50, 24))):
		(x0, y0), (x1, y1) = ang_pts
		n = max(abs(x1 - x0), abs(y1 - y0))
		for t in range(n + 1):
			x = round(x0 + (x1 - x0) * t / n)
			y = round(y0 + (y1 - y0) * t / n)
			if cv.get(x, y) not in (None, BRONZE[0]):
				cv.put(x, y, BRONZE[1])
	# 쐐기돌에 보라 룬
	cv.shape(rect(29, 0, 35, 9), BRONZE, seed=54, grain=0.0)
	for (x, y) in ((31, 3), (32, 3), (31, 4), (32, 5), (31, 6), (32, 6)):
		cv.put(x, y, RUNE_VIOLET)
	# 기둥의 룬 (세로 줄)
	for side in (0, 1):
		for k, y in enumerate(range(36, 80, 9)):
			x = 9 if side == 0 else cx2 - 1 - 9
			cv.put(x, y, RUNE_VIOLET2)
			cv.put(x, y + 1, RUNE_VIOLET if k % 2 == 0 else RUNE_VIOLET2)
			cv.put(x + (1 if side == 0 else -1), y + 1, RUNE_VIOLET2)
	# 기둥 머리와 받침
	for side in (0, 1):
		for cells in (rect(3, 26, 16, 30), rect(3, 84, 16, 92)):
			if side == 1:
				cells = mirror(cells, cx2)
			cv.shape(cells, BRONZE, seed=55 + side, grain=0.03)
	# 문턱
	cv.shape(rect(14, 88, 50, 92), STONE, seed=57, grain=0.1, outline=False)
	cv.save(os.path.join(OUT, "statue_warp.png"))


# 그리핀 석상 (오른쪽을 본다). 받침 위에 앉아 날개를 세운 모습
def make_griffin():
	W, H = 40, 56
	cv = Canvas(W, H)
	# 날개 (뒤)
	cv.shape(poly([(14, 30), (8, 18), (4, 4), (10, 8), (16, 14), (22, 24), (20, 32)]), BRONZE, seed=61, grain=0.02)
	for k in range(4):
		for t in range(6):
			x = 7 + k * 3 + t // 2
			y = 10 + k * 4 + t * 2
			if cv.get(x, y) not in (None, BRONZE[0]):
				cv.put(x, y, BRONZE[1])
	# 받침
	cv.shape(rect(4, 46, 36, 56), STONE, seed=62, grain=0.04)
	# 몸통 (앉은 사자 몸)
	cv.shape(poly([(8, 46), (10, 34), (16, 28), (26, 28), (30, 34), (30, 46)]), BRONZE, seed=63, grain=0.03)
	# 앞다리
	cv.shape(rect(25, 36, 30, 46), BRONZE, seed=64, grain=0.0)
	# 목과 머리 (독수리 머리)
	cv.shape(poly([(22, 30), (24, 20), (28, 16), (32, 18), (32, 26), (28, 32)]), BRONZE, seed=65, grain=0.04)
	cv.shape(disc(29, 17, 4.5), BRONZE, seed=66, grain=0.0)
	# 부리
	cv.shape(poly([(32, 15), (38, 18), (35, 20), (32, 20)]), BRONZE, seed=67, grain=0.0)
	# 눈 (보라빛)
	cv.put(30, 16, RUNE_VIOLET)
	# 꼬리
	cv.shape(poly([(8, 44), (3, 40), (2, 34), (4, 34), (6, 40), (10, 42)]), BRONZE, seed=68, grain=0.0)
	cv.save(os.path.join(OUT, "statue_griffin.png"))


if __name__ == "__main__":
	make_save()
	make_pillar()
	make_warp()
	make_griffin()
	print("statue sprites ->", os.path.abspath(OUT))
