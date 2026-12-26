"""인벤토리 창 도트 UI (2026-12-20). python3 tools/make_ui.py
assets/ui/ 에 9칸 나눔 그림(1배)을 만든다. main.gd InvMenu 가 2배로 늘려 그린다 (_nine).
- panel.png 48x48 (모서리 16): 검은 돌 바탕 + 쇠 테두리 + 금 모서리 장식
- box.png 32x32 (모서리 10): 설명 칸·프리셋 칸, 어두운 석판
- slot.png 24x24 (모서리 7): 장비·가방 칸, 안으로 파인 쇠 테
- rim.png 24x24 (모서리 7): 칸 테두리 한 줄(흰색, 희귀도 색을 곱해 씀)
- sel.png 28x28 (모서리 9): 고른 칸 금빛 모서리
- header.png 96x20 (가장자리 12): 제목 띠
"""
import os, random
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
os.makedirs(OUT, exist_ok=True)
C = lambda h, a=255: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5)) + (a,)
OUTL = C("#07060b")
STONE = [C("#14111d"), C("#181423"), C("#1c1829"), C("#110e18")]
IRON = [C("#2b2838"), C("#454158"), C("#625d78"), C("#8c87a3")]   # 어두움 → 밝음
GOLD = [C("#5a3a12"), C("#a8701e"), C("#e0a83a"), C("#ffe08a")]


def px(im, x, y, c):
	if 0 <= x < im.width and 0 <= y < im.height:
		im.putpixel((x, y), c)


def bevel(im, x0, y0, x1, y1, light, dark):
	for x in range(x0, x1 + 1):
		px(im, x, y0, light); px(im, x, y1, dark)
	for y in range(y0, y1 + 1):
		px(im, x0, y, light); px(im, x1, y, dark)


def panel():
	S = 48; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); rnd = random.Random(3)
	for y in range(S):
		for x in range(S):
			c = STONE[(x // 6 + (y // 4) * 3 + rnd.randint(0, 1)) % 3]
			if y % 8 == 7 or (x + (y // 8) * 5) % 12 == 0:
				c = STONE[3]   # 돌 이음매
			im.putpixel((x, y), c)
	bevel(im, 0, 0, S - 1, S - 1, OUTL, OUTL)
	bevel(im, 1, 1, S - 2, S - 2, IRON[2], IRON[0])
	bevel(im, 2, 2, S - 3, S - 3, IRON[1], IRON[0])
	bevel(im, 3, 3, S - 4, S - 4, IRON[3], IRON[1])
	bevel(im, 4, 4, S - 5, S - 5, IRON[1], IRON[0])
	bevel(im, 5, 5, S - 6, S - 6, OUTL, OUTL)
	bevel(im, 6, 6, S - 7, S - 7, STONE[3], STONE[2])
	# 금 모서리 장식 (네 모서리 같은 모양, 뒤집어서)
	orn = ["..ooooooo...",
		   ".oGGGGGGgo..",
		   "oGHHgggGGo..",
		   "oGHo..oGo...",
		   "oGgo...o....",
		   "oGg.........",
		   "oGGo........",
		   "oGo.........",
		   "oGo.........",
		   ".o..........",
		   "............",
		   "............"]
	cm = {"o": OUTL, "G": GOLD[1], "g": GOLD[0], "H": GOLD[3]}
	for cx, cy, fx, fy in ((0, 0, 1, 1), (S - 1, 0, -1, 1), (0, S - 1, 1, -1), (S - 1, S - 1, -1, -1)):
		for j, row in enumerate(orn):
			for i, ch in enumerate(row):
				if ch in cm:
					px(im, cx + fx * i, cy + fy * j, cm[ch])
		# 리벳
		px(im, cx + fx * 3, cy + fy * 3, GOLD[2])
	for k in range(16, S - 16, 8):   # 테두리 가운데 작은 리벳
		for (x, y) in ((k, 3), (k, S - 4), (3, k), (S - 4, k)):
			px(im, x, y, GOLD[2])
	im.save(os.path.join(OUT, "panel.png"))


def box():
	S = 32; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); rnd = random.Random(5)
	for y in range(S):
		for x in range(S):
			im.putpixel((x, y), C("#1a1726") if rnd.random() > 0.12 else C("#1e1a2c"))
	bevel(im, 0, 0, S - 1, S - 1, OUTL, OUTL)
	bevel(im, 1, 1, S - 2, S - 2, IRON[2], IRON[0])
	bevel(im, 2, 2, S - 3, S - 3, IRON[1], OUTL)
	bevel(im, 3, 3, S - 4, S - 4, C("#0e0c15"), C("#25213a"))
	for cx, cy in ((1, 1), (S - 2, 1), (1, S - 2), (S - 2, S - 2)):
		px(im, cx, cy, GOLD[2])
	im.save(os.path.join(OUT, "box.png"))


def slot():
	S = 24; im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
	for y in range(S):
		for x in range(S):
			im.putpixel((x, y), C("#0f0d17"))
	bevel(im, 0, 0, S - 1, S - 1, OUTL, OUTL)
	bevel(im, 1, 1, S - 2, S - 2, IRON[1], IRON[3])   # 안으로 파임: 위·왼쪽이 어둡고 아래·오른쪽이 밝다
	bevel(im, 2, 2, S - 3, S - 3, IRON[0], IRON[2])
	bevel(im, 3, 3, S - 4, S - 4, OUTL, C("#1d1a2a"))
	for cx, cy in ((1, 1), (S - 2, 1), (1, S - 2), (S - 2, S - 2)):
		px(im, cx, cy, IRON[3])
	im.save(os.path.join(OUT, "slot.png"))
	r = Image.new("RGBA", (S, S), (0, 0, 0, 0))
	bevel(r, 1, 1, S - 2, S - 2, (255, 255, 255, 255), (200, 200, 200, 255))
	bevel(r, 2, 2, S - 3, S - 3, (255, 255, 255, 120), (255, 255, 255, 90))
	r.save(os.path.join(OUT, "rim.png"))


def sel():
	S = 28; im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
	arm = 8
	for cx, cy, fx, fy in ((0, 0, 1, 1), (S - 1, 0, -1, 1), (0, S - 1, 1, -1), (S - 1, S - 1, -1, -1)):
		for i in range(arm):
			for t, c in ((0, OUTL), (1, GOLD[3]), (2, GOLD[1]), (3, OUTL)):
				px(im, cx + fx * i, cy + fy * t, c if i < arm - 1 or t in (1, 2) else OUTL)
				px(im, cx + fx * t, cy + fy * i, c if i < arm - 1 or t in (1, 2) else OUTL)
		px(im, cx + fx * 1, cy + fy * 1, (255, 255, 255, 255))
	im.save(os.path.join(OUT, "sel.png"))


def header():
	W, H = 96, 20; im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	for y in range(H):
		for x in range(W):
			im.putpixel((x, y), C("#3a1420") if 3 <= y <= H - 4 else (0, 0, 0, 0))
	for x in range(W):
		px(im, x, 2, OUTL); px(im, x, 3, GOLD[2]); px(im, x, 4, GOLD[0])
		px(im, x, H - 5, GOLD[0]); px(im, x, H - 4, GOLD[1]); px(im, x, H - 3, OUTL)
	for y in range(2, H - 2):   # 양 끝 제비꼬리
		d = abs(y - H // 2)
		for x in range(0, max(0, 6 - d)):
			px(im, x, y, (0, 0, 0, 0)); px(im, W - 1 - x, y, (0, 0, 0, 0))
		px(im, max(0, 6 - d), y, OUTL); px(im, W - 1 - max(0, 6 - d), y, OUTL)
	im.save(os.path.join(OUT, "header.png"))


panel(); box(); slot(); sel(); header()
print("ui ok")
