# Shadow Castle 구역별 벽 타일과 배경(패럴랙스) 도트 생성기 (외부 그림 없이 코드로 그린다)
# 사용법: python3 tools/make_tiles.py            (저장소 맨 위 폴더에서)
# 결과:
#   assets/tiles/zone<N>.png   벽 타일 아틀라스. 16px 도트를 2배로 키운 32px 칸, 8열 x 2행 (256x64)
#       0행: 벽 속 무늬 8가지 (0~4 보통, 5~7 금·이끼·해골 같은 특별 무늬)
#       1행: 0~3 윗면 테두리, 4~5 아랫면 그늘, 6 왼쪽 면, 7 오른쪽 면 (투명 바탕, 벽 위에 겹쳐 그린다)
#   assets/bg/zone<N>_far.png  먼 배경 (하늘·달·먼 성) 320x400, 가로로 이어 붙는다. 게임에서 2배로 그린다
#   assets/bg/zone<N>_mid.png  가까운 배경 (성 안쪽 벽, 창문, 기둥, 책장...) 256x400, 가로로 이어 붙는다. 창문은 투명
# 촛불 같은 움직이는 불꽃은 pixelfx 시트(assets/fx/bg_*.png)를 room.gd 가 mid 배경 위에 올린다.
# 그 자리(BG_FLAMES)는 이 파일의 FLAMES 와 room.gd 의 BG_FLAMES 를 똑같이 맞춰야 한다.
import math, os, random, sys
from PIL import Image

T = 16              # 타일 도트 크기 (게임에서는 2배 = 32px)
FAR_W, FAR_H = 320, 400
MID_W, MID_H = 256, 400
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def C(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(a, b, k):
    return tuple(int(round(a[i] + (b[i] - a[i]) * k)) for i in range(3)) + (a[3] if len(a) > 3 else 255,)


def shade(c, k):
    # k>0 밝게, k<0 어둡게
    if k >= 0:
        return mix(c, (255, 255, 255, 255), k)
    return mix(c, (0, 0, 0, 255), -k)


def dith(x, y, k):
    # 0..1 값을 4x4 바이어 행렬로 켜고 끈다
    return k * 16.0 > BAYER[y % 4][x % 4] + 0.5


class Img:
    def __init__(self, w, h, fill=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.im = Image.new('RGBA', (w, h), fill)
        self.px = self.im.load()

    def set(self, x, y, c, wrap=False):
        if wrap:
            x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[x, y] = c

    def get(self, x, y, wrap=False):
        if wrap:
            x %= self.w
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px[x, y]
        return (0, 0, 0, 0)

    def rect(self, x, y, w, h, c, wrap=False):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, c, wrap)

    def disc(self, cx, cy, r, c, wrap=False):
        for yy in range(int(cy - r - 1), int(cy + r + 2)):
            for xx in range(int(cx - r - 1), int(cx + r + 2)):
                if (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r:
                    self.set(xx, yy, c, wrap)

    def line(self, x0, y0, x1, y1, c, wrap=False):
        n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(n + 1):
            t = i / max(n, 1)
            self.set(int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), c, wrap)


# ---------------------------------------------------------------- 구역 설정
# ramp: 벽 색 5단계 (줄눈, 어두움, 바탕, 밝음, 가장 밝음). cap: 윗면 테두리 색. accent: 특별 무늬 색
ZONES = {
    1: dict(name='castle gate', style='brick', ramp=['#16121f', '#2a2337', '#3a3149', '#4d425f', '#6a5c80'],
            cap=['#8a7ca3', '#6a5c80'], accent='#4f6b3a', special='moss'),
    2: dict(name='great hall', style='brick', ramp=['#1c0f13', '#34191f', '#46242b', '#5b3138', '#7a454c'],
            cap=['#a0646a', '#7a454c'], accent='#6b1a22', special='stain'),
    3: dict(name='catacombs', style='brick', ramp=['#0e1512', '#1d2a24', '#283830', '#36493f', '#4b6255'],
            cap=['#5e7a68', '#4b6255'], accent='#c8c0a2', special='skull'),
    4: dict(name='clock tower', style='block', ramp=['#17140a', '#2e2914', '#3e381d', '#544b28', '#71653a'],
            cap=['#a08a4a', '#7a6a38'], accent='#8a4f22', special='rust'),
    5: dict(name='library', style='brick', ramp=['#140e1d', '#271b36', '#352548', '#47325f', '#5f457c'],
            cap=['#7e64a3', '#5f457c'], accent='#8a6fd0', special='rune'),
    6: dict(name='prison', style='block', ramp=['#0f1116', '#1f232c', '#2b303b', '#3a404d', '#4f5666'],
            cap=['#687083', '#4f5666'], accent='#3b4a56', special='wet'),
    7: dict(name='ramparts', style='block', ramp=['#0d121a', '#1a2433', '#243245', '#30435b', '#435c7a'],
            cap=['#cfe0f0', '#8fa8c4'], accent='#6f8aa8', special='frost'),
    8: dict(name='throne', style='block', ramp=['#0c0812', '#1b1226', '#271a36', '#352449', '#4b3466'],
            cap=['#c9a24a', '#8e6f2c'], accent='#c9a24a', special='gold'),
}


# ---------------------------------------------------------------- 벽 타일
def brick_layout(style):
    # 16x16 안의 돌 조각 목록 [(x, y, w, h)] (줄눈 1px 포함 크기). 가로로 넘치는 건 감싸서 이어 붙는다
    out = []
    if style == 'brick':
        for row in range(4):
            off = 0 if row % 2 == 0 else 4
            for k in range(2):
                out.append((off + k * 8, row * 4, 8, 4))
    else:
        for row in range(2):
            off = 0 if row % 2 == 0 else 8
            out.append((off, row * 8, 16, 8))
    return out


def wall_tile(z, variant):
    cfg = ZONES[z]
    ramp = [C(h) for h in cfg['ramp']]
    mortar, lo, base, mid, hi = ramp
    rng = random.Random(z * 1000 + variant * 17 + 3)
    im = Img(T, T, mortar)
    for (bx, by, bw, bh) in brick_layout(cfg['style']):
        tone = rng.choice([-1, 0, 0, 1]) if variant < 5 else rng.choice([-1, 0, 1])
        body = [lo, base, mid][1 + tone] if tone >= -1 else base
        top = [base, mid, hi][1 + tone]
        bot = [mortar, lo, base][1 + tone]
        for yy in range(bh - 1):
            for xx in range(bw - 1):
                c = body
                if yy == 0:
                    c = top
                elif xx == 0 and yy < bh - 2:
                    c = mix(top, body, 0.5)
                elif yy == bh - 2:
                    c = bot
                elif xx == bw - 2:
                    c = bot if yy % 2 else body
                im.set(bx + xx, by + yy, c, wrap=True)
        # 돌결 점 (드문드문)
        for _ in range(rng.randint(0, 2 if cfg['style'] == 'brick' else 4)):
            px = bx + rng.randint(1, bw - 3)
            py = by + rng.randint(1, bh - 3)
            im.set(px, py, lo if rng.random() < 0.7 else mid, wrap=True)
    # 큰 돌은 가로 결무늬
    if cfg['style'] == 'block' and z == 4:
        for (bx, by, bw, bh) in brick_layout('block'):
            yy = by + 3 + rng.randint(0, 1)
            for xx in range(1, bw - 2):
                if (xx + variant) % 5 != 0:
                    im.set(bx + xx, yy, lo, wrap=True)
    # 특별 무늬
    acc = C(cfg['accent'])
    sp = cfg['special']
    if variant == 5:
        # 금 간 돌
        x, y = rng.randint(3, 9), rng.randint(1, 4)
        for i in range(8):
            im.set(x, y, mortar)
            if i % 2 == 0:
                im.set(x + 1, y, lo)
            x += rng.choice([0, 1, 1])
            y += 1
    elif variant in (6, 7):
        if sp == 'moss' or sp == 'wet' or sp == 'frost':
            col = acc if sp != 'frost' else C('#9fb8d4')
            cx = rng.randint(2, 12)
            for i in range(10):
                x = cx + rng.randint(-3, 3)
                y = rng.randint(0, 6 if variant == 6 else 15)
                im.set(x, y, col)
                if sp == 'wet':
                    im.set(x, y + 1, shade(col, 0.15))
        elif sp == 'stain':
            cx, cy = rng.randint(3, 12), rng.randint(3, 11)
            for yy in range(-3, 4):
                for xx in range(-3, 4):
                    if xx * xx + yy * yy <= 7 and dith(cx + xx, cy + yy, 0.55):
                        im.set(cx + xx, cy + yy, acc)
        elif sp == 'skull':
            # 벽에 박힌 해골 (6x5)
            bone = acc
            dk = shade(acc, -0.45)
            sx, sy = (5, 5) if variant == 6 else (4, 9)
            sk = ["..XXX.", ".XXXXX", ".XoXoX", ".XXXXX", "..X.X."]
            for yy, row in enumerate(sk):
                for xx, ch in enumerate(row):
                    if ch == 'X':
                        im.set(sx + xx, sy + yy, bone if yy < 3 else shade(bone, -0.2))
                    elif ch == 'o':
                        im.set(sx + xx, sy + yy, C('#0a0d0b'))
            im.set(sx + 1, sy + 1, dk)
            if variant == 7:
                im.line(1, 3, 6, 4, shade(bone, -0.1))
        elif sp == 'rust' or sp == 'gold':
            # 쇠 띠와 리벳 (시계탑) / 금박 줄무늬 (왕좌)
            y = 7 if variant == 6 else 15 - 8
            for xx in range(T):
                im.set(xx, y, shade(acc, -0.25) if xx % 4 else shade(acc, 0.15))
            if sp == 'rust':
                for xx in (2, 10):
                    im.set(xx, y - 1, shade(acc, 0.2))
            else:
                for xx in range(T):
                    if dith(xx, y + 1, 0.3):
                        im.set(xx, y + 1, shade(acc, -0.45))
        elif sp == 'rune':
            # 희미하게 빛나는 마법 글자
            pts = [(6, 5), (7, 4), (8, 5), (7, 6), (7, 7), (6, 8), (8, 8)] if variant == 6 else [(5, 9), (6, 9), (7, 10), (8, 9), (9, 9), (7, 11)]
            for (x, y) in pts:
                im.set(x, y, acc)
    return im


def overlay_tile(z, kind, variant):
    cfg = ZONES[z]
    ramp = [C(h) for h in cfg['ramp']]
    mortar, lo, base, mid, hi = ramp
    cap0, cap1 = C(cfg['cap'][0]), C(cfg['cap'][1])
    rng = random.Random(z * 77 + variant * 5 + len(kind))
    im = Img(T, T)
    if kind == 'top':
        for x in range(T):
            im.set(x, 0, cap0)
            im.set(x, 1, cap1 if (x + variant) % 7 else cap0)
            im.set(x, 2, mortar)
            if dith(x, 3, 0.35):
                im.set(x, 3, shade(lo, -0.2))
        sp = cfg['special']
        if sp == 'moss' or sp == 'skull' and variant % 2 == 0:
            # 늘어진 이끼
            col = C('#4f6b3a') if sp == 'moss' else C('#3d5a46')
            for _ in range(3):
                x = rng.randint(0, 15)
                for y in range(2, 2 + rng.randint(1, 4)):
                    im.set(x, y, col)
        elif sp == 'frost':
            # 눈이 소복이 (가장자리가 둥글게 덮인다)
            for x in range(T):
                im.set(x, 0, C('#eef6ff'))
                im.set(x, 1, C('#cfe0f0'))
                if rng.random() < 0.45:
                    im.set(x, 2, C('#a8c0da'))
        elif sp == 'gold' or sp == 'rust':
            for x in range(T):
                if x % 4 == variant % 4:
                    im.set(x, 1, shade(cap0, 0.25))
        elif sp == 'wet':
            for _ in range(2):
                x = rng.randint(1, 14)
                im.set(x, 3, C('#5f7d92'))
                im.set(x, 4, C('#5f7d92'))
        elif sp == 'rune' and variant == 3:
            im.set(8, 1, C(cfg['accent']))
    elif kind == 'bottom':
        for x in range(T):
            im.set(x, 15, mortar)
            if dith(x, 14, 0.6):
                im.set(x, 14, shade(lo, -0.35))
            if dith(x, 13, 0.25):
                im.set(x, 13, shade(lo, -0.35))
        # 고드름 같은 돌 끝 / 물방울
        for _ in range(1 + variant):
            x = rng.randint(1, 14)
            im.set(x, 15, lo)
        if cfg['special'] == 'wet' and variant == 1:
            im.set(6, 15, C('#7fa3bd'))
    elif kind == 'left':
        for y in range(T):
            im.set(0, y, mid if y % 4 != 3 else lo)
            if dith(1, y, 0.3):
                im.set(1, y, mid)
    elif kind == 'right':
        for y in range(T):
            im.set(15, y, mortar)
            if dith(14, y, 0.5):
                im.set(14, y, shade(lo, -0.3))
    return im


def make_atlas(z, out_dir):
    atlas = Image.new('RGBA', (T * 8, T * 2), (0, 0, 0, 0))
    for v in range(8):
        atlas.paste(wall_tile(z, v).im, (v * T, 0))
    over = [('top', 0), ('top', 1), ('top', 2), ('top', 3), ('bottom', 0), ('bottom', 1), ('left', 0), ('right', 0)]
    for i, (k, v) in enumerate(over):
        atlas.paste(overlay_tile(z, k, v).im, (i * T, T))
    atlas = atlas.resize((atlas.width * 2, atlas.height * 2), Image.NEAREST)
    atlas.save(os.path.join(out_dir, 'zone%d.png' % z), optimize=True)


# ---------------------------------------------------------------- 먼 배경
def sky(im, top, bottom, y0, y1):
    for y in range(im.h):
        k = min(max((y - y0) / max(y1 - y0, 1), 0.0), 1.0)
        for x in range(im.w):
            # 4단계 색으로 끊어서 바이어 디더링 (매끈한 그라데이션 대신 도트 느낌)
            steps = 5
            f = k * (steps - 1)
            i = int(f)
            frac = f - i
            if dith(x, y, frac):
                i += 1
            i = min(i, steps - 1)
            im.set(x, y, mix(top, bottom, i / (steps - 1)))


def stars(im, rng, n, ymax, col):
    for _ in range(n):
        x, y = rng.randrange(im.w), rng.randrange(ymax)
        im.set(x, y, col if rng.random() < 0.8 else shade(col, -0.4))
        if rng.random() < 0.08:
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                im.set(x + d[0], y + d[1], shade(col, -0.5), wrap=True)


def moon(im, cx, cy, r, col, dark):
    for y in range(int(cy - r - 6), int(cy + r + 7)):
        for x in range(int(cx - r - 6), int(cx + r + 7)):
            d = math.hypot(x - cx, y - cy)
            if d <= r:
                # 왼쪽 위가 밝고 오른쪽 아래가 어둡다
                lit = ((x - cx) * -0.6 + (y - cy) * -0.5) / r
                c = col if lit > -0.35 else mix(col, dark, 0.45)
                if d > r - 1.2:
                    c = mix(col, dark, 0.25)
                im.set(x, y, c)
            elif d <= r + 5 and dith(x, y, 0.35 * (1 - (d - r) / 5)):
                im.set(x, y, mix(im.get(x, y), col, 0.35))
    # 얼룩 (분화구)
    for (dx, dy, rr) in ((-0.3, -0.2, 0.22), (0.25, 0.15, 0.16), (-0.05, 0.4, 0.12), (0.35, -0.35, 0.1)):
        im.disc(cx + dx * r, cy + dy * r, rr * r, mix(col, dark, 0.3))


def clouds(im, rng, y_mid, thick, col_lit, col_dark, alpha_k=1.0):
    # 가로로 이어지는 구름띠 (주기 = 그림 너비)
    W = im.w
    ph = [rng.random() * math.tau for _ in range(4)]
    for x in range(W):
        u = x / W * math.tau
        top = y_mid - thick * (0.5 + 0.3 * math.sin(u * 2 + ph[0]) + 0.2 * math.sin(u * 5 + ph[1]) + 0.12 * math.sin(u * 11 + ph[2]))
        bot = y_mid + thick * (0.25 + 0.12 * math.sin(u * 3 + ph[3]))
        for y in range(int(top), int(bot)):
            k = (y - top) / max(bot - top, 1)
            if y - top < 1.5:
                c = col_lit
            else:
                c = col_dark if dith(x, y, k) else mix(col_lit, col_dark, 0.5)
            if alpha_k < 1.0 and not dith(x, y, alpha_k):
                continue
            im.set(x, y, c)


def skyline(im, rng, base_y, col, n, hmin, hmax, kind='castle'):
    W = im.w
    # 이어지는 언덕
    ph = rng.random() * math.tau
    for x in range(W):
        u = x / W * math.tau
        top = base_y - 6 - 5 * math.sin(u * 2 + ph) - 3 * math.sin(u * 5 + ph * 2)
        for y in range(int(top), im.h):
            im.set(x, y, col)
    for i in range(n):
        cx = int((i + rng.random() * 0.6) * W / n)
        w = rng.randint(8, 16)
        h = rng.randint(hmin, hmax)
        top = base_y - h
        if kind == 'castle':
            im.rect(cx - w // 2, top, w, h + 10, col, wrap=True)
            # 뾰족 지붕
            for k in range(w // 2 + 4):
                im.rect(cx - w // 2 - 1 + k // 2, top - k, max(w + 2 - k, 1), 1, col, wrap=True)
            # 불 켜진 창
            for _ in range(rng.randint(0, 2)):
                wx = cx - w // 2 + rng.randint(2, max(w - 3, 2))
                wy = top + rng.randint(6, max(h - 4, 7))
                im.set(wx, wy, C('#d9a24a'), wrap=True)
                im.set(wx, wy + 1, C('#8a5a24'), wrap=True)
        else:
            # 산봉우리
            for k in range(h):
                ww = int(k * 1.6) + 1
                im.rect(cx - ww // 2, top + k, ww, 1, col, wrap=True)


def far_layer(z):
    rng = random.Random(z * 31)
    im = Img(FAR_W, FAR_H, (0, 0, 0, 255))
    if z in (1, 2, 4, 5, 7, 8):
        skies = {
            1: ('#05040c', '#2a2350', '#c9d6ff'),
            2: ('#0a0408', '#3a1a2c', '#ffd9c0'),
            4: ('#04060c', '#283454', '#e8e2c8'),
            5: ('#07030f', '#2c1650', '#d9c8ff'),
            7: ('#020611', '#1c3358', '#e6f0ff'),
            8: ('#0d0206', '#5a0f1a', '#ff6a4a'),
        }
        t, b, mc = skies[z]
        sky(im, C(t), C(b), 30, 330)
        stars(im, rng, 140, 230, C('#d8dcff') if z != 8 else C('#ffb0a0'))
        mx = {1: 230, 2: 70, 4: 250, 5: 160, 7: 220, 8: 150}[z]
        mr = {1: 24, 2: 16, 4: 20, 5: 14, 7: 34, 8: 30}[z]
        moon(im, mx, 110, mr, C(mc), C(b))
        clouds(im, rng, 150, 18, mix(C(b), C(mc), 0.35), C(b), 0.85)
        clouds(im, rng, 205, 14, mix(C(b), C(mc), 0.22), mix(C(b), C(t), 0.4), 0.9)
        far_col = mix(C(t), C(b), 0.35)
        if z == 7:
            skyline(im, rng, 310, mix(C(t), C(b), 0.5), 5, 30, 70, 'mount')
            skyline(im, rng, 345, far_col, 6, 20, 50, 'castle')
        else:
            skyline(im, rng, 320, mix(C(t), C(b), 0.55), 7, 30, 80, 'castle')
            skyline(im, rng, 355, far_col, 5, 15, 40, 'castle')
        if z == 5:
            # 오로라 같은 마력의 띠
            for x in range(FAR_W):
                u = x / FAR_W * math.tau
                y0 = 70 + 18 * math.sin(u * 2) + 6 * math.sin(u * 7)
                for k in range(30):
                    if dith(x, int(y0 + k), 0.35 * (1 - k / 30)):
                        im.set(x, int(y0 + k), C('#6a4fb0'))
    else:
        # 땅속 (묘지 / 감옥): 먼 아치와 안개
        top, bot = ('#030605', '#14231c') if z == 3 else ('#030407', '#161b26')
        sky(im, C(top), C(bot), 0, 400)
        arch = C('#0b1410') if z == 3 else C('#0b0e15')
        for i in range(4):
            cx = i * 80 + 40
            # 먼 아치 기둥
            im.rect(cx - 30, 120, 10, 280, arch, wrap=True)
            im.rect(cx + 20, 120, 10, 280, arch, wrap=True)
            for k in range(26):
                y = 120 - int(math.sqrt(max(26 * 26 - (k - 0) ** 2, 0)) * 0.9) + 20
            for x in range(cx - 30, cx + 31):
                dx = (x - cx) / 30
                y = 140 - int(40 * math.sqrt(max(1 - dx * dx, 0)))
                im.rect(x, y - 8, 1, 8 + (140 - y) // 3, arch, wrap=True)
        mist = C('#3f6b52') if z == 3 else C('#3a4660')
        for band in range(3):
            y_mid = 250 + band * 45
            for x in range(FAR_W):
                u = x / FAR_W * math.tau
                h = 10 + 6 * math.sin(u * 3 + band) + 4 * math.sin(u * 7 + band * 2)
                for y in range(int(y_mid - h), int(y_mid + h)):
                    k = 1 - abs(y - y_mid) / max(h, 1)
                    if dith(x, y, 0.4 * k):
                        im.set(x, y, mix(im.get(x, y), mist, 0.5))
        # 떠다니는 빛 점
        for _ in range(30):
            x, y = rng.randrange(FAR_W), rng.randrange(80, 380)
            im.set(x, y, C('#6fbf8a') if z == 3 else C('#7f8fb8'))
    return im


# ---------------------------------------------------------------- 가까운 배경 (성 안쪽 벽)
FLAMES = {}   # 구역 -> 불꽃 자리 [(x, y)] (mid 그림 좌표, 불꽃 발밑)


def back_wall(im, z, dark_k=0.55):
    ramp = [shade(C(h), -dark_k) for h in ZONES[z]['ramp']]
    mortar, lo, base, mid, hi = ramp
    rng = random.Random(z * 991)
    style = ZONES[z]['style']
    bh, bw = (6, 12) if style == 'brick' else (10, 20)
    for row in range(im.h // bh + 1):
        off = 0 if row % 2 == 0 else bw // 2
        for k in range(im.w // bw + 1):
            x0 = off + k * bw
            y0 = row * bh
            col = rng.choice([lo, base, base, mid if rng.random() < 0.3 else base])
            for yy in range(bh - 1):
                for xx in range(bw - 1):
                    c = col
                    if yy == 0:
                        c = mix(col, mid, 0.5)
                    elif yy == bh - 2:
                        c = mix(col, lo, 0.6)
                    im.set(x0 + xx, y0 + yy, c, wrap=True)
            for xx in range(bw):
                im.set(x0 + xx, y0 + bh - 1, mortar, wrap=True)
            for yy in range(bh):
                im.set(x0 + bw - 1, y0 + yy, mortar, wrap=True)
    return ramp


def pillar(im, cx, w, y0, y1, col, hi, lo, cap=True):
    im.rect(cx - w // 2, y0, w, y1 - y0, col, wrap=True)
    im.rect(cx - w // 2, y0, 2, y1 - y0, hi, wrap=True)
    im.rect(cx + w // 2 - 2, y0, 2, y1 - y0, lo, wrap=True)
    # 세로 홈
    for x in range(cx - w // 2 + 4, cx + w // 2 - 3, 4):
        im.rect(x, y0 + 8, 1, y1 - y0 - 16, lo, wrap=True)
    if cap:
        im.rect(cx - w // 2 - 4, y0, w + 8, 6, hi, wrap=True)
        im.rect(cx - w // 2 - 4, y0 + 5, w + 8, 2, lo, wrap=True)
        im.rect(cx - w // 2 - 4, y1 - 6, w + 8, 6, hi, wrap=True)
        im.rect(cx - w // 2 - 4, y1 - 1, w + 8, 1, lo, wrap=True)


def gothic_window(im, cx, top, w, h, frame, frame_lo, glass=None, mullions=1):
    # 뾰족 아치 창: 안쪽은 투명 (먼 배경이 보인다). glass 가 있으면 반투명 색유리
    half = w / 2
    for y in range(top, top + h):
        for x in range(int(cx - half - 3), int(cx + half + 4)):
            dx = abs(x + 0.5 - cx)
            # 아치 부분: 두 원의 교집합 모양
            ay = y - top
            arch_h = w * 0.9
            if ay < arch_h:
                rr = w * 0.95
                inside = math.hypot(dx + (rr - half), arch_h - ay) <= rr
                inside_f = math.hypot(dx + (rr - half), arch_h - ay) <= rr + 3
            else:
                inside = dx <= half
                inside_f = dx <= half + 3
            if inside:
                if glass is None:
                    im.set(x, y, (0, 0, 0, 0), wrap=True)
                else:
                    gc = glass[(int(x - cx + 64) // 5 + (y // 6)) % len(glass)]
                    im.set(x, y, gc, wrap=True)
            elif inside_f:
                im.set(x, y, frame if (x < cx) else frame_lo, wrap=True)
    # 창살 (세로 + 가로)
    for m in range(1, mullions + 1):
        mx = int(cx - half + w * m / (mullions + 1))
        im.rect(mx, top + 4, 2, h - 4, frame_lo, wrap=True)
    for yy in range(top + int(w * 0.9) + 8, top + h, 22):
        im.rect(int(cx - half), yy, int(w), 2, frame_lo, wrap=True)
    # 창턱
    im.rect(int(cx - half - 5), top + h, int(w + 10), 4, frame, wrap=True)
    im.rect(int(cx - half - 5), top + h + 4, int(w + 10), 1, frame_lo, wrap=True)


def candelabra(im, z, x, floor_y, metal, metal_lo, arms=3, tall=60):
    # 세 갈래 촛대 (불꽃은 pixelfx 시트가 위에 올라간다)
    im.rect(x - 1, floor_y - tall, 3, tall, metal, wrap=True)
    im.rect(x - 6, floor_y - 3, 13, 3, metal, wrap=True)
    im.rect(x - 4, floor_y - 6, 9, 3, metal_lo, wrap=True)
    spots = []
    if arms == 3:
        im.rect(x - 10, floor_y - tall + 8, 21, 2, metal, wrap=True)
        for dx in (-10, 0, 10):
            im.rect(x + dx - 1, floor_y - tall + 1, 3, 8, metal, wrap=True)
            im.rect(x + dx - 3, floor_y - tall, 7, 1, metal, wrap=True)   # 초 받침 (초와 불꽃은 pixelfx 시트)
            spots.append((x + dx, floor_y - tall))
    else:
        im.rect(x - 3, floor_y - tall, 7, 1, metal, wrap=True)
        spots.append((x, floor_y - tall))
    FLAMES.setdefault(z, []).extend(spots)


def sconce(im, z, x, y, metal, metal_lo):
    # 벽 촛대 (벽에 박힌 받침)
    im.rect(x - 4, y, 9, 2, metal, wrap=True)
    im.rect(x - 1, y + 2, 3, 6, metal_lo, wrap=True)
    im.rect(x - 3, y + 8, 7, 2, metal_lo, wrap=True)
    FLAMES.setdefault(z, []).append((x, y))   # 초와 불꽃은 pixelfx 시트


def banner(im, x, top, w, h, cloth, cloth_lo, trim):
    im.rect(x - 2, top - 2, w + 4, 2, trim, wrap=True)
    for yy in range(h):
        for xx in range(w):
            c = cloth if xx > 1 else cloth_lo
            if xx == w - 1:
                c = cloth_lo
            im.set(x + xx, top + yy, c, wrap=True)
    # 끝이 갈라진 깃발
    for k in range(w // 2):
        im.rect(x + k, top + h + k // 1 - (w // 2 - k), 1, w // 2 - k, cloth_lo, wrap=True)
    for k in range(w // 2):
        im.rect(x + w // 2 + k, top + h - k, 1, k + 1, cloth, wrap=True)
    # 문양: 마름모와 칼 (어느 게임에도 없는 단순한 모양)
    cx = x + w // 2
    cy = top + h // 2
    for d in range(5):
        im.rect(cx - d, cy - 5 + d, 2 * d + 1, 1, trim, wrap=True)
        im.rect(cx - d, cy + 5 - d, 2 * d + 1, 1, trim, wrap=True)
    im.rect(cx, cy - 10, 1, 20, shade(trim, -0.3), wrap=True)


def gear(im, cx, cy, r, teeth, col, hi, lo, hole):
    for y in range(int(cy - r - 5), int(cy + r + 6)):
        for x in range(int(cx - r - 5), int(cx + r + 6)):
            d = math.hypot(x - cx, y - cy)
            a = math.atan2(y - cy, x - cx)
            tooth = (math.cos(a * teeth) > 0.3)
            if d <= r or (d <= r + 4 and tooth):
                c = col
                if d < r * 0.35:
                    c = hole
                elif abs(d - r * 0.6) < 1.2:
                    c = lo
                elif (x - cx) + (y - cy) < -r * 0.6 and d > r - 3:
                    c = hi
                im.set(x, y, c, wrap=True)
    # 바큇살
    for k in range(4):
        a = k * math.pi / 2 + 0.3
        im.line(cx + math.cos(a) * r * 0.36, cy + math.sin(a) * r * 0.36, cx + math.cos(a) * r * 0.6, cy + math.sin(a) * r * 0.6, lo, wrap=True)


def bookshelf(im, rng, x, top, w, h, wood, wood_lo):
    im.rect(x, top, w, h, wood_lo, wrap=True)
    im.rect(x, top, 3, h, wood, wrap=True)
    im.rect(x + w - 3, top, 3, h, wood, wrap=True)
    books = [C('#5a2030'), C('#2c3d5c'), C('#3d4f2a'), C('#6a5524'), C('#4a2a5c'), C('#702a1e')]
    y = top + 4
    while y + 24 < top + h:
        im.rect(x, y + 22, w, 3, wood, wrap=True)
        bx = x + 4
        while bx < x + w - 5:
            bw = rng.randint(2, 4)
            bh = rng.randint(13, 20)
            col = rng.choice(books)
            if rng.random() < 0.08:
                # 기울어진 책
                for k in range(bh):
                    im.rect(bx + k // 6, y + 22 - bh + k, bw, 1, col, wrap=True)
                bx += bw + 3
                continue
            im.rect(bx, y + 22 - bh, bw, bh, col, wrap=True)
            im.rect(bx, y + 22 - bh + 3, bw, 1, shade(col, 0.3), wrap=True)
            im.rect(bx + bw - 1, y + 22 - bh, 1, bh, shade(col, -0.35), wrap=True)
            bx += bw + (1 if rng.random() < 0.85 else 4)
        y += 26


def chain(im, x, y0, length, col, lo):
    for k in range(0, length, 4):
        if (k // 4) % 2 == 0:
            im.rect(x - 1, y0 + k, 3, 4, col, wrap=True)
            im.set(x, y0 + k + 1, lo, wrap=True)
            im.set(x, y0 + k + 2, lo, wrap=True)
        else:
            im.rect(x, y0 + k, 1, 4, col, wrap=True)


def mid_layer(z):
    rng = random.Random(z * 4242)
    im = Img(MID_W, MID_H, (0, 0, 0, 255))
    ramp = back_wall(im, z)
    mortar, lo, base, mid, hi = ramp
    stone = shade(C(ZONES[z]['ramp'][3]), -0.35)
    stone_hi = shade(C(ZONES[z]['ramp'][4]), -0.3)
    stone_lo = shade(C(ZONES[z]['ramp'][1]), -0.3)
    iron, iron_lo = C('#3c3a44'), C('#1c1b22')
    brass, brass_lo = C('#8a6a2c'), C('#4a3816')
    floor = 352   # 대부분 방의 바닥 높이쯤 (그림 아래쪽 정렬 기준)
    if z == 1:
        pillar(im, 0, 24, 40, 400, stone, stone_hi, stone_lo)
        gothic_window(im, 128, 70, 52, 170, stone_hi, stone_lo, None, 1)
        banner(im, 60, 90, 18, 70, C('#3a1f4a'), C('#241430'), C('#a88a4a'))
        banner(im, 178, 90, 18, 70, C('#3a1f4a'), C('#241430'), C('#a88a4a'))
        sconce(im, z, 69, 200, iron, iron_lo)
        sconce(im, z, 187, 200, iron, iron_lo)
    elif z == 2:
        pillar(im, 0, 28, 30, 400, stone, stone_hi, stone_lo)
        gothic_window(im, 128, 50, 60, 200, stone_hi, stone_lo, None, 2)
        # 붉은 커튼
        for sx, d in ((88, 1), (156, -1)):
            for yy in range(40, 270):
                wv = 10 + int(3 * math.sin(yy / 9.0)) + (yy - 40) // 30
                for xx in range(wv):
                    x = sx + d * xx if d > 0 else sx - wv + xx + 12
                    c = C('#5a1420') if (xx + yy // 3) % 6 else C('#3a0c14')
                    im.set(x, yy, c, wrap=True)
        im.rect(80, 38, 96, 5, brass, wrap=True)
        candelabra(im, z, 50, floor - 30, brass, brass_lo, 3, 70)
        candelabra(im, z, 206, floor - 30, brass, brass_lo, 3, 70)
    elif z == 3:
        # 해골 벽감 줄
        bone, bone_lo = C('#7a7560'), C('#4a4738')
        for row in range(5):
            y0 = 60 + row * 52
            for k in range(8):
                x0 = k * 32 + (16 if row % 2 else 0) + 6
                # 작은 아치 벽감
                for yy in range(26):
                    for xx in range(20):
                        dx = abs(xx - 9.5)
                        if yy < 10 and math.hypot(dx, 10 - yy) > 10:
                            continue
                        im.set(x0 + xx, y0 + yy, C('#060908'), wrap=True)
                im.rect(x0 - 2, y0 + 26, 24, 3, stone_hi, wrap=True)
                # 해골 2~3개
                for s in range(rng.randint(1, 3)):
                    sx = x0 + 3 + s * 6
                    im.rect(sx, y0 + 19, 5, 4, bone, wrap=True)
                    im.rect(sx + 1, y0 + 23, 3, 2, bone_lo, wrap=True)
                    im.set(sx + 1, y0 + 20, C('#060908'), wrap=True)
                    im.set(sx + 3, y0 + 20, C('#060908'), wrap=True)
                if rng.random() < 0.4:
                    im.rect(x0 + 2, y0 + 24, 16, 1, bone, wrap=True)   # 뼈
        # 무너진 구멍 (먼 안개가 보인다)
        for (hx, hy, hr) in ((60, 330, 22), (190, 320, 16)):
            for y in range(hy - hr, hy + hr):
                for x in range(hx - hr - 4, hx + hr + 4):
                    if math.hypot((x - hx) * 0.8, y - hy) + rng.random() * 3 < hr:
                        im.set(x, y, (0, 0, 0, 0), wrap=True)
        sconce(im, z, 30, 230, iron, iron_lo)
        sconce(im, z, 158, 230, iron, iron_lo)
    elif z == 4:
        gear(im, 70, 120, 46, 12, C('#4a3e1e'), C('#6e5c2c'), C('#2a2210'), (0, 0, 0, 0))
        gear(im, 150, 190, 30, 9, C('#3e3418'), C('#5e4e24'), C('#231d0c'), C('#120f06'))
        gear(im, 220, 80, 22, 8, C('#3e3418'), C('#5e4e24'), C('#231d0c'), C('#120f06'))
        # 둥근 시계 창
        cx, cy, r = 190, 270, 34
        for y in range(cy - r - 4, cy + r + 5):
            for x in range(cx - r - 4, cx + r + 5):
                d = math.hypot(x - cx, y - cy)
                if d <= r:
                    im.set(x, y, (0, 0, 0, 0), wrap=True)
                elif d <= r + 4:
                    im.set(x, y, brass if x + y < cx + cy else brass_lo, wrap=True)
        for k in range(12):
            a = k * math.tau / 12
            im.rect(int(cx + math.cos(a) * (r - 4)), int(cy + math.sin(a) * (r - 4)), 2, 2, brass_lo, wrap=True)
        im.line(cx, cy, cx, cy - r + 8, brass_lo, wrap=True)
        im.line(cx, cy, cx + 18, cy + 6, brass_lo, wrap=True)
        pillar(im, 0, 20, 30, 400, stone, stone_hi, stone_lo)
        sconce(im, z, 112, 250, brass, brass_lo)
    elif z == 5:
        wood, wood_lo = C('#3a2416'), C('#1e120a')
        for i, x in enumerate((0, 64, 192)):
            bookshelf(im, rng, x + 2, 120, 58, 280, wood, wood_lo)
        # 둥근 색유리 창
        glass = [C('#3a2a6a', 150), C('#5a2a5a', 150), C('#2a4a6a', 150), C('#6a5a2a', 130)]
        gothic_window(im, 160, 30, 40, 150, stone_hi, stone_lo, glass, 1)
        im.rect(126, 120, 3, 280, wood, wrap=True)   # 사다리
        im.rect(146, 120, 3, 280, wood, wrap=True)
        for y in range(130, 400, 16):
            im.rect(126, y, 23, 2, wood, wrap=True)
        candelabra(im, z, 96, 118, brass, brass_lo, 1, 8)
        candelabra(im, z, 224, 118, brass, brass_lo, 1, 8)
    elif z == 6:
        # 감방 창살 (사이로 먼 어둠이 보인다)
        for (x0, w) in ((20, 80), (150, 80)):
            im.rect(x0 - 4, 150, w + 8, 6, iron, wrap=True)
            im.rect(x0, 156, w, 244, (0, 0, 0, 0), wrap=True)
            for x in range(x0, x0 + w, 10):
                im.rect(x, 156, 3, 244, iron, wrap=True)
                im.rect(x + 2, 156, 1, 244, iron_lo, wrap=True)
            for y in (200, 280):
                im.rect(x0, y, w, 3, iron, wrap=True)
        # 높은 작은 창
        for x0 in (50, 180):
            im.rect(x0, 60, 20, 26, (0, 0, 0, 0), wrap=True)
            for x in range(x0 + 4, x0 + 20, 6):
                im.rect(x, 60, 2, 26, iron, wrap=True)
            im.rect(x0 - 3, 86, 26, 3, stone_hi, wrap=True)
        chain(im, 128, 0, 150, iron, iron_lo)
        chain(im, 136, 0, 110, iron, iron_lo)
        sconce(im, z, 125, 230, iron, iron_lo)
    elif z == 7:
        # 성벽 위: 위쪽은 하늘이 보이고 아래쪽에 톱니 모양 성가퀴
        im.rect(0, 0, MID_W, 250, (0, 0, 0, 0))
        for x in range(0, MID_W, 32):
            im.rect(x, 230, 18, 20, stone, wrap=True)
            im.rect(x, 230, 18, 2, stone_hi, wrap=True)
            im.rect(x + 16, 230, 2, 20, stone_lo, wrap=True)
        im.rect(0, 248, MID_W, 4, stone_hi)
        # 종탑 실루엣
        bx = 180
        im.rect(bx - 16, 60, 32, 190, shade(stone, -0.3), wrap=True)
        for k in range(24):
            im.rect(bx - 18 + k * 18 // 24, 60 - k, 36 - k * 36 // 24, 1, shade(stone, -0.3), wrap=True)
        for y in range(80, 120):
            for x in range(bx - 8, bx + 9):
                if y > 88 or math.hypot(x - bx, y - 88) <= 8:
                    im.set(x, y, (0, 0, 0, 0), wrap=True)
        im.disc(bx, 100, 6, brass, wrap=True)
        im.rect(bx - 6, 100, 13, 6, brass, wrap=True)
        im.rect(bx - 7, 105, 15, 2, brass_lo, wrap=True)
        for bx2 in (40, 104):
            FLAMES.setdefault(z, []).append((bx2 + 9, 230))   # 성가퀴 위 화로 (pixelfx fire/brazier)
    elif z == 8:
        glass = [C('#5a0c18', 120), C('#22165a', 120), C('#5a4618', 110), C('#2e0834', 120)]
        pillar(im, 0, 30, 20, 400, C('#2a1d3a'), C('#c9a24a'), C('#140c1e'))
        gothic_window(im, 128, 40, 56, 210, C('#c9a24a'), C('#6e521e'), glass, 2)
        banner(im, 54, 60, 22, 110, C('#5a0a18'), C('#34060e'), C('#c9a24a'))
        banner(im, 180, 60, 22, 110, C('#5a0a18'), C('#34060e'), C('#c9a24a'))
        candelabra(im, z, 64, floor - 30, C('#c9a24a'), C('#6e521e'), 3, 80)
        candelabra(im, z, 192, floor - 30, C('#c9a24a'), C('#6e521e'), 3, 80)
    # 앞 벽보다 눈에 띄지 않게 구역마다 어둡게 누른다 (투명한 창은 그대로)
    k = MID_DIM.get(z, 0.9)
    for y in range(im.h):
        for x in range(im.w):
            r, g, b, a = im.px[x, y]
            if a:
                im.px[x, y] = (int(r * k), int(g * k), int(b * k), a)
    return im


MID_DIM = {1: 0.95, 2: 0.82, 3: 0.9, 4: 0.68, 5: 0.62, 6: 0.95, 7: 0.95, 8: 0.72}


# ---------------------------------------------------------------- 문 도트 (구역마다 그 맵에 맞는 문)
# 사용법: python3 tools/make_tiles.py doors   (문 그림만 다시 만든다. 벽·배경은 그대로)
# 결과: assets/tiles/door_zone<N>.png  1배 108x64 를 2배로 키운 216x128. room.gd DOOR_ATLAS 와 같은 자리:
#   (0,0) 28x40  방 사이 문 (숫자 1~9 칸). 아래 가운데가 바닥
#   (28,0) 16x64 보스·결투장 문 닫힘 (내려온 쇠창살, g/G 칸 4개 높이. 칸 수가 다르면 위·가운데·아래로 잘라 쓴다)
#   (44,0) 16x64 보스·결투장 문 열림 (위로 걷힌 창살 끝과 홈)
#   (60,0) 16x64 마법 봉인 M (닫힘)
#   (76,0) 16x64 잠긴 문 L (닫힘)
#   (92,0) 16x64 능력 문이 열린 뒤 남는 틀
DOOR_W, DOOR_H = 28, 40
GATE_H = 64
# 구역별 문 재질: leaf 문짝 색 4단계(어두움→밝음), band 쇠붙이 색 3단계, bar 창살 색 3단계, deco 장식 종류
DOOR_THEMES = {
    1: dict(leaf=['#2a1810', '#3e2416', '#55331f', '#6e452a'], band=['#1e1c24', '#3c3a46', '#6a6878'],
            bar=['#24222c', '#4a4858', '#7c7a8e'], deco='planks'),
    2: dict(leaf=['#3a0c12', '#56141c', '#741f28', '#963038'], band=['#5a3a12', '#9a6e28', '#e0b44e'],
            bar=['#3e2410', '#7a5222', '#c08a3c'], deco='lacquer'),
    3: dict(leaf=['#1c2420', '#2c3832', '#3e4c44', '#56665c'], band=['#6e6852', '#a8a088', '#d8d0b4'],
            bar=['#5a5444', '#a49c84', '#e2dac0'], deco='crypt'),
    4: dict(leaf=['#3a2a10', '#5e4418', '#8a6626', '#b48c3a'], band=['#3a2418', '#6e3e22', '#a8642e'],
            bar=['#3e3418', '#7a6630', '#c8aa58'], deco='gear'),
    5: dict(leaf=['#1e1028', '#2e1a3e', '#422658', '#5a3676'], band=['#3a2c52', '#6a58a0', '#b6a2ff'],
            bar=['#262036', '#4c4268', '#8a7cc0'], deco='rune'),
    6: dict(leaf=['#181b22', '#262a34', '#363c4a', '#4c5466'], band=['#14161c', '#3a3e4a', '#7a8294'],
            bar=['#3a2a22', '#6a4a36', '#9a7254'], deco='cell'),
    7: dict(leaf=['#1a2430', '#263446', '#34465e', '#465c78'], band=['#2a3442', '#5a6e86', '#cfe0f0'],
            bar=['#2a3444', '#56708e', '#dceaf8'], deco='frost'),
    8: dict(leaf=['#1c0e2a', '#2c1640', '#40205a', '#582c78'], band=['#6a4a12', '#b08428', '#f0cc5a'],
            bar=['#6a4a12', '#b08428', '#f4d670'], deco='royal'),
}


def _arch_inside(x, y, w, top, r):
    # (x, y) 가 둥근 아치 안쪽인지. 아치 아래는 네모. 가운데 x = w/2
    cx = (w - 1) / 2.0
    if y >= top + r:
        return True
    dy = (top + r) - y - 0.5
    dx = x - cx
    return dx * dx + dy * dy <= r * r


def door_art(z):
    cfg = ZONES[z]
    th = DOOR_THEMES[z]
    mortar, lo, base, mid, hi = [C(h) for h in cfg['ramp']]
    cap0 = C(cfg['cap'][0])
    acc = C(cfg['accent'])
    L = [C(h) for h in th['leaf']]
    Bd = [C(h) for h in th['band']]
    W, Hh = DOOR_W, DOOR_H
    im = Img(W, Hh)
    R_OUT = 13.5
    R_IN = 10.5
    # 돌 아치 틀
    for y in range(Hh):
        for x in range(W):
            if not _arch_inside(x, y, W, 0, R_OUT):
                continue
            inner = _arch_inside(x - 3, y - 3, W - 6, 0, R_IN) and 3 <= x < W - 3 and y >= 3
            if inner:
                continue
            # 돌 조각: 줄눈을 6줄마다, 아치 위는 쐐기돌 느낌
            c = base
            if (y + (x // 4)) % 6 == 0:
                c = mortar
            elif x <= 1 or y <= 1:
                c = hi
            elif x >= W - 2:
                c = lo
            elif (x + y) % 5 == 0:
                c = mid
            im.set(x, y, c)
    # 쐐기돌
    for y in range(0, 4):
        for x in range(12, 16):
            im.set(x, y, cap0 if y == 0 else (acc if 1 <= y <= 2 and 13 <= x <= 14 else mid))
    # 문턱
    for x in range(1, W - 1):
        im.set(x, Hh - 1, lo)
        im.set(x, Hh - 2, mid if x % 3 else hi)
    # 문짝 영역
    leaf = [(x, y) for y in range(3, Hh - 2) for x in range(3, W - 3) if _arch_inside(x - 3, y - 3, W - 6, 0, R_IN)]
    lw = W - 6
    deco = th['deco']
    for (x, y) in leaf:
        lx = x - 3
        c = L[1]
        if deco in ('planks', 'frost'):
            # 세로 널빤지 (4칸 폭), 왼쪽이 밝다
            k = lx % 4
            c = L[0] if k == 3 else (L[2] if k == 0 else L[1])
            if (y * 7 + lx // 4 * 3) % 11 == 0:
                c = L[0]
        elif deco in ('lacquer', 'royal', 'rune'):
            # 양쪽 문짝 + 판넬
            half = lx if lx < lw // 2 else lx - lw // 2
            c = L[1]
            if lx == lw // 2 - 1:
                c = L[0]
            elif lx == lw // 2:
                c = L[2]
            elif 2 <= half <= lw // 2 - 3 and (8 <= y <= 18 or 22 <= y <= 34):
                edge = half == 2 or half == lw // 2 - 3 or y in (8, 18, 22, 34)
                c = L[2] if edge and (half == 2 or y in (8, 22)) else (L[0] if edge else L[1])
        elif deco == 'crypt':
            # 큰 돌판: 가로 줄눈 몇 개와 금
            c = L[2] if lx < 2 else L[1]
            if y in (16, 27):
                c = L[0]
        elif deco == 'gear':
            # 놋쇠 판: 가장자리가 밝고 판 사이 줄
            c = L[2]
            if y in (14, 26) or lx in (0, lw - 1):
                c = L[1]
            if lx == 1 or y in (15, 27):
                c = L[3]
        elif deco == 'cell':
            # 쇠판에 리벳 격자
            c = L[2] if (lx // 5 + y // 6) % 2 == 0 else L[1]
            if lx % 5 == 0 or y % 6 == 0:
                c = L[0]
        im.set(x, y, c)
    # 아치 안쪽 그늘 (문짝 맨 위 한 줄)
    for (x, y) in leaf:
        if not _arch_inside(x - 3, y - 4, W - 6, 0, R_IN):
            im.set(x, y, L[0])
    # 재질별 장식
    if deco in ('planks', 'frost'):
        for by in (12, 29):
            for x in range(3, W - 3):
                if _arch_inside(x - 3, by - 3, W - 6, 0, R_IN):
                    im.set(x, by, Bd[1])
                    im.set(x, by + 1, Bd[0])
                    if x % 5 == 1:
                        im.set(x, by, Bd[2])
        # 쇠 고리 손잡이
        im.set(19, 21, Bd[2]); im.set(20, 22, Bd[1]); im.set(19, 23, Bd[1]); im.set(18, 22, Bd[2])
        im.set(19, 20, Bd[1])
        if deco == 'frost':
            # 아치에 쌓인 눈과 고드름
            for x in range(W):
                for y in range(Hh):
                    if _arch_inside(x, y, W, 0, R_OUT):
                        im.set(x, y, C('#eef6ff'))
                        if y + 1 < Hh:
                            im.set(x, y + 1, C('#cfe0f0'))
                        break
            for x, ln in ((6, 3), (9, 2), (18, 4), (21, 2)):
                for y in range(4, 4 + ln):
                    im.set(x, y, C('#dceaf8') if y < 4 + ln - 1 else C('#9fb8d4'))
            for x in range(3, W - 3):
                if x % 3 == 0:
                    im.set(x, 13, C('#cfe0f0'))
                    im.set(x, 30, C('#cfe0f0'))
    elif deco in ('lacquer', 'royal'):
        # 금 테두리와 문고리 두 개
        for (x, y) in leaf:
            lx = x - 3
            if lx in (0, lw - 1) or not _arch_inside(x - 3, y - 5, W - 6, 0, R_IN):
                im.set(x, y, Bd[1] if (x + y) % 3 else Bd[2])
        for kx in (11, 16):
            im.set(kx, 21, Bd[2]); im.set(kx - 1, 22, Bd[1]); im.set(kx + 1, 22, Bd[1]); im.set(kx, 23, Bd[1])
            im.set(kx, 22, L[0])
        if deco == 'royal':
            # 왕관 문장
            crown = ["X.X.X", "XXXXX", "XoXoX", ".XXX."]
            for yy, row in enumerate(crown):
                for xx, ch in enumerate(row):
                    if ch == 'X':
                        im.set(12 + xx - 1, 9 + yy, Bd[2] if yy < 2 else Bd[1])
                    elif ch == 'o':
                        im.set(12 + xx - 1, 9 + yy, C('#c02040'))
            # 바닥 쪽 금 띠
            for x in range(4, W - 4):
                im.set(x, 35, Bd[1])
    elif deco == 'rune':
        # 아치 머리에 빛나는 룬과 문고리
        rune = [".XXX.", "X.X.X", ".XXX.", "..X..", ".X.X."]
        for yy, row in enumerate(rune):
            for xx, ch in enumerate(row):
                if ch == 'X':
                    im.set(12 + xx - 1, 5 + yy, Bd[2] if (xx + yy) % 2 else Bd[1])
        for kx in (11, 16):
            im.set(kx, 24, Bd[2]); im.set(kx, 25, Bd[1])
        # 책 모양 판넬 장식 (판넬 안 세로 줄)
        for x in (7, 9, 18, 20):
            for y in range(24, 33):
                if y % 3:
                    im.set(x, y, L[3] if x in (7, 18) else L[2])
    elif deco == 'crypt':
        # 해골 문장과 금, 이끼
        sk = ["..XXX..", ".XXXXX.", ".XoXoX.", ".XXXXX.", "..X.X.."]
        for yy, row in enumerate(sk):
            for xx, ch in enumerate(row):
                if ch == 'X':
                    im.set(10 + xx, 8 + yy, Bd[2] if yy < 2 else Bd[1])
                elif ch == 'o':
                    im.set(10 + xx, 8 + yy, C('#0a0d0b'))
        # 엇갈린 뼈
        for i in range(5):
            im.set(10 + i + 1, 14 + i // 2 + 1, Bd[1])
            im.set(16 - i - 1, 14 + i // 2 + 1, Bd[1])
        x, y = 8, 19
        for i in range(10):
            im.set(x, y, L[0])
            x += (1 if i % 3 else 0)
            y += 1
        for x2 in (4, 5, 22, 23):
            for y2 in range(30, 37):
                if (x2 * 3 + y2) % 4 == 0:
                    im.set(x2, y2, C('#3d5a46'))
        # 돌 문고리 대신 홈
        im.set(20, 24, L[0]); im.set(20, 25, L[0]); im.set(20, 26, L[0])
    elif deco == 'gear':
        # 가운데 큰 톱니바퀴 문장과 리벳
        cx, cy = 13.5, 21.0
        for y in range(14, 29):
            for x in range(6, 22):
                d = math.hypot(x - cx, y - cy)
                ang = math.atan2(y - cy, x - cx)
                tooth = 5.0 + (1.5 if math.cos(ang * 8) > 0.2 else 0.0)
                if d <= tooth:
                    c = Bd[1]
                    if d < 2.0:
                        c = L[0]
                    elif d < 3.0:
                        c = Bd[2]
                    elif x < cx and y < cy:
                        c = Bd[2]
                    im.set(x, y, c)
        for (x, y) in leaf:
            lx = x - 3
            if (lx in (1, lw - 2)) and y % 4 == 0:
                im.set(x, y, C('#e8d08a'))
        # 녹물
        for y in range(29, 36):
            im.set(9, y, Bd[1] if y % 2 else Bd[0])
            im.set(18, y + 1 if y < 35 else y, Bd[0])
    elif deco == 'cell':
        # 위쪽 창살 창과 빗장
        for y in range(8, 15):
            for x in range(9, 19):
                im.set(x, y, C('#06070a'))
        for x in (10, 13, 16):
            for y in range(8, 15):
                im.set(x, y, Bd[2] if y == 8 else Bd[1])
        for x in range(8, 20):
            im.set(x, 7, Bd[1]); im.set(x, 15, Bd[1])
        for x in range(4, 24):
            im.set(x, 24, Bd[1]); im.set(x, 25, Bd[0])
        im.set(19, 24, Bd[2]); im.set(19, 26, Bd[2]); im.set(19, 27, Bd[1])
        # 녹물
        for y in range(16, 22):
            im.set(11, y, C('#6a4a36') if y % 2 else C('#4a3428'))
    return im


def _frame_cols(z, im, x0):
    # 능력 문 양옆 돌기둥 (2칸 폭)
    mortar, lo, base, mid, hi = [C(h) for h in ZONES[z]['ramp']]
    for y in range(GATE_H):
        seam = y % 8 == 7
        im.set(x0 + 0, y, mortar if seam else hi)
        im.set(x0 + 1, y, mortar if seam else mid)
        im.set(x0 + 14, y, mortar if seam else base)
        im.set(x0 + 15, y, mortar if seam else lo)


def gate_closed(z, im, x0):
    th = DOOR_THEMES[z]
    b0, b1, b2 = [C(h) for h in th['bar']]
    mortar = C(ZONES[z]['ramp'][0])
    bone = z == 3
    # 맨 위 들보
    for x in range(16):
        im.set(x0 + x, 0, b2)
        im.set(x0 + x, 1, b1)
        im.set(x0 + x, 2, b0)
    for x in (1, 14):
        im.set(x0 + x, 1, mortar)
    # 세로 창살 3개 (2칸 폭, 왼쪽이 밝다), 끝은 뾰족
    for bx in (1, 7, 13):
        for y in range(3, GATE_H):
            tip = y >= GATE_H - 3
            if tip:
                k = GATE_H - 1 - y
                if y == GATE_H - 1:
                    im.set(x0 + bx, y, b1)
                    continue
                im.set(x0 + bx, y, b2)
                im.set(x0 + bx + 1, y, b0)
                continue
            im.set(x0 + bx, y, b2)
            im.set(x0 + bx + 1, y, b1 if y % 9 else b0)
            if bone and y % 10 == 4:
                # 뼈마디 혹
                im.set(x0 + bx - 1, y, b1)
                im.set(x0 + bx + 2, y, b0)
    # 가로 살 (12칸마다)
    for cy in range(9, GATE_H - 6, 12):
        for x in range(16):
            if x in (1, 2, 7, 8, 13, 14):
                im.set(x0 + x, cy, b2)
                im.set(x0 + x, cy + 1, b1)
            else:
                im.set(x0 + x, cy, b1)
                im.set(x0 + x, cy + 1, b0)
        # 구역별 장식
        if z == 4:
            # 이음새 톱니 리벳
            for x in (2, 8, 14):
                im.set(x0 + x - 1, cy, C('#e8d08a'))
        elif z == 5:
            im.set(x0 + 4, cy, C('#b6a2ff'))
            im.set(x0 + 11, cy, C('#b6a2ff'))
        elif z == 7:
            # 고드름
            for x in (4, 10):
                im.set(x0 + x, cy + 2, C('#dceaf8'))
                im.set(x0 + x, cy + 3, C('#9fb8d4'))
        elif z == 8:
            for x in (4, 11):
                im.set(x0 + x, cy, C('#fff0b0'))
        elif z == 6:
            im.set(x0 + 5, cy + 2, C('#9a7254'))
            im.set(x0 + 5, cy + 3, C('#6a4a36'))
        elif z == 3:
            im.set(x0 + 4, cy - 1, b2)
            im.set(x0 + 10, cy - 1, b2)
        elif z == 2:
            for x in (4, 10):
                im.set(x0 + x, cy, C('#e0b44e'))


def gate_open(z, im, x0):
    th = DOOR_THEMES[z]
    b0, b1, b2 = [C(h) for h in th['bar']]
    mortar, lo, base, mid, hi = [C(h) for h in ZONES[z]['ramp']]
    # 양옆 홈 (창살이 미끄러지는 자리)
    for y in range(GATE_H):
        im.set(x0 + 0, y, lo if y % 6 else mortar)
        im.set(x0 + 15, y, lo if y % 6 else mortar)
    # 위 들보와 걷힌 창살 끝
    for x in range(16):
        im.set(x0 + x, 0, b2)
        im.set(x0 + x, 1, b1)
        im.set(x0 + x, 2, b0)
    for bx in (1, 7, 13):
        for y in range(3, 7):
            im.set(x0 + bx, y, b2 if y < 6 else b1)
            if y < 6:
                im.set(x0 + bx + 1, y, b0)


def seal_closed(z, im, x0):
    _frame_cols(z, im, x0)
    dark = C('#1a0e2a')
    v1 = C('#4a2480')
    v2 = C('#8a4ae0')
    v3 = C('#e0c0ff')
    for y in range(GATE_H):
        for x in range(2, 14):
            # 일렁이는 보랏빛 막 (세로 물결)
            k = (math.sin(y * 0.45 + x * 0.9) + 1) * 0.5
            im.set(x0 + x, y, v1 if dith(x, y, 0.25 + 0.3 * k) else dark)
    # 위·아래 끝 쇠사슬 고정쇠
    for x in range(2, 14):
        im.set(x0 + x, 0, C(ZONES[z]['cap'][0]))
        im.set(x0 + x, GATE_H - 1, C(ZONES[z]['ramp'][1]))
    # 가운데 봉인 문양 (원 + 별) 두 개
    for cy in (18, 46):
        for y in range(cy - 6, cy + 7):
            for x in range(2, 14):
                d = math.hypot(x - 7.5, y - cy)
                if 4.6 <= d <= 5.8:
                    im.set(x0 + x, y, v2 if (x + y) % 2 else v3)
        for (dx, dy) in ((0, -4), (0, 4), (-3, 2), (3, 2), (-3, -2), (3, -2)):
            im.set(x0 + int(7.5 + dx), cy + dy, v3)
        im.set(x0 + 7, cy, v3); im.set(x0 + 8, cy, v3)
        im.set(x0 + 7, cy - 1, v2); im.set(x0 + 8, cy + 1, v2)
    # 문양 사이 룬 글자
    for y, row in ((30, "X.X"), (31, ".X."), (32, "X.X"), (34, "XXX")):
        for i, ch in enumerate(row):
            if ch == 'X':
                im.set(x0 + 6 + i, y, v2)


def lock_closed(z, im, x0):
    _frame_cols(z, im, x0)
    th = DOOR_THEMES[z]
    L = [C(h) for h in th['leaf']]
    gold0, gold1, gold2 = C('#6a4a12'), C('#c8962c'), C('#f6d870')
    for y in range(GATE_H):
        for x in range(2, 14):
            k = (x - 2) % 4
            c = L[0] if k == 3 else (L[2] if k == 0 else L[1])
            im.set(x0 + x, y, c)
    # 금 띠 세 줄
    for by in (6, 31, 56):
        for x in range(2, 14):
            im.set(x0 + x, by, gold1 if x % 4 else gold2)
            im.set(x0 + x, by + 1, gold0)
    # 가운데 자물쇠
    for y in range(22, 30):
        for x in range(4, 12):
            c = gold1
            if y == 22 or x == 4:
                c = gold2
            if y == 29 or x == 11:
                c = gold0
            im.set(x0 + x, y, c)
    for x in range(5, 11):
        if x in (5, 10):
            for y in range(17, 22):
                im.set(x0 + x, y, gold2 if x == 5 else gold1)
    for x in range(6, 10):
        im.set(x0 + x, 17, gold2)
    im.set(x0 + 7, 25, C('#100808')); im.set(x0 + 8, 25, C('#100808'))
    im.set(x0 + 7, 26, C('#100808')); im.set(x0 + 7, 27, C('#100808'))


def frame_open(z, im, x0):
    _frame_cols(z, im, x0)
    lo = C(ZONES[z]['ramp'][1])
    for x in range(2, 14):
        im.set(x0 + x, 0, lo)
        im.set(x0 + x, GATE_H - 1, lo)


def make_doors(z, out_dir):
    im = Img(108, 64)
    im.im.paste(door_art(z).im, (0, 0))
    gate_closed(z, im, 28)
    gate_open(z, im, 44)
    seal_closed(z, im, 60)
    lock_closed(z, im, 76)
    frame_open(z, im, 92)
    out = im.im.resize((im.w * 2, im.h * 2), Image.NEAREST)
    out.save(os.path.join(out_dir, 'door_zone%d.png' % z), optimize=True)


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    tdir = os.path.join(root, 'assets', 'tiles')
    bdir = os.path.join(root, 'assets', 'bg')
    os.makedirs(tdir, exist_ok=True)
    os.makedirs(bdir, exist_ok=True)
    if len(sys.argv) > 1 and sys.argv[1] == 'doors':
        for z in ZONES:
            make_doors(z, tdir)
        return
    for z in ZONES:
        make_doors(z, tdir)
        make_atlas(z, tdir)
        far_layer(z).im.save(os.path.join(bdir, 'zone%d_far.png' % z), optimize=True)
        mid_layer(z).im.save(os.path.join(bdir, 'zone%d_mid.png' % z), optimize=True)
    # room.gd BG_FLAMES 에 그대로 붙여 넣을 값
    print('BG_FLAMES := {')
    for z in sorted(FLAMES):
        print('\t%d: [%s],' % (z, ', '.join('Vector2(%d, %d)' % p for p in FLAMES[z])))
    print('}')


if __name__ == '__main__':
    main()
