# Shadow Castle 캐릭터 도트 스프라이트 생성기 (외부 그림 없이 코드로 그린다)
# 사용법: python3 tools/make_sprites.py assets/sprites
# 프레임 48x48, 오른쪽을 보는 그림. 게임에서는 2배로 키우고 왼쪽은 좌우 반전.
# 플레이어 시트: 6열 x 7행 (idle4, run6, jump2, attack4, hurt2, dodge4, shoot2)
# 적 시트:      4열 x 4행 (walk4, windup2, attack2, hurt1)
import math, os, sys
from PIL import Image, ImageDraw

F = 48
OUTLINE = (18, 12, 22, 255)


def C(h, a=255):
    h = h.lstrip('#')
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def dark(c, k=0.7):
    return (int(c[0] * k), int(c[1] * k), int(c[2] * k), c[3])


def light(c, k=0.35):
    return tuple(int(v + (255 - v) * k) for v in c[:3]) + (c[3],)


def vec(ang, length):
    a = math.radians(ang)
    return (math.sin(a) * length, math.cos(a) * length)


def line(d, p0, p1, col, w=1):
    d.line([(round(p0[0]), round(p0[1])), (round(p1[0]), round(p1[1]))], fill=col, width=w)


def rect(d, x, y, w, h, col):
    if w <= 0 or h <= 0:
        return
    d.rectangle([round(x), round(y), round(x + w - 1), round(y + h - 1)], fill=col)


def poly(d, pts, col):
    d.polygon([(round(x), round(y)) for x, y in pts], fill=col)


def outline(img):
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(F):
        for x in range(F):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < F and 0 <= ny < F and src[nx, ny][3] != 0 and src[nx, ny] != OUTLINE:
                    dst[x, y] = OUTLINE
                    break
    return out


# ------------------------------------------------------------------ 몸 그리기
def humanoid(spec, pose):
    img = Image.new('RGBA', (F, F), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = spec
    g = s['ground']
    cx = 24 + pose.get('x', 0)
    bob = pose.get('bob', 0)
    crouch = pose.get('crouch', 0)
    lean = pose.get('lean', 0)
    hip_y = g - s['leg'] + bob + crouch
    sh_y = hip_y - s['torso']
    head_y = sh_y - s['head']
    tw = s['tw']
    tx = cx - tw // 2 + lean

    # 뒤쪽 팔 (어둡게)
    bsh = (tx + 1, sh_y + 2)
    bh = (bsh[0] + vec(pose.get('barm', -15), s['arm'])[0], bsh[1] + vec(pose.get('barm', -15), s['arm'])[1])
    line(d, bsh, bh, dark(s['sleeve'], 0.6), 2)
    rect(d, bh[0] - 1, bh[1] - 1, 2, 2, dark(s['hand'], 0.7))

    # 망토/목도리 (몸 뒤)
    if 'cape' in s:
        sway = pose.get('cape', 0)
        top_l = (tx, sh_y + 1)
        top_r = (tx + 3, sh_y + 1)
        bot = g - 3 + min(0, -sway // 2)
        poly(d, [top_l, top_r, (tx - 1 - sway // 2, bot), (tx - 5 - sway, bot - sway // 2)], s['cape'])
        line(d, (tx - 1, sh_y + 3), (tx - 4 - sway, bot - 1 - sway // 2), dark(s['cape'], 0.7))
    if 'scarf' in s:
        ph = pose.get('phase', 0)
        pts = [(tx + 2, sh_y)]
        for i in range(1, 5):
            wav = math.sin(ph + i * 1.3) * 1.5
            droop = max(0.6, 2.4 - pose.get('cape', 0) * 0.5)
            pts.append((tx + 2 - i * 3 - pose.get('cape', 0) // 2, sh_y + i * droop + wav))
        for i in range(len(pts) - 1):
            line(d, pts[i], pts[i + 1], s['scarf'], 3 if i < 2 else 2)

    # 다리
    legs = pose.get('legs', [(-2, 0), (2, 0)])
    for i, (dx, lift) in enumerate(legs):
        hip = (cx - 1 + (-1 if i == 0 else 1) + lean // 2, hip_y)
        foot = (cx + dx, g - 2 - lift)
        col = dark(s['legs'], 0.65) if i == 0 else s['legs']
        boot = dark(s['boots'], 0.65) if i == 0 else s['boots']
        if s.get('robe'):
            continue
        knee = ((hip[0] + foot[0]) / 2 + 1, (hip[1] + foot[1]) / 2)
        line(d, hip, knee, col, 3)
        line(d, knee, foot, col, 3)
        rect(d, foot[0] - 1, foot[1], 4, 2, boot)
        rect(d, foot[0] - 1, foot[1] - 2, 3, 2, boot)

    # 몸통
    if s.get('robe'):
        sw = pose.get('hem', 0)
        poly(d, [(tx, sh_y + 1), (tx + tw - 1, sh_y + 1), (tx + tw + 2 + sw, g - 2), (tx - 3 + sw, g - 2)], s['body'])
        line(d, (tx + tw // 2, sh_y + 3), (tx + tw // 2 + sw, g - 3), dark(s['body'], 0.75))
        rect(d, tx - 3 + sw, g - 3, tw + 6, 1, s['trim'])
        for i, (dx, lift) in enumerate(legs):
            rect(d, cx + dx - 1, g - 2 - lift // 2, 3, 2, dark(s['boots'], 0.7) if i == 0 else s['boots'])
    rect(d, tx, sh_y, tw, s['torso'] + 1, s['body'])
    rect(d, tx, sh_y, 1, s['torso'] + 1, dark(s['body'], 0.75))
    rect(d, tx + 1, sh_y, tw - 2, 1, light(s['body'], 0.25))
    if 'tabard' in s:
        rect(d, tx + tw // 2 - 1, sh_y + 2, 3, s['torso'] - 1, s['tabard'])
    rect(d, tx, hip_y - 1, tw, 1, s['belt'])
    if 'mantle' in s:
        rect(d, tx - 2, sh_y - 1, tw + 4, 3, s['mantle'])
        rect(d, tx - 2, sh_y + 1, tw + 4, 1, dark(s['mantle'], 0.7))

    # 머리
    hx = cx - 3 + lean + 1
    hy = head_y + 1
    s['head_fn'](d, s, hx, hy, pose)

    # 무기와 앞 팔
    fsh = (tx + tw - 2, sh_y + 2)
    av = vec(pose.get('arm', 20), s['arm'])
    hand = (fsh[0] + av[0], fsh[1] + av[1])
    if pose.get('weapon', True):
        s['weapon_fn'](d, s, hand, pose.get('wpn', pose.get('arm', 20) + 50), pose)
    line(d, fsh, hand, s['sleeve'], 2)
    rect(d, hand[0] - 1, hand[1] - 1, 2, 2, s['hand'])
    return outline(img)


# ------------------------------------------------------------------ 머리 모양
def head_knight(d, s, x, y, pose):
    m = s['helm']
    rect(d, x + 1, y, 5, 1, m)
    rect(d, x, y + 1, 7, 6, m)
    rect(d, x, y + 1, 1, 6, dark(m, 0.7))
    rect(d, x + 1, y, 5, 1, light(m, 0.4))
    rect(d, x + 3, y + 3, 4, 1, (20, 16, 28, 255))          # 투구 눈 틈
    rect(d, x + 4, y + 5, 1, 1, dark(m, 0.6))
    if 'plume' in s:
        rect(d, x + 1, y - 2, 3, 2, s['plume'])
        rect(d, x - 1, y - 1, 2, 2, dark(s['plume'], 0.8))
    if 'eye' in s:
        rect(d, x + 5, y + 3, 1, 1, s['eye'])


def head_horned(d, s, x, y, pose):
    rect(d, x, y + 2, 7, 6, s['skin'])
    rect(d, x + 5, y + 4, 1, 1, (30, 20, 20, 255))
    rect(d, x + 1, y + 6, 6, 2, s['beard'])
    rect(d, x - 1, y, 9, 3, s['helm'])
    rect(d, x - 1, y, 9, 1, light(s['helm'], 0.4))
    rect(d, x + 3, y + 2, 1, 2, dark(s['helm'], 0.7))       # 코 가리개
    horn = s['horn']
    poly(d, [(x - 1, y + 1), (x - 4, y - 1), (x - 4, y - 4), (x - 2, y - 1)], horn)
    poly(d, [(x + 7, y + 1), (x + 9, y - 2), (x + 9, y - 5), (x + 6, y)], horn)


def head_witch(d, s, x, y, pose):
    rect(d, x - 1, y + 2, 3, 8, s['hair'])                     # 뒤로 늘어진 머리
    rect(d, x + 1, y + 2, 6, 6, s['skin'])
    rect(d, x + 5, y + 4, 1, 1, (40, 30, 80, 255))
    rect(d, x + 1, y + 2, 2, 3, s['hair'])
    hat = s['hat']
    rect(d, x - 3, y + 1, 13, 2, hat)                          # 넓은 챙
    rect(d, x - 3, y + 2, 13, 1, dark(hat, 0.7))
    rect(d, x, y - 2, 7, 3, hat)
    rect(d, x, y - 1, 7, 1, s['trim'])
    tip = pose.get('hat_tip', 0)
    poly(d, [(x + 1, y - 2), (x + 6, y - 2), (x + 1 - tip, y - 8), (x - 2 - tip, y - 9)], hat)


def head_hood(d, s, x, y, pose):
    h = s['hood']
    rect(d, x - 1, y, 8, 8, h)
    rect(d, x - 1, y, 1, 8, dark(h, 0.7))
    rect(d, x, y - 1, 6, 1, h)
    rect(d, x + 2, y + 2, 5, 5, (24, 18, 26, 255))             # 그늘진 얼굴
    rect(d, x + 4, y + 4, 1, 1, s['eye'])
    rect(d, x + 6, y + 4, 1, 1, s['eye'])
    rect(d, x + 2, y + 6, 5, 2, s.get('mask', s.get('scarf')))  # 입 가리개


def head_skull_helm(d, s, x, y, pose):
    # 1구역 성문 병사: 검게 탄 투구, 붉은 눈
    head_knight(d, s, x, y, pose)
    rect(d, x + 3, y + 3, 4, 1, (10, 6, 10, 255))
    rect(d, x + 5, y + 3, 2, 1, s['eye'])


# ------------------------------------------------------------------ 무기
def wpn_sword(d, s, hand, ang, pose, length=11, w=2):
    v = vec(ang, length)
    tip = (hand[0] + v[0], hand[1] + v[1])
    pv = vec(ang + 90, 3)
    line(d, (hand[0] - pv[0], hand[1] - pv[1]), (hand[0] + pv[0], hand[1] + pv[1]), s.get('guard', C('c8a040')), 1)
    line(d, hand, tip, s['blade'], w)
    line(d, hand, tip, light(s['blade'], 0.6), 1)
    bv = vec(ang + 180, 2)
    line(d, hand, (hand[0] + bv[0], hand[1] + bv[1]), C('5a3a22'), 1)


def wpn_axe(d, s, hand, ang, pose):
    v = vec(ang, 13)
    tip = (hand[0] + v[0], hand[1] + v[1])
    bv = vec(ang + 180, 3)
    line(d, (hand[0] + bv[0], hand[1] + bv[1]), tip, C('6a4426'), 2)
    # 도끼날: 자루 끝에서 앞쪽으로 반달
    side = vec(ang + 90, 1)
    for k in range(5):
        p = (tip[0] - vec(ang, k)[0], tip[1] - vec(ang, k)[1])
        wdt = 5 - abs(k - 2)
        q = (p[0] + side[0] * wdt, p[1] + side[1] * wdt)
        line(d, p, q, s['blade'], 1)
    line(d, (tip[0] + side[0] * 4, tip[1] + side[1] * 4), (tip[0] - vec(ang, 4)[0] + side[0] * 4, tip[1] - vec(ang, 4)[1] + side[1] * 4), light(s['blade'], 0.6), 1)


def wpn_staff(d, s, hand, ang, pose):
    v = vec(ang, 12)
    bv = vec(ang + 180, 6)
    tip = (hand[0] + v[0], hand[1] + v[1])
    line(d, (hand[0] + bv[0], hand[1] + bv[1]), tip, C('6b4a2c'), 2)
    glow = s['gem']
    rect(d, tip[0] - 2, tip[1] - 2, 4, 4, glow)
    rect(d, tip[0] - 1, tip[1] - 1, 2, 2, light(glow, 0.7))
    if pose.get('glow'):
        for ox, oy in ((-3, 0), (3, 0), (0, -3), (0, 3)):
            rect(d, tip[0] + ox, tip[1] + oy, 1, 1, light(glow, 0.3))


def wpn_dagger(d, s, hand, ang, pose):
    wpn_sword(d, s, hand, ang, pose, length=6, w=1)


def wpn_bow(d, s, hand, ang, pose):
    # 활은 손 앞에 세로로 든다. ang 은 겨누는 방향
    up = vec(ang - 90, 1)
    fw = vec(ang, 1)
    top = (hand[0] + up[0] * -6, hand[1] + up[1] * -6)
    bot = (hand[0] + up[0] * 6, hand[1] + up[1] * 6)
    mid = (hand[0] + fw[0] * 2, hand[1] + fw[1] * 2)
    wood = C('7a5230')
    line(d, top, mid, wood, 1)
    line(d, mid, bot, wood, 1)
    pull = pose.get('pull', 0)
    back = (hand[0] - fw[0] * (1 + pull), hand[1] - fw[1] * (1 + pull))
    line(d, top, back, C('d8d0b8'), 1)
    line(d, back, bot, C('d8d0b8'), 1)
    if pull:
        line(d, back, (mid[0] + fw[0] * 3, mid[1] + fw[1] * 3), C('c8b080'), 1)


# ------------------------------------------------------------------ 동작(포즈) 목록
RUN = [
    dict(legs=[(-4, 1), (4, 0)], bob=0, arm=40, barm=-40, cape=3, phase=0, hem=-1),
    dict(legs=[(-2, 3), (3, 0)], bob=-1, arm=25, barm=-20, cape=4, phase=1, hem=0),
    dict(legs=[(1, 2), (0, 0)], bob=-1, arm=5, barm=5, cape=3, phase=2, hem=1),
    dict(legs=[(4, 0), (-4, 1)], bob=0, arm=-20, barm=35, cape=3, phase=3, hem=1),
    dict(legs=[(3, 0), (-2, 3)], bob=-1, arm=-5, barm=20, cape=4, phase=4, hem=0),
    dict(legs=[(0, 0), (1, 2)], bob=-1, arm=15, barm=0, cape=3, phase=5, hem=-1),
]


def player_frames(spec):
    caster = spec.get('caster', False)
    rows = []
    idle_arm = 25 if not caster else 30
    idle_wpn = 50 if not caster else 175
    rows.append([dict(bob=b, arm=idle_arm + a, wpn=idle_wpn, phase=i, cape=1 if i % 2 else 0, hem=0)
                 for i, (b, a) in enumerate([(0, 0), (0, -3), (1, -5), (1, -3)])])
    run = []
    for p in RUN:
        q = dict(p)
        q['lean'] = 1
        q['wpn'] = (q['arm'] + 60) if not caster else 175
        run.append(q)
    rows.append(run)
    rows.append([dict(legs=[(-3, 4), (2, 5)], arm=150, barm=-150, wpn=170, cape=5, hem=-1, hat_tip=-2, phase=2),
                 dict(legs=[(-4, 0), (4, 2)], arm=110, barm=-120, wpn=120, cape=-3, hem=1, hat_tip=2, phase=4)])
    if caster:
        atk = [dict(arm=150, wpn=180, barm=-30, lean=-1, glow=True), dict(arm=100, wpn=100, barm=-40, lean=1, glow=True, legs=[(-4, 0), (4, 0)]),
               dict(arm=90, wpn=90, barm=-50, lean=2, legs=[(-4, 0), (4, 0)]), dict(arm=60, wpn=120, barm=-20, lean=1)]
    else:
        atk = [dict(arm=170, wpn=200, barm=-40, lean=-1, legs=[(-3, 0), (3, 0)]),
               dict(arm=110, wpn=95, barm=-60, lean=2, legs=[(-5, 0), (5, 0)], crouch=1),
               dict(arm=50, wpn=40, barm=-70, lean=3, legs=[(-5, 0), (5, 0)], crouch=2),
               dict(arm=30, wpn=60, barm=-30, lean=1, legs=[(-4, 0), (4, 0)], crouch=1)]
    for a in atk:
        a.setdefault('cape', 2)
    rows.append(atk)
    rows.append([dict(lean=-2, arm=-30, barm=-50, wpn=60, legs=[(-4, 0), (1, 1)], cape=-2, bob=1),
                 dict(lean=-1, arm=-10, barm=-40, wpn=70, legs=[(-3, 0), (2, 0)], cape=-1)])
    rows.append('dodge')
    shoot_wpn = 175 if caster else 70
    rows.append([dict(arm=95, wpn=shoot_wpn if caster else 95, barm=-20, lean=1, glow=True, legs=[(-4, 0), (4, 0)], pull=0),
                 dict(arm=90, wpn=shoot_wpn if caster else 90, barm=-10, lean=2, glow=True, legs=[(-4, 0), (4, 0)])])
    return rows


def dodge_frames(spec):
    # 웅크린 자세를 90도씩 돌려 구르는 모습
    base = humanoid(spec, dict(crouch=8, legs=[(1, 2), (4, 1)], arm=110, barm=90, wpn=100, lean=3, weapon=False, cape=-4, hem=1))
    out = []
    pivot = (24, spec['ground'] - 9)
    for k in range(4):
        out.append(base.rotate(-90 * k, resample=Image.NEAREST, center=pivot))
    return out


def build_sheet(frames_rows, cols):
    sheet = Image.new('RGBA', (F * cols, F * len(frames_rows)), (0, 0, 0, 0))
    for r, row in enumerate(frames_rows):
        for c, im in enumerate(row):
            sheet.paste(im, (c * F, r * F))
    return sheet


def make_player(spec, path):
    rows = []
    for row in player_frames(spec):
        if row == 'dodge':
            rows.append(dodge_frames(spec))
        else:
            rows.append([humanoid(spec, p) for p in row])
    build_sheet(rows, 6).save(path)


def make_enemy(spec, path):
    walk = [dict(legs=[(-3, 1), (3, 0)], arm=30, barm=-30, phase=0),
            dict(legs=[(-1, 2), (1, 0)], arm=15, barm=-10, bob=-1, phase=1),
            dict(legs=[(3, 0), (-3, 1)], arm=-10, barm=25, phase=2),
            dict(legs=[(1, 0), (-1, 2)], arm=10, barm=5, bob=-1, phase=3)]
    for p in walk:
        p['wpn'] = spec.get('walk_wpn', p['arm'] + 60)
        if spec.get('bow'):
            p['arm'] = 60 + p['arm'] // 3
    if spec.get('bow'):
        wind = [dict(arm=90, wpn=90, barm=80, pull=3, lean=-1, legs=[(-4, 0), (3, 0)]),
                dict(arm=90, wpn=90, barm=78, pull=4, lean=-1, legs=[(-4, 0), (3, 0)])]
        atk = [dict(arm=90, wpn=90, barm=70, pull=0, lean=1, legs=[(-4, 0), (3, 0)]),
               dict(arm=85, wpn=85, barm=40, pull=0, lean=0, legs=[(-4, 0), (3, 0)])]
    else:
        wind = [dict(arm=170, wpn=190, barm=-40, lean=-2, legs=[(-4, 0), (3, 0)]),
                dict(arm=175, wpn=195, barm=-45, lean=-2, legs=[(-4, 0), (3, 0)], bob=1)]
        atk = [dict(arm=95, wpn=90, barm=-60, lean=2, legs=[(-5, 0), (5, 0)]),
               dict(arm=45, wpn=40, barm=-60, lean=2, legs=[(-5, 0), (5, 0)], crouch=1)]
    hurt = [dict(lean=-2, arm=-30, barm=-50, wpn=40, legs=[(-4, 0), (1, 1)], bob=1)]
    rows = [[humanoid(spec, p) for p in r] for r in (walk, wind, atk, hurt)]
    build_sheet(rows, 4).save(path)


# ------------------------------------------------------------------ 캐릭터 정의
PLAYER = dict(ground=38, leg=10, torso=9, head=8, tw=8, arm=7)
ENEMY = dict(ground=34, leg=8, torso=7, head=7, tw=8, arm=6)

CHARS = {
    'arden': dict(PLAYER, head_fn=head_knight, weapon_fn=wpn_sword,
                  helm=C('b8c0cc'), plume=C('3a5bbf'), body=C('9aa4b4'), tabard=C('2e4a9a'), belt=C('5a3a22'),
                  legs=C('5a6070'), boots=C('4a3424'), sleeve=C('8890a0'), hand=C('7a6a5a'),
                  cape=C('24346e'), blade=C('d8e0ec'), guard=C('c8a040')),
    'borg': dict(PLAYER, tw=10, head_fn=head_horned, weapon_fn=wpn_axe,
                 skin=C('c08a64'), beard=C('6a3a20'), helm=C('6a6e78'), horn=C('e0d4b0'),
                 body=C('7a3a2a'), mantle=C('6e5238'), belt=C('3a2414'), legs=C('4e3a2a'), boots=C('3a2a1e'),
                 sleeve=C('c08a64'), hand=C('a87454'), blade=C('c4ccd6')),
    'lisel': dict(PLAYER, head_fn=head_witch, weapon_fn=wpn_staff, robe=True, caster=True,
                  skin=C('f0d4c0'), hair=C('c4b0e8'), hat=C('3e2a6e'), trim=C('d4aa40'),
                  body=C('54388e'), belt=C('d4aa40'), legs=C('54388e'), boots=C('2a1e3e'),
                  sleeve=C('54388e'), hand=C('f0d4c0'), gem=C('50e0ff')),
    'ian': dict(PLAYER, tw=7, head_fn=head_hood, weapon_fn=wpn_dagger,
                hood=C('3a4436'), eye=C('f0e070'), scarf=C('b02a30'), body=C('5a4030'), belt=C('2a1a12'),
                legs=C('34302e'), boots=C('2a2018'), sleeve=C('3a4436'), hand=C('6a5040'), blade=C('e0e6f0'),
                guard=C('707070')),
}

ENEMIES = {
    # 1구역: 성문의 기사들
    'grunt': dict(ENEMY, head_fn=head_skull_helm, weapon_fn=wpn_sword,
                  helm=C('4a4650'), eye=C('ff3a30'), body=C('3e3a44'), tabard=C('9a2a34'), belt=C('2a1a14'),
                  legs=C('34303a'), boots=C('241c18'), sleeve=C('3e3a44'), hand=C('2e2a30'),
                  blade=C('9aa2ae'), guard=C('6a5a40')),
    'archer': dict(ENEMY, head_fn=head_hood, weapon_fn=wpn_bow, bow=True, walk_wpn=90,
                   hood=C('2e5a3a'), eye=C('f0d070'), mask=C('243c2c'), body=C('4a6a40'), belt=C('3a2414'),
                   legs=C('3a3a30'), boots=C('2a2018'), sleeve=C('2e5a3a'), hand=C('7a6050'), cape=C('22442c')),
}


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else 'assets/sprites'
    os.makedirs(out, exist_ok=True)
    for k, s in CHARS.items():
        make_player(s, os.path.join(out, 'player_%s.png' % k))
    for k, s in ENEMIES.items():
        make_enemy(s, os.path.join(out, 'enemy_%s.png' % k))
    print('ok', sorted(os.listdir(out)))
