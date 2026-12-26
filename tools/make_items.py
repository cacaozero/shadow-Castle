# Shadow Castle 아이템 아이콘 도트 생성기 (외부 그림 없이 코드로 그린다)
# 사용법: python3 tools/make_items.py assets/items  [미리보기.png]
# 아이콘 20x20, 아이템 하나에 PNG 하나:
#   <ITEMS 번호>.png        장비 (무기·방패·방어구·반지·귀걸이)
#   use_<소모품>.png        물약 등 (player.gd CONSUMABLES)
#   sub_<서브웨폰>.png      단검·도끼·성수·십자가·방패·번개 책·시계 (player.gd SUBWEAPONS)
#   heart.png               HUD 하트 (크리스탈)
#   mat_<재료>.png          대장간 재료 (player.gd MATERIALS)
# 게임에서는 정수 배(인벤토리 2~3배, 상점 1배, 바닥 2배)로 키워 그린다 (room.gd item_icon / draw_item_icon)
# 화풍은 tools/make_sprites.py 와 같다: 어두운 외곽선, 왼쪽 위에서 오는 빛
import os, sys
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sprites import C, dark, light, OUTLINE  # noqa: E402

S = 20


# ------------------------------------------------------------------ 기본 붓
class Pen:
    def __init__(self):
        self.img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.px = self.img.load()

    def p(self, x, y, col):
        if 0 <= x < S and 0 <= y < S and col is not None:
            self.px[x, y] = col

    def r(self, x, y, w, h, col):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.p(xx, yy, col)

    def poly(self, pts, col):
        self.d.polygon(pts, fill=col)

    def ell(self, x0, y0, x1, y1, col):
        self.d.ellipse([x0, y0, x1, y1], fill=col)

    def line(self, p0, p1, col, w=1):
        self.d.line([p0, p1], fill=col, width=w)

    # 왼쪽 아래 -> 오른쪽 위로 45도 막대 (칼날·자루). width 칸 두께, 위쪽 가장자리가 밝다
    def diag(self, x, y, n, col, width=2, hi=None, lo=None):
        for i in range(n):
            for k in range(width):
                c = col
                if k == 0 and hi is not None:
                    c = hi
                elif k == width - 1 and lo is not None and width > 1:
                    c = lo
                self.p(x + i + k, y - i, c)

    # 왼쪽 위 -> 오른쪽 아래 45도 (손잡이 가드)
    def diag_down(self, x, y, n, col, width=1):
        for i in range(n):
            for k in range(width):
                self.p(x + i + k, y + i, col)

    def done(self):
        return outline_icon(self.img)


def outline_icon(img):
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(S):
        for x in range(S):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < S and 0 <= ny < S and src[nx, ny][3] > 100 and src[nx, ny] != OUTLINE:
                    dst[x, y] = OUTLINE
                    break
    return out


def glow_ring(pen, cx, cy, rad, col):
    # 반투명 빛무리 (외곽선이 생기지 않게 마지막에 덧칠)
    for y in range(S):
        for x in range(S):
            dd = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if rad - 1.2 <= dd <= rad and pen.px[x, y][3] == 0:
                pen.px[x, y] = col[:3] + (90,)


WOOD = C('7a5232')
WOOD_D = C('4e3220')
LEATHER = C('5a3a24')
GOLD = C('e8c050')
GOLD_D = C('a07828')
IRON = C('9aa0aa')
STEEL = C('c8ccd6')
SILVER = C('e4ecf4')
RUST = C('a0683a')
BONE = C('e0d6bc')


# ------------------------------------------------------------------ 무기
def w_sword(m):
    pen = Pen()
    blade = m['blade']
    n = m.get('len', 10)
    wd = m.get('w', 2)
    # 칼날 (손잡이 위에서 오른쪽 위로)
    pen.diag(6, 13, n, blade, wd, light(blade, 0.55), dark(blade, 0.75))
    tip = (6 + n, 13 - n)
    pen.p(tip[0] + wd - 1, tip[1], light(blade, 0.4))
    if m.get('fuller'):
        for i in range(2, n - 2):
            pen.p(6 + i + 1, 13 - i, m['fuller'])
    if m.get('glow'):
        for i in range(1, n, 3):
            pen.p(6 + i, 12 - i, light(m['glow'], 0.4))
    # 가드
    g = m.get('guard', GOLD)
    gw = m.get('gw', 2)
    pen.diag_down(4 - gw + 1, 11 - gw + 1, 4 + gw, g, 2)
    pen.p(4 - gw + 1, 11 - gw + 1, light(g, 0.4))
    # 손잡이와 머리
    pen.diag(3, 16, 3, m.get('grip', LEATHER), 2)
    pc = m.get('pommel', g)
    pen.r(1, 17, 2, 2, pc)
    pen.p(1, 17, light(pc, 0.5))
    if m.get('gem'):
        pen.p(6, 12, m['gem'])
        pen.p(5, 13, m['gem'])
    return pen.done()


def w_greatsword(m):
    m = dict(m)
    m.setdefault('len', 11)
    m['w'] = 3
    m.setdefault('gw', 3)
    return w_sword(m)


def w_dagger(m):
    pen = Pen()
    blade = m['blade']
    pen.diag(8, 11, 7, blade, 2, light(blade, 0.55), dark(blade, 0.75))
    pen.p(15, 4, light(blade, 0.4))
    g = m.get('guard', C('8a6a3a'))
    pen.diag_down(6, 9, 4, g, 1)
    pen.diag_down(7, 9, 4, dark(g, 0.8), 1)
    pen.diag(5, 14, 3, m.get('grip', LEATHER), 2)
    pen.r(3, 15, 2, 2, m.get('pommel', g))
    if m.get('drip'):   # 독 묻은 칼날
        pen.p(12, 8, m['drip'])
        pen.p(13, 8, m['drip'])
        pen.p(12, 9, m['drip'])
        pen.p(15, 6, m['drip'])
    return pen.done()


def w_axe(m):
    pen = Pen()
    pen.diag(3, 17, 12, m.get('haft', WOOD), 2, light(m.get('haft', WOOD), 0.3), WOOD_D)
    b = m['blade']
    # 도끼날: 자루 위쪽 오른편의 반달 (양손이면 반대편에도)
    pen.poly([(12, 3), (17, 3), (18, 7), (16, 10), (13, 7)], b)
    pen.line((17, 3), (18, 7), light(b, 0.6))
    pen.line((18, 7), (16, 10), light(b, 0.4))
    pen.p(13, 6, dark(b, 0.7))
    if m.get('double', True):   # 2026-12-18 보르크 도끼는 모두 양날
        pen.poly([(9, 7), (8, 11), (5, 12), (4, 9), (6, 7)], b)
        pen.line((4, 9), (5, 12), light(b, 0.5))
    if m.get('band'):
        pen.p(12, 7, m['band'])
        pen.p(13, 8, m['band'])
    if m.get('rusty'):
        for xy in ((15, 5), (16, 8), (14, 4)):
            pen.p(xy[0], xy[1], RUST)
    return pen.done()


def w_mace(m):
    pen = Pen()
    pen.diag(3, 17, 10, m.get('haft', WOOD), 2, light(m.get('haft', WOOD), 0.3), WOOD_D)
    h = m['head']
    kind = m.get('kind', 'mace')
    if kind == 'hammer':
        # 망치 머리: 자루와 수직인 굵은 덩어리
        pen.poly([(9, 3), (13, -1), (19, 5), (15, 9)], h)
        pen.poly([(10, 3), (13, 0), (14, 1), (11, 4)], light(h, 0.45))
        pen.line((15, 9), (19, 5), dark(h, 0.65))
        pen.p(14, 4, GOLD)
        pen.p(15, 5, GOLD)
    else:
        pen.ell(11, 3, 17, 9, h)
        pen.ell(12, 4, 14, 6, light(h, 0.5))
        pen.p(16, 8, dark(h, 0.65))
        if kind == 'star':
            for xy in ((14, 1), (19, 6), (10, 5), (14, 11), (17, 2), (18, 9), (11, 2)):
                pen.p(xy[0], xy[1], light(h, 0.3))
        else:
            for xy in ((14, 2), (18, 6), (10, 6)):
                pen.p(xy[0], xy[1], h)
    return pen.done()


def w_staff(m):
    pen = Pen()
    haft = m.get('haft', WOOD)
    pen.diag(2, 18, 13, haft, 2, light(haft, 0.3), dark(haft, 0.7))
    g = m['gem']
    top = m.get('top', 'orb')
    if top == 'crystal':
        pen.poly([(15, 0), (18, 3), (16, 8), (13, 5)], g)
        pen.line((15, 0), (13, 5), light(g, 0.6))
        pen.p(16, 3, light(g, 0.8))
        pen.p(12, 6, C('8a9aaa'))
        pen.p(14, 7, C('8a9aaa'))
    elif top == 'arcane':
        pen.ell(12, 1, 19, 8, C('c8a040'))
        pen.ell(13, 2, 18, 7, (0, 0, 0, 0))
        pen.ell(14, 3, 17, 6, g)
        pen.p(15, 3, light(g, 0.8))
    else:   # 나무 지팡이 끝에 감긴 덩굴과 작은 구슬
        pen.ell(13, 2, 17, 6, g)
        pen.p(14, 3, light(g, 0.7))
        pen.p(12, 6, dark(haft, 0.8))
        pen.p(17, 7, dark(haft, 0.8))
        pen.p(12, 3, C('5a8a3a'))
    img = pen.done()
    pen.img = img
    pen.px = img.load()
    glow_ring(pen, 15.5, 4.5, 5.2, g)
    return pen.img


def w_wand(m):
    pen = Pen()
    rod = m.get('rod', C('5a3a2a'))
    pen.diag(5, 15, 8, rod, 1)
    pen.diag(6, 15, 7, dark(rod, 0.7), 1)
    pen.r(4, 15, 2, 2, m.get('cap', GOLD))
    g = m['gem']
    cx, cy = 14, 6
    pen.r(cx - 1, cy - 1, 3, 3, g)
    pen.p(cx, cy - 3, light(g, 0.5))
    pen.p(cx, cy - 2, g)
    pen.p(cx + 3, cy, light(g, 0.5))
    pen.p(cx + 2, cy, g)
    pen.p(cx, cy, light(g, 0.8))
    if m.get('rune'):
        pen.p(cx - 3, cy - 2, light(g, 0.6))
        pen.p(cx + 2, cy + 3, light(g, 0.6))
    return pen.done()


WEAPONS = {
    'wanderer_sword': (w_sword, dict(blade=C('a8aab0'), guard=C('8a6a3a'), len=9)),
    'iron_sword': (w_sword, dict(blade=IRON, guard=C('7a7a80'))),
    'knight_blade': (w_sword, dict(blade=STEEL, guard=GOLD, fuller=C('8a90a0'))),
    'silver_sword': (w_sword, dict(blade=SILVER, guard=C('b0c0d8'), fuller=C('a8b8d0'), pommel=C('4a80e0'))),
    'arcane_blade': (w_sword, dict(blade=C('a08ae8'), guard=C('6a4aa0'), glow=C('d0b8ff'), pommel=C('e070ff'), gem=C('e070ff'))),
    'royal_blade': (w_sword, dict(blade=SILVER, guard=GOLD, grip=C('7a1e2a'), pommel=C('e03040'), fuller=GOLD_D, len=11)),
    'dragon_fang': (w_sword, dict(blade=C('e8dcc0'), guard=C('a02a20'), grip=C('3a1a1a'), glow=C('ff7030'), pommel=C('ff6020'), len=11)),
    'greatsword': (w_greatsword, dict(blade=IRON, guard=C('7a7a80'))),
    'knight_greatsword': (w_greatsword, dict(blade=STEEL, guard=GOLD, fuller=C('8a90a0'), grip=C('2a3a6a'))),
    'doom_greatsword': (w_greatsword, dict(blade=C('4a3a5a'), guard=C('2a1a30'), glow=C('c040ff'), grip=C('1a1020'), pommel=C('c040ff'), fuller=C('8a30c0'))),
    'rusty_axe': (w_axe, dict(blade=C('8a7a6a'), rusty=True)),
    'hand_axe': (w_axe, dict(blade=IRON)),
    'battle_axe': (w_axe, dict(blade=STEEL, double=True, band=GOLD, haft=C('5a3a24'))),
    'iron_mace': (w_mace, dict(head=IRON)),
    'morning_star': (w_mace, dict(head=C('8a8e98'), kind='star', haft=C('5a4a3a'))),
    'war_hammer': (w_mace, dict(head=C('a0a6b2'), kind='hammer', haft=C('4a3424'))),
    'rusty_dagger': (w_dagger, dict(blade=C('9a8070'))),
    'iron_dagger': (w_dagger, dict(blade=IRON)),
    'steel_dagger': (w_dagger, dict(blade=STEEL, guard=C('6a6a70'), drip=C('70e040'))),
    'shadow_dagger': (w_dagger, dict(blade=C('5a4a70'), guard=C('2a2030'), grip=C('1a1420'), drip=C('a0ff50'), pommel=C('8a40c0'))),
    'oak_staff': (w_staff, dict(gem=C('70c050'), haft=C('7a5232'))),
    'crystal_staff': (w_staff, dict(gem=C('90e0ff'), top='crystal', haft=C('5a6a7a'))),
    'arcane_staff': (w_staff, dict(gem=C('c070ff'), top='arcane', haft=C('3a2a4a'))),
    'apprentice_wand': (w_wand, dict(gem=C('f0e0a0'), cap=C('8a6a3a'))),
    'silver_wand': (w_wand, dict(gem=C('80c0ff'), rod=C('b0b8c8'), cap=SILVER)),
    'rune_wand': (w_wand, dict(gem=C('b070ff'), rod=C('2a1e3a'), cap=GOLD, rune=True)),
}


# ------------------------------------------------------------------ 방패
def shield(m):
    pen = Pen()
    face = m['face']
    rim = m.get('rim', IRON)
    if m.get('tower'):
        pen.r(4, 1, 12, 17, rim)
        pen.r(5, 2, 10, 15, face)
        pen.r(5, 2, 1, 15, light(face, 0.25))
        pen.r(9, 4, 2, 11, m.get('emblem', GOLD))
        pen.r(7, 7, 6, 2, m.get('emblem', GOLD))
        for xy in ((6, 3), (13, 3), (6, 15), (13, 15)):
            pen.p(xy[0], xy[1], light(rim, 0.4))
        return pen.done()
    # 연 모양(히터) 방패
    pts = [(3, 2), (16, 2), (16, 10), (10, 18), (9, 18), (3, 10)]
    pen.poly(pts, rim)
    pen.poly([(4, 3), (15, 3), (15, 10), (10, 16), (9, 16), (4, 10)], face)
    if m.get('planks'):
        for x in (7, 11):
            pen.r(x, 3, 1, 12, dark(face, 0.7))
        pen.r(4, 7, 12, 1, rim)
    if m.get('boss'):
        pen.ell(7, 6, 12, 11, rim)
        pen.p(8, 7, light(rim, 0.6))
    if m.get('cross'):
        e = m['cross']
        pen.r(9, 4, 2, 11, e)
        pen.r(5, 7, 10, 2, e)
        pen.p(9, 4, light(e, 0.5))
    pen.r(4, 3, 1, 7, light(face, 0.35))
    return pen.done()


SHIELDS = {
    'wooden_shield': dict(face=C('8a5a34'), rim=C('6a6a70'), planks=True),
    'iron_shield': dict(face=C('8a909a'), rim=C('5a5e68'), boss=True),
    'knight_shield': dict(face=C('2a4a9a'), rim=GOLD_D, cross=GOLD),
    'tower_shield': dict(face=C('4a4e5a'), rim=C('2e3038'), tower=True, emblem=C('b03030')),
}


# ------------------------------------------------------------------ 방어구 (재질 4 x 부위 5 x 단계 3)
# 단계가 오를수록 색이 짙어지고 테두리가 은 -> 금으로, 3단계는 보석이 박힌다
MAT = {
    'cloth': [dict(main=C('8a7a62'), trim=C('5a4e3e')), dict(main=C('3e58a8'), trim=C('c8d0e0')), dict(main=C('6a2e9a'), trim=GOLD, gem=C('60e0ff'))],
    'leather': [dict(main=C('8a5a34'), trim=C('5a3a22')), dict(main=C('4a3a4a'), trim=C('a8a8b0')), dict(main=C('2e1e2a'), trim=C('b02a3a'), gem=C('ff4050'))],
    'mail': [dict(main=C('8a909a'), trim=C('5a4a3a')), dict(main=C('a8b0bc'), trim=C('a07040')), dict(main=C('c4cee0'), trim=GOLD, gem=C('4070e0'))],
    'plate': [dict(main=C('9aa2ae'), trim=C('5a5e68')), dict(main=C('b8c0cc'), trim=C('c8a040')), dict(main=C('9a2a2a'), trim=GOLD, gem=C('ffb020'))],
}
# 4단계 (후반 전리품, 6구역부터): 심연 색 - 짙은 바탕에 보랏빛 테두리, 빛나는 보석
MAT['cloth'].append(dict(main=C('1e1438'), trim=C('9a5aff'), gem=C('e0b0ff')))
MAT['leather'].append(dict(main=C('3a2a3e'), trim=C('6a2a8a'), gem=C('ff60c0')))
MAT['mail'].append(dict(main=C('5a6478'), trim=C('2a1a4a'), gem=C('a070ff')))
MAT['plate'].append(dict(main=C('443c58'), trim=C('8a50d0'), gem=C('c070ff')))


def chain(pen, x, y, w, h, base):
    # 사슬 무늬: 체크 점
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            if (xx + yy) % 2 == 0:
                pen.p(xx, yy, dark(base, 0.72))


def a_helmet(mat, pal):
    pen = Pen()
    mc, tr = pal['main'], pal['trim']
    if mat == 'cloth':   # 고깔 두건
        pen.poly([(10, 1), (16, 9), (17, 17), (3, 17), (4, 9)], mc)
        pen.poly([(7, 9), (13, 9), (14, 16), (6, 16)], C('1a1420'))
        pen.r(3, 16, 15, 2, tr)
        pen.line((10, 1), (5, 9), light(mc, 0.3))
        pen.p(8, 12, C('ffe080'))
        pen.p(12, 12, C('ffe080'))
    elif mat == 'leather':   # 귀덮개 가죽 모자
        pen.ell(4, 3, 16, 14, mc)
        pen.r(3, 9, 4, 8, mc)
        pen.r(13, 9, 4, 8, mc)
        pen.r(4, 9, 12, 2, tr)
        pen.r(5, 4, 4, 2, light(mc, 0.3))
        pen.p(10, 5, dark(mc, 0.7))
        pen.p(10, 7, dark(mc, 0.7))
    elif mat == 'mail':   # 사슬 두건 + 쇠 모자
        pen.ell(4, 2, 16, 16, mc)
        pen.r(4, 9, 13, 8, mc)
        chain(pen, 4, 9, 13, 8, mc)
        pen.r(7, 9, 7, 6, C('1a1420'))
        pen.ell(5, 2, 15, 10, light(mc, 0.15))
        pen.r(4, 8, 13, 1, tr)
        pen.p(7, 4, light(mc, 0.6))
    else:   # 판금 투구: 눈구멍 틈
        pen.ell(4, 1, 16, 12, mc)
        pen.r(4, 7, 13, 11, mc)
        pen.r(6, 8, 9, 2, C('100c14'))
        pen.r(10, 10, 1, 6, dark(mc, 0.6))
        pen.r(4, 3, 2, 10, light(mc, 0.35))
        pen.r(9, 1, 3, 2, tr)
        pen.r(4, 17, 13, 1, tr)
        for y in (11, 13, 15):
            pen.p(8, y, C('100c14'))
            pen.p(12, y, C('100c14'))
    if pal.get('gem'):
        pen.r(9, 2 if mat != 'plate' else 4, 2, 2, pal['gem'])
    return pen.done()


def a_armor(mat, pal):
    pen = Pen()
    mc, tr = pal['main'], pal['trim']
    if mat == 'cloth':   # 긴 로브
        pen.poly([(6, 2), (14, 2), (17, 18), (3, 18)], mc)
        pen.r(2, 3, 4, 8, mc)
        pen.r(14, 3, 4, 8, mc)
        pen.poly([(8, 2), (12, 2), (10, 6)], C('1a1420'))
        pen.r(4, 9, 12, 2, tr)
        pen.r(9, 11, 2, 7, dark(mc, 0.75))
        pen.r(3, 17, 14, 1, tr)
        pen.line((6, 3), (4, 17), light(mc, 0.3))
    elif mat == 'leather':   # 끈 조끼
        pen.r(4, 3, 12, 15, mc)
        pen.r(2, 3, 3, 7, dark(mc, 0.85))
        pen.r(15, 3, 3, 7, dark(mc, 0.85))
        pen.poly([(8, 3), (12, 3), (10, 7)], C('1a1420'))
        for y in (8, 10, 12):
            pen.p(9, y, tr)
            pen.p(10, y + 1, tr)
        pen.r(4, 14, 12, 2, tr)
        pen.p(10, 14, GOLD)
        pen.r(4, 4, 1, 13, light(mc, 0.3))
    elif mat == 'mail':   # 사슬 갑옷
        pen.r(4, 2, 12, 16, mc)
        pen.r(2, 3, 3, 8, mc)
        pen.r(15, 3, 3, 8, mc)
        chain(pen, 2, 3, 16, 15, mc)
        pen.poly([(8, 2), (12, 2), (10, 5)], C('1a1420'))
        pen.r(4, 13, 12, 2, tr)
        pen.r(4, 17, 12, 1, tr)
        pen.r(4, 3, 1, 10, light(mc, 0.35))
    else:   # 판금 흉갑 + 어깨 갑옷
        pen.poly([(5, 4), (15, 4), (15, 13), (12, 17), (8, 17), (5, 13)], mc)
        pen.ell(1, 2, 7, 9, mc)
        pen.ell(13, 2, 19, 9, mc)
        pen.ell(2, 3, 5, 6, light(mc, 0.45))
        pen.ell(14, 3, 17, 6, light(mc, 0.3))
        pen.r(10, 5, 1, 11, dark(mc, 0.7))
        pen.r(6, 5, 2, 7, light(mc, 0.35))
        pen.r(5, 4, 10, 1, tr)
        pen.r(7, 14, 6, 1, tr)
        pen.poly([(8, 2), (12, 2), (11, 4), (9, 4)], C('1a1420'))
    if pal.get('gem'):
        pen.r(9, 8, 2, 2, pal['gem'])
        pen.p(9, 8, light(pal['gem'], 0.6))
    return pen.done()


def a_pants(mat, pal):
    pen = Pen()
    mc, tr = pal['main'], pal['trim']
    pen.r(4, 2, 12, 4, mc)
    if mat == 'cloth':
        pen.poly([(4, 5), (10, 5), (9, 17), (3, 17)], mc)
        pen.poly([(10, 5), (16, 5), (17, 17), (11, 17)], mc)
        pen.r(3, 16, 6, 2, tr)
        pen.r(11, 16, 6, 2, tr)
    else:
        pen.r(4, 5, 5, 13, mc)
        pen.r(11, 5, 5, 13, mc)
        pen.r(9, 5, 2, 3, mc)
        if mat == 'mail':
            chain(pen, 4, 5, 12, 13, mc)
        if mat == 'plate':   # 무릎 덮개
            pen.r(4, 10, 5, 3, light(mc, 0.3))
            pen.r(11, 10, 5, 3, light(mc, 0.2))
            pen.r(4, 12, 5, 1, tr)
            pen.r(11, 12, 5, 1, tr)
        if mat == 'leather':
            pen.r(4, 11, 5, 1, dark(mc, 0.7))
            pen.r(11, 11, 5, 1, dark(mc, 0.7))
    pen.r(4, 2, 12, 2, tr)
    pen.r(9, 2, 2, 2, GOLD if mat != 'cloth' else light(tr, 0.3))
    pen.r(4, 4, 1, 12, light(mc, 0.3))
    if pal.get('gem'):
        pen.r(9, 2, 2, 2, pal['gem'])
    return pen.done()


def a_gloves(mat, pal):
    pen = Pen()
    mc, tr = pal['main'], pal['trim']
    # 손바닥 + 손가락 4 + 엄지, 아래쪽 손목 덮개
    pen.r(5, 6, 9, 7, mc)
    for i, h in enumerate((4, 3, 3, 4)):
        pen.r(5 + i * 2 + (1 if i else 0) - (0 if i else 0), 2 + (4 - h) // 2 + (1 if i in (0, 3) else 0), 2, h + 1, mc)
    pen.poly([(14, 8), (17, 6), (18, 8), (15, 11)], mc)
    cuff_w = 11 if mat in ('mail', 'plate') else 9
    pen.r(4 if cuff_w == 11 else 5, 13, cuff_w, 5, dark(mc, 0.85) if mat != 'mail' else mc)
    if mat == 'mail':
        chain(pen, 4, 13, 11, 5, mc)
    if mat == 'plate':
        for x in (6, 8, 10, 12):
            pen.p(x, 5, light(mc, 0.5))
        pen.r(5, 8, 9, 1, dark(mc, 0.7))
    pen.r(4 if cuff_w == 11 else 5, 13, cuff_w, 1, tr)
    pen.r(5, 6, 1, 6, light(mc, 0.3))
    if pal.get('gem'):
        pen.r(9, 9, 2, 2, pal['gem'])
    return pen.done()


def a_boots(mat, pal):
    pen = Pen()
    mc, tr = pal['main'], pal['trim']
    pen.r(5, 2, 7, 12, mc)
    pen.poly([(5, 12), (12, 12), (17, 14), (17, 17), (4, 17)], mc)
    pen.r(4, 17, 14, 1, dark(mc, 0.55) if mat != 'plate' else C('3a3a42'))
    if mat == 'cloth':
        pen.poly([(12, 13), (17, 14), (18, 12)], mc)   # 끝이 말린 신발
        pen.r(5, 2, 7, 2, tr)
    elif mat == 'leather':
        pen.r(4, 2, 9, 3, dark(mc, 0.8))
        for y in (6, 8, 10):
            pen.p(11, y, tr)
    elif mat == 'mail':
        chain(pen, 5, 4, 7, 9, mc)
        pen.r(5, 2, 7, 2, tr)
    else:
        pen.r(5, 2, 7, 2, tr)
        pen.r(5, 8, 7, 1, dark(mc, 0.7))
        pen.r(12, 13, 4, 1, light(mc, 0.4))
    pen.r(5, 4, 1, 10, light(mc, 0.3))
    if pal.get('gem'):
        pen.r(8, 9, 2, 2, pal['gem'])
    return pen.done()


ARMOR_FN = {'helmet': a_helmet, 'armor': a_armor, 'pants': a_pants, 'gloves': a_gloves, 'boots': a_boots}

# 이름 붙은 갑옷 (재질 그림을 쓰되 색만 다르게)
NAMED_ARMOR = {
    'worn_tunic': ('leather', dict(main=C('7a6a52'), trim=C('4a3a2a'))),
    'leather_armor': ('leather', dict(main=C('9a6236'), trim=C('c8a040'))),
    'chain_mail': ('mail', dict(main=C('a0a8b4'), trim=C('6a4a2a'))),
    'rusty_mail': ('mail', dict(main=C('8a6a50'), trim=C('5a3a22'))),
    'novice_robe': ('cloth', dict(main=C('6a5a8a'), trim=C('c8b890'))),
    'knight_armor': ('mail', dict(main=C('b8c2d4'), trim=C('2a4a9a'), gem=GOLD)),
    'guardian_plate': ('plate', dict(main=C('d0d6e0'), trim=GOLD, gem=C('40a0ff'))),
}


# ------------------------------------------------------------------ 반지 / 귀걸이
def ring(m):
    pen = Pen()
    band = m.get('band', GOLD)
    if m.get('orb'):   # 오브: 금속 받침 위의 빛나는 구슬
        g = m['orb']
        pen.poly([(5, 15), (15, 15), (13, 18), (7, 18)], band)
        pen.r(5, 15, 10, 1, light(band, 0.4))
        pen.ell(4, 3, 16, 15, g)
        pen.ell(5, 4, 12, 11, light(g, 0.3))
        pen.ell(6, 5, 9, 8, light(g, 0.75))
        if m.get('mark') == 'bolt':
            pen.line((11, 5), (9, 9), C('fffff0'))
            pen.line((9, 9), (12, 10), C('fffff0'))
            pen.line((12, 10), (10, 14), C('fffff0'))
        elif m.get('mark') == 'flame':
            pen.poly([(10, 6), (13, 11), (12, 14), (8, 14), (7, 11)], C('ffe060'))
            pen.poly([(10, 9), (11, 12), (10, 14), (9, 12)], C('fff8d0'))
        elif m.get('mark') == 'frost':
            pen.line((10, 6), (10, 13), C('f0ffff'))
            pen.line((7, 8), (13, 11), C('f0ffff'))
            pen.line((7, 11), (13, 8), C('f0ffff'))
        img = pen.done()
        pen.img = img
        pen.px = img.load()
        glow_ring(pen, 10, 9, 7.6, g)
        return pen.img
    if m.get('gear'):   # 태엽 톱니
        pen.ell(3, 5, 16, 18, band)
        for xy in ((9, 3), (2, 10), (15, 10), (9, 17), (4, 5), (14, 5), (4, 15), (14, 15)):
            pen.r(xy[0], xy[1], 2, 2, band)
        pen.ell(7, 9, 12, 14, (0, 0, 0, 0))
        pen.ell(5, 6, 9, 9, light(band, 0.4))
        pen.p(14, 14, dark(band, 0.6))
        return pen.done()
    thick = m.get('thick', 2)
    pen.ell(3, 6, 16, 18, band)
    pen.ell(3 + thick, 6 + thick, 16 - thick, 18 - thick, (0, 0, 0, 0))
    pen.p(5, 9, light(band, 0.6))
    pen.p(4, 11, light(band, 0.5))
    pen.p(14, 15, dark(band, 0.65))
    if m.get('stripe'):
        pen.p(3, 12, m['stripe'])
        pen.p(16, 12, m['stripe'])
        pen.p(9, 17, m['stripe'])
        pen.p(10, 17, m['stripe'])
    g = m.get('gem')
    if g:
        pen.r(8, 6, 4, 1, band)
        pen.poly([(7, 3), (12, 3), (13, 5), (10, 8), (9, 8), (6, 5)], g)
        pen.r(8, 3, 2, 2, light(g, 0.6))
        pen.p(11, 6, dark(g, 0.6))
    return pen.done()


def earring(m):
    pen = Pen()
    metal = m.get('metal', SILVER)
    # 고리
    pen.ell(6, 0, 13, 7, metal)
    pen.ell(8, 2, 11, 5, (0, 0, 0, 0))
    pen.r(9, 7, 2, 2, metal)
    kind = m['kind']
    c = m.get('col', C('e03040'))
    if kind == 'drop':
        pen.poly([(10, 8), (14, 14), (12, 18), (8, 18), (6, 14)], c)
        pen.p(8, 12, light(c, 0.6))
        pen.p(8, 13, light(c, 0.4))
    elif kind == 'clover':
        for ox, oy in ((-3, 0), (3, 0), (0, -3), (0, 3)):
            pen.ell(8 + ox, 11 + oy, 11 + ox, 14 + oy, c)
        pen.p(9, 11, light(c, 0.5))
        pen.line((10, 15), (12, 18), dark(c, 0.6))
    elif kind == 'heart':
        pen.ell(5, 9, 10, 14, c)
        pen.ell(9, 9, 14, 14, c)
        pen.poly([(5, 12), (14, 12), (10, 18), (9, 18)], c)
        pen.p(7, 10, light(c, 0.6))
    elif kind == 'skull':
        pen.ell(5, 8, 14, 16, BONE)
        pen.r(7, 15, 5, 3, BONE)
        pen.r(7, 11, 2, 2, C('1a1420'))
        pen.r(11, 11, 2, 2, C('1a1420'))
        pen.p(8, 17, dark(BONE, 0.6))
        pen.p(10, 17, dark(BONE, 0.6))
        pen.p(6, 9, C('80ffc0'))
    elif kind == 'feather':
        pen.poly([(10, 8), (14, 11), (13, 16), (9, 19), (7, 14)], c)
        pen.poly([(10, 10), (12, 12), (11, 15), (9, 16)], C('ffe070'))
        pen.line((10, 9), (8, 19), C('fff0c0'))
    elif kind == 'lantern':
        # 손 등불: 쇠 지붕, 불빛 든 유리, 쇠 받침 (어두운 방의 불빛 반경)
        frame = m.get('frame', C('4a3e40'))
        pen.r(7, 8, 6, 1, light(frame, 0.3))
        pen.r(6, 9, 8, 1, frame)
        pen.r(6, 10, 8, 7, frame)
        pen.r(7, 10, 6, 7, dark(c, 0.55))
        pen.r(8, 11, 4, 5, c)
        pen.r(9, 12, 2, 3, light(c, 0.55))
        pen.p(9, 13, C('ffffff'))
        pen.r(7, 13, 6, 1, frame)
        pen.r(6, 17, 8, 1, frame)
        pen.r(8, 18, 4, 1, dark(frame, 0.6))
    return pen.done()


RINGS = {
    'power_band': dict(band=C('a07040'), thick=3, stripe=C('d03030')),
    'iron_ring': dict(band=IRON, thick=3),
    'mana_ring': dict(band=SILVER, gem=C('4080ff')),
    'clock_gear': dict(band=C('c89040'), gear=True),
    'scholar_ring': dict(band=GOLD, gem=C('40c070')),
    'ruby_ring': dict(band=GOLD, gem=C('e02838')),
    'mind_ring': dict(band=SILVER, gem=C('b060f0')),
    'lightning_orb': dict(band=GOLD_D, orb=C('e8d030'), mark='bolt'),
    'flame_orb': dict(band=C('6a3a2a'), orb=C('e85a20'), mark='flame'),
    'frost_orb': dict(band=C('6a7a90'), orb=C('50b8f0'), mark='frost'),
}
EARRINGS = {
    'lucky_charm': dict(kind='clover', col=C('50c050'), metal=GOLD),
    'vital_pendant': dict(kind='heart', col=C('e03040'), metal=GOLD),
    'silver_earring': dict(kind='drop', col=C('a0d8ff'), metal=SILVER),
    'ruby_earring': dict(kind='drop', col=C('e02838'), metal=GOLD),
    'grave_charm': dict(kind='skull', metal=C('7a8a80')),
    'phoenix_charm': dict(kind='feather', col=C('f06020'), metal=GOLD),
    'old_lantern': dict(kind='lantern', col=C('f0a030'), metal=IRON, frame=C('4a3e40')),
    'sunstone_lantern': dict(kind='lantern', col=C('ffe070'), metal=GOLD, frame=C('8a6a2a')),
}


# ------------------------------------------------------------------ 소모품 (물약)
def flask(m):
    pen = Pen()
    liq = m['liq']
    glass = C('c8dce8', 200)
    shape = m.get('shape', 'round')
    if shape == 'round':
        pen.ell(3, 6, 16, 19, glass)
        pen.ell(4, 9, 15, 18, liq)
        pen.r(4, 9, 12, 2, light(liq, 0.25))
        pen.r(8, 2, 4, 5, glass)
        cork = (7, 0, 6, 3)
    elif shape == 'tall':
        pen.r(6, 4, 8, 15, glass)
        pen.r(7, 8, 6, 10, liq)
        pen.r(7, 8, 6, 1, light(liq, 0.3))
        cork = (6, 1, 8, 3)
    else:   # 'ornate' 영약: 금 장식 병
        pen.poly([(10, 4), (16, 10), (14, 18), (6, 18), (4, 10)], glass)
        pen.poly([(10, 7), (14, 11), (13, 17), (7, 17), (6, 11)], liq)
        pen.r(8, 1, 4, 4, GOLD)
        pen.line((4, 10), (6, 18), GOLD)
        pen.line((16, 10), (14, 18), GOLD)
        pen.r(6, 18, 9, 1, GOLD_D)
        pen.p(2, 7, C('fff0a0'))
        pen.p(17, 6, C('fff0a0'))
        cork = None
    if cork:
        pen.r(cork[0], cork[1], cork[2], cork[3], C('8a5a34'))
        pen.r(cork[0], cork[1], cork[2], 1, C('b07a48'))
    if m.get('band'):
        pen.r(4 if shape == 'round' else 6, 12 if shape == 'round' else 11, 12 if shape == 'round' else 8, 1, m['band'])
    pen.r(6 if shape == 'round' else 7, 10, 1, 3, (255, 255, 255, 220))
    pen.p(11, 14, light(liq, 0.5))
    return pen.done()


CONSUMABLES = {
    'potion': dict(liq=C('d82838')),
    'hi_potion': dict(liq=C('f04060'), band=GOLD),
    'ether': dict(liq=C('3870e8')),
    'antidote': dict(liq=C('58c838'), shape='tall'),
    'elixir': dict(liq=C('f0c030'), shape='ornate'),
    # 2026-12-16 물약 종류 늘리기
    'mega_potion': dict(liq=C('b8202e'), band=GOLD, shape='ornate'),
    'hi_ether': dict(liq=C('6a50e0'), band=GOLD),
    'panacea': dict(liq=C('d8eef2'), shape='tall', band=GOLD),
    'might': dict(liq=C('f07a2a'), shape='tall'),
    'ironskin': dict(liq=C('8aa8c8'), shape='tall', band=C('4a5868')),
    'haste': dict(liq=C('40c8d8'), shape='tall', band=C('e8f0a0')),
    'party_heal': dict(liq=C('f06ab0'), band=C('fff0a0')),
    'return_scroll': dict(kind='scroll'),
}


# 귀환 두루마리: 양 끝이 말린 양피지에 푸른 고리 룬
def scroll_icon(m):
    pen = Pen()
    paper, paper_d = C('eadbb6'), C('b8a070')
    roll, roll_d = C('a0703c'), C('5a3a22')
    rune = C('4a90e0')
    pen.r(5, 5, 10, 10, paper)
    pen.r(5, 13, 10, 2, paper_d)
    for x0 in (2, 15):
        pen.r(x0, 3, 3, 14, roll)
        pen.r(x0, 3, 1, 14, light(roll, 0.3))
        pen.r(x0 + 2, 3, 1, 14, roll_d)
    for (x, y) in [(9, 7), (10, 7), (8, 8), (11, 8), (8, 9), (11, 9), (9, 10), (10, 10)]:
        pen.p(x, y, rune)
    pen.p(9, 8, light(rune, 0.5))
    pen.p(10, 9, light(rune, 0.3))
    pen.r(6, 12, 8, 1, C('9a8a6a'))
    return pen.done()


# ------------------------------------------------------------------ 서브웨폰
def sub_dagger():
    return w_dagger(dict(blade=SILVER, guard=GOLD))


def sub_axe():
    return w_axe(dict(blade=STEEL, double=True))


def sub_holy_water():
    pen = Pen()
    glass = C('c8dce8', 200)
    pen.ell(3, 6, 16, 19, glass)
    pen.ell(4, 9, 15, 18, C('5080f0'))
    pen.r(8, 2, 4, 5, glass)
    pen.r(7, 0, 6, 3, C('8a5a34'))
    pen.r(9, 10, 2, 7, C('f0f4ff'))
    pen.r(7, 12, 6, 2, C('f0f4ff'))
    pen.r(6, 10, 1, 3, (255, 255, 255, 220))
    return pen.done()


def sub_cross():
    pen = Pen()
    pen.r(8, 1, 4, 18, GOLD)
    pen.r(2, 6, 16, 4, GOLD)
    pen.r(8, 1, 1, 18, C('fff0a0'))
    pen.r(2, 6, 16, 1, C('fff0a0'))
    pen.r(11, 1, 1, 18, GOLD_D)
    pen.r(2, 9, 16, 1, GOLD_D)
    pen.r(9, 7, 2, 2, C('e03040'))
    return pen.done()


def sub_shield():
    # 날아가는 방패: 둥근 강철 방패, 금 테두리와 가운데 돌기
    pen = Pen()
    pen.ell(1, 1, 18, 18, GOLD_D)
    pen.ell(2, 2, 17, 17, GOLD)
    pen.ell(3, 3, 16, 16, C('6c7488'))
    pen.ell(3, 3, 15, 15, STEEL)
    pen.ell(5, 5, 10, 10, SILVER)
    pen.poly([(9, 4), (14, 9), (9, 14), (4, 9)], C('9aa3b6'))
    pen.ell(7, 7, 12, 12, GOLD_D)
    pen.ell(7, 7, 11, 11, GOLD)
    pen.p(8, 8, C('fff0a0'))
    return pen.done()


def sub_tome():
    # 번개 책: 보랏빛 가죽 표지, 금 책등, 노란 번개 무늬
    pen = Pen()
    pen.r(4, 1, 13, 18, C('2a1640'))
    pen.r(5, 1, 12, 17, C('54307a'))
    pen.r(6, 2, 10, 15, C('6e44a0'))
    pen.r(3, 1, 3, 18, GOLD_D)
    pen.r(3, 1, 1, 18, GOLD)
    pen.r(6, 17, 11, 2, C('f0e8d0'))
    pen.poly([(12, 3), (8, 10), (11, 10), (9, 16), (14, 8), (11, 8)], C('ffe060'))
    pen.p(12, 4, C('ffffff'))
    return pen.done()


def sub_stopwatch():
    # 시간 멈추는 시계: 금빛 회중시계, 흰 문자판과 바늘
    pen = Pen()
    pen.r(8, 0, 4, 3, GOLD)
    pen.r(9, 0, 2, 1, C('fff0a0'))
    pen.ell(1, 2, 18, 19, GOLD_D)
    pen.ell(2, 3, 17, 18, GOLD)
    pen.ell(4, 5, 15, 16, C('f4efe0'))
    pen.p(9, 6, C('403020'))
    pen.p(14, 10, C('403020'))
    pen.p(9, 15, C('403020'))
    pen.p(5, 10, C('403020'))
    pen.line((9, 10), (9, 7), C('2a2018'))
    pen.line((9, 10), (12, 10), C('2a2018'))
    pen.p(9, 10, C('c03030'))
    pen.p(4, 6, C('ffffff'))
    return pen.done()


SUBS = {'dagger': sub_dagger, 'axe': sub_axe, 'holy_water': sub_holy_water, 'cross': sub_cross,
        'shield': sub_shield, 'tome': sub_tome, 'stopwatch': sub_stopwatch}


# ------------------------------------------------------------------ 하트 (HUD용, 크리스탈)
# 바닥에 떨어진 하트(assets/fx/heart, pixelfx pickups/crystal-heart)와 같은 깎은 루비 무늬
HEART_MASK = [
    "...#####..#####...",
    "..##############..",
    ".################.",
    ".################.",
    "##################",
    "##################",
    ".################.",
    ".################.",
    ".################.",
    "..##############..",
    "..##############..",
    "...############...",
    "....##########....",
    ".....########.....",
    ".......####.......",
    "........##........",
]
HEART_PAL = [C('4a0a1e'), C('86102e'), C('c81e44'), C('f04a68'), C('ff8aa0'), C('ffd0da'), C('ffffff')]


def crystal_heart():
    import math
    pen = Pen()
    ox, oy = 1, 2
    tx, ty = 7.0, 5.5   # 윗면(테이블) 가운데: 왼쪽 위로 치우침
    nf = 7
    shade = [0.86, 0.6, 0.4, 0.55, 0.32, 0.5, 0.74]   # 위에서 시계 방향, 밝고 어두운 면이 번갈아
    rows = HEART_MASK
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != '#':
                continue
            edge = any(not (0 <= y + dy < len(rows) and 0 <= x + dx < len(row) and rows[y + dy][x + dx] == '#')
                       for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            lx, ly = x + 0.5 - tx, y + 0.5 - ty
            if abs(lx) + abs(ly) * 1.2 < 3.2:
                lv = 0.78
            elif edge:
                lv = 0.18
            else:
                a = math.atan2(ly, lx) + math.pi / 2
                lv = shade[int(((a / (2 * math.pi)) % 1.0) * nf) % nf]
            c = HEART_PAL[0 if lv <= 0.15 else 1 if lv <= 0.3 else 2 if lv <= 0.48 else 3 if lv <= 0.66 else 4 if lv <= 0.82 else 5]
            pen.p(ox + x, oy + y, c)
    pen.p(ox + 4, oy + 3, HEART_PAL[6])   # 어깨의 반짝임
    pen.p(ox + 5, oy + 2, HEART_PAL[5])
    return pen.done()


# ------------------------------------------------------------------ 구역 한정 상품 (player.gd ITEMS 의 shop_zone)
def _armor_icon(slot, mat, pal):
    return ARMOR_FN[slot](mat, pal)


SHOP_ITEMS = {
    # 1 성 입구
    'gatekeeper_sword': lambda: w_sword(dict(blade=C('b8bcc4'), guard=C('6a2a8a'), grip=C('3a2a4a'), pommel=C('a060d0'), fuller=C('8a8e98'))),
    'watchman_helm': lambda: _armor_icon('helmet', 'mail', dict(main=C('9aa0aa'), trim=C('6a2a8a'))),
    'lantern_charm': lambda: earring(dict(kind='drop', col=C('ffb040'), metal=C('8a6a3a'))),
    # 2 대연회장
    'feast_knife': lambda: w_dagger(dict(blade=SILVER, guard=GOLD, grip=C('8a1e2a'), pommel=C('e03040'))),
    'ballroom_robe': lambda: _armor_icon('armor', 'cloth', dict(main=C('8a1e3a'), trim=GOLD, gem=C('ffd0e0'))),
    'waltz_ring': lambda: ring(dict(band=C('e0c0d0'), gem=C('ff70b0'))),
    # 3 지하 묘지
    'grave_shovel': lambda: w_mace(dict(head=C('6a7a6a'), kind='hammer', haft=C('4a3a2a'))),
    'bone_mail': lambda: _armor_icon('armor', 'mail', dict(main=BONE, trim=C('5a6a4a'), gem=C('60ff90'))),
    'ghostlight_wand': lambda: w_wand(dict(gem=C('70ffc0'), rod=C('d8d0b8'), cap=C('5a6a5a'), rune=True)),
    'saint_rosary': lambda: sparkle(ring(dict(band=C('f0e0b0'), gem=C('fff6d0'))), C('fffbe8'), [(4, 4), (16, 5)]),
    # 4 시계탑
    'clockwork_axe': lambda: w_axe(dict(blade=C('d0a050'), band=C('8a5a2a'), haft=C('5a4a3a'))),
    'pendulum_shield': lambda: shield(dict(face=C('b08840'), rim=C('6a4a2a'), boss=True)),
    'chrono_earring': lambda: earring(dict(kind='drop', col=C('70e0ff'), metal=C('c89040'))),
    # 5 대도서관
    'sage_staff': lambda: w_staff(dict(gem=C('60a0ff'), top='arcane', haft=C('5a3a6a'))),
    'scholar_cowl': lambda: _armor_icon('helmet', 'cloth', dict(main=C('2a3a6a'), trim=C('d8c890'), gem=C('80c0ff'))),
    'ink_dagger': lambda: w_dagger(dict(blade=C('2a2a3a'), guard=C('6a5a8a'), grip=C('1a1420'), drip=C('4060ff'), pommel=C('4060ff'))),
    # 6 감옥
    'jailer_flail': lambda: w_mace(dict(head=C('6a6a72'), kind='star', haft=C('3a3a40'))),
    'shackle_gauntlets': lambda: _armor_icon('gloves', 'plate', dict(main=C('6a6e78'), trim=C('a06030'))),
    'iron_maiden_ring': lambda: ring(dict(band=C('5a5e68'), thick=3, stripe=C('a02020'))),
    # 7 성벽
    'rampart_greatsword': lambda: w_greatsword(dict(blade=C('d8e4f0'), guard=C('4a6aa0'), grip=C('2a3a5a'), glow=C('a0d0ff'), fuller=C('8aa0c0'), pommel=C('a0d0ff'))),
    'stormguard_boots': lambda: _armor_icon('boots', 'mail', dict(main=C('8aa0c0'), trim=C('3a5a9a'), gem=C('e0f060'))),
    'storm_orb': lambda: ring(dict(band=C('4a5a7a'), orb=C('7a90ff'), mark='bolt')),
    # 8 옥좌로 가는 길
    'crown_scepter': lambda: w_wand(dict(gem=C('ffd040'), rod=GOLD_D, cap=C('8a1e2a'), rune=True)),
    'usurper_plate': lambda: _armor_icon('armor', 'plate', dict(main=C('2a2030'), trim=GOLD, gem=C('d02040'))),
    'kings_signet': lambda: ring(dict(band=GOLD, gem=C('8a20c0'), thick=3)),
}


# ------------------------------------------------------------------ 후반 전리품 (player.gd ITEMS 의 zone_min)
def sparkle(img, col, pts):
    # 전설 장비: 그림 둘레에 반짝이는 점 몇 개 (빈칸에만)
    px = img.load()
    for x, y in pts:
        if 0 <= x < S and 0 <= y < S and px[x, y][3] == 0:
            px[x, y] = col
    return img


VOID = C('9a5aff')
SUN = C('ffd060')
LATE_ITEMS = {
    # 7구역부터: 4단계 무기와 방패, 반지
    'abyssal_saber': lambda: w_sword(dict(blade=C('6a5a8a'), guard=C('2a1a40'), grip=C('1a1020'), glow=VOID, fuller=C('3a2a5a'), pommel=VOID, len=11)),
    'nightfall_greatsword': lambda: w_greatsword(dict(blade=C('3a3a5a'), guard=C('8a50d0'), grip=C('1a1020'), glow=C('7080ff'), fuller=C('1e1e3a'), pommel=C('7080ff'), len=12)),
    'executioner_axe': lambda: w_axe(dict(blade=C('5a5260'), double=True, band=C('a02030'), haft=C('2a1a1e'))),
    'abyssal_flail': lambda: w_mace(dict(head=C('4a3a6a'), kind='star', haft=C('2a2030'))),
    'nightfang': lambda: w_dagger(dict(blade=C('3a2a4a'), guard=C('8a50d0'), grip=C('1a1020'), drip=C('c060ff'), pommel=VOID)),
    'void_staff': lambda: w_staff(dict(gem=C('a060ff'), top='crystal', haft=C('2a1e3a'))),
    'lich_wand': lambda: w_wand(dict(gem=C('80ffe0'), rod=BONE, cap=C('3a4a3a'), rune=True)),
    'abyssal_shield': lambda: shield(dict(face=C('2a2436'), rim=C('8a50d0'), cross=C('c070ff'))),
    'blood_moon_ring': lambda: ring(dict(band=C('4a1a22'), gem=C('ff3040'), thick=3)),
    'abyss_ring': lambda: ring(dict(band=C('2a1e3a'), orb=C('a060ff'))),
    # 8구역부터: 전설 장비 (금빛 반짝임)
    'sunbreaker': lambda: sparkle(w_sword(dict(blade=C('fff0c0'), guard=GOLD, grip=C('8a1e1e'), glow=C('ff9030'), fuller=SUN, pommel=C('ff6020'), gem=C('ff6020'), len=11, gw=3)),
                                  SUN, [(17, 1), (19, 4), (2, 8), (13, 15)]),
    'titan_cleaver': lambda: sparkle(w_greatsword(dict(blade=C('c8ccd6'), guard=C('a02a20'), grip=C('3a1a1a'), glow=C('ff7030'), fuller=C('ff9030'), pommel=SUN, len=12)),
                                     SUN, [(18, 1), (1, 7), (14, 16)]),
    'judgement_hammer': lambda: sparkle(w_mace(dict(head=C('f0e0a8'), kind='hammer', haft=C('6a4a2a'))), SUN, [(19, 1), (6, 3), (18, 11)]),
    'eclipse_fang': lambda: sparkle(w_dagger(dict(blade=C('1e1a28'), guard=GOLD, grip=C('3a1020'), drip=C('ff9030'), pommel=C('ff6020'))),
                                    SUN, [(17, 2), (11, 3), (16, 10)]),
    'starfall_staff': lambda: sparkle(w_staff(dict(gem=C('fff0a0'), top='arcane', haft=C('2a3a6a'))), SUN, [(11, 0), (19, 9), (9, 5)]),
    'eclipse_aegis': lambda: sparkle(shield(dict(face=C('1e1a28'), rim=GOLD, boss=True, cross=C('ff9030'))), SUN, [(1, 1), (18, 1), (18, 13)]),
    'eclipse_earring': lambda: sparkle(earring(dict(kind='drop', col=C('ff9030'), metal=GOLD)), SUN, [(4, 4), (16, 6), (15, 16)]),
    'starlight_earring': lambda: sparkle(earring(dict(kind='drop', col=C('a0e0ff'), metal=C('fff0c0'))), C('ffffff'), [(4, 4), (16, 6), (15, 16)]),
}


# ------------------------------------------------------------------ 몬스터 고유 전리품 (player.gd ITEMS 의 monster)
MONSTER_ITEMS = {
    'gate_badge': lambda: earring(dict(kind='drop', col=C('c03040'), metal=C('6a6a72'))),
    'fletcher_gloves': lambda: _armor_icon('gloves', 'leather', dict(main=C('4a7a3a'), trim=C('8a6a3a'))),
    'raider_saber': lambda: w_sword(dict(blade=C('c8ccd6'), guard=C('8a2a40'), grip=C('3a1a22'), pommel=C('c03050'), len=10)),
    'thief_hood': lambda: _armor_icon('helmet', 'leather', dict(main=C('5a1e34'), trim=C('2a1a22'), gem=C('e8c050'))),
    'bloody_stiletto': lambda: w_dagger(dict(blade=C('d0d4dc'), guard=C('6a1a22'), grip=C('3a1a1a'), drip=C('d02030'))),
    'bone_buckler': lambda: shield(dict(face=BONE, rim=C('8a8270'), boss=True)),
    'ghoul_claws': lambda: _armor_icon('gloves', 'leather', dict(main=C('5a7a4a'), trim=C('d8d0b0'), gem=C('a0ff60'))),
    'femur_club': lambda: w_mace(dict(head=BONE, haft=C('c8bea0'))),
    'cog_ring': lambda: ring(dict(band=C('a08040'), gear=True)),
    'sentinel_plate': lambda: _armor_icon('armor', 'plate', dict(main=C('8a7a4a'), trim=C('5a5030'), gem=C('ff8030'))),
    'turret_lens': lambda: earring(dict(kind='drop', col=C('ffb030'), metal=C('a08040'))),
    'runed_saber': lambda: w_sword(dict(blade=C('7a8ae8'), guard=C('3a4aa0'), glow=C('b0c0ff'), pommel=C('6080ff'), fuller=C('4a5ac0'))),
    'acolyte_cowl': lambda: _armor_icon('helmet', 'cloth', dict(main=C('5a2e7a'), trim=C('c8a0e0'))),
    'grimoire_wand': lambda: w_wand(dict(gem=C('a0e0ff'), rod=C('3a2a5a'), cap=C('8a50d0'), rune=True)),
    'warden_shield': lambda: shield(dict(face=C('3a5a7a'), rim=C('2a3440'), tower=True, emblem=C('c8a040'))),
    'broken_shackle': lambda: ring(dict(band=C('6a6a72'), thick=3, stripe=C('8a5a30'))),
    'marksman_boots': lambda: _armor_icon('boots', 'leather', dict(main=C('3a5a6a'), trim=C('8a6a3a'))),
    'gargoyle_hide': lambda: _armor_icon('armor', 'mail', dict(main=C('6a7272'), trim=C('3a4040'), gem=C('ff4030'))),
    'imp_horn': lambda: earring(dict(kind='feather', col=C('d04020'), metal=C('5a2a1a'))),
    'drakefire_orb': lambda: ring(dict(band=C('7a2a1a'), orb=C('ff6020'), mark='flame')),
    'shade_shroud': lambda: _armor_icon('armor', 'cloth', dict(main=C('2a2040'), trim=C('8ab0ff'), gem=C('c0e0ff'))),
    'bulwark_shield': lambda: shield(dict(face=C('6a5440'), rim=C('3a3028'), tower=True, emblem=C('a0a6b2'))),
    'batwing_boots': lambda: _armor_icon('boots', 'leather', dict(main=C('3a2a46'), trim=C('8a6aa0'))),
    'spectral_veil': lambda: _armor_icon('helmet', 'cloth', dict(main=C('6ab0c0'), trim=C('d0f0ff'), gem=C('ffffff'))),
    'dread_greatsword': lambda: w_greatsword(dict(blade=C('2a2236'), guard=C('6a1a2a'), grip=C('1a1020'), glow=C('ff5030'), fuller=C('8a2020'), pommel=C('ff5030'), len=12)),
    'harpy_talons': lambda: _armor_icon('gloves', 'leather', dict(main=C('5a5c74'), trim=C('c8a040'), gem=C('ffe060'))),
    # 폭풍의 여왕(7구역 곁가지 보스)이 떨어뜨리는 귀걸이
    'undertaker_bell': lambda: sparkle(earring(dict(kind='skull', metal=C('8a6ab0'))), C('d8b8ff'), [(4, 5), (16, 15)]),
    'tempest_plume': lambda: sparkle(earring(dict(kind='feather', col=C('6a9ae0'), metal=C('f0d060'))), C('c0f4ff'), [(4, 4), (16, 6), (15, 16)]),
    # 혼돈의 목소리(숨겨진 진보스)가 떨어뜨리는 전설 반지
    'chaos_heart': lambda: sparkle(ring(dict(band=C('3a0a2e'), orb=C('ff4a9a'), thick=3)), C('ffd0e8'), [(3, 3), (17, 4), (16, 15)]),
}


# ------------------------------------------------------------------ 대장간 재료 (player.gd MATERIALS, mat_<번호>.png)
def m_iron_scrap():
    pen = Pen()
    pen.poly([(2, 12), (8, 9), (10, 14), (5, 17)], IRON)
    pen.poly([(9, 6), (15, 4), (17, 10), (11, 11)], STEEL)
    pen.poly([(11, 13), (17, 13), (15, 18), (10, 17)], RUST)
    pen.line((9, 6), (15, 4), SILVER)
    pen.p(3, 12, SILVER)
    pen.p(12, 14, C('c88a50'))
    return pen.done()


def m_bone_shard():
    pen = Pen()
    pen.diag(4, 15, 11, BONE, width=3, hi=C('fff8e0'), lo=C('b0a68c'))
    for cx, cy in ((3, 15), (5, 17), (15, 3), (17, 5)):
        pen.ell(cx - 2, cy - 2, cx + 1, cy + 1, BONE)
    pen.p(15, 3, C('fff8e0'))
    return pen.done()


def m_cog_spring():
    import math
    pen = Pen()
    br = C('c8963a')
    for i in range(8):
        a = i * math.pi / 4
        x, y = 10 + math.cos(a) * 7.5, 10 + math.sin(a) * 7.5
        pen.r(int(round(x)) - 1, int(round(y)) - 1, 3, 3, br)
    pen.ell(4, 4, 16, 16, br)
    pen.ell(5, 5, 14, 14, light(br, 0.2))
    pen.ell(8, 8, 12, 12, C('3a2a18'))
    pen.p(6, 7, C('ffe0a0'))
    pen.p(7, 6, C('ffe0a0'))
    return pen.done()


def m_arcane_dust():
    pen = Pen()
    vi = C('8a50d0')
    pen.ell(2, 11, 18, 19, dark(vi, 0.3))
    pen.ell(4, 9, 16, 17, vi)
    pen.ell(7, 8, 13, 13, light(vi, 0.3))
    for x, y in ((10, 3), (5, 6), (15, 6), (9, 10), (12, 12)):
        pen.p(x, y, C('f0e0ff'))
    pen.p(10, 2, C('c0a0ff'))
    pen.p(10, 4, C('c0a0ff'))
    pen.p(9, 3, C('c0a0ff'))
    pen.p(11, 3, C('c0a0ff'))
    return pen.done()


def m_steel():
    pen = Pen()
    pen.poly([(2, 15), (5, 9), (17, 9), (18, 15)], C('7a8aa0'))
    pen.poly([(5, 9), (7, 6), (15, 6), (17, 9)], C('d8e4f0'))
    pen.r(3, 15, 15, 2, C('4a5668'))
    pen.line((7, 6), (15, 6), C('ffffff'))
    pen.p(9, 12, C('a8b8cc'))
    pen.p(10, 12, C('a8b8cc'))
    return pen.done()


def m_dragon_scale():
    pen = Pen()
    rd = C('d84020')
    pen.poly([(10, 2), (17, 9), (14, 17), (6, 17), (3, 9)], dark(rd, 0.25))
    pen.poly([(10, 3), (15, 9), (12, 15), (8, 15), (5, 9)], rd)
    pen.poly([(10, 4), (12, 8), (10, 13), (8, 8)], C('ff9040'))
    pen.line((10, 5), (10, 12), C('ffd070'))
    pen.p(6, 8, C('ffb060'))
    return pen.done()


def m_shadow_essence():
    pen = Pen()
    vi = C('6a40c0')
    pen.poly([(10, 1), (14, 7), (15, 12), (12, 18), (8, 18), (5, 12), (7, 6)], dark(vi, 0.35))
    pen.poly([(10, 4), (13, 9), (13, 13), (11, 16), (9, 16), (7, 13), (8, 8)], vi)
    pen.ell(8, 10, 12, 15, C('b090ff'))
    pen.ell(9, 11, 11, 13, C('f0e8ff'))
    pen.p(14, 3, C('b090ff'))
    pen.p(4, 6, C('b090ff'))
    return pen.done()


MATERIAL_ITEMS = {
    'iron_scrap': m_iron_scrap, 'bone_shard': m_bone_shard, 'cog_spring': m_cog_spring, 'arcane_dust': m_arcane_dust,
    'steel': m_steel, 'dragon_scale': m_dragon_scale, 'shadow_essence': m_shadow_essence,
}


# ------------------------------------------------------------------ 모두 만들기
def all_icons():
    out = {}
    for k, (fn, m) in WEAPONS.items():
        out[k] = fn(m)
    for k, m in SHIELDS.items():
        out[k] = shield(m)
    for mat, tiers in MAT.items():
        for t, pal in enumerate(tiers):
            for slot, fn in ARMOR_FN.items():
                out['%s%d_%s' % (mat, t + 1, slot)] = fn(mat, pal)
    for k, (mat, pal) in NAMED_ARMOR.items():
        out[k] = a_armor(mat, pal)
    for k, m in RINGS.items():
        out[k] = ring(m)
    for k, m in EARRINGS.items():
        out[k] = earring(m)
    for k, m in CONSUMABLES.items():
        out['use_' + k] = scroll_icon(m) if m.get('kind') == 'scroll' else flask(m)
    for k, fn in SUBS.items():
        out['sub_' + k] = fn()
    out['heart'] = crystal_heart()
    for k, fn in SHOP_ITEMS.items():
        out[k] = fn()
    for k, fn in LATE_ITEMS.items():
        out[k] = fn()
    for k, fn in MONSTER_ITEMS.items():
        out[k] = fn()
    for k, fn in MATERIAL_ITEMS.items():
        out['mat_' + k] = fn()
    return out


def preview(icons, path, scale=4, cols=12):
    names = list(icons.keys())
    rows = (len(names) + cols - 1) // cols
    cell = S * scale + 8
    img = Image.new('RGBA', (cols * cell + 8, rows * cell + 8), (22, 18, 30, 255))
    for i, n in enumerate(names):
        x = 8 + (i % cols) * cell
        y = 8 + (i // cols) * cell
        ImageDraw.Draw(img).rectangle([x - 2, y - 2, x + S * scale + 1, y + S * scale + 1], fill=(34, 28, 46, 255))
        big = icons[n].resize((S * scale, S * scale), Image.NEAREST)
        img.alpha_composite(big, (x, y))
    img.save(path)


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else 'assets/items'
    os.makedirs(out, exist_ok=True)
    icons = all_icons()
    for k, im in icons.items():
        im.save(os.path.join(out, k + '.png'))
    if len(sys.argv) > 2:
        preview(icons, sys.argv[2])
    print('ok', len(icons))
