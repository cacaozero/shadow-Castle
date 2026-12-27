# 방 꾸밈 구조물 도트 그림 만들기 (PIL)
#   python tools/make_decor.py
# 만드는 것: assets/decor/<이름>.png (게임에서 2배로 그린다, 발밑 가운데가 기준점, 천장 것은 위 가운데가 기준점)
# room.gd "방 꾸밈" 구역(DECOR_ART)이 방마다 자동으로 배치한다. 돌 색은 무채색에 가깝게 그리고 게임에서 구역 벽 색으로 물들인다.
#   바닥 배경(밟지 않음): column_broken 부서진 기둥, statue_knight 기사 석상, rubble 잔해 더미, skulls 해골 더미,
#                         weapon_rack 무기 걸이, urn 항아리, bookpile 책 더미
#   바닥 장애물(올라설 수 있음): masonry 무너진 석재(2칸), tomb 석관(2칸), fallen_column 쓰러진 기둥(3칸)
#   천장: chandelier 샹들리에(불꽃은 pixelfx candle), cage 매달린 철창, banner 깃발, cobweb 거미줄(왼쪽 위 구석용)
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from make_statues import Canvas, rect, poly, disc, mirror, hexc  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "decor")

# 어두운 쪽 -> 밝은 쪽. [외곽선, 그림자, 바탕, 밝은 면, 하이라이트]
STONE = [hexc(c) for c in ["#0d0c12", "#2a2a33", "#45454f", "#62626c", "#8a8a94"]]
STONE2 = [hexc(c) for c in ["#0d0c12", "#24242c", "#3a3a44", "#55555f", "#767680"]]
WOOD = [hexc(c) for c in ["#100a06", "#36230f", "#523519", "#704a24", "#93683a"]]
IRON = [hexc(c) for c in ["#08080c", "#1e1f26", "#33353f", "#4f5260", "#7c8092"]]
GOLD = [hexc(c) for c in ["#140c02", "#4a3410", "#7a5a1c", "#a8822e", "#e0bc5a"]]
CLOTH = [hexc(c) for c in ["#12060a", "#3e0f1a", "#5e1828", "#82253a", "#a83a50"]]
BONE = [hexc(c) for c in ["#14110c", "#5a5244", "#8a806a", "#b0a68c", "#d8cfb4"]]
PAPER = [hexc(c) for c in ["#14110c", "#6a5a3c", "#9a8660", "#c0ac80", "#e2d2a8"]]
BOOKS = [hexc(c) for c in ["#4a1a1a", "#1a2e4a", "#2e4a1a", "#4a3a1a", "#3a1a4a"]]


def save(cv, name):
	cv.save(os.path.join(OUT, name + ".png"))


def cracks(cv, cells, pal, rnd, n=3):
	s = list(cells)
	for _ in range(n):
		x, y = rnd.choice(s)
		for _ in range(rnd.randint(3, 6)):
			if cv.get(x, y) not in (None, pal[0]):
				cv.put(x, y, pal[0])
			x += rnd.choice((-1, 0, 1))
			y += 1


# ---------------------------------------------------------------- 부서진 기둥 (20x56)
def column_broken():
	w, h = 20, 56
	cv = Canvas(w, h)
	rnd = random.Random(3)
	# 받침
	cv.shape(rect(1, 50, 19, 56), STONE, seed=1)
	cv.shape(rect(3, 46, 17, 50), STONE, seed=2)
	# 몸통 (위가 부러진 들쭉날쭉한 끝)
	body = []
	for x in range(5, 15):
		top = 8 + ((x * 7) % 5) + (3 if x in (9, 10) else 0) + (x - 5) // 2
		for y in range(top, 46):
			body.append((x, y))
	cv.shape(body, STONE, seed=3, grain=0.06)
	# 세로 홈
	for x in (7, 10, 13):
		for y in range(16, 45):
			if cv.get(x, y) not in (None, STONE[0]):
				cv.put(x, y, STONE[1])
	cracks(cv, body, STONE, rnd, 2)
	# 바닥에 떨어진 조각
	cv.shape(poly([(13, 56), (15, 52), (19, 53), (20, 56)]), STONE2, seed=4)
	save(cv, "column_broken")


# ---------------------------------------------------------------- 기사 석상 (24x46)
def statue_knight():
	w, h = 24, 46
	cv = Canvas(w, h)
	cv.shape(rect(1, 40, 23, 46), STONE2, seed=1)            # 받침
	cv.shape(rect(3, 37, 21, 40), STONE2, seed=2)
	# 몸 (망토 두른 기사, 칼을 앞에 세움)
	cloak = poly([(6, 37), (8, 14), (12, 12), (16, 14), (18, 37)])
	cv.shape(cloak, STONE, seed=3, grain=0.04)
	cv.shape(rect(9, 6, 15, 13), STONE, seed=4)              # 투구
	cv.shape(rect(8, 9, 16, 11), STONE, seed=5)              # 투구 챙
	for x in range(10, 14):
		cv.put(x, 10, STONE[0])                               # 눈구멍
	cv.shape(rect(11, 3, 13, 6), STONE, seed=6)              # 장식 깃
	# 칼 (가운데, 손잡이를 두 손으로 쥠)
	cv.shape(rect(11, 18, 13, 36), IRON, seed=7, grain=0.0)
	cv.shape(rect(8, 17, 16, 18), IRON, seed=8, grain=0.0)
	cv.shape(rect(10, 15, 14, 17), STONE, seed=9)            # 손
	# 이끼·금
	rnd = random.Random(9)
	cracks(cv, cloak, STONE, rnd, 2)
	save(cv, "statue_knight")


# ---------------------------------------------------------------- 잔해 더미 (24x8)
def rubble():
	cv = Canvas(24, 9)
	cv.shape(poly([(1, 9), (4, 4), (8, 3), (11, 5), (11, 9)]), STONE, seed=1)
	cv.shape(poly([(9, 9), (13, 2), (18, 3), (20, 9)]), STONE2, seed=2)
	cv.shape(poly([(17, 9), (20, 5), (24, 6), (24, 9)]), STONE, seed=3)
	cv.shape(rect(6, 7, 9, 9), STONE2, seed=4)
	save(cv, "rubble")


# ---------------------------------------------------------------- 해골 더미 (18x9)
def skulls():
	cv = Canvas(18, 10)
	cv.shape(rect(1, 8, 17, 10), BONE, seed=1)                # 뼈 무더기 바닥
	for i, (cx, cy) in enumerate(((4.5, 6.0), (13.0, 6.0), (8.5, 3.5))):
		cv.shape(disc(cx, cy, 3.0), BONE, seed=2 + i, grain=0.0)
		cv.put(int(cx) - 1, int(cy), BONE[0])
		cv.put(int(cx) + 1, int(cy), BONE[0])
	# 엇갈린 뼈
	for k in range(7):
		cv.put(1 + k * 2, 8, BONE[3])
	save(cv, "skulls")


# ---------------------------------------------------------------- 무기 걸이 (20x24)
def weapon_rack():
	cv = Canvas(22, 26)
	cv.shape(rect(2, 22, 20, 26), WOOD, seed=1)
	cv.shape(rect(3, 4, 5, 22), WOOD, seed=2)
	cv.shape(rect(17, 4, 19, 22), WOOD, seed=3)
	cv.shape(rect(3, 9, 19, 11), WOOD, seed=4)
	# 창 두 자루, 검 한 자루
	for x in (8, 14):
		cv.shape(rect(x, 2, x + 1, 22), WOOD, seed=5, grain=0.0, outline=False)
		cv.shape(poly([(x - 1, 3), (x + 0.5, -1), (x + 2, 3)]), IRON, seed=6, grain=0.0)
	cv.shape(rect(11, 6, 12, 20), IRON, seed=7, grain=0.0)
	cv.shape(rect(9, 18, 14, 19), GOLD, seed=8, grain=0.0)
	save(cv, "weapon_rack")


# ---------------------------------------------------------------- 항아리 (12x16)
def urn():
	cv = Canvas(12, 16)
	body = poly([(2, 15), (1, 9), (3, 5), (4, 3), (8, 3), (9, 5), (11, 9), (10, 15)])
	cv.shape(body, STONE, seed=1, grain=0.02)
	cv.shape(rect(3, 1, 9, 3), STONE, seed=2)
	for x in range(2, 10):
		if cv.get(x, 9) not in (None, STONE[0]):
			cv.put(x, 9, GOLD[2])
	save(cv, "urn")


# ---------------------------------------------------------------- 책 더미 (18x12)
def bookpile():
	cv = Canvas(18, 13)
	y = 12
	rnd = random.Random(5)
	for i, (x0, x1, th) in enumerate(((1, 15, 3), (2, 13, 2), (3, 16, 3), (4, 12, 2))):
		pal = [BOOKS[i % len(BOOKS)]] * 1
		col = BOOKS[(i * 2) % len(BOOKS)]
		p = [STONE[0], tuple(max(0, v - 20) for v in col[:3]) + (255,), col, tuple(min(255, v + 30) for v in col[:3]) + (255,),
			tuple(min(255, v + 60) for v in col[:3]) + (255,)]
		cv.shape(rect(x0, y - th, x1, y), p, seed=10 + i, grain=0.0)
		for xx in range(x0 + 1, x1 - 1):
			cv.put(xx, y - th, PAPER[3])
		y -= th
	cv.shape(rect(9, y - 2, 16, y), PAPER, seed=20, grain=0.0)   # 펼친 책
	cv.put(12, y - 2, PAPER[1])
	save(cv, "bookpile")


# ---------------------------------------------------------------- 무너진 석재 (32x16) 장애물
def masonry():
	cv = Canvas(32, 16)
	rnd = random.Random(7)
	blocks = [rect(0, 8, 14, 16), rect(13, 9, 31, 16), rect(3, 2, 17, 9), poly([(17, 9), (19, 4), (29, 3), (30, 9)])]
	for i, b in enumerate(blocks):
		cv.shape(b, STONE if i % 2 == 0 else STONE2, seed=30 + i, grain=0.05)
	for b in blocks:
		cracks(cv, b, STONE, rnd, 1)
	cv.shape(rect(27, 13, 32, 16), STONE2, seed=40)
	save(cv, "masonry")


# ---------------------------------------------------------------- 석관 (32x14) 장애물
def tomb():
	cv = Canvas(32, 15)
	cv.shape(rect(1, 5, 31, 15), STONE, seed=1, grain=0.04)
	cv.shape(rect(0, 2, 32, 6), STONE2, seed=2)                # 뚜껑
	# 뚜껑 위 십자 문양
	for x in range(8, 24):
		cv.put(x, 3, STONE[1])
	for y in range(2, 6):
		cv.put(11, y, STONE[1])
	# 옆면 아치 무늬
	for cx in (8, 16, 24):
		for (x, y) in disc(cx, 10.5, 3.0):
			if y <= 10 and cv.get(x, y) not in (None, STONE[0]):
				if (x - cx) ** 2 + (y - 10.5) ** 2 > 4:
					cv.put(x, y, STONE[1])
		for y in range(10, 14):
			cv.put(cx - 3, y, STONE[1])
			cv.put(cx + 2, y, STONE[1])
	save(cv, "tomb")


# ---------------------------------------------------------------- 쓰러진 기둥 (48x14) 장애물
def fallen_column():
	cv = Canvas(48, 15)
	rnd = random.Random(11)
	body = rect(3, 3, 40, 14)
	cv.shape(body, STONE, seed=1, grain=0.05)
	for y in (5, 8, 11):
		for x in range(4, 39):
			if cv.get(x, y) not in (None, STONE[0]):
				cv.put(x, y, STONE[1])
	# 머리(기둥머리)와 부서진 끝
	cv.shape(rect(0, 1, 5, 15), STONE2, seed=2)
	end = poly([(39, 3), (43, 5), (41, 8), (44, 11), (40, 14)])
	cv.shape(end, STONE2, seed=3)
	cv.shape(poly([(42, 15), (44, 11), (48, 12), (48, 15)]), STONE, seed=4)
	cracks(cv, body, STONE, rnd, 3)
	save(cv, "fallen_column")


# ---------------------------------------------------------------- 샹들리에 (34x18), 위 가운데가 기준점 (사슬은 게임에서 그림)
def chandelier():
	cv = Canvas(34, 20)
	cv.shape(rect(16, 0, 18, 6), IRON, seed=1, grain=0.0)
	ring = [(x, y) for (x, y) in disc(17, 10, 15) if 9 <= y <= 12 and (x - 17) ** 2 + ((y - 10) * 2.6) ** 2 <= 225]
	cv.shape(ring, IRON, seed=2, grain=0.0)
	cv.shape(poly([(13, 12), (17, 19), (21, 12)]), IRON, seed=3, grain=0.0)
	# 촛대 컵 (불꽃은 게임에서 pixelfx candle)
	for x in (3, 10, 17, 24, 31):
		cv.shape(rect(x - 1, 6, x + 2, 9), GOLD, seed=x, grain=0.0)
		cv.shape(rect(x, 3, x + 1, 6), PAPER, seed=x + 1, grain=0.0, outline=False)
	save(cv, "chandelier")


# ---------------------------------------------------------------- 매달린 철창 (16x26)
def cage():
	cv = Canvas(16, 26)
	cv.shape(rect(7, 0, 9, 3), IRON, seed=1, grain=0.0)
	cv.shape(poly([(2, 7), (8, 2), (14, 7)]), IRON, seed=2, grain=0.0)
	cv.shape(rect(1, 23, 15, 26), IRON, seed=3, grain=0.0)
	for x in (2, 5, 8, 11, 14):
		for y in range(7, 23):
			cv.put(x, y, IRON[3] if x < 8 else IRON[2])
	for x in range(2, 15):
		cv.put(x, 14, IRON[2])
	# 안의 해골
	cv.shape(disc(7.5, 19.5, 2.5), BONE, seed=4, grain=0.0)
	cv.put(6, 19, BONE[0])
	cv.put(8, 19, BONE[0])
	save(cv, "cage")


# ---------------------------------------------------------------- 깃발 (14x34)
def banner():
	cv = Canvas(16, 36)
	cv.shape(rect(0, 0, 16, 2), WOOD, seed=1, grain=0.0)
	cloth = poly([(2, 2), (14, 2), (14, 33), (8, 28), (2, 33)])
	cv.shape(cloth, CLOTH, seed=2, grain=0.02)
	# 금색 테두리와 문장(칼과 왕관)
	for y in range(3, 29):
		cv.put(3, y, GOLD[3])
		cv.put(12, y, GOLD[2])
	for y in range(9, 21):
		cv.put(8, y, GOLD[4] if y < 12 else GOLD[3])
	for x in range(6, 11):
		cv.put(x, 12, GOLD[3])
	for x in (6, 8, 10):
		cv.put(x, 6, GOLD[4])
	for x in range(6, 11):
		cv.put(x, 7, GOLD[3])
	# 찢어진 구멍
	cv.put(5, 24, None)
	cv.put(11, 18, None)
	save(cv, "banner")


# ---------------------------------------------------------------- 거미줄 (18x18), 왼쪽 위 구석용 (오른쪽은 뒤집어 씀)
def cobweb():
	cv = Canvas(18, 18)
	c1 = (200, 200, 210, 150)
	c2 = (160, 160, 175, 110)
	for i in range(18):
		cv.put(i, 0, c2)
		cv.put(0, i, c2)
	for k in range(17):
		cv.put(k, k, c1)
		cv.put(k // 2, k, c2)
		cv.put(k, k // 2, c2)
	for r in (5, 9, 13):
		for t in range(0, r + 1):
			x = t
			y = r - t
			if (x + y) % 2 == 0:
				cv.put(x + (1 if t % 3 == 0 else 0), y, c2)
	save(cv, "cobweb")


if __name__ == "__main__":
	os.makedirs(OUT, exist_ok=True)
	for f in (column_broken, statue_knight, rubble, skulls, weapon_rack, urn, bookpile,
			masonry, tomb, fallen_column, chandelier, cage, banner, cobweb):
		f()
	print("decor sprites ->", os.path.abspath(OUT))
