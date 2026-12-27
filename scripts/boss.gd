extends CharacterBody2D
## 보스: 보스 8종이 하나의 상황 판단형 AI를 공유하되, 유형(style)마다 몸 모양과 전용 기술이 다르다.
## 유형: knight(기사) / rogue(도적) / necro(사령술사) / machine(기계) / mage(마법사) / jailer(간수) / dragon(용) / king
## 거리, 높이, 플레이어의 콤보/공중 여부, 체력 페이즈, 직전에 쓴 기술을 보고 기술마다 점수를 매기고,
## 점수에 비례해 확률적으로 기술을 고른다. 모든 기술은 예고 동작을 거친 뒤 발동한다.

signal fight_started
signal defeated(pos: Vector2)
signal hp_changed(current: int, maximum: int)
signal summon(positions: Array)
signal phase_changed(new_phase: int)   # 체력이 기준 아래로 내려가 페이즈가 올랐다 (main.gd: 화면 흔들림, 체력 바 색)
signal weak_struck(kind: String)   # 약점 공격에 맞았다 (main.gd 몬스터 도감)

const BASE_SIZE := Vector2(44, 72)
const RoomFx := preload("res://scripts/room.gd")   # pixelfx 이펙트 재생 (fx_ 로 시작하는 함수)

# base: 기본 점수, cooldown: 재사용 대기(초), windup: 예고 동작 시간(초)
const SKILL_DEFS := {
	"charge": {"base": 30.0, "cooldown": 6.0, "windup": 0.8},    # 돌진 베기
	"smash": {"base": 30.0, "cooldown": 4.0, "windup": 0.6},     # 내려찍기
	"leap": {"base": 20.0, "cooldown": 8.0, "windup": 0.7},      # 도약 공격
	"counter": {"base": 15.0, "cooldown": 10.0, "windup": 0.3},  # 방패 막기 반격
	"wave": {"base": 25.0, "cooldown": 5.0, "windup": 0.9},      # 검기 투척
	"frenzy": {"base": 35.0, "cooldown": 14.0, "windup": 1.0},   # 광폭 연속 베기
	"fan": {"base": 25.0, "cooldown": 6.0, "windup": 0.9},       # 부채꼴 탄막
	"rain": {"base": 22.0, "cooldown": 9.0, "windup": 0.8},      # 위에서 떨어지는 탄
	"teleport": {"base": 18.0, "cooldown": 8.0, "windup": 0.5},  # 반대편으로 순간이동
	"quake": {"base": 25.0, "cooldown": 7.0, "windup": 0.8},     # 땅을 타고 번지는 충격파
	"summon": {"base": 30.0, "cooldown": 20.0, "windup": 1.0},   # 졸개 소환
	# --- 도적 ---
	"slash_dash": {"base": 28.0, "cooldown": 4.0, "windup": 0.35},  # 번개 같은 돌진 베기
	"dagger": {"base": 28.0, "cooldown": 5.0, "windup": 0.35},      # 단검 3연속 투척 (조준)
	"backstab": {"base": 26.0, "cooldown": 8.0, "windup": 0.5},     # 사라졌다가 등 뒤에서 베기
	"evade": {"base": 14.0, "cooldown": 7.0, "windup": 0.2},        # 뒤로 재주넘고 단검 투척
	# --- 마법사 ---
	"seeker": {"base": 26.0, "cooldown": 7.0, "windup": 0.7},       # 유도 마탄 2발
	"pillar": {"base": 28.0, "cooldown": 6.0, "windup": 0.9},       # 땅에서 솟는 기둥 (예고 후 폭발)
	# --- 간수 / 기계 / 용 ---
	"chain": {"base": 26.0, "cooldown": 8.0, "windup": 0.7},        # 사슬로 끌어당긴 뒤 내려찍기
	"gear": {"base": 26.0, "cooldown": 6.0, "windup": 0.6},         # 바닥을 구르는 톱니바퀴
	"breath": {"base": 28.0, "cooldown": 7.0, "windup": 0.9},       # 위에서 아래로 훑는 화염 숨결
	# --- 거대어 / 흑기사 단장 ---
	"breach": {"base": 32.0, "cooldown": 5.5, "windup": 1.0},       # 물속에서 플레이어 아래로 와서 물 밖으로 솟구쳐 덮친다
	"fishdash": {"base": 26.0, "cooldown": 5.0, "windup": 0.7},     # 물속을 가로질러 돌진
	"spit": {"base": 26.0, "cooldown": 4.5, "windup": 0.6},         # 수면 위로 머리를 내밀고 물방울 탄을 뱉는다
	"cleave": {"base": 30.0, "cooldown": 6.0, "windup": 0.9},       # 대검 내려찍기 + 양옆으로 땅을 타는 그림자 불길
	# --- 폭풍의 여왕 (7구역 곁가지 선택 보스) ---
	"thunder": {"base": 30.0, "cooldown": 6.5, "windup": 1.0},      # 낙뢰: 플레이어 발밑에 문양이 차오르고 번개가 내리꽂힌다 (pixelfx storm_strike)
	"gust": {"base": 24.0, "cooldown": 7.0, "windup": 0.7},         # 날갯짓 돌풍: 모두를 멀리 밀어내고 깃털 부채 탄
	"cyclone": {"base": 26.0, "cooldown": 8.0, "windup": 0.8},      # 회오리: 바닥을 따라 천천히 가는 회오리 (닿으면 위로 튕겨 오른다)
	"swoop": {"base": 28.0, "cooldown": 5.0, "windup": 0.6},        # 활강 습격: 땅으로 내려와 발톱으로 훑고, 잠깐 땅에 머문다 (공격 기회)
	# --- 혼돈의 목소리 (숨겨진 진보스, chaoswell 방) ---
	"maw": {"base": 30.0, "cooldown": 6.0, "windup": 0.9},          # 심연의 아가리: 플레이어 발밑 웅덩이에서 촉수가 솟는다 (pixelfx chaos_maw, 독·화상·빙결 중 하나)
	"echo": {"base": 26.0, "cooldown": 6.5, "windup": 0.8},         # 메아리: 쓰러진 보스들의 기술을 흉내 낸다 (불길 / 톱니 / 회오리 / 충격파 / 부채 탄)
	"voidpull": {"base": 28.0, "cooldown": 12.0, "windup": 0.9},    # 심연의 숨: 모두를 천천히 끌어당긴 뒤 몸 둘레가 터진다 (회피나 반대로 걸어서 버틴다)
	# --- 2페이즈 공용 ---
	"nova": {"base": 24.0, "cooldown": 10.0, "windup": 1.0},        # 사방으로 터지는 탄 고리 2겹 (모든 보스가 2페이즈부터)
	# --- 2회차 전용 특수 패턴 (NG_SKILLS, 보스마다 하나. 예고 때 공중에 저주 문양 pixelfx ng_omen) ---
	"ng_blades": {"base": 30.0, "cooldown": 11.0, "windup": 1.0},      # 기사: 검기 3연발 (낮게-높게-낮게: 뛰고, 서고, 뛰고)
	"ng_shadowstep": {"base": 30.0, "cooldown": 12.0, "windup": 0.9},  # 도적 대장: 등 뒤 순간이동 베기 3연속 (좌우를 번갈아)
	"ng_gravefield": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},  # 묘지기: 방 전체에 망자의 손이 두 번 솟는다 (첫 줄과 엇갈린 둘째 줄)
	"ng_timestop": {"base": 30.0, "cooldown": 14.0, "windup": 1.0},    # 시계탑: 시간 왜곡으로 모두 느려진 사이 톱니바퀴 양옆 2겹
	"ng_tomestorm": {"base": 30.0, "cooldown": 13.0, "windup": 1.0},   # 사서: 두 갈래 나선으로 도는 마탄 폭풍
	"ng_chainprison": {"base": 30.0, "cooldown": 13.0, "windup": 1.0}, # 간수장: 방 안 모두를 사슬로 끌어당긴 뒤 충격파 2번
	"ng_meteor": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},      # 비룡: 하늘에서 방 전체로 불덩이가 쏟아진다 (화상)
	"ng_eclipse": {"base": 30.0, "cooldown": 14.0, "windup": 1.2},     # 왕: 방 가운데로 순간이동, 엇갈린 탄 고리 3겹 + 유도탄
	"ng_maelstrom": {"base": 30.0, "cooldown": 12.0, "windup": 1.0},   # 거대어: 수면 위로 솟아 물방울 부채를 위로 두 번 흩뿌린다
	"ng_legion": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},      # 흑기사 단장: 내려찍기 + 속도가 다른 불길 3겹 + 양쪽 검기
	"ng_tempest": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},     # 폭풍의 여왕: 방 전체에 낙뢰 두 줄(엇갈려) + 양쪽 회오리
	"ng_chaos": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},       # 혼돈의 목소리: 방 전체에 아가리 두 줄(엇갈려) + 양쪽 불길
}
# 2회차(main.gd _ng > 0)에서만 보스가 쓰는 특수 패턴. 1페이즈부터 쓴다. 새 보스는 여기에 넣지 않으면 특수 패턴 없음
const NG_SKILLS := {"knight": "ng_blades", "captain": "ng_shadowstep", "gravekeeper": "ng_gravefield", "clockwarden": "ng_timestop",
	"librarian": "ng_tomestorm", "warden": "ng_chainprison", "wyrm": "ng_meteor", "king": "ng_eclipse",
	"leviathan": "ng_maelstrom", "commander": "ng_legion", "tempest": "ng_tempest", "undertaker": "ng_gravefield",
	"chaos": "ng_chaos"}

# 보스 정의. skills: [기술, 쓸 수 있는 최소 페이즈], phases: 체력 비율이 이 값 이하로 내려가면 다음 페이즈
# 보스 체력 배율 / 박진감: 체력을 늘리고, 쉬는 시간을 줄이고, 2페이즈부터는 더 빠르고 연속으로 공격한다
const HP_MULT := 1.9
const COOLDOWN_MULT := 0.7      # 기술 재사용 대기 배율 (작을수록 자주 쓴다)
const RECOVER_MULT := [0.7, 0.5, 0.4]   # 페이즈별 공격 후 빈틈 배율
const PHASE_TEMPO := 0.14       # 페이즈가 오를 때마다 빨라지는 비율
const CHAIN_CHANCE := [0.2, 0.45, 0.6] # 페이즈별로 공격 직후 바로 다음 기술을 쓸 확률
# 강화 난이도: 첫 보스(EASY_BOSSES)를 뺀 모든 보스에 곱해진다 (새 보스도 자동으로 포함)
# 한꺼번에 다 걸리지 않고 구역마다 HARD_RAMP 비율만큼만 걸린다 (2026-12-27: 2번째 보스에서 갑자기 어려워지던 것)
const EASY_BOSSES := ["knight"]
const HARD_RAMP := [0.0, 0.3, 0.45, 0.6, 0.7, 0.8, 0.9, 1.0]   # 구역 1~8: 아래 강화 배율이 걸리는 비율 (0 = 강화 없음, 1 = 전부). 9구역부터(2회차·미궁)는 1
const HARD_HP := 1.3            # 체력 배율
const HARD_DMG := 1.25          # 공격력 배율
const HARD_TEMPO := 1.1         # 움직임·패턴 속도 배율
const HARD_COOLDOWN := 1.02     # 기술 재사용 대기 배율 (작을수록 자주 쓴다). 2026-12-15: 0.85 → 1.02 (+20%, 2번째 보스부터 너무 어려움)
const HARD_IDLE := 1.2          # 기술과 기술 사이 쉬는 시간 배율 (2026-12-15 추가, +20%)
const HARD_RECOVER := 0.8       # 공격 후 빈틈 배율
const HARD_CHAIN := 0.1         # 연속 공격 확률에 더하는 값
# 보스 연출
const INTRO_TIME := 2.4         # 등장 연출(이름 컷인) 동안 가만히 있는 시간 (실제 초)
const RAGE_TIME := 1.3          # 2페이즈 돌입 포효 시간 (실제 초). 이 동안은 피해를 받지 않는다
const RAGE_PUSH_RANGE := 260.0  # 포효 충격파가 플레이어를 밀어내는 거리 (보스 크기 배율을 곱한다)
const NOVA_COUNT := 12          # 탄 고리 한 겹의 탄 개수

# status / status_time: 이 보스의 탄(구슬)에 맞은 플레이어에게 거는 상태 이상 (poison 독, burn 화상, freeze 빙결)
const STATUS_RESIST := 0.5      # 보스는 빙결 감속이 절반만, 지속 시간도 절반만 듣는다
const BOSSES := {
	"knight": {"name": "Gatekeeper Knight", "style": "knight", "hp": 320, "tempo": 1.4, "scale": 1.0, "dmg": 1.0, "xp": 200, "walk": 90.0,
		"color": Color(0.42, 0.47, 0.62), "rage": Color(0.55, 0.42, 0.55), "orb": Color(0.6, 0.9, 1.0), "phases": [0.5],
		"skills": [["charge", 1], ["smash", 1], ["leap", 1], ["counter", 1], ["wave", 1], ["frenzy", 2]],
		"drop": "knight_blade", "reward": ""},
	# 도적: 작고 빠르다. 사라졌다가 등 뒤에 나타나고 단검을 던진다
	"captain": {"name": "Crimson Shadow Captain", "style": "rogue", "hp": 480, "tempo": 1.7, "scale": 0.92, "dmg": 1.1, "xp": 300, "walk": 150.0, "approach": 80.0,
		"color": Color(0.55, 0.16, 0.24), "rage": Color(0.9, 0.2, 0.3), "orb": Color(0.9, 0.9, 1.0), "phases": [0.5],
		"skills": [["slash_dash", 1], ["dagger", 1], ["backstab", 1], ["evade", 1], ["frenzy", 1], ["leap", 2]],
		"drop": "knight_armor", "reward": "dash", "status": "poison", "status_time": 4.0},
	# 사령술사: 거대한 묘지기. 땅에서 손이 솟고 해골을 부른다
	"gravekeeper": {"name": "Gravekeeper", "style": "necro", "hp": 700, "tempo": 1.2, "scale": 1.4, "dmg": 1.3, "xp": 420, "walk": 70.0,
		"size": Vector2(90.0, 190.0), "sprite_scale": 1.0,   # 관절 시트가 있으면 hd/ 그림을 쓴다 (tools/gravekeeper_rig.py). 배율은 옛 거상 그림용
		"color": Color(0.55, 0.62, 0.48), "rage": Color(0.75, 0.55, 0.45), "orb": Color(0.6, 1.0, 0.55), "phases": [0.5],
		"skills": [["smash", 1], ["leap", 1], ["quake", 1], ["pillar", 1], ["summon", 2], ["charge", 2]],
		"drop": "grave_charm", "reward": "double_jump", "status": "poison", "status_time": 6.0},
	# 기계: 순간이동과 탄막, 바닥을 구르는 톱니바퀴
	"clockwarden": {"name": "Clock Warden", "style": "machine", "hp": 620, "tempo": 1.8, "scale": 1.0, "dmg": 1.35, "xp": 520, "walk": 120.0,
		"color": Color(0.75, 0.60, 0.25), "rage": Color(1.0, 0.8, 0.3), "orb": Color(1.0, 0.9, 0.4), "phases": [0.5],
		"skills": [["teleport", 1], ["fan", 1], ["gear", 1], ["charge", 1], ["wave", 1], ["frenzy", 2]],
		"drop": "clock_gear", "reward": "air_dash"},
	# 마법사: 공중에 떠서 거리를 벌리고 원거리 마법만 쓴다
	"librarian": {"name": "Tome Librarian", "style": "mage", "hp": 680, "tempo": 1.5, "scale": 1.0, "dmg": 1.4, "xp": 640, "walk": 95.0,
		"approach": 420.0, "retreat": 230.0, "hover": 26.0,
		"color": Color(0.50, 0.35, 0.70), "rage": Color(0.75, 0.3, 0.95), "orb": Color(0.8, 0.5, 1.0), "phases": [0.5],
		"skills": [["seeker", 1], ["pillar", 1], ["rain", 1], ["fan", 1], ["teleport", 1], ["summon", 2]],
		"drop": "arcane_staff", "reward": "seal_break", "status": "freeze", "status_time": 2.5},
	# 간수: 느리고 단단하다. 사슬로 끌어당긴 뒤 내려찍는다
	"warden": {"name": "Prison Warden", "style": "jailer", "hp": 950, "tempo": 1.3, "scale": 1.45, "dmg": 1.6, "xp": 780, "walk": 80.0,
		"color": Color(0.40, 0.45, 0.50), "rage": Color(0.65, 0.4, 0.4), "orb": Color(0.9, 0.7, 0.4), "phases": [0.5],
		"skills": [["chain", 1], ["smash", 1], ["quake", 1], ["leap", 1], ["counter", 1], ["frenzy", 2]],
		"drop": "guardian_plate", "reward": "key"},
	# 용: 화염 숨결과 불덩이
	"wyrm": {"name": "Shadow Wyrm", "style": "dragon", "hp": 900, "tempo": 1.6, "scale": 1.5, "dmg": 1.7, "xp": 920, "walk": 110.0,
		"color": Color(0.20, 0.40, 0.35), "rage": Color(0.3, 0.7, 0.5), "orb": Color(1.0, 0.6, 0.25), "phases": [0.5],
		"skills": [["breath", 1], ["fan", 1], ["rain", 1], ["charge", 1], ["leap", 1], ["quake", 2]],
		"drop": "dragon_fang", "reward": "glide", "status": "burn", "status_time": 3.0},
	"king": {"name": "The Shadow King", "style": "king", "hp": 1800, "tempo": 1.5, "scale": 1.3, "dmg": 1.9, "xp": 0, "walk": 100.0,
		"color": Color(0.30, 0.25, 0.45), "rage": Color(0.55, 0.2, 0.65), "orb": Color(0.7, 0.4, 1.0), "phases": [0.66, 0.33],
		"skills": [["charge", 1], ["smash", 1], ["leap", 1], ["wave", 1], ["counter", 1], ["fan", 1], ["quake", 1],
			["pillar", 2], ["seeker", 2], ["rain", 2], ["teleport", 2], ["frenzy", 2], ["chain", 3], ["summon", 3]],
		"drop": "", "reward": ""},
	# 거대어 (지하 수로): 물속을 헤엄치며 공격하고, 물 밖으로 솟구칠 때가 가장 노리기 좋다. 물속에서도 맞지만 플레이어는 물속에서 느리다
	"leviathan": {"name": "Abyssal Leviathan", "style": "fish", "hp": 820, "tempo": 1.4, "scale": 1.4, "size": Vector2(320.0, 116.0),
		"dmg": 1.45, "xp": 600, "walk": 110.0, "approach": 50.0,
		"color": Color(0.18, 0.36, 0.42), "rage": Color(0.25, 0.55, 0.7), "orb": Color(0.55, 0.85, 1.0), "phases": [0.5],
		"skills": [["breach", 1], ["fishdash", 1], ["spit", 1], ["pillar", 1], ["rain", 2]],
		"drop": "cloth3_armor", "reward": "", "status": "freeze", "status_time": 1.5},
	# 흑기사 단장 (버려진 병영): 흑기사들의 우두머리. 내려찍기 충격파, 3페이즈에 방패병을 부른다
	"commander": {"name": "Dread Commander", "style": "knight", "hp": 1050, "tempo": 1.5, "scale": 1.5, "dmg": 1.7, "xp": 820, "walk": 105.0,
		"color": Color(0.20, 0.18, 0.28), "rage": Color(0.5, 0.15, 0.6), "orb": Color(0.7, 0.45, 1.0), "phases": [0.6, 0.3],
		"skills": [["charge", 1], ["smash", 1], ["cleave", 1], ["counter", 1], ["leap", 1], ["wave", 2], ["frenzy", 2], ["summon", 3]],
		"drop": "doom_greatsword", "reward": ""},
	# 폭풍의 여왕 (7구역 곁가지 "폭풍 둥지"의 선택 보스, skyboss 방): 큰 하피. 떠 있다가 활강해 내려오고, 낙뢰와 회오리를 부른다
	# 본편 길이 아니라서 능력 보상은 없고, 전용 귀걸이(tempest_plume)와 경험치·재료를 준다
	"tempest": {"name": "Tempest Queen", "style": "mage", "hp": 880, "tempo": 1.55, "scale": 1.3, "dmg": 1.6, "xp": 900, "walk": 130.0,
		"approach": 300.0, "retreat": 170.0, "hover": 44.0,
		"color": Color(0.30, 0.42, 0.62), "rage": Color(0.45, 0.75, 1.0), "orb": Color(0.75, 0.9, 1.0), "phases": [0.5],
		"skills": [["swoop", 1], ["thunder", 1], ["gust", 1], ["fan", 1], ["cyclone", 1], ["rain", 2], ["teleport", 2]],
		"drop": "tempest_plume", "reward": "",
		# 2026-12-16 보상 추가: 생명의 결정 하나 + 8구역 장비 굴림 2번 (bonus_maxup / bonus_loot, main _on_boss_defeated)
		"bonus_maxup": "hp_up", "bonus_loot": 2},
	# 금서의 묘지기 (5구역 곁가지 "봉인된 납골당"의 선택 보스, undercrypt 방, 2026-12-18): 예전 묘지기 그림(두건 쓴 해골 사령술사)을 다시 쓴다.
	# 묘지기와 같은 사령술 기술에 금서의 마법(seeker, rain)을 더했다. 능력 보상은 없고 전용 귀걸이와 마나의 결정·장비 굴림
	"undertaker": {"name": "Forbidden Undertaker", "style": "necro", "hp": 820, "tempo": 1.35, "scale": 1.4, "dmg": 1.45, "xp": 720, "walk": 80.0,
		"color": Color(0.42, 0.40, 0.55), "rage": Color(0.65, 0.45, 0.85), "orb": Color(0.75, 0.6, 1.0), "phases": [0.5],
		"skills": [["smash", 1], ["leap", 1], ["pillar", 1], ["seeker", 1], ["quake", 1], ["summon", 2], ["rain", 2], ["charge", 2]],
		"drop": "undertaker_bell", "reward": "", "status": "poison", "status_time": 6.0,
		"song": "boss_gravekeeper", "bonus_maxup": "mp_up", "bonus_loot": 2},
	# 혼돈의 목소리 (숨겨진 진보스): 왕실 묘지 밑 옛 우물에 사는 목소리. 왕과 계약한 존재.
	# 왕의 일기 12장 + 그림자 조각 5개를 모두 모아야 우물 봉인이 풀린다 (main.gd "숨겨진 진보스" 구역). 3페이즈, 능력 보상 없음
	"chaos": {"name": "Voice of Chaos", "style": "mage", "hp": 2100, "tempo": 1.5, "scale": 1.5, "dmg": 2.0, "xp": 2400, "walk": 95.0,
		"approach": 340.0, "retreat": 200.0, "hover": 40.0,
		"color": Color(0.30, 0.06, 0.24), "rage": Color(0.75, 0.15, 0.5), "orb": Color(1.0, 0.4, 0.7), "phases": [0.66, 0.33],
		"skills": [["maw", 1], ["seeker", 1], ["fan", 1], ["echo", 1], ["teleport", 1], ["voidpull", 2], ["rain", 2], ["echo", 3], ["summon", 3]],
		"drop": "chaos_heart", "reward": ""},
}
const MAW_ERUPT := 0.5          # chaos_maw 시트에서 촉수가 가장 높이 솟는 시각 (초). 예고가 끝나는 순간에 맞춰 중간부터 재생한다
const CHAOS_BURST := 0.6        # chaos_burst 시트에서 고리가 터지기 직전 시각 (초). 터질 때 이 프레임부터 재생한다
const VOID_PULL := 150.0        # 심연의 숨: 초당 끌어당기는 거리 (플레이어 걷기 300 보다 느리다)
const CHAOS_STATUS := [["poison", 4.0], ["burn", 3.0], ["freeze", 1.5]]   # 아가리에 맞으면 셋 중 하나
const STORM_BOLT := 0.76        # storm_strike 시트에서 번개가 내리꽂히는 시각 (초). 예고가 끝나는 순간에 맞춰 중간부터 재생한다
const FISH_LEAP := 185.0        # 거대어: 솟구칠 때 몸 가운데가 수면 위로 오르는 높이
const FISH_DASH := 760.0        # 거대어: 물속 돌진 속도
const GEYSER_ERUPT := 1.15      # fish_geyser 시트에서 물기둥이 솟는 시각 (초). 예고가 끝나는 순간에 맞춰 중간부터 재생한다

@export var boss_id: String = "knight"
@export var hp_scale: float = 1.0   # 코옵 인원에 따른 체력 배율
@export var gravity: float = 1500.0
@export var contact_damage: int = 0   # 몸이 닿았을 때 피해 (0이면 없음. 보스는 기술로만 피해를 준다)
@export var wake_range: float = 520.0

var cfg: Dictionary = {}
var max_hp: int = 320
var hp: int = 320
var tempo: float = 1.4
var walk_speed: float = 90.0
var dmg_mult: float = 1.0
var zone: int = 1                 # 보스방 구역 (main 이 정한다). 깊을수록 기술 피해가 세진다
const ZONE_DMG := 0.2             # 기술 피해 x (1 + 0.2 x (구역 - 1)) (2026-12-12 밸런스)
var hard_rate: float = 0.0   # 강화 난이도가 걸리는 비율 (HARD_RAMP, EASY_BOSSES는 0)
var body_size: Vector2 = BASE_SIZE
var phase: int = 1
var state: String = "sleep"   # sleep, intro, idle, windup, active, recover, rage(페이즈 전환 포효), dead
var state_time: float = 0.0
var skill: String = ""
var facing: int = -1
var flash: float = 0.0
var stance: bool = false

var cooldowns: Dictionary = {}
var last_skills: Array = []
var skill_list: Array = []

var _player = null
var _stage: int = 0
var _hit_done: bool = false
var _windup_dur: float = 0.6
var _recover_time: float = 0.5
var _shock_timer: float = 0.0
var taunt_time: float = 0.0
var taunt_target = null
var style: String = "knight"
var hover: float = 0.0           # 마법사처럼 떠 있는 높이
var _home_y: float = 0.0
var _pillar_xs: Array = []       # 기둥이 솟을 위치
var _pillar_time: float = 0.0
var _chain_time: float = 0.0
var _anim: float = 0.0
var _spr: Sprite2D = null        # 도트 스프라이트 (시트가 있으면 도형 대신 사용)
var statuses: Dictionary = {}    # 걸린 상태 이상 (room.gd STATUS_INFO). apply_status / clear_status / has_status
var _status_fx: Dictionary = {}  # 상태 이상 이펙트 노드
var _pillar_ys: Array = []       # 거대어: 물기둥이 솟는 바닥 높이 (기둥마다)
var _fish_air: bool = false      # 거대어: 물 밖으로 솟구쳐 공중에 있는지
var ng: int = 0                  # 2회차 단계 (main 이 정한다. 0 = 1회차). 0 보다 크면 NG_SKILLS 특수 패턴을 쓴다
var _ng_xs: Array = []           # 묘지기 특수 패턴: 두 줄의 손이 솟을 자리 [[첫 줄], [둘째 줄]]
var _dive_drop: float = 0.0      # 폭풍의 여왕: 활강 습격으로 떠 있던 높이에서 내려온 만큼 (idle 로 돌아가면 다시 떠오른다)
var _ng_mark: int = -1           # 특수 패턴 안에서 한 번만 할 일을 기억 (이펙트·소리)


func _ready() -> void:
	cfg = BOSSES[boss_id]
	hard_rate = 0.0 if boss_id in EASY_BOSSES else float(HARD_RAMP[clampi(zone - 1, 0, HARD_RAMP.size() - 1)])
	max_hp = int(round(float(cfg["hp"]) * HP_MULT * hp_scale * _hard(HARD_HP)))
	hp = max_hp
	tempo = float(cfg["tempo"]) * _hard(HARD_TEMPO)
	walk_speed = cfg["walk"]
	dmg_mult = float(cfg["dmg"]) * _hard(HARD_DMG) * (1.0 + ZONE_DMG * float(maxi(zone, 1) - 1))
	skill_list = (cfg["skills"] as Array).duplicate()
	skill_list.append(["nova", 2])   # 2페이즈 공용 패턴
	if ng > 0 and NG_SKILLS.has(boss_id):
		skill_list.append([String(NG_SKILLS[boss_id]), 1])   # 2회차 전용 특수 패턴
	body_size = BASE_SIZE * float(cfg["scale"])
	if cfg.has("size"):
		body_size = cfg["size"]   # 거대어처럼 가로로 긴 몸
		if cfg.has("sprite_scale"):
			# 키 큰 몸(뼈의 거상): 발밑이 원래 보스와 같은 높이가 되게 올려 둔다
			position.y -= (body_size.y - BASE_SIZE.y * _s()) / 2.0
	style = String(cfg.get("style", "knight"))
	hover = float(cfg.get("hover", 0.0))
	_home_y = global_position.y

	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	if style == "fish":
		collision_mask = 0   # 거대어는 물속을 헤엄친다 (물 범위 안으로 직접 붙잡아 둔다)

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = body_size
	shape.shape = rect
	add_child(shape)
	_setup_sprite()

	hp_changed.emit(hp, max_hp)


func _s() -> float:
	return float(cfg["scale"])


func _d(base: int) -> int:
	return int(round(float(base) * dmg_mult))


func _physics_process(delta: float) -> void:
	flash = maxf(flash - delta, 0.0)
	_shock_timer = maxf(_shock_timer - delta, 0.0)
	taunt_time = maxf(taunt_time - delta, 0.0)

	if not statuses.is_empty() or not _status_fx.is_empty():
		_update_status(delta)
	# 보스의 시간만 tempo배로 흐르게 한다: 상태 시간, 재사용 대기, 중력이 함께 빨라진다
	# 빙결에 걸리면 보스의 시간이 조금 느려진다 (STATUS_RESIST 만큼 덜 듣는다)
	var dt := delta * tempo * RoomFx.status_speed(statuses, STATUS_RESIST)
	for k in cooldowns.keys():
		cooldowns[k] = maxf(cooldowns[k] - dt, 0.0)

	_anim += delta
	_pillar_time = maxf(_pillar_time - delta, 0.0)
	_chain_time = maxf(_chain_time - delta, 0.0)
	if style == "fish" and state != "dead":
		_fish_move(delta)
	elif hover > 0.0 and state != "dead":
		# 마법사는 바닥에서 떠서 둥실거린다
		var target_y := _home_y - hover + _dive_drop + sin(_anim * 2.4) * 5.0
		velocity.y = clampf((target_y - global_position.y) * 6.0, -220.0, 220.0)
	elif not is_on_floor():
		velocity.y += gravity * tempo * tempo * delta
	if state != "dead":
		modulate.a = (0.3 + 0.25 * sin(_anim * 40.0)) if (state == "windup" and skill == "backstab") else 1.0

	_player = _find_player()
	state_time += dt

	match state:
		"sleep":
			velocity.x = 0.0
			if _player != null and absf(_player.global_position.x - global_position.x) < wake_range:
				state = "intro"
				state_time = 0.0
				fight_started.emit()
				RoomFx.sfx("boss_roar")   # 효과음 (보스가 깨어난다)
				# 발밑에 어둠의 균열이 열린다 (pixelfx)
				RoomFx.fx_spawn_at(get_parent(), "boss_intro", global_position + Vector2(0.0, body_size.y / 2.0 + hover), false, maxf(_s(), 1.0))
		"intro":
			velocity.x = 0.0
			_face_player()
			if state_time >= INTRO_TIME * tempo:
				_to_idle()
		"rage":
			velocity.x = 0.0
			if _stage == 0 and state_time >= 0.35 * tempo:
				_stage = 1
				_rage_blast()
			if state_time >= RAGE_TIME * tempo:
				_start_skill("nova")   # 포효가 끝나면 바로 2페이즈 패턴
		"idle":
			_state_idle()
		"windup":
			_state_windup()
		"active":
			_state_active()
		"recover":
			velocity.x = move_toward(velocity.x, 0.0, 1500.0 * tempo * delta)
			if state_time >= _recover_time:
				_to_idle()
		"dead":
			velocity.x = 0.0

	# 몸에 닿았을 때의 피해 (기본은 꺼져 있음)
	if contact_damage > 0 and state in ["idle", "windup", "active", "recover"]:
		for pl in get_tree().get_nodes_in_group("players"):
			if hurt_rect().intersects(pl.hurt_rect()):
				var kdir := signf(pl.global_position.x - global_position.x)
				if kdir == 0.0:
					kdir = 1.0
				pl.take_damage(contact_damage, Vector2(kdir * 300.0, -250.0))

	move_and_slide()
	if style == "fish":
		_fish_clamp()
	_rescue_if_lost()
	_update_sprite()
	queue_redraw()


# 안전장치: 어떤 이유로든 보스가 방 밖이나 바닥 아래로 빠지면 처음 자리로 되돌린다
func _rescue_if_lost() -> void:
	var room = get_parent()
	if room == null or not ("height_px" in room) or float(room.height_px) <= 0.0:
		return
	var w: float = float(room.width_px)
	var h: float = float(room.height_px)
	var p: Vector2 = global_position
	if p.y > h + 64.0 or p.x < -64.0 or p.x > w + 64.0:
		var home: Vector2 = room.boss_spawn if room.boss_spawn != Vector2.INF else Vector2(w / 2.0, h / 2.0)
		global_position = home
		velocity = Vector2.ZERO


# ---------------------------------------------------------------- 상태별 처리
func _state_idle() -> void:
	_face_player()
	velocity.x = 0.0
	if _player != null:
		var dx: float = _player.global_position.x - global_position.x
		var near: float = float(cfg.get("approach", 150.0)) * (_s() if not cfg.has("approach") else 1.0)
		var back: float = float(cfg.get("retreat", 0.0))
		if absf(dx) > near:
			velocity.x = signf(dx) * walk_speed * tempo
		elif back > 0.0 and absf(dx) < back and not is_on_wall():
			velocity.x = -signf(dx) * walk_speed * tempo  # 마법사는 거리를 벌린다
	var delay := 0.32 if phase == 1 else 0.14
	if style == "rogue":
		delay *= 0.6
	delay *= _hard(HARD_IDLE)
	if state_time >= delay:
		_choose_skill()


func _state_windup() -> void:
	velocity.x = 0.0
	if skill == "breach" and _player != null:
		# 솟구치기 전: 물속 깊이 가라앉으며 플레이어 바로 아래로 헤엄쳐 간다
		velocity.x = clampf((_player.global_position.x - global_position.x) * 3.0, -480.0, 480.0) * tempo
	# 기술을 정한 뒤에는 끝날 때까지 방향을 바꾸지 않는다 (플레이어가 뒤로 돌아가면 빈틈이 생긴다)
	if state_time >= _windup_dur:
		state = "active"
		state_time = 0.0
		_hit_done = false
		_on_active_start()


func _on_active_start() -> void:
	match skill:
		"charge":
			velocity.x = facing * 520.0 * tempo
			_melee_fx("slash_shadow", true)
		"smash":
			_melee_fx("smash_dark", false, 1.0, body_size.x / 2.0 + 30.0 * _s())
		"leap":
			var px: float = _player.global_position.x if _player != null else global_position.x
			var ahead: float = maxf((px - global_position.x) * facing, 0.0)
			# 이동 거리와 높이는 그대로, 체공 시간만 tempo배 빨라진다
			velocity.x = facing * clampf(ahead * 1.1, 0.0, 380.0) * tempo
			velocity.y = -640.0 * tempo
		"wave":
			_spawn_orb(Vector2(facing * 36.0, 18.0), Vector2(facing * 380.0 * tempo, 0.0), _d(14), 16.0)
		"counter":
			_stage = 0
			stance = true
		"frenzy":
			_stage = -1
		"fan":
			_spawn_fan()
		"rain":
			_spawn_rain()
		"teleport":
			_do_teleport()
		"quake":
			_spawn_quake()
		"summon":
			summon.emit([global_position + Vector2(-170.0, 0.0), global_position + Vector2(170.0, 0.0)])
		"slash_dash":
			velocity.x = facing * 820.0 * tempo
			_melee_fx("thrust_blood", true, 0.7)
		"dagger", "chain", "breath":
			_stage = 0
		"backstab":
			_stage = 0
			_do_backstab()
		"evade":
			_stage = 0
			velocity.x = -facing * 460.0 * tempo
			velocity.y = -420.0 * tempo
		"seeker":
			_spawn_seekers()
		"pillar":
			_pillar_time = 0.5
			if style != "fish":
				for pj in range(_pillar_xs.size()):
					var psp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "boss_pillar", Vector2(float(_pillar_xs[pj]), _pillar_base(pj)), pj % 2 == 1, 0.9)
					if psp != null:
						psp.self_modulate = (cfg["orb"] as Color).lightened(0.35)
		"gear":
			_spawn_gear()
		"nova":
			_stage = 0
			_spawn_nova(0.0)
		"breach":
			var bx: float = _player.global_position.x if _player != null else global_position.x
			velocity.x = clampf((bx - global_position.x) * 0.8, -260.0, 260.0) * tempo
			# 물 깊이가 달라도 몸 가운데가 수면 위 FISH_LEAP 까지 솟는다
			var rise: float = maxf(global_position.y - _water_top(), 0.0) + FISH_LEAP
			velocity.y = -sqrt(2.0 * gravity * 0.85 * rise) * tempo
			_fish_air = true
			_splash(global_position.x, 1.2)
			RoomFx.sfx("boss_roar", 1.4, -6.0)
		"fishdash":
			velocity.x = facing * FISH_DASH * tempo
			RoomFx.sfx("dodge", 0.6)
		"spit":
			_spit_bubbles()
		"cleave":
			_melee_fx("dread_slam", false, 0.75, body_size.x / 2.0 + 40.0 * _s())   # pixelfx impacts/ground-slam (그림자 색)
			RoomFx.sfx("wall_break", 0.55)
			_spawn_flames(330.0)
			if phase >= 2:
				_spawn_flames(210.0)   # 2페이즈부터 느린 불길이 한 겹 더
		"thunder":
			RoomFx.sfx("magic", 0.45, -2.0)
		"gust":
			RoomFx.fx_spawn_centered(get_parent(), "harpy_feathers", global_position, false, 1.1)   # 깃털이 흩날린다 (pixelfx)
			RoomFx.sfx("dodge", 0.45)
			_shock_timer = 0.3
			for pl in get_tree().get_nodes_in_group("players"):
				var off: float = pl.global_position.x - global_position.x
				if absf(off) < 640.0:
					var gd: float = signf(off) if off != 0.0 else float(facing)
					pl.take_damage(_d(6), Vector2(gd * 760.0, -240.0))   # 돌풍에 멀리 밀려난다
			_spawn_fan()
		"cyclone":
			RoomFx.sfx("dodge", 0.35, -2.0)
			_spawn_cyclone(float(facing))
			if phase >= 2:
				_spawn_cyclone(-float(facing))   # 2페이즈: 양쪽으로
		"swoop":
			_dive_drop = hover   # 땅까지 내려온다
			velocity.x = facing * 600.0 * tempo
			_melee_fx("claw", true, 1.3)
			RoomFx.sfx("dodge", 1.2)
		"maw":
			RoomFx.sfx("wall_break", 0.6, -3.0)
		"echo":
			_chaos_echo()
		"voidpull":
			_stage = 0
			RoomFx.sfx("warp", 0.5, -2.0)
		_:
			if skill.begins_with("ng_"):
				_ng_start()


func _state_active() -> void:
	var s := _s()
	match skill:
		"smash":
			velocity.x = 0.0
			if state_time <= 0.18 and not _hit_done:
				_try_hit(90.0 * s, 80.0 * s, _d(18), Vector2(facing * 260.0, -260.0))
			if state_time >= 0.3:
				_to_recover(0.6)
		"charge":
			velocity.x = facing * 520.0 * tempo
			if not _hit_done:
				_try_hit(30.0 * s, 70.0 * s, _d(20), Vector2(facing * 350.0, -280.0))
			if state_time >= 0.45:
				_to_recover(0.7)
			elif state_time > 0.1 and is_on_wall():
				_to_recover(1.0)  # 벽에 부딪혀 잠깐 멈칫한다
		"leap":
			if state_time > 0.15 and is_on_floor():
				velocity.x = 0.0
				_shockwave()
				_melee_fx("boss_crash", false, 0.65, 0.0)   # 착지 충격 문양 (폭 = _shockwave 범위)
				_to_recover(0.7)
			elif state_time > 2.0:
				_to_recover(0.5)
		"wave":
			velocity.x = 0.0
			if state_time >= 0.25:
				_to_recover(0.8)
		"counter":
			velocity.x = 0.0
			if _stage == 0:
				stance = true
				if state_time >= 0.9:
					stance = false
					_to_recover(0.6)
			else:
				if state_time <= 0.2 and not _hit_done:
					_try_hit(100.0 * s, 90.0 * s, _d(16), Vector2(facing * 350.0, -300.0))
				if state_time >= 0.4:
					_to_recover(0.5)
		"frenzy":
			var idx := int(state_time / 0.4)
			if idx >= 3:
				velocity.x = 0.0
				_to_recover(0.9)
				return
			var st := state_time - float(idx) * 0.4
			if idx != _stage:
				_stage = idx
				_hit_done = false
				_melee_fx("slash_shadow", true)   # 연속 베기 한 번마다 (pixelfx)
			velocity.x = facing * 320.0 * tempo if st < 0.15 else 0.0
			if st >= 0.04 and st <= 0.25 and not _hit_done:
				_try_hit(70.0 * s, 80.0 * s, _d(14), Vector2(facing * 300.0, -260.0))
		"fan", "rain", "quake":
			velocity.x = 0.0
			if state_time >= 0.25:
				_to_recover(0.9)
		"teleport":
			velocity.x = 0.0
			if state_time >= 0.1:
				_to_recover(0.35)
		"summon":
			velocity.x = 0.0
			if state_time >= 0.3:
				_to_recover(1.0)
		"slash_dash":
			velocity.x = facing * 820.0 * tempo
			if not _hit_done:
				_try_hit(30.0 * s, 70.0 * s, _d(16), Vector2(facing * 320.0, -260.0))
			if state_time >= 0.28:
				_to_recover(0.6)
			elif state_time > 0.08 and is_on_wall():
				_to_recover(0.9)
		"dagger":
			velocity.x = 0.0
			if _stage < 3 and state_time >= 0.04 + float(_stage) * 0.14:
				_stage += 1
				_throw_dagger()
			if _stage >= 3 and state_time >= 0.55:
				_to_recover(0.7)
		"backstab":
			velocity.x = 0.0
			if _stage == 0:
				if state_time >= 0.28:  # 나타난 뒤 잠깐의 틈 (피할 시간)
					_stage = 1
					state_time = 0.0
					_hit_done = false
					_melee_fx("slash_shadow", false)
			else:
				if state_time <= 0.18 and not _hit_done:
					_try_hit(80.0 * s, 80.0 * s, _d(20), Vector2(facing * 300.0, -260.0))
				if state_time >= 0.35:
					_to_recover(0.8)
		"evade":
			if _stage == 0 and state_time >= 0.18:
				_stage = 1
				_throw_dagger()
			if state_time > 0.2 and is_on_floor():
				velocity.x = 0.0
				_to_recover(0.35)
			elif state_time > 1.6:
				_to_recover(0.4)
		"seeker":
			velocity.x = 0.0
			if state_time >= 0.3:
				_to_recover(1.0)
		"pillar":
			velocity.x = 0.0
			if state_time <= 0.2 and not _hit_done:
				for pi in range(_pillar_xs.size()):
					var px: float = float(_pillar_xs[pi])
					var box := Rect2(px - 30.0, _pillar_base(pi) - 300.0, 60.0, 300.0)
					for pl in get_tree().get_nodes_in_group("players"):
						if box.intersects(pl.hurt_rect()):
							pl.take_damage(_d(18), Vector2(signf(pl.global_position.x - px) * 260.0, -380.0))
							_hit_done = true
			if state_time >= 0.5:
				_to_recover(0.9)
		"chain":
			velocity.x = 0.0
			if _stage == 0:
				if state_time <= 0.15 and not _hit_done:
					if _chain_time <= 0.0:
						RoomFx.fx_spawn_at(get_parent(), "boss_lance", global_position + Vector2(facing * 20.0, 4.0), facing < 0, 0.76)   # 사슬을 따라 꿰뚫는 빛
					_chain_time = 0.3
					var box := Rect2(global_position + _local_front(380.0, 44.0).position, Vector2(380.0, 44.0))
					for pl in get_tree().get_nodes_in_group("players"):
						if box.intersects(pl.hurt_rect()):
							var pull := signf(global_position.x - pl.global_position.x)
							pl.take_damage(_d(10), Vector2(pull * 700.0, -150.0))
							_hit_done = true
					if _hit_done:
						_stage = 1  # 끌려온 상대에게 내려찍기
						state_time = 0.0
						_hit_done = false
				elif state_time >= 0.45:
					_to_recover(1.0)  # 사슬이 빗나가면 큰 틈이 생긴다
			else:
				if state_time >= 0.35 and state_time <= 0.55 and not _hit_done:
					_try_hit(100.0 * s, 80.0 * s, _d(18), Vector2(facing * 260.0, -260.0))
				if state_time >= 0.7:
					_to_recover(0.9)
		"breath":
			velocity.x = 0.0
			while _stage < 7 and state_time >= 0.08 + float(_stage) * 0.09:
				var ang := deg_to_rad(lerpf(-8.0, 32.0, float(_stage) / 6.0))
				var dir := Vector2(float(facing), 0.0).rotated(ang * float(facing))
				_spawn_orb(Vector2(facing * 40.0 * _s(), -8.0 * _s()), dir * 440.0 * tempo, _d(10), 11.0)
				_stage += 1
			if _stage >= 7 and state_time >= 0.8:
				_to_recover(1.0)
		"gear":
			velocity.x = 0.0
			if state_time >= 0.2:
				_to_recover(0.9)
		"nova":
			velocity.x = 0.0
			if _stage == 0 and state_time >= 0.45:
				_stage = 1
				_spawn_nova(0.5)   # 두 번째 고리는 첫 고리의 틈을 메우도록 반 칸 돌려서
			if state_time >= 0.7:
				_to_recover(1.0)
		"breach":
			_body_hit(_d(20), -520.0)
			if state_time > 0.2 and not _fish_air:
				_to_recover(0.9)   # 물로 떨어진 직후: 수면에서 잠깐 허우적댄다
			elif state_time > 3.0:
				_fish_air = false
				_to_recover(0.5)
		"fishdash":
			velocity.x = facing * FISH_DASH * tempo
			_body_hit(_d(16), -300.0)
			if state_time >= 0.75:
				_to_recover(0.7)
		"spit":
			velocity.x = 0.0
			if state_time >= 0.25:
				_to_recover(0.8)
		"cleave":
			velocity.x = 0.0
			if state_time <= 0.18 and not _hit_done:
				_try_hit(120.0 * s, 100.0 * s, _d(22), Vector2(facing * 320.0, -320.0))
			if state_time >= 0.4:
				_to_recover(0.8)
		"thunder":
			velocity.x = 0.0
			if state_time <= 0.2 and not _hit_done:
				for ti in range(_pillar_xs.size()):
					var tx: float = float(_pillar_xs[ti])
					var tbox := Rect2(tx - 28.0, _pillar_base(ti) - 320.0, 56.0, 320.0)
					for pl in get_tree().get_nodes_in_group("players"):
						if tbox.intersects(pl.hurt_rect()):
							pl.take_damage(_d(18), Vector2(signf(pl.global_position.x - tx) * 240.0, -360.0), true)   # 마법 피해
							_hit_done = true
				if state_time > 0.05:
					_shock_timer = 0.2
			if state_time >= 0.5:
				_to_recover(0.9)
		"gust", "cyclone":
			velocity.x = 0.0
			if state_time >= 0.3:
				_to_recover(0.8)
		"maw":
			velocity.x = 0.0
			if state_time <= 0.3:
				_chaos_maw_hit()
			if state_time >= 0.55:
				_to_recover(0.9)
		"echo":
			velocity.x = 0.0
			if state_time >= 0.35:
				_to_recover(0.8)
		"voidpull":
			velocity.x = 0.0
			_chaos_pull_step()
			if state_time >= 1.3:
				_to_recover(1.1)
		"swoop":
			velocity.x = facing * 600.0 * tempo
			if not _hit_done:
				_try_hit(40.0 * s, body_size.y, _d(18), Vector2(facing * 340.0, -300.0))
			if state_time >= 0.55 or (state_time > 0.1 and is_on_wall()):
				velocity.x = 0.0
				_to_recover(1.1)   # 땅에 내려앉은 채 숨을 고른다 (공격 기회)
		_:
			if skill.begins_with("ng_"):
				_ng_active()
			else:
				_to_recover(0.5)   # 모르는 기술이면 멈춰 서지 않게


# 근접 공격 이펙트 (pixelfx 시트, room.gd FX_SHEETS). 기준점은 보스 발밑, 보는 쪽으로 뒤집는다.
# follow 면 보스에 붙여서 돌진하는 동안 같이 움직이고, 아니면 그 자리에 남는다. ahead 는 발밑에서 앞으로 띄울 거리
func _melee_fx(id: String, follow: bool, size_k: float = 1.0, ahead: float = -1.0) -> void:
	var k: float = maxf(_s(), 1.0) * 0.9 * size_k
	if ahead < 0.0:
		ahead = -body_size.x * 0.15   # 베기는 몸 조금 뒤에서 시작해야 궤적이 몸 앞을 덮는다
	var local: Vector2 = Vector2(facing * ahead, body_size.y / 2.0)
	if follow:
		var spr: AnimatedSprite2D = RoomFx.fx_make(id, facing < 0, k)
		if spr == null:
			return
		spr.z_index = 5
		spr.position = local
		add_child(spr)
		spr.play()
	else:
		RoomFx.fx_spawn_at(get_parent(), id, global_position + local, facing < 0, k)


func _to_idle() -> void:
	_dive_drop = 0.0   # 폭풍의 여왕: 다시 떠오른다
	if _vortex != null:
		_chaos_vortex(false)   # 혼돈의 목소리: 심연의 숨이 끊기면 소용돌이를 지운다
	state = "idle"
	state_time = 0.0
	skill = ""
	# 연속 공격: 가끔 쉬지 않고 바로 다음 기술로 이어 간다
	if state_time_chain_roll():
		state_time = 1.0


# 강화 배율을 이 보스의 강화 비율만큼만 건다 (비율 0이면 1배, 1이면 배율 그대로)
func _hard(mult: float) -> float:
	return lerpf(1.0, mult, hard_rate)


func state_time_chain_roll() -> bool:
	var chance: float = float(CHAIN_CHANCE[clampi(phase - 1, 0, CHAIN_CHANCE.size() - 1)])
	chance += HARD_CHAIN * hard_rate
	return randf() < chance


func _to_recover(t: float) -> void:
	state = "recover"
	state_time = 0.0
	_recover_time = t * float(RECOVER_MULT[clampi(phase - 1, 0, RECOVER_MULT.size() - 1)])
	_recover_time *= _hard(HARD_RECOVER)
	stance = false


# ---------------------------------------------------------------- 기술 선택 (상황 판단)
func _choose_skill() -> void:
	if _player == null:
		return
	var dx: float = _player.global_position.x - global_position.x
	var dy: float = _player.global_position.y - global_position.y

	var names: Array = []
	var weights: Array = []
	for entry in skill_list:
		var skill_name: String = entry[0]
		if int(entry[1]) > phase:
			continue
		if cooldowns.get(skill_name, 0.0) > 0.0:
			continue
		names.append(skill_name)
		weights.append(_score(skill_name, dx, dy))

	if names.is_empty():
		state_time = 0.2  # 쓸 기술이 없으면 잠깐 더 기다린다
		return

	var total := 0.0
	for w in weights:
		total += w
	var r := randf() * total
	var chosen: String = names[names.size() - 1]
	for i in range(names.size()):
		r -= weights[i]
		if r <= 0.0:
			chosen = names[i]
			break
	_start_skill(chosen)


func _score(skill_name: String, dx: float, dy: float) -> float:
	var s2 := _s()
	var adx := absf(dx) / s2
	var s: float = SKILL_DEFS[skill_name]["base"]
	var combo: int = _player.combo_count
	var airborne: bool = not _player.is_on_floor()
	var p_attacking: bool = _player.attacking

	match skill_name:
		"charge":  # 멀리 떨어져 있을 때
			if adx > 260.0:
				s += 40.0
			elif adx > 160.0:
				s += 15.0
			else:
				s -= 20.0
		"smash":  # 바로 앞에 붙어 있을 때
			if adx < 110.0:
				s += 40.0
			elif adx < 170.0:
				s += 10.0
			else:
				s -= 30.0
		"leap":  # 플레이어가 위쪽에 있을 때
			if dy < -80.0:
				s += 45.0
			elif adx > 200.0:
				s += 10.0
		"counter":  # 플레이어가 연속으로 공격하고 있을 때
			if combo >= 3 or (p_attacking and adx < 130.0):
				s += 50.0
			else:
				s -= 10.0
		"wave":  # 중거리이거나 플레이어가 공중에 있을 때
			if adx > 160.0 and adx < 430.0:
				s += 30.0
			if airborne:
				s += 15.0
		"frenzy":  # 가까이 있을 때
			if adx < 230.0:
				s += 30.0
		"fan":  # 중거리 이상
			if adx > 200.0:
				s += 25.0
			if airborne:
				s += 10.0
		"rain":  # 거리와 상관없이 쓰지만 가까울 때는 덜 쓴다
			if adx > 120.0:
				s += 15.0
			if get_tree().get_nodes_in_group("players").size() > 1:
				s += 10.0
		"teleport":  # 멀리 있거나 플레이어가 코앞에서 공격 중일 때
			if adx > 260.0:
				s += 40.0
			if p_attacking and adx < 100.0:
				s += 25.0
		"quake":  # 플레이어가 땅에 있을 때
			if adx < 220.0 and not airborne:
				s += 30.0
		"summon":
			s += 10.0
		"slash_dash":
			if adx > 120.0 and adx < 400.0:
				s += 35.0
			else:
				s -= 10.0
		"dagger":
			if adx > 140.0:
				s += 25.0
			if airborne:
				s += 10.0
		"backstab":
			if p_attacking or combo >= 3:
				s += 35.0
			if adx < 320.0:
				s += 15.0
		"evade":
			if adx < 120.0:
				s += 40.0
			else:
				s -= 20.0
		"seeker":
			if adx > 200.0:
				s += 20.0
		"pillar":
			if not airborne:
				s += 20.0
			if get_tree().get_nodes_in_group("players").size() > 1:
				s += 10.0
		"chain":
			if adx > 150.0 and adx < 380.0:
				s += 40.0
			else:
				s -= 30.0
		"breath":
			if adx > 180.0:
				s += 25.0
			if airborne:
				s += 10.0
		"gear":
			if adx > 200.0 and not airborne:
				s += 30.0
			elif adx < 120.0:
				s -= 15.0
		"breach":  # 바로 위에 있거나 공중(발판)에 있을 때
			if adx < 220.0:
				s += 25.0
			if airborne or dy < -60.0:
				s += 15.0
		"fishdash":  # 멀리 있을 때
			if adx > 150.0:
				s += 30.0
			else:
				s -= 10.0
		"spit":  # 중거리, 또는 물 밖 높은 곳에 있을 때
			if adx > 120.0:
				s += 20.0
			if dy < -60.0:
				s += 15.0
		"cleave":  # 가까이 있을 때
			if adx < 170.0:
				s += 35.0
			elif adx < 260.0:
				s += 5.0
			else:
				s -= 25.0
		"thunder":  # 땅에 있을 때, 여럿일 때
			if not airborne:
				s += 20.0
			if get_tree().get_nodes_in_group("players").size() > 1:
				s += 10.0
		"gust":  # 가까이 붙었을 때 밀어낸다
			if adx < 200.0:
				s += 35.0
			elif adx > 360.0:
				s -= 15.0
		"cyclone":  # 멀리 있고 땅에 있을 때
			if adx > 180.0 and not airborne:
				s += 25.0
		"swoop":  # 중거리
			if adx > 140.0 and adx < 420.0:
				s += 30.0
			else:
				s -= 10.0
		"maw":  # 땅에 있을 때
			if not airborne:
				s += 20.0
		"echo":  # 거리가 있을 때
			if adx > 160.0:
				s += 15.0
		"voidpull":  # 멀리 떨어져 있을 때 (원거리로만 때리는 상대를 끌어온다)
			if adx > 300.0:
				s += 25.0
		"nova":  # 가까이 있거나 여럿이 둘러쌀 때
			if adx < 260.0:
				s += 15.0
			if get_tree().get_nodes_in_group("players").size() > 1:
				s += 10.0
	if skill_name.begins_with("ng_"):
		s += 15.0 + 10.0 * float(phase - 1)   # 2회차 특수 패턴: 자주, 페이즈가 오르면 더 자주
	# 마법사는 가까워지면 순간이동으로 도망친다
	if style == "mage" and skill_name == "teleport" and adx < 230.0:
		s += 45.0

	# 최근에 쓴 기술은 점수를 깎아 같은 기술만 반복하지 않게 한다
	for recent in last_skills:
		if recent == skill_name:
			s -= 12.0
	if not last_skills.is_empty() and last_skills.back() == skill_name:
		s -= 60.0

	return maxf(s, 1.0) + randf() * 10.0


func _start_skill(skill_name: String) -> void:
	_face_player()  # 기술을 정하는 순간에만 방향을 정하고, 기술이 끝날 때까지 고정한다
	skill = skill_name
	state = "windup"
	state_time = 0.0
	_hit_done = false
	stance = false
	cooldowns[skill_name] = float(SKILL_DEFS[skill_name]["cooldown"]) * COOLDOWN_MULT * _hard(HARD_COOLDOWN)
	if skill_name == "pillar":
		_pillar_xs = []
		for pl in get_tree().get_nodes_in_group("players"):
			_pillar_xs.append(pl.global_position.x)
		if phase >= 2 and _player != null:
			_pillar_xs.append(_player.global_position.x - 150.0)
			_pillar_xs.append(_player.global_position.x + 150.0)
		_pillar_ys = []
		for pxv in _pillar_xs:
			_pillar_ys.append(_ground_under(float(pxv)))
		if style == "fish":
			# 물기둥은 깊은 바닥이 아니라 수면에서 솟는다 (깊이 잠수하면 피할 수 있다)
			for gy in range(_pillar_ys.size()):
				_pillar_ys[gy] = minf(float(_pillar_ys[gy]), _water_top() + 10.0)
	if skill_name == "thunder":
		_pillar_xs = []
		for pl in get_tree().get_nodes_in_group("players"):
			_pillar_xs.append(pl.global_position.x)
		if phase >= 2 and _player != null:
			_pillar_xs.append(_player.global_position.x - 170.0)
			_pillar_xs.append(_player.global_position.x + 170.0)
		_pillar_ys = []
		for pxv in _pillar_xs:
			_pillar_ys.append(_ground_under(float(pxv)))
	last_skills.append(skill_name)
	if last_skills.size() > 3:
		last_skills.pop_front()
	var time_scale := 1.0
	if phase == 2:
		time_scale = 0.8  # 페이즈가 오르면 예고 시간이 짧아진다
	elif phase >= 3:
		time_scale = 0.7
	_windup_dur = float(SKILL_DEFS[skill_name]["windup"]) * time_scale
	if skill_name == "pillar" and style == "fish":
		# 물기둥 (pixelfx water/geyser): 바닥이 끓어오르다 예고가 끝나는 순간 솟도록 중간부터 재생
		var lead: float = _windup_dur / maxf(tempo, 0.1)
		for gi in range(_pillar_xs.size()):
			var gsp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "fish_geyser", Vector2(float(_pillar_xs[gi]), _pillar_base(gi)), false, 1.4)
			if gsp != null:
				gsp.frame = clampi(int((GEYSER_ERUPT - lead) * 30.0), 0, 60)
	if skill_name == "pillar" and style != "fish":
		# 기둥이 솟을 자리에 문양이 그려진다 (예고가 끝나고 0.4초 뒤까지)
		for si in range(_pillar_xs.size()):
			_timed_fx("boss_sigil", Vector2(float(_pillar_xs[si]), _pillar_base(si) - 2.0), 0.5, _windup_dur / maxf(tempo, 0.1) + 0.4, 12.0 / 10.0)
	if skill_name == "nova" or skill_name == "ng_eclipse":
		# 힘을 빨아들였다가 예고가 끝나는 순간 터지는 소용돌이 (VORTEX_BURST = 시트에서 터지는 때)
		var nat: Vector2 = global_position if skill_name == "nova" else Vector2(_room_width() * 0.5, global_position.y)   # 왕의 일식은 방 가운데로 순간이동해 터진다
		var nsp: AnimatedSprite2D = _timed_fx("boss_vortex", nat, 0.55 * maxf(_s(), 1.0), _windup_dur / maxf(tempo, 0.1), VORTEX_BURST)
		if nsp != null:
			nsp.self_modulate = (cfg["orb"] as Color).lightened(0.25)
	if skill_name == "thunder":
		# 낙뢰 (pixelfx lightning/lightning-strike): 문양이 차오르다 예고가 끝나는 순간 번개가 내리꽂히도록 중간부터 재생
		var tlead: float = _windup_dur / maxf(tempo, 0.1)
		for ti in range(_pillar_xs.size()):
			_storm_strike_fx(float(_pillar_xs[ti]), _pillar_base(ti), tlead)
	if skill_name == "maw" or skill_name == "echo" or skill_name == "voidpull":
		_chaos_prepare(skill_name)   # 혼돈의 목소리: 아가리 자리, 메아리 종류, 소용돌이
	if skill_name.begins_with("ng_"):
		_ng_prepare(skill_name)   # 2회차 특수 패턴: 저주 문양 예고, 묘지기 손 자리


const VORTEX_BURST := 0.53  # boss_vortex 시트가 터지는 때(초, 1배속)


# 시트의 sheet_t 초 지점이 want_t 초 뒤에 오도록 빠르기를 맞춰 띄운다
func _timed_fx(id: String, at: Vector2, mul: float, want_t: float, sheet_t: float) -> AnimatedSprite2D:
	var sp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), id, at, false, mul)
	if sp != null:
		sp.z_index = 3
		sp.speed_scale = clampf(sheet_t / maxf(want_t, 0.05), 0.3, 4.0)
	return sp


# ---------------------------------------------------------------- 공격 판정과 탄
func _local_front(reach: float, height: float) -> Rect2:
	var x := body_size.x / 2.0 if facing > 0 else -body_size.x / 2.0 - reach
	return Rect2(x, body_size.y / 2.0 - height, reach, height)


func _try_hit(reach: float, height: float, damage: int, knock: Vector2) -> bool:
	var local := _local_front(reach, height)
	var box := Rect2(global_position + local.position, local.size)
	var hit := false
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			pl.take_damage(damage, knock)
			hit = true
	if hit:
		_hit_done = true
	return hit


func _shockwave() -> void:
	_shock_timer = 0.25
	var w := 120.0 * _s()
	var box := Rect2(global_position.x - w, global_position.y + body_size.y / 2.0 - 36.0, w * 2.0, 36.0)
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			var kdir := signf(pl.global_position.x - global_position.x)
			if kdir == 0.0:
				kdir = 1.0
			pl.take_damage(_d(18), Vector2(kdir * 300.0, -380.0))


func _spawn_orb(offset: Vector2, vel: Vector2, damage: int, radius: float) -> void:
	var p := Projectile.new()
	p.position = global_position + offset
	p.velocity = vel
	p.damage = damage
	p.radius = radius
	p.color = cfg["orb"]
	p.status = String(cfg.get("status", ""))
	p.status_time = float(cfg.get("status_time", 0.0))
	get_parent().add_child(p)


# 부채꼴로 퍼지는 탄 (페이즈가 오르면 개수가 늘어난다)
func _spawn_fan() -> void:
	var count := 3 + 2 * (phase - 1)
	var spread := deg_to_rad(16.0)
	for i in range(count):
		var ang := (float(i) - float(count - 1) / 2.0) * spread
		var dir := Vector2(float(facing), 0.0).rotated(ang * float(facing))
		_spawn_orb(Vector2(facing * 30.0, 0.0), dir * 360.0 * tempo, _d(11), 13.0)


# 플레이어들의 머리 위에서 탄이 떨어진다
func _spawn_rain() -> void:
	var targets: Array = get_tree().get_nodes_in_group("players")
	if targets.is_empty():
		return
	for pl in targets:
		for off in [-90.0, 0.0, 90.0]:
			var x: float = pl.global_position.x + off + randf_range(-20.0, 20.0)
			var pos := Vector2(x, global_position.y - 380.0)
			var p := Projectile.new()
			p.position = pos
			p.velocity = Vector2(0.0, 480.0 * tempo)
			p.damage = _d(12)
			p.radius = 14.0
			p.color = cfg["orb"]
			p.life = 2.5
			get_parent().add_child(p)


# 2페이즈: 몸 한가운데에서 사방으로 탄이 고리 모양으로 터진다 (turn: 탄 사이 간격의 몇 칸만큼 돌릴지)
func _spawn_nova(turn: float) -> void:
	var step := TAU / float(NOVA_COUNT)
	for i in range(NOVA_COUNT):
		var dir := Vector2.RIGHT.rotated((float(i) + turn) * step)
		_spawn_orb(dir * 30.0 * _s(), dir * 250.0 * tempo, _d(11), 12.0)


# 페이즈 전환 포효: 가까이 있는 플레이어를 밀어낸다
func _rage_blast() -> void:
	_shock_timer = 0.35
	var r := RAGE_PUSH_RANGE * _s()
	for pl in get_tree().get_nodes_in_group("players"):
		var off: Vector2 = pl.global_position - global_position
		if absf(off.x) < r and absf(off.y) < r * 0.6:
			var kdir := signf(off.x)
			if kdir == 0.0:
				kdir = 1.0
			pl.take_damage(_d(8), Vector2(kdir * 520.0, -320.0))


# 땅을 따라 양옆으로 번지는 낮은 충격파: 점프로 피한다
func _spawn_quake() -> void:
	_shock_timer = 0.25
	RoomFx.fx_spawn_at(get_parent(), "slam_ember", global_position + Vector2(0.0, body_size.y / 2.0), facing < 0, maxf(_s(), 1.0))   # 땅을 치는 순간
	for dir in [-1.0, 1.0]:
		var p := Projectile.new()
		p.position = global_position + Vector2(dir * body_size.x / 2.0, body_size.y / 2.0 - 14.0)
		p.velocity = Vector2(dir * 340.0 * tempo, 0.0)
		p.damage = _d(14)
		p.radius = 16.0
		p.ground = true
		p.color = Color(0.85, 0.6, 0.3)
		p.life = 3.0
		get_parent().add_child(p)


# 플레이어의 반대편으로 순간이동한다
func _do_teleport() -> void:
	if _player == null:
		return
	var px: float = _player.global_position.x
	var side := 1.0 if px < global_position.x else -1.0
	var dist := 360.0 if style == "mage" else 150.0
	_blink_to(px, [-side * dist, side * dist])
	facing = 1 if px > global_position.x else -1
	velocity = Vector2.ZERO


# 순간이동 도착점을 고른다. 방 밖, 벽 너머, 바닥 속은 고르지 않는다.
# offsets를 순서대로 시도하고, 쓸 수 있는 곳이 하나도 없으면 제자리에 남는다.
func _blink_to(px: float, offsets: Array) -> void:
	for off in offsets:
		var spot: Vector2 = _blink_spot(px, px + float(off))
		if spot != Vector2.INF:
			global_position = spot
			return


# 도착점 하나를 검사한다. 쓸 수 없으면 Vector2.INF
func _blink_spot(px: float, tx: float) -> Vector2:
	var half_w: float = body_size.x / 2.0
	var room = get_parent()
	# 1) 방 안쪽이어야 한다 (방 밖으로 나가면 바닥이 없어 끝없이 떨어진다)
	if room != null and "width_px" in room and float(room.width_px) > 0.0:
		if tx - half_w < 0.0 or tx + half_w > float(room.width_px):
			return Vector2.INF
	var space := get_world_2d().direct_space_state
	var py: float = _player.global_position.y if _player != null else global_position.y
	var eye_y: float = minf(py, global_position.y) - 8.0
	# 2) 플레이어와 도착점 사이에 벽이 없어야 한다 (벽 너머로 넘어가지 않게)
	var los := PhysicsRayQueryParameters2D.create(Vector2(px, eye_y), Vector2(tx, eye_y), 1)
	if not space.intersect_ray(los).is_empty():
		return Vector2.INF
	# 3) 아래로 바닥을 찾아 그 위에 선다 (단단한 바닥만, 얇은 발판은 보스가 밟지 못한다)
	var down := PhysicsRayQueryParameters2D.create(Vector2(tx, eye_y), Vector2(tx, eye_y + 900.0), 1)
	var hit: Dictionary = space.intersect_ray(down)
	if hit.is_empty():
		return Vector2.INF
	var ground_y: float = hit["position"].y
	var target := Vector2(tx, ground_y - body_size.y / 2.0 - 1.0)
	if hover > 0.0:
		target.y -= hover
	# 4) 몸이 벽·천장·계단에 겹치지 않아야 한다
	if not _spot_free(target):
		return Vector2.INF
	return target


func _spot_free(pos: Vector2) -> bool:
	var shape := RectangleShape2D.new()
	shape.size = body_size - Vector2(6.0, 6.0)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform2D(0.0, pos)
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# 플레이어 쪽으로 조준해서 단검을 던진다
func _throw_dagger() -> void:
	if _player == null:
		return
	var origin: Vector2 = global_position + Vector2(facing * 24.0, -6.0)
	var target: Vector2 = _player.global_position
	var dir: Vector2 = (target - origin).normalized()
	_spawn_orb(Vector2(facing * 24.0, -6.0), dir * 560.0 * tempo, _d(9), 9.0)


# 플레이어의 등 뒤로 순간이동한다
func _do_backstab() -> void:
	if _player == null:
		return
	var px: float = _player.global_position.x
	var side := 1.0 if global_position.x < px else -1.0   # 지금 있는 쪽의 반대편
	_blink_to(px, [side * 70.0, -side * 70.0])
	facing = 1 if px > global_position.x else -1
	velocity = Vector2.ZERO


# 마법사의 유도탄: 한동안 플레이어를 쫓아온다
func _spawn_seekers() -> void:
	for sd in [-1.0, 1.0]:
		var p := Projectile.new()
		p.position = global_position + Vector2(sd * 30.0, -30.0)
		p.velocity = Vector2(sd * 120.0, -280.0)
		p.damage = _d(12)
		p.radius = 14.0
		p.color = cfg["orb"]
		p.life = 3.5
		p.homing = 1.8
		p.status = String(cfg.get("status", ""))
		p.status_time = float(cfg.get("status_time", 0.0))
		get_parent().add_child(p)


# 바닥을 구르는 톱니바퀴: 점프로 피한다
func _spawn_gear() -> void:
	var p := Projectile.new()
	p.position = global_position + Vector2(facing * 30.0, body_size.y / 2.0 - 22.0)
	p.velocity = Vector2(facing * 280.0 * tempo, 0.0)
	p.damage = _d(16)
	p.radius = 22.0
	p.ground = true
	p.gear = true
	p.color = cfg["orb"]
	p.life = 4.0
	get_parent().add_child(p)


# ---------------------------------------------------------------- 거대어 (물속 보스)
# 물 범위 (방의 w 칸, 전역 좌표). 물이 없는 방이면 크기 0
func _water_rect() -> Rect2:
	var room = get_parent()
	if room == null or not ("water_rect" in room):
		return Rect2()
	var r: Rect2 = room.water_rect
	if r.size.x <= 0.0:
		return r
	return Rect2(room.to_global(r.position), r.size)


func _water_top() -> float:
	var wr: Rect2 = _water_rect()
	if wr.size.x <= 0.0:
		return global_position.y - 120.0
	return wr.position.y


# 헤엄치기: 공중에 솟구쳤을 때만 중력을 받고, 물속에서는 정해진 깊이를 따라 오르내린다
func _fish_move(delta: float) -> void:
	if _fish_air:
		velocity.y += gravity * 0.85 * tempo * tempo * delta
		if velocity.y > 0.0 and global_position.y > _water_top() + body_size.y * 0.3:
			_fish_air = false
			velocity.y *= 0.2
			_splash(global_position.x, 1.4)   # 물로 떨어지는 큰 물보라
			_shock_timer = 0.2
		return
	var ty: float = _home_y + sin(_anim * 1.5) * 12.0
	if (skill == "spit" or skill == "ng_maelstrom") and state in ["windup", "active", "recover"]:
		ty = _water_top() - body_size.y * 0.1   # 수면 위로 머리를 내민다 (이때 물 밖에서도 때리기 쉽다)
	elif skill == "breach" and state == "windup":
		ty = _home_y + 30.0   # 깊이 가라앉아 힘을 모은다
	velocity.y = clampf((ty - global_position.y) * 4.0, -320.0, 320.0) * tempo


# 물 밖으로 헤엄쳐 나가지 않게 붙잡는다 (솟구친 동안에도 가로로는 물 위에만 있다)
func _fish_clamp() -> void:
	var wr: Rect2 = _water_rect()
	if wr.size.x <= 0.0:
		return
	var hw: float = minf(body_size.x * 0.5, wr.size.x * 0.5)
	global_position.x = clampf(global_position.x, wr.position.x + hw, wr.end.x - hw)
	if not _fish_air:
		global_position.y = minf(global_position.y, wr.end.y - body_size.y * 0.5)


func _splash(x: float, size_k: float) -> void:
	RoomFx.fx_spawn_at(get_parent(), "fish_splash", Vector2(x, _water_top() + 4.0), randf() < 0.5, size_k)   # pixelfx water/splash
	RoomFx.sfx("dodge", 0.5, -2.0)


# 몸통 박치기 (솟구치기, 돌진)
func _body_hit(damage: int, up: float) -> void:
	if _hit_done:
		return
	var box := hurt_rect()
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			var kd: float = signf(pl.global_position.x - global_position.x)
			if kd == 0.0:
				kd = float(facing)
			pl.take_damage(damage, Vector2(kd * 380.0, up))
			_hit_done = true


# 물방울 탄: 가장 가까운 플레이어를 조준해 부채꼴로 뱉는다
func _spit_bubbles() -> void:
	var mouth := Vector2(facing * body_size.x * 0.45, -body_size.y * 0.2)
	var aim := Vector2(float(facing), -0.3).normalized()
	if _player != null:
		aim = (_player.global_position - (global_position + mouth)).normalized()
	var count := 3 + 2 * (phase - 1)
	for i in range(count):
		var ang := (float(i) - float(count - 1) / 2.0) * deg_to_rad(12.0)
		_spawn_orb(mouth, aim.rotated(ang) * 340.0 * tempo, _d(11), 13.0)
	RoomFx.sfx("magic", 0.6, -4.0)


# 물기둥이 솟는 바닥 높이: 그 자리 아래의 단단한 바닥 (물 바닥 또는 둑)
func _ground_under(x: float) -> float:
	var top: float = global_position.y - 400.0
	if _player != null:
		top = minf(top, _player.global_position.y - 40.0)
	var q := PhysicsRayQueryParameters2D.create(Vector2(x, top), Vector2(x, top + 1400.0), 1)
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return _floor_y()
	return float(hit["position"].y)


func _pillar_base(i: int) -> float:
	if i < _pillar_ys.size():
		return float(_pillar_ys[i])
	return _floor_y()


# 흑기사 단장: 양옆으로 땅을 타고 달리는 그림자 불길
func _spawn_flames(speed: float) -> void:
	for dir in [-1.0, 1.0]:
		var p := Projectile.new()
		p.position = global_position + Vector2(dir * body_size.x / 2.0, body_size.y / 2.0 - 14.0)
		p.velocity = Vector2(dir * speed * tempo, 0.0)
		p.damage = _d(14)
		p.radius = 16.0
		p.ground = true
		p.flame = true
		p.color = cfg["orb"]
		p.life = 3.0
		get_parent().add_child(p)


func _floor_y() -> float:
	if hover > 0.0:
		return _home_y + body_size.y / 2.0
	return global_position.y + body_size.y / 2.0


# ---------------------------------------------------------------- 보조
func _face_player() -> void:
	if _player != null:
		facing = 1 if _player.global_position.x > global_position.x else -1


# 도발당했으면 그 플레이어를, 아니면 가장 가까운 플레이어를 목표로 삼는다
func _find_player():
	if taunt_time > 0.0 and taunt_target != null and is_instance_valid(taunt_target) and taunt_target.is_in_group("players"):
		return taunt_target
	var best = null
	var best_d := INF
	for pl in get_tree().get_nodes_in_group("players"):
		var d: float = absf(pl.global_position.x - global_position.x) + absf(pl.global_position.y - global_position.y) * 0.5
		if d < best_d:
			best_d = d
			best = pl
	return best


func set_taunt(target, duration: float) -> void:
	taunt_target = target
	taunt_time = duration


func hurt_rect() -> Rect2:
	return Rect2(global_position - body_size / 2.0, body_size)


func take_dot(amount: int) -> void:
	take_damage(amount, Vector2.ZERO)


# ---------------------------------------------------------------- 상태 이상 (독 / 화상 / 빙결)
# 규칙과 숫자는 room.gd STATUS_INFO. 보스는 지속 시간이 절반 (STATUS_RESIST)
func apply_status(kind: String, duration: float, power: int = 1) -> void:
	if state in ["sleep", "intro", "rage", "dead"]:
		return
	RoomFx.status_add(statuses, kind, duration * (1.0 - STATUS_RESIST), power)


func clear_status(kind: String = "") -> void:
	if kind == "":
		statuses.clear()
	else:
		statuses.erase(kind)


func has_status(kind: String) -> bool:
	return statuses.has(kind)


func _update_status(delta: float) -> void:
	if state == "dead":
		statuses.clear()
	var dots: Dictionary = RoomFx.status_tick(statuses, delta)
	RoomFx.status_fx_sync(self, statuses, _status_fx, Vector2(0.0, body_size.y / 2.0), body_size.y / 56.0)
	var total: int = 0
	for kind in dots.keys():
		total += int(dots[kind])
	if total > 0 and state != "dead":
		take_dot(total)


# 약점 (몬스터 도감에 표시): 이 종류의 공격에 맞으면 피해 x WEAK_MULT. 이름과 설명은 enemy.gd WEAK_NAMES / WEAK_HINTS
# 새 보스를 BOSSES 에 넣으면 여기에도 추가
const WEAK_MULT := 1.2
const BOSS_WEAKNESS := {"knight": "heavy", "captain": "frost", "gravekeeper": "holy", "clockwarden": "magic", "librarian": "fire",
	"warden": "magic", "wyrm": "frost", "king": "holy", "leviathan": "magic", "commander": "fire", "tempest": "ranged", "undertaker": "holy",
	"chaos": "holy"}
var _weak_fx_cd: int = 0


# 플레이어가 때리기 직전에 부른다 (player.gd). 공격 태그에 약점이 있으면 배율
func weak_mult(tags: Array) -> float:
	var w: String = String(BOSS_WEAKNESS.get(boss_id, ""))
	if w == "" or not tags.has(w) or state == "intro" or state == "rage" or state == "dead":
		return 1.0
	weak_struck.emit(w)
	var now: int = Time.get_ticks_msec()
	if now > _weak_fx_cd:
		_weak_fx_cd = now + 1200
		RoomFx.fx_spawn_at(get_parent(), "weak_hit", global_position + Vector2(0.0, -body_size.y * 0.5 - 50.0), false, 0.55)
	return WEAK_MULT


func take_damage(amount: int, _knock: Vector2) -> void:
	if state == "intro" or state == "rage" or state == "dead":
		return

	# 방패 막기: 자세를 취하는 동안 앞에서 맞으면 피해를 받지 않고 바로 반격한다
	var attacked_from_front: bool = _player != null and (_player.global_position.x - global_position.x) * facing > 0.0
	if stance and attacked_from_front and skill == "counter" and state == "active" and _stage == 0:
		_stage = 1
		state_time = 0.0
		_hit_done = false
		stance = false
		flash = 0.1
		RoomFx.sfx("parry", 0.8)   # 효과음 (방패에 막힘)
		RoomFx.fx_spawn_centered(get_parent(), "guard_hit", global_position + Vector2(float(facing) * body_size.x * 0.5, -10.0), facing < 0)   # 막아 낸 불꽃
		_melee_fx("slash_shadow", false)   # 막은 직후 반격 베기
		return

	hp = maxi(hp - amount, 0)
	flash = 0.08
	hp_changed.emit(hp, max_hp)
	# 맞은 자리 불꽃 (pixelfx): 때린 플레이어 쪽에서 날아온 방향으로
	var from_right: bool = _player != null and _player.global_position.x > global_position.x
	RoomFx.fx_spawn_centered(get_parent(), "hit_spark", global_position + Vector2(body_size.x * (0.3 if from_right else -0.3), 0.0), from_right)
	RoomFx.sfx("boss_hit")   # 효과음

	# 체력 비율이 기준 이하로 내려가면 페이즈가 오른다
	var new_phase := 1
	for th in cfg["phases"]:
		if float(hp) <= float(max_hp) * float(th):
			new_phase += 1
	if new_phase > phase:
		phase = new_phase
		flash = 0.4
		tempo = float(cfg["tempo"]) * _hard(HARD_TEMPO) * (1.0 + PHASE_TEMPO * float(phase - 1))   # 분노: 더 빨라진다
		if hp > 0:
			_enter_rage()

	if hp <= 0:
		_die()


# 페이즈 전환: 하던 기술을 끊고 멈춰 서서 포효한다 (붉은 기운이 터지고 주변을 밀어낸다)
func _enter_rage() -> void:
	statuses.clear()   # 포효로 상태 이상을 떨쳐 낸다
	state = "rage"
	state_time = 0.0
	_stage = 0
	skill = ""
	stance = false
	_hit_done = false
	_pillar_time = 0.0
	_chain_time = 0.0
	if _vortex != null:
		_chaos_vortex(false)
	phase_changed.emit(phase)
	RoomFx.sfx("boss_roar", 0.8)
	RoomFx.fx_spawn_centered(get_parent(), "boss_rage", global_position, false, maxf(_s(), 1.0) * 1.2)


func _die() -> void:
	if _vortex != null:
		_chaos_vortex(false)
	state = "dead"
	stance = false
	velocity.x = 0.0
	remove_from_group("enemies")
	defeated.emit(global_position)
	RoomFx.sfx("boss_die")   # 효과음
	RoomFx.fx_spawn_at(get_parent(), "boss_death", global_position + Vector2(0.0, body_size.y / 2.0), false, maxf(_s(), 1.0))   # 어둠의 폭발 (pixelfx)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 1.5)
	tw.tween_callback(queue_free)


# ---------------------------------------------------------------- 그리기 (임시 도형)
func _draw() -> void:
	var body_col: Color = cfg["color"]
	if flash > 0.0:
		body_col = Color(1, 1, 1)
	elif phase >= 2:
		body_col = cfg["rage"]

	# 몸은 크기 배율만큼 키워서 그린다 (스프라이트가 있으면 _spr 이 그린다)
	var sc := _s()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sc, sc))
	var body_style := style if _spr == null else "sprite"
	match body_style:
		"sprite":
			pass
		"rogue":
			_draw_rogue(body_col)
		"mage":
			_draw_mage(body_col)
		"necro":
			_draw_necro(body_col)
		"machine":
			_draw_machine(body_col)
		"jailer":
			_draw_jailer(body_col)
		"dragon":
			_draw_dragon(body_col)
		_:
			_draw_knight(body_col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 예고 표시 (붉은 느낌표와 공격 범위)
	if state == "windup":
		var pulse := 0.25 + 0.2 * sin(state_time * 24.0)
		var top := -body_size.y / 2.0 - 30.0
		if _rig:
			top = body_size.y / 2.0 - (156.0 if cfg.has("size") else 122.0) * _s() - 28.0   # 큰 관절 그림은 머리 위로
		draw_rect(Rect2(-3, top, 6, 14), Color(1.0, 0.2, 0.2))
		draw_rect(Rect2(-3, top + 18.0, 6, 6), Color(1.0, 0.2, 0.2))
		var s := _s()
		match skill:
			"charge":
				draw_rect(_local_front(260.0, 60.0 * s), Color(1.0, 0.2, 0.2, pulse))
			"smash":
				draw_rect(_local_front(90.0 * s, 80.0 * s), Color(1.0, 0.2, 0.2, pulse))
			"leap":
				if _player != null:
					var ahead_d: float = maxf((_player.global_position.x - global_position.x) * facing, 0.0)
					var target := Vector2(facing * minf(ahead_d * 0.94, 324.0), body_size.y / 2.0 - 4.0)
					draw_circle(target, 40.0, Color(1.0, 0.2, 0.2, pulse))
			"wave", "fan":
				draw_line(Vector2(facing * 30.0, 18.0), Vector2(facing * 430.0, 18.0), Color(1.0, 0.2, 0.2, pulse + 0.2), 4.0)
			"quake":
				draw_rect(Rect2(-260.0, body_size.y / 2.0 - 12.0, 520.0, 12.0), Color(1.0, 0.2, 0.2, pulse))
			"frenzy", "rain", "summon":
				draw_rect(Rect2(-body_size / 2.0, body_size), Color(1.0, 0.2, 0.2, pulse))
			"teleport":
				draw_rect(Rect2(-body_size / 2.0, body_size), Color(0.8, 0.5, 1.0, pulse + 0.2))
			"slash_dash":
				draw_rect(_local_front(330.0, 60.0 * s), Color(1.0, 0.2, 0.2, pulse))
			"dagger":
				if _player != null:
					draw_line(Vector2(facing * 24.0, -6.0), _player.global_position - global_position, Color(1.0, 0.2, 0.2, pulse + 0.2), 3.0)
			"backstab":
				if _player != null:
					draw_circle(_player.global_position - global_position, 44.0, Color(0.8, 0.2, 0.8, pulse))
			"evade":
				draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 20, Color(1.0, 0.4, 0.4, pulse + 0.2), 3.0)
			"seeker":
				for sd in [-1.0, 1.0]:
					draw_circle(Vector2(sd * 30.0, -30.0), 12.0 + 4.0 * sin(state_time * 20.0), Color(cfg["orb"].r, cfg["orb"].g, cfg["orb"].b, 0.6))
			"pillar":
				for pi in range(_pillar_xs.size()):
					var lx: float = float(_pillar_xs[pi]) - global_position.x
					var fy: float = _pillar_base(pi) - global_position.y
					draw_rect(Rect2(lx - 30.0, fy - 300.0, 60.0, 300.0), Color(1.0, 0.2, 0.2, pulse * 0.5))
					draw_rect(Rect2(lx - 34.0, fy - 8.0, 68.0, 8.0), Color(1.0, 0.3, 0.3, pulse + 0.35))
			"thunder":
				for ti in range(_pillar_xs.size()):
					var tlx: float = float(_pillar_xs[ti]) - global_position.x
					var tfy: float = _pillar_base(ti) - global_position.y
					draw_rect(Rect2(tlx - 28.0, tfy - 320.0, 56.0, 320.0), Color(0.6, 0.85, 1.0, pulse * 0.35))
					draw_rect(Rect2(tlx - 32.0, tfy - 8.0, 64.0, 8.0), Color(0.6, 0.9, 1.0, pulse + 0.35))
			"gust":
				draw_arc(Vector2.ZERO, 80.0 * _s() + 40.0 * sin(state_time * 12.0), 0.0, TAU, 28, Color(0.75, 0.9, 1.0, pulse + 0.2), 4.0)
			"cyclone":
				var cfy: float = body_size.y / 2.0 + _hover_gap()
				draw_rect(Rect2(0.0 if facing > 0 else -360.0, cfy - 12.0, 360.0, 12.0), Color(1.0, 0.2, 0.2, pulse))
			"swoop":
				draw_rect(_local_front(340.0, body_size.y), Color(1.0, 0.2, 0.2, pulse))
			"ng_tempest":
				_draw_ng_columns(0, Color(0.6, 0.85, 1.0, pulse * 0.6))
			"maw":
				for mi in range(_pillar_xs.size()):
					var mlx: float = float(_pillar_xs[mi]) - global_position.x
					var mfy: float = _pillar_base(mi) - global_position.y
					draw_rect(Rect2(mlx - 32.0, mfy - 150.0, 64.0, 150.0), Color(1.0, 0.3, 0.6, pulse * 0.35))
					draw_rect(Rect2(mlx - 36.0, mfy - 8.0, 72.0, 8.0), Color(1.0, 0.35, 0.7, pulse + 0.35))
			"echo":
				_draw_chaos_echo(pulse)
			"voidpull":
				var vk: float = 1.0 - clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 1.0)
				draw_arc(Vector2.ZERO, (60.0 + 420.0 * vk), 0.0, TAU, 40, Color(1.0, 0.4, 0.7, pulse + 0.3), 4.0)
			"ng_chaos":
				_draw_ng_columns(0, Color(1.0, 0.35, 0.7, pulse * 0.6))
			"chain":
				draw_rect(_local_front(380.0, 44.0), Color(1.0, 0.2, 0.2, pulse))
			"ng_blades":
				for hy in [18.0, -50.0]:
					draw_line(Vector2(facing * 30.0, hy), Vector2(facing * 520.0, hy), Color(0.8, 0.3, 1.0, pulse + 0.2), 4.0)
			"ng_gravefield":
				_draw_ng_columns(0, Color(0.8, 0.3, 1.0, pulse * 0.6))
			"ng_chainprison":
				draw_rect(Rect2(-520.0, -body_size.y / 2.0, 1040.0, body_size.y), Color(0.8, 0.3, 1.0, pulse * 0.6))
			"ng_legion":
				draw_rect(Rect2(-600.0, body_size.y / 2.0 - 14.0, 1200.0, 14.0), Color(0.8, 0.3, 1.0, pulse + 0.1))
			"breath":
				for a_deg in [-8.0, 12.0, 32.0]:
					var dir := Vector2(float(facing), 0.0).rotated(deg_to_rad(a_deg) * float(facing))
					draw_line(Vector2(facing * 40.0 * s, -8.0 * s), Vector2(facing * 40.0 * s, -8.0 * s) + dir * 360.0, Color(1.0, 0.4, 0.2, pulse + 0.1), 3.0)
			"gear":
				draw_rect(_local_front(320.0, 30.0), Color(1.0, 0.2, 0.2, pulse))
			"breach":
				var sy: float = _water_top() - global_position.y
				draw_rect(Rect2(-body_size.x * 0.3, sy - 300.0, body_size.x * 0.6, 300.0), Color(1.0, 0.2, 0.2, pulse * 0.45))
				for bi in range(4):
					draw_circle(Vector2(sin(state_time * 9.0 + float(bi) * 1.7) * body_size.x * 0.25, sy - 4.0 - float(bi) * 7.0), 4.0 + float(bi), Color(0.8, 0.95, 1.0, 0.7))
			"fishdash":
				draw_rect(Rect2(-body_size.x / 2.0 if facing > 0 else -body_size.x / 2.0 - 560.0, -body_size.y / 2.0, body_size.x + 560.0, body_size.y), Color(1.0, 0.2, 0.2, pulse))
			"spit":
				if _player != null:
					draw_line(Vector2(facing * body_size.x * 0.45, -body_size.y * 0.2), _player.global_position - global_position, Color(0.6, 0.9, 1.0, pulse + 0.2), 3.0)
			"cleave":
				draw_rect(_local_front(120.0 * s, 100.0 * s), Color(1.0, 0.2, 0.2, pulse))
				draw_rect(Rect2(-320.0, body_size.y / 2.0 - 10.0, 640.0, 10.0), Color(0.8, 0.3, 1.0, pulse))
			"nova":
				var oc0: Color = cfg["orb"]
				draw_arc(Vector2.ZERO, (36.0 + 70.0 * (1.0 - clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 1.0))) * s, 0.0, TAU, 32, Color(oc0.r, oc0.g, oc0.b, pulse + 0.35), 4.0)

	if stance and _spr == null:   # 그림이 있으면 막기 자세는 몸빛으로 보인다 (_update_sprite)
		draw_arc(Vector2.ZERO, 54.0 * _s(), 0.0, TAU, 32, Color(0.4, 0.7, 1.0, 0.8), 4.0)
	# 페이즈 전환 포효: 붉은 고리가 퍼져 나간다
	if state == "rage" and _stage == 1:
		var k := clampf((state_time / tempo - 0.35) / 0.5, 0.0, 1.0)
		draw_arc(Vector2.ZERO, lerpf(30.0, RAGE_PUSH_RANGE, k) * _s(), 0.0, TAU, 40, Color(1.0, 0.25, 0.2, 0.8 * (1.0 - k)), 6.0)
	if _shock_timer > 0.0 and RoomFx.fx_frames("boss_crash") == null:   # 시트가 있으면 땅 문양이 대신한다
		draw_rect(Rect2(-120.0 * _s(), body_size.y / 2.0 - 20.0, 240.0 * _s(), 20.0), Color(1.0, 0.6, 0.2, 0.5))
	# 솟아오른 기둥
	if _pillar_time > 0.0 and state == "active" and skill == "pillar" and style != "fish" and RoomFx.fx_frames("boss_pillar") == null:   # 시트가 있으면 이펙트가 대신한다
		var oc: Color = cfg["orb"]
		for pi2 in range(_pillar_xs.size()):
			var lx2: float = float(_pillar_xs[pi2]) - global_position.x
			var fy2: float = _pillar_base(pi2) - global_position.y
			draw_rect(Rect2(lx2 - 30.0, fy2 - 300.0, 60.0, 300.0), Color(oc.r, oc.g, oc.b, 0.55))
			draw_rect(Rect2(lx2 - 14.0, fy2 - 300.0, 28.0, 300.0), Color(1, 1, 1, 0.75))
	# 심연의 숨: 끌어당기는 동안 터질 범위
	if state == "active" and skill == "voidpull" and _stage == 0:
		draw_arc(Vector2.ZERO, _chaos_burst_r(), 0.0, TAU, 40, Color(1.0, 0.3, 0.6, 0.35 + 0.25 * sin(state_time * 20.0)), 4.0)
	# 사슬
	if _chain_time > 0.0 and skill == "chain":
		draw_line(Vector2(facing * 20.0, 4.0), Vector2(facing * 380.0, 4.0), Color(0.8, 0.8, 0.85), 5.0)
	# 2회차 특수 패턴: 예고 동안 보라 고리, 묘지기 둘째 줄 예고, 간수장 사슬
	if skill.begins_with("ng_"):
		if state == "windup":
			var np := 0.35 + 0.25 * sin(state_time * 18.0)
			draw_arc(Vector2.ZERO, (40.0 + 90.0 * (1.0 - clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 1.0))) * _s(), 0.0, TAU, 32, Color(0.75, 0.3, 1.0, np), 5.0)
		elif state == "active" and skill == "ng_chaos" and state_time < 1.0:
			_draw_ng_columns(1, Color(1.0, 0.35, 0.7, 0.3 + 0.25 * sin(state_time * 24.0)))
		elif state == "active" and skill == "ng_tempest" and state_time < 1.0:
			_draw_ng_columns(1, Color(0.6, 0.85, 1.0, 0.3 + 0.25 * sin(state_time * 24.0)))
		elif state == "active" and skill == "ng_gravefield" and state_time < 0.95:
			_draw_ng_columns(1, Color(0.8, 0.3, 1.0, 0.3 + 0.25 * sin(state_time * 24.0)))
		if _chain_time > 0.0 and skill == "ng_chainprison":
			for sd in [-1.0, 1.0]:
				draw_line(Vector2(sd * 20.0, 4.0), Vector2(sd * 520.0, 4.0), Color(0.8, 0.8, 0.85), 5.0)
	# 도적의 돌진 잔상
	if skill == "slash_dash" and state == "active":
		draw_rect(Rect2(-facing * 90.0 - 10.0 if facing > 0 else 10.0, -26.0, 90.0, 52.0), Color(cfg["color"].r, cfg["color"].g, cfg["color"].b, 0.25))



# ---------------------------------------------------------------- 2회차 특수 패턴 (NG_SKILLS)
# 예고가 시작될 때: 보스 머리 위에 저주 문양 (pixelfx shadow/hex-sigil, ng_omen), 낮은 포효. 기술별 준비
func _ng_prepare(skill_name: String) -> void:
	_ng_mark = -1
	RoomFx.fx_spawn_at(get_parent(), "ng_omen", global_position + Vector2(0.0, -body_size.y * 0.5 - 10.0), false, maxf(_s(), 1.0) * 0.8)
	RoomFx.sfx("boss_roar", 1.3, -8.0)
	if skill_name == "ng_gravefield":
		# 방 전체에 240px 간격으로 첫 줄, 그 사이사이에 둘째 줄
		var w: float = _room_width()
		var base_x: float = _player.global_position.x if _player != null else global_position.x
		var row_a: Array = []
		var row_b: Array = []
		var x0: float = fposmod(base_x, 240.0)
		var x: float = x0
		while x < w:
			if x > 40.0 and x < w - 40.0:
				row_a.append(x)
			var xb: float = x + 120.0
			if xb > 40.0 and xb < w - 40.0:
				row_b.append(xb)
			x += 240.0
		_ng_xs = [row_a, row_b]
		# 손이 솟는 이펙트: 예고가 끝나는 순간 손이 다 올라와 있도록 중간부터 재생
		_ng_hands(row_a, _windup_dur / maxf(tempo, 0.1))
	elif skill_name == "ng_chaos":
		# 방 전체에 180px 간격으로 첫 줄 아가리, 그 사이사이에 둘째 줄
		var cw: float = _room_width()
		var cbase: float = _player.global_position.x if _player != null else global_position.x
		var ca: Array = []
		var cb: Array = []
		var cx: float = fposmod(cbase, 180.0)
		while cx < cw:
			if cx > 40.0 and cx < cw - 40.0:
				ca.append(cx)
			if cx + 90.0 > 40.0 and cx + 90.0 < cw - 40.0:
				cb.append(cx + 90.0)
			cx += 180.0
		_ng_xs = [ca, cb]
		var cl: float = _windup_dur / maxf(tempo, 0.1)
		for x in ca:
			_chaos_maw_fx(float(x), _floor_y(), cl)
	elif skill_name == "ng_tempest":
		# 방 전체에 200px 간격으로 첫 줄 낙뢰, 그 사이사이에 둘째 줄
		var tw: float = _room_width()
		var tbase: float = _player.global_position.x if _player != null else global_position.x
		var ta: Array = []
		var tb: Array = []
		var tx: float = fposmod(tbase, 200.0)
		while tx < tw:
			if tx > 40.0 and tx < tw - 40.0:
				ta.append(tx)
			if tx + 100.0 > 40.0 and tx + 100.0 < tw - 40.0:
				tb.append(tx + 100.0)
			tx += 200.0
		_ng_xs = [ta, tb]
		var tl: float = _windup_dur / maxf(tempo, 0.1)
		for x in ta:
			_storm_strike_fx(float(x), _floor_y(), tl)


# 낙뢰 이펙트 하나 (pixelfx storm_strike). lead: 지금부터 번개가 내리꽂힐 때까지 실제 초
func _storm_strike_fx(x: float, floor_y: float, lead: float) -> void:
	var sp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "storm_strike", Vector2(x, floor_y), randf() < 0.5, 0.75)
	if sp != null:
		sp.frame = clampi(int((STORM_BOLT - lead) * 30.0), 0, 22)


# ---------------------------------------------------------------- 혼돈의 목소리 (숨겨진 진보스)
var _echo_kind: String = ""      # 메아리: 이번에 흉내 낼 기술 (flames / gears / cyclone / quake / fan)
var _vortex = null               # 심연의 숨: 몸에 붙은 소용돌이 이펙트


func _chaos_prepare(skill_name: String) -> void:
	match skill_name:
		"maw":
			# 플레이어마다 발밑, 2페이즈부터 양옆에 하나씩 더, 3페이즈는 더 멀리 하나씩 더
			_pillar_xs = []
			for pl in get_tree().get_nodes_in_group("players"):
				_pillar_xs.append(pl.global_position.x)
			if phase >= 2 and _player != null:
				_pillar_xs.append(_player.global_position.x - 160.0)
				_pillar_xs.append(_player.global_position.x + 160.0)
			if phase >= 3 and _player != null:
				_pillar_xs.append(_player.global_position.x - 320.0)
				_pillar_xs.append(_player.global_position.x + 320.0)
			_pillar_ys = []
			for pxv in _pillar_xs:
				_pillar_ys.append(_ground_under(float(pxv)))
			var lead: float = _windup_dur / maxf(tempo, 0.1)
			for mi in range(_pillar_xs.size()):
				_chaos_maw_fx(float(_pillar_xs[mi]), _pillar_base(mi), lead)
		"echo":
			var kinds: Array = ["flames", "gears", "cyclone", "quake", "fan"]
			kinds.erase(_echo_kind)   # 같은 메아리를 두 번 연달아 쓰지 않는다
			_echo_kind = String(kinds[randi() % kinds.size()])
		"voidpull":
			_chaos_vortex(true)


# 아가리 이펙트 하나 (pixelfx chaos_maw). lead: 지금부터 촉수가 가장 높이 솟을 때까지 실제 초
func _chaos_maw_fx(x: float, floor_y: float, lead: float) -> void:
	var sp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "chaos_maw", Vector2(x, floor_y), randf() < 0.5, 0.8)
	if sp != null:
		sp.frame = clampi(int((MAW_ERUPT - lead) * 30.0), 0, 14)


# 아가리에 닿은 플레이어: 마법 피해 + 독·화상·빙결 중 하나 (플레이어마다 한 번)
func _chaos_maw_hit() -> void:
	for mi in range(_pillar_xs.size()):
		var mx: float = float(_pillar_xs[mi])
		var box := Rect2(mx - 32.0, _pillar_base(mi) - 150.0, 64.0, 150.0)
		for pl in get_tree().get_nodes_in_group("players"):
			if box.intersects(pl.hurt_rect()) and not pl.has_meta("chaos_maw"):
				pl.set_meta("chaos_maw", true)
				var st: Array = CHAOS_STATUS[randi() % CHAOS_STATUS.size()]
				pl.take_damage(_d(17), Vector2(signf(pl.global_position.x - mx) * 220.0, -420.0), true, String(st[0]), float(st[1]))
				_clear_maw_meta_later(pl)


func _clear_maw_meta_later(pl) -> void:
	await get_tree().create_timer(0.5).timeout
	if is_instance_valid(pl) and pl.has_meta("chaos_maw"):
		pl.remove_meta("chaos_maw")


# 메아리: 쓰러진 보스들의 기술을 흉내 낸다. 페이즈가 오르면 겹이 늘어난다
func _chaos_echo() -> void:
	RoomFx.sfx("magic", 0.6, -3.0)
	match _echo_kind:
		"flames":   # 흑기사 단장의 그림자 불길
			_spawn_flames(320.0)
			if phase >= 2:
				_spawn_flames(200.0)
		"gears":    # 시계탑 파수꾼의 톱니
			_spawn_gear_dir(-1.0)
			_spawn_gear_dir(1.0)
		"cyclone":  # 폭풍의 여왕의 회오리
			_spawn_cyclone(float(facing))
			if phase >= 2:
				_spawn_cyclone(-float(facing))
		"quake":    # 묘지기·간수장의 충격파
			_spawn_quake()
		_:          # 부채 탄
			_spawn_fan()
			if phase >= 3:
				_spawn_nova(0.5)


# 메아리 예고: 바닥을 타는 것은 바닥 줄, 탄은 부채꼴 선
func _draw_chaos_echo(pulse: float) -> void:
	var col := Color(1.0, 0.35, 0.7, pulse + 0.2)
	var fy: float = _floor_y() - global_position.y
	match _echo_kind:
		"flames", "gears", "quake":
			draw_rect(Rect2(-420.0, fy - 12.0, 840.0, 12.0), col)
		"cyclone":
			draw_rect(Rect2(0.0 if facing > 0 else -360.0, fy - 12.0, 360.0, 12.0), col)
			if phase >= 2:
				draw_rect(Rect2(-360.0 if facing > 0 else 0.0, fy - 12.0, 360.0, 12.0), col)
		_:
			for a_deg in [-24.0, 0.0, 24.0]:
				var dir := Vector2(float(facing), 0.0).rotated(deg_to_rad(a_deg))
				draw_line(Vector2.ZERO, dir * 300.0, col, 3.0)


# 심연의 숨: 몸에 소용돌이를 붙이거나 뗀다 (pixelfx chaos_vortex)
func _chaos_vortex(on: bool) -> void:
	if _vortex != null and is_instance_valid(_vortex):
		_vortex.queue_free()
	_vortex = null
	if on:
		_vortex = RoomFx.fx_attach(self, "chaos_vortex", 1.1)
		if _vortex != null:
			_vortex.position = Vector2(0.0, 70.0 * RoomFx.FX_PIXEL * 1.1)   # 시트 기준점(아래쪽)에서 70px 위가 구슬 한가운데: 몸 한가운데에 맞춘다


func _chaos_burst_r() -> float:
	return 120.0 * _s()


# 심연의 숨 발동 중: 1초 동안 모두 끌려오고, 그다음 몸 둘레가 터진다
func _chaos_pull_step() -> void:
	var dt: float = get_physics_process_delta_time()
	if _stage == 0 and state_time < 1.0:
		for pl in get_tree().get_nodes_in_group("players"):
			if pl.is_down or (pl.has_method("dodges_shots") and pl.dodges_shots()):
				continue   # 회피 중에는 끌려가지 않는다
			var off: float = global_position.x - pl.global_position.x
			if absf(off) > 40.0 and absf(off) < 900.0:
				pl.move_and_collide(Vector2(signf(off) * VOID_PULL * dt, 0.0))
	elif _stage == 0:
		_stage = 1
		_chaos_vortex(false)
		_shock_timer = 0.3
		RoomFx.sfx("boss_roar", 1.3, -4.0)
		var bsp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "chaos_burst", global_position + Vector2(0.0, 56.0 * RoomFx.FX_PIXEL * 0.9), false, 0.9)   # 폭발 한가운데를 몸 한가운데에
		if bsp != null:
			bsp.frame = int(CHAOS_BURST * 30.0)
		var r: float = _chaos_burst_r()
		for pl in get_tree().get_nodes_in_group("players"):
			var d: Vector2 = pl.global_position - global_position
			if d.length() < r + 20.0:
				var kd: float = signf(d.x) if d.x != 0.0 else float(facing)
				pl.take_damage(_d(24), Vector2(kd * 520.0, -360.0), true)
		if phase >= 3:
			_spawn_nova(0.0)


# 떠 있는 보스의 몸 아래 끝에서 바닥까지 (그리기용)
func _hover_gap() -> float:
	return maxf(_floor_y() - (global_position.y + body_size.y / 2.0), 0.0)


# 회오리 (pixelfx storm_cyclone): 바닥을 따라 dir 쪽으로 천천히 간다
func _spawn_cyclone(dir: float) -> void:
	var p := Projectile.new()
	p.position = Vector2(global_position.x + dir * (body_size.x / 2.0 + 30.0), _floor_y() - 14.0)
	p.velocity = Vector2(dir * 190.0 * tempo, 0.0)
	p.damage = _d(13)
	p.radius = 30.0
	p.ground = true
	p.cyclone = true
	p.color = cfg["orb"]
	p.life = 5.0
	get_parent().add_child(p)


func _room_width() -> float:
	var room = get_parent()
	if room != null and "width_px" in room and float(room.width_px) > 0.0:
		return float(room.width_px)
	return global_position.x + 600.0


# 망자의 손 (pixelfx shadow/grasping-hands). lead: 지금부터 손이 다 올라올 때까지 실제 초
func _ng_hands(xs: Array, lead: float) -> void:
	var fy: float = _floor_y()
	for hx in xs:
		var hsp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "ng_hands", Vector2(float(hx), fy), randf() < 0.5, 0.7)
		if hsp != null:
			hsp.frame = clampi(int((0.6 - lead) * 30.0), 0, 18)


# 기술이 발동하는 순간
func _ng_start() -> void:
	_stage = 0
	match skill:
		"ng_shadowstep":
			_stage = -1
		"ng_timestop":
			RoomFx.fx_spawn_at(get_parent(), "ng_timestop", global_position + Vector2(0.0, -body_size.y * 0.2), false, 1.2)   # pixelfx arcane/time-stop
			RoomFx.sfx("warp", 0.6, -2.0)
			for pl in get_tree().get_nodes_in_group("players"):
				pl.apply_status("freeze", 1.6, 1)   # 시간 왜곡: 잠깐 느려진다 (정신력이 높으면 짧다)
		"ng_chainprison":
			_chain_time = 0.35
			RoomFx.sfx("parry", 0.5)
			for pl in get_tree().get_nodes_in_group("players"):
				var off: float = pl.global_position.x - global_position.x
				if absf(off) < 560.0:
					pl.take_damage(_d(8), Vector2(-signf(off) * clampf(absf(off) * 1.6, 200.0, 760.0), -160.0))   # 보스 쪽으로 끌려온다
		"ng_eclipse":
			_blink_to(_room_width() * 0.5, [0.0, -120.0, 120.0])
			velocity = Vector2.ZERO
			_face_player()
			_spawn_nova(0.0)
			_shock_timer = 0.3
		"ng_legion":
			_melee_fx("dread_slam", false, 0.85, body_size.x / 2.0 + 40.0 * _s())
			RoomFx.sfx("wall_break", 0.5)
			_spawn_flames(380.0)
			_spawn_flames(260.0)
			_spawn_flames(160.0)
			for sd in [-1.0, 1.0]:
				_spawn_orb(Vector2(sd * 36.0, -30.0), Vector2(sd * 420.0 * tempo, 0.0), _d(14), 16.0)   # 높은 검기: 불길을 뛰어넘다 맞지 않게 조심


# 발동 중 (state_time 은 보스 시간)
func _ng_active() -> void:
	var s := _s()
	velocity.x = 0.0
	match skill:
		"ng_blades":
			# 낮게(뛰어서 피함) - 높게(서서 피함) - 낮게
			var heights := [18.0, -50.0, 18.0]
			while _stage < 3 and state_time >= float(_stage) * 0.32:
				_spawn_orb(Vector2(facing * 36.0, float(heights[_stage])), Vector2(facing * 360.0 * tempo, 0.0), _d(14), 16.0)
				_stage += 1
			if _stage >= 3 and state_time >= 0.95:
				_to_recover(0.8)
		"ng_shadowstep":
			var cyc := 0.6
			var idx := int(state_time / cyc)
			if idx >= 3:
				_to_recover(1.0)
				return
			var st := state_time - float(idx) * cyc
			if idx != _stage:
				_stage = idx
				_hit_done = false
				_do_backstab()   # 지금 있는 쪽의 반대편 등 뒤로 (좌우를 번갈아)
				RoomFx.fx_spawn_centered(get_parent(), "blink", global_position, false)
			if st >= 0.32 and _ng_mark != idx:
				_ng_mark = idx
				_melee_fx("slash_shadow", false)
			if st >= 0.32 and st <= 0.48 and not _hit_done:
				_try_hit(80.0 * s, 80.0 * s, _d(18), Vector2(facing * 300.0, -260.0))
		"ng_gravefield":
			if _ng_mark < 0:
				_ng_mark = 0
				_shock_timer = 0.25
				RoomFx.sfx("boss_roar", 0.7, -4.0)
			if state_time <= 0.35:
				_ng_column_hit(0)
			if _ng_mark == 0 and state_time >= 0.3:
				_ng_mark = 1
				_ng_hands(_ng_xs[1] if _ng_xs.size() > 1 else [], (0.95 - 0.3) / maxf(tempo, 0.1))
			if state_time >= 0.95 and state_time <= 1.3:
				_ng_column_hit(1)
			if state_time >= 1.45:
				_to_recover(0.9)
		"ng_timestop":
			# 시간이 느려진 사이 양옆으로 톱니바퀴가 두 번
			if _stage == 0 and state_time >= 0.25:
				_stage = 1
				_spawn_gear_dir(-1.0)
				_spawn_gear_dir(1.0)
			if _stage == 1 and state_time >= 0.9:
				_stage = 2
				_spawn_gear_dir(-1.0)
				_spawn_gear_dir(1.0)
			if _stage >= 2 and state_time >= 1.2:
				_to_recover(0.9)
		"ng_tomestorm":
			# 두 갈래 나선: 0.06초마다 반대 방향 두 발씩 24번
			while _stage < 24 and state_time >= float(_stage) * 0.06:
				var ang: float = float(_stage) * 0.42
				for arm in [0.0, PI]:
					var dir := Vector2.RIGHT.rotated(ang + arm)
					_spawn_orb(dir * 28.0, dir * 210.0 * tempo, _d(10), 11.0)
				_stage += 1
			if _stage >= 24 and state_time >= 1.6:
				_to_recover(1.0)
		"ng_chainprison":
			if _stage == 0 and state_time >= 0.45:
				_stage = 1
				_shockwave()
				_spawn_quake()
				_melee_fx("smash_dark", false, 1.0, 0.0)
			if _stage == 1 and state_time >= 1.0:
				_stage = 2
				_spawn_quake()
			if _stage >= 2 and state_time >= 1.3:
				_to_recover(1.0)
		"ng_meteor":
			# 방 전체에 불덩이 14개, 세 번째마다 플레이어 머리 위를 노린다
			var w: float = _room_width()
			while _stage < 14 and state_time >= float(_stage) * 0.11:
				var mx: float = randf_range(40.0, w - 40.0)
				if _stage % 3 == 0 and _player != null:
					mx = _player.global_position.x + randf_range(-30.0, 30.0)
				var p := Projectile.new()
				p.position = Vector2(mx, global_position.y - 460.0)
				p.velocity = Vector2(randf_range(-50.0, 50.0), 500.0 * tempo)
				p.damage = _d(13)
				p.radius = 18.0
				p.color = Color(1.0, 0.5, 0.2)
				p.life = 3.0
				p.status = "burn"
				p.status_time = 3.0
				get_parent().add_child(p)
				_stage += 1
			if _stage >= 14 and state_time >= 1.8:
				_to_recover(1.0)
		"ng_eclipse":
			if _stage == 0 and state_time >= 0.35:
				_stage = 1
				_spawn_nova(0.33)
			if _stage == 1 and state_time >= 0.55:
				_stage = 2
				_spawn_seekers()
			if _stage == 2 and state_time >= 0.7:
				_stage = 3
				_spawn_nova(0.66)
			if _stage >= 3 and state_time >= 1.1:
				_to_recover(1.2)
		"ng_maelstrom":
			# 수면 위로 머리를 내밀고 위쪽 반원으로 물방울을 두 번 (두 번째는 엇갈리게)
			while _stage < 2 and state_time >= 0.1 + float(_stage) * 0.5:
				var top := Vector2(0.0, -body_size.y * 0.3)
				for i in range(9):
					var ang: float = deg_to_rad(-170.0 + (float(i) + 0.5 * float(_stage)) * 20.0)
					var dir := Vector2.RIGHT.rotated(ang)
					_spawn_orb(top, dir * 300.0 * tempo, _d(11), 13.0)
				RoomFx.sfx("magic", 0.5, -4.0)
				_splash(global_position.x, 1.0)
				_stage += 1
			if _stage >= 2 and state_time >= 1.0:
				_to_recover(0.9)
		"ng_tempest":
			if _ng_mark < 0:
				_ng_mark = 0
				_shock_timer = 0.25
				RoomFx.sfx("magic", 0.4, -2.0)
			if state_time <= 0.3:
				_ng_column_hit(0)
			if _ng_mark == 0 and state_time >= 0.35:
				_ng_mark = 1
				var lead2: float = (1.1 - 0.35) / maxf(tempo, 0.1)
				for x in (_ng_xs[1] if _ng_xs.size() > 1 else []):
					_storm_strike_fx(float(x), _floor_y(), lead2)
				_spawn_cyclone(-1.0)
				_spawn_cyclone(1.0)
			if state_time >= 1.1 and state_time <= 1.4:
				_ng_column_hit(1)
			if state_time >= 1.55:
				_to_recover(1.0)
		"ng_chaos":
			if _ng_mark < 0:
				_ng_mark = 0
				_shock_timer = 0.25
				RoomFx.sfx("wall_break", 0.5, -2.0)
			if state_time <= 0.3:
				_ng_column_hit(0)
			if _ng_mark == 0 and state_time >= 0.35:
				_ng_mark = 1
				var lead3: float = (1.1 - 0.35) / maxf(tempo, 0.1)
				for x in (_ng_xs[1] if _ng_xs.size() > 1 else []):
					_chaos_maw_fx(float(x), _floor_y(), lead3)
				_spawn_flames(300.0)
			if state_time >= 1.1 and state_time <= 1.4:
				_ng_column_hit(1)
			if state_time >= 1.55:
				_to_recover(1.0)
		"ng_legion":
			if state_time <= 0.18 and not _hit_done:
				_try_hit(130.0 * s, 100.0 * s, _d(22), Vector2(facing * 340.0, -320.0))
			if _stage == 0 and state_time >= 0.6 and phase >= 2:
				_stage = 1
				summon.emit([global_position + Vector2(-200.0, 0.0), global_position + Vector2(200.0, 0.0)])   # 2페이즈부터 방패병도
			if state_time >= 0.9:
				_to_recover(1.0)
		_:
			_to_recover(0.5)


# 묘지기: 한 줄의 손 기둥에 맞았는지
func _ng_column_hit(row: int) -> void:
	if row >= _ng_xs.size():
		return
	var fy: float = _floor_y()
	for hx in _ng_xs[row]:
		var box := Rect2(float(hx) - 34.0, fy - 150.0, 68.0, 150.0)
		for pl in get_tree().get_nodes_in_group("players"):
			if box.intersects(pl.hurt_rect()) and not pl.has_meta("ng_hit_%d" % row):
				pl.set_meta("ng_hit_%d" % row, true)
				pl.take_damage(_d(16), Vector2(signf(pl.global_position.x - float(hx)) * 240.0, -420.0))
				_clear_hit_meta_later(pl, row)


func _clear_hit_meta_later(pl, row: int) -> void:
	await get_tree().create_timer(0.6).timeout
	if is_instance_valid(pl):
		pl.remove_meta("ng_hit_%d" % row)


# 시계탑: 정한 방향으로 구르는 톱니바퀴
func _spawn_gear_dir(dir: float) -> void:
	var p := Projectile.new()
	p.position = global_position + Vector2(dir * 30.0, body_size.y / 2.0 - 22.0)
	p.velocity = Vector2(dir * 300.0 * tempo, 0.0)
	p.damage = _d(15)
	p.radius = 22.0
	p.ground = true
	p.gear = true
	p.color = cfg["orb"]
	p.life = 4.0
	get_parent().add_child(p)


# 묘지기 예고: 손이 솟을 자리 (row 줄)
func _draw_ng_columns(row: int, col: Color) -> void:
	if row >= _ng_xs.size():
		return
	var fy: float = _floor_y() - global_position.y
	for hx in _ng_xs[row]:
		var lx: float = float(hx) - global_position.x
		draw_rect(Rect2(lx - 34.0, fy - 150.0, 68.0, 150.0), Color(col.r, col.g, col.b, col.a * 0.5))
		draw_rect(Rect2(lx - 38.0, fy - 8.0, 76.0, 8.0), col)


# ---------------------------------------------------------------- 도트 스프라이트
# assets/sprites/boss_<보스 id>.png 가 있으면 도형 대신 그린다 (tools/make_sprites.py 로 생성)
# 시트: 96x96 프레임, 4열 x 4행 (서기 4, 걷기 4, 예고 2, 공격 2). 그림은 오른쪽을 본다. 2배 x 크기 배율
const SPRITE_COLS := 4
const SPRITE_ROWS := 4


# 공격을 힘차게 보이게: 예고 때 몸을 떨며 힘을 모으고, 내려치는 순간 앞으로 내딛으며 늘어났다 돌아온다
const PUNCH_TIME := 0.12
const PUNCH_STRETCH := 0.12
const PUNCH_LUNGE := 10.0
var _spr_scale0 := Vector2.ONE
var _spr_pos0 := Vector2.ZERO


# 관절로 움직이는 큰 시트 (사서·간수장, tools/boss_rig.py): 256칸 16열 6행
# 0 서기 · 1 걷기 · 2 큰 공격 · 3 뻗기/부르기 · 4 휘두르기 (예고 8장 + 공격 8장씩) · 5 막기나 사라지기 8 + 포효 8
const FISH_COLS := 8     # 거대어 긴 몸 시트 (tools/leviathan_rig.py, 240x200 칸 8열 5행, 2배로 보여 줌)
const FISH_ROWS := 5
var _fish_rig: bool = false
const RIG_COLS := 16
const RIG_ROWS := 6
# 기술 → 줄 (없으면 2)
const RIG_ROW := {
	"warden": {"chain": 3, "ng_chainprison": 3, "frenzy": 4, "charge": 4, "counter": 5},
	# 망자의 묘지기 (tools/gravekeeper_rig.py): 2 내려치기 · 3 영혼 등불 들기 · 4 퍼 올려 던지기
	"gravekeeper": {"gravehands": 3, "ribs": 3, "summon": 3, "pillar": 3, "ng_gravefield": 3, "bonerain": 4, "miasma": 4, "charge": 4},
	"librarian": {"pillar": 3, "rain": 3, "summon": 3, "ng_tomestorm": 3, "nova": 3, "fan": 4, "wave": 4, "teleport": 5},
}
var _rig := false


# 예고는 8장을 예고 시간에 맞춰 넘기고, 때리는 순간 빠르게 8→12, 쉬는 동안 13~15를 거쳐 선 자세로 돌아온다
func _rig_frame() -> int:
	var row: int = int((RIG_ROW.get(boss_id, {}) as Dictionary).get(skill, 2))
	match state:
		"windup":
			var u: float = clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 0.999)
			if row == 5 and skill == "counter":
				return 5 * RIG_COLS + int(_anim * 12.0) % 8
			return row * RIG_COLS + mini(int(u * 10.0), 7)
		"active":
			if skill == "counter":
				if _stage == 0:
					return 5 * RIG_COLS + int(_anim * 12.0) % 8   # 철퇴를 앞에 세우고 버틴다
				return 4 * RIG_COLS + _rig_swing(state_time)
			if skill == "teleport":
				return 5 * RIG_COLS + 7
			if skill == "leap":
				return 2 * RIG_COLS + 7   # 떠 있는 동안 머리 위로 치켜든 채
			if skill == "frenzy":
				return (4 if _stage % 2 == 0 else 2) * RIG_COLS + _rig_swing(fmod(state_time, 0.4))   # 올려 치기와 내려찍기를 번갈아
			if skill == "chain" and _stage == 1:
				# 끌려온 상대에게: 들어 올렸다가 내려찍기 (판정은 0.35초부터)
				if state_time < 0.33:
					return 2 * RIG_COLS + mini(int(state_time / 0.33 * 8.0), 7)
				return 2 * RIG_COLS + _rig_swing(state_time - 0.33)
			return row * RIG_COLS + _rig_swing(state_time)
		"recover":
			if skill == "teleport":
				return 5 * RIG_COLS + maxi(7 - int(state_time / 0.035), 0)
			if skill == "leap":
				return 2 * RIG_COLS + (_rig_swing(state_time) if state_time < 0.4 else 13 + mini(int((state_time - 0.4) / 0.07), 2))
			if skill == "counter" or skill == "frenzy":
				row = 4
			if skill == "chain" and _stage == 1:
				row = 2
			if state_time < 0.24:
				return row * RIG_COLS + 12
			if state_time < 0.45:
				return row * RIG_COLS + 13 + mini(int((state_time - 0.24) / 0.07), 2)
		"rage":
			return 5 * RIG_COLS + (8 + mini(int(state_time * 14.0), 3) if _stage == 0 else 12 + absi(int(_anim * 14.0) % 6 - 3))
		"sleep":
			return 0
		_:
			if absf(velocity.x) > 5.0:
				var w: int = int(_anim * 20.0) % RIG_COLS
				return RIG_COLS + (RIG_COLS - 1 - w if velocity.x * float(facing) < -5.0 else w)
	return int(_anim * 14.0) % RIG_COLS


func _rig_swing(t: float) -> int:
	return 8 + mini(int(t / 0.03), 4)


func _setup_sprite() -> void:
	var path := "res://assets/sprites/boss_%s.png" % boss_id
	# 새 그림체(PixelLab, tools/pixellab_hd.py boss): 192 칸 4열 x 4행, 같은 자리라 1배로 보여 줌
	var hd_path := "res://assets/sprites/hd/boss_%s.png" % boss_id
	var hd := ResourceLoader.exists(hd_path)
	if hd:
		path = hd_path
	if not ResourceLoader.exists(path):
		return
	_spr = Sprite2D.new()
	_spr.texture = load(path)
	_rig = hd and _spr.texture.get_width() == RIG_COLS * 256
	_fish_rig = hd and _spr.texture.get_width() == FISH_COLS * 240
	_spr.hframes = FISH_COLS if _fish_rig else (RIG_COLS if _rig else SPRITE_COLS)
	_spr.vframes = FISH_ROWS if _fish_rig else (RIG_ROWS if _rig else SPRITE_ROWS)
	_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_spr.scale = Vector2(2.0, 2.0) * _s() * (0.5 if hd else 1.0)
	if _fish_rig:
		_spr.scale = Vector2(2.0, 2.0)
	if cfg.has("sprite_scale") and not hd:
		_spr.scale = Vector2.ONE * float(cfg["sprite_scale"])   # 큰 그림을 원래 크기로 (뼈의 거상)
	if _rig and cfg.has("size"):
		_spr.position.y = (body_size.y - BASE_SIZE.y * _s()) / 2.0   # 키 큰 몸도 발이 바닥에 닿게
	_spr.show_behind_parent = true   # 예고 표시와 기둥 같은 효과는 그림 위에
	add_child(_spr)
	_spr_scale0 = _spr.scale
	_spr_pos0 = _spr.position


func _update_sprite() -> void:
	if _spr == null:
		return
	var row := 0
	var col := int(_anim * 5.0) % 4
	match state:
		"windup":
			row = 2
			col = int(_anim * 10.0) % 2
		"active":
			row = 3
			col = 0 if state_time < 0.12 else 1
		"recover":
			row = 3
			col = 1
		"sleep":
			col = 0
		"rage":
			row = 2 if _stage == 0 else 3
			col = int(_anim * 12.0) % 2 if _stage == 0 else 1
		_:
			if absf(velocity.x) > 5.0:
				row = 1
				col = int(_anim * 8.0) % 4
				if velocity.x * float(facing) < -5.0:
					col = 3 - int(_anim * 6.0) % 4   # 보며 물러날 때는 뒷걸음질
	if _fish_rig:
		_spr.frame = _fish_frame()
	else:
		_spr.frame = _rig_frame() if _rig else row * SPRITE_COLS + col
	_spr.flip_h = facing < 0
	var pk: float = clampf(1.0 - state_time / PUNCH_TIME, 0.0, 1.0) if state == "active" else 0.0
	if _rig or _fish_rig:
		pk *= 0.35   # 그림 자체가 크게 움직이므로 늘이기는 조금만
	_spr.scale = _spr_scale0 * Vector2(1.0 + PUNCH_STRETCH * pk, 1.0 - PUNCH_STRETCH * 0.5 * pk)
	_spr.position = _spr_pos0 + Vector2(float(facing) * PUNCH_LUNGE * pk, 0.0)
	if state == "windup" and not _fish_rig and (not _rig or state_time > _windup_dur * 0.6):
		_spr.position.x += sin(_anim * 70.0) * 1.5   # 힘을 모으며 부르르 떤다
	var m := Color(1, 1, 1)
	if flash > 0.0:
		m = Color(2.6, 2.6, 2.6)
	elif phase >= 2:
		var rage: Color = cfg["rage"]
		m = Color(1, 1, 1).lerp(Color(rage.r * 1.6, rage.g * 1.6, rage.b * 1.6), 0.35)
	if stance and flash <= 0.0:
		m = m * Color(1, 1, 1).lerp(Color(0.8, 1.15, 1.7), 0.6 + 0.4 * sin(_anim * 9.0))   # 막기 자세는 푸른 몸빛 (원 대신)
	if not statuses.is_empty() and flash <= 0.0:
		m = m * RoomFx.status_tint(statuses, _anim)   # 독은 초록, 화상은 주황, 빙결은 푸르게
	_spr.self_modulate = m


# 거대어 시트 칸: 0 헤엄 / 1 돌진 / 2 예고 / 3 머리 들고 뱉기·포효 / 4 솟구치기(오르내리는 빠르기로 고름)
func _fish_frame() -> int:
	var prog: float = clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 0.999)
	if _fish_air:
		var vk: float = clampf(velocity.y / (900.0 * tempo), -1.0, 1.0)
		return 4 * FISH_COLS + clampi(int((vk + 1.0) * 0.5 * float(FISH_COLS)), 0, FISH_COLS - 1)
	match state:
		"windup":
			if skill == "spit" or skill == "ng_maelstrom":
				return 3 * FISH_COLS + int(prog * 3.0)
			return 2 * FISH_COLS + int(prog * float(FISH_COLS))
		"active":
			if skill == "fishdash":
				return FISH_COLS + int(_anim * 20.0) % FISH_COLS
			if skill == "breach":
				return 4 * FISH_COLS + FISH_COLS - 1
			return 3 * FISH_COLS + mini(3 + int(state_time * 14.0), 5) if skill != "ng_maelstrom" else 3 * FISH_COLS + 3 + int(state_time * 8.0) % 3
		"recover":
			if skill in ["spit", "ng_maelstrom", "nova", "rain", "pillar"] and state_time < 0.24:
				return 3 * FISH_COLS + 6 + int(state_time / 0.12)
		"rage":
			return (2 * FISH_COLS + mini(int(state_time * 12.0), 7)) if _stage == 0 else (3 * FISH_COLS + 3 + int(_anim * 12.0) % 3)
		"sleep":
			return int(_anim * 5.0) % FISH_COLS
	return int(_anim * (12.0 if absf(velocity.x) > 5.0 else 7.0)) % FISH_COLS


# ---------------------------------------------------------------- 유형별 몸 그리기 (임시 도형, 스프라이트가 없을 때)
func _weapon_pose() -> Array:
	var hand := Vector2(facing * 14.0, -2.0)
	var tip := hand + Vector2(facing * 30.0, 18.0)
	if state == "windup":
		if skill == "smash":
			tip = hand + Vector2(facing * 8.0, -52.0)
		else:
			tip = hand + Vector2(-facing * 20.0, -30.0)
	elif state == "active":
		tip = hand + Vector2(facing * 56.0, 6.0)
	return [hand, tip]


func _draw_knight(col: Color) -> void:
	draw_rect(Rect2(-16, 14, 12, 22), col.darkened(0.2))
	draw_rect(Rect2(4, 14, 12, 22), col.darkened(0.2))
	draw_rect(Rect2(-22, -22, 44, 38), col)
	draw_rect(Rect2(-14, -42, 28, 22), col.lightened(0.1))
	draw_rect(Rect2(facing * 6.0 - 5.0, -34.0, 10.0, 4.0), Color(1.0, 0.3, 0.3))
	draw_rect(Rect2(facing * 20.0 - 6.0, -14.0, 12.0, 34.0), col.darkened(0.35))
	if boss_id == "king":
		draw_colored_polygon(PackedVector2Array([Vector2(-facing * 14.0, -22.0), Vector2(-facing * 44.0, 30.0), Vector2(-facing * 10.0, 34.0)]), Color(0.35, 0.12, 0.4))
		for i in range(5):
			draw_rect(Rect2(-14.0 + float(i) * 6.5, -52.0 - float(i % 2) * 6.0, 4.0, 12.0), Color(0.95, 0.8, 0.3))
	var w := _weapon_pose()
	draw_line(w[0], w[1], Color(0.85, 0.88, 0.95), 6.0)


# 도적: 날씬한 몸에 두건과 휘날리는 붉은 목도리, 쌍단검
func _draw_rogue(col: Color) -> void:
	var f := float(facing)
	var dark := col.darkened(0.45)
	var sway := sin(_anim * 9.0) * 4.0
	draw_colored_polygon(PackedVector2Array([Vector2(-f * 8.0, -28.0), Vector2(-f * 46.0, -24.0 + sway), Vector2(-f * 50.0, -14.0 + sway), Vector2(-f * 8.0, -20.0)]), Color(0.85, 0.15, 0.2))
	draw_rect(Rect2(-12, 14, 9, 22), dark)
	draw_rect(Rect2(3, 14, 9, 22), dark)
	draw_rect(Rect2(-14, -20, 28, 36), col)
	draw_rect(Rect2(-14, 0, 28, 5), Color(0.12, 0.08, 0.08))
	draw_colored_polygon(PackedVector2Array([Vector2(-14, -20), Vector2(14, -20), Vector2(10, -40), Vector2(f * 4.0, -54), Vector2(-10, -40)]), col.darkened(0.2))
	draw_rect(Rect2(f * 3.0 - 8.0, -38, 16, 11), Color(0.04, 0.02, 0.05))
	draw_rect(Rect2(f * 7.0 - 4.0, -34, 8, 3), Color(1.0, 0.9, 0.2))
	var w := _weapon_pose()
	var off := Vector2(0, 5)
	draw_line(w[0], w[1], Color(0.9, 0.92, 1.0), 4.0)
	draw_line(w[0] - off, w[1] - off * 2.0 + Vector2(-f * 10.0, 0), Color(0.9, 0.92, 1.0), 4.0)


# 마법사: 다리 없이 떠 있는 로브, 뾰족 모자, 구슬 달린 지팡이
func _draw_mage(col: Color) -> void:
	var f := float(facing)
	var orb: Color = cfg["orb"]
	draw_colored_polygon(PackedVector2Array([Vector2(-16, -16), Vector2(16, -16), Vector2(26, 38), Vector2(-26, 38)]), col)
	draw_colored_polygon(PackedVector2Array([Vector2(-6, -16), Vector2(6, -16), Vector2(11, 38), Vector2(-11, 38)]), col.darkened(0.4))
	draw_line(Vector2(-24, 32), Vector2(24, 32), orb, 3.0)
	draw_rect(Rect2(f * 8.0, -12, 20, 9), col.lightened(0.12))
	draw_circle(Vector2(0, -28), 11.0, Color(0.86, 0.8, 0.74))
	draw_colored_polygon(PackedVector2Array([Vector2(-20, -33), Vector2(20, -33), Vector2(8, -42), Vector2(-f * 14.0, -76), Vector2(-8, -42)]), col.darkened(0.25))
	draw_line(Vector2(-22, -33), Vector2(22, -33), orb, 3.0)
	draw_rect(Rect2(f * 4.0 - 3.0, -29, 7, 3), orb)
	var sx := f * 34.0
	draw_line(Vector2(sx, 34), Vector2(sx, -48), Color(0.45, 0.32, 0.2), 4.0)
	var glow := 9.0 + (4.0 * sin(state_time * 20.0) if state == "windup" else 1.5 * sin(_anim * 4.0))
	draw_circle(Vector2(sx, -56), glow + 6.0, Color(orb.r, orb.g, orb.b, 0.25))
	draw_circle(Vector2(sx, -56), glow, orb)
	for i in range(3):
		var a := _anim * 1.6 + float(i) * TAU / 3.0
		var rp := Vector2(cos(a) * 40.0, sin(a) * 12.0 - 4.0)
		draw_colored_polygon(PackedVector2Array([rp + Vector2(0, -5), rp + Vector2(4, 0), rp + Vector2(0, 5), rp + Vector2(-4, 0)]), Color(orb.r, orb.g, orb.b, 0.8))


# 사령술사: 구부정한 몸, 너덜너덜한 망토, 해골 얼굴, 삽
func _draw_necro(col: Color) -> void:
	var f := float(facing)
	var orb: Color = cfg["orb"]
	draw_colored_polygon(PackedVector2Array([Vector2(-26, -22), Vector2(26, -22), Vector2(30, 36), Vector2(18, 28), Vector2(8, 38), Vector2(-4, 28), Vector2(-14, 38), Vector2(-30, 34)]), col.darkened(0.45))
	draw_rect(Rect2(-20, -20, 40, 34), col.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(-28, -22), Vector2(28, -22), Vector2(18, -34), Vector2(-18, -34)]), col.darkened(0.55))
	draw_circle(Vector2(f * 4.0, -40), 14.0, Color(0.88, 0.86, 0.78))
	draw_rect(Rect2(f * 4.0 - 8.0, -32, 16, 8), Color(0.8, 0.78, 0.7))
	draw_circle(Vector2(f * 4.0 - 5.0, -42), 4.0, Color(0.05, 0.05, 0.05))
	draw_circle(Vector2(f * 4.0 + 5.0, -42), 4.0, Color(0.05, 0.05, 0.05))
	draw_circle(Vector2(f * 4.0 + f * 2.0 - 5.0, -42), 2.0, orb)
	draw_circle(Vector2(f * 4.0 + f * 2.0 + 5.0, -42), 2.0, orb)
	var w := _weapon_pose()
	draw_line(w[0], w[1], Color(0.45, 0.32, 0.2), 5.0)
	draw_rect(Rect2(w[1].x - 9.0, w[1].y - 9.0, 18, 18), Color(0.6, 0.62, 0.65))
	for i in range(4):
		var ph := fposmod(_anim * 0.5 + float(i) * 0.25, 1.0)
		draw_circle(Vector2(sin(float(i) * 2.1 + _anim) * 30.0, 30.0 - ph * 70.0), 3.0, Color(orb.r, orb.g, orb.b, sin(ph * PI) * 0.7))


# 기계: 톱니바퀴 몸통과 하나의 눈
func _draw_machine(col: Color) -> void:
	var f := float(facing)
	var orb: Color = cfg["orb"]
	var rot := _anim * (1.6 if phase >= 2 else 0.8)
	draw_rect(Rect2(-14, 22, 8, 14), col.darkened(0.4))
	draw_rect(Rect2(6, 22, 8, 14), col.darkened(0.4))
	for i in range(12):
		var a := rot + float(i) * TAU / 12.0
		draw_line(Vector2.from_angle(a) * 26.0, Vector2.from_angle(a) * 36.0, col.darkened(0.15), 8.0)
	draw_circle(Vector2.ZERO, 27.0, col)
	draw_circle(Vector2.ZERO, 20.0, col.darkened(0.3))
	draw_circle(Vector2(f * 8.0, -4.0), 10.0, Color(0.1, 0.08, 0.05))
	draw_circle(Vector2(f * 8.0, -4.0), 7.0, orb)
	draw_circle(Vector2(f * 10.0, -4.0), 3.0, Color(1, 1, 1))
	draw_line(Vector2.ZERO, Vector2.from_angle(rot * 2.0) * 14.0, col.lightened(0.3), 2.0)
	var w := _weapon_pose()
	draw_line(w[0], w[1], col.lightened(0.25), 8.0)


# 간수: 넓은 어깨와 쇠창살 투구, 열쇠 꾸러미, 철퇴
func _draw_jailer(col: Color) -> void:
	var f := float(facing)
	draw_rect(Rect2(-18, 16, 14, 20), col.darkened(0.3))
	draw_rect(Rect2(4, 16, 14, 20), col.darkened(0.3))
	draw_rect(Rect2(-24, -22, 48, 40), col)
	draw_rect(Rect2(-32, -28, 18, 16), col.darkened(0.2))
	draw_rect(Rect2(14, -28, 18, 16), col.darkened(0.2))
	draw_rect(Rect2(-14, -46, 28, 26), col.lightened(0.05))
	for i in range(4):
		draw_line(Vector2(-9.0 + float(i) * 6.0, -42.0), Vector2(-9.0 + float(i) * 6.0, -26.0), Color(0.12, 0.12, 0.14), 2.0)
	draw_rect(Rect2(f * 4.0 - 7.0, -36, 14, 4), Color(1.0, 0.3, 0.2))
	for i in range(3):
		draw_circle(Vector2(-f * 14.0 + float(i) * 5.0, 8.0 + float(i % 2) * 4.0), 3.5, Color(0.95, 0.8, 0.3))
	var w := _weapon_pose()
	draw_line(w[0], w[1], Color(0.3, 0.3, 0.34), 7.0)
	draw_circle(w[1], 10.0, Color(0.38, 0.38, 0.42))
	for i in range(6):
		draw_line(w[1], w[1] + Vector2.from_angle(float(i) * TAU / 6.0) * 15.0, Color(0.5, 0.5, 0.55), 3.0)


# 용: 긴 목과 머리, 날개, 꼬리
func _draw_dragon(col: Color) -> void:
	var f := float(facing)
	var orb: Color = cfg["orb"]
	draw_colored_polygon(PackedVector2Array([Vector2(-f * 14.0, 4.0), Vector2(-f * 64.0, 22.0), Vector2(-f * 70.0, 30.0), Vector2(-f * 12.0, 24.0)]), col.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(-f * 6.0, -14.0), Vector2(-f * 30.0, -58.0), Vector2(f * 6.0, -40.0), Vector2(f * 12.0, -12.0)]), col.darkened(0.35))
	draw_rect(Rect2(-14, 16, 10, 20), col.darkened(0.3))
	draw_rect(Rect2(6, 16, 10, 20), col.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(-22, -4), Vector2(0, -22), Vector2(22, -4), Vector2(18, 20), Vector2(-18, 20)]), col)
	draw_colored_polygon(PackedVector2Array([Vector2(-10, 4), Vector2(10, 4), Vector2(8, 20), Vector2(-8, 20)]), col.lightened(0.25))
	draw_line(Vector2(f * 12.0, -14.0), Vector2(f * 30.0, -34.0), col, 14.0)
	var mouth_open: bool = state == "windup" or (state == "active" and skill in ["breath", "fan", "rain"])
	var hx := f * 38.0
	draw_colored_polygon(PackedVector2Array([Vector2(hx - f * 10.0, -44.0), Vector2(hx + f * 26.0, -38.0), Vector2(hx + f * 22.0, -32.0), Vector2(hx - f * 10.0, -28.0)]), col.lightened(0.05))
	if mouth_open:
		draw_colored_polygon(PackedVector2Array([Vector2(hx, -30.0), Vector2(hx + f * 22.0, -24.0), Vector2(hx - f * 4.0, -22.0)]), col.darkened(0.4))
		draw_circle(Vector2(hx + f * 22.0, -30.0), 5.0 + 2.0 * sin(_anim * 20.0), Color(orb.r, orb.g, orb.b, 0.8))
	draw_circle(Vector2(hx + f * 2.0, -40.0), 3.0, Color(1.0, 0.8, 0.2))
	for i in range(4):
		draw_colored_polygon(PackedVector2Array([Vector2(-f * 4.0 - f * float(i) * 6.0, -16.0 + float(i) * 3.0), Vector2(-f * 8.0 - f * float(i) * 6.0, -26.0 + float(i) * 3.0), Vector2(-f * 12.0 - f * float(i) * 6.0, -14.0 + float(i) * 3.0)]), col.lightened(0.3))


# ---------------------------------------------------------------- 보스의 탄
class Projectile extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var damage: int = 14
	var life: float = 3.0
	var radius: float = 16.0
	var color: Color = Color(0.6, 0.9, 1.0)
	var ground: bool = false   # 땅을 따라 가는 낮은 충격파
	var gear: bool = false     # 구르는 톱니바퀴 모양
	var flame: bool = false    # 그림자 불길 모양 (흑기사 단장). ground 와 함께 쓴다
	var cyclone: bool = false  # 회오리 (폭풍의 여왕). ground 와 함께 쓴다. 맞혀도 사라지지 않고 지나가며 위로 튕겨 올린다
	var _hit_cd: Dictionary = {}   # 회오리: 플레이어마다 다시 맞힐 때까지 남은 시간
	var homing: float = 0.0    # 이 시간(초) 동안 가장 가까운 플레이어를 쫓아간다
	var status: String = ""    # 맞은 플레이어에게 거는 상태 이상 (poison/burn/freeze)
	var status_time: float = 0.0
	var _spin: float = 0.0
	var _fx = null             # pixelfx 탄 그림 (구슬 탄만. 시트가 없으면 null 이고 _draw 로 그린다)

	func _ready() -> void:
		if cyclone:
			_fx = RoomFx.fx_attach(self, "storm_cyclone", 0.6)   # pixelfx nature/tornado
			if _fx != null:
				_fx.position = Vector2(0.0, 14.0)   # 회오리 밑동을 바닥에
			return
		if flame:
			_fx = RoomFx.fx_attach(self, "dread_flame", 0.42)   # pixelfx shadow/shadow-flames
			if _fx != null:
				_fx.position = Vector2(0.0, 14.0)   # 불길 밑동을 바닥에
			return
		if ground and not gear:
			_fx = RoomFx.fx_attach(self, "wave_ember", 0.42)   # 지진: 땅을 타는 불씨 (pixelfx shadow/shadow-flames)
			if _fx != null:
				_fx.position = Vector2(0.0, 14.0)
			return
		if gear:
			return
		_fx = RoomFx.fx_attach(self, "proj_orb", clampf(radius / 12.0, 0.7, 1.5))
		if _fx != null:
			_fx.self_modulate = color.lightened(0.25)
			_fx.rotation = velocity.angle()

	func _physics_process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return

		_spin += delta * 8.0
		if homing > 0.0:
			homing -= delta
			var best = null
			var best_d := INF
			for pl in get_tree().get_nodes_in_group("players"):
				var d: float = global_position.distance_to(pl.global_position)
				if d < best_d:
					best_d = d
					best = pl
			if best != null:
				var speed := maxf(velocity.length(), 300.0)
				var want: Vector2 = (best.global_position - global_position).normalized() * speed
				velocity = velocity.lerp(want, clampf(2.6 * delta, 0.0, 1.0))

		var next_pos := global_position + velocity * delta

		# 벽이나 바닥에 부딪히면 사라진다
		var q := PhysicsRayQueryParameters2D.create(global_position, next_pos, 1)
		if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
			_impact()
			queue_free()
			return

		global_position = next_pos

		if cyclone:
			# 회오리: 키가 커서 점프로는 넘기 어렵다. 맞으면 위로 튕겨 오르고, 회오리는 계속 간다
			var cbox := Rect2(global_position + Vector2(-radius, -110.0), Vector2(radius * 2.0, 124.0))
			for k in _hit_cd.keys():
				_hit_cd[k] = float(_hit_cd[k]) - delta
			for p in get_tree().get_nodes_in_group("players"):
				var pid: int = p.get_instance_id()
				if float(_hit_cd.get(pid, 0.0)) > 0.0:
					continue
				if cbox.intersects(p.hurt_rect()):
					_hit_cd[pid] = 0.8
					p.take_damage(damage, Vector2(signf(velocity.x) * 160.0, -620.0), false, status, status_time)
			queue_redraw()
			return
		var box := Rect2(global_position - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0))
		for p in get_tree().get_nodes_in_group("players"):
			if box.intersects(p.hurt_rect()):
				if p.has_method("dodges_shots") and p.dodges_shots():
					continue   # 회피 중: 사라지지 않고 몸을 통과해 계속 날아간다
				var parried: bool = p.has_method("parries") and p.parries()
				p.take_damage(damage, Vector2(signf(velocity.x) * 300.0, -250.0), not ground and not gear, status, status_time)  # 충격파/톱니바퀴가 아니면 마법 피해
				if parried and not ground:
					RoomFx.fx_deflected(get_parent(), self, _fx, velocity)   # 받아친 탄은 튕겨 날아간다
					queue_free()
					return
				_impact()
				queue_free()
				return

		if _fx != null and not ground:
			_fx.rotation = velocity.angle()
		queue_redraw()

	# 구슬 탄이 부딪혀 터지는 자리 (탄 색)
	func _impact() -> void:
		if not ground and not gear:
			RoomFx.fx_impact(get_parent(), global_position, velocity.x, true, color, clampf(radius / 36.0, 0.3, 0.5))

	func _draw() -> void:
		if _fx != null:
			return
		if cyclone:
			for i in range(5):
				var cw: float = radius * (0.5 + 0.18 * float(i))
				draw_arc(Vector2(sin(_spin + float(i)) * 6.0, 10.0 - float(i) * 24.0), cw, 0.0, TAU, 16, Color(color.r, color.g, color.b, 0.6), 4.0)
			return
		if gear:
			draw_circle(Vector2.ZERO, radius * 0.8, Color(color.r, color.g, color.b, 0.95))
			for i in range(8):
				var a := _spin + float(i) * TAU / 8.0
				draw_line(Vector2.from_angle(a) * radius * 0.7, Vector2.from_angle(a) * radius * 1.15, Color(color.r, color.g, color.b, 0.95), 6.0)
			draw_circle(Vector2.ZERO, radius * 0.35, Color(0.25, 0.18, 0.08))
			return
		if ground:
			draw_rect(Rect2(-radius, -radius * 0.6, radius * 2.0, radius * 1.6), Color(color.r, color.g, color.b, 0.85))
			return
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.9))
		draw_circle(Vector2.ZERO, radius * 0.5, Color(1, 1, 1, 0.9))
		var back := -velocity.normalized() * radius * 0.9
		draw_circle(back, radius * 0.7, Color(color.r, color.g, color.b, 0.35))
