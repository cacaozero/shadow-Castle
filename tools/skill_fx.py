"""스킬 이펙트 팩(사용자가 준 도트 이펙트 묶음)을 게임에 맞게 고쳐 assets/fx/<이름>.png + .json 으로 뽑는다.

    python3 tools/skill_fx.py            # 전부
    python3 tools/skill_fx.py whirl_gold # 하나만

원본 시트: tools/fx_src/ (고도는 .gdignore 로 안 읽음). 고치는 것:
  - 색: 밝기 7단계로 나눠 게임 색(RAMPS)으로 바꾼다. 어두운 두 단계는 살짝 비치게
  - 선: 1px 선으로 된 팩(WP01)은 밝은 선을 한 픽셀 두껍게 (thick)
  - 빛: 밝은 곳 둘레에 은은한 빛 번짐 (glow, pixelfx 시트와 같은 느낌)
  - 길이: 긴 여운을 잘라 게임 속도에 맞춘다 (frames)
마지막에 room.gd FX_SHEETS 에 넣을 줄을 찍어 준다. 필요한 것: Pillow, numpy
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "fx_src")
OUT = os.path.join(ROOT, "assets", "fx")

# 어두움 → 밝음 7단계
RAMPS = {
    "steel": ["#10121c", "#27304a", "#465a80", "#7490b4", "#a9c0d8", "#dfeaf4", "#ffffff"],
    "gold": ["#1c0f08", "#4a2a12", "#8a5418", "#cf8f2c", "#f0c25c", "#fce9ac", "#fffdf0"],
    "ember": ["#1a0806", "#4c150c", "#98300f", "#dc641c", "#f7a03e", "#ffdb8e", "#fff6dc"],
    "arcane": ["#120a22", "#2e1650", "#5a2c98", "#8c52da", "#ba8cf2", "#e4d0ff", "#ffffff"],
    "venom": ["#08140f", "#153425", "#2b6a45", "#4fa56a", "#8fd490", "#d2f3c0", "#ffffff"],
    "blood": ["#16060a", "#420c18", "#861626", "#c82c34", "#ee6250", "#ffbe9e", "#fff4e8"],
    "shadow": ["#0c0714", "#26123a", "#4c2068", "#7c3a9c", "#b06cd0", "#e6bcf2", "#fff4ff"],
    "bone": ["#2a2a2e", "#54545a", "#84848a", "#b0b0b4", "#d4d4d6", "#efefef", "#ffffff"],   # 코드에서 색을 입히는 시트
}
W7 = (256, 224, 8)     # WP01 팩: 칸 256x224, 가로 8칸
P = (160, 128, 99)     # FX_V.1 팩: 한 줄 시트
R = range

# 이름: (원본, 칸, 색, 쓸 프레임, fps, 기준점, 옵션)
SHEETS = {}


def add(name, src, cell, ramp, frames, fps, pivot, **opt):
    SHEETS[name] = (src, cell, ramp, list(frames), fps, pivot, opt)


# --- 플레이어 기본 공격 · 올려베기 · 회전 베기 (기준점 = 몸 가운데)
for tone in ["steel", "ember", "arcane", "bone"]:   # bone = 몬스터용 (enemy.gd MOB_FX 가 종류마다 색을 입힘)
    add("arc_h_" + tone, "M01_crescent_sheet", P, tone, R(0, 12), 40, (56, 72), squash=0.62)
    add("arc_v_" + tone, "M03_overhead_sheet", P, tone, R(0, 13), 40, (50, 78))
    add("arc_up_" + tone, "M02_rising_sheet", P, tone, R(0, 12), 40, (50, 66))
for tone in ["gold", "ember", "arcane"]:
    add("whirl_" + tone, "M05_whirl_sheet", P, tone, R(0, 14), 36, (80, 68))
add("flurry_venom", "M2_TempestFlurry", W7, "venom", R(1, 27), 60, (128, 112), thick=1)   # 이안 마무리: 세 갈래 난무
add("cleave_gold", "FX_Slash", (128, 128, 4), None, R(0, 13), 40, (40, 70), calm=1)        # 아르덴 대검 세로 베기

# --- 내려찍기 착지 (기준점 = 발밑)
add("plunge_gold", "FX_Hammer", (128, 128, 5), None, R(2, 18), 30, (64, 66), calm=1)
add("plunge_ember", "M4_Earthsplitter", W7, "ember", R(4, 28), 40, (128, 156), thick=1)
add("plunge_arcane", "M4_Earthsplitter", W7, "arcane", R(4, 28), 40, (128, 156), thick=1)
add("plunge_venom", "M06_ground_slam_sheet", P, "venom", R(0, 15), 30, (81, 98))
add("slam_ember", "M06_ground_slam_sheet", P, "ember", R(0, 15), 30, (81, 98))

# --- 방어 · 받아치기 · 연막 · 시전
add("guard_cross", "M7_JudgementCross", W7, "gold", R(3, 34), 40, (128, 112), thick=1)
add("guard_whirl", "M5_WhirlwindEdge", W7, "blood", R(1, 30), 36, (128, 159), thick=1)
add("riposte", "FX_Thrust", (128, 128, 5), None, R(1, 13), 36, (34, 64), calm=1)
add("smoke_vortex", "R7_AbyssalVortex", W7, "venom", R(8, 38), 36, (128, 112), thick=1)
add("cast_circle", "R1_ArcaneBolt", W7, "bone", R(1, 18), 36, (40, 124), thick=1, box=(0, 80, 60, 170))

# --- 탄
add("bolt_arcane", "R06_energy_bolt_local_sheet", P, "arcane", R(2, 10), 24, (90, 64), loop=1)
add("hit_magic", "R07_energy_hit_sheet", P, "bone", R(1, 15), 36, (80, 65))
add("ricochet", "R05_ricochet_sheet", P, "gold", R(4, 14), 36, (75, 82))
add("muzzle", "R01_muzzle_light_sheet", P, "bone", R(0, 9), 30, (35, 65))

# --- 보스
add("boss_sigil", "R5_MeteorDescent", W7, "blood", list(R(0, 8)) + [7] * 4, 10, (150, 167), thick=1, half=1, box=(75, 140, 225, 200))   # 기둥 예고 문양(맞는 폭에 맞춰 반으로)
add("boss_pillar", "M6_RisingDragon", W7, "bone", R(4, 28), 40, (128, 186), thick=1, box=(90, 0, 166, 184))   # 바닥 문양은 boss_sigil 이 맡는다
add("boss_crash", "R5_MeteorDescent", W7, "shadow", R(12, 38), 36, (150, 167), thick=1)
add("boss_vortex", "R7_AbyssalVortex", W7, "bone", R(6, 40), 30, (128, 112), thick=1)
add("king_rend", "M1_CrescentRend", W7, "shadow", R(3, 20), 40, (128, 150), thick=1)   # 왕의 월식 베기
add("solar_beam", "R3_SolarBeam", W7, "ember", R(0, 30), 30, (40, 112), thick=1)   # 비룡 태양 광선: 7번 칸부터 나간다
add("chain_bolt", "R6_ChainLightning", W7, "steel", R(0, 26), 30, (25, 160), thick=1)   # 폭풍의 여왕 연쇄 번개
add("boss_lance", "M3_LunarThrust", W7, "blood", R(2, 26), 40, (10, 112), thick=1)


def load(src, cell):
    im = Image.open(os.path.join(SRC, src + ".png")).convert("RGBA")
    w, h, cols = cell
    cols = min(cols, im.width // w)
    return [np.array(im.crop((c * w, r * h, c * w + w, r * h + h)))
            for r in range(im.height // h) for c in range(cols)]


def levels(a):
    """픽셀마다 밝기 단계 1~7 (0 = 빈칸)"""
    lum = a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114
    idx = np.digitize(lum, [30, 58, 92, 128, 178, 232]) + 1
    return np.where(a[..., 3] > 60, idx, 0)


def thicken(idx):
    out = idx.copy()
    core = np.where(idx >= 4, idx - 2, 0)
    for dy, dx in ((0, 1), (1, 0)):
        s = np.zeros_like(core)
        s[dy:, dx:] = core[:core.shape[0] - dy, :core.shape[1] - dx]
        out = np.maximum(out, s)
    return out


def calm(a):
    """자체 색이 있는 팩: 하늘색 테두리를 뼛빛으로, 형광 주황을 한 톤 가라앉힌다"""
    f = a.astype(float)
    cold = (f[..., 2] > f[..., 0] * 1.05) & (a[..., 3] > 60) & (f[..., 1] > 120)
    lum = f[..., :3].mean(axis=2)
    for c, k in enumerate((1.12, 1.0, 0.78)):
        f[..., c] = np.where(cold, np.minimum(lum * k, 255), f[..., c] * (0.97, 0.93, 0.9)[c])
    return f.clip(0, 255).astype(np.uint8)


def paint(a, ramp, opt):
    if ramp is None:
        rgba = calm(a)
        idx = levels(a)
        glow_col = (240, 140, 50)
    else:
        idx = levels(a)
        if opt.get("thick"):
            idx = thicken(idx)
        cols = [(0, 0, 0, 0)]
        for i, h in enumerate(RAMPS[ramp]):
            cols.append((int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16), (150, 215, 255, 255, 255, 255, 255)[i]))
        rgba = np.array(cols, dtype=np.uint8)[idx]
        glow_col = cols[4][:3]
    # 빛 번짐: 밝은 곳을 흐리게 번지게 하고 네 단계로 끊는다 (반투명)
    mask = Image.fromarray(np.where(idx >= 5, 255, 0).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.5))
    g = np.array(mask).astype(float) * 0.55
    g = (np.floor(g / 16) * 16).clip(0, 96).astype(np.uint8)
    under = np.zeros_like(rgba)
    under[..., :3] = glow_col
    under[..., 3] = g
    im = Image.fromarray(under)
    im.alpha_composite(Image.fromarray(rgba))
    return im


def build(name):
    src, cell, ramp, frames, fps, (px, py), opt = SHEETS[name]
    raw = load(src, cell)
    ims = []
    for f in frames:
        a = raw[f].copy()
        if "box" in opt:
            x0, y0, x1, y1 = opt["box"]
            keep = np.zeros(a.shape[:2], bool)
            keep[y0:y1, x0:x1] = True
            a[~keep] = 0
        if "squash" in opt:
            k = opt["squash"]
            h = a.shape[0]
            a = np.array(Image.fromarray(a).resize((a.shape[1], int(h * k)), Image.NEAREST))
        if opt.get("half"):   # 2x2 칸에서 가장 밝은 점만 남겨 반으로 (선이 끊기지 않게)
            a = a[:a.shape[0] // 2 * 2, :a.shape[1] // 2 * 2]
            q = np.stack([a[0::2, 0::2], a[0::2, 1::2], a[1::2, 0::2], a[1::2, 1::2]]).astype(int)
            pick = (q[..., :3].sum(axis=3) + q[..., 3]).argmax(axis=0)
            a = np.take_along_axis(q, pick[None, ..., None], axis=0)[0].astype(np.uint8)
        # 빛이 잘리지 않게 둘레에 여유
        a = np.pad(a, ((12, 12), (12, 12), (0, 0)))
        ims.append(paint(a, ramp, opt))
    if opt.get("half"):
        px, py = px // 2, py // 2
    px, py = px + 12, int(round(py * opt.get("squash", 1.0))) + 12
    boxes = [i.getbbox() for i in ims if i.getbbox()]
    x0, y0 = min(b[0] for b in boxes), min(b[1] for b in boxes)
    x1, y1 = max(b[2] for b in boxes), max(b[3] for b in boxes)
    w, h = x1 - x0, y1 - y0
    n, cols = len(ims), min(8, len(ims))
    sheet = Image.new("RGBA", (w * cols, h * -(-n // cols)))
    for i, im in enumerate(ims):
        sheet.paste(im.crop((x0, y0, x1, y1)), (i % cols * w, i // cols * h))
    sheet.save(os.path.join(OUT, name + ".png"))
    loop = bool(opt.get("loop"))
    meta = {"frames": [{"filename": "%s %d" % (name, i), "frame": {"x": i % cols * w, "y": i // cols * h, "w": w, "h": h},
                        "duration": round(1000 / fps)} for i in range(n)],
            "meta": {"image": name + ".png", "format": "RGBA8888", "size": {"w": sheet.width, "h": sheet.height},
                     "source": src, "pixelfx": {"fps": fps, "loop": loop, "frame": {"w": w, "h": h}, "columns": cols,
                                                "count": n, "pivot": {"x": px - x0, "y": py - y0}}}}
    with open(os.path.join(OUT, name + ".json"), "w") as fp:
        json.dump(meta, fp, indent=1)
    print('\t"%s": [%d, %d, %d, %d, %d, %s, %d, %d],' % (name, w, h, cols, n, fps, str(loop).lower(), px - x0, py - y0))


if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(SHEETS)):
        build(nm)
