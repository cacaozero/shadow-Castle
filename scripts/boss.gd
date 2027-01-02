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
	"counter": {"base": 15.0, "cooldown": 10.0, "windup": 0.3},  # 방패 막기 반격
	"wave": {"base": 25.0, "cooldown": 5.0, "windup": 0.9},      # 검기 투척
	"frenzy": {"base": 35.0, "cooldown": 14.0, "windup": 1.0},   # 광폭 연속 베기
	"teleport": {"base": 18.0, "cooldown": 8.0, "windup": 0.5},  # 반대편으로 순간이동
	"quake": {"base": 25.0, "cooldown": 7.0, "windup": 0.8},     # 땅을 타고 번지는 충격파
	"summon": {"base": 30.0, "cooldown": 20.0, "windup": 1.0},   # 졸개 소환
	# --- 도적 ---
	"slash_dash": {"base": 28.0, "cooldown": 4.0, "windup": 0.35},  # 번개 같은 돌진 베기
	"dagger": {"base": 28.0, "cooldown": 5.0, "windup": 0.35},      # 단검 3연속 투척 (조준)
	"backstab": {"base": 26.0, "cooldown": 8.0, "windup": 0.5},     # 사라졌다가 등 뒤에서 베기
	"evade": {"base": 14.0, "cooldown": 7.0, "windup": 0.2},        # 뒤로 재주넘고 단검 투척
	# --- 간수 / 기계 / 용 ---
	"chain": {"base": 26.0, "cooldown": 8.0, "windup": 0.7},        # 사슬로 끌어당긴 뒤 내려찍기
	"gear": {"base": 26.0, "cooldown": 6.0, "windup": 0.6},         # 바닥을 구르는 톱니바퀴
	"breath": {"base": 28.0, "cooldown": 7.0, "windup": 0.9},       # 위에서 아래로 훑는 화염 숨결
	# --- 거대어 / 흑기사 단장 ---
	"breach": {"base": 32.0, "cooldown": 5.5, "windup": 1.0},       # 물속에서 플레이어 아래로 와서 물 밖으로 솟구쳐 덮친다
	"fishdash": {"base": 26.0, "cooldown": 5.0, "windup": 0.7},     # 물속을 가로질러 돌진
	"spit": {"base": 26.0, "cooldown": 4.5, "windup": 0.6},         # 수면 위로 머리를 내밀고 물방울 탄을 뱉는다
	"cleave": {"base": 30.0, "cooldown": 6.0, "windup": 0.9},       # 대검 내려찍기 + 양옆으로 땅을 타는 그림자 불길
	"pillar": {"base": 28.0, "cooldown": 6.0, "windup": 0.9},       # 거대어: 수면에서 솟는 물기둥 (예고 후 폭발)
	# --- 폭풍의 여왕 (7구역 곁가지 선택 보스) ---
	"thunder": {"base": 30.0, "cooldown": 6.5, "windup": 1.0},      # 낙뢰: 플레이어 발밑에 문양이 차오르고 번개가 내리꽂힌다 (pixelfx storm_strike)
	"gust": {"base": 24.0, "cooldown": 7.0, "windup": 0.7},         # 날갯짓 돌풍: 모두를 멀리 밀어내고 깃털 부채 탄
	"cyclone": {"base": 26.0, "cooldown": 8.0, "windup": 0.8},      # 회오리: 바닥을 따라 천천히 가는 회오리 (닿으면 위로 튕겨 오른다)
	"swoop": {"base": 28.0, "cooldown": 5.0, "windup": 0.6},        # 활강 습격: 땅으로 내려와 발톱으로 훑고, 잠깐 땅에 머문다 (공격 기회)
	# --- 혼돈의 목소리 (숨겨진 진보스, chaoswell 방) ---
	"maw": {"base": 30.0, "cooldown": 6.0, "windup": 0.9},          # 심연의 아가리: 플레이어 발밑 웅덩이에서 촉수가 솟는다 (pixelfx chaos_maw, 독·화상·빙결 중 하나)
	"echo": {"base": 26.0, "cooldown": 6.5, "windup": 0.8},         # 메아리: 쓰러진 보스들의 고유 기술을 흉내 낸다 (불길 / 톱니 / 회오리 / 뼈 손 / 그림자 검 / 마도서)
	"voidpull": {"base": 28.0, "cooldown": 12.0, "windup": 0.9},    # 심연의 숨: 모두를 천천히 끌어당긴 뒤 몸 둘레가 터진다 (회피나 반대로 걸어서 버틴다)
	"nova": {"base": 24.0, "cooldown": 10.0, "windup": 1.0},        # 그림자 왕: 사방으로 터지는 탄 고리 2겹
	# --- 보스마다 하나뿐인 기술 (2026-12-27, "보스마다 하나뿐인 기술" 구역 _sig_*) ---
	"gatefall": {"base": 28.0, "cooldown": 8.0, "windup": 1.1},     # 문지기 기사: 쇠창살 문이 차례로 떨어진다
	"smokebomb": {"base": 24.0, "cooldown": 9.0, "windup": 0.6},    # 도적 대장: 독병 → 독 안개 웅덩이
	"clonedance": {"base": 30.0, "cooldown": 13.0, "windup": 1.0},  # 도적 대장: 그림자 분신이 양옆에서 차례로 벤다
	"boneslam": {"base": 30.0, "cooldown": 4.5, "windup": 0.9},     # 묘지기: 거대한 팔 내려치기 + 튀는 뼛조각
	"gravehands": {"base": 28.0, "cooldown": 7.0, "windup": 1.0},   # 묘지기: 뼈 손이 줄지어 솟으며 다가온다
	"bonerain": {"base": 24.0, "cooldown": 9.0, "windup": 0.8},     # 묘지기: 던져 올린 뼈가 떨어진다
	"miasma": {"base": 22.0, "cooldown": 10.0, "windup": 0.8},      # 묘지기: 바닥을 타고 밀려가는 독 안개
	"ribs": {"base": 28.0, "cooldown": 9.0, "windup": 1.0},         # 묘지기: 양옆에서 갈비뼈로 가둔 뒤 가운데
	"pendulum": {"base": 26.0, "cooldown": 11.0, "windup": 1.3},    # 시계탑: 천장에서 큰 시계추가 오간다
	"timebomb": {"base": 28.0, "cooldown": 9.0, "windup": 0.7},     # 시계탑: 시한폭탄
	"rewind": {"base": 20.0, "cooldown": 9.0, "windup": 0.9},       # 시계탑: 조금 전 자리로 시간을 되감는다
	"piston": {"base": 28.0, "cooldown": 4.5, "windup": 0.8},       # 시계탑: 태엽 팔을 길게 뻗어 친다
	"clockhands": {"base": 30.0, "cooldown": 13.0, "windup": 1.4},  # 시계탑: 시곗바늘 두 개가 머리 위에서 바닥까지 돈다
	"bookorbit": {"base": 28.0, "cooldown": 8.0, "windup": 0.8},    # 사서: 돌던 마도서가 한 권씩 날아든다
	"pagestorm": {"base": 26.0, "cooldown": 7.0, "windup": 0.8},    # 사서: 물결치며 날아오는 낱장
	"runeseal": {"base": 28.0, "cooldown": 8.0, "windup": 1.2},     # 사서: 봉인 룬이 차례로 터진다
	"frostverse": {"base": 26.0, "cooldown": 8.0, "windup": 0.9},   # 사서: 땅을 타는 얼음 가시 (빙결)
	"macecombo": {"base": 30.0, "cooldown": 4.5, "windup": 0.8},    # 간수장: 철퇴 올려 치기 → 내려찍기
	"ironball": {"base": 28.0, "cooldown": 7.0, "windup": 0.8},     # 간수장: 사슬 철구를 던졌다 끌어온다
	"cagefall": {"base": 26.0, "cooldown": 10.0, "windup": 1.2},    # 간수장: 쇠우리가 떨어져 가둔다
	"ballspin": {"base": 30.0, "cooldown": 13.0, "windup": 1.0},    # 간수장: 철구를 돌리며 다가온다
	"tailsweep": {"base": 28.0, "cooldown": 5.0, "windup": 0.8},    # 비룡: 꼬리로 앞뒤 바닥을 쓴다
	"firebombs": {"base": 26.0, "cooldown": 8.0, "windup": 0.8},    # 비룡: 불덩이 → 불타는 바닥
	"flyby": {"base": 28.0, "cooldown": 12.0, "windup": 1.0},       # 비룡: 날아올라 방을 가로지르며 불을 떨어뜨린다
	"clawrush": {"base": 28.0, "cooldown": 5.0, "windup": 0.7},     # 비룡: 두 번 덮쳐 할퀸다
	"sunbeam": {"base": 30.0, "cooldown": 11.0, "windup": 1.3},     # 비룡: 낮게 깔리는 태양 광선 (화상)
	"kingrend": {"base": 30.0, "cooldown": 5.0, "windup": 0.9},     # 그림자 왕: 초승달 베기
	"kingdash": {"base": 28.0, "cooldown": 7.0, "windup": 0.8},     # 그림자 왕: 돌진, 지나간 자리가 뒤늦게 터진다
	"shadowswords": {"base": 28.0, "cooldown": 8.0, "windup": 1.0}, # 그림자 왕: 하늘에서 검이 차례로 꽂힌다
	"darkbeam": {"base": 28.0, "cooldown": 11.0, "windup": 1.2},    # 그림자 왕: 낮은 광선, 이어서 높은 광선
	"starfall": {"base": 28.0, "cooldown": 11.0, "windup": 0.9},    # 그림자 왕: 비스듬히 떨어지는 별
	"tidalwave": {"base": 26.0, "cooldown": 24.0, "windup": 5.0},   # 거대어: 방을 덮는 해일. 맨 위 발판만 안전 (예고는 FLOOD_WARN)
	"greatsweep": {"base": 28.0, "cooldown": 5.0, "windup": 0.9},   # 흑기사 단장: 앞을 쓸고 돌아서며 뒤까지
	"execute": {"base": 26.0, "cooldown": 9.0, "windup": 0.8},      # 흑기사 단장: 솟구쳐 머리 위에서 내리꽂는다
	"volley": {"base": 26.0, "cooldown": 11.0, "windup": 1.2},      # 흑기사 단장: 방을 훑는 화살비
	"ghostcharge": {"base": 30.0, "cooldown": 12.0, "windup": 1.1}, # 흑기사 단장: 부하 망령들의 돌격
	"featherfall": {"base": 26.0, "cooldown": 8.0, "windup": 1.1},  # 폭풍의 여왕: 깃털이 한 점으로 내리꽂힌다
	"chainbolt": {"base": 30.0, "cooldown": 9.0, "windup": 1.1},    # 폭풍의 여왕: 마디를 건너뛰는 번개
	"reap": {"base": 30.0, "cooldown": 4.5, "windup": 0.9},         # 금서의 묘지기: 크게 베는 낫
	"scythe": {"base": 28.0, "cooldown": 7.0, "windup": 0.7},       # 금서의 묘지기: 던진 낫이 되돌아온다
	"belltoll": {"base": 28.0, "cooldown": 10.0, "windup": 1.0},    # 금서의 묘지기: 조종 소리의 고리
	"coffins": {"base": 26.0, "cooldown": 9.0, "windup": 1.1},      # 금서의 묘지기: 떨어지는 관 (2페이즈: 원혼이 나온다)
	"wisps": {"base": 24.0, "cooldown": 9.0, "windup": 0.8},        # 금서의 묘지기: 쫓아오는 원혼
	"shove": {"base": 0.0, "cooldown": 7.0, "windup": 0.5},          # 모든 보스 공통: 붙어서 계속 맞으면 기운을 터뜨려 밀쳐 낸다 (맞딜 막기, 아래 PRESS_*)
	"gaze": {"base": 26.0, "cooldown": 10.0, "windup": 1.3},         # 혼돈: 허공의 눈이 노려보고 광선을 쏜다
	"tendrils": {"base": 26.0, "cooldown": 14.0, "windup": 1.1},    # 혼돈: 양옆에서 조여 오는 촉수, 가운데가 안전
	# --- 2027-01-03 보스마다 둘씩 더 (_sig2_* 구역) ---
	"shieldpush": {"base": 24.0, "cooldown": 9.0, "windup": 0.8},   # 문지기 기사: 방패를 앞세워 밀고 들어온다 (앞에서 때리면 막힌다)
	"keyturn": {"base": 28.0, "cooldown": 12.0, "windup": 1.0},     # 문지기 기사: 큰 열쇠가 꽂혀 세 번 돌아가고 불티가 사방으로 터진다
	"bladefan": {"base": 26.0, "cooldown": 8.0, "windup": 0.5},     # 도적 대장: 뛰어올라 공중에서 단검을 부채꼴로 뿌린다
	"deathmark": {"base": 28.0, "cooldown": 13.0, "windup": 0.7},   # 도적 대장: 쫓아오는 처형 표식, 멈춘 자리가 X자로 갈라진다
	"skullroll": {"base": 26.0, "cooldown": 9.0, "windup": 0.9},    # 묘지기: 거대한 해골이 굴러가 벽에 튕겨 돌아온다
	"tombs": {"base": 26.0, "cooldown": 12.0, "windup": 1.0},       # 묘지기: 묘비가 솟고 잠시 뒤 양옆으로 원혼이 낮게 튀어나온다
	"steamvents": {"base": 26.0, "cooldown": 11.0, "windup": 1.1},  # 시계탑: 똑딱 박자에 맞춰 바닥 틈이 번갈아 김을 뿜는다
	"gearwall": {"base": 28.0, "cooldown": 13.0, "windup": 0.9},    # 시계탑: 톱니 벽이 밀려온다. 낮은 벽은 뛰고 높은 벽은 서서 피한다
	"bookpress": {"base": 28.0, "cooldown": 9.0, "windup": 1.2},    # 사서: 거대한 책이 양옆에 펼쳐졌다가 덮인다
	"pagecage": {"base": 28.0, "cooldown": 12.0, "windup": 0.8},    # 사서: 낱장이 플레이어를 둘러싸고 돌다가 한 장씩 꽂힌다
	"shackles": {"base": 22.0, "cooldown": 14.0, "windup": 0.7},    # 간수장: 족쇄 덫을 깐다. 밟으면 발이 묶인다
	"chainnet": {"base": 28.0, "cooldown": 13.0, "windup": 1.1},    # 간수장: 천장과 바닥을 비스듬히 잇는 사슬 그물
	"heatwind": {"base": 26.0, "cooldown": 11.0, "windup": 0.9},    # 비룡: 날갯짓 열풍에 떠밀리는 사이 불티가 위아래로 날아온다
	"firewall": {"base": 26.0, "cooldown": 18.0, "windup": 1.2},    # 비룡: 방 양 끝에서 불길이 조여 와 한동안 싸울 자리가 좁아진다
	"swordline": {"base": 28.0, "cooldown": 10.0, "windup": 0.9},   # 그림자 왕: 양쪽 벽에서 검이 낮게, 높게 번갈아 날아든다
	"judgement": {"base": 28.0, "cooldown": 15.0, "windup": 1.5},   # 그림자 왕: 방의 반쪽이 차례로 무너진다
	"whirlpool": {"base": 26.0, "cooldown": 12.0, "windup": 0.9},   # 거대어: 물속 소용돌이가 끌어당긴다 (발판 위는 안전)
	"bubblemines": {"base": 24.0, "cooldown": 11.0, "windup": 0.7}, # 거대어: 바닥에서 떠오르는 거품 기뢰
	"bombard": {"base": 26.0, "cooldown": 11.0, "windup": 1.0},     # 흑기사 단장: 서 있는 자리를 뒤쫓는 포격. 계속 움직여야 한다
	"earthbreak": {"base": 30.0, "cooldown": 13.0, "windup": 1.1},  # 흑기사 단장: 온 바닥이 박자에 맞춰 흔들린다. 그때마다 뛴다
	"windcut": {"base": 28.0, "cooldown": 9.0, "windup": 0.8},      # 폭풍의 여왕: 비스듬한 바람 칼날이 잇따라 공간을 가른다
	"stormeye": {"base": 28.0, "cooldown": 18.0, "windup": 1.5},    # 폭풍의 여왕: 움직이는 폭풍의 눈. 그 안만 안전하다
	"scythewheel": {"base": 26.0, "cooldown": 11.0, "windup": 0.9}, # 금서의 묘지기: 낫이 소용돌이치며 바깥으로 퍼진다
	"requiem": {"base": 28.0, "cooldown": 15.0, "windup": 1.9},     # 금서의 묘지기: 혼불이 바닥을 덮는다. 혼불이 켜진 촛대 둘레만 안전하다
	"implode": {"base": 26.0, "cooldown": 11.0, "windup": 1.0},     # 혼돈: 멀리 맺힌 별이 혼돈에게로 빨려 들어간다 (등 뒤에서 온다)
	"mimic": {"base": 28.0, "cooldown": 18.0, "windup": 0.9},       # 혼돈: 플레이어가 지나온 길을 그대로 밟는 그림자. 멈추면 잡힌다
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

# 보스 정의. skills: [기술, 쓸 수 있는 최소 페이즈], rage_skill: 페이즈 전환 포효 뒤에 바로 쓰는 기술 (배열이면 2페이즈, 3페이즈), phases: 체력 비율이 이 값 이하로 내려가면 다음 페이즈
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
# 맞딜 막기 (2027-01-03): 제자리에 붙어 서서 계속 때리면 보스가 밀쳐 낸다. 붙어서 맞은 피해가 쌓이고(_press), 떨어지면 빠르게 풀린다
const PRESS_LIMIT := 0.10       # 최대 체력의 이만큼을 붙어서 맞으면 다음 차례에 밀쳐 내기
const PRESS_DECAY := 0.04       # 초당 풀리는 양 (최대 체력 비율)
const PRESS_NEAR := 130.0       # 몸 가장자리에서 이 거리 안에서 때리면 '붙어서 때리는 중'
const SHOVE_RANGE := 110.0      # 밀쳐 내기가 닿는 거리 (몸 가장자리부터)
const SHOVE_LEAD := 0.5         # 예고 시간 (실제 초). 페이즈가 올라도 짧아지지 않는다
var _press: float = 0.0
# 보스 연출
const INTRO_TIME := 2.4         # 등장 연출(이름 컷인) 동안 가만히 있는 시간 (실제 초)
const RAGE_TIME := 1.3          # 2페이즈 돌입 포효 시간 (실제 초). 이 동안은 피해를 받지 않는다
const RAGE_PUSH_RANGE := 260.0  # 포효 충격파가 플레이어를 밀어내는 거리 (보스 크기 배율을 곱한다)
const NOVA_COUNT := 12          # 탄 고리 한 겹의 탄 개수

# status / status_time: 이 보스의 탄(구슬)에 맞은 플레이어에게 거는 상태 이상 (poison 독, burn 화상, freeze 빙결)
const STATUS_RESIST := 0.5      # 보스는 빙결 감속이 절반만, 지속 시간도 절반만 듣는다
const BOSSES := {
	"knight": {"name": "Gatekeeper Knight", "style": "knight", "hp": 520, "tempo": 1.4, "scale": 1.0, "dmg": 1.0, "xp": 200, "walk": 90.0,
		"color": Color(0.42, 0.47, 0.62), "rage": Color(0.55, 0.42, 0.55), "orb": Color(0.6, 0.9, 1.0), "phases": [0.5],
		"skills": [["charge", 1], ["smash", 1], ["counter", 1], ["wave", 1], ["gatefall", 1], ["frenzy", 2], ["shieldpush", 1], ["keyturn", 2]], "rage_skill": "gatefall",
		"drop": "knight_blade", "reward": ""},
	# 도적: 작고 빠르다. 사라졌다가 등 뒤에 나타나고 단검을 던진다
	"captain": {"name": "Crimson Shadow Captain", "style": "rogue", "hp": 480, "tempo": 1.7, "scale": 0.92, "dmg": 1.1, "xp": 300, "walk": 150.0, "approach": 80.0,
		"color": Color(0.55, 0.16, 0.24), "rage": Color(0.9, 0.2, 0.3), "orb": Color(0.9, 0.9, 1.0), "phases": [0.5],
		"skills": [["slash_dash", 1], ["dagger", 1], ["backstab", 1], ["evade", 1], ["smokebomb", 1], ["clonedance", 2], ["bladefan", 1], ["deathmark", 2]], "rage_skill": "clonedance",
		"drop": "knight_armor", "reward": "dash", "status": "poison", "status_time": 4.0},
	# 사령술사: 거대한 묘지기. 땅에서 손이 솟고 해골을 부른다
	"gravekeeper": {"name": "Gravekeeper", "style": "necro", "hp": 700, "tempo": 1.2, "scale": 1.4, "dmg": 1.3, "xp": 420, "walk": 70.0,
		"size": Vector2(90.0, 190.0), "sprite_scale": 1.0,   # 관절 시트가 있으면 hd/ 그림을 쓴다 (tools/gravekeeper_rig.py). 배율은 옛 거상 그림용
		"color": Color(0.55, 0.62, 0.48), "rage": Color(0.75, 0.55, 0.45), "orb": Color(0.6, 1.0, 0.55), "phases": [0.5],
		"skills": [["boneslam", 1], ["gravehands", 1], ["bonerain", 1], ["miasma", 1], ["ribs", 2], ["summon", 2], ["skullroll", 1], ["tombs", 2]], "rage_skill": "gravehands",
		"drop": "grave_charm", "reward": "double_jump", "status": "poison", "status_time": 6.0},
	# 기계: 순간이동과 탄막, 바닥을 구르는 톱니바퀴
	"clockwarden": {"name": "Clock Warden", "style": "machine", "hp": 1150, "tempo": 1.8, "scale": 1.0, "dmg": 1.35, "xp": 520, "walk": 120.0,
		"color": Color(0.75, 0.60, 0.25), "rage": Color(1.0, 0.8, 0.3), "orb": Color(1.0, 0.9, 0.4), "phases": [0.5],
		"skills": [["gear", 1], ["piston", 1], ["pendulum", 1], ["timebomb", 1], ["rewind", 1], ["clockhands", 2], ["steamvents", 1], ["gearwall", 2]], "rage_skill": "clockhands",
		"drop": "clock_gear", "reward": "air_dash"},
	# 마법사: 공중에 떠서 거리를 벌리고 원거리 마법만 쓴다
	"librarian": {"name": "Tome Librarian", "style": "mage", "hp": 850, "tempo": 1.5, "scale": 1.0, "dmg": 1.4, "xp": 640, "walk": 95.0,
		"approach": 420.0, "retreat": 230.0, "hover": 26.0,
		"color": Color(0.50, 0.35, 0.70), "rage": Color(0.75, 0.3, 0.95), "orb": Color(0.8, 0.5, 1.0), "phases": [0.5],
		"skills": [["bookorbit", 1], ["pagestorm", 1], ["runeseal", 1], ["frostverse", 1], ["teleport", 1], ["summon", 2], ["bookpress", 1], ["pagecage", 2]], "rage_skill": "bookorbit",
		"drop": "arcane_staff", "reward": "seal_break", "status": "freeze", "status_time": 2.5},
	# 간수: 느리고 단단하다. 사슬로 끌어당긴 뒤 내려찍는다
	"warden": {"name": "Prison Warden", "style": "jailer", "hp": 1150, "tempo": 1.3, "scale": 1.45, "dmg": 1.6, "xp": 780, "walk": 80.0,
		"color": Color(0.40, 0.45, 0.50), "rage": Color(0.65, 0.4, 0.4), "orb": Color(0.9, 0.7, 0.4), "phases": [0.5],
		"skills": [["chain", 1], ["macecombo", 1], ["ironball", 1], ["cagefall", 1], ["quake", 1], ["ballspin", 2], ["shackles", 1], ["chainnet", 2]], "rage_skill": "cagefall",
		"drop": "guardian_plate", "reward": "key"},
	# 용: 화염 숨결과 불덩이
	"wyrm": {"name": "Shadow Wyrm", "style": "dragon", "hp": 900, "tempo": 1.6, "scale": 1.5, "dmg": 1.7, "xp": 920, "walk": 110.0,
		"color": Color(0.20, 0.40, 0.35), "rage": Color(0.3, 0.7, 0.5), "orb": Color(1.0, 0.6, 0.25), "phases": [0.5],
		"skills": [["breath", 1], ["tailsweep", 1], ["clawrush", 1], ["firebombs", 1], ["flyby", 1], ["sunbeam", 2], ["heatwind", 1], ["firewall", 2]], "rage_skill": "flyby",
		"drop": "dragon_fang", "reward": "glide", "status": "burn", "status_time": 3.0},
	"king": {"name": "The Shadow King", "style": "king", "hp": 1800, "tempo": 1.5, "scale": 1.3, "dmg": 1.9, "xp": 0, "walk": 100.0,
		"color": Color(0.30, 0.25, 0.45), "rage": Color(0.55, 0.2, 0.65), "orb": Color(0.7, 0.4, 1.0), "phases": [0.66, 0.33],
		"skills": [["kingrend", 1], ["kingdash", 1], ["counter", 1], ["shadowswords", 1], ["darkbeam", 2], ["starfall", 2], ["teleport", 2], ["nova", 2], ["summon", 3], ["swordline", 1], ["judgement", 2]], "rage_skill": ["shadowswords", "starfall"],
		"drop": "", "reward": ""},
	# 거대어 (지하 수로): 물속을 헤엄치며 공격하고, 물 밖으로 솟구칠 때가 가장 노리기 좋다. 물속에서도 맞지만 플레이어는 물속에서 느리다
	"leviathan": {"name": "Abyssal Leviathan", "style": "fish", "hp": 820, "tempo": 1.4, "scale": 1.4, "size": Vector2(320.0, 116.0),
		"dmg": 1.45, "xp": 600, "walk": 110.0, "approach": 50.0,
		"color": Color(0.18, 0.36, 0.42), "rage": Color(0.25, 0.55, 0.7), "orb": Color(0.55, 0.85, 1.0), "phases": [0.5],
		"skills": [["breach", 1], ["fishdash", 1], ["spit", 1], ["pillar", 1], ["tidalwave", 2], ["whirlpool", 1], ["bubblemines", 1]], "rage_skill": "tidalwave",
		"drop": "cloth3_armor", "reward": "", "status": "freeze", "status_time": 1.5},
	# 흑기사 단장 (버려진 병영): 흑기사들의 우두머리. 내려찍기 충격파, 3페이즈에 방패병을 부른다
	"commander": {"name": "Dread Commander", "style": "knight", "hp": 1400, "tempo": 1.5, "scale": 1.5, "dmg": 1.7, "xp": 820, "walk": 105.0,
		"color": Color(0.20, 0.18, 0.28), "rage": Color(0.5, 0.15, 0.6), "orb": Color(0.7, 0.45, 1.0), "phases": [0.6, 0.3],
		"skills": [["cleave", 1], ["greatsweep", 1], ["execute", 1], ["volley", 1], ["ghostcharge", 2], ["summon", 3], ["bombard", 1], ["earthbreak", 2]], "rage_skill": "volley",
		"drop": "doom_greatsword", "reward": ""},
	# 폭풍의 여왕 (7구역 곁가지 "폭풍 둥지"의 선택 보스, skyboss 방): 큰 하피. 떠 있다가 활강해 내려오고, 낙뢰와 회오리를 부른다
	# 본편 길이 아니라서 능력 보상은 없고, 전용 귀걸이(tempest_plume)와 경험치·재료를 준다
	"tempest": {"name": "Tempest Queen", "style": "mage", "hp": 1200, "tempo": 1.55, "scale": 1.3, "dmg": 1.6, "xp": 900, "walk": 130.0,
		"approach": 300.0, "retreat": 170.0, "hover": 44.0,
		"color": Color(0.30, 0.42, 0.62), "rage": Color(0.45, 0.75, 1.0), "orb": Color(0.75, 0.9, 1.0), "phases": [0.5],
		"skills": [["swoop", 1], ["thunder", 1], ["gust", 1], ["cyclone", 1], ["featherfall", 1], ["chainbolt", 2], ["windcut", 1], ["stormeye", 2]], "rage_skill": "cyclone",
		"drop": "tempest_plume", "reward": "",
		# 2026-12-16 보상 추가: 생명의 결정 하나 + 8구역 장비 굴림 2번 (bonus_maxup / bonus_loot, main _on_boss_defeated)
		"bonus_maxup": "hp_up", "bonus_loot": 2},
	# 금서의 묘지기 (5구역 곁가지 "봉인된 납골당"의 선택 보스, undercrypt 방, 2026-12-18): 예전 묘지기 그림(두건 쓴 해골 사령술사)을 다시 쓴다.
	# 낫과 조종, 관과 원혼을 다룬다. 능력 보상은 없고 전용 귀걸이와 마나의 결정·장비 굴림
	"undertaker": {"name": "Forbidden Undertaker", "style": "necro", "hp": 1000, "tempo": 1.35, "scale": 1.4, "dmg": 1.45, "xp": 720, "walk": 80.0,
		"color": Color(0.42, 0.40, 0.55), "rage": Color(0.65, 0.45, 0.85), "orb": Color(0.75, 0.6, 1.0), "phases": [0.5],
		"skills": [["reap", 1], ["scythe", 1], ["belltoll", 1], ["coffins", 1], ["wisps", 1], ["summon", 2], ["scythewheel", 1], ["requiem", 2]], "rage_skill": "belltoll",
		"drop": "undertaker_bell", "reward": "", "status": "poison", "status_time": 6.0,
		"song": "boss_gravekeeper", "bonus_maxup": "mp_up", "bonus_loot": 2},
	# 혼돈의 목소리 (숨겨진 진보스): 왕실 묘지 밑 옛 우물에 사는 목소리. 왕과 계약한 존재.
	# 왕의 일기 12장 + 그림자 조각 5개를 모두 모아야 우물 봉인이 풀린다 (main.gd "숨겨진 진보스" 구역). 3페이즈, 능력 보상 없음
	"chaos": {"name": "Voice of Chaos", "style": "mage", "hp": 2100, "tempo": 1.5, "scale": 1.5, "dmg": 1.8, "xp": 2400, "walk": 95.0,
		"approach": 340.0, "retreat": 200.0, "hover": 40.0,
		"color": Color(0.30, 0.06, 0.24), "rage": Color(0.75, 0.15, 0.5), "orb": Color(1.0, 0.4, 0.7), "phases": [0.66, 0.33],
		"skills": [["maw", 1], ["echo", 1], ["gaze", 1], ["teleport", 1], ["voidpull", 2], ["tendrils", 2], ["summon", 3], ["implode", 1], ["mimic", 2]], "rage_skill": ["voidpull", "gaze"],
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
@export var contact_damage: int = 10   # 몸이 닿았을 때 피해 (기술처럼 _d()로 보스·구역 배율이 걸린다. 0이면 없음)
const CONTACT_BOX := Vector2(0.8, 0.85)   # 접촉 판정은 몸 크기보다 조금 작게 (스치기만 해도 맞지 않게)
const CONTACT_PULLS := ["chain", "voidpull", "ng_chainprison"]   # 끌어당기는 기술: 끌려온 몸에 닿은 무적 시간으로 본 공격을 흘리지 않게, 발동 중엔 접촉 피해 없음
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

	_press = maxf(_press - PRESS_DECAY * float(max_hp) * delta, 0.0)
	_anim += delta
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
	if style == "machine":
		_remember_past(delta)
	state_time += dt

	match state:
		"sleep":
			velocity.x = 0.0
			if _player != null and absf(_player.global_position.x - global_position.x) < wake_range:
				state = "intro"
				state_time = 0.0
				add_to_group("boss_awake")   # 보스전이 시작됐다 (player.gd 맞딜 규칙)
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
				_start_skill(_rage_skill())   # 포효가 끝나면 바로 이 보스의 큰 기술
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

	# 몸에 닿았을 때의 피해 (2026-12-27). 등장·포효·쓰러짐과 사라져 있는 동안은 없음
	if _contact_on():
		var body := Rect2(global_position - body_size * CONTACT_BOX / 2.0, body_size * CONTACT_BOX)
		for pl in get_tree().get_nodes_in_group("players"):
			if body.intersects(pl.hurt_rect()) and not pl.contact_safe():
				var kdir := signf(pl.global_position.x - global_position.x)
				if kdir == 0.0:
					kdir = 1.0
				pl.take_damage(_d(contact_damage), Vector2(kdir * 300.0, -250.0))

	move_and_slide()
	if style == "fish":
		_fish_clamp()
	_rescue_if_lost()
	_update_sprite()
	queue_redraw()


func _contact_on() -> bool:
	if contact_damage <= 0 or not (state in ["idle", "windup", "active", "recover"]):
		return false
	if state == "windup" and skill == "backstab":
		return false   # 그림자로 사라진 동안
	return not (state == "active" and skill in CONTACT_PULLS)


func _rage_skill() -> String:
	var r = cfg.get("rage_skill", "nova")
	if r is Array:
		return String(r[clampi(phase - 2, 0, r.size() - 1)])
	return String(r)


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
		"shove":
			_shove_hit()
		"charge":
			velocity.x = facing * 520.0 * tempo
			if _knight_rig:
				_knight_fx("charge")
			else:
				_melee_fx("slash_shadow", true)
		"smash":
			_melee_fx("smash_dark", false, 1.0, body_size.x / 2.0 + 30.0 * _s())
			_knight_fx("down")
		"wave":
			_knight_fx("up")
			_throw(global_position + Vector2(facing * 36.0, 18.0), Vector2(facing * 380.0 * tempo, 0.0), 14, 16.0, "arc_v_steel", 0.42, {"art_frame": 4})
		"counter":
			_stage = 0
			stance = true
		"frenzy":
			_stage = -1
		"teleport":
			_do_teleport()
		"quake":
			_spawn_quake()
		"summon":
			summon.emit([global_position + Vector2(-170.0, 0.0), global_position + Vector2(170.0, 0.0)])
		"slash_dash":
			velocity.x = facing * 820.0 * tempo
			_melee_fx("thrust_blood", true, 0.7, -1.0, 28.0 if _act_rig else 0.0)   # 앞으로 뻗은 칼 높이
		"dagger", "chain":
			_stage = 0
		"backstab":
			_stage = 0
			_do_backstab()
		"evade":
			_stage = 0
			velocity.x = -facing * 460.0 * tempo
			velocity.y = -420.0 * tempo
		"pillar":
			_shock_timer = 0.2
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
			else:
				_sig_start(skill)


func _state_active() -> void:
	var s := _s()
	match skill:
		"shove":
			velocity.x = 0.0
			if state_time >= 0.3:
				_to_recover(0.7)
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
				if _knight_rig and idx > 0:
					_knight_fx("up" if idx == 1 else "down")   # 가로 → 올려 → 내려 베기, 궤적도 칼을 따라간다
				else:
					_melee_fx("slash_shadow", true)   # 연속 베기 한 번마다 (pixelfx)
			velocity.x = facing * 320.0 * tempo if st < 0.15 else 0.0
			if st >= 0.04 and st <= 0.25 and not _hit_done:
				_try_hit(70.0 * s, 80.0 * s, _d(14), Vector2(facing * 300.0, -260.0))
		"quake":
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
				_throw(global_position + _mouth(85.0, 48.0, Vector2(40.0, -8.0)), dir * 440.0 * tempo, 10, 11.0, "proj_fire", 0.42, {"status": "burn", "status_time": 3.0, "color": Color(1.0, 0.5, 0.2)})
				_stage += 1
			if _stage >= 7 and state_time >= 0.8:
				_drop_cone()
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
				_sig_active(skill)


# 근접 공격 이펙트 (pixelfx 시트, room.gd FX_SHEETS). 기준점은 보스 발밑, 보는 쪽으로 뒤집는다.
# follow 면 보스에 붙여서 돌진하는 동안 같이 움직이고, 아니면 그 자리에 남는다. ahead 는 발밑에서 앞으로, up 은 위로 띄울 거리
func _melee_fx(id: String, follow: bool, size_k: float = 1.0, ahead: float = -1.0, up: float = 0.0) -> void:
	var k: float = maxf(_s(), 1.0) * 0.9 * size_k
	if ahead < 0.0:
		ahead = -body_size.x * 0.15   # 베기는 몸 조금 뒤에서 시작해야 궤적이 몸 앞을 덮는다
	var local: Vector2 = Vector2(facing * ahead, body_size.y / 2.0 - up)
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
	if _press >= PRESS_LIMIT * float(max_hp) and style != "fish" and cooldowns.get("shove", 0.0) <= 0.0 and absf(dx) < body_size.x * 0.5 + PRESS_NEAR:
		_press = 0.0
		_start_skill("shove")
		return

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
	if SIG_RANGE.has(skill_name):   # 고유 기술: 알맞은 거리면 자주, 아니면 드물게
		var rg: Array = SIG_RANGE[skill_name]
		s += 25.0 if adx >= float(rg[0]) and adx <= float(rg[1]) else -15.0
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
	if skill_name == "shove":
		_shove_prepare()
	if skill_name == "pillar" and style == "fish":
		# 물기둥 (pixelfx water/geyser): 바닥이 끓어오르다 예고가 끝나는 순간 솟도록 중간부터 재생
		var lead: float = _windup_dur / maxf(tempo, 0.1)
		for gi in range(_pillar_xs.size()):
			var gsp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "fish_geyser", Vector2(float(_pillar_xs[gi]), _pillar_base(gi)), false, 1.4)
			if gsp != null:
				gsp.frame = clampi(int((GEYSER_ERUPT - lead) * 30.0), 0, 60)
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
	_sig_prepare(skill_name)   # 고유 기술: 맞을 자리를 미리 깔고 예고한다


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


# 폭풍의 여왕: 돌풍에 실린 깃털 부채 (페이즈가 오르면 개수가 늘어난다)
func _spawn_fan() -> void:
	var count := 3 + 2 * (phase - 1)
	var spread := deg_to_rad(16.0)
	for i in range(count):
		var ang := (float(i) - float(count - 1) / 2.0) * spread
		var dir := Vector2(float(facing), 0.0).rotated(ang * float(facing))
		_throw(global_position + Vector2(facing * 30.0, 0.0), dir * 360.0 * tempo, 11, 13.0, "boss_feather", 0.5)


# 몸 한가운데에서 사방으로 탄이 고리 모양으로 터진다 (turn: 탄 사이 간격의 몇 칸만큼 돌릴지)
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


# 밀쳐 내기: 발밑에 문양이 뜨고 몸 둘레 바닥이 붉게 물든 뒤 기운이 터진다. 구르기·뒤로 물러나기·점프로 피한다
func _shove_reach() -> float:
	return body_size.x * 0.5 + SHOVE_RANGE


func _shove_prepare() -> void:
	_stage = 0
	_windup_dur = SHOVE_LEAD * tempo
	RoomFx.sfx("boss_roar", 1.5, -8.0)
	var at: Vector2 = global_position + Vector2(0.0, body_size.y / 2.0 + _hover_gap())
	var sg: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "boss_sigil", at, false, _shove_reach() / 66.0)
	if sg != null:
		sg.self_modulate = Color(1.0, 0.45, 0.35)
		sg.speed_scale = 1.2 / SHOVE_LEAD


func _shove_hit() -> void:
	_stage = 1
	var w: float = _shove_reach()
	var at: Vector2 = global_position + Vector2(0.0, body_size.y / 2.0 + _hover_gap())
	RoomFx.fx_spawn_at(get_parent(), "boss_crash", at, facing < 0, w / 200.0)
	RoomFx.sfx("slam", 0.9)
	if get_parent().get_parent() != null and get_parent().get_parent().has_method("_shake_camera"):
		get_parent().get_parent().call("_shake_camera", 7.0, 0.3)
	var top: float = minf(global_position.y - body_size.y * 0.5, at.y - 70.0)
	var box := Rect2(at.x - w, top, w * 2.0, at.y - top)
	for pl in get_tree().get_nodes_in_group("players"):
		if box.intersects(pl.hurt_rect()):
			var kdir := signf(pl.global_position.x - global_position.x)
			if kdir == 0.0:
				kdir = 1.0
			pl.take_damage(_d(18), Vector2(kdir * 620.0, -300.0))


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
	p.bounces = 1   # 벽에 한 번 튕겨 되돌아온다
	p.color = cfg["orb"]
	p.life = 6.0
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
	if (skill in ["spit", "ng_maelstrom", "tidalwave"]) and state in ["windup", "active", "recover"]:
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

	# 문지기 기사의 방패 밀기: 앞에서 때리면 막힌다 (반격은 없다). 뒤로 돌아가면 그대로 맞는다
	if stance and attacked_from_front and skill == "shieldpush" and state == "active":
		RoomFx.sfx("parry", 0.9, -4.0)
		RoomFx.fx_spawn_centered(get_parent(), "guard_hit", global_position + Vector2(float(facing) * body_size.x * 0.5, -6.0), facing < 0, 0.7)
		return

	hp = maxi(hp - amount, 0)
	if _player != null and not (state in ["recover", "sleep"]) and absf(_player.global_position.x - global_position.x) < body_size.x * 0.5 + PRESS_NEAR:
		_press += float(amount)   # 빈틈(recover)에 때리는 것은 쌓이지 않는다: 피하고 때리면 밀쳐 내지 않는다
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
	_press = 0.0
	_clear_hazards()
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
	_clear_hazards()
	stance = false
	velocity.x = 0.0
	remove_from_group("enemies")
	remove_from_group("boss_awake")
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

	# 예고 표시: 머리 위 느낌표와 닿을 자리 (warn_* 시트). 고유 기술은 Hazard 가 스스로 예고한다
	if state == "windup":
		var pulse := 0.25 + 0.2 * sin(state_time * 24.0)
		var top := -body_size.y / 2.0 - (74.0 if cfg.has("sprite_scale") else 34.0)
		if _rig:
			top = body_size.y / 2.0 - (156.0 if cfg.has("size") else 122.0) * _s() - 16.0   # 큰 관절 그림은 머리 위로
		Warn.warn_mark(self, Vector2(0.0, top), state_time, WARN_RED)
		var s := _s()
		var red := Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, clampf(pulse + 0.45, 0.0, 1.0))
		var orb: Color = cfg["orb"]
		var tint := Color(orb.r, orb.g, orb.b, red.a)
		var gy: float = body_size.y / 2.0 + _hover_gap()   # 바닥
		var f := float(facing)
		match skill:
			"charge":
				_warn_front(260.0, pulse, true)
			"kingdash":
				_warn_front(420.0, pulse, true)
			"slash_dash", "swoop":
				_warn_front(330.0, pulse, true)
			"clawrush":
				_warn_front(200.0, pulse, true)
			"smash":
				_warn_front(90.0 * s, pulse, false)
			"frenzy":
				_warn_front(150.0 * s, pulse, false)
			"boneslam":
				_warn_front(125.0, pulse, false)
			"piston":
				_warn_front(165.0, pulse, true)
			"macecombo":
				_warn_front(130.0 * s, pulse, false)
			"kingrend":
				_warn_front(135.0 * s, pulse, false)
			"greatsweep":
				_warn_front(125.0 * s, pulse, false)
			"reap":
				_warn_front(105.0 * s, pulse, false)
			"tailsweep":
				Warn.warn_floor(self, -body_size.x * 0.5 - 130.0, body_size.x * 0.5 + 130.0, gy, state_time, red)
			"cleave":
				Warn.warn_floor(self, -320.0, 320.0, gy, state_time, tint)
				_warn_front(120.0 * s, pulse, false)
			"wave":
				Warn.warn_lane(self, Rect2(30.0 if f > 0.0 else -430.0, 6.0, 400.0, 24.0), f, state_time, tint)
			"gear", "cyclone", "ironball", "scythe", "miasma", "breath":
				_warn_front(360.0, pulse, true)
				if skill == "cyclone" and phase >= 2:
					Warn.warn_floor(self, minf(0.0, -f * 360.0), maxf(0.0, -f * 360.0), gy, state_time, red)
			"shieldpush":
				_warn_front(330.0, pulse, true)
			"skullroll", "heatwind":
				_warn_front(420.0, pulse, true)
			"earthbreak":
				pass   # 바닥 전체를 Hazard 가 예고한다
			"chain":
				_warn_front(380.0, pulse, true)
			"quake":
				Warn.warn_floor(self, -260.0, 260.0, gy, state_time, red)
			"ballspin":
				Warn.warn_floor(self, -200.0, 200.0, gy, state_time, red)
			"dagger", "smokebomb":
				if _player != null:
					_warn_aim(Vector2(f * 24.0, -6.0), _player.global_position - global_position, red)
			"spit":
				if _player != null:
					_warn_aim(Vector2(f * body_size.x * 0.45, -body_size.y * 0.2), _player.global_position - global_position, tint)
			"backstab":
				if _player != null:
					var bp: Vector2 = _player.global_position - global_position
					Warn.warn_floor(self, bp.x - 44.0, bp.x + 44.0, _ground_under(_player.global_position.x) - global_position.y, state_time, Color(0.85, 0.35, 0.9, red.a))
			"pillar":
				for pi in range(_pillar_xs.size()):
					var lx: float = float(_pillar_xs[pi]) - global_position.x
					var fy: float = _pillar_base(pi) - global_position.y
					Warn.warn_shaft(self, Rect2(lx - 30.0, fy - 300.0, 60.0, 300.0), state_time, red)
			"thunder":
				for ti in range(_pillar_xs.size()):
					var tlx: float = float(_pillar_xs[ti]) - global_position.x
					var tfy: float = _pillar_base(ti) - global_position.y
					Warn.warn_shaft(self, Rect2(tlx - 28.0, tfy - 320.0, 56.0, 320.0), state_time, Color(0.6, 0.9, 1.0, red.a))
			"maw":
				for mi in range(_pillar_xs.size()):
					var mlx: float = float(_pillar_xs[mi]) - global_position.x
					var mfy: float = _pillar_base(mi) - global_position.y
					Warn.warn_shaft(self, Rect2(mlx - 32.0, mfy - 150.0, 64.0, 150.0), state_time, Color(1.0, 0.35, 0.7, red.a))
			"gust":
				for sd in [-1.0, 1.0]:
					Warn.warn_lane(self, Rect2(20.0 if sd > 0.0 else -260.0, -12.0, 240.0, 24.0), sd, state_time, tint)
			"echo":
				_draw_chaos_echo(Color(1.0, 0.35, 0.7, red.a))
			"voidpull":
				for sd in [-1.0, 1.0]:
					Warn.warn_lane(self, Rect2(60.0 if sd > 0.0 else -440.0, -12.0, 380.0, 24.0), -sd, state_time, tint)
				Warn.warn_floor(self, -_chaos_burst_r(), _chaos_burst_r(), gy, state_time, red)
			"breach":
				var sy: float = _water_top() - global_position.y
				Warn.warn_shaft(self, Rect2(-body_size.x * 0.3, sy - 300.0, body_size.x * 0.6, 300.0), state_time, red)
				for bi in range(4):
					var bub := Vector2(sin(state_time * 9.0 + float(bi) * 1.7) * body_size.x * 0.25, sy - 4.0 - float(bi) * 7.0).round()
					draw_rect(Rect2(bub - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.8, 0.95, 1.0, 0.7))
			"fishdash":
				Warn.warn_lane(self, Rect2(0.0 if f > 0.0 else -body_size.x * 0.5 - 560.0, -12.0, body_size.x * 0.5 + 560.0, 24.0), f, state_time, red)
			"ng_blades":
				for hy in [18.0, -50.0]:
					Warn.warn_lane(self, Rect2(30.0 if f > 0.0 else -520.0, hy - 12.0, 490.0, 24.0), f, state_time, Color(0.8, 0.4, 1.0, red.a))
			"ng_gravefield", "ng_tempest", "ng_chaos":
				_draw_ng_columns(0, Color(0.6, 0.85, 1.0, red.a) if skill == "ng_tempest" else Color(0.85, 0.4, 1.0, red.a))
			"ng_chainprison":
				for sd in [-1.0, 1.0]:
					Warn.warn_lane(self, Rect2(20.0 if sd > 0.0 else -520.0, -12.0, 500.0, 24.0), -sd, state_time, Color(0.8, 0.4, 1.0, red.a))
			"ng_legion":
				Warn.warn_floor(self, -600.0, 600.0, gy, state_time, Color(0.8, 0.4, 1.0, red.a))

	if stance and _spr == null:   # 그림이 있으면 막기 자세는 몸빛으로 보인다 (_update_sprite)
		draw_arc(Vector2.ZERO, 54.0 * _s(), 0.0, TAU, 32, Color(0.4, 0.7, 1.0, 0.8), 4.0)
	# 페이즈 전환 포효: 붉은 고리가 퍼져 나간다
	if state == "windup" and skill == "shove":
		var sw: float = _shove_reach()
		Warn.warn_floor(self, -sw, sw, body_size.y / 2.0 + _hover_gap(), state_time, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, 0.9))
	if state == "rage" and _stage == 1:
		var k := clampf((state_time / tempo - 0.35) / 0.5, 0.0, 1.0)
		Warn.warn_ring(self, Vector2.ZERO, lerpf(30.0, RAGE_PUSH_RANGE, k) * _s(), Color(1.0, 0.25, 0.2, 0.9 * (1.0 - k)))
	if _shock_timer > 0.0 and RoomFx.fx_frames("boss_crash") == null:   # 시트가 있으면 땅 문양이 대신한다
		draw_rect(Rect2(-120.0 * _s(), body_size.y / 2.0 - 20.0, 240.0 * _s(), 20.0), Color(1.0, 0.6, 0.2, 0.5))
	# 심연의 숨: 끌어당기는 동안 터질 범위
	if state == "active" and skill == "voidpull" and _stage == 0:
		Warn.warn_ring(self, Vector2.ZERO, _chaos_burst_r(), Color(1.0, 0.35, 0.65, 0.6 + 0.3 * sin(state_time * 20.0)), state_time)
	# 사슬
	if _chain_time > 0.0 and skill == "chain":
		Warn.draw_chain(self, Vector2(facing * 20.0, 4.0), Vector2(facing * (body_size.x * 0.5 + 380.0), 4.0))
	# 2회차 특수 패턴: 예고 동안 보라 고리, 묘지기 둘째 줄 예고, 간수장 사슬
	if skill.begins_with("ng_"):
		if state == "windup":
			var np := 0.35 + 0.25 * sin(state_time * 18.0)
			Warn.warn_ring(self, Vector2.ZERO, (40.0 + 90.0 * (1.0 - clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 1.0))) * _s(), Color(0.8, 0.4, 1.0, np + 0.3), state_time)
		elif state == "active" and skill == "ng_chaos" and state_time < 1.0:
			_draw_ng_columns(1, Color(1.0, 0.35, 0.7, 0.3 + 0.25 * sin(state_time * 24.0)))
		elif state == "active" and skill == "ng_tempest" and state_time < 1.0:
			_draw_ng_columns(1, Color(0.6, 0.85, 1.0, 0.3 + 0.25 * sin(state_time * 24.0)))
		elif state == "active" and skill == "ng_gravefield" and state_time < 0.95:
			_draw_ng_columns(1, Color(0.8, 0.3, 1.0, 0.3 + 0.25 * sin(state_time * 24.0)))
		if _chain_time > 0.0 and skill == "ng_chainprison":
			for sd in [-1.0, 1.0]:
				Warn.draw_chain(self, Vector2(sd * 20.0, 4.0), Vector2(sd * 520.0, 4.0))
	# 도적의 돌진 잔상
	if skill == "slash_dash" and state == "active" and not _act_rig:   # 새 시트는 달리는 그림이 따로 있다
		draw_rect(Rect2(-facing * 90.0 - 10.0 if facing > 0 else 10.0, -26.0, 90.0, 52.0), Color(cfg["color"].r, cfg["color"].g, cfg["color"].b, 0.25))



# ---------------------------------------------------------------- 보스마다 하나뿐인 기술 (2026-12-27)
# 보스끼리 기술이 겹치지 않게 각자의 성격에 맞춘 기술들. 예고를 시작할 때 _sig_prepare 가 맞을 자리(Hazard)를 미리 깔고
# (바닥에 타오르는 띠), 발동하는 순간 _sig_start, 발동 중에는 _sig_active 가 맡는다.
# 새 기술: SKILL_DEFS 에 넣고, BOSSES 의 skills 에 적고, 아래 세 함수에 이름을 더한다
const FLOOD_UP := 176.0          # 거대어 해일이 덮는 높이 (수면에서 위로 px). 아래 줄 발판은 잠기고 맨 위 줄 발판만 안전하다
const FLOOD_WARN := 4.5          # 해일이 오기 전 실제 초: 물속에서 맨 위 발판까지 올라갈 시간
const FLOOD_HOLD := 0.6          # 물이 가득 차 머무는 실제 초
const FLOOD_SWEEP := 0.8         # 물결이 방 끝에서 끝까지 지나가는 실제 초
const FLYBY_UP := 250.0          # 비룡이 날아오르는 높이
const GRAV := 1300.0             # 던진 물건이 떨어지는 세기
const REWIND_SEC := 2.5          # 시계탑: 되감기로 돌아가는 시간

# 고유 기술을 쓰기 좋은 거리 (보스 크기로 나눈 값): 이 사이면 점수가 오르고, 아니면 내려간다
const SIG_RANGE := {"gatefall": [120.0, 900.0], "smokebomb": [100.0, 600.0], "clonedance": [0.0, 900.0],
	"boneslam": [0.0, 150.0], "gravehands": [90.0, 480.0], "bonerain": [150.0, 900.0], "miasma": [100.0, 500.0], "ribs": [0.0, 600.0],
	"pendulum": [80.0, 900.0], "timebomb": [120.0, 900.0], "rewind": [0.0, 110.0], "piston": [0.0, 190.0], "clockhands": [0.0, 300.0],
	"bookorbit": [150.0, 900.0], "pagestorm": [180.0, 900.0], "runeseal": [0.0, 900.0], "frostverse": [80.0, 380.0],
	"macecombo": [0.0, 130.0], "ironball": [130.0, 420.0], "cagefall": [160.0, 900.0], "ballspin": [0.0, 220.0],
	"tailsweep": [0.0, 120.0], "firebombs": [160.0, 900.0], "flyby": [180.0, 900.0], "clawrush": [60.0, 240.0], "sunbeam": [150.0, 700.0],
	"kingrend": [0.0, 170.0], "kingdash": [170.0, 700.0], "shadowswords": [120.0, 900.0], "darkbeam": [100.0, 900.0], "starfall": [100.0, 900.0],
	"tidalwave": [0.0, 900.0], "greatsweep": [0.0, 150.0], "execute": [140.0, 700.0], "volley": [150.0, 900.0], "ghostcharge": [100.0, 900.0],
	"featherfall": [100.0, 900.0], "chainbolt": [60.0, 420.0],
	"reap": [0.0, 130.0], "scythe": [120.0, 480.0], "belltoll": [0.0, 400.0], "coffins": [120.0, 900.0], "wisps": [160.0, 900.0],
	"gaze": [100.0, 900.0], "tendrils": [0.0, 900.0],
	"shieldpush": [60.0, 320.0], "keyturn": [0.0, 900.0], "bladefan": [0.0, 260.0], "deathmark": [0.0, 900.0], "skullroll": [110.0, 900.0], "tombs": [0.0, 900.0],
	"steamvents": [0.0, 900.0], "gearwall": [0.0, 900.0], "bookpress": [0.0, 900.0], "pagecage": [120.0, 900.0], "shackles": [100.0, 900.0], "chainnet": [0.0, 900.0],
	"heatwind": [0.0, 420.0], "firewall": [0.0, 900.0], "swordline": [80.0, 900.0], "judgement": [0.0, 900.0], "whirlpool": [0.0, 900.0], "bubblemines": [0.0, 900.0],
	"bombard": [140.0, 900.0], "earthbreak": [0.0, 420.0], "windcut": [80.0, 900.0], "stormeye": [0.0, 900.0], "scythewheel": [0.0, 260.0], "requiem": [0.0, 900.0],
	"implode": [80.0, 420.0], "mimic": [0.0, 900.0]}

const SIG_LEAD := 0.62           # 고유 기술 예고의 최소 시간 (실제 초). 페이즈가 올라도 보고 피할 틈은 남긴다
# 안전한 자리까지 달려가야 하는 기술은 예고를 더 길게 남긴다 (실제 초)
const SIG_LEAD_OF := {"judgement": 1.7, "requiem": 1.9, "stormeye": 1.3, "earthbreak": 0.95, "steamvents": 0.9, "bookpress": 1.05, "chainnet": 1.0,
	"keyturn": 0.8, "tombs": 0.8, "whirlpool": 0.85, "swordline": 0.9, "gearwall": 0.9, "implode": 0.9, "firewall": 1.0}
const SIG_LEAD_MELEE := 0.45     # 붙어서 치는 고유 기술의 최소 예고
const SIG_MELEE := ["boneslam", "piston", "macecombo", "tailsweep", "clawrush", "kingrend", "greatsweep", "reap"]

var _past: Array = []            # 시계탑: 지나온 자리 [[초, 위치], ...]
var _path: Array = []            # 왕의 돌진이 지나간 자리, 단장이 내리꽂을 자리
var _cone = null                 # 비룡 숨결에 붙은 불길 그림
var _home_floor: float = 0.0     # 뛰어오르거나 날아오르기 전 몸 가운데 높이


# 보스 시간 t 초가 실제로 몇 초인지
func _real(t: float) -> float:
	return t / maxf(tempo, 0.1)


# 맞을 자리 하나. at 은 바닥 점, box 는 그 점 기준. opts 는 Hazard 변수 이름 → 값
func _haz(at: Vector2, box: Rect2, warn: float, live: float, base_dmg: int, opts: Dictionary = {}) -> Hazard:
	var h := Hazard.new()
	h.boss = self
	h.position = at
	h.box = box
	h.warn = maxf(warn, 0.05)
	h.live = live
	h.damage = _d(base_dmg) if base_dmg > 0 else 0
	h.tint = cfg["orb"]
	for k in opts:
		h.set(k, opts[k])
	get_parent().add_child(h)
	return h


# 바닥에서 솟거나 떨어지는 기술 한 칸 (방 밖이면 만들지 않는다)
func _haz_column(x: float, w: float, h: float, warn: float, live: float, base_dmg: int, opts: Dictionary = {}) -> void:
	if x < 40.0 or x > _room_width() - 40.0:
		return
	_haz(Vector2(x, _ground_under(x)), Rect2(-w * 0.5, -h, w, h), warn, live, base_dmg, opts)


# 던지는 물건. art 는 room.gd FX_SHEETS 이름
func _throw(at: Vector2, vel: Vector2, base_dmg: int, radius: float, art: String, art_mul: float, opts: Dictionary = {}) -> Projectile:
	var p := Projectile.new()
	p.position = at
	p.velocity = vel
	p.damage = _d(base_dmg)
	p.radius = radius
	p.art = art
	p.art_mul = art_mul
	p.color = cfg["orb"]
	p.boss = self
	for k in opts:
		p.set(k, opts[k])
	get_parent().add_child(p)
	return p


# 바닥에 남는 것: 독 안개, 불길
func _pool(kind: String, x: float) -> void:
	var at := Vector2(x, _ground_under(x))
	if kind == "miasma":
		_haz(at, Rect2(-72.0, -34.0, 144.0, 34.0), 0.25, 3.0, 6, {"fx": "miasma", "fx_mul": 0.48, "repeat": 1.2, "status": "poison", "status_time": 3.0, "magic": true, "no_floor": true, "snd": "wall_break"})
	else:
		_haz(at, Rect2(-28.0, -30.0, 56.0, 30.0), 0.05, 1.6, 8, {"fx": "wave_ember", "fx_mul": 0.45, "repeat": 1.2, "status": "burn", "status_time": 2.0, "magic": true, "no_floor": true})


# from 에서 던져 t 초 뒤 to 에 떨어지는 속도 (GRAV 로 떨어질 때)
func _lob(from: Vector2, to: Vector2, t: float) -> Vector2:
	return Vector2((to.x - from.x) / t, (to.y - from.y) / t - GRAV * t * 0.5)


func _px() -> float:
	return _player.global_position.x if _player != null else global_position.x


# 플레이어를 가운데 두고 gap 간격으로 n 자리 (가운데, 오른쪽, 왼쪽, ...)
func _around(n: int, gap: float) -> Array:
	var out: Array = [_px()]
	for i in range(1, n):
		out.append(_px() + gap * ceilf(float(i) / 2.0) * (1.0 if i % 2 == 1 else -1.0))
	return out


# 하던 기술이 끊기면 (포효, 쓰러짐) 깔아 둔 자리를 거둔다
func _clear_hazards() -> void:
	_drop_cone()
	for h in get_tree().get_nodes_in_group("boss_hazards"):
		if h.boss == self:
			h.queue_free()


func _drop_cone() -> void:
	if _cone != null and is_instance_valid(_cone):
		_cone.queue_free()
	_cone = null


func _msg(text: String) -> void:
	var game = get_tree().current_scene
	if game != null and game.has_method("_show_message"):
		game._show_message(text)


# 예고가 시작될 때
func _sig_prepare(skill_name: String) -> void:
	if SIG_RANGE.has(skill_name):
		_windup_dur = maxf(_windup_dur, float(SIG_LEAD_OF.get(skill_name, SIG_LEAD_MELEE if skill_name in SIG_MELEE else SIG_LEAD)) * tempo)
	var lead: float = _real(_windup_dur)
	var f := float(facing)
	match skill_name:
		"gatefall":   # 문지기 기사: 쇠창살 문이 차례로 떨어진다
			var xs: Array = _around(2 + phase, 150.0)
			for i in range(xs.size()):
				_haz_column(float(xs[i]), 74.0, 110.0, lead + 0.3 * float(i), 0.16, 14,
					{"drop": "boss_gate", "drop_mul": 0.75, "drop_up": 62.0, "stay": 0.45, "land_fx": "gate_slam", "land_mul": 0.55, "snd": "slam"})
		"clonedance":   # 도적 대장: 그림자 분신이 양옆에서 차례로 베고 지나간다
			var fy: float = _ground_under(_px())
			for i in range(3):
				var side: float = 1.0 if i % 2 == 0 else -1.0
				var x0: float = clampf(_px() - side * 230.0, 60.0, _room_width() - 60.0)
				_haz(Vector2(x0, fy), Rect2(-24.0, -64.0, 48.0, 64.0), lead + 0.45 * float(i), 0.42, 13,
					{"vel": Vector2(side * 1050.0, 0.0), "lane": side, "lane_len": 440.0, "ghost": _ghost_of(self), "snd": "dodge", "attach_fx": "thrust_blood", "attach_mul": 0.6})
		"gravehands":   # 묘지기: 뼈 손이 플레이어 쪽으로 줄지어 솟는다
			for i in range(5):
				_haz_column(global_position.x + f * (body_size.x * 0.5 + 50.0 + 105.0 * float(i)), 62.0, 100.0, lead + 0.17 * float(i), 0.3, 14,
					{"fx": "bone_hand", "fx_lead": 0.3, "fx_mul": 0.55, "status": "poison", "status_time": 3.0})
		"ribs":   # 묘지기: 양옆에서 갈비뼈가 솟아 가둔 뒤 가운데를 찌른다
			for i in range(3):
				_haz_column(_px() + [-125.0, 125.0, 0.0][i], 56.0, 125.0, lead + (0.55 if i == 2 else 0.0), 0.2, 15,
					{"fx": "bone_spike", "fx_lead": 0.4, "fx_mul": 0.6, "snd": "slam"})
		"pendulum":   # 시계탑: 천장에서 큰 시계추가 한 번 오간다
			var px0: float = clampf(_px(), 330.0, _room_width() - 330.0)
			var gy: float = _ground_under(px0)
			_haz(Vector2(px0, gy), Rect2(-34.0, -34.0, 68.0, 52.0), lead, 2.2, 15,
				{"mode": "swing", "drop": "boss_pendulum", "drop_mul": 0.55, "reach": 400.0, "dir": f, "repeat": 0.9, "snd": "dodge"})
		"rewind":   # 시계탑: 조금 전 자리에 잔상이 맺히고, 그 자리로 되감긴다
			var back: Vector2 = _rewind_spot()
			_haz(Vector2(back.x, back.y + body_size.y * 0.5), Rect2(-26.0, -60.0, 52.0, 60.0), lead, 0.05, 0, {"ghost": _ghost_of(self), "vel": Vector2.ZERO})
		"clockhands":   # 시계탑: 두 시곗바늘이 머리 위에서 양옆 바닥까지 내려온다
			for sd in [-1.0, 1.0]:
				_haz(global_position, Rect2(-10.0, -10.0, 20.0, 20.0), lead, 1.2, 14,
					{"mode": "hand", "drop": "boss_clockhand", "drop_mul": 0.82, "reach": 300.0, "dir": sd, "snd": "parry"})
		"runeseal":   # 사서: 바닥의 봉인 룬이 한쪽부터 차례로 터진다
			var n: int = 3 + phase
			for i in range(n):
				var rx: float = _px() + f * (float(i) - float(n - 1) * 0.5) * 155.0
				_haz_column(rx, 92.0, 120.0, lead + 0.24 * float(i), 0.18, 14,
					{"fx": "rune_burst", "fx_lead": 0.2, "fx_mul": 0.45, "fx_up": 26.0, "magic": true, "sigil": true, "snd": "magic"})
		"frostverse":   # 사서: 얼음 가시가 바닥을 타고 달려온다
			var x1: float = global_position.x + f * 40.0
			var fy2: float = _ground_under(x1)
			for i in range(3):
				_haz(Vector2(x1 + f * (62.0 + 125.0 * float(i)), fy2), Rect2(-62.0, -(48.0 + 16.0 * float(i)), 124.0, 48.0 + 16.0 * float(i)), lead + 0.1 * float(i), 0.35, 12,
					{"fx": "frost_spikes" if i == 0 else "", "fx_lead": 0.05, "fx_mul": 0.8, "fx_flip": f < 0.0, "fx_at": Vector2(-f * 62.0, 0.0), "magic": true, "status": "freeze", "status_time": 2.0, "snd": "magic"})
		"cagefall":   # 간수장: 쇠우리가 떨어져 가둔다 (맞으면 발이 묶인다)
			var cx: Array = []
			for pl in get_tree().get_nodes_in_group("players"):
				cx.append(pl.global_position.x)
			cx.append(_px() + 190.0)
			cx.append(_px() - 190.0)
			for i in range(cx.size()):
				_haz_column(float(cx[i]), 78.0, 130.0, lead + (0.0 if i < cx.size() - 2 else 0.35), 0.16, 12,
					{"drop": "boss_cage", "drop_mul": 0.6, "drop_up": 65.0, "stay": 0.7, "land_fx": "crusher_dust", "land_mul": 0.5, "status": "freeze", "status_time": 1.2, "snd": "slam"})
		"sunbeam":   # 비룡: 입에서 태양 광선. 낮게 깔려 뛰어넘는다
			var by: float = _ground_under(global_position.x) - 40.0
			var ahead: float = maxf(absf(_mouth(93.0, 0.0, Vector2.ZERO).x) - body_size.x * 0.5, 0.0)   # 그림만 입 앞에서 시작하고 맞는 자리는 몸 앞부터 그대로
			_haz(Vector2(global_position.x + f * (body_size.x * 0.5 + ahead), by), Rect2(-ahead if f > 0.0 else ahead - 680.0, -14.0, 680.0, 28.0), lead, 0.4, 17,
				{"fx": "solar_beam", "fx_lead": 0.24, "fx_mul": 1.55, "fx_flip": f < 0.0, "lane": f, "lane_len": 680.0, "magic": true, "status": "burn", "status_time": 3.0, "snd": "boss_roar"})
		"shadowswords":   # 그림자 왕: 머리 위에 뜬 그림자 검이 차례로 꽂힌다
			var m: int = 5 + phase
			for i in range(m):
				_haz_column(_px() + (float(i) - float(m - 1) * 0.5) * 112.0, 38.0, 110.0, lead + 0.13 * float(i), 0.16, 13,
					{"drop": "boss_sword", "drop_mul": 0.75, "drop_up": 52.0, "drop_from": 260.0, "stay": 0.45, "magic": true, "snd": "swing"})
		"darkbeam":   # 그림자 왕: 방을 가로지르는 광선 두 줄. 낮은 줄은 뛰고, 높은 줄은 땅에 서서 피한다
			var ky: float = _ground_under(global_position.x)
			for i in range(2):
				_haz(Vector2(_room_width() * 0.5, ky - [32.0, 118.0][i]), Rect2(-_room_width() * 0.5, -16.0, _room_width(), 32.0), lead + 0.75 * float(i), 0.28, 15,
					{"mode": "beam", "drop": "shadow_beam", "drop_mul": 0.8, "lane": f, "lane_len": _room_width(), "lane_mid": true, "magic": true, "snd": "magic"})
		"tidalwave":   # 거대어: 방을 덮는 큰 물결. 물속과 아래 발판은 모두 맞고 맨 위 줄 발판만 안전하다
			_windup_dur = FLOOD_WARN * tempo
			var wt: float = _water_top()
			_haz(Vector2(0.0, wt), Rect2(0.0, -FLOOD_UP, _room_width(), FLOOD_UP + 400.0), FLOOD_WARN, FLOOD_SWEEP + FLOOD_HOLD + 0.6, 22,
				{"mode": "flood", "dir": 1.0 if global_position.x < _room_width() * 0.5 else -1.0, "strict": true, "snd": "boss_roar"})
			_msg("해일이 밀려온다! 물속도 휩쓸린다. 맨 위 발판으로 올라가라!")
		"volley":   # 흑기사 단장: 궁병대의 화살비가 한쪽 끝에서 밀려온다
			var w: float = _room_width()
			var cols: int = int((w - 120.0) / 118.0)
			for i in range(cols):
				var ax: float = 70.0 + 118.0 * float(i)
				if f < 0.0:
					ax = w - ax   # 단장 뒤쪽에서 플레이어 쪽으로
				_haz_column(ax, 40.0, 150.0, lead + 0.16 * float(i), 0.14, 11,
					{"drop": "proj_arrow", "drop_mul": 0.9, "drop_rot": PI * 0.5, "drop_up": 14.0, "drop_n": 3, "stay": 0.3, "snd": "shoot"})
		"ghostcharge":   # 흑기사 단장: 쓰러진 부하들의 망령이 방을 가로질러 돌격한다
			var gx: float = 50.0 if f > 0.0 else _room_width() - 50.0
			var gfy: float = _ground_under(gx)
			for i in range(3):
				_haz(Vector2(gx, gfy), Rect2(-26.0, -62.0, 52.0, 62.0), lead + 0.75 * float(i), (_room_width() - 100.0) / 620.0, 14,
					{"vel": Vector2(f * 620.0, 0.0), "lane": f, "lane_len": _room_width() - 100.0, "ghost": GHOST_KNIGHT, "snd": "dodge"})
		"featherfall":   # 폭풍의 여왕: 깃털이 하늘에 둥글게 떠서 한 점으로 내리꽂힌다
			var aim := Vector2(_px(), _ground_under(_px()) - 24.0)
			for i in range(5 + 2 * (phase - 1)):
				var fa: float = lerpf(deg_to_rad(205.0), deg_to_rad(335.0), float(i) / float(4 + 2 * (phase - 1)))
				var at: Vector2 = aim + Vector2.from_angle(fa) * 260.0
				at.x = clampf(at.x, 40.0, _room_width() - 40.0)
				_throw(at, Vector2.ZERO, 10, 10.0, "boss_feather", 0.5, {"hang": lead + 0.06 * float(i), "aim_at": aim, "aim_speed": 620.0, "life": lead + 2.0})
			_haz(Vector2(aim.x, aim.y + 24.0), Rect2(-46.0, -60.0, 92.0, 60.0), lead + 0.4, 0.05, 0, {})
		"chainbolt":   # 폭풍의 여왕: 번개가 마디를 건너뛴다. 높은 마디 아래가 안전하다
			var k := 2.3
			var bx: float = global_position.x + f * 40.0
			var bfy: float = _ground_under(global_position.x)
			var nodes := [Vector2(0.0, -27.0), Vector2(57.0, -99.0), Vector2(112.0, -12.0), Vector2(172.0, -84.0), Vector2(211.0, -13.0)]
			for i in range(nodes.size()):
				var np := Vector2(bx + f * nodes[i].x * k, bfy)
				_haz(np, Rect2(-34.0, nodes[i].y * k - 34.0, 68.0, 68.0), lead + [0.03, 0.1, 0.17, 0.24, 0.27][i], 0.16, 14,
					{"fx": "chain_bolt" if i == 0 else "", "fx_lead": 0.03, "fx_mul": k * 0.5, "fx_flip": f < 0.0, "ring": true, "no_floor": nodes[i].y < -50.0, "magic": true, "snd": "magic" if i == 0 else ""})
		"coffins":   # 금서의 묘지기: 관이 떨어지고, 뚜껑이 열리며 원혼이 나온다
			var qx: Array = _around(3, 165.0)
			for i in range(3):
				_haz_column(float(qx[i]), 58.0, 105.0, lead + 0.28 * float(i), 0.16, 14,
					{"drop": "boss_coffin", "drop_mul": 0.6, "drop_up": 55.0, "stay": 0.8, "land_fx": "crusher_dust", "land_mul": 0.45, "release": phase >= 2 and i > 0, "snd": "slam"})
		"gaze":   # 혼돈: 허공에 눈이 열려 노려본 뒤 광선을 쏜다
			var offs := [Vector2(-230.0, -190.0), Vector2(230.0, -190.0), Vector2(0.0, -250.0), Vector2(-360.0, -110.0)]
			for i in range(1 + phase):
				var ep: Vector2 = Vector2(_px(), _ground_under(_px())) + offs[i]
				ep.x = clampf(ep.x, 60.0, _room_width() - 60.0)
				_haz(ep, Rect2(-10.0, -10.0, 20.0, 20.0), lead + 0.35 * float(i), 0.24, 11, {"mode": "gaze", "drop": "gaze_eye", "drop_mul": 0.5, "magic": true, "snd": "magic"})
		"tendrils":   # 혼돈: 촉수 벽이 양옆에서 조여 온다. 가운데에 가만히 있으면 안전하다
			for i in range(4):
				for sd in [-1.0, 1.0]:
					_haz_column(_px() + sd * (440.0 - 105.0 * float(i)), 62.0, 145.0, lead + 0.22 * float(i), 0.25, 11,
						{"fx": "chaos_maw", "fx_lead": MAW_ERUPT, "fx_mul": 0.75, "magic": true, "snd": "slam" if sd > 0.0 else ""})
	_sig2_prepare(skill_name, lead)


# 발동하는 순간
func _sig_start(skill_name: String) -> void:
	_stage = 0
	var f := float(facing)
	match skill_name:
		"gatefall":   # 문지기 기사: 칼끝을 바닥에 박는다
			_knight_fx("plant")
		"smokebomb":   # 도적 대장: 독병을 던지고, 깨진 자리에 독 안개가 남는다
			for i in range(phase):
				var to := Vector2(_px() + f * 130.0 * float(i), _ground_under(_px()))
				var from: Vector2 = global_position + Vector2(f * 20.0, -16.0)
				_throw(from, _lob(from, to, 0.6), 6, 10.0, "boss_flask", 0.6, {"fall": GRAV, "pool": "miasma", "status": "poison", "status_time": 3.0, "spin_fixed": true})
			RoomFx.sfx("dodge", 1.3)
		"boneslam":   # 묘지기: 거대한 팔로 내려치고 뼛조각이 튄다
			_melee_fx("smash_dark", false, 1.0, body_size.x * 0.5 + 40.0)
			RoomFx.sfx("wall_break", 0.6)
			for i in range(2 + phase):
				var b0: Vector2 = Vector2(global_position.x + f * (body_size.x * 0.5 + 60.0), _floor_y() - 30.0)
				_throw(b0, Vector2(f * (150.0 + 130.0 * float(i)), -430.0 + 40.0 * float(i)), 9, 11.0, "boss_bone", 0.5, {"fall": GRAV, "phys": true})
		"bonerain":   # 묘지기: 뼈를 한 아름 던져 올리면 잠시 뒤 떨어진다
			for i in range(4 + phase):
				var bx: float = clampf(_px() + (float(i) - float(3 + phase) * 0.5) * 105.0, 40.0, _room_width() - 40.0)
				var gy: float = _ground_under(bx)
				var b1: Vector2 = global_position + Vector2(f * 30.0, -50.0)
				var t: float = 1.05 + 0.07 * float(i)
				_throw(b1, _lob(b1, Vector2(bx, gy), t), 11, 12.0, "boss_bone", 0.55, {"fall": GRAV, "phys": true, "life": 3.0})
				_haz(Vector2(bx, gy), Rect2(-20.0, -30.0, 40.0, 30.0), t, 0.05, 0, {})
			RoomFx.sfx("dodge", 0.6)
		"miasma":   # 묘지기: 바닥을 타고 밀려가는 독 안개
			_haz(Vector2(global_position.x + f * (body_size.x * 0.5 + 70.0), _floor_y()), Rect2(-78.0, -38.0, 156.0, 38.0), 0.1, 3.2, 8,
				{"vel": Vector2(f * 150.0, 0.0), "fx": "miasma", "fx_mul": 0.5, "repeat": 1.3, "status": "poison", "status_time": 4.0, "magic": true, "no_floor": true})
		"timebomb":   # 시계탑: 시한폭탄을 흩뿌린다. 바늘이 다 돌면 터진다
			var tx: Array = _around(2 + phase, 185.0)
			for i in range(tx.size()):
				var bomb_x: float = float(tx[i]) + randf_range(-20.0, 20.0)
				_haz_column(bomb_x, 124.0, 100.0, 1.35 + 0.25 * float(i), 0.16, 15,
					{"rest": "boss_bomb", "rest_mul": 0.55, "rest_from": global_position, "fx": "time_burst", "fx_lead": 0.1, "fx_mul": 0.36, "fx_up": 44.0, "magic": true, "snd": "slam"})
			RoomFx.sfx("parry", 1.3)
		"piston":   # 시계탑: 태엽 팔을 길게 뻗어 친다
			_melee_fx("thrust", false, 0.62, 30.0 if _act_rig else -1.0, 46.0 if _act_rig else 0.0)   # 내지른 주먹 높이
			RoomFx.sfx("parry", 0.6)
		"rewind":
			var spot: Vector2 = _rewind_spot()
			RoomFx.fx_spawn_centered(get_parent(), "blink", global_position)
			global_position = spot
			velocity = Vector2.ZERO
			_past.clear()
			RoomFx.fx_spawn_at(get_parent(), "ng_timestop", global_position + Vector2(0.0, body_size.y * 0.3), false, 0.6)
			RoomFx.sfx("warp", 1.4)
			_face_player()
			if phase >= 2:
				_spawn_gear()
		"bookorbit":   # 사서: 마도서가 몸 둘레를 돌다가 한 권씩 날아든다
			var nb: int = 3 + 2 * phase
			for i in range(nb):
				_throw(global_position, Vector2.ZERO, 9, 13.0, "boss_book", 0.45,
					{"hang": 0.45 + 0.24 * float(i), "orbit": TAU * float(i) / float(nb), "aim_speed": 420.0, "life": 6.0})
			RoomFx.sfx("magic", 0.8)
		"pagestorm", "macecombo", "clawrush":
			_stage = -1
		"ironball":   # 간수장: 쇠사슬에 단 철구를 던졌다가 끌어온다
			_haz(Vector2(global_position.x + f * body_size.x * 0.5, _floor_y()), Rect2(-22.0, -44.0, 44.0, 44.0), 0.05, 1.05, 12,
				{"mode": "tether", "drop": "boss_ironball", "drop_mul": 0.5, "reach": 430.0, "dir": f, "repeat": 0.6, "no_floor": true, "snd": "parry"})
		"ballspin":   # 간수장: 철구를 몸 둘레로 돌리며 다가온다
			_haz(global_position, Rect2(-24.0, -24.0, 48.0, 48.0), 0.05, _real(1.9), 11,
				{"mode": "orbit", "drop": "boss_ironball", "drop_mul": 0.5, "reach": 175.0, "dir": f, "repeat": 0.9, "no_floor": true, "snd": "dodge"})
		"tailsweep":   # 비룡: 꼬리로 앞뒤 바닥을 쓴다
			for sd in [-1.0, 1.0]:
				RoomFx.fx_spawn_at(get_parent(), "arc_h_ember", Vector2(global_position.x + sd * 40.0, _floor_y() - 22.0), sd < 0.0, 1.0)
			RoomFx.sfx("dodge", 0.5)
		"firebombs":   # 비룡: 불덩이를 뱉어 바닥에 불을 지른다
			for i in range(2 + phase):
				var m0: Vector2 = global_position + _mouth(36.0, 98.0, Vector2(46.0, -14.0))
				var fx1: float = clampf(_px() + (float(i) - float(1 + phase) * 0.5) * 170.0, 50.0, _room_width() - 50.0)
				_throw(m0, _lob(m0, Vector2(fx1, _ground_under(fx1)), 0.8 + 0.12 * float(i)), 11, 13.0, "proj_fire", 0.55,
					{"fall": GRAV, "pool": "fire", "status": "burn", "status_time": 2.0, "color": Color(1.0, 0.5, 0.2)})
			RoomFx.sfx("boss_roar", 1.5, -5.0)
		"flyby":   # 비룡: 날아올라 방을 가로지르며 불을 떨어뜨린다
			_home_floor = global_position.y
			velocity = Vector2.ZERO
			RoomFx.fx_spawn_at(get_parent(), "crusher_dust", Vector2(global_position.x, _floor_y()), false, 0.8)
			RoomFx.sfx("dodge", 0.4)
		"breath":
			_drop_cone()
			_cone = RoomFx.fx_make("fire_cone", f < 0.0, 0.8)
			if _cone != null:
				_cone.z_index = 4
				_cone.position = _mouth(85.0, 48.0, Vector2(40.0, -8.0))
				add_child(_cone)
				_cone.play()
		"kingrend":   # 그림자 왕: 초승달 베기
			var kr: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "king_rend", Vector2(global_position.x + f * 40.0, _floor_y() - 8.0), f < 0.0, 0.9)
			if kr != null:
				kr.z_index = 6
			RoomFx.sfx("swing", 0.6)
		"kingdash":   # 그림자 왕: 지나간 자리에서 뒤늦게 그림자가 터진다
			_path = [global_position.x]
			_melee_fx("slash_shadow", true)
			RoomFx.sfx("dodge", 0.6)
		"execute":   # 흑기사 단장: 높이 뛰어올라 머리 위에서 내리꽂는다
			_home_floor = global_position.y
			velocity = Vector2(0.0, -900.0)
			RoomFx.fx_spawn_at(get_parent(), "crusher_dust", Vector2(global_position.x, _floor_y()), false, 0.7)
		"greatsweep":   # 흑기사 단장: 앞을 쓸고, 돌아서며 뒤까지 쓴다
			_stage = -1
		"reap":
			var rp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "reap", Vector2(global_position.x + f * 34.0, _floor_y()), f < 0.0, 0.95)
			if rp != null:
				rp.frame = 4
			RoomFx.sfx("swing", 0.5)
		"scythe":   # 금서의 묘지기: 던진 낫이 되돌아온다
			_throw(Vector2(global_position.x + f * 40.0, _floor_y() - 34.0), Vector2(f * 470.0, 0.0), 13, 24.0, "boss_scythe", 0.55, {"back_at": 0.95, "life": 4.0, "phys": true})
			RoomFx.sfx("dodge", 0.7)
		"wisps":   # 금서의 묘지기: 원혼 해골이 한동안 쫓아온다
			for i in range(2 + phase):
				_throw(global_position + Vector2(f * 20.0, -40.0), Vector2.from_angle(-PI * 0.5 + (float(i) - float(1 + phase) * 0.5) * 0.7) * 190.0, 10, 12.0, "boss_skull", 0.45,
					{"homing": 1.7, "slow_home": 215.0, "life": 3.4, "pass_wall": true})
			RoomFx.sfx("magic", 0.5)
		"starfall":   # 그림자 왕: 별이 비스듬히 떨어진다
			RoomFx.sfx("magic", 0.7)
		"volley":
			RoomFx.sfx("boss_roar", 1.2, -4.0)
	_sig2_start(skill_name)


# 발동 중 (state_time 은 보스 시간)
func _sig_active(skill_name: String) -> void:
	var s := _s()
	var f := float(facing)
	match skill_name:
		"gatefall":
			_hold(1.2 + 0.4 * float(phase), 0.8)
		"smokebomb", "miasma":
			_hold(0.35, 0.8)
		"clonedance":
			_hold(1.9, 1.0)
		"boneslam":
			velocity.x = 0.0
			if state_time <= 0.18 and not _hit_done:
				_try_hit(125.0, 100.0, _d(16), Vector2(f * 260.0, -260.0))
			if state_time >= 0.35:
				_to_recover(0.8)
		"gravehands", "ribs":
			_hold(1.2, 0.9)
		"bonerain":
			_hold(0.8, 0.9)
		"piston":
			velocity.x = 0.0
			if state_time <= 0.2 and not _hit_done:
				_try_hit(165.0, 54.0, _d(15), Vector2(f * 420.0, -220.0))
			if state_time >= 0.4:
				_to_recover(0.8)
		"pendulum":
			_hold(1.6, 0.7)
		"timebomb", "rewind":
			_hold(0.4, 0.8)
		"clockhands":
			_hold(1.5 * tempo, 0.9)
		"bookorbit":
			_hold(1.4, 1.0)
		"pagestorm":   # 사서: 낱장이 물결치며 줄지어 날아온다
			velocity.x = 0.0
			while _stage < 5 + 2 * (phase - 1) and state_time >= 0.16 * float(_stage + 1):
				_stage += 1
				_throw(global_position + Vector2(f * 34.0, 0.0), Vector2(f * 270.0 * tempo, 0.0), 8, 10.0, "boss_page", 0.7,
					{"wave": 46.0, "wave_t": float(_stage) * 0.9, "spin_fixed": true, "life": 4.0})
				RoomFx.sfx("dodge", 1.8, -8.0)
			if state_time >= 1.4:
				_to_recover(1.0)
		"runeseal", "frostverse":
			_hold(1.1, 0.9)
		"macecombo":   # 간수장: 올려 치고, 한 걸음 내디디며 내려찍는다
			var mi: int = int(state_time / 0.55)
			if mi >= 2:
				_to_recover(1.0)
				return
			var mt: float = fmod(state_time, 0.55)
			if mi != _stage:
				_stage = mi
				_hit_done = false
				if mi == 0:
					_melee_fx("slash_shadow", false, 1.0)
				RoomFx.sfx("dodge", 0.6)
			velocity.x = f * 240.0 * tempo if mi == 1 and mt < 0.16 else 0.0
			if mi == 1 and mt >= 0.16 and _shock_timer <= 0.0 and not _hit_done and mt < 0.2:
				_shock_timer = 0.3
				_melee_fx("smash_dark", false, 0.9, body_size.x * 0.5 + 26.0 * s)
				RoomFx.sfx("wall_break", 0.6)
			if mt >= (0.02 if mi == 0 else 0.16) and mt <= 0.32 and not _hit_done:
				_try_hit(85.0 * s, 80.0 * s, _d(13 if mi == 0 else 16), Vector2(f * 260.0, -300.0))
		"ironball":
			_hold(1.15 * tempo, 1.0)
		"cagefall":
			_hold(0.9, 0.9)
		"ballspin":
			velocity.x = signf(_px() - global_position.x) * 85.0 * tempo if absf(_px() - global_position.x) > 30.0 else 0.0
			if state_time >= 1.95:
				_to_recover(1.3)   # 철구를 멈추느라 크게 비틀거린다
		"tailsweep":
			velocity.x = 0.0
			if state_time <= 0.22 and not _hit_done:
				var tb := Rect2(global_position.x - body_size.x * 0.5 - 130.0, _floor_y() - 40.0, body_size.x + 260.0, 40.0)
				for pl in get_tree().get_nodes_in_group("players"):
					if tb.intersects(pl.hurt_rect()):
						pl.take_damage(_d(14), Vector2(signf(pl.global_position.x - global_position.x) * 360.0, -260.0))
						_hit_done = true
			if state_time >= 0.4:
				_to_recover(0.8)
		"firebombs", "sunbeam":
			_hold(0.6, 1.0)
		"flyby":
			_flyby_step()
		"clawrush":   # 비룡: 두 번 덮쳐 할퀸다
			var ci: int = int(state_time / 0.45)
			if ci >= 2:
				_to_recover(0.9)
				return
			var ct: float = fmod(state_time, 0.45)
			if ci != _stage:
				_stage = ci
				_hit_done = false
				_melee_fx("claw", true, 1.1)
				RoomFx.sfx("swing", 0.7)
			velocity.x = f * 430.0 * tempo if ct < 0.18 else 0.0
			if ct >= 0.04 and ct <= 0.24 and not _hit_done:
				_try_hit(62.0 * s, 70.0 * s, _d(13), Vector2(f * 300.0, -240.0))
		"kingrend":
			velocity.x = 0.0
			if state_time >= 0.1 and state_time <= 0.32 and not _hit_done:
				_try_hit(135.0 * s, 100.0 * s, _d(17), Vector2(f * 340.0, -300.0))
			if state_time >= 0.5:
				_to_recover(0.9)
		"kingdash":
			velocity.x = f * 640.0 * tempo
			if absf(global_position.x - float(_path.back())) >= 74.0:
				_path.append(global_position.x)
				var fx2: Dictionary = {"fx": "dread_flame", "fx_mul": 0.5, "magic": true}
				_haz_column(global_position.x - f * 40.0, 46.0, 66.0, 0.6, 0.35, 11, fx2)
			if not _hit_done:
				_try_hit(30.0 * s, 70.0 * s, _d(17), Vector2(f * 350.0, -280.0))
			if state_time >= 0.6 or (state_time > 0.1 and is_on_wall()):
				_to_recover(0.9)
		"shadowswords":
			_hold(1.4, 0.9)
		"darkbeam":
			_hold(1.1 * tempo, 1.0)
		"starfall":
			velocity.x = 0.0
			while _stage < 6 + phase and state_time >= 0.17 * float(_stage):
				var slant: float = 1.0 if _stage % 2 == 0 else -1.0
				var lx: float = _px() + randf_range(-30.0, 30.0) if _stage % 3 == 0 else randf_range(60.0, _room_width() - 60.0)
				lx = clampf(lx, 50.0, _room_width() - 50.0)
				var ly: float = _ground_under(lx)
				var sv := Vector2(slant * 190.0, 470.0)
				_throw(Vector2(lx, ly) - sv * 0.9, sv, 11, 11.0, "boss_star", 0.6, {"life": 1.3, "pass_wall": true, "stop_y": ly - 6.0})
				_haz(Vector2(lx, ly), Rect2(-22.0, -40.0, 44.0, 40.0), 0.9, 0.05, 0, {})
				_stage += 1
			if state_time >= 1.7:
				_to_recover(1.0)
		"tidalwave":
			velocity.x = 0.0
			if state_time >= (FLOOD_SWEEP + FLOOD_HOLD + 0.8) * tempo:
				_to_recover(1.4)   # 물이 빠지는 동안 지쳐서 떠 있다 (공격 기회)
		"greatsweep":
			var gi: int = int(state_time / 0.6)
			if gi >= 2:
				_to_recover(1.0)
				return
			var gt: float = fmod(state_time, 0.6)
			velocity.x = 0.0
			if gi != _stage:
				_stage = gi
				_hit_done = false
				if gi == 1:
					facing = -facing   # 돌아서며 뒤를 쓴다: 등 뒤에 붙어 있으면 맞는다
				_haz(Vector2(global_position.x + float(facing) * (body_size.x * 0.5 + 62.0 * s), _floor_y()), Rect2(-62.0 * s, -20.0, 124.0 * s, 20.0), _real(0.16), 0.05, 0, {})
			if gt >= 0.16 and _ng_mark != gi:
				_ng_mark = gi
				RoomFx.fx_spawn_at(get_parent(), "arc_h_arcane", global_position + Vector2(float(facing) * 46.0, 14.0), facing < 0, 1.15)
				RoomFx.sfx("dodge", 0.55)
			if gt >= 0.16 and gt <= 0.34 and not _hit_done:
				_try_hit(125.0 * s, 70.0 * s, _d(15), Vector2(float(facing) * 340.0, -260.0))
		"execute":
			_execute_step()
		"volley":
			_hold(1.6, 1.0)
		"ghostcharge":
			_hold(1.8 * tempo, 1.0)
		"featherfall", "chainbolt":
			_hold(0.8, 0.9)
		"reap":
			velocity.x = 0.0
			if state_time >= 0.08 and state_time <= 0.34 and not _hit_done:
				_try_hit(105.0 * s, 72.0 * s, _d(16), Vector2(f * 300.0, -280.0))
			if state_time >= 0.55:
				_to_recover(0.9)
		"scythe":
			_hold(1.5, 0.7)
		"belltoll":   # 금서의 묘지기: 조종이 울릴 때마다 소리의 고리가 바닥으로 퍼진다
			velocity.x = 0.0
			if _stage < 1 + phase and state_time >= 0.75 * float(_stage):
				_stage += 1
				_haz(Vector2(global_position.x, _floor_y()), Rect2(-10.0, -26.0, 20.0, 26.0), 0.05, 1.5, 12, {"mode": "ring", "reach": 640.0, "no_floor": true, "tint": Color(1.0, 0.8, 0.35), "magic": true})
				_haz(global_position + Vector2(0.0, -body_size.y * 0.5 - 50.0), Rect2(), 0.02, 0.5, 0, {"mode": "bell", "drop": "boss_bell", "drop_mul": 0.7, "no_floor": true})
				RoomFx.sfx("parry", 0.35, 2.0)
			if state_time >= 0.75 * float(1 + phase) + 0.2:
				_to_recover(1.0)
		"coffins", "tendrils", "gaze":
			_hold(1.3, 1.0)
		"wisps":
			_hold(0.5, 1.0)
		_:
			_sig2_active(skill_name)


# ---------------------------------------------------------------- 보스마다 둘씩 더한 기술 (2027-01-03)
# 피하는 방법이 서로 다르게: 뒤로 돌기 / 계속 달리기 / 박자에 맞춰 뛰기 / 안전한 띠 찾기 / 줄 사이에 서기 / 걸어온 길에서 벗어나기.
# _sig_prepare·_sig_start·_sig_active 끝에서 불린다. 오래 남는 것(덫·불길·분신·소용돌이)은 보스가 다른 기술을 쓰는 동안에도 남는다

# 예고가 시작될 때
func _sig2_prepare(skill_name: String, lead: float) -> void:
	var w: float = _room_width()
	var mid_floor := Vector2(w * 0.5, _ground_under(w * 0.5))
	match skill_name:
		"keyturn":   # 문지기 기사: 큰 열쇠가 플레이어 옆에 꽂힌다
			var kx: float = clampf(_px(), 90.0, w - 90.0)
			_path = [kx]
			_haz_column(kx, 60.0, 90.0, lead, 0.16, 12, {"drop": "boss_key", "drop_mul": 0.75, "drop_up": 62.0, "stay": 2.0, "land_fx": "gate_slam", "land_mul": 0.4, "snd": "slam"})
		"tombs":   # 묘지기: 묘비 셋
			var tx: Array = _around(3, 215.0)
			for i in range(3):
				_haz_column(float(tx[i]), 52.0, 78.0, lead + 0.3 * float(i), 0.16, 13,
					{"mode": "rise", "drop": "boss_tomb", "drop_mul": 0.55, "drop_up": 43.0, "stay": 0.8, "souls": true, "land_fx": "crusher_dust", "land_mul": 0.4, "snd": "slam"})
		"steamvents":
			_vent_row(0, lead)
		"gearwall":   # 시계탑: 낮은 줄과 높은 줄이 번갈아 온다
			var side: float = 1.0 if _px() < w * 0.5 else -1.0   # 플레이어에게서 먼 벽에서
			var sx: float = w - 50.0 if side > 0.0 else 50.0
			var high: bool = randf() < 0.5
			for i in range(3 + phase - 1):
				high = not high if randf() < 0.7 else high
				var hold: float = lead + 0.95 * float(i)
				for g in range(1 if not high else 4):
					var gy: float = mid_floor.y - (24.0 if not high else 104.0 + 44.0 * float(g))
					_throw(Vector2(sx, gy), Vector2.ZERO, 13, 20.0, "boss_gear", 0.4, {"hang": hold, "aim_at": Vector2(sx - side * 2000.0, gy), "aim_speed": 400.0, "life": hold + 4.0, "pass_wall": true, "phys": true})
		"bookpress":   # 사서: 펼쳐진 책이 쫓아오다 멈춘 자리에서 덮인다
			_press_book(lead)
		"chainnet":
			_chain_rows(lead, _px())
		"firewall":   # 비룡: 방 양 끝에서 불길이 조여 온다
			_haz(mid_floor, Rect2(), lead, 6.0, 9, {"mode": "zone", "half": w * 0.29, "half_from": w * 0.5, "tile": "wave_ember", "tile_mul": 0.62, "tile_gap": 52.0, "repeat": 1.0,
				"status": "burn", "status_time": 2.0, "magic": true, "tint": Color(1.0, 0.4, 0.15), "safe_col": Color(1.0, 0.85, 0.45), "snd": "boss_roar"})
		"swordline":   # 그림자 왕: 검의 대열
			for i in range(4 + phase):
				var from_r: bool = i % 2 == 0
				var up: float = 24.0 if (i % 3 != 2) else 88.0   # 낮게 - 낮게 - 높게
				var ex: float = w - 46.0 if from_r else 46.0
				var ey: float = mid_floor.y - up
				var dsg: float = -1.0 if from_r else 1.0
				var wait: float = lead + 0.75 * float(i)
				_throw(Vector2(ex, ey), Vector2.ZERO, 12, 10.0, "boss_sword", 0.62, {"hang": wait, "aim_at": Vector2(ex + dsg * 2000.0, ey), "aim_speed": 640.0, "life": wait + 3.0, "pass_wall": true, "art_rot": -PI * 0.5})
		"judgement":   # 그림자 왕: 플레이어가 선 쪽부터. 가운데에서 멀면 반대쪽부터 (달려서 닿을 수 있게)
			var left: bool = _px() < w * 0.5
			if absf(_px() - w * 0.5) > 330.0:
				left = not left
			_judge_half(left, lead)
			_path = [not left]
		"whirlpool":   # 거대어: 소용돌이
			var wr: Rect2 = _water_rect()
			if wr.size.x > 0.0:
				var vx: float = clampf(_px(), wr.position.x + 90.0, wr.end.x - 90.0)
				if absf(vx - _px()) < 120.0:
					vx = clampf(vx + (170.0 if vx < wr.get_center().x else -170.0), wr.position.x + 60.0, wr.end.x - 60.0)
				_haz(Vector2(vx, wr.end.y), Rect2(-34.0, -wr.size.y, 68.0, wr.size.y), lead, 3.4, 12,
					{"mode": "pull", "drop": "water_vortex", "drop_mul": wr.size.y / 330.0, "reach": 430.0, "repeat": 1.1, "snd": "warp"})
		"earthbreak":
			_quake_all(lead)
		"stormeye":   # 폭풍의 여왕: 폭풍의 눈. 여왕 쪽으로 흘러가니 따라가면 때릴 수 있다
			var ecx: float = clampf(_px(), 190.0, w - 190.0)
			_haz(Vector2(ecx, mid_floor.y), Rect2(), lead, 4.6, 12, {"mode": "zone", "half": 125.0, "vel": Vector2(92.0 * (1.0 if global_position.x > ecx else -1.0), 0.0), "strike": 0.16, "repeat": 1.0,
				"magic": true, "tint": Color(0.5, 0.75, 1.0), "safe_col": Color(1.0, 0.95, 0.6), "snd": "slam"})
		"scythewheel":   # 금서의 묘지기: 낫이 몸 둘레에서 바깥으로
			var n: int = 1 + phase
			for i in range(n):
				_haz(Vector2(global_position.x, global_position.y), Rect2(0.0, 0.0, 0.0, body_size.y * 0.5 - 24.0), lead, 2.9, 12,
					{"mode": "spiral", "drop": "boss_scythe", "drop_mul": 0.5, "ang": TAU * float(i) / float(n), "dir": float(facing), "reach": 440.0, "repeat": 0.9, "snd": "dodge" if i == 0 else ""})
		"requiem":   # 금서의 묘지기: 촛대 다섯 가운데 혼불이 켜진 하나만 안전하다
			var spots: Array = []
			for i in range(5):
				spots.append(w * (0.12 + 0.19 * float(i)))
			var near: Array = spots.filter(func(x): return absf(float(x) - _px()) > 110.0 and absf(float(x) - _px()) < 430.0)
			var pick: float = float(near[randi() % near.size()]) if not near.is_empty() else w * 0.5
			for x in spots:
				if x != pick:
					_haz(Vector2(float(x), _ground_under(float(x))), Rect2(), lead, 0.1, 0, {"mode": "bell", "drop": "candle", "drop_mul": 0.8, "no_floor": true})
			_haz(Vector2(pick, _ground_under(pick)), Rect2(), lead, 1.5, 15, {"mode": "zone", "half": 82.0, "tile": "soul_flame", "tile_mul": 0.55, "tile_gap": 50.0, "drop": "bg_wisp", "drop_mul": 0.7,
				"magic": true, "tint": Color(0.3, 0.9, 0.7), "safe_col": Color(0.5, 0.8, 1.0), "snd": "magic"})
		"implode":   # 혼돈: 별이 둥글게 맺힌다
			var m: int = 7 + 2 * phase
			for i in range(m):
				var a: float = -PI * float(i) / float(m - 1)
				var at: Vector2 = Vector2(global_position.x, _floor_y() - 26.0) + Vector2(cos(a) * 520.0, sin(a) * 300.0)
				if at.x < 30.0 or at.x > w - 30.0:
					continue
				_throw(at, Vector2.ZERO, 11, 11.0, "", 1.0, {"hang": lead + 0.12 * float(i % 3), "aim_at": Vector2(global_position.x, _floor_y() - 40.0), "aim_speed": 330.0, "life": lead + 0.12 * float(i % 3) + maxf(at.distance_to(Vector2(global_position.x, _floor_y() - 40.0)) / 330.0, 0.1), "pass_wall": true})
		"mimic":   # 혼돈: 그림자 분신
			_haz(Vector2(_px(), 0.0), Rect2(-12.0, -26.0, 24.0, 52.0), maxf(lead, 1.3), 5.0, 12, {"mode": "mimic", "repeat": 1.4, "magic": true, "no_floor": true, "snd": "warp"})


# 시계탑: 바닥 틈 한 줄 (짝수 칸 / 홀수 칸)
func _vent_row(beat: int, warn_t: float) -> void:
	var w: float = _room_width()
	var n: int = int((w - 80.0) / 128.0)
	var x0: float = (w - 128.0 * float(n - 1)) * 0.5
	for i in range(n):
		if i % 2 == beat % 2:
			_haz_column(x0 + 128.0 * float(i), 76.0, 140.0, warn_t, 0.4, 12, {"fx": "steam_vent", "fx_lead": 0.12, "fx_mul": 0.5, "fx_cut": true, "snd": "dodge" if i < 2 else ""})
	RoomFx.sfx("parry", 1.5 if beat % 2 == 0 else 1.15, -8.0)   # 똑, 딱


func _press_book(warn_t: float) -> void:
	_haz(Vector2(_px(), _ground_under(_px())), Rect2(-88.0, -124.0, 176.0, 124.0), warn_t, 0.16, 16,
		{"mode": "press", "drop": "boss_jaw", "drop_mul": 0.5, "track": 0.58, "stay": 0.4, "magic": true, "snd": "slam", "land_fx": "rune_burst", "land_mul": 0.4})


# 간수장: 천장에서 바닥까지 비스듬한 사슬. at 을 지나는 것부터 양옆으로
func _chain_rows(warn_t: float, at: float) -> void:
	for i in range(-2, 3):
		var x: float = at + 230.0 * float(i)
		if x < 30.0 or x > _room_width() - 30.0:
			continue
		var a: float = deg_to_rad(-62.0 if i % 2 == 0 else -118.0)
		_haz(Vector2(x, _ground_under(x)), Rect2(), warn_t, 0.9, 13, {"mode": "line", "ang": a, "reach": 470.0, "chain": true, "stay": 0.15, "snd": "parry" if i == 0 else ""})


func _judge_half(left: bool, warn_t: float) -> void:
	var w: float = _room_width()
	# 안전한 반쪽의 가운데에 띠를 둔다
	_haz(Vector2(w * (0.75 if left else 0.25), _ground_under(w * 0.5)), Rect2(), warn_t, 0.3, 18,
		{"mode": "zone", "half": w * 0.25, "burst_fx": "boss_pillar", "burst_gap": 74.0, "burst_mul": 0.75, "magic": true, "stay": 0.1, "tint": Color(0.65, 0.3, 1.0), "safe_col": Color(1.0, 0.85, 0.45), "snd": "slam"})


# 흑기사 단장: 온 바닥. 땅에 서 있으면 맞는다
func _quake_all(warn_t: float) -> void:
	var w: float = _room_width()
	_haz(Vector2(w * 0.5, _ground_under(w * 0.5)), Rect2(-w * 0.5 + 32.0, -20.0, w - 64.0, 20.0), warn_t, 0.16, 13,
		{"burst_fx": "crusher_dust", "burst_gap": 170.0, "burst_mul": 0.5, "tile": "dread_flame", "tile_mul": 0.34, "tile_gap": 54.0, "stay": 0.22, "snd": "slam"})


# 발동하는 순간
func _sig2_start(skill_name: String) -> void:
	var f := float(facing)
	match skill_name:
		"shieldpush":
			stance = true
			RoomFx.fx_spawn_at(get_parent(), "dust_kick", Vector2(global_position.x - f * 14.0, _floor_y()), facing < 0, 0.8)
			RoomFx.sfx("dodge", 0.6)
		"keyturn":
			_knight_fx("plant")
		"bladefan":   # 도적 대장: 높이 뛰어오른다
			_ng_mark = -1
			velocity = Vector2(-f * 60.0, -sqrt(2.0 * gravity * 175.0) * tempo)
			RoomFx.fx_spawn_at(get_parent(), "dust_kick", Vector2(global_position.x, _floor_y()), facing < 0, 0.8)
			RoomFx.sfx("dodge", 1.1)
		"skullroll":
			_throw(Vector2(global_position.x + f * (body_size.x * 0.5 + 20.0), _floor_y() - 31.0), Vector2(f * (270.0 + 40.0 * float(phase)), 0.0), 15, 27.0, "boss_bigskull", 0.5,
				{"gear": true, "ground": true, "bounces": 1, "life": 7.0, "spin_fixed": true})
			RoomFx.sfx("wall_break", 0.5)
		"pagecage":   # 사서: 낱장이 플레이어를 둘러싼다
			var n: int = 5 + phase
			for i in range(n):
				_throw(Vector2(_px(), global_position.y), Vector2.ZERO, 9, 9.0, "boss_page", 0.7,
					{"hang": 1.0 + 0.5 * float(i), "orbit": TAU * float(i) / float(n), "orbit_on": _player, "aim_speed": 400.0, "life": 8.0, "pass_wall": true})
			RoomFx.sfx("magic", 1.2)
		"shackles":   # 간수장: 덫을 흩뿌린다
			for i in range(3 + phase):
				var x: float = clampf(_px() + [150.0, -150.0, 330.0, -330.0, 510.0][i % 5] + randf_range(-25.0, 25.0), 60.0, _room_width() - 60.0)
				_haz(Vector2(x, _ground_under(x)), Rect2(-22.0, -14.0, 44.0, 14.0), 0.9, 7.0, 7,
					{"mode": "rise", "drop": "boss_trap", "drop_mul": 0.55, "drop_up": 9.0, "stay": 0.2, "status": "freeze", "status_time": 1.4, "repeat": 2.5, "snd": "parry" if i == 0 else ""})
			RoomFx.sfx("dodge", 0.8)
		"heatwind":   # 비룡: 날개로 열풍을 일으킨다
			_drop_cone()
			_cone = RoomFx.fx_make("heat_gust", f < 0.0, 1.5)
			if _cone != null:
				_cone.z_index = 4
				_cone.position = Vector2(f * body_size.x * 0.4, 8.0)
				add_child(_cone)
				_cone.play()
			RoomFx.sfx("dodge", 0.35)
		"bubblemines":   # 거대어: 거품 기뢰가 바닥에서 떠오른다
			var wr: Rect2 = _water_rect()
			if wr.size.x > 0.0:
				var m: int = 6 + 2 * phase
				for i in range(m):
					var bx: float = wr.position.x + wr.size.x * (float(i) + 0.5) / float(m) + randf_range(-26.0, 26.0)
					_throw(Vector2(bx, wr.end.y - 16.0), Vector2(0.0, -randf_range(70.0, 115.0)), 11, 17.0, "boss_bubble", 0.5, {"life": (wr.size.y + 190.0) / 92.0, "pass_wall": true, "spin_fixed": true})
			RoomFx.sfx("dodge", 0.4)


# 발동 중
func _sig2_active(skill_name: String) -> void:
	var f := float(facing)
	var s := _s()
	match skill_name:
		"shieldpush":   # 밀고 나가다 방패로 후려친다
			if _stage == 0:
				velocity.x = f * 210.0 * tempo
				if not _hit_done:
					_try_hit(20.0 * s, 70.0 * s, _d(12), Vector2(f * 420.0, -220.0))
				if state_time >= 1.35 or (state_time > 0.15 and is_on_wall()):
					_stage = 1
					state_time = 0.0
					_hit_done = false
					stance = false
					velocity.x = 0.0
					_knight_fx("charge")
					RoomFx.sfx("swing", 0.7)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 40.0)
				if state_time <= 0.2 and not _hit_done:
					_try_hit(70.0 * s, 74.0 * s, _d(14), Vector2(f * 420.0, -260.0))
				if state_time >= 0.35:
					_to_recover(1.0)
		"keyturn":   # 열쇠가 세 번 돌아가고(똑 똑 똑) 불티가 터진다
			velocity.x = 0.0
			var real: float = _real(state_time)
			if _stage < 3 and real >= 0.35 + 0.3 * float(_stage):
				_stage += 1
				RoomFx.sfx("parry", 0.7 + 0.2 * float(_stage), -4.0)
				var kat := Vector2(float(_path[0]), _ground_under(float(_path[0])))
				_haz(kat, Rect2(-60.0, -110.0, 120.0, 110.0), 0.28, 0.02, 0, {"ring": true, "no_floor": true})
			elif _stage == 3 and real >= 1.35:
				_stage = 4
				var kc := Vector2(float(_path[0]), _ground_under(float(_path[0])) - 46.0)
				for i in range(10):   # 위와 옆으로만: 낮은 것은 뛰고, 비스듬한 것 사이에 선다
					_throw(kc, Vector2.from_angle(-PI * float(i) / 9.0) * 270.0, 11, 9.0, "", 1.0, {"life": 2.2, "color": Color(1.0, 0.8, 0.35)})
				RoomFx.fx_spawn_centered(get_parent(), "time_burst", kc, false, 0.3)
				RoomFx.sfx("slam", 1.2)
			if real >= 1.7:
				_to_recover(0.9)
		"bladefan":
			if _stage == 0:
				if state_time > 0.15 and velocity.y >= -40.0 or state_time > 0.9:
					_stage = 1
					state_time = 0.0
			elif _stage == 1:
				velocity = Vector2.ZERO   # 꼭대기에서 잠깐 떠 있다
				var volley: int = _ng_mark if _ng_mark > 0 else 0
				if volley < phase and state_time >= 0.2 + 0.42 * float(volley):
					_ng_mark = volley + 1
					for i in range(6):
						var a: float = deg_to_rad(28.0 + 24.8 * (float(i) + (0.5 if volley == 1 else 0.0)))
						_throw(global_position + Vector2(0.0, 10.0), Vector2.from_angle(a) * 430.0, 9, 9.0, "mob_knife", 0.42, {"phys": true, "status": "poison", "status_time": 2.0, "life": 2.0})
					RoomFx.sfx("shoot", 1.2)
				if state_time >= 0.3 + 0.42 * float(phase):
					_stage = 2
					state_time = 0.0
			elif is_on_floor() or state_time > 2.0:
				velocity.x = 0.0
				_ng_mark = -1
				_to_recover(0.7)
		"deathmark":   # 도적 대장: 표식 두 개(2페이즈)가 차례로 쫓아온다
			velocity.x = 0.0
			if _stage < 2 and _real(state_time) >= 0.85 * float(_stage):
				_stage += 1
				_haz(Vector2(_px(), _ground_under(_px())), Rect2(-64.0, -112.0, 128.0, 112.0), 1.25, 0.14, 15,
					{"track": 0.68, "ring": true, "fx": "x_slash", "fx_lead": 0.16, "fx_mul": 0.85, "fx_at": Vector2(-80.0, 6.0), "snd": "swing"})
				RoomFx.sfx("magic", 1.5, -6.0)
			if _real(state_time) >= 1.6:
				_to_recover(0.9)
		"skullroll":
			_hold(0.5, 0.9)
		"tombs":
			_hold(1.3, 0.9)
		"steamvents":   # 시계탑: 네 박자
			velocity.x = 0.0
			if _stage < 2 + phase and _real(state_time) >= 0.62 * float(_stage):
				_stage += 1
				_vent_row(_stage, 0.78)
			if _real(state_time) >= 0.62 * float(1 + phase) + 0.7:
				_to_recover(0.9)
		"gearwall":
			_hold((0.95 * float(2 + phase) - 0.3) * tempo, 1.0)
		"bookpress":
			velocity.x = 0.0
			if phase >= 2 and _stage == 0 and _real(state_time) >= 0.35:
				_stage = 1
				_press_book(1.05)
			if _real(state_time) >= (1.3 if phase >= 2 else 0.5):
				_to_recover(0.9)
		"pagecage":
			_hold(1.6, 1.0)
		"shackles":
			_hold(0.4, 0.7)
		"chainnet":   # 한 번 더, 이번에는 선 자리를 지나게
			velocity.x = 0.0
			if _stage == 0 and _real(state_time) >= 0.7:
				_stage = 1
				_chain_rows(1.0, _px())
			if _real(state_time) >= 2.3:
				_to_recover(1.1)
		"heatwind":
			velocity.x = 0.0
			var dt: float = get_physics_process_delta_time()
			var rt: float = _real(state_time)
			if rt < 1.9:
				for pl in get_tree().get_nodes_in_group("players"):
					var off: float = pl.global_position.x - global_position.x
					if off * f > 0.0 and not pl.is_down and not pl.dodges_shots():
						pl.move_and_collide(Vector2(f * 150.0 * dt, 0.0))   # 앞쪽으로 떠밀린다. 등 뒤는 바람이 없다
				if rt >= 0.3 * float(_stage) + 0.15:
					var up: float = 22.0 if _stage % 3 != 1 else 92.0
					_throw(Vector2(global_position.x + f * body_size.x * 0.5, _floor_y() - up), Vector2(f * 400.0, 0.0), 10, 10.0, "proj_fire", 0.38, {"status": "burn", "status_time": 2.0, "color": Color(1.0, 0.5, 0.2)})
					_stage += 1
			else:
				_drop_cone()
				_to_recover(1.1)
		"firewall":
			_hold(0.6, 0.6)
		"swordline":
			_hold(0.7 * float(3 + phase) * tempo, 1.0)
		"judgement":
			velocity.x = 0.0
			if _stage == 0:
				_stage = 1
				_judge_half(bool(_path[0]), 1.7)
			if _real(state_time) >= 2.1:
				_to_recover(1.2)
		"whirlpool", "bubblemines":
			_hold(0.5, 0.9)
		"bombard":   # 흑기사 단장: 포탄이 발자국을 뒤쫓는다
			velocity.x = 0.0
			if _stage < 5 + phase and _real(state_time) >= 0.36 * float(_stage):
				_stage += 1
				_haz_column(_px(), 84.0, 62.0, 0.8, 0.14, 13, {"drop": "boss_cannonball", "drop_mul": 0.75, "drop_up": 12.0, "drop_from": 460.0, "land_fx": "cannon_burst", "land_mul": 0.36, "snd": "slam"})
			if _real(state_time) >= 0.36 * float(5 + phase) + 0.5:
				_to_recover(1.0)
		"earthbreak":   # 온 바닥: 세 박자
			velocity.x = 0.0
			if _stage < 2 and _real(state_time) >= 0.95 * float(_stage):
				_stage += 1
				_quake_all(0.95)
			if _real(state_time) >= 2.1:
				_to_recover(1.3)
		"windcut":   # 폭풍의 여왕: 선 자리를 지나는 바람 칼날
			velocity.x = 0.0
			if _stage < 3 + phase and _real(state_time) >= 0.34 * float(_stage):
				var ca: float = deg_to_rad([-32.0, 28.0, -62.0, 8.0, 58.0][_stage % 5])
				var through: Vector2 = Vector2(_px(), _ground_under(_px()) - 40.0)
				_haz(through - Vector2.from_angle(ca) * 320.0, Rect2(), 0.72, 0.13, 12, {"mode": "line", "ang": ca, "reach": 640.0, "fx": "wind_cut", "fx_lead": 0.05, "fx_mul": 1.0, "stay": 0.1, "snd": "swing"})
				_stage += 1
			if _real(state_time) >= 0.34 * float(3 + phase) + 0.5:
				_to_recover(1.0)
		"stormeye":   # 눈이 움직이는 동안 여왕은 깃털만 하나씩 던진다
			velocity.x = 0.0
			if _real(state_time) >= 1.1 * float(_stage) + 0.6 and _stage < 4:
				_stage += 1
				if _player != null:
					_throw(global_position, (_player.global_position - global_position).normalized() * 330.0, 9, 9.0, "boss_feather", 0.5, {"life": 3.0})
					RoomFx.sfx("dodge", 1.6, -6.0)
			if _real(state_time) >= 4.7:
				_to_recover(1.2)
		"scythewheel":
			_hold(2.2 * tempo, 1.0)
		"requiem":
			_hold(1.5 * tempo, 1.2)
		"implode":
			_hold(1.5, 1.0)
		"mimic":
			_hold(0.5, 0.6)
		_:
			_to_recover(0.5)


# 제자리에서 t 초(보스 시간) 버틴 뒤 쉰다
func _hold(t: float, rest: float) -> void:
	velocity.x = 0.0
	if state_time >= t:
		_to_recover(rest)


# 비룡: 날아오름 → 방 반대편까지 → 내려앉기
func _flyby_step() -> void:
	var dt: float = get_physics_process_delta_time()
	var far: float = 110.0 if facing < 0 else _room_width() - 110.0
	match _stage:
		0:
			velocity = Vector2(0.0, -FLYBY_UP / 0.4)
			if global_position.y <= _home_floor - FLYBY_UP or state_time >= 0.9 * tempo:
				_stage = 1
				_ng_mark = -1
		1:
			var span := 560.0
			velocity = Vector2(signf(far - global_position.x) * span, 0.0)
			var cell: int = int(global_position.x / 128.0)
			if cell != _ng_mark:   # 128px 마다 하나: 불길 사이에 설 자리가 있다
				_ng_mark = cell
				_throw(global_position + Vector2(0.0, 40.0), Vector2(0.0, 330.0), 11, 12.0, "proj_fire", 0.5, {"pool": "fire", "status": "burn", "status_time": 2.0, "color": Color(1.0, 0.5, 0.2)})
			if absf(far - global_position.x) <= span * dt * 1.5 or state_time >= 4.0 * tempo:
				_stage = 2
				_haz(Vector2(global_position.x, _home_floor + body_size.y * 0.5), Rect2(-180.0, -36.0, 360.0, 36.0), 0.45, 0.05, 0, {})
				state_time = 0.0
		2:
			velocity = Vector2.ZERO
			if state_time >= 0.4 * tempo:
				_stage = 3
		_:
			velocity = Vector2(0.0, 900.0)
			if is_on_floor() or state_time >= 2.0 * tempo:
				velocity = Vector2.ZERO
				_shockwave()
				_melee_fx("slam_ember", false, 1.0, 0.0)
				RoomFx.sfx("wall_break", 0.6)
				_face_player()
				_to_recover(1.2)


# 흑기사 단장: 솟구침 → 머리 위에서 겨눔 → 내리꽂기
func _execute_step() -> void:
	match _stage:
		0:
			velocity.y = -900.0
			if global_position.y <= _home_floor - 270.0 or state_time >= 0.6 * tempo:
				_stage = 1
				state_time = 0.0
				var tx: float = clampf(_px(), 90.0, _room_width() - 90.0)
				_path = [tx]
				_haz(Vector2(tx, _home_floor + body_size.y * 0.5), Rect2(-100.0, -40.0, 200.0, 40.0), 0.75, 0.05, 0, {})
		1:
			var gap: float = float(_path[0]) - global_position.x
			velocity = Vector2(clampf(gap * 9.0, -1400.0, 1400.0), 0.0)
			if state_time >= 0.6 * tempo:
				_stage = 2
				velocity = Vector2(0.0, 1500.0)
				RoomFx.sfx("dodge", 0.4)
		_:
			velocity = Vector2(0.0, 1500.0)
			if is_on_floor() or state_time >= 2.0 * tempo:
				velocity = Vector2.ZERO
				_shock_timer = 0.25
				RoomFx.sfx("wall_break", 0.45)
				_melee_fx("boss_crash", false, 0.55, 0.0)
				var hb := Rect2(global_position.x - 100.0, global_position.y + body_size.y * 0.5 - 70.0, 200.0, 70.0)
				for pl in get_tree().get_nodes_in_group("players"):
					if hb.intersects(pl.hurt_rect()):
						pl.take_damage(_d(19), Vector2(signf(pl.global_position.x - global_position.x) * 340.0, -360.0))
				_to_recover(1.4)   # 땅에 박힌 검을 뽑는 동안이 공격 기회


# 시계탑: REWIND_SEC 초 전에 서 있던 자리 (기록이 짧으면 가장 오래된 자리)
func _rewind_spot() -> Vector2:
	return _past[0][1] if not _past.is_empty() else global_position


func _remember_past(delta: float) -> void:
	for e in _past:
		e[0] = float(e[0]) + delta
	if is_on_floor():
		_past.append([0.0, global_position])
	while _past.size() > 1 and float(_past[0][0]) > REWIND_SEC:
		_past.pop_front()


# 분신·망령으로 쓸 그림: [시트, 가로 칸, 세로 칸, 예고 칸, 돌격 칸, 배율, 그림 가운데에서 발까지(px), 색]
const GHOST_KNIGHT := ["res://assets/sprites/hd/enemy_dread_knight.png", 4, 4, 4, 9, 1.3, 26.0, Color(1.7, 1.2, 2.6, 0.85)]


func _ghost_of(b) -> Array:
	if b._spr == null:
		return []
	if b._act_rig:   # 동작 시트: 도적 대장은 돌진 자세, 시계탑은 되감는 자세
		var r: int = (3 if style == "rogue" else 7) * RIG_COLS
		return [b._spr.texture, b._spr.hframes, b._spr.vframes, r + 7, r + 10, b._spr_scale0.x, body_size.y * 0.5, Color(1.3, 0.4, 0.55, 0.7) if style == "rogue" else Color(1.5, 1.2, 0.5, 0.5), b._spr.offset.y]
	return [b._spr.texture, b._spr.hframes, b._spr.vframes, 2 * b._spr.hframes, 3 * b._spr.hframes, b._spr_scale0.x, body_size.y * 0.5, Color(1.3, 0.4, 0.55, 0.7) if style == "rogue" else Color(1.5, 1.2, 0.5, 0.5)]


# 혼돈의 메아리: 쓰러진 보스의 고유 기술을 몸 앞에 되살린다
func _echo_hazards(kind: String, lead: float) -> void:
	var f := float(facing)
	match kind:
		"hands":   # 묘지기의 뼈 손
			for i in range(3 + phase):
				_haz_column(global_position.x + f * (90.0 + 115.0 * float(i)), 62.0, 100.0, lead + 0.18 * float(i), 0.3, 11, {"fx": "bone_hand", "fx_lead": 0.3, "fx_mul": 0.55})
		"swords":   # 그림자 왕의 검
			for i in range(3 + phase):
				_haz_column(_px() + (float(i) - float(2 + phase) * 0.5) * 125.0, 38.0, 110.0, lead + 0.16 * float(i), 0.16, 11,
					{"drop": "boss_sword", "drop_mul": 0.75, "drop_up": 52.0, "drop_from": 260.0, "stay": 0.45, "magic": true, "snd": "swing"})


# ---------------------------------------------------------------- 예고 그리기 (warn_floor / warn_lane / warn_mark 시트, 색을 입힌다)
const WARN_RED := Color(1.0, 0.30, 0.22)


class Warn extends RefCounted:
	# 그림을 쥐고 있어야 그려지는 동안 사라지지 않는다
	static var _cache: Dictionary = {}

	static func _warn_tex(id: String) -> Texture2D:
		if not _cache.has(id):
			var path: String = RoomFx.FX_DIR + id + ".png"
			_cache[id] = load(path) if ResourceLoader.exists(path) else null
		return _cache[id]

	# 바닥 띠: x0~x1, 바닥 높이 y (ci 기준 좌표)
	static func warn_floor(ci: CanvasItem, x0: float, x1: float, y: float, t: float, col: Color) -> void:
		var tex: Texture2D = _warn_tex("warn_floor")
		if tex == null:
			ci.draw_rect(Rect2(x0, y - 8.0, x1 - x0, 8.0), col)
			return
		var fr: int = int(t * 15.0) % 12
		var src := Vector2(float(fr % 8) * 32.0, float(int(float(fr) / 8.0)) * 32.0)
		var x: float = x0
		while x < x1:
			var w: float = minf(32.0, x1 - x)
			ci.draw_texture_rect_region(tex, Rect2(x, y - 29.0, w, 32.0), Rect2(src, Vector2(w, 32.0)), col)
			x += 32.0

	# 도트 고리: 점을 둘러 그린다 (radius px)
	static func warn_ring(ci: CanvasItem, at: Vector2, radius: float, col: Color, turn: float = 0.0) -> void:
		var n: int = maxi(int(radius * TAU / 14.0), 8)
		for i in range(n):
			var q: Vector2 = (at + Vector2.from_angle(turn + TAU * float(i) / float(n)) * radius).round()
			ci.draw_rect(Rect2(q - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(col.r, col.g, col.b, col.a * 0.5))
			ci.draw_rect(Rect2(q - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), col.lightened(0.4))

	# 갈매기 줄: rect 가운데 높이를 따라 dir 쪽으로 흐른다
	static func warn_lane(ci: CanvasItem, rect: Rect2, dir: float, t: float, col: Color) -> void:
		var tex: Texture2D = _warn_tex("warn_lane")
		if tex == null:
			ci.draw_rect(rect, Color(col.r, col.g, col.b, col.a * 0.4))
			return
		var fr: int = int(t * 15.0) % 12
		var src := Vector2(float(fr % 8) * 32.0, float(int(float(fr) / 8.0)) * 24.0)
		var y: float = rect.position.y + rect.size.y * 0.5 - 12.0
		var x := 0.0
		while x < rect.size.x:
			var w: float = minf(32.0, rect.size.x - x)
			var fade: float = 1.0 - 0.6 * x / maxf(rect.size.x, 1.0)
			var at: float = rect.position.x + x if dir > 0.0 else rect.end.x - x
			ci.draw_set_transform(Vector2(at, y), 0.0, Vector2(signf(dir) if dir != 0.0 else 1.0, 1.0))
			ci.draw_texture_rect_region(tex, Rect2(0.0, 0.0, w, 24.0), Rect2(src, Vector2(w, 24.0)), Color(col.r, col.g, col.b, col.a * fade))
			x += 32.0
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 솟거나 떨어지는 자리: 바닥 띠와 위로 옅어지는 빛 기둥
	static func warn_shaft(ci: CanvasItem, rect: Rect2, t: float, col: Color) -> void:
		for i in range(4):
			var h: float = rect.size.y * float(4 - i) / 4.0
			ci.draw_rect(Rect2(rect.position.x, rect.end.y - h, rect.size.x, h), Color(col.r, col.g, col.b, col.a * 0.07))
		warn_floor(ci, rect.position.x, rect.end.x, rect.end.y, t, col)

	# 머리 위 느낌표. at 은 느낌표 아래 끝
	static func warn_mark(ci: CanvasItem, at: Vector2, t: float, col: Color) -> void:
		var tex: Texture2D = _warn_tex("warn_mark")
		if tex == null:
			ci.draw_rect(Rect2(at + Vector2(-3.0, -26.0), Vector2(6.0, 24.0)), col)
			return
		var fr: int = int(t * 15.0) % 12
		ci.draw_texture_rect_region(tex, Rect2(at - Vector2(22.0, 40.0), Vector2(44.0, 44.0)), Rect2(float(fr % 8) * 44.0, float(int(float(fr) / 8.0)) * 44.0, 44.0, 44.0), col)

	# 쇠사슬 한 줄 (도트 고리를 번갈아)
	static func draw_chain(ci: CanvasItem, a: Vector2, b: Vector2) -> void:
		var n: int = maxi(int(a.distance_to(b) / 11.0), 1)
		for i in range(n):
			var q: Vector2 = a.lerp(b, (float(i) + 0.5) / float(n)).round()
			if i % 2 == 0:
				ci.draw_rect(Rect2(q - Vector2(5.0, 3.0), Vector2(10.0, 6.0)), Color(0.08, 0.08, 0.11))
				ci.draw_rect(Rect2(q - Vector2(4.0, 2.0), Vector2(8.0, 1.0)), Color(0.73, 0.75, 0.8))
				ci.draw_rect(Rect2(q + Vector2(-4.0, 1.0), Vector2(8.0, 1.0)), Color(0.46, 0.48, 0.54))
			else:
				ci.draw_rect(Rect2(q - Vector2(5.0, 1.0), Vector2(10.0, 3.0)), Color(0.08, 0.08, 0.11))
				ci.draw_rect(Rect2(q - Vector2(4.0, 0.0), Vector2(8.0, 1.0)), Color(0.6, 0.62, 0.68))


# 몸 앞을 치는 기술: 닿는 바닥만큼 띠 + 갈매기
func _warn_front(reach: float, pulse: float, lane: bool) -> void:
	var r := _local_front(reach, 56.0)
	var a := clampf(0.55 + pulse, 0.0, 1.0)
	Warn.warn_floor(self, r.position.x, r.end.x, r.end.y + _hover_gap(), state_time, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, a))
	if lane:
		Warn.warn_lane(self, r, float(facing), state_time, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, a * 0.8))


# 겨누는 줄: 흐르는 도트 점선
func _warn_aim(from: Vector2, to: Vector2, col: Color) -> void:
	var n: int = maxi(int(from.distance_to(to) / 14.0), 1)
	for i in range(n):
		var q: Vector2 = from.lerp(to, fposmod((float(i) + state_time * 6.0) / float(n), 1.0)).round()
		draw_rect(Rect2(q - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(col.r, col.g, col.b, col.a * 0.4))
		draw_rect(Rect2(q - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), col)


# ---------------------------------------------------------------- 맞는 자리 하나 (예고 → 판정 → 사라짐)
class Hazard extends Node2D:
	var boss = null
	var box := Rect2()          # 맞는 범위 (이 노드 기준, 바닥 점이 0,0)
	var warn := 0.8             # 예고 시간 (실제 초)
	var live := 0.2             # 맞는 시간
	var damage := 0             # 0 이면 표시만
	var tint := Color(1, 1, 1)
	var magic := false
	var status := ""
	var status_time := 0.0
	var repeat := 0.0           # 0 이면 한 사람에게 한 번, 아니면 이 간격으로 다시
	var strict := false         # 회피 무적으로 넘겨도 다시 판정한다 (해일)
	var vel := Vector2.ZERO     # 판정 동안 움직이는 속도
	var snd := ""
	var fx := ""                # 판정 순간에 맞춰 띄울 시트
	var fx_lead := 0.0          # 시트가 시작하고 맞는 순간까지의 초
	var fx_mul := 1.0
	var fx_flip := false
	var fx_up := 0.0
	var fx_at := Vector2.ZERO
	var attach_fx := ""         # 판정 동안 몸에 붙일 시트
	var attach_mul := 1.0
	var drop := ""              # 위에서 떨어지거나 휘두르는 물건
	var drop_mul := 1.0
	var drop_up := 0.0          # 땅에 닿았을 때 그림 기준점의 높이
	var drop_from := 380.0
	var drop_rot := 0.0
	var drop_n := 1
	var stay := 0.0             # 떨어진 뒤 남아 있는 시간
	var land_fx := ""
	var land_mul := 1.0
	var release := false        # 관이 열리며 원혼이 나온다
	var rest := ""              # 예고 동안 바닥에 놓인 물건 (시한폭탄)
	var rest_mul := 1.0
	var rest_from := Vector2.ZERO
	var ghost: Array = []
	var lane := 0.0             # 갈매기 방향 (0 = 없음)
	var lane_len := 0.0
	var lane_mid := false
	var sigil := false
	var ring := false
	var no_floor := false
	var mode := ""              # swing hand tether orbit beam flood ring gaze bell / zone line spiral press rise pull mimic
	var track := 0.0            # 예고 시간의 이 비율까지 플레이어를 쫓아다니다 멈춘다 (0 = 안 쫓음)
	var half := 100.0           # zone: 안전한 띠의 반폭 (띠 밖이 모두 맞는 자리)
	var half_from := 0.0        # zone: 0 보다 크면 이 폭에서 half 까지 1.2초 동안 조여 온다
	var tile := ""              # 맞는 바닥에 깔리는 되풀이 시트
	var tile_mul := 0.5
	var tile_gap := 60.0
	var burst_fx := ""          # 판정이 시작될 때 맞는 바닥에 줄지어 한 번 터지는 시트
	var burst_mul := 0.5
	var burst_gap := 90.0
	var strike := 0.0           # zone: 이 간격(초)으로 띠 밖에 낙뢰를 내린다 (그림)
	var ang := 0.0              # line, spiral: 처음 각도
	var chain := false          # line: 쇠사슬로 그린다
	var fx_cut := false         # 맞는 시간이 끝나면 그림도 곧바로 사라진다 (김이 남아 아직 아픈 것처럼 보이지 않게)
	var souls := false          # rise: 잠시 뒤 양옆으로 원혼이 낮게 튀어나온다
	var safe_col := Color(0.45, 1.0, 0.85)
	var reach := 300.0
	var dir := 1.0

	var t := 0.0
	var _hit: Dictionary = {}
	var _parts: Array = []
	var _fx_on := false
	var _landed := false
	var _fx_node = null
	var _ang := 0.0
	var _origin := Vector2.ZERO
	var _tiles: Array = []      # [그림, x]
	var _strike_t := 0.0
	var _trail: Array = []      # mimic: 플레이어가 지나온 자리와 그림

	const MIMIC_LAG := 0.95     # 그림자가 따라오는 늦음 (초)
	const DROP_T := 0.22        # 떨어지는 데 걸리는 시간

	func _ready() -> void:
		add_to_group("boss_hazards")
		z_index = 3
		_origin = position
		var id: String = drop if drop != "" else rest
		if id != "":
			for i in range(3 if mode == "beam" else 2 if mode == "press" else drop_n):
				var sp: AnimatedSprite2D = RoomFx.fx_make(id, mode == "press" and i == 1, drop_mul if drop != "" else rest_mul)
				if sp == null:
					continue
				add_child(sp)
				sp.play()
				sp.visible = false
				_parts.append(sp)
		if ghost.size() > 0:
			var g := Sprite2D.new()
			g.texture = ghost[0] if ghost[0] is Texture2D else load(String(ghost[0]))
			g.hframes = int(ghost[1])
			g.vframes = int(ghost[2])
			g.frame = int(ghost[3])
			g.scale = Vector2.ONE * float(ghost[5])
			g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			g.position.y = -float(ghost[6]) if float(ghost[6]) > 0.0 else -(134.0 * 0.25 if g.texture.get_height() == 768 else 38.0) * float(ghost[5])
			if ghost.size() > 8:
				g.offset.y = float(ghost[8])   # 위로 더 높은 칸
			g.flip_h = vel.x < 0.0
			g.modulate = ghost[7]
			g.modulate.a = 0.0
			add_child(g)
			_parts.append(g)
		_ang = ang
		if tile != "":
			var sp0: Array = _span()
			var tx: float = float(sp0[0]) + tile_gap * 0.5
			while tx < float(sp0[1]):
				var tl: AnimatedSprite2D = RoomFx.fx_make(tile, _tiles.size() % 2 == 1, tile_mul)
				if tl == null:
					break
				add_child(tl)
				tl.play()
				tl.frame = (_tiles.size() * 5) % maxi(tl.sprite_frames.get_frame_count(&"default"), 1)
				tl.visible = false
				_tiles.append([tl, tx])
				tx += tile_gap
		if mode == "mimic":
			var mg := Sprite2D.new()
			mg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mg.visible = false
			add_child(mg)
			_parts.append(mg)
		if sigil:
			var sg: AnimatedSprite2D = RoomFx.fx_make("boss_sigil", false, 0.7)
			if sg != null:
				sg.self_modulate = tint.lightened(0.2)
				sg.speed_scale = clampf(1.2 / maxf(warn, 0.1), 0.3, 4.0)
				add_child(sg)
				sg.play()

	func _physics_process(delta: float) -> void:
		t += delta
		if boss == null or not is_instance_valid(boss):
			queue_free()
			return
		if track > 0.0 and t < warn * track and boss._player != null and is_instance_valid(boss._player):
			position.x = move_toward(position.x, clampf(boss._player.global_position.x, 50.0, boss._room_width() - 50.0), 560.0 * delta)
			position.y = boss._ground_under(position.x)
		if fx != "" and not _fx_on and t >= warn - fx_lead:
			_fx_on = true
			_play_fx()
		_move(delta)
		if t >= warn and t <= warn + live:
			if not _landed:
				_landed = true
				if snd != "":
					RoomFx.sfx(snd, 0.75, -3.0)
				if land_fx != "":
					RoomFx.fx_spawn_at(get_parent(), land_fx, global_position, false, land_mul)
				if attach_fx != "":
					var af: AnimatedSprite2D = RoomFx.fx_make(attach_fx, vel.x < 0.0, attach_mul)
					if af != null:
						add_child(af)
						af.play()
				if release and boss.has_method("_throw"):
					_release_later()
				if souls:
					_souls_later()
				if burst_fx != "":
					_burst_row()
			if damage > 0:
				_check(delta)
		if t >= warn + live + stay:
			queue_free()
			return
		queue_redraw()

	func _release_later() -> void:
		await get_tree().create_timer(0.5, false).timeout
		if is_instance_valid(self) and is_instance_valid(boss) and boss.state != "dead":
			boss._throw(global_position + Vector2(0.0, -60.0), Vector2(0.0, -160.0), 9, 11.0, "boss_skull", 0.4, {"homing": 1.3, "slow_home": 200.0, "life": 2.8, "pass_wall": true})

	# 묘비: 금이 간 뒤 양옆으로 원혼이 바닥을 스치며 튀어나온다 (뛰어넘는다)
	func _souls_later() -> void:
		await get_tree().create_timer(0.85, false).timeout
		if not is_instance_valid(self) or not is_instance_valid(boss) or boss.state in ["dead", "rage"]:
			return
		RoomFx.sfx("wall_break", 1.1, -5.0)
		RoomFx.fx_spawn_at(get_parent(), "crusher_dust", global_position, false, 0.4)
		for sd in [-1.0, 1.0]:
			boss._throw(global_position + Vector2(sd * 24.0, -22.0), Vector2(sd * 290.0, 0.0), 10, 11.0, "boss_skull", 0.42, {"life": 1.1})

	# 맞는 바닥의 좌우 끝 (이 노드 기준). zone 은 방 전체
	func _span() -> Array:
		if mode == "zone":
			return [-position.x, boss._room_width() - position.x]
		return [box.position.x, box.end.x]

	func _half_now() -> float:
		if half_from <= 0.0:
			return half
		return lerpf(half_from, half, clampf((t - warn) / 1.2, 0.0, 1.0))

	func _burst_row() -> void:
		var sp: Array = _span()
		var x: float = float(sp[0]) + burst_gap * 0.5
		while x < float(sp[1]):
			if mode != "zone" or absf(x) > half + 20.0:
				var b: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), burst_fx, global_position + Vector2(x, 0.0), int(x / burst_gap) % 2 == 0, burst_mul)
				if b != null and burst_fx == "boss_pillar":
					b.self_modulate = tint.lightened(0.25)
			x += burst_gap

	func _play_fx() -> void:
		var sheet: Array = RoomFx.FX_SHEETS.get(fx, [])
		if sheet.is_empty():
			return
		var at: Vector2 = fx_at + Vector2(0.0, -fx_up)
		if bool(sheet[5]):
			# 되풀이 시트는 몸에 붙여 두고 끝나면 함께 사라진다
			_fx_node = RoomFx.fx_make(fx, fx_flip, fx_mul)
			if _fx_node != null:
				_fx_node.position = at
				add_child(_fx_node)
				_fx_node.play()
			return
		var sp: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), fx, global_position + at, fx_flip, fx_mul)
		if sp != null:
			sp.frame = clampi(int((fx_lead - (warn - t)) * float(sheet[4])), 0, int(sheet[3]) - 1)
			if mode == "line":
				sp.rotation = _ang
			if fx_cut:
				var tw: Tween = sp.create_tween()
				tw.tween_interval(maxf(warn - t, 0.0) + live - 0.05)
				tw.tween_property(sp, "modulate:a", 0.0, 0.14)

	# 그림과 판정이 움직이는 방식
	func _move(delta: float) -> void:
		var k: float = clampf((t - warn) / maxf(live, 0.01), 0.0, 1.0)
		match mode:
			"swing":   # 시계추: 한쪽 끝에서 떨다가 갔다가 돌아온다
				_ang = -dir * deg_to_rad(62.0) * cos(k * TAU)
				if t < warn:
					_ang += sin(t * 40.0) * 0.012
				_place(0, _bob(), -_ang)
			"hand":   # 시곗바늘: 12시에서 3시(9시)를 지나 바닥까지
				global_position = boss.global_position
				_ang = -PI * 0.5 + dir * (0.0 if t < warn else k * k * 1.68)
				_place(0, Vector2.ZERO, _ang)
			"tether":   # 철구: 나갔다가 끌려온다
				var out: float = sin(clampf(k * 1.15, 0.0, 1.0) * PI)
				position = _origin + Vector2(dir * reach * out, 0.0)
				_place(0, Vector2(0.0, -22.0), position.x * 0.03)
			"orbit":
				global_position = boss.global_position
				_ang = -PI * 0.5 + dir * t * 7.0
				_place(0, _bob(), _ang * 1.5)
				if not _parts.is_empty():
					_parts[0].z_index = 4 if sin(_ang) > 0.0 else -4
			"beam":
				for i in range(_parts.size()):
					var sp = _parts[i]
					sp.visible = t >= warn
					sp.position = Vector2((box.position.x if dir_lane() > 0.0 else box.end.x) + dir_lane() * float(i) * box.size.x / 3.0, 0.0)
					sp.scale = Vector2(dir_lane() * box.size.x / 3.0 / 172.0, 1.5)
					sp.offset = Vector2(-14.0, -50.0)
			"gaze":
				if t < warn * 0.62:   # 마지막 순간에는 눈길을 멈춘다: 그때 움직이면 피한다
					var pl = boss._player
					if pl != null and is_instance_valid(pl):
						_ang = (pl.global_position - global_position).angle()
				_place(0, Vector2(0.0, 56.0), 0.0)
				if t >= warn and _fx_node == null:
					_fx_node = RoomFx.fx_make("gaze_beam", false, 1.0)
					if _fx_node != null:
						_fx_node.offset = Vector2(-14.0, -50.0)
						_fx_node.scale = Vector2(4.6, 1.1)
						_fx_node.rotation = _ang
						add_child(_fx_node)
						_fx_node.play()
			"bell":
				_place(0, Vector2.ZERO, sin(t * 16.0) * 0.45 * (1.0 - k))
			"flood", "ring", "line":
				pass
			"zone":
				if vel != Vector2.ZERO and t >= warn:
					position += vel * delta
					var rw: float = boss._room_width()
					if (position.x < 170.0 and vel.x < 0.0) or (position.x > rw - 170.0 and vel.x > 0.0):
						vel.x = -vel.x
					for e in _tiles:
						e[1] = float(e[1]) - vel.x * delta   # 불길은 방에 붙어 있고 띠만 움직인다
				if strike > 0.0 and t >= warn - 0.1 and t < warn + live:
					_strike_t -= delta
					if _strike_t <= 0.0:
						_strike_t = strike
						_strike_outside()
				if not _parts.is_empty():
					_parts[0].visible = true
					_parts[0].position = Vector2.ZERO
			"spiral":   # 낫: 처음 자리 둘레를 돌며 바깥으로 퍼진다. 바닥 아래로는 내려가지 않는다
				_ang = ang + dir * t * 4.6
				_place(0, _bob(), t * 12.0)
			"press":    # 책: 양옆에 서 있다가 마지막 순간에 덮인다
				var q: float = clampf((t - warn + 0.12) / 0.12, 0.0, 1.0)
				var gap2: float = lerpf(box.size.x * 0.5 + 14.0 + sin(t * 30.0) * 1.5, 15.0, q * q)
				for i in range(_parts.size()):
					_place(i, Vector2(-gap2 if i == 0 else gap2, -66.0 * 2.0 * drop_mul), 0.0)
					if t > warn + live:
						_parts[i].modulate.a = clampf((warn + live + stay - t) / 0.25, 0.0, 1.0)
			"rise":     # 묘비: 땅에서 솟는다
				if not _parts.is_empty():
					var up: float = clampf((t - warn + 0.1) / 0.16, 0.0, 1.0)
					_parts[0].visible = up > 0.0
					_parts[0].scale = Vector2(2.0, 2.0 * maxf(up, 0.05)) * drop_mul
					_parts[0].position = Vector2(sin(t * 60.0) * 1.5 if t > warn + 0.5 else 0.0, -drop_up * up)
					if t > warn + live:
						_parts[0].modulate.a = clampf((warn + live + stay - t) / 0.25, 0.0, 1.0)
			"pull":     # 소용돌이: 물속에 있으면 끌려간다
				var wr: Rect2 = boss._water_rect()
				_place(0, Vector2(0.0, 0.0), 0.0)
				if t > warn + live - 0.3 and not _parts.is_empty():
					_parts[0].modulate.a = clampf((warn + live - t) / 0.3, 0.0, 1.0)
				if t >= warn * 0.6:
					for pl in get_tree().get_nodes_in_group("players"):
						var off: float = global_position.x - pl.global_position.x
						if absf(off) > 14.0 and absf(off) < reach and wr.has_point(pl.global_position + Vector2(0.0, 10.0)) and not pl.dodges_shots():
							pl.move_and_collide(Vector2(signf(off) * 80.0 * delta, 0.0))
			"mimic":
				_mimic_step()
			_:
				if vel != Vector2.ZERO and t >= warn:
					position += vel * delta
				_move_parts(delta)

	func _strike_outside() -> void:
		var rw: float = boss._room_width()
		for i in range(2):
			var x: float = randf_range(40.0, rw - 40.0)
			if absf(x - position.x) < half + 50.0:
				x = position.x + (half + 60.0 + randf() * 90.0) * (1.0 if randf() < 0.5 else -1.0)
			if x < 30.0 or x > rw - 30.0:
				continue
			var b: AnimatedSprite2D = RoomFx.fx_spawn_at(get_parent(), "storm_strike", Vector2(x, position.y), randf() < 0.5, 0.75)
			if b != null:
				b.frame = 20
		RoomFx.sfx("magic", randf_range(0.5, 0.8), -9.0)

	# 그림자 분신: 플레이어의 자리와 그림을 적어 두었다가 MIMIC_LAG 초 뒤에 그대로 따라 한다
	func _mimic_step() -> void:
		var pl = boss._player
		if pl != null and is_instance_valid(pl):
			var e: Dictionary = {"t": t, "p": pl.global_position}
			if pl._spr != null and pl._spr.texture != null:
				e["s"] = [pl._spr.texture, pl._spr.hframes, pl._spr.vframes, pl._spr.frame, pl._spr.flip_h, pl._spr.offset, pl._spr.scale, pl._spr.position]
			_trail.append(e)
		while _trail.size() > 1 and float(_trail[1]["t"]) <= t - MIMIC_LAG:
			_trail.pop_front()
		if _trail.is_empty() or float(_trail[0]["t"]) > t - MIMIC_LAG + 0.05:
			return
		global_position = _trail[0]["p"]
		var mg: Sprite2D = _parts[0]
		if _trail[0].has("s"):
			var d: Array = _trail[0]["s"]
			mg.hframes = 1
			mg.vframes = 1
			mg.texture = d[0]
			mg.hframes = int(d[1])
			mg.vframes = int(d[2])
			mg.frame = mini(int(d[3]), mg.hframes * mg.vframes - 1)
			mg.flip_h = bool(d[4])
			mg.offset = d[5]
			mg.scale = d[6]
			mg.position = d[7]
			mg.visible = true
		var a: float = clampf((t - MIMIC_LAG) / 0.4, 0.0, 1.0) * clampf((warn + live - t) / 0.4, 0.0, 1.0)
		mg.modulate = Color(0.55, 0.08, 0.38, a * (0.9 if t >= warn else 0.5))

	func dir_lane() -> float:
		return lane if lane != 0.0 else 1.0

	func _bob() -> Vector2:
		if mode == "spiral":
			var sr: float = lerpf(64.0, reach, clampf((t - warn) / maxf(live, 0.01), 0.0, 1.0))
			return Vector2(cos(_ang) * sr, minf(sin(_ang) * sr * 0.8, box.size.y))
		if mode == "orbit":
			return Vector2(cos(_ang) * reach, sin(_ang) * 26.0 + 10.0)
		return Vector2(sin(_ang) * reach, cos(_ang) * reach - reach - 24.0)   # 가장 낮을 때 바닥에서 24px 위

	func _place(i: int, at: Vector2, rot: float) -> void:
		if i < _parts.size():
			_parts[i].visible = true
			_parts[i].position = at
			_parts[i].rotation = rot
			if t < warn:
				_parts[i].modulate.a = clampf(t / maxf(warn * 0.5, 0.01), 0.0, 1.0)

	# 떨어지는 물건, 놓인 물건, 분신
	func _move_parts(_delta: float) -> void:
		for i in range(_parts.size()):
			var sp = _parts[i]
			if sp is Sprite2D:
				var a: float = float(ghost[7].a)
				sp.modulate.a = a * clampf(t / maxf(warn, 0.01), 0.0, 1.0) * (1.0 if t < warn + live * 0.7 else clampf((warn + live - t) / (live * 0.3), 0.0, 1.0))
				var fr: int = int(ghost[3])
				if t >= warn:
					fr = int(ghost[4]) if vel != Vector2.ZERO else int(ghost[3])
				sp.frame = fr
				continue
			sp.visible = true
			if drop != "":
				var gap: float = (float(i) - float(drop_n - 1) * 0.5) * 15.0
				var lag: float = float(i % 2) * 0.05
				var q: float = clampf((t - (warn - DROP_T) - lag) / DROP_T, 0.0, 1.0)
				sp.position = Vector2(gap, -drop_up - drop_from * (1.0 - q * q))
				if q <= 0.0:
					sp.position.x += sin(t * 46.0 + float(i)) * 1.5
				sp.rotation = drop_rot
				var a2: float = clampf(t / maxf(warn * 0.6, 0.01), 0.0, 1.0)
				if t > warn + live:
					a2 = clampf((warn + live + stay - t) / 0.25, 0.0, 1.0)
				sp.modulate.a = a2
			else:
				# 던져져 날아와 바닥에 놓인다
				var r: float = clampf(t / 0.4, 0.0, 1.0)
				var from: Vector2 = rest_from - global_position
				sp.position = from.lerp(Vector2(0.0, -20.0), r) + Vector2(0.0, -90.0 * sin(r * PI))
				var hot: float = clampf(1.0 - (warn - t) / 0.6, 0.0, 1.0)
				sp.modulate = Color(1, 1, 1).lerp(Color(2.2, 0.8, 0.6), hot * (0.5 + 0.5 * sin(t * 40.0)))
				sp.visible = t < warn

	func _touches(pr: Rect2) -> bool:
		match mode:
			"swing", "orbit":
				return Rect2(global_position + _bob() + box.position, box.size).intersects(pr)
			"spiral":
				return Rect2(global_position + _bob() - Vector2(24.0, 24.0), Vector2(48.0, 48.0)).intersects(pr)
			"zone":
				return absf(pr.get_center().x - global_position.x) > _half_now() and pr.end.y > global_position.y - 260.0
			"line":
				var la: Vector2 = global_position
				var ld: Vector2 = Vector2.from_angle(_ang)
				var ln: int = int(reach / 14.0)
				for i in range(ln + 1):
					if pr.grow(4.0).has_point(la + ld * 14.0 * float(i)):
						return true
				return false
			"hand":
				for i in range(2, 9):
					if pr.grow(5.0).has_point(global_position + Vector2.from_angle(_ang) * reach * float(i) / 8.0):
						return true
				return false
			"gaze":
				var a: Vector2 = global_position
				var b: Vector2 = a + Vector2.from_angle(_ang) * 760.0
				for i in range(0, 48):
					if pr.grow(7.0).has_point(a.lerp(b, float(i) / 47.0)):
						return true
				return false
			"ring":
				var r: float = _ring_r()
				var dx: float = absf(pr.get_center().x - global_position.x)
				return absf(dx - r) < 22.0 and pr.end.y > global_position.y - 24.0
			"flood":
				var front: float = _flood_front()
				var hx: float = pr.get_center().x
				return (hx <= front if dir > 0.0 else hx >= front) and pr.end.y > global_position.y + _flood_y()
		return Rect2(global_position + box.position, box.size).intersects(pr)

	func _ring_r() -> float:
		return 30.0 + reach * clampf((t - warn) / maxf(live, 0.01), 0.0, 1.0)

	# 물낯 높이 (이 노드 기준): 가득 찼다가 빠진다
	func _flood_y() -> float:
		var after: float = clampf((t - warn - FLOOD_SWEEP - FLOOD_HOLD) / 0.6, 0.0, 1.0)
		return lerpf(box.position.y, 0.0, after * after)

	func _flood_front() -> float:
		var q: float = clampf((t - warn) / FLOOD_SWEEP, 0.0, 1.0)
		var w: float = box.size.x
		return lerpf(-60.0, w + 60.0, q) if dir > 0.0 else lerpf(w + 60.0, -60.0, q)

	func _check(delta: float) -> void:
		for k in _hit.keys():
			_hit[k] = float(_hit[k]) - delta
		for pl in get_tree().get_nodes_in_group("players"):
			var pid: int = pl.get_instance_id()
			if float(_hit.get(pid, 0.0)) > 0.0 or not _touches(pl.hurt_rect()):
				continue
			if strict and pl.invincible > 0.0:
				continue
			_hit[pid] = repeat if repeat > 0.0 else 99.0
			var kx: float = signf(vel.x) if vel.x != 0.0 else signf(pl.global_position.x - global_position.x)
			if mode in ["flood", "hand", "tether"]:
				kx = dir
			if kx == 0.0:
				kx = 1.0
			pl.take_damage(damage, Vector2(kx * 280.0, -300.0), magic, status, status_time)

	# 바닥에 깔린 불길: 맞는 동안만, 띠 안쪽은 끈다
	func _show_tiles() -> void:
		var on: float = clampf((t - warn + 0.08) / 0.12, 0.0, 1.0) * clampf((warn + live + stay - t) / 0.25, 0.0, 1.0)
		for e in _tiles:
			var x: float = float(e[1])
			e[0].visible = on > 0.0 and (mode != "zone" or absf(x) > _half_now() + 8.0)
			e[0].position = Vector2(x, 0.0)
			e[0].modulate.a = on

	func _draw() -> void:
		var pulse: float = 0.62 + 0.2 * sin(t * 18.0)
		var col := Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, pulse * clampf(t / 0.12, 0.0, 1.0))
		if not _tiles.is_empty():
			_show_tiles()
		match mode:
			"zone":
				if t >= warn + live:
					return
				var sp: Array = _span()
				var hw: float = half if t < warn else _half_now()
				var x0: float = float(sp[0])
				var x1: float = float(sp[1])
				if t < warn or tile == "":
					Warn.warn_floor(self, x0, maxf(-hw, x0), 0.0, t, col)
					Warn.warn_floor(self, minf(hw, x1), x1, 0.0, t, col)
				# 맞는 쪽은 붉게, 안전한 띠는 가장자리를 밝게
				var da: float = (0.05 + 0.07 * clampf(t / warn, 0.0, 1.0)) if t < warn else 0.10
				for i in range(4):
					var hh: float = 260.0 * float(4 - i) / 4.0
					for r in [[x0, -hw], [hw, x1]]:
						var ra: float = clampf(float(r[0]), x0, x1)
						var rb: float = clampf(float(r[1]), x0, x1)
						if rb > ra:
							draw_rect(Rect2(ra, -hh, rb - ra, hh), Color(tint.r, tint.g, tint.b, da))
				var sc := Color(safe_col.r, safe_col.g, safe_col.b, 0.75 + 0.2 * sin(t * 10.0))
				Warn.warn_floor(self, clampf(-hw, x0, x1), clampf(hw, x0, x1), 0.0, t, sc)
				for e in [-hw, hw]:
					if e > x0 + 4.0 and e < x1 - 4.0:
						for k in range(22):
							var y: float = -float(k) * 12.0 - fposmod(t * 30.0, 12.0)
							draw_rect(Rect2(roundf(e) - 1.0, roundf(y), 2.0, 6.0), Color(sc.r, sc.g, sc.b, sc.a * (1.0 - float(k) / 22.0)))
				return
			"line":
				var ld: Vector2 = Vector2.from_angle(_ang)
				if t < warn:
					var k2: float = clampf(t / warn, 0.0, 1.0)
					for i in range(int(reach / 12.0)):
						if (i + int(t * 16.0)) % 3 == 0 and k2 < 0.7:
							continue
						var q: Vector2 = (ld * 12.0 * float(i)).round()
						var hs: float = 1.0 if k2 < 0.7 else 2.0
						draw_rect(Rect2(q - Vector2(hs, hs) * 2.0, Vector2(hs, hs) * 4.0), Color(col.r, col.g, col.b, col.a * 0.35))
						draw_rect(Rect2(q - Vector2(hs, hs), Vector2(hs, hs) * 2.0), col)
				elif chain and t < warn + live + stay:
					var shk: Vector2 = ld.orthogonal() * sin(t * 90.0) * 3.0 * clampf(1.0 - (t - warn) / 0.25, 0.0, 1.0)
					if t < warn + live:   # 어두운 방에서도 맞는 줄이 보이게 붉은 빛을 깐다
						draw_line(shk, ld * reach + shk, Color(WARN_RED.r, WARN_RED.g, WARN_RED.b, 0.22 + 0.08 * sin(t * 24.0)), 16.0)
						draw_line(shk, ld * reach + shk, Color(1.0, 0.6, 0.45, 0.35), 8.0)
					Warn.draw_chain(self, shk, ld * reach + shk)
				return
			"spiral", "mimic":
				return
			"pull":
				var deep: float = boss._water_rect().size.y
				for sd in [-1.0, 1.0]:
					for i in range(3):
						Warn.warn_lane(self, Rect2(0.0 if sd > 0.0 else -reach, -deep * (float(i) + 0.5) / 3.0 - 12.0, reach, 24.0), -sd, t, Color(0.5, 0.9, 1.0, col.a * 0.5))
				if t < warn:
					Warn.warn_floor(self, box.position.x, box.end.x, 0.0, t, col)
				return
			"swing":
				if t < warn:
					Warn.warn_floor(self, -reach * 0.55, reach * 0.55, 0.0, t, col)
				# 쇠막대: 도트 마디를 이어 그린다
				var top := Vector2(0.0, -reach - 24.0)
				var bob: Vector2 = _bob()
				for i in range(26):
					var q: Vector2 = top.lerp(bob, float(i) / 30.0)
					draw_rect(Rect2((q - Vector2(3.0, 5.0)).round(), Vector2(6.0, 10.0)), Color(0.29, 0.16, 0.05))
					draw_rect(Rect2((q - Vector2(2.0, 5.0)).round(), Vector2(2.0, 10.0)), Color(0.95, 0.72, 0.3))
				return
			"tether", "orbit":
				var a: Vector2 = boss.global_position - global_position + Vector2(0.0, 0.0 if mode == "orbit" else -6.0)
				var b: Vector2 = _bob() if mode == "orbit" else Vector2(0.0, -22.0)
				Warn.draw_chain(self, a, b)
				return
			"hand":
				if t < warn:
					var gy: float = boss.body_size.y * 0.5
					Warn.warn_floor(self, minf(0.0, dir * reach), maxf(0.0, dir * reach), gy, t, col)
				return
			"beam":
				if t < warn:
					Warn.warn_lane(self, Rect2(box.position.x, -12.0, box.size.x, 24.0), dir_lane(), t, col)
				return
			"gaze":
				if t < warn:
					# 눈길: 멈추면 굵어진다
					var locked: bool = t >= warn * 0.62
					var n := Vector2.from_angle(_ang)
					for i in range(4, 60):
						if (i + int(t * 20.0)) % 3 != 0 or locked:
							var q2: Vector2 = (n * float(i) * 12.0).round()
							draw_rect(Rect2(q2 - Vector2(2.0, 2.0), Vector2(4.0, 4.0) if locked else Vector2(2.0, 2.0)), Color(1.0, 0.45, 0.7, 0.9 if locked else 0.55))
				return
			"ring":
				var r: float = _ring_r()
				var fade: float = clampf((warn + live - t) / 0.3, 0.0, 1.0)
				for i in range(64):
					var an: float = TAU * float(i) / 64.0
					var pt: Vector2 = Vector2(cos(an) * r, sin(an) * 13.0 - 4.0).round()
					draw_rect(Rect2(pt - Vector2(4.0, 2.0), Vector2(8.0, 4.0)), Color(tint.r, tint.g, tint.b, 0.8 * fade))
				for sd in [-1.0, 1.0]:
					Warn.warn_floor(self, sd * r - 20.0, sd * r + 20.0, 0.0, t, Color(tint.r, tint.g, tint.b, fade))
				return
			"flood":
				_draw_flood(col)
				return
			"bell":
				return
		if t >= warn or no_floor:
			if ring and t < warn:
				_draw_ring(col)
			return
		if lane != 0.0 and lane_len > 0.0:
			var y: float = -12.0 if lane_mid or fx != "" else -34.0
			Warn.warn_lane(self, Rect2(0.0 if lane > 0.0 else -lane_len, y, lane_len, 24.0), lane, t, col)
			return
		if ring:
			_draw_ring(col)
		Warn.warn_shaft(self, Rect2(box.position.x, box.position.y, box.size.x, box.size.y - maxf(box.end.y, 0.0)), t, Color(col.r, col.g, col.b, col.a * (0.75 if damage == 0 else 1.0)))

	# 번개 마디: 점점 조여드는 점 고리
	func _draw_ring(col: Color) -> void:
		var c: Vector2 = box.get_center()
		var r: float = lerpf(64.0, 32.0, clampf(t / warn, 0.0, 1.0))
		for i in range(20):
			var p: Vector2 = (c + Vector2.from_angle(TAU * float(i) / 20.0 + t * 2.0) * r).round()
			draw_rect(Rect2(p - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(0.75, 0.9, 1.0, col.a))

	# 해일: 덮일 높이에 물빛 선과 위로 흐르는 표시, 그다음 물마루가 방을 쓸고 지나간 뒤 물이 빠진다
	func _draw_flood(col: Color) -> void:
		var w: float = box.size.x
		var top: float = box.position.y
		if t < warn:
			var k: float = clampf(t / warn, 0.0, 1.0)
			Warn.warn_floor(self, 0.0, w, top, t, Color(0.45, 0.85, 1.0, 0.55 + 0.35 * sin(t * (8.0 + 14.0 * k))))
			draw_rect(Rect2(0.0, top, w, -top), Color(0.2, 0.55, 0.9, 0.05 + 0.10 * k))
			# 물이 끓어오르며 조금씩 차오른다
			var rise: float = 26.0 * k * k
			_water_body(0.0, w, -rise, 0.45)
			_draw_flood_deep(col, k)
			return
		var front: float = _flood_front()
		var left: float = 0.0 if dir > 0.0 else front
		var right: float = front if dir > 0.0 else w
		var y: float = _flood_y()
		if right > left:
			_water_body(clampf(left, 0.0, w), clampf(right, 0.0, w), y, 0.62)
		_draw_flood_deep(col, 1.0)
		var fr: SpriteFrames = RoomFx.fx_frames("tide_wave")
		if fr != null and front > -50.0 and front < w + 50.0:
			var ft: Texture2D = fr.get_frame_texture(&"default", int(t * 15.0) % fr.get_frame_count(&"default"))
			draw_set_transform(Vector2(front - dir * 40.0, 0.0), 0.0, Vector2(dir * 3.4, 3.4))
			draw_texture(ft, Vector2(-72.0, -58.0))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 해일은 물속도 휩쓴다: 예고 동안 물 전체가 물들며 물살 방향이 흐르고, 물마루와 함께 거센 물살이 바닥까지 지나간다
	func _draw_flood_deep(col: Color, k: float) -> void:
		var wr: Rect2 = boss._water_rect()
		if wr.size.x <= 0.0:
			return
		var x0: float = wr.position.x - global_position.x
		var x1: float = wr.end.x - global_position.x
		var deep: float = wr.size.y
		if t < warn:
			draw_rect(Rect2(x0, 0.0, x1 - x0, deep), Color(1.0, 0.32, 0.26, (0.05 + 0.13 * k) * (0.75 + 0.25 * sin(t * (8.0 + 14.0 * k)))))
			for i in range(4):
				Warn.warn_lane(self, Rect2(x0, deep * (float(i) + 0.5) / 4.0 - 12.0, x1 - x0, 24.0), dir, t + float(i) * 0.2, Color(col.r, col.g, col.b, col.a * (0.35 + 0.4 * k)))
			Warn.warn_floor(self, x0, x1, deep, t, col)
			return
		var front: float = _flood_front()
		var gone: float = clampf((t - warn - FLOOD_SWEEP - FLOOD_HOLD) / 0.6, 0.0, 1.0)   # 물이 빠지면 물살도 잦아든다
		var a: float = x0 if dir > 0.0 else clampf(front, x0, x1)
		var b: float = clampf(front, x0, x1) if dir > 0.0 else x1
		if b <= a:
			return
		draw_rect(Rect2(a, 0.0, b - a, deep), Color(0.35, 0.75, 0.95, 0.30 * (1.0 - gone)))
		# 물살 줄기와 거품: 4px 도트가 물결 방향으로 빠르게 흐른다
		var span: float = x1 - x0
		for i in range(64):
			var sp: float = 620.0 + float(i * 53 % 7) * 70.0
			var sx: float = x0 + fposmod(float(i * 197) + dir * t * sp, span)
			var sl: float = 24.0 + float(i * 31 % 5) * 14.0
			if sx < a or sx + sl > b:
				continue
			var sy: float = roundf((8.0 + fposmod(float(i) * 73.0, deep - 16.0) + sin(t * 9.0 + float(i)) * 6.0) / 2.0) * 2.0
			var sc := Color(0.85, 0.97, 1.0, 0.75 * (1.0 - gone)) if i % 3 == 0 else Color(0.45, 0.82, 0.98, 0.6 * (1.0 - gone))
			draw_rect(Rect2(roundf(sx / 2.0) * 2.0, sy, sl, 2.0 if i % 3 else 4.0), sc)
		# 앞머리: 수면에서 바닥까지 닿는 거품 벽 (pixelfx water/undertow). 물 칸 밖(둑)으로는 잘라 그린다
		var fr: SpriteFrames = RoomFx.fx_frames("undertow")
		if fr == null:
			return
		var ft: Texture2D = fr.get_frame_texture(&"default", int(t * 15.0) % fr.get_frame_count(&"default"))
		var pv := Vector2(float(RoomFx.FX_SHEETS["undertow"][6]), float(RoomFx.FX_SHEETS["undertow"][7]))
		var m := Vector2(2.0, deep / 158.0)
		var tw: float = float(ft.get_width())
		# 그림 안에서 물 칸에 드는 가로 범위
		var u0: float = clampf(((x0 - front) if dir > 0.0 else (front - x1)) / m.x + pv.x, 0.0, tw)
		var u1: float = clampf(((x1 - front) if dir > 0.0 else (front - x0)) / m.x + pv.x, 0.0, tw)
		if u1 - u0 < 1.0:
			return
		var src := Rect2(u0, pv.y, u1 - u0, minf(158.0, float(ft.get_height()) - pv.y))
		draw_set_transform(Vector2(front, 0.0), 0.0, Vector2(dir * m.x, m.y))
		draw_texture_rect_region(ft, Rect2(src.position - pv, src.size), src)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _water_body(x0: float, x1: float, y: float, alpha: float) -> void:
		if y >= 0.0:
			return
		draw_rect(Rect2(x0, y + 6.0, x1 - x0, -y - 6.0), Color(0.06, 0.24, 0.46, alpha))
		draw_rect(Rect2(x0, y + 6.0, x1 - x0, minf(26.0, -y - 6.0)), Color(0.12, 0.42, 0.7, alpha * 0.7))
		var x: float = x0
		while x < x1:   # 4px 도트 물결과 거품
			var h: float = roundf((sin(x * 0.035 + t * 6.0) + sin(x * 0.09 - t * 4.0)) * 1.5) * 2.0
			draw_rect(Rect2(x, y + h, 4.0, 8.0 - h), Color(0.22, 0.62, 0.9, alpha + 0.2))
			draw_rect(Rect2(x, y + h, 4.0, 2.0), Color(0.85, 0.97, 1.0, alpha + 0.3))
			x += 4.0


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
var _echo_kind: String = ""      # 메아리: 이번에 흉내 낼 기술 (flames / gears / cyclone / hands / swords / books)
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
			var kinds: Array = ["flames", "gears", "cyclone", "hands", "swords", "books"]
			kinds.erase(_echo_kind)   # 같은 메아리를 두 번 연달아 쓰지 않는다
			_echo_kind = String(kinds[randi() % kinds.size()])
			_echo_hazards(_echo_kind, _windup_dur / maxf(tempo, 0.1))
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
		"books":    # 금서의 사서의 마도서
			_sig_start("bookorbit")


# 메아리 예고: 바닥을 타고 오는 쪽 (뼈 손과 검은 맞을 자리가 따로 깔린다)
func _draw_chaos_echo(col: Color) -> void:
	var fy: float = _floor_y() - global_position.y
	for sd in [-1.0, 1.0]:
		if _echo_kind in ["flames", "gears"] or (_echo_kind == "cyclone" and (phase >= 2 or sd == float(facing))):
			Warn.warn_floor(self, minf(0.0, sd * 420.0), maxf(0.0, sd * 420.0), fy, state_time, col)
			Warn.warn_lane(self, Rect2(minf(0.0, sd * 420.0), fy - 40.0, 420.0, 24.0), sd, state_time, col)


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
		Warn.warn_shaft(self, Rect2(lx - 34.0, fy - 150.0, 68.0, 150.0), state_time, col)


# ---------------------------------------------------------------- 도트 스프라이트
# assets/sprites/boss_<보스 id>.png 가 있으면 도형 대신 그린다 (tools/make_sprites.py 로 생성)
# 그림을 고를 때의 상태: 밀쳐 내기는 포효 그림을 쓴다 (_stage 0 모으기, 1 터뜨리기)
func _look_state() -> String:
	return "rage" if skill == "shove" and state in ["windup", "active", "recover"] else state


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
	"warden": {"chain": 3, "ng_chainprison": 3, "ironball": 3, "cagefall": 3, "ballspin": 4, "macecombo": 4, "shackles": 4, "chainnet": 3},
	# 망자의 묘지기 (tools/gravekeeper_rig.py): 2 내려치기 · 3 영혼 등불 들기 · 4 퍼 올려 던지기
	"gravekeeper": {"gravehands": 3, "ribs": 3, "summon": 3, "ng_gravefield": 3, "bonerain": 4, "miasma": 4, "skullroll": 4, "tombs": 3},
	"librarian": {"bookorbit": 3, "runeseal": 3, "summon": 3, "ng_tomestorm": 3, "frostverse": 4, "pagestorm": 4, "teleport": 5, "bookpress": 3, "pagecage": 4},
}
var _rig := false


# 예고는 8장을 예고 시간에 맞춰 넘기고, 때리는 순간 빠르게 8→12, 쉬는 동안 13~15를 거쳐 선 자세로 돌아온다
func _rig_frame() -> int:
	var row: int = int((RIG_ROW.get(boss_id, {}) as Dictionary).get(skill, 2))
	match _look_state():
		"windup":
			var u: float = clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 0.999)
			return row * RIG_COLS + mini(int(u * 10.0), 7)
		"active":
			if skill == "teleport":
				return 5 * RIG_COLS + 7
			if skill == "macecombo":
				return (2 if _stage == 1 else 4) * RIG_COLS + _rig_swing(fmod(state_time, 0.55) - (0.1 if _stage == 1 else 0.0))   # 올려 치기, 이어서 내려찍기
			if skill == "ballspin":
				return 4 * RIG_COLS + [6, 7, 8, 9, 10, 11, 12, 11, 9, 7][int(_anim * 20.0) % 10]   # 철구를 돌린다
			if skill == "chain" and _stage == 1:
				# 끌려온 상대에게: 들어 올렸다가 내려찍기 (판정은 0.35초부터)
				if state_time < 0.33:
					return 2 * RIG_COLS + mini(int(state_time / 0.33 * 8.0), 7)
				return 2 * RIG_COLS + _rig_swing(state_time - 0.33)
			return row * RIG_COLS + _rig_swing(state_time)
		"recover":
			if skill == "teleport":
				return 5 * RIG_COLS + maxi(7 - int(state_time / 0.035), 0)
			if skill == "macecombo":
				row = 2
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


# ---------------------------------------------------------------- 문지기 기사 시트 (tools/knight_rig.py, 256x288칸 16열 11행)
# 0 서기 · 1 걷기 · 2 내려찍기 · 3 돌진 · 4 가로 베기 · 5 방패 들기 8 + 포효 8 · 6 검 꽂기 · 7 올려 베기 (예고 8 + 타격 8)
# 8 거두기: 내려찍기 + 돌진 · 9 거두기: 가로 베기 + 검 꽂기 · 10 거두기: 올려 베기
const KNIGHT_ROWS := 11
const KNIGHT_TALL := 288
const KNIGHT_ROW := {"smash": 2, "charge": 3, "counter": 5, "gatefall": 6, "wave": 7, "frenzy": 4, "ng_blades": 4, "shieldpush": 5, "keyturn": 6}
const KNIGHT_FRENZY := [4, 7, 2]        # 연속 베기: 가로 베기 → 올려 베기 → 내려찍기
const KNIGHT_BLADES := [4, 7, 4]        # 2회차 검기 3연발: 낮게 - 높게 - 낮게
const KNIGHT_BACK := {2: 128, 3: 136, 4: 144, 6: 152, 7: 160}   # 타격 줄 → 거두기 8장의 첫 칸
const KNIGHT_HIT := 0.035               # 타격 한 장의 시간 (보스 시간)
var _knight_rig := false


# 칼이 지나간 길에 맞춘 궤적 (시트 기준점은 몸 가운데)
func _knight_fx(kind: String) -> void:
	if not _knight_rig:
		return
	var f := float(facing)
	var id := "arc_v_steel"
	var at := Vector2(f * 34.0, 4.0)
	var mul := 0.64
	match kind:
		"up":
			id = "arc_up_steel"
			at = Vector2(f * 38.0, -4.0)
		"charge":
			id = "thrust_blood"
			at = Vector2(f * 20.0, 17.0)
			mul = 0.8
			RoomFx.fx_spawn_at(get_parent(), "dust_kick", global_position + Vector2(-f * 14.0, body_size.y / 2.0), facing < 0, 0.8)   # 박차고 나간 자리
		"plant":
			RoomFx.fx_spawn_at(get_parent(), "crusher_dust", global_position + Vector2(f * 38.0, body_size.y / 2.0), facing < 0, 0.35)
			RoomFx.sfx("parry", 0.55, -3.0)
			return
	var spr: AnimatedSprite2D = RoomFx.fx_make(id, facing < 0, mul)
	if spr == null:
		return
	spr.z_index = 5
	spr.position = at
	add_child(spr)
	spr.play()


func _knight_swing(row: int, t: float) -> int:
	return row * RIG_COLS + 8 + clampi(int(t / KNIGHT_HIT), 0, 7)


# 이어 베기: 때리고 나서 gap 초가 되기 직전에 다음 베기의 예고 끝 자세로 옮겨 간다
func _knight_chain(rows: Array, gap: float) -> int:
	var i: int = clampi(int(state_time / gap), 0, rows.size() - 1)
	var t: float = state_time - float(i) * gap
	if i < rows.size() - 1 and t > gap - 0.09:
		return int(rows[i + 1]) * RIG_COLS + 5 + clampi(int((t - gap + 0.09) / 0.03), 0, 2)
	return _knight_swing(int(rows[i]), t + 0.02)


func _knight_frame() -> int:
	var row: int = int(KNIGHT_ROW.get(skill, 2))
	match _look_state():
		"windup":
			var u: float = clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 0.999)
			return row * RIG_COLS + mini(int(u * 10.0), 7)
		"active":
			match skill:
				"charge":
					return 3 * RIG_COLS + (8 if state_time < 0.05 else 9 + int((state_time - 0.05) / 0.06) % 4)   # 내달리는 고리
				"counter":
					if _stage == 0:
						return 5 * RIG_COLS + 4 + int(_anim * 7.0) % 4   # 방패 뒤에서 버틴다
					return _knight_swing(4, state_time + 0.02)
				"frenzy":
					return _knight_chain(KNIGHT_FRENZY, 0.4)
				"ng_blades":
					return _knight_chain(KNIGHT_BLADES, 0.32)
				"shieldpush":
					return 5 * RIG_COLS + 4 + int(_anim * 9.0) % 4 if _stage == 0 else _knight_swing(4, state_time)   # 방패 뒤에서 밀고 나가다 후려친다
				"gatefall", "keyturn":
					if state_time < KNIGHT_HIT * 4.0:
						return _knight_swing(6, state_time)
					return 6 * RIG_COLS + 12 + int(_anim * 7.0) % 4   # 검을 꽂은 채 버틴다
			return _knight_swing(row, state_time + (0.04 if skill == "smash" else 0.02))   # 판정과 함께 칼이 앞에 와 있게
		"recover":
			if skill == "counter":
				if _stage == 0:
					return 5 * RIG_COLS + 4 - mini(int(state_time / 0.05), 4) if state_time < 0.25 else int(_anim * 14.0) % RIG_COLS
				row = 4
			elif skill == "shieldpush":
				row = 4
			elif skill == "frenzy":
				row = 2
			var back: float = clampf(_recover_time - 0.02, 0.2, 0.75)   # 마지막 자세에서 잠깐 머물다 천천히 거둔다
			var k: float = clampf((state_time - back * 0.2) / (back * 0.8), 0.0, 1.0)
			if k <= 0.0 and skill != "charge":
				return row * RIG_COLS + 15
			if k < 1.0:
				return int(KNIGHT_BACK.get(row, 128)) + mini(int(k * 8.0), 7)
		"rage":
			return 5 * RIG_COLS + (8 + mini(int(state_time * 14.0), 3) if _stage == 0 else 12 + int(_anim * 10.0) % 4)
		"sleep":
			return 0
		_:
			if absf(velocity.x) > 5.0:
				var w: int = int(_anim * 26.0) % RIG_COLS   # 발이 미끄러지지 않는 빠르기
				return RIG_COLS + (RIG_COLS - 1 - w if velocity.x * float(facing) < -5.0 else w)
	return int(_anim * 14.0) % RIG_COLS


# ---------------------------------------------------------------- 보스 8명 동작 시트 (tools/act_humans.py · tools/act_beasts.py, 256x288칸 16열)
# 줄 0 서기 · 1 걷기 · 2 포효 8 + 덤 8(막기 또는 사라지기) · 3부터 공격(예고 8 + 타격 8) · 그 뒤 거두기(공격마다 8장, 한 줄에 공격 둘)
const ACT_TALL := 288
const ACT_ATTACKS := {"captain": 6, "commander": 5, "king": 6, "undertaker": 6, "clockwarden": 6, "tempest": 6, "wyrm": 6, "chaos": 5}
# 기술 → [줄, 방식, ...]
#  hit 타격 8장을 차례로 · hold 4장 치고 나서 12~15를 되풀이 · run 9~12 달리는 고리
#  beat 이어서 여러 번: [첫 줄, "beat", 간격, 횟수, 간격 안에서 때리는 때, (있으면) 차례대로 쓰는 줄들]
const ACT_SKILL := {
	"captain": {"slash_dash": [3, "run"], "backstab": [4, "hit"], "ng_shadowstep": [4, "beat", 0.6, 3, 0.3], "dagger": [5, "beat", 0.14, 3, 0.03],
		"smokebomb": [6, "hit"], "clonedance": [7, "hold"], "evade": [8, "hit"],
		"bladefan": [8, "hit"], "deathmark": [7, "hold"]},
	"commander": {"cleave": [3, "hit"], "ng_legion": [3, "hit"], "greatsweep": [4, "beat", 0.6, 2, 0.13], "execute": [5, "hit"], "volley": [6, "hold"],
		"ghostcharge": [7, "hold"], "summon": [7, "hold"],
		"bombard": [6, "hold"], "earthbreak": [3, "beat", 1.0, 3, 0.02]},
	"king": {"kingrend": [5, "hit"], "kingdash": [4, "run"], "counter": [3, "hit"], "shadowswords": [6, "hold"], "darkbeam": [7, "hold"],
		"starfall": [8, "hold"], "nova": [8, "hold"], "summon": [8, "hold"], "ng_eclipse": [8, "hold"], "teleport": [8, "hit"],
		"swordline": [6, "hold"], "judgement": [8, "hold"]},
	"undertaker": {"reap": [3, "hit"], "scythe": [4, "hit"], "belltoll": [5, "hold"], "coffins": [6, "hold"], "wisps": [7, "hold"], "summon": [8, "hit"], "ng_gravefield": [8, "hit"],
		"scythewheel": [4, "hit"], "requiem": [7, "hold"]},
	"clockwarden": {"gear": [3, "hit"], "piston": [4, "hit"], "pendulum": [5, "hold"], "timebomb": [6, "hit"], "rewind": [7, "hold"], "ng_timestop": [7, "hold"], "clockhands": [8, "hold"],
		"steamvents": [5, "hold"], "gearwall": [8, "hold"]},
	"tempest": {"swoop": [3, "run"], "thunder": [4, "hit"], "ng_tempest": [4, "hit"], "gust": [5, "hit"], "cyclone": [6, "hit"], "featherfall": [7, "hold"], "chainbolt": [8, "hold"],
		"windcut": [5, "beat", 0.5, 4, 0.05], "stormeye": [8, "hold"]},
	"wyrm": {"breath": [3, "hold"], "tailsweep": [4, "hit"], "clawrush": [5, "beat", 0.45, 2, 0.02], "firebombs": [6, "hold"], "ng_meteor": [6, "hold"], "flyby": [7, "hold"], "sunbeam": [8, "hold"],
		"heatwind": [7, "hold"], "firewall": [6, "hold"]},
	"chaos": {"maw": [3, "hit"], "echo": [4, "hold"], "gaze": [5, "hold"], "voidpull": [6, "hold"], "tendrils": [7, "hold"], "summon": [7, "hold"], "ng_chaos": [7, "hold"], "teleport": [3, "hit"],
		"implode": [6, "hold"], "mimic": [5, "hold"]},
}
const ACT_WALK := {"captain": 34.0, "tempest": 18.0, "wyrm": 22.0, "chaos": 16.0}   # 걷기 초당 장수 (없으면 24)
const ACT_VANISH := ["captain", "undertaker", "chaos"]   # 덤 8장이 사라지기인 보스
var _act_rig := false


# 비룡의 입 자리 (몸 가운데 기준). x, up = 시트에서 발밑 가운데부터 입까지 (숨결 85, 48 / 불덩이 36, 98 / 광선 93)
func _mouth(x: float, up: float, old: Vector2) -> Vector2:
	if _act_rig:
		return Vector2(float(facing) * x * _spr_scale0.x, body_size.y / 2.0 - up * _spr_scale0.y)
	return Vector2(float(facing) * old.x, old.y) * _s()


# 예고 끝 자세(7)로 가는 네 장: 때리기 d초 전
func _act_cock(row: int, d: float) -> int:
	return row * RIG_COLS + clampi(7 - int(d / 0.03), 4, 7)


func _act_beat(def: Array, t: float) -> int:
	var row: int = int(def[0])
	var gap: float = float(def[2])
	var at: float = float(def[4])
	var i: int = clampi(int(t / gap), 0, int(def[3]) - 1)
	var u: float = t - float(i) * gap
	var lead: float = minf(0.12, gap * 0.35)   # 다음 타를 준비하는 시간
	if u < at:
		return _act_cock(row, at - u)
	if i < int(def[3]) - 1 and gap + at - u < lead:
		return _act_cock(row, gap + at - u)
	return row * RIG_COLS + 8 + clampi(int((u - at + 0.02) / KNIGHT_HIT), 0, 7)


func _act_frame() -> int:
	var def: Array = (ACT_SKILL[boss_id] as Dictionary).get(skill, [3, "hit"])
	var row: int = int(def[0])
	var first: int = row * RIG_COLS
	match _look_state():
		"windup":
			var u: float = clampf(state_time / maxf(_windup_dur, 0.01), 0.0, 0.999)
			if skill == "teleport" and boss_id in ACT_VANISH:
				return 2 * RIG_COLS + 8 + int(u * 8.0)   # 그림자 속으로 가라앉는다
			return first + mini(int(u * 10.0), 7)
		"active":
			match skill:
				"teleport":
					return 2 * RIG_COLS + 15 if boss_id in ACT_VANISH else first + 7
				"counter":
					if _stage == 0:
						return 2 * RIG_COLS + 12 + int(_anim * 7.0) % 4   # 검을 세우고 기다린다
				"backstab":
					if _stage == 0:
						return first + mini(4 + int(state_time / 0.07), 7)   # 등 뒤에 나타나 칼을 치켜든다
				"evade":
					return first + (8 if state_time < 0.08 else 9 if state_time < 0.14 else mini(10 + int((state_time - 0.14) / 0.05), 15))
				"execute":
					if _stage < 2:
						return first + (8 if _stage == 0 and state_time < 0.08 else 9 + int(_anim * 8.0) % 2)   # 머리 위로 치켜들고 떠 있다
					return first + 11 + int(_anim * 14.0) % 2   # 칼끝을 아래로 내리꽂힌다
				"flyby":
					if _stage == 3:
						return first + 12   # 날개를 치켜들고 내려앉는다
					return first + 12 + int(_anim * 11.0) % 4
			match String(def[1]):
				"run":
					return first + (8 if state_time < 0.03 else 9 + int((state_time - 0.03) / 0.05) % 4)
				"beat":
					return _act_beat(def, state_time)
				"hold":
					if state_time >= KNIGHT_HIT * 4.0:
						return first + 12 + int(_anim * 8.0) % 4
			return first + 8 + clampi(int((state_time + 0.02) / KNIGHT_HIT), 0, 7)
		"recover":
			if skill == "teleport" and boss_id in ACT_VANISH:
				return 2 * RIG_COLS + 15 - mini(int(state_time / 0.04), 7) if state_time < 0.32 else int(_anim * 12.0) % RIG_COLS
			if skill == "counter" and _stage == 0:
				return 2 * RIG_COLS + 11 - mini(int(state_time / 0.05), 3) if state_time < 0.2 else int(_anim * 12.0) % RIG_COLS
			var back: float = clampf(_recover_time - 0.02, 0.2, 0.75)   # 마지막 자세에서 잠깐 머물다 천천히 거둔다
			if skill == "execute":
				back = maxf(back, 0.7)
				if state_time < back * 0.4:
					return first + 13 + mini(int(state_time / 0.05), 2)   # 땅에 박힌 검
			var k: float = clampf((state_time - back * 0.2) / (back * 0.8), 0.0, 1.0)
			if k <= 0.0:
				if skill == "flyby":
					k = 0.001   # 내려앉은 자세부터
				elif def[1] == "run":
					return first + 14 + mini(int(state_time / 0.05), 1)
				else:
					return first + 15
			if k < 1.0:
				return (3 + int(ACT_ATTACKS[boss_id])) * RIG_COLS + (row - 3) * 8 + mini(int(k * 8.0), 7)
		"rage":
			return 2 * RIG_COLS + (mini(int(state_time * 14.0), 3) if _stage == 0 else 4 + int(_anim * 10.0) % 4)
		"sleep":
			return 0
		_:
			if absf(velocity.x) > 5.0:
				var w: int = int(_anim * float(ACT_WALK.get(boss_id, 24.0))) % RIG_COLS
				return RIG_COLS + (RIG_COLS - 1 - w if velocity.x * float(facing) < -5.0 else w)
	return int(_anim * 12.0) % RIG_COLS


func _rig_swing(t: float) -> int:
	return 8 + clampi(int(t / 0.03), 0, 4)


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
	_knight_rig = _rig and not ACT_SKILL.has(boss_id) and _spr.texture.get_height() == KNIGHT_ROWS * KNIGHT_TALL
	_spr.vframes = FISH_ROWS if _fish_rig else (RIG_ROWS if _rig else SPRITE_ROWS)
	_act_rig = _rig and ACT_SKILL.has(boss_id) and _spr.texture.get_height() % ACT_TALL == 0
	if _knight_rig or _act_rig:
		_spr.vframes = int(_spr.texture.get_height() / float(KNIGHT_TALL))
		_spr.offset.y = -float(KNIGHT_TALL - 256) / 2.0   # 위로만 더 높은 칸이라 발 높이를 맞춘다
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
	match _look_state():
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
		_spr.frame = _knight_frame() if _knight_rig else _act_frame() if _act_rig else _rig_frame() if _rig else row * SPRITE_COLS + col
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
			if skill == "tidalwave":
				return 3 * FISH_COLS + 3 + int(_anim * 8.0) % 3   # 수면 위로 머리를 들고 울부짖는다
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
			if skill in ["spit", "ng_maelstrom", "tidalwave", "pillar"] and state_time < 0.24:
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
	var mouth_open: bool = state == "windup" or (state == "active" and skill in ["breath", "firebombs", "sunbeam"])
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
	# 던지는 물건 (보스 고유 기술, _throw)
	var boss = null            # 던진 보스 (맴도는 동안 이 보스를 따라간다)
	var art: String = ""       # room.gd FX_SHEETS 이름. 있으면 구슬 대신 이 그림
	var art_mul: float = 1.0
	var art_frame: int = -1    # 0 이상이면 이 칸에 멈춘 그림
	var spin_fixed: bool = false   # 나는 쪽으로 돌리지 않는다
	var phys: bool = false     # 물리 피해 (마법 방어 대신 방어력)
	var fall: float = 0.0      # 떨어지는 세기 (포물선)
	var pool: String = ""      # 부딪힌 바닥에 남기는 것 (miasma 독 안개, fire 불길)
	var hang: float = 0.0      # 이 시간 동안 떠 있다가 겨눈 곳으로 날아간다 (떠 있는 동안은 맞지 않는다)
	var orbit: float = -1.0    # 0 이상이면 떠 있는 동안 보스 둘레를 돈다 (시작 각도)
	var aim_at := Vector2.INF  # 날아갈 점 (없으면 가장 가까운 플레이어)
	var aim_speed: float = 400.0
	var wave: float = 0.0      # 위아래로 물결치는 폭
	var wave_t: float = 0.0
	var back_at: float = 0.0   # 이 시간 뒤에 되돌아온다
	var bounces: int = 0       # 벽에 튕기는 횟수
	var pass_wall: bool = false
	var stop_y: float = 0.0    # 이 높이에 닿으면 부딪힌 것으로 친다
	var orbit_on = null        # 떠 있는 동안 보스 대신 이 사람 둘레를 돈다 (사서의 낱장 감옥)
	var art_rot: float = 0.0   # 그림의 앞이 오른쪽이 아닐 때 더 돌리는 각도 (검은 아래가 앞)
	var slow_home: float = 300.0   # homing 일 때 쫓아오는 빠르기
	var _age: float = 0.0
	var _wave_y: float = 0.0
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
		if gear and art == "":
			art = "boss_gear"
			art_mul = 0.42
		if art != "":
			_fx = RoomFx.fx_attach(self, art, art_mul)
			if _fx != null:
				if art_frame >= 0:
					_fx.stop()
					_fx.frame = art_frame
				_turn()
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
		_age += delta
		if hang > 0.0:
			_hover_step(delta)
			return
		if fall > 0.0:
			velocity.y += fall * delta
		if back_at > 0.0 and _age >= back_at:
			velocity = velocity.lerp(Vector2(-signf(_out_x()) * 560.0, 0.0), clampf(4.0 * delta, 0.0, 1.0))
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
				var speed := maxf(velocity.length(), slow_home) if art == "" else slow_home
				var want: Vector2 = (best.global_position - global_position).normalized() * speed
				velocity = velocity.lerp(want, clampf(2.6 * delta, 0.0, 1.0))

		var next_pos := global_position + velocity * delta
		if wave > 0.0:
			var wy: float = sin((_age + wave_t) * 7.0) * wave
			next_pos.y += wy - _wave_y
			_wave_y = wy

		# 벽이나 바닥에 부딪히면 사라진다
		if not pass_wall:
			var q := PhysicsRayQueryParameters2D.create(global_position, next_pos + velocity.normalized() * (radius if gear else 0.0), 1)
			var wall: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
			if not wall.is_empty():
				if bounces > 0 and absf(float(wall["normal"].x)) > 0.7:
					bounces -= 1
					velocity.x = -velocity.x
					RoomFx.sfx("parry", 0.7, -6.0)
					_turn()
					return
				_impact()
				_leave_pool()
				queue_free()
				return
		if stop_y != 0.0 and next_pos.y >= stop_y:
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
				p.take_damage(damage, Vector2(signf(velocity.x) * 300.0, -250.0), not ground and not gear and not phys, status, status_time)  # 충격파/톱니바퀴/던진 물건이 아니면 마법 피해
				if parried and not ground:
					RoomFx.fx_deflected(get_parent(), self, _fx, velocity)   # 받아친 탄은 튕겨 날아간다
					queue_free()
					return
				_impact()
				queue_free()
				return

		if _fx != null and (not ground or gear):
			_turn()
		queue_redraw()

	# 그림을 나는 쪽으로 돌린다. 왼쪽으로 갈 때는 위아래가 뒤집히지 않게 한다
	func _turn() -> void:
		if _fx == null or spin_fixed:
			return
		_fx.rotation = velocity.angle() + art_rot
		if art != "" and art_rot == 0.0:
			_fx.scale.y = absf(_fx.scale.y) * (-1.0 if velocity.x < 0.0 else 1.0)

	# 떠 있는 동안: 보스 둘레를 돌거나 제자리에서 떨다가, 때가 되면 겨눈 곳으로 날아간다
	func _hover_step(delta: float) -> void:
		hang -= delta
		if boss != null and (not is_instance_valid(boss) or boss.state in ["dead", "rage"]):
			queue_free()   # 부리던 보스가 끊겼다
			return
		if orbit_on != null:
			if not is_instance_valid(orbit_on):
				queue_free()
				return
			orbit += delta * 1.7
			# 머리 위 반원을 오간다 (한 바퀴 돌리면 바닥 쪽에서 몸에 닿아 버린다)
			var arc: float = -PI * (0.5 + 0.5 * cos(orbit))
			global_position = orbit_on.global_position + Vector2(cos(arc) * 190.0, sin(arc) * 150.0 + 4.0)
			if _fx != null and hang < 0.35:
				_fx.self_modulate = Color(1.0, 0.55, 0.45)   # 곧 날아올 낱장은 붉어진다
		elif orbit >= 0.0 and boss != null:
			orbit += delta * 3.2
			global_position = boss.global_position + Vector2(cos(orbit) * 92.0, sin(orbit) * 34.0 - 14.0)
			z_index = 5 if sin(orbit) > 0.0 else -1
		var to: Vector2 = aim_at
		if to == Vector2.INF:
			var best_d := INF
			for pl in get_tree().get_nodes_in_group("players"):
				var d: float = global_position.distance_to(pl.global_position)
				if d < best_d:
					best_d = d
					to = pl.global_position
		if to == Vector2.INF:
			to = global_position + Vector2(0.0, 100.0)
		var dir: Vector2 = (to - global_position).normalized()
		if _fx != null:
			_fx.modulate.a = clampf(_age / 0.3, 0.0, 1.0)
			if orbit < 0.0:
				_fx.position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) if hang < 0.25 else Vector2.ZERO
				_fx.rotation = dir.angle() + art_rot
		if hang <= 0.0:
			velocity = dir * aim_speed
			z_index = 0
			RoomFx.sfx("dodge", 1.4, -6.0)
			_turn()

	# 되돌아올 때 쓰는 처음 나아간 쪽
	var _out: float = 0.0
	func _out_x() -> float:
		if _out == 0.0:
			_out = signf(velocity.x) if velocity.x != 0.0 else 1.0
		return _out

	func _leave_pool() -> void:
		if pool != "" and boss != null and is_instance_valid(boss) and boss.state != "dead":
			boss._pool(pool, global_position.x)

	# 구슬 탄이 부딪혀 터지는 자리 (탄 색)
	func _impact() -> void:
		if not ground and not gear:
			RoomFx.fx_impact(get_parent(), global_position, velocity.x, not phys, color, clampf(radius / 36.0, 0.3, 0.5))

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
