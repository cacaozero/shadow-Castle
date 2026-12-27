#!/usr/bin/env python3
"""맵에 놓이는 함정 도트 (1배, assets/traps/*.png). 다시 만들기: python3 tools/make_traps.py
  spikes.png    32x32 칸 4개: 바닥 가시 (칸마다 다른 모양)
  crusher.png   32x34 칸 4개: 떨어지는 천장 왼쪽 / 가운데 / 오른쪽 / 한 칸짜리
  crusher_face.png 22x16 해골 장식, chain.png 8x12 사슬 (위아래로 이어짐)
  platform.png  32x18 칸 4개: 움직이는 발판 왼쪽 / 가운데 / 오른쪽 / 한 칸짜리
  platform_hub.png 16x16 도르래, rail.png 16x6 길 (가로로 이어짐), rail_end.png 16x16 길 끝
독 늪 겉면은 tools/pixelfx/nature/bog-surface.js"""
import os
import random
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "traps")
K = (11, 12, 20)
IRON = [(22, 23, 33), (38, 40, 54), (59, 62, 79), (88, 93, 112), (129, 137, 156), (186, 195, 210)]
WOOD = [(33, 21, 18), (56, 36, 27), (83, 54, 36), (113, 76, 48), (147, 104, 65)]
RUST = [(74, 38, 26), (112, 58, 34), (150, 84, 46)]
BLOOD = [(70, 14, 20), (118, 22, 28), (166, 38, 38)]
BONE = [(74, 66, 62), (120, 110, 98), (170, 158, 136), (212, 203, 178)]


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def px(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((int(x), int(y)), c + (255,))


def rect(im, x, y, w, h, c):
    for j in range(h):
        for i in range(w):
            px(im, x + i, y + j, c)


def spikes():
    im = new(128, 32)
    sets = [[(4, 17, 0), (12, 13, -1), (20, 18, 1), (28, 14, 0)], [(4, 14, 1), (12, 18, 0), (20, 15, 0), (28, 17, -1)],
            [(4, 18, -1), (12, 15, 1), (20, 13, 0), (28, 18, 0)], [(4, 13, 0), (12, 17, 1), (20, 17, -1), (28, 15, 1)]]
    for k, row in enumerate(sets):
        t, r = new(32, 32), random.Random(40 + k)
        for n, (cx, h, lean) in enumerate(row):
            for j in range(h):                          # j: 아래에서 위로
                u = j / h
                half = 3.2 * (1 - u) ** 0.9
                c = cx + lean * u
                a, b = round(c - half), round(c + half) - 1
                b = max(a, b)
                y = 28 - j
                px(t, a - 1, y, K)
                px(t, b + 1, y, K)
                for x in range(a, b + 1):
                    col = IRON[5] if x == a and u > 0.2 else IRON[4] if x <= c - 0.5 else IRON[2] if x == b else IRON[3]
                    if u < 0.15:
                        col = IRON[2] if x <= c else IRON[1]
                    px(t, x, y, col)
                if j == h - 1:
                    px(t, a, y - 1, K)
            if (n + k) % 2 == 0:                        # 마른 핏자국: 끝에서 흘러내린 것
                top = 28 - h + 1
                for d in range(r.randint(4, 7)):
                    for x in range(cx - 4, cx + 5):
                        if 0 <= x < 32 and t.getpixel((x, top + d))[3] and t.getpixel((x, top + d))[:3] != K and (d < 4 or x <= cx - 1):
                            px(t, x, top + d, BLOOD[2] if d < 2 else BLOOD[1] if d < 4 else BLOOD[0])
            else:
                for d in (4, 5, 8):
                    px(t, cx + (d % 2), 28 - d, RUST[d % 3])
        rect(t, 0, 28, 32, 4, IRON[1])                  # 가시가 박힌 쇠틀
        rect(t, 0, 27, 32, 1, K)
        rect(t, 0, 28, 32, 1, IRON[3])
        rect(t, 0, 31, 32, 1, K)
        for x in range(32):
            if r.random() < 0.22:
                px(t, x, 28, IRON[2])
            if r.random() < 0.16:
                px(t, x, 29 + r.randint(0, 1), RUST[r.randint(0, 1)])
        for x in (0, 16):
            px(t, x + 7, 29, IRON[4]); px(t, x + 8, 30, K)
        rect(t, 31, 28, 1, 3, K)
        im.paste(t, (k * 32, 0))
    im.save(os.path.join(OUT, "spikes.png"))


def crusher():
    im = new(128, 34)
    for k, (left, right) in enumerate([(1, 0), (0, 0), (0, 1), (1, 1)]):
        t, r = new(32, 34), random.Random(7 + k)
        for y in range(23):
            for x in range(32):
                c = IRON[1] if y > 13 else IRON[2]
                if (x * 7 + y * 13 + k) % 23 == 0:
                    c = IRON[1] if c == IRON[2] else IRON[0]
                px(t, x, y, c)
        rect(t, 0, 0, 32, 1, K); rect(t, 0, 1, 32, 1, IRON[4]); rect(t, 0, 2, 32, 2, IRON[3]); rect(t, 0, 4, 32, 1, IRON[0])
        rect(t, 0, 17, 32, 1, IRON[3]); rect(t, 0, 18, 32, 3, IRON[2]); rect(t, 0, 21, 32, 1, IRON[0]); rect(t, 0, 22, 32, 1, K)
        rect(t, 0 if not left else 0, 5, 1, 12, IRON[0])         # 판 이음매
        rect(t, 1, 5, 1, 12, IRON[3])
        for x in (5, 26):
            for y in (7, 14):
                rect(t, x, y, 2, 2, IRON[4]); px(t, x + 1, y + 1, IRON[1]); px(t, x, y + 2, IRON[0]); px(t, x + 1, y + 2, IRON[0])
        for _ in range(5):                                       # 녹물
            x, y = r.randint(3, 28), r.randint(5, 9)
            for d in range(r.randint(2, 6)):
                px(t, x, y + d, RUST[0] if d % 3 else RUST[1])
        for _ in range(3):                                       # 긁힌 자국
            x, y = r.randint(6, 24), r.randint(8, 15)
            px(t, x, y, IRON[4]); px(t, x + 1, y - 1, IRON[4]); px(t, x + 2, y - 1, IRON[3])
        if left:
            rect(t, 0, 0, 1, 23, K); rect(t, 1, 1, 1, 21, IRON[4]); rect(t, 2, 2, 2, 20, IRON[3]); rect(t, 4, 5, 1, 12, IRON[0])
        if right:
            rect(t, 31, 0, 1, 23, K); rect(t, 30, 1, 1, 21, IRON[0]); rect(t, 28, 2, 2, 20, IRON[1]); rect(t, 27, 5, 1, 12, IRON[0])
        for n in range(4):                                       # 이빨: 끝이 뭉툭하게 닳고 피가 묻음
            cx, h = n * 8 + 4, 10 - (r.randint(0, 2) if n % 2 else 0)
            for j in range(h):
                half = 3.4 * (1 - j / h) ** 0.8
                a, b = round(cx - half), max(round(cx - half), round(cx + half) - 1)
                px(t, a - 1, 23 + j, K); px(t, b + 1, 23 + j, K)
                for x in range(a, b + 1):
                    c = IRON[1] if j < 1 else IRON[5] if x == a else IRON[4] if x < cx else IRON[2]
                    if j > h - 4 and (n + k) % 2 == 0:
                        c = BLOOD[2] if x == a else BLOOD[1]
                    px(t, x, 23 + j, c)
            px(t, cx - 1, 23 + h, K)
        im.paste(t, (k * 32, 0))
    im.save(os.path.join(OUT, "crusher.png"))
    face = ["....kkkkkkkkkkkkkk....", "..kk44333333333332kk..", ".k4433333333333333222k", ".k433333333333333322k.", ".k4kkkkk333333kkkkk2k.",
            ".k4kkrrkk3333kkrrkk2k.", ".k4kkrrkk3kk3kkrrkk2k.", ".k43kkkk3kkkk3kkkk22k.", ".kk4333333kk33333322k.", "..kk43333333333332kk..",
            "...kk4k33k33k33k2kk...", "....k4k33k33k33k2k....", "....k4k32k32k32k2k....", "....kk3k3kk3kk3k2k....", ".....kkkkkkkkkkkk.....", "......................"]
    f = new(22, 16)
    m = {"k": K, "4": BONE[3], "3": BONE[2], "2": BONE[1], "r": BLOOD[2]}
    for y, line in enumerate(face):
        for x, ch in enumerate(line[:22]):
            if ch in m:
                px(f, x, y, m[ch])
    f.save(os.path.join(OUT, "crusher_face.png"))
    ch = new(8, 12)
    for y, line in enumerate([".kkkkkk.", "k432332k", "k4kkkk2k", "k3k..k2k", "k3k..k2k", "k3kkkk1k", "k322211k", ".kk42kk.", "..k42k..", "..k31k..", "..k31k..", ".kk31kk."]):
        for x, c in enumerate(line):
            if c != ".":
                px(ch, x, y, K if c == "k" else IRON[int(c)])
    ch.save(os.path.join(OUT, "chain.png"))


def platform():
    im = new(128, 18)
    for k, (left, right) in enumerate([(1, 0), (0, 0), (0, 1), (1, 1)]):
        t, r = new(32, 18), random.Random(21 + k)
        for y in range(1, 11):                                   # 두꺼운 널빤지 (결)
            for x in range(32):
                c = WOOD[4] if y == 1 else WOOD[3] if y < 5 else WOOD[2] if y < 9 else WOOD[1]
                if y > 1 and (x // 5 + y * 3 + k) % 7 == 0:
                    c = WOOD[max(0, WOOD.index(c) - 1)]
                px(t, x, y, c)
        rect(t, 0, 0, 32, 1, K)
        for x in (15, 31):                                       # 널빤지 이음매와 못
            rect(t, x, 1, 1, 10, WOOD[0])
            px(t, (x + 1) % 32, 2, WOOD[4])
        for x in (3, 12, 19, 28):
            px(t, x, 3, IRON[4]); px(t, x, 4, WOOD[0])
        x, y = r.randint(7, 9), 6                                # 옹이
        for dx, dy, c in ((0, 0, 0), (1, 0, 0), (-1, 0, 1), (2, 0, 1), (0, -1, 1), (1, 1, 1)):
            px(t, x + dx, y + dy, WOOD[c])
        rect(t, 0, 11, 32, 1, K); rect(t, 0, 12, 32, 1, IRON[4]); rect(t, 0, 13, 32, 2, IRON[2]); rect(t, 0, 15, 32, 1, K)   # 아래 쇠 띠
        for x in (7, 23):
            px(t, x, 13, IRON[5]); px(t, x + 1, 14, K)
        for x in range(32):
            if r.random() < 0.12:
                px(t, x, 13 + r.randint(0, 1), RUST[1])
        for side, x0 in ((left, 0), (right, 26)):
            if side:
                rect(t, x0, 0, 6, 17, K); rect(t, x0 + 1, 1, 4, 15, IRON[2]); rect(t, x0 + 1, 1, 1, 15, IRON[4]); rect(t, x0 + 1, 1, 4, 1, IRON[5])
                rect(t, x0 + 4, 2, 1, 14, IRON[1])
                for y in (4, 12):
                    px(t, x0 + 2, y, IRON[5]); px(t, x0 + 3, y + 1, K)
        im.paste(t, (k * 32, 0))
    im.save(os.path.join(OUT, "platform.png"))
    wheel(16, 7.4).save(os.path.join(OUT, "platform_hub.png"))
    e = wheel(16, 6.4, RUST)
    e.save(os.path.join(OUT, "rail_end.png"))
    ra = new(16, 6)
    rect(ra, 0, 0, 16, 1, K); rect(ra, 0, 1, 16, 1, IRON[3]); rect(ra, 0, 2, 16, 2, IRON[1]); rect(ra, 0, 4, 16, 1, IRON[0]); rect(ra, 0, 5, 16, 1, K)
    for x in (2, 10):
        rect(ra, x, 2, 4, 2, K); px(ra, x, 3, IRON[2])           # 톱니가 걸리는 구멍
    px(ra, 7, 1, RUST[1]); px(ra, 8, 1, RUST[0]); px(ra, 15, 1, IRON[4])
    ra.save(os.path.join(OUT, "rail.png"))


def wheel(n, rad, rim=None):
    im, c = new(n, n), (n - 1) / 2
    for y in range(n):
        for x in range(n):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if d > rad:
                continue
            lit = (x - c) + (y - c)
            if d > rad - 1:
                col = K
            elif d > rad - 2.6:
                col = (rim[2] if lit < -2 else rim[1] if lit < 4 else rim[0]) if rim else (IRON[5] if lit < -4 else IRON[4] if lit < 1 else IRON[2])
            elif d < 1.2:
                col = IRON[5]
            elif d < 2.4:
                col = K
            else:
                col = IRON[2] if abs(x - c) < 1 or abs(y - c) < 1 else IRON[0]
            px(im, x, y, col)
    return im


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    spikes(); crusher(); platform()
