extends CharacterBody2D
## 플레이어 (8단계): 캐릭터 4종(아르덴, 보르크, 리젤, 이안)이 각자의 기본 콤보·방향 기술·특수 기술을 가진다.
## 입력: 공격 / W+공격(올려베기) / 방향키를 막 누르며 공격(돌진) / 공중에서 S+공격(내려찍기)
##       K(1번 특수) / W+K(2번 특수) / S+K(3번 특수) / Q(캐릭터 교체)
## 혼자 하는 게임이다 (2P 참가는 2027-01-03에 뺌). 키보드와 연결된 모든 패드가 같은 플레이어를 움직인다.

signal hp_changed(current: int, maximum: int)
signal mp_changed(current: int, maximum: int)
signal combo_changed(count: int)
signal died
signal xp_changed(level: int, current: int, needed: int)
signal level_up(level: int)
signal stats_changed
signal notice(text: String)   # 화면 가운데 짧은 안내 (물약을 마셨다 등). main 이 _show_message 로 띄운다

const RoomFx := preload("res://scripts/room.gd")   # pixelfx 이펙트 재생 (fx_ 로 시작하는 함수)

# ---------------------------------------------------------------- 아이템 데이터 (별도 파일 없이 이 파일에 포함)
## slot: weapon 무기 / shield 방패 / helmet 헬멧 / armor 상의 / pants 하의 / gloves 장갑 / boots 신발 / ring 반지 / earring 귀걸이
## wtype(무기 종류): sword 검, greatsword 대검, axe 도끼, mace 둔기, dagger 단검, staff 지팡이, wand 완드
## atype(방어구 재질): cloth 천, leather 가죽, mail 사슬, plate 판금
## 능력치: atk 물리 공격력, mag 마법 공격력, def 방어력, hp/mp 최대치,
##   str 힘(공격력), con 체질(방어력), int 지능(마법 공격력/MP), mnd 정신력(마법 방어력), lck 행운(드롭/치명타)
## hands: 2 이면 양손 무기 (방패 칸 사용 불가). drop: 일반 적의 드롭 가중치 (0이면 상자/보스 전용). 0인 능력치는 적지 않는다.
# static var: 대장간 강화품("번호+N")을 게임 중에 넣는다 (ensure_item). 그 밖에는 const 처럼 쓴다
static var ITEMS: Dictionary = {
	"wanderer_sword": {"name": "방랑자의 검", "slot": "weapon", "wtype": "sword", "atk": 2, "drop": 0},
	"iron_sword": {"name": "철검", "slot": "weapon", "wtype": "sword", "atk": 5, "drop": 6},
	"knight_blade": {"name": "기사의 검", "slot": "weapon", "wtype": "sword", "atk": 9, "drop": 0},
	"silver_sword": {"name": "은검", "slot": "weapon", "wtype": "sword", "atk": 12, "drop": 0, "holy": true},
	"arcane_blade": {"name": "비전의 검", "slot": "weapon", "wtype": "sword", "atk": 12, "mag": 6, "mp": 10, "int": 2, "drop": 0},
	"royal_blade": {"name": "왕실의 검", "slot": "weapon", "wtype": "sword", "atk": 17, "str": 2, "drop": 0},
	"dragon_fang": {"name": "용의 송곳니", "slot": "weapon", "wtype": "sword", "atk": 20, "str": 3, "drop": 0, "status": "burn"},
	"greatsword": {"name": "대검", "slot": "weapon", "wtype": "greatsword", "atk": 10, "str": 2, "drop": 4, "hands": 2},
	"knight_greatsword": {"name": "기사의 대검", "slot": "weapon", "wtype": "greatsword", "atk": 15, "str": 3, "drop": 1, "hands": 2},
	"doom_greatsword": {"name": "파멸의 대검", "slot": "weapon", "wtype": "greatsword", "atk": 25, "str": 5, "drop": 1, "hands": 2, "zone_min": 6},
	"rusty_axe": {"name": "녹슨 양날 도끼", "slot": "weapon", "wtype": "axe", "atk": 3, "drop": 0},
	"hand_axe": {"name": "양날 도끼", "slot": "weapon", "wtype": "axe", "atk": 6, "str": 1, "drop": 5},
	"battle_axe": {"name": "전투 도끼", "slot": "weapon", "wtype": "axe", "atk": 16, "str": 3, "drop": 2, "hands": 2},
	"iron_mace": {"name": "철퇴", "slot": "weapon", "wtype": "mace", "atk": 6, "con": 1, "drop": 5},
	"morning_star": {"name": "모닝스타", "slot": "weapon", "wtype": "mace", "atk": 12, "con": 2, "drop": 2},
	"war_hammer": {"name": "전쟁 망치", "slot": "weapon", "wtype": "mace", "atk": 18, "str": 3, "con": 2, "drop": 1, "hands": 2},
	"rusty_dagger": {"name": "녹슨 단검", "slot": "weapon", "wtype": "dagger", "atk": 2, "lck": 1, "drop": 0},
	"iron_dagger": {"name": "철 단검", "slot": "weapon", "wtype": "dagger", "atk": 4, "lck": 1, "drop": 6},
	"steel_dagger": {"name": "강철 단검", "slot": "weapon", "wtype": "dagger", "atk": 8, "str": 1, "lck": 2, "drop": 3, "status": "poison"},
	"shadow_dagger": {"name": "그림자 단검", "slot": "weapon", "wtype": "dagger", "atk": 13, "str": 2, "lck": 4, "drop": 1, "status": "poison"},
	"oak_staff": {"name": "참나무 지팡이", "slot": "weapon", "wtype": "staff", "mag": 5, "mp": 8, "int": 2, "drop": 6, "hands": 2},
	"crystal_staff": {"name": "수정 지팡이", "slot": "weapon", "wtype": "staff", "mag": 10, "mp": 15, "int": 4, "drop": 2, "hands": 2, "status": "freeze"},
	"arcane_staff": {"name": "비전의 지팡이", "slot": "weapon", "wtype": "staff", "mag": 16, "mp": 25, "int": 6, "mnd": 2, "drop": 1, "hands": 2},
	"apprentice_wand": {"name": "견습생의 완드", "slot": "weapon", "wtype": "wand", "mag": 2, "int": 1, "drop": 0},
	"silver_wand": {"name": "은 완드", "slot": "weapon", "wtype": "wand", "mag": 7, "mp": 8, "int": 2, "drop": 5},
	"rune_wand": {"name": "룬 완드", "slot": "weapon", "wtype": "wand", "mag": 12, "int": 4, "mnd": 2, "drop": 2},

	"wooden_shield": {"name": "나무 방패", "slot": "shield", "def": 2, "drop": 6},
	"iron_shield": {"name": "철 방패", "slot": "shield", "def": 4, "hp": 5, "con": 1, "drop": 4},
	"knight_shield": {"name": "기사의 방패", "slot": "shield", "def": 6, "hp": 10, "con": 2, "drop": 2},
	"tower_shield": {"name": "탑 방패", "slot": "shield", "def": 9, "hp": 15, "con": 3, "drop": 1},

	"cloth1_helmet": {"name": "견습생 두건", "slot": "helmet", "atype": "cloth", "mp": 4, "int": 1, "mnd": 1, "drop": 3},
	"cloth2_helmet": {"name": "신비의 두건", "slot": "helmet", "atype": "cloth", "def": 1, "mp": 7, "int": 2, "mnd": 2, "drop": 2},
	"cloth3_helmet": {"name": "대마법사 두건", "slot": "helmet", "atype": "cloth", "def": 2, "mp": 12, "int": 4, "mnd": 4, "drop": 1},
	"leather1_helmet": {"name": "사냥꾼 모자", "slot": "helmet", "atype": "leather", "def": 1, "hp": 2, "str": 1, "lck": 1, "drop": 3},
	"leather2_helmet": {"name": "그림자 모자", "slot": "helmet", "atype": "leather", "def": 2, "hp": 4, "str": 1, "lck": 1, "drop": 2},
	"leather3_helmet": {"name": "밤추적자 모자", "slot": "helmet", "atype": "leather", "def": 3, "hp": 6, "str": 2, "lck": 2, "drop": 1},
	"mail1_helmet": {"name": "사슬 두건", "slot": "helmet", "atype": "mail", "def": 1, "hp": 4, "con": 1, "drop": 3},
	"mail2_helmet": {"name": "역전의 사슬 두건", "slot": "helmet", "atype": "mail", "def": 3, "hp": 7, "str": 1, "con": 2, "drop": 2},
	"mail3_helmet": {"name": "기사 사슬 두건", "slot": "helmet", "atype": "mail", "def": 5, "hp": 12, "str": 1, "con": 4, "drop": 1},
	"plate1_helmet": {"name": "강철 투구", "slot": "helmet", "atype": "plate", "def": 2, "hp": 5, "str": 1, "con": 2, "drop": 3},
	"plate2_helmet": {"name": "수호자 투구", "slot": "helmet", "atype": "plate", "def": 4, "hp": 10, "str": 2, "con": 3, "drop": 2},
	"plate3_helmet": {"name": "용 투구", "slot": "helmet", "atype": "plate", "def": 7, "hp": 16, "str": 3, "con": 5, "drop": 1},

	"cloth1_armor": {"name": "견습생 로브", "slot": "armor", "atype": "cloth", "def": 1, "mp": 6, "int": 2, "mnd": 2, "drop": 3},
	"cloth2_armor": {"name": "신비의 로브", "slot": "armor", "atype": "cloth", "def": 2, "mp": 12, "int": 4, "mnd": 4, "drop": 2},
	"cloth3_armor": {"name": "대마법사 로브", "slot": "armor", "atype": "cloth", "def": 3, "mp": 20, "int": 7, "mnd": 7, "drop": 1},
	"leather1_armor": {"name": "사냥꾼 가죽옷", "slot": "armor", "atype": "leather", "def": 2, "hp": 3, "str": 1, "lck": 1, "drop": 3},
	"leather2_armor": {"name": "그림자 가죽옷", "slot": "armor", "atype": "leather", "def": 3, "hp": 6, "str": 2, "lck": 2, "drop": 2},
	"leather3_armor": {"name": "밤추적자 가죽옷", "slot": "armor", "atype": "leather", "def": 5, "hp": 10, "str": 4, "lck": 4, "drop": 1},
	"mail1_armor": {"name": "사슬 갑옷", "slot": "armor", "atype": "mail", "def": 2, "hp": 6, "str": 1, "con": 2, "drop": 3},
	"mail2_armor": {"name": "역전의 사슬 갑옷", "slot": "armor", "atype": "mail", "def": 5, "hp": 12, "str": 1, "con": 4, "drop": 2},
	"mail3_armor": {"name": "기사 사슬 갑옷", "slot": "armor", "atype": "mail", "def": 8, "hp": 20, "str": 2, "con": 7, "drop": 1},
	"plate1_armor": {"name": "강철 판금", "slot": "armor", "atype": "plate", "def": 3, "hp": 8, "str": 2, "con": 3, "drop": 3},
	"plate2_armor": {"name": "수호자 판금", "slot": "armor", "atype": "plate", "def": 6, "hp": 16, "str": 3, "con": 5, "drop": 2},
	"plate3_armor": {"name": "용 판금", "slot": "armor", "atype": "plate", "def": 11, "hp": 27, "str": 5, "con": 9, "drop": 1},
	"worn_tunic": {"name": "낡은 튜닉", "slot": "armor", "atype": "leather", "def": 1, "drop": 0},
	"leather_armor": {"name": "가죽 갑옷", "slot": "armor", "atype": "leather", "def": 2, "str": 1, "lck": 1, "hp": 10, "drop": 0},
	"chain_mail": {"name": "사슬 갑옷", "slot": "armor", "atype": "mail", "def": 4, "con": 2, "hp": 15, "drop": 0},
	"rusty_mail": {"name": "녹슨 사슬 갑옷", "slot": "armor", "atype": "mail", "def": 2, "con": 1, "drop": 0},
	"novice_robe": {"name": "초보자 로브", "slot": "armor", "atype": "cloth", "mp": 5, "int": 1, "mnd": 1, "drop": 0},
	"knight_armor": {"name": "기사 갑옷", "slot": "armor", "atype": "mail", "def": 6, "hp": 30, "str": 1, "con": 3, "drop": 0},
	"guardian_plate": {"name": "수호자의 판금", "slot": "armor", "atype": "plate", "def": 9, "hp": 40, "str": 2, "con": 4, "drop": 0},

	"cloth1_pants": {"name": "견습생 바지", "slot": "pants", "atype": "cloth", "def": 1, "mp": 4, "int": 1, "mnd": 1, "drop": 3},
	"cloth2_pants": {"name": "신비의 바지", "slot": "pants", "atype": "cloth", "def": 1, "mp": 8, "int": 3, "mnd": 3, "drop": 2},
	"cloth3_pants": {"name": "대마법사 바지", "slot": "pants", "atype": "cloth", "def": 2, "mp": 14, "int": 5, "mnd": 5, "drop": 1},
	"leather1_pants": {"name": "사냥꾼 바지", "slot": "pants", "atype": "leather", "def": 1, "hp": 2, "str": 1, "lck": 1, "drop": 3},
	"leather2_pants": {"name": "그림자 바지", "slot": "pants", "atype": "leather", "def": 2, "hp": 4, "str": 2, "lck": 2, "drop": 2},
	"leather3_pants": {"name": "밤추적자 바지", "slot": "pants", "atype": "leather", "def": 4, "hp": 7, "str": 3, "lck": 3, "drop": 1},
	"mail1_pants": {"name": "사슬 각반", "slot": "pants", "atype": "mail", "def": 2, "hp": 4, "con": 1, "drop": 3},
	"mail2_pants": {"name": "역전의 사슬 각반", "slot": "pants", "atype": "mail", "def": 3, "hp": 8, "str": 1, "con": 3, "drop": 2},
	"mail3_pants": {"name": "기사 사슬 각반", "slot": "pants", "atype": "mail", "def": 6, "hp": 14, "str": 1, "con": 5, "drop": 1},
	"plate1_pants": {"name": "강철 다리 갑옷", "slot": "pants", "atype": "plate", "def": 2, "hp": 6, "str": 1, "con": 2, "drop": 3},
	"plate2_pants": {"name": "수호자 다리 갑옷", "slot": "pants", "atype": "plate", "def": 4, "hp": 11, "str": 2, "con": 4, "drop": 2},
	"plate3_pants": {"name": "용 다리 갑옷", "slot": "pants", "atype": "plate", "def": 8, "hp": 19, "str": 4, "con": 6, "drop": 1},

	"cloth1_gloves": {"name": "견습생 장갑", "slot": "gloves", "atype": "cloth", "mp": 3, "int": 1, "mnd": 1, "drop": 3},
	"cloth2_gloves": {"name": "신비의 장갑", "slot": "gloves", "atype": "cloth", "def": 1, "mp": 5, "int": 2, "mnd": 2, "drop": 2},
	"cloth3_gloves": {"name": "대마법사 장갑", "slot": "gloves", "atype": "cloth", "def": 1, "mp": 9, "int": 3, "mnd": 3, "drop": 1},
	"leather1_gloves": {"name": "사냥꾼 장갑", "slot": "gloves", "atype": "leather", "def": 1, "hp": 1, "str": 1, "lck": 1, "drop": 3},
	"leather2_gloves": {"name": "그림자 장갑", "slot": "gloves", "atype": "leather", "def": 1, "hp": 3, "str": 1, "lck": 1, "drop": 2},
	"leather3_gloves": {"name": "밤추적자 장갑", "slot": "gloves", "atype": "leather", "def": 2, "hp": 5, "str": 2, "lck": 2, "drop": 1},
	"mail1_gloves": {"name": "사슬 건틀릿", "slot": "gloves", "atype": "mail", "def": 1, "hp": 3, "con": 1, "drop": 3},
	"mail2_gloves": {"name": "역전의 사슬 건틀릿", "slot": "gloves", "atype": "mail", "def": 2, "hp": 5, "str": 1, "con": 2, "drop": 2},
	"mail3_gloves": {"name": "기사 사슬 건틀릿", "slot": "gloves", "atype": "mail", "def": 4, "hp": 9, "str": 1, "con": 3, "drop": 1},
	"plate1_gloves": {"name": "강철 건틀릿", "slot": "gloves", "atype": "plate", "def": 1, "hp": 4, "str": 1, "con": 1, "drop": 3},
	"plate2_gloves": {"name": "수호자 건틀릿", "slot": "gloves", "atype": "plate", "def": 3, "hp": 7, "str": 1, "con": 2, "drop": 2},
	"plate3_gloves": {"name": "용 건틀릿", "slot": "gloves", "atype": "plate", "def": 5, "hp": 12, "str": 2, "con": 4, "drop": 1},

	"cloth1_boots": {"name": "견습생 신발", "slot": "boots", "atype": "cloth", "mp": 3, "int": 1, "mnd": 1, "drop": 3},
	"cloth2_boots": {"name": "신비의 신발", "slot": "boots", "atype": "cloth", "def": 1, "mp": 5, "int": 2, "mnd": 2, "drop": 2},
	"cloth3_boots": {"name": "대마법사 신발", "slot": "boots", "atype": "cloth", "def": 1, "mp": 9, "int": 3, "mnd": 3, "drop": 1},
	"leather1_boots": {"name": "사냥꾼 장화", "slot": "boots", "atype": "leather", "def": 1, "hp": 1, "str": 1, "lck": 1, "drop": 3},
	"leather2_boots": {"name": "그림자 장화", "slot": "boots", "atype": "leather", "def": 1, "hp": 3, "str": 1, "lck": 1, "drop": 2},
	"leather3_boots": {"name": "밤추적자 장화", "slot": "boots", "atype": "leather", "def": 2, "hp": 5, "str": 2, "lck": 2, "drop": 1},
	"mail1_boots": {"name": "사슬 장화", "slot": "boots", "atype": "mail", "def": 1, "hp": 3, "con": 1, "drop": 3},
	"mail2_boots": {"name": "역전의 사슬 장화", "slot": "boots", "atype": "mail", "def": 2, "hp": 5, "str": 1, "con": 2, "drop": 2},
	"mail3_boots": {"name": "기사 사슬 장화", "slot": "boots", "atype": "mail", "def": 4, "hp": 9, "str": 1, "con": 3, "drop": 1},
	"plate1_boots": {"name": "강철 철제화", "slot": "boots", "atype": "plate", "def": 1, "hp": 4, "str": 1, "con": 1, "drop": 3},
	"plate2_boots": {"name": "수호자 철제화", "slot": "boots", "atype": "plate", "def": 3, "hp": 7, "str": 1, "con": 2, "drop": 2},
	"plate3_boots": {"name": "용 철제화", "slot": "boots", "atype": "plate", "def": 5, "hp": 12, "str": 2, "con": 4, "drop": 1},

	"power_band": {"name": "힘의 팔찌", "slot": "ring", "str": 3, "drop": 7},
	"iron_ring": {"name": "철 반지", "slot": "ring", "def": 1, "con": 2, "drop": 6},
	"mana_ring": {"name": "마나 반지", "slot": "ring", "mp": 15, "int": 2, "drop": 0},
	"clock_gear": {"name": "시계 톱니", "slot": "ring", "atk": 2, "mp": 10, "str": 2, "drop": 0},
	"scholar_ring": {"name": "학자의 반지", "slot": "ring", "mp": 20, "int": 4, "drop": 0},
	"ruby_ring": {"name": "루비 반지", "slot": "ring", "hp": 10, "str": 2, "drop": 3},
	"mind_ring": {"name": "정신의 반지", "slot": "ring", "mnd": 3, "drop": 4},
	"lightning_orb": {"name": "번개 구슬", "slot": "ring", "int": 2, "mp": 10, "ranged": "lightning_ball", "drop": 2},
	"flame_orb": {"name": "화염 구슬", "slot": "ring", "str": 2, "mp": 10, "ranged": "fireball", "drop": 2},
	"frost_orb": {"name": "서리 구슬", "slot": "ring", "mnd": 2, "mp": 10, "ranged": "frost_shard", "drop": 2},

	"lucky_charm": {"name": "행운의 부적", "slot": "earring", "lck": 6, "drop": 8},
	"vital_pendant": {"name": "생명의 펜던트", "slot": "earring", "hp": 25, "con": 1, "drop": 8},
	"silver_earring": {"name": "은 귀걸이", "slot": "earring", "mp": 8, "int": 1, "mnd": 2, "drop": 6},
	"ruby_earring": {"name": "루비 귀걸이", "slot": "earring", "hp": 10, "str": 1, "drop": 3},
	"grave_charm": {"name": "무덤 부적", "slot": "earring", "hp": 30, "mnd": 2, "lck": 2, "drop": 0},
	"phoenix_charm": {"name": "불사조 부적", "slot": "earring", "hp": 40, "con": 2, "lck": 4, "drop": 0},

	# 구역 한정 상품: 그 구역 휴식처 상인만 판다 (shop_zone = 구역 번호). drop 0 이라 적에게서는 나오지 않는다
	# 1 성 입구
	"gatekeeper_sword": {"name": "문지기의 검", "slot": "weapon", "wtype": "sword", "atk": 6, "con": 2, "drop": 0, "shop_zone": 1},
	"watchman_helm": {"name": "파수꾼 투구", "slot": "helmet", "atype": "mail", "def": 2, "hp": 8, "con": 1, "drop": 0, "shop_zone": 1},
	"lantern_charm": {"name": "등불 부적", "slot": "earring", "hp": 10, "mnd": 1, "lck": 3, "drop": 0, "shop_zone": 1, "light": 1},
	# 2 대연회장
	"feast_knife": {"name": "연회 나이프", "slot": "weapon", "wtype": "dagger", "atk": 7, "str": 1, "lck": 3, "drop": 0, "shop_zone": 2, "status": "burn"},
	"ballroom_robe": {"name": "무도회 로브", "slot": "armor", "atype": "cloth", "def": 1, "mp": 12, "int": 3, "mnd": 2, "drop": 0, "shop_zone": 2},
	"waltz_ring": {"name": "왈츠 반지", "slot": "ring", "mp": 5, "str": 1, "lck": 4, "drop": 0, "shop_zone": 2},
	# 3 지하 묘지
	"grave_shovel": {"name": "무덤 삽", "slot": "weapon", "wtype": "mace", "atk": 10, "str": 1, "con": 2, "drop": 0, "shop_zone": 3, "status": "poison"},
	"bone_mail": {"name": "뼈 갑옷", "slot": "armor", "atype": "mail", "def": 5, "hp": 15, "con": 2, "mnd": 1, "drop": 0, "shop_zone": 3},
	"ghostlight_wand": {"name": "도깨비불 완드", "slot": "weapon", "wtype": "wand", "mag": 9, "mp": 10, "int": 3, "drop": 0, "shop_zone": 3, "status": "freeze"},
	# "holy": true = 이 장비를 끼면 근접·원거리(K) 공격이 성스러움 약점에 들어간다 (_attack_tags / Wave.tags, 2026-12-16)
	"saint_rosary": {"name": "성자의 묵주", "slot": "ring", "hp": 10, "mnd": 3, "drop": 0, "shop_zone": 3, "holy": true},
	"old_lantern": {"name": "낡은 등불", "slot": "earring", "hp": 10, "mnd": 2, "lck": 2, "drop": 0, "shop_zone": 3, "light": 2},   # 어두운 방 불빛 반경 2단계
	# 4 시계탑 (지하 수로도 4구역)
	"clockwork_axe": {"name": "태엽 도끼", "slot": "weapon", "wtype": "axe", "atk": 12, "str": 2, "con": 1, "drop": 0, "shop_zone": 4},
	"pendulum_shield": {"name": "진자 방패", "slot": "shield", "def": 7, "hp": 10, "con": 2, "drop": 0, "shop_zone": 4},
	"chrono_earring": {"name": "시간의 귀걸이", "slot": "earring", "mp": 10, "int": 2, "lck": 4, "drop": 0, "shop_zone": 4},
	# 5 대도서관
	"sage_staff": {"name": "현자의 지팡이", "slot": "weapon", "wtype": "staff", "mag": 15, "mp": 25, "int": 5, "mnd": 2, "drop": 0, "hands": 2, "shop_zone": 5},
	"scholar_cowl": {"name": "학자의 두건", "slot": "helmet", "atype": "cloth", "def": 2, "mp": 15, "int": 3, "mnd": 3, "drop": 0, "shop_zone": 5},
	"ink_dagger": {"name": "먹물 단검", "slot": "weapon", "wtype": "dagger", "atk": 11, "str": 2, "lck": 4, "drop": 0, "shop_zone": 5, "status": "poison"},
	# 6 감옥 (버려진 병영도 6구역)
	"jailer_flail": {"name": "간수의 도리깨", "slot": "weapon", "wtype": "mace", "atk": 16, "str": 3, "con": 2, "drop": 0, "shop_zone": 6},
	"shackle_gauntlets": {"name": "족쇄 건틀릿", "slot": "gloves", "atype": "plate", "def": 5, "hp": 12, "str": 2, "con": 3, "drop": 0, "shop_zone": 6},
	"iron_maiden_ring": {"name": "철의 처녀 반지", "slot": "ring", "def": 3, "hp": 15, "con": 4, "drop": 0, "shop_zone": 6},
	# 7 성벽
	"rampart_greatsword": {"name": "성벽의 대검", "slot": "weapon", "wtype": "greatsword", "atk": 24, "str": 4, "con": 2, "drop": 0, "hands": 2, "shop_zone": 7},
	"stormguard_boots": {"name": "폭풍 수호 장화", "slot": "boots", "atype": "mail", "def": 5, "hp": 12, "con": 2, "lck": 3, "drop": 0, "shop_zone": 7},
	"storm_orb": {"name": "폭풍 구슬", "slot": "ring", "int": 3, "mnd": 2, "mp": 15, "ranged": "lightning_ball", "drop": 0, "shop_zone": 7},
	# 8 옥좌로 가는 길
	"crown_scepter": {"name": "왕관 홀", "slot": "weapon", "wtype": "wand", "mag": 18, "mp": 15, "int": 5, "mnd": 3, "drop": 0, "shop_zone": 8},
	"usurper_plate": {"name": "찬탈자의 판금", "slot": "armor", "atype": "plate", "def": 11, "hp": 45, "str": 2, "con": 5, "drop": 0, "shop_zone": 8},
	"kings_signet": {"name": "왕의 인장 반지", "slot": "ring", "hp": 15, "mp": 10, "str": 3, "int": 3, "lck": 3, "drop": 0, "shop_zone": 8},
	# 후반 전리품: zone_min 구역부터만 적에게서 떨어진다 (상점에서는 팔지 않는다). 기존 3단계보다 한 단계 위
	# 6구역부터: 4단계 방어구 (재질 4 x 부위 5)
	"cloth4_helmet": {"name": "공허직 두건", "slot": "helmet", "atype": "cloth", "def": 3, "mp": 17, "int": 6, "mnd": 6, "drop": 2, "zone_min": 6},
	"leather4_helmet": {"name": "황혼사냥꾼 모자", "slot": "helmet", "atype": "leather", "def": 4, "hp": 9, "str": 3, "lck": 3, "drop": 2, "zone_min": 6},
	"mail4_helmet": {"name": "망령수호 사슬 두건", "slot": "helmet", "atype": "mail", "def": 7, "hp": 17, "str": 2, "con": 6, "drop": 2, "zone_min": 6},
	"plate4_helmet": {"name": "심연 투구", "slot": "helmet", "atype": "plate", "def": 10, "hp": 23, "str": 4, "con": 7, "drop": 2, "zone_min": 6},
	"cloth4_armor": {"name": "공허직 로브", "slot": "armor", "atype": "cloth", "def": 4, "mp": 29, "int": 10, "mnd": 10, "drop": 2, "zone_min": 6},
	"leather4_armor": {"name": "황혼사냥꾼 가죽옷", "slot": "armor", "atype": "leather", "def": 7, "hp": 14, "str": 6, "lck": 6, "drop": 2, "zone_min": 6},
	"mail4_armor": {"name": "망령수호 사슬 갑옷", "slot": "armor", "atype": "mail", "def": 12, "hp": 29, "str": 3, "con": 10, "drop": 2, "zone_min": 6},
	"plate4_armor": {"name": "심연 판금", "slot": "armor", "atype": "plate", "def": 16, "hp": 39, "str": 7, "con": 13, "drop": 2, "zone_min": 6},
	"cloth4_pants": {"name": "공허직 바지", "slot": "pants", "atype": "cloth", "def": 3, "mp": 20, "int": 7, "mnd": 7, "drop": 2, "zone_min": 6},
	"leather4_pants": {"name": "황혼사냥꾼 바지", "slot": "pants", "atype": "leather", "def": 6, "hp": 10, "str": 4, "lck": 4, "drop": 2, "zone_min": 6},
	"mail4_pants": {"name": "망령수호 사슬 각반", "slot": "pants", "atype": "mail", "def": 9, "hp": 20, "str": 2, "con": 7, "drop": 2, "zone_min": 6},
	"plate4_pants": {"name": "심연 다리 갑옷", "slot": "pants", "atype": "plate", "def": 12, "hp": 28, "str": 6, "con": 9, "drop": 2, "zone_min": 6},
	"cloth4_gloves": {"name": "공허직 장갑", "slot": "gloves", "atype": "cloth", "def": 2, "mp": 13, "int": 4, "mnd": 4, "drop": 2, "zone_min": 6},
	"leather4_gloves": {"name": "황혼사냥꾼 장갑", "slot": "gloves", "atype": "leather", "def": 3, "hp": 7, "str": 3, "lck": 3, "drop": 2, "zone_min": 6},
	"mail4_gloves": {"name": "망령수호 건틀릿", "slot": "gloves", "atype": "mail", "def": 6, "hp": 13, "str": 2, "con": 4, "drop": 2, "zone_min": 6},
	"plate4_gloves": {"name": "심연 건틀릿", "slot": "gloves", "atype": "plate", "def": 7, "hp": 17, "str": 3, "con": 6, "drop": 2, "zone_min": 6},
	"cloth4_boots": {"name": "공허직 신발", "slot": "boots", "atype": "cloth", "def": 2, "mp": 13, "int": 4, "mnd": 4, "drop": 2, "zone_min": 6},
	"leather4_boots": {"name": "황혼사냥꾼 장화", "slot": "boots", "atype": "leather", "def": 3, "hp": 7, "str": 3, "lck": 3, "drop": 2, "zone_min": 6},
	"mail4_boots": {"name": "망령수호 장화", "slot": "boots", "atype": "mail", "def": 6, "hp": 13, "str": 2, "con": 4, "drop": 2, "zone_min": 6},
	"plate4_boots": {"name": "심연 철제화", "slot": "boots", "atype": "plate", "def": 7, "hp": 17, "str": 3, "con": 6, "drop": 2, "zone_min": 6},
	# 7구역부터: 4단계 무기와 방패
	"abyssal_saber": {"name": "심연의 군도", "slot": "weapon", "wtype": "sword", "atk": 23, "str": 4, "con": 1, "drop": 2, "zone_min": 7},
	"nightfall_greatsword": {"name": "해질녘 대검", "slot": "weapon", "wtype": "greatsword", "atk": 31, "str": 6, "drop": 2, "hands": 2, "zone_min": 7},
	"executioner_axe": {"name": "처형인의 도끼", "slot": "weapon", "wtype": "axe", "atk": 27, "str": 6, "con": 1, "drop": 2, "hands": 2, "zone_min": 7},
	"abyssal_flail": {"name": "심연의 도리깨", "slot": "weapon", "wtype": "mace", "atk": 20, "str": 3, "con": 4, "drop": 2, "zone_min": 7},
	"nightfang": {"name": "밤송곳니", "slot": "weapon", "wtype": "dagger", "atk": 17, "str": 3, "lck": 6, "drop": 2, "zone_min": 7, "status": "poison"},
	"void_staff": {"name": "공허의 지팡이", "slot": "weapon", "wtype": "staff", "mag": 22, "mp": 35, "int": 8, "mnd": 3, "drop": 2, "hands": 2, "zone_min": 7},
	"lich_wand": {"name": "리치 완드", "slot": "weapon", "wtype": "wand", "mag": 17, "mp": 12, "int": 6, "mnd": 3, "drop": 2, "zone_min": 7, "status": "freeze"},
	"abyssal_shield": {"name": "심연의 방패", "slot": "shield", "def": 12, "hp": 22, "con": 4, "drop": 2, "zone_min": 7},
	"blood_moon_ring": {"name": "핏빛 달 반지", "slot": "ring", "hp": 25, "str": 6, "lck": 3, "drop": 2, "zone_min": 7},
	"abyss_ring": {"name": "심연의 반지", "slot": "ring", "mp": 30, "int": 6, "mnd": 3, "drop": 2, "zone_min": 7},
	# 8구역부터: 전설 장비 (드물게 떨어진다, 주황색 등급)
	"sunbreaker": {"name": "태양 파괴자", "slot": "weapon", "wtype": "sword", "atk": 29, "str": 5, "con": 2, "drop": 1, "zone_min": 8, "status": "burn"},
	"titan_cleaver": {"name": "타이탄 클리버", "slot": "weapon", "wtype": "greatsword", "atk": 38, "str": 8, "con": 2, "drop": 1, "hands": 2, "zone_min": 8, "status": "burn"},
	"judgement_hammer": {"name": "심판의 망치", "slot": "weapon", "wtype": "mace", "atk": 33, "str": 5, "con": 5, "drop": 1, "hands": 2, "zone_min": 8},
	"eclipse_fang": {"name": "일식의 송곳니", "slot": "weapon", "wtype": "dagger", "atk": 22, "str": 4, "lck": 9, "drop": 1, "zone_min": 8, "status": "poison"},
	"starfall_staff": {"name": "유성우 지팡이", "slot": "weapon", "wtype": "staff", "mag": 28, "mp": 45, "int": 11, "mnd": 4, "drop": 1, "hands": 2, "zone_min": 8, "status": "burn"},
	"eclipse_aegis": {"name": "일식의 방패", "slot": "shield", "def": 15, "hp": 30, "con": 5, "mnd": 2, "drop": 1, "zone_min": 8},
	"eclipse_earring": {"name": "일식의 귀걸이", "slot": "earring", "hp": 50, "con": 3, "lck": 5, "drop": 1, "zone_min": 8},
	"starlight_earring": {"name": "별빛 귀걸이", "slot": "earring", "mp": 25, "int": 3, "mnd": 4, "lck": 3, "drop": 1, "zone_min": 8},
	"sunstone_lantern": {"name": "태양석 등불", "slot": "earring", "hp": 20, "int": 2, "mnd": 4, "lck": 4, "drop": 1, "zone_min": 6, "light": 3},   # 어두운 방 불빛 반경 3단계 (6구역부터 떨어짐)
	# 숨은 유물(2026-12-26, 사용자 "상자에서 얻는 건 진짜 희귀한 고유 아이템"): 숨은 상자(T)에서만 하나씩 나온다. drop 0 · 상점 X
	# "relic": true = 청록 금빛 등급(rarity_color)과 설명 칸 "숨은 유물" 줄. 능력치는 그 구역 장비의 약 1.25배 + 특수(상태 이상·성스러움·등불·원거리)
	"relic_wanderer_boots": {"name": "방랑 기사의 장화", "slot": "boots", "atype": "leather", "def": 1, "hp": 4, "str": 2, "lck": 2, "drop": 0, "relic": true},
	"relic_oath_ring": {"name": "첫 맹세의 반지", "slot": "ring", "hp": 10, "str": 2, "int": 2, "lck": 2, "drop": 0, "holy": true, "relic": true},
	"relic_dawn_buckler": {"name": "새벽 순찰대 방패", "slot": "shield", "def": 4, "hp": 9, "con": 2, "drop": 0, "relic": true},
	"relic_heartwood_charm": {"name": "심장나무 부적", "slot": "earring", "hp": 10, "str": 2, "int": 2, "lck": 2, "drop": 0, "relic": true},
	"relic_feastbreaker": {"name": "연회 파괴자", "slot": "weapon", "wtype": "greatsword", "atk": 18, "str": 2, "con": 1, "hands": 2, "drop": 0, "status": "burn", "relic": true},
	"relic_carver_axe": {"name": "왕실 고기 칼잡이의 도끼", "slot": "weapon", "wtype": "axe", "atk": 15, "str": 2, "con": 1, "drop": 0, "status": "poison", "relic": true},
	"relic_moonlit_earring": {"name": "달빛 무도회 귀걸이", "slot": "earring", "hp": 14, "str": 2, "int": 2, "lck": 2, "drop": 0, "relic": true},
	"relic_gravelight": {"name": "묘지기의 촛불", "slot": "earring", "hp": 18, "mnd": 3, "lck": 3, "drop": 0, "light": 2, "relic": true},
	"relic_ossuary_staff": {"name": "납골당 지팡이", "slot": "weapon", "wtype": "staff", "mag": 20, "mp": 25, "int": 3, "mnd": 2, "hands": 2, "drop": 0, "status": "freeze", "relic": true},
	"relic_bonewhisper": {"name": "뼈속삭임 단검", "slot": "weapon", "wtype": "dagger", "atk": 13, "str": 3, "lck": 4, "drop": 0, "status": "poison", "relic": true},
	"relic_pendulum_star": {"name": "진자 철퇴", "slot": "weapon", "wtype": "mace", "atk": 21, "str": 4, "con": 2, "drop": 0, "relic": true},
	"relic_gearwalker": {"name": "톱니걸음 장화", "slot": "boots", "atype": "mail", "def": 5, "hp": 12, "str": 3, "con": 4, "drop": 0, "relic": true},
	"relic_errata_wand": {"name": "금서 정오표 완드", "slot": "weapon", "wtype": "wand", "mag": 20, "mp": 21, "int": 5, "mnd": 2, "drop": 0, "status": "freeze", "relic": true},
	"relic_unwritten_staff": {"name": "쓰이지 않은 장의 지팡이", "slot": "weapon", "wtype": "staff", "mag": 29, "mp": 36, "int": 5, "mnd": 2, "hands": 2, "drop": 0, "ranged": "frost_shard", "relic": true},
	"relic_marginalia": {"name": "여백의 반지", "slot": "ring", "mp": 28, "int": 5, "mnd": 3, "drop": 0, "ranged": "lightning_ball", "relic": true},
	"relic_lockpick": {"name": "탈옥수의 송곳", "slot": "weapon", "wtype": "dagger", "atk": 21, "str": 5, "lck": 6, "drop": 0, "status": "poison", "relic": true},
	"relic_warden_visor": {"name": "간수장의 면갑", "slot": "helmet", "atype": "plate", "def": 10, "hp": 25, "str": 5, "con": 6, "drop": 0, "relic": true},
	"relic_stormrider": {"name": "폭풍 기수의 검", "slot": "weapon", "wtype": "sword", "atk": 30, "str": 6, "con": 3, "drop": 0, "status": "freeze", "relic": true},
	"relic_ashen_urn": {"name": "잿빛 유골함 반지", "slot": "ring", "mp": 36, "int": 7, "mnd": 4, "drop": 0, "ranged": "fireball", "relic": true},
	"relic_belltower": {"name": "종지기의 반지", "slot": "ring", "hp": 34, "str": 5, "int": 5, "lck": 6, "drop": 0, "holy": true, "relic": true},
	"relic_herald_helm": {"name": "전령의 투구", "slot": "helmet", "atype": "mail", "def": 3, "hp": 9, "str": 2, "con": 3, "drop": 0, "relic": true},
	"relic_dancer_gloves": {"name": "가면무도회 장갑", "slot": "gloves", "atype": "cloth", "def": 1, "mp": 7, "int": 2, "mnd": 2, "drop": 0, "relic": true},
	"relic_sexton_axe": {"name": "무덤지기의 도끼", "slot": "weapon", "wtype": "axe", "atk": 19, "str": 3, "con": 2, "drop": 0, "holy": true, "relic": true},
	"relic_crypt_greaves": {"name": "지하묘지 정강이받이", "slot": "pants", "atype": "mail", "def": 6, "hp": 16, "str": 4, "con": 4, "drop": 0, "relic": true},
	"relic_tick_blade": {"name": "초침 검", "slot": "weapon", "wtype": "sword", "atk": 20, "str": 4, "con": 2, "drop": 0, "status": "burn", "relic": true},
	"relic_oilcap": {"name": "기름때 정비공 모자", "slot": "helmet", "atype": "leather", "def": 4, "hp": 11, "str": 4, "lck": 4, "drop": 0, "relic": true},
	"relic_palimpsest": {"name": "거듭 쓴 양피지 로브", "slot": "armor", "atype": "cloth", "def": 5, "mp": 33, "int": 9, "mnd": 9, "drop": 0, "relic": true},
	"relic_inkstained": {"name": "먹물 밴 사서 바지", "slot": "pants", "atype": "cloth", "def": 4, "mp": 25, "int": 7, "mnd": 7, "drop": 0, "relic": true},
	"relic_escape_coat": {"name": "탈주자의 외투", "slot": "armor", "atype": "leather", "def": 10, "hp": 28, "str": 8, "lck": 8, "drop": 0, "light": 2, "relic": true},
	"relic_silent_steps": {"name": "소리 없는 걸음", "slot": "boots", "atype": "cloth", "def": 3, "mp": 17, "int": 5, "mnd": 5, "drop": 0, "relic": true},
	"relic_rampart_aegis": {"name": "무너진 성벽의 방패", "slot": "shield", "def": 16, "hp": 33, "con": 5, "drop": 0, "holy": true, "relic": true},
	"relic_gale_wand": {"name": "돌풍 완드", "slot": "weapon", "wtype": "wand", "mag": 25, "mp": 27, "int": 7, "mnd": 3, "drop": 0, "ranged": "lightning_ball", "relic": true},
	"relic_eel_knife": {"name": "장어잡이 칼", "slot": "weapon", "wtype": "dagger", "atk": 15, "str": 4, "lck": 5, "drop": 0, "status": "freeze", "relic": true},
	"relic_diver_hood": {"name": "잠수부 두건", "slot": "helmet", "atype": "leather", "def": 4, "hp": 11, "str": 4, "lck": 4, "drop": 0, "relic": true},
	"relic_drowned_hands": {"name": "물에 잠긴 성가대 장갑", "slot": "gloves", "atype": "mail", "def": 5, "hp": 12, "str": 3, "con": 4, "drop": 0, "holy": true, "relic": true},
	"relic_sluice_boots": {"name": "수문지기 장화", "slot": "boots", "atype": "plate", "def": 6, "hp": 15, "str": 3, "con": 4, "drop": 0, "light": 2, "relic": true},
	"relic_deserter": {"name": "탈영병의 바지", "slot": "pants", "atype": "leather", "def": 7, "hp": 21, "str": 6, "lck": 6, "drop": 0, "relic": true},
	"relic_quartermaster": {"name": "보급관의 망토", "slot": "armor", "atype": "cloth", "def": 6, "mp": 38, "int": 10, "mnd": 10, "drop": 0, "relic": true},
	"relic_powder_helm": {"name": "화약고 투구", "slot": "helmet", "atype": "plate", "def": 10, "hp": 25, "str": 5, "con": 6, "drop": 0, "light": 2, "relic": true},
	"relic_harpy_quill": {"name": "하피 깃 단검", "slot": "weapon", "wtype": "dagger", "atk": 23, "str": 6, "lck": 7, "drop": 0, "status": "burn", "relic": true},
	"relic_eye_of_storm": {"name": "폭풍의 눈", "slot": "ring", "mp": 36, "int": 7, "mnd": 4, "drop": 0, "ranged": "lightning_ball", "relic": true},
	# 몬스터 고유 전리품: 그 몬스터(enemy.gd KINDS 이름 = "monster")를 쓰러뜨렸을 때만 가끔 떨어진다 (main _on_enemy_unique_drop)
	# drop 0 이라 다른 적·상점에서는 나오지 않는다. 능력치는 그 몬스터가 나오는 구역의 상점 장비 정도
	"gate_badge": {"name": "문지기 휘장", "slot": "earring", "hp": 12, "con": 2, "drop": 0, "monster": "grunt"},
	"fletcher_gloves": {"name": "화살장이 장갑", "slot": "gloves", "atype": "leather", "def": 1, "hp": 3, "str": 1, "lck": 3, "drop": 0, "monster": "archer"},
	"raider_saber": {"name": "약탈자의 군도", "slot": "weapon", "wtype": "sword", "atk": 8, "str": 1, "lck": 2, "drop": 0, "monster": "soldier"},
	"thief_hood": {"name": "도적의 두건", "slot": "helmet", "atype": "leather", "def": 2, "hp": 4, "lck": 5, "drop": 0, "monster": "thief"},
	"bloody_stiletto": {"name": "피 묻은 스틸레토", "slot": "weapon", "wtype": "dagger", "atk": 9, "str": 1, "lck": 3, "drop": 0, "monster": "knifer", "status": "poison"},
	"bone_buckler": {"name": "뼈 버클러", "slot": "shield", "def": 5, "hp": 8, "con": 2, "drop": 0, "monster": "skeleton"},
	"ghoul_claws": {"name": "구울 발톱", "slot": "gloves", "atype": "leather", "def": 2, "hp": 4, "str": 3, "drop": 0, "monster": "ghoul"},
	"femur_club": {"name": "넓적다리뼈 곤봉", "slot": "weapon", "wtype": "mace", "atk": 11, "str": 2, "con": 1, "drop": 0, "monster": "bonethrower"},
	"cog_ring": {"name": "톱니 반지", "slot": "ring", "mp": 5, "str": 3, "con": 2, "drop": 0, "monster": "automaton"},
	"sentinel_plate": {"name": "파수 기계 판금", "slot": "armor", "atype": "plate", "def": 7, "hp": 18, "str": 1, "con": 4, "drop": 0, "monster": "sentinel"},
	"turret_lens": {"name": "포탑 렌즈", "slot": "earring", "mp": 10, "int": 2, "lck": 4, "drop": 0, "monster": "turret"},
	"runed_saber": {"name": "룬 새긴 군도", "slot": "weapon", "wtype": "sword", "atk": 13, "mag": 6, "mp": 10, "int": 2, "drop": 0, "monster": "spellblade"},
	"acolyte_cowl": {"name": "수도승 두건", "slot": "helmet", "atype": "cloth", "def": 2, "mp": 14, "int": 3, "mnd": 4, "drop": 0, "monster": "acolyte"},
	"grimoire_wand": {"name": "마도서 완드", "slot": "weapon", "wtype": "wand", "mag": 13, "mp": 12, "int": 4, "mnd": 1, "drop": 0, "monster": "mage", "status": "freeze"},
	"warden_shield": {"name": "간수장의 방패", "slot": "shield", "def": 9, "hp": 18, "con": 4, "drop": 0, "monster": "guard"},
	"broken_shackle": {"name": "부서진 족쇄", "slot": "ring", "hp": 10, "str": 4, "lck": 3, "drop": 0, "monster": "prisoner"},
	"marksman_boots": {"name": "명사수 장화", "slot": "boots", "atype": "leather", "def": 3, "hp": 6, "str": 2, "lck": 3, "drop": 0, "monster": "crossbow"},
	"gargoyle_hide": {"name": "가고일 가죽", "slot": "armor", "atype": "mail", "def": 10, "hp": 25, "str": 2, "con": 6, "drop": 0, "monster": "gargoyle"},
	"imp_horn": {"name": "임프 뿔", "slot": "earring", "hp": 15, "str": 2, "int": 2, "lck": 4, "drop": 0, "monster": "imp"},
	"drakefire_orb": {"name": "용불 구슬", "slot": "ring", "mp": 15, "str": 3, "int": 2, "ranged": "fireball", "drop": 0, "monster": "firedrake"},
	"shade_shroud": {"name": "그림자 수의", "slot": "armor", "atype": "cloth", "def": 4, "mp": 26, "int": 9, "mnd": 9, "drop": 0, "monster": "shade"},
	"bulwark_shield": {"name": "방벽 방패", "slot": "shield", "def": 10, "hp": 20, "con": 4, "drop": 0, "monster": "shieldbearer"},
	"batwing_boots": {"name": "박쥐날개 장화", "slot": "boots", "atype": "leather", "def": 2, "hp": 5, "str": 2, "lck": 4, "drop": 0, "monster": "bat"},
	"spectral_veil": {"name": "원령의 면사포", "slot": "helmet", "atype": "cloth", "def": 2, "mp": 14, "int": 4, "mnd": 5, "drop": 0, "monster": "specter"},
	"dread_greatsword": {"name": "공포의 대검", "slot": "weapon", "wtype": "greatsword", "atk": 24, "str": 5, "con": 2, "drop": 0, "hands": 2, "monster": "dread_knight", "status": "burn"},
	"harpy_talons": {"name": "하피 발톱", "slot": "gloves", "atype": "leather", "def": 5, "hp": 10, "str": 3, "lck": 5, "drop": 0, "monster": "harpy"},
	# 폭풍의 여왕(7구역 곁가지 보스 tempest)이 떨어뜨리는 귀걸이. drop 0 이라 다른 데서는 나오지 않는다
	# 금서의 묘지기(5구역 곁가지 보스 undertaker)가 떨어뜨리는 귀걸이. drop 0
	"undertaker_bell": {"name": "묘지기의 종", "slot": "earring", "hp": 30, "mp": 30, "int": 3, "mnd": 4, "con": 2, "drop": 0},
	"tempest_plume": {"name": "폭풍의 깃털", "slot": "earring", "hp": 30, "mp": 20, "str": 3, "int": 3, "lck": 6, "drop": 0},
	# 혼돈의 목소리(숨겨진 진보스 chaos)가 떨어뜨리는 전설 반지. zone_min 8 은 주황 등급 표시용, drop 0 이라 다른 데서는 나오지 않는다
	"chaos_heart": {"name": "혼돈의 심장", "slot": "ring", "hp": 45, "mp": 30, "str": 5, "con": 3, "int": 5, "mnd": 3, "lck": 6, "drop": 0, "zone_min": 8},
}

# 몬스터 고유 전리품 설명에 쓰는 몬스터 이름 (enemy.gd KINDS 키)
const MONSTER_NAMES := {"grunt": "성문 병사", "archer": "궁수", "soldier": "암행 병사", "thief": "도적", "knifer": "단검쟁이",
	"skeleton": "해골 검사", "ghoul": "구울", "bonethrower": "뼈 투척자", "automaton": "톱니 자동인형", "sentinel": "큰 파수꾼",
	"turret": "포탑", "spellblade": "마검사", "acolyte": "신도", "mage": "마법사", "guard": "간수", "prisoner": "죄수",
	"crossbow": "석궁병", "gargoyle": "가고일", "imp": "임프", "firedrake": "화룡", "shade": "그림자 유령",
	"shieldbearer": "방패병", "bat": "박쥐", "specter": "원령", "dread_knight": "흑기사", "harpy": "하피"}
# 고유 전리품 확률 (일반 / 정예). 행운이 높으면 조금 더
const UNIQUE_DROP_CHANCE := 0.03
const UNIQUE_DROP_ELITE := 0.25

# 장비 칸 (착용 위치). 반지와 귀걸이는 두 칸씩.
const EQUIP_KEYS := ["helmet", "armor", "pants", "gloves", "boots", "ear1", "ear2", "ring1", "ring2", "weapon", "shield"]
const EQUIP_LABELS := {"helmet": "헬멧", "armor": "상의", "pants": "하의", "gloves": "장갑", "boots": "신발",
	"ear1": "귀걸이", "ear2": "귀걸이", "ring1": "반지", "ring2": "반지", "weapon": "무기", "shield": "방패"}
const SLOT_KEYS := {"weapon": ["weapon"], "shield": ["shield"], "helmet": ["helmet"], "armor": ["armor"],
	"pants": ["pants"], "gloves": ["gloves"], "boots": ["boots"], "ring": ["ring1", "ring2"], "earring": ["ear1", "ear2"]}
const SLOT_LABELS := {"weapon": "무기", "shield": "방패", "helmet": "헬멧", "armor": "상의", "pants": "하의",
	"gloves": "장갑", "boots": "신발", "ring": "반지", "earring": "귀걸이"}
const WTYPE_LABELS := {"sword": "검", "greatsword": "대검", "axe": "도끼", "mace": "둔기", "dagger": "단검", "staff": "지팡이", "wand": "완드"}
# 무기 종류별 공격 성질. 캐릭터의 공격 데이터(CHARS 의 basic/skills)는 그 캐릭터가 처음 든 무기 종류(start weapon) 기준이고,
# 다른 종류를 들면 아래 값의 비율만큼 바뀐다 (_styled_attack).
# reach: 리치(px, 판정 가로 길이 비율), speed: 공격 속도 (높을수록 빠름, 공격 시간 전체에 나눔),
# dmg: 기본 피해 비율, knock: 밀어내기 비율, up: 판정 높이를 위로 더 늘리는 양(px, 내려치는 무기는 크게, 단검은 줄어듦),
# fx: 기본 베기 이펙트 (pixelfx 시트), armor: 공격 중 경직 없음, breaker: 부서지는 벽을 부숨, crit: 치명타 확률 더하기,
# proj_*: 탄을 쏘는 기본 공격(리젤)의 탄 크기·사거리·속도 비율. 스프라이트는 player_<캐릭터>_<무기종류>.png (잡는 자세와 공격 모션)
const WEAPON_STYLES := {
	"sword": {"reach": 54.0, "speed": 1.0, "dmg": 1.0, "knock": 1.0, "up": 0.0, "fx": "slash",
		"desc": "균형 잡힌 베기"},
	"greatsword": {"reach": 76.0, "speed": 0.78, "dmg": 1.3, "knock": 1.35, "up": 22.0, "fx": "cleave", "armor": true,
		"desc": "긴 리치 · 느림 · 두 손으로 내려찍기 · 공격 중 경직 없음"},
	"axe": {"reach": 60.0, "speed": 0.9, "dmg": 1.12, "knock": 1.15, "up": 6.0, "fx": "slash_ember",
		"desc": "옆으로 크게 후려치기 · 조금 느림"},
	"mace": {"reach": 50.0, "speed": 0.85, "dmg": 1.1, "knock": 1.5, "up": 14.0, "fx": "smash", "breaker": true,
		"desc": "머리 위에서 내리치기 · 강한 밀어내기 · 벽을 부숨"},
	"dagger": {"reach": 42.0, "speed": 1.25, "dmg": 0.85, "knock": 0.7, "up": -10.0, "fx": "stab", "crit": 0.08,
		"desc": "짧은 리치 · 빠른 찌르기 · 치명타 +8%"},
	"staff": {"reach": 72.0, "speed": 0.9, "dmg": 1.15, "knock": 1.2, "up": 8.0, "fx": "staff_sweep",
		"proj_size": 1.3, "proj_life": 1.25, "proj_speed": 0.95,
		"desc": "긴 리치 · 큰 마탄 · 조금 느림"},
	"wand": {"reach": 44.0, "speed": 1.15, "dmg": 0.95, "knock": 0.9, "up": 0.0, "fx": "slash",
		"proj_size": 1.0, "proj_life": 1.0, "proj_speed": 1.15,
		"desc": "빠른 시전 · 빠른 마탄"},
}
const STYLE_REACH_MIN := 0.7    # 리치 비율 한계 (캐릭터 기본 무기 대비)
const STYLE_REACH_MAX := 1.45
const ATYPE_LABELS := {"cloth": "천", "leather": "가죽", "mail": "사슬", "plate": "판금"}
# 원거리 공격 (K 키). 캐릭터마다 기본이 다르고, "ranged" 항목이 있는 장비를 착용하면 그 공격으로 바뀐다.
# magic: true 이면 마법력(MAG), false 이면 공격력(ATK)으로 피해가 늘어난다. shape: 탄의 모양.
const RANGED := {
	"arrow": {"label": "화살", "type": "proj", "mp": 8, "cd": 0.5, "damage": 14, "speed": 800.0, "life": 0.9,
		"pierce": false, "size": 7.0, "shape": "arrow", "magic": false, "color": Color(0.92, 0.86, 0.68)},
	# 투척 도끼: 포물선 없이 앞으로 곧게 날아간다 (사거리 약 520px)
	"throwing_axe": {"label": "투척 도끼", "type": "proj", "mp": 10, "cd": 0.7, "damage": 20, "speed": 430.0, "life": 1.2,
		"pierce": false, "size": 11.0, "shape": "axe", "magic": false, "color": Color(0.78, 0.8, 0.85)},
	"magic_bolt": {"label": "마탄", "type": "proj", "mp": 8, "cd": 0.35, "damage": 11, "speed": 640.0, "life": 1.0,
		"pierce": false, "homing": true, "size": 8.0, "shape": "orb", "magic": true, "color": Color(0.8, 0.5, 1.0)},
	"dagger": {"label": "단검 투척", "type": "proj", "mp": 5, "cd": 0.25, "damage": 9, "speed": 840.0, "life": 0.6,
		"pierce": false, "size": 7.0, "shape": "dagger", "magic": false, "color": Color(0.9, 0.92, 0.95)},
	"lightning_ball": {"label": "라이트닝 볼", "type": "proj", "mp": 18, "cd": 0.9, "damage": 22, "speed": 380.0, "life": 1.4,
		"pierce": true, "size": 16.0, "shape": "lightning", "magic": true, "color": Color(1.0, 0.95, 0.35), "stun_hit": 0.4},
	"fireball": {"label": "파이어볼", "type": "proj", "mp": 16, "cd": 0.8, "damage": 26, "speed": 460.0, "life": 1.2,
		"pierce": false, "size": 15.0, "shape": "fire", "magic": true, "color": Color(1.0, 0.5, 0.2), "status": "burn", "status_time": 3.0},
	"frost_shard": {"label": "얼음 파편", "type": "proj", "mp": 12, "cd": 0.4, "damage": 15, "speed": 700.0, "life": 1.0,
		"pierce": true, "size": 9.0, "shape": "ice", "magic": true, "color": Color(0.55, 0.85, 1.0), "status": "freeze", "status_time": 2.5},
}
# ---------------------------------------------------------------- 리젤 지팡이 속성 기술 (2026-12-27)
# 지팡이·완드마다 속성이 하나 있고, K / 위+K / 아래+K 가 그 속성의 기술로 바뀐다 (element_of, element_skill).
# 든 지팡이 속성이 늘 먼저고, 구슬 반지("ranged") 속성은 지팡이를 안 들었을 때만 쓴다. 새 지팡이·완드를 ITEMS 에 넣으면 STAFF_ELEMENT 에도 넣을 것
# (없으면 "ranged" → "status" 순으로 정하고, 그것도 없으면 비전). power = 마법력(MAG)을 몇 배 더하는지
const STAFF_ELEMENT := {
	"apprentice_wand": "fire", "rune_wand": "fire", "sage_staff": "fire", "starfall_staff": "fire",
	"crystal_staff": "ice", "ghostlight_wand": "ice", "grimoire_wand": "ice", "lich_wand": "ice",
	"oak_staff": "volt", "silver_wand": "volt", "crown_scepter": "volt",
	"arcane_staff": "arcane", "void_staff": "arcane",
}
const ELEMENT_NAMES := {"fire": "불", "ice": "얼음", "volt": "번개", "arcane": "비전"}
const ELEMENT_COLORS := {"fire": Color(1.0, 0.55, 0.25), "ice": Color(0.55, 0.85, 1.0), "volt": Color(1.0, 0.88, 0.35), "arcane": Color(0.8, 0.5, 1.0)}
const ELEMENT_SKILLS := {
	"fire": {
		"k": {"label": "파이어볼", "type": "proj", "mp": 9, "cd": 0.45, "damage": 16, "speed": 560.0, "life": 1.1,
			"pierce": false, "size": 13.0, "shape": "fire", "magic": true, "color": Color(1.0, 0.5, 0.2), "status": "burn", "status_time": 3.0},
		"upk": {"label": "메테오", "type": "fall", "element": "fire", "mp": 24, "cd": 2.5, "damage": 34, "power": 1.6, "magic": true,
			"radius": 110.0, "hits": [0.62], "size_mul": 0.75, "status": "burn", "status_time": 4.0, "color": Color(1.0, 0.5, 0.2)},
		"downk": {"label": "블레이즈 월", "type": "wall", "element": "fire", "mp": 18, "cd": 1.4, "damage": 20, "power": 1.0, "magic": true,
			"speed": 640.0, "life": 0.95, "status": "burn", "status_time": 3.0, "color": Color(1.0, 0.5, 0.2)},
	},
	"ice": {
		"k": {"label": "얼음 파편", "type": "proj", "mp": 9, "cd": 0.42, "damage": 13, "speed": 720.0, "life": 1.0,
			"pierce": true, "size": 9.0, "shape": "ice", "magic": true, "color": Color(0.55, 0.85, 1.0), "status": "freeze", "status_time": 2.0},
		"upk": {"label": "빙하 낙하", "type": "fall", "element": "ice", "mp": 24, "cd": 2.5, "damage": 28, "power": 1.4, "magic": true,
			"radius": 110.0, "hits": [0.62], "size_mul": 0.75, "status": "freeze", "status_time": 3.0, "color": Color(0.55, 0.85, 1.0)},
		"downk": {"label": "프로스트 월", "type": "wall", "element": "ice", "mp": 18, "cd": 1.4, "damage": 18, "power": 0.9, "magic": true,
			"speed": 580.0, "life": 1.0, "status": "freeze", "status_time": 2.5, "color": Color(0.55, 0.85, 1.0)},
	},
	"volt": {
		"k": {"label": "라이트닝 볼", "type": "proj", "mp": 11, "cd": 0.6, "damage": 16, "speed": 460.0, "life": 1.2,
			"pierce": true, "size": 14.0, "shape": "lightning", "magic": true, "color": Color(1.0, 0.95, 0.35), "stun_hit": 0.3},
		"upk": {"label": "낙뢰", "type": "fall", "element": "volt", "mp": 24, "cd": 2.5, "damage": 15, "power": 0.6, "magic": true,
			"radius": 46.0, "hits": [0.3], "size_mul": 0.8, "strikes": 3, "stun_hit": 0.45, "color": Color(1.0, 0.95, 0.35)},
		"downk": {"label": "썬더 월", "type": "wall", "element": "volt", "mp": 18, "cd": 1.4, "damage": 18, "power": 0.9, "magic": true,
			"speed": 760.0, "life": 0.8, "stun_hit": 0.4, "color": Color(1.0, 0.95, 0.35)},
	},
	"arcane": {
		"k": {"label": "마탄", "type": "proj", "mp": 8, "cd": 0.35, "damage": 11, "speed": 640.0, "life": 1.0,
			"pierce": false, "homing": true, "size": 8.0, "shape": "orb", "magic": true, "color": Color(0.8, 0.5, 1.0)},
		"upk": {"label": "별똥별", "type": "fall", "element": "arcane", "mp": 24, "cd": 2.5, "damage": 9, "power": 0.38, "magic": true,
			"radius": 100.0, "hits": [0.38, 0.6, 0.82, 1.04, 1.26], "size_mul": 0.95, "color": Color(0.8, 0.5, 1.0)},
		"downk": {"label": "비전 월", "type": "wall", "element": "arcane", "mp": 16, "cd": 1.2, "damage": 21, "power": 1.05, "magic": true,
			"speed": 640.0, "life": 0.95, "color": Color(0.8, 0.5, 1.0)},
	},
}


# 원거리 번호 → 속성 (구슬 반지·속성이 적힌 무기)
static func _ranged_element(rid: String) -> String:
	return String({"fireball": "fire", "frost_shard": "ice", "lightning_ball": "volt"}.get(rid, ""))


# 무기 하나의 속성. 지팡이·완드가 아니면 ""
static func weapon_element(id: String) -> String:
	if id == "" or not ITEMS.has(id) or not (String(ITEMS[id].get("wtype", "")) in ["staff", "wand"]):
		return ""
	var b: String = base_id(id)
	if STAFF_ELEMENT.has(b):
		return String(STAFF_ELEMENT[b])
	var el: String = _ranged_element(String(ITEMS[id].get("ranged", "")))
	if el != "":
		return el
	return String({"burn": "fire", "freeze": "ice"}.get(String(ITEMS[id].get("status", "")), "arcane"))


# 장비 설명 칸 한 줄: "불 속성  K 파이어볼 · 위+K 메테오 · 아래+K 블레이즈 월"
static func element_text(el: String) -> String:
	var sk: Dictionary = ELEMENT_SKILLS[el]
	return "%s  K %s · ↑K %s · ↓K %s" % [ELEMENT_NAMES[el], sk["k"]["label"], sk["upk"]["label"], sk["downk"]["label"]]


# 지금 장비로 쓰는 속성 (리젤만, 다른 캐릭터는 "")
static func element_of(char_id: String, gear: Dictionary) -> String:
	if not bool(CHARS[char_id].get("caster", false)):
		return ""
	var el: String = weapon_element(String(gear.get("weapon", "")))
	if el != "":
		return el   # 든 지팡이가 먼저 (2026-12-27: 번개 반지를 끼면 어느 지팡이든 번개 기술만 나가던 것)
	for key in EQUIP_KEYS:
		var id: String = String(gear.get(String(key), ""))
		if String(key) != "weapon" and id != "" and ITEMS.has(id):
			var ring: String = _ranged_element(String(ITEMS[id].get("ranged", "")))
			if ring != "":
				return ring
	return "arcane"


# 이 캐릭터가 지금 장비로 곧 쓸 이펙트 시트들. 방에 들어갈 때·장비를 바꿀 때 미리 읽어 첫 시전에 멈칫하지 않게 한다 (room.gd fx_warm)
static func fx_ids_for(cid: String, gear: Dictionary) -> Array:
	var out: Array = ["cast_circle", "muzzle", "arc_h_steel", "arc_v_steel", "arc_up_steel", "thrust"]
	match cid:
		"arden":
			out.append_array(["whirl_gold", "cleave_gold", "guard_cross", "parry_ready", "proj_arrow"])
		"borg":
			out.append_array(["arc_h_ember", "arc_v_ember", "arc_up_ember", "guard_whirl", "slam_ember", "wave_ember"])
		"lisel":
			out.append_array(["arc_h_arcane", "arc_v_arcane", "arc_up_arcane", "whirl_arcane", "bolt_arcane", "staff_sweep", "heal_aoe"])
		"ian":
			out.append_array(["flurry_venom", "smoke_vortex", "parry_ready"])
	out.append(String((PLUNGE_FX.get(cid, ["smash"]) as Array)[0]))
	var el: String = element_of(cid, gear)
	if el != "":
		for part in ["fall", "drop", "charge", "big", "burst", "wall", "barrier"]:
			out.append("spell_%s_%s" % [part, el])
		out.append(String({"fire": "proj_fire", "ice": "proj_ice", "volt": "proj_lightning"}.get(el, "bolt_arcane")))
	var sid: String = sub_of(cid)
	if sid != "" and SUBWEAPONS.has(sid):
		var sw: Dictionary = SUBWEAPONS[sid]
		match String(sw.get("kind", "")):
			"thunder":
				out.append("sub_thunder")
			"timestop":
				out.append("sub_timestop")
			_:
				out.append("sub_%s_fly" % String(sw["shape"]))
				if bool(sw.get("flask", false)):
					out.append_array(["sub_flask_burst", "holy_flame"])
	return out


# 무기·원거리가 적에게 거는 상태 이상. 무기는 ITEMS 의 "status" (맞힐 때 STATUS_WEAPON_CHANCE 확률),
# 원거리는 RANGED 의 "status"/"status_time" (항상), 번개는 "stun_hit" (짧은 경직).
# 지속 피해 한 번 = 맞힌 피해 x 배율 (최소 1). 시간과 피해 간격은 room.gd STATUS_INFO
const STATUS_WEAPON_CHANCE := 0.35
const STATUS_TIME := {"poison": 5.0, "burn": 3.0, "freeze": 2.5}
const STATUS_POWER := {"poison": 0.12, "burn": 0.1, "freeze": 0.0}
const STATUS_LABELS := {"poison": "독", "burn": "화상", "freeze": "빙결"}


# ---------------------------------------------------------------- 서브웨폰 (하트 사용)
# 원거리 공격(K)은 마나(MP), 서브웨폰(L / ; / 패드 RT)은 하트를 쓴다.
# 하트와 서브웨폰은 횃불·촛대·통·나무 상자를 부수거나 적을 쓰러뜨리면 떨어진다.
# hearts: 한 번 던질 때 드는 하트, power: 공격력(ATK)의 몇 배를 더하는지
const SUBWEAPONS := {
	"dagger": {"label": "단검", "hearts": 1, "cd": 0.22, "damage": 10, "power": 0.5, "speed": 900.0, "life": 0.7,
		"pierce": false, "size": 7.0, "shape": "dagger", "color": Color(0.9, 0.92, 0.95)},
	# 도끼: 포물선 없이 앞으로 곧게 날아간다 (관통·벽 통과, 사거리 약 460px)
	"axe": {"label": "도끼", "hearts": 1, "cd": 0.55, "damage": 22, "power": 0.8, "speed": 460.0, "life": 1.0,
		"pierce": true, "size": 12.0, "shape": "axe", "walls": false, "color": Color(0.78, 0.8, 0.85)},
	"holy_water": {"label": "성수", "hearts": 2, "cd": 0.7, "damage": 6, "power": 0.3, "speed": 330.0, "life": 1.6,
		"pierce": false, "size": 7.0, "shape": "flask", "gravity": 1200.0, "vy": -300.0, "flask": true, "color": Color(0.55, 0.75, 1.0)},
	"cross": {"label": "십자가", "hearts": 3, "cd": 0.9, "damage": 16, "power": 0.6, "speed": 620.0, "life": 2.2,
		"pierce": true, "size": 12.0, "shape": "cross", "boomerang": true, "walls": false, "color": Color(1.0, 0.85, 0.4)},
	# ---- 새 서브웨폰 (2026-12-16). "rare": 장식에서 무작위로 떨어지지 않고 정해진 방에서만 얻는다 (room.gd SUB_ROOMS)
	# 날아가는 방패: 앞으로 날아갔다 되돌아온다 (관통·벽 통과). 닿은 적의 탄을 막아 없앤다 (회오리는 못 막음)
	"shield": {"label": "날아가는 방패", "hearts": 2, "cd": 0.8, "damage": 14, "power": 0.6, "speed": 560.0, "life": 2.0,
		"pierce": true, "size": 13.0, "shape": "shield", "boomerang": true, "walls": false, "blocker": true, "rare": true,
		"color": Color(0.8, 0.84, 0.92)},
	# 번개 책: 앞쪽 가까운 적 3마리(없으면 앞 바닥)에 낙뢰. 잠깐 굳힘. 약점 태그 ranged·magic
	"tome": {"label": "번개 책", "hearts": 2, "cd": 1.0, "damage": 18, "power": 0.7, "rare": true,
		"kind": "thunder", "targets": 3, "range": 460.0, "stun": 0.45, "color": Color(0.75, 0.6, 1.0)},
	# 시간 멈추는 시계: 방 안의 모든 적을 멈춘다 (보스는 멈추지 않고 빙결로 느려지기만 한다)
	"stopwatch": {"label": "시간 멈추는 시계", "hearts": 5, "cd": 6.0, "damage": 0, "power": 0.0, "rare": true,
		"kind": "timestop", "time": 2.6, "boss_time": 1.6, "color": Color(1.0, 0.85, 0.4)},
}
# 던지는 서브웨폰 모양 → 새 도트 아이콘 (Wave.tex)
const SUB_TEX := {"dagger": "sub_dagger", "axe": "sub_axe", "flask": "sub_holy_water", "cross": "sub_cross", "shield": "sub_shield"}
const HEART_MAX := 99
const HEART_START := 5
# 하트는 파티 공용, 서브웨폰은 캐릭터마다 하나 (static 이라 캐릭터를 바꿔도 남는다. 새 게임 때 main 이 되돌린다)
static var HEARTS: int = HEART_START
static var SUBS: Dictionary = {}   # 캐릭터 번호 -> 서브웨폰 번호 ("" = 없음)


static func sub_of(cid: String) -> String:
	return String(SUBS.get(cid, ""))


static func add_hearts(n: int) -> void:
	HEARTS = clampi(HEARTS + n, 0, HEART_MAX)


# ---------------------------------------------------------------- 소모품 (회복 물약 등) / 최대치 증가 (생명·마나의 결정)
# 물약 주머니는 하트처럼 파티 공용 (static). 사용 R (패드 LT), 고르기 F (패드 L3)
# hp/mp: 최대치의 비율만큼 회복 (최소 *_min), cure: 상태 이상 치료, revive: 쓰러질 때 저절로 쓰여 되살아남
# fx: 마실 때 이펙트 (room.gd FX_SHEETS), icon: 떨어진 물약 이펙트 시트
const CONSUMABLES := {
	"potion": {"name": "회복 물약", "hp": 0.35, "hp_min": 40, "price": 50, "price_zone": 0.25, "max": 9, "fx": "use_hp", "icon": "item_potion",
		"desc": "체력을 35% 회복합니다 (최소 40)"},
	"hi_potion": {"name": "고급 회복 물약", "hp": 0.75, "hp_min": 100, "price": 160, "max": 9, "fx": "use_hp", "icon": "item_hi_potion",
		"desc": "체력을 75% 회복합니다 (최소 100)"},
	"ether": {"name": "마나 물약", "mp": 0.5, "mp_min": 25, "price": 70, "max": 9, "fx": "use_mp", "icon": "item_ether",
		"desc": "마나를 50% 회복합니다 (최소 25)"},
	"antidote": {"name": "해독제", "cure": "poison", "price": 30, "max": 9, "fx": "use_cure", "icon": "item_antidote",
		"desc": "독을 치료합니다"},
	"elixir": {"name": "부활의 영약", "revive": 0.5, "price": 600, "max": 3, "fx": "revive", "icon": "item_elixir",
		"desc": "쓰러지는 순간 저절로 쓰여 체력 50%로 되살아납니다"},
	# 2026-12-16 물약 종류 늘리기. "zone": 상점에 나오고 적·장식에서 떨어지기 시작하는 구역 (없으면 1)
	# party: 파티 모두 회복, cure "all": 상태 이상 모두, buff: 시간제 강화(BUFFS), recall: 마지막 세이브 지점으로 (main use_return_scroll)
	"mega_potion": {"name": "최상급 회복 물약", "hp": 1.0, "hp_min": 200, "price": 420, "max": 5, "zone": 5, "fx": "use_hp", "icon": "item_mega_potion",
		"desc": "체력을 모두 회복합니다"},
	"hi_ether": {"name": "고급 마나 물약", "mp": 1.0, "mp_min": 60, "price": 200, "max": 9, "zone": 4, "fx": "use_mp", "icon": "item_hi_ether",
		"desc": "마나를 모두 회복합니다"},
	"party_heal": {"name": "생명의 향수", "hp": 0.5, "hp_min": 60, "party": true, "price": 260, "max": 5, "zone": 4, "fx": "use_hp", "icon": "item_party_heal",
		"desc": "파티 모두의 체력을 50% 회복합니다 (최소 60)"},
	"panacea": {"name": "만병통치약", "cure": "all", "price": 90, "max": 9, "zone": 3, "fx": "use_cure", "icon": "item_panacea",
		"desc": "독·화상·빙결을 모두 치료합니다"},
	"might": {"name": "힘의 물약", "buff": "might", "price": 140, "max": 5, "zone": 2, "fx": "use_might", "icon": "item_might",
		"desc": "60초 동안 공격력·마력이 25% 오릅니다"},
	"ironskin": {"name": "강철 피부 물약", "buff": "ironskin", "price": 140, "max": 5, "zone": 2, "fx": "use_ironskin", "icon": "item_ironskin",
		"desc": "60초 동안 받는 피해가 30% 줄어듭니다"},
	"haste": {"name": "신속의 물약", "buff": "haste", "price": 110, "max": 5, "zone": 3, "fx": "use_haste", "icon": "item_haste",
		"desc": "45초 동안 이동 속도가 25% 빨라집니다"},
	"return_scroll": {"name": "귀환 두루마리", "recall": true, "price": 120, "max": 3, "fx": "recall_out", "icon": "item_return_scroll",
		"desc": "마지막으로 저장한 휴식처로 돌아갑니다 (보스전·결투장 안에서는 못 씀)"},
}
const POUCH_ORDER := ["potion", "hi_potion", "mega_potion", "ether", "hi_ether", "party_heal", "antidote", "panacea",
	"might", "ironskin", "haste", "return_scroll", "elixir"]
# 시간제 강화 (힘/강철 피부/신속의 물약). 같은 것을 또 마시면 시간이 처음부터 다시 간다. 쓰러지면 사라진다
# value: might 공격력·마력 배율 +, ironskin 받는 피해 -, haste 이동 속도 +.  fx: 도는 동안 발밑 이펙트 (pixelfx status/buff-aura)
const BUFFS := {
	"might": {"label": "힘", "time": 60.0, "value": 0.25, "fx": "buff_might"},
	"ironskin": {"label": "강철", "time": 60.0, "value": 0.3, "fx": "buff_ironskin"},
	"haste": {"label": "신속", "time": 45.0, "value": 0.25, "fx": "buff_haste"},
}
# 상점 값: "price" x (1 + "price_zone" x (구역-1)), 10 단위 (회복 물약 1구역 50 → 4구역 90 → 8구역 140, 2026-12-16)
# 새 물약에 "price_zone" 을 적으면 같은 규칙으로 오른다. 없으면 어느 구역이든 "price"
static func consumable_price(c: String, zone: int = 1) -> int:
	var d: Dictionary = CONSUMABLES.get(c, {})
	var base: float = float(d.get("price", 0))
	var p: float = base * (1.0 + float(d.get("price_zone", 0.0)) * float(maxi(zone, 1) - 1))
	return maxi(int(round(p / 10.0)) * 10, 10) if p > 0.0 else 0


const POUCH_START := {"potion": 2}
const ITEM_USE_CD := 0.6            # 물약을 연달아 마실 수 없게
static var POUCH: Dictionary = POUCH_START.duplicate()   # 소모품 번호 -> 개수 (새 게임 때 main 이 reset_pouch 로 되돌린다)

# 생명의 결정(hp_up) / 마나의 결정(mp_up): 숨은 곳에 놓인 영구 최대치 증가. 파티 공용, 모든 캐릭터에 적용
const MAX_UP := {"hp_up": {"name": "생명의 결정", "stat": "hp", "amount": 20, "icon": "vessel_hp"},
	"mp_up": {"name": "마나의 결정", "stat": "mp", "amount": 10, "icon": "vessel_mp"}}
static var MAX_UPS: Dictionary = {"hp": 0, "mp": 0}   # 지금까지 먹은 개수


static func reset_pouch() -> void:
	POUCH = POUCH_START.duplicate()
	MAX_UPS = {"hp": 0, "mp": 0}
	MATS = {}


# 이 구역의 상점·드롭에 나오는 소모품인가 (CONSUMABLES "zone")
static func consumable_open(id: String, zone: int) -> bool:
	return CONSUMABLES.has(id) and zone >= int(CONSUMABLES[id].get("zone", 1))


static func pouch_count(id: String) -> int:
	return int(POUCH.get(id, 0))


# 주머니에 넣는다. 가득 차서 못 넣으면 false
static func pouch_add(id: String, n: int = 1) -> bool:
	if not CONSUMABLES.has(id):
		return false
	var cap: int = int(CONSUMABLES[id]["max"])
	if pouch_count(id) >= cap:
		return false
	POUCH[id] = mini(pouch_count(id) + n, cap)
	return true


static func max_up_bonus(stat: String) -> int:
	var per: int = int(MAX_UP["hp_up"]["amount"]) if stat == "hp" else int(MAX_UP["mp_up"]["amount"])
	return int(MAX_UPS.get(stat, 0)) * per


# ---------------------------------------------------------------- 대장간: 몬스터 재료, 강화(+1~+5), 제작
# 은신처의 대장장이 고드윈(main.gd NPCS "godwin", 구출 뒤)이 ForgeMenu 를 연다.
# 재료: 적을 쓰러뜨리면 그 몬스터 무리의 재료가 가끔 떨어진다 (MAT_FROM). 파티 공용 주머니 MATS (세이브 키 "mats")
# 아이콘: assets/items/mat_<번호>.png (tools/make_items.py MATERIAL_ITEMS)
const MATERIALS := {
	"iron_scrap": {"name": "쇳조각", "zone": 1, "color": Color(0.72, 0.74, 0.78), "desc": "성문 병사와 도적이 지닌 쇠붙이. 1~2구역"},
	"bone_shard": {"name": "뼛조각", "zone": 3, "color": Color(0.9, 0.86, 0.74), "desc": "언데드와 박쥐에게서 나온 단단한 뼈. 3구역·지하 수로"},
	"cog_spring": {"name": "톱니 태엽", "zone": 4, "color": Color(0.85, 0.65, 0.3), "desc": "시계탑 자동인형의 태엽. 4구역"},
	"arcane_dust": {"name": "마력 가루", "zone": 5, "color": Color(0.7, 0.5, 1.0), "desc": "마법사와 원령이 남긴 빛나는 가루. 5구역·지하 수로"},
	"steel": {"name": "강철", "zone": 6, "color": Color(0.6, 0.72, 0.85), "desc": "간수와 흑기사의 갑옷을 녹인 강철. 6구역·병영"},
	"dragon_scale": {"name": "용비늘", "zone": 7, "color": Color(0.95, 0.4, 0.25), "desc": "용의 둥지 괴물의 뜨거운 비늘. 7구역"},
	"shadow_essence": {"name": "그림자 정수", "zone": 8, "color": Color(0.55, 0.35, 0.9), "desc": "그림자 유령의 정수. 8구역"},
}
const MAT_ORDER := ["iron_scrap", "bone_shard", "cog_spring", "arcane_dust", "steel", "dragon_scale", "shadow_essence"]
# 몬스터 종류(enemy.gd KINDS) -> 떨어뜨리는 재료. 새 몬스터를 KINDS 에 넣으면 여기에도 추가
const MAT_FROM := {"grunt": "iron_scrap", "archer": "iron_scrap", "soldier": "iron_scrap", "thief": "iron_scrap", "knifer": "iron_scrap",
	"skeleton": "bone_shard", "ghoul": "bone_shard", "bonethrower": "bone_shard", "bat": "bone_shard",
	"automaton": "cog_spring", "sentinel": "cog_spring", "turret": "cog_spring",
	"spellblade": "arcane_dust", "acolyte": "arcane_dust", "mage": "arcane_dust", "specter": "arcane_dust",
	"guard": "steel", "prisoner": "steel", "crossbow": "steel", "shieldbearer": "steel", "dread_knight": "steel",
	"gargoyle": "dragon_scale", "imp": "dragon_scale", "firedrake": "dragon_scale", "harpy": "dragon_scale",
	"shade": "shadow_essence"}
# 보스를 쓰러뜨리면 그 구역 재료를 BOSS_MATS 개 (구역 -> 재료)
const ZONE_MAT := {1: "iron_scrap", 2: "iron_scrap", 3: "bone_shard", 4: "cog_spring", 5: "arcane_dust", 6: "steel", 7: "dragon_scale", 8: "shadow_essence"}
const MAT_DROP_CHANCE := 0.25    # 일반 적 (행운 1당 +0.002)
const MAT_DROP_ELITE := 2        # 정예는 꼭 2개
const BOSS_MATS := 4
const MAT_MAX := 99
static var MATS: Dictionary = {}   # 재료 번호 -> 개수 (새 게임 때 reset_pouch 가 비운다)

# 강화: +1 ~ +5. 한 단계마다 장비의 모든 능력치 +10% (주 능력치는 최소 +1)
# 강화한 장비의 번호는 "원래번호+N" (예: iron_sword+3). ITEMS 에는 ensure_item 이 그때그때 넣는다
const PLUS_MAX := 5
const PLUS_RATE := 0.1
const PLUS_STATS := ["atk", "mag", "def", "hp", "mp", "str", "con", "int", "mnd", "lck"]
# +N 으로 올릴 때 드는 재료 (골드는 main.gd ForgeMenu.enhance_gold: 장비 값 x ENHANCE_GOLD_RATE)
const PLUS_MATS := [
	{"iron_scrap": 3},
	{"iron_scrap": 2, "bone_shard": 3},
	{"cog_spring": 3, "arcane_dust": 2},
	{"steel": 4, "arcane_dust": 2},
	{"dragon_scale": 3, "shadow_essence": 2},
]

# 제작: 바탕 장비 1개 + 재료 + 골드 -> 새 장비. 바탕 장비의 강화 수치는 새 장비로 이어진다
# 골드는 main.gd ForgeMenu.craft_gold (새 장비 값 x CRAFT_GOLD_RATE). 방어구 단계 올리기는 recipes() 가 자동으로 만든다
const RECIPES := [
	# 검
	{"out": "knight_blade", "in": "iron_sword", "mats": {"iron_scrap": 5}},
	{"out": "silver_sword", "in": "knight_blade", "mats": {"bone_shard": 4, "cog_spring": 2}},
	{"out": "arcane_blade", "in": "silver_sword", "mats": {"arcane_dust": 5}},
	{"out": "royal_blade", "in": "silver_sword", "mats": {"steel": 5, "cog_spring": 2}},
	{"out": "dragon_fang", "in": "royal_blade", "mats": {"dragon_scale": 5, "steel": 2}},
	{"out": "abyssal_saber", "in": "runed_saber", "mats": {"dragon_scale": 4, "arcane_dust": 3}},
	{"out": "sunbreaker", "in": "dragon_fang", "mats": {"shadow_essence": 4, "dragon_scale": 3}},
	# 대검
	{"out": "knight_greatsword", "in": "greatsword", "mats": {"bone_shard": 4, "cog_spring": 3}},
	{"out": "nightfall_greatsword", "in": "knight_greatsword", "mats": {"dragon_scale": 5, "steel": 3}},
	{"out": "titan_cleaver", "in": "dread_greatsword", "mats": {"shadow_essence": 5, "steel": 3}},
	# 도끼
	{"out": "hand_axe", "in": "rusty_axe", "mats": {"iron_scrap": 3}},
	{"out": "battle_axe", "in": "hand_axe", "mats": {"bone_shard": 4, "cog_spring": 3}},
	{"out": "executioner_axe", "in": "battle_axe", "mats": {"dragon_scale": 4, "steel": 3}},
	# 둔기
	{"out": "morning_star", "in": "iron_mace", "mats": {"bone_shard": 4}},
	{"out": "war_hammer", "in": "morning_star", "mats": {"cog_spring": 4, "steel": 3}},
	{"out": "abyssal_flail", "in": "femur_club", "mats": {"dragon_scale": 4, "steel": 2}},
	{"out": "judgement_hammer", "in": "war_hammer", "mats": {"shadow_essence": 4, "steel": 4}},
	# 단검
	{"out": "iron_dagger", "in": "rusty_dagger", "mats": {"iron_scrap": 3}},
	{"out": "steel_dagger", "in": "iron_dagger", "mats": {"bone_shard": 3, "iron_scrap": 3}},
	{"out": "shadow_dagger", "in": "steel_dagger", "mats": {"arcane_dust": 4, "steel": 2}},
	{"out": "nightfang", "in": "shadow_dagger", "mats": {"dragon_scale": 4, "arcane_dust": 2}},
	{"out": "eclipse_fang", "in": "bloody_stiletto", "mats": {"shadow_essence": 4, "dragon_scale": 2}},
	# 지팡이 / 완드
	{"out": "crystal_staff", "in": "oak_staff", "mats": {"bone_shard": 3, "cog_spring": 2}},
	{"out": "arcane_staff", "in": "crystal_staff", "mats": {"arcane_dust": 5}},
	{"out": "void_staff", "in": "arcane_staff", "mats": {"dragon_scale": 3, "arcane_dust": 5}},
	{"out": "starfall_staff", "in": "void_staff", "mats": {"shadow_essence": 5}},
	{"out": "silver_wand", "in": "apprentice_wand", "mats": {"iron_scrap": 3}},
	{"out": "rune_wand", "in": "silver_wand", "mats": {"arcane_dust": 4}},
	{"out": "lich_wand", "in": "grimoire_wand", "mats": {"dragon_scale": 3, "arcane_dust": 4}},
	# 방패
	{"out": "iron_shield", "in": "wooden_shield", "mats": {"iron_scrap": 4}},
	{"out": "knight_shield", "in": "iron_shield", "mats": {"bone_shard": 3, "cog_spring": 2}},
	{"out": "tower_shield", "in": "knight_shield", "mats": {"steel": 5}},
	{"out": "abyssal_shield", "in": "tower_shield", "mats": {"dragon_scale": 4, "steel": 3}},
	{"out": "eclipse_aegis", "in": "bulwark_shield", "mats": {"shadow_essence": 4, "steel": 4}},
	# 반지 / 귀걸이
	{"out": "lightning_orb", "in": "power_band", "mats": {"cog_spring": 4}},
	{"out": "frost_orb", "in": "mind_ring", "mats": {"arcane_dust": 4}},
	{"out": "flame_orb", "in": "ruby_ring", "mats": {"dragon_scale": 3}},
	{"out": "blood_moon_ring", "in": "broken_shackle", "mats": {"dragon_scale": 3, "steel": 2}},
	{"out": "abyss_ring", "in": "scholar_ring", "mats": {"dragon_scale": 3, "arcane_dust": 4}},
	{"out": "grave_charm", "in": "lucky_charm", "mats": {"bone_shard": 5}},
	{"out": "phoenix_charm", "in": "vital_pendant", "mats": {"dragon_scale": 4, "steel": 2}},
	{"out": "eclipse_earring", "in": "imp_horn", "mats": {"shadow_essence": 3, "dragon_scale": 3}},
	{"out": "starlight_earring", "in": "turret_lens", "mats": {"shadow_essence": 3, "arcane_dust": 4}},
]
# 방어구 단계 올리기 (재질 4 x 부위 5): 1->2, 2->3, 3->4 단계에 드는 재료
const ARMOR_STEP_MATS := [{"iron_scrap": 3, "bone_shard": 2}, {"cog_spring": 3, "arcane_dust": 2}, {"steel": 4, "dragon_scale": 2}]
static var _recipe_cache: Array = []


static func mat_count(id: String) -> int:
	return int(MATS.get(id, 0))


static func mat_add(id: String, n: int = 1) -> void:
	if MATERIALS.has(id):
		MATS[id] = mini(mat_count(id) + n, MAT_MAX)


static func has_mats(cost: Dictionary) -> bool:
	for k in cost.keys():
		if mat_count(String(k)) < int(cost[k]):
			return false
	return true


static func take_mats(cost: Dictionary) -> void:
	for k in cost.keys():
		MATS[String(k)] = maxi(mat_count(String(k)) - int(cost[k]), 0)


# "재료 x개, ..." (가진 개수와 함께)
static func mats_text(cost: Dictionary) -> String:
	var parts := PackedStringArray()
	for k in MAT_ORDER:
		if cost.has(k):
			parts.append("%s %d/%d" % [String(MATERIALS[k]["name"]), mat_count(String(k)), int(cost[k])])
	return ", ".join(parts)


static func base_id(id: String) -> String:
	return id.get_slice("+", 0)


static func plus_of(id: String) -> int:
	return int(id.get_slice("+", 1)) if id.contains("+") else 0


static func plus_id(base: String, n: int) -> String:
	return base if n <= 0 else "%s+%d" % [base, n]


# 이 번호의 아이템이 ITEMS 에 있게 한다 (강화품이면 원래 장비에서 만들어 넣는다). 쓸 수 있는 번호면 true
static func ensure_item(id: String) -> bool:
	if id == "":
		return false
	if ITEMS.has(id):
		return true
	var b: String = base_id(id)
	var n: int = plus_of(id)
	if not ITEMS.has(b) or n < 1 or n > PLUS_MAX or b.contains("+"):
		return false
	var src: Dictionary = ITEMS[b]
	var it: Dictionary = src.duplicate()
	it.erase("shop_zone")   # 한정 상품 표시(★) 없음
	it.erase("monster")     # 고유 전리품 찾기에 걸리지 않게
	it["drop"] = 0
	it["base"] = b
	it["plus"] = n
	it["name"] = "%s +%d" % [String(src["name"]), n]
	var main_stat := ""
	for k in ["atk", "mag", "def"]:
		if int(src.get(k, 0)) > 0:
			main_stat = k
			break
	if main_stat == "":
		var best := 0
		for k in PLUS_STATS:
			if int(src.get(k, 0)) > best:
				best = int(src.get(k, 0))
				main_stat = k
	for k in PLUS_STATS:
		var v: int = int(src.get(k, 0))
		if v <= 0:
			continue
		var add: int = int(round(float(v) * PLUS_RATE * float(n)))
		if k == main_stat:
			add = maxi(add, n)
		it[k] = v + add
	ITEMS[id] = it
	return true


# 제작 목록 (RECIPES + 방어구 단계 올리기). 없는 장비 번호가 든 줄은 뺀다
static func recipes() -> Array:
	if not _recipe_cache.is_empty():
		return _recipe_cache
	var out: Array = []
	for r in RECIPES:
		if ITEMS.has(String(r["out"])) and ITEMS.has(String(r["in"])):
			out.append(r)
	for mat in ["cloth", "leather", "mail", "plate"]:
		for part in ["helmet", "armor", "pants", "gloves", "boots"]:
			for t in range(1, 4):
				var a: String = "%s%d_%s" % [mat, t, part]
				var b: String = "%s%d_%s" % [mat, t + 1, part]
				if ITEMS.has(a) and ITEMS.has(b):
					out.append({"out": b, "in": a, "mats": ARMOR_STEP_MATS[t - 1]})
	_recipe_cache = out
	return out


# 지금 쓰는 원거리 공격의 번호: 장비에 "ranged"가 있으면 그것, 없으면 캐릭터 기본
static func ranged_id_for(char_id: String, gear: Dictionary) -> String:
	for key in EQUIP_KEYS:
		var id: String = String(gear.get(String(key), ""))
		if id != "" and ITEMS[id].has("ranged"):
			return String(ITEMS[id]["ranged"])
	return String(CHARS[char_id].get("ranged", "arrow"))


const BASE_STAT_KEYS := ["str", "con", "int", "mnd", "lck"]
const BASE_HP := 100
const BASE_MP := 50

# 캐릭터(직업)별 장비 보관함: 캐릭터를 바꿔도 각자 착용한 장비가 유지된다.
static var GEAR: Dictionary = {}


static func gear_of(char_id: String) -> Dictionary:
	if not GEAR.has(char_id):
		var g := {}
		for k in EQUIP_KEYS:
			g[k] = ""
		var start: Dictionary = CHARS[char_id].get("start", {})
		for k in start.keys():
			g[k] = start[k]
		GEAR[char_id] = g
	return GEAR[char_id]


# ---------------------------------------------------------------- 장비 프리셋 (2026-12-16)
# 캐릭터마다 장비 묶음 PRESET_COUNT 벌을 저장해 두고 인벤토리에서 한 번에 바꿔 입는다.
# PRESETS[캐릭터] = [{칸: 아이템 번호}, ...] (빈 사전 = 저장 안 됨), PRESET_LAST[캐릭터] = 마지막으로 입은 번호
const PRESET_COUNT := 2
static var PRESETS: Dictionary = {}
static var PRESET_LAST: Dictionary = {}


static func presets_clear() -> void:
	PRESETS.clear()
	PRESET_LAST.clear()


static func preset_of(char_id: String, idx: int) -> Dictionary:
	if not PRESETS.has(char_id):
		var arr: Array = []
		for i in range(PRESET_COUNT):
			arr.append({})
		PRESETS[char_id] = arr
	return PRESETS[char_id][idx]


static func preset_last(char_id: String) -> int:
	return int(PRESET_LAST.get(char_id, -1))


# 지금 입은 장비를 프리셋 idx 에 저장
static func preset_save(char_id: String, idx: int) -> void:
	var p: Dictionary = preset_of(char_id, idx)
	p.clear()
	var g: Dictionary = gear_of(char_id)
	for k in EQUIP_KEYS:
		p[String(k)] = String(g.get(k, ""))
	PRESET_LAST[char_id] = idx


# 프리셋과 지금 장비가 같은가 (화면 표시용)
static func preset_matches(char_id: String, idx: int) -> bool:
	var p: Dictionary = preset_of(char_id, idx)
	if p.is_empty():
		return false
	var g: Dictionary = gear_of(char_id)
	for k in EQUIP_KEYS:
		if String(p.get(k, "")) != String(g.get(k, "")):
			return false
	return true


# 가방(+ 이 캐릭터가 입은 것)에서 프리셋 장비를 찾아 입는다. bag 은 그 자리에서 바뀐다.
# 강화해서 번호가 바뀐 장비(번호+N)도 원래 번호로 찾는다. 없는 장비 칸은 지금 장비를 그대로 둔다.
# 돌려주는 값: {"ok": bool, "missing": 못 찾은 개수, "why": 실패 이유}
static func preset_wear(char_id: String, idx: int, bag: Array, bag_max: int) -> Dictionary:
	var p: Dictionary = preset_of(char_id, idx)
	if p.is_empty():
		return {"ok": false, "missing": 0, "why": "비어 있음"}
	var g: Dictionary = gear_of(char_id)
	var pool: Array = bag.duplicate()
	for k in EQUIP_KEYS:
		if String(g.get(k, "")) != "":
			pool.append(String(g[k]))
	var newg := {}
	var lost: Array = []
	var missing: int = 0
	for k in EQUIP_KEYS:
		var ks: String = String(k)
		newg[ks] = ""
		var want: String = String(p.get(ks, ""))
		if want == "":
			continue
		var at: int = pool.find(want)
		if at < 0:   # 강화로 번호가 바뀐 같은 장비 (강화가 가장 높은 것)
			var best: int = -1
			for i in range(pool.size()):
				var cand: String = String(pool[i])
				if base_id(cand) == base_id(want) and (best < 0 or plus_of(cand) > plus_of(String(pool[best]))):
					best = i
			at = best
		if at < 0 or can_use(char_id, String(pool[at])) != "":
			missing += 1
			lost.append(ks)
			continue
		newg[ks] = String(pool[at])
		pool.remove_at(at)
	# 찾지 못한 칸은 지금 입은 것을 그대로 (다른 칸에 쓰이지 않았으면)
	for ks in lost:
		var cur: String = String(g.get(ks, ""))
		var ci: int = pool.find(cur)
		if cur != "" and ci >= 0:
			newg[ks] = cur
			pool.remove_at(ci)
	# 양손 무기면 방패는 가방으로
	if is_two_handed(String(newg["weapon"])) and String(newg["shield"]) != "":
		pool.append(String(newg["shield"]))
		newg["shield"] = ""
	if pool.size() > bag_max:
		return {"ok": false, "missing": missing, "why": "가방이 가득 차서 바꿔 입을 수 없습니다"}
	for k in EQUIP_KEYS:
		g[String(k)] = String(newg[String(k)])
	bag.clear()
	bag.append_array(pool)
	PRESET_LAST[char_id] = idx
	return {"ok": true, "missing": missing, "why": ""}


# 세이브용 / 불러오기 (없어진 아이템 번호는 빈칸)
static func presets_save_data() -> Dictionary:
	return {"sets": PRESETS.duplicate(true), "last": PRESET_LAST.duplicate()}


static func presets_load(d) -> void:
	presets_clear()
	if not (d is Dictionary):
		return
	var sets = d.get("sets", {})
	if sets is Dictionary:
		for cid in sets.keys():
			if not CHARS.has(String(cid)) or not (sets[cid] is Array):
				continue
			var arr: Array = sets[cid]
			for i in range(mini(arr.size(), PRESET_COUNT)):
				if not (arr[i] is Dictionary) or (arr[i] as Dictionary).is_empty():
					continue
				var dst: Dictionary = preset_of(String(cid), i)
				for k in EQUIP_KEYS:
					var item: String = String((arr[i] as Dictionary).get(k, ""))
					dst[String(k)] = item if (item == "" or ensure_item(item)) else ""
	var last = d.get("last", {})
	if last is Dictionary:
		for cid in last.keys():
			if CHARS.has(String(cid)):
				PRESET_LAST[String(cid)] = clampi(int(last[cid]), -1, PRESET_COUNT - 1)


static func item_stat(id: String, k: String) -> int:
	if id == "":
		return 0
	return int(ITEMS[id].get(k, 0))


# 등불 단계 (어두운 방의 불빛 반경, ITEMS 키 "light"). 귀걸이 두 칸 중 가장 밝은 것
func lantern_level() -> int:
	var best := 0
	for slot in equipment.keys():
		var id: String = String(equipment[slot])
		if id != "" and ITEMS.has(id):
			best = maxi(best, int(ITEMS[id].get("light", 0)))
	return best


# 점수: 등급 색 / 정렬에 쓴다
static func item_score(id: String) -> float:
	var s: float = 0.0
	for k in ["atk", "mag", "def"]:
		s += float(item_stat(id, String(k))) * 3.0
	for k in ["str", "con", "int", "mnd"]:
		s += float(item_stat(id, String(k))) * 2.0
	if ITEMS[id].has("ranged"):
		s += 20.0   # 원거리 공격을 바꿔 주는 특수 장비
	s += float(item_stat(id, "hp")) * 0.2 + float(item_stat(id, "mp")) * 0.2 + float(item_stat(id, "lck")) * 1.5
	s += float(item_stat(id, "light")) * 6.0   # 등불 (어두운 방 불빛 반경)
	return s


static func is_two_handed(id: String) -> bool:
	return id != "" and int(ITEMS[id].get("hands", 1)) == 2


# 무기 종류 성질 (WEAPON_STYLES). 무기가 없으면 캐릭터가 처음 든 무기 종류
static func weapon_style_of(wtype: String) -> Dictionary:
	if WEAPON_STYLES.has(wtype):
		return WEAPON_STYLES[wtype]
	return WEAPON_STYLES["sword"]


# 인벤토리 설명에 붙는 한 줄 (무기 종류의 리치·속도 성질)
static func weapon_style_text(wtype: String) -> String:
	if not WEAPON_STYLES.has(wtype):
		return ""
	return String(WEAPON_STYLES[wtype].get("desc", ""))


# 이 캐릭터가 이 아이템을 쓸 수 있는가. 쓸 수 있으면 "", 아니면 이유.
# 한국어 조사 은/는: 마지막 글자에 받침이 있으면 "은", 없으면 "는" (영어 글자 등은 "는")
static func topic_ko(w: String) -> String:
	if w == "":
		return w
	var code: int = w.unicode_at(w.length() - 1)
	if code >= 0xAC00 and code <= 0xD7A3 and (code - 0xAC00) % 28 != 0:
		return w + "은"
	return w + "는"


static func can_use(char_id: String, id: String) -> String:
	var kit: Dictionary = CHARS[char_id]
	var it: Dictionary = ITEMS[id]
	var slot: String = String(it["slot"])
	if slot == "weapon":
		if not (kit["weapons"] as Array).has(String(it["wtype"])):
			return "%s %s 계열 무기를 쓸 수 없습니다" % [topic_ko(String(kit["job"])), WTYPE_LABELS[it["wtype"]]]
	elif slot == "shield":
		if not bool(kit["shield"]):
			return "%s 방패를 쓸 수 없습니다" % topic_ko(String(kit["job"]))
	elif it.has("atype"):
		if not (kit["armors"] as Array).has(String(it["atype"])):
			return "%s %s 방어구를 입을 수 없습니다" % [topic_ko(String(kit["job"])), ATYPE_LABELS[it["atype"]]]
	return ""


static func usable_by_any(chars: Array, id: String) -> bool:
	for c in chars:
		if can_use(String(c), id) == "":
			return true
	return false


# 양손 무기를 들면 방패 칸은 막힌다
static func slot_blocked_in(gear: Dictionary, key: String) -> bool:
	return key == "shield" and is_two_handed(String(gear.get("weapon", "")))


# 이 아이템이 들어갈 칸: 빈 칸 우선, 모두 차 있으면 첫 칸, 막혀 있으면 ""
static func target_key_in(gear: Dictionary, id: String) -> String:
	var keys: Array = SLOT_KEYS[ITEMS[id]["slot"]]
	for k in keys:
		var ks: String = String(k)
		if String(gear.get(ks, "")) == "" and not slot_blocked_in(gear, ks):
			return ks
	var first: String = String(keys[0])
	if slot_blocked_in(gear, first):
		return ""
	return first


# 착용하고, 벗겨진 아이템 목록(가방으로 들어갈 것)을 돌려준다
static func equip_in(gear: Dictionary, id: String, key: String) -> Array:
	var removed: Array = []
	var old: String = String(gear.get(key, ""))
	if old != "":
		removed.append(old)
	gear[key] = id
	if key == "weapon" and is_two_handed(id):
		var sh: String = String(gear.get("shield", ""))
		if sh != "":
			removed.append(sh)
			gear["shield"] = ""
	return removed


# 레벨 + 장비로 모든 능력치를 계산한다 (화면 비교에도 쓴다)
## 공격력 ATK = 힘/2 + 무기 공격력 / 마법력 MAG = 지능/2 + 무기 마법력
## 방어력 DEF = 체질/2 + 방어구 방어력 / 마법 방어 MDEF = 정신력/2 + 장비 방어력 x ARMOR_MDEF_RATE
static func stats_for(char_id: String, level: int, gear: Dictionary) -> Dictionary:
	var kit: Dictionary = CHARS[char_id]
	var base: Dictionary = kit["stats"]
	var grow: Dictionary = kit["grow"]
	var tot := {"atk": 0, "mag": 0, "def": 0, "hp": 0, "mp": 0, "str": 0, "con": 0, "int": 0, "mnd": 0, "lck": 0}
	for key in gear.keys():
		var id: String = String(gear[key])
		if id == "":
			continue
		for k in tot.keys():
			tot[k] += item_stat(id, String(k))
	var sb: Dictionary = set_bonus(gear)   # 방어구 세트 효과 (같은 재질·단계 3부위/5부위)
	for k in sb.keys():
		if tot.has(k):
			tot[k] += int(sb[k])
	var s := {}
	for k in BASE_STAT_KEYS:
		var ks: String = String(k)
		s[ks] = int(base[ks]) + int(floor(float(grow[ks]) * float(level - 1))) + int(tot[ks])
	var out := {}
	for k in BASE_STAT_KEYS:
		out[String(k)] = s[String(k)]
	out["atk"] = int(floor(float(s["str"]) * 0.5)) + int(tot["atk"])
	out["mag"] = int(floor(float(s["int"]) * 0.5)) + int(tot["mag"])
	out["def"] = int(floor(float(s["con"]) * 0.5)) + int(kit.get("def", 0)) + int(tot["def"])
	out["mdef"] = int(floor(float(s["mnd"]) * 0.5)) + int(floor(float(tot["def"]) * ARMOR_MDEF_RATE))
	out["max_hp"] = int(round(float(BASE_HP + (level - 1) * 12) * float(kit.get("hp", 1.0)))) + int(tot["hp"])
	out["max_mp"] = int(round(float(BASE_MP + (level - 1) * 4) * float(kit.get("mp", 1.0)))) + int(tot["mp"]) \
		+ int(floor(float(s["int"]) * 0.5))
	out["max_hp"] = int(out["max_hp"]) + max_up_bonus("hp")   # 생명/마나의 결정
	out["max_mp"] = int(out["max_mp"]) + max_up_bonus("mp")
	out["luck"] = int(s["lck"])
	out["crit"] = minf(0.3, float(s["lck"]) * 0.004) + float(sb.get("crit", 0.0))
	out["mdef"] = int(out["mdef"]) + int(sb.get("mdef", 0))
	if sb.has("atk_rate"):
		out["atk"] = int(round(float(out["atk"]) * (1.0 + float(sb["atk_rate"]))))
	out["dmg_cut"] = float(sb.get("dmg_cut", 0.0))       # 받는 피해 줄이기 (판금 5부위)
	out["mp_cost_rate"] = 1.0 - float(sb.get("mp_cost", 0.0))   # MP 소모 배율 (천 5부위)
	var set_now: Dictionary = armor_set_of(gear)
	out["set_mat"] = String(set_now["mat"])
	out["set_tier"] = int(set_now["tier"])
	out["set_count"] = int(set_now["count"])
	return out


# ---------------------------------------------------------------- 방어구 세트 효과 (2026-12-15)
# 같은 재질 · 같은 단계 방어구(cloth1_helmet ~ plate4_boots, 강화품 +N 포함)를 3부위 / 5부위 입으면 보너스.
# 능력치 보너스는 단계(1~4)를 곱한다. 특수 효과(치명타, MP 소모, 공격력 %, 받는 피해 %)는 단계와 상관없다.
# 상점 한정·몬스터 고유 방어구처럼 번호가 "재질+단계_부위" 꼴이 아닌 것은 세트에 들지 않는다.
const SET_SLOTS := ["helmet", "armor", "pants", "gloves", "boots"]
const ARMOR_SETS := {
	"cloth": {"name": "현자", "p3": {"int": 2, "mp": 6}, "p5": {"mag": 3, "mdef": 2, "mp_cost": 0.25}},
	"leather": {"name": "그림자 사냥꾼", "p3": {"lck": 2, "str": 1}, "p5": {"atk": 2, "crit": 0.06}},
	"mail": {"name": "기사단", "p3": {"str": 1, "con": 1, "hp": 6}, "p5": {"def": 2, "atk_rate": 0.1}},
	"plate": {"name": "철벽", "p3": {"con": 2, "hp": 10}, "p5": {"def": 3, "dmg_cut": 0.12}},
}
const SET_SPECIAL := ["crit", "mp_cost", "atk_rate", "dmg_cut"]   # 단계를 곱하지 않는 값 (비율)
const SET_LABELS := {"str": "힘", "con": "체질", "int": "지능", "mnd": "정신", "lck": "행운", "atk": "공격", "mag": "마법",
	"def": "방어", "mdef": "마방", "hp": "HP", "mp": "MP", "crit": "치명타", "mp_cost": "MP 소모", "atk_rate": "공격력", "dmg_cut": "받는 피해"}


# 세트 방어구면 {"mat": 재질, "tier": 단계}, 아니면 빈 사전
static func set_piece(id: String) -> Dictionary:
	var b: String = base_id(id)
	if b == "" or not b.contains("_"):
		return {}
	var head: String = b.get_slice("_", 0)
	var slot: String = b.get_slice("_", 1)
	if not (slot in SET_SLOTS) or head.length() < 2:
		return {}
	var mat: String = head.left(head.length() - 1)
	var tier: int = head.right(1).to_int()
	if not ARMOR_SETS.has(mat) or tier < 1 or tier > 4:
		return {}
	return {"mat": mat, "tier": tier}


# 지금 장비에서 가장 많이 맞춘 세트: {"mat", "tier", "count"} (없으면 count 0)
static func armor_set_of(gear: Dictionary) -> Dictionary:
	var counts := {}
	for slot in SET_SLOTS:
		var sp: Dictionary = set_piece(String(gear.get(slot, "")))
		if sp.is_empty():
			continue
		var k: String = "%s%d" % [String(sp["mat"]), int(sp["tier"])]
		counts[k] = int(counts.get(k, 0)) + 1
	var best := {"mat": "", "tier": 0, "count": 0}
	for k in counts.keys():
		var ks: String = String(k)
		var n: int = int(counts[k])
		var t: int = ks.right(1).to_int()
		if n > int(best["count"]) or (n == int(best["count"]) and t > int(best["tier"])):
			best = {"mat": ks.left(ks.length() - 1), "tier": t, "count": n}
	return best


# 세트 보너스 합계 (3부위면 p3, 5부위면 p3 + p5)
static func set_bonus(gear: Dictionary) -> Dictionary:
	var out := {}
	var st: Dictionary = armor_set_of(gear)
	var n: int = int(st["count"])
	if n < 3:
		return out
	var tier: int = int(st["tier"])
	var parts: Array = ["p3"]
	if n >= 5:
		parts.append("p5")
	for p in parts:
		var b: Dictionary = ARMOR_SETS[String(st["mat"])][String(p)]
		for k in b.keys():
			var ks: String = String(k)
			if ks in SET_SPECIAL:
				out[ks] = float(out.get(ks, 0.0)) + float(b[k])
			else:
				out[ks] = int(out.get(ks, 0)) + int(b[k]) * tier
	return out


# "현자 세트 (천 2단계)" 같은 이름
static func armor_set_name(mat: String, tier: int) -> String:
	return "%s 세트 (%s %d단계)" % [String(ARMOR_SETS[mat]["name"]), String(ATYPE_LABELS.get(mat, mat)), tier]


# 3부위 / 5부위 효과 한 줄 ("지능 +4  MP +12")
static func set_effect_text(mat: String, tier: int, part: String) -> String:
	var b: Dictionary = ARMOR_SETS[mat][part]
	var bits := PackedStringArray()
	for k in b.keys():
		var ks: String = String(k)
		var label: String = String(SET_LABELS.get(ks, ks))
		if ks in ["mp_cost", "dmg_cut"]:
			bits.append("%s -%d%%" % [label, int(round(float(b[k]) * 100.0))])
		elif ks in SET_SPECIAL:
			bits.append("%s +%d%%" % [label, int(round(float(b[k]) * 100.0))])
		else:
			bits.append("%s +%d" % [label, int(b[k]) * tier])
	return "  ".join(bits)


# ---------------------------------------------------------------- 난이도 (2026-12-15)
# 0 쉬움 / 1 보통 / 2 어려움. 새 게임(타이틀)과 설정에서 고른다. 세이브 키 "difficulty", 설정 [game] difficulty(다음 새 게임 기본값)
# 다른 밸런스(코옵 보스 체력, 방어 공식 등) 위에 배율만 얹는다:
#   taken 플레이어가 받는 피해, enemy_hp 적 체력, boss_hp 보스 체력, xp 얻는 경험치
const DIFFICULTIES := [
	{"name": "쉬움", "taken": 0.6, "enemy_hp": 0.75, "boss_hp": 0.75, "xp": 1.0,
		"desc": "받는 피해 -40%, 적·보스 체력 -25%. 이야기를 가볍게 즐기고 싶을 때 알맞아요"},
	{"name": "보통", "taken": 1.0, "enemy_hp": 1.0, "boss_hp": 1.0, "xp": 1.0,
		"desc": "기본 난이도"},
	{"name": "어려움", "taken": 1.4, "enemy_hp": 1.3, "boss_hp": 1.3, "xp": 1.2, "gold": 1.3, "drop": 1.25,
		"desc": "받는 피해 +40%, 적·보스 체력 +30%, 경험치 +20%, 골드 +30%, 장비 드롭 +25%"},
]
static var DIFFICULTY: int = 1


static func diff(key: String) -> float:
	var d: Dictionary = DIFFICULTIES[clampi(DIFFICULTY, 0, DIFFICULTIES.size() - 1)]
	return float(d.get(key, 1.0))


static func diff_name(level: int = -1) -> String:
	var i: int = DIFFICULTY if level < 0 else level
	return String(DIFFICULTIES[clampi(i, 0, DIFFICULTIES.size() - 1)]["name"])



# 이 아이템이 적에게서 떨어지기 시작하는 구역 (2026-12-13 밸런스).
# ITEMS 의 zone_min 이 있으면 그 값, 없으면 드롭 가중치로 단계를 짐작한다: 2(2단계) -> 2구역, 1(3단계) -> 4구역.
# zone_min 을 적지 않은 아이템은 상점에서 계속 판다 (상점은 ITEMS 의 zone_min 만 본다)
static func drop_zone_min(id: String) -> int:
	var it: Dictionary = ITEMS[id]
	if it.has("zone_min"):
		return int(it["zone_min"])
	var w: int = int(it.get("drop", 0))
	if w == 1:
		return DROP_TIER3_ZONE
	if w == 2:
		return DROP_TIER2_ZONE
	return 1


# 일반 적의 드롭 목록에서 가중치에 따라 하나를 뽑는다.
# chars: 지금 파티가 쓰는 캐릭터들 - 쓸 수 없는 장비는 덜 나온다.
# zone: 지금 구역. 후반 전리품(ITEMS 의 zone_min)은 그 구역부터만 나온다
static func roll_drop(chars: Array = [], zone: int = 1) -> String:
	var total := 0.0
	var weights := {}
	for id in ITEMS.keys():
		var w: float = float(ITEMS[id].get("drop", 0))
		if zone < drop_zone_min(String(id)):
			w = 0.0
		if w > 0.0 and not chars.is_empty() and not usable_by_any(chars, String(id)):
			w *= 0.2
		weights[id] = w
		total += w
	var r := randf() * total
	for id in weights.keys():
		r -= float(weights[id])
		if float(weights[id]) > 0.0 and r <= 0.0:
			return String(id)
	return "iron_sword"


static func slot_color(slot: String) -> Color:
	match slot:
		"weapon":
			return Color(1.0, 0.55, 0.3)
		"shield":
			return Color(0.9, 0.8, 0.4)
		"helmet", "armor", "pants", "gloves", "boots":
			return Color(0.5, 0.7, 1.0)
	return Color(0.6, 1.0, 0.6)


# 등급 색: 점수가 높을수록 회색 -> 초록 -> 파랑 -> 보라 (후반 전설은 주황)
static func rarity_color(id: String) -> Color:
	# 후반 전리품: 8구역 전설은 주황, 6~7구역은 보라
	if ITEMS.has(id) and bool(ITEMS[id].get("relic", false)):
		return Color(0.35, 1.0, 0.85)   # 숨은 유물: 청록
	var zmin: int = int(ITEMS[id].get("zone_min", 0)) if ITEMS.has(id) else 0
	if zmin >= 8:
		return Color(1.0, 0.6, 0.2)
	if zmin > 0:
		return Color(0.8, 0.5, 1.0)
	var s := item_score(id)
	if s < 10.0:
		return Color(0.7, 0.7, 0.75)
	if s < 25.0:
		return Color(0.45, 0.9, 0.5)
	if s < 45.0:
		return Color(0.4, 0.65, 1.0)
	return Color(0.8, 0.5, 1.0)
# ----------------------------------------------------------------

@export var player_id: int = 1
@export var char_id: String = "arden"
@export var move_speed: float = 300.0
@export var jump_velocity: float = -600.0
@export var gravity: float = 1500.0
@export var fall_gravity_mult: float = 1.6   # 내려올 때 중력 배수 (묵직한 낙하)
@export var max_fall_speed: float = 900.0
@export var jump_cut: float = 0.45           # 점프 버튼을 일찍 떼면 상승 속도에 곱함
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.12
@export var base_hp: int = 100   # 1레벨 기본 체력
@export var base_mp: int = 50    # 1레벨 기본 마나
@export var body_color: Color = Color(0.85, 0.85, 0.9)

# 기본 키 설정
const KEYS := {
	1: {"left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "attack": KEY_J,
		"interact": KEY_E, "up": KEY_W, "down": KEY_S, "dodge": KEY_SHIFT, "skill": KEY_K, "switch": KEY_Q, "sub": KEY_L,
		"item": KEY_R, "item_next": KEY_F},
}
# 설정 메뉴에서 바꾼 키 (플레이어 번호 -> {동작: 물리 키코드}). 없는 동작은 KEYS 기본값을 쓴다
static var KEY_BINDS: Dictionary = {}
const KEY_ACTIONS := ["left", "right", "up", "down", "jump", "attack", "skill", "sub", "dodge", "item", "item_next", "interact", "switch"]


static func key_for(pid: int, act: String) -> int:
	if KEY_BINDS.has(pid) and KEY_BINDS[pid].has(act):
		return int(KEY_BINDS[pid][act])
	if KEYS.has(pid):
		return int(KEYS[pid].get(act, 0))
	return 0


# 키 하나를 바꾼다. 이미 등록된 동작이면 InputMap 의 키보드 입력만 바로 갈아 끼운다 (패드·마우스는 그대로)
static func set_key(pid: int, act: String, keycode: int) -> void:
	if not KEY_BINDS.has(pid):
		KEY_BINDS[pid] = {}
	KEY_BINDS[pid][act] = keycode
	var action := StringName("p%d_%s" % [pid, act])
	if not InputMap.has_action(action):
		return   # 아직 등록 전: 등록할 때 key_for 로 이 값을 쓴다
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var nev := InputEventKey.new()
	nev.physical_keycode = keycode as Key
	InputMap.action_add_event(action, nev)


static func reset_keys() -> void:
	for pid in KEYS.keys():
		for act in KEY_ACTIONS:
			set_key(int(pid), String(act), int(KEYS[pid][act]))
	KEY_BINDS.clear()


# 게임패드: 연결된 패드 모두
# A 점프, X 공격, B 회피, Y 특수기(K), RB 저장/상호작용, LB 캐릭터 교체, 십자키/왼쪽 스틱 이동 (위/아래 = W/S)

# ---------------------------------------------------------------- 캐릭터 정의
# basic: 기본 콤보, skills: uplift(위+공격) / thrust(방향+공격, MP) / plunge(공중 아래+공격, MP)
# sp: k / upk / downk 특수기 (MP 소모, cd: 재사용 대기)
# 공격 데이터: active_start~active_end 사이에만 판정이 켜지고, cancel_from 이후에는 다음 공격으로 이어갈 수 있다.
# armor: 공격 중에 맞아도 경직되지 않음, breaker: 부술 수 있는 벽을 부순다, proj: 기본 공격이 탄을 쏜다
const CHARS := {
	"arden": {
		"name": "Arden", "color": Color(0.85, 0.85, 0.9), "hp": 1.0, "mp": 1.0, "speed": 1.0, "jump": 1.0, "def": 0,
		"ranged": "arrow",
		"job": "나이트", "weapons": ["sword", "greatsword"], "armors": ["leather", "mail"], "shield": true, "caster": false,
		"stats": {"str": 6, "con": 6, "int": 4, "mnd": 4, "lck": 4},
		"grow": {"str": 2.0, "con": 2.0, "int": 0.5, "mnd": 0.8, "lck": 0.4}, "key": ["str", "con"],   # 기사: 힘·체질
		"start": {"weapon": "wanderer_sword", "armor": "worn_tunic"},
		"basic": [
			{"duration": 0.30, "active_start": 0.06, "active_end": 0.16, "cancel_from": 0.16,
			 "damage": 10, "knockback": 70.0, "launch": -40.0, "reach": 52.0, "lunge": 220.0, "lunge_time": 0.12},
			{"duration": 0.30, "active_start": 0.06, "active_end": 0.16, "cancel_from": 0.16,
			 "damage": 10, "knockback": 80.0, "launch": -40.0, "reach": 52.0, "lunge": 220.0, "lunge_time": 0.12},
			{"duration": 0.58, "active_start": 0.12, "active_end": 0.30, "cancel_from": 0.58,
			 "damage": 18, "knockback": 340.0, "launch": -260.0, "reach": 64.0, "lunge": 300.0, "lunge_time": 0.15},
		],
		"skills": {
			"uplift": {"duration": 0.45, "active_start": 0.08, "active_end": 0.20, "cancel_from": 0.28,
				"damage": 14, "knockback": 30.0, "launch": -480.0, "reach": 50.0, "extra_up": 44.0,
				"lunge": 0.0, "lunge_time": 0.0, "hop": -300.0, "cost": 0},
			"thrust": {"duration": 0.40, "active_start": 0.05, "active_end": 0.26, "cancel_from": 0.32,
				"damage": 20, "knockback": 300.0, "launch": -100.0, "reach": 84.0, "extra_up": 0.0,
				"lunge": 640.0, "lunge_time": 0.22, "hop": 0.0, "cost": 30, "pierce": true, "iframes": 0.26},
			"plunge": {"type": "plunge", "duration": 1.2, "active_start": 0.0, "active_end": 0.0, "cancel_from": 9.0,
				"damage": 16, "knockback": 220.0, "launch": -220.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
				"cost": 20, "radius": 100.0},
		},
		"sp": {
			"k": {"type": "proj"},   # 실제 탄은 RANGED 표에서 (캐릭터 기본 또는 장비로 변경)
			"upk": {"type": "guard", "mp": 20, "cd": 6.0, "radius": 220.0, "mult": 0.5, "duration": 4.0},
			"downk": {"type": "parry", "mp": 8, "cd": 2.0, "duration": 0.5, "damage": 20},
		},
	},
	"borg": {
		"name": "Borg", "color": Color(0.78, 0.58, 0.42), "hp": 1.4, "mp": 0.8, "speed": 0.85, "jump": 0.95, "def": 2,
		"ranged": "throwing_axe",
		"job": "워리어", "weapons": ["greatsword", "axe", "mace"], "armors": ["mail", "plate"], "shield": true, "caster": false,
		"stats": {"str": 9, "con": 8, "int": 2, "mnd": 3, "lck": 3},
		"grow": {"str": 2.5, "con": 2.5, "int": 0.2, "mnd": 0.4, "lck": 0.2}, "key": ["str", "con"],   # 전사: 힘·체질
		"start": {"weapon": "rusty_axe", "armor": "rusty_mail"},
		"basic": [
			{"duration": 0.50, "active_start": 0.16, "active_end": 0.30, "cancel_from": 0.30,
			 "damage": 16, "knockback": 160.0, "launch": -30.0, "reach": 62.0, "lunge": 140.0, "lunge_time": 0.15,
			 "breaker": true, "armor": true},
			{"duration": 0.65, "active_start": 0.20, "active_end": 0.36, "cancel_from": 0.65,
			 "damage": 26, "knockback": 320.0, "launch": -160.0, "reach": 72.0, "lunge": 160.0, "lunge_time": 0.20,
			 "breaker": true, "armor": true},
		],
		"skills": {
			"uplift": {"duration": 0.60, "active_start": 0.14, "active_end": 0.28, "cancel_from": 0.35,
				"damage": 18, "knockback": 30.0, "launch": -380.0, "reach": 56.0, "extra_up": 40.0,
				"lunge": 0.0, "lunge_time": 0.0, "hop": -200.0, "cost": 0, "breaker": true, "armor": true},
			"thrust": {"duration": 0.55, "active_start": 0.06, "active_end": 0.32, "cancel_from": 0.40,
				"damage": 22, "knockback": 420.0, "launch": -80.0, "reach": 58.0, "extra_up": 0.0,
				"lunge": 520.0, "lunge_time": 0.28, "hop": 0.0, "cost": 25, "breaker": true, "armor": true},
			"plunge": {"type": "plunge", "duration": 1.2, "active_start": 0.0, "active_end": 0.0, "cancel_from": 9.0,
				"damage": 26, "knockback": 260.0, "launch": -260.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
				"cost": 25, "radius": 130.0, "breaker": true},
		},
		"sp": {
			"k": {"type": "proj"},   # 실제 탄은 RANGED 표에서 (캐릭터 기본 또는 장비로 변경)
			"upk": {"type": "guard", "mp": 15, "cd": 8.0, "radius": 0.0, "mult": 0.3, "duration": 3.0, "taunt_radius": 420.0, "taunt_time": 3.0},
			"downk": {"type": "proj", "mp": 15, "cd": 1.0, "damage": 24, "speed": 380.0, "life": 1.2,
				"pierce": true, "homing": false, "ground": true, "size": 18.0, "color": Color(1.0, 0.6, 0.25)},
		},
	},
	"lisel": {
		"name": "Lisel", "color": Color(0.72, 0.58, 0.95), "hp": 0.85, "mp": 1.6, "speed": 1.0, "jump": 1.0, "def": 0,
		"ranged": "magic_bolt",
		"job": "메이지", "weapons": ["staff", "wand"], "armors": ["cloth"], "shield": false, "caster": true,
		"stats": {"str": 2, "con": 4, "int": 10, "mnd": 8, "lck": 5},
		"grow": {"str": 0.2, "con": 0.6, "int": 2.5, "mnd": 2.0, "lck": 0.4}, "key": ["int", "mnd"],   # 마법사: 지능·정신력
		"start": {"weapon": "apprentice_wand", "armor": "novice_robe"},
		"basic": [
			{"duration": 0.35, "active_start": 0.08, "active_end": 0.08, "cancel_from": 0.20,
			 "damage": 8, "knockback": 40.0, "launch": -20.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
			 "proj": {"speed": 520.0, "life": 0.6, "pierce": false, "size": 10.0, "color": Color(0.8, 0.55, 1.0)}},
			{"duration": 0.35, "active_start": 0.08, "active_end": 0.08, "cancel_from": 0.20,
			 "damage": 8, "knockback": 40.0, "launch": -20.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
			 "proj": {"speed": 520.0, "life": 0.6, "pierce": false, "size": 10.0, "color": Color(0.8, 0.55, 1.0)}},
			{"duration": 0.50, "active_start": 0.12, "active_end": 0.12, "cancel_from": 0.50,
			 "damage": 14, "knockback": 220.0, "launch": -120.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
			 "proj": {"speed": 480.0, "life": 0.8, "pierce": true, "size": 15.0, "color": Color(0.9, 0.6, 1.0)}},
		],
		"skills": {
			"uplift": {"duration": 0.50, "active_start": 0.12, "active_end": 0.28, "cancel_from": 0.30,
				"damage": 16, "knockback": 20.0, "launch": -400.0, "reach": 60.0, "extra_up": 70.0,
				"lunge": 0.0, "lunge_time": 0.0, "hop": 0.0, "cost": 0},
			"thrust": {"duration": 0.50, "active_start": 0.08, "active_end": 0.26, "cancel_from": 0.32,
				"damage": 20, "knockback": 200.0, "launch": -80.0, "reach": 170.0, "extra_up": 0.0, "spell": true,
				"lunge": 0.0, "lunge_time": 0.0, "hop": 0.0, "cost": 25},
			"plunge": {"type": "plunge", "duration": 1.2, "active_start": 0.0, "active_end": 0.0, "cancel_from": 9.0,
				"damage": 18, "knockback": 200.0, "launch": -240.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
				"cost": 20, "radius": 110.0},
		},
		"sp": {
			"k": {"type": "proj"},   # 실제 탄은 RANGED 표에서 (캐릭터 기본 또는 장비로 변경)
			"upk": {"type": "fall"},   # 위+K·아래+K 는 지팡이 속성 기술 (ELEMENT_SKILLS)
			"downk": {"type": "wall"},
			"updodge": {"type": "blink", "mp": 8, "cd": 1.0, "dist": 190.0},   # 위+회피: 순간이동
			"upsub": {"type": "heal", "mp": 25, "cd": 4.0, "radius": 260.0, "amount": 30},   # 위+서브웨폰: 회복
		},
	},
	"ian": {
		"name": "Ian", "color": Color(0.60, 0.85, 0.62), "hp": 0.85, "mp": 1.0, "speed": 1.2, "jump": 1.05, "def": 0,
		"ranged": "dagger",
		"job": "도적", "weapons": ["dagger", "sword"], "armors": ["cloth", "leather"], "shield": false, "caster": false,
		"stats": {"str": 5, "con": 4, "int": 4, "mnd": 4, "lck": 9},
		"grow": {"str": 1.8, "con": 0.8, "int": 0.4, "mnd": 0.5, "lck": 2.0}, "key": ["str", "lck"],   # 도적: 힘·행운
		"start": {"weapon": "rusty_dagger", "armor": "worn_tunic"},
		"wall_climb": true,
		"basic": [
			{"duration": 0.22, "active_start": 0.04, "active_end": 0.12, "cancel_from": 0.12,
			 "damage": 6, "knockback": 50.0, "launch": -20.0, "reach": 46.0, "lunge": 200.0, "lunge_time": 0.08},
			{"duration": 0.22, "active_start": 0.04, "active_end": 0.12, "cancel_from": 0.12,
			 "damage": 6, "knockback": 50.0, "launch": -20.0, "reach": 46.0, "lunge": 200.0, "lunge_time": 0.08},
			{"duration": 0.22, "active_start": 0.04, "active_end": 0.12, "cancel_from": 0.12,
			 "damage": 6, "knockback": 50.0, "launch": -20.0, "reach": 46.0, "lunge": 200.0, "lunge_time": 0.08},
			{"duration": 0.38, "active_start": 0.06, "active_end": 0.18, "cancel_from": 0.38,
			 "damage": 10, "knockback": 220.0, "launch": -140.0, "reach": 52.0, "lunge": 260.0, "lunge_time": 0.10},
		],
		"skills": {
			"uplift": {"duration": 0.40, "active_start": 0.06, "active_end": 0.18, "cancel_from": 0.22,
				"damage": 10, "knockback": 20.0, "launch": -300.0, "reach": 46.0, "extra_up": 50.0,
				"lunge": 0.0, "lunge_time": 0.0, "hop": -380.0, "cost": 0},
			"thrust": {"duration": 0.40, "active_start": 0.04, "active_end": 0.22, "cancel_from": 0.28,
				"damage": 14, "knockback": 200.0, "launch": -100.0, "reach": 70.0, "extra_up": 0.0,
				"lunge": 760.0, "lunge_time": 0.20, "hop": 0.0, "cost": 20, "pierce": true, "iframes": 0.22},
			"plunge": {"type": "plunge", "duration": 1.2, "active_start": 0.0, "active_end": 0.0, "cancel_from": 9.0,
				"damage": 14, "knockback": 180.0, "launch": -220.0, "reach": 0.0, "lunge": 0.0, "lunge_time": 0.0,
				"cost": 15, "radius": 70.0},
		},
		"sp": {
			"k": {"type": "proj"},   # 실제 탄은 RANGED 표에서 (캐릭터 기본 또는 장비로 변경)
			"upk": {"type": "smoke", "mp": 15, "cd": 8.0, "radius": 200.0, "duration": 1.6},
			"downk": {"type": "trap", "mp": 12, "cd": 3.0, "damage": 5, "duration": 6.0},
		},
	},
}

const MAX_LEVEL := 30
const MIN_DAMAGE_RATE := 0.25   # 방어력이 아무리 높아도 받는 피해의 25%는 들어온다 (2026-12-12 밸런스)
const MIN_TOTAL_RATE := 0.2     # 난이도·세트·방어를 다 합쳐도 원래 피해의 20%는 들어온다 (2026-12-16)
const DEF_SCALE := 80.0         # 받는 피해 = 피해 x 80 / (80 + 방어력). 방어력 80이면 절반 (2026-12-13 밸런스, 빼기 방식에서 비율 방식으로)
const ARMOR_MDEF_RATE := 0.34   # 장비 방어력의 약 1/3이 마법 방어에도 더해진다
const DROP_TIER2_ZONE := 2      # 2단계 장비(드롭 가중치 2)가 적에게서 떨어지기 시작하는 구역
const DROP_TIER3_ZONE := 4      # 3단계 장비(드롭 가중치 1)가 적에게서 떨어지기 시작하는 구역
const STAT_LABEL_KO := {"str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운"}
const DASH_SPEED := 760.0           # 대시 능력을 얻으면 회피가 대시로 바뀐다 (약 180px)
const DASH_DURATION := 0.24
const DOUBLE_JUMP_POWER := 0.95     # 이단 점프의 힘 (첫 점프 대비)
const MP_REGEN := 3.0               # 초당 MP 회복
const SKILL_MP_RATE := 0.5          # 기술(돌진 찌르기·내려찍기) MP 소모 = 기술 표 "cost" x 이 값 (기력 바를 없애며 MP로 옮김)
const HIT_MP := 1                   # 근접 공격이 맞을 때마다 차는 MP (콤보가 높으면 +1, +2)
const PARRY_MP := 5                 # 받아치기에 성공하면 차는 MP
const DODGE_DURATION := 0.22        # 회피(구르기) 지속 시간
const DODGE_SPEED := 520.0          # 회피 속도 (약 115px 이동)
const DODGE_COOLDOWN := 0.55        # 다시 회피할 수 있을 때까지 시간
const DODGE_INVINCIBLE := 0.30      # 회피 중 무적 시간
const SLIDE_SPEED := 620.0          # 슬라이드 능력: S + 회피로 낮게 미끄러진다 (한 칸 높이 통로를 지나감)
const SLIDE_DURATION := 0.42
const CRAWL_SPEED := 140.0          # 낮은 통로 안에서 기어가는 속도 (일어설 자리가 없으면 계속 엎드려 있다)
const TAP_TIME := 0.25              # 방향키를 누른 직후 이 시간 안에 공격하면 '방향 + 공격'
# 걷기 / 달리기: 방향키를 그냥 누르면 걷고, 같은 방향을 빠르게 두 번 누르면(두 번째는 누른 채로) 달린다
const WALK_RATE := 0.72             # 걷기 속도 = move_speed x 이 값
const RUN_RATE := 1.12              # 달리기 속도
const DOUBLE_TAP := 0.3             # 두 번 누르기 사이 최대 시간
var _running := false
var _last_tap_dir := 0
var _last_tap_at := -10.0
const BUFFER_TIME := 0.15           # 공격 입력 선행
const ASSIST_RANGE := 160.0         # 공격 시작 시 이 거리 안의 적 쪽으로 자동으로 돌아봄
const COMBO_TIMEOUT := 1.5          # 이 시간 동안 못 맞히면 콤보가 끊긴다
const PLATFORM_LAYER := 8           # 얇은 발판 충돌 층 (room.gd 와 같은 값)
const VEIL_LAYER := 16              # 그림자 장막(Z) 충돌 층 (room.gd 와 같은 값). 대시하는 동안만 빠진다
const STAIR_LAYER := 32             # 계단(/ \\) 충돌 층 (room.gd 와 같은 값). 계단을 탈 때만 켠다 (_update_stair_mask)
const AIR_HOP_MULT := 0.5           # 공중 올려베기의 점프는 한 번 떠 있는 동안 한 번만, 절반 힘으로 (올려베기 연타로 벽을 넘지 못하게)
const DROP_TIME := 0.22             # S+점프로 발판 아래로 내려갈 때 발판 충돌을 꺼 두는 시간

var hp: int = 100
var max_hp: int = 100
var max_mp: int = 50
var atk: int = 0
var mag: int = 0         # 마법 공격력 (지능 기반)
var defense: int = 0
var mdef: int = 0        # 마법 방어력 (정신력 기반)
var luck: int = 0        # 행운 LCK
var crit: float = 0.0    # 치명타 확률
var set_dmg_cut: float = 0.0    # 방어구 세트: 받는 피해 줄이기 (0.12 = -12%)
var set_mp_rate: float = 1.0    # 방어구 세트: MP 소모 배율
var _set_shown: String = ""     # 마지막으로 알려 준 세트 효과 (바뀔 때만 안내)
var stats: Dictionary = {}   # 힘/체질/지능/정신력/행운 등 최종 능력치
var level: int = 1
var level_gains: String = ""   # 마지막 레벨업에서 오른 능력치 (main 이 안내문에 붙인다)
var xp: int = 0
var mp: int = 50
var combo_count: int = 0
var _drop_time: float = 0.0   # 발판 아래로 내려가는 중 남은 시간
var facing: int = 1
var equipment: Dictionary = {}   # 지금 캐릭터의 장비 (GEAR 보관함과 같은 사전)
var abilities: Dictionary = {"dash": false, "double_jump": false, "air_dash": false, "glide": false, "seal_break": false, "key": false, "wall_climb": false, "slide": false, "grapple": false, "dive": false}

var attacking: bool = false
var atk_kind: String = "basic"    # "basic" 또는 기술 이름
var atk_index: int = 0            # 기본 공격일 때 몇 타인지
var atk_data: Dictionary = {}
var atk_time: float = 0.0
var buffer: float = 0.0
var stun: float = 0.0
var invincible: float = 0.0
var is_down: bool = false   # 쓰러진 상태 (코옵에서 동료가 살아 있으면 잠시 뒤 부활)
var dodge_time: float = 0.0
var dodge_cooldown: float = 0.0
var _dodge_inv: float = 0.0   # 회피 무적이 남은 시간: 이동안 적 투사체가 사라지지 않고 몸을 통과한다 (dodges_shots)
var parry_time: float = 0.0
var guard_time: float = 0.0
var guard_mult: float = 1.0
var spawn_point: Vector2 = Vector2.ZERO

var _kit: Dictionary = {}
var _buffered_kind: String = "basic"
var _buffered_face: int = 0   # 공격 입력 때 기억한 방향 (-1 왼쪽, 1 오른쪽, 0 없음)
var _fx_done: bool = false
var _melee_fx_on: bool = false   # 이번 공격의 베기 이펙트(시트)가 떴으면 _draw 의 도형 궤적은 그리지 않는다
var _combo_timer: float = 0.0
var _hit_list: Array = []
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _prev_dir: float = 0.0
var _tap_timer: float = 0.0
var _tap_dir: int = 0
var _dodge_dir: int = 1
var _dodge_speed: float = 520.0
var _air_dashes: int = 0
var _double_used: bool = false
var _air_hop_used: bool = false   # 이번 공중 체공 중 올려베기 점프를 썼는지
var _in_veil: bool = false        # 그림자 장막과 겹쳐 있는지 (지나가는 중)
var _wall_lock: float = 0.0
var _crouched: bool = false       # 슬라이드 중이거나 낮은 통로 안에 엎드려 있는지 (몸 충돌이 낮아진다)
var _slide_time: float = 0.0
var _slide_dir: int = 1
var _body_shape: CollisionShape2D = null
var _body_rect: RectangleShape2D = null
var _parry_damage: int = 20
var _sp_cd: Dictionary = {}
var _mp_acc: float = 0.0
var _spr: Sprite2D = null        # 도트 스프라이트 (시트가 있으면 도형 대신 사용)
var _spr_char: String = ""
var _hd := false                  # 새 그림체 시트(assets/sprites/hd)를 쓰는 중인지
var _pal_applied: int = -1   # 스프라이트에 씌운 팔레트 번호 (캐릭터 색 바꾸기)
var _anim_t: float = 0.0
var buffs: Dictionary = {}       # 물약 강화 (BUFFS 이름 -> 남은 초)
var _buff_fx: Dictionary = {}    # 강화 이름 -> 발밑 이펙트 노드
var statuses: Dictionary = {}    # 걸린 상태 이상 (room.gd STATUS_INFO). apply_status / clear_status / has_status
var _status_fx: Dictionary = {}  # 상태 이상 이펙트 노드
var _shoot_pose: float = 0.0     # 원거리 발사 자세를 보여 줄 남은 시간
var _act_left: StringName
var _act_right: StringName
var _act_jump: StringName
var _act_attack: StringName
var _act_interact: StringName
var _act_up: StringName
var _act_down: StringName
var _act_dodge: StringName
var _act_skill: StringName
var _act_switch: StringName
var _act_sub: StringName      # 서브웨폰 (L, 패드 RT)
var _sub_cd: float = 0.0      # 서브웨폰 재사용 대기
var _act_item: StringName     # 소모품 사용 (R, 패드 LT)
var _act_item_next: StringName   # 소모품 고르기 (F, 패드 L3)
var _item_cd: float = 0.0
var pouch_sel: String = "potion"   # 이 플레이어가 고른 소모품 (HUD 에 보인다)
static var _reg_done: Dictionary = {}  # 입력 등록이 끝난 플레이어 번호
# 테스트용 무적 (F4로 켜고 끔). 모든 플레이어에게 함께 적용된다. 켜 둔 동안 하트·MP 를 쓰지 않고 더 빨리 움직인다
const GOD_KEY: Key = KEY_F4
const GOD_SPEED := 1.6   # 무적 중 걷기·달리기 속도 배율
static var god_mode: bool = false
static var _god_frame: int = -1
static var _god_font: SystemFont = null


func _ready() -> void:
	_act_left = StringName("p%d_left" % player_id)
	_act_right = StringName("p%d_right" % player_id)
	_act_jump = StringName("p%d_jump" % player_id)
	_act_attack = StringName("p%d_attack" % player_id)
	_act_interact = StringName("p%d_interact" % player_id)
	_act_up = StringName("p%d_up" % player_id)
	_act_down = StringName("p%d_down" % player_id)
	_act_dodge = StringName("p%d_dodge" % player_id)
	_act_skill = StringName("p%d_skill" % player_id)
	_act_switch = StringName("p%d_switch" % player_id)
	_act_sub = StringName("p%d_sub" % player_id)
	_act_item = StringName("p%d_item" % player_id)
	_act_item_next = StringName("p%d_item_next" % player_id)
	_register_actions()

	add_to_group("players")
	collision_layer = 2  # 플레이어
	collision_mask = 1 | PLATFORM_LAYER   # 땅과 얇은 발판만 충돌 (적과는 겹쳐서 지나감)
	# 계단(45도 경사)을 걸어 오르내릴 수 있게: 바닥으로 보는 각도를 조금 넉넉하게, 내려갈 때 경사면에 붙어 있게
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 18.0
	floor_constant_speed = true

	if not CHARS.has(char_id):
		char_id = "arden"
	_kit = CHARS[char_id]
	equipment = gear_of(char_id)
	body_color = _kit["color"]
	recalc_stats()
	hp = max_hp
	mp = max_mp
	spawn_point = global_position

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 56)
	shape.shape = rect
	add_child(shape)
	_body_shape = shape
	_body_rect = rect

	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	combo_changed.emit(0)
	_emit_xp()
	stats_changed.emit()


# 테스트용 무적 키: 플레이어가 여럿이어도 한 번만 켜고 끈다
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not OS.is_debug_build():
		return   # 배포판(릴리스 내보내기)에서는 테스트 키를 막는다
	if not k.pressed or k.echo or k.keycode != GOD_KEY:
		return
	var frame: int = Engine.get_process_frames()
	if _god_frame == frame:
		return
	_god_frame = frame
	god_mode = not god_mode
	print("[테스트] 무적 ", "켜짐" if god_mode else "꺼짐")
	get_tree().call_group("players", "queue_redraw")


func _register_actions() -> void:
	if _reg_done.has(player_id):
		return
	_reg_done[player_id] = true

	if KEYS.has(player_id):
		var keys: Dictionary = {}
		for act in KEY_ACTIONS:
			keys[act] = key_for(player_id, String(act))   # 설정에서 바꾼 키가 있으면 그것
		_add_key_action(_act_left, keys["left"])
		_add_key_action(_act_right, keys["right"])
		_add_key_action(_act_jump, keys["jump"])
		_add_key_action(_act_attack, keys["attack"])
		_add_key_action(_act_interact, keys["interact"])
		_add_key_action(_act_up, keys["up"])
		_add_key_action(_act_down, keys["down"])
		_add_key_action(_act_dodge, keys["dodge"])
		_add_key_action(_act_skill, keys["skill"])
		_add_key_action(_act_switch, keys["switch"])
		_add_key_action(_act_sub, keys["sub"])
		_add_key_action(_act_item, keys["item"])
		_add_key_action(_act_item_next, keys["item_next"])
	# 1번 플레이어는 마우스 왼쪽 클릭으로도 공격
	if player_id == 1:
		var mev := InputEventMouseButton.new()
		mev.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event(_act_attack, mev)

	# 게임패드: 연결된 패드 모두 (-1 = 모든 장치)
	var dev := -1
	_pad_button(_act_jump, dev, JOY_BUTTON_A)
	_pad_button(_act_attack, dev, JOY_BUTTON_X)
	_pad_button(_act_dodge, dev, JOY_BUTTON_B)
	_pad_button(_act_skill, dev, JOY_BUTTON_Y)
	_pad_button(_act_interact, dev, JOY_BUTTON_RIGHT_SHOULDER)
	_pad_button(_act_switch, dev, JOY_BUTTON_LEFT_SHOULDER)
	_pad_button(_act_left, dev, JOY_BUTTON_DPAD_LEFT)
	_pad_button(_act_right, dev, JOY_BUTTON_DPAD_RIGHT)
	_pad_button(_act_up, dev, JOY_BUTTON_DPAD_UP)
	_pad_button(_act_down, dev, JOY_BUTTON_DPAD_DOWN)
	_pad_axis(_act_left, dev, JOY_AXIS_LEFT_X, -1.0)
	_pad_axis(_act_right, dev, JOY_AXIS_LEFT_X, 1.0)
	_pad_axis(_act_up, dev, JOY_AXIS_LEFT_Y, -1.0)
	_pad_axis(_act_down, dev, JOY_AXIS_LEFT_Y, 1.0)
	_pad_axis(_act_sub, dev, JOY_AXIS_TRIGGER_RIGHT, 1.0)   # 서브웨폰: RT
	_pad_axis(_act_item, dev, JOY_AXIS_TRIGGER_LEFT, 1.0)   # 소모품 사용: LT
	_pad_button(_act_item_next, dev, JOY_BUTTON_LEFT_STICK)   # 소모품 고르기: L3


func _pad_button(action: StringName, dev: int, button: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadButton.new()
	ev.device = dev
	ev.button_index = button as JoyButton
	InputMap.action_add_event(action, ev)


func _pad_axis(action: StringName, dev: int, axis: int, value: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventJoypadMotion.new()
	ev.device = dev
	ev.axis = axis as JoyAxis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)


func _add_key_action(action: StringName, keycode: int) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode as Key
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- 매 프레임
func _physics_process(delta: float) -> void:
	_update_sprite(delta)
	if not statuses.is_empty() or not _status_fx.is_empty():
		_update_status(delta)
	stun = maxf(stun - delta, 0.0)
	_tick_trade(delta)
	if _charge != "" and (stun > 0.0 or dodge_time > 0.0 or attacking or _crouched or is_down or hp <= 0):
		_end_charge()   # 맞거나 구르거나 휘두르면 영창이 끊긴다 (MP 는 아직 쓰지 않았다)
	invincible = maxf(invincible - delta, 0.0)
	_contact_safe_t = maxf(_contact_safe_t - delta, 0.0)
	# 발판에서 내려가는 중: 잠깐 지나면 다시 발판을 밟을 수 있다
	if _drop_time > 0.0:
		_drop_time -= delta
		if _drop_time <= 0.0:
			collision_mask = 1 | PLATFORM_LAYER
	_update_veil_mask()
	_update_stair_mask()
	parry_time = maxf(parry_time - delta, 0.0)
	guard_time = maxf(guard_time - delta, 0.0)
	_guard_pose = maxf(_guard_pose - delta, 0.0)
	if _guard_cast > 0.0:
		var cast_was: float = _guard_cast
		_guard_cast = maxf(_guard_cast - delta, 0.0)
		if attacking or dodge_time > 0.0 or stun > 0.0 or _shoot_pose > 0.0 or not is_on_floor() or absf(velocity.x) > 20.0:
			_guard_cast = 0.0
		elif cast_was > GUARD_CAST_PLANT and _guard_cast <= GUARD_CAST_PLANT:
			var seal: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "hit_magic", global_position + Vector2(float(facing) * 13.0, 22.0), facing < 0, 0.55)   # 검을 꽂은 자리에서 퍼지는 푸른 파동
			if seal != null:
				seal.self_modulate = Color(0.6, 0.82, 1.0)
			RoomFx.sfx("parry", 0.5, -8.0)
	_wall_lock = maxf(_wall_lock - delta, 0.0)
	_swamp_time = maxf(_swamp_time - delta, 0.0)
	_water_time = maxf(_water_time - delta, 0.0)
	_deep_time = maxf(_deep_time - delta, 0.0)
	_stroke_cd = maxf(_stroke_cd - delta, 0.0)
	for k in _sp_cd.keys():
		_sp_cd[k] = maxf(_sp_cd[k] - delta, 0.0)
	_sub_cd = maxf(_sub_cd - delta, 0.0)
	_item_cd = maxf(_item_cd - delta, 0.0)
	if not buffs.is_empty():
		_update_buffs(delta)

	if dodge_time > 0.0:
		modulate.a = 0.45
	elif invincible > 0.0 and int(invincible * 20.0) % 2 == 0:
		modulate.a = 0.4
	else:
		modulate.a = 1.0

	# 콤보 유지 시간
	if combo_count > 0:
		_combo_timer -= delta
		if _combo_timer <= 0.0:
			_set_combo(0)

	# MP 자연 회복 (무적 중에는 늘 가득)
	if god_mode and mp < max_mp:
		_add_mp(max_mp)
	if mp < max_mp:
		_mp_acc += MP_REGEN * delta
		if _mp_acc >= 1.0:
			var gain := int(_mp_acc)
			_mp_acc -= float(gain)
			mp = mini(mp + gain, max_mp)
			mp_changed.emit(mp, max_mp)

	var has_input := InputMap.has_action(_act_left)
	var wall_climber: bool = bool(_kit.get("wall_climb", false)) or bool(abilities.get("wall_climb", false))   # 이안은 처음부터, 다른 캐릭터는 벽 타기 능력을 얻으면
	var on_wall := is_on_wall() and not is_on_floor()

	# 중력 (내려올 때는 더 빠르게 떨어진다)
	if not is_on_floor():
		var g := gravity
		if velocity.y > 0.0:
			g *= fall_gravity_mult
		if _water_time > 0.0 and _diver():
			# 심연 잠수: 물속에서 위아래로 자유롭게 헤엄친다 (W 오르기, S 가라앉기, 아무것도 안 누르면 천천히 가라앉는다)
			var vy_target: float = DIVE_SINK
			if has_input and Input.is_action_pressed(_act_up):
				vy_target = -DIVE_SPEED
			elif has_input and Input.is_action_pressed(_act_down):
				vy_target = DIVE_SPEED
			if _stroke_cd <= 0.0:   # 헤엄 직후(점프로 튀어 오르는 중)는 건드리지 않는다
				velocity.y = move_toward(velocity.y, vy_target, DIVE_ACCEL * delta)
			_dive_trail(delta)
		elif _water_time > 0.0:
			# 물속: 사람이라 천천히 가라앉는다 (중력이 약하고 떨어지는 속도도 느리다)
			velocity.y = minf(velocity.y + g * WATER_GRAVITY * delta, WATER_MAX_FALL) if velocity.y < WATER_MAX_FALL else move_toward(velocity.y, WATER_MAX_FALL, 2400.0 * delta)
			if _deep_time > 0.0:
				# 깊은 물(v): 잠수 능력이 없으면 물살에 떠밀려 올라온다
				velocity.y = move_toward(velocity.y, -DEEP_BUOY, DEEP_BUOY_ACCEL * delta)
				if not _deep_warned:
					_deep_warned = true
					notice.emit("The water is too deep - something pushes you back up...  (Abyss Dive)")
		else:
			velocity.y = minf(velocity.y + g * delta, max_fall_speed)
		# 활공: 떨어지는 동안 점프를 누르고 있으면 천천히 내려온다
		if bool(abilities.get("glide", false)) and has_input and velocity.y > 90.0 and Input.is_action_pressed(_act_jump):
			velocity.y = 90.0
		# 이안의 벽 타기: 벽에 붙으면 천천히 미끄러진다
		if wall_climber and on_wall and velocity.y > 90.0:
			velocity.y = 90.0
	elif _water_time > 0.0 and _diver() and has_input and Input.is_action_pressed(_act_up):
		# 심연 잠수: 물 밑바닥에 서 있어도 W 로 바로 떠오른다
		velocity.y = -DIVE_SPEED * 0.6

	var dir := 0.0
	if has_input:
		dir = Input.get_axis(_act_left, _act_right)
		# 스틱의 미세한 기울기는 무시하고 좌/우 두 방향으로만 쓴다
		if absf(dir) < 0.5:
			dir = 0.0
		else:
			dir = signf(dir)

	# 방향키를 새로 누른 순간을 기억해 둔다 ('방향 + 공격' 기술 판정용)
	if dir != 0.0 and dir != _prev_dir:
		_tap_timer = TAP_TIME
		_tap_dir = int(dir)
		# 같은 방향 두 번 → 달리기
		var now := float(Time.get_ticks_msec()) / 1000.0
		_running = int(dir) == _last_tap_dir and now - _last_tap_at <= DOUBLE_TAP
		_last_tap_dir = int(dir)
		_last_tap_at = now
	var since_tap: float = float(Time.get_ticks_msec()) / 1000.0 - _last_tap_at
	if is_on_floor() and (dir == 0.0 or (absf(velocity.x) < 20.0 and since_tap > 0.2 and dodge_time <= 0.0 and not attacking)):
		_running = false   # 방향키를 떼거나 벽에 막혀 멈추면 걷기로 (공중에서는 달리던 속도 유지)
	_prev_dir = dir
	_tap_timer = maxf(_tap_timer - delta, 0.0)

	# 공격 입력은 짧게 저장해 둔다 (입력 선행). 어떤 기술 입력이었는지도 함께 기억한다.
	buffer = maxf(buffer - delta, 0.0)
	if has_input and Input.is_action_just_pressed(_act_attack):
		buffer = BUFFER_TIME
		_buffered_kind = _read_skill_input()
		# 공격 버튼을 누른 순간 누르고 있던(또는 방금 눌렀던) 방향을 기억해 두었다가 다음 타에 적용한다
		_buffered_face = 0
		var held_dir: float = Input.get_axis(_act_left, _act_right)
		if absf(held_dir) > 0.3:
			_buffered_face = 1 if held_dir > 0.0 else -1
		elif _tap_timer > 0.0:
			_buffered_face = _tap_dir

	# 점프 여유: 코요테 타임과 점프 입력 선행
	if is_on_floor():
		_coyote = coyote_time
		_air_dashes = 0
		_double_used = false
		_air_hop_used = false
	else:
		_coyote = maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if has_input and Input.is_action_just_pressed(_act_jump):
		_jump_buffer = jump_buffer_time

	# 갈고리 사슬: 공중에서 고리 가까이 E 로 걸고, 매달린 동안은 흔들기만 한다
	_grapple_cd = maxf(_grapple_cd - delta, 0.0)
	_fling = maxf(_fling - delta, 0.0)
	if is_on_floor():
		_fling = 0.0
	if _grappling and (stun > 0.0 or is_down):
		_end_grapple()
	if bool(abilities.get("grapple", false)) and has_input:
		if _grappling:
			if _update_grapple(delta, dir):
				queue_redraw()
				return
		else:
			_update_hook_target()
			if _hook_ok and not is_on_floor() and _grapple_cd <= 0.0 and dodge_time <= 0.0 and stun <= 0.0 \
					and _water_time <= 0.0 and not _crouched and Input.is_action_just_pressed(_act_interact):
				_start_grapple()
				queue_redraw()
				return
	elif _hook_ok:
		_hook_ok = false
		queue_redraw()

	# 피격 경직 중에는 조작 불가
	if stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		move_and_slide()
		queue_redraw()
		return

	# 회피(구르기) / 대시: 짧은 시간 무적. 공격 후딜 중에도 사용할 수 있다
	dodge_cooldown = maxf(dodge_cooldown - delta, 0.0)
	_dodge_inv = maxf(_dodge_inv - delta, 0.0)
	# 리젤 위+회피: 순간이동 (구르기 대신)
	var blinked: bool = false
	if has_input and not _crouched and Input.is_action_just_pressed(_act_dodge) and Input.is_action_pressed(_act_up) and (_kit["sp"] as Dictionary).has("updodge"):
		blinked = true
		_try_special("updodge")
	# 슬라이드: 땅에서 S(아래) + 회피. 몸을 낮춰 한 칸 높이 통로로 미끄러져 들어간다
	if has_input and not _crouched and bool(abilities.get("slide", false)) and is_on_floor() and not attacking \
			and Input.is_action_just_pressed(_act_dodge) and Input.is_action_pressed(_act_down) \
			and dodge_cooldown <= 0.0 and dodge_time <= 0.0:
		_start_slide(dir)
	if _crouched:
		if _update_slide(dir, has_input):
			queue_redraw()
			return
	if has_input and not blinked and Input.is_action_just_pressed(_act_dodge) and dodge_cooldown <= 0.0 and dodge_time <= 0.0:
		var max_air := 2 if bool(abilities.get("air_dash", false)) else 1
		var can_air: bool = bool(abilities.get("dash", false)) and _air_dashes < max_air
		if (is_on_floor() or can_air) and (not attacking or atk_time >= float(atk_data.get("active_end", 0.0))):
			if not is_on_floor():
				_air_dashes += 1
			_start_dodge(dir)
	if dodge_time > 0.0:
		dodge_time = maxf(dodge_time - delta, 0.0)
		velocity.x = _dodge_dir * _dodge_speed
		if not is_on_floor():
			velocity.y = 0.0
		move_and_slide()
		queue_redraw()
		return

	_update_attack(delta)
	_update_charge(delta, has_input)

	# 특수기: K / W+K / S+K
	if has_input and _charge == "" and Input.is_action_just_pressed(_act_skill):
		var which := "k"
		if Input.is_action_pressed(_act_up):
			which = "upk"
		elif Input.is_action_pressed(_act_down):
			which = "downk"
		if element_of(char_id, equipment) != "":
			_begin_charge(which)   # 리젤: 누르고 있는 동안 영창, 떼면 나간다
		else:
			_try_special(which)

	# 서브웨폰: L (패드 RT). 마나 대신 하트를 쓴다
	if has_input and InputMap.has_action(_act_sub) and Input.is_action_just_pressed(_act_sub):
		if Input.is_action_pressed(_act_up) and (_kit["sp"] as Dictionary).has("upsub"):
			_try_special("upsub")   # 리젤 위+서브웨폰: 회복
		else:
			_try_subweapon()

	# 소모품: R 사용 / F 고르기 (패드 LT / L3)
	if has_input and InputMap.has_action(_act_item_next) and Input.is_action_just_pressed(_act_item_next):
		cycle_pouch()
	if has_input and InputMap.has_action(_act_item) and Input.is_action_just_pressed(_act_item):
		use_selected_item()

	# 점프 (누르는 동안 높이 올라가고, 일찍 떼면 낮게 뛴다)
	var jump_mult: float = float(_kit.get("jump", 1.0))
	if _swamp_time > 0.0:
		jump_mult *= SWAMP_JUMP   # 독 늪에 발이 빠져 있으면 점프가 낮아진다
	if has_input and _water_time > 0.0 and Input.is_action_just_pressed(_act_jump):
		# 물속에서는 점프 대신 짧게 헤엄쳐 오른다 (연타하면 수면까지 올라가 물 밖으로 뛰어오를 수 있다)
		if _stroke_cd <= 0.0:
			velocity.y = jump_velocity * WATER_STROKE * jump_mult
			_stroke_cd = WATER_STROKE_CD
			RoomFx.sfx("dodge", 1.4, -10.0)
		_jump_buffer = 0.0
		_coyote = 0.0
	elif has_input and wall_climber and not is_on_floor() and is_on_wall() and Input.is_action_just_pressed(_act_jump):
		# 벽 점프: 벽을 박차고 반대쪽으로 뛴다 (연속으로 벽을 타고 올라갈 수 있다)
		velocity.y = jump_velocity * 0.95 * jump_mult
		RoomFx.sfx("jump", 1.1)   # 효과음
		var wn: float = get_wall_normal().x
		# 벽을 박찬 자리에서 먼지가 벽을 따라 흩날린다 (pixelfx dust_kick 을 벽 방향으로 돌려서)
		var kick: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "dust_kick", global_position + Vector2(-wn * 12.0, 10.0), wn < 0.0, 0.7)
		if kick != null:
			kick.rotation = PI * 0.5 if wn > 0.0 else -PI * 0.5
		velocity.x = wn * 320.0
		_wall_lock = 0.18
		facing = 1 if get_wall_normal().x > 0.0 else -1
		_jump_buffer = 0.0
	elif has_input and _jump_buffer > 0.0 and is_on_floor() and Input.is_action_pressed(_act_down) and _on_platform():
		# 얇은 발판 위에서 S(아래) + 점프: 발판을 뚫고 아래로 내려간다
		_drop_time = DROP_TIME
		collision_mask = 1
		position.y += 2.0
		velocity.y = maxf(velocity.y, 60.0)
		_jump_buffer = 0.0
		_coyote = 0.0
	elif has_input and _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity * jump_mult
		RoomFx.sfx("jump")   # 효과음
		_jump_buffer = 0.0
		_coyote = 0.0
	elif has_input and bool(abilities.get("double_jump", false)) and not is_on_floor() and not _double_used \
			and Input.is_action_just_pressed(_act_jump):
		velocity.y = jump_velocity * DOUBLE_JUMP_POWER * jump_mult
		RoomFx.sfx("jump", 1.3)   # 효과음 (이단 점프는 조금 높게)
		_double_used = true
		_flip_t = FLIP_TIME
		_jump_buffer = 0.0
	if has_input and velocity.y < 0.0 and Input.is_action_just_released(_act_jump) and _stroke_cd <= 0.0:   # 헤엄 직후는 떼도 줄지 않는다
		velocity.y *= jump_cut

	# 좌우 이동 (공격 중에는 느려지고, 공격 초반에는 바라보는 방향으로 전진한다)
	var speed := move_speed * float(_kit.get("speed", 1.0)) * RoomFx.status_speed(statuses)   # 빙결이면 느려진다
	speed *= RUN_RATE if _running else WALK_RATE
	if _swamp_time > 0.0:
		speed *= SWAMP_SLOW   # 독 늪 안에서는 느리게 걷는다
	if _water_time > 0.0:
		speed *= DIVE_SLOW if _diver() else WATER_SLOW   # 물속에서는 물살을 헤치느라 느리다 (잠수 능력이 있으면 덜)
	if buffs.has("haste"):
		speed *= 1.0 + float(BUFFS["haste"]["value"])   # 신속의 물약
	if god_mode:
		speed *= GOD_SPEED
	if _charge != "" and _charge_t > CHARGE_TAP:
		speed *= CHARGE_WALK   # 영창 중에는 천천히 걷는다
	if _wall_lock > 0.0:
		pass  # 벽 점프 직후에는 잠깐 입력을 무시하고 튕겨 나간다
	elif _fling > 0.0 and not attacking:
		# 갈고리를 놓은 직후: 흔들던 기세가 남는다 (방향키를 안 누르면 천천히, 누르면 그쪽으로 빨리 바뀐다)
		if dir == 0.0:
			velocity.x = move_toward(velocity.x, 0.0, GRAPPLE_AIR_DRAG * delta)
		else:
			velocity.x = move_toward(velocity.x, dir * maxf(speed, absf(velocity.x)), GRAPPLE_AIR_CONTROL * delta)
	elif attacking and atk_kind != "plunge":
		var lunge_ok: bool = bool(atk_data.get("pierce", false)) or not _enemy_near_front(16.0)
		if atk_time < float(atk_data.get("lunge_time", 0.0)) and lunge_ok:
			velocity.x = facing * float(atk_data.get("lunge", 0.0))
		else:
			velocity.x = dir * speed * 0.3
	elif attacking:
		velocity.x = 0.0
	else:
		velocity.x = dir * speed

	# 바라보는 방향: 공격 중에는 바꾸지 않지만, 기본 공격의 타격 구간이 끝난 뒤에는 방향키로 몸을 돌릴 수 있다
	# (1타를 왼쪽으로 치고 오른쪽 키를 누르면 바로 돌아서서 2타, 3타를 오른쪽으로 이어 칠 수 있다)
	var can_turn: bool = not attacking
	if attacking and atk_kind == "basic" and atk_time >= float(atk_data.get("active_end", 0.0)):
		can_turn = true
	if dir != 0.0 and can_turn and _wall_lock <= 0.0:
		var new_facing := 1 if dir > 0.0 else -1
		if new_facing != facing:
			facing = new_facing
			queue_redraw()

	move_and_slide()


# 지금 밟고 있는 것이 얇은 발판인지 (마지막 이동에서 부딪힌 바닥 중 발판 층이 있으면)
func _on_platform() -> bool:
	for i in range(get_slide_collision_count()):
		var col: KinematicCollision2D = get_slide_collision(i)
		var obj: Object = col.get_collider()
		if obj is CollisionObject2D and col.get_normal().y < -0.5:
			if ((obj as CollisionObject2D).collision_layer & PLATFORM_LAYER) != 0:
				return true
	return false


# 방향키를 누르고 있으면 그 방향으로, 아니면 뒤로 물러나며 회피한다
func _start_dodge(dir: float) -> void:
	RoomFx.sfx("dodge")   # 효과음
	if dir != 0.0:
		_dodge_dir = 1 if dir > 0.0 else -1
		facing = _dodge_dir
	else:
		_dodge_dir = -facing
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	buffer = 0.0
	if bool(abilities.get("dash", false)):
		dodge_time = DASH_DURATION
		_dodge_speed = DASH_SPEED
	else:
		dodge_time = DODGE_DURATION
		_dodge_speed = DODGE_SPEED
	dodge_cooldown = DODGE_COOLDOWN
	invincible = maxf(invincible, DODGE_INVINCIBLE)
	_dodge_inv = DODGE_INVINCIBLE
	_update_veil_mask()
	queue_redraw()


# 슬라이드 시작: 방향키 쪽(없으면 바라보는 쪽)으로 낮게 미끄러진다
func _start_slide(dir: float) -> void:
	if dir != 0.0:
		_slide_dir = 1 if dir > 0.0 else -1
	else:
		_slide_dir = facing
	facing = _slide_dir
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	buffer = 0.0
	_slide_time = SLIDE_DURATION
	dodge_cooldown = DODGE_COOLDOWN * 0.6
	_set_crouch(true)
	RoomFx.sfx("dodge", 0.8)   # 효과음 (구르기 소리를 낮게)
	# 발밑에서 뒤쪽으로 먼지가 일어난다 (pixelfx)
	RoomFx.fx_spawn_at(get_parent(), "dust_kick", global_position + Vector2(0.0, 28.0), _slide_dir > 0, 0.8)


# 엎드린 동안의 움직임. 아직 엎드려 있으면 true (이번 프레임 처리 끝), 일어섰으면 false (보통 조작으로 이어감)
func _update_slide(dir: float, has_input: bool) -> bool:
	var can_stand: bool = _can_stand()
	if _slide_time > 0.0:
		_slide_time = maxf(_slide_time - get_physics_process_delta_time(), 0.0)
		# 머리 위가 비어 있으면 점프로 슬라이드를 끊고 바로 뛸 수 있다
		if can_stand and _jump_buffer > 0.0:
			_set_crouch(false)
			return false
		var k: float = _slide_time / SLIDE_DURATION
		velocity.x = float(_slide_dir) * lerpf(CRAWL_SPEED, SLIDE_SPEED, k)
	else:
		if can_stand:
			_set_crouch(false)
			return false
		# 낮은 통로 안: 일어설 수 없으니 기어간다. 회피를 다시 누르면 또 미끄러진다
		velocity.x = dir * CRAWL_SPEED
		if dir != 0.0:
			facing = 1 if dir > 0.0 else -1
		if has_input and Input.is_action_just_pressed(_act_dodge):
			_start_slide(dir)
	move_and_slide()
	return true


func _set_crouch(on: bool) -> void:
	_crouched = on
	if not on:
		_slide_time = 0.0
	if _body_rect != null:
		_body_rect.size = Vector2(24.0, 24.0) if on else Vector2(24.0, 56.0)
		_body_shape.position = Vector2(0.0, 16.0) if on else Vector2.ZERO
	queue_redraw()


# 일어설 자리(서 있는 몸 크기)가 비어 있는지
func _can_stand() -> bool:
	if not is_inside_tree():
		return true
	var shape := RectangleShape2D.new()
	shape.size = Vector2(22.0, 52.0)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = 1
	q.transform = Transform2D(0.0, global_position + Vector2(0.0, -1.0))
	return get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# 그림자 장막(Z): 대시 중이거나 이미 장막 안에 들어와 있으면 통과, 아니면 벽처럼 막힌다
# (대시가 장막 한가운데서 끝나도 끼이지 않도록, 겹쳐 있는 동안은 계속 통과시킨다)
# ---------------------------------------------------------------- 계단 (room.gd stair_chains, 2026-12-18)
# 계단은 밟을지 말지를 캐릭터가 정한다: 계단 위에 있거나, 위에서 내려앉거나, 위 끝에서 걸어 나가거나,
# 아래 끝에서 W(위)를 누를 때만 계단 층을 켠다. 그 밖에는 계단 밑으로 걸어 지나간다
const STAIR_FOOT_Y := 28.0     # 몸 가운데에서 발바닥까지
var _on_stair: bool = false


func _update_stair_mask() -> void:
	var on: bool = false
	if _drop_time <= 0.0 and not is_down:
		var rm = get_parent().get("room") if get_parent() != null else null
		if rm != null and is_instance_valid(rm):
			var chains = rm.get("stair_chains")
			if chains is Array and not (chains as Array).is_empty():
				var lp: Vector2 = rm.to_local(global_position)
				for ch in chains:
					if _stair_wants(ch, lp):
						on = true
						break
	if on != _on_stair:
		_on_stair = on
		if on:
			collision_mask |= STAIR_LAYER
		else:
			collision_mask &= ~STAIR_LAYER


func _stair_wants(ch: Dictionary, lp: Vector2) -> bool:
	var lo: Vector2 = ch["lo"]
	var hi: Vector2 = ch["hi"]
	var d: float = float(ch["dir"])
	var feet: float = lp.y + STAIR_FOOT_Y
	var cx: float = lp.x + 12.0 * d          # 몸에서 계단 높은 쪽 아래 모서리 (경사면에 닿는 곳)
	var near_top: bool = absf(cx - hi.x) < 20.0 and absf(feet - hi.y) < 8.0 and is_on_floor()
	var near_base: bool = absf(lp.x - lo.x) < 28.0 and absf(feet - lo.y) < 8.0
	if near_top:
		return true
	if near_base and InputMap.has_action(_act_up) and Input.is_action_pressed(_act_up):
		return true
	var x_min: float = minf(lo.x, hi.x)
	var x_max: float = maxf(lo.x, hi.x)
	if cx < x_min or cx > x_max:
		return false
	var slope_y: float = lo.y - (cx - lo.x) * d
	var gap: float = slope_y - feet          # + 이면 발이 경사면보다 위
	if _on_stair and gap > -16.0 and gap < 24.0:
		return true   # 계단을 걷는 중
	return gap >= 4.0 and velocity.y >= 0.0   # 위에서 내려앉는다


func _update_veil_mask() -> void:
	if not is_inside_tree() or get_tree().get_first_node_in_group("shadow_veil") == null:
		_in_veil = false
		return
	var dashing: bool = dodge_time > 0.0 and bool(abilities.get("dash", false))
	var inside: bool = _overlaps_veil()
	if inside and not _in_veil and dashing:
		RoomFx.fx_spawn_centered(get_parent(), "blink", global_position)   # 장막을 뚫는 순간 (pixelfx)
	_in_veil = inside
	if dashing or inside:
		collision_mask &= ~VEIL_LAYER
	else:
		collision_mask |= VEIL_LAYER


func _overlaps_veil() -> bool:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(20.0, 52.0)
	var q := PhysicsShapeQueryParameters2D.new()
	q.shape = shape
	q.collision_mask = VEIL_LAYER
	q.transform = Transform2D(0.0, global_position)
	return not get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


# 공격 버튼을 누른 순간의 방향 입력으로 어떤 공격인지 정한다
func _read_skill_input() -> String:
	var skills: Dictionary = _kit["skills"]
	if not is_on_floor() and InputMap.has_action(_act_down) and Input.is_action_pressed(_act_down) and skills.has("plunge"):
		return "plunge"
	if InputMap.has_action(_act_up) and Input.is_action_pressed(_act_up):
		return "uplift"
	# 앞+공격 돌진 찌르기는 2026-12-18에 뺐음: 방향을 누르고 공격해도 기본 공격(그 방향으로 돌아섬)
	return "basic"


# ---------------------------------------------------------------- 공격
func _update_attack(delta: float) -> void:
	if attacking:
		atk_time += delta
		var data: Dictionary = atk_data

		if atk_kind == "plunge":
			_update_plunge()
			queue_redraw()
			return

		# 공격 시작 효과 (올려베기의 점프, 기본 공격의 탄 발사 등)
		if not _fx_done and atk_time >= float(data["active_start"]):
			_fx_done = true
			var hop: float = float(data.get("hop", 0.0))
			if hop != 0.0:
				if is_on_floor():
					velocity.y = hop
				elif not _air_hop_used:
					_air_hop_used = true
					velocity.y = minf(velocity.y, hop * AIR_HOP_MULT)
			if data.has("proj"):
				_spawn_proj(data["proj"], int(data["damage"]) + _styled_power(data), false)
			elif float(data.get("reach", 0.0)) > 0.0:
				_spawn_melee_fx(data)   # 베기 궤적 (pixelfx)

		if float(data.get("reach", 0.0)) > 0.0 and atk_time >= float(data["active_start"]) and atk_time <= float(data["active_end"]):
			_check_hits(data)

		# 캔슬: 정해진 시점 이후 입력이 있으면 다음 공격(기본 → 기술, 기술 → 기술 포함)으로 이어 간다
		var chained := false
		if buffer > 0.0 and atk_time >= float(data["cancel_from"]):
			chained = _try_chain()
		if not chained and atk_time >= float(data["duration"]):
			if atk_kind == "basic" and atk_index < (_kit["basic"] as Array).size():
				_chain_idx = atk_index
				_chain_t = CHAIN_KEEP
			attacking = false
			atk_index = 0
			atk_kind = "basic"
		queue_redraw()
	elif buffer > 0.0:
		_start_by_kind(_buffered_kind, _chain_idx if _chain_t > 0.0 else 0)
	else:
		_chain_t = maxf(_chain_t - delta, 0.0)


# 현재 공격에서 입력된 다음 공격으로 이어 간다
func _try_chain() -> bool:
	var from_index := atk_index if atk_kind == "basic" else 0
	return _start_by_kind(_buffered_kind, from_index)


# kind: "basic" 또는 기술 이름. MP가 모자라거나 조건이 안 맞으면 기본 공격으로 바꾼다.
# (예전 기력 바는 없앴다. 기술 값 "cost"에 SKILL_MP_RATE를 곱한 만큼 MP를 쓴다)
func _start_by_kind(kind: String, from_index: int) -> bool:
	var skills: Dictionary = _kit["skills"]
	if skills.has(kind):
		var cost: int = int(ceil(float(skills[kind].get("cost", 0)) * SKILL_MP_RATE * set_mp_rate))   # 천 세트 5부위면 덜 든다
		if god_mode:
			cost = 0
		var air_ok: bool = kind != "plunge" or not is_on_floor()
		if mp >= cost and air_ok:
			if cost > 0:
				_add_mp(-cost)
			_start_attack(kind, 0)
			return true
	var basic: Array = _kit["basic"]
	var next_index := from_index + 1
	if next_index > basic.size():
		return false
	_start_attack("basic", next_index)
	return true


# 공격을 시작할 때 휘두르는 소리. 탄을 쏘는 기본 공격(리젤의 지팡이 등)은 마법 소리, 양손 무기는 낮고 묵직하게
func _play_swing_sfx() -> void:
	if atk_kind == "plunge":
		RoomFx.sfx("plunge", 1.0, -4.0)   # 내리꽂히는 바람 소리
		return
	if atk_data.has("proj"):
		RoomFx.sfx("magic", 1.15, -3.0)
		return
	var pitch: float = 1.0
	var w: String = String(equipment.get("weapon", ""))
	if w != "" and ITEMS.has(w) and int(ITEMS[w].get("hands", 1)) == 2:
		pitch = 0.75
	RoomFx.sfx("swing", pitch)


# 근접 공격 이펙트 (pixelfx 시트, room.gd FX_SHEETS). 기본 공격은 무기 종류마다 다르다 (WEAPON_STYLES "fx"):
# 검 slash, 대검 cleave(머리 위에서 바닥까지 내려찍는 불씨 궤적), 도끼 slash_ember, 둔기 smash(앞에서 내려치는 충격),
# 단검 stab(짧은 찌르기, thrust 시트를 작게), 지팡이 돌진 기술 staff_sweep(낮고 넓게 휘두르기). 올려베기 / 돌진 찌르기는 공통.
# 플레이어에게 붙여서 앞으로 내딛는 동안 같이 움직인다. 시트가 없으면 아무것도 하지 않고 _draw 의 궤적만 보인다
func _spawn_melee_fx(data: Dictionary) -> void:
	var reach: float = float(data.get("reach", 52.0))
	var wt: String = _weapon_wtype()
	var style_fx: String = String(weapon_style_of(wt).get("fx", "slash"))
	var id: String = "slash"
	var mul: float = clampf((reach + 10.0) / 112.0, 0.5, 0.85)
	var pos: Vector2 = Vector2(0.0, 28.0)   # 발밑 (몸 높이 56)
	var tone: String = "_ember" if char_id == "borg" else ("_arcane" if char_id == "lisel" else "_steel")   # 캐릭터마다 베기 색
	match atk_kind:
		"uplift":
			id = "slash_up"
			pos = Vector2(0.0, 28.0 - 150.0 * mul)   # 뒤집은 시트는 기준점이 위쪽: 궤적이 발밑에서 머리 위로 올라간다
			if RoomFx.fx_frames("arc_up" + tone) != null:
				id = "arc_up" + tone   # 캐릭터 색 초승달 (tools/skill_fx.py, 기준점 = 몸 가운데)
				pos = Vector2(0.0, -14.0)
		"thrust":
			id = "thrust"
			mul = clampf((reach + 30.0) / 300.0, 0.4, 0.6)
			pos = Vector2(-facing * 10.0, 28.0)
			if wt == "staff" and RoomFx.fx_frames("staff_sweep") != null:
				id = "staff_sweep"   # 지팡이: 낮고 넓게 휘둘러 쓸어낸다
				mul = clampf(reach / 140.0, 0.6, 1.2)
		_:
			var last: bool = atk_index >= (_kit["basic"] as Array).size()
			match style_fx:
				"cleave":
					id = "cleave"
					mul = clampf((reach + 10.0) / 112.0 * 1.1, 0.55, 0.95)
				"smash":
					id = "smash"
					mul = clampf((reach + 10.0) / 112.0 * 0.9, 0.45, 0.8)
				"stab":
					id = "thrust"
					mul = clampf(reach / 160.0, 0.24, 0.34)
					pos = Vector2(-facing * 4.0, -2.0 + 42.0 * mul)   # 가슴 높이로 짧게 찌른다
				"slash_ember":
					id = "slash_ember"
				_:
					id = "slash"
			if id == "slash" and char_id == "lisel":
				id = "slash_arcane"   # 리젤: 보라 마력 궤적
			if last:
				if id == "slash":
					id = "slash_gold"
				elif id == "thrust" and style_fx == "stab" and RoomFx.fx_frames("dagger_flurry") != null:
					id = "dagger_flurry"   # 단검 콤보 마무리: 잔칼질 뒤 큰 한 번
					mul = 0.55
					pos = Vector2(-facing * 4.0, 28.0)
				mul *= 1.15
			if RoomFx.fx_frames(id) == null and id != "slash":
				id = "slash"   # 새 시트가 아직 없으면 기본 베기
			if _hd and _spr != null and _hd_rows >= 9:
				# 새 그림체: 그림의 휘두르는 방향과 같은 궤적 (가로 / 세로 / 올려베기 / 회전). 시트는 tools/skill_fx.py
				mul = clampf((reach + 10.0) / 112.0, 0.45, 0.85) * (1.15 if last else 1.0)
				pos = Vector2(0.0, -4.0)   # 기준점 = 몸 가운데
				match _hd_atk_dir():
					"h":
						id = "arc_h" + tone
					"spin":
						if char_id == "ian":
							id = "flurry_venom"   # 이안: 세 갈래 난무
							pos.x = facing * (reach * 0.6 + 10.0)
							mul *= 0.75
						else:
							id = "whirl" + ("_gold" if tone == "_steel" else tone)   # 몸을 한 바퀴 감는 회전 베기
					_:
						id = "arc_v" + tone
						if wt == "greatsword" and char_id == "arden":
							id = "cleave_gold"   # 대검: 불꽃이 이는 묵직한 한 번
							pos.y = -16.0
				if RoomFx.fx_frames(id) == null:
					id = "slash"
					pos = Vector2(0.0, 28.0)
	var spr: AnimatedSprite2D = RoomFx.fx_make(id, facing < 0, mul)
	if spr == null:
		return
	spr.z_index = 5
	spr.position = pos
	add_child(spr)
	spr.play()
	_melee_fx_on = true


func _weapon_wtype() -> String:
	var w: String = String(equipment.get("weapon", ""))
	if w != "" and ITEMS.has(w) and ITEMS[w].has("wtype"):
		return String(ITEMS[w]["wtype"])
	return _home_wtype()


# 캐릭터 공격 데이터가 기준으로 삼는 무기 종류 (CHARS 의 start weapon)
func _home_wtype() -> String:
	var start: Dictionary = _kit.get("start", {})
	var w: String = String(start.get("weapon", ""))
	if w != "" and ITEMS.has(w) and ITEMS[w].has("wtype"):
		return String(ITEMS[w]["wtype"])
	return "sword"


# 공격 데이터를 지금 무기 종류에 맞게 바꾼 사본: 리치, 공격 시간, 피해, 밀어내기, 판정 높이, 탄
func _styled_attack(raw: Dictionary, kind: String) -> Dictionary:
	var d: Dictionary = raw.duplicate(true)
	var st: Dictionary = weapon_style_of(_weapon_wtype())
	var home: Dictionary = weapon_style_of(_home_wtype())
	d["damage"] = int(round(float(d["damage"]) * float(st["dmg"]) / float(home["dmg"])))
	d["style_mult"] = float(st["dmg"]) / float(home["dmg"])   # 무기 종류 피해 배율: 공격력(atk/mag)에도 곱한다 (2026-12-15 밸런스, _styled_power)
	d["knockback"] = float(d["knockback"]) * float(st["knock"]) / float(home["knock"])
	if bool(st.get("breaker", false)):
		d["breaker"] = true
	if bool(st.get("armor", false)) and kind != "plunge":
		d["armor"] = true
	d["crit_add"] = float(st.get("crit", 0.0))
	if kind == "plunge":
		return d   # 내려찍기는 낙하 동작이라 시간과 범위는 그대로
	var spd: float = float(st["speed"]) / float(home["speed"])
	for k in ["duration", "active_start", "active_end", "cancel_from"]:
		d[k] = float(d[k]) / spd
	if d.has("lunge_time"):   # 내딛는 거리는 그대로 (시간이 길어진 만큼 천천히)
		d["lunge_time"] = float(d["lunge_time"]) / spd
		d["lunge"] = float(d.get("lunge", 0.0)) * spd
	if float(d.get("reach", 0.0)) > 0.0 and not bool(d.get("spell", false)):
		var rr: float = clampf(float(st["reach"]) / float(home["reach"]), STYLE_REACH_MIN, STYLE_REACH_MAX)
		d["reach"] = float(d["reach"]) * rr
		d["extra_up"] = maxf(float(d.get("extra_up", 0.0)) + float(st["up"]) - float(home["up"]), -16.0)
	if d.has("proj"):
		var pj: Dictionary = d["proj"]
		pj["size"] = float(pj["size"]) * float(st.get("proj_size", 1.0)) / float(home.get("proj_size", 1.0))
		pj["life"] = float(pj["life"]) * float(st.get("proj_life", 1.0)) / float(home.get("proj_life", 1.0))
		pj["speed"] = float(pj["speed"]) * float(st.get("proj_speed", 1.0)) / float(home.get("proj_speed", 1.0))
	return d


func _start_attack(kind: String, index: int) -> void:
	if kind == "thrust" and _tap_dir != 0:
		facing = _tap_dir
	elif kind != "plunge":
		if _buffered_face != 0:
			facing = _buffered_face   # 입력한 방향으로 돌아서서 공격
		else:
			_auto_face()
	_buffered_face = 0
	attacking = true
	_chain_t = 0.0
	atk_kind = kind
	atk_index = index
	if kind == "basic":
		var basic: Array = _kit["basic"]
		atk_data = _styled_attack(basic[index - 1], kind)
	else:
		var skills: Dictionary = _kit["skills"]
		atk_data = _styled_attack(skills[kind], kind)
	var iframes: float = float(atk_data.get("iframes", 0.0))
	if iframes > 0.0:
		invincible = maxf(invincible, iframes)
	atk_time = 0.0
	buffer = 0.0
	_fx_done = false
	_melee_fx_on = false
	_hit_list.clear()
	_play_swing_sfx()   # 효과음
	if kind == "plunge":
		velocity = Vector2(0.0, 900.0)
	queue_redraw()


# 내려찍기 착지 이펙트: 캐릭터 → [시트, 크기 1배일 때 문양의 반 폭]. 문양 크기가 실제 충격 범위(radius)와 맞는다
const PLUNGE_FX := {"arden": ["plunge_gold", 110.0], "borg": ["plunge_ember", 230.0], "lisel": ["plunge_arcane", 230.0], "ian": ["plunge_venom", 120.0]}


const PLUNGE_SAFE := 0.35            # 내려찍고 착지한 뒤 몸에 닿아도 안 맞는 시간 (빠져나올 틈)
var _contact_safe_t: float = 0.0


# 내려찍기: 아래로 급강하하며 아래에 있는 적을 치고, 착지하면 주변에 충격을 준다
func _update_plunge() -> void:
	velocity.x = 0.0
	velocity.y = maxf(velocity.y, 900.0)
	var data: Dictionary = atk_data
	var gp := global_position
	var dmg := int(data["damage"]) + _styled_power(data)

	var fall_box := Rect2(gp + Vector2(-26.0, 10.0), Vector2(52.0, 56.0))
	_hit_in_box(fall_box, dmg, Vector2(0.0, float(data["launch"])), bool(data.get("breaker", false)), 0.0)

	if is_on_floor() and atk_time > 0.05:
		var rad: float = float(data["radius"])
		_hit_list.clear()
		var land_box := Rect2(gp + Vector2(-rad, -20.0), Vector2(rad * 2.0, 90.0))
		var pf: Array = PLUNGE_FX.get(char_id, ["smash", 130.0])
		if RoomFx.fx_frames(String(pf[0])) == null:
			pf = ["smash", 130.0]
		RoomFx.fx_spawn_at(get_parent(), String(pf[0]), gp + Vector2(0.0, 28.0), facing < 0, rad / float(pf[1]))   # 착지 충격 (캐릭터마다 다른 문양)
		RoomFx.fx_spawn_at(get_parent(), "crusher_dust", gp + Vector2(0.0, 28.0), facing < 0, 0.45)   # 바닥 먼지
		RoomFx.sfx("slam", 1.0, -5.0)
		_shake(6.0, 0.25)
		_hit_in_box(land_box, dmg, Vector2(0.0, float(data["launch"])), bool(data.get("breaker", false)), float(data["knockback"]))
		_contact_safe_t = PLUNGE_SAFE
		attacking = false
		atk_index = 0
		atk_kind = "basic"
	elif atk_time > 1.2:
		attacking = false
		atk_index = 0
		atk_kind = "basic"


# 방향키를 누르고 있지 않으면 가까운 적 쪽으로 돌아본다 (거리가 벌어져도 콤보가 맞도록)
func _auto_face() -> void:
	if InputMap.has_action(_act_left):
		var held: float = Input.get_axis(_act_left, _act_right)
		if absf(held) > 0.3:
			facing = 1 if held > 0.0 else -1   # 누르고 있는 방향으로 돌아선다 (콤보 중에도 방향 전환 가능)
			return
	var best_dist := ASSIST_RANGE
	var target = null
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = e.global_position.x - global_position.x
		var dy: float = absf(e.global_position.y - global_position.y)
		if dy < 100.0 and absf(dx) < best_dist:
			best_dist = absf(dx)
			target = e
	if target != null:
		facing = 1 if target.global_position.x > global_position.x else -1


# 앞에 적이 있으면 몸이 닿기 전에 전진을 멈춘다 (적의 몸 크기 기준, 겹쳐서 피해를 입지 않게)
func _enemy_near_front(gap_limit: float) -> bool:
	var me := hurt_rect()
	for e in get_tree().get_nodes_in_group("enemies"):
		var r: Rect2 = e.hurt_rect()
		if absf(r.get_center().y - me.get_center().y) > 60.0:
			continue
		var dxc := (r.get_center().x - me.get_center().x) * facing
		if dxc <= 0.0:
			continue  # 뒤쪽에 있는 적
		var gap: float
		if facing > 0:
			gap = r.position.x - (me.position.x + me.size.x)
		else:
			gap = me.position.x - (r.position.x + r.size.x)
		if gap < gap_limit:
			return true
	return false


func _hitbox_local(reach: float, extra_up: float) -> Rect2:
	var y := -24.0 - extra_up
	var h := 48.0 + extra_up
	if facing > 0:
		return Rect2(Vector2(12.0, y), Vector2(reach, h))
	return Rect2(Vector2(-12.0 - reach, y), Vector2(reach, h))


func _check_hits(data: Dictionary) -> void:
	var local := _hitbox_local(float(data["reach"]), float(data.get("extra_up", 0.0)))
	var box := Rect2(global_position + local.position, local.size)
	var dmg := int(data["damage"]) + _styled_power(data)
	_hit_in_box(box, dmg, Vector2(facing * float(data["knockback"]), float(data["launch"])), bool(data.get("breaker", false)), 0.0)


# 상자 안의 적(과 부술 수 있는 벽)에게 피해를 준다. knock_x가 0이 아니면 가운데에서 바깥쪽으로 밀어낸다.
func _hit_in_box(box: Rect2, base_dmg: int, knock: Vector2, breaker: bool, radial_knock: float) -> void:
	# 콤보가 쌓일수록 피해가 최대 50%까지 늘어난다
	var bonus := 1.0 + 0.05 * minf(float(combo_count), 10.0)
	var dmg := int(round(float(base_dmg) * bonus))
	var is_crit: bool = randf() < crit + float(atk_data.get("crit_add", 0.0))   # 단검은 치명타가 더 잘 터진다
	if is_crit:
		dmg = int(round(float(dmg) * 1.5))   # 치명타 (행운이 높을수록 잘 터진다)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e in _hit_list:
			continue
		if box.intersects(e.hurt_rect()):
			_hit_list.append(e)
			var k := knock
			if radial_knock != 0.0:
				k.x = signf(e.global_position.x - global_position.x) * radial_knock
			var edmg: int = dmg
			if e.has_method("weak_mult"):
				edmg = int(round(float(dmg) * float(e.weak_mult(_attack_tags(breaker)))))   # 약점 (enemy.gd WEAKNESS)
			e.take_damage(edmg, k)
			_weapon_status(e, edmg)
			if is_crit:
				RoomFx.sfx("crit")   # 효과음 (치명타)
				RoomFx.fx_spawn_centered(get_parent(), "crit_hit", e.global_position, facing < 0, 0.5)   # 치명타 금빛 섬광 (pixelfx impacts/crit-hit)
			_on_hit_landed()
	# 횃불·촛대·통·나무 상자는 어떤 공격으로도 부서진다
	for pr in get_tree().get_nodes_in_group("props"):
		if pr in _hit_list:
			continue
		if box.intersects(pr.rect()):
			_hit_list.append(pr)
			pr.hit()
	# 숨은 벽: 벽마다 여는 캐릭터·공격이 다르다 (room.gd SECRET_WALLS). 맞는 공격일 때만 반응한다
	for b in get_tree().get_nodes_in_group("breakables"):
		if b in _hit_list:
			continue
		if box.intersects(b.rect()):
			_hit_list.append(b)
			if b.hit_by(self, breaker, false):
				RoomFx.sfx("hit", 0.6, -3.0)   # 효과음 (벽을 치는 둔탁한 소리)


# 근접 공격의 약점 태그 (enemy.gd WEAKNESS): heavy 무거운 무기·부수기, magic 마법 기술, 무기 상태 이상 불/얼음
const HEAVY_WTYPES := ["greatsword", "axe", "mace"]
const STATUS_WEAK_TAG := {"burn": "fire", "freeze": "frost"}
func _attack_tags(breaker: bool) -> Array:
	var tags: Array = ["melee"]
	var w: String = String(equipment.get("weapon", ""))
	var it: Dictionary = ITEMS.get(w, {})
	if breaker or bool(atk_data.get("breaker", false)) or HEAVY_WTYPES.has(String(it.get("wtype", ""))):
		tags.append("heavy")
	if bool(atk_data.get("spell", false)):
		tags.append("magic")
	var st: String = String(STATUS_WEAK_TAG.get(String(it.get("status", "")), ""))
	if st != "":
		tags.append(st)
	if has_holy():
		tags.append("holy")
	return tags


# 성스러운 장비(ITEMS "holy")를 하나라도 끼고 있나: 근접과 원거리(K) 공격이 성스러움 약점에 들어간다
func has_holy() -> bool:
	for k in equipment.keys():
		var eid: String = String(equipment[k])
		if eid != "" and ITEMS.has(eid) and bool(ITEMS[eid].get("holy", false)):
			return true
	return false


# 무기에 붙은 상태 이상 (ITEMS "status")을 확률로 건다
func _weapon_status(e, dmg: int) -> void:
	var w: String = String(equipment.get("weapon", ""))
	if w == "" or not ITEMS.has(w):
		return
	var kind: String = String(ITEMS[w].get("status", ""))
	if kind == "" or randf() >= STATUS_WEAPON_CHANCE:
		return
	if not is_instance_valid(e) or not e.has_method("apply_status"):
		return
	# 지속 피해 한 번 = 맞힌 피해 x STATUS_POWER (최소 1)
	var power: int = maxi(int(round(float(dmg) * float(STATUS_POWER.get(kind, 0.1)))), 1)
	e.apply_status(kind, float(STATUS_TIME.get(kind, 3.0)), power)


func _on_hit_landed() -> void:
	RoomFx.sfx("strike", 1.25, -10.0)   # 때린 느낌을 한 겹 더 (기본 타격음은 맞은 쪽이 낸다)
	_set_combo(combo_count + 1)
	_combo_timer = COMBO_TIMEOUT
	# 때리면 MP가 조금 찬다. 콤보가 높을수록 더 (1 ~ 3)
	_add_mp(HIT_MP + int(float(mini(combo_count - 1, 4)) * 0.5))


func _set_combo(n: int) -> void:
	combo_count = n
	combo_changed.emit(n)


func _add_mp(n: int) -> void:
	mp = clampi(mp + n, 0, max_mp)
	mp_changed.emit(mp, max_mp)


# ---------------------------------------------------------------- 특수기 (K / W+K / S+K)
func _try_special(which: String, charge: float = 0.0) -> void:
	var sps: Dictionary = _kit["sp"]
	if not sps.has(which) or not _special_ready(which):
		return
	var sp: Dictionary = _special_data(which)
	var mp_cost: int = _special_cost(sp)
	if charge > 0.0:
		sp = _charged(sp, charge)
	mp -= mp_cost
	mp_changed.emit(mp, max_mp)
	_sp_cd[which] = float(sp.get("cd", 0.5))

	match String(sp["type"]):
		"proj":
			RoomFx.sfx("magic" if bool(sp.get("magic", false)) else "shoot")   # 효과음 (마법탄 / 활·도끼·단검)
			_launch_proj(sp, int(round(float(int(sp["damage"]) + _power(sp)) * float(sp.get("mult", 1.0)))), true, "shoot")
		"fall":
			_cast_fall(sp)
		"wall":
			_cast_wall(sp)
		"guard":
			RoomFx.sfx("parry", 0.7, -4.0)   # 효과음
			_cast_guard(sp)
			_guard_cast = GUARD_CAST_TIME if _act_tex != null else 0.0
			if sp.has("taunt_radius"):
				_body_fx("guard_whirl", Vector2(0.0, 28.0), 0.55)   # 보르크: 발밑 문양과 몸을 도는 핏빛 기세
			else:
				_body_fx("guard_cross", Vector2(0.0, -4.0), 0.6, -1)   # 아르덴: 등 뒤에 펼쳐지는 심판의 십자
		"parry":
			parry_time = float(sp["duration"])
			_parry_len = parry_time
			_body_fx("parry_ready", Vector2(facing * 20.0, -6.0), 0.6)   # 세운 칼날에 빛이 훑고 지나간다 (= 받아칠 수 있는 시간)
			_parry_damage = int(sp["damage"])
		"taunt":
			RoomFx.sfx("boss_roar", 1.7, -8.0)   # 효과음 (기합)
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.global_position.distance_to(global_position) <= float(sp["radius"]) and e.has_method("set_taunt"):
					e.set_taunt(self, float(sp["duration"]))
		"blink":
			RoomFx.sfx("warp", 1.6, -2.0)   # 효과음
			_cast_blink(sp)
		"heal":
			RoomFx.sfx("heal")   # 효과음
			RoomFx.fx_spawn_at(get_parent(), "heal_aoe", global_position + Vector2(0.0, 28.0))   # 발밑에서 퍼지는 회복의 빛 (pixelfx)
			var amount := int(sp["amount"]) + level * 2 + mag / 2
			for p in get_tree().get_nodes_in_group("players"):
				if p.global_position.distance_to(global_position) <= float(sp["radius"]):
					p.heal(amount)
		"smoke":
			RoomFx.sfx("dodge", 0.6)   # 효과음
			RoomFx.fx_spawn_at(get_parent(), "smoke_vortex", global_position + Vector2(0.0, 20.0), facing < 0, float(sp["radius"]) / 220.0)   # 범위만큼 퍼지는 연막 소용돌이
			for e in get_tree().get_nodes_in_group("enemies"):
				if e.global_position.distance_to(global_position) <= float(sp["radius"]) and e.has_method("apply_stun"):
					e.apply_stun(float(sp["duration"]))
		"trap":
			RoomFx.sfx("door", 1.6, -4.0)   # 효과음
			var t := Trap.new()
			t.damage = int(sp["damage"]) + _power(sp) / 2
			t.life = float(sp["duration"])
			t.position = global_position + Vector2(facing * 22.0, 22.0)
			get_parent().add_child(t)
	queue_redraw()


# 지금 나갈 기술의 수치 (장비가 바꾼 원거리, 리젤의 지팡이 속성 기술)
func _special_data(which: String) -> Dictionary:
	var el: String = element_of(char_id, equipment)
	if el != "" and which in ["k", "upk", "downk"]:
		return ELEMENT_SKILLS[el][which]   # 리젤: 지팡이 속성 기술
	if which == "k":
		return RANGED[ranged_id_for(char_id, equipment)]   # 캐릭터 기본 원거리 또는 장비가 바꾼 원거리
	return (_kit["sp"] as Dictionary)[which]


func _special_cost(sp: Dictionary) -> int:
	return 0 if god_mode else int(ceil(float(sp.get("mp", 0)) * set_mp_rate))   # 천 세트 5부위면 덜 든다


func _special_ready(which: String) -> bool:
	if stun > 0.0 or dodge_time > 0.0 or float(_sp_cd.get(which, 0.0)) > 0.0:
		return false
	return mp >= _special_cost(_special_data(which))


# ---------------------------------------------------------------- 리젤 영창 (2026-12-27)
# K 를 누르고 있으면 지팡이 끝에 빛이 모이고, 모은 만큼(0~1) 기술이 커진다. 짧게 누르면 예전과 같다. MP 는 뗄 때 한 번만 든다
const CHARGE_TAP := 0.16      # 이보다 짧으면 그냥 누른 것
const CHARGE_FULL := 1.5      # 끝까지 모으는 시간
const CHARGE_WALK := 0.45     # 영창 중 걷는 빠르기
const BARRIER_TIME := 1.5     # 월이 지나간 자리에 방어벽이 서 있는 시간
var _charge: String = ""      # 영창 중인 기술 ("k" / "upk" / "downk", "" = 안 함). 위·아래는 누른 순간에 정해진다
var _charge_t: float = 0.0
var _charge_step: int = 0
var _charge_fx: AnimatedSprite2D = null


func _begin_charge(which: String) -> void:
	if not _special_ready(which):
		return
	_charge = which
	_charge_t = 0.0
	_charge_step = 0


func _end_charge() -> void:
	_charge = ""
	if _charge_fx != null and is_instance_valid(_charge_fx):
		_charge_fx.queue_free()
	_charge_fx = null


# 모은 정도 0~1
func _charge_rate() -> float:
	return clampf((_charge_t - CHARGE_TAP) / (CHARGE_FULL - CHARGE_TAP), 0.0, 1.0)


func _update_charge(delta: float, has_input: bool) -> void:
	if _charge == "":
		return
	if not has_input:
		_end_charge()
		return
	if not Input.is_action_pressed(_act_skill):
		var which: String = _charge
		var got: float = _charge_rate()
		_end_charge()
		_try_special(which, got)
		return
	_charge_t += delta
	if _charge_t < CHARGE_TAP:
		return
	var c: float = _charge_rate()
	var el: String = element_of(char_id, equipment)
	if _charge_fx == null:
		_charge_fx = RoomFx.fx_attach(self, "spell_charge_" + el)
		if _charge_fx != null:
			_charge_fx.z_index = 6
	if _charge_fx != null:
		var k: float = RoomFx.FX_PIXEL * (0.3 + 0.4 * c)
		_charge_fx.scale = Vector2(k * float(facing), k)
		_charge_fx.position = Vector2(16.0 * float(facing), -17.0)   # 치켜든 지팡이 끝
		_charge_fx.speed_scale = 0.8 + c
	var step: int = int(c * 3.0)
	if step > _charge_step:
		_charge_step = step
		RoomFx.sfx("magic", 0.9 + 0.3 * float(step), -7.0 + 2.0 * float(step))   # 한 단계 찰 때마다 높아지는 소리
		var ring: AnimatedSprite2D = RoomFx.fx_make("hit_magic", false, 0.3 + 0.1 * float(step))
		if ring != null:
			ring.self_modulate = (ELEMENT_COLORS[el] as Color).lightened(0.25)
			ring.position = Vector2(16.0 * float(facing), -17.0)
			ring.z_index = 6
			add_child(ring)
			ring.play()
		if step == 3:
			_shake(2.5, 0.12)   # 다 모였다


# 월은 모은 단계(소리와 고리가 한 번씩 나는 1·2·3단)마다 눈에 띄게 달라진다 (2026-12-27 사용자: 2단과 3단이 길이도 똑같다)
# run 달리는 시간 배율, trail 방어벽이 남는 길이(달린 길이의 몇 배), crests 이어 달리는 물결 수, bar 방어벽 그림 크기, burst 끝에서 터지는 반경
const WALL_STAGES := [
	{"run": 1.0, "trail": 0.25, "crests": 1, "size_mul": 1.0, "bar": 0.4, "burst": 0.0},
	{"run": 1.0, "trail": 0.35, "crests": 1, "size_mul": 1.0, "bar": 0.42, "burst": 0.0},
	{"run": 1.0, "trail": 0.65, "crests": 2, "size_mul": 1.06, "bar": 0.48, "burst": 0.0},
	{"run": 1.05, "trail": 1.0, "crests": 3, "size_mul": 1.12, "bar": 0.55, "burst": 80.0},
]


# 영창으로 키운 기술 (c = 0~1). 월의 단계 값(WALL_STAGES) 말고는 모두 c 에 비례한다
# 크기와 폭은 화면을 덮지 않을 만큼만 키운다 (2026-12-27 사용자: 너무 크고 넓다). 세지는 것은 피해 배율로
func _charged(sp: Dictionary, c: float) -> Dictionary:
	var d: Dictionary = sp.duplicate()
	d["charge"] = c
	match String(sp["type"]):
		"proj":
			d["mult"] = 1.0 + 1.6 * c
			d["size"] = float(sp["size"]) + 14.0 * c
			d["life"] = float(sp["life"]) + 0.5 * c
			d["blast"] = 50.0 + 40.0 * c   # 부딪힌 자리에서 터지는 반경
			d["element"] = element_of(char_id, equipment)
		"fall":
			d["count"] = int(sp.get("strikes", 1)) + int(floor(c * (3.0 if sp.has("strikes") else 2.0) + 0.05))
		"wall":
			d["mult"] = 1.0 + 0.8 * c
			d["barrier"] = BARRIER_TIME
			d.merge(WALL_STAGES[clampi(int(c * 3.0), 0, 3)], true)
			d["life"] = float(sp["life"]) * float(d["run"])
	return d


# 주문을 외우는 자세 + 손앞 마법진
func _cast_pose(col: Color) -> void:
	_shoot_kind = "cast"
	_shoot_len = float(SHOOT_LEN["cast"])
	_shoot_pose = _shoot_len
	_cast_circle(col)


# 위+K: 앞쪽 가장 가까운 적(없으면 앞 바닥) 위로 떨어지는 마법. "strikes" 가 있으면 여러 곳에 차례로
const FALL_RANGE := 460.0

func _cast_fall(sp: Dictionary) -> void:
	RoomFx.sfx("magic", 0.7)   # 효과음
	_cast_pose(sp["color"])
	var cands: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = (e.global_position.x - global_position.x) * float(facing)
		if dx > -24.0 and dx < FALL_RANGE and absf(e.global_position.y - global_position.y) < 280.0:
			cands.append(e)
	cands.sort_custom(func(a, b): return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	var n: int = int(sp.get("count", sp.get("strikes", 1)))
	var big: bool = not sp.has("strikes")   # 메테오처럼 하나하나가 큰 마법
	for i in range(n):
		var at: Vector2 = global_position + Vector2(float(facing) * (200.0 if n == 1 else 120.0 + (75.0 if big else 70.0) * float(i)), 0.0)
		if not cands.is_empty():
			at = cands[i % cands.size()].global_position
			if i >= cands.size():
				# 적보다 많으면 둘레에 번갈아, 갈수록 멀리
				at.x += float(facing) * (65.0 if big else 50.0) * (1.0 if i % 2 == 1 else -1.0) * (1.0 + float(i / 2) * 0.5)
		else:
			# 앞이 벽이면 벽 바로 앞에 떨어진다
			var q := PhysicsRayQueryParameters2D.create(global_position, at, 1)
			var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				at.x = float(hit["position"].x) - float(facing) * 16.0
		var f := SpellFall.new()
		f.data = sp
		f.damage = int(sp["damage"]) + int(round(float(_power(sp)) * float(sp["power"])))
		f.shooter = self
		f.flip = facing < 0
		f.delay = float(i) * (0.2 if big else 0.12)
		f.start = at
		get_parent().add_child(f)


# 아래+K: 발밑에서 솟아 바닥을 타고 앞으로 빠르게 달리는 마법의 벽
func _cast_wall(sp: Dictionary) -> void:
	RoomFx.sfx("magic", 0.85)   # 효과음
	_cast_pose(sp["color"])
	var w := SpellWall.new()
	w.data = sp
	w.damage = int(round((float(sp["damage"]) + float(_power(sp)) * float(sp["power"])) * float(sp.get("mult", 1.0))))
	w.shooter = self
	w.dir = float(facing)
	w.position = global_position + Vector2(float(facing) * 18.0, 28.0)
	get_parent().add_child(w)


# 몸을 따라다니는 한 번짜리 이펙트 (z 가 음수면 몸 뒤)
func _body_fx(id: String, at: Vector2, mul: float, z: int = 5) -> void:
	var spr: AnimatedSprite2D = RoomFx.fx_make(id, facing < 0, mul)
	if spr == null:
		return
	spr.position = at
	spr.z_index = z
	add_child(spr)
	spr.play()


# 마법을 쏘는 손앞에 뜨는 마법진 (탄 색)
func _cast_circle(col: Color) -> void:
	var spr: AnimatedSprite2D = RoomFx.fx_make("cast_circle", facing < 0, 0.45)
	if spr == null:
		return
	spr.position = Vector2(facing * 30.0, -6.0)
	spr.z_index = 5
	spr.self_modulate = col.lightened(0.2)
	add_child(spr)
	spr.play()


# 서브웨폰 던지기 (하트 소모). 서브웨폰이 없거나 하트가 모자라면 아무 일도 없다
func _try_subweapon() -> void:
	var sid: String = sub_of(char_id)
	if sid == "" or not SUBWEAPONS.has(sid):
		return
	if stun > 0.0 or dodge_time > 0.0 or _sub_cd > 0.0 or is_down:
		return
	var sw: Dictionary = SUBWEAPONS[sid]
	var cost: int = 0 if god_mode else int(sw["hearts"])   # 무적 중에는 하트를 쓰지 않는다
	if HEARTS < cost:
		RoomFx.sfx("ui_move", 0.7, -6.0)   # 하트가 모자람
		return
	add_hearts(-cost)
	_sub_cd = float(sw["cd"])
	RoomFx.sfx("shoot", 0.85)   # 효과음
	var dmg: int = int(sw["damage"]) + int(round(float(maxi(atk, mag)) * float(sw["power"])))
	match String(sw.get("kind", "")):
		"thunder":
			_sub_thunder(sw, dmg)
		"timestop":
			_sub_timestop(sw)
		_:
			_launch_proj(sw, dmg, true, "throw")   # 손으로 던짐: 팔을 앞으로 뻗는 순간 손에서 나감
	# 번개 책·시계는 손을 들어 주문을 거는 자세
	if String(sw.get("kind", "")) in ["thunder", "timestop"]:
		_shoot_kind = "cast"
		_cast_circle(Color(0.75, 0.55, 1.0) if String(sw["kind"]) == "thunder" else Color(1.0, 0.8, 0.35))
		_shoot_len = float(SHOOT_LEN["cast"])
		_shoot_pose = _shoot_len
		_raise_sub(sid)


# 번개 책·시계: 든 손 위로 물건이 떠올라 빛나다가 사라진다
func _raise_sub(sid: String) -> void:
	var path: String = "res://assets/items/hd/sub_%s.png" % sid
	if not ResourceLoader.exists(path):
		return
	var sp := Sprite2D.new()
	sp.texture = load(path)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.position = Vector2(facing * 12.0, -34.0)
	sp.z_index = 6
	add_child(sp)
	var tw: Tween = sp.create_tween()
	tw.tween_property(sp, "position:y", -58.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sp, "modulate", Color(1.8, 1.7, 1.5), 0.22)
	tw.tween_interval(0.2)
	tw.tween_property(sp, "modulate:a", 0.0, 0.18)
	tw.tween_callback(sp.queue_free)


# 번개 책: 앞쪽(바라보는 쪽) 사거리 안에서 가까운 적부터 targets 마리에 낙뢰를 떨어뜨린다
func _sub_thunder(sw: Dictionary, dmg: int) -> void:
	_shoot_pose = 0.25
	var rng_x: float = float(sw.get("range", 460.0))
	var cands: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		var dx: float = (e.global_position.x - global_position.x) * float(facing)
		if dx < -24.0 or dx > rng_x or absf(e.global_position.y - global_position.y) > 280.0:
			continue
		cands.append(e)
	cands.sort_custom(func(a, b): return a.global_position.distance_to(global_position) < b.global_position.distance_to(global_position))
	var xs: Array = []
	for i in range(mini(int(sw.get("targets", 3)), cands.size())):
		xs.append(Vector2(cands[i].global_position.x, cands[i].global_position.y))
	if xs.is_empty():
		xs.append(global_position + Vector2(float(facing) * 150.0, 0.0))   # 적이 없으면 앞 바닥에
	for i in range(xs.size()):
		var b := SubBolt.new()
		b.damage = dmg
		b.shooter = self
		b.stun = float(sw.get("stun", 0.4))
		b.delay = float(i) * 0.08
		b.start = xs[i]
		get_parent().add_child(b)


# 시간 멈추는 시계: 방 안의 적을 모두 멈춘다. 보스는 빙결(느려짐)만
func _sub_timestop(sw: Dictionary) -> void:
	_shoot_pose = 0.25
	RoomFx.sfx("magic", 0.6, -2.0)
	RoomFx.fx_spawn_at(get_parent(), "sub_timestop", global_position + Vector2(0.0, 30.0), facing < 0, 0.8)   # pixelfx arcane/time-stop 금빛
	var t: float = float(sw.get("time", 2.6))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("apply_stun"):
			e.apply_stun(t)
			if e.has_method("apply_status"):
				e.apply_status("freeze", t, 0)   # 굳은 모습 (빙결 색)
		elif e.has_method("apply_status"):
			e.apply_status("freeze", float(sw.get("boss_time", 1.6)), 0)


# ---------------------------------------------------------------- 소모품 사용
# 다음 소모품으로 (부활의 영약은 저절로 쓰이므로 고르지 않는다). 가진 것만 돌아가며 고른다
func cycle_pouch() -> void:
	var order: Array = []
	for id in POUCH_ORDER:
		if String(id) != "elixir" and pouch_count(String(id)) > 0:
			order.append(String(id))
	if order.is_empty():
		RoomFx.sfx("ui_move", 0.7, -6.0)
		notice.emit("물약이 없습니다  (휴식처 상인에게서 살 수 있습니다)")
		return
	var i: int = order.find(pouch_sel)
	pouch_sel = String(order[(i + 1) % order.size()])
	RoomFx.sfx("ui_move")   # 효과음
	notice.emit("%s  x%d" % [String(CONSUMABLES[pouch_sel]["name"]), pouch_count(pouch_sel)])


# 고른 소모품을 쓴다. 고른 것이 다 떨어졌으면 가진 것 중 처음 것을 쓴다
func use_selected_item() -> void:
	if is_down or stun > 0.0 or _item_cd > 0.0:
		return
	if pouch_count(pouch_sel) <= 0 or pouch_sel == "elixir":
		for id in POUCH_ORDER:
			if String(id) != "elixir" and pouch_count(String(id)) > 0:
				pouch_sel = String(id)
				break
	if pouch_count(pouch_sel) <= 0 or pouch_sel == "elixir":
		RoomFx.sfx("ui_move", 0.7, -6.0)   # 없음
		return
	if apply_consumable(pouch_sel):
		POUCH[pouch_sel] = pouch_count(pouch_sel) - 1
		_item_cd = ITEM_USE_CD


# 소모품 효과를 낸다 (주머니 개수는 건드리지 않는다). 쓸 필요가 없으면 false (체력이 가득 등)
func apply_consumable(id: String) -> bool:
	if not CONSUMABLES.has(id) or is_down:
		return false
	var c: Dictionary = CONSUMABLES[id]
	var cname: String = String(c["name"])
	if c.has("recall"):
		# 귀환 두루마리: main 이 막을 이유가 없으면 화면을 어둡게 하고 세이브 지점으로 옮긴다 (이펙트·안내도 main 이)
		var game = get_parent()
		if game == null or not game.has_method("use_return_scroll"):
			return false
		return bool(game.call("use_return_scroll", self))
	if c.has("buff"):
		var bk: String = String(c["buff"])
		var again: bool = buffs.has(bk)
		buffs[bk] = float(BUFFS[bk]["time"])
		if bk == "might":
			recalc_stats()
		if not _buff_fx.has(bk) or not is_instance_valid(_buff_fx[bk]):
			var bf: AnimatedSprite2D = RoomFx.fx_attach(self, String(BUFFS[bk]["fx"]), 1.0)
			if bf != null:
				bf.position = Vector2(0.0, 28.0)
				bf.z_index = -1
				bf.modulate.a = 0.8
				_buff_fx[bk] = bf
		notice.emit("%s  %s" % [cname, "시간이 처음부터 다시 갑니다" if again else String(c["desc"])])
	elif c.has("hp") and bool(c.get("party", false)):
		# 생명의 향수: 파티 모두. 아무도 다치지 않았으면 쓰지 않는다
		var hurt: Array = []
		for p in get_tree().get_nodes_in_group("players"):
			if not p.is_down and p.hp < p.max_hp:
				hurt.append(p)
		if hurt.is_empty():
			notice.emit("모두 체력이 가득 찼습니다")
			return false
		for p in hurt:
			var pa: int = maxi(int(round(float(p.max_hp) * float(c["hp"]))), int(c.get("hp_min", 0)))
			p.heal(pa)
			if p != self:
				RoomFx.fx_spawn_at(p.get_parent(), String(c["fx"]), p.global_position + Vector2(0.0, 28.0))
		notice.emit("%s  파티 %d명 회복" % [cname, hurt.size()])
	elif c.has("hp"):
		if hp >= max_hp:
			notice.emit("체력이 가득 찼습니다")
			return false
		var amt: int = maxi(int(round(float(max_hp) * float(c["hp"]))), int(c.get("hp_min", 0)))
		heal(amt)
		notice.emit("%s  HP +%d" % [cname, amt])
	elif c.has("mp"):
		if mp >= max_mp:
			notice.emit("마나가 가득 찼습니다")
			return false
		var amt2: int = maxi(int(round(float(max_mp) * float(c["mp"]))), int(c.get("mp_min", 0)))
		mp = mini(mp + amt2, max_mp)
		mp_changed.emit(mp, max_mp)
		notice.emit("%s  MP +%d" % [cname, amt2])
	elif c.has("cure") and String(c["cure"]) == "all":
		if statuses.is_empty():
			notice.emit("지금은 상태 이상이 없습니다")
			return false
		clear_status()
		notice.emit("%s  몸이 개운해졌다" % cname)
	elif c.has("cure"):
		# 상태 이상 훅: 상태 이상 기능이 has_status(종류) -> bool, clear_status(종류) 를 만들면 그대로 이어진다
		var kind: String = String(c["cure"])
		if not has_method("clear_status") or (has_method("has_status") and not bool(call("has_status", kind))):
			notice.emit("지금은 독에 걸리지 않았습니다")
			return false
		call("clear_status", kind)
		notice.emit("%s  독이 사라졌다" % cname)
	else:
		return false
	RoomFx.sfx("heal", 1.1)   # 효과음
	RoomFx.fx_spawn_at(get_parent(), String(c["fx"]), global_position + Vector2(0.0, 28.0))   # 발밑에서 피어오르는 빛 (pixelfx holy/heal)
	return true


# 생명/마나의 결정을 먹었을 때 (main 이 MAX_UPS 를 올린 뒤 파티 모두에게 부른다): 늘어난 만큼 채워 준다
func on_max_up(stat: String, amount: int) -> void:
	recalc_stats()
	if is_down:
		return
	if stat == "hp":
		heal(amount)
	else:
		mp = mini(mp + amount, max_mp)
		mp_changed.emit(mp, max_mp)
	RoomFx.fx_spawn_at(get_parent(), "level_up", global_position + Vector2(0.0, 28.0))


# 탄 발사. special이면 sp 딕셔너리(damage는 이미 계산됨), 기본 공격이면 proj 딕셔너리를 쓴다.
# 원거리 자세 길이와 탄이 나가는 순간(자세 시작부터 초). 활은 당겨 겨눈 뒤, 던지기는 팔을 뻗을 때 나간다
const SHOOT_LEN := {"shoot": 0.6, "throw": 0.52, "cast": 0.5}
const SHOOT_RELEASE := {"shoot": 0.36, "throw": 0.34}
# 아르덴 장궁: 들어 올림 → 시위를 끝까지 당겨 잠깐 버팀 → 놓음(5번 장은 화살이 떠난 그림). 진행도마다 쓸 장
const BOW_LEN := 0.85
const BOW_RELEASE := 0.61
const BOW_CURVE := [0, 1, 2, 3, 3, 4, 4, 4, 4, 4, 5, 5, 5, 5]


# 자세를 먼저 시작하고, 놓는 순간에 탄을 만든다
func _launch_proj(p: Dictionary, dmg: int, special: bool, kind: String) -> void:
	_shoot_kind = kind
	_shoot_len = float(SHOOT_LEN.get(kind, 0.25))
	var wait: float = float(SHOOT_RELEASE.get(kind, 0.0))
	if kind == "shoot" and char_id == "arden":
		_shoot_len = BOW_LEN
		wait = BOW_RELEASE
	_shoot_pose = _shoot_len
	if float(p.get("charge", 0.0)) > 0.0:
		wait = 0.08   # 이미 다 외운 주문은 떼자마자 나간다
		_shoot_pose = _shoot_len * 0.5
	if not _hd or wait <= 0.0:
		_spawn_proj(p, dmg, special, kind)
		return
	await get_tree().create_timer(wait, false).timeout
	if not is_instance_valid(self) or is_down or get_parent() == null:
		return
	_spawn_proj(p, dmg, special, kind)


func _spawn_proj(p: Dictionary, dmg: int, special: bool, kind: String = "") -> void:
	if kind == "":
		_shoot_pose = 0.25
		_shoot_len = 0.25
		_shoot_kind = "shoot"
	var w := Wave.new()
	w.shooter = self
	w.velocity = Vector2(facing * float(p["speed"]), 0.0)
	w.damage = dmg
	w.life = float(p.get("life", 0.9))
	w.pierce = bool(p.get("pierce", false))
	w.homing = bool(p.get("homing", false))
	w.ground = bool(p.get("ground", false))
	w.radius = float(p.get("size", 14.0))
	w.color = p.get("color", Color(0.5, 0.95, 1.0))
	w.shape = String(p.get("shape", "orb"))
	w.gravity = float(p.get("gravity", 0.0))
	w.velocity.y = float(p.get("vy", 0.0))
	w.boomerang = bool(p.get("boomerang", false))
	w.flask = bool(p.get("flask", false))
	w.walls = bool(p.get("walls", true))
	w.status = String(p.get("status", ""))
	w.status_time = float(p.get("status_time", 0.0))
	w.stun_hit = float(p.get("stun_hit", 0.0))
	w.blocker = bool(p.get("blocker", false))
	if float(p.get("charge", 0.0)) > 0.0:
		w.charged = p
	if kind == "throw" and SUB_TEX.has(w.shape):
		var tp: String = "res://assets/items/hd/%s.png" % SUB_TEX[w.shape]
		if ResourceLoader.exists(tp):
			w.tex = load(tp)
	var y := -4.0
	var fx := 28.0
	if kind == "throw" and _hd:
		y = -16.0   # 뻗은 손 높이, 몸 앞에서 (들고 있는 무기와 겹치지 않게)
		fx = 40.0
	elif kind == "shoot" and _hd and char_id == "arden":
		y = -18.0   # 장궁: 어깨 높이로 끝까지 당긴 화살 줄 (2026-12-20 꼿꼿이 선 자세)
		fx = 40.0
	if w.ground:
		y = 20.0
	y -= 6.0 * float(p.get("charge", 0.0))   # 큰 탄은 바닥에 덜 묻히게
	w.position = global_position + Vector2(facing * fx, y)
	get_parent().add_child(w)
	if w.ground:
		RoomFx.fx_spawn_at(get_parent(), "slam_ember", global_position + Vector2(facing * 26.0, 28.0), facing < 0, 0.6)   # 보르크: 땅을 치는 순간
	elif special and w.is_magic():
		_cast_circle(w.color)
	elif special and w.shape == "arrow":
		var mz: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "muzzle", w.position, facing < 0, 0.4)   # 시위를 놓는 섬광
		if mz != null:
			mz.self_modulate = Color(0.8, 0.9, 1.0)


# 범위 안(자신 포함)의 동료가 받는 피해를 줄인다
func _cast_guard(sp: Dictionary) -> void:
	var radius: float = float(sp["radius"])
	for p in get_tree().get_nodes_in_group("players"):
		if p == self or p.global_position.distance_to(global_position) <= radius:
			p.apply_guard(float(sp["mult"]), float(sp["duration"]))
	if sp.has("taunt_radius"):   # 방어 자세를 취하며 주변 적의 시선을 끈다 (보르크)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.global_position.distance_to(global_position) <= float(sp["taunt_radius"]) and e.has_method("set_taunt"):
				e.set_taunt(self, float(sp["taunt_time"]))


func apply_guard(mult: float, duration: float) -> void:
	if guard_time <= 0.0 or mult < guard_mult:
		guard_mult = mult
	guard_time = maxf(guard_time, duration)
	queue_redraw()


# 그림자 이동: 벽을 통과해 바라보는 방향으로 순간이동한다 (벽 바로 너머의 빈 공간에 도착)
func _cast_blink(sp: Dictionary) -> void:
	var dist: float = float(sp["dist"])
	var bounds := _blink_bounds()
	var space := get_world_2d().direct_space_state
	var shape := RectangleShape2D.new()
	shape.size = Vector2(22.0, 54.0)
	var seen_block := false
	var best_free := -1.0
	var landing := -1.0
	var d := 32.0
	while d <= dist:
		var target := global_position + Vector2(facing * d, 0.0)
		var free: bool = target.x >= bounds.x and target.x <= bounds.y
		if free:
			var q := PhysicsShapeQueryParameters2D.new()
			q.shape = shape
			q.collision_mask = 1
			q.transform = Transform2D(0.0, target)
			var hits: Array = space.intersect_shape(q, 4)
			free = hits.is_empty()
			# 숨은 벽(이안 손잡이·아르덴 과녁·룬·부서지는 벽)은 순간이동으로 넘지 못한다. 그 앞에서 멈춘다
			var secret: bool = false
			for h in hits:
				var col = h.get("collider")
				if col != null and is_instance_valid(col) and col.has_method("hit_by"):
					secret = true
			if secret:
				break
		if not free:
			seen_block = true
		elif seen_block:
			landing = d  # 벽을 지나 처음 만나는 빈 공간
			break
		else:
			best_free = d
		d += 16.0
	var chosen := landing if landing > 0.0 else best_free
	if chosen > 0.0:
		RoomFx.fx_spawn_centered(get_parent(), "blink", global_position)   # 사라지는 자리 (pixelfx)
		global_position += Vector2(facing * chosen, 0.0)
		invincible = maxf(invincible, 0.3)
		RoomFx.fx_spawn_centered(get_parent(), "blink", global_position)   # 나타나는 자리


# 방 밖으로 나가 출입문을 건너뛰지 못하게 방 안쪽으로 제한한다
func _blink_bounds() -> Vector2:
	var parent = get_parent()
	if parent != null and parent.get("room") != null:
		var rm = parent.get("room")
		return Vector2(20.0, float(rm.width_px) - 20.0)
	return Vector2(-INF, INF)


func heal(amount: int) -> void:
	if is_down:
		return
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


# ---------------------------------------------------------------- 캐릭터 / 능력치 / 경험치 / 장비
func set_character(id: String) -> void:
	if not CHARS.has(id):
		return
	var ratio := float(hp) / float(maxi(max_hp, 1))
	char_id = id
	_end_charge()
	_kit = CHARS[id]
	equipment = gear_of(id)
	body_color = _kit["color"]
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	dodge_time = 0.0
	parry_time = 0.0
	buffer = 0.0
	_sp_cd.clear()
	recalc_stats()
	if hp > 0:
		hp = maxi(int(float(max_hp) * ratio), 1)
	hp_changed.emit(hp, max_hp)
	queue_redraw()


func char_name() -> String:
	return String(_kit.get("name", "?"))


func recalc_stats() -> void:
	stats = stats_for(char_id, level, equipment)
	RoomFx.fx_warm(fx_ids_for(char_id, equipment))   # 새로 든 지팡이의 마법 그림을 미리 읽는다 (읽은 것은 건너뜀)
	max_hp = int(stats["max_hp"])
	max_mp = int(stats["max_mp"])
	atk = int(stats["atk"])
	mag = int(stats["mag"])
	if buffs.has("might"):   # 힘의 물약
		atk = int(round(float(atk) * (1.0 + float(BUFFS["might"]["value"]))))
		mag = int(round(float(mag) * (1.0 + float(BUFFS["might"]["value"]))))
	defense = int(stats["def"])
	mdef = int(stats["mdef"])
	luck = int(stats["luck"])
	crit = float(stats["crit"])
	set_dmg_cut = float(stats.get("dmg_cut", 0.0))
	set_mp_rate = float(stats.get("mp_cost_rate", 1.0))
	_notice_set()
	hp = mini(hp, max_hp)
	mp = mini(mp, max_mp)
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	stats_changed.emit()


# 세트 효과가 새로 켜지면(3부위 / 5부위) 화면에 한 번 알린다
func _notice_set() -> void:
	var n: int = int(stats.get("set_count", 0))
	var key: String = ""
	if n >= 3:
		key = "%s%d:%d" % [String(stats["set_mat"]), int(stats["set_tier"]), 5 if n >= 5 else 3]
	if key == _set_shown:
		return
	var first: bool = _set_shown == "" and key != "" and not is_inside_tree()
	_set_shown = key
	if key == "" or first:
		return
	notice.emit("%s  %d부위 효과!" % [armor_set_name(String(stats["set_mat"]), int(stats["set_tier"])), 5 if n >= 5 else 3])


# 공격에 더해지는 능력치: 마법사는 마법력, 나머지는 공격력
# 무기 종류 피해 배율(WEAPON_STYLES "dmg", 처음 든 무기 종류 기준)을 곱한 공격력.
# 예전에는 기술 기본 피해에만 배율이 붙어서 후반(공격력이 큼)에는 빠른 무기가 늘 셌다 (2026-12-15 밸런스)
func _styled_power(data: Dictionary) -> int:
	return int(round(float(_power(data)) * float(data.get("style_mult", 1.0))))


func _power(_data: Dictionary) -> int:
	if _data.has("magic"):
		return mag if bool(_data["magic"]) else atk
	if bool(_kit.get("caster", false)):
		return mag
	return atk


# 다음 레벨까지 필요한 경험치. 한 번 훑으면 구역 1~8 들어갈 때 대략 Lv 1, 5, 8, 10, 15, 17, 21, 23
func xp_needed() -> int:
	var n: int = level - 1
	return 40 + n * 30 + int(1.5 * float(n * n))


# 구역마다 적정 레벨과 경험치 (2026-12-27). 적정 레벨까지는 그 구역 경험치를 다 받고, 닿으면 절반, 더 넘으면 더 줄어든다.
# 막힌 보스 앞에서 몇 레벨 더 올리는 것은 되고, 앞 구역에서 끝없이 올리는 것은 느리게
const ZONE_LEVELS := [6, 9, 11, 14, 17, 20, 23, 26]   # 구역 1~8 적정 레벨 (이 레벨에 닿으면 줄기 시작)
const XP_OVER_RATES := [[6, 0.1], [3, 0.25], [0, 0.5]]   # [적정 레벨을 넘은 만큼, 경험치 비율], 큰 것부터


# 이 레벨이 이 구역에서 받는 경험치 비율. zone 이 0이거나 표 밖이면(2회차·미궁) 줄지 않는다
static func xp_rate(lv: int, zone: int) -> float:
	if zone < 1 or zone > ZONE_LEVELS.size():
		return 1.0
	var over: int = lv - int(ZONE_LEVELS[zone - 1])
	for r in XP_OVER_RATES:
		if over >= int(r[0]):
			return float(r[1])
	return 1.0


# 구역 적정 레벨 글 ("Lv 6~9")
static func zone_level_text(zone: int) -> String:
	if zone < 1 or zone > ZONE_LEVELS.size():
		return ""
	return "Lv %d~%d" % [1 if zone == 1 else int(ZONE_LEVELS[zone - 2]), int(ZONE_LEVELS[zone - 1])]


# zone: 경험치를 얻은 구역 (0이면 레벨이 높아도 줄지 않는다: 보스 첫 처치, 2회차, 미궁)
func gain_xp(amount: int, zone: int = 0) -> void:
	if level >= MAX_LEVEL or amount <= 0:
		return
	amount = maxi(int(round(float(amount) * diff("xp") * xp_rate(level, zone))), 1)   # 난이도 (어려움 +20%), 구역 적정 레벨
	xp += amount
	var leveled := false
	var old_level: int = level
	while level < MAX_LEVEL and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		leveled = true
	if leveled:
		level_gains = _level_gain_text(old_level, level)
		recalc_stats()
		hp = max_hp  # 레벨이 오르면 체력과 마나가 가득 찬다
		mp = max_mp
		hp_changed.emit(hp, max_hp)
		mp_changed.emit(mp, max_mp)
		level_up.emit(level)
		RoomFx.sfx("level_up")   # 효과음
		# 레벨 업 빛기둥 (pixelfx): 캐릭터에 붙여서 따라다니고, 몸 뒤에 그린다
		var lv_fx = RoomFx.fx_spawn_at(self, "level_up", global_position + Vector2(0.0, 28.0))
		if lv_fx != null:
			lv_fx.show_behind_parent = true
			lv_fx.z_index = 0
	_emit_xp()


# 레벨업으로 오른 능력치 글 ("힘 +3  체질 +2 ..."). 직업의 중요 능력치("key")를 앞에 쓴다
func _level_gain_text(from_level: int, to_level: int) -> String:
	var before: Dictionary = stats_for(char_id, from_level, {})
	var after: Dictionary = stats_for(char_id, to_level, {})
	var order: Array = []
	for k in CHARS[char_id].get("key", []):
		order.append(String(k))
	for k in BASE_STAT_KEYS:
		if not order.has(String(k)):
			order.append(String(k))
	var parts := PackedStringArray()
	for k in order:
		var d: int = int(after[k]) - int(before[k])
		if d > 0:
			parts.append("%s +%d" % [String(STAT_LABEL_KO.get(k, k)), d])
	var dhp: int = int(after["max_hp"]) - int(before["max_hp"])
	var dmp: int = int(after["max_mp"]) - int(before["max_mp"])
	if dhp > 0:
		parts.append("HP +%d" % dhp)
	if dmp > 0:
		parts.append("MP +%d" % dmp)
	return "  ".join(parts)


func _emit_xp() -> void:
	xp_changed.emit(level, xp, xp_needed())


# ---------------------------------------------------------------- 장비 착용
# 줍는 아이템: 이 캐릭터가 쓸 수 있고 알맞은 칸이 비어 있으면 바로 착용한다. 아니면 "" (가방은 호출한 쪽에서)
func auto_equip(id: String) -> String:
	if can_use(char_id, id) != "":
		return ""
	var key: String = target_key_in(equipment, id)
	if key == "" or String(equipment.get(key, "")) != "":
		return ""
	if is_two_handed(id) and String(equipment.get("shield", "")) != "":
		return ""
	equip_in(equipment, id, key)
	recalc_stats()
	queue_redraw()
	return "Equipped: %s" % ITEMS[id]["name"]


func unlock_ability(id: String) -> String:
	abilities[id] = true
	stats_changed.emit()
	match id:
		"dash":
			return "Ability acquired: DASH  (Shift roll goes farther, works once in the air, and passes through shadow veils)"
		"double_jump":
			return "Ability acquired: DOUBLE JUMP  (press Jump again in the air)"
		"air_dash":
			return "Ability acquired: AIR DASH  (two dashes in the air)"
		"glide":
			return "Ability acquired: GLIDE  (hold Jump while falling)"
		"seal_break":
			return "Ability acquired: SEAL BREAK  (purple seals open)"
		"key":
			return "Ability acquired: PRISON KEY  (locked doors open)"
		"wall_climb":
			return "Ability acquired: WALL CLIMB  (cling to walls, press Jump to kick off and climb)"
		"slide":
			return "Ability acquired: SLIDE  (S + Shift on the ground: slide into low tunnels)"
		"dive":
			return "Ability acquired: ABYSS DIVE  (swim freely in water: W/S rise and sink, deep water no longer pushes you up)"
		"grapple":
			return "Ability acquired: GRAPPLE CHAIN  (in the air, E near an iron ring: swing / W S: reel / Jump: let go)"
	return "Ability acquired: %s" % id


func wants_interact() -> bool:
	return InputMap.has_action(_act_interact) and Input.is_action_just_pressed(_act_interact)


# 기도 자리(room.gd h): 땅에 서서 멈춘 채 S(아래)를 누르고 있다 (S+점프로 발판에서 내려가는 것과는 점프를 안 누른 것이 다르다)
func is_kneeling() -> bool:
	if is_down or attacking or not is_on_floor() or absf(velocity.x) > 30.0:
		return false
	return InputMap.has_action(_act_down) and Input.is_action_pressed(_act_down)


func wants_switch() -> bool:
	return InputMap.has_action(_act_switch) and Input.is_action_just_pressed(_act_switch)


# ---------------------------------------------------------------- 피격 / 쓰러짐 / 부활
# ---------------------------------------------------------------- 상태 이상 (독 / 화상 / 빙결)
# 규칙과 숫자는 room.gd STATUS_INFO. 다른 작업(해독제, 독 늪 함정 등)은 이 세 함수만 부르면 된다:
#   apply_status("poison", 시간, 한 번 피해)  /  clear_status("poison") (빈 글자면 전부)  /  has_status("burn")
# 정신력(MDEF)이 높을수록 걸리는 시간이 줄어든다 (최대 40%)
func apply_status(kind: String, duration: float, power: int = 1) -> void:
	if god_mode or hp <= 0 or is_down:
		return
	var resist: float = minf(float(mdef) * 0.01, 0.4)
	if RoomFx.status_add(statuses, kind, duration * (1.0 - resist), power):
		match kind:
			"poison":
				RoomFx.sfx("magic", 0.6, -8.0)
			"burn":
				RoomFx.sfx("magic", 1.3, -8.0)
			"freeze":
				RoomFx.sfx("magic", 1.7, -8.0)


func clear_status(kind: String = "") -> void:
	if kind == "":
		statuses.clear()
	else:
		statuses.erase(kind)


func has_status(kind: String) -> bool:
	return statuses.has(kind)


# 물약 강화: 시간이 다 되면 끝나고 이펙트를 거둔다
func _update_buffs(delta: float) -> void:
	for k in buffs.keys():
		var left: float = float(buffs[k]) - delta
		if left > 0.0:
			buffs[k] = left
			continue
		_end_buff(String(k))
		notice.emit("%s 물약의 효과가 끝났다" % String(BUFFS[String(k)]["label"]))


func _end_buff(k: String) -> void:
	buffs.erase(k)
	if _buff_fx.has(k):
		if is_instance_valid(_buff_fx[k]):
			_buff_fx[k].queue_free()
		_buff_fx.erase(k)
	if k == "might":
		recalc_stats()


func clear_buffs() -> void:
	for k in buffs.keys():
		_end_buff(String(k))


# HUD 용 한 줄: "힘 42 · 신속 10"
func buff_text() -> String:
	var parts := PackedStringArray()
	for k in buffs.keys():
		parts.append("%s %d" % [String(BUFFS[String(k)]["label"]), int(ceil(float(buffs[k])))])
	return " · ".join(parts)


func _update_status(delta: float) -> void:
	var dots: Dictionary = RoomFx.status_tick(statuses, delta)
	RoomFx.status_fx_sync(self, statuses, _status_fx, Vector2(0.0, 28.0), 1.0)
	if dots.is_empty() or god_mode or hp <= 0:
		return
	var total: int = 0
	for kind in dots.keys():
		var n: int = int(dots[kind])
		if kind == "poison":
			n = mini(n, maxi(hp - 1 - total, 0))   # 독만으로는 쓰러지지 않는다 (체력 1 에서 멈춤)
		total += n
	if total <= 0:
		return
	hp = maxi(hp - total, 0)   # 지속 피해: 방어력 무시, 경직·밀림 없음
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


func hurt_rect() -> Rect2:
	if _crouched:
		return Rect2(global_position + Vector2(-12, 4), Vector2(24, 24))   # 엎드리면 맞는 범위도 낮아진다
	return Rect2(global_position - Vector2(12, 28), Vector2(24, 56))


# status / status_time: 맞으면 함께 걸리는 상태 이상 (적·보스의 탄과 몸통 박치기가 넘겨 준다). 받아치기·무적이면 걸리지 않는다
# 회피(구르기/대시) 무적 중이면 true: 적·보스 투사체가 맞지 않고 그대로 통과해 날아간다
func dodges_shots() -> bool:
	return hp > 0 and _dodge_inv > 0.0 and invincible > 0.0


# 적·보스의 몸에 닿아도 피해를 받지 않는 순간: 내려찍는 중과 착지 직후 (위에서 덮치는 공격이라 몸에 닿을 수밖에 없다)
func contact_safe() -> bool:
	return (attacking and atk_kind == "plunge") or _contact_safe_t > 0.0


# 지금 맞으면 받아치는지 (적·보스 투사체가 튕겨 나가는 모습을 보여 줄 때 묻는다)
func parries() -> bool:
	return parry_time > 0.0 and invincible <= 0.0 and hp > 0 and not god_mode


# 방어 마법이 걸린 동안의 몸빛: 푸르스름하게 숨 쉬듯 밝아지고, 끝나기 0.8초 전부터 깜빡인다
func _guard_tint() -> Color:
	if guard_time <= 0.0:
		return Color(1, 1, 1)
	var k: float = 0.55 + 0.45 * sin(_anim_t * 5.0)
	if guard_time < 0.8:
		k = 1.0 if int(guard_time * 12.0) % 2 == 0 else 0.0
	return Color(1, 1, 1).lerp(Color(0.8, 1.12, 1.55), k)


var _god_hit_ms: int = 0


# 화면 흔들림 (main.gd _shake_camera)
func _shake(strength: float, duration: float) -> void:
	var host: Node = get_parent()
	if host != null and host.has_method("_shake_camera"):
		host.call("_shake_camera", strength, duration)


# 맞딜 막기 (2027-01-03): 보스전에서 피하지 않고 맞으면서 계속 때리면 맞을 때마다 더 아프다. 한동안 안 맞으면 풀린다
const TRADE_MULT := [1.0, 1.25, 1.7, 2.2, 2.7]   # 맞딜로 잇따라 맞은 횟수 → 받는 피해 배율
const TRADE_RESET := 4.0        # 이 시간(초) 동안 안 맞으면 처음으로
const TRADE_ATTACK := 0.5       # 마지막으로 공격한 지 이 시간 안에 맞으면 '맞딜'
# 보스 공격은 최대 체력에 비례한 만큼은 꼭 들어온다: 기술 표의 피해 1마다 최대 체력의 0.45% (18짜리면 약 8%)
# 레벨을 올려 체력·방어력이 높아져도 보스 공격을 무시하고 서 있을 수 없게 한다
const BOSS_HIT_RATE := 0.0045
var _trade_n: int = 0
var _trade_t: float = 0.0       # 맞딜이 풀릴 때까지 남은 시간
var _attack_ago: float = 9.0    # 마지막으로 공격한 뒤 지난 시간


func _tick_trade(delta: float) -> void:
	_attack_ago = 0.0 if attacking else _attack_ago + delta
	if _trade_t > 0.0:
		_trade_t -= delta
		if _trade_t <= 0.0:
			_trade_n = 0


func _awake_boss() -> Node:
	return get_tree().get_first_node_in_group("boss_awake")


func take_damage(amount: int, knock: Vector2, magic: bool = false, status: String = "", status_time: float = 0.0) -> void:
	if god_mode and hp > 0 and invincible <= 0.0 and Time.get_ticks_msec() - _god_hit_ms > 600:
		_god_hit_ms = Time.get_ticks_msec()   # 무적 모드에서도 맞은 소리는 난다
		RoomFx.sfx("strike", 1.0, -6.0)
	if god_mode or invincible > 0.0 or hp <= 0:
		return

	# 받아치기: 자세를 취한 동안 맞으면 피해를 받지 않고 바로 반격한다
	if parry_time > 0.0:
		parry_time = 0.0
		_guard_pose = GUARD_POSE_TIME
		_guard_anim = "parry"
		invincible = 0.5
		_do_parry(-signf(knock.x))
		return

	# 난이도(쉬움 0.6 / 어려움 1.4)와 판금 세트 5부위(-12%)
	# 바닥값(MIN_DAMAGE_RATE)은 세트 감소 전 피해로 정하고, 모두 합쳐도 원래 피해의 MIN_TOTAL_RATE 아래로는 안 내려간다 (쉬움+판금 13% 막기, 2026-12-16)
	var raw_amount: int = amount
	var diff_amount: float = float(amount) * diff("taken")
	amount = maxi(int(round(diff_amount * (1.0 - set_dmg_cut))), 1)
	if buffs.has("ironskin"):   # 강철 피부 물약
		amount = maxi(int(round(float(amount) * (1.0 - float(BUFFS["ironskin"]["value"])))), 1)
	# 보호막: 받는 피해가 줄어든다
	if guard_time > 0.0:
		amount = int(ceil(float(amount) * guard_mult))
		var gd: float = -signf(knock.x) if knock.x != 0.0 else float(facing)
		RoomFx.fx_spawn_at(get_parent(), "guard_hit", global_position + Vector2(gd * -8.0, 2.0), gd < 0.0, 0.5)   # 몸 앞에 빛 방패가 서서 받아 내고 부서진다
		_guard_pose = GUARD_POSE_TIME
		_guard_anim = "guard"
		facing = 1 if gd > 0.0 else -1   # 맞은 쪽을 보고 막는다
	# 물리 피해는 방어력, 마법 피해는 마법 방어로 비율만큼 줄어든다: 피해 x DEF_SCALE / (DEF_SCALE + 방어) (최소 원래 피해의 MIN_DAMAGE_RATE, 1 이상)
	var floor_rate: float = MIN_DAMAGE_RATE * (guard_mult if guard_time > 0.0 else 1.0)
	var floor_amount: int = maxi(int(ceil(maxf(diff_amount * floor_rate, float(raw_amount) * MIN_TOTAL_RATE * (guard_mult if guard_time > 0.0 else 1.0)))), 1)
	var armor_val: float = float(maxi(mdef if magic else defense, 0))
	var final_amount: int = maxi(int(round(float(amount) * DEF_SCALE / (DEF_SCALE + armor_val))), floor_amount)
	var foe: Node = _awake_boss()
	if foe != null:
		# 난이도·세트·물약·방어 마법은 그대로 듣도록, 줄어든 비율(amount / raw_amount)을 체력 비례 피해에도 곱한다
		var rate: float = float(raw_amount) / maxf(float(foe.dmg_mult), 0.1) * BOSS_HIT_RATE * float(amount) / float(maxi(raw_amount, 1))
		final_amount = maxi(final_amount, int(round(float(max_hp) * rate)))
		if _attack_ago <= TRADE_ATTACK:
			_trade_n = mini(_trade_n + 1, TRADE_MULT.size())
		var tm: float = float(TRADE_MULT[maxi(_trade_n - 1, 0)])
		_trade_t = TRADE_RESET
		final_amount = int(round(float(final_amount) * tm))
		if _trade_n >= 2:
			notice.emit("맞딜! 받는 피해 x%.1f  -  피하고 나서 때리자" % tm)
	hp = maxi(hp - final_amount, 0)
	RoomFx.sfx("hurt")   # 효과음
	RoomFx.sfx("strike", 1.0 if guard_time <= 0.0 else 0.8, -5.0 if guard_time <= 0.0 else -10.0)   # 묵직한 타격음 (방어 마법 중에는 작게)
	if guard_time <= 0.0:
		_shake(3.5, 0.16)
	if status != "" and hp > 0:
		# 지속 피해 한 번 = 맞은 피해의 1/6 (최소 1)
		apply_status(status, status_time, maxi(int(round(float(final_amount) / 6.0)), 1))

	# 슈퍼 아머: 공격 중에는 맞아도 경직되지 않고 밀려나지 않는다 (보르크)
	if attacking and bool(atk_data.get("armor", false)):
		invincible = 0.5
		hp_changed.emit(hp, max_hp)
		if hp <= 0:
			_die()
		return

	velocity = knock
	stun = 0.25
	invincible = 1.0
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	_set_combo(0)  # 맞으면 콤보가 끊긴다
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


# ---------------------------------------------------------------- 함정: 독 늪 (room.gd 가 늪에 발이 잠긴 동안 매 프레임 부른다)
const SWAMP_SLOW := 0.5    # 늪 안 걷는 속도 배율
const SWAMP_JUMP := 0.8    # 늪 안 점프 힘 배율 (한 칸 깊이 늪은 빠져나올 수 있다)
var _swamp_time: float = 0.0   # 늪에 잠겨 있는 동안 남은 시간 (느려짐)
var _swamp_tick: float = 0.0   # 다음 늪 피해까지 남은 시간


func touch_swamp(amount: int, tick: float) -> void:
	if _swamp_time <= 0.0:
		_swamp_tick = tick * 0.5   # 막 들어왔을 때는 조금 뒤에 첫 피해
	_swamp_time = 0.12
	_swamp_tick -= get_physics_process_delta_time()
	if _swamp_tick > 0.0:
		return
	_swamp_tick = tick
	hazard_dot(amount)
	apply_status("poison", 2.5, 1)   # 늪에서 나와도 잠깐 독이 남는다 (상태 이상, 해독제로 풀림)


# ---------------------------------------------------------------- 갈고리 사슬 (능력 "grapple")
# 방의 갈고리 고리(room.gd o 칸, 그룹 "grapple_hooks")에 사슬을 걸어 매달린다.
#   공중에서 E(RB): 가까운 고리에 걸기 (걸 수 있는 고리에는 금빛 조준 표시)
#   매달린 동안: A/D 흔들기, W/S 사슬 감기/풀기, 점프 = 기세를 실어 뛰어오르며 놓기, E/회피 = 그냥 놓기
#   놓으면 이단 점프·공중 대시를 다시 쓸 수 있어서 고리에서 고리로 이어 갈 수 있다
const GRAPPLE_RANGE := 230.0        # 고리를 걸 수 있는 거리 (px, 약 7칸)
const GRAPPLE_MIN := 44.0           # 사슬을 가장 짧게 감았을 때 길이
const GRAPPLE_REEL := 170.0         # W/S 로 감고 푸는 속도 (px/초)
const GRAPPLE_PUMP := 720.0         # A/D 로 흔드는 힘 (사슬에 수직, px/초²)
const GRAPPLE_MAX_SPEED := 620.0    # 매달린 동안 최고 속도
const GRAPPLE_DAMP := 0.12          # 공기 저항 (초당 줄어드는 비율)
const GRAPPLE_HOP := 0.62           # 점프로 놓을 때 위로 튀는 힘 (점프 힘에 곱한다)
const GRAPPLE_CARRY := 1.1          # 점프로 놓을 때 가로 기세 배율
const GRAPPLE_FLING := 0.55         # 놓은 뒤 가로 기세가 남는 시간 (초)
const GRAPPLE_AIR_CONTROL := 900.0  # 기세가 남은 동안 방향키로 바꾸는 힘 (px/초²)
const GRAPPLE_AIR_DRAG := 240.0     # 기세가 남은 동안 방향키를 안 누르면 줄어드는 속도 (px/초²)
const GRAPPLE_COOLDOWN := 0.2       # 놓은 뒤 다시 걸 수 있을 때까지
var _grappling: bool = false
var _hook_node: Node2D = null       # 매달린 고리
var _hook_pos: Vector2 = Vector2.ZERO
var _rope_len: float = 0.0
var _hook_ok: bool = false          # 지금 걸 수 있는 고리가 있는지 (조준 표시)
var _hook_target: Node2D = null
var _grapple_cd: float = 0.0
var _fling: float = 0.0


# 걸 수 있는 고리 고르기: 몸보다 위, 거리 안, 사이에 벽이 없는 것 중 바라보는 쪽을 먼저
func _update_hook_target() -> void:
	var best: Node2D = null
	var best_score := INF
	for h in get_tree().get_nodes_in_group("grapple_hooks"):
		var hn: Node2D = h as Node2D
		if hn == null or not is_instance_valid(hn):
			continue
		var off: Vector2 = hn.global_position - global_position
		if off.y > -12.0 or off.length() > GRAPPLE_RANGE:
			continue
		var score: float = off.length()
		if off.x * float(facing) < -8.0:
			score += 60.0   # 등 뒤 고리는 덜 고른다
		if score < best_score and _hook_clear(hn.global_position):
			best_score = score
			best = hn
	var ok: bool = best != null
	if ok != _hook_ok or best != _hook_target:
		_hook_ok = ok
		_hook_target = best
		queue_redraw()
	elif ok:
		queue_redraw()   # 조준 표시가 깜빡이도록


# 몸(가슴 높이)에서 고리까지 벽(층 1)이 막고 있지 않은지
func _hook_clear(pos: Vector2) -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -10.0), pos, 1, [get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty()


func _start_grapple() -> void:
	if _hook_target == null or not is_instance_valid(_hook_target):
		return
	_hook_node = _hook_target
	_hook_pos = _hook_node.global_position
	_rope_len = clampf(global_position.distance_to(_hook_pos), GRAPPLE_MIN, GRAPPLE_RANGE)
	_grappling = true
	_hook_ok = false
	_fling = 0.0
	_jump_buffer = 0.0
	RoomFx.fx_spawn_at(get_parent(), "hook_latch", _hook_pos, _hook_pos.x < global_position.x, 0.6)
	RoomFx.sfx("parry", 1.5, -8.0)
	# 고리 옆 사슬 셔터(n)가 있으면 끌어당겨 연다 (room.gd grapple_pull)
	var rm = _hook_node.get_parent()
	if rm != null and rm.has_method("grapple_pull"):
		rm.grapple_pull(_hook_pos)


func _end_grapple() -> void:
	_grappling = false
	_hook_node = null
	_grapple_cd = GRAPPLE_COOLDOWN
	queue_redraw()


# 매달린 동안 한 프레임. 계속 매달려 있으면 true (나머지 움직임 처리를 건너뛴다)
func _update_grapple(delta: float, dir: float) -> bool:
	if _hook_node == null or not is_instance_valid(_hook_node) or is_on_floor():
		_end_grapple()
		return false
	_hook_pos = _hook_node.global_position
	# 놓기: 점프 = 기세를 실어 뛰어오름, E 나 회피 = 그냥 놓음
	if Input.is_action_just_pressed(_act_jump):
		velocity.x *= GRAPPLE_CARRY
		velocity.y = minf(velocity.y, 0.0) + jump_velocity * GRAPPLE_HOP * float(_kit.get("jump", 1.0))
		_release_grapple_fling()
		RoomFx.sfx("jump", 1.15)
		return false
	if Input.is_action_just_pressed(_act_interact) or Input.is_action_just_pressed(_act_dodge):
		_release_grapple_fling()
		return false
	# W/S: 사슬 감기 / 풀기
	if Input.is_action_pressed(_act_up):
		_rope_len = maxf(_rope_len - GRAPPLE_REEL * delta, GRAPPLE_MIN)
	elif Input.is_action_pressed(_act_down):
		_rope_len = minf(_rope_len + GRAPPLE_REEL * delta, GRAPPLE_RANGE)
	# A/D: 사슬에 수직으로 밀어 그네처럼 흔든다
	var to_hook: Vector2 = _hook_pos - global_position
	if to_hook.length() < 1.0:
		to_hook = Vector2(0.0, -1.0)
	var radial: Vector2 = to_hook.normalized()
	if dir != 0.0:
		var tangent := Vector2(-radial.y, radial.x)
		if tangent.x * dir < 0.0:
			tangent = -tangent
		velocity += tangent * GRAPPLE_PUMP * delta
		var nf := 1 if dir > 0.0 else -1
		if nf != facing:
			facing = nf
	velocity *= maxf(0.0, 1.0 - GRAPPLE_DAMP * delta)
	velocity = velocity.limit_length(GRAPPLE_MAX_SPEED)
	move_and_slide()
	# 사슬보다 멀어지면 고리 쪽으로 되돌리고, 바깥으로 향하는 속도는 없앤다 (그래서 원을 그리며 흔들린다)
	var off: Vector2 = global_position - _hook_pos
	var d: float = off.length()
	if d > _rope_len and d > 0.001:
		var n: Vector2 = off / d
		move_and_collide(_hook_pos + n * _rope_len - global_position)
		var outward: float = velocity.dot(n)
		if outward > 0.0:
			velocity -= n * outward
	# 사이가 벽에 막히면 사슬이 풀린다
	if not _hook_clear(_hook_pos):
		_release_grapple_fling()
		return false
	return true


func _release_grapple_fling() -> void:
	_end_grapple()
	_fling = GRAPPLE_FLING
	_double_used = false   # 고리에서 고리로 이어 갈 수 있게 이단 점프·공중 대시를 되돌려 준다
	_air_dashes = 0
	_jump_buffer = 0.0
	_coyote = 0.0


# 사슬(매달린 동안)과 조준 표시(걸 수 있는 고리)를 그린다. 좌표는 플레이어 기준
func _draw_grapple() -> void:
	if _grappling:
		var hand := Vector2(float(facing) * 6.0, -8.0)
		var tip: Vector2 = to_local(_hook_pos)
		var seg: Vector2 = tip - hand
		var length: float = seg.length()
		if length < 1.0:
			return
		var u: Vector2 = seg / length
		draw_line(hand, tip, Color(0.08, 0.08, 0.1), 4.0)
		# 쇠사슬 고리: 6px 마다 밝고 어두운 마디를 번갈아 찍는다
		var t := 0.0
		var i := 0
		while t < length:
			var p: Vector2 = hand + u * t
			var c: Color = Color(0.72, 0.75, 0.82) if i % 2 == 0 else Color(0.42, 0.44, 0.5)
			draw_rect(Rect2(p.x - 1.5, p.y - 1.5, 3.0, 3.0), c)
			t += 5.0
			i += 1
		return
	if _hook_ok and _hook_target != null and is_instance_valid(_hook_target):
		# 금빛 네 귀퉁이 조준 표시 (천천히 깜빡인다)
		var c2: Vector2 = to_local(_hook_target.global_position) + Vector2(0.0, -2.0)
		var a: float = 0.55 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.008)
		var col := Color(1.0, 0.82, 0.3, a)
		var r := 13.0
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := c2 + Vector2(sx * r, sy * r)
				draw_line(corner, corner - Vector2(sx * 5.0, 0.0), col, 2.0)
				draw_line(corner, corner - Vector2(0.0, sy * 5.0), col, 2.0)


# ---------------------------------------------------------------- 물 (room.gd 가 몸 가운데가 물 칸(w)에 있는 동안 매 프레임 부른다)
const WATER_SLOW := 0.55       # 물속 걷기·헤엄 속도 배율
const WATER_GRAVITY := 0.3     # 물속 중력 배율 (천천히 가라앉는다)
const WATER_MAX_FALL := 140.0  # 물속에서 가라앉는 최대 속도 (px/초)
const WATER_STROKE := 0.75     # 헤엄쳐 오르기 힘 (점프 힘에 곱한다)
const WATER_STROKE_CD := 0.28  # 헤엄 사이 간격 (초)
var _water_time: float = 0.0   # 물속에 있는 동안 남은 시간
var _stroke_cd: float = 0.0


# ---------------------------------------------------------------- 심연 잠수 (능력 "dive")
# 물(w·v) 속에서 위아래로 자유롭게 헤엄친다. 깊은 물(v)은 능력이 없으면 떠밀려 올라와 들어갈 수 없다.
const DIVE_SPEED := 190.0       # W/S 로 오르내리는 속도 (px/초)
const DIVE_SINK := 35.0         # 아무것도 안 누를 때 천천히 가라앉는 속도
const DIVE_ACCEL := 900.0       # 위아래 속도가 바뀌는 빠르기
const DIVE_SLOW := 0.85         # 잠수 능력이 있을 때 물속 걷기·헤엄 속도 배율 (없으면 WATER_SLOW)
const DEEP_BUOY := 260.0        # 깊은 물이 밀어 올리는 속도 (능력 없을 때)
const DEEP_BUOY_ACCEL := 2600.0
const DIVE_BUBBLE_EVERY := 0.4  # 헤엄치는 동안 거품을 뿜는 간격 (초)
var _deep_time: float = 0.0
var _deep_warned: bool = false
var _bubble_t: float = 0.0


func _diver() -> bool:
	return bool(abilities.get("dive", false))


# 깊은 물 칸(v)에 몸 가운데가 있으면 room.gd 가 매 프레임 부른다
func touch_deep() -> void:
	_deep_time = 0.12


# 잠수 중 움직이면 머리 위로 작은 거품 (pixelfx water/bubbles 한 줄기를 짧게)
func _dive_trail(delta: float) -> void:
	_bubble_t -= delta
	if _bubble_t > 0.0 or velocity.length() < 40.0:
		return
	_bubble_t = DIVE_BUBBLE_EVERY
	RoomFx.fx_spawn_at(get_parent(), "dive_bubbles", global_position + Vector2(float(facing) * 6.0, -16.0), randf() < 0.5, 0.5)


func touch_water(surface: Vector2) -> void:
	if _water_time <= 0.0 and velocity.y > 220.0:
		# 첨벙: 높은 곳에서 물에 떨어지면 물보라가 튀고 확 느려진다 (pixelfx water/splash)
		RoomFx.fx_spawn_at(get_parent(), "fish_splash", Vector2(global_position.x, surface.y + 4.0), randf() < 0.5, 0.55)
		RoomFx.sfx("dodge", 0.7, -6.0)
		velocity.y *= 0.35
	_water_time = 0.12


func in_water() -> bool:
	return _water_time > 0.0


# 지속 피해 (경직·밀려남·무적 시간 없음, 방어력 무시). 독 늪 같은 지형 피해
func hazard_dot(amount: int) -> void:
	if god_mode or hp <= 0 or is_down:
		return
	amount = maxi(int(round(float(amount) * diff("taken"))), 1)   # 난이도
	hp = maxi(hp - amount, 0)
	RoomFx.sfx("hurt", 1.5, -12.0)
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_die()


# from: 공격이 날아온 쪽 (-1 왼쪽 / 1 오른쪽, 0 이면 보는 쪽). 튕겨 나가는 이펙트만 그쪽을 보고, 반격 판정은 보는 쪽 그대로
func _do_parry(from: float = 0.0) -> void:
	RoomFx.sfx("parry")   # 효과음
	var d: float = from if from != 0.0 else float(facing)
	if RoomFx.fx_spawn_at(get_parent(), "deflect", global_position + Vector2(d * 22.0, -8.0), d < 0.0, 0.85) == null:
		RoomFx.fx_spawn_at(get_parent(), "parry", global_position + Vector2(d * 16.0, 28.0))
	var box := Rect2(global_position + Vector2(-70.0 if facing < 0 else -10.0, -40.0), Vector2(80.0, 80.0))
	_hit_list.clear()
	_hit_in_box(box, _parry_damage + _power({}), Vector2(facing * 300.0, -250.0), false, 0.0)
	_add_mp(PARRY_MP)
	queue_redraw()


func _die() -> void:
	# 부활의 영약이 있으면 쓰러지는 대신 그 자리에서 되살아난다
	if pouch_count("elixir") > 0 and not is_down:
		POUCH["elixir"] = pouch_count("elixir") - 1
		hp = maxi(int(float(max_hp) * float(CONSUMABLES["elixir"]["revive"])), 1)
		invincible = 2.5
		stun = 0.0
		hp_changed.emit(hp, max_hp)
		RoomFx.sfx("level_up", 1.2)   # 효과음
		RoomFx.fx_spawn_at(get_parent(), "revive", global_position + Vector2(0.0, 28.0))   # 빛기둥과 날개 (pixelfx holy/resurrection)
		notice.emit("부활의 영약!  다시 일어섰다  (남은 %d)" % pouch_count("elixir"))
		return
	RoomFx.sfx("player_die")   # 효과음
	clear_buffs()   # 쓰러지면 물약 강화도 사라진다
	# 부활 처리는 메인(마지막 세이브 위치)에서 한다
	died.emit()


func revive() -> void:
	is_down = false
	visible = true
	if not is_in_group("players"):
		add_to_group("players")
	hp = max_hp
	stun = 0.0
	clear_status()
	invincible = 1.5
	dodge_time = 0.0
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	buffer = 0.0
	velocity = Vector2.ZERO
	_set_combo(0)
	hp_changed.emit(hp, max_hp)
	queue_redraw()


# 코옵: 쓰러진 상태로 만든다 (보이지 않고, 적의 목표가 되지 않는다)
func down() -> void:
	is_down = true
	clear_status()
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	dodge_time = 0.0
	buffer = 0.0
	_set_combo(0)
	set_physics_process(false)
	visible = false
	remove_from_group("players")


# 코옵: 동료 옆에서 일부 체력으로 되살아난다
func revive_at(pos: Vector2, hp_ratio: float) -> void:
	is_down = false
	visible = true
	if not is_in_group("players"):
		add_to_group("players")
	global_position = pos
	velocity = Vector2.ZERO
	hp = maxi(int(float(max_hp) * hp_ratio), 1)
	stun = 0.0
	clear_status()
	invincible = 1.5
	dodge_time = 0.0
	attacking = false
	atk_index = 0
	atk_kind = "basic"
	buffer = 0.0
	set_physics_process(true)
	hp_changed.emit(hp, max_hp)
	queue_redraw()


func restore_full() -> void:
	hp = max_hp
	mp = max_mp
	clear_status()   # 세이브 지점에서 쉬면 상태 이상도 풀린다
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)


# ---------------------------------------------------------------- 도트 스프라이트
# assets/sprites/player_<캐릭터>.png 가 있으면 도형 대신 그린다 (tools/make_sprites.py 로 생성)
# 시트: 48x48 프레임, 6열 x 7행. 그림은 오른쪽을 보고, 2배로 키워 그린다
# 행: 0 서기(4) 1 달리기(6) 2 점프(오름/내림) 3 공격(4) 4 맞음(2) 5 구르기(4) 6 원거리(2)
const SPRITE_COLS := 6
const SPRITE_ROWS := 7

# ---------------------------------------------------------------- 새 그림체 시트 (PixelLab, 2026-12-19)
# assets/sprites/hd/player_<캐릭터>.png 가 있으면 위 시트 대신 쓴다 (tools/pixellab_hd.py 로 생성)
# 칸 96x96, 8열, 1배. 발바닥은 칸 위에서 78px = 가운데에서 30px 아래 (예전 48칸 2배와 같은 발 위치)
# 행: [행, 프레임 수, 초당 프레임]. pixellab_hd.py 의 ANIMS 와 같아야 함
# 무기마다 다른 그림과 캐릭터 색 바꾸기는 새 시트에는 아직 없음 (새 시트를 쓰면 꺼짐)
const HD_COLS := 8
const HD_ROWS := 19
const HD_SCALE := 1.0
const HD_ANIMS := {
	"idle": [0, 4, 6], "run": [1, 8, 15], "jump": [2, 8, 12], "attack": [3, 8, 16],
	"hit": [4, 4, 12], "dodge": [5, 8, 16], "shoot": [6, 6, 16],
	"attack2": [7, 8, 16], "attack3": [8, 8, 16],
	"dash": [9, 8, 16], "throw": [10, 6, 16], "cast": [11, 6, 12], "uplift": [12, 8, 16],
	"walk": [13, 8, 10],
	"guard": [15, 8, 12], "parry": [16, 6, 14],   # 막기·튕겨내기 (tools/hero_guard.py)
	"run_full": [17, 10, 20],   # 리젤·이안: 한 걸음이 5장이라 두 걸음 10장이 두 줄에 걸쳐 있다 (pixellab_hd.py runfull)
	"shootwalk": [14, 8, 10],   # 아르덴만: 활을 끝까지 당긴 채 걷기 (2026-12-20)
}
# 서기 동작이 다른 캐릭터: [장 수, 초당 장 수]. 이안은 8장으로 천천히 숨쉰다 (tools/sprite_cleanup.py ian_idle)
const HD_IDLE := {"ian": [8, 4.0]}
var _move_anim := ""   # 지금 땅에서 재생 중인 이동 동작 (walk/run)
var _move_t := 0.0
# 원거리 자세 종류: shoot 기본 원거리(K), throw 서브웨폰 던지기, cast 번개 책·시계
var _shoot_kind := "shoot"
var _shoot_len := 0.25        # 이번 원거리 자세 길이 (진행도 계산용)
var _was_air := false
var _land_pose := 0.0         # 착지 순간 잠깐 웅크리는 시간
# 막기·튕겨내기 (tools/hero_guard.py): 받아치기 자세 동안 무기를 세우고, 막거나 튕겨내면 _guard_pose 동안 그 동작
const GUARD_POSE_TIME := 0.42
var _guard_pose := 0.0
var _guard_anim := "guard"
var _parry_len := 0.0         # 받아치기 자세의 전체 길이 (무기를 세우는 진행도 계산용)
var _trail_t := 0.0           # 대시 잔상 간격
# 공격·방어 동작 시트 player_<캐릭터>_act.png (아르덴 tools/arden_rig.py, 나머지 tools/hero_rig.py): 144x112칸 16열. 있으면 아래 행을 먼저 쓴다
const ACT_CELL := Vector2i(144, 112)
const ACT_COLS := 16
const ACT_ROWS := {"uplift": 3, "guard_cast": 4, "guard_stance": 5, "guard": 6, "parry_ready": 7, "parry": 8, "plunge": 9, "jump": 10, "land": 11, "flip": 12}   # 0~2 = 콤보 1·2·3타
const ACT_SPIN := {"arden": 3, "lisel": 3, "ian": 4}   # 한 바퀴 도는 타 (칸을 고르게 나눠 보여 준다)
const GUARD_CAST_TIME := 0.62   # 방어 마법을 쓰는 동작 길이 (움직이거나 공격하면 끊긴다)
const GUARD_CAST_PLANT := 0.24  # 남은 시간이 이만큼일 때 검이 땅에 꽂힌다
var _act_tex: Texture2D = null
var _base_tex: Texture2D = null
const CHAIN_KEEP := 0.3         # 한 타가 끝난 뒤 이 시간 안에 공격하면 다음 타로 이어진다 (조금 천천히 눌러도 3타까지)
var _chain_idx := 0
var _chain_t := 0.0
var _act_used := false          # 이번 프레임을 동작 시트에서 골랐는지
var _guard_cast := 0.0
const FLIP_TIME := 0.38         # 이단 점프 공중제비 길이
const LAND_TIME := 0.26         # 착지해서 일어서는 길이 (움직이면 앞부분만 보이고 끊긴다)
var _flip_t := 0.0
var _land_t := 0.0
var _air_t := 0.0               # 공중에 뜬 뒤 지난 시간
var _fall_v := 0.0              # 마지막으로 떨어지던 속도 (낮은 턱에서는 착지 동작을 하지 않게)
# 콤보 1·2·3타 행과 베기 방향 (h 가로 / v 세로 / spin 한 바퀴 회전 베기 마무리). 올려베기는 uplift 행 + up. 이펙트도 이 방향으로 맞춘다
const HD_ATK_ROWS := ["attack", "attack2", "attack3"]
const HD_ATK_DIR := {
	"arden": ["h", "v", "spin"], "borg": ["v", "h", "spin"], "lisel": ["h", "v", "spin"], "ian": ["h", "v", "h", "spin"],
}
var _hd_rows := 7   # 시트에 실제로 있는 행 수 (옛 7행 시트면 2·3타도 1타 그림)


# 지금 공격이 쓰는 시트 행 (콤보 번호, 올려베기)
func _hd_atk_row() -> String:
	if atk_kind == "uplift" and _hd_has("uplift"):
		return "uplift"
	var i: int = 2 if atk_kind == "uplift" else clampi(atk_index - 1, 0, 2)
	var row: String = HD_ATK_ROWS[i]
	if int(HD_ANIMS[row][0]) >= _hd_rows:
		return "attack"
	return row


func _hd_atk_dir() -> String:
	if atk_kind == "uplift":
		return "up"
	var dirs: Array = HD_ATK_DIR.get(char_id, ["h", "v", "spin"])
	var i: int = clampi(atk_index - 1, 0, dirs.size() - 1)
	if _hd_rows < 9:
		i = 0
	return String(dirs[i])


# 시트에 그 행이 있는지 (옛 시트면 false)
func _hd_has(anim: String) -> bool:
	return int(HD_ANIMS[anim][0]) < _hd_rows


# 대시 잔상: 지금 프레임을 그 자리에 남겨 흐려지게 한다
func _dash_ghost() -> void:
	if _spr == null or get_parent() == null:
		return
	var g := Sprite2D.new()
	g.texture = _spr.texture
	g.hframes = _spr.hframes
	g.vframes = _spr.vframes
	g.frame = _spr.frame
	g.flip_h = _spr.flip_h
	g.scale = _spr.scale
	g.offset = _spr.offset
	g.centered = _spr.centered
	g.global_position = _spr.global_position
	g.z_index = z_index - 1
	g.modulate = Color(0.55, 0.75, 1.0, 0.45)
	get_parent().add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)


# ---------------------------------------------------------------- 캐릭터 색 바꾸기 (팔레트 교체 셰이더)
# 스프라이트는 make_sprites.py 의 정해진 색으로만 그려지므로, 옷 색(main)과 둘째 색(sub)을 정확한 색으로 찾아 바꾼다.
# 무기 아이템 시트(player_<캐릭터>_<아이템>.png)도 옷 색이 같아 셰이더 하나로 모두 바뀐다. 무기 색은 건드리지 않는다
# main: 아르덴 파란 겉옷·망토, 보르크 붉은 옷, 리젤 보라 로브·모자, 이안 붉은 목도리
# sub: 아르덴 갑옷, 보르크 투구·망토, 리젤 머리카락, 이안 두건
const PALETTE_SLOTS := {
	"arden": {"main": ["24346e", "2e4a9a", "19244d", "3a5bbf", "2e4898"],
		"sub": ["9aa4b4", "b8c0cc", "8890a0", "5a6070", "3a3e48", "737b87", "b3bac6", "80868e", "4a5060"]},
	"borg": {"main": ["9a4a36", "7a3a2a", "5b2b1f"], "sub": ["8e7050", "6e5238", "4d3927", "8a8e98", "6a6e78", "4a4d54", "30323a"]},
	"lisel": {"main": ["5a3e9e", "3e2a6e", "2b1d4d", "7454b8", "54388e", "3f2a6a", "322155", "1d152b", "4a3a5e", "2a1e3e"],
		"sub": ["ece0fc", "c4b0e8", "9a84c8"]},
	"ian": {"main": ["d03a40", "b02a30", "7a1a22", "8a1e26"], "sub": ["56644e", "3a4436", "282f25", "1a1f18"]},
}
# 바꾸는 법: h 색상(도, 없으면 그대로) / s 채도 배율 / sa 채도 더하기(회색에 색 입히기) / v 밝기 배율
# 캐릭터 번호 키가 있으면 그 캐릭터만 그 값으로 (원래 색과 겹치는 팔레트를 다르게 보이게)
# unlock: 그 업적(main.gd 업적 번호)을 풀어야 고를 수 있음
const PALETTES := [
	{"name": "기본"},
	{"name": "진홍", "main": {"h": 352.0, "v": 1.05},
		"borg": {"main": {"h": 350.0, "s": 0.95, "v": 1.45}}, "ian": {"main": {"h": 350.0, "v": 1.2}, "sub": {"h": 355.0, "sa": 0.35, "v": 1.1}}},
	{"name": "숲", "main": {"h": 130.0, "s": 0.8},
		"ian": {"main": {"h": 130.0, "s": 0.8}, "sub": {"h": 30.0, "sa": 0.3, "v": 1.2}}},
	{"name": "하늘", "main": {"h": 198.0, "s": 0.85, "v": 1.25},
		"arden": {"main": {"h": 188.0, "s": 0.85, "v": 1.4}}},
	{"name": "칠흑", "main": {"s": 0.15, "v": 0.45}, "sub": {"s": 0.5, "v": 0.5}, "unlock": "BOSS_KNIGHT"},
	{"name": "백은", "main": {"s": 0.1, "v": 1.7}, "sub": {"s": 0.3, "v": 1.2}, "unlock": "ENDING_NORMAL"},
	{"name": "황금", "main": {"h": 44.0, "s": 0.9, "v": 1.5}, "sub": {"h": 42.0, "sa": 0.4, "v": 1.1}, "unlock": "ALL_BOSSES"},
	{"name": "그림자 왕", "main": {"h": 285.0, "s": 0.75, "v": 0.6}, "sub": {"h": 285.0, "sa": 0.25, "v": 0.6}, "unlock": "NG_START",
		"lisel": {"main": {"h": 300.0, "s": 0.5, "v": 0.45}, "sub": {"s": 0.3, "v": 0.6}}},
]
const PALETTE_MAX := 16   # 셰이더가 바꾸는 색 개수 한도 (main + sub)
const PALETTE_SHADER := "shader_type canvas_item;
uniform vec4 src_col[16];
uniform vec4 dst_col[16];
uniform int n_cols = 0;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	for (int i = 0; i < 16; i++) {
		if (i >= n_cols) {
			break;
		}
		if (distance(t.rgb, src_col[i].rgb) < 0.02) {
			t.rgb = dst_col[i].rgb;
			break;
		}
	}
	COLOR = t * tint;
}
"
static var COLORS: Dictionary = {}     # 캐릭터 번호 -> 고른 팔레트 번호 (settings.cfg [colors] 에 저장, 세이브와 따로)
static var ACH_DONE: Dictionary = {}   # main 의 업적 사전 (_ach) 을 그대로 가리킨다: 업적으로 풀리는 색
static var _pal_shader: Shader = null
static var _pal_mats: Dictionary = {}  # "캐릭터|번호" -> ShaderMaterial


static func palette_unlocked(i: int) -> bool:
	if i < 0 or i >= PALETTES.size():
		return false
	var need: String = String(PALETTES[i].get("unlock", ""))
	return need == "" or ACH_DONE.has(need)


static func palette_name(i: int) -> String:
	if i < 0 or i >= PALETTES.size():
		return ""
	return String(PALETTES[i]["name"])


# 지금 쓰는 팔레트 번호 (잠긴 색이 저장돼 있으면 기본)
static func color_of(cid: String) -> int:
	var i: int = int(COLORS.get(cid, 0))
	return i if palette_unlocked(i) else 0


# 풀린 팔레트 중 다음(step 1) / 앞(step -1) 것으로 바꾸고 그 번호를 돌려준다
static func cycle_color(cid: String, step: int) -> int:
	var n: int = PALETTES.size()
	var i: int = color_of(cid)
	for _k in range(n):
		i = (i + step + n) % n
		if palette_unlocked(i):
			break
	COLORS[cid] = i
	return i


static func palettes_locked() -> int:
	var cnt := 0
	for i in range(PALETTES.size()):
		if not palette_unlocked(i):
			cnt += 1
	return cnt


static func _pal_color(hex: String, p: Dictionary) -> Color:
	var c := Color("#" + hex)
	var h: float = c.h
	if p.has("h"):
		h = float(p["h"]) / 360.0
	var s: float = clampf(c.s * float(p.get("s", 1.0)) + float(p.get("sa", 0.0)), 0.0, 1.0)
	var v: float = clampf(c.v * float(p.get("v", 1.0)), 0.0, 1.0)
	return Color.from_hsv(h, s, v, 1.0)


# 캐릭터 + 팔레트 번호 -> 스프라이트에 씌울 재질 (기본 색이면 null)
static func palette_material(cid: String, i: int) -> ShaderMaterial:
	if i <= 0 or i >= PALETTES.size() or not PALETTE_SLOTS.has(cid):
		return null
	var key: String = "%s|%d" % [cid, i]
	if _pal_mats.has(key):
		return _pal_mats[key]
	if _pal_shader == null:
		_pal_shader = Shader.new()
		_pal_shader.code = PALETTE_SHADER
	var pal: Dictionary = PALETTES[i]
	var own: Dictionary = pal.get(cid, {})
	var src := PackedColorArray()
	var dst := PackedColorArray()
	for slot in ["main", "sub"]:
		var p: Dictionary = own.get(slot, pal.get(slot, {}))
		if p.is_empty():
			continue
		for hex in PALETTE_SLOTS[cid].get(slot, []):
			if src.size() >= PALETTE_MAX:
				break
			src.append(Color("#" + String(hex)))
			dst.append(_pal_color(String(hex), p))
	var n: int = src.size()
	while src.size() < PALETTE_MAX:
		src.append(Color(-1.0, -1.0, -1.0, 1.0))
		dst.append(Color(0.0, 0.0, 0.0, 1.0))
	var m := ShaderMaterial.new()
	m.shader = _pal_shader
	m.set_shader_parameter("src_col", src)
	m.set_shader_parameter("dst_col", dst)
	m.set_shader_parameter("n_cols", n)
	_pal_mats[key] = m
	return m


func _update_sprite(delta: float) -> void:
	_anim_t += delta
	_shoot_pose = maxf(_shoot_pose - delta, 0.0)
	var wtype_key: String = char_id + "_" + _weapon_wtype()   # 무기 종류마다 잡는 자세·공격 모션이 다른 시트
	var item_id: String = base_id(String(equipment.get("weapon", "")))   # 강화품(+N)은 원래 무기 그림
	var spr_key: String = wtype_key + "|" + item_id
	if _spr_char != spr_key:
		_spr_char = spr_key
		# 무기 아이템마다 다른 그림(player_<캐릭터>_<아이템 번호>.png) → 무기 종류 시트 → 캐릭터 기본 시트
		var path := "res://assets/sprites/hd/player_%s.png" % char_id
		_hd = ResourceLoader.exists(path)
		if not _hd:
			path = "res://assets/sprites/player_%s_%s.png" % [char_id, item_id]
		if not _hd and (item_id == "" or not ResourceLoader.exists(path)):
			path = "res://assets/sprites/player_%s.png" % wtype_key
		if not ResourceLoader.exists(path):
			path = "res://assets/sprites/player_%s.png" % char_id
		if ResourceLoader.exists(path):
			if _spr == null:
				_spr = Sprite2D.new()
				_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_spr.scale = Vector2(2.0, 2.0)
				_spr.show_behind_parent = true   # 베기 궤적 같은 효과는 그림 위에
				add_child(_spr)
				_pal_applied = -1
			_spr.texture = load(path)
			_spr.hframes = HD_COLS if _hd else SPRITE_COLS
			if _hd:
				_hd_rows = clampi(int(_spr.texture.get_height() / 96), 1, HD_ROWS)
			_spr.vframes = _hd_rows if _hd else SPRITE_ROWS
			_base_tex = _spr.texture
			var act_path: String = "res://assets/sprites/hd/player_%s_act.png" % char_id
			_act_tex = load(act_path) if _hd and ResourceLoader.exists(act_path) else null
			_spr.scale = Vector2(HD_SCALE, HD_SCALE) if _hd else Vector2(2.0, 2.0)
			_pal_applied = -1
			if _hd:
				_spr.material = null
		elif _spr != null:
			_spr.queue_free()
			_spr = null
		queue_redraw()
	if _spr == null:
		return
	if _hd:
		_update_sprite_hd()
		return
	var pal_i: int = color_of(char_id)   # 캐릭터 색 바꾸기 (인벤토리 C)
	if pal_i != _pal_applied:
		_pal_applied = pal_i
		_spr.material = palette_material(char_id, pal_i)
	var row := 0
	var col := 0
	# 엎드린 동안은 구르기 그림을 납작하게 눌러서 쓴다 (발밑 위치는 그대로)
	_spr.scale.y = 1.3 if _crouched else 2.0
	_spr.position.y = 10.0 if _crouched else 0.0
	if _crouched:
		row = 5
		col = int(_anim_t * 16.0) % 4 if absf(velocity.x) > 20.0 else 0
	elif dodge_time > 0.0:
		row = 5
		col = int(_anim_t * 16.0) % 4
	elif stun > 0.0:
		row = 4
		col = 0 if stun > 0.12 else 1
	elif attacking and atk_kind == "plunge":
		row = 3
		col = 2
	elif attacking:
		var t := atk_time
		var a0: float = float(atk_data.get("active_start", 0.0))
		var a1: float = float(atk_data.get("active_end", 0.0))
		row = 3
		if t < a0:
			col = 0
		elif t < (a0 + a1) * 0.5:
			col = 1
		elif t <= a1 + 0.04:
			col = 2
		else:
			col = 3
	elif _shoot_pose > 0.0:
		row = 6
		col = 0 if _shoot_pose > 0.17 else 1   # 0: 당긴 자세(짧게) 1: 놓은 자세
	elif not is_on_floor():
		row = 2
		col = 0 if velocity.y < 0.0 else 1
	elif absf(velocity.x) > 20.0:
		row = 1
		col = int(_anim_t * 12.0) % 6
	else:
		col = int(_anim_t * 5.0) % 4
	_spr.frame = row * SPRITE_COLS + col
	_spr.flip_h = facing < 0
	_spr.self_modulate = RoomFx.status_tint(statuses, _anim_t) * _guard_tint()   # 독은 초록, 화상은 주황, 빙결은 푸르게


# 새 그림체 시트의 프레임 고르기. 동작 판단 순서는 _update_sprite 와 같다
func _hd_frame(anim: String, col: int) -> int:
	var a: Array = HD_ANIMS[anim]
	return int(a[0]) * HD_COLS + clampi(col, 0, int(a[1]) - 1)


# 동작 시트의 프레임 고르기 (고른 뒤 _hd_sheet 가 그림을 바꿔 끼운다)
func _act_frame(row: int, col: int) -> int:
	_act_used = true
	return row * ACT_COLS + clampi(col, 0, ACT_COLS - 1)


func _hd_sheet() -> void:
	var tex: Texture2D = _act_tex if _act_used else _base_tex
	if tex == null or _spr.texture == tex:
		return
	_spr.frame = 0
	_spr.texture = tex
	_spr.hframes = ACT_COLS if _act_used else HD_COLS
	_spr.vframes = int(tex.get_height() / ACT_CELL.y) if _act_used else _hd_rows


func _hd_loop(anim: String) -> int:
	var a: Array = HD_ANIMS[anim]
	return int(_anim_t * float(a[2])) % int(a[1])


func _update_sprite_hd() -> void:
	var f := 0
	var moving := false
	_act_used = false
	var act: bool = _act_tex != null
	var air := not is_on_floor()
	if _was_air and not air and velocity.y >= 0.0 and dodge_time <= 0.0:
		_land_pose = 0.08
		_land_t = LAND_TIME if _fall_v > 260.0 else 0.0
	_was_air = air
	var fd: float = get_physics_process_delta_time()
	_flip_t = maxf(_flip_t - fd, 0.0) if air and not attacking and dodge_time <= 0.0 and stun <= 0.0 else 0.0
	_land_t = 0.0 if air or attacking or dodge_time > 0.0 or (absf(velocity.x) > 20.0 and _land_t < LAND_TIME - 0.08) else maxf(_land_t - fd, 0.0)
	_air_t = _air_t + fd if air else 0.0
	if air:
		_fall_v = velocity.y
	_land_pose = maxf(_land_pose - get_physics_process_delta_time(), 0.0)
	_spr.scale = Vector2(HD_SCALE, HD_SCALE * (0.65 if _crouched else 1.0))
	_spr.position = Vector2(0.0, 10.0 if _crouched else 0.0)
	if _crouched:
		f = _hd_frame("dodge", 6)   # 낮게 웅크린 자세
	elif dodge_time > 0.0 and bool(abilities.get("dash", false)) and _dodge_dir == facing and _hd_has("dash"):
		# 대시(능력): 몸을 앞으로 숙이고 내달림 + 잔상
		# 앞 세 장은 서 있는 그림이라 건너뜀: 3~4 숙이며 출발, 그다음 5~7 내달림 반복
		var prog_d: float = clampf(1.0 - dodge_time / maxf(DASH_DURATION, 0.01), 0.0, 0.999)
		var dcol: int = 3 + int(prog_d * 8.0) if prog_d < 0.25 else 5 + int(_anim_t * 16.0) % 3
		f = _hd_frame("dash", dcol)
		_trail_t -= get_physics_process_delta_time()
		if _trail_t <= 0.0:
			_trail_t = 0.045
			_dash_ghost()
	elif dodge_time > 0.0:
		# 구르기는 처음부터 끝까지 한 번: 뛰어듦 → 몸을 말아 구름 → 웅크려 착지 (시트 8장을 회피 시간에 나눠 씀)
		var total: float = DASH_DURATION if bool(abilities.get("dash", false)) else DODGE_DURATION
		var prog: float = clampf(1.0 - dodge_time / maxf(total, 0.01), 0.0, 0.999)
		f = _hd_frame("dodge", int(prog * float(HD_ANIMS["dodge"][1])))
	elif _guard_pose > 0.0 and not attacking and _hd_has(_guard_anim):
		var gq: float = clampf(1.0 - _guard_pose / GUARD_POSE_TIME, 0.0, 0.999)
		if act:
			f = _act_frame(int(ACT_ROWS[_guard_anim]), int(gq * 16.0))
			_spr.position.x = float(facing) * (4.0 if _guard_anim == "parry" else -4.0) * sin(sqrt(gq) * PI)
		elif _guard_anim == "parry":
			f = _hd_frame("parry", [0, 1, 2, 2, 3, 3, 4, 5][int(gq * 8.0)])   # 맞물렸다가 앞으로 쳐낸다
			_spr.position.x = float(facing) * 5.0 * sin(gq * PI)
		else:
			f = _hd_frame("guard", [4, 4, 5, 5, 6, 6, 3, 7][int(gq * 8.0)])   # 충격에 밀리며 버틴다
			_spr.position.x = -float(facing) * 6.0 * sin(sqrt(gq) * PI)
	elif parry_time > 0.0 and not attacking and _hd_has("guard"):
		var pt: float = _parry_len - parry_time
		if act:
			f = _act_frame(int(ACT_ROWS["parry_ready"]), int(pt / 0.03) if pt < 0.12 else 4 + int((pt - 0.12) * 20.0) % 12)
		else:
			f = _hd_frame("guard", int(pt / 0.05) if pt < 0.1 else 2 + int(pt * 7.0) % 2)
	elif stun > 0.0:
		f = _hd_frame("hit", 3 - int(stun / 0.06))
	elif attacking and atk_kind == "plunge":
		f = _act_frame(int(ACT_ROWS["plunge"]), int(_anim_t * 24.0) % ACT_COLS) if act else _hd_frame("attack", 5)
	elif attacking:
		# 8장: 0~2 준비, 3~4 타격, 5~7 마무리 (공격마다 길이가 달라도 진행도에 맞춤)
		var t := atk_time
		var a0: float = maxf(float(atk_data.get("active_start", 0.0)), 0.001)
		var a1: float = maxf(float(atk_data.get("active_end", 0.0)), a0 + 0.001)
		var dur: float = maxf(float(atk_data.get("duration", a1 + 0.1)), a1 + 0.001)
		var col := 0
		if t < a0:
			col = int(t / a0 * 3.0)
		elif t <= a1:
			col = 3 + int((t - a0) / (a1 - a0) * 2.0)
		else:
			col = 5 + int((t - a1) / (dur - a1) * 3.0)
		if act:
			if a1 - a0 < 0.05:
				a1 = a0 + (dur - a0) * 0.4   # 탄을 쏘는 공격(리젤)은 판정이 한순간이라 내미는 동작을 볼 시간을 준다
			# 16장: 0~4 예비, 5~9 타격(판정이 살아 있는 동안 휘두름), 10~15 거두기
			if t < a0:
				col = int(t / a0 * 5.0)
			elif t <= a1:
				col = 5 + mini(int((t - a0) / (a1 - a0) * 5.0), 4)
			else:
				col = 10 + int((t - a1) / (dur - a1) * 6.0)
			var arow: int = int(ACT_ROWS["uplift"]) if atk_kind == "uplift" else clampi(atk_index - 1, 0, 2)
			if char_id == "ian" and atk_kind == "basic" and atk_index == 4:
				arow = 13   # 이안 4타: 회전 베기
			if atk_kind == "basic" and atk_index == int(ACT_SPIN.get(char_id, 0)):
				# 회전 베기: 등을 보이며 도는 장(2~8)이 눈에 보이도록 한 장에 약 0.045초씩 고르게
				var sq: float = t / dur
				if sq < 0.13:
					col = int(sq / 0.13 * 2.0)
				elif sq < 0.67:
					col = 2 + int((sq - 0.13) / 0.54 * 7.0)
				else:
					col = 9 + int((sq - 0.67) / 0.33 * 7.0)
			f = _act_frame(arow, col)
		else:
			f = _hd_frame(_hd_atk_row(), col)
	elif act and _guard_cast > 0.0:
		f = _act_frame(int(ACT_ROWS["guard_cast"]), int((1.0 - _guard_cast / GUARD_CAST_TIME) * 16.0))
	elif _charge != "" and _charge_t > CHARGE_TAP * 0.5 and _hd_has("cast"):
		f = _hd_frame("cast", 1)   # 지팡이를 치켜들고 빛을 모은다
	elif _shoot_pose > 0.0:
		var sk: String = _shoot_kind if _hd_has(_shoot_kind) else "shoot"
		var sp: float = clampf(1.0 - _shoot_pose / maxf(_shoot_len, 0.01), 0.0, 0.999)
		if sk == "shoot" and char_id == "arden":
			var bc: int = int(BOW_CURVE[int(sp * float(BOW_CURVE.size()))])
			f = _hd_frame(sk, bc)
			# 활을 당긴 채 땅에서 움직이면 다리가 걷는 그림으로 (양발이 붙은 채 미끄러지지 않게). 놓는 순간(5번)은 그대로
			if is_on_floor() and absf(velocity.x) > 20.0 and bc >= 2 and bc < 5 and _hd_has("shootwalk"):
				moving = true
				if _move_anim != "shootwalk":
					_move_anim = "shootwalk"
					_move_t = 0.0
				_move_t += get_physics_process_delta_time()
				f = _hd_frame("shootwalk", int(_move_t * float(HD_ANIMS["shootwalk"][2])) % int(HD_ANIMS["shootwalk"][1]))
		else:
			f = _hd_frame(sk, int(sp * float(HD_ANIMS[sk][1])))
	elif not is_on_floor() and act and _flip_t > 0.0:
		f = _act_frame(int(ACT_ROWS["flip"]), int((1.0 - _flip_t / FLIP_TIME) * 16.0))
	elif not is_on_floor() and act:
		# 0~1 박차기, 2~6 솟구침, 7~8 꼭대기, 9~11 몸을 세움, 12~15 떨어짐 되풀이 (속도에 맞춰 고른다)
		var ay := velocity.y
		var ac: int = 12 + int(_anim_t * 14.0) % 4
		if ay < 0.0 and _air_t < 0.07:
			ac = int(_air_t / 0.035)
		elif ay < -80.0:
			ac = 2 + int(clampf((ay + 560.0) / 480.0, 0.0, 0.99) * 5.0)
		elif ay < 100.0:
			ac = 7 if ay < 0.0 else 8
		elif ay < 340.0:
			ac = 9 + int((ay - 100.0) / 80.0)
		f = _act_frame(int(ACT_ROWS["jump"]), ac)
	elif not is_on_floor():
		# 앞 두 장은 땅에서 뛰어오르는 그림이라 쓰지 않는다: 2~3 오름, 4~5 꼭대기, 6~7 떨어짐(펄럭임)
		var vy := velocity.y
		var jf := 0
		if vy < -100.0:
			jf = 2 if vy < -320.0 else 3
		elif vy < 320.0:
			jf = 4 if vy < 120.0 else 5
		else:
			jf = 6 + int(_anim_t * 8.0) % 2
		f = _hd_frame("jump", jf)
	elif act and _land_t > 0.0:
		f = _act_frame(int(ACT_ROWS["land"]), int((1.0 - _land_t / LAND_TIME) * 16.0))
	elif _land_pose > 0.0:
		f = _hd_frame("dodge", 7)   # 착지 순간 살짝 웅크림
	elif absf(velocity.x) > 20.0:
		moving = true
		var mv: String = "run" if _running or not _hd_has("walk") else "walk"
		if mv == "run" and _hd_has("run_full"):
			mv = "run_full"
		if mv != _move_anim:   # 걷기 ↔ 달리기가 바뀌거나 새로 움직이기 시작하면 첫 장부터
			_move_anim = mv
			_move_t = 0.0
		_move_t += get_physics_process_delta_time()
		var ma: Array = HD_ANIMS[mv]
		f = _hd_frame(mv, int(_move_t * float(ma[2])) % int(ma[1]))
	elif act and guard_time > 0.0:
		f = _act_frame(int(ACT_ROWS["guard_stance"]), int(_anim_t * 12.0) % ACT_COLS)   # 방어 마법이 걸린 동안: 검을 비껴 세우고 버틴다
	else:
		if HD_IDLE.has(char_id):
			var ia: Array = HD_IDLE[char_id]
			f = int(HD_ANIMS["idle"][0]) * HD_COLS + int(_anim_t * float(ia[1])) % int(ia[0])
		else:
			f = _hd_frame("idle", _hd_loop("idle"))
	if not moving:
		_move_anim = ""   # 멈추거나 뛰어오르거나 공격하면 다음 걸음은 처음부터
	_hd_sheet()
	_spr.frame = f
	_spr.flip_h = facing < 0
	_spr.self_modulate = RoomFx.status_tint(statuses, _anim_t) * _guard_tint()


# ---------------------------------------------------------------- 그리기 (효과와, 스프라이트가 없을 때의 임시 도형)
func _draw() -> void:
	if _spr == null:
		# 회피 중 잔상
		if dodge_time > 0.0:
			for i in range(1, 3):
				var off := -_dodge_dir * 16.0 * float(i)
				var ghost := Color(1, 1, 1, 0.18 / float(i))
				draw_rect(Rect2(off - 10.0, -8.0, 20.0, 22.0), ghost)
				draw_circle(Vector2(off, -18.0), 10.0, ghost)

		draw_rect(Rect2(-9, 12, 8, 16), body_color)
		draw_rect(Rect2(1, 12, 8, 16), body_color)
		draw_rect(Rect2(-10, -8, 20, 22), body_color.darkened(0.15))
		draw_circle(Vector2(0, -18), 10.0, body_color)
		draw_rect(Rect2(facing * 4 - 1.5, -20, 3, 3), Color(0.1, 0.1, 0.15))

	_draw_grapple()

	# 테스트용 무적 표시: 금색 테두리와 머리 위 글자
	if god_mode:
		draw_arc(Vector2(0, 0), 36.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.2, 0.8), 2.0)
		if _god_font == null:
			_god_font = SystemFont.new()
			_god_font.font_names = PackedStringArray(["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
		draw_string(_god_font, Vector2(-30, -40), "무적", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 14, Color(1.0, 0.85, 0.2))

	# 캐릭터 구분용 장식 (스프라이트가 없을 때만)
	var deco := char_id if _spr == null else ""
	match deco:
		"":
			pass
		"borg":
			draw_rect(Rect2(-14, -10, 28, 6), body_color.lightened(0.2))      # 넓은 어깨 갑옷
			draw_rect(Rect2(-12, -30, 4, 6), Color(0.9, 0.85, 0.7))           # 뿔
			draw_rect(Rect2(8, -30, 4, 6), Color(0.9, 0.85, 0.7))
		"lisel":
			draw_colored_polygon(PackedVector2Array([Vector2(-12, -26), Vector2(12, -26), Vector2(0, -44)]), body_color.darkened(0.3))  # 뾰족 모자
		"ian":
			draw_line(Vector2(-facing * 8.0, -10.0), Vector2(-facing * 22.0, -4.0), Color(0.9, 0.4, 0.4), 4.0)  # 목도리
		_:
			draw_rect(Rect2(-facing * 12.0 - 2.0, -8.0, 4.0, 18.0), Color(0.45, 0.55, 0.9))  # 망토

	# 방어 마법·받아치기 자세의 원은 없앴다 (2026-12-27). 방어는 몸빛(_guard_tint), 받아치기는 칼날 빛(parry_ready)으로 보인다
	# 이펙트 시트가 없을 때만 칼날 한 줄로 알린다
	if parry_time > 0.0 and RoomFx.fx_frames("parry_ready") == null:
		draw_line(Vector2(facing * 16.0, 10.0), Vector2(facing * 24.0, -28.0), Color(1.0, 0.95, 0.7), 3.0)

	if not attacking:
		return
	var data: Dictionary = atk_data
	var t := atk_time
	var in_active: bool = t >= float(data["active_start"]) and t <= float(data["active_end"])
	if _melee_fx_on and atk_kind != "plunge":
		return   # 베기 궤적은 pixelfx 시트가 그린다

	match atk_kind:
		"uplift":
			# 위로 올려 베는 궤적
			if in_active:
				var sa := deg_to_rad(-140.0)
				var ea := deg_to_rad(-20.0)
				if facing < 0:
					sa = PI - deg_to_rad(-20.0)
					ea = PI - deg_to_rad(-140.0)
				var r: float = float(data["reach"]) + 14.0
				draw_arc(Vector2(facing * 6.0, -4.0), r, sa, ea, 16, Color(0.6, 0.9, 1.0, 0.95), 8.0)
		"thrust":
			# 앞으로 길게 찌르는 창 모양
			if t <= float(data["active_end"]) + 0.04:
				var reach: float = float(data["reach"])
				var from := Vector2(facing * 8.0, -4.0)
				var to := Vector2(facing * (8.0 + reach), -4.0)
				draw_line(from, to, Color(1.0, 0.85, 0.4, 0.9), 8.0)
				draw_line(from, to, Color(1.0, 1.0, 1.0, 0.95), 3.0)
		"plunge":
			if _act_tex == null:   # 새 동작 시트는 검이 아래를 향한 그림이라 흰 칸이 필요 없다
				draw_rect(Rect2(-8, 20, 16, 40), Color(1.0, 1.0, 1.0, 0.35))
		_:
			# 기본 베기 (탄을 쏘는 기본 공격은 별도로 그리지 않는다)
			if in_active and float(data.get("reach", 0.0)) > 0.0:
				var reach2: float = float(data["reach"])
				var spread := deg_to_rad(60.0)
				var start_a := -spread
				var end_a := spread
				if facing < 0:
					start_a = PI - spread
					end_a = PI + spread
				var col := Color(1, 1, 1, 0.9)
				var width := 6.0
				if atk_index >= _kit["basic"].size():
					col = Color(1.0, 0.85, 0.4, 0.95)
					width = 9.0
				draw_arc(Vector2(facing * 4.0, -6.0), reach2 * 0.9, start_a, end_a, 16, col, width)


# ---------------------------------------------------------------- 탄 (기본 공격과 특수기가 쏘는 것)
class Wave extends Node2D:
	var velocity: Vector2 = Vector2.ZERO
	var damage: int = 12
	var life: float = 0.9
	var shooter = null
	var pierce: bool = false
	var homing: bool = false
	var ground: bool = false
	var radius: float = 14.0
	var color: Color = Color(0.5, 0.95, 1.0)
	var shape: String = "orb"    # orb 구슬 / arrow 화살 / axe 투척 도끼 / dagger 단검 / lightning 번개 / fire 불 / ice 얼음
	var gravity: float = 0.0     # 포물선으로 날아가는 탄 (투척 도끼)
	var boomerang: bool = false  # 서브웨폰 십자가: 앞으로 날아갔다가 되돌아온다
	var tex: Texture2D = null    # 서브웨폰 새 도트 아이콘 (assets/items/hd/sub_*.png, 2026-12-20). 있으면 도형 대신 이 그림을 던진다
	var flask: bool = false      # 서브웨폰 성수: 땅이나 적에 닿으면 깨져서 푸른 불길이 남는다
	var walls: bool = true       # false 면 벽을 뚫고 날아간다 (서브웨폰 도끼/십자가)
	var status: String = ""      # 맞은 적에게 거는 상태 이상 (파이어볼 화상, 얼음 파편 빙결)
	var status_time: float = 0.0
	var stun_hit: float = 0.0    # 맞은 적을 잠깐 굳힌다 (라이트닝 볼)
	var blocker: bool = false    # 서브웨폰 방패: 닿은 적의 탄을 막아 없앤다
	var charged: Dictionary = {}   # 리젤 영창 탄: 큰 그림으로 날고, 부딪히면 터진다 (_charged)
	var _blasted: Array = []
	var _dir0: float = 1.0
	var _returning: bool = false
	var _hit: Array = []
	var _t: float = 0.0
	var _rot: float = 0.0
	var _fx = null   # pixelfx 탄 그림 (시트가 없으면 null 이고 아래 _draw 로 그린다)
	var _spins: bool = false   # 시트 안에서 스스로 도는 그림: 각도 대신 좌우만 뒤집는다
	const SUB_FLY_SIZE := 0.5  # 시트 한 점 = 화면 한 점 (캐릭터 도트와 같은 크기)

	func _aim_fx() -> void:
		if _spins:
			_fx.scale.x = absf(_fx.scale.x) * (-1.0 if velocity.x < 0.0 else 1.0)
		else:
			_fx.rotation = velocity.angle()

	# 약점 태그 (enemy.gd WEAKNESS): 모든 탄은 ranged, 모양과 상태 이상으로 마법·불·얼음·성스러움·무거운 무기
	func tags() -> Array:
		var t: Array = ["ranged"]
		if is_magic():
			t.append("magic")
		if shape == "fire" or status == "burn":
			t.append("fire")
		if shape == "ice" or status == "freeze":
			t.append("frost")
		if flask or shape == "cross" or (shooter != null and is_instance_valid(shooter) and shooter.has_method("has_holy") and shooter.has_holy()):
			t.append("holy")
		if shape == "axe" or shape == "shield":
			t.append("heavy")
		return t

	func is_magic() -> bool:
		return shape in ["orb", "lightning", "fire", "ice"]

	# 영창 탄이 터진다: 둘레의 적도 휩쓴다 (꿰뚫는 탄은 맞힐 때마다 터지지만 한 적은 한 번만 휩쓸린다)
	func _blast(at: Vector2) -> void:
		var r: float = float(charged["blast"])
		var c: float = float(charged["charge"])
		RoomFx.fx_spawn_at(get_parent(), "spell_burst_" + String(charged["element"]), at, velocity.x < 0.0, r / 170.0)
		RoomFx.sfx("slam", 1.25 - 0.4 * c, -6.0 + 4.0 * c)
		if shooter != null and is_instance_valid(shooter):
			shooter._shake(2.0 + 4.0 * c, 0.2)
		SpellWall.hurt(self, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), charged, int(round(float(damage) * 0.6)), shooter, _blasted, 0.0)

	# 부딪힌 자리 이펙트. 성수·십자가·방패는 제 이펙트가 따로 있다
	func _impact(at: Vector2, on_wall: bool) -> void:
		if ground:
			return
		if not charged.is_empty():
			_blast(at)
			return
		if is_magic():
			RoomFx.fx_impact(get_parent(), at, velocity.x, true, color, clampf(radius / 28.0, 0.35, 0.6))
		elif on_wall and shape in ["arrow", "dagger", "axe"]:
			RoomFx.fx_impact(get_parent(), at, velocity.x, false, color, 0.45)
		elif not on_wall and shape == "cross":
			RoomFx.fx_impact(get_parent(), at, velocity.x, true, color, 0.5)   # 금빛 파동
		elif not on_wall and shape in ["dagger", "axe", "shield"] and _fx != null:
			RoomFx.fx_impact(get_parent(), at, velocity.x, false, color, 0.45)

	func _ready() -> void:
		if not charged.is_empty():
			_fx = RoomFx.fx_attach(self, "spell_big_" + String(charged["element"]), 0.55 + 0.6 * float(charged["charge"]))
			if _fx != null:
				z_index = 5
				_aim_fx()
				return
		if ground:
			_fx = RoomFx.fx_attach(self, "wave_ember", 0.45)   # 땅을 타는 불씨 충격파 (pixelfx shadow/shadow-flames)
			if _fx != null:
				_fx.position = Vector2(0.0, 8.0)   # 불길 밑동을 바닥에
			return
		match shape:
			"arrow":
				_fx = RoomFx.fx_attach(self, "proj_arrow", 0.5)   # 화살: 그림을 60%로 줄여 그림. 0.5 = 시트 한 점이 화면 한 점 (더 낮추면 얇은 화살대가 사라진다)
			"fire":
				_fx = RoomFx.fx_attach(self, "proj_fire", clampf(radius / 8.0, 1.0, 1.6))
			"ice":
				_fx = RoomFx.fx_attach(self, "proj_ice", 0.75)
			"lightning":
				_fx = RoomFx.fx_attach(self, "proj_lightning", clampf(radius / 10.0, 0.8, 1.5))
			"dagger", "axe", "flask", "cross", "shield":
				# 서브웨폰·투척 무기: 스스로 돌고 꼬리빛이 달린 새 시트 (pixelfx projectiles/sub-throw, 2026-12-27)
				if tex != null or shape == "shield":
					_fx = RoomFx.fx_attach(self, "sub_%s_fly" % shape, SUB_FLY_SIZE)
					_spins = _fx != null and shape != "dagger"
			"orb":
				_fx = RoomFx.fx_attach(self, "bolt_arcane", clampf(radius / 20.0, 0.45, 0.65))   # 리젤 마탄 (tools/skill_fx.py)
		if _fx != null:
			_aim_fx()
		_dir0 = signf(velocity.x) if velocity.x != 0.0 else 1.0

	func _physics_process(delta: float) -> void:
		life -= delta
		_t += delta
		_rot += delta * 18.0 * signf(velocity.x if velocity.x != 0.0 else 1.0)
		if life <= 0.0:
			if not charged.is_empty():
				_blast(global_position)
			queue_free()
			return
		if homing:
			_steer(delta)
		if gravity > 0.0:
			velocity.y += gravity * delta
		if boomerang:
			# 앞으로 가다가 점점 느려져서 되돌아온다. 돌아올 때는 같은 적을 한 번 더 맞힐 수 있다
			velocity.x -= _dir0 * 1150.0 * delta
			if not _returning and signf(velocity.x) == -_dir0:
				_returning = true
				_hit.clear()
			if _returning and shooter != null and is_instance_valid(shooter):
				velocity.y = clampf((shooter.global_position.y - global_position.y) * 3.0, -300.0, 300.0)
				if global_position.distance_to(shooter.global_position) < 30.0:
					queue_free()
					return

		var next_pos := global_position + velocity * delta
		var ray_mask: int = (1 | PLATFORM_LAYER) if (flask and velocity.y > 0.0) else 1   # 성수는 떨어지면서 발판에도 깨진다
		var q := PhysicsRayQueryParameters2D.create(global_position, next_pos, ray_mask)
		var wall_hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
		if not wall_hit.is_empty():
			# 숨은 벽에 탄이 닿았다 (아르덴의 화살 과녁, 리젤의 봉인 룬, 누구나 부수는 벽)
			var wcol = wall_hit.get("collider")
			if wcol != null and is_instance_valid(wcol) and wcol.has_method("hit_by") and not (wcol in _hit):
				_hit.append(wcol)
				if wcol.hit_by(shooter, false, true):
					RoomFx.sfx("hit", 0.8, -4.0)
		if not wall_hit.is_empty() and (walls or flask):
			if flask:
				_burst(wall_hit["position"])
			_impact(wall_hit["position"], true)
			queue_free()
			return
		global_position = next_pos

		var h := radius * (1.6 if ground else 2.4)
		var box := Rect2(global_position - Vector2(radius, h / 2.0), Vector2(radius * 2.0, h))
		for e in get_tree().get_nodes_in_group("enemies"):
			if e in _hit:
				continue
			if box.intersects(e.hurt_rect()):
				_hit.append(e)
				_blasted.append(e)
				var edmg: int = damage
				if e.has_method("weak_mult"):
					edmg = int(round(float(damage) * float(e.weak_mult(tags()))))   # 약점 (enemy.gd WEAKNESS)
				e.take_damage(edmg, Vector2(signf(velocity.x) * 120.0, -60.0))
				if status != "" and e.has_method("apply_status"):
					e.apply_status(status, status_time, maxi(int(round(float(damage) * float(STATUS_POWER.get(status, 0.1)))), 1))
				if stun_hit > 0.0 and e.has_method("apply_stun"):
					e.apply_stun(stun_hit)
				_impact(global_position, false)
				if shooter != null and is_instance_valid(shooter):
					shooter._on_hit_landed()
				if flask:
					_burst(global_position)
					queue_free()
					return
				if not pierce:
					queue_free()
					return
		# 횃불·촛대·통·나무 상자도 탄으로 부술 수 있다
		for pr in get_tree().get_nodes_in_group("props"):
			if pr in _hit:
				continue
			if box.intersects(pr.rect()):
				_hit.append(pr)
				pr.hit()
				if flask:
					_burst(global_position)
					queue_free()
					return
				if not pierce:
					queue_free()
					return
		if blocker:
			_block_shots()
		if _fx != null and not ground:
			_aim_fx()
		queue_redraw()

	# 서브웨폰 방패: 가까이 온 적의 탄을 없앤다
	func _block_shots() -> void:
		for c in shots_of(get_parent()):
			if (c as Node2D).global_position.distance_to(global_position) <= radius * 2.0 + 10.0:
				RoomFx.fx_spawn_at(c.get_parent(), "shield_block", (c as Node2D).global_position + Vector2(0.0, 20.0), velocity.x < 0.0, 0.5)
				RoomFx.sfx("hit", 1.5, -6.0)
				c.queue_free()

	# 지금 방에 날아다니는 적의 탄 (enemy.gd Bolt, boss.gd Projectile). 땅을 타는 회오리는 막을 수 없어서 뺀다
	static func shots_of(main_node: Node) -> Array:
		var out: Array = []
		if main_node == null:
			return out
		var rm = main_node.get("room")
		if rm == null or not (rm is Node) or not is_instance_valid(rm):
			return out
		for c in rm.get_children():
			if not (c is Node2D) or c is CharacterBody2D or c.is_queued_for_deletion():
				continue
			if c.get("velocity") == null or c.get("damage") == null or c.get("status_time") == null:
				continue
			if c.get("cyclone") == true:
				continue
			out.append(c)
		return out

	# 성수가 깨진 자리 아래 바닥에 푸른 불길을 남긴다
	func _burst(at: Vector2) -> void:
		var parent: Node = get_parent()
		if parent == null:
			return
		var floor_y: float = at.y
		var q := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -6.0), at + Vector2(0.0, 120.0), 1 | PLATFORM_LAYER)
		var down: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
		if not down.is_empty():
			floor_y = float(down["position"].y)
		RoomFx.fx_spawn_at(parent, "sub_flask_burst", Vector2(at.x, floor_y), randf() < 0.5, 0.6)   # 유리와 물이 왕관처럼 튄다
		RoomFx.sfx("magic", 1.4, -3.0)   # 유리가 깨지며 불이 붙는 소리
		var f := HolyFire.new()
		f.damage = damage
		f.shooter = shooter
		f.position = Vector2(at.x, floor_y)
		parent.add_child(f)

	func _steer(delta: float) -> void:
		var best = null
		var best_d := 450.0
		for e in get_tree().get_nodes_in_group("enemies"):
			var d := global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
		if best != null:
			var spd := velocity.length()
			var want: Vector2 = (best.global_position - global_position).normalized() * spd
			velocity = velocity.lerp(want, minf(5.0 * delta, 1.0))

	func _draw() -> void:
		if _fx != null:
			return
		var dir := signf(velocity.x)
		if dir == 0.0:
			dir = 1.0
		if ground:
			draw_rect(Rect2(-radius, -radius * 0.8, radius * 2.0, radius * 1.6), Color(color.r, color.g, color.b, 0.85))
			return
		var r := radius
		if tex != null:
			_draw_tex(dir)
			return
		match shape:
			"arrow":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1.0))
				draw_line(Vector2(-16, 0), Vector2(8, 0), Color(0.6, 0.45, 0.28), 3.0)
				draw_colored_polygon(PackedVector2Array([Vector2(8, -5), Vector2(18, 0), Vector2(8, 5)]), color)
				draw_line(Vector2(-16, 0), Vector2(-21, -5), Color(0.9, 0.9, 0.9), 2.0)
				draw_line(Vector2(-16, 0), Vector2(-21, 5), Color(0.9, 0.9, 0.9), 2.0)
				draw_line(Vector2(-12, 0), Vector2(-17, -5), Color(0.9, 0.9, 0.9), 2.0)
				draw_line(Vector2(-12, 0), Vector2(-17, 5), Color(0.9, 0.9, 0.9), 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"axe":
				draw_set_transform(Vector2.ZERO, _rot, Vector2.ONE)
				draw_line(Vector2(0, r * 1.1), Vector2(0, -r * 0.9), Color(0.6, 0.45, 0.28), 4.0)
				draw_colored_polygon(PackedVector2Array([Vector2(-1, -r * 0.9), Vector2(r * 1.1, -r * 1.2),
					Vector2(r * 1.2, r * 0.1), Vector2(-1, -r * 0.1)]), color)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"dagger":
				draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
				draw_colored_polygon(PackedVector2Array([Vector2(-2, -3.5), Vector2(15, 0), Vector2(-2, 3.5)]), color)
				draw_line(Vector2(-3, -6), Vector2(-3, 6), Color(0.85, 0.7, 0.4), 3.0)
				draw_line(Vector2(-3, 0), Vector2(-11, 0), Color(0.5, 0.35, 0.25), 3.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"lightning":
				draw_circle(Vector2.ZERO, r * 1.5, Color(color.r, color.g, color.b, 0.2))
				draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.9))
				draw_circle(Vector2.ZERO, r * 0.5, Color(1, 1, 1, 0.95))
				for i in range(6):
					var ang: float = float(i) * TAU / 6.0 + _t * 9.0
					var p1: Vector2 = Vector2(cos(ang), sin(ang)) * r
					var p2: Vector2 = Vector2(cos(ang + 0.35), sin(ang + 0.35)) * r * 1.5
					var p3: Vector2 = Vector2(cos(ang - 0.1), sin(ang - 0.1)) * r * 1.95
					draw_line(p1, p2, Color(1, 1, 0.8), 2.0)
					draw_line(p2, p3, Color(1, 1, 0.8), 2.0)
				draw_circle(Vector2(-dir * r * 1.3, 0.0), r * 0.7, Color(color.r, color.g, color.b, 0.25))
			"fire":
				draw_circle(Vector2(-dir * r * 1.2, 0.0), r * 0.9, Color(1.0, 0.3, 0.1, 0.35))
				draw_circle(Vector2(-dir * r * 0.6, 0.0), r * 1.05, Color(1.0, 0.45, 0.15, 0.55))
				draw_circle(Vector2.ZERO, r, color)
				draw_circle(Vector2.ZERO, r * 0.55, Color(1.0, 0.9, 0.5))
			"cross":
				draw_set_transform(Vector2.ZERO, _rot * 1.4, Vector2.ONE)
				draw_circle(Vector2.ZERO, r * 1.3, Color(color.r, color.g, color.b, 0.18))
				draw_rect(Rect2(-r * 0.28, -r * 1.1, r * 0.56, r * 2.2), color)
				draw_rect(Rect2(-r * 1.1, -r * 0.28, r * 2.2, r * 0.56), color)
				draw_rect(Rect2(-r * 0.12, -r * 0.9, r * 0.24, r * 1.8), Color(1, 1, 0.85))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"shield":
				var sx: float = maxf(absf(cos(_rot * 0.5)), 0.2)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(sx, 1.0))
				draw_circle(Vector2.ZERO, r, Color(0.85, 0.65, 0.25))
				draw_circle(Vector2.ZERO, r * 0.82, color)
				draw_circle(Vector2.ZERO, r * 0.25, Color(1.0, 0.85, 0.4))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"flask":
				draw_set_transform(Vector2.ZERO, _rot * 0.6, Vector2.ONE)
				draw_circle(Vector2(0, 2), r, Color(0.75, 0.85, 1.0, 0.9))
				draw_circle(Vector2(0, 3), r * 0.65, color)
				draw_rect(Rect2(-2.5, -r - 5.0, 5.0, 6.0), Color(0.8, 0.88, 1.0))
				draw_rect(Rect2(-3.0, -r - 8.0, 6.0, 3.0), Color(0.55, 0.38, 0.22))
				draw_circle(Vector2(-r * 0.35, -r * 0.1), 1.8, Color(1, 1, 1, 0.9))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"ice":
				draw_set_transform(Vector2.ZERO, velocity.angle(), Vector2.ONE)
				draw_colored_polygon(PackedVector2Array([Vector2(-r, 0), Vector2(0, -r * 0.55), Vector2(r * 1.5, 0), Vector2(0, r * 0.55)]), color)
				draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.3, 0), Vector2(0.2 * r, -r * 0.25), Vector2(r * 1.0, 0)]), Color(1, 1, 1, 0.8))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_:
				draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.9))
				draw_circle(Vector2.ZERO, r * 0.5, Color(1, 1, 1, 0.9))
				draw_circle(Vector2(-dir * r * 0.9, 0.0), r * 0.7, Color(color.r, color.g, color.b, 0.35))

	# 서브웨폰 아이콘 그림으로 그리기: 단검은 날끝이 날아가는 쪽, 도끼·십자가·성수는 빙글빙글, 방패는 납작해졌다 펴지며 돈다
	func _draw_tex(dir: float) -> void:
		var half := tex.get_size() * 0.5
		match shape:
			"dagger":
				draw_set_transform(Vector2.ZERO, velocity.angle() - PI * 0.75, Vector2.ONE)   # 아이콘의 날끝은 왼쪽 아래(135도)
			"axe":
				draw_set_transform(Vector2.ZERO, _rot, Vector2(dir, 1.0))
			"cross":
				draw_set_transform(Vector2.ZERO, _rot * 1.4, Vector2.ONE)
				draw_circle(Vector2.ZERO, half.x * 0.9, Color(color.r, color.g, color.b, 0.18))
			"flask":
				draw_set_transform(Vector2.ZERO, _rot * 0.6, Vector2.ONE)
			"shield":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(maxf(absf(cos(_rot * 0.5)), 0.2), 1.0))
			_:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1.0))
		draw_texture(tex, -half)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------------------------------------------------------------- 성수의 푸른 불길 (서브웨폰)
# 바닥을 따라 잠깐 타오르며 안에 있는 적에게 0.25초마다 피해를 준다. 그림은 pixelfx fire/spirit-flame 시트
class HolyFire extends Node2D:
	var damage: int = 6
	var life: float = 1.8
	var shooter = null
	var _tick: float = 0.0
	var _flames: Array = []
	const HALF_W := 34.0

	func _ready() -> void:
		z_index = 4
		for i in range(3):
			var spr: AnimatedSprite2D = RoomFx.fx_make("holy_flame", i == 1, 0.72 if i == 1 else 0.55)   # 가운데가 가장 높은 불길
			if spr == null:
				break
			spr.position = Vector2(float(i - 1) * 22.0, 0.0)
			add_child(spr)
			spr.play()
			spr.frame = i * 23   # 세 불꽃이 똑같이 움직이지 않게
			_flames.append(spr)

	func _physics_process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if life < 0.4:
			modulate.a = life / 0.4
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.25
			var box := Rect2(global_position - Vector2(HALF_W, 56.0), Vector2(HALF_W * 2.0, 58.0))
			for e in get_tree().get_nodes_in_group("enemies"):
				if box.intersects(e.hurt_rect()):
					var edmg: int = damage
					if e.has_method("weak_mult"):
						edmg = int(round(float(damage) * float(e.weak_mult(["holy", "fire"]))))   # 성수 불길 (약점)
					e.take_damage(edmg, Vector2(0.0, -20.0))
			for pr in get_tree().get_nodes_in_group("props"):
				if box.intersects(pr.rect()):
					pr.hit()
		if _flames.is_empty():
			queue_redraw()

	func _draw() -> void:
		if not _flames.is_empty():
			return
		var a: float = clampf(life / 0.4, 0.0, 1.0)
		for i in range(5):
			var x: float = -HALF_W + 7.0 + float(i) * 14.0
			var h: float = 26.0 + 10.0 * sin(life * 14.0 + float(i) * 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 7.0, 0.0), Vector2(x + 7.0, 0.0), Vector2(x, -h)]), Color(0.35, 0.6, 1.0, 0.75 * a))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 3.0, 0.0), Vector2(x + 3.0, 0.0), Vector2(x, -h * 0.6)]), Color(0.85, 0.95, 1.0, 0.85 * a))


# ---------------------------------------------------------------- 번개 책의 낙뢰 (서브웨폰)
# start 아래 바닥에 pixelfx 낙뢰(lightning/lightning-strike 보랏빛, sub_thunder)를 떨어뜨리고
# 번개가 닿는 순간 그 줄(폭 STRIKE_W)에 있는 적에게 피해 + 잠깐 굳힘
class SubBolt extends Node2D:
	var damage: int = 18
	var shooter = null
	var stun: float = 0.45
	var delay: float = 0.0
	var start: Vector2 = Vector2.ZERO
	var _t: float = 0.0
	var _fired: bool = false
	var _struck: bool = false
	const STRIKE_W := 34.0     # 낙뢰 반 폭
	const STRIKE_H := 260.0    # 바닥에서 위로 맞는 높이
	const BOLT_FRAME := 18     # 시트 0.6초부터 재생 (번개는 0.76초 = 23번 프레임)
	const BOLT_LAG := 0.17     # 재생을 시작하고 번개가 땅에 닿기까지

	func _physics_process(delta: float) -> void:
		_t += delta
		if not _fired and _t >= delay:
			_fired = true
			global_position = _floor_below(start)
			var sp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "sub_thunder", global_position, randf() < 0.5, 0.8)
			if sp != null:
				sp.frame = BOLT_FRAME
			RoomFx.sfx("magic", 1.6, -4.0)
		if _fired and not _struck and _t >= delay + BOLT_LAG:
			_struck = true
			_strike()
		if _t >= delay + BOLT_LAG + 0.3:
			queue_free()
		if _struck and RoomFx.fx_frames("sub_thunder") == null:
			queue_redraw()   # 시트가 없으면 도형으로

	func _floor_below(at: Vector2) -> Vector2:
		var q := PhysicsRayQueryParameters2D.create(at + Vector2(0.0, -10.0), at + Vector2(0.0, 400.0), 1 | PLATFORM_LAYER)
		var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return at + Vector2(0.0, 28.0)
		return hit["position"]

	func _strike() -> void:
		RoomFx.sfx("hit", 0.7, -2.0)
		var box := Rect2(global_position - Vector2(STRIKE_W, STRIKE_H), Vector2(STRIKE_W * 2.0, STRIKE_H + 4.0))
		for e in get_tree().get_nodes_in_group("enemies"):
			if box.intersects(e.hurt_rect()):
				var edmg: int = damage
				if e.has_method("weak_mult"):
					edmg = int(round(float(damage) * float(e.weak_mult(["ranged", "magic"]))))   # 약점 (낙뢰 = 원거리·마법)
				e.take_damage(edmg, Vector2(0.0, -40.0))
				if e.has_method("apply_stun"):
					e.apply_stun(stun)
				if shooter != null and is_instance_valid(shooter):
					shooter._on_hit_landed()
		for pr in get_tree().get_nodes_in_group("props"):
			if box.intersects(pr.rect()):
				pr.hit()

	# 시트가 없을 때의 도형 낙뢰
	func _draw() -> void:
		if not _struck:
			return
		draw_line(Vector2(0, -STRIKE_H), Vector2(8, -STRIKE_H * 0.6), Color(0.85, 0.75, 1.0), 4.0)
		draw_line(Vector2(8, -STRIKE_H * 0.6), Vector2(-6, -STRIKE_H * 0.3), Color(0.85, 0.75, 1.0), 4.0)
		draw_line(Vector2(-6, -STRIKE_H * 0.3), Vector2(0, 0), Color(1, 1, 1), 4.0)


# ---------------------------------------------------------------- 리젤 위+K: 하늘에서 떨어지는 마법 (메테오·빙하 낙하·낙뢰·별똥별)
# start 아래 바닥에 spell_fall_<속성> 시트를 재생하고, "hits" 시각마다 반경 안의 적에게 피해
class SpellFall extends Node2D:
	var data: Dictionary = {}
	var damage: int = 30
	var shooter = null
	var flip: bool = false
	var delay: float = 0.0
	var start: Vector2 = Vector2.ZERO
	var _t: float = 0.0
	var _on: bool = false
	var _n: int = 0
	var _boom: float = 0.0   # 시트가 없을 때 그리는 폭발
	# 메테오의 불덩이 (2026-12-27): 시트 안에서 움직이면 초당 30장이라 뚝뚝 끊겨 보여서, 불덩이만 따로 떼어 화면 프레임마다 옮긴다
	var _drop: AnimatedSprite2D = null
	var _drop_t: float = 0.0
	const DROP_TIME := 0.62                      # tools/element_fx.py HIT·FROM 과 같은 값
	const DROP_FROM := Vector2(-112.0, -142.0)   # 시트 도트 단위

	func _process(delta: float) -> void:
		if _drop != null and is_instance_valid(_drop):
			_drop_t += delta
			_place_drop()

	# 떨어질수록 조금씩 빨라진다
	func _place_drop() -> void:
		var q: float = clampf(_drop_t / DROP_TIME, 0.0, 1.0)
		_drop.position = DROP_FROM * _drop.scale * (1.0 - q * (0.65 + 0.35 * q))

	func _physics_process(delta: float) -> void:
		_t += delta
		if _t < delay:
			return
		var el: String = String(data["element"])
		if not _on:
			_on = true
			var q := PhysicsRayQueryParameters2D.create(start + Vector2(0.0, -10.0), start + Vector2(0.0, 400.0), 1 | PLATFORM_LAYER)
			var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
			global_position = start + Vector2(0.0, 28.0) if hit.is_empty() else hit["position"]
			RoomFx.fx_spawn_at(get_parent(), "spell_fall_" + el, global_position, flip, float(data.get("size_mul", 0.75)))
			_drop = RoomFx.fx_make("spell_drop_" + el, flip, float(data.get("size_mul", 0.75)))
			if _drop != null:
				_drop.z_index = 5
				_place_drop()
				add_child(_drop)
				_drop.play()
		var hits: Array = data["hits"]
		while _n < hits.size() and _t >= delay + float(hits[_n]):
			_strike(_n == 0 and hits.size() == 1)
			_n += 1
		_boom = maxf(_boom - delta, 0.0)
		if _n >= hits.size() and _boom <= 0.0:
			queue_free()
			return
		if RoomFx.fx_frames("spell_fall_" + el) == null:
			queue_redraw()

	func _strike(big: bool) -> void:
		_boom = 0.25
		var r: float = float(data["radius"])
		var one: bool = int(data.get("strikes", 1)) == 1
		if big and one:
			RoomFx.sfx("slam", 0.9, -2.0)
			if shooter != null and is_instance_valid(shooter):
				shooter._shake(5.0, 0.22)
		else:
			RoomFx.sfx("hit", 1.3, -5.0)
		SpellWall.hurt(self, Rect2(global_position - Vector2(r, 150.0 if one else 260.0), Vector2(r * 2.0, 158.0 if one else 268.0)), data, damage, shooter, [], 0.0)

	func _draw() -> void:
		if RoomFx.fx_frames("spell_fall_" + String(data.get("element", ""))) != null or not _on:
			return
		var c: Color = data["color"]
		if _boom > 0.0:
			draw_circle(Vector2(0.0, -20.0), float(data["radius"]) * (1.0 - _boom * 2.0), Color(c.r, c.g, c.b, _boom * 3.0))
		else:
			draw_circle(Vector2(0.0, -maxf(float(data["hits"][0]) + delay - _t, 0.0) * 480.0), 14.0, c)


# ---------------------------------------------------------------- 리젤 아래+K: 바닥을 타고 달리는 마법의 벽 (블레이즈 월 등)
# 적을 꿰뚫고 지나가며 한 번씩 맞힌다. 벽에 막히면 꺼지고, 낮은 곳에서는 바닥으로 내려간다
class SpellWall extends Node2D:
	var data: Dictionary = {}
	var damage: int = 20
	var shooter = null
	var dir: float = 1.0
	var _t: float = 0.0
	var _hit: Array = []
	var _fall: float = 0.0
	var _fx: AnimatedSprite2D = null
	var _size: float = 1.0        # 영창으로 커진 배율
	var _planted: float = INF     # 마지막 방어벽을 세운 x
	var _barrier_hits: Dictionary = {}   # 방어벽들이 함께 쓰는 '적 → 마지막으로 맞은 시각'
	var _tails: Array = []        # 앞머리를 뒤따르는 물결 (2단 하나, 3단 둘)
	var _reach: float = 0.0       # 방어벽을 남기는 거리
	var _x0: float = 0.0
	var _ended: bool = false
	const TAIL_GAP := 50.0
	const TALL := 104.0     # 맞는 높이
	const BACK := 54.0      # 앞머리 뒤로 맞는 길이
	const FADE := 0.16

	func _ready() -> void:
		z_index = 4
		_size = float(data.get("size_mul", 1.0))
		_fx = RoomFx.fx_attach(self, "spell_wall_" + String(data["element"]), 0.75 * _size)
		if _fx != null:
			_fx.scale.x *= dir
			for i in range(1, int(data.get("crests", 1))):
				var tail: AnimatedSprite2D = RoomFx.fx_attach(self, "spell_wall_" + String(data["element"]), 0.75 * _size * (1.0 - 0.14 * float(i)))
				if tail != null:
					tail.scale.x *= dir
					tail.position.x = -dir * TAIL_GAP * float(i)
					tail.show_behind_parent = true
					tail.frame = (i * 9) % 24   # 물결마다 다른 순간
					_tails.append(tail)
			_grow(0.25)
		_x0 = global_position.x
		_reach = float(data["speed"]) * (float(data["life"]) - FADE) * float(data.get("trail", 1.0))

	# 바닥에서 솟아오르고 끝에서 가라앉는 높이
	func _grow(k: float) -> void:
		if _fx != null:
			_fx.scale.y = absf(_fx.scale.x) * k
		for i in range(_tails.size()):   # 뒤 물결은 달려 나간 만큼 늦게 솟는다
			var tail: AnimatedSprite2D = _tails[i]
			tail.scale.y = absf(tail.scale.x) * k * clampf((absf(global_position.x - _x0) - TAIL_GAP * float(i + 1)) / 40.0, 0.0, 1.0)

	func _physics_process(delta: float) -> void:
		_t += delta
		var life: float = float(data["life"])
		if _t >= life:
			queue_free()
			return
		_grow(clampf(0.25 + _t * 7.0, 0.0, 1.0) * clampf((life - _t) / FADE, 0.0, 1.0))
		modulate.a = clampf((life - _t) / FADE, 0.0, 1.0)
		var space := get_world_2d().direct_space_state
		var step: float = float(data["speed"]) * delta * dir
		if _t < life - FADE:
			var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -14.0), global_position + Vector2(step + dir * 12.0, -14.0), 1)
			var wall: Dictionary = space.intersect_ray(q)
			if not wall.is_empty():
				var wcol = wall.get("collider")
				if wcol != null and is_instance_valid(wcol) and wcol.has_method("hit_by"):
					wcol.hit_by(shooter, false, true)   # 숨은 룬 벽도 마법탄처럼 연다
				_crash(wall["position"])
				step = 0.0
			else:   # 옆방으로 이어진 가장자리에는 벽 칸이 없다. 방 끝도 벽처럼 부딪혀 꺼진다 (밖으로 나가면 바닥이 없어 떨어졌음)
				var edge: float = _room_edge()
				if (global_position.x + step + dir * 12.0 - edge) * dir >= 0.0:
					global_position.x = edge - dir * 12.0
					_crash(Vector2(edge, global_position.y - 14.0))
					step = 0.0
		else:
			step = 0.0
			_finish()
		global_position.x += step
		# 발밑 바닥을 따라간다. 바닥이 없으면 떨어진다
		var qf := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -12.0), global_position + Vector2(0.0, 6.0 + _fall * delta), 1 | PLATFORM_LAYER)
		var ground: Dictionary = space.intersect_ray(qf)
		if ground.is_empty():
			_fall = minf(_fall + 2200.0 * delta, 900.0)
			global_position.y += _fall * delta
		else:
			_fall = 0.0
			global_position.y = float(ground["position"].y)
		if _t < life - FADE:
			var tall: float = TALL * _size
			var x0: float = global_position.x - (BACK * _size if dir > 0.0 else 16.0)
			hurt(self, Rect2(x0, global_position.y - tall, BACK * _size + 16.0, tall + 4.0), data, damage, shooter, _hit, dir)
			if data.has("barrier") and not ground.is_empty() and absf(global_position.x - _x0) <= _reach and (_planted == INF or absf(global_position.x - _planted) >= SpellBarrier.STEP):
				_planted = global_position.x
				var b := SpellBarrier.new()
				b.data = data
				b.damage = maxi(int(round(float(damage) * 0.3)), 1)
				b.shooter = shooter
				b.dir = dir
				b.life = float(data["barrier"])
				b.hits = _barrier_hits
				get_parent().add_child(b)
				b.global_position = global_position - Vector2(dir * SpellBarrier.STEP * 0.5, 0.0)
		if _fx == null:
			queue_redraw()

	# 벽이나 방 끝에 부딪혀 불꽃을 튀기고 가라앉는다
	func _crash(at: Vector2) -> void:
		RoomFx.fx_impact(get_parent(), at, dir, true, data["color"], 0.6)
		RoomFx.fx_impact(get_parent(), at - Vector2(0.0, TALL * _size * 0.45), dir, true, data["color"], 0.8 * _size)
		RoomFx.sfx("hit", 0.8, -4.0)
		_t = float(data["life"]) - FADE

	# 3단까지 모은 월은 다 달린 자리에서 한 번 터진다 (월 피해의 절반)
	func _finish() -> void:
		var r: float = float(data.get("burst", 0.0))
		if _ended or r <= 0.0:
			return
		_ended = true
		var at: Vector2 = global_position - Vector2(0.0, 34.0)
		RoomFx.fx_spawn_at(get_parent(), "spell_burst_" + String(data["element"]), at, dir < 0.0, r / 170.0)
		RoomFx.sfx("slam", 0.95, -4.0)
		if shooter != null and is_instance_valid(shooter):
			shooter._shake(4.0, 0.2)
		hurt(self, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), data, int(round(float(damage) * 0.5)), shooter, [], 0.0)

	# 달리는 쪽 방 끝의 x
	func _room_edge() -> float:
		var parent = get_parent()
		var rm = parent.get("room") if parent != null else null
		if rm == null or float(rm.width_px) <= 0.0:
			return INF * dir
		return float(rm.width_px) if dir > 0.0 else 0.0

	# 상자 안의 적과 장식을 때린다 (_done 에 든 것은 건너뛰고, 때린 것을 넣는다). push 0 = 가운데에서 바깥으로
	static func hurt(from: Node2D, box: Rect2, d: Dictionary, dmg: int, who, _done: Array, push: float) -> void:
		var tags: Array = ["ranged", "magic"]
		var el: String = String(d["element"])
		if el == "fire":
			tags.append("fire")
		elif el == "ice":
			tags.append("frost")
		if who != null and is_instance_valid(who) and who.has_method("has_holy") and who.has_holy():
			tags.append("holy")
		for e in from.get_tree().get_nodes_in_group("enemies"):
			if e in _done or not box.intersects(e.hurt_rect()):
				continue
			_done.append(e)
			var edmg: int = dmg
			if e.has_method("weak_mult"):
				edmg = int(round(float(dmg) * float(e.weak_mult(tags))))
			var side: float = push if push != 0.0 else signf(e.global_position.x - from.global_position.x)
			e.take_damage(edmg, Vector2(side * 180.0, -140.0))
			var st: String = String(d.get("status", ""))
			if st != "" and e.has_method("apply_status"):
				e.apply_status(st, float(d.get("status_time", 2.5)), maxi(int(round(float(dmg) * float(STATUS_POWER.get(st, 0.1)))), 1))
			if float(d.get("stun_hit", 0.0)) > 0.0 and e.has_method("apply_stun"):
				e.apply_stun(float(d["stun_hit"]))
			RoomFx.fx_impact(from.get_parent(), e.global_position, side, true, d["color"], 0.45)
			if who != null and is_instance_valid(who):
				who._on_hit_landed()
		for pr in from.get_tree().get_nodes_in_group("props"):
			if not (pr in _done) and box.intersects(pr.rect()):
				_done.append(pr)
				pr.hit()

	func _draw() -> void:
		if _fx != null:
			return
		var c: Color = data["color"]
		for i in range(4):
			var x: float = -dir * float(i) * 14.0
			var h: float = TALL * (1.0 - float(i) * 0.2) * (0.9 + 0.1 * sin(_t * 30.0 + float(i)))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 10.0, 0.0), Vector2(x + 10.0, 0.0), Vector2(x, -h)]), Color(c.r, c.g, c.b, 0.8))


# ---------------------------------------------------------------- 리젤 영창 월이 지나간 자리에 서는 방어벽 한 칸 (2026-12-27)
# 적의 탄을 태워 없애고, 안에 든 적을 0.5초마다 때려 앞으로 밀어낸다. 몸이 큰 보스는 밀리지 않는다
class SpellBarrier extends Node2D:
	var data: Dictionary = {}
	var damage: int = 5
	var shooter = null
	var dir: float = 1.0
	var life: float = 1.5
	var hits: Dictionary = {}   # 같은 월의 방어벽끼리 함께 씀: 여러 칸에 걸친 적도 0.5초에 한 번만
	var _t: float = 0.0
	var _fx: AnimatedSprite2D = null
	const STEP := 56.0      # 칸 사이
	const TALL := 64.0
	const FADE := 0.25

	func _ready() -> void:
		z_index = 3
		_fx = RoomFx.fx_attach(self, "spell_barrier_" + String(data["element"]), float(data.get("bar", 0.55)))
		if _fx != null:
			_fx.frame = randi() % 24   # 칸마다 다른 순간에서 시작해 똑같이 일렁이지 않게
			_fx.scale.x *= 1.0 if randf() < 0.5 else -1.0
		_grow()

	func _grow() -> void:
		if _fx != null:
			_fx.scale.y = absf(_fx.scale.x) * clampf(_t / 0.12, 0.15, 1.0) * clampf((life - _t) / FADE, 0.0, 1.0)

	func _physics_process(delta: float) -> void:
		_t += delta
		if _t >= life:
			queue_free()
			return
		_grow()
		if _fx == null:
			queue_redraw()
		if _t < 0.1 or _t > life - FADE:
			return
		var box := Rect2(global_position - Vector2(STEP * 0.5 + 6.0, TALL), Vector2(STEP + 12.0, TALL + 4.0))
		var now: float = float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)
		var skip: Array = []
		for e in get_tree().get_nodes_in_group("enemies"):
			if now - float(hits.get(e.get_instance_id(), -1.0)) < 0.5:
				skip.append(e)
			elif box.intersects(e.hurt_rect()):
				hits[e.get_instance_id()] = now
		SpellWall.hurt(self, box, data, damage, shooter, skip, dir)
		for c in Wave.shots_of(get_parent()):
			if box.has_point((c as Node2D).global_position):
				RoomFx.fx_impact(get_parent(), (c as Node2D).global_position, -dir, true, data["color"], 0.45)
				RoomFx.sfx("hit", 1.5, -6.0)
				c.queue_free()

	func _draw() -> void:
		if _fx != null:
			return
		var c: Color = data["color"]
		draw_rect(Rect2(-STEP * 0.5, -TALL, STEP, TALL), Color(c.r, c.g, c.b, 0.35 * clampf((life - _t) / FADE, 0.0, 1.0)))


# ---------------------------------------------------------------- 독 함정 (이안)
# 바닥에 놓이면 쇠판이 펼쳐지며 가시가 튀어나오고, 끝나면 접힌다. 공중에서 던지면 바닥까지 떨어진 뒤 펼쳐진다
# 시트 venom_trap: 0~11 펼치기 / 12~35 독이 끓는 고리 / 36~47 접기 (초당 30장)
class Trap extends Node2D:
	var damage: int = 5
	var life: float = 6.0
	var _tick: float = 0.15      # 가시가 다 튀어나온 순간부터 찌른다
	var _t: float = 0.0          # 바닥에 놓인 뒤 지난 시간
	var _fall: float = 0.0
	var _landed: bool = false
	var _fx: AnimatedSprite2D = null
	const FLOOR_Y := 6.0         # 기준점에서 바닥까지
	const OPEN_FRAMES := 12
	const LOOP_FRAMES := 24
	const CLOSE_TIME := 0.4

	func _ready() -> void:
		_fx = RoomFx.fx_make("venom_trap", false, 0.5)
		if _fx != null:
			_fx.position = Vector2(0.0, FLOOR_Y)
			_fx.frame = 1
			add_child(_fx)

	func _physics_process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if not _landed:
			_drop(delta)
			if not _landed:
				return
		_t += delta
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.5
			var box := Rect2(global_position - Vector2(30.0, 24.0), Vector2(60.0, 30.0))
			for e in get_tree().get_nodes_in_group("enemies"):
				if box.intersects(e.hurt_rect()) and e.has_method("take_dot"):
					e.take_dot(damage)
					var ex: float = clampf(e.global_position.x, global_position.x - 24.0, global_position.x + 24.0)
					RoomFx.fx_spawn_at(get_parent(), "venom_bite", Vector2(ex, global_position.y - 6.0), randf() < 0.5, 0.5)
		if _fx != null:
			_fx.frame = _frame()
		else:
			queue_redraw()

	# 발밑 바닥을 찾는다. 없으면 떨어진다. 계단에서는 비탈에 맞춰 기운다
	func _drop(delta: float) -> void:
		var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0.0, -10.0), global_position + Vector2(0.0, FLOOR_Y + 2.0 + _fall * delta), 1 | PLATFORM_LAYER | STAIR_LAYER)
		var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			_fall = minf(_fall + 1800.0 * delta, 900.0)
			global_position.y += _fall * delta
			return
		_landed = true
		global_position.y = float(hit["position"].y) - FLOOR_Y
		var nor: Vector2 = hit["normal"]
		if _fx != null and nor.y < -0.5:
			_fx.rotation = nor.angle() + PI * 0.5

	func _frame() -> int:
		if life < CLOSE_TIME:
			return OPEN_FRAMES + LOOP_FRAMES + mini(int((CLOSE_TIME - life) * 30.0), 11)
		var f: int = int(_t * 30.0)
		return f if f < OPEN_FRAMES else OPEN_FRAMES + (f - OPEN_FRAMES) % LOOP_FRAMES

	# 시트가 없을 때의 도형
	func _draw() -> void:
		if _fx != null:
			return
		var a := clampf(life / 1.0, 0.0, 1.0)
		for i in range(5):
			var x := -24.0 + float(i) * 12.0
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5.0, 6.0), Vector2(x + 5.0, 6.0), Vector2(x, -8.0)]), Color(0.4, 0.85, 0.4, 0.4 + 0.5 * a))
		draw_circle(Vector2(0, 6), 28.0, Color(0.3, 0.8, 0.3, 0.12))
