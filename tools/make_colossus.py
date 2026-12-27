"""그림자 성 3구역 보스 '망자의 묘지기'(gravekeeper) 그림: 뼈의 거상 (2026-12-18).
사용법: python3 tools/make_colossus.py  →  assets/sprites/boss_gravekeeper.png
(make_sprites.py 는 gravekeeper 를 건너뛴다. 가슴 속 불꽃은 pixelfx shadow-flames = assets/fx/dread_flame)
Shadow Castle boss: the Bone Colossus. A floating horned skull-titan with a violet soul fire in its ribs.
Drawn part by part (procedurally shaded) so it can be baked into sheets or exported as rig parts."""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage


def hx(s):
    s = s.lstrip("#"); return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sprites")
BONE = [hx(c) for c in ["#1a1814", "#3a352c", "#5e5648", "#8a806c", "#b8ad96", "#e4dcc8", "#fffaf0"]]
BONE_BACK = [hx(c) for c in ["#100e0d", "#26221d", "#3d3830", "#5a5446", "#7d7563", "#a39a85", "#c8c0aa"]]
HORN = [hx(c) for c in ["#0c0a10", "#1d1724", "#30263c", "#4a3c5c", "#6c5a84", "#9480b0"]]
GLOW = [hx(c) for c in ["#481c88", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"]]
OUTLINE = hx("#0b0912")
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 + 1 / 32

CW, CH = 288, 256          # boss canvas
ORIGIN = (144, 182)         # spine base (float point); everything is placed relative to this

def bayer_grid(w, h):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]
DG = bayer_grid(CW, CH)

class Layer:
    """A part's mask on the full boss canvas."""
    def __init__(self):
        self.m = Image.new("L", (CW, CH), 0); self.d = ImageDraw.Draw(self.m)
    def arr(self): return np.array(self.m) > 0

def capsule(d, p0, p1, w, knob=1.35):
    d.line([p0, p1], fill=255, width=int(w))
    for p in (p0, p1):
        r = w * knob / 2
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=255)

def taper(d, pts, w0, w1):
    n = len(pts)
    for i in range(n - 1):
        w = w0 + (w1 - w0) * i / (n - 1)
        d.line([pts[i], pts[i + 1]], fill=255, width=max(1, int(round(w))))
        r = w / 2
        d.ellipse([pts[i][0] - r, pts[i][1] - r, pts[i][0] + r, pts[i][1] + r], fill=255)

def shade(mask, ramp, base=0.45, contrast=0.5, lo=1):
    """Volumetric shading from the mask itself: light from the upper-left."""
    f = ndimage.gaussian_filter(mask.astype(float), 2.2)
    gy, gx = np.gradient(f)
    nx, ny = -gx, -gy
    nl = np.hypot(nx, ny) + 1e-6
    lam = (nx * -0.6 + ny * -0.8) / nl * np.clip(nl * 8, 0, 1)
    depth = np.clip(ndimage.distance_transform_edt(mask), 0, 6) / 6
    t = base + contrast * lam * 0.7 + 0.25 * depth
    n = len(ramp)
    idx = np.floor(np.clip(t, 0, 0.999) * (n - lo) + DG - 0.5 + lo).astype(int)
    idx = np.clip(idx, lo, n - 1)
    rgb = np.array(ramp)[idx]
    return rgb

class Boss:
    def __init__(self):
        self.img = np.zeros((CH, CW, 4), np.uint8)

    def paint(self, mask, rgb, outline=True):
        if outline:
            ring = ndimage.binary_dilation(mask) & ~mask
            self.img[ring, :3] = OUTLINE; self.img[ring, 3] = 255
        self.img[mask, :3] = rgb[mask]; self.img[mask, 3] = 255

    def px(self, x, y, c, a=255):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < CW and 0 <= y < CH:
            self.img[y, x, :3] = c; self.img[y, x, 3] = a

    def glow(self, cx, cy, r, color, strength=0.6):
        yy, xx = np.mgrid[0:CH, 0:CW]
        d = np.hypot(xx - cx, yy - cy) / r
        a = np.clip(1 - d, 0, 1) ** 2 * strength
        on = a > DG * 0.9
        put = on & (self.img[:, :, 3] > 0)
        c = np.array(color)
        self.img[put, :3] = (self.img[put, :3] * 0.45 + c * 0.55).astype(np.uint8)

# ------------------------------------------------------------------ parts
def P(o, x, y):
    return (o[0] + x, o[1] + y)

def draw_tail(b, o, sway):
    L = Layer()
    pts = []
    for i in range(9):
        t = i / 8
        pts.append(P(o, math.sin(sway + t * 2.4) * 10 * t, 4 + i * 7))
    for i, p in enumerate(pts):
        r = 6 - i * 0.5
        L.d.ellipse([p[0] - r, p[1] - r * 0.7, p[0] + r, p[1] + r * 0.7], fill=255)
    m = L.arr()
    b.paint(m, shade(m, BONE_BACK, base=0.35))
    # fading smoke motes under the tail
    rng = np.random.default_rng(int(sway * 100) % 1000)
    end = pts[-1]
    for k in range(22):
        x = end[0] + rng.normal(0, 5); y = end[1] + 4 + rng.uniform(0, 22)
        b.px(x, y, GLOW[0] if k % 3 else GLOW[1], 200)

def draw_ribcage(b, o, breathe):
    """o = top of spine (neck base)."""
    L = Layer()
    # spine
    for i in range(10):
        y = 6 + i * 8
        L.d.rounded_rectangle([o[0] - 5, o[1] + y, o[0] + 5, o[1] + y + 6], 2, fill=255)
    m_spine = L.arr()
    # ribs
    R = Layer()
    for i in range(5):
        y0 = 14 + i * 12
        span = 38 - i * 3 + breathe
        for s in (-1, 1):
            pts = []
            for k in range(12):
                t = k / 11
                x = s * (5 + span * math.sin(t * math.pi * 0.85))
                y = y0 + t * 20 + math.sin(t * math.pi) * -4
                pts.append(P(o, x, y))
            taper(R.d, pts, 6 - i * 0.4, 3)
    # clavicles
    for s in (-1, 1):
        capsule(R.d, P(o, s * 4, 4), P(o, s * 40, 0), 6, knob=1.2)
    m_ribs = R.arr()
    b.paint(m_spine, shade(m_spine, BONE_BACK, base=0.4))
    b.paint(m_ribs, shade(m_ribs, BONE, base=0.42))
    return m_ribs

def draw_core(b, o, frame, flames):
    f = flames[frame % len(flames)]
    fw, fh = f.size
    big = f.resize((fw, fh), Image.NEAREST)
    x0, y0 = int(o[0] - fw / 2), int(o[1] + 66 - 94)
    src = np.array(big)
    for y in range(fh):
        for x in range(fw):
            a = src[y, x, 3]
            X, Y = x0 + x, y0 + y
            if a > 40 and 0 <= X < CW and 0 <= Y < CH:
                bg = b.img[Y, X, :3].astype(float)
                k = a / 255
                b.img[Y, X, :3] = (bg * (1 - k) + src[y, x, :3] * k).astype(np.uint8)
                b.img[Y, X, 3] = max(b.img[Y, X, 3], a)

def draw_arm(b, sh, up, fore, hand_curl, back):
    ramp = BONE_BACK if back else BONE
    L = Layer()
    a = math.radians(up)
    el = (sh[0] + math.cos(a) * 46, sh[1] + math.sin(a) * 46)
    capsule(L.d, sh, el, 11, knob=1.45)
    m = L.arr(); b.paint(m, shade(m, ramp, base=0.42))
    F = Layer()
    a2 = math.radians(fore)
    wr = (el[0] + math.cos(a2) * 42, el[1] + math.sin(a2) * 42)
    nx, ny = -math.sin(a2), math.cos(a2)
    for off, w in ((-3.5, 6), (3.5, 5)):
        capsule(F.d, (el[0] + nx * off * 0.6, el[1] + ny * off * 0.6), (wr[0] + nx * off, wr[1] + ny * off), w, knob=1.3)
    m = F.arr(); b.paint(m, shade(m, ramp, base=0.4))
    # hand: palm + four clawed fingers
    H = Layer()
    palm = (wr[0] + math.cos(a2) * 8, wr[1] + math.sin(a2) * 8)
    H.d.ellipse([palm[0] - 9, palm[1] - 8, palm[0] + 9, palm[1] + 8], fill=255)
    claws = []
    for k in range(4):
        spread = (k - 1.5) * 22
        ang = fore + spread
        p = (palm[0] + math.cos(math.radians(ang)) * 6, palm[1] + math.sin(math.radians(ang)) * 6)
        pts = [p]
        seg = [11, 9, 7]
        cur = ang
        for j in range(3):
            cur += hand_curl * (1 if spread >= 0 else -1) * (0.6 + j * 0.3)
            q = (pts[-1][0] + math.cos(math.radians(cur)) * seg[j], pts[-1][1] + math.sin(math.radians(cur)) * seg[j])
            pts.append(q)
        taper(H.d, pts, 5, 3)
        claws.append((pts[-1], cur))
    # thumb
    ta = fore - 75
    t0 = (palm[0] + math.cos(math.radians(ta)) * 7, palm[1] + math.sin(math.radians(ta)) * 7)
    t1 = (t0[0] + math.cos(math.radians(ta + 30)) * 10, t0[1] + math.sin(math.radians(ta + 30)) * 10)
    taper(H.d, [t0, t1], 5, 3)
    m = H.arr(); b.paint(m, shade(m, ramp, base=0.45))
    C = Layer()
    for tip, cur in claws:
        a = math.radians(cur)
        p2 = (tip[0] + math.cos(a) * 7, tip[1] + math.sin(a) * 7)
        nx, ny = -math.sin(a) * 2.2, math.cos(a) * 2.2
        C.d.polygon([(tip[0] + nx, tip[1] + ny), (tip[0] - nx, tip[1] - ny), p2], fill=255)
    m = C.arr(); b.paint(m, shade(m, HORN, base=0.5))
    return palm

def draw_skull(b, o, jaw_open, eye):
    """o = neck point (bottom of skull)."""
    cx, cy = o[0], o[1] - 30
    # horns (behind cranium)
    Hn = Layer()
    for s in (-1, 1):
        pts = []
        for k in range(14):
            t = k / 13
            ang = math.radians(-160 + 140 * t) if s < 0 else math.radians(-20 - 140 * t)
            r = 20 + t * 26
            x = cx + s * (14 + t * 30) + s * math.cos(ang) * 0
            y = cy - 12 - math.sin(t * math.pi * 0.9) * 26 - t * 8
            x += s * math.sin(t * 3.0) * 4
            pts.append((x, y))
        taper(Hn.d, pts, 11, 2)
    m = Hn.arr(); b.paint(m, shade(m, HORN, base=0.45, contrast=0.6))
    # jaw (behind upper skull so the teeth overlap)
    J = Layer()
    jy = cy + 18 + jaw_open
    J.d.polygon([(cx - 17, cy + 8), (cx - 15, jy + 6), (cx - 6, jy + 12), (cx + 6, jy + 12), (cx + 15, jy + 6), (cx + 17, cy + 8),
                 (cx + 12, jy - 2), (cx - 12, jy - 2)], fill=255)
    mj = J.arr(); b.paint(mj, shade(mj, BONE, base=0.4))
    for k in range(-4, 5):        # lower teeth
        x = cx + k * 2.6
        for dy in range(3):
            b.px(x, jy - 3 - dy, BONE[6] if dy < 2 else BONE[4])
        b.px(x + 1.3, jy - 3, BONE[2])
    # cranium + face
    S = Layer()
    S.d.ellipse([cx - 25, cy - 26, cx + 25, cy + 14], fill=255)
    S.d.polygon([(cx - 21, cy), (cx + 21, cy), (cx + 14, cy + 22), (cx - 14, cy + 22)], fill=255)
    ms = S.arr(); b.paint(ms, shade(ms, BONE, base=0.48))
    # eye sockets
    E = Layer()
    for s in (-1, 1):
        ex = cx + s * 10
        E.d.polygon([(ex - 7 * s, cy - 6), (ex + 7 * s, cy - 9), (ex + 8 * s, cy + 1), (ex + 1 * s, cy + 5), (ex - 6 * s, cy + 2)], fill=255)
    E.d.polygon([(cx - 3, cy + 7), (cx + 3, cy + 7), (cx, cy + 12)], fill=255)   # nose
    me = E.arr()
    b.img[me, :3] = hx("#0d0a12"); b.img[me, 3] = 255
    # brow shading line over the sockets
    for s in (-1, 1):
        for k in range(14):
            b.px(cx + s * (3 + k), cy - 10 - (k > 9) * (k - 9) * 0.5, BONE[3])
    # cracks
    for (x, y) in [(cx - 12, cy - 22), (cx - 11, cy - 21), (cx - 11, cy - 20), (cx - 10, cy - 19), (cx - 10, cy - 18), (cx - 9, cy - 17),
                   (cx + 15, cy - 16), (cx + 16, cy - 15), (cx + 16, cy - 14)]:
        b.px(x, y, BONE[2])
    # upper teeth
    for k in range(-5, 6):
        x = cx + k * 2.4
        for dy in range(4):
            b.px(x, cy + 18 + dy, BONE[6] if dy < 3 else BONE[4])
        b.px(x + 1.2, cy + 18, BONE[2])
    # burning eyes
    for s in (-1, 1):
        ex, ey = cx + s * 10, cy - 2
        for dx, dy, c in [(0, 0, GLOW[4]), (1, 0, GLOW[3]), (-1, 0, GLOW[3]), (0, -1, GLOW[3]), (0, 1, GLOW[2]),
                          (1, 1, GLOW[2]), (-1, 1, GLOW[2]), (0, -2, GLOW[2]), (s, -3, GLOW[1])]:
            b.px(ex + dx, ey + dy, c)
        b.glow(ex, ey, 9 + eye * 3, GLOW[1], 0.5)

# ------------------------------------------------------------------ poses
def load_flames():
    sh = Image.open(os.path.join(ROOT, "assets/fx/dread_flame.png")).convert("RGBA")
    j = json.load(open(os.path.join(ROOT, "assets/fx/dread_flame.json")))
    fr = j["frames"] if isinstance(j["frames"], list) else list(j["frames"].values())
    return [sh.crop((f["frame"]["x"], f["frame"]["y"], f["frame"]["x"] + f["frame"]["w"], f["frame"]["y"] + f["frame"]["h"])).resize((78, 84), Image.NEAREST) for f in fr]

FLAMES = None

def render(q, frame=0):
    """q: bob, head_dy, jaw, eye, breathe, tail, arms: ((up, fore, curl) left, right)"""
    global FLAMES
    FLAMES = FLAMES or load_flames()
    b = Boss()
    base = (ORIGIN[0], ORIGIN[1] + q["bob"])
    neck = (base[0], base[1] - 100)
    (lu, lf, lc), (ru, rf, rc) = q["arms"]
    # back-most: left arm drawn as the far arm (darker)
    draw_arm(b, (neck[0] - 40, neck[1] + 2), lu, lf, lc, back=True)
    draw_tail(b, (base[0], base[1] - 22), q["tail"])
    draw_core(b, neck, frame, FLAMES)
    draw_ribcage(b, neck, q["breathe"])
    draw_skull(b, (neck[0], neck[1] + q["head_dy"]), q["jaw"], q["eye"])
    draw_arm(b, (neck[0] + 40, neck[1] + 2), ru, rf, rc, back=False)
    b.glow(neck[0], neck[1] + 40, 46, GLOW[1], 0.35)
    return Image.fromarray(b.img, "RGBA")

def idle_pose(i, n=24):
    p = i / n * 2 * math.pi
    return dict(bob=round(math.sin(p) * 3), head_dy=round(math.sin(p - 0.6) * 2), jaw=2 + round(max(0, math.sin(p * 2)) * 3),
                eye=(math.sin(p * 3) + 1) / 2, breathe=round(math.sin(p) * 1.5), tail=p,
                arms=((118 + 5 * math.sin(p), 75 + 6 * math.sin(p + 1), 18), (62 - 5 * math.sin(p), 105 - 6 * math.sin(p + 1), 18)))

def slam_pose(i):
    """22 frames: raise the right fist, hang, smash down, hold, recover."""
    keys = [  # (frame, up, fore, curl, bob, jaw)
        (0, 62, 105, 18, 0, 2), (6, -60, -100, 30, -4, 6), (10, -75, -120, 34, -6, 10),
        (12, -70, -110, 34, -6, 10), (14, 40, 70, 40, 3, 14), (15, 62, 92, 45, 5, 14),
        (18, 64, 94, 40, 4, 8), (21, 62, 105, 18, 0, 2)]
    for (f0, *a), (f1, *bk) in zip(keys, keys[1:]):
        if f0 <= i <= f1:
            t = (i - f0) / max(1, f1 - f0)
            t = t * t * (3 - 2 * t) if f0 != 12 else t ** 0.5
            v = [x + (y - x) * t for x, y in zip(a, bk)]
            break
    up, fore, curl, bob, jaw = v
    p = i / 22 * 2 * math.pi
    return dict(bob=round(bob), head_dy=round(bob * 0.5), jaw=round(jaw), eye=1.0 if 8 < i < 17 else 0.4, breathe=1,
                tail=p, arms=((118, 75, 18), (up, fore, curl)))

def export_parts():
    """Rig parts drawn upright on their own canvases (for a Godot Skeleton2D / Node2D rig)."""
    global FLAMES
    os.makedirs(f"{OUT}/boss_parts", exist_ok=True)
    def crop_save(img, name):
        a = np.array(img); ys, xs = np.where(a[:, :, 3] > 0)
        box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        img.crop(box).save(f"{OUT}/boss_parts/{name}.png"); return box
    rig = {}
    # skull (with horns & jaw closed)
    b = Boss(); draw_skull(b, (CW // 2, 120), 2, 0.5); box = crop_save(Image.fromarray(b.img), "skull")
    rig["skull"] = {"pivot_neck": [CW // 2 - box[0], 120 - box[1]]}
    b = Boss(); draw_ribcage(b, (CW // 2, 40), 0); box = crop_save(Image.fromarray(b.img), "ribcage")
    rig["ribcage"] = {"pivot_neck": [CW // 2 - box[0], 40 - box[1]], "shoulders": [[-40, 2], [40, 2]], "core_flame_center": [0, 40]}
    b = Boss(); draw_tail(b, (CW // 2, 20), 0); box = crop_save(Image.fromarray(b.img), "tail")
    rig["tail"] = {"pivot_top": [CW // 2 - box[0], 20 - box[1]]}
    for back, name in ((False, "arm_front"), (True, "arm_back")):
        b = Boss(); draw_arm(b, (CW // 2, 20), 90, 90, 18, back); box = crop_save(Image.fromarray(b.img), name)
        rig[name] = {"pivot_shoulder": [CW // 2 - box[0], 20 - box[1]], "note": "upright pose: upper arm and forearm pointing down"}
    rig["layout"] = {"neck_from_spine_base": [0, -100], "tail_from_spine_base": [0, -22],
                     "draw_order": ["arm_back", "tail", "core_flame", "ribcage", "skull", "arm_front"]}
    json.dump(rig, open(f"{OUT}/boss_parts/rig.json", "w"), indent=1)


# 게임 시트: 4열 x 4행 (서기 4, 걷기 4, 예고 2, 공격 2), 프레임 FW x FH. boss.gd "sprite_scale" 1.0 (보스 몸 "size" 90x190)
FW, FH = 288, 320
BODY_BOTTOM = 97      # 프레임 가운데(몸 중심)에서 꼬리 끝까지


def game_sheet(path):
    def fit(img):
        a = np.array(img)
        ys = np.where(a[:, :, 3] > 0)[0]
        bottom = ys.max() if len(ys) else CH - 1
        f = Image.new("RGBA", (FW, FH))
        f.alpha_composite(img, (0, max(0, FH // 2 + BODY_BOTTOM - bottom)))
        return f
    idle = [render(idle_pose(i), i * 3) for i in (0, 6, 12, 18)]
    walk = [render(idle_pose(i), i * 3) for i in (3, 9, 15, 21)]
    wind = [render(slam_pose(i), i * 3) for i in (8, 11)]
    atk = [render(slam_pose(i), i * 3) for i in (14, 17)]
    sheet = Image.new("RGBA", (FW * 4, FH * 4))
    for r, row in enumerate((idle, walk, wind, atk)):
        for c, im in enumerate(row):
            sheet.paste(fit(im), (c * FW, r * FH))
    sheet.save(path)


if __name__ == "__main__":
    game_sheet(os.path.join(OUT, "boss_gravekeeper.png"))
    print("ok")
