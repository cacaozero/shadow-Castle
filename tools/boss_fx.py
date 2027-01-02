"""보스 기술 이펙트를 pixelfx 에서 뽑아 assets/fx/<이름>.png + .json 으로 만든다.

    python3 tools/boss_fx.py                    # 전부
    python3 tools/boss_fx.py boss_bone soul_wisp # 몇 개만

pixelfx 저장소(https://github.com/patch-gg/pixelfx)를 게임 폴더 옆에 받아 두거나 PIXELFX 환경 변수로 자리를 알려 준다.
우리가 만든 효과(tools/pixelfx/)는 뽑기 전에 그쪽으로 복사한다. 프레임을 솎고 빈 둘레를 잘라 시트를 작게 하고,
room.gd FX_SHEETS 에 넣을 줄을 찍어 준다. 필요한 것: node, Pillow
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PFX = os.environ.get("PIXELFX", os.path.join(os.path.dirname(ROOT), "pixelfx"))
OUT = os.path.join(ROOT, "assets", "fx")
BONE = ["#14100e", "#2e2622", "#54483e", "#7e6e5c", "#a8967c", "#cebfa0", "#ece2c8", "#fffbee"]
SHADOW = ["#0c0714", "#26123a", "#4c2068", "#7c3a9c", "#b06cd0", "#e6bcf2", "#fff4ff"]
CHAOS = ["#12030e", "#3c0a2c", "#7a1450", "#c82878", "#ff64a4", "#ffb0d0", "#fff0f8"]
GOLD = ["#1c0f08", "#4a2a12", "#8a5418", "#cf8f2c", "#f0c25c", "#fce9ac", "#fffdf0"]
TOXIC = ["#07130c", "#12301c", "#1e4c2a", "#33703a", "#4f9444", "#86c254", "#c4ea78", "#f4ffc8"]

STEAM = ["#2c2a30", "#4a4750", "#6e6a72", "#96919a", "#b8b2b6", "#d8d2d0", "#ece8e2"]
BLOOD = ["#16040a", "#4a0a1a", "#8e1428", "#d42c3c", "#ff7a70", "#ffd8c8", "#ffffff"]
SOUL = ["#06181a", "#0c3a3c", "#14685c", "#2ba88c", "#7cecc0", "#dcfff0", "#ffffff"]
EMBER = ["#2a0a08", "#6a1c0c", "#b0401a", "#ee7c2c", "#ffb85c", "#ffe8a8", "#ffffff"]
WATER = ["#081a34", "#123c68", "#2068a0", "#3c9cd0", "#84d4f0", "#d8f6ff", "#ffffff"]
SKY = ["#14244a", "#2c5090", "#4c8cd0", "#8cccf4", "#d4f2ff", "#ffffff"]

# 이름: (효과, 옵션, 쓸 프레임(시작, 끝, 건너뛰기), fps, 되풀이, 자를 칸(기준점에서 x0 y0 x1 y1) 또는 None)
JOBS = {
    # 던지고 떨어뜨리는 것 (tools/pixelfx/projectiles/boss-throw.js)
    **{"boss_" + k: ("projectiles/boss-throw", {"kind": k}, (0, 16, 1), 20, True, None) for k in
       ["bone", "book", "page", "ironball", "sword", "bomb", "gear", "scythe", "feather", "skull", "star", "flask", "bigskull", "bubble"]},
    **{"boss_" + k: ("projectiles/boss-throw", {"kind": k}, (0, 1, 1), 20, True, None) for k in ["gate", "cage", "coffin", "bell", "pendulum", "clockhand", "key", "tomb", "trap", "cannonball", "jaw"]},
    # 예고 표시 (tools/pixelfx/impacts/warn-mark.js), 코드에서 색을 입힌다
    "warn_floor": ("impacts/warn-mark", {"kind": "floor"}, (0, 12, 1), 15, True, (0, -29, 32, 3)),
    "warn_lane": ("impacts/warn-mark", {"kind": "lane"}, (0, 12, 1), 15, True, (0, -12, 32, 12)),
    "warn_mark": ("impacts/warn-mark", {"kind": "mark"}, (0, 12, 1), 15, True, None),
    "bone_hand": ("shadow/grasping-hands", {"palette": BONE}, (4, 88, 2), 15, False, None),
    "bone_spike": ("nature/earth-spike", {"palette": BONE, "glow": ["#0c2a14", "#2b8040", "#7fe070", "#d8ffb0", "#ffffff"]}, (0, 76, 2), 15, False, None),
    "miasma": ("nature/poison-cloud", {"palette": TOXIC}, (0, 120, 4), 7.5, True, None),
    "time_burst": ("explosions/plasma-explosion", {"palette": GOLD}, (0, 32, 1), 30, False, None),
    "rune_burst": ("arcane/mana-burst", {}, (4, 44, 1), 30, False, None),
    "frost_spikes": ("ice/ice-spikes", {}, (0, 72, 2), 15, False, None),
    "shadow_beam": ("arcane/arcane-beam", {"palette": SHADOW}, (0, 36, 2), 15, True, None),
    "gaze_beam": ("arcane/arcane-beam", {"palette": CHAOS}, (0, 36, 2), 15, True, None),
    "gaze_eye": ("critters/eyeball", {"iris": ["#2c0418", "#7a1450", "#e02c80", "#ff8ac0", "#ffe8f4"], "flesh": ["#16060f", "#3c0f28", "#6c1c44", "#a03464", "#e070a0"]}, (0, 96, 4), 7.5, True, None),
    "reap": ("melee/scythe-reap", {}, (5, 46, 1), 36, False, None),
    "tide_wave": ("water/wave-crash", {}, (22, 36, 1), 15, True, None),
    "undertow": ("water/undertow", {}, (0, 12, 1), 15, True, None),   # 거대어 해일의 물속 쪽 (tools/pixelfx/water/undertow.js)
    # 2027-01-03 새 기술
    "steam_vent": ("water/geyser", {"palette": STEAM}, (30, 96, 2), 20, False, None),   # 시계탑: 바닥 틈에서 뿜는 김
    "x_slash": ("melee/double-slash", {"palette": BLOOD}, (0, 24, 1), 30, False, None),   # 도적 대장: 처형 표식
    "soul_flame": ("shadow/shadow-flames", {"palette": SOUL}, (0, 72, 4), 15, True, None),   # 금서의 묘지기: 혼불 바닥
    "heat_gust": ("ice/frost-breath", {"palette": EMBER}, (0, 36, 2), 15, True, None),   # 비룡: 열풍
    "water_vortex": ("nature/tornado", {"palette": WATER, "height": 130, "dust": WATER[1:6], "leaves": WATER[2:7]}, (0, 60, 4), 15, True, None),   # 거대어: 물속 소용돌이
    "cannon_burst": ("explosions/dirt-explosion", {}, (0, 60, 2), 20, False, None),   # 단장: 포탄이 터짐
    "wind_cut": ("melee/cut-line", {}, (0, 18, 1), 30, False, None),   # 폭풍의 여왕: 바람 칼날 (tools/pixelfx/melee/cut-line.js)
    "fire_cone": ("fire/fire-breath", {}, (0, 45, 3), 10, True, None),
}


def build(name, tmp):
    fx, opts, (a, b, step), fps, loop, box = JOBS[name]
    rfps = 20 if fx.endswith("boss-throw") else (15 if fx.endswith(("warn-mark", "undertow")) else 30)
    subprocess.run(["node", "tools/render.mjs", fx, "--sheet", "--no-actor", "--fps", str(rfps), "--opts", json.dumps(opts), "--out", tmp], cwd=PFX, check=True, stdout=subprocess.DEVNULL)
    base = os.path.join(tmp, fx, fx.split("/")[1])
    sheet = Image.open(base + ".png").convert("RGBA")
    m = json.load(open(base + ".json"))["meta"]["pixelfx"]
    w, h, cols, px, py = m["frameSize"][0], m["frameSize"][1], m["columns"], m["pivot"][0], m["pivot"][1]
    ims = [sheet.crop((i % cols * w, i // cols * h, i % cols * w + w, i // cols * h + h)) for i in range(a, min(b, m["frames"]), step)]
    if name == "tide_wave":
        # 밀려가는 파도: 가장 높은 곳을 가운데로 맞추고 앞뒤로 되풀이해 이음매를 없앤다
        out = []
        for im in ims:
            al = im.getchannel("A").point(lambda v: 255 if v > 150 else 0)
            rows = [(al.crop((0, y, w, y + 1)).getbbox(), y) for y in range(h)]
            top = next(r for r, y in rows if r and r[2] - r[0] > 8)
            shift = px - (top[0] + top[2]) // 2
            c = Image.new("RGBA", im.size)
            c.paste(im, (shift, 0))
            for x in list(range(0, px - 72)) + list(range(px + 60, w)):   # 양옆 잔물결 잘라 냄
                c.paste((0, 0, 0, 0), (x, 0, x + 1, h))
            out.append(c)
        ims = out + out[-2:0:-1]
    if box:
        x0, y0, x1, y1 = px + box[0], py + box[1], px + box[2], py + box[3]
    else:
        bbs = [i.getbbox() for i in ims if i.getbbox()]
        x0, y0 = min(q[0] for q in bbs), min(q[1] for q in bbs)
        x1, y1 = max(q[2] for q in bbs), max(q[3] for q in bbs)
    w, h, n = x1 - x0, y1 - y0, len(ims)
    cols = min(n, max(1, min(8, 2048 // w)))
    res = Image.new("RGBA", (w * cols, h * -(-n // cols)))
    for i, im in enumerate(ims):
        res.paste(im.crop((x0, y0, x1, y1)), (i % cols * w, i // cols * h))
    res.save(os.path.join(OUT, name + ".png"))
    meta = {"frames": [{"filename": "%s %d" % (name, i), "frame": {"x": i % cols * w, "y": i // cols * h, "w": w, "h": h}, "duration": round(1000 / fps)} for i in range(n)],
            "meta": {"image": name + ".png", "format": "RGBA8888", "size": {"w": res.width, "h": res.height}, "source": "pixelfx " + fx,
                     "pixelfx": {"fps": fps, "loop": loop, "frame": {"w": w, "h": h}, "columns": cols, "count": n, "pivot": {"x": px - x0, "y": py - y0}}}}
    json.dump(meta, open(os.path.join(OUT, name + ".json"), "w"), indent=1)
    print('\t"%s": [%d, %d, %d, %d, %g, %s, %d, %d],  # %s' % (name, w, h, cols, n, fps, str(loop).lower(), px - x0, py - y0, fx))


if __name__ == "__main__":
    for folder, _, files in os.walk(os.path.join(ROOT, "tools", "pixelfx")):
        for f in files:
            dst = os.path.join(PFX, "src", "fx", os.path.relpath(folder, os.path.join(ROOT, "tools", "pixelfx")))
            os.makedirs(dst, exist_ok=True)
            shutil.copy(os.path.join(folder, f), dst)
    with tempfile.TemporaryDirectory() as td:
        for nm in (sys.argv[1:] or list(JOBS)):
            build(nm, os.path.join(td, nm))
