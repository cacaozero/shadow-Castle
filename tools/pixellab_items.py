# 아이템 아이콘 새 도트 (PixelLab pixflux 32x32, 2026-12-20). 사용: PIXELLAB_KEY=... python3 tools/pixellab_items.py 32 0 assets/items/hd <번호...>
# 아이템 목록은 _items.json (고도에서 ITEMS 를 뽑아 둔 것)에서 읽는다. 옛 20px 아이콘을 color_image 로 넘겨 색을 맞춘다
import sys, os, json, time, urllib.error
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pixellab_hd as p
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..') + '/'
D = json.load(open(R + '_items.json'))
MAT = {"mat_arcane_dust": "pouch of glowing arcane dust", "mat_bone_shard": "pile of bone shards", "mat_cog_spring": "brass cog and coiled spring",
	"mat_dragon_scale": "single dragon scale", "mat_iron_scrap": "chunk of iron scrap", "mat_shadow_essence": "vial of swirling shadow essence", "mat_steel": "steel ingot", "heart": "small red crystal heart"}
SLOT = {"weapon": "weapon shown diagonally from bottom-left handle to top-right tip, large, filling the whole frame", "armor": "empty body armor chest piece, no person", "ring": "a metal finger ring: a thin round hoop band seen from the side with one small gem set on top, the hole in the middle of the band is clearly visible", "helmet": "empty helmet, no head, no face, no person", "gloves": "a pair of empty gloves, no person", "boots": "a pair of empty boots, no person",
	"earring": "a single dangling earring jewel", "pants": "empty leg armor trousers, no person", "consumable": "small glass potion bottle with a cork, liquid inside", "shield": "shield seen from the front, large, filling the frame", "subweapon": "item"}
ST = "object only, large and filling the frame, dark fantasy gothic RPG inventory item icon, single object centered, dark outline, rich shading, muted palette with bright accents, "
EXTRA = {"use_potion": "small red healing potion bottle with a cork", "use_hi_potion": "large red healing potion flask with a cork and gold band", "use_mega_potion": "big ornate crimson potion flask with gold cap glowing",
	"use_ether": "small blue mana potion bottle with a cork", "use_hi_ether": "large blue mana potion flask with gold band", "use_antidote": "small green antidote vial with leaf label",
	"use_elixir": "golden phoenix elixir bottle glowing with a feather", "use_panacea": "white and gold panacea vial with a cross symbol", "use_party_heal": "pink perfume bottle with a heart stopper",
	"use_might": "orange strength potion bottle with a fist label", "use_ironskin": "grey steel colored potion flask with metal cap", "use_haste": "yellow speed potion with a wing label",
	"use_return_scroll": "rolled parchment scroll tied with red ribbon and blue rune seal",
	"sub_dagger": "single throwing dagger diagonal", "sub_axe": "double-bladed throwing axe", "sub_holy_water": "glass flask of holy water with blue liquid and a cross", "sub_cross": "golden boomerang holy cross",
	"sub_shield": "round throwing shield with gold rim", "sub_tome": "lightning spell book with a thunder rune on the cover", "sub_stopwatch": "ornate golden pocket watch stopwatch"}
def prompt(k):
	if k in EXTRA: return ST + EXTRA[k]
	if k in MAT: return ST + MAT[k]
	v = D[k]; t = v.get("type") or ""
	return ST + "%s, %s %s" % (v["name"], t, SLOT.get(v["slot"], "item"))
COLOR = True
def run(k, out, size, strength, seed=7):
	old = Image.open(R + 'assets/items/%s.png' % k).convert('RGBA').resize((size, size), Image.NEAREST)
	body = {"description": prompt(k), "image_size": {"width": size, "height": size}, "no_background": True,
		"outline": "single color black outline", "shading": "detailed shading", "detail": "highly detailed", "seed": seed}
	if COLOR: body["color_image"] = p._b64(old)
	if strength > 0:
		body["init_image"] = p._b64(old); body["init_image_strength"] = strength
	for t in range(8):
		try:
			r = p._req("POST", "/create-image-pixflux", body); break
		except urllib.error.HTTPError as e:
			if e.code == 429: time.sleep(10 + 5 * t); continue
			print(k, "ERR", e.code, e.read()[:200]); return
	p._imgs(r)[0].save(out)
if __name__ == "__main__":
	size = int(sys.argv[1]); st = int(sys.argv[2]); outdir = sys.argv[3]
	os.makedirs(outdir, exist_ok=True)
	for k in sys.argv[4:]:
		if os.path.exists(os.path.join(outdir, k + ".png")): continue
		run(k, os.path.join(outdir, k + ".png"), size, st); print(k, flush=True)
