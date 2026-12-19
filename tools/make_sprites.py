# Shadow Castle 캐릭터 도트 스프라이트 생성기 (외부 그림 없이 코드로 그린다)
# 사용법: python3 tools/make_sprites.py assets/sprites
# 프레임 48x48 (무기 종류별 플레이어 시트는 96x96, GRIP_F), 오른쪽을 보는 그림. 게임에서는 2배로 키우고 왼쪽은 좌우 반전.
# 플레이어 시트: 6열 x 7행 (idle4, run6, jump2, attack4, hurt2, dodge4, shoot2)
# 적 시트:      4열 x 4행 (walk4, windup2, attack2, hurt1)
import math, os, sys
import numpy as np
from scipy import ndimage   # pip install numpy scipy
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


def tones3(c):
    """한 색에서 밝음·중간·어둠 세 단계 (명암 팔다리용)"""
    return (light(c, 0.22), c, dark(c, 0.68))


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


RIM_LIGHT = (-0.6, -0.8)
def rim_shade(img):
    """2026-12-18: 같은 색 덩어리마다 왼쪽 위는 밝게, 오른쪽 아래는 어둡게 (부피감). 빛나는 작은 점은 그대로"""
    a = np.array(img.convert('RGBA')).astype(np.float32)
    A = a[:, :, 3] > 0
    if not A.any(): return img
    rgb = a[:, :, :3]
    key = (rgb[:,:,0].astype(np.int64) << 16) | (rgb[:,:,1].astype(np.int64) << 8) | rgb[:,:,2].astype(np.int64)
    sil = ndimage.gaussian_filter(A.astype(float), 2.0)
    sgy, sgx = np.gradient(sil)
    out = a.copy()
    warm = np.array([255, 238, 200.]); cool = np.array([40, 30, 80.])
    for k in np.unique(key[A]):
        M = A & (key == k)
        if M.sum() <= 3: continue
        c = np.array([(k >> 16) & 255, (k >> 8) & 255, k & 255], float)
        if c.max() < 36: continue
        if c.max() > 200 and c.max() - c.min() > 120 and M.sum() < 14: continue
        f = ndimage.gaussian_filter(M.astype(float), 0.9)
        gy, gx = np.gradient(f)
        nx = -(gx * 0.5 + sgx * 0.5); ny = -(gy * 0.5 + sgy * 0.5)
        ln = np.hypot(nx, ny) + 1e-6
        lam = (nx * RIM_LIGHT[0] + ny * RIM_LIGHT[1]) / ln * np.clip(ln * 6, 0, 1)
        hi = M & (lam > 0.35); lo = M & (lam < -0.3); lo2 = M & (lam < -0.7)
        out[hi, :3] = c + (warm - c) * 0.22
        out[lo, :3] = c * 0.74 + cool * 0.08
        out[lo2, :3] = c * 0.56 + cool * 0.14
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGBA')


def outline(img, shade=True):
    if shade:
        img = rim_shade(img)
    W, H = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(H):
        for x in range(W):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and src[nx, ny][3] != 0 and src[nx, ny] != OUTLINE:
                    dst[x, y] = OUTLINE
                    break
    return out


# ------------------------------------------------------------------ 몸 그리기
def humanoid(spec, pose):
    fs = spec.get('F', F)
    img = Image.new('RGBA', (fs, fs), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    s = spec
    if 'hero' in s:
        return hero_draw(s, pose)
    if 'body_fn' in s:
        s['body_fn'](d, s, pose)
        return outline(img)
    g = s['ground'] - pose.get('hover', s.get('hover', 0))
    cx = fs // 2 + pose.get('x', 0)
    bob = pose.get('bob', 0)
    crouch = pose.get('crouch', 0)
    lean = pose.get('lean', 0)
    hip_y = g - s['leg'] + bob + crouch
    sh_y = hip_y - s['torso']
    head_y = sh_y - s['head']
    tw = s['tw']
    tx = cx - tw // 2 + lean

    # 뒤쪽 팔 (어둡게). two: 양손 무기 — 뒤쪽 손도 앞 손 바로 뒤를 잡는다
    bsh = (tx + 1, sh_y + 2)
    bh = (bsh[0] + vec(pose.get('barm', -15), s['arm'])[0], bsh[1] + vec(pose.get('barm', -15), s['arm'])[1])
    if pose.get('two'):
        _fsh = (tx + tw - 2, sh_y + 2)
        _av = vec(pose.get('arm', 20), s['arm'])
        _gv = vec(pose.get('wpn', 0) + 180, 2)
        bh = (_fsh[0] + _av[0] + _gv[0], _fsh[1] + _av[1] + _gv[1])
    lw = s.get('limb', 2)
    if not pose.get('archer'):
        limb(img, bsh, bh, lw + 0.9, tones3(dark(s['sleeve'], 0.6)))
        rect(d, bh[0] - 1, bh[1] - 1, lw, lw, dark(s['hand'], 0.7))
    if 'back_fn' in s:
        s['back_fn'](d, s, (tx, sh_y, tw, hip_y, g, cx), pose)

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
        lg = s.get('legw', 3)
        limb(img, hip, knee, lg + 0.8, tones3(col))
        limb(img, knee, foot, lg + 0.5, tones3(col))
        rect(d, foot[0] - 1, foot[1], lg + 1, 2, boot)
        rect(d, foot[0] - 1, foot[1] - 2, lg, 2, boot)
        rect(d, foot[0] - 1, foot[1] - 2, 1, 2, light(boot, 0.25))
        rect(d, foot[0] - 1, foot[1] + 1, lg + 1, 1, dark(boot, 0.7))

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
    rect(d, tx + tw - 1, sh_y + 1, 1, s['torso'], dark(s['body'], 0.82))
    rect(d, tx + 1, sh_y + 1, 1, s['torso'] - 1, light(s['body'], 0.18))
    rect(d, tx + 1, sh_y, tw - 2, 1, light(s['body'], 0.25))
    rect(d, tx + 1, hip_y - 2, tw - 2, 1, dark(s['body'], 0.85))
    if 'tabard' in s:
        rect(d, tx + tw // 2 - 1, sh_y + 2, 3, s['torso'] - 1, s['tabard'])
    rect(d, tx, hip_y - 1, tw, 1, s['belt'])
    if 'torso_fn' in s:
        s['torso_fn'](d, s, (tx, sh_y, tw, hip_y, g, cx), pose)
    if 'mantle' in s:
        rect(d, tx - 2, sh_y - 1, tw + 4, 3, s['mantle'])
        rect(d, tx - 2, sh_y + 1, tw + 4, 1, dark(s['mantle'], 0.7))

    # 머리
    hx = cx - s.get('hw', 7) // 2 + lean + 1 + s.get('head_dx', 0)
    hy = head_y + 1 + s.get('head_dy', 0)
    s['head_fn'](d, s, hx, hy, pose)

    if pose.get('archer'):
        archer_arms(d, s, pose, tx, tw, sh_y, hx, hy)
        return outline(img)

    # 무기와 앞 팔
    fsh = (tx + tw - 2, sh_y + 2)
    av = vec(pose.get('arm', 20), s['arm'])
    hand = (fsh[0] + av[0], fsh[1] + av[1])
    if pose.get('weapon', True):
        wfn = pose.get('weapon_override', s['weapon_fn'])   # 원거리 자세에서 활처럼 다른 무기를 들 때
        wfn(d, s, hand, pose.get('wpn', pose.get('arm', 20) + 50), pose)
    limb(img, fsh, hand, lw + 0.9, tones3(s['sleeve']))
    rect(d, hand[0] - 1, hand[1] - 1, lw, lw, s['hand'])
    if 'front_fn' in s:
        s['front_fn'](d, s, hand, pose)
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
    length = s.get('wlen', length)
    w = s.get('ww', w)
    v = vec(ang, length)
    tip = (hand[0] + v[0], hand[1] + v[1])
    pv = vec(ang + 90, s.get('guard_w', 3))
    line(d, (hand[0] - pv[0], hand[1] - pv[1]), (hand[0] + pv[0], hand[1] + pv[1]), s.get('guard', C('c8a040')), s.get('guard_t', 1))
    line(d, hand, tip, s['blade'], w)
    if w >= 4:
        # 큰 칼: 가장자리는 밝게, 가운데 홈(풀러)은 어둡게, 끝은 뾰족하게
        ev = vec(ang + 90, 1)
        line(d, (hand[0] + ev[0], hand[1] + ev[1]), (tip[0] + ev[0], tip[1] + ev[1]), light(s['blade'], 0.6), 1)
        fv = vec(ang, length * 0.7)
        line(d, vec_add(hand, vec(ang, 3)), (hand[0] + fv[0], hand[1] + fv[1]), s.get('wl_fuller', dark(s['blade'], 0.72)), 1)
        tv = vec(ang, 2)
        line(d, tip, (tip[0] + tv[0], tip[1] + tv[1]), light(s['blade'], 0.4), 1)
    else:
        line(d, hand, tip, light(s['blade'], 0.6), 1)
        if s.get('wl_fuller'):
            fv = vec(ang, length - 3)
            line(d, vec_add(hand, vec(ang, 2)), vec_add(hand, fv), s['wl_fuller'], 1)
    if s.get('wl_glow'):
        # 빛나는 칼날: 칼날을 따라 점점이 빛
        for k in range(3, int(length), 3):
            q = vec(ang, k)
            rect(d, hand[0] + q[0], hand[1] + q[1], 1, 1, light(s['wl_glow'], 0.35))
    if s.get('wl_gem'):
        rect(d, hand[0], hand[1], 1, 1, s['wl_gem'])
    if s.get('blade_glow'):
        if pose.get('kind') in ('wind', 'atk') or pose.get('glow'):
            for k in range(2, int(length), 3):
                q = vec(ang, k)
                rect(d, hand[0] + q[0] + 1, hand[1] + q[1] - 1, 1, 1, light(s['blade'], 0.8))
    bv = vec(ang + 180, s.get('hilt', 2))
    line(d, hand, (hand[0] + bv[0], hand[1] + bv[1]), s.get('wl_hilt', C('5a3a22')), 1 if s.get('hilt', 2) < 4 else 2)
    if s.get('hilt', 2) >= 4:
        rect(d, hand[0] + bv[0] - 1, hand[1] + bv[1] - 1, 2, 2, s.get('wl_pommel', s.get('guard', C('c8a040'))))   # 칼자루 끝 장식
    elif s.get('wl_pommel'):
        rect(d, hand[0] + bv[0], hand[1] + bv[1], 1, 1, s['wl_pommel'])
    if s.get('wl_drip'):
        # 독·피 묻은 칼날: 날 끝 쪽에 방울
        for k, dy in ((length - 2, 1), (length - 4, 2), (length // 2, 1)):
            q = vec(ang, k)
            rect(d, hand[0] + q[0], hand[1] + q[1] + dy, 1, 1, s['wl_drip'])
    wl_sparkle(d, s, tip)


def vec_add(p, v):
    return (p[0] + v[0], p[1] + v[1])


def wl_sparkle(d, s, at):
    # 전설 무기: 끝에 금빛 반짝임 (십자 모양 4점)
    if not s.get('wl_sparkle'):
        return
    c = C('fff4b0')
    for ox, oy in ((0, -3), (3, 0), (0, 3), (-3, 0)):
        rect(d, at[0] + ox, at[1] + oy, 1, 1, c)
    rect(d, at[0] - 4, at[1] - 4, 1, 1, light(c, 0.5))


def wpn_axe(d, s, hand, ang, pose):
    v = vec(ang, s.get('wlen', 13))
    tip = (hand[0] + v[0], hand[1] + v[1])
    bv = vec(ang + 180, 3)
    line(d, (hand[0] + bv[0], hand[1] + bv[1]), tip, s.get('wl_haft', C('6a4426')), 2)
    # 도끼날: 자루 끝에서 앞쪽으로 반달
    side = vec(ang + 90, 1)
    hs = s.get('axe_head', 5)          # 도끼날 크기 (기본 5칸)
    if hs > 5:
        # 큰 도끼: 자루 끝에 반달 날 (u: 자루 방향, w: 날 쪽)
        fw = vec(ang, 1)

        def at(u, w):
            return (tip[0] + fw[0] * u + side[0] * w, tip[1] + fw[1] * u + side[1] * w)
        h = hs
        body = [at(1, 0), at(2, h * 0.5), at(1, h), at(-h // 2, h + 1), at(-h + 1, h), at(-h, h * 0.5), at(-h + 1, 0)]
        poly(d, body, s['blade'])
        poly(d, [at(0, 0), at(0, h * 0.4), at(-h + 2, h * 0.4), at(-h + 2, 0)], dark(s['blade'], 0.72))
        line(d, at(1, h), at(-h + 1, h), light(s['blade'], 0.7), 1)
        line(d, at(2, h * 0.5), at(1, h), light(s['blade'], 0.5), 1)
        if s.get('wl_double', True):
            # 양날 도끼 (2026-12-18 보르크 도끼는 모두 양날): 반대쪽에도 반달 날
            poly(d, [at(1, 0), at(2, -h * 0.4), at(1, -h + 1), at(-h // 2, -h), at(-h + 2, -h + 1), at(-h + 1, -h * 0.4), at(-h + 2, 0)], s['blade'])
            line(d, at(1, -h + 1), at(-h + 2, -h + 1), light(s['blade'], 0.6), 1)
        else:
            poly(d, [at(0, 0), at(-2, -3), at(-4, -3), at(-5, 0)], dark(s['blade'], 0.8))   # 뒤쪽 작은 뿔
        if s.get('wl_rusty'):
            for u, w in ((-2, h - 2), (-5, h * 0.6), (-1, h * 0.5), (-6, h - 1)):
                rect(d, at(u, w)[0], at(u, w)[1], 1, 1, C('a0683a'))
        line(d, at(2, 0), at(-h, 0), dark(s.get('wl_haft', C('6a4426')), 0.7), 2)       # 날을 꿰뚫는 자루 끝
        if s.get('wl_band'):
            line(d, at(-h - 1, -1), at(-h - 1, 1), s['wl_band'], 2)
            line(d, at(-h - 3, -1), at(-h - 3, 1), s['wl_band'], 1)
        wl_sparkle(d, s, at(1, h))
        return
    mid = hs // 2
    for k in range(hs):
        p = (tip[0] - vec(ang, k)[0], tip[1] - vec(ang, k)[1])
        wdt = hs - abs(k - mid)
        q = (p[0] + side[0] * wdt, p[1] + side[1] * wdt)
        line(d, p, q, s['blade'], 1)
    e = hs - 1
    line(d, (tip[0] + side[0] * e, tip[1] + side[1] * e), (tip[0] - vec(ang, e)[0] + side[0] * e, tip[1] - vec(ang, e)[1] + side[1] * e), light(s['blade'], 0.6), 1)


def wpn_staff(d, s, hand, ang, pose):
    v = vec(ang, s.get('wlen', 12))
    bv = vec(ang + 180, s.get('wback', 6))
    tip = (hand[0] + v[0], hand[1] + v[1])
    line(d, (hand[0] + bv[0], hand[1] + bv[1]), tip, s.get('wl_haft', C('6b4a2c')), s.get('ww', 2))
    if s.get('wl_cap'):
        rect(d, hand[0] + bv[0] - 1, hand[1] + bv[1] - 1, 2, 2, s['wl_cap'])     # 완드 끝 장식
    glow = s['gem']
    gs = s.get('gem_size', 4)
    top = s.get('wl_top')
    if top:
        staff_head(d, s, hand, ang, tip, glow, top, pose)
        return
    rect(d, tip[0] - gs // 2, tip[1] - gs // 2, gs, gs, glow)
    rect(d, tip[0] - gs // 4, tip[1] - gs // 4, max(2, gs // 2), max(2, gs // 2), light(glow, 0.7))
    if gs >= 6:
        # 큰 지팡이: 보석을 감싼 갈래 머리
        pv = vec(ang + 90, 1)
        for sg in (-1, 1):
            a0 = (tip[0] - v[0] / max(1, s.get('wlen', 12)) * 3 + pv[0] * sg * 2, tip[1] - v[1] / max(1, s.get('wlen', 12)) * 3 + pv[1] * sg * 2)
            a1 = (tip[0] + pv[0] * sg * (gs // 2 + 1), tip[1] + pv[1] * sg * (gs // 2 + 1))
            a2 = (tip[0] + v[0] / max(1, s.get('wlen', 12)) * 3 + pv[0] * sg * 1, tip[1] + v[1] / max(1, s.get('wlen', 12)) * 3 + pv[1] * sg * 1)
            line(d, a0, a1, s.get('trim', C('d4aa40')), 1)
            line(d, a1, a2, s.get('trim', C('d4aa40')), 1)
    if pose.get('glow'):
        for ox, oy in ((-3, 0), (3, 0), (0, -3), (0, 3)):
            rect(d, tip[0] + ox, tip[1] + oy, 1, 1, light(glow, 0.3))


def staff_head(d, s, hand, ang, tip, glow, top, pose):
    # 지팡이·완드 아이템마다 다른 머리 모양 (u: 지팡이 방향, w: 옆)
    fw = vec(ang, 1)
    sd = vec(ang + 90, 1)

    def at(u, w):
        return (tip[0] + fw[0] * u + sd[0] * w, tip[1] + fw[1] * u + sd[1] * w)
    gold = C('d4aa40')
    haft = s.get('wl_haft', C('6b4a2c'))
    if top == 'oak':
        # 비틀린 나무 끝이 구슬을 감싸고, 잎사귀 두 장
        poly(d, [at(-2, -3), at(3, -3), at(4, -1), at(1, -2), at(-1, -2)], haft)
        poly(d, [at(-2, 3), at(3, 3), at(4, 1), at(1, 2), at(-1, 2)], haft)
        rect(d, tip[0] - 2, tip[1] - 2, 4, 4, glow)
        rect(d, tip[0] - 1, tip[1] - 1, 2, 2, light(glow, 0.6))
        poly(d, [at(-4, -2), at(-6, -6), at(-3, -4)], C('5a9a3a'))
        poly(d, [at(-6, 2), at(-9, 5), at(-5, 4)], C('4a8a2e'))
    elif top == 'crystal':
        # 길쭉한 수정 조각
        poly(d, [at(7, 0), at(2, -3), at(-3, -2), at(-5, 0), at(-3, 2), at(2, 3)], glow)
        line(d, at(6, 0), at(-4, 0), light(glow, 0.6), 1)
        line(d, at(2, -2), at(-2, -1), light(glow, 0.85), 1)
        for u, w in ((-4, -3), (-4, 3), (-5, -2), (-5, 2)):
            rect(d, at(u, w)[0], at(u, w)[1], 1, 1, C('8a9aaa'))
    elif top == 'void':
        # 검은 뿔 두 개 사이에 떠 있는 보랏빛 구슬
        for sg in (-1, 1):
            poly(d, [at(-4, sg * 2), at(-1, sg * 5), at(5, sg * 4), at(1, sg * 3)], C('3a2e52'))
            line(d, at(-1, sg * 5), at(5, sg * 4), C('8a70c0'), 1)
        rect(d, at(2, 0)[0] - 2, at(2, 0)[1] - 2, 5, 5, glow)
        rect(d, at(2, 0)[0] - 1, at(2, 0)[1] - 1, 2, 2, light(glow, 0.7))
        rect(d, at(2, 0)[0], at(2, 0)[1], 1, 1, C('140c1c'))
    elif top == 'sage':
        # 현자의 지팡이: 끝이 갈고리처럼 말리고 구슬이 매달림
        pts = [at(0, 0), at(3, 0), at(5, -2), at(5, -5), at(3, -7), at(0, -7), at(-1, -5)]
        for i in range(len(pts) - 1):
            line(d, pts[i], pts[i + 1], haft, 2)
        rect(d, at(-2, -6)[0] - 1, at(-2, -6)[1] - 1, 3, 3, glow)
        rect(d, at(-2, -6)[0], at(-2, -6)[1] - 1, 1, 1, light(glow, 0.7))
        rect(d, at(1, 0)[0], at(1, 0)[1], 2, 1, gold)
    elif top == 'star':
        # 별똥별 지팡이: 금빛 다섯 갈래 별
        c = at(3, 0)
        pts = []
        for k in range(10):
            rr = 6 if k % 2 == 0 else 2.5
            a = ang + k * 36
            q = vec(a, rr)
            pts.append((c[0] + q[0], c[1] + q[1]))
        poly(d, pts, C('f0c840'))
        rect(d, c[0] - 1, c[1] - 1, 3, 3, glow)
        rect(d, c[0], c[1], 1, 1, C('ffffff'))
        line(d, at(-2, -2), at(-2, 2), gold, 1)
    elif top == 'rune':
        # 룬 완드: 작은 보석 둘레로 떠 있는 룬 점
        rect(d, tip[0] - 1, tip[1] - 1, 3, 3, glow)
        rect(d, tip[0], tip[1], 1, 1, light(glow, 0.8))
        for u, w in ((2, -3), (-3, 3), (3, 2), (-2, -3)):
            rect(d, at(u, w)[0], at(u, w)[1], 1, 1, light(glow, 0.5))
    elif top == 'scepter':
        # 왕관 홀: 끝에 작은 왕관과 보석
        line(d, at(-1, -3), at(-1, 3), gold, 1)
        for w in (-3, 0, 3):
            line(d, at(-1, w), at(3, w), gold, 1)
        rect(d, at(1, 0)[0] - 1, at(1, 0)[1] - 1, 3, 3, glow)
    elif top == 'skull':
        # 리치 완드: 작은 해골과 초록 눈빛
        c = at(1, 0)
        rect(d, c[0] - 2, c[1] - 2, 5, 5, C('e0d6bc'))
        rect(d, c[0] - 1, c[1], 1, 1, glow)
        rect(d, c[0] + 1, c[1], 1, 1, glow)
        rect(d, c[0] - 1, c[1] + 2, 3, 1, C('b0a690'))
    elif top == 'book':
        # 마도서 완드: 끝에 작은 펼친 책 모양 날개와 보석
        for sg in (-1, 1):
            poly(d, [at(-2, 0), at(2, sg * 1), at(1, sg * 4), at(-3, sg * 4)], C('3a2a5a'))
            line(d, at(1, sg * 1), at(0, sg * 3), C('e0d8c0'), 1)
        rect(d, tip[0] - 1, tip[1] - 1, 2, 2, glow)
    else:   # 'arcane': 금빛 고리 안의 보석, 'orb' 기본 구슬
        gs = s.get('gem_size', 4)
        if top == 'arcane':
            rr = gs // 2 + 2
            d.ellipse([round(tip[0] - rr), round(tip[1] - rr), round(tip[0] + rr), round(tip[1] + rr)], outline=gold)
        rect(d, tip[0] - gs // 2, tip[1] - gs // 2, gs, gs, glow)
        rect(d, tip[0] - gs // 4, tip[1] - gs // 4, max(2, gs // 2), max(2, gs // 2), light(glow, 0.7))
    if pose.get('glow'):
        for ox, oy in ((-4, 0), (4, 0), (0, -4), (0, 4)):
            rect(d, tip[0] + ox, tip[1] + oy, 1, 1, light(glow, 0.3))
    wl_sparkle(d, s, tip)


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
    if 'grip' in spec:
        return grip_frames(spec, spec['grip'])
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
    rows.append(shoot_row(spec) or [dict(arm=95, wpn=shoot_wpn if caster else 95, barm=-20, lean=1, glow=True, legs=[(-4, 0), (4, 0)], pull=0),
                 dict(arm=90, wpn=shoot_wpn if caster else 90, barm=-10, lean=2, glow=True, legs=[(-4, 0), (4, 0)])])
    return rows


# 활 쏘는 자세 (옆모습): 활 팔은 어깨 높이로 곧게 앞으로 뻗고 키만 한 장궁을 세로로 세운다.
# 당기는 팔은 팔꿈치를 어깨 높이로 뒤로 빼고 손은 턱 옆까지. pose archer: 'draw'(당김) / 'loose'(놓음)
def archer_arms(d, s, pose, tx, tw, sh_y, hx, hy):
    lw = s.get('limb', 2)
    sh = (tx + tw - 2, sh_y + 2)                     # 어깨 (일직선)
    grip = (sh[0] + s['arm'] + 2, sh[1] - 1)          # 활 손: 어깨 높이로 쭉
    chin = (hx + 5, hy + 5)                            # 턱 옆 (시위를 당긴 손)
    drawn = pose['archer'] == 'draw'
    pull = chin if drawn else (hx - 1, hy + 5)         # 놓으면 손이 뒤로 살짝 빠진다
    elbow = (tx - 4, sh_y + 1)
    wood, dk = C('7a4a28'), C('4a2c18')
    # 장궁 (세로로 키만 하게, 완만한 D자 곡선). 당기면 더 휜다
    half = 16
    bend = 4.0 if drawn else 3.0
    pts = []
    for yy in range(-half, half + 1):
        t = abs(yy) / half
        pts.append((grip[0] + bend * (1 - t * t), grip[1] + yy))
    for i in range(len(pts) - 1):
        line(d, pts[i], pts[i + 1], wood, 1)
    rect(d, grip[0] + 1, grip[1] - 2, 2, 5, dk)        # 손잡이
    top, bot = pts[0], pts[-1]
    string = C('e0d8c0')
    if drawn:
        line(d, top, pull, string, 1)
        line(d, pull, bot, string, 1)
        line(d, pull, (grip[0] + 7, grip[1] - 1), C('c8b080'), 1)   # 화살
        rect(d, grip[0] + 7, grip[1] - 2, 2, 3, C('b8c0cc'))          # 화살촉
    else:
        line(d, top, bot, string, 1)
    # 활 팔 (곧게)
    line(d, sh, grip, s['sleeve'], lw)
    rect(d, grip[0] - 1, grip[1] - 1, lw + 1, lw + 1, s['hand'])
    # 당기는 팔: 어깨 → 뒤로 뺀 팔꿈치 → 턱 옆 손
    bsh = (tx + 1, sh_y + 2)
    line(d, bsh, elbow, s['sleeve'], lw)
    line(d, elbow, pull, s['sleeve'], lw)
    rect(d, pull[0] - 1, pull[1] - 1, lw, lw, s['hand'])


# 원거리 자세(시트 7번째 줄)를 따로 쓰는 캐릭터: 아르덴은 검 대신 활을 들고 당겼다(0) 놓는다(1)
def shoot_row(spec):
    if spec.get('shoot') == 'bow':
        return [dict(archer='draw', lean=0, legs=[(-4, 0), (3, 0)], cape=0),
                dict(archer='loose', lean=0, legs=[(-4, 0), (3, 0)], cape=1)]
    return None


# ------------------------------------------------------------------ 무기 종류별 잡는 자세와 공격 동작
# 각 캐릭터가 쓸 수 있는 무기 종류마다 player_<캐릭터>_<무기종류>.png 를 따로 만든다 (시트 배치는 같다).
# idle: (팔, 무기) 각도, run_wpn: 달릴 때 무기 각도 (None 이면 팔+60), atk: 공격 4프레임, two: 양손으로 잡기
# 각도: 0 아래, 90 앞, 180 위, 270 뒤
GRIPS = {
    # 한손검: 머리 위에서 앞 아래로 비스듬히 베기 (예전 그림과 같은 동작)
    'sword': dict(fn='wpn_sword', over=dict(wlen=13, guard_w=3), idle=(25, 50), run_wpn=None, two=False,
                  atk=[dict(arm=170, wpn=200, barm=-40, lean=-1, legs=[(-3, 0), (3, 0)]),
                       dict(arm=110, wpn=95, barm=-60, lean=2, legs=[(-5, 0), (5, 0)], crouch=1),
                       dict(arm=50, wpn=40, barm=-70, lean=3, legs=[(-5, 0), (5, 0)], crouch=2),
                       dict(arm=30, wpn=60, barm=-30, lean=1, legs=[(-4, 0), (4, 0)], crouch=1)]),
    # 대검: 어깨에 메고 다니다가 두 손으로 머리 뒤까지 들어 올려 바닥까지 내려찍는다
    'greatsword': dict(fn='wpn_sword', over=dict(wlen=26, ww=4, guard_w=5, guard_t=2, hilt=5), idle=(70, 215), run_wpn=215, two=True,
                       atk=[dict(arm=175, wpn=225, lean=-2, crouch=1, legs=[(-4, 0), (3, 0)]),
                            dict(arm=145, wpn=150, lean=1, legs=[(-4, 0), (4, 0)]),
                            dict(arm=85, wpn=65, lean=4, crouch=3, legs=[(-6, 0), (6, 0)]),
                            dict(arm=60, wpn=48, lean=4, crouch=4, legs=[(-6, 0), (6, 0)])]),
    # 도끼: 몸 뒤로 크게 젖혔다가 옆으로 후려친다
    'axe': dict(fn='wpn_axe', over=dict(wlen=19, axe_head=9), idle=(45, 150), run_wpn=155, two=False,
                atk=[dict(arm=-70, wpn=-100, barm=40, lean=-2, crouch=1, legs=[(-4, 0), (3, 0)]),
                     dict(arm=30, wpn=60, barm=-20, lean=1, legs=[(-5, 0), (5, 0)]),
                     dict(arm=95, wpn=100, barm=-50, lean=3, legs=[(-5, 0), (5, 0)], crouch=1),
                     dict(arm=110, wpn=150, barm=-40, lean=2, legs=[(-4, 0), (4, 0)])]),
    # 둔기: 머리 위로 곧게 들어 바닥까지 내리친다 (늘어뜨려 들고 다닌다)
    'mace': dict(fn='wpn_mace', over=dict(wlen=14, mace_r=4, ww=2), idle=(40, 150), run_wpn=150, two=False,
                 atk=[dict(arm=180, wpn=180, barm=-30, lean=-2, legs=[(-3, 0), (3, 0)]),
                      dict(arm=170, wpn=170, barm=-35, lean=-1, bob=1, crouch=1, legs=[(-4, 0), (3, 0)]),
                      dict(arm=95, wpn=70, barm=-60, lean=3, crouch=2, legs=[(-5, 0), (5, 0)]),
                      dict(arm=55, wpn=5, barm=-60, lean=4, crouch=4, legs=[(-6, 0), (6, 0)])]),
    # 단검: 거꾸로 쥐고 낮게 들고 다니다가 앞으로 빠르게 찌른다
    'dagger': dict(fn='wpn_dagger', over=dict(wlen=7), idle=(35, 340), run_wpn=330, two=False,
                   atk=[dict(arm=30, wpn=330, barm=40, lean=-1, crouch=2, legs=[(-4, 0), (3, 0)]),
                        dict(arm=95, wpn=92, barm=-40, lean=3, crouch=1, legs=[(-5, 0), (5, 0)]),
                        dict(arm=92, wpn=90, barm=-50, lean=4, crouch=1, legs=[(-6, 0), (6, 0)]),
                        dict(arm=50, wpn=340, barm=-10, lean=1, legs=[(-4, 0), (4, 0)])]),
    # 지팡이: 두 손으로 세워 들고, 앞으로 길게 내뻗어 마법을 쏜다
    'staff': dict(fn='wpn_staff', over=dict(wlen=22, wback=9, gem_size=6, ww=2), idle=(40, 178), run_wpn=165, two=True, caster=True,
                  atk=[dict(arm=150, wpn=185, lean=-1, glow=True),
                       dict(arm=105, wpn=100, lean=2, glow=True, legs=[(-4, 0), (4, 0)]),
                       dict(arm=95, wpn=92, lean=3, legs=[(-5, 0), (5, 0)], crouch=1),
                       dict(arm=70, wpn=130, lean=1)]),
    # 완드: 한 손으로 가볍게 쥐고 손목으로 튕기듯 휘두른다
    'wand': dict(fn='wpn_staff', over=dict(wlen=8, wback=1, gem_size=3, ww=1), idle=(25, 70), run_wpn=None, two=False, caster=True,
                 atk=[dict(arm=160, wpn=175, barm=-30, lean=-1, glow=True),
                      dict(arm=120, wpn=110, barm=-40, lean=1, glow=True, legs=[(-4, 0), (4, 0)]),
                      dict(arm=95, wpn=85, barm=-50, lean=2, legs=[(-4, 0), (4, 0)]),
                      dict(arm=75, wpn=80, barm=-20, lean=1)]),
}

# 캐릭터마다 쓸 수 있는 무기 종류 (player.gd CHARS 의 "weapons" 와 같게)
CHAR_WEAPONS = {'arden': ['sword', 'greatsword'], 'borg': ['greatsword', 'axe', 'mace'],
                'lisel': ['staff', 'wand'], 'ian': ['dagger', 'sword']}
# 무기 종류별 시트의 프레임 크기. 그림은 가운데 정렬이라 게임 코드는 그대로 (텍스처 크기 / 열 수)
GRIP_F = 96
# 대검 날 색 (캐릭터 쪽에 없으면)
WEAPON_BLADE = {'greatsword': C('c8d0dc'), 'mace': C('9aa0aa')}


# ------------------------------------------------------------------ 무기 아이템마다 다른 그림
# player_<캐릭터>_<아이템 번호>.png. 색과 모양은 아이템 아이콘(make_items.py WEAPONS 등)과 맞춘다.
# 키: blade 날/머리 색, guard 가드, wl_hilt 손잡이, wl_pommel 칼자루 끝, wl_fuller 가운데 홈, wl_glow 빛나는 날,
#     wl_gem 가드 보석, wl_drip 독·피 방울, wl_haft 자루, wl_double 양날 도끼, wl_band 쇠띠, wl_rusty 녹,
#     wl_kind 둔기 모양(mace/star/hammer/bone), wl_top 지팡이·완드 머리, gem 보석 색, wl_cap 완드 끝,
#     wl_sparkle 전설 반짝임, dl 길이 더하기(칸)
_GOLD = C('e8c050')
_GOLD_D = C('a07828')
_IRON = C('9aa0aa')
_STEEL = C('c8ccd6')
_SILVER = C('e4ecf4')
_BONE = C('e0d6bc')
_VOID = C('9a5aff')
_SUN = C('ffd060')
WEAPON_LOOKS = {
    # 검
    'wanderer_sword': ('sword', dict(blade=C('a8aab0'), guard=C('8a6a3a'), dl=-1)),
    'iron_sword': ('sword', dict(blade=_IRON, guard=C('7a7a80'))),
    'knight_blade': ('sword', dict(blade=_STEEL, guard=_GOLD, wl_fuller=C('8a90a0'))),
    'silver_sword': ('sword', dict(blade=_SILVER, guard=C('b0c0d8'), wl_fuller=C('a8b8d0'), wl_pommel=C('4a80e0'))),
    'arcane_blade': ('sword', dict(blade=C('a08ae8'), guard=C('6a4aa0'), wl_glow=C('d0b8ff'), wl_pommel=C('e070ff'), wl_gem=C('e070ff'))),
    'royal_blade': ('sword', dict(blade=_SILVER, guard=_GOLD, wl_hilt=C('7a1e2a'), wl_pommel=C('e03040'), wl_fuller=_GOLD_D, dl=1, guard_w=4)),
    'dragon_fang': ('sword', dict(blade=C('e8dcc0'), guard=C('a02a20'), wl_hilt=C('3a1a1a'), wl_glow=C('ff7030'), wl_pommel=C('ff6020'), dl=1, ww=3)),
    'gatekeeper_sword': ('sword', dict(blade=C('b8bcc4'), guard=C('6a2a8a'), wl_hilt=C('3a2a4a'), wl_pommel=C('a060d0'), wl_fuller=C('8a8e98'))),
    'abyssal_saber': ('sword', dict(blade=C('6a5a8a'), guard=C('2a1a40'), wl_hilt=C('1a1020'), wl_glow=_VOID, wl_fuller=C('3a2a5a'), wl_pommel=_VOID, dl=1)),
    'sunbreaker': ('sword', dict(blade=C('fff0c0'), guard=_GOLD, wl_hilt=C('8a1e1e'), wl_glow=C('ff9030'), wl_fuller=_SUN, wl_pommel=C('ff6020'), wl_gem=C('ff6020'), dl=2, ww=3, guard_w=5, wl_sparkle=True)),
    'raider_saber': ('sword', dict(blade=C('c8ccd6'), guard=C('8a2a40'), wl_hilt=C('3a1a22'), wl_pommel=C('c03050'))),
    'runed_saber': ('sword', dict(blade=C('7a8ae8'), guard=C('3a4aa0'), wl_glow=C('b0c0ff'), wl_pommel=C('6080ff'), wl_fuller=C('4a5ac0'))),
    # 대검
    'greatsword': ('greatsword', dict(blade=_IRON, guard=C('7a7a80'))),
    'knight_greatsword': ('greatsword', dict(blade=_STEEL, guard=_GOLD, wl_fuller=C('8a90a0'), wl_hilt=C('2a3a6a'))),
    'doom_greatsword': ('greatsword', dict(blade=C('4a3a5a'), guard=C('2a1a30'), wl_glow=C('c040ff'), wl_hilt=C('1a1020'), wl_pommel=C('c040ff'), wl_fuller=C('8a30c0'))),
    'rampart_greatsword': ('greatsword', dict(blade=C('d8e4f0'), guard=C('4a6aa0'), wl_hilt=C('2a3a5a'), wl_glow=C('a0d0ff'), wl_fuller=C('8aa0c0'), wl_pommel=C('a0d0ff'))),
    'nightfall_greatsword': ('greatsword', dict(blade=C('3a3a5a'), guard=C('8a50d0'), wl_hilt=C('1a1020'), wl_glow=C('7080ff'), wl_fuller=C('1e1e3a'), wl_pommel=C('7080ff'), dl=2)),
    'titan_cleaver': ('greatsword', dict(blade=C('c8ccd6'), guard=C('a02a20'), wl_hilt=C('3a1a1a'), wl_glow=C('ff7030'), wl_fuller=C('ff9030'), wl_pommel=_SUN, dl=3, ww=5, wl_sparkle=True)),
    'dread_greatsword': ('greatsword', dict(blade=C('2a2236'), guard=C('6a1a2a'), wl_hilt=C('1a1020'), wl_glow=C('ff5030'), wl_fuller=C('8a2020'), wl_pommel=C('ff5030'), dl=2)),
    # 도끼
    'rusty_axe': ('axe', dict(blade=C('8a7a6a'), wl_rusty=True, dl=-1, axe_head=8)),
    'hand_axe': ('axe', dict(blade=_IRON, axe_head=8)),
    'battle_axe': ('axe', dict(blade=_STEEL, wl_double=True, wl_band=_GOLD, wl_haft=C('5a3a24'))),
    'clockwork_axe': ('axe', dict(blade=C('d0a050'), wl_band=C('8a5a2a'), wl_haft=C('5a4a3a'))),
    'executioner_axe': ('axe', dict(blade=C('5a5260'), wl_double=True, wl_band=C('a02030'), wl_haft=C('2a1a1e'), dl=1, axe_head=10)),
    # 둔기
    'iron_mace': ('mace', dict(blade=_IRON)),
    'morning_star': ('mace', dict(blade=C('8a8e98'), wl_kind='star', wl_haft=C('5a4a3a'))),
    'war_hammer': ('mace', dict(blade=C('a0a6b2'), wl_kind='hammer', wl_haft=C('4a3424'), dl=1)),
    'grave_shovel': ('mace', dict(blade=C('6a7a6a'), wl_kind='hammer', wl_haft=C('4a3a2a'), wl_band=C('6a7a6a'))),
    'jailer_flail': ('mace', dict(blade=C('6a6a72'), wl_kind='star', wl_haft=C('3a3a40'))),
    'abyssal_flail': ('mace', dict(blade=C('4a3a6a'), wl_kind='star', wl_haft=C('2a2030'), dl=1)),
    'judgement_hammer': ('mace', dict(blade=C('f0e0a8'), wl_kind='hammer', wl_haft=C('6a4a2a'), dl=2, mace_r=5, wl_sparkle=True)),
    'femur_club': ('mace', dict(blade=_BONE, wl_kind='bone', wl_haft=C('c8bea0'))),
    # 단검
    'rusty_dagger': ('dagger', dict(blade=C('9a8070'), guard=C('8a6a3a'))),
    'iron_dagger': ('dagger', dict(blade=_IRON, guard=C('8a6a3a'))),
    'steel_dagger': ('dagger', dict(blade=_STEEL, guard=C('6a6a70'), wl_drip=C('70e040'))),
    'shadow_dagger': ('dagger', dict(blade=C('5a4a70'), guard=C('2a2030'), wl_hilt=C('1a1420'), wl_drip=C('a0ff50'), wl_pommel=C('8a40c0'))),
    'feast_knife': ('dagger', dict(blade=_SILVER, guard=_GOLD, wl_hilt=C('8a1e2a'), wl_pommel=C('e03040'))),
    'ink_dagger': ('dagger', dict(blade=C('2a2a3a'), guard=C('6a5a8a'), wl_hilt=C('1a1420'), wl_drip=C('4060ff'), wl_pommel=C('4060ff'))),
    'nightfang': ('dagger', dict(blade=C('3a2a4a'), guard=C('8a50d0'), wl_hilt=C('1a1020'), wl_drip=C('c060ff'), wl_pommel=_VOID, dl=1)),
    'eclipse_fang': ('dagger', dict(blade=C('1e1a28'), guard=_GOLD, wl_hilt=C('3a1020'), wl_drip=C('ff9030'), wl_pommel=C('ff6020'), dl=1, wl_sparkle=True)),
    'bloody_stiletto': ('dagger', dict(blade=C('d0d4dc'), guard=C('6a1a22'), wl_hilt=C('3a1a1a'), wl_drip=C('d02030'), dl=1)),
    # 지팡이
    'oak_staff': ('staff', dict(gem=C('70c050'), wl_haft=C('7a5232'), wl_top='oak')),
    'crystal_staff': ('staff', dict(gem=C('90e0ff'), wl_haft=C('5a6a7a'), wl_top='crystal')),
    'arcane_staff': ('staff', dict(gem=C('c070ff'), wl_haft=C('3a2a4a'), wl_top='arcane')),
    'sage_staff': ('staff', dict(gem=C('60a0ff'), wl_haft=C('5a3a6a'), wl_top='sage')),
    'void_staff': ('staff', dict(gem=C('a060ff'), wl_haft=C('2a1e3a'), wl_top='void', dl=1)),
    'starfall_staff': ('staff', dict(gem=C('fff0a0'), wl_haft=C('2a3a6a'), wl_top='star', dl=2, wl_sparkle=True)),
    # 완드
    'apprentice_wand': ('wand', dict(gem=C('f0e0a0'), wl_haft=C('5a3a2a'), wl_cap=C('8a6a3a'), wl_top='orb')),
    'silver_wand': ('wand', dict(gem=C('80c0ff'), wl_haft=C('b0b8c8'), wl_cap=_SILVER, wl_top='orb', gem_size=4)),
    'rune_wand': ('wand', dict(gem=C('b070ff'), wl_haft=C('2a1e3a'), wl_cap=_GOLD, wl_top='rune')),
    'ghostlight_wand': ('wand', dict(gem=C('70ffc0'), wl_haft=C('d8d0b8'), wl_cap=C('5a6a5a'), wl_top='rune')),
    'crown_scepter': ('wand', dict(gem=C('ffd040'), wl_haft=_GOLD_D, wl_cap=C('8a1e2a'), wl_top='scepter', dl=1)),
    'lich_wand': ('wand', dict(gem=C('80ffe0'), wl_haft=_BONE, wl_cap=C('3a4a3a'), wl_top='skull')),
    'grimoire_wand': ('wand', dict(gem=C('a0e0ff'), wl_haft=C('3a2a5a'), wl_cap=C('8a50d0'), wl_top='book')),
}


def grip_frames(spec, g):
    two = g.get('two', False)
    caster = g.get('caster', False)
    ia, iw = g['idle']
    rows = []
    rows.append([dict(bob=b, arm=ia + a, wpn=iw + a // 2, phase=i, cape=1 if i % 2 else 0, hem=0, two=two)
                 for i, (b, a) in enumerate([(0, 0), (0, -3), (1, -5), (1, -3)])])
    run = []
    for p in RUN:
        q = dict(p)
        q['lean'] = 1
        if two:
            q['arm'] = ia + q['arm'] // 5
        q['wpn'] = (q['arm'] + 60) if g.get('run_wpn') is None else g['run_wpn'] + (q['arm'] - ia) // 3
        q['two'] = two
        run.append(q)
    rows.append(run)
    if two:
        rows.append([dict(legs=[(-3, 4), (2, 5)], arm=150, wpn=200, cape=5, hem=-1, hat_tip=-2, phase=2, two=True),
                     dict(legs=[(-4, 0), (4, 2)], arm=100, wpn=150, cape=-3, hem=1, hat_tip=2, phase=4, two=True)])
    else:
        rows.append([dict(legs=[(-3, 4), (2, 5)], arm=150, barm=-150, wpn=170, cape=5, hem=-1, hat_tip=-2, phase=2),
                     dict(legs=[(-4, 0), (4, 2)], arm=110, barm=-120, wpn=120, cape=-3, hem=1, hat_tip=2, phase=4)])
    atk = []
    for a in g['atk']:
        a = dict(a)
        a.setdefault('cape', 2)
        a['two'] = two
        atk.append(a)
    rows.append(atk)
    rows.append([dict(lean=-2, arm=-30, barm=-50, wpn=60, legs=[(-4, 0), (1, 1)], cape=-2, bob=1),
                 dict(lean=-1, arm=-10, barm=-40, wpn=70, legs=[(-3, 0), (2, 0)], cape=-1)])
    rows.append('dodge')
    sw = 175 if caster else 95
    rows.append(shoot_row(spec) or [dict(arm=95, wpn=sw, barm=-20, lean=1, glow=True, legs=[(-4, 0), (4, 0)], pull=0),
                 dict(arm=90, wpn=sw if caster else 90, barm=-10, lean=2, glow=True, legs=[(-4, 0), (4, 0)])])
    return rows


def make_player_grips(out, only=None):
    made = []
    for cid, wtypes in CHAR_WEAPONS.items():
        for wt in wtypes:
            g = GRIPS[wt]
            spec = dict(CHARS[cid])
            spec['weapon_fn'] = globals()[g['fn']]
            for k in ('wlen', 'ww', 'wback', 'gem_size', 'mace_r', 'axe_head', 'guard_w', 'guard_t', 'hilt'):
                spec.pop(k, None)
            # 큰 무기가 칸 밖으로 잘리지 않게 프레임을 96x96 으로 키운다 (발은 가운데에서 같은 거리)
            spec['F'] = GRIP_F
            spec['ground'] = PLAYER['ground'] + (GRIP_F - F) // 2
            spec.update(g.get('over', {}))
            if wt in WEAPON_BLADE:
                spec['blade'] = WEAPON_BLADE[wt]
            if 'gem' not in spec:
                spec['gem'] = C('50e0ff')
            spec['grip'] = g
            path = os.path.join(out, 'player_%s_%s.png' % (cid, wt))
            make_player(spec, path)
            made.append(os.path.basename(path))
            # 같은 종류의 무기 아이템마다 따로 (아이템 번호가 종류 이름과 같으면 종류 시트를 그 그림으로 덮어씀)
            for iid, (iwt, look) in WEAPON_LOOKS.items():
                if iwt != wt or (only and iid not in only):
                    continue
                ispec = dict(spec)
                look = dict(look)
                dl = look.pop('dl', 0)
                ispec.update(look)
                ispec['wlen'] = spec.get('wlen', 11) + dl * (2 if wt in ('greatsword', 'staff') else 1)
                ipath = os.path.join(out, 'player_%s_%s.png' % (cid, iid))
                make_player(ispec, ipath)
                if os.path.basename(ipath) not in made:
                    made.append(os.path.basename(ipath))
    return made


def dodge_frames(spec):
    # 웅크린 자세를 90도씩 돌려 구르는 모습
    base = humanoid(spec, dict(crouch=8, legs=[(1, 2), (4, 1)], arm=110, barm=90, wpn=100, lean=3, weapon=False, cape=-4, hem=1))
    out = []
    pivot = (spec.get('F', F) // 2, spec['ground'] - 9)
    for k in range(4):
        out.append(base.rotate(-90 * k, resample=Image.NEAREST, center=pivot))
    return out


def build_sheet(frames_rows, cols):
    fs = frames_rows[0][0].size[0]
    sheet = Image.new('RGBA', (fs * cols, fs * len(frames_rows)), (0, 0, 0, 0))
    for r, row in enumerate(frames_rows):
        for c, im in enumerate(row):
            sheet.paste(im, (c * fs, r * fs))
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
    for kind, r in (('walk', walk), ('wind', wind), ('atk', atk), ('hurt', hurt)):
        for i, p in enumerate(r):
            p['kind'] = kind
            p['i'] = i
            p.update(spec.get('pose_add', {}))
    rows = [[humanoid(spec, p) for p in r] for r in (walk, wind, atk, hurt)]
    build_sheet(rows, 4).save(path)


# ------------------------------------------------------------------ 캐릭터 정의
PLAYER = dict(ground=38, leg=10, torso=9, head=8, tw=8, arm=7)
ENEMY = dict(ground=34, leg=8, torso=7, head=7, tw=8, arm=6)

CHARS = {
    'arden': dict(PLAYER, head_fn=head_knight, weapon_fn=wpn_sword, shoot='bow',
                  helm=C('b8c0cc'), plume=C('3a5bbf'), body=C('9aa4b4'), tabard=C('2e4a9a'), belt=C('5a3a22'),
                  legs=C('5a6070'), boots=C('4a3424'), sleeve=C('8890a0'), hand=C('7a6a5a'),
                  cape=C('24346e'), blade=C('d8e0ec'), guard=C('c8a040')),
    'borg': dict(PLAYER, tw=10, head_fn=head_horned, weapon_fn=wpn_axe, axe_head=7, wlen=11,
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


# ================================================================== 2026-12-18 새 플레이어 도트
# 손으로 찍은 머리·몸통 격자(14칸 x 20줄) + 빛(왼쪽 위)에 맞춰 명암을 넣은 팔다리·망토·로브.
# 자세 사전(legs/arm/barm/wpn/lean/crouch/two/archer ...)은 예전 humanoid 와 같아서 무기 종류·아이템 시트도 그대로 만든다.
# 캐릭터 스펙에 'hero' 키가 있으면 humanoid 가 이쪽으로 그린다. 옷 색을 바꾸면 player.gd PALETTE_SLOTS 도 고칠 것

LIGHT = (-0.6, -0.8)


def _px(img, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < img.width and 0 <= y < img.height and c is not None:
        img.putpixel((x, y), c)


def limb(img, p0, p1, w, tones):
    """p0 → p1 굵은 마디. tones = (밝음, 중간, 어둠). 빛은 왼쪽 위"""
    hi, mid, lo = tones
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy) or 1e-6
    ux, uy = dx / L, dy / L
    nx, ny = -uy, ux
    lit = nx * LIGHT[0] + ny * LIGHT[1]
    r = w / 2.0
    for y in range(int(min(p0[1], p1[1]) - r - 1), int(max(p0[1], p1[1]) + r + 2)):
        for x in range(int(min(p0[0], p1[0]) - r - 1), int(max(p0[0], p1[0]) + r + 2)):
            vx, vy = x - p0[0], y - p0[1]
            t = max(0.0, min(L, vx * ux + vy * uy))
            ex, ey = vx - t * ux, vy - t * uy
            if ex * ex + ey * ey <= r * r + 0.2:
                side = (ex * nx + ey * ny) * (1 if lit > 0 else -1)
                c = hi if side > r * 0.35 else (lo if side < -r * 0.3 else mid)
                _px(img, x, y, c)


def ik(hip, foot, l1, l2, fwd=1):
    dx, dy = foot[0] - hip[0], foot[1] - hip[1]
    D = math.hypot(dx, dy)
    D2 = min(D, l1 + l2 - 0.01)
    a = (l1 * l1 - l2 * l2 + D2 * D2) / (2 * D2) if D2 > 0 else 0
    h = math.sqrt(max(0.0, l1 * l1 - a * a))
    ux, uy = (dx / D, dy / D) if D > 0 else (0, 1)
    mx, my = hip[0] + ux * a, hip[1] + uy * a
    # 무릎은 앞(+x)으로
    px, py = -uy, ux
    if px * fwd < 0:
        px, py = -px, -py
    knee = (mx + px * h, my + py * h)
    return knee, (hip[0] + ux * D2, hip[1] + uy * D2)


def grid(img, rows, legend, ox, oy):
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            c = legend.get(ch)
            if c is not None:
                _px(img, ox + i, oy + j, c)


def ramp(c, k=(1.25, 1.0, 0.72)):
    return tuple((min(255, int(c[0] * f)), min(255, int(c[1] * f)), min(255, int(c[2] * f)), 255) for f in k)


def boot(img, ankle, tones, small=False):
    hi, mid, lo = tones
    x, y = int(round(ankle[0])), int(round(ankle[1]))
    if small:
        for dx, dy, c in ((-1, 0, hi), (0, 0, mid), (-1, 1, mid), (0, 1, mid), (1, 1, mid), (2, 1, lo)):
            _px(img, x + dx, y + dy + 1, c)
        return
    pts = [(-1, 0, hi), (0, 0, mid), (1, 0, lo),
           (-1, 1, hi), (0, 1, mid), (1, 1, mid), (2, 1, lo),
           (-1, 2, mid), (0, 2, mid), (1, 2, mid), (2, 2, mid), (3, 2, lo)]
    for dx, dy, c in pts:
        _px(img, x + dx, y + dy, c)


def hero_draw(s, pose):
    fs = s.get('F', F)
    img = Image.new('RGBA', (fs, fs), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    H = s['hero']
    g = s['ground'] - pose.get('hover', 0)
    cx = fs // 2 + pose.get('x', 0)
    bob = pose.get('bob', 0)
    crouch = pose.get('crouch', 0)
    lean = pose.get('lean', 0)
    hip_y = g - H.get('leg_h', 13) + bob + crouch
    rows = H['grid']
    gw = H.get('gw', 14)
    gx = cx - gw // 2 + lean
    gy = hip_y - (len(rows) - 1)
    fsh = (gx + H['fsh'][0], gy + H['fsh'][1])
    bsh = (gx + H['bsh'][0], gy + H['bsh'][1])
    arm_len = H.get('arm_len', 8.5)

    # 뒤쪽 팔
    bh = vec_to(bsh, pose.get('barm', -15), arm_len)
    if pose.get('two'):
        av = vec(pose.get('arm', 20), arm_len)
        gv = vec(pose.get('wpn', 0) + 180, 2.5)
        bh = (fsh[0] + av[0] + gv[0], fsh[1] + av[1] + gv[1])
    if not pose.get('archer'):
        arm(img, bsh, bh, H, back=True)

    if 'back_fn' in s and s['back_fn']:
        s['back_fn'](d, s, (gx + 3, gy + H['bsh'][1] - 1, gw - 5, hip_y, g, cx), pose)
    # 망토
    if 'cape' in H:
        cape(img, H, gx, gy, g, pose)

    # 다리
    legs = pose.get('legs', [(-2, 0), (2, 0)])
    if not H.get('is_robe'):
        for i, (dx, lift) in enumerate(legs):
            back = i == 0
            hip = (cx - 1.5 + (0 if back else 2.5) + lean * 0.5, hip_y + 0.5)
            ankle = (cx + dx, g - 3 - lift)
            l1, l2 = H.get('thigh', 5.6), H.get('shin', 5.4)
            knee, ank = ik(hip, ankle, l1, l2)
            pal = H['leg_back'] if back else H['leg']
            limb(img, hip, knee, H.get('thigh_w', 3.6), pal)
            limb(img, knee, ank, H.get('shin_w', 3.1), pal)
            boot(img, ank, H['boot_back'] if back else H['boot'], H.get('small_boot', False))
            if 'knee' in H and not back:
                _px(img, knee[0] + 1, knee[1], H['knee'])
    else:
        robe(img, H, gx, gy, g, legs, pose)

    # 몸통과 머리
    tip = pose.get('hat_tip', 0)
    if tip and H.get('hat_rows'):
        n = H['hat_rows']
        grid(img, rows[:n], H['L'], gx - tip // 2, gy)
        grid(img, rows[n:], H['L'], gx, gy + n)
    else:
        grid(img, rows, H['L'], gx, gy)
    if 'scarf' in H:
        scarf(img, H, gx, gy, pose)
    if H.get('plume'):
        boss_plume(img, H, gx, gy, pose)
    if H.get('crown'):
        boss_crown(img, H, gx, gy)

    if pose.get('archer'):
        hx = gx + H['face'][0] - 5
        hy = gy + H['face'][1] - 5
        tw = 8
        archer_arms(d, archer_spec(s), pose, fsh[0] - tw + 2, tw, fsh[1] - 2, hx, hy)
        return outline(img, False)

    av = vec(pose.get('arm', 20), arm_len)
    hand = (fsh[0] + av[0], fsh[1] + av[1])
    if pose.get('weapon', True):
        wfn = pose.get('weapon_override', s['weapon_fn'])
        wfn(d, s, hand, pose.get('wpn', pose.get('arm', 20) + 50), pose)
    if pose.get('two'):
        _hand(img, bh, H['skin_back'])
    arm(img, fsh, hand, H, back=False)
    if H.get('pauldron'):
        pauldron(img, fsh, H['pauldron'])
    if 'front_fn' in s and s['front_fn']:
        s['front_fn'](d, s, hand, pose)
    return outline(img, False)


def boss_plume(img, H, gx, gy, pose):
    hi, mid, lo = H['plume']
    sway = pose.get('cape', 0) * 0.4
    x0, y0 = gx + 12, gy - 1
    for i in range(12):
        t = i / 11.0
        x = x0 - i * 1.0 - sway * t
        y = y0 - 2 + t * t * 9
        for w in range(3 if i < 8 else 2):
            _px(img, x, y + w, hi if w == 0 else (mid if w == 1 else lo))


def boss_crown(img, H, gx, gy):
    gold, dk, gem = H['crown']
    x0, y0 = gx + 8, gy + 1
    for x in range(10):
        _px(img, x0 + x, y0, dk)
        _px(img, x0 + x, y0 - 1, gold)
    for k in (0, 3, 6, 9):
        _px(img, x0 + k, y0 - 2, gold)
        _px(img, x0 + k, y0 - 3, light(gold, 0.4))
    _px(img, x0 + 4, y0 - 1, gem)
    _px(img, x0 + 5, y0 - 1, gem)


def pauldron(img, at, tones):
    hi, mid, lo = tones
    cx, cy = at[0], at[1] - 1
    for y in range(-3, 4):
        for x in range(-4, 5):
            if x * x / 18.0 + y * y / 10.0 <= 1.0:
                c = mid
                if x + y < -3:
                    c = hi
                elif x + y > 2 or y > 1:
                    c = lo
                _px(img, cx + x, cy + y, c)


def archer_spec(s):
    H = s['hero']
    q = dict(s)
    q['sleeve'] = H['arm'][1]
    q['hand'] = H['skin']
    q['limb'] = 3
    return q


def vec_to(p, ang, ln):
    v = vec(ang, ln)
    return (p[0] + v[0], p[1] + v[1])


def _hand(img, p, c):
    for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1)):
        _px(img, p[0] + dx - 0.5, p[1] + dy - 0.5, c)


def arm(img, sh, hand, H, back):
    pal = H['arm_back'] if back else H['arm']
    dx, dy = hand[0] - sh[0], hand[1] - sh[1]
    L = math.hypot(dx, dy) or 1
    # 팔꿈치는 아래·뒤로 살짝 굽힌다
    mx, my = sh[0] + dx * 0.52, sh[1] + dy * 0.52
    px, py = -dy / L, dx / L
    if py < 0 or (abs(py) < 0.2 and px > 0):
        px, py = -px, -py
    el = (mx + px * 1.0, my + py * 1.0)
    limb(img, sh, el, H.get('arm_w', 3.2), pal)
    cuff = H.get('cuff_back' if back else 'cuff')
    limb(img, el, hand, H.get('fore_w', 2.9), H['fore_back'] if back else H['fore'])
    if cuff:
        _px(img, hand[0] - dx / L * 1.5, hand[1] - dy / L * 1.5, cuff)
    _hand(img, hand, H['skin_back'] if back else H['skin'])


def cape(img, H, gx, gy, g, pose):
    hi, mid, lo, deep = H['cape']
    sway = pose.get('cape', 0)
    top = gy + H['cape_top']
    x0 = gx + H['cape_x']
    bot = g - 2 - max(0, sway) // 2
    hgt = bot - top
    for j in range(hgt + 1):
        t = j / max(1, hgt)
        left = x0 - 1 - t * (3 + sway * 0.9) + math.sin(t * 3 + pose.get('phase', 0)) * 0.6 * t
        right = x0 + 4 - t * 1.0 - sway * 0.25 * t
        for x in range(int(round(left)), int(round(right)) + 1):
            c = mid
            if x <= left + 0.6:
                c = deep
            elif x <= left + 1.6:
                c = lo
            elif x >= right - 0.5 and j < 3:
                c = hi
            if j == hgt:
                c = deep
            # 주름 하나
            if abs(x - (left + (right - left) * 0.55)) < 0.5 and j > 3:
                c = lo
            _px(img, x, top + j, c)


def robe(img, H, gx, gy, g, legs, pose):
    hi, mid, lo, deep = H['robe']
    trim = H.get('trim')
    top = gy + H['robe_top']
    sw = pose.get('hem', 0)
    hgt = g - 1 - top
    for j in range(hgt + 1):
        t = j / max(1, hgt)
        left = gx + H.get('robe_l', 4) - t * 2.6 + sw * t
        right = gx + H.get('robe_r', 10) + t * 2.4 + sw * t
        for x in range(int(round(left)), int(round(right)) + 1):
            u = (x - left) / max(1, right - left)
            c = mid
            if u < 0.18:
                c = deep
            elif u < 0.36:
                c = lo
            elif u > 0.8 and j < hgt * 0.6:
                c = hi
            if abs(u - 0.6) < 0.07 and j > 2:
                c = lo
            if j >= hgt - 1 and trim:
                c = trim if j == hgt - 1 else dark(trim, 0.7)
            _px(img, x, top + j, c)
    # 치맛자락 아래로 발끝
    for i, (dx, lift) in enumerate(legs):
        bt = H['boot_back'] if i == 0 else H['boot']
        x = gx + H.get('gw', 14) // 2 + dx
        _px(img, x + 1, g - 1 - lift // 2, bt[1])
        _px(img, x + 2, g - 1 - lift // 2, bt[2])


def scarf(img, H, gx, gy, pose):
    a, b = H['scarf']
    ox, oy = gx + H['scarf_at'][0], gy + H['scarf_at'][1]
    ph = pose.get('phase', 0)
    cp = pose.get('cape', 0)
    for i in range(7):
        x = ox - i - (cp * i) // 6
        droop = max(0.3, 1.2 - cp * 0.25)
        y = oy + int(round(math.sin(ph + i * 0.9) * 1.0 + i * droop * 0.55))
        _px(img, x, y, a if i % 2 else b)
        _px(img, x, y + 1, b)
        if i < 3:
            _px(img, x, y - 1, a)


def T(*hexes):
    return tuple(C(h) for h in hexes)


# ---------------- 아르덴: 푸른 깃 투구의 기사
ARDEN = dict(
    grid=[
        "...uttppp.....",
        ".quttpp.hWh...",
        "qutt..mhWhhh..",
        "qut..kmhhhhhh.",
        "qu...kmhhvvvv.",
        "q....kmhhhhvh.",
        ".....knmhhhhh.",
        ".....Kknmmmmk.",
        "......KkkkkK..",
        ".....KknmmkK..",
        "...Kkmhhhmhh..",
        "..Kkmhtppmhhh.",
        "..kmhutppmhhk.",
        "..kmnutppnmk..",
        "..knnutppnk...",
        "..Kn.utpptk...",
        "..K..utpptK...",
        "...BbbbgGbbB..",
        "...kuttpptk...",
        "...KGuttpGk...",
    ],
    L={'W': C('eef2f8'), 'h': C('b8c0cc'), 'm': C('9aa4b4'), 'n': C('8890a0'), 'k': C('5a6070'), 'K': C('3a3e48'),
       'v': C('140f1a'), 'p': C('3a5bbf'), 't': C('2e4a9a'), 'u': C('24346e'), 'q': C('19244d'),
       'g': C('e8c050'), 'G': C('a07828'), 'b': C('6a4428'), 'B': C('3e2616')},
    fsh=(10, 11), bsh=(5, 11), face=(11, 4),
    leg=T('9aa4b4', '737b87', '4a5060'), leg_back=T('737b87', '5a6070', '3a3e48'),
    boot=T('80868e', '5a6070', '3a3e48'), boot_back=T('5a6070', '3a3e48', '262830'),
    arm=T('b8c0cc', '8890a0', '5a6070'), arm_back=T('737b87', '5a6070', '3a3e48'),
    fore=T('b3bac6', '80868e', '5a6070'), fore_back=T('737b87', '5a6070', '3a3e48'),
    skin=C('80868e'), skin_back=C('5a6070'), cuff=C('e8c050'), knee=C('eef2f8'),
    cape=T('3a5bbf', '2e4898', '24346e', '19244d'), cape_top=10, cape_x=3,
)

# ---------------- 보르크: 뿔 투구와 털 망토의 전사
BORG = dict(
    grid=[
        ".o..........o.",
        ".Oo........oO.",
        "..OP..mhhW.P..",
        "...PkmhhhhhP..",
        ".....Kkmmmmmk.",
        ".....RzsSSekS.",
        ".....RzssssSs.",
        "......Rrrrrrs.",
        "......Rrrrrry.",
        "...fFf.Rrrry..",
        "..fFFfffRrfF..",
        ".xFfFxcttcxFf.",
        ".xFxccctccct..",
        "..uccttttccu..",
        "..ucttttcctu..",
        "..utttttttcu..",
        "..utt.tttcu...",
        "..bbbbgGbbbb..",
        "..uttctcttu...",
        "..utt.uttu....",
    ],
    L={'S': C('e8b48c'), 's': C('c08a64'), 'z': C('9a6a4a'), 'Z': C('6e4632'), 'e': C('1e1418'),
       'r': C('9a5630'), 'R': C('6a3a20'), 'y': C('4a2414'),
       'W': C('c4c8d0'), 'h': C('8a8e98'), 'm': C('6a6e78'), 'k': C('4a4d54'), 'K': C('30323a'),
       'o': C('f4ead0'), 'O': C('e0d4b0'), 'P': C('a89a78'),
       'f': C('8e7050'), 'F': C('6e5238'), 'x': C('4d3927'),
       'c': C('9a4a36'), 't': C('7a3a2a'), 'u': C('5b2b1f'), 'b': C('3a2414'), 'g': C('d8b048'), 'G': C('8a6a28')},
    fsh=(10, 11), bsh=(4, 11), face=(11, 5), arm_w=3.8, fore_w=3.4,
    leg=T('6e5442', '4e3a2a', '33251a'), leg_back=T('4e3a2a', '3a2a1e', '24180f'),
    boot=T('6e5238', '4d3927', '2e2016'), boot_back=T('4d3927', '33251a', '1e140c'),
    arm=T('e0a880', 'c08a64', '8a5a3a'), arm_back=T('a07050', '8a5a3a', '5e3a24'),
    fore=T('e0a880', 'c08a64', '8a5a3a'), fore_back=T('a07050', '8a5a3a', '5e3a24'),
    skin=C('6e5238'), skin_back=C('4d3927'), cuff=C('6e5238'),
)

# ---------------- 리젤: 고깔모자의 마법사
LISEL = dict(
    grid=[
        "..wA..........",
        "...wAa........",
        "....wAAa......",
        "....wAAAa.....",
        "...wAggggA....",
        ".wwAAAAAAAAAa.",
        "...HhhlhhsSs..",
        "..HHhhhssesS..",
        "..HHhh.sssSs..",
        "..Hhh..cSs....",
        "..HHRrcccrp...",
        "..HhRrrcrppp..",
        "..HRRrrjrrpp..",
        "...RRrrrrrp...",
        "...qRrrrrrp...",
        "...qRggGgRp...",
        "..............",
        "..............",
        "..............",
        "..............",
    ],
    L={'a': C('5a3e9e'), 'A': C('3e2a6e'), 'w': C('2b1d4d'), 'g': C('d4aa40'), 'G': C('8a6a20'),
       'l': C('ece0fc'), 'h': C('c4b0e8'), 'H': C('9a84c8'), 's': C('f6dcc8'), 'S': C('e0b8a0'), 'e': C('3a2a70'),
       'c': C('e8e0f0'), 'p': C('7454b8'), 'r': C('54388e'), 'R': C('3f2a6a'), 'q': C('2b1d4d'), 'j': C('50e0ff')},
    fsh=(9, 11), bsh=(5, 11), face=(10, 7), hat_rows=4, is_robe=True, robe_top=15,
    robe_c=None,
    leg=T('54388e', '3f2a6a', '2b1d4d'), leg_back=T('3f2a6a', '2b1d4d', '1d152b'),
    boot=T('4a3a5e', '2a1e3e', '1d152b'), boot_back=T('2a1e3e', '1d152b', '120c1c'),
    arm=T('7454b8', '54388e', '3f2a6a'), arm_back=T('3f2a6a', '322155', '1d152b'),
    fore=T('7454b8', '54388e', '3f2a6a'), fore_back=T('3f2a6a', '322155', '1d152b'),
    skin=C('f6dcc8'), skin_back=C('c8a088'), cuff=C('d4aa40'),
    robe=T('7454b8', '54388e', '3f2a6a', '2b1d4d'), trim=C('d4aa40'),
)

# ---------------- 이안: 두건과 붉은 목도리의 도적
IAN = dict(
    grid=[
        "..............",
        "......OOo.....",
        ".....QOOoo....",
        "....QOOOooo...",
        "...QQOOffffo..",
        "...QOOffefeO..",
        "...QOOffffO...",
        "...QQORRrrr...",
        "..QQQRRRrrR...",
        "..QQ.yRRRy....",
        "..QQCcccccc...",
        "..QQCcDccbcc..",
        "...QCcDcbccC..",
        "...XCcDbcccC..",
        "...XCcbDccC...",
        "...XCbcDccC...",
        "...XCcccccC...",
        "...bbbgbbbb...",
        "...CDccccDC...",
        "...DD.cccD....",
    ],
    L={'o': C('56644e'), 'O': C('3a4436'), 'Q': C('282f25'), 'X': C('1a1f18'), 'f': C('201820'), 'e': C('f0e070'),
       'r': C('d03a40'), 'R': C('b02a30'), 'y': C('7a1a22'),
       'c': C('7a5a40'), 'C': C('5a4030'), 'D': C('3e2c20'), 'b': C('2a1a12'), 'g': C('a0a0a8')},
    fsh=(9, 11), bsh=(5, 11), face=(10, 5),
    leg=T('4a4642', '34302e', '221f1e'), leg_back=T('34302e', '262322', '161413'),
    boot=T('4a3828', '2a2018', '1a130e'), boot_back=T('2a2018', '1a130e', '100b08'),
    arm=T('56644e', '3a4436', '282f25'), arm_back=T('3a4436', '282f25', '1a1f18'),
    fore=T('7a5a40', '5a4030', '3e2c20'), fore_back=T('5a4030', '3e2c20', '2a1e14'),
    skin=C('6a5040'), skin_back=C('4a3628'), cuff=C('3e2c20'),
    scarf=(C('d03a40'), C('8a1e26')), scarf_at=(5, 8),
)

CHAR_HERO = {'arden': ARDEN, 'borg': BORG, 'lisel': LISEL, 'ian': IAN}

for _k, _h in CHAR_HERO.items():
    CHARS[_k]['hero'] = _h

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



# ================================================================== 2026-12-18 새 사람형 적 도트
# 예전 적 스펙(색 키: helm/hood/bone/skin, body, tabard, belt, legs, boots, sleeve, hand, eye, mask ...)에서
# 머리 틀(EH_HEADS) + 몸통 틀(EH_TORSOS) 격자(12칸 x 13줄)를 골라 hero_draw 로 그린다. 시트 배치는 그대로 (make_enemy)
# 격자 글자: 1 밝음 2 중간 3 어둠 (머리 색) / F 그늘 E 눈 M 입·가리개 K 장식(깃털·뿔) / a b c 몸통 밝음·중간·어둠
#            T t 겉옷(tabard) 밝음·어둠 / B 허리띠 X 버클 / r 갈비 틈
EH_HEADS = {
    'helm': ["....K11.....",
             "...1112223..",
             "...12FFEF3..",
             "...1222223..",
             "...3222233..",
             "....33333..."],
    'hood': ["....1122....",
             "...1122223..",
             "..1122FFF2..",
             "..122FEFE2..",
             "..1222MMM3..",
             "..3332MM3..."],
    'skull': ["....1112....",
              "...1111223..",
              "...12FE1FE..",
              "...122212F..",
              "....2M2M2...",
              "....3M3M3..."],
    'bald': ["....1112....",
             "...1112223..",
             "...112E22E..",
             "...1222222..",
             "....222MM3..",
             "....3333...."],
    'cage': ["....K11.....",
             "...1112223..",
             "...1F2F2F3..",
             "...1FEF2F3..",
             "...3F2F2F3..",
             "....33333..."],
    'hat': ["....KK......",
            "...K1K......",
            "..K111K.....",
            "KK11111KKK..",
            "....FFSSE...",
            "....FSSSS..."],
    'ragged': ["...KKKKK....",
               "..KK1112....",
               "..K112E2E...",
               "..K12222M...",
               "...1222M3...",
               "....333....."],
}
EH_TORSOS = {
    'armor': ["...1122223..",
              "..aabTTbbc..",
              "..abbTtbbc..",
              "..abbTtbc...",
              "..cbbTtbc...",
              "..BBBBXBB...",
              "..cbTtbbc..."],
    'tunic': ["...aabbbc...",
              "..aabbbbbc..",
              "..abbbbbbc..",
              "..abbbbbc...",
              "..cbbbbbc...",
              "..BBBBXBB...",
              "..cbbbbbc..."],
    'ribs': ["....a1b1....",
             "...a1r1r1...",
             "...arararc..",
             "...a1r1r1...",
             "....rarb....",
             "....BBBB....",
             "....b..b...."],
    'robe': ["...aabbbc...",
             "..aabbTbbc..",
             "..abbbTbbc..",
             "..abbbTbc...",
             "..cbbBXBc...",
             "............",
             "............"],
}
_HEAD_OF = {'head_knight': 'helm', 'head_skull_helm': 'helm', 'head_hood': 'hood', 'head_cowl': 'hood',
            'head_skull': 'skull', 'head_bald': 'bald', 'head_cage': 'cage', 'head_mage': 'hat', 'head_witch': 'hat',
            'head_ragged': 'ragged', 'head_horned': 'helm'}


def _tri(c, hi=0.28, lo=0.66):
    return (light(c, hi), c, dark(c, lo))


def enemy_hero(s):
    hk = _HEAD_OF.get(s['head_fn'].__name__)
    if hk is None:
        return None
    if s.get('robe'):
        tk = 'robe'
    elif s.get('torso_fn') is torso_ribs:
        tk = 'ribs'
    elif 'tabard' in s:
        tk = 'armor'
    else:
        tk = 'tunic'
    head_c = s.get('helm') or s.get('hood') or s.get('bone') or s.get('skin') or s.get('hat')
    if hk == 'hat':
        head_c = s['hat']
    h1, h2, h3 = _tri(head_c)
    body = s['body']
    a, b, c = _tri(body, 0.22, 0.7)
    tab = s.get('tabard', s.get('trim', body))
    eye = s.get('eye', C('ff4030'))
    mask = s.get('mask', s.get('scarf', dark(head_c, 0.5)))
    if hk == 'skull':
        mask = dark(head_c, 0.45)
    if hk in ('bald', 'ragged'):
        mask = dark(head_c, 0.55)
    acc = s.get('plume', s.get('horn', s.get('hair', s.get('trim', h3))))
    if hk == 'hat':
        acc = s['hat']
        h1, h2, h3 = _tri(s.get('trim', s['hat']), 0.2, 0.7)
    L = {'1': h1, '2': h2, '3': h3, 'F': C('16101a'), 'E': eye, 'M': mask, 'K': acc,
         'a': a, 'b': b, 'c': c, 'T': light(tab, 0.15), 't': dark(tab, 0.78), 'B': s.get('belt', C('2a1a14')),
         'X': s.get('guard', C('b09040')), 'r': C('1a1418'), 'S': s.get('skin', C('d8c0b0'))}
    if tk == 'ribs':
        L['a'], L['b'], L['c'] = _tri(s['bone'] if 'bone' in s else body, 0.2, 0.7)
        L['1'] = light(s.get('bone', body), 0.3)
    grid = EH_HEADS[hk] + EH_TORSOS[tk]
    if s.get('cape') and tk != 'robe':
        cape = s['cape']
    else:
        cape = None
    legs = s['legs']
    boots = s['boots']
    sl = s['sleeve']
    thin = tk == 'ribs'
    H = dict(grid=grid, L=L, gw=12, fsh=(8, 7), bsh=(4, 7), face=(8, 3), arm_len=7.0,
             leg_h=10, thigh=4.6, shin=4.4, thigh_w=2.2 if thin else 3.2, shin_w=1.8 if thin else 2.8,
             arm_w=2.0 if thin else 2.8, fore_w=1.8 if thin else 2.5,
             leg=_tri(legs, 0.25, 0.68), leg_back=_tri(dark(legs, 0.72), 0.2, 0.68),
             boot=_tri(boots, 0.3, 0.6), boot_back=_tri(dark(boots, 0.7), 0.25, 0.6),
             arm=_tri(sl, 0.25, 0.66), arm_back=_tri(dark(sl, 0.7), 0.2, 0.66),
             fore=_tri(sl, 0.25, 0.66), fore_back=_tri(dark(sl, 0.7), 0.2, 0.66),
             skin=s['hand'], skin_back=dark(s['hand'], 0.7), small_boot=True)
    if cape is not None:
        H.update(cape=(light(cape, 0.2), cape, dark(cape, 0.72), dark(cape, 0.5)), cape_top=7, cape_x=2)
    if tk == 'robe':
        H.update(is_robe=True, robe_top=11, robe=(light(body, 0.22), body, dark(body, 0.72), dark(body, 0.5)),
                 trim=s.get('trim'), robe_l=3, robe_r=8)
    if 'scarf' in s and hk == 'hood':
        H.update(scarf=(s['scarf'], dark(s['scarf'], 0.65)), scarf_at=(4, 6))
    return H


ENEMY_HERO_READY = True


def _enemy_heroes():
    for _k, _s in ENEMIES.items():
        if 'head_fn' in _s and 'body_fn' not in _s and 'hero' not in _s:
            _h = enemy_hero(_s)
            if _h is not None:
                _s['hero'] = _h

# ================================================================== 생존자 NPC (은신처)
# 사용법: python3 tools/make_sprites.py assets/sprites npc   (NPC 시트만 다시 그린다)
# NPC 시트: 48x48 프레임, 4열 x 3행 (서기 4, 말하기 4, 웅크림 2). 오른쪽을 보는 그림
def head_nun(d, s, x, y, pose):
    v = s['veil']
    rect(d, x - 1, y, 8, 9, v)                                 # 뒤로 늘어진 베일
    rect(d, x - 2, y + 3, 2, 7, dark(v, 0.8))
    rect(d, x + 1, y + 2, 6, 5, s['skin'])
    rect(d, x + 1, y + 1, 7, 1, s['band'])                     # 흰 머리띠
    rect(d, x + 5, y + 4, 1, 1, (40, 30, 40, 255))
    rect(d, x + 4, y + 6, 2, 1, dark(s['skin'], 0.7))


def head_hair(d, s, x, y, pose):
    k = s['skin']
    rect(d, x, y + 1, 7, 6, k)
    rect(d, x, y + 1, 1, 6, dark(k, 0.7))
    rect(d, x + 5, y + 3, 1, 1, s.get('eye', (30, 20, 20, 255)))
    h = s['hair']
    style = s.get('style', 'short')
    if style == 'bald':
        rect(d, x + 1, y, 5, 1, k)
        rect(d, x - 1, y + 2, 2, 3, h)                          # 옆머리만
    elif style == 'messy':
        rect(d, x - 1, y - 1, 8, 3, h)
        rect(d, x - 1, y + 2, 2, 4, h)
        rect(d, x + 1, y - 2, 1, 1, h)
        rect(d, x + 4, y - 2, 1, 1, h)
    else:
        rect(d, x, y - 1, 7, 2, h)
        rect(d, x - 1, y, 2, 5, h)
    if 'beard' in s:
        rect(d, x + 2, y + 5, 5, 3, s['beard'])
        rect(d, x + 3, y + 8, 3, 1, dark(s['beard'], 0.8))
    else:
        rect(d, x + 4, y + 6, 2, 1, dark(k, 0.6))
    if 'cap' in s:                                              # 병사 철모
        c = s['cap']
        rect(d, x - 1, y - 1, 9, 3, c)
        rect(d, x - 1, y - 1, 9, 1, light(c, 0.4))
        rect(d, x - 2, y + 1, 11, 1, dark(c, 0.75))
    if 'hat' in s:                                              # 견습 마법사 뾰족 모자
        hat = s['hat']
        rect(d, x - 2, y, 11, 2, hat)
        rect(d, x - 2, y + 1, 11, 1, s['trim'])
        tip = pose.get('hat_tip', 0)
        poly(d, [(x, y), (x + 6, y), (x - 2 - tip, y - 7)], hat)


def wpn_empty(d, s, hand, ang, pose):
    pass


def wpn_hammer(d, s, hand, ang, pose):
    v = vec(ang, 8)
    tip = (hand[0] + v[0], hand[1] + v[1])
    line(d, hand, tip, C('6b4a2c'), 2)
    side = vec(ang + 90, 1)
    head = s.get('blade', C('8a8e98'))
    for k in range(-2, 3):
        rect(d, tip[0] + side[0] * k - 1, tip[1] + side[1] * k - 1, 3, 3, head)


def wpn_lantern(d, s, hand, ang, pose):
    hy = hand[1] + 2
    line(d, hand, (hand[0], hy), C('5a4632'), 1)
    rect(d, hand[0] - 2, hy, 5, 5, C('ffc860'))
    rect(d, hand[0] - 2, hy, 5, 1, C('4a3a2a'))
    rect(d, hand[0] - 1, hy + 1, 3, 3, C('fff0b0'))


def wpn_book(d, s, hand, ang, pose):
    rect(d, hand[0] - 1, hand[1] - 3, 5, 6, s.get('book', C('7a2a2a')))
    rect(d, hand[0] + 3, hand[1] - 3, 1, 6, C('e8dcc0'))


def wpn_spear_npc(d, s, hand, ang, pose):
    line(d, (hand[0], hand[1] + 8), (hand[0], hand[1] - 18), C('6b4a2c'), 1)
    poly(d, [(hand[0] - 1, hand[1] - 18), (hand[0] + 1, hand[1] - 18), (hand[0], hand[1] - 23)], C('c4ccd6'))


def torso_apron(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    rect(d, tx + 2, sh_y + 2, tw - 3, hip_y - sh_y + 3, s['apron'])
    rect(d, tx + 2, sh_y + 2, tw - 3, 1, dark(s['apron'], 0.7))


def torso_cross(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    mx = tx + tw // 2
    rect(d, mx, sh_y + 2, 1, 5, s['band'])
    rect(d, mx - 1, sh_y + 3, 3, 1, s['band'])


NPC_BASE = dict(ground=38, leg=10, torso=9, head=8, tw=8, arm=7)
NPC_KID = dict(ground=38, leg=7, torso=7, head=8, tw=7, arm=5)

NPCS = {
    # 수녀 마르타: 은신처를 지키는 사람
    'marta': dict(NPC_BASE, head_fn=head_nun, weapon_fn=wpn_lantern, robe=True, torso_fn=torso_cross,
                  veil=C('24202c'), band=C('e8e4dc'), skin=C('e4c4ac'), body=C('2e2a38'), trim=C('8a8270'),
                  belt=C('4a3a2a'), legs=C('2e2a38'), boots=C('1e1a22'), sleeve=C('2e2a38'), hand=C('e4c4ac')),
    # 대장장이 고드윈
    'godwin': dict(NPC_BASE, tw=10, head_fn=head_hair, weapon_fn=wpn_hammer, torso_fn=torso_apron, style='bald',
                   skin=C('c89474'), hair=C('5a4a40'), beard=C('8a5a30'), body=C('7a5a44'), apron=C('5a3a24'),
                   belt=C('3a2414'), legs=C('4a3a30'), boots=C('2a2018'), sleeve=C('c89474'), hand=C('b07c5c'),
                   blade=C('8a8e98')),
    # 소년 핀
    'finn': dict(NPC_KID, head_fn=head_hair, weapon_fn=wpn_empty, style='messy',
                 skin=C('f0d0b4'), hair=C('c8843a'), body=C('6a7a4a'), belt=C('4a3420'), legs=C('5a4a3a'),
                 boots=C('3a2a1e'), sleeve=C('6a7a4a'), hand=C('f0d0b4')),
    # 견습 마법사 니나
    'nina': dict(NPC_BASE, head_fn=head_hair, weapon_fn=wpn_book, robe=True, style='short',
                 skin=C('f4dcc8'), hair=C('3a2a5a'), hat=C('2a4a8a'), trim=C('d4c060'), eye=C('3060c0'),
                 body=C('3a5a9a'), belt=C('d4c060'), legs=C('3a5a9a'), boots=C('1e2a44'), sleeve=C('3a5a9a'),
                 hand=C('f4dcc8'), book=C('8a2a4a')),
    # 탈옥한 사냥꾼 레오
    'leo': dict(NPC_BASE, tw=7, head_fn=head_hair, weapon_fn=wpn_empty, style='messy',
                skin=C('d0a080'), hair=C('2a2420'), beard=C('3a3028'), body=C('6a6250'), belt=C('3a2a1a'),
                legs=C('4a4438'), boots=C('2a2018'), sleeve=C('6a6250'), hand=C('c09070'), cape=C('4a3a2a')),
    # 병사 하로
    'haro': dict(NPC_BASE, head_fn=head_hair, weapon_fn=wpn_spear_npc, style='short',
                 skin=C('dcb494'), hair=C('5a4030'), cap=C('7a7e88'), body=C('6a6e78'), tabard=C('8a6a2a'),
                 belt=C('3a2414'), legs=C('4a4e58'), boots=C('2a2420'), sleeve=C('6a6e78'), hand=C('c8a080')),
}


def make_npc(spec, path):
    idle = [dict(bob=b, arm=25 + a, barm=-10, phase=i, cape=i % 2, hem=0)
            for i, (b, a) in enumerate([(0, 0), (0, -3), (1, -5), (1, -3)])]
    talk = [dict(arm=70, barm=-15, lean=1, phase=0, hem=0), dict(arm=95, barm=-20, lean=1, bob=-1, phase=1, hem=1),
            dict(arm=60, barm=-10, lean=0, phase=2, hem=0), dict(arm=100, barm=-25, lean=1, phase=3, hem=-1)]
    cower = [dict(crouch=5, lean=-2, arm=150, barm=140, legs=[(-3, 0), (3, 0)], weapon=False, hem=1, bob=0),
             dict(crouch=6, lean=-2, arm=145, barm=135, legs=[(-3, 0), (3, 0)], weapon=False, hem=1, bob=1)]
    rows = [[humanoid(spec, p) for p in r] for r in (idle, talk, cower)]
    build_sheet(rows, 4).save(path)


if __name__ == '__main__' and len(sys.argv) > 2 and sys.argv[2] == 'npc':
    _out = sys.argv[1]
    os.makedirs(_out, exist_ok=True)
    for _k, _s in NPCS.items():
        make_npc(_s, os.path.join(_out, 'npc_%s.png' % _k))
    print('ok', ['npc_%s.png' % k for k in NPCS])
    sys.exit(0)


# ================================================================== 2차: 나머지 적과 보스
def wpn_none(d, s, hand, ang, pose):
    pass


def wpn_claw(d, s, hand, ang, pose):
    c = s.get('claw', C('e8e0c8'))
    for k in (-1, 0, 1):
        v = vec(ang + k * 25, 4)
        line(d, hand, (hand[0] + v[0], hand[1] + v[1]), c, 1)


def wpn_mace(d, s, hand, ang, pose):
    ln = s.get('wlen', 9)
    v = vec(ang, ln)
    tip = (hand[0] + v[0], hand[1] + v[1])
    line(d, hand, tip, s.get('wl_haft', C('5a4632')), s.get('ww', 2))
    r = s.get('mace_r', 2)
    kind = s.get('wl_kind', 'mace')
    if kind == 'hammer':
        # 망치: 자루와 수직인 네모 머리 (한쪽은 납작, 한쪽은 뾰족)
        fw = vec(ang, 1)
        sd = vec(ang + 90, 1)

        def at(u, w):
            return (tip[0] + fw[0] * u + sd[0] * w, tip[1] + fw[1] * u + sd[1] * w)
        poly(d, [at(-r + 1, -r - 1), at(r, -r - 1), at(r, r + 2), at(-r + 1, r + 2)], s['blade'])
        poly(d, [at(-r + 2, -r - 1), at(0, -r - 1), at(0, r + 1), at(-r + 2, r + 1)], light(s['blade'], 0.4))
        poly(d, [at(-1, -r - 1), at(1, -r - 1), at(0, -r - 4)], dark(s['blade'], 0.75))
        line(d, at(r, -r), at(r, r + 1), dark(s['blade'], 0.6), 1)
        rect(d, at(0, r + 2)[0], at(0, r + 2)[1], 1, 1, s.get('wl_band', C('c8a040')))
        wl_sparkle(d, s, at(0, r + 3))
        return
    if kind == 'bone':
        # 넓적다리뼈 몽둥이: 끝이 두 갈래로 둥근 뼈
        sd = vec(ang + 90, 1)
        for sg in (-1, 1):
            c = (tip[0] + sd[0] * sg * 2, tip[1] + sd[1] * sg * 2)
            rect(d, c[0] - 2, c[1] - 2, 4, 4, s['blade'])
        rect(d, tip[0] - 1, tip[1] - 1, 2, 2, light(s['blade'], 0.5))
        return
    rect(d, tip[0] - r, tip[1] - r, r * 2 + 1, r * 2 + 1, s['blade'])
    rect(d, tip[0] - r, tip[1] - r, r, r, light(s['blade'], 0.5))
    sp = 1 if r < 4 else 2             # 큰 둔기는 가시가 길다
    for ox, oy in ((-r - sp, 0), (r + 1, 0), (0, -r - sp), (0, r + 1)):
        rect(d, tip[0] + ox, tip[1] + oy, sp, sp, dark(s['blade'], 0.7))
    if r >= 4:
        for ox, oy in ((-r, -r), (r, -r), (-r, r), (r, r)):
            rect(d, tip[0] + ox, tip[1] + oy, 1, 1, dark(s['blade'], 0.6))
    if kind == 'star':
        # 모닝스타: 대각선으로도 긴 가시
        for ox, oy in ((-r - 1, -r - 1), (r + 1, -r - 1), (-r - 1, r + 1), (r + 1, r + 1)):
            rect(d, tip[0] + ox, tip[1] + oy, 2, 2, light(s['blade'], 0.3))
    wl_sparkle(d, s, tip)


def wpn_bone(d, s, hand, ang, pose):
    if pose.get('kind') == 'atk' and pose.get('i') == 1:
        return   # 막 던진 순간: 손이 비었다
    v = vec(ang, 5)
    tip = (hand[0] + v[0], hand[1] + v[1])
    line(d, hand, tip, C('e6e0cc'), 2)
    rect(d, tip[0] - 1, tip[1] - 1, 3, 3, C('f4f0e0'))


def wpn_crossbow(d, s, hand, ang, pose):
    fw = vec(ang, 1)
    up = vec(ang - 90, 1)
    back = (hand[0] - fw[0] * 3, hand[1] - fw[1] * 3)
    front = (hand[0] + fw[0] * 6, hand[1] + fw[1] * 6)
    line(d, back, front, C('6a4a2a'), 2)
    a = (front[0] + up[0] * 4, front[1] + up[1] * 4)
    b = (front[0] - up[0] * 4, front[1] - up[1] * 4)
    line(d, a, b, C('8a8e98'), 1)
    if pose.get('kind') != 'atk':
        line(d, hand, (front[0] + fw[0] * 2, front[1] + fw[1] * 2), C('c8c0a0'), 1)


def wpn_knife_fan(d, s, hand, ang, pose):
    for k in (-20, 0, 20):
        v = vec(ang + k, 4)
        line(d, hand, (hand[0] + v[0], hand[1] + v[1]), C('dfe4f0'), 1)


def head_skull(d, s, x, y, pose):
    b = s['bone']
    rect(d, x + 1, y, 5, 1, b)
    rect(d, x, y + 1, 7, 4, b)
    rect(d, x + 1, y + 5, 5, 2, dark(b, 0.85))
    rect(d, x + 3, y + 2, 2, 2, (16, 10, 14, 255))
    rect(d, x + 5, y + 2, 2, 2, (16, 10, 14, 255))
    rect(d, x + 6, y + 3, 1, 1, s['eye'])
    rect(d, x + 2, y + 6, 1, 1, (40, 30, 30, 255))
    rect(d, x + 4, y + 6, 1, 1, (40, 30, 30, 255))


def head_bald(d, s, x, y, pose):
    k = s['skin']
    rect(d, x + 1, y, 5, 1, k)
    rect(d, x, y + 1, 7, 6, k)
    rect(d, x, y + 1, 1, 6, dark(k, 0.7))
    rect(d, x + 4, y + 3, 2, 1, s['eye'])
    rect(d, x + 4, y + 5, 3, 1, dark(k, 0.5))
    if 'horn' in s:
        poly(d, [(x + 1, y), (x - 1, y - 3), (x + 2, y - 1)], s['horn'])
        poly(d, [(x + 5, y), (x + 7, y - 3), (x + 6, y + 1)], s['horn'])


def head_cage(d, s, x, y, pose):
    head_knight(d, s, x, y, pose)
    for i in range(3):
        rect(d, x + 2 + i * 2, y + 2, 1, 4, (14, 12, 16, 255))
    rect(d, x + 5, y + 3, 1, 1, s['eye'])


def head_mage(d, s, x, y, pose):
    rect(d, x + 1, y + 2, 6, 5, s['skin'])
    rect(d, x + 5, y + 4, 1, 1, s['eye'])
    hat = s['hat']
    rect(d, x - 2, y + 1, 11, 2, hat)
    rect(d, x - 2, y + 1, 11, 1, s['trim'])
    poly(d, [(x, y + 1), (x + 6, y + 1), (x - 1, y - 7)], hat)


def head_cowl(d, s, x, y, pose):
    h = s['hood']
    rect(d, x - 1, y, 8, 8, h)
    rect(d, x, y - 1, 6, 1, h)
    rect(d, x - 1, y, 1, 8, dark(h, 0.7))
    rect(d, x + 2, y + 2, 5, 5, (14, 10, 20, 255))
    rect(d, x + 4, y + 4, 1, 1, s['eye'])
    rect(d, x + 6, y + 4, 1, 1, s['eye'])


def head_ragged(d, s, x, y, pose):
    k = s['skin']
    rect(d, x, y + 1, 7, 6, k)
    rect(d, x - 1, y, 8, 3, s['hair'])
    rect(d, x - 1, y + 3, 2, 3, s['hair'])
    rect(d, x + 5, y + 4, 1, 1, s['eye'])
    rect(d, x + 3, y + 6, 4, 1, dark(k, 0.6))


def back_wings(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    flap = [0, -2, -3, -1][pose.get('i', 0) % 4] if pose.get('kind') == 'walk' else (-4 if pose.get('kind') == 'wind' else 1)
    w = s['wing']
    poly(d, [(tx + 1, sh_y + 1), (tx - 6, sh_y - 4 + flap), (tx - 8, sh_y + 2 + flap), (tx - 5, sh_y + 6), (tx - 2, sh_y + 5)], w)
    line(d, (tx + 1, sh_y + 1), (tx - 6, sh_y - 4 + flap), light(w, 0.25))


def back_shackle(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    sway = pose.get('i', 0) % 2
    line(d, (tx, hip_y - 2), (tx - 4, hip_y + 2 + sway), C('8a8a90'), 1)
    rect(d, tx - 6, hip_y + 2 + sway, 3, 3, C('6a6a70'))


def front_shield(d, s, hand, pose):
    sx, sy = hand[0] - 1, hand[1] - 5
    rect(d, sx, sy, 4, 10, s['shield'])
    rect(d, sx + 3, sy, 1, 10, light(s['shield'], 0.3))
    rect(d, sx + 1, sy + 4, 2, 2, s.get('emblem', C('c8a040')))


def torso_ribs(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    for k in range(3):
        rect(d, tx + 1, sh_y + 2 + k * 2, tw - 2, 1, (20, 16, 18, 255))


def torso_runes(d, s, box, pose):
    tx, sh_y, tw, hip_y, g, cx = box
    rect(d, tx + tw // 2 - 1, sh_y + 2, 2, 2, s['gem'])


# ---- 사람 모양이 아닌 적
def _cx(s):
    return s.get('F', F) // 2


def body_machine(d, s, pose):
    g = s['ground']
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    big = s.get('big', 0)
    r = 7 + big
    cy = g - 6 - r + (1 if kind == 'walk' and i % 2 else 0)
    m = s['metal']
    # 다리
    st = [(-3, 0), (-1, 1), (3, 0), (1, 1)][i % 4] if kind == 'walk' else (-3, 0)
    rect(d, cx - 5 + st[0] // 2, g - 7, 3, 7 - st[1], dark(m, 0.55))
    rect(d, cx + 2 - st[0] // 2, g - 7, 3, 7, dark(m, 0.7))
    rect(d, cx - 6 + st[0] // 2, g - 2, 5, 2, dark(m, 0.45))
    rect(d, cx + 1 - st[0] // 2, g - 2, 5, 2, dark(m, 0.55))
    # 톱니
    rot = i * 11.25
    for k in range(8):
        v = vec(rot + k * 45, r + 2)
        rect(d, cx + v[0] - 1, cy + v[1] - 1, 3, 3, dark(m, 0.8))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=m)
    d.ellipse([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], fill=dark(m, 0.75))
    rect(d, cx - r + 2, cy - r + 1, r, 1, light(m, 0.4))
    eye = s['eye'] if kind != 'wind' else light(s['eye'], 0.6)
    rect(d, cx + 1, cy - 3, 5, 5, (24, 18, 10, 255))
    rect(d, cx + 2, cy - 2, 3, 3, eye)
    rect(d, cx + 3, cy - 2, 1, 1, (255, 255, 255, 255))
    # 팔(망치)
    arm = {'walk': 40, 'wind': 170, 'atk': 90 if i == 0 else 40, 'hurt': -20}[kind]
    hand0 = (cx + r - 2, cy + 2)
    v = vec(arm, 6 + big)
    hnd = (hand0[0] + v[0], hand0[1] + v[1])
    line(d, hand0, hnd, dark(m, 0.6), 2)
    rect(d, hnd[0] - 2, hnd[1] - 2, 5 + big // 2, 5 + big // 2, light(m, 0.15))
    if big:
        rect(d, cx - r - 3, cy - 4, 3, 12, dark(m, 0.65))   # 등의 방열판


def body_turret(d, s, pose):
    g = s['ground']
    cx = _cx(s)
    kind = pose.get('kind', 'walk')
    i = pose.get('i', 0)
    m = s['metal']
    poly(d, [(cx - 8, g - 1), (cx + 8, g - 1), (cx + 5, g - 8), (cx - 5, g - 8)], dark(m, 0.6))
    rect(d, cx - 6, g - 4, 12, 1, dark(m, 0.4))
    d.ellipse([cx - 6, g - 19, cx + 6, g - 7], fill=m)
    rect(d, cx - 4, g - 18, 6, 1, light(m, 0.4))
    recoil = -2 if (kind == 'atk' and i == 0) else 0
    rect(d, cx + 3 + recoil, g - 15, 10, 4, light(m, 0.1))
    rect(d, cx + 12 + recoil, g - 16, 2, 6, dark(m, 0.7))
    core = s['eye'] if kind in ('wind', 'atk') else (60, 40, 30, 255)
    rect(d, cx - 2, g - 14, 4, 4, core)
    if kind == 'atk' and i == 0:
        rect(d, cx + 14, g - 15, 3, 4, (255, 230, 140, 255))
        rect(d, cx + 17, g - 14, 1, 2, (255, 200, 90, 255))


def body_imp(d, s, pose):
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    cy = 22 + [0, -1, -2, -1][i % 4]
    k = s['skin']
    flap = [-5, -1, 3, -1][i % 4] if kind == 'walk' else (-6 if kind == 'wind' else 2)
    w = s['wing']
    for side, col in ((-1, dark(w, 0.7)), (1, w)):
        poly(d, [(cx + side, cy - 2), (cx + side * 9, cy - 6 + flap), (cx + side * 8, cy + 2), (cx + side * 4, cy + 1)], col)
    line(d, (cx - 3, cy + 4), (cx - 7, cy + 8), dark(k, 0.7))      # 꼬리
    rect(d, cx - 8, cy + 8, 2, 2, dark(k, 0.7))
    d.ellipse([cx - 4, cy - 4, cx + 4, cy + 5], fill=k)
    rect(d, cx - 3, cy - 3, 3, 1, light(k, 0.3))
    poly(d, [(cx - 2, cy - 3), (cx - 3, cy - 7), (cx, cy - 4)], s['horn'])
    poly(d, [(cx + 2, cy - 3), (cx + 3, cy - 7), (cx + 4, cy - 3)], s['horn'])
    rect(d, cx + 1, cy - 1, 2, 1, s['eye'])
    if kind in ('atk', 'wind'):
        wpn_claw(d, s, (cx + 4, cy + 2), 70, pose)
    rect(d, cx - 2, cy + 5, 1, 2, dark(k, 0.6))
    rect(d, cx + 1, cy + 5, 1, 2, dark(k, 0.6))


def body_drake(d, s, pose):
    g = s['ground']
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    k = s['skin']
    belly = s['belly']
    bob = 1 if kind == 'walk' and i % 2 else 0
    by = g - 12 + bob
    # 꼬리
    poly(d, [(cx - 6, by + 2), (cx - 16, by + 7 - (i % 2)), (cx - 15, by + 9), (cx - 6, by + 6)], dark(k, 0.8))
    # 다리
    st = [(2, -2), (0, 0), (-2, 2), (0, 0)][i % 4] if kind == 'walk' else (0, 0)
    for lx, sh, col in ((cx - 5, st[0], dark(k, 0.6)), (cx + 3, st[1], dark(k, 0.6)), (cx - 3, -st[0], k), (cx + 5, -st[1], k)):
        rect(d, lx + sh // 2, by + 6, 2, g - by - 6, col)
    rect(d, cx - 8, by, 16, 8, k)
    rect(d, cx - 6, by + 5, 12, 3, belly)
    for j in range(3):   # 등 가시
        poly(d, [(cx - 6 + j * 4, by), (cx - 5 + j * 4, by - 3), (cx - 3 + j * 4, by)], light(k, 0.35))
    # 목과 머리
    open_m = kind in ('wind', 'atk')
    hx, hy = cx + 9, by - 6 + (1 if kind == 'hurt' else 0)
    line(d, (cx + 6, by + 2), (hx, hy + 3), k, 4)
    rect(d, hx - 2, hy, 9, 4, k)
    rect(d, hx + 1, hy + 1, 1, 1, s['eye'])
    poly(d, [(hx - 1, hy), (hx - 4, hy - 3), (hx + 1, hy)], light(k, 0.35))
    if open_m:
        rect(d, hx + 2, hy + 4, 6, 2, dark(k, 0.6))
        rect(d, hx + 6, hy + 3, 2, 2, (255, 150, 40, 255))
        if kind == 'atk':
            rect(d, hx + 8, hy + 2, 4, 4, (255, 120, 30, 255))
            rect(d, hx + 9, hy + 3, 2, 2, (255, 230, 120, 255))
    # 작은 날개
    poly(d, [(cx - 2, by), (cx - 7, by - 6 - (i % 2) * 2), (cx + 2, by - 2)], dark(k, 0.7))


def body_shade(d, s, pose):
    g = s['ground']
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    c = s['cloak']
    wob = [0, 1, 0, -1][i % 4]
    top = g - 22 + (1 if kind == 'hurt' else 0)
    pts = [(cx - 2, top), (cx + 4, top + 2), (cx + 7, top + 8), (cx + 8, g - 4), (cx + 5, g - 1 + wob), (cx + 2, g - 4),
           (cx - 1, g - wob), (cx - 4, g - 4), (cx - 7, g - 2 - wob), (cx - 7, top + 8), (cx - 5, top + 2)]
    poly(d, pts, c)
    poly(d, [(cx - 3, top + 3), (cx + 1, top + 3), (cx - 3, g - 5)], dark(c, 0.7))
    rect(d, cx, top + 5, 2, 2, s['eye'])
    rect(d, cx + 4, top + 5, 2, 2, s['eye'])
    if kind in ('wind', 'atk'):
        reach = 6 if kind == 'atk' else 2
        for k in range(3):
            line(d, (cx + 6, top + 9 + k), (cx + 9 + reach, top + 7 + k * 2), light(c, 0.3))


# ---- 보스 전용
def boss_head_helm(d, s, x, y, pose):
    m = s['helm']
    rect(d, x + 1, y, 8, 1, m)
    rect(d, x, y + 1, 10, 9, m)
    rect(d, x, y + 1, 1, 9, dark(m, 0.7))
    rect(d, x + 1, y, 7, 1, light(m, 0.4))
    rect(d, x + 4, y + 4, 6, 2, (14, 10, 16, 255))
    rect(d, x + 7, y + 4, 2, 1, s['eye'])
    rect(d, x + 5, y + 7, 1, 2, dark(m, 0.6))
    rect(d, x + 7, y + 7, 1, 2, dark(m, 0.6))
    if 'plume' in s:
        rect(d, x + 1, y - 3, 4, 3, s['plume'])
        rect(d, x - 2, y - 2, 3, 3, dark(s['plume'], 0.8))
    if 'crown' in s:
        rect(d, x, y - 2, 10, 2, s['crown'])
        for k in range(4):
            rect(d, x + k * 3, y - 4 - (k % 2), 1, 2, s['crown'])


def boss_head_hood(d, s, x, y, pose):
    h = s['hood']
    rect(d, x - 1, y + 1, 11, 10, h)
    rect(d, x + 1, y - 1, 7, 2, h)
    poly(d, [(x + 2, y - 1), (x + 5, y - 4), (x + 7, y - 1)], h)
    rect(d, x - 1, y + 1, 1, 10, dark(h, 0.7))
    rect(d, x + 3, y + 3, 7, 6, (14, 8, 14, 255))
    rect(d, x + 6, y + 5, 1, 1, s['eye'])
    rect(d, x + 8, y + 5, 1, 1, s['eye'])
    rect(d, x + 3, y + 8, 7, 3, s['scarf'])


def boss_head_skull(d, s, x, y, pose):
    b = s['bone']
    rect(d, x + 1, y + 1, 8, 6, b)
    rect(d, x + 2, y, 6, 1, b)
    rect(d, x + 2, y + 7, 6, 3, dark(b, 0.85))
    rect(d, x + 3, y + 3, 2, 2, (10, 8, 10, 255))
    rect(d, x + 6, y + 3, 2, 2, (10, 8, 10, 255))
    rect(d, x + 7, y + 3, 1, 1, s['eye'])
    rect(d, x + 4, y + 3, 1, 1, s['eye'])
    for k in range(3):
        rect(d, x + 3 + k * 2, y + 8, 1, 1, (40, 30, 30, 255))
    h = s['hood']
    rect(d, x - 2, y - 1, 13, 3, h)          # 너덜너덜한 두건
    rect(d, x - 2, y + 2, 3, 9, h)
    rect(d, x - 3, y + 6, 2, 4, dark(h, 0.8))


def boss_head_mage(d, s, x, y, pose):
    rect(d, x + 1, y + 2, 8, 8, s['skin'])
    rect(d, x + 1, y + 7, 8, 4, s['beard'])
    rect(d, x + 6, y + 4, 2, 1, s['eye'])
    hat = s['hat']
    rect(d, x - 4, y + 1, 17, 2, hat)
    rect(d, x - 4, y + 1, 17, 1, s['trim'])
    poly(d, [(x, y + 1), (x + 9, y + 1), (x + 2, y - 10), (x - 3, y - 13)], hat)
    rect(d, x + 3, y - 1, 2, 2, s['trim'])


def boss_head_cage(d, s, x, y, pose):
    m = s['helm']
    rect(d, x, y, 11, 11, m)
    rect(d, x, y, 11, 1, light(m, 0.4))
    rect(d, x, y, 1, 11, dark(m, 0.7))
    for k in range(4):
        rect(d, x + 2 + k * 2, y + 2, 1, 7, (12, 10, 14, 255))
    rect(d, x + 6, y + 5, 3, 1, s['eye'])


def body_clock(d, s, pose):
    s2 = dict(s)
    s2['big'] = 0
    g = s['ground']
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'idle')
    m = s['metal']
    r = 13
    cy = g - 14 - r + (1 if i % 2 else 0)
    st = [(-3, 0), (0, 2), (3, 0), (0, 2)][i % 4] if kind == 'walk' else (0, 0)
    for lx, sh, col in ((cx - 9, st[0], dark(m, 0.5)), (cx + 4, -st[0], dark(m, 0.65))):
        rect(d, lx + sh, g - 14, 5, 14 - (st[1] if lx < cx else 0), col)
        rect(d, lx + sh - 1, g - 3, 7, 3, dark(col, 0.8))
    rot = i * 7.5 + (15 if kind == 'wind' else 0)
    for k in range(12):
        v = vec(rot + k * 30, r + 3)
        rect(d, cx + v[0] - 2, cy + v[1] - 2, 4, 4, dark(m, 0.8))
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=m)
    d.ellipse([cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3], fill=s['face'])
    for k in range(12):   # 시계 눈금
        v = vec(k * 30, r - 5)
        rect(d, cx + v[0], cy + v[1], 1, 1, dark(m, 0.5))
    hv = vec(180 - i * 30, 7)
    line(d, (cx, cy), (cx + hv[0], cy + hv[1]), (30, 24, 16, 255), 1)
    eye = s['eye']
    rect(d, cx + 3, cy - 4, 6, 6, (20, 16, 10, 255))
    rect(d, cx + 4, cy - 3, 4, 4, eye if kind != 'wind' else light(eye, 0.6))
    rect(d, cx + 5, cy - 2, 1, 1, (255, 255, 255, 255))
    rect(d, cx - r + 3, cy - r + 2, r, 1, light(m, 0.45))
    arm = {'idle': 50, 'walk': 40 + (i % 2) * 10, 'wind': 175, 'atk': 95 if i == 0 else 45}[kind]
    h0 = (cx + r - 3, cy + 4)
    v = vec(arm, 9)
    hnd = (h0[0] + v[0], h0[1] + v[1])
    line(d, h0, hnd, dark(m, 0.6), 3)
    bv = vec(arm, 16)
    line(d, hnd, (hnd[0] + bv[0], hnd[1] + bv[1]), light(m, 0.3), 3)   # 시계 바늘 칼날
    line(d, hnd, (hnd[0] + bv[0], hnd[1] + bv[1]), light(m, 0.7), 1)


def body_wyrm(d, s, pose):
    g = s['ground']
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'idle')
    k = s['skin']
    belly = s['belly']
    bob = 1 if i % 2 else 0
    by = g - 22 + bob
    # 꼬리
    poly(d, [(cx - 10, by + 10), (cx - 34, by + 18 - (i % 2) * 2), (cx - 36, by + 22), (cx - 10, by + 18)], dark(k, 0.8))
    poly(d, [(cx - 34, by + 18), (cx - 40, by + 16), (cx - 36, by + 22)], light(k, 0.3))
    # 뒤 날개
    flap = [0, -3, -5, -2][i % 4] if kind != 'wind' else -7
    w = s['wing']
    poly(d, [(cx - 2, by + 2), (cx - 16, by - 24 + flap), (cx - 4, by - 18 + flap), (cx + 6, by - 20 + flap), (cx + 6, by + 2)], dark(w, 0.75))
    for j in range(3):
        line(d, (cx, by), (cx - 14 + j * 9, by - 22 + flap), light(w, 0.2))
    # 다리
    st = [(3, -3), (0, 0), (-3, 3), (0, 0)][i % 4] if kind == 'walk' else (0, 0)
    for lx, sh, col in ((cx - 10, st[0], dark(k, 0.6)), (cx + 6, st[1], dark(k, 0.6)), (cx - 6, -st[0], k), (cx + 10, -st[1], k)):
        rect(d, lx + sh // 2, by + 14, 4, g - by - 14, col)
        rect(d, lx + sh // 2 - 1, g - 2, 6, 2, dark(col, 0.8))
    d.ellipse([cx - 14, by, cx + 14, by + 20], fill=k)
    d.ellipse([cx - 9, by + 8, cx + 9, by + 20], fill=belly)
    for j in range(5):
        poly(d, [(cx - 12 + j * 5, by + 2), (cx - 10 + j * 5, by - 3), (cx - 8 + j * 5, by + 1)], light(k, 0.35))
    # 목과 머리
    hx, hy = cx + 18, by - 16 + (3 if kind == 'atk' else 0) + (-2 if kind == 'wind' else 0)
    line(d, (cx + 9, by + 6), (cx + 15, by - 4), k, 7)
    line(d, (cx + 15, by - 4), (hx, hy + 4), k, 6)
    rect(d, hx - 3, hy, 15, 7, k)
    rect(d, hx - 3, hy, 15, 1, light(k, 0.3))
    poly(d, [(hx - 2, hy), (hx - 8, hy - 5), (hx + 1, hy)], light(k, 0.45))   # 뿔
    poly(d, [(hx + 2, hy), (hx - 2, hy - 6), (hx + 5, hy)], light(k, 0.45))
    rect(d, hx + 3, hy + 2, 2, 1, s['eye'])
    if kind in ('wind', 'atk'):
        rect(d, hx + 2, hy + 7, 10, 3, dark(k, 0.55))
        rect(d, hx + 4, hy + 7, 1, 1, (240, 240, 220, 255))
        rect(d, hx + 8, hy + 7, 1, 1, (240, 240, 220, 255))
        fire = s['fire']
        if kind == 'atk':
            rect(d, hx + 12, hy + 4, 6, 6, fire)
            rect(d, hx + 13, hy + 5, 4, 4, light(fire, 0.6))
        else:
            rect(d, hx + 10, hy + 7, 3, 2, fire)
    # 앞 날개
    poly(d, [(cx + 2, by + 4), (cx - 8, by - 20 + flap), (cx + 12, by - 14 + flap), (cx + 10, by + 4)], w)
    line(d, (cx + 2, by + 4), (cx - 8, by - 20 + flap), light(w, 0.3))


def boss_frames(spec):
    idle = [dict(bob=b, arm=30 + a, barm=-20, wpn=spec.get('idle_wpn', 70), cape=i % 2, phase=i, hem=0, kind='idle', i=i)
            for i, (b, a) in enumerate([(0, 0), (0, -3), (1, -5), (1, -3)])]
    walk = []
    for i in range(4):
        q = dict([RUN[0], RUN[1], RUN[3], RUN[4]][i])
        q.update(lean=1, wpn=q['arm'] + 60 if not spec.get('caster') else 175, kind='walk', i=i)
        walk.append(q)
    if spec.get('caster'):
        wind = [dict(arm=160, wpn=180, barm=-30, lean=-1, glow=True, kind='wind', i=i) for i in range(2)]
        atk = [dict(arm=100, wpn=100, barm=-40, lean=1, glow=True, legs=[(-4, 0), (4, 0)], kind='atk', i=0),
               dict(arm=80, wpn=110, barm=-50, lean=1, glow=True, legs=[(-4, 0), (4, 0)], kind='atk', i=1)]
    else:
        wind = [dict(arm=170, wpn=200, barm=-40, lean=-2, legs=[(-5, 0), (4, 0)], kind='wind', i=0),
                dict(arm=175, wpn=205, barm=-45, lean=-2, legs=[(-5, 0), (4, 0)], bob=1, kind='wind', i=1)]
        atk = [dict(arm=100, wpn=90, barm=-60, lean=3, legs=[(-6, 0), (6, 0)], crouch=1, kind='atk', i=0),
               dict(arm=45, wpn=35, barm=-70, lean=3, legs=[(-6, 0), (6, 0)], crouch=2, kind='atk', i=1)]
    for r in (idle, walk, wind, atk):
        for p in r:
            p.update(spec.get('pose_add', {}))
    return [idle, walk, wind, atk]


def make_boss(spec, path):
    rows = [[humanoid(spec, p) for p in r] for r in boss_frames(spec)]
    build_sheet(rows, 4).save(path)


BOSS = dict(F=96, ground=66, leg=13, torso=13, head=11, hw=10, tw=14, arm=10, limb=3, legw=4, wlen=18, ww=3)

ENEMIES.update({
    # 2구역: 도적
    'soldier': dict(ENEMIES['grunt'], tabard=C('b0602a'), helm=C('5a5248'), body=C('4a4238'), eye=C('ffb040')),
    'thief': dict(ENEMY, head_fn=head_hood, weapon_fn=wpn_dagger, tw=7,
                  hood=C('4a1a2c'), eye=C('ffe060'), scarf=C('c02a34'), body=C('3a2430'), belt=C('20141a'),
                  legs=C('2a2028'), boots=C('1e1618'), sleeve=C('4a1a2c'), hand=C('6a4a40'), blade=C('e0e6f0'), guard=C('707070')),
    'knifer': dict(ENEMY, head_fn=head_hood, weapon_fn=wpn_knife_fan, tw=7, walk_wpn=80,
                   hood=C('6a2434'), eye=C('ffe060'), mask=C('3a1820'), body=C('4a2a2a'), belt=C('20141a'),
                   legs=C('302428'), boots=C('1e1618'), sleeve=C('6a2434'), hand=C('7a5a4a')),
    # 3구역: 언데드
    'skeleton': dict(ENEMY, head_fn=head_skull, weapon_fn=wpn_sword, torso_fn=torso_ribs, tw=6, legw=2,
                     bone=C('d8d2bc'), eye=C('ff5030'), body=C('c8c2aa'), belt=C('5a4a3a'), legs=C('c8c2aa'),
                     boots=C('a8a28a'), sleeve=C('c8c2aa'), hand=C('d8d2bc'), blade=C('8a8478'), guard=C('5a4a3a'), wlen=9),
    'bonethrower': dict(ENEMY, head_fn=head_skull, weapon_fn=wpn_bone, torso_fn=torso_ribs, tw=6, legw=2, walk_wpn=150,
                        bone=C('e0d8c0'), eye=C('80ff60'), body=C('cfc8ae'), belt=C('4a3a2e'), legs=C('cfc8ae'),
                        boots=C('aaa48c'), sleeve=C('cfc8ae'), hand=C('e0d8c0'), cape=C('3a3428')),
    'ghoul': dict(ENEMY, head_fn=head_bald, weapon_fn=wpn_claw, tw=8, legw=3,
                  skin=C('7a9068'), eye=C('ffe040'), body=C('5a6a48'), belt=C('3a3024'), legs=C('4a5a3a'),
                  boots=C('3a4430'), sleeve=C('7a9068'), hand=C('8aa078'), claw=C('e8e0c8'),
                  pose_add=dict(lean=2, crouch=2)),
    # 4구역: 기계
    'automaton': dict(ENEMY, body_fn=body_machine, metal=C('b0903c'), eye=C('ffd850')),
    'sentinel': dict(ENEMY, body_fn=body_machine, metal=C('8a7c50'), eye=C('ff7040'), big=2),
    'turret': dict(ENEMY, body_fn=body_turret, metal=C('c4a448'), eye=C('ff6030')),
    # 5구역: 마법
    'spellblade': dict(ENEMY, head_fn=head_knight, weapon_fn=wpn_sword, torso_fn=torso_runes, tw=9, blade_glow=True,
                       helm=C('5a64b4'), plume=C('a0c8ff'), body=C('4a54a0'), tabard=C('2a3070'), belt=C('20203a'),
                       legs=C('3a4078'), boots=C('20203a'), sleeve=C('4a54a0'), hand=C('3a4078'),
                       blade=C('9cc8ff'), guard=C('c8d8ff'), gem=C('a0e0ff'), cape=C('2a2e60'), wlen=12),
    'acolyte': dict(ENEMY, head_fn=head_cowl, weapon_fn=wpn_staff, robe=True, caster=True, walk_wpn=175,
                    hood=C('5a2e74'), eye=C('e080ff'), body=C('4a2662'), trim=C('a070d0'), belt=C('a070d0'),
                    legs=C('4a2662'), boots=C('2a1838'), sleeve=C('4a2662'), hand=C('d8c0b0'), gem=C('d090ff'), wlen=10),
    'mage': dict(ENEMY, head_fn=head_mage, weapon_fn=wpn_staff, robe=True, caster=True, walk_wpn=175,
                 skin=C('dcc8b8'), eye=C('3a2050'), hat=C('4a2088'), trim=C('e0b050'), body=C('5a30a0'),
                 belt=C('e0b050'), legs=C('5a30a0'), boots=C('2a1848'), sleeve=C('5a30a0'), hand=C('dcc8b8'),
                 gem=C('e090ff'), wlen=11),
    # 6구역: 감옥
    'guard': dict(ENEMY, head_fn=head_cage, weapon_fn=wpn_mace, front_fn=front_shield, tw=10,
                  helm=C('6a7e98'), eye=C('ff5040'), body=C('4e6684'), tabard=C('2e3e54'), belt=C('22262e'),
                  legs=C('3a4a60'), boots=C('22262e'), sleeve=C('4e6684'), hand=C('3a4a60'), blade=C('8a8e98'),
                  shield=C('5a6478'), emblem=C('c8a040')),
    'prisoner': dict(ENEMY, head_fn=head_ragged, weapon_fn=wpn_claw, back_fn=back_shackle, tw=7,
                     skin=C('b09078'), hair=C('3a3028'), eye=C('ff4030'), body=C('8a8068'), belt=C('4a3e2e'),
                     legs=C('6a6250'), boots=C('8a7058'), sleeve=C('b09078'), hand=C('b09078'),
                     pose_add=dict(lean=1, crouch=1)),
    'crossbow': dict(ENEMY, head_fn=head_cage, weapon_fn=wpn_crossbow, tw=8, bow=True, walk_wpn=90,
                     helm=C('5a7088'), eye=C('ffd060'), body=C('4a6478'), tabard=C('2e4050'), belt=C('22262e'),
                     legs=C('3a4a5a'), boots=C('22262e'), sleeve=C('4a6478'), hand=C('3a4a5a')),
    # 7구역: 용의 둥지
    'gargoyle': dict(ENEMY, head_fn=head_bald, weapon_fn=wpn_claw, back_fn=back_wings, tw=9,
                     skin=C('7a8486'), horn=C('b8b4a8'), eye=C('ff8030'), body=C('6a7476'), belt=C('4a5052'),
                     legs=C('5a6466'), boots=C('4a5052'), sleeve=C('7a8486'), hand=C('8a9496'), wing=C('5a6264'),
                     claw=C('d8d4c8'), pose_add=dict(crouch=1)),
    'imp': dict(ENEMY, body_fn=body_imp, skin=C('c05a30'), wing=C('7a2a1a'), horn=C('f0d8a0'), eye=C('fff060'), claw=C('f0e0c0')),
    'firedrake': dict(ENEMY, body_fn=body_drake, skin=C('a8442a'), belly=C('e0a050'), eye=C('ffe040')),
    # 8구역: 그림자
    'shade': dict(ENEMY, body_fn=body_shade, cloak=C('3e2c5c'), eye=C('e0b0ff')),
})

BOSSES = {
    'knight': dict(BOSS, head_fn=boss_head_helm, weapon_fn=wpn_sword, front_fn=None, tw=16,
                   helm=C('7a86a6'), plume=C('a83040'), eye=C('ff4040'), body=C('6a7698'), tabard=C('384468'),
                   belt=C('3a2a1e'), legs=C('4a5470'), boots=C('2e2a2a'), sleeve=C('6a7698'), hand=C('4a5470'),
                   cape=C('2a3050'), blade=C('d0d8e8'), guard=C('c8a040'), wlen=22, mantle=C('8a96b6')),
    'captain': dict(BOSS, head_fn=boss_head_hood, weapon_fn=wpn_sword, tw=12, wlen=10, ww=2,
                    hood=C('7a1e30'), eye=C('ffe040'), scarf=C('d02a34'), body=C('5a1a28'), belt=C('20101a'),
                    legs=C('3a1a22'), boots=C('1e1014'), sleeve=C('7a1e30'), hand=C('6a4a40'),
                    blade=C('e8ecf4'), guard=C('8a8a90'), cape=C('b02030')),
    'gravekeeper': dict(BOSS, head_fn=boss_head_skull, weapon_fn=wpn_axe, tw=16, wlen=22,
                        bone=C('e0dccc'), eye=C('a0ff70'), hood=C('3e4634'), body=C('4e5a40'), belt=C('2a2a20'),
                        legs=C('3a4430'), boots=C('2a2a20'), sleeve=C('3e4634'), hand=C('d0ccbc'),
                        blade=C('8a9098'), cape=C('2e3428'), pose_add=dict(lean=2, crouch=2)),
    'clockwarden': dict(BOSS, body_fn=body_clock, metal=C('c09a3c'), face=C('efe2c0'), eye=C('ff6030')),
    'librarian': dict(BOSS, head_fn=boss_head_mage, weapon_fn=wpn_staff, robe=True, caster=True, tw=16,
                      skin=C('e0ccb8'), beard=C('d8d8e0'), eye=C('402060'), hat=C('4a2a80'), trim=C('e0b850'),
                      body=C('5a36a0'), belt=C('e0b850'), legs=C('5a36a0'), boots=C('2a1a48'), sleeve=C('5a36a0'),
                      hand=C('e0ccb8'), gem=C('d090ff'), wlen=24, wback=10, gem_size=6, torso_fn=torso_runes),
    'warden': dict(BOSS, head_fn=boss_head_cage, weapon_fn=wpn_mace, tw=20, wlen=16, mace_r=4, ww=3,
                   helm=C('6a7480'), eye=C('ff4030'), body=C('56606c'), tabard=C('3a4048'), belt=C('2a2a2e'),
                   legs=C('3e4650'), boots=C('2a2a2e'), sleeve=C('56606c'), hand=C('3e4650'), blade=C('7a7e88'),
                   mantle=C('6a7480')),
    'wyrm': dict(BOSS, body_fn=body_wyrm, skin=C('2e6a5a'), belly=C('a8c890'), wing=C('2a4a44'), eye=C('ffd040'), fire=C('ff8a30')),
    'king': dict(BOSS, head_fn=boss_head_helm, weapon_fn=wpn_sword, tw=16, wlen=24,
                 helm=C('3a3250'), crown=C('f0c850'), eye=C('c060ff'), body=C('3e3460'), tabard=C('6a2a80'),
                 belt=C('c8a040'), legs=C('2e2848'), boots=C('1e1a2e'), sleeve=C('3e3460'), hand=C('2e2848'),
                 cape=C('5a1a6a'), blade=C('b090ff'), guard=C('f0c850'), blade_glow=True, mantle=C('4e4470')),
}

# ================================================================== 4차: 새 구역 보스 (거대어 리바이어선, 흑기사 단장)
def body_fish(d, s, pose):
    # 거대한 심해어: 머리가 오른쪽. 프레임 가운데에 몸통 (보스 몸 판정이 가로로 길다)
    F2 = s['F']
    cx, cy = F2 // 2, F2 // 2
    i = pose.get('i', 0)
    kind = pose.get('kind', 'idle')
    k = s['skin']
    belly = s['belly']
    fin = s['fin']
    wag = [0, 2, 3, 1][i % 4] if kind in ('idle', 'walk') else (4 if kind == 'wind' else -2)
    if kind == 'walk':
        wag = [-3, 1, 4, 0][i % 4]
    bend = -3 if kind == 'wind' else (2 if kind == 'atk' else 0)
    # 꼬리지느러미
    tx = cx - 34
    poly(d, [(tx + 8, cy - 2 + wag // 2), (tx - 6, cy - 16 + wag), (tx - 2, cy + wag // 2), (tx - 6, cy + 14 + wag), (tx + 8, cy + 4 + wag // 2)], dark(fin, 0.85))
    line(d, (tx + 6, cy + wag // 2), (tx - 4, cy - 12 + wag), light(fin, 0.25))
    # 몸통 (뒤쪽이 가늘다)
    body = [(cx - 28, cy - 4 + wag // 3), (cx - 14, cy - 15 + bend), (cx + 6, cy - 19 + bend), (cx + 24, cy - 14), (cx + 34, cy - 4),
            (cx + 34, cy + 6), (cx + 22, cy + 15), (cx + 2, cy + 18), (cx - 16, cy + 13 - bend), (cx - 28, cy + 4 + wag // 3)]
    poly(d, body, k)
    # 배
    poly(d, [(cx - 18, cy + 8), (cx + 2, cy + 12), (cx + 22, cy + 10), (cx + 30, cy + 5), (cx + 22, cy + 15), (cx + 2, cy + 18), (cx - 16, cy + 13)], belly)
    # 비늘 줄
    for j in range(5):
        x0 = cx - 20 + j * 9
        for q in range(3):
            rect(d, x0 + (q % 2) * 4, cy - 10 + q * 5 + bend // 2, 3, 1, dark(k, 0.7))
    rect(d, cx - 12, cy - 14 + bend, 30, 1, light(k, 0.35))
    # 등지느러미 가시
    for j in range(6):
        bx = cx - 16 + j * 7
        poly(d, [(bx, cy - 13 + bend), (bx + 2, cy - 24 + bend - (j % 2) * 3 - wag // 3), (bx + 5, cy - 14 + bend)], fin)
    # 가슴지느러미
    pf = [0, 2, 4, 2][i % 4]
    poly(d, [(cx + 6, cy + 6), (cx - 4, cy + 16 + pf), (cx + 12, cy + 10)], dark(fin, 0.9))
    # 머리: 큰 턱
    mouth = kind in ('wind', 'atk')
    jaw = 8 if kind == 'atk' else (5 if kind == 'wind' else 0)
    if mouth:
        poly(d, [(cx + 30, cy - 1), (cx + 44, cy + 2 + jaw), (cx + 30, cy + 8 + jaw)], (30, 8, 18, 255))
        for t in range(4):
            rect(d, cx + 31 + t * 3, cy + 1, 1, 2, (236, 232, 214, 255))
            rect(d, cx + 31 + t * 3, cy + 5 + jaw, 1, 2, (236, 232, 214, 255))
        poly(d, [(cx + 22, cy + 8), (cx + 42, cy + 4 + jaw), (cx + 40, cy + 10 + jaw), (cx + 20, cy + 15)], dark(k, 0.8))
    else:
        rect(d, cx + 28, cy + 3, 9, 1, (30, 8, 18, 255))
        for t in range(3):
            rect(d, cx + 29 + t * 3, cy + 4, 1, 1, (236, 232, 214, 255))
    # 눈과 아귀 초롱
    rect(d, cx + 22, cy - 7, 4, 4, (14, 10, 16, 255))
    rect(d, cx + 23, cy - 6, 2, 2, s['eye'])
    lure = s['lure']
    line(d, (cx + 24, cy - 14), (cx + 34, cy - 24 + wag // 2), dark(fin, 0.7))
    rect(d, cx + 33, cy - 26 + wag // 2, 4, 4, lure)
    rect(d, cx + 34, cy - 25 + wag // 2, 2, 2, light(lure, 0.6))
    # 흉터 / 따개비
    for (bx, by) in ((cx - 6, cy - 6), (cx + 10, cy - 10), (cx - 20, cy)):
        rect(d, bx, by, 2, 2, light(belly, 0.2))


BOSSES.update({
    'leviathan': dict(BOSS, body_fn=body_fish, skin=C('2e5a66'), belly=C('9ab8a8'), fin=C('3e7a80'), eye=C('ffe060'), lure=C('80fff0')),
    'commander': dict(BOSS, head_fn=boss_head_helm, weapon_fn=wpn_sword, tw=17, wlen=26, ww=4, blade_glow=True,
                      helm=C('26222e'), plume=C('8a1a2a'), eye=C('d060ff'), body=C('2e2a3a'), tabard=C('5a1a6a'),
                      belt=C('a08040'), legs=C('221e2c'), boots=C('16141c'), sleeve=C('2e2a3a'), hand=C('221e2c'),
                      cape=C('3a1046'), blade=C('b090ff'), guard=C('a08040'), mantle=C('4a4458')),
})
NEW_BOSSES = ['leviathan', 'commander']

for _b in BOSSES.values():
    if _b.get('front_fn', 1) is None:
        del _b['front_fn']


# ================================================================== 3차: 맵 확장 몬스터 (방패병, 박쥐, 원령, 흑기사)
def front_tower(d, s, hand, pose):
    # 몸을 가리는 큰 방패. 공격(방패 치기) 때는 앞으로 밀려 나간다
    push = 3 if pose.get('kind') == 'atk' and pose.get('i', 0) == 0 else (-1 if pose.get('kind') == 'wind' else 0)
    if pose.get('kind') == 'hurt':
        push = -2
    sx = hand[0] - 2 + push
    sy = s['ground'] - 26 + (1 if pose.get('kind') == 'walk' and pose.get('i', 0) % 2 else 0)
    sh = s['shield']
    rect(d, sx, sy, 6, 20, sh)
    rect(d, sx + 5, sy, 1, 20, light(sh, 0.35))
    rect(d, sx, sy, 1, 20, dark(sh, 0.6))
    rect(d, sx, sy, 6, 1, light(sh, 0.5))
    rect(d, sx, sy + 19, 6, 1, dark(sh, 0.5))
    rect(d, sx + 2, sy + 7, 3, 5, s.get('emblem', C('c8a040')))
    rect(d, sx + 3, sy + 8, 1, 3, light(s.get('emblem', C('c8a040')), 0.4))
    for k in (2, 16):
        rect(d, sx + 2, sy + k, 2, 1, dark(sh, 0.45))


def wpn_spear(d, s, hand, ang, pose):
    v = vec(ang, s.get('wlen', 13))
    tip = (hand[0] + v[0], hand[1] + v[1])
    bv = vec(ang + 180, 5)
    line(d, (hand[0] + bv[0], hand[1] + bv[1]), tip, C('6a4a2a'), 1)
    pv = vec(ang, 3)
    line(d, tip, (tip[0] + pv[0], tip[1] + pv[1]), s['blade'], 2)


def body_bat(d, s, pose):
    cx = _cx(s)
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    k = s['fur']
    w = s['wing']
    if kind == 'wind':
        # 천장에 거꾸로 매달린 모습 (날개로 몸을 감쌌다)
        top = 6
        rect(d, cx - 1, top, 1, 2, dark(k, 0.6))
        rect(d, cx + 1, top, 1, 2, dark(k, 0.6))
        sway = i
        poly(d, [(cx - 5, top + 2), (cx + 5, top + 2), (cx + 4 + sway, top + 12), (cx, top + 15), (cx - 4 + sway, top + 12)], w)
        line(d, (cx, top + 3), (cx + sway, top + 13), dark(w, 0.7))
        rect(d, cx - 2 + sway, top + 12, 5, 4, k)
        rect(d, cx - 1 + sway, top + 13, 1, 1, s['eye'])
        rect(d, cx + 1 + sway, top + 13, 1, 1, s['eye'])
        return
    cy = 20 + ([0, -2, -3, -1][i % 4] if kind == 'walk' else (4 if kind == 'atk' else 0))
    if kind == 'walk':
        flap = [-6, -2, 4, 0][i % 4]
    elif kind == 'atk':
        flap = 6 if i == 0 else 3          # 날개를 접고 내리꽂는다
    else:
        flap = -3
    for side, col in ((-1, dark(w, 0.7)), (1, w)):
        tipx = cx + side * (12 if kind != 'atk' else 8)
        pts = [(cx + side * 2, cy - 1), (cx + side * 7, cy - 5 + flap // 2), (tipx, cy - 3 + flap),
               (cx + side * 9, cy + 2 + flap // 2), (cx + side * 6, cy + 1), (cx + side * 4, cy + 3)]
        poly(d, pts, col)
        line(d, (cx + side * 2, cy - 1), (tipx, cy - 3 + flap), light(col, 0.2))
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 4], fill=k)
    rect(d, cx - 2, cy - 3, 3, 1, light(k, 0.3))
    poly(d, [(cx - 3, cy - 2), (cx - 3, cy - 6), (cx - 1, cy - 3)], dark(k, 0.8))
    poly(d, [(cx + 2, cy - 2), (cx + 3, cy - 6), (cx + 3, cy - 2)], k)
    rect(d, cx, cy - 1, 1, 1, s['eye'])
    rect(d, cx + 2, cy - 1, 1, 1, s['eye'])
    if kind in ('atk', 'hurt'):
        rect(d, cx + 1, cy + 2, 2, 1, (240, 240, 230, 255))   # 송곳니


def body_specter(d, s, pose):
    cx = _cx(s)
    g = s['ground']
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    c = s['veil']
    a = c[3]
    float_y = [0, -1, -2, -1][i % 4]
    top = g - 28 + float_y
    wob = [0, 1, 2, 1][i % 4]
    # 흐늘거리는 옷자락 (반투명)
    pts = [(cx - 3, top), (cx + 4, top + 1), (cx + 7, top + 7), (cx + 9, g - 10), (cx + 6, g - 4 + wob),
           (cx + 3, g - 8), (cx, g - 2 - wob), (cx - 3, g - 8), (cx - 7, g - 5 + wob), (cx - 8, top + 9)]
    poly(d, pts, c)
    poly(d, [(cx - 2, top + 5), (cx + 1, top + 5), (cx - 4, g - 7)], dark(c, 0.6))
    # 해골 얼굴과 빛나는 눈
    bone = s['bone']
    d.ellipse([cx - 2, top + 2, cx + 5, top + 9], fill=bone)
    rect(d, cx, top + 5, 2, 2, (20, 30, 40, 255))
    rect(d, cx + 3, top + 5, 1, 2, (20, 30, 40, 255))
    eye = s['eye'] if kind != 'wind' else light(s['eye'], 0.6)
    rect(d, cx, top + 5, 1, 1, eye)
    rect(d, cx + 3, top + 5, 1, 1, eye)
    # 사슬
    line(d, (cx - 2, top + 12), (cx - 6, top + 18 + wob), s['chain'])
    rect(d, cx - 7, top + 18 + wob, 2, 2, s['chain'])
    # 팔 (뻗는 손)
    reach = {'walk': 3, 'wind': -1, 'atk': 9 if i == 0 else 6, 'hurt': 0}[kind]
    line(d, (cx + 4, top + 11), (cx + 8 + reach, top + 12 - (2 if kind == 'wind' else 0)), c, 2)
    for k in range(3):
        rect(d, cx + 9 + reach, top + 10 + k, 1, 1, bone)
    # 흩날리는 영기
    for k in range(3):
        rect(d, cx - 9 - k * 2 + ((i + k) % 2), top + 14 + k * 4, 1, 1, light(c, 0.5)[:3] + (int(a * 0.8),))


ENEMIES.update({
    # 방패병: 큰 방패로 앞을 막는다. 뒤나 방패 치기 직후를 노려야 한다
    'shieldbearer': dict(ENEMY, head_fn=head_knight, weapon_fn=wpn_spear, front_fn=front_tower, tw=9, wlen=12,
                         helm=C('7a6a58'), plume=C('8a2a2a'), eye=C('ffb040'), body=C('5a4c40'), tabard=C('6a2a2a'),
                         belt=C('2a1e16'), legs=C('4a3e34'), boots=C('2a1e16'), sleeve=C('5a4c40'), hand=C('4a3e34'),
                         blade=C('c8ccd4'), shield=C('6e5a44'), emblem=C('c8a040'), walk_wpn=70),
    # 천장 박쥐: 매달려 있다가 내리꽂는다 (예고 행 = 매달린 모습)
    'bat': dict(ENEMY, body_fn=body_bat, fur=C('4a3a52'), wing=C('3a2a44'), eye=C('ff4040')),
    # 원령: 벽을 뚫고 떠다니는 반투명 유령
    'specter': dict(ENEMY, body_fn=body_specter, veil=C('7ab8c8', 170), bone=C('d8e4e0'), eye=C('80fff0'), chain=C('6a7a80')),
    # 흑기사(정예): 대검으로 내려찍어 그림자 충격파를 보낸다
    'dread_knight': dict(ENEMY, head_fn=head_knight, weapon_fn=wpn_sword, tw=10, leg=9, torso=8, wlen=15, ww=3, blade_glow=True,
                         helm=C('2e2a3a'), plume=C('6a2a8a'), eye=C('c060ff'), body=C('3a3448'), tabard=C('4a1e5a'),
                         belt=C('1e1a26'), legs=C('2a2636'), boots=C('16141e'), sleeve=C('3a3448'), hand=C('2a2636'),
                         blade=C('a080e0'), guard=C('8a6ab0'), cape=C('2a1236'), mantle=C('4a4460')),
})
NEW_ENEMIES = ['shieldbearer', 'bat', 'specter', 'dread_knight']


# ================================================================== 5차: 7구역 곁가지 (폭풍 둥지): 하피, 폭풍의 여왕
# 하피: 사람 상반신에 큰 날개와 새 다리. 땅에 서지 않고 떠 있다. u = 크기 배수 (적 1, 보스 2)
def body_harpy(d, s, pose):
    u = s.get('u', 1)
    F2 = s.get('F', F)
    cx = F2 // 2
    i = pose.get('i', 0)
    kind = pose.get('kind', 'walk')
    bob = [0, -1, -2, -1][i % 4] if kind in ('walk', 'idle') else (1 if kind == 'hurt' else 0)
    cy = (int(F2 * 0.42) if u == 1 else 34) + bob * u   # 보스는 발이 시트 바닥선(66) 근처에 오게
    if kind == 'walk':
        flap = [-7, -2, 5, 1][i % 4]
    elif kind == 'idle':
        flap = [-4, -1, 3, 0][i % 4]
    elif kind == 'wind':
        flap = -9 - i            # 날개를 한껏 치켜든다
    elif kind == 'atk':
        flap = 7 if i == 0 else 4   # 날개를 내리치며 발톱을 뻗는다
    else:
        flap = 2
    skin = s['skin']
    feather = s['feather']
    wing = s['wing']
    hair = s['hair']
    talon = s['talon']
    # 날개 두 장 (뒤쪽은 어둡게, 조금 뒤로)
    for back, col in ((1, dark(wing, 0.62)), (0, wing)):
        ox = -2 * u * back
        sx, sy = cx - 1 * u + ox, cy - 3 * u
        tip = (cx - 17 * u + ox, cy - 9 * u + flap * u)
        pts = [(sx, sy), (cx - 8 * u + ox, cy - 8 * u + (flap * u) // 2), tip,
               (cx - 16 * u + ox, cy - 4 * u + flap * u), (cx - 13 * u + ox, cy - 1 * u + (flap * u) // 2),
               (cx - 14 * u + ox, cy + 2 * u + (flap * u) // 2), (cx - 9 * u + ox, cy + 3 * u + (flap * u) // 3),
               (cx - 9 * u + ox, cy + 6 * u), (cx - 4 * u + ox, cy + 4 * u)]
        poly(d, pts, col)
        line(d, (sx, sy), tip, light(col, 0.3), u)
        for k in range(3):   # 깃털 결
            a = (cx - (7 + k * 3) * u + ox, cy - (5 - k) * u + (flap * u) // 2)
            line(d, a, (a[0] - 2 * u, a[1] + 4 * u), dark(col, 0.75), 1)
    # 꽁지깃
    poly(d, [(cx - 3 * u, cy + 6 * u), (cx - 11 * u, cy + 11 * u), (cx - 8 * u, cy + 12 * u), (cx - 2 * u, cy + 9 * u)], dark(feather, 0.8))
    # 깃털 덮인 허벅지
    d.ellipse([cx - 4 * u, cy + 3 * u, cx + 3 * u, cy + 10 * u], fill=feather)
    rect(d, cx - 3 * u, cy + 4 * u, 4 * u, u, light(feather, 0.25))
    # 새 다리와 발톱 (공격 때는 앞으로 뻗는다)
    reach = (7 if i == 0 else 5) if kind == 'atk' else (2 if kind == 'wind' else 0)
    for k, col in ((0, dark(talon, 0.7)), (1, talon)):
        hip = (cx - u + k * 2 * u, cy + 9 * u)
        foot = (cx - 2 * u + k * 3 * u + reach * u, cy + 15 * u - (reach * u) // 2)
        line(d, hip, foot, col, u)
        for t in (-1, 0, 1):
            v = vec(70 - reach * 6 + t * 30, 3 * u)
            line(d, foot, (foot[0] + v[0], foot[1] + v[1]), s['claw'], 1)
    # 몸통 (깃털 가슴)
    rect(d, cx - 3 * u, cy - 4 * u, 6 * u, 9 * u, skin)
    rect(d, cx - 3 * u, cy - 4 * u, u, 9 * u, dark(skin, 0.7))
    poly(d, [(cx - 3 * u, cy + 1 * u), (cx + 3 * u, cy - 1 * u), (cx + 3 * u, cy + 5 * u), (cx - 3 * u, cy + 5 * u)], feather)
    rect(d, cx - 2 * u, cy + 2 * u, 4 * u, u, light(feather, 0.3))
    # 머리: 길게 흩날리는 머리칼
    hx, hy = cx - 2 * u, cy - 11 * u
    wave = [0, 1, 2, 1][i % 4]
    poly(d, [(hx, hy), (hx + 5 * u, hy - u), (hx - 2 * u, hy + 4 * u), (hx - 7 * u, hy + 7 * u + wave * u), (hx - 4 * u, hy + 9 * u)], hair)
    rect(d, hx, hy + u, 6 * u, 6 * u, skin)
    rect(d, hx, hy + u, u, 6 * u, dark(skin, 0.7))
    rect(d, hx - u, hy, 6 * u, 2 * u, hair)
    rect(d, hx - u, hy + 2 * u, 2 * u, 5 * u, hair)
    eye = s['eye'] if kind != 'hurt' else light(s['eye'], 0.5)
    rect(d, hx + 4 * u, hy + 3 * u, u, u, eye)
    if kind in ('wind', 'atk'):
        rect(d, hx + 3 * u, hy + 5 * u, 2 * u, u, (40, 10, 20, 255))   # 비명
    if 'crown' in s:
        cr = s['crown']
        for k in range(4):
            poly(d, [(hx - u + k * 2 * u, hy), (hx + k * 2 * u, hy - (4 + (k % 2) * 2) * u), (hx + u + k * 2 * u, hy)], cr)
        rect(d, hx - u, hy, 8 * u, u, light(cr, 0.3))
    # 팔: 날개 끝처럼 깃털이 달린 팔 (공격 때 앞으로)
    arm = {'walk': 40, 'idle': 50, 'wind': 160, 'atk': 95, 'hurt': -40}[kind]   # 0 아래, 90 앞, 180 위
    sh = (cx + 2 * u, cy - 3 * u)
    v = vec(arm, 6 * u)
    hand = (sh[0] + v[0], sh[1] + v[1])
    line(d, sh, hand, skin, u + 1 if u > 1 else 1)
    wpn_claw(d, s, hand, arm, pose)
    if kind == 'wind' and 'spark' in s:   # 폭풍의 여왕: 손끝에 번개
        sp = s['spark']
        for k in range(3):
            a = (hand[0] + (k - 1) * 3 * u, hand[1] - 2 * u)
            line(d, a, (a[0] + u * (1 if k % 2 else -1), a[1] - 3 * u), sp, 1)


def make_harpy_boss(spec, path):
    rows = []
    for kind, n in (('idle', 4), ('walk', 4), ('wind', 2), ('atk', 2)):
        rows.append([humanoid(spec, dict(kind=kind, i=i)) for i in range(n)])
    build_sheet(rows, 4).save(path)


ENEMIES.update({
    # 하피: 공중에서 깃털을 부채꼴로 던지고, 가끔 발톱으로 내리꽂는다
    'harpy': dict(ENEMY, body_fn=body_harpy, skin=C('c8a890'), feather=C('7a7a8e'), wing=C('5a5c74'), hair=C('3a3450'),
                  talon=C('c8a040'), claw=C('f0ead8'), eye=C('ffe060')),
})
BOSSES.update({
    # 폭풍의 여왕: 큰 하피. 번개 왕관과 푸른 깃털
    'tempest': dict(BOSS, body_fn=body_harpy, u=2, skin=C('d8c0b0'), feather=C('4e6a9a'), wing=C('34507e'), hair=C('dce4f4'),
                    talon=C('e0b850'), claw=C('f4f0e0'), eye=C('80f0ff'), crown=C('f0d060'), spark=C('c0f4ff')),
})
STORM_ENEMIES = ['harpy']
STORM_BOSSES = ['tempest']


# ================================================================== 6차: 숨겨진 진보스 혼돈의 목소리 (chaoswell 방)
# 우물 밑바닥의 검붉은 덩어리: 여러 개의 눈, 이빨 난 아가리, 아래로 늘어진 촉수, 머리 위에 떠 있는 금 간 왕관(왕이 판 "영원")
def body_chaos(d, s, pose):
    F2 = s.get('F', F)
    cx = F2 // 2
    i = pose.get('i', 0)
    kind = pose.get('kind', 'idle')
    bob = [0, -1, -2, -1][i % 4] if kind in ('idle', 'walk') else 0
    cy = 44 + bob
    mass, rim, glow, eye_c, tooth = s['mass'], s['rim'], s['glow'], s['eye'], s['tooth']
    swell = 2 if kind == 'wind' else (1 if kind == 'atk' else 0)
    # 촉수: 아래로 늘어져 흔들린다 (예고 때는 위로 치켜든다)
    for k in range(6):
        bx = cx - 15 + k * 6
        sway = [-2, -1, 1, 2][(i + k) % 4]
        pts = [(bx, cy + 10)]
        for seg in range(1, 5):
            if kind == 'wind':
                px_ = bx + (k - 2.5) * seg * 1.8 + sway
                py_ = cy + 10 + seg * 3 - max(seg - 2, 0) * 5   # 벌어지며 끝이 위로 말려 올라간다
            elif kind == 'atk':
                px_ = bx + (k - 2.5) * seg * 1.6
                py_ = cy + 10 + seg * 4
            else:
                px_ = bx + sway * seg * 0.6 + (k - 2.5) * seg * 0.5
                py_ = cy + 10 + seg * 4
            pts.append((px_, py_))
        for a, b in zip(pts, pts[1:]):
            line(d, a, b, dark(mass, 0.8), 3 if pts.index(a) < 2 else 2)
        tip = pts[-1]
        rect(d, tip[0], tip[1], 1, 1, rim)
    # 몸 덩어리 (뒤 그림자 -> 몸 -> 위쪽 빛)
    w = 21 + swell
    h = 17 + swell
    d.ellipse([cx - w - 1, cy - h + 1, cx + w - 1, cy + h + 1], fill=dark(mass, 0.6))
    d.ellipse([cx - w, cy - h, cx + w, cy + h], fill=mass)
    d.ellipse([cx - w + 3, cy - h + 2, cx + w - 6, cy - 2], fill=light(mass, 0.12))
    # 몸 둘레의 꿈틀거리는 혹
    for k in range(7):
        ang = -150 + k * 50 + i * 7
        v = vec(ang, w - 1)
        r = 4 + (k + i) % 3
        d.ellipse([cx + v[0] - r, cy + v[1] * (h / w) - r, cx + v[0] + r, cy + v[1] * (h / w) + r], fill=mass)
    # 자홍 테두리 빛
    d.arc([cx - w, cy - h, cx + w, cy + h], 200, 340, fill=rim, width=1)
    # 작은 눈들 (깜빡인다)
    smalls = [(-13, -6), (12, -8), (-8, 6), (15, 4), (-17, 2), (4, -12)]
    for k, (ex, ey) in enumerate(smalls):
        shut = (k + i) % 5 == 0 and kind in ('idle', 'walk')
        if shut:
            rect(d, cx + ex - 2, cy + ey, 4, 1, dark(rim, 0.6))
        else:
            rect(d, cx + ex - 2, cy + ey - 1, 4, 3, eye_c)
            rect(d, cx + ex, cy + ey - 1, 1, 3, (20, 0, 10, 255))
    # 가운데 큰 눈 (예고 때 크게 뜨고 빛난다), 오른쪽을 본다
    ew = 7 if kind in ('wind', 'atk') else 6
    eh = 5 if kind in ('wind', 'atk') else 3
    d.ellipse([cx - ew, cy - 6 - eh, cx + ew, cy - 6 + eh], fill=light(eye_c, 0.5))
    d.ellipse([cx - 3 + 2, cy - 6 - min(eh, 3), cx + 3 + 2, cy - 6 + min(eh, 3)], fill=glow)
    rect(d, cx + 1, cy - 8, 2, 5, (16, 0, 8, 255))
    rect(d, cx + 3, cy - 8, 1, 1, (255, 255, 255, 255))
    # 아가리 (공격 때 크게 벌린다)
    mo = {'atk': 6, 'wind': 3}.get(kind, 2)
    mw = 10
    poly(d, [(cx - mw, cy + 4), (cx + mw, cy + 4), (cx + mw - 2, cy + 4 + mo), (cx - mw + 2, cy + 4 + mo)], (14, 0, 8, 255))
    for k in range(5):
        tx = cx - mw + 2 + k * 4
        poly(d, [(tx, cy + 4), (tx + 2, cy + 4), (tx + 1, cy + 6)], tooth)
        poly(d, [(tx + 1, cy + 4 + mo), (tx + 3, cy + 4 + mo), (tx + 2, cy + 2 + mo)], tooth)
    if kind == 'atk':
        d.ellipse([cx - 4, cy + 5, cx + 4, cy + 3 + mo], fill=glow)
    # 금 간 왕관: 머리 위에 기울어져 떠 있다
    crown = s['crown']
    ky = cy - h - 8 + [0, -1, -1, 0][i % 4]
    kx = cx - 7
    rect(d, kx, ky + 3, 14, 3, crown)
    for k in range(4):
        poly(d, [(kx + k * 4, ky + 3), (kx + 1 + k * 4, ky - 1 - (k % 2) * 2), (kx + 3 + k * 4, ky + 3)], crown)
    rect(d, kx, ky + 3, 14, 1, light(crown, 0.4))
    line(d, (kx + 6, ky), (kx + 8, ky + 5), (30, 10, 20, 255), 1)   # 금
    rect(d, kx + 10, ky + 4, 2, 1, s['glow'])
    # 예고: 몸 둘레로 튀는 자홍 불꽃
    if kind == 'wind':
        for k in range(6):
            v = vec(k * 60 + i * 30, w + 6)
            rect(d, cx + v[0], cy + v[1] * 0.85, 2, 2, rim)


def make_chaos_boss(spec, path):
    rows = []
    for kind, n in (('idle', 4), ('walk', 4), ('wind', 2), ('atk', 2)):
        rows.append([humanoid(spec, dict(kind=kind, i=i)) for i in range(n)])
    build_sheet(rows, 4).save(path)


BOSSES.update({
    'chaos': dict(BOSS, body_fn=body_chaos, mass=C('3a0a2e'), rim=C('ff4a9a'), glow=C('ffd0e8'), eye=C('ff7ab8'),
                  tooth=C('e8dcd0'), crown=C('c8a040')),
})
CHAOS_BOSSES = ['chaos']


_enemy_heroes()   # 사람형 적은 새 격자 그림으로 (2026-12-18)

COLOSSUS_BOSSES = ['gravekeeper']
# 예전 묘지기 그림(두건 쓴 해골 사령술사)은 5구역 곁가지 선택 보스 '금서의 묘지기'(undertaker)로 쓴다
BOSSES['undertaker'] = dict(BOSSES['gravekeeper'])


# ================================================================== 2026-12-18 새 사람형 보스 도트
# 적과 같은 머리·몸통 틀을 Scale2x(도트 확대: 대각선을 매끈하게)로 두 배 키운 24칸 x 26줄 격자 + 보스 크기 팔다리
def scale2x(rows):
    h, w = len(rows), len(rows[0])
    out = [[None] * (w * 2) for _ in range(h * 2)]
    g = lambda x, y: rows[y][x] if 0 <= x < w and 0 <= y < h else '.'
    for y in range(h):
        for x in range(w):
            P, A, B, Cc, D = g(x, y), g(x, y - 1), g(x + 1, y), g(x - 1, y), g(x, y + 1)
            e0 = e1 = e2 = e3 = P
            if Cc == A and Cc != D and A != B:
                e0 = A
            if A == B and A != Cc and B != D:
                e1 = B
            if D == Cc and D != B and Cc != A:
                e2 = Cc
            if B == D and B != A and D != Cc:
                e3 = D
            out[y * 2][x * 2], out[y * 2][x * 2 + 1], out[y * 2 + 1][x * 2], out[y * 2 + 1][x * 2 + 1] = e0, e1, e2, e3
    return [''.join(r) for r in out]


_BOSS_HEAD_OF = {'boss_head_helm': 'head_knight', 'boss_head_hood': 'head_hood', 'boss_head_mage': 'head_mage',
                 'boss_head_cage': 'head_cage', 'boss_head_skull': 'head_skull'}


def boss_hero(s):
    hn = _BOSS_HEAD_OF.get(s['head_fn'].__name__)
    if hn is None:
        return None
    q = dict(s)
    q['head_fn'] = globals()[hn]
    if 'crown' in q:
        q['plume'] = q['crown']
    H = enemy_hero(q)
    if H is None:
        return None
    H['grid'] = [r.replace('K', '.') if ('plume' in s or 'crown' in s) and i < 4 else r for i, r in enumerate(scale2x(H['grid']))]
    big = 2
    H.update(gw=24, fsh=(16, 14), bsh=(8, 14), face=(16, 6), arm_len=s.get('arm', 10) * 1.35,
             leg_h=s.get('leg', 13) + 7, thigh=s.get('leg', 13) * 0.75, shin=s.get('leg', 13) * 0.72,
             thigh_w=H['thigh_w'] * 1.8, shin_w=H['shin_w'] * 1.8, arm_w=H['arm_w'] * 1.8, fore_w=H['fore_w'] * 1.8,
             small_boot=False)
    if 'cape_top' in H:
        H.update(cape_top=13, cape_x=5)
    if H.get('is_robe'):
        H.update(robe_top=22, robe_l=6, robe_r=17)
    if 'scarf_at' in H:
        H['scarf_at'] = (8, 12)
    if 'plume' in s and 'crown' not in s:
        H['plume'] = _tri(s['plume'], 0.3, 0.65)
    if 'crown' in s:
        H['crown'] = (s['crown'], dark(s['crown'], 0.65), s.get('eye', C('c060ff')))
    if 'mantle' in s:
        H['pauldron'] = _tri(s['mantle'], 0.3, 0.62)
    return H


def _boss_heroes():
    for _k, _s in BOSSES.items():
        if _k in ('undertaker', 'gravekeeper') or 'body_fn' in _s or 'hero' in _s:
            continue
        _h = boss_hero(_s)
        if _h is not None:
            _s['hero'] = _h


_boss_heroes()

if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else 'assets/sprites'
    os.makedirs(out, exist_ok=True)
    if len(sys.argv) > 2 and sys.argv[2] == 'grips':   # 플레이어 시트(기본 + 무기 종류별)만 다시 그린다
        for k, s in CHARS.items():
            make_player(s, os.path.join(out, 'player_%s.png' % k))
        print('ok', make_player_grips(out))
        sys.exit(0)
    if len(sys.argv) > 2 and sys.argv[2] == 'chaos':   # 숨겨진 진보스 혼돈의 목소리만 다시 그린다
        for k in CHAOS_BOSSES:
            make_chaos_boss(BOSSES[k], os.path.join(out, 'boss_%s.png' % k))
        print('ok', CHAOS_BOSSES)
        sys.exit(0)
    if len(sys.argv) > 2 and sys.argv[2] == 'storm':   # 7구역 곁가지(폭풍 둥지)의 하피와 폭풍의 여왕만 다시 그린다
        for k in STORM_ENEMIES:
            make_enemy(ENEMIES[k], os.path.join(out, 'enemy_%s.png' % k))
        for k in STORM_BOSSES:
            make_harpy_boss(BOSSES[k], os.path.join(out, 'boss_%s.png' % k))
        print('ok', STORM_ENEMIES + STORM_BOSSES)
        sys.exit(0)
    if len(sys.argv) > 2 and sys.argv[2] == 'new':   # 새로 추가한 적만 다시 그린다
        for k in NEW_ENEMIES:
            make_enemy(ENEMIES[k], os.path.join(out, 'enemy_%s.png' % k))
        for k in NEW_BOSSES:
            make_boss(BOSSES[k], os.path.join(out, 'boss_%s.png' % k))
        print('ok', NEW_ENEMIES + NEW_BOSSES)
        sys.exit(0)
    for k, s in CHARS.items():
        make_player(s, os.path.join(out, 'player_%s.png' % k))
    make_player_grips(out)
    for k, s in ENEMIES.items():
        make_enemy(s, os.path.join(out, 'enemy_%s.png' % k))
    for k, s in BOSSES.items():
        if k in COLOSSUS_BOSSES:   # 뼈의 거상은 tools/make_colossus.py 가 그린다
            continue
        if k in STORM_BOSSES:
            make_harpy_boss(s, os.path.join(out, 'boss_%s.png' % k))
        elif k in CHAOS_BOSSES:
            make_chaos_boss(s, os.path.join(out, 'boss_%s.png' % k))
        else:
            make_boss(s, os.path.join(out, 'boss_%s.png' % k))
    print('ok', sorted(os.listdir(out)))
