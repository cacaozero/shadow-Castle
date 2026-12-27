extends Node2D
## 9단계 최종 빌드 메인: 로컬 코옵(최대 4인) + 캐릭터 4종 + 22개 방 + 보스 8종 + 대화/스토리 + 엔딩

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const RoomScript := preload("res://scripts/room.gd")
const RoomsData := preload("res://scripts/rooms_data.gd")
const BossScript := preload("res://scripts/boss.gd")

const START_ROOM := "room1"
const SAVE_PATH := "user://savegame.json"   # 세이브 파일 (윈도우: %APPDATA%/Godot/app_userdata/<프로젝트 이름>/)
const SAVE_VERSION := 1
const MAX_PLAYERS := 4
const REVIVE_TIME := 3.0          # 쓰러진 동료가 되살아나기까지 시간
const ENEMY_HP_PER_EXTRA := 0.5   # 인원이 1명 늘 때마다 적 체력이 늘어나는 비율
const BOSS_HP_PER_EXTRA := 0.8    # 인원이 1명 늘 때마다 보스 체력이 늘어나는 비율 (2026-12-15 밸런스 0.6 -> 0.8, 4명이면 3.4배)
const SHARD_TOTAL := 5            # 그림자 조각 개수 (모두 모으면 진 엔딩)
const DJ_GATE_ROOMS := ["rest3", "tut2", "tut3"]   # 지도에 "이단 점프 필요" 표시를 할 방 (높은 기둥/천장 구멍은 지도 문자로 알 수 없어서 직접 적는다)
# 벽 타기(높은 굴뚝)와 슬라이드(바닥 아래 낮은 통로)가 필요한 방도 지도 문자로 알 수 없어서 직접 적는다
const ABILITY_GATE_ROOMS := {"wall_climb": ["tut1", "rest1"], "slide": ["hall2", "cata1"]}
const ROSTER := ["arden", "borg", "lisel", "ian"]
# 보스 등장 컷인에 이름 아래로 나오는 칭호
const BOSS_TITLES := {"knight": "성문을 지키는 기사", "captain": "진홍의 그림자 대장", "gravekeeper": "망자의 묘지기",
	"clockwarden": "시계탑의 파수꾼", "librarian": "금서고의 사서", "warden": "지하 감옥의 간수",
	"wyrm": "그림자 비룡", "king": "그림자 성의 주인",
	"leviathan": "수로에 잠든 거대어", "commander": "흑기사단의 단장", "tempest": "폭풍 둥지의 여왕", "undertaker": "금서를 묻는 묘지기",
	"chaos": "우물 밑바닥의 목소리"}
const BOSS_BAR_W := 640.0   # 화면 아래 보스 체력 바 너비
# 페이즈마다 체력 바 한 줄씩 색이 다르다 (1페이즈 빨강, 2페이즈 보라, 3페이즈 파랑). 한 줄이 다 닳으면 다음 색 줄이 드러난다
const BOSS_PHASE_COLORS := [Color(0.85, 0.15, 0.2), Color(0.62, 0.2, 0.9), Color(0.2, 0.45, 1.0)]
const ZONE_NAMES := ["Castle Entrance", "Great Hall", "Catacombs", "Clock Tower", "Grand Library", "Prison", "Ramparts", "Throne Approach"]

const PROLOGUE := [
	["내레이션", "빛의 왕이 다스리던 왕국은 하룻밤 사이 그림자에 잠겼다."],
	["내레이션", "왕은 백성을 구하려 그림자와 계약했고, 그 대가로 성은 밤마다 모습을 바꾸는 저주의 성이 되었다."],
	["아르덴", "…이 저주는 내가 끝낸다."],
]
const ENDING_NORMAL := [
	["내레이션", "왕이 쓰러지자 성을 뒤덮던 어둠이 걷히기 시작했다."],
	["내레이션", "하지만 그림자의 본체는 사라지지 않았다. 성의 깊은 곳에서 그것은 다시 조용히 숨을 쉬고 있었다."],
	["리젤", "…끝난 게 아니야. 흩어진 그림자의 조각들이 아직 이 성 어딘가에 남아 있어."],
	["아르덴", "그렇다면 다시 돌아와야겠군."],
]
const ENDING_TRUE := [
	["내레이션", "아르덴이 모아 온 다섯 개의 그림자 조각이 왕의 유해 곁에서 빛나기 시작했다."],
	["내레이션", "조각들은 하나로 합쳐졌고, 성을 짓누르던 그림자의 본체가 부드러운 빛 속에서 정화되었다."],
	["그림자의 왕", "…이제야 약속을 지킬 수 있겠군. 백성들이여, 이제 돌아가도 좋다."],
	["내레이션", "그리고 오랜 밤이 끝나고, 왕국에 아침이 찾아왔다."],
]
# 엔딩 크레딧 (머리말, 이름...) 자유롭게 고쳐도 된다
const CREDITS := [
	["기획 · 감독", "내일은 게임 개발자"],
	["프로그래밍 · 도트 · 사운드", "Claude (Anthropic) 와 함께 만든 바이브 코딩"],
	["이펙트", "pixelfx  (Patch · Hugo Duprez, MIT 라이선스)"],
	["엔진", "Godot Engine"],
]

var players: Array = [null, null, null, null]  # 1~4번 플레이어 (인덱스 0~3)
var cam: Camera2D
var room = null
var current_room_id: String = ""

var _font: SystemFont
var _dialogue = null
var _body_colors: Array = [Color(0.85, 0.85, 0.9), Color(1.0, 0.6, 0.6), Color(0.6, 1.0, 0.65), Color(0.6, 0.8, 1.0)]
var _huds: Dictionary = {}       # 번호별 체력/MP 바와 서브웨폰 액자
var _xp_bar: Dictionary = {}
var _name_label1: Label
var _shard_label: Label
var _combo_label: Label
var _boss_root: Control
var _boss_bar: Dictionary = {}
var _boss_trail_tw: Tween = null   # 체력 바의 깎인 부분(밝은 꼬리)이 늦게 따라오는 움직임
var _boss_fill_tw: Tween = null    # 컷인 뒤 체력 바가 차오르는 움직임
var _boss_cutin: CanvasLayer = null   # 보스 등장 컷인 (위아래 검은 띠와 이름)
var _status_panel: ColorRect
var _status_label: Label
var _room_label: Label
var _room_banner = null        # 새 방에 들어가면 가운데 위에 뜨는 방 이름 (RoomBanner)
var _banner_last: String = ""  # 마지막으로 이름을 띄운 방 (같은 방을 다시 불러오면 안 띄움)
var _msg_label: Label
var _prompt_label: Label
var _fade: ColorRect

var _unlocked: Array = ["arden"]  # 파티에 합류한 캐릭터
var _party_abilities: Dictionary = {"dash": false, "double_jump": false, "air_dash": false, "glide": false, "seal_break": false, "key": false, "wall_climb": false, "slide": false, "grapple": false, "dive": false}
var _collected: Dictionary = {}  # 이미 얻은 상자/조각/보스 보상 (이번 실행 동안만 기억)
var _broken: Dictionary = {}     # 이미 부순 벽
var _cleared: Dictionary = {}    # 쓰러뜨린 보스방
var _seen: Dictionary = {}       # 이미 본 방 소개 대화
var _shards: int = 0
var _entry_pos: Vector2 = Vector2.ZERO
var _transitioning: bool = false
var _save_room_id: String = START_ROOM
var _save_pos: Vector2 = Vector2.ZERO
var _msg_token: int = 0
var _warps: Array = []           # 지금까지 찾은 워프 룸 (방 번호 순서대로)
var _warp_menu = null
var _inv_menu = null
var _bag: Array = []   # 파티 공용 가방 (아이템 번호 목록)
const BAG_MAX := 48
var _map_view = null
var _map_pins: Dictionary = {}   # 지도 핀과 메모: 방 번호 -> {"icon": 0~6, "note": 글}. 세이브 키 "map_pins"
var _visited: Dictionary = {}    # 들어가 본 방 (지도에 표시된다)
var _room_info: Dictionary = {}  # 방 번호 -> 지도용 정보 (세이브/워프/상자/숨은 상자/부서지는 벽/능력 게이트). 시작할 때 한 번 만든다
var _minimap = null
var _warp_block_until: int = 0   # 메뉴를 닫은 직후 바로 다시 열리지 않게
var _loaded_p1: Dictionary = {}  # 세이브 파일에서 읽은 1번 플레이어 정보 (캐릭터, 레벨, 경험치)
var _new_game_confirm_until: int = 0  # F9를 한 번 더 누르면 새 게임
# 재화(골드): 파티 공용. 적·장식·상자에서 떨어지고 상점에서 쓴다 (상점은 add_gold(-가격))
var gold: int = 0
var _res_label: Label            # 하트 / 골드 / 서브웨폰 표시
var _res_text: String = ""
const SUB_DROP_CHANCE := 0.04    # 장식을 부술 때 아무 서브웨폰이나 나올 확률
const POTION_DROP_CHANCE := 0.05   # 적을 쓰러뜨렸을 때 물약이 나올 확률
const PROP_POTION_CHANCE := 0.03   # 장식을 부술 때 물약이 나올 확률
var _shop_menu = null
var _shop_stand: Vector2 = Vector2.INF   # 지금 방의 상인 위치 (휴식처에만 있다)

const SETTINGS_PATH := "user://settings.cfg"   # 설정 (음악/효과음 크기, 전체 화면). 세이브와 따로 저장
var _opt_bgm: int = 10    # 배경 음악 크기 0~10 (10 = 기본 크기, 0 = 끔)
var _opt_sfx: int = 10    # 효과음 크기 0~10
var _opt_full: bool = false
var _opt_win: int = 0     # 창 크기 (WINDOW_SIZES 번호). 전체 화면이 아닐 때 쓴다
var _opt_diff: int = 1    # 난이도 기본값 (0 쉬움 / 1 보통 / 2 어려움). 새 게임에 쓰고, 게임 중 설정에서 바꾸면 지금 게임에도 바로 적용
const WINDOW_SIZES := [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
static var _applied_win: int = -1   # 마지막으로 맞춘 창 크기 (장면을 다시 불러도 창을 또 옮기지 않게)
var _options = null       # 설정 / 일시정지 메뉴 (OptionsMenu)
var _touch_pad = null     # 모바일 터치 조작 (TouchPad)
var _play_time: float = 0.0   # 플레이 시간(초). 세이브에 함께 저장, 엔딩 크레딧에 표시
var _title = null

# ---- 도전 요소: 보스 재도전 / 보스전 타임어택 기록 / 수집률
const REMATCH_XP := 0.5         # 재도전에서 받는 경험치 (처음 처치의 절반)
var _boss_times: Dictionary = {}   # 보스 번호 -> 가장 빠른 처치 시간(초). 처음 싸움과 재도전 모두 잰다
var _rush_best: float = 0.0        # 보스 연속 도전 최고 기록(초). 0 = 아직 없음
var _boss_clock: float = 0.0       # 지금 보스전 시간 (메뉴로 멈춘 동안은 세지 않는다)
var _boss_clock_on: bool = false
var _rematch: Dictionary = {}      # 재도전 중: {"room": 싸울 방, "queue": 남은 방, "return": 돌아갈 방, "rush": 연속 도전인지, "total": 누적 시간}
var _rematch_menu = null

# ---- 보스 러시 기록 랭킹 (세이브와 따로 user://records.json 에 둔다. 새 게임을 해도 남는다)
const RECORDS_PATH := "user://records.json"
const RANK_RUSH := 10   # 보스 러시 랭킹 칸 수
const RANK_BOSS := 5    # 보스별 랭킹 칸 수
var _records: Dictionary = {}    # "rush" -> [{t, n, party, lv, date, splits}], "boss:<보스 번호>" -> [{t, party, lv, date}]
var _record_board = null         # 랭킹 화면 (RecordBoard)
var _rush_label: Label = null    # 재도전·보스 러시 중 화면 위 가운데 시계
var _hud_layer: CanvasLayer = null
static var _skip_title: bool = false   # F9 새 게임처럼 바로 시작할 때는 타이틀을 건너뛴다


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.04, 0.08))

	# 한글이 깨지지 않도록 시스템 글꼴을 쓴다
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic", "sans-serif"])
	if OS.has_feature("web"):
		# 브라우저에서는 시스템 글꼴을 못 쓰므로 넣어 둔 한글 글꼴로
		var web_font: Font = load("res://assets/fonts/NanumGothic.ttf") as Font
		if web_font != null:
			web_font.fallbacks = [load("res://assets/fonts/Galmuri11-Bold.ttf") as Font]   # 나눔고딕에 없는 화살표 등
			_font.fallbacks = [web_font]
			ThemeDB.fallback_font = web_font
			ThemeDB.get_default_theme().default_font = web_font
	else:
		# 기본 글꼴에는 한글이 없어, 한글을 쓸 때마다 낱말 하나하나 윈도우에 "이 글자가 든 글꼴"을 물었다.
		# 그 때문에 첫 처치·약점·레벨업 글이 뜨는 순간 멈칫해서, 한글 글꼴을 곧바로 잇는다
		for bf in [ThemeDB.fallback_font, ThemeDB.get_default_theme().default_font]:
			if bf != null and not (_font in bf.fallbacks):
				bf.fallbacks = [_font] + bf.fallbacks

	# 카메라는 살아 있는 플레이어들의 가운데를 따라간다
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	add_child(cam)
	cam.make_current()

	_make_hud()
	_make_curse_hud()
	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_dialogue.build(_font)
	_warp_menu = WarpMenu.new()
	add_child(_warp_menu)
	_warp_menu.build(_font)
	_warp_menu.chosen.connect(_on_warp_chosen)
	_rematch_menu = WarpMenu.new()   # 보스 재도전 메뉴 (워프 메뉴와 같은 모양)
	add_child(_rematch_menu)
	_rematch_menu.build(_font)
	_rematch_menu.set_title("기억의 회랑  -  다시 싸울 보스를 고르세요", 640.0)
	_rematch_menu.chosen.connect(_on_rematch_chosen)
	_record_board = RecordBoard.new()   # 기록 랭킹 화면
	add_child(_record_board)
	_record_board.build(_font)
	_record_board.closed.connect(_on_record_board_closed)
	_inv_menu = InvMenu.new()
	add_child(_inv_menu)
	_inv_menu.build(_font)
	_map_view = MapView.new()
	add_child(_map_view)
	_map_view.build(_font)
	_map_view.game = self
	_diary_view = DiaryView.new()   # 왕의 일기장 (B)
	add_child(_diary_view)
	_diary_view.build(_font)
	_shop_menu = ShopMenu.new()
	add_child(_shop_menu)
	_shop_menu.build(_font)
	_shop_menu.closed.connect(_on_shop_closed)
	_options = OptionsMenu.new()
	add_child(_options)
	_options.build(_font)
	_options.option_changed.connect(_on_title_option)
	_options.keys_changed.connect(_save_settings)
	_options.pause_action.connect(_on_pause_action)
	_options.closed.connect(_on_options_closed)
	_touch_pad = TouchPad.new()   # 모바일 화면 버튼 (휴대폰에서만 보임)
	add_child(_touch_pad)
	_touch_pad.build(_font)
	_build_room_info()
	_make_npc_menu()   # 생존자와 이야기할 때 고르는 창
	_ach_load()   # 업적 (세이브와 따로)
	PlayerScript.ACH_DONE = _ach   # 업적으로 풀리는 캐릭터 색

	# 장비 보관함은 static 이라 장면을 다시 불러와도 남는다. 새로 시작할 때 비운다
	PlayerScript.GEAR.clear()
	PlayerScript.presets_clear()   # 장비 프리셋
	_load_settings()
	_load_records()
	if _skip_title:
		_skip_title = false
		_start_game(false)
	else:
		_show_title()


# 타이틀 화면을 띄우고, 고른 메뉴에 따라 이어하기 / 새 게임 / 종료
func _show_title() -> void:
	RoomScript.bgm("hub", 1.0)
	_title = TitleScreen.new()
	add_child(_title)
	_title.option_changed.connect(_on_title_option)
	_title.settings_requested.connect(_open_options_from_title)
	_title.ng_cycle = _ngplus_cycle()   # 엔딩을 봤으면 "N회차 시작"
	_title.diff = _opt_diff   # 새 게임 난이도 고르기의 처음 자리
	_title.ach_requested.connect(_on_title_achievements)
	_title.build(_font, FileAccess.file_exists(SAVE_PATH), _save_summary(), _opt_bgm, _opt_sfx, _opt_full)
	var action: String = await _title.chosen
	if action == "quit":
		get_tree().quit()
		return
	if action == "ngplus":
		_pending_ng = _read_ngplus_file()   # 레벨·장비 등을 이어받는다 (_start_game 이 적용)
	if (action == "new" or action == "ngplus") and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_fade.color.a = 1.0
	_title.queue_free()
	_title = null
	_start_game(action == "continue")
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)   # 프롤로그 대화로 멈춰도 화면은 밝아진다
	tw.tween_property(_fade, "color:a", 0.0, 0.6)


func _on_title_achievements() -> void:
	await _open_achievements()
	if _title != null and is_instance_valid(_title):
		_title.resume()


func _on_title_option(key: String, value: int) -> void:
	match key:
		"bgm":
			_opt_bgm = clampi(value, 0, 10)
		"sfx":
			_opt_sfx = clampi(value, 0, 10)
		"full":
			_opt_full = value != 0
		"win":
			_opt_win = clampi(value, 0, WINDOW_SIZES.size() - 1)
		"diff":
			# 난이도: 다음 새 게임 기본값이자, 게임 중이면 지금 게임에도 바로 (적 체력은 다음 방부터)
			_opt_diff = clampi(value, 0, PlayerScript.DIFFICULTIES.size() - 1)
			PlayerScript.DIFFICULTY = _opt_diff
	_apply_settings()
	_save_settings()


# ---------------------------------------------------------------- 설정 / 일시정지 메뉴
func _open_options_from_title() -> void:
	_options.diff = _opt_diff
	_options.open(false, _opt_bgm, _opt_sfx, _opt_full, _opt_win)


# 게임 중 Esc (패드 1번은 Back): 계속하기 / 설정 / 타이틀로 / 게임 종료
func _open_pause() -> void:
	if _transitioning or room == null or _title != null or get_tree().paused:
		return
	_options.diff = PlayerScript.DIFFICULTY   # 지금 게임의 난이도
	_options.open(true, _opt_bgm, _opt_sfx, _opt_full, _opt_win)


func _on_options_closed() -> void:
	if _title != null:
		_title.resume()


func _on_pause_action(action: String) -> void:
	match action:
		"quit":
			get_tree().quit()
		"title":
			# 저장하지 않은 진행은 버리고 타이틀로 (장면을 다시 불러온다. 이어하기는 세이브 파일에서)
			PlayerScript.GEAR.clear()
			PlayerScript.presets_clear()
			PlayerScript.SUBS.clear()
			PlayerScript.HEARTS = PlayerScript.HEART_START
			PlayerScript.reset_pouch()
			_skip_title = false
			get_tree().paused = false
			get_tree().reload_current_scene()


# 실제 게임 시작. want_continue 면 세이브 파일을 읽고, 아니면(또는 읽지 못하면) 처음부터
func _start_game(want_continue: bool) -> void:
	PlayerScript.SUBS.clear()
	PlayerScript.HEARTS = PlayerScript.HEART_START
	PlayerScript.reset_pouch()   # 물약 주머니, 생명/마나의 결정
	PlayerScript.DIFFICULTY = _opt_diff   # 새 게임 난이도 (이어하기면 세이브 값으로 바뀐다)
	var continued := false
	if want_continue:
		continued = _read_save_file()
	elif not _pending_ng.is_empty():
		_apply_ngplus_carry()   # 2회차: 레벨·장비·가방·골드 등을 이어받는다
	var p1 = _spawn_player(1)
	_shard_label.text = "Shadow Shards  %d / %d" % [_shards, SHARD_TOTAL]
	if continued:
		_apply_p1_save(p1)
		_load_room(_save_room_id, "P")
		_place_players(_save_pos)
		var alive: Array = _alive()
		if alive.size() > 0:
			_update_camera(alive)
		cam.reset_smoothing()
		_refresh_status()
		_show_message("Save loaded   (F9 twice: new game)")
		_ach_check()
		return
	if _ng > 0:
		_apply_p1_save(p1)   # 이어받은 레벨·경험치·캐릭터
		_announce_ngplus()
	_load_room(START_ROOM, "P")
	_save_room_id = START_ROOM
	_save_pos = players[0].global_position
	_begin_game()


func add_gold(n: int) -> void:
	gold = maxi(gold + n, 0)
	_update_res_hud()
	if gold >= ACH_GOLD:
		_ach_unlock("RICH")


func _begin_game() -> void:
	await get_tree().process_frame
	await _say(PROLOGUE)
	await _room_intro()


# ---------------------------------------------------------------- 대화
func _say(lines: Array) -> void:
	if lines.is_empty():
		return
	_dialogue.start(lines)
	await _dialogue.finished


# 방에 처음 들어왔을 때의 대화와 동료 합류
func _room_intro() -> void:
	if room == null or _seen.has(current_room_id):
		return
	_seen[current_room_id] = true
	if not room.intro.is_empty():
		await _say(room.intro)
	if room.unlock_char != "":
		_unlock_char(room.unlock_char)


# ---------------------------------------------------------------- 캐릭터 / 플레이어 관리
func _actives() -> Array:
	var out: Array = []
	for p in players:
		if p != null:
			out.append(p)
	return out


func _alive() -> Array:
	var out: Array = []
	for p in players:
		if p != null and not p.is_down:
			out.append(p)
	return out


func _party_level() -> int:
	var best := 1
	for p in _actives():
		best = maxi(best, p.level)
	return best


func _tag(slot: int) -> String:
	return "P%d: " % slot if _actives().size() > 1 else ""


func _unlock_char(id: String) -> void:
	if _unlocked.has(id):
		return
	_unlocked.append(id)
	var cname: String = PlayerScript.CHARS[id]["name"]
	_show_message("%s joined the party!   (Q / LB: switch character)" % cname)
	_refresh_status()
	_ach_check()


# 다른 플레이어가 쓰고 있지 않은 캐릭터를 고른다 (없으면 첫 번째 캐릭터)
func _free_char(exclude) -> String:
	var used: Array = []
	for p in _actives():
		if p != exclude:
			used.append(p.char_id)
	for id in ROSTER:
		if _unlocked.has(id) and not used.has(id):
			return id
	return _unlocked[0]


func _switch_char(p) -> void:
	var used: Array = []
	for q in _actives():
		if q != p:
			used.append(q.char_id)
	var start: int = ROSTER.find(p.char_id)
	for i in range(1, ROSTER.size()):
		var id: String = ROSTER[(start + i) % ROSTER.size()]
		if _unlocked.has(id) and not used.has(id):
			p.set_character(id)
			_set_name(p)
			_show_message("%s%s" % [_tag(p.player_id), p.char_name()])
			_refresh_status()
			return
	_show_message("No other character available")


func _set_name(p) -> void:
	var slot: int = p.player_id
	if slot == 1:
		_name_label1.text = p.char_name()
		_name_label1.modulate = p.body_color
	else:
		_huds[slot]["name"].text = "P%d  %s" % [slot, p.char_name()]
		_huds[slot]["name"].modulate = p.body_color


func _spawn_player(slot: int) -> Node:
	var p = PlayerScript.new()
	p.player_id = slot
	p.char_id = _free_char(null)
	# 늦게 합류해도 파티의 레벨과 얻은 능력에 맞춘다
	p.level = _party_level()
	p.abilities = _party_abilities.duplicate()
	p.hp_changed.connect(_on_hp_changed.bind(slot))
	p.mp_changed.connect(_on_mp_changed.bind(slot))
	p.combo_changed.connect(_on_combo_changed.bind(slot))
	p.xp_changed.connect(_on_xp_changed.bind(slot))
	p.level_up.connect(_on_level_up.bind(slot))
	p.stats_changed.connect(_refresh_status)
	p.died.connect(_on_player_died.bind(slot))
	p.notice.connect(func(t: String) -> void: _show_message(_tag(slot) + t))   # 물약을 마셨다 등

	var start := Vector2(200, 540)
	if room != null:
		var alive: Array = _alive()
		if alive.size() > 0:
			start = alive[0].global_position + Vector2(0, -10)
		else:
			start = room.get_entry("P")
	p.position = start
	add_child(p)
	players[slot - 1] = p
	if slot > 1:
		_huds[slot]["root"].visible = true
	_set_name(p)
	_refresh_status()
	return p


func _try_join(slot: int) -> void:
	if slot < 2 or slot > MAX_PLAYERS or players[slot - 1] != null:
		return
	if _transitioning or room == null or _alive().is_empty():
		return
	var p = _spawn_player(slot)
	_show_message("P%d joined as %s  (Lv %d)" % [slot, p.char_name(), p.level])


func _leave(slot: int) -> void:
	if slot < 2 or slot > MAX_PLAYERS:
		return
	var p = players[slot - 1]
	if p == null:
		return
	p.queue_free()
	players[slot - 1] = null
	_huds[slot]["root"].visible = false
	_show_message("P%d left" % slot)
	_refresh_status()
	if _alive().is_empty() and not _actives().is_empty():
		_party_wipe()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M:
			_open_map()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_I:
			_open_inventory(1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_BRACKETLEFT:
			_open_inventory(2)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_H:
			_open_achievements()   # 업적 목록
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F9:
			_request_new_game()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F6:
			_test_toggle_ability("grapple")   # 테스트용: 갈고리 사슬 켜고 끄기
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F7:
			_test_toggle_ability("dive")   # 테스트용: 심연 잠수 켜고 끄기
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_open_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB:
			_status_panel.visible = not _status_panel.visible
			if _status_panel.visible:
				_refresh_status()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_B:
			_open_diary()   # 왕의 일기장
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_N:
			_open_dex()   # 몬스터 도감
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_try_join(2)   # 2번: 키보드 오른쪽 영역(방향키)
		elif event.keycode == KEY_BACKSPACE:
			_leave(2)
	elif event is InputEventJoypadButton and event.pressed:
		var slot: int = event.device + 1  # 패드 1번 = 2번 플레이어 ...
		if event.button_index == JOY_BUTTON_BACK and slot == 1:
			_open_pause()   # 1번 패드의 Back = 일시정지 메뉴 (2번 이후 패드의 Back 은 나가기)
		elif event.button_index == JOY_BUTTON_START and players[slot - 1] != null:
			_open_map()
		elif event.button_index == JOY_BUTTON_RIGHT_STICK and players[slot - 1] != null:
			_open_inventory(slot)
		elif slot >= 2 and slot <= MAX_PLAYERS:
			if event.button_index == JOY_BUTTON_BACK:
				_leave(slot)
			elif players[slot - 1] == null:
				_try_join(slot)


# ---------------------------------------------------------------- 매 프레임
func _physics_process(_delta: float) -> void:
	if room != null:
		_play_time += _delta   # 메뉴/대화로 멈춰 있는 동안은 세지 않는다
		if _boss_clock_on:
			_boss_clock += _delta   # 보스전 시간 (타임어택 기록)
		if _rush_label != null:
			_rush_label.visible = not _rematch.is_empty()
			if _rush_label.visible:
				_rush_label.text = _rush_clock_text()
		_curse_tick(_delta)   # 저주 구역 타이머
		_trial_tick(_delta)   # 시련의 방
	if _transitioning or room == null:
		return
	var alive: Array = _alive()
	if alive.is_empty():
		return

	_update_camera(alive)
	_constrain_players(alive)
	_update_res_hud()   # 서브웨폰을 던지면 하트가 줄어든다
	if current_room_id == MAZE_ROOM and _maze_tick(alive, _delta):
		return   # 그림자 미궁: 층을 비웠는지 보고, 가장자리로 나가면 아래층으로

	# 캐릭터 교체
	for p in alive:
		if p.wants_switch():
			_switch_char(p)

	# 방 가장자리: 한 명이라도 출구에 닿으면 모두 함께 이동한다
	for p in alive:
		var px: float = p.global_position.x
		if px > room.width_px - 6.0 and room.exits.has("right"):
			_go(room.exits["right"], "l")
			return
		if px < 6.0 and room.exits.has("left"):
			_go(room.exits["left"], "r")
			return

	# 구덩이에 떨어지면 방 입구로 돌아온다
	for p in alive:
		if p.global_position.y > room.height_px + 40.0:
			_on_player_fell(p)
			if _transitioning:
				return

	# 세이브 지점 근처에서 상호작용 키
	var near_any := false
	for p in alive:
		var spk = _sub_pickup_near(p)
		if spk != null:
			# 바닥의 서브웨폰: 닿기만 해서는 안 바뀌고, 상호작용 키로 골라 줍는다 (들던 것은 그 자리에 떨어진다)
			near_any = true
			var cur_sid: String = PlayerScript.sub_of(String(p.char_id))
			if cur_sid == String(spk.id):
				_prompt_label.text = "%s (already equipped)" % _sub_label(String(spk.id))
			elif cur_sid == "":
				_prompt_label.text = "Press E (Enter / RB) to take %s" % _sub_label(String(spk.id))
			else:
				_prompt_label.text = "Press E (Enter / RB) to swap %s -> %s" % [_sub_label(cur_sid), _sub_label(String(spk.id))]
			if p.wants_interact() and cur_sid != String(spk.id):
				_take_sub(p, spk)
				break
			continue
		var sp := _save_stand_near(p)
		if sp != Vector2.INF:
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to save"
			if p.wants_interact():
				_save_game(sp)
				break
		elif _warp_stand_near(p) != Vector2.INF:
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to warp"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_open_warp_menu()
				break
		elif _shop_near(p):
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) to shop"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_open_shop(p)
				break
		elif _npc_near(p) != null:
			near_any = true
			var npc = _npc_near(p)
			_prompt_label.text = "Press E (Enter / RB) to talk" if not npc.cower else "Press E (Enter / RB) to help"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_talk_npc(p, npc)
				break
		elif _trial_altar_near(p):
			near_any = true
			_prompt_label.text = _trial_prompt()
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_trial_start()
				break
		elif _maze_rift_near(p):
			near_any = true
			_prompt_label.text = "Press E (Enter / RB) - 아래층으로 / 미궁 나가기"
			if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
				_maze_open_menu()
				break
		else:
			var dg := _door_near(p)
			if dg != "":
				near_any = true
				_prompt_label.text = "Press E (Enter / RB) to enter the door"
				if p.wants_interact() and Time.get_ticks_msec() >= _warp_block_until:
					_use_door(dg)
					break
	_prompt_label.visible = near_any


func _update_camera(alive: Array) -> void:
	var sum := Vector2.ZERO
	for p in alive:
		sum += p.global_position
	cam.global_position = sum / float(alive.size())


# 둘 이상일 때는 화면 밖으로 혼자 멀리 가지 못하게 화면 안으로 붙잡아 둔다
func _constrain_players(alive: Array) -> void:
	if alive.size() < 2:
		return
	var c := cam.get_screen_center_position()
	var half := get_viewport_rect().size * 0.5 / cam.zoom
	var left := c.x - half.x
	var right := c.x + half.x
	for p in alive:
		var gp: Vector2 = p.global_position
		var v: Vector2 = p.velocity
		if gp.x < left:
			gp.x = left
			v.x = maxf(v.x, 0.0)
		elif gp.x > right:
			gp.x = right
			v.x = minf(v.x, 0.0)
		else:
			continue
		p.global_position = gp
		p.velocity = v


# ---------------------------------------------------------------- 방 불러오기
func _load_room(id: String, entry: String) -> void:
	if room != null:
		remove_child(room)
		room.queue_free()

	current_room_id = id
	_boss_clock_on = false
	# 보스 재도전: 재도전 방이면 쓰러뜨린 보스도 다시 나온다. 다른 방으로 걸어 나가면 재도전은 끝
	var rematch_here: bool = not _rematch.is_empty() and String(_rematch.get("room", "")) == id
	if not _rematch.is_empty() and not rematch_here:
		_rematch.clear()
	var cleared_now: bool = bool(_cleared.get(id, false)) and not rematch_here
	room = RoomScript.new()
	room.setup(id, _maze_data if id == MAZE_ROOM else RoomsData.ROOMS[id], cleared_now)   # 그림자 미궁은 층마다 새로 만든 방 데이터
	room.broken_keys = _broken            # 같은 사전을 공유해서 부순 벽이 기억된다
	room.abilities = _party_abilities     # 능력이 있으면 마법 봉인/잠긴 문이 열린다
	room.prop_broken.connect(_on_prop_broken)   # 횃불/촛대/통/나무 상자 -> 하트·골드
	room.sub_taken = _collected.has(id + ":sub")   # 이 방의 서브웨폰을 이미 주웠으면 금빛 횃불을 보통 횃불로
	room.well_open = _chaos_open()   # 숨겨진 진보스로 내려가는 옛 우물
	room.collected_keys = _collected   # 조건 상자(기도 자리 h / 전멸 상자 t)를 이미 열었는지
	room.secret_appear.connect(_on_cond_secret)
	room.decor_avoid = _decor_avoid_cells(id)   # 방 꾸밈이 일기장·시련 제단·NPC 자리를 비우게
	add_child(room)
	move_child(room, 0)  # 맨 뒤에 그려지도록

	for entry_data in room.enemy_spawns:
		_spawn_enemy(entry_data)
	_boss_root.visible = false
	if _boss_cutin != null and is_instance_valid(_boss_cutin):
		_boss_cutin.queue_free()   # 컷인 도중 방을 떠나면 (쓰러짐 등) 지운다
	_boss_cutin = null
	if room.boss_id != "" and not cleared_now:
		_spawn_boss(room.boss_spawn)
	# 쓰러뜨린 보스의 보상을 아직 못 먹었다면 다시 놓아 둔다
	if room.boss_id != "" and cleared_now and not _collected.has(id + ":boss_drop"):
		var drop: String = BossScript.BOSSES[room.boss_id]["drop"]
		if drop != "":
			_spawn_pickup("item", drop, room.boss_spawn + Vector2(0, -10), id + ":boss_drop")
	var bonus_mu: String = String(BossScript.BOSSES[room.boss_id].get("bonus_maxup", "")) if room.boss_id != "" else ""
	if bonus_mu != "" and cleared_now and not _collected.has(id + ":boss_bonus"):
		_spawn_pickup("maxup", bonus_mu, room.boss_spawn + Vector2(36, -10), id + ":boss_bonus")
	for sp in room.pickup_spawns:
		if not _collected.has(sp["key"]):
			_spawn_pickup(sp["kind"], sp["id"], sp["pos"], sp["key"])
	_spawn_diary_pages(id)   # 왕의 일기장

	_place_players(room.get_entry(entry))

	# 카메라는 방 밖을 비추지 않는다
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(room.width_px)
	cam.limit_bottom = int(room.height_px)
	var alive: Array = _alive()
	if alive.size() > 0:
		_update_camera(alive)
	cam.reset_smoothing()

	_room_label.text = room.display_name
	if id != _banner_last and _room_banner != null:
		_banner_last = id
		var zname: String = ""
		var zi: int = int(room.zone)
		if zi >= 1 and zi <= ZONE_NAMES.size():
			zname = String(ZONE_NAMES[zi - 1])
		_room_banner.show_name(room.display_name, zname)
	if id != MAZE_ROOM:
		_visited[id] = true
	# 배경 음악: 아직 안 쓰러뜨린 보스 방은 조용히(긴장감), 그 밖에는 구역/휴식처 곡
	if room.boss_id != "" and not cleared_now:
		RoomScript.bgm("", 2.0)
	else:
		RoomScript.bgm(RoomScript.bgm_for_room(_maze_data if id == MAZE_ROOM else RoomsData.ROOMS[id]))
	if room.warp_stands.size() > 0 and not _warps.has(id):
		_warps.append(id)
		_show_message("Warp Room registered")
	_place_merchant()
	_place_npcs()   # 생존자 (처음 만나는 곳 / 은신처)
	_curse_on_enter()
	_trial_on_enter(id)   # 시련의 방 제단
	_maze_on_load(id)   # 그림자 미궁: 새 층 연출, 미궁 밖으로 나가면 정리
	for p in _actives():
		p._emit_xp()   # 경험치 바에 이 구역에서 받는 비율을 다시 쓴다
	_warm_fx()


# 이 방에서 곧 쓸 이펙트 그림을 미리 읽는다: 합류한 캐릭터(Q로 바꿀 수 있으니 모두)의 기술, 이 방의 적과 보스 기술
func _warm_fx() -> void:
	var ids: Array = []
	for cid in _unlocked:
		ids.append_array(PlayerScript.fx_ids_for(String(cid), PlayerScript.gear_of(String(cid))))
	ids.append_array(RoomScript.FX_WARM_COMMON)
	for sp in room.enemy_spawns:
		var v: String = String(sp["variant"])
		for key in [v, v + ":5"]:
			for f in EnemyScript.MOB_FX.get(key, []):
				ids.append(String(f[0]))
		if EnemyScript.SHOT_LOOK.has(v):
			ids.append(String(EnemyScript.SHOT_LOOK[v][0]))
		ids.append_array(RoomScript.FX_WARM_ENEMY.get(v, []))
	var rd: Dictionary = RoomsData.ROOMS.get(current_room_id, {})
	if rd.has("kneel") or rd.has("purge"):
		ids.append("curse_purify")   # 조건 상자가 나타나는 빛기둥
	if room.boss_id != "" and (not bool(_cleared.get(current_room_id, false)) or not _rematch.is_empty()):
		ids.append_array(RoomScript.FX_WARM_BOSS)
		for s in BossScript.BOSSES[room.boss_id]["skills"]:
			ids.append_array(RoomScript.FX_WARM_SKILL.get(String(s[0]), []))
		if _ng_level() > 0:
			ids.append_array(RoomScript.FX_WARM_SKILL.get(String(BossScript.NG_SKILLS.get(room.boss_id, "")), []))
	RoomScript.fx_warm(ids)
	_warm_text()
	if _sfx_warmed:
		return
	_sfx_warmed = true
	RoomScript.sfx_warm(["slam", "hit", "enemy_die", "level_up", "magic", "crit", "pickup", "strike", "hurt"])


# 처음 쓰는 글자는 글꼴에서 뽑아 그리는 데 시간이 걸려, 첫 처치·첫 약점·레벨업 알림이 뜨는 순간 화면이 멈칫했다.
# 그 알림에 쓸 글자를 방에 들어올 때 화면 밖에 한 번 그려 둔다 (한 번 그린 말은 다시 안 그린다)
var _warm_said: Dictionary = {}
var _sfx_warmed: bool = false

func _warm_text() -> void:
	var toast: String = ""
	var msg: String = ""
	for sp in room.enemy_spawns:
		var v: String = String(sp["variant"])
		if _warm_said.has(v):
			continue
		_warm_said[v] = true
		toast += _dex_name(v)
		msg += _dex_name(v) + String(EnemyScript.WEAK_NAMES.get(_dex_weak_of(v), ""))
	if not _warm_said.has(""):
		_warm_said[""] = true
		toast += "몬스터 도감에 기록   (N 키로 보기)"
		msg += "약점 발견!  →  (피해 증가)도감: 의 약점이 밝혀졌다LEVEL UP!  Lv 0123456789   (HP/MP restored)힘 체질 지능 정신력 행운 +이 구역 적정 레벨을 채워서 여기서 얻는 경험치가 % 로 줄어요"
	if msg == "":
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	for i in 2:
		var lb := Label.new()
		lb.text = toast if i == 0 else msg
		lb.position = Vector2(0.0, -400.0)
		if i == 0:   # _ach_show_one 과 같은 글꼴·크기·테두리
			lb.add_theme_font_override("font", _font)
			lb.add_theme_font_size_override("font_size", 17)
			lb.add_theme_constant_override("outline_size", 6)
			lb.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		else:        # _msg_label
			lb.add_theme_font_size_override("font_size", 20)
		layer.add_child(lb)
	get_tree().create_timer(0.3).timeout.connect(layer.queue_free)


# 살아 있는 플레이어들을 입구 근처에 나란히 세운다
func _place_players(pos: Vector2) -> void:
	_entry_pos = pos
	var alive: Array = _alive()
	var n := alive.size()
	for i in range(n):
		var p = alive[i]
		p.global_position = pos + Vector2((float(i) - float(n - 1) / 2.0) * 28.0, 0.0)
		p.velocity = Vector2.ZERO


func _spawn_enemy(data: Dictionary) -> void:
	var enemy = EnemyScript.new()
	enemy.position = data["pos"]
	enemy.variant = data["variant"]
	enemy.elite = bool(data["elite"])
	enemy.zone = _ng_zone(room.zone)   # 2회차면 더 깊은 구역처럼 세다
	# 인원이 많을수록 적 체력이 늘어난다
	var extra := float(maxi(_actives().size() - 1, 0))
	enemy.hp_scale = 1.0 + ENEMY_HP_PER_EXTRA * extra
	enemy.hp_scale *= PlayerScript.diff("enemy_hp")   # 난이도 (쉬움 0.75 / 어려움 1.3)
	enemy.killed.connect(_on_enemy_killed)
	enemy.killed.connect(_on_enemy_unique_drop.bind(String(data["variant"]), bool(data["elite"])))   # 몬스터 고유 전리품
	enemy.killed.connect(_on_enemy_mat_drop.bind(String(data["variant"]), bool(data["elite"])))   # 대장간 재료
	enemy.cursed = _is_curse_room()   # 저주 구역이면 강해진다 (보상도 커진다)
	enemy.killed.connect(_on_curse_kill.bind(enemy, String(data["variant"]), bool(data["elite"])))
	enemy.killed.connect(_dex_on_kill.bind(String(data["variant"])))   # 몬스터 도감: 처치 수
	enemy.weak_struck.connect(_dex_on_weak.bind(String(data["variant"])))   # 몬스터 도감: 약점 발견
	_maze_buff(enemy)   # 그림자 미궁: 층이 깊을수록 세다
	room.add_child(enemy)


func _spawn_boss(pos: Vector2) -> void:
	var boss = BossScript.new()
	boss.boss_id = room.boss_id
	boss.zone = _ng_zone(room.zone)   # 구역이 깊을수록 기술 피해가 세진다 (2회차면 더)
	boss.position = pos
	var extra := float(maxi(_actives().size() - 1, 0))
	boss.hp_scale = (1.0 + BOSS_HP_PER_EXTRA * extra) * (1.0 + NG_BOSS_HP * float(_ng_level()))
	boss.hp_scale *= PlayerScript.diff("boss_hp")   # 난이도 (쉬움 0.75 / 어려움 1.3)
	boss.ng = _ng_level()   # 2회차면 보스마다 특수 패턴 (boss.gd NG_SKILLS)
	boss.fight_started.connect(_on_boss_fight_started)
	boss.defeated.connect(_on_boss_defeated)
	boss.hp_changed.connect(_on_boss_hp_changed)
	boss.summon.connect(_on_boss_summon)
	boss.phase_changed.connect(_on_boss_phase_changed)
	boss.defeated.connect(_dex_on_boss_kill.bind("boss:" + String(room.boss_id)))   # 몬스터 도감
	boss.weak_struck.connect(_dex_on_weak.bind("boss:" + String(room.boss_id)))
	_maze_buff(boss)   # 그림자 미궁 보스 층
	room.add_child(boss)


func _on_boss_fight_started() -> void:
	_boss_clock = 0.0   # 타임어택: 보스가 깨어날 때부터 잰다 (등장 연출 시간은 뺀다)
	_boss_clock_on = true
	var bname: String = BossScript.BOSSES[room.boss_id]["name"]
	room.set_gate("left", true)  # 전투 중에는 들어온 문이 닫힌다
	await _boss_taunt()   # 보스 등장 대사 (처음 한 번)
	if room == null:
		return
	_boss_bar["label"].text = bname
	_boss_bar["phase"].text = ""
	_place_boss_ticks(BossScript.BOSSES[room.boss_id]["phases"])
	_prompt_label.visible = false
	var boss_song: String = String(BossScript.BOSSES[room.boss_id].get("song", "boss_" + String(room.boss_id)))   # 보스마다 전용 곡 (assets/bgm/boss_<id>.ogg, BOSSES "song" 으로 다른 보스 곡을 빌려 쓸 수 있음)
	if not ResourceLoader.exists(RoomScript.BGM_DIR + boss_song + ".ogg"):
		boss_song = "boss"   # 전용 곡이 없으면 공용 보스 곡 (문지기 기사)
	RoomScript.bgm(boss_song, 0.4)
	_shake_camera(6.0, 0.6)   # 포효
	_play_boss_cutin(bname, String(BOSS_TITLES.get(room.boss_id, "")))


# 보스 등장 컷인: 위아래 검은 띠가 내려오고, 붉은 띠 위로 이름이 미끄러져 들어온다.
# 보스는 이 동안(boss.gd INTRO_TIME) 가만히 있고 피해를 받지 않는다. 끝나면 체력 바가 차오르며 나타난다
func _play_boss_cutin(bname: String, title: String) -> void:
	if _boss_cutin != null and is_instance_valid(_boss_cutin):
		_boss_cutin.queue_free()
	var layer := CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	_boss_cutin = layer
	var vs := get_viewport().get_visible_rect().size

	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 0.92)
	top.size = Vector2(vs.x, 70.0)
	top.position = Vector2(0, -70.0)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(top)
	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 0.92)
	bottom.size = Vector2(vs.x, 70.0)
	bottom.position = Vector2(0, vs.y)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bottom)

	# 이름이 놓이는 띠
	var band := Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.position = Vector2(vs.x, vs.y * 0.5 - 60.0)
	band.modulate = Color(1, 1, 1, 0)
	layer.add_child(band)
	var band_bg := ColorRect.new()
	band_bg.color = Color(0.08, 0.0, 0.03, 0.78)
	band_bg.size = Vector2(vs.x, 120.0)
	band_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(band_bg)
	for ly in [0.0, 116.0]:
		var line := ColorRect.new()
		line.color = Color(0.75, 0.12, 0.15)
		line.position = Vector2(0, ly)
		line.size = Vector2(vs.x, 4.0)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(line)
	var sub := Label.new()
	sub.text = title
	sub.add_theme_font_override("font", _font)
	sub.add_theme_font_size_override("font_size", 20)
	sub.modulate = Color(0.95, 0.6, 0.6)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, 14.0)
	sub.size = Vector2(vs.x, 28.0)
	band.add_child(sub)
	var big := Label.new()
	big.text = bname.to_upper()
	big.add_theme_font_override("font", _font)
	big.add_theme_font_size_override("font_size", 46)
	big.add_theme_color_override("font_outline_color", Color(0.3, 0.0, 0.05))
	big.add_theme_constant_override("outline_size", 8)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.position = Vector2(0, 44.0)
	big.size = Vector2(vs.x, 60.0)
	band.add_child(big)

	var tw := layer.create_tween()
	tw.set_parallel(true)
	tw.tween_property(top, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bottom, "position:y", vs.y - 70.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(band, "position:x", 0.0, 0.4).set_delay(0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(band, "modulate:a", 1.0, 0.25).set_delay(0.25)
	tw.chain().tween_interval(1.25)
	tw.chain().tween_property(band, "position:x", -vs.x * 0.35, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(band, "modulate:a", 0.0, 0.3)
	tw.parallel().tween_property(top, "position:y", -70.0, 0.4)
	tw.parallel().tween_property(bottom, "position:y", vs.y, 0.4)
	tw.chain().tween_callback(_show_boss_bar)
	tw.chain().tween_callback(layer.queue_free)


# 컷인이 끝나면 아래쪽 보스 체력 바가 빈 칸에서 가득 차오르며 나타난다
func _show_boss_bar() -> void:
	if room == null or room.boss_id == "" or _cleared.get(current_room_id, false):
		return
	_boss_root.visible = true
	_boss_root.modulate.a = 0.0
	var full: float = _boss_bar["fill"].size.x
	_boss_bar["fill"].size.x = 0.0
	_boss_bar["trail"].size.x = 0.0
	_boss_fill_tw = _boss_root.create_tween()
	_boss_fill_tw.set_parallel(true)
	_boss_fill_tw.tween_property(_boss_root, "modulate:a", 1.0, 0.25)
	_boss_fill_tw.tween_property(_boss_bar["fill"], "size:x", full, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_boss_fill_tw.tween_property(_boss_bar["trail"], "size:x", full, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# 페이즈별 체력 바 준비: 페이즈 수만큼 줄을 겹쳐 쌓는다. 바 아래 오른쪽 작은 칸(ticks)은 남은 줄 수와 색
func _place_boss_ticks(phases: Array) -> void:
	for t in _boss_bar["ticks"]:
		t.queue_free()
	_boss_bar["ticks"] = []
	var ths: Array = []
	for th in phases:
		ths.append(float(th))
	ths.sort()
	ths.reverse()   # 큰 값부터: [0.66, 0.33]
	_boss_bar["phases"] = ths
	_boss_bar["seg"] = 0
	var n: int = ths.size() + 1
	if n > 1:
		for i in range(n):
			var pip := ColorRect.new()
			pip.color = _boss_phase_color(i)
			pip.position = Vector2(BOSS_BAR_W - float(n - i) * 30.0 + 4.0, 22.0)
			pip.size = Vector2(26.0, 6.0)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_boss_bar["bg"].add_child(pip)
			_boss_bar["ticks"].append(pip)
	_paint_boss_seg(0)
	_boss_bar["fill"].size.x = BOSS_BAR_W
	_boss_bar["trail"].size.x = BOSS_BAR_W


func _boss_phase_color(i: int) -> Color:
	return BOSS_PHASE_COLORS[clampi(i, 0, BOSS_PHASE_COLORS.size() - 1)]


# 체력 비율 -> [몇 번째 줄(0부터), 그 줄 안에서 남은 비율]. 줄 경계는 boss.gd phases 값 그대로 (페이즈 전환과 같은 자리)
func _boss_seg_of(ratio: float) -> Array:
	var ths: Array = _boss_bar.get("phases", [])
	var idx: int = 0
	for th in ths:
		if ratio <= float(th):
			idx += 1
	var high: float = 1.0 if idx == 0 else float(ths[idx - 1])
	var low: float = 0.0 if idx >= ths.size() else float(ths[idx])
	var local: float = clampf((ratio - low) / maxf(high - low, 0.001), 0.0, 1.0)
	return [idx, local]


# 지금 줄 색, 그 아래 깔린 다음 줄 색, 다 쓴 줄 칸은 어둡게
func _paint_boss_seg(idx: int) -> void:
	var n: int = _boss_bar.get("phases", []).size() + 1
	_boss_bar["seg"] = idx
	_boss_bar["fill"].color = _boss_phase_color(idx)
	_boss_bar["next"].visible = idx < n - 1
	_boss_bar["next"].color = _boss_phase_color(idx + 1).darkened(0.25)
	var ticks: Array = _boss_bar["ticks"]
	for i in range(ticks.size()):
		ticks[i].modulate.a = 0.25 if i < idx else 1.0


# 보스가 분노해 다음 페이즈로 넘어갔다: 화면이 흔들리고 붉게 번쩍이며 체력 바 색이 바뀐다
func _on_boss_phase_changed(new_phase: int) -> void:
	_shake_camera(12.0, 0.8)
	_boss_bar["phase"].text = "PHASE %d" % new_phase
	_boss_bar["phase"].modulate = _boss_phase_color(new_phase - 1).lightened(0.35)
	var flash := ColorRect.new()
	flash.color = Color(0.9, 0.05, 0.1, 0.35)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_boss_root.get_parent().add_child(flash)
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.6)
	tw.tween_callback(flash.queue_free)


# 화면 흔들림: strength(픽셀)에서 0으로 줄어든다
func _shake_camera(strength: float, duration: float) -> void:
	if cam == null:
		return
	var tw := create_tween()
	tw.tween_method(_shake_step, strength, 0.0, duration)


func _shake_step(amount: float) -> void:
	if cam != null:
		cam.offset = Vector2(randf_range(-amount, amount), randf_range(-amount, amount))


func _on_boss_defeated(pos: Vector2) -> void:
	_boss_clock_on = false
	var fight_time: float = maxf(_boss_clock - BossScript.INTRO_TIME, 0.0)
	var record_msg: String = _record_boss_time(room.boss_id, fight_time)
	if not _rematch.is_empty():
		_rematch_defeated(pos, fight_time, record_msg)
		return
	if current_room_id == MAZE_ROOM:
		_maze_boss_defeated(pos)   # 그림자 미궁 보스 층: 보상만 받고 아래층 균열이 열린다 (능력·엔딩 없음)
		return
	_cleared[current_room_id] = true
	var boss_id: String = room.boss_id
	var cfg: Dictionary = BossScript.BOSSES[boss_id]
	room.set_gate("left", false)
	room.set_gate("right", false)
	_boss_root.visible = false
	_transitioning = true   # 연출이 끝날 때까지 방 이동/세이브를 막는다
	RoomScript.bgm("", 1.2)   # 보스 곡을 끄고 잠깐 조용히

	for p in _actives():
		p.gain_xp(int(cfg["xp"]))   # 첫 처치 경험치는 레벨이 높아도 줄지 않는다
		if p.is_down:
			p.revive_at(pos, 1.0)  # 보스를 쓰러뜨리면 쓰러진 동료도 일어난다
		else:
			p.restore_full()
	var drop: String = cfg["drop"]
	if drop != "":
		_spawn_pickup("item", drop, pos + Vector2(0, -10), current_room_id + ":boss_drop")
	_spawn_boss_bonus(cfg, pos)   # 보상이 더 있는 보스 (BOSSES "bonus_maxup" / "bonus_loot")
	# 보스는 큰 하트와 골드 무더기를 남긴다
	_spawn_drop("big_heart", pos + Vector2(0, -20))
	for i in range(6):
		_spawn_drop("gold", pos + Vector2(0, -20), _gold_amount(15, 30))
	_drop_boss_mats(pos)   # 대장간 재료 (그 구역 재료 여러 개)
	_show_message("%s Defeated!   처치 시간 %s%s" % [cfg["name"], _fmt_clock(fight_time), record_msg])
	if _actives().size() >= 2:
		_ach_unlock("COOP_BOSS")
	if _actives().size() >= 4:
		_ach_unlock("FULL_PARTY_BOSS")
	_ach_check()

	await get_tree().create_timer(1.6).timeout
	var outro: Array = RoomsData.ROOMS[current_room_id].get("outro", [])
	await _say(outro)

	var reward: String = cfg["reward"]
	if reward != "":
		_grant_ability(reward)
	if boss_id == "king":
		await _run_ending()
		return
	if current_room_id != "" and RoomsData.ROOMS.has(current_room_id):
		RoomScript.bgm(RoomScript.bgm_for_room(RoomsData.ROOMS[current_room_id]), 3.0)
	_transitioning = false


# 보스 추가 보상 (2026-12-16, 폭풍의 여왕): 생명/마나의 결정과 그 구역 다음 단계 장비 굴림
func _spawn_boss_bonus(cfg: Dictionary, pos: Vector2) -> void:
	var mu: String = String(cfg.get("bonus_maxup", ""))
	if mu != "":
		_spawn_pickup("maxup", mu, pos + Vector2(36, -10), current_room_id + ":boss_bonus")
	var rolls: int = int(cfg.get("bonus_loot", 0))
	if rolls <= 0:
		return
	var party_chars: Array = []
	for pp in _actives():
		party_chars.append(pp.char_id)
	for i in range(rolls):
		_spawn_pickup("item", PlayerScript.roll_drop(party_chars, mini(_loot_zone() + 1, 8)), pos + Vector2(-36.0 - 30.0 * float(i), -10), "")


# 아직 게임 안에서 얻을 곳이 없는 능력 (업적 "모든 능력"에서 뺀다). 2막 구역이 들어가면 지울 것
const ABILITIES_NOT_YET := ["grapple", "dive"]


# 테스트용 키(F6): 능력을 켜고 끈다. 끌 때는 파티에서 다시 빼서 세이브에도 남지 않게 한다
func _test_toggle_ability(id: String) -> void:
	if not OS.is_debug_build():
		return   # 배포판(릴리스 내보내기)에서는 테스트 키를 막는다
	if not bool(_party_abilities.get(id, false)):
		_grant_ability(id)
		_show_message("[테스트] %s  (F6 으로 다시 끔)" % id)
		return
	_party_abilities[id] = false
	for p in _actives():
		p.abilities[id] = false
		p.queue_redraw()
	if room != null:
		room.set_ability_gates(_party_abilities)
	_show_message("[테스트] %s 끔" % id)
	_refresh_status()


# 파티 전체가 능력을 얻는다
func _grant_ability(id: String) -> void:
	var msg := ""
	for p in _actives():
		msg = p.unlock_ability(id)
	_party_abilities[id] = true
	if room != null:
		room.set_ability_gates(_party_abilities)
	_show_message(msg)
	_refresh_status()
	_ach_check()


func _on_boss_hp_changed(current: int, maximum: int) -> void:
	var seg: Array = _boss_seg_of(float(current) / float(maxi(maximum, 1)))
	var w: float = _boss_bar["width"] * float(seg[1])
	if _boss_fill_tw != null and _boss_fill_tw.is_valid():
		_boss_fill_tw.kill()   # 차오르는 중에 맞으면 바로 실제 체력으로
		_boss_root.modulate.a = 1.0
	if int(seg[0]) != int(_boss_bar.get("seg", 0)):
		# 한 줄이 다 닳았다: 다음 색 줄로 바꾸고, 바 왼쪽 끝에서 깨지는 불꽃 (pixelfx hit_spark)
		if int(seg[0]) > int(_boss_bar.get("seg", 0)) and _boss_root.visible:
			var bgr: ColorRect = _boss_bar["bg"]
			_screen_fx("hit_spark", bgr.global_position + Vector2(0.0, 8.0))
		_paint_boss_seg(int(seg[0]))
		if _boss_trail_tw != null and _boss_trail_tw.is_valid():
			_boss_trail_tw.kill()
		_boss_bar["trail"].size.x = w
	_boss_bar["fill"].size.x = w
	# 깎인 만큼은 밝은 꼬리로 잠깐 남았다가 따라 줄어든다
	if _boss_trail_tw != null and _boss_trail_tw.is_valid():
		_boss_trail_tw.kill()
	if _boss_bar["trail"].size.x < w:
		_boss_bar["trail"].size.x = w
		return
	_boss_trail_tw = _boss_root.create_tween()
	_boss_trail_tw.tween_interval(0.35)
	_boss_trail_tw.tween_property(_boss_bar["trail"], "size:x", w, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# 보스가 졸개를 소환한다 (너무 많으면 소환하지 않는다)
func _on_boss_summon(positions: Array) -> void:
	if room == null or get_tree().get_nodes_in_group("enemies").size() >= 7:
		return
	for pos in positions:
		_spawn_enemy({"pos": pos, "variant": room.enemy_variant, "elite": false})


func _on_enemy_killed(pos: Vector2, xp: int) -> void:
	_quest_on_kill()   # 처치 의뢰
	var best_luck := 0
	for p in _actives():
		p.gain_xp(xp, _xp_zone())  # 모두에게 들어간다. 구역 적정 레벨을 넘은 사람은 줄어든다
		if not p.is_down:
			best_luck = maxi(best_luck, p.luck)
	# 행운이 높을수록 아이템이 더 자주 떨어진다
	var chance := (0.15 + float(best_luck) * 0.005) * PlayerScript.diff("drop")   # 난이도 (어려움 +25%)
	if randf() < chance:
		var party_chars: Array = []
		for pp in _actives():
			party_chars.append(pp.char_id)
		_spawn_pickup("item", PlayerScript.roll_drop(party_chars, _loot_zone()), pos + Vector2(0, -8), "")
	# 하트와 골드 (경험치가 많은 적일수록 골드가 많다)
	var r := randf()
	if r < 0.06:
		_spawn_drop("big_heart", pos)
	elif r < 0.36:
		_spawn_drop("heart", pos)
	if randf() < 0.55:
		_spawn_drop("gold", pos, _gold_amount(3, 7) + int(xp / 6.0))
	# 물약 (가끔): 회복 물약이 가장 흔하고, 깊은 구역일수록 고급 물약이 섞인다
	if randf() < POTION_DROP_CHANCE:
		_spawn_drop("potion", pos, 0, _roll_potion())


# 떨어뜨릴 물약 종류: 회복 물약 > 마나 물약 > 해독제, 3구역부터 고급 회복 물약
# 몬스터 고유 전리품: 이 몬스터 종류만 떨어뜨리는 장비 (player.gd ITEMS 의 "monster"). 정예는 훨씬 잘 나온다
func _on_enemy_unique_drop(pos: Vector2, _xp: int, variant: String, is_elite: bool) -> void:
	var uid := ""
	for k in PlayerScript.ITEMS.keys():
		if String(PlayerScript.ITEMS[k].get("monster", "")) == variant:
			uid = String(k)
			break
	if uid == "":
		return
	var best_luck := 0
	for p in _actives():
		if not p.is_down:
			best_luck = maxi(best_luck, p.luck)
	var chance: float = (PlayerScript.UNIQUE_DROP_ELITE if is_elite else PlayerScript.UNIQUE_DROP_CHANCE) + float(best_luck) * 0.0005
	if randf() < chance:
		_spawn_pickup("item", uid, pos + Vector2(10, -8), "")


# 2026-12-16: 가끔(RARE_POTION_CHANCE) 이 구역에서 열린 특별한 소모품 (최상급·고급 마나·향수·만병통치약·강화 물약·귀환 두루마리)
const RARE_POTION_CHANCE := 0.15
const RARE_POTIONS := ["mega_potion", "hi_ether", "party_heal", "panacea", "might", "ironskin", "haste", "return_scroll"]


func _roll_potion() -> String:
	var z: int = room.zone if room != null else 1
	if randf() < RARE_POTION_CHANCE:
		var rare: Array = []
		for cid in RARE_POTIONS:
			if PlayerScript.consumable_open(String(cid), z):
				rare.append(String(cid))
		if not rare.is_empty():
			return String(rare[randi() % rare.size()])
	var r := randf()
	if z >= 3 and r < 0.2:
		return "hi_potion"
	if r < 0.6:
		return "potion"
	if r < 0.85:
		return "ether"
	return "antidote"


# 구역이 깊을수록 골드가 많다 (1구역 x1 ... 8구역 약 x5)
# 골드 양이 구역마다 늘어나는 비율 (2026-12-13 밸런스: 0.6 -> 1.0, 상점 값을 따라가도록)
const GOLD_PER_ZONE := 1.0


func _gold_amount(lo: int, hi: int) -> int:
	var z: int = room.zone if room != null else 1
	return int(round(float(randi_range(lo, hi)) * (1.0 + GOLD_PER_ZONE * float(z - 1)) * (1.0 + NG_GOLD_BONUS * float(_ng_level())) * PlayerScript.diff("gold")))   # 난이도 (어려움 +30%)


# 하트 / 큰 하트 / 골드 / 서브웨폰을 튀어 오르게 떨어뜨린다 (바닥에 내려앉고, 서브웨폰 말고는 12초 뒤 사라짐)
func _spawn_drop(kind: String, pos: Vector2, value: int = 0, id: String = "", key: String = "") -> void:
	if room == null:
		return
	var pk := Pickup.new()
	pk.kind = kind
	pk.id = id
	pk.key = key
	pk.value = value
	pk.dropped = true
	pk.falls = true
	pk.vel = Vector2(randf_range(-110.0, 110.0), randf_range(-380.0, -260.0))
	pk.life = -1.0 if kind == "sub" else 12.0
	# 벽에 붙은 통·적에서 나온 물건이 벽 속으로 튀어 들어가지 않게 (2026-12-20): 가까운 벽 반대쪽으로 튀기고, 몸통 높이를 벽 밖으로 밀어 냄
	var space: PhysicsDirectSpaceState2D = room.get_world_2d().direct_space_state
	var mid: Vector2 = pos + Vector2(0.0, -16.0)
	var wl: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(mid, mid + Vector2(-30.0, 0.0), 1))
	var wr: Dictionary = space.intersect_ray(PhysicsRayQueryParameters2D.create(mid, mid + Vector2(30.0, 0.0), 1))
	if not wl.is_empty() and wr.is_empty():
		pk.vel.x = absf(pk.vel.x) * 0.6 + 20.0
		pos.x = maxf(pos.x, float(wl["position"].x) + 14.0)
	elif not wr.is_empty() and wl.is_empty():
		pk.vel.x = -absf(pk.vel.x) * 0.6 - 20.0
		pos.x = minf(pos.x, float(wr["position"].x) - 14.0)
	elif not wl.is_empty() and not wr.is_empty():
		pk.vel.x = 0.0   # 양쪽이 막힌 좁은 곳: 곧게 위로
	pk.position = pos
	pk.collected.connect(_on_pickup_collected)
	room.add_child(pk)


# 횃불·촛대·통·나무 상자가 부서졌다. 횃불/촛대는 하트가, 통/상자는 골드가 잘 나온다
func _on_prop_broken(pos: Vector2, kind: String, sub: String) -> void:
	var sub_key: String = current_room_id + ":sub"
	if sub != "" and not _collected.has(sub_key):
		_spawn_drop("sub", pos, 0, sub, sub_key)
		return
	if randf() < SUB_DROP_CHANCE:
		var all: Array = []
		for k in PlayerScript.SUBWEAPONS.keys():
			if not bool(PlayerScript.SUBWEAPONS[k].get("rare", false)):   # 방패·번개 책·시계는 정해진 방에서만
				all.append(k)
		_spawn_drop("sub", pos, 0, String(all[randi() % all.size()]))
		return
	if randf() < PROP_POTION_CHANCE:
		_spawn_drop("potion", pos, 0, _roll_potion())
		return
	var heart_side: bool = kind == "torch" or kind == "candle"
	var r := randf()
	if r < 0.08:
		_spawn_drop("big_heart", pos)
	elif r < (0.65 if heart_side else 0.3):
		_spawn_drop("heart", pos)
	elif r < 0.92:
		_spawn_drop("gold", pos, _gold_amount(2, 6) * (1 if heart_side else 2))


# 조건 상자가 나타났다 (room.gd 기도 자리 h / 전멸 상자 t)
func _on_cond_secret(kind: String, id: String, pos: Vector2, key: String) -> void:
	if _collected.has(key):
		return
	_spawn_pickup(kind, id, pos, key)
	_show_message("숨겨진 상자가 나타났다!")


func _spawn_pickup(kind: String, id: String, pos: Vector2, key: String) -> void:
	if room == null:
		return
	var pk := Pickup.new()
	pk.kind = kind
	pk.id = id
	pk.key = key
	pk.position = pos
	if kind == "item":
		pk.color = PlayerScript.slot_color(PlayerScript.ITEMS[id]["slot"])
	pk.collected.connect(_on_pickup_collected)
	room.add_child(pk)


func _on_pickup_collected(pk, who) -> void:
	var pkind: String = String(pk.kind)
	if pkind == "diary":
		_collect_diary(pk, who)   # 왕의 일기장
		return
	# 하트와 골드는 자주 줍기 때문에 메시지 없이 소리와 작은 반짝임만
	if pkind == "heart" or pkind == "big_heart" or pkind == "gold":
		RoomScript.fx_spawn_centered(room, "pickup", pk.global_position + Vector2(0, -14), false, 0.5)
		if pkind == "gold":
			RoomScript.sfx("pickup", 1.5, -4.0)
			add_gold(int(pk.value))
		else:
			RoomScript.sfx("heal", 1.6 if pkind == "heart" else 1.2, -6.0)
			PlayerScript.add_hearts(5 if pkind == "big_heart" else 1)
			_update_res_hud()
		return
	if pkind == "potion":
		_collect_potion(String(pk.id), who, pk.global_position)
		return
	if pkind == "mat":
		_collect_mat(String(pk.id), maxi(int(pk.value), 1), who, pk.global_position)
		return
	if pkind == "quest":
		# 의뢰 물건 (예: 핀의 목걸이). 주우면 기억하고, 은신처에서 보고한다
		RoomScript.fx_spawn_centered(room, "pickup", pk.global_position)
		RoomScript.sfx("chest")
		_collected[String(pk.key)] = true
		for qk in QUESTS.keys():
			if String(QUESTS[qk].get("item", "")) == String(pk.id):
				_show_message(_tag(who.player_id) + "%s 을(를) 찾았다!  은신처의 %s에게 가져가자" % [String(QUESTS[qk]["item_name"]), String(NPCS[String(QUESTS[qk]["giver"])]["name"])])
		return
	RoomScript.fx_spawn_centered(room, "pickup", pk.global_position)   # 주울 때 반짝임 (pixelfx)
	RoomScript.sfx("chest" if pkind == "chest" else ("level_up" if pkind == "ability" or pkind == "maxup" else "pickup"))   # 효과음
	var msg := ""
	if pkind == "chest":
		for i in range(3):
			_spawn_drop("gold", pk.global_position, _gold_amount(4, 9))   # 상자에서 골드도 쏟아진다
	match pkind:
		"ability":
			_grant_ability(pk.id)
			msg = ""
		"maxup":
			# 생명/마나의 결정: 파티 모두의 최대 체력/마나가 영구히 늘어난다
			var mu: Dictionary = PlayerScript.MAX_UP.get(String(pk.id), {})
			if not mu.is_empty():
				var st: String = String(mu["stat"])
				PlayerScript.MAX_UPS[st] = int(PlayerScript.MAX_UPS.get(st, 0)) + 1
				for ap in _actives():
					ap.on_max_up(st, int(mu["amount"]))
				msg = "%s!  최대 %s +%d" % [String(mu["name"]), "체력" if st == "hp" else "마나", int(mu["amount"])]
		"shard":
			_shards += 1
			_shard_label.text = "Shadow Shards  %d / %d" % [_shards, SHARD_TOTAL]
			msg = "Shadow Shard  %d / %d" % [_shards, SHARD_TOTAL]
			_chaos_awaken_check.call_deferred()   # 숨겨진 진보스: 일기·조각을 다 모았으면 우물이 깨어난다
		_:
			msg = who.auto_equip(pk.id)
			if msg == "":
				if _bag.size() < BAG_MAX:
					_bag.append(pk.id)
					msg = "Found: %s  (bag - I key)" % PlayerScript.ITEMS[pk.id]["name"]
				else:
					msg = "Bag full - left %s behind" % PlayerScript.ITEMS[pk.id]["name"]
	if pk.key != "":
		_collected[pk.key] = true
		if String(pk.key).contains(":T") and msg != "":
			msg = "Secret found!  " + msg   # 숨겨진 상자 (가짜 벽 / 부서지는 벽 / 계단 아래)
	if msg != "":
		_show_message(_tag(who.player_id) + msg)
	_ach_on_item(String(pk.id))   # 몬스터 고유 전리품 / 전설 장비 업적
	_dex_on_item(String(pk.id))   # 몬스터 도감: 고유 전리품을 찾았다
	_ach_check()


# 플레이어 몸에 닿아 있는 바닥 서브웨폰 (여럿이면 가장 가까운 것). 없으면 null
func _sub_pickup_near(p) -> Variant:
	var best = null
	var best_d: float = INF
	for pk in get_tree().get_nodes_in_group("sub_pickups"):
		if pk.is_queued_for_deletion() or not pk.touches(p):
			continue
		var d: float = pk.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = pk
	return best


func _sub_label(sid: String) -> String:
	return String(PlayerScript.SUBWEAPONS.get(sid, {}).get("label", sid))


# 서브웨폰을 골라 줍는다. 들고 있던 서브웨폰은 그 자리 바닥에 떨어져서 다시 바꿔 들 수 있다
func _take_sub(who, pk) -> void:
	var cid: String = String(who.char_id)
	var new_sid: String = String(pk.id)
	var old_sid: String = PlayerScript.sub_of(cid)
	var at: Vector2 = pk.global_position
	PlayerScript.SUBS[cid] = new_sid
	RoomScript.fx_warm(PlayerScript.fx_ids_for(cid, PlayerScript.gear_of(cid)))   # 새 서브웨폰 그림도 미리
	if String(pk.key) != "":
		_collected[pk.key] = true   # 방에 정해진 서브웨폰(금빛 횃불)은 한 번 주우면 다시 나오지 않는다
	pk.remove_from_group("sub_pickups")
	pk.queue_free()
	if old_sid != "":
		_spawn_drop("sub", at + Vector2(0, -6), 0, old_sid)
	RoomScript.fx_spawn_centered(room, "pickup", at + Vector2(0, -14))   # 주울 때 반짝임 (pixelfx)
	RoomScript.sfx("pickup")
	var sw: Dictionary = PlayerScript.SUBWEAPONS.get(new_sid, {})
	var cost: int = int(sw.get("hearts", 1))
	var msg: String = "Subweapon: %s  (%d heart%s, L / ; / RT)" % [_sub_label(new_sid), cost, "" if cost == 1 else "s"]
	if old_sid != "":
		msg += "   - dropped %s" % _sub_label(old_sid)
	_show_message(_tag(who.player_id) + msg)
	_update_res_hud()


# 물약을 주웠다: 주머니에 넣고, 가득 찼으면 그 자리에서 마신다 (마실 필요도 없으면 골드로)
func _collect_potion(pid: String, who, at: Vector2) -> void:
	if not PlayerScript.CONSUMABLES.has(pid):
		return
	RoomScript.fx_spawn_centered(room, "pickup", at + Vector2(0, -14), false, 0.5)
	RoomScript.sfx("pickup", 1.2, -2.0)
	var c: Dictionary = PlayerScript.CONSUMABLES[pid]
	if PlayerScript.pouch_add(pid):
		_show_message(_tag(who.player_id) + "%s  x%d   (R 마시기 / F 고르기)" % [String(c["name"]), PlayerScript.pouch_count(pid)])
		_update_res_hud()
	elif not who.apply_consumable(pid):
		var g: int = maxi(int(int(c["price"]) / 4.0), 5)
		add_gold(g)
		_show_message(_tag(who.player_id) + "%s 주머니가 가득 - %d G 로 바꿨습니다" % [String(c["name"]), g])


func _on_player_fell(p) -> void:
	p.take_damage(15, Vector2.ZERO)
	if _transitioning or p.is_down:
		return
	p.global_position = _entry_pos
	p.velocity = Vector2.ZERO


func _respawn_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("set_taunt") and not e.has_method("apply_stun"):
			continue  # 보스는 건드리지 않는다
		e.remove_from_group("enemies")
		e.queue_free()
	for entry_data in room.enemy_spawns:
		_spawn_enemy(entry_data)


# ---------------------------------------------------------------- 저주 구역 (일정 시간마다 한 구역에 저주가 내린다)
# 플레이 시간이 CURSE_EVERY 만큼 흐를 때마다, 들어가 본 구역 하나에 CURSE_TIME 동안 저주가 내린다.
# 그 구역의 일반 적은 강해지고 (enemy.gd CURSE_HP/DMG/SPEED/XP, 보스는 그대로), 쓰러뜨리면 보상이 더 나온다:
#   골드 한 번 더(큰 몫), 장비 굴림 한 번 더, 몬스터 고유 전리품 굴림 한 번 더, 하트, 대장간 재료 굴림 한 번 더(대장간이 있으면).
# 저주가 머무는 동안 그 구역에서 CURSE_PURGE 마리를 쓰러뜨리면 "정화": 큰 보상이 떨어지고 저주가 일찍 걷힌다.
# 상태는 세이브 파일 "curse" 에 함께 저장된다. 화면 위 가운데 띠, 지도/미니맵의 보랏빛 방으로 보인다.
const CURSE_FIRST := 300.0        # 새 게임에서 첫 저주까지 (초)
const CURSE_EVERY := 420.0        # 저주가 걷힌 뒤 다음 저주까지
const CURSE_TIME := 240.0         # 저주가 머무는 시간
const CURSE_WARN := 45.0          # 저주가 내리기 이만큼 전부터 화면 위에 예고
const CURSE_PURGE := 12           # 정화에 필요한 처치 수
const CURSE_GOLD_EXTRA := 0.6     # 저주받은 적이 한 번 더 떨어뜨리는 골드 (보통 골드 양 x 이 값, 늘 떨어진다. 보통 55% 확률이라 합치면 약 2배)
const CURSE_ITEM_CHANCE := 0.15   # 장비를 한 번 더 굴릴 확률
const CURSE_HEART_CHANCE := 0.35  # 하트를 하나 더 떨어뜨릴 확률
var _curse_zone: int = 0          # 지금 저주받은 구역 (0 = 없음)
var _curse_left: float = 0.0      # 저주가 걷히기까지 남은 시간
var _curse_next: float = CURSE_FIRST   # 다음 저주까지 남은 시간
var _curse_kills: int = 0         # 이번 저주에서 쓰러뜨린 저주받은 적
var _curse_last: int = 0          # 바로 전에 저주받았던 구역 (같은 구역이 연달아 걸리지 않게)
var _curse_label: Label
var _curse_room_seen: String = "" # 저주 연출을 이미 보여 준 방 (같은 방을 드나들 때마다 해골이 찍히지 않게)


func _make_curse_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_curse_label = Label.new()
	_curse_label.position = Vector2(336, 40)
	_curse_label.size = Vector2(480, 24)
	_curse_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_curse_label.add_theme_font_size_override("font_size", 16)
	_curse_label.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.1))
	_curse_label.add_theme_constant_override("outline_size", 4)
	_curse_label.visible = false
	layer.add_child(_curse_label)


func _curse_tick(delta: float) -> void:
	if _transitioning:
		return
	if _curse_zone > 0:
		_curse_left -= delta
		if _curse_left <= 0.0:
			_curse_end(false)
	else:
		_curse_next -= delta
		if _curse_next <= 0.0:
			_curse_start()
	_update_curse_hud()


# 저주가 내릴 수 있는 구역: 들어가 본 방 가운데 적이 사는 방(휴식처·보스방 말고)이 있는 구역
func _curse_candidates() -> Array:
	var zones: Array = []
	for rid in _visited.keys():
		var d: Dictionary = RoomsData.ROOMS.get(String(rid), {})
		if d.is_empty() or String(d.get("kind", "")) == "hub" or String(d.get("boss", "")) != "":
			continue
		var z: int = int(d.get("zone", 0))
		if z <= 0 or zones.has(z):
			continue
		var m: String = "".join(PackedStringArray(d.get("map", [])))
		if m.contains("E") or m.contains("e") or m.contains("a"):
			zones.append(z)
	return zones


func _curse_start() -> void:
	var zones: Array = _curse_candidates()
	if zones.size() > 1:
		zones.erase(_curse_last)
	if zones.is_empty():
		_curse_next = 60.0   # 아직 갈 만한 구역이 없다: 조금 뒤에 다시 본다
		return
	_curse_zone = int(zones[randi() % zones.size()])
	_curse_last = _curse_zone
	_curse_left = CURSE_TIME
	_curse_kills = 0
	_curse_room_seen = ""
	RoomScript.sfx("boss_roar", 0.7, -6.0)
	_show_message("저주가 %s에 내렸다!  적이 강해지는 대신 보상이 커진다  (%d마리를 쓰러뜨리면 정화)" % [_zone_label(_curse_zone), CURSE_PURGE])
	_curse_on_enter()


func _curse_end(purified: bool) -> void:
	var z := _curse_zone
	_curse_zone = 0
	_curse_left = 0.0
	_curse_next = CURSE_EVERY
	_curse_room_seen = ""
	if not purified:
		_show_message("%s의 저주가 걷혔다" % _zone_label(z))
	if room != null:
		_room_label.modulate = Color(0.8, 0.8, 1.0, 0.8)


func _zone_label(z: int) -> String:
	var zn: String = String(ZONE_NAMES[z - 1]) if z >= 1 and z <= ZONE_NAMES.size() else ""
	return "%d구역 %s" % [z, zn] if zn != "" else "%d구역" % z


func _curse_text() -> String:
	if _curse_zone <= 0:
		return ""
	return "%s  %s 남음  정화 %d/%d" % [_zone_label(_curse_zone), _curse_clock(_curse_left), _curse_kills, CURSE_PURGE]


func _curse_clock(sec: float) -> String:
	var s: int = maxi(int(ceil(sec)), 0)
	return "%d:%02d" % [int(s / 60.0), s % 60]


# 세이브에서 저주 상태를 읽는다 (옛 세이브에는 없다: 처음 상태 그대로)
func _curse_load(cd) -> void:
	_curse_zone = 0
	_curse_left = 0.0
	_curse_next = CURSE_FIRST
	_curse_kills = 0
	_curse_last = 0
	_curse_room_seen = ""
	if not (cd is Dictionary):
		return
	var z: int = int(cd.get("zone", 0))
	var left: float = float(cd.get("left", 0.0))
	if z >= 1 and z <= ZONE_NAMES.size() and left > 0.0:
		_curse_zone = z
		_curse_left = minf(left, CURSE_TIME)
		_curse_kills = clampi(int(cd.get("kills", 0)), 0, CURSE_PURGE)
	_curse_next = clampf(float(cd.get("next", CURSE_FIRST)), 0.0, maxf(CURSE_FIRST, CURSE_EVERY))
	_curse_last = int(cd.get("last", 0))


# 지금 방이 저주 구역인가 (휴식처와 보스방은 아니다)
func _is_curse_room() -> bool:
	if _curse_zone <= 0 or room == null or current_room_id == MAZE_ROOM:
		return false
	var d: Dictionary = RoomsData.ROOMS.get(current_room_id, {})
	return int(room.zone) == _curse_zone and String(d.get("kind", "")) != "hub" and String(d.get("boss", "")) == ""


# 방에 들어왔을 때 / 저주가 막 내렸을 때: 있는 적을 저주받게 하고 해골이 찍히는 연출 (방마다 한 번)
func _curse_on_enter() -> void:
	if room == null:
		return
	if not _is_curse_room():
		_room_label.modulate = Color(0.8, 0.8, 1.0, 0.8)
		return
	_room_label.modulate = Color(0.85, 0.55, 1.0, 0.95)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("make_cursed"):
			e.make_cursed()
	if _curse_room_seen == current_room_id:
		return
	_curse_room_seen = current_room_id
	for p in _alive():
		RoomScript.fx_spawn_at(room, "curse_fall", p.global_position + Vector2(0, 20), false, 0.75)   # pixelfx shadow/curse-fall
	RoomScript.sfx("magic", 0.6, -4.0)


func _update_curse_hud() -> void:
	if _curse_label == null:
		return
	if _curse_zone > 0:
		var here := _is_curse_room()
		var pulse := 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.006)
		_curse_label.text = ("저주 구역 (여기!)  " if here else "저주 구역  ") + _curse_text() + "   보상 x2"
		_curse_label.modulate = Color(0.95, 0.6, 1.0, pulse if here else 0.85)
		_curse_label.visible = true
	elif _curse_next <= CURSE_WARN and not _curse_candidates().is_empty():
		_curse_label.text = "저주의 기운이 감돈다...  %s" % _curse_clock(_curse_next)
		_curse_label.modulate = Color(0.75, 0.6, 0.9, 0.7)
		_curse_label.visible = true
	else:
		_curse_label.visible = false


# 저주받은 적을 쓰러뜨렸다: 보통 보상(_on_enemy_killed 등) 위에 더 얹는다
func _on_curse_kill(pos: Vector2, xp: int, e, variant: String, is_elite: bool) -> void:
	if e == null or not is_instance_valid(e) or not bool(e.cursed):
		return
	_spawn_drop("gold", pos, int(round(float(_gold_amount(3, 7) + int(xp / 6.0)) * CURSE_GOLD_EXTRA)))
	if randf() < CURSE_ITEM_CHANCE:
		var party_chars: Array = []
		for pp in _actives():
			party_chars.append(pp.char_id)
		_spawn_pickup("item", PlayerScript.roll_drop(party_chars, room.zone if room != null else 1), pos + Vector2(-10, -8), "")
	if randf() < CURSE_HEART_CHANCE:
		_spawn_drop("heart", pos)
	_on_enemy_unique_drop(pos, xp, variant, is_elite)   # 고유 전리품 한 번 더 굴린다
	if has_method("_on_enemy_mat_drop"):
		call("_on_enemy_mat_drop", pos, xp, variant, is_elite)   # 대장간 재료 한 번 더 (대장간이 들어간 판에서만)
	if _curse_zone > 0 and int(e.zone) == _curse_zone:
		_curse_kills += 1
		if _curse_kills >= CURSE_PURGE:
			_curse_purify(pos)


# 정화: 큰 보상 (골드 한 무더기, 장비 둘, 물약, 큰 하트, 대장간이 있으면 그 구역 재료 묶음) + 저주가 걷힌다
func _curse_purify(pos: Vector2) -> void:
	var z := _curse_zone
	_curse_end(true)
	RoomScript.fx_spawn_at(room, "curse_purify", pos + Vector2(0, 20), false, 0.75)   # pixelfx holy/smite
	RoomScript.sfx("level_up", 0.9)
	_shake_camera(5.0, 0.35)
	for i in range(3):
		_spawn_drop("gold", pos + Vector2(-20.0 + 20.0 * float(i), -10), _gold_amount(25, 40))
	var party_chars: Array = []
	for pp in _actives():
		party_chars.append(pp.char_id)
	for i in range(2):
		_spawn_pickup("item", PlayerScript.roll_drop(party_chars, z), pos + Vector2(-16.0 + 32.0 * float(i), -16), "")
	_spawn_drop("potion", pos, 0, _roll_potion())
	_spawn_drop("big_heart", pos)
	if has_method("_drop_boss_mats"):
		call("_drop_boss_mats", pos)
	_show_message("%s 정화!  저주가 걷히고 보상이 쏟아졌다" % _zone_label(z))


# ---------------------------------------------------------------- 방 이동 (페이드)
func _go(next_id: String, entry: String) -> void:
	_transitioning = true
	_prompt_label.visible = false
	for p in _actives():
		p.set_physics_process(false)

	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.25)
	await tw.finished

	_load_room(next_id, entry)

	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.25)
	await tw2.finished

	await _room_intro()

	for p in _alive():
		p.set_physics_process(true)
	_transitioning = false


# ---------------------------------------------------------------- 세이브 / 쓰러짐 / 전멸
func _save_stand_near(p) -> Vector2:
	for sp in room.save_stands:
		if absf(p.global_position.x - sp.x) < 48.0 and absf(p.global_position.y - sp.y) < 60.0:
			return sp
	return Vector2.INF


func _warp_stand_near(p) -> Vector2:
	for sp in room.warp_stands:
		if absf(p.global_position.x - sp.x) < 48.0 and absf(p.global_position.y - sp.y) < 60.0:
			return sp
	return Vector2.INF


func _door_near(p) -> String:
	for d in room.door_stands.keys():
		var sp: Vector2 = room.door_stands[d]
		if absf(p.global_position.x - sp.x) < 30.0 and absf(p.global_position.y - sp.y) < 60.0:
			return String(d)
	return ""


func _use_door(dg: String) -> void:
	var info: Dictionary = room.door_dest.get(dg, {})
	if info.is_empty() or _transitioning:
		return
	if not _chaos_door_ok(info):
		return   # 숨겨진 진보스: 우물 봉인 / 싸우는 동안 막힌 문
	_warp_block_until = Time.get_ticks_msec() + 700
	RoomScript.sfx("door")   # 효과음
	_go(String(info["to"]), "d" + String(info["at"]))


func _open_map() -> void:
	if _transitioning or room == null:
		return
	RoomScript.sfx("ui_ok")   # 효과음
	_map_view.open(_map_state())


# 지도와 미니맵이 그릴 때 쓰는 현재 상태
func _map_state() -> Dictionary:
	var frac := Vector2(0.5, 0.5)
	var alive: Array = _alive()
	if room != null and alive.size() > 0 and room.width_px > 0.0 and room.height_px > 0.0:
		var lp: Vector2 = room.to_local(alive[0].global_position)
		frac = Vector2(clampf(lp.x / room.width_px, 0.0, 1.0), clampf(lp.y / room.height_px, 0.0, 1.0))
	return {
		"rooms": RoomsData.ROOMS,
		"info": _room_info,
		"visited": _visited,
		"cleared": _cleared,
		"collected": _collected,
		"broken": _broken,
		"abilities": _party_abilities,
		"current": current_room_id,
		"frac": frac,
		"font": _font,
		"curse_zone": _curse_zone,
		"curse_text": _curse_text(),
		"dex_kills": _dex["kills"],   # 몬스터 도감 (수집률에 몬스터 종류도 센다)
		"dex_kinds": EnemyScript.KINDS.keys(),
		"pins": _map_pins,   # 지도 핀과 메모
	}


# 지도 핀 달기 / 바꾸기 / 지우기 (아이콘 0 이고 메모가 비면 지운다)
func _set_map_pin(rid: String, icon: int, note: String) -> void:
	note = note.strip_edges().left(MapPainter.PIN_NOTE_MAX)
	if icon <= 0 and note == "":
		_map_pins.erase(rid)
	else:
		_map_pins[rid] = {"icon": clampi(icon, 0, MapPainter.PIN_KINDS.size()), "note": note}


# 방 지도 문자열을 한 번 훑어서 지도에 표시할 것들을 모아 둔다 (키 형식은 room.gd _parse 와 같다)
func _build_room_info() -> void:
	_room_info.clear()
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		var d: Dictionary = RoomsData.ROOMS[id]
		var chests: Array = d.get("chests", [])
		var secrets: Array = d.get("secrets", [])
		var items: Array = []     # 눈에 보이는 상자/조각/능력 오브
		var hidden: Array = []    # 숨겨진 상자(T)
		var breaks: Array = []    # 부서지는 벽(b)
		var gates: Array = []     # 지나가려면 필요한 능력
		var has_save := false
		var has_warp := false
		var nc := 0
		var ns := 0
		var nh := 0
		var nk := 0
		var np := 0
		var m: Array = d.get("map", [])
		for r in range(m.size()):
			var line: String = String(m[r])
			for c in range(line.length()):
				var ch: String = line[c]
				match ch:
					"S":
						has_save = true
					"W":
						has_warp = true
					"C":
						if nc < chests.size():
							items.append("%s:C%d" % [id, nc])
						nc += 1
					"T":
						if ns < secrets.size():
							hidden.append("%s:T%d" % [id, ns])
						ns += 1
					"H":
						items.append("%s:H%d" % [id, nh])
						nh += 1
					"D":
						items.append("%s:D" % id)
					"J":
						items.append("%s:J" % id)
					"U":
						items.append("%s:U" % id)
					"V":
						items.append("%s:V" % id)
					"b", "x", "O", "R", "Y", "j":
						breaks.append("%s:b%d_%d" % [id, c, r])   # 숨은 벽 (room.gd SECRET_WALLS, j 금 간 바닥)
					"h":
						if nk < (d.get("kneel", []) as Array).size():
							hidden.append("%s:h%d" % [id, nk])   # 기도 자리 상자
						nk += 1
					"t":
						if np < (d.get("purge", []) as Array).size():
							hidden.append("%s:t%d" % [id, np])   # 전멸 상자
						np += 1
					"n":
						breaks.append("%s:b%d_%d" % [id, c, r])   # 사슬 셔터 (갈고리로 연다)
						if not gates.has("grapple"):
							gates.append("grapple")
					"v":
						if not gates.has("dive"):
							gates.append("dive")
					"Q", "N":
						items.append("%s:%s" % [id, ch])
					"Z":
						if not gates.has("dash"):
							gates.append("dash")
					"M":
						if not gates.has("seal_break"):
							gates.append("seal_break")
					"L":
						if not gates.has("key"):
							gates.append("key")
		if DJ_GATE_ROOMS.has(id) and not gates.has("double_jump"):
			gates.append("double_jump")
		for gab in ABILITY_GATE_ROOMS.keys():
			if (ABILITY_GATE_ROOMS[gab] as Array).has(id) and not gates.has(String(gab)):
				gates.append(String(gab))
		_room_info[id] = {"save": has_save, "warp": has_warp, "items": items, "hidden": hidden, "breaks": breaks, "gates": gates}


func _open_inventory(slot: int) -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	var acts: Array = _actives()
	if acts.is_empty():
		return
	# 파티 캐릭터 목록 (합류한 캐릭터만) 과 레벨: 조종 중이 아닌 캐릭터는 가장 높은 레벨로 보여 준다
	var roster: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			roster.append(id)
	var top_lv := 1
	var levels := {}
	for p in acts:
		top_lv = maxi(top_lv, int(p.level))
		levels[p.char_id] = int(p.level)
	for id in roster:
		if not levels.has(id):
			levels[id] = top_lv
	var start_char: String = String(acts[0].char_id)
	if players[slot - 1] != null:
		start_char = String(players[slot - 1].char_id)
	RoomScript.sfx("ui_ok")   # 효과음
	_inv_menu.open(roster, start_char, levels, acts, _bag, BAG_MAX)


func _open_warp_menu() -> void:
	var entries: Array = []
	for id in _warps:
		var d: Dictionary = RoomsData.ROOMS[id]
		var zi: int = clampi(int(d.get("zone", 1)) - 1, 0, ZONE_NAMES.size() - 1)
		var wlabel: String = "구역 %d   %s   %s" % [int(d.get("zone", 1)), ZONE_NAMES[zi], PlayerScript.zone_level_text(zi + 1)]
		if String(d.get("name", "")) != "Save & Warp Room":
			wlabel += "   " + String(d["name"])   # 한 구역에 휴식처가 둘이면 이름으로 가른다 (8구역 마지막 안식처)
		entries.append({"id": id, "label": wlabel})
	if _cleared_boss_rooms().size() > 0:
		entries.append({"id": "@rematch", "label": "★ 보스 재도전  (기억의 회랑)"})
	var maze_label: String = _maze_menu_label()
	if maze_label != "":
		entries.append({"id": "@maze", "label": maze_label})   # 그림자 미궁 (엔드 콘텐츠)
	_prompt_label.visible = false
	_warp_menu.set_title("WARP  -  이동할 워프 룸을 고르세요", 720.0)   # 구역 적정 레벨까지 보이게 넓게
	_warp_menu.open(entries, current_room_id)


func _on_warp_chosen(id: String) -> void:
	_warp_block_until = Time.get_ticks_msec() + 500
	if id == "@rematch":
		_open_rematch_menu()
		return
	if id == "@maze":
		_maze_start()
		return
	if id == "" or id == current_room_id or _transitioning:
		return
	RoomScript.sfx("warp")   # 효과음
	_go(id, "P")


# ---------------------------------------------------------------- 보스 재도전 / 타임어택
# 워프 석상 메뉴 맨 아래 "보스 재도전"에서 연다. 쓰러뜨린 보스와 다시 싸우거나(한 명), 쓰러뜨린 보스 모두와 차례로 싸운다(연속 도전).
# 재도전은 보상 아이템/능력/엔딩 없이 경험치 절반과 골드만 준다. 이기면 출발한 방으로 돌아오고, 전멸해도 잃는 것이 없다
func _cleared_boss_rooms() -> Array:
	var out: Array = []
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		if String(RoomsData.ROOMS[id].get("boss", "")) != "" and bool(_cleared.get(id, false)):
			out.append(id)
	return out


func _open_rematch_menu() -> void:
	var rooms: Array = _cleared_boss_rooms()
	if rooms.is_empty() or _transitioning:
		return
	var entries: Array = []
	if rooms.size() >= 2:
		var rush_txt: String = _fmt_clock(_rush_best) if _rush_best > 0.0 else "-"
		entries.append({"id": "@rush", "label": "보스 러시  (%d명 연속)     최고 %s" % [rooms.size(), rush_txt]})
	entries.append({"id": "@records", "label": "◆ 기록 랭킹 보기"})
	for id in rooms:
		var bid: String = String(RoomsData.ROOMS[id]["boss"])
		var best: float = float(_boss_times.get(bid, 0.0))
		entries.append({"id": id, "label": "%s     최고 %s" % [String(BossScript.BOSSES[bid]["name"]), _fmt_clock(best) if best > 0.0 else "-"]})
	_prompt_label.visible = false
	_rematch_menu.open(entries, "")


func _on_rematch_chosen(id: String) -> void:
	_warp_block_until = Time.get_ticks_msec() + 500
	if id == "" or _transitioning:
		return
	if id == "@records":
		_record_board.open(_records, "rush", 0, [], "")
		return
	var queue: Array = []
	var rush := id == "@rush"
	if rush:
		queue = _cleared_boss_rooms()
	else:
		queue = [id]
	if queue.is_empty():
		return
	var first: String = String(queue.pop_front())
	_rematch = {"room": first, "queue": queue, "return": current_room_id, "rush": rush, "total": 0.0,
		"count": queue.size() + 1, "splits": []}
	RoomScript.sfx("warp")   # 효과음
	_go(first, _rematch_entry(first))
	_show_message("보스 러시 시작!  %d명을 쉬지 않고 연달아" % (queue.size() + 1) if rush else "보스 재도전")


# 보스방에 들어오던 쪽 입구 (보통 왼쪽, 막다른 보스방은 오른쪽)
func _rematch_entry(id: String) -> String:
	var ex: Dictionary = RoomsData.ROOMS[id].get("exits", {})
	return "l" if ex.has("left") else "r"


# 재도전에서 보스를 쓰러뜨렸다: 보상은 경험치 절반과 골드. 연속 도전이면 다음 보스로, 아니면 출발한 방으로
func _rematch_defeated(pos: Vector2, fight_time: float, record_msg: String) -> void:
	var cfg: Dictionary = BossScript.BOSSES[room.boss_id]
	var rush: bool = bool(_rematch.get("rush", false))
	room.set_gate("left", false)
	room.set_gate("right", false)
	_boss_root.visible = false
	_transitioning = true
	RoomScript.bgm("", 1.2)
	for p in _actives():
		p.gain_xp(int(float(cfg["xp"]) * REMATCH_XP), _xp_zone())
		if p.is_down:
			p.revive_at(pos, 1.0)
		elif not rush:
			p.restore_full()   # 연속 도전은 보스 사이에 회복하지 않는다
	add_gold(_gold_amount(20, 40))
	_rematch["total"] = float(_rematch.get("total", 0.0)) + fight_time
	var splits: Array = _rematch.get("splits", [])
	splits.append([String(room.boss_id), fight_time])   # 보스 러시 구간 기록
	_show_message("재도전 승리: %s   %s%s" % [String(cfg["name"]), _fmt_clock(fight_time), record_msg])
	await get_tree().create_timer(2.6).timeout
	if _rematch.is_empty():
		_transitioning = false
		return
	var queue: Array = _rematch.get("queue", [])
	if rush and queue.size() > 0:
		var nxt: String = String(queue.pop_front())
		_rematch["room"] = nxt
		_go(nxt, _rematch_entry(nxt))
		return
	var back: String = String(_rematch.get("return", _save_room_id))
	var done_msg := ""
	var rush_rank := 0
	var total: float = float(_rematch.get("total", 0.0))
	if rush:
		if _rush_best <= 0.0 or total < _rush_best:
			done_msg = "보스 러시 완료!  %s   신기록!" % _fmt_clock(total)
			_rush_best = total
		else:
			done_msg = "보스 러시 완료!  %s   (최고 %s)" % [_fmt_clock(total), _fmt_clock(_rush_best)]
		# 랭킹: 많이 쓰러뜨린 기록이 먼저, 같은 수면 빠른 기록이 먼저
		rush_rank = _rank_add("rush", {"t": total, "n": splits.size(), "splits": splits.duplicate(true)})
		if rush_rank > 0:
			done_msg += "   랭킹 %d위" % rush_rank
	if not RoomsData.ROOMS.has(back):
		back = _save_room_id
	await _go(back, "P")
	_write_save_file()   # 기록을 바로 남긴다 (세이브 지점은 그대로)
	if done_msg != "":
		_show_message(done_msg)
	if rush:
		# 결과 화면: 이번 구간 기록과 보스 러시 랭킹 (순위에 들었으면 그 줄이 빛난다)
		var note := "이번 기록  %s   보스 %d명" % [_fmt_clock(total), splits.size()]
		note += ("   랭킹 %d위!" % rush_rank) if rush_rank > 0 else "   (랭킹 밖)"
		_record_board.open(_records, "rush", rush_rank, splits, note)


# 보스전 기록을 남기고, 처치 메시지 뒤에 붙일 말을 돌려준다
func _record_boss_time(bid: String, t: float) -> String:
	if bid == "" or t <= 0.0:
		return ""
	var old: float = float(_boss_times.get(bid, 0.0))
	var msg := ""
	if old <= 0.0 or t < old:
		_boss_times[bid] = t
		msg = "   신기록!" if old > 0.0 else ""
	else:
		msg = "   (최고 %s)" % _fmt_clock(old)
	# 보스별 랭킹 (모든 세이브를 통틀어). 1위를 새로 바꾸면 화면에 NEW BEST!
	var had: bool = Array(_records.get("boss:" + bid, [])).size() > 0
	var rank: int = _rank_add("boss:" + bid, {"t": t})
	if rank > 0:
		msg += "   랭킹 %d위" % rank
		if rank == 1 and had:
			_screen_fx("record_best", Vector2(576, 230))
	return msg


# ---------------------------------------------------------------- 기록 랭킹
# 세이브 파일과 따로 user://records.json 에 둔다 (F9 새 게임이나 다른 파티로 해도 남는다)
func _load_records() -> void:
	_records = {}
	if not FileAccess.file_exists(RECORDS_PATH):
		return
	var f := FileAccess.open(RECORDS_PATH, FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if not (d is Dictionary):
		return
	for k in d.keys():
		var key: String = String(k)
		if key != "rush" and key != "maze" and not (key.begins_with("boss:") and BossScript.BOSSES.has(key.substr(5))):
			continue
		var arr = d[k]
		if not (arr is Array):
			continue
		var clean: Array = []
		for e in arr:
			if e is Dictionary and float(e.get("t", 0.0)) > 0.0:
				clean.append(e)
		_records[key] = clean


func _save_records() -> void:
	var f := FileAccess.open(RECORDS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_records, "\t"))
	f.close()


# a 가 b 보다 앞 순위인지. 보스 러시는 쓰러뜨린 보스 수가 많은 쪽, 같으면 빠른 쪽
func _rank_better(key: String, a: Dictionary, b: Dictionary) -> bool:
	if key == "maze":
		var fa: int = int(a.get("f", 0))   # 그림자 미궁: 깊이 내려간 쪽, 같으면 빠른 쪽
		var fb: int = int(b.get("f", 0))
		if fa != fb:
			return fa > fb
	if key == "rush":
		var na: int = int(a.get("n", 0))
		var nb: int = int(b.get("n", 0))
		if na != nb:
			return na > nb
	return float(a.get("t", 0.0)) < float(b.get("t", 0.0))


# 기록을 랭킹에 넣는다. 들어간 순위(1부터)를 돌려주고, 순위 밖이면 0
func _rank_add(key: String, entry: Dictionary) -> int:
	var e: Dictionary = entry.duplicate(true)
	var names := PackedStringArray()
	for p in _actives():
		names.append(p.char_name())
	e["party"] = " · ".join(names)
	e["lv"] = _party_level()
	e["date"] = Time.get_date_string_from_system()
	var arr: Array = _records.get(key, [])
	var pos := 0
	while pos < arr.size() and not _rank_better(key, e, arr[pos]):
		pos += 1   # 같은 기록이면 먼저 세운 기록이 앞
	var limit: int = RANK_RUSH if key == "rush" or key == "maze" else RANK_BOSS
	if pos >= limit:
		return 0
	arr.insert(pos, e)
	if arr.size() > limit:
		arr.resize(limit)
	_records[key] = arr
	_save_records()
	return pos + 1


# 재도전·보스 러시 중 화면 위 시계
func _rush_clock_text() -> String:
	var cur: float = maxf(_boss_clock - BossScript.INTRO_TIME, 0.0) if _boss_clock_on else 0.0
	if bool(_rematch.get("rush", false)):
		var count: int = int(_rematch.get("count", 1))
		var left: int = Array(_rematch.get("queue", [])).size()
		var total: float = float(_rematch.get("total", 0.0)) + cur
		return "보스 러시  %d / %d     %s" % [count - left, count, _fmt_clock(total)]
	return "재도전     %s" % _fmt_clock(cur)


# 화면 위(HUD)에 한 번 재생하고 사라지는 pixelfx 이펙트. pos 는 화면 좌표
func _screen_fx(id: String, pos: Vector2) -> void:
	if _hud_layer == null:
		return
	var spr: AnimatedSprite2D = RoomScript.fx_make(id)
	if spr == null:
		return
	_hud_layer.add_child(spr)
	spr.position = pos
	spr.play()


func _on_record_board_closed() -> void:
	_warp_block_until = Time.get_ticks_msec() + 500


# 초 -> "1:23.4" (보스전 기록용)
func _fmt_clock(sec: float) -> String:
	var m: int = int(sec / 60.0)
	var r: float = sec - float(m) * 60.0
	return "%d:%04.1f" % [m, r]


# 수집률: 들어가 본 방, 상자와 조각, 숨은 상자, 쓰러뜨린 보스를 모두 같은 무게로 센다
func _collection_progress() -> Dictionary:
	return MapPainter.progress(_map_state())


# ---------------------------------------------------------------- 상점 (휴식처의 떠돌이 상인)
# 휴식처(세이브 석상과 워프 석상이 있는 방)에는 두 석상 사이에 상인이 선다. 지도 문자를 따로 쓰지 않는다
func _place_merchant() -> void:
	_shop_stand = Vector2.INF
	if _is_haven(current_room_id):
		return   # 은신처에서는 생존자들이 거래한다
	if room == null or room.kind != "hub" or room.save_stands.is_empty() or room.warp_stands.is_empty():
		return
	var s: Vector2 = room.save_stands[0]
	var w: Vector2 = room.warp_stands[0]
	var x: float = (s.x + w.x) * 0.5
	# 문과 겹치면 문에서 조금 떨어뜨린다
	for d in room.door_stands.keys():
		var dp: Vector2 = room.door_stands[d]
		if absf(dp.y - s.y) < 40.0 and absf(dp.x - x) < 72.0:
			x = dp.x + (72.0 if x >= dp.x else -72.0)
	_shop_stand = Vector2(x, s.y)
	var m := Merchant.new()
	m.position = Vector2(x, s.y + 28.0)   # 발밑(바닥 높이)
	room.add_child(m)


func _shop_near(p) -> bool:
	if _shop_stand == Vector2.INF:
		return false
	return absf(p.global_position.x - _shop_stand.x) < 40.0 and absf(p.global_position.y - _shop_stand.y) < 60.0


# 휴식처 구역이 깊을수록 더 좋은 장비를 판다. 파티가 쓸 수 없는 장비는 늘어놓지 않는다
# 목록: 소모품(어디서나) -> 이 구역 한정 상품(ITEMS 의 shop_zone, ★) -> 공통 장비
func _shop_stock() -> Array:
	var zone: int = int(RoomsData.ROOMS[current_room_id].get("zone", 1))
	var cap: float = ShopMenu.SCORE_CAP_BASE + ShopMenu.SCORE_CAP_PER_ZONE * float(zone - 1)
	var party: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			party.append(id)
	var groups := {}   # 무리(부위 + 무기/재질 종류) -> 고른 아이템 목록
	for k in PlayerScript.ITEMS.keys():
		var id: String = String(k)
		var it: Dictionary = PlayerScript.ITEMS[id]
		if int(it.get("drop", 0)) <= 0 or PlayerScript.item_score(id) > cap:
			continue
		if it.has("zone_min"):   # 후반 전리품은 적에게서만 얻는다
			continue
		if not PlayerScript.usable_by_any(party, id):
			continue
		var g: String = String(it["slot"]) + ":" + String(it.get("wtype", it.get("atype", "")))
		if not groups.has(g):
			groups[g] = []
		groups[g].append(id)
	var out: Array = []
	for g in groups.keys():
		var arr: Array = groups[g]
		arr.sort_custom(func(a, b): return PlayerScript.item_score(String(a)) > PlayerScript.item_score(String(b)))
		# 무리마다 가장 좋은 것 1개 (반지/귀걸이는 2개)
		var slot: String = String(PlayerScript.ITEMS[String(arr[0])]["slot"])
		var take: int = 2 if slot == "ring" or slot == "earring" else 1
		for i in range(mini(take, arr.size())):
			out.append(String(arr[i]))
	out.sort_custom(_shop_sort_less)
	# 이 구역 한정 상품 (다른 휴식처에서는 팔지 않는다)
	var local: Array = []
	for k in PlayerScript.ITEMS.keys():
		var lid: String = String(k)
		if int(PlayerScript.ITEMS[lid].get("shop_zone", 0)) == zone and PlayerScript.usable_by_any(party, lid):
			local.append(lid)
	local.sort_custom(_shop_sort_less)
	out = local + out
	# 맨 위에 소모품 ("use:" 로 시작하는 번호. 사면 가방이 아니라 물약 주머니로 들어간다)
	var uses: Array = []
	for cid in PlayerScript.POUCH_ORDER:
		if PlayerScript.consumable_open(String(cid), zone):   # 좋은 물약은 깊은 구역 휴식처부터 (CONSUMABLES "zone")
			uses.append("use:" + String(cid))
	return uses + out


func _shop_sort_less(a, b) -> bool:
	var sa: int = InvMenu.SLOT_ORDER.find(String(PlayerScript.ITEMS[a]["slot"]))
	var sb: int = InvMenu.SLOT_ORDER.find(String(PlayerScript.ITEMS[b]["slot"]))
	if sa != sb:
		return sa < sb
	return PlayerScript.item_score(String(a)) < PlayerScript.item_score(String(b))


func _open_shop(p, stock: Array = []) -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	var roster: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			roster.append(id)
	var top_lv := 1
	var levels := {}
	for a in _actives():
		top_lv = maxi(top_lv, int(a.level))
		levels[a.char_id] = int(a.level)
	for id in roster:
		if not levels.has(id):
			levels[id] = top_lv
	_prompt_label.visible = false
	RoomScript.sfx("ui_ok")   # 효과음
	ShopMenu.zone = int(RoomsData.ROOMS[current_room_id].get("zone", 1))   # 물약 값 (구역마다 오름)
	_shop_menu.open(self, stock if not stock.is_empty() else _shop_stock(), roster, String(p.char_id), levels, _actives(), _bag, BAG_MAX)


func _on_shop_closed() -> void:
	_warp_block_until = Time.get_ticks_msec() + 500


func _save_game(sp: Vector2) -> void:
	_save_room_id = current_room_id
	_save_pos = sp
	for p in _actives():
		if p.is_down:
			p.revive_at(sp, 1.0)  # 쉬면 쓰러진 동료도 일어난다
		else:
			p.restore_full()
	_respawn_enemies()  # 쉬면 적이 다시 나타난다
	RoomScript.sfx("save")   # 효과음
	if _write_save_file():
		_show_message("Game Saved  (HP restored)")


# ---------------------------------------------------------------- 파일 세이브 / 로드
# 저장하는 것: 세이브 지점(방, 위치), 1번 플레이어 캐릭터/레벨/경험치, 캐릭터별 장비, 가방,
# 합류한 동료, 능력, 그림자 조각, 들어가 본 방, 찾은 워프 룸, 먹은 상자, 부순 벽, 쓰러뜨린 보스, 본 대화
func _write_save_file() -> bool:
	var gear := {}
	for cid in PlayerScript.GEAR.keys():
		gear[cid] = PlayerScript.GEAR[cid].duplicate()
	var p1 = players[0]
	var p1_char := "arden"
	var p1_level := 1
	var p1_xp := 0
	if p1 != null:
		p1_char = String(p1.char_id)
		p1_level = int(p1.level)
		p1_xp = int(p1.xp)
	var data := {
		"version": SAVE_VERSION,
		"room": _save_room_id,
		"pos": [_save_pos.x, _save_pos.y],
		"p1": {"char": p1_char, "level": p1_level, "xp": p1_xp},
		"gear": gear,
		"presets": PlayerScript.presets_save_data(),   # 장비 프리셋
		"bag": _bag.duplicate(),
		"unlocked": _unlocked.duplicate(),
		"abilities": _party_abilities.duplicate(),
		"shards": _shards,
		"diary": _diary.duplicate(),   # 왕의 일기장
		"map_pins": _map_pins.duplicate(true),   # 지도 핀과 메모
		"trials": _trials.duplicate(true),   # 시련의 방 기록
		"visited": _visited.duplicate(),
		"warps": _warps.duplicate(),
		"collected": _collected.duplicate(),
		"broken": _broken.duplicate(),
		"cleared": _cleared.duplicate(),
		"seen": _seen.duplicate(),
		"npc": _npc_save_data(),   # 생존자 / 의뢰
		"gold": gold,
		"hearts": PlayerScript.HEARTS,
		"subs": PlayerScript.SUBS.duplicate(),
		"pouch": PlayerScript.POUCH.duplicate(),
		"max_ups": PlayerScript.MAX_UPS.duplicate(),
		"mats": PlayerScript.MATS.duplicate(),   # 대장간 재료
		"bestiary": _dex.duplicate(true),   # 몬스터 도감
		"play_time": _play_time,
		"boss_times": _boss_times.duplicate(),
		"rush_best": _rush_best,
		"ng": _ng,   # 회차 - 1
		"difficulty": PlayerScript.DIFFICULTY,   # 난이도 (0 쉬움 / 1 보통 / 2 어려움)
		"curse": {"zone": _curse_zone, "left": _curse_left, "next": _curse_next, "kills": _curse_kills, "last": _curse_last},
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		_show_message("Save FAILED  (%s)" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


# 세이브 파일이 있으면 읽어서 진행 상황을 되돌린다. 없거나 깨졌으면 false (새 게임)
func _read_save_file() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file is broken, starting a new game: " + SAVE_PATH)
		return false
	var d: Dictionary = parsed
	var rid: String = String(d.get("room", START_ROOM))
	if not RoomsData.ROOMS.has(rid):
		push_warning("Save room not found, starting a new game: " + rid)
		return false
	_save_room_id = rid
	_save_pos = Vector2.ZERO
	var pa = d.get("pos", [])
	if pa is Array and pa.size() >= 2:
		_save_pos = Vector2(float(pa[0]), float(pa[1]))

	var p1d = d.get("p1", {})
	if p1d is Dictionary:
		_loaded_p1 = p1d

	# 캐릭터별 장비 (없어진 아이템 번호는 빈칸으로)
	var gd = d.get("gear", {})
	if gd is Dictionary:
		for cid in gd.keys():
			if not PlayerScript.CHARS.has(String(cid)) or not (gd[cid] is Dictionary):
				continue
			var src: Dictionary = gd[cid]
			var slots: Dictionary = PlayerScript.gear_of(String(cid))
			for k in PlayerScript.EQUIP_KEYS:
				if not src.has(k):
					continue
				var item: String = String(src[k])
				if item == "" or PlayerScript.ensure_item(item):   # 강화품(번호+N)은 여기서 ITEMS 에 넣는다
					slots[k] = item

	_bag.clear()
	var bd = d.get("bag", [])
	if bd is Array:
		for item in bd:
			if PlayerScript.ensure_item(String(item)) and _bag.size() < BAG_MAX:
				_bag.append(String(item))
	PlayerScript.presets_load(d.get("presets", {}))   # 장비 프리셋

	var ud = d.get("unlocked", [])
	if ud is Array:
		_unlocked.clear()
		for id in ROSTER:
			if ud.has(id):
				_unlocked.append(id)
		if _unlocked.is_empty():
			_unlocked.append("arden")

	var ad = d.get("abilities", {})
	if ad is Dictionary:
		for k in _party_abilities.keys():
			_party_abilities[k] = bool(ad.get(k, false))

	_shards = clampi(int(d.get("shards", 0)), 0, SHARD_TOTAL)
	_diary = _true_set(d.get("diary", {}))   # 왕의 일기장 (옛 세이브에는 없다)
	_map_pins = {}   # 지도 핀과 메모 (옛 세이브에는 없다)
	var mp = d.get("map_pins", {})
	if mp is Dictionary:
		for pk in mp.keys():
			var pv = mp[pk]
			if pv is Dictionary and RoomsData.ROOMS.has(String(pk)):
				_set_map_pin(String(pk), int(pv.get("icon", 0)), String(pv.get("note", "")))
	var td = d.get("trials", {})
	_trials = td if td is Dictionary else {}   # 시련의 방 기록
	gold = maxi(int(d.get("gold", 0)), 0)
	_visited = _true_set(d.get("visited", {}))
	_collected = _true_set(d.get("collected", {}))
	_broken = _true_set(d.get("broken", {}))
	_cleared = _true_set(d.get("cleared", {}))
	_seen = _true_set(d.get("seen", {}))
	var npc_d = d.get("npc", {})
	if npc_d is Dictionary:
		_npc_load_data(npc_d)   # 생존자 / 의뢰 (옛 세이브에는 없다)
	PlayerScript.HEARTS = clampi(int(d.get("hearts", PlayerScript.HEART_START)), 0, PlayerScript.HEART_MAX)
	PlayerScript.SUBS.clear()
	var sd = d.get("subs", {})
	if sd is Dictionary:
		for cid in sd.keys():
			var sid: String = String(sd[cid])
			if PlayerScript.CHARS.has(String(cid)) and PlayerScript.SUBWEAPONS.has(sid):
				PlayerScript.SUBS[String(cid)] = sid
	_play_time = maxf(float(d.get("play_time", 0.0)), 0.0)
	PlayerScript.DIFFICULTY = clampi(int(d.get("difficulty", _opt_diff)), 0, PlayerScript.DIFFICULTIES.size() - 1)   # 옛 세이브는 설정의 기본값
	_boss_times.clear()
	var btd = d.get("boss_times", {})
	if btd is Dictionary:
		for k in btd.keys():
			if BossScript.BOSSES.has(String(k)) and float(btd[k]) > 0.0:
				_boss_times[String(k)] = float(btd[k])
	_rush_best = maxf(float(d.get("rush_best", 0.0)), 0.0)
	_ng = clampi(int(d.get("ng", 0)), 0, 99)
	_curse_load(d.get("curse", {}))
	# 물약 주머니와 생명/마나의 결정 (옛 세이브에는 없다: 시작 물약 그대로)
	var pd = d.get("pouch", null)
	if pd is Dictionary:
		PlayerScript.POUCH.clear()
		for k in pd.keys():
			var cid: String = String(k)
			if PlayerScript.CONSUMABLES.has(cid):
				PlayerScript.POUCH[cid] = clampi(int(pd[k]), 0, int(PlayerScript.CONSUMABLES[cid]["max"]))
	var md = d.get("max_ups", {})
	if md is Dictionary:
		PlayerScript.MAX_UPS = {"hp": maxi(int(md.get("hp", 0)), 0), "mp": maxi(int(md.get("mp", 0)), 0)}
	var matd = d.get("mats", {})
	if matd is Dictionary:
		PlayerScript.MATS = {}
		for k in matd.keys():
			if PlayerScript.MATERIALS.has(String(k)):
				PlayerScript.MATS[String(k)] = clampi(int(matd[k]), 0, PlayerScript.MAT_MAX)
	_dex_load(d.get("bestiary", {}))   # 몬스터 도감 (옛 세이브에는 없다: 가진 장비·재료로 채운다)

	_warps.clear()
	var wd = d.get("warps", [])
	if wd is Array:
		for id in wd:
			var wid: String = String(id)
			if RoomsData.ROOMS.has(wid) and not _warps.has(wid):
				_warps.append(wid)
	return true


# 저장해 둔 "키: true" 사전을 다시 만든다
func _true_set(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v.keys():
			if bool(v[k]):
				out[String(k)] = true
	return out


# 1번 플레이어의 캐릭터/레벨/경험치를 되돌린다 (체력과 마나는 가득)
func _apply_p1_save(p) -> void:
	var lv: int = clampi(int(_loaded_p1.get("level", 1)), 1, PlayerScript.MAX_LEVEL)
	p.level = lv
	p.xp = maxi(int(_loaded_p1.get("xp", 0)), 0)
	var cid: String = String(_loaded_p1.get("char", "arden"))
	if PlayerScript.CHARS.has(cid) and _unlocked.has(cid):
		p.set_character(cid)
	p.recalc_stats()
	p.restore_full()
	p._emit_xp()
	_set_name(p)


# F9 두 번: 세이브 파일을 지우고 처음부터
func _request_new_game() -> void:
	var now: int = Time.get_ticks_msec()
	if now > _new_game_confirm_until:
		_new_game_confirm_until = now + 3000
		_show_message("Press F9 again to ERASE the save and start a new game")
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	PlayerScript.GEAR.clear()
	PlayerScript.presets_clear()
	PlayerScript.SUBS.clear()
	PlayerScript.HEARTS = PlayerScript.HEART_START
	PlayerScript.reset_pouch()   # 물약 주머니, 생명/마나의 결정
	_skip_title = true   # 다시 불러온 뒤 타이틀 없이 바로 새 게임
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_player_died(slot: int) -> void:
	var p = players[slot - 1]
	if p == null:
		return
	p.down()
	if _alive().is_empty():
		_party_wipe()
	else:
		_revive_later(slot)


# 동료가 살아 있으면 잠시 뒤 그 옆에서 절반 체력으로 되살아난다
func _revive_later(slot: int) -> void:
	await get_tree().create_timer(REVIVE_TIME).timeout
	while _transitioning:
		await get_tree().process_frame
	var p = players[slot - 1]
	if p == null or not p.is_down:
		return
	var alive: Array = _alive()
	if alive.is_empty():
		return
	p.revive_at(alive[0].global_position + Vector2(0, -10), 0.5)
	_show_message("P%d revived" % slot)


# 귀환 두루마리 (player.gd CONSUMABLES "return_scroll"): 파티 모두 마지막 세이브 지점(휴식처)으로.
# 보스전·결투장·보스 재도전 중, 방을 옮기는 중, 이미 그 방이면 쓰지 않는다 (false 면 두루마리가 줄지 않는다)
func use_return_scroll(who) -> bool:
	var why := ""
	if _transitioning:
		why = "지금은 쓸 수 없습니다"
	elif _boss_clock_on:
		why = "보스와 싸우는 중에는 쓸 수 없습니다"
	elif not _rematch.is_empty():
		why = "보스 재도전 중에는 쓸 수 없습니다"
	elif room != null and int(room.get("_arena_state")) == 1:
		why = "결투장이 닫혀 있어 쓸 수 없습니다"
	elif current_room_id == _save_room_id:
		why = "이미 마지막으로 저장한 휴식처입니다"
	if why != "":
		_show_message(_tag(who.player_id) + "귀환 두루마리: " + why)
		return false
	_recall_to_save()
	return true


func _recall_to_save() -> void:
	_transitioning = true
	_prompt_label.visible = false
	for p in _actives():
		p.set_physics_process(false)
		if not p.is_down:
			RoomScript.fx_spawn_at(room, "recall_out", p.global_position + Vector2(0, 28))   # 빛으로 흩어짐 (pixelfx arcane/blink-out 푸른 빛)
	RoomScript.sfx("warp")
	_show_message("귀환 두루마리  - %s(으)로 돌아갑니다" % String(RoomsData.ROOMS.get(_save_room_id, {}).get("name", "")))
	await get_tree().create_timer(0.45).timeout
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	await tw.finished
	_load_room(_save_room_id, "P")
	if _save_pos != Vector2.ZERO:
		_place_players(_save_pos)
	var alive: Array = _alive()
	if alive.size() > 0:
		_update_camera(alive)
	cam.reset_smoothing()
	for p in alive:
		RoomScript.fx_spawn_centered(room, "blink", p.global_position + Vector2(0, 20))   # 도착 반짝임
	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.35)
	await tw2.finished
	for p in _alive():
		p.set_physics_process(true)
	_transitioning = false


# 모두 쓰러지면 마지막 세이브 지점에서 다시 시작한다
func _party_wipe() -> void:
	if _transitioning:
		return
	_transitioning = true
	_boss_clock_on = false
	if not _rematch.is_empty():
		_rematch.clear()   # 재도전 중 전멸: 잃는 것 없이 세이브 지점으로
		_show_message("재도전 실패...  다시 도전해 보세요")
	if current_room_id == MAZE_ROOM:
		_show_message(_maze_end())   # 그림자 미궁에서 전멸: 주운 것은 그대로, 도달한 층을 기록하고 세이브 지점으로
	_prompt_label.visible = false
	for p in _actives():
		p.set_physics_process(false)

	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	await tw.finished

	_load_room(_save_room_id, "P")
	for p in _actives():
		p.revive()
	_place_players(_save_pos)
	var alive: Array = _alive()
	if alive.size() > 0:
		_update_camera(alive)
	cam.reset_smoothing()

	var tw2 := create_tween()
	tw2.tween_property(_fade, "color:a", 0.0, 0.4)
	await tw2.finished

	for p in _alive():
		p.set_physics_process(true)
	_transitioning = false


# ---------------------------------------------------------------- 왕의 일기장 (수집 요소)
# 성 곳곳에 빛의 왕이 남긴 일기장 12장이 떠 있다. 주우면 바로 읽기 창이 열리고, B 키로 언제든 다시 읽는다.
# 장 번호는 이야기 순서. room = 놓인 방, cell = [칸x, 칸y] (빈칸, 바로 아래가 벽이나 발판). 세이브 키 "diary" (장 번호 문자열 -> true)
# 모두 모으면 엔딩 대화 뒤에 일기의 마지막 이야기가 이어진다 (DIARY_ENDING)
# 방 꾸밈(room.gd "방 꾸밈")을 두지 않을 칸: 일기장 쪽, 시련 제단·룬·적 나오는 자리, NPC 자리
func _decor_avoid_cells(id: String) -> Array:
	var out: Array = []
	for pg in DIARY_PAGES:
		if String(pg.get("room", "")) == id:
			out.append(pg["cell"])
	if TRIALS.has(id):
		var tr: Dictionary = TRIALS[id]
		if tr.has("altar"):
			out.append(tr["altar"])
		for k in ["runes", "spawns"]:
			for cell in tr.get(k, []):
				out.append(cell)
	for nid in NPCS:
		var npc: Dictionary = NPCS[nid]
		if String(npc.get("room", "")) == id:
			out.append(npc["cell"])
		if id == "haven" and npc.has("haven"):
			out.append(npc["haven"])
	return out


const DIARY_PAGES := [
	{"room": "tut3", "cell": [38, 3], "title": "첫 주",
		"text": "회색 역병의 첫해, 봄.\n\n이번 주에만 마을 셋이 조용해졌다. 그 병은 먼저 숨을 앗고, 다음엔 얼굴빛을, 마지막엔 이름을 앗아 간다.\n\n의원들은 참으라고만 한다. 내게는 더 참을 힘이 없다. 피난 오는 이들에게 성문을 모두 열라 명했다. 내가 왕으로 있는 한, 이 성에서 쫓겨나는 자는 없을 것이다."},
	{"room": "hall1", "cell": [6, 5], "title": "대전",
		"text": "대전을 병실로 바꾸었다. 이제 촛불보다 침상이 더 많다.\n\n근위대장은 무릎 위에 검을 올려놓은 채 계단에서 잠든다. 강철로 열병을 막을 수 있다는 듯이. 쉬라고 했더니, 왕이 홀로 죽은 이를 헤아려서는 안 된다고 답했다.\n\n그가 나보다 나은 사람이다."},
	{"room": "cata1", "cell": [12, 4], "title": "가득 찬 묘지",
		"text": "지하 묘지가 가득 찼다. 묘지기가 나머지는 어디에 묻어야 하느냐고 물었지만, 나는 답하지 못했다.\n\n오늘 저녁 식탁에서 마렌이 기침을 했다. 그 아이는 웃으며 먼지 때문이라고 했다.\n\n내 딸은 한 번도 내게 거짓말을 제대로 해낸 적이 없다."},
	{"room": "cata2", "cell": [7, 13], "title": "아래에서 들린 목소리",
		"text": "왕실 묘지 아래에는 할아버지 때부터 봉인된 옛 우물이 있다. 오늘 밤, 그 우물이 말을 했다.\n\n그것은 내 이름도, 그 아이의 이름도 알고 있었다. 그것이 말했다. \"네가 결코 쓰지 않을 것을 내게 다오. 그러면 이 성벽 안에서는 아무도 죽지 않으리라.\"\n\n나는 입 다물라고 했다. 싫다고는 하지 않았다."},
	{"room": "clock1", "cell": [36, 5], "title": "헤아림",
		"text": "시계탑지기가 말하길, 어젯밤 큰 종이 한 시간을 건너뛰었다고 한다.\n\n나는 마렌의 머리맡에 앉아 새벽까지 그 아이의 숨을 헤아렸다. 전날 밤보다 적었다.\n\n왕은 많은 것을 저울에 달아야 한다. 그런데 내 저울에는 이제 하나밖에 올라가지 않는다."},
	{"room": "aq2", "cell": [5, 6], "title": "검은 물",
		"text": "우물이 저수조와 만나는 곳까지 내려갔다. 목소리는 내 영원을 달라고 했다. 내 안식, 내 죽음, 그 뒤에 오는 고요를.\n\n공정한 값이라 생각했다. 죽은 자에게 안식이 무슨 소용인가?\n\n나는 검은 물 위에 내 피로 이름을 적었다. 물은 그 글씨를 삼키고, 놓아주지 않았다."},
	{"room": "lib1", "cell": [24, 5], "title": "아무도 죽지 않았다",
		"text": "효험이 있었다. 사십 일 동안 아무도 죽지 않았다.\n\n병자는 낫지 않지만 죽지도 않는다. 늙은이는 더 늙지 않는다. 촛불은 타들어 가지 않는다.\n\n사서가 종잇장처럼 하얗게 질려 나를 찾아왔다. 금서 서가의 모든 책이 이제 같은 쪽에서 끝난다고 했다. 내 계약서가 적힌 쪽에서."},
	{"room": "pris1", "cell": [12, 3], "title": "성문을 닫아라",
		"text": "성벽 밖으로 말을 달린 이들은 국경 표석에 닿기도 전에 먼지가 된다. 그 약속은 이 성벽 안에서만 지켜진다.\n\n오늘 나는 성문을 봉하라 명하고, 간수장에게 아무도 내보내지 말라 일렀다.\n\n나는 그것을 자비라 불렀다. 백성은 감옥이라 부른다. 어쩌면 둘 다 옳을 것이다."},
	{"room": "bar2", "cell": [34, 6], "title": "녹슨 맹세",
		"text": "흑기사들은 여전히 연병장에서 훈련한다. 이제 그들 중 누구도 잠들지 않는데도.\n\n단장이 자신들이 지키는 것이 무엇이냐고 물었다. 나는 그것이 그림자이며, 그 그림자가 바로 나라고 말할 수 없었다.\n\n왕관을 지키겠다던 그들의 맹세가 그들을 왕관에 묶어 버렸다."},
	{"room": "wall1", "cell": [28, 4], "title": "날개가 돋았다",
		"text": "내 그림자가 더는 나를 따라오지 않는다. 밤이면 홀로 성벽 위를 걷더니, 오늘 밤엔 날개가 돋았다.\n\n병사들은 그것을 비룡이라 부른다. 종탑 위를 맴도는 그것을 보며, 내 심장이 그 날갯짓에 맞춰 뛰는 것을 느꼈다.\n\n내가 바랐던 모든 것을, 이제 그것이 제 것인 양 두르고 있다."},
	{"room": "wall2", "cell": [24, 6], "title": "마렌",
		"text": "오늘 마렌이 나를 찾아왔다. 그 아이는 다시 건강해졌지만, 더는 자라지 않는다.\n\n왜 종탑 위로는 해가 뜨지 않느냐고 물었다. 나는 겨울이라서라고 답했다. 다섯 해째 이어지는 겨울이라고.\n\n이 모든 일은 그 아이 때문에 시작되었는데, 이제 나는 그 아이를 차마 바라볼 수가 없다."},
	{"room": "throne1", "cell": [35, 5], "title": "다섯 조각",
		"text": "그것이 내게 남은 것을 갉아먹는 것이 느껴진다. 오늘 밤 그것이 잠든 사이, 나는 그것을 다섯 조각으로 찢어 내 오랜 벗들이 지키는 곳에 숨겼다.\n\n이 글을 읽는 그대가 성 밖에서 왔다면, 아직 되돌릴 수 있다. 조각을 모아 내게 가져오라.\n\n나는 백성에게 아침을 약속했다. 그 약속을 지키게 해 다오."},
]
# 일기장 12장을 모두 모았을 때 엔딩 대화 뒤에 이어지는 이야기
const DIARY_ENDING := [
	["리젤", "왕의 일기를 전부 모았어. …그는 끝까지 딸과 백성을 지키려 했던 거야."],
	["보르크", "암행대장님이 마지막까지 왕 곁을 지킨 이유를 이제야 알겠군."],
	["이안", "이번엔 보물보다 무거운 걸 주웠네."],
	["내레이션", "마지막 장 뒷면에는 작은 글씨가 남아 있었다. \"마렌에게. 아침이 오면 창을 열어 다오.\""],
]
var _diary: Dictionary = {}     # 주운 일기장 (장 번호 문자열 -> true)
var _diary_view = null


func _diary_count() -> int:
	return _diary.size()


# 이 방에 놓인, 아직 줍지 않은 일기장을 띄운다 (_load_room 끝에서 부른다)
func _spawn_diary_pages(id: String) -> void:
	for i in range(DIARY_PAGES.size()):
		var pg: Dictionary = DIARY_PAGES[i]
		if String(pg["room"]) != id or _diary.has(str(i)):
			continue
		var cell: Array = pg["cell"]
		var pos := Vector2(float(cell[0]) * RoomScript.TILE + RoomScript.TILE / 2.0, float(cell[1]) * RoomScript.TILE + RoomScript.TILE / 2.0)
		_spawn_pickup("diary", str(i), pos, "")


# 일기장을 주웠다: 세고, 반짝이고, 그 장을 바로 펼친다
func _collect_diary(pk, who) -> void:
	var idx: int = int(String(pk.id))
	if idx < 0 or idx >= DIARY_PAGES.size():
		return
	_diary[str(idx)] = true
	RoomScript.fx_spawn_centered(room, "diary_collect", pk.global_position)   # 보랏빛 반짝임 (pixelfx)
	RoomScript.sfx("level_up", 0.8, -4.0)
	_show_message(_tag(who.player_id) + "왕의 일기  %d / %d  -  \"%s\"   (B: 다시 읽기)" % [_diary_count(), DIARY_PAGES.size(), String(DIARY_PAGES[idx]["title"])])
	_open_diary.call_deferred(idx)
	_chaos_awaken_check.call_deferred()   # 숨겨진 진보스: 일기·조각을 다 모았으면 우물이 깨어난다


# ---------------------------------------------------------------- 숨겨진 진보스 (혼돈의 목소리)
# 왕실 묘지(cata2)의 옛 우물(문 정보 "well": true)은 왕의 일기 12장과 그림자 조각 5개를 모두 모으면 열린다.
# 우물 아래 chaoswell 방에 진보스 chaos(boss.gd). 처음 조건이 채워지면 한 번 알린다 (_seen "chaos_awake")
func _chaos_open() -> bool:
	return _diary_count() >= DIARY_PAGES.size() and _shards >= SHARD_TOTAL


func _chaos_awaken_check() -> void:
	if not _chaos_open() or _seen.has("chaos_awake"):
		return
	_seen["chaos_awake"] = true
	if room != null:
		room.well_open = true
		room.queue_redraw()
		var alive: Array = _alive()
		if alive.size() > 0:
			RoomScript.fx_spawn_at(room, "chaos_seal", alive[0].global_position + Vector2(0.0, -40.0), false, 1.0)   # 자홍 봉인 문양이 타오르다 부서진다 (pixelfx)
	RoomScript.sfx("boss_roar", 0.6, -8.0)
	_shake_camera(5.0, 0.8)
	_show_message("어딘가 깊은 곳에서 목소리가 깨어났다…  왕실 묘지(Royal Crypt)의 옛 우물 봉인이 풀렸다")


# 문을 지나도 되는지: 봉인된 우물이면 모자란 것을 알려 주고, 진보스와 싸우는 동안에는 돌아가는 문도 막는다
func _chaos_door_ok(info: Dictionary) -> bool:
	if bool(info.get("well", false)) and not _chaos_open():
		RoomScript.sfx("ui_move", 0.6)
		var alive: Array = _alive()
		if room != null and alive.size() > 0:
			RoomScript.fx_spawn_at(room, "chaos_seal", room.door_stands.get(_door_near(alive[0]), alive[0].global_position), false, 0.7)
		_show_message("사슬로 봉인된 옛 우물. 밑바닥에서 무언가가 속삭인다…  (왕의 일기 %d / %d,  그림자 조각 %d / %d)" % [
			_diary_count(), DIARY_PAGES.size(), _shards, SHARD_TOTAL])
		return false
	if room != null and room.boss_id == "chaos" and _boss_clock_on:
		_show_message("목소리가 문을 붙들고 있다! 먼저 쓰러뜨려야 한다")
		return false
	return true


# 일기장 창 열기. page 가 -1 이면 마지막으로 고른 장 (처음엔 가장 앞 장)
func _open_diary(page: int = -1) -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	RoomScript.sfx("ui_ok")
	_diary_view.open(DIARY_PAGES, _diary, page, ZONE_NAMES, RoomsData.ROOMS)


# ---------------------------------------------------------------- 시련의 방 (조건이 붙은 도전과 보상)
# 성 곳곳의 방 바닥에 붉은 룬 제단이 있다. 제단 앞에서 E 를 누르면 시련이 시작된다.
#   종류: "slay" 소환되는 적을 모두 쓰러뜨리기(웨이브), "runes" 방 곳곳의 금빛 룬을 모두 밟기
#   조건: "time" 제한 시간(초, 0 이면 없음), "nohit" 한 대라도 맞으면 실패
# 시련을 시작하면 그 방의 보통 적은 물러난다(방에 다시 들어오면 돌아온다). 방을 나가거나 전멸하면 실패.
# 처음 깨면 제단 위에 보상(상자 또는 생명/마나의 결정, 키 "trial:<방>")이 놓이고, 다시 깨면 골드와 하트를 준다.
# 기록은 세이브 키 "trials" (방 -> {"done": true, "best": 초}). 이펙트는 pixelfx 시트 trial_altar/trial_goal/trial_start/trial_clear/trial_fail.
# cell 은 [칸x, 칸y] 로 바로 아래가 벽이나 발판인 빈칸. waves 는 웨이브마다 [몬스터 종류...], spawns 는 나올 칸 [칸x, 칸y] (돌아가며 쓴다)
const TRIALS := {
	"hall2": {"title": "칼날의 시련", "type": "slay", "time": 45.0, "nohit": false, "altar": [22, 18],
		"waves": [["soldier", "soldier", "grunt"], ["soldier", "archer", "soldier", "thief"]],
		"spawns": [[15, 18], [30, 18], [36, 18], [44, 18]], "reward": "mana_ring"},
	"cata2": {"title": "무결의 시련", "type": "slay", "time": 0.0, "nohit": true, "altar": [30, 18],
		"waves": [["skeleton", "skeleton"], ["ghoul", "bonethrower", "skeleton"]],
		"spawns": [[12, 18], [42, 18], [26, 18], [36, 18]], "reward": "hp_up"},
	"clock2": {"title": "질주의 시련", "type": "runes", "time": 40.0, "nohit": false, "altar": [32, 18],
		"runes": [[40, 11], [18, 11], [6, 15], [11, 8], [16, 5]], "reward": "clock_gear"},
	"lib2": {"title": "마도의 시련", "type": "slay", "time": 60.0, "nohit": false, "altar": [21, 18],
		"waves": [["acolyte", "mage", "acolyte"], ["spellblade", "mage", "specter"], ["spellblade", "acolyte", "mage", "specter"]],
		"spawns": [[10, 18], [42, 18], [22, 18], [32, 18]], "reward": "scholar_ring"},
	"pris2": {"title": "철창의 시련", "type": "slay", "time": 75.0, "nohit": true, "altar": [34, 18],
		"waves": [["guard", "prisoner"], ["crossbow", "guard", "shieldbearer"]],
		"spawns": [[8, 18], [42, 18], [24, 18], [38, 18]], "reward": "phoenix_charm"},
	"wall1": {"title": "폭풍의 시련", "type": "runes", "time": 50.0, "nohit": true, "altar": [11, 18],
		"runes": [[9, 13], [22, 13], [44, 10], [33, 7], [12, 4]], "reward": "dragon_fang"},
}
const TRIAL_REPEAT_GOLD := 40   # 다시 깼을 때 골드 = 이것 x 구역
const TRIAL_REPEAT_HEARTS := 3
var _trials: Dictionary = {}       # 방 -> {"done": true, "best": 초}
var _trial_id: String = ""         # 지금 이 방의 시련 ("" 이면 없음)
var _trial_on: bool = false        # 진행 중
var _trial_t: float = 0.0          # 흐른 시간
var _trial_wave: int = 0
var _trial_foes: int = 0           # 이번 웨이브에서 남은 적
var _trial_marks: Array = []       # 남은 룬 [{"pos": 발밑, "spr": 스프라이트}]
var _trial_hp: Dictionary = {}     # 플레이어 번호 -> 지난 체력 (맞았는지 보려고)
var _trial_altar_spr = null
var _trial_label: Label = null


func _trial_cell_foot(cell: Array) -> Vector2:
	# 칸 바닥 가운데 (그 칸 아래 줄이 바닥)
	return Vector2(float(cell[0]) * RoomScript.TILE + RoomScript.TILE / 2.0, float(int(cell[1]) + 1) * RoomScript.TILE)


func _trial_altar_pos() -> Vector2:
	return _trial_cell_foot(TRIALS[_trial_id]["altar"])


# 방에 들어올 때 (_load_room 끝). 이 방에 시련이 있으면 제단을 놓고, 진행 중이던 시련은 실패로 끝난다
func _trial_on_enter(id: String) -> void:
	if _trial_on:
		_trial_on = false
		_show_message("시련 실패...  (방을 떠났다)")
	_trial_marks.clear()
	_trial_altar_spr = null
	_trial_id = id if TRIALS.has(id) else ""
	if _trial_label == null and _hud_layer != null:
		_trial_label = Label.new()
		_trial_label.position = Vector2(336, 66)   # 저주 띠(40) 바로 아래
		_trial_label.size = Vector2(480, 24)
		_trial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_trial_label.add_theme_font_size_override("font_size", 16)
		_trial_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.55))
		_trial_label.add_theme_color_override("font_outline_color", Color(0.12, 0.0, 0.02))
		_trial_label.add_theme_constant_override("outline_size", 4)
		_hud_layer.add_child(_trial_label)
	if _trial_label != null:
		_trial_label.visible = false
	if _trial_id == "":
		return
	_trial_altar_spr = RoomScript.fx_spawn_at(room, "trial_altar", _trial_altar_pos(), false, 0.6)   # 붉은 룬 제단 (pixelfx 고리)
	if _trial_altar_spr != null:
		_trial_altar_spr.z_index = 0   # 플레이어 뒤, 방 그림 위
	# 처음 깼는데 보상을 아직 안 주웠으면 다시 놓아 둔다
	var key: String = "trial:" + _trial_id
	if bool(_trials.get(_trial_id, {}).get("done", false)) and not _collected.has(key):
		_trial_place_reward()


# 제단 앞에 서 있나
func _trial_altar_near(p) -> bool:
	if _trial_id == "" or _trial_on or room == null:
		return false
	var d: Vector2 = p.global_position - _trial_altar_pos()
	return absf(d.x) < 44.0 and d.y > -72.0 and d.y < 8.0


func _trial_prompt() -> String:
	var t: Dictionary = TRIALS[_trial_id]
	var goal: String = "적을 모두 쓰러뜨려라" if String(t["type"]) == "slay" else "룬 %d개를 모두 밟아라" % (t["runes"] as Array).size()
	var cond := PackedStringArray()
	if float(t["time"]) > 0.0:
		cond.append("%d초 안에" % int(t["time"]))
	if bool(t["nohit"]):
		cond.append("한 대도 맞지 말고")
	var best: String = ""
	if _trials.has(_trial_id):
		best = "   (최고 %s)" % _fmt_clock(float(_trials[_trial_id].get("best", 0.0)))
	return "E: %s  -  %s%s%s" % [String(t["title"]), " ".join(cond) + " " if cond.size() > 0 else "", goal, best]


func _trial_start() -> void:
	var t: Dictionary = TRIALS[_trial_id]
	_trial_on = true
	_trial_t = 0.0
	_trial_wave = 0
	_trial_foes = 0
	_trial_hp.clear()
	for p in _actives():
		_trial_hp[p.player_id] = p.hp
	# 방의 보통 적은 물러난다 (방에 다시 들어오면 돌아온다)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.has_method("set_taunt") and not e.has_method("apply_stun"):
			continue   # 보스는 건드리지 않는다
		RoomScript.fx_spawn_centered(room, "enemy_death", e.global_position)
		e.remove_from_group("enemies")
		e.queue_free()
	RoomScript.fx_spawn_at(room, "trial_start", _trial_altar_pos(), false, 0.7)   # 핏빛 마력 폭발 (pixelfx)
	RoomScript.sfx("level_up", 0.6, -2.0)
	_shake_camera(4.0, 0.25)
	if String(t["type"]) == "slay":
		_trial_spawn_wave()
	else:
		for c in t["runes"]:
			var pos: Vector2 = _trial_cell_foot(c)
			var spr = RoomScript.fx_spawn_at(room, "trial_goal", pos, false, 0.35)   # 금빛 룬 고리 (pixelfx)
			if spr != null:
				spr.z_index = 0
			_trial_marks.append({"pos": pos, "spr": spr})
	_show_message("%s 시작!" % String(t["title"]))


func _trial_spawn_wave() -> void:
	var t: Dictionary = TRIALS[_trial_id]
	var wave: Array = t["waves"][_trial_wave]
	var spawns: Array = t["spawns"]
	for i in range(wave.size()):
		var c: Array = spawns[i % spawns.size()]
		var foot: Vector2 = _trial_cell_foot(c) + Vector2(floorf(float(i) / float(spawns.size())) * 24.0, -20.0)   # room.gd 적 자리와 같은 높이
		_spawn_enemy({"pos": foot, "variant": String(wave[i]), "elite": false})
		var e = room.get_child(room.get_child_count() - 1)   # 방금 _spawn_enemy 가 붙인 적
		if e != null and e.has_signal("killed"):
			e.killed.connect(_trial_on_foe_killed)
			_trial_foes += 1
		RoomScript.fx_spawn_centered(room, "blink", foot + Vector2(0, -16))
	if _trial_wave > 0:
		_show_message("웨이브 %d / %d" % [_trial_wave + 1, (t["waves"] as Array).size()])


func _trial_on_foe_killed(_pos: Vector2, _xp: int) -> void:
	if not _trial_on:
		return
	_trial_foes -= 1
	if _trial_foes > 0:
		return
	_trial_wave += 1
	if _trial_wave >= (TRIALS[_trial_id]["waves"] as Array).size():
		_trial_end(true)
	else:
		_trial_spawn_wave.call_deferred()


# 매 물리 프레임 (_physics_process). 시간, 맞았는지, 룬을 밟았는지 본다
func _trial_tick(delta: float) -> void:
	if not _trial_on or room == null or _transitioning:
		return
	var t: Dictionary = TRIALS[_trial_id]
	_trial_t += delta
	var limit: float = float(t["time"])
	if limit > 0.0 and _trial_t >= limit:
		_trial_end(false, "시간 초과")
		return
	for p in _actives():
		var last: int = int(_trial_hp.get(p.player_id, p.hp))
		if bool(t["nohit"]) and p.hp < last:
			_trial_end(false, "맞고 말았다")
			return
		_trial_hp[p.player_id] = p.hp
	if String(t["type"]) == "runes":
		for i in range(_trial_marks.size() - 1, -1, -1):
			var m: Dictionary = _trial_marks[i]
			for p in _alive():
				var d: Vector2 = p.global_position - (m["pos"] as Vector2)
				if absf(d.x) < 30.0 and d.y > -64.0 and d.y < 12.0:
					if m["spr"] != null and is_instance_valid(m["spr"]):
						m["spr"].queue_free()
					RoomScript.fx_spawn_centered(room, "pickup", (m["pos"] as Vector2) + Vector2(0, -14))
					RoomScript.sfx("pickup", 1.3)
					_trial_marks.remove_at(i)
					break
		if _trial_marks.is_empty():
			_trial_end(true)
			return
	if _trial_label != null:
		var left: String = ""
		if limit > 0.0:
			left = "남은 시간 %s" % _fmt_clock(maxf(limit - _trial_t, 0.0))
		else:
			left = "시간 %s" % _fmt_clock(_trial_t)
		var goal: String = ""
		if String(t["type"]) == "slay":
			goal = "웨이브 %d / %d   남은 적 %d" % [_trial_wave + 1, (t["waves"] as Array).size(), _trial_foes]
		else:
			goal = "룬 %d / %d" % [(t["runes"] as Array).size() - _trial_marks.size(), (t["runes"] as Array).size()]
		_trial_label.text = "%s   %s   %s%s" % [String(t["title"]), left, goal, "   무피격" if bool(t["nohit"]) else ""]
		_trial_label.visible = true


func _trial_end(won: bool, why: String = "") -> void:
	_trial_on = false
	if _trial_label != null:
		_trial_label.visible = false
	for m in _trial_marks:
		if m["spr"] != null and is_instance_valid(m["spr"]):
			m["spr"].queue_free()
	_trial_marks.clear()
	var t: Dictionary = TRIALS[_trial_id]
	if not won:
		# 남은 시련의 적은 물러난다
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.has_signal("killed") and e.killed.is_connected(_trial_on_foe_killed):
				RoomScript.fx_spawn_centered(room, "enemy_death", e.global_position)
				e.remove_from_group("enemies")
				e.queue_free()
		_screen_fx("trial_fail", Vector2(576, 230))   # 보랏빛 "TRIAL FAILED" (pixelfx)
		RoomScript.sfx("hurt", 0.6)
		_show_message("%s 실패 - %s.  제단에서 다시 도전할 수 있다" % [String(t["title"]), why])
		return
	_screen_fx("trial_clear", Vector2(576, 200))   # 리본 "TRIAL CLEAR" (pixelfx)
	RoomScript.sfx("level_up", 1.0, -2.0)
	var rec: Dictionary = _trials.get(_trial_id, {})
	var first: bool = not bool(rec.get("done", false))
	var best: float = float(rec.get("best", 0.0))
	var new_best: bool = first or _trial_t < best
	rec["done"] = true
	rec["best"] = _trial_t if new_best else best
	_trials[_trial_id] = rec
	var msg: String = "%s 달성!  %s" % [String(t["title"]), _fmt_clock(_trial_t)]
	if first:
		_trial_place_reward()
		msg += "   제단에 보상이 나타났다"
	else:
		var z: int = maxi(int(room.zone), 1)
		add_gold(TRIAL_REPEAT_GOLD * z)
		PlayerScript.add_hearts(TRIAL_REPEAT_HEARTS)
		_update_res_hud()
		msg += "   골드 +%d, 하트 +%d" % [TRIAL_REPEAT_GOLD * z, TRIAL_REPEAT_HEARTS]
		if new_best:
			msg += "   최고 기록!"
	_show_message(msg)


func _trial_place_reward() -> void:
	var rw: String = String(TRIALS[_trial_id]["reward"])
	var kind: String = "maxup" if rw == "hp_up" or rw == "mp_up" else "chest"
	_spawn_pickup(kind, rw, _trial_altar_pos() + Vector2(0, -RoomScript.TILE / 2.0), "trial:" + _trial_id)


# 상태창(Tab)용 한 줄
func _trial_summary() -> String:
	var done: int = 0
	for k in _trials:
		if bool(_trials[k].get("done", false)):
			done += 1
	return "시련  %d / %d" % [done, TRIALS.size()]


# ---------------------------------------------------------------- 엔딩
# 마지막 보스(왕)를 쓰러뜨리면: 엔딩 대화 -> 화면이 어두워지고 -> 크레딧이 올라간다 -> THE END -> 타이틀로
func _run_ending() -> void:
	RoomScript.bgm("hub", 3.0)
	var true_end: bool = _shards >= SHARD_TOTAL
	_ach_on_ending(true_end)   # 엔딩 업적 + 다음 회차로 이어받을 것 저장
	await _say(ENDING_TRUE if true_end else ENDING_NORMAL)
	if _diary_count() >= DIARY_PAGES.size():
		await _say(DIARY_ENDING)   # 왕의 일기장을 모두 모았을 때
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 1.2)
	await tw.finished
	var es := EndScreen.new()
	add_child(es)
	var sub: String = "진 엔딩  -  왕국에 아침이 찾아왔다"
	if not true_end:
		sub = "노멀 엔딩  -  그림자 조각 %d개를 모두 모으면 진 엔딩" % SHARD_TOTAL
	es.build(_font, true_end, _credit_lines(true_end), sub)
	get_tree().paused = true


# 크레딧 줄 목록. [종류, 글자]  종류: title 큰 제목, sub 부제, h 머리말, n 이름, gap 빈 줄
func _credit_lines(true_end: bool) -> Array:
	var c: Array = []
	c.append(["title", "그림자 성"])
	c.append(["sub", "SHADOW CASTLE"])
	c.append(["gap", ""])
	for row in CREDITS:
		c.append(["h", String(row[0])])
		for i in range(1, row.size()):
			c.append(["n", String(row[i])])
		c.append(["gap", ""])
	c.append(["h", "함께 싸운 영웅들"])
	c.append(["n", "아르덴  -  기사"])
	c.append(["n", "보르크  -  전사"])
	c.append(["n", "리젤  -  마법사"])
	c.append(["n", "이안  -  도적"])
	c.append(["gap", ""])
	c.append(["h", "쓰러뜨린 성의 주인들"])
	for bid in BossScript.BOSSES.keys():
		c.append(["n", String(BossScript.BOSSES[bid]["name"])])
	c.append(["gap", ""])
	c.append(["h", "이번 모험의 기록"])
	c.append(["n", "플레이 시간   %s" % _fmt_time(_play_time)])
	c.append(["n", "파티 레벨   %d" % _party_level()])
	c.append(["n", "탐험한 방   %d / %d" % [_visited.size(), RoomsData.ROOMS.size()]])
	c.append(["n", "왕의 일기   %d / %d" % [_diary_count(), DIARY_PAGES.size()]])
	c.append(["n", "그림자 조각   %d / %d" % [_shards, SHARD_TOTAL]])
	c.append(["n", "수집률   %d%%" % int(_collection_progress()["percent"])])
	c.append(["n", "엔딩   %s" % ("진 엔딩" if true_end else "노멀 엔딩")])
	c.append(["n", "회차   %d회차" % (_ng + 1)])
	c.append(["n", "업적   %d / %d" % [_ach.size(), _ach_defs().size()]])
	c.append(["gap", ""])
	c.append(["gap", ""])
	c.append(["sub", "플레이해 주셔서 감사합니다"])
	return c


# 초 -> "1:02:03"
func _fmt_time(sec: float) -> String:
	var h: int = int(sec / 3600.0)
	var m: int = int(fmod(sec, 3600.0) / 60.0)
	var r: int = int(fmod(sec, 60.0))
	return "%d:%02d:%02d" % [h, m, r]


# ---------------------------------------------------------------- 설정 (user://settings.cfg)
func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		_opt_bgm = clampi(int(cf.get_value("audio", "bgm", 10)), 0, 10)
		_opt_sfx = clampi(int(cf.get_value("audio", "sfx", 10)), 0, 10)
		_opt_full = bool(cf.get_value("video", "fullscreen", false))
		_opt_win = clampi(int(cf.get_value("video", "window_size", 0)), 0, WINDOW_SIZES.size() - 1)
		_opt_diff = clampi(int(cf.get_value("game", "difficulty", 1)), 0, PlayerScript.DIFFICULTIES.size() - 1)
		# 바꾼 키 (예: p1_jump = 물리 키코드)
		for pid in [1, 2]:
			for act in PlayerScript.KEY_ACTIONS:
				var k: String = "p%d_%s" % [pid, act]
				if cf.has_section_key("keys", k):
					var code: int = int(cf.get_value("keys", k, 0))
					if code > 0:
						PlayerScript.set_key(pid, String(act), code)
		# 캐릭터 색 (인벤토리 C / 패드 Back 으로 고른 팔레트 번호, 세이브와 상관없이 남는다)
		if cf.has_section("colors"):
			for cid in cf.get_section_keys("colors"):
				if PlayerScript.CHARS.has(String(cid)):
					PlayerScript.COLORS[String(cid)] = clampi(int(cf.get_value("colors", cid, 0)), 0, PlayerScript.PALETTES.size() - 1)
	_apply_settings()


func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "bgm", _opt_bgm)
	cf.set_value("audio", "sfx", _opt_sfx)
	cf.set_value("video", "fullscreen", _opt_full)
	cf.set_value("video", "window_size", _opt_win)
	cf.set_value("game", "difficulty", _opt_diff)
	for pid in PlayerScript.KEY_BINDS.keys():
		var binds: Dictionary = PlayerScript.KEY_BINDS[pid]
		for act in binds.keys():
			cf.set_value("keys", "p%d_%s" % [int(pid), String(act)], int(binds[act]))
	for cid in PlayerScript.COLORS.keys():
		cf.set_value("colors", String(cid), int(PlayerScript.COLORS[cid]))
	cf.save(SETTINGS_PATH)


func _apply_settings() -> void:
	RoomScript.bgm_user_db = _vol_db(_opt_bgm)
	RoomScript.sfx_user_db = _vol_db(_opt_sfx)
	RoomScript.bgm_apply_volume()
	var mode: int = DisplayServer.window_get_mode()
	var is_full: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if _opt_full and not is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not _opt_full:
		if is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			_applied_win = -1
		if _applied_win == -1 and _opt_win == 0:
			_applied_win = 0   # 기본 크기면 처음 켤 때 창을 건드리지 않는다 (에디터 안에서 실행할 때도 안전)
		elif _applied_win != _opt_win:
			_apply_window_size()


# 창 크기를 바꾸고 화면 가운데로 옮긴다 (모니터보다 크면 모니터에 맞춘다)
func _apply_window_size() -> void:
	_applied_win = _opt_win
	if DisplayServer.get_name() == "headless":
		return
	var want: Vector2i = WINDOW_SIZES[_opt_win]
	var scr: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	if scr.size.x > 0 and scr.size.y > 0:
		want = Vector2i(mini(want.x, scr.size.x), mini(want.y, scr.size.y))
	DisplayServer.window_set_size(want)
	if scr.size.x > 0 and scr.size.y > 0:
		DisplayServer.window_set_position(scr.position + (scr.size - want) / 2)


# 0~10 단계를 dB 로 (10 = 0dB 기본 크기, 0 = 끔)
func _vol_db(level: int) -> float:
	if level <= 0:
		return -80.0
	return linear_to_db(float(level) / 10.0)


# 타이틀의 "이어하기" 옆에 보여 줄 세이브 요약 (레벨, 구역, 플레이 시간, 조각)
func _save_summary() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return ""
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var d: Dictionary = parsed
	var lv: int = 1
	var p1d = d.get("p1", {})
	if p1d is Dictionary:
		lv = int(p1d.get("level", 1))
	var rid: String = String(d.get("room", START_ROOM))
	var zone_txt: String = ""
	if RoomsData.ROOMS.has(rid):
		var z: int = clampi(int(RoomsData.ROOMS[rid].get("zone", 1)), 1, ZONE_NAMES.size())
		zone_txt = String(ZONE_NAMES[z - 1])
	var ng_txt: String = ""
	if int(d.get("ng", 0)) > 0:
		ng_txt = "    %d회차" % (int(d.get("ng", 0)) + 1)
	if d.has("difficulty"):
		ng_txt += "    " + PlayerScript.diff_name(int(d["difficulty"]))
	return "Lv %d    %s    %s    조각 %d/%d%s" % [lv, zone_txt, _fmt_time(float(d.get("play_time", 0.0))), int(d.get("shards", 0)), SHARD_TOTAL, ng_txt]


# ---------------------------------------------------------------- HUD
func _make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_hud_layer = layer

	# 체력·MP 두 줄 (예전 기력 바는 없앴다. 기술은 MP를 쓴다) + 경험치
	var hp_bar := _make_bar(layer, Vector2(16, 14), Color(0.85, 0.25, 0.3))
	var mp_bar := _make_bar(layer, Vector2(16, 34), Color(0.3, 0.55, 0.95))
	_xp_bar = _make_bar(layer, Vector2(16, 54), Color(0.45, 0.8, 0.45))
	_huds[1] = {"hp": hp_bar, "mp": mp_bar}

	_name_label1 = Label.new()
	_name_label1.position = Vector2(350, 10)
	_name_label1.add_theme_font_size_override("font_size", 20)
	layer.add_child(_name_label1)

	# 이름 아래 사각 액자: 지금 서브웨폰 아이콘, 액자 밑에 하트 개수
	var frame1 := SubFrame.new()
	frame1.game = self
	frame1.slot = 1
	frame1.position = Vector2(352, 38)
	layer.add_child(frame1)
	_huds[1]["sub"] = frame1

	# 2~4번 플레이어용 작은 바 (합류하면 나타난다)
	_huds[2] = _make_compact_hud(layer, "P2", Vector2(940, 14), _body_colors[1])
	_huds[3] = _make_compact_hud(layer, "P3", Vector2(16, 536), _body_colors[2])
	_huds[4] = _make_compact_hud(layer, "P4", Vector2(940, 536), _body_colors[3])

	# 화면 위 조작법 글씨는 2026-12-19에 뺐음: Esc 일시정지 메뉴의 "조작법"에서 본다

	_room_label = Label.new()
	_room_label.position = Vector2(16, 112)
	_room_label.modulate = Color(0.8, 0.8, 1.0, 0.8)
	layer.add_child(_room_label)

	# 방 이름 배너 (새 방에 들어갈 때 잠깐)
	_room_banner = RoomBanner.new()
	_room_banner.font = _font
	layer.add_child(_room_banner)

	# 미니맵 (오른쪽 위, 2번 플레이어 체력 바 아래)
	_minimap = MiniMap.new()
	_minimap.game = self
	layer.add_child(_minimap)

	_shard_label = Label.new()
	_shard_label.position = Vector2(16, 136)
	_shard_label.text = "Shadow Shards  0 / %d" % SHARD_TOTAL
	_shard_label.add_theme_font_size_override("font_size", 14)
	_shard_label.modulate = Color(0.8, 0.6, 1.0, 0.8)
	layer.add_child(_shard_label)

	_res_label = Label.new()
	_res_label.position = Vector2(16, 156)
	_res_label.add_theme_font_size_override("font_size", 15)
	_res_label.modulate = Color(1.0, 0.85, 0.8, 0.9)
	layer.add_child(_res_label)

	_combo_label = Label.new()
	_combo_label.position = Vector2(900, 196)   # 미니맵 아래
	_combo_label.add_theme_font_size_override("font_size", 40)
	_combo_label.modulate = Color(1.0, 0.9, 0.5)
	_combo_label.visible = false
	layer.add_child(_combo_label)

	# 보스 체력 바 (화면 아래 가운데, 이름은 바 위 왼쪽)
	_boss_root = Control.new()
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.visible = false
	layer.add_child(_boss_root)
	_boss_bar = _make_boss_bar(_boss_root)

	# 상태창 (Tab)
	_status_panel = ColorRect.new()
	_status_panel.position = Vector2(160, 130)
	_status_panel.size = Vector2(832, 300)
	_status_panel.color = Color(0.05, 0.04, 0.1, 0.92)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.visible = false
	layer.add_child(_status_panel)
	_status_label = Label.new()
	_status_label.position = Vector2(24, 16)
	_status_label.add_theme_font_size_override("font_size", 18)
	_status_panel.add_child(_status_label)

	_prompt_label = Label.new()
	_prompt_label.position = Vector2(480, 560)
	_prompt_label.text = "Press E (Enter / RB) to save"
	_prompt_label.visible = false
	layer.add_child(_prompt_label)

	# 재도전·보스 러시 중 시계 (화면 위 가운데)
	_rush_label = Label.new()
	_rush_label.position = Vector2(326, 122)
	_rush_label.size = Vector2(500, 32)
	_rush_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rush_label.add_theme_font_size_override("font_size", 22)
	_rush_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_rush_label.add_theme_constant_override("outline_size", 6)
	_rush_label.modulate = Color(1.0, 0.86, 0.45)
	_rush_label.visible = false
	layer.add_child(_rush_label)

	_msg_label = Label.new()
	_msg_label.position = Vector2(200, 250)
	_msg_label.add_theme_font_size_override("font_size", 20)
	_msg_label.visible = false
	layer.add_child(_msg_label)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade)


# 아래쪽 보스 체력 바: 테두리, 깎인 부분 꼬리(trail), 체력(fill), 이름(label), 페이즈(phase), 페이즈 눈금(ticks)
func _make_boss_bar(parent: Control) -> Dictionary:
	var vs := get_viewport().get_visible_rect().size
	var bar_pos := Vector2((vs.x - BOSS_BAR_W) * 0.5, vs.y - 40.0)
	var frame := ColorRect.new()
	frame.color = Color(0.0, 0.0, 0.0, 0.75)
	frame.position = bar_pos - Vector2(4, 4)
	frame.size = Vector2(BOSS_BAR_W + 8.0, 24.0)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.08, 0.12)
	bg.position = bar_pos
	bg.size = Vector2(BOSS_BAR_W, 16.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bg)
	var nxt := ColorRect.new()   # 지금 줄 아래 깔린 다음 페이즈 줄 (다음 색)
	nxt.color = BOSS_PHASE_COLORS[1]
	nxt.size = Vector2(BOSS_BAR_W, 16.0)
	nxt.visible = false
	nxt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(nxt)
	var trail := ColorRect.new()
	trail.color = Color(1.0, 0.85, 0.6)
	trail.size = Vector2(BOSS_BAR_W, 16.0)
	trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(trail)
	var fill := ColorRect.new()
	fill.color = BOSS_PHASE_COLORS[0]
	fill.size = Vector2(BOSS_BAR_W, 16.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fill)
	var lab := Label.new()
	lab.position = Vector2(0, -34)
	lab.add_theme_font_override("font", _font)
	lab.add_theme_font_size_override("font_size", 22)
	lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	lab.add_theme_constant_override("outline_size", 6)
	bg.add_child(lab)
	var ph := Label.new()
	ph.position = Vector2(BOSS_BAR_W - 120.0, -30)
	ph.size = Vector2(120.0, 24.0)
	ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ph.add_theme_font_size_override("font_size", 16)
	ph.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	ph.add_theme_constant_override("outline_size", 5)
	ph.modulate = Color(1.0, 0.45, 0.4)
	bg.add_child(ph)
	return {"bg": bg, "next": nxt, "fill": fill, "trail": trail, "label": lab, "phase": ph, "ticks": [], "width": BOSS_BAR_W,
		"phases": [], "seg": 0}


func _make_compact_hud(layer: CanvasLayer, title: String, pos: Vector2, color: Color) -> Dictionary:
	var root := Control.new()
	root.position = pos
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	layer.add_child(root)

	var name_label := Label.new()
	name_label.text = title
	name_label.modulate = color
	root.add_child(name_label)

	var hp := _make_bar(root, Vector2(0, 26), Color(0.85, 0.25, 0.3), 150.0)
	var mp := _make_bar(root, Vector2(0, 42), Color(0.3, 0.55, 0.95), 150.0)
	for b in [hp, mp]:
		b["label"].visible = false
	# 작은 서브웨폰 액자 (바 오른쪽, 밑에 하트 개수)
	var frame := SubFrame.new()
	frame.game = self
	frame.slot = title.substr(1).to_int()
	frame.small = true
	frame.position = Vector2(158, 4)
	root.add_child(frame)
	return {"root": root, "name": name_label, "hp": hp, "mp": mp, "sub": frame}


func _make_bar(parent: Node, pos: Vector2, color: Color, width: float = 200.0) -> Dictionary:
	var bg := ColorRect.new()
	bg.position = pos
	bg.size = Vector2(width, 12)
	bg.color = Color(0.15, 0.12, 0.2)
	parent.add_child(bg)

	var fill := ColorRect.new()
	fill.size = Vector2(width, 12)
	fill.color = color
	bg.add_child(fill)

	var lab := Label.new()
	lab.position = Vector2(width + 8.0, -7)
	lab.add_theme_font_size_override("font_size", 14)
	bg.add_child(lab)
	return {"fill": fill, "label": lab, "width": width}


func _set_bar(bar: Dictionary, current: int, maximum: int, caption: String) -> void:
	bar["fill"].size.x = bar["width"] * float(current) / float(maxi(maximum, 1))
	bar["label"].text = "%s %d / %d" % [caption, current, maximum]


# 골드 / 물약 / 상태 이상 한 줄 (바뀔 때만 글자를 고친다). 서브웨폰과 하트는 이름 아래 액자(SubFrame)가 그린다
func _update_res_hud() -> void:
	if _res_label == null:
		return
	var parts := PackedStringArray()
	parts.append("Gold %d" % gold)
	# 물약: 플레이어별로 고른 것과 개수, 부활의 영약 개수
	for pp in _actives():
		var sel: String = String(pp.pouch_sel)
		if PlayerScript.pouch_count(sel) <= 0:
			sel = ""
			for cid in PlayerScript.POUCH_ORDER:
				if String(cid) != "elixir" and PlayerScript.pouch_count(String(cid)) > 0:
					sel = String(cid)
					break
		if sel == "":
			parts.append("P%d 물약 -" % pp.player_id)
		else:
			parts.append("P%d %s x%d" % [pp.player_id, String(PlayerScript.CONSUMABLES[sel]["name"]), PlayerScript.pouch_count(sel)])
	if PlayerScript.pouch_count("elixir") > 0:
		parts.append("영약 x%d" % PlayerScript.pouch_count("elixir"))
	for p in _actives():
		if not p.statuses.is_empty():
			parts.append("P%d [%s]" % [p.player_id, RoomScript.status_text(p.statuses)])   # 상태 이상과 남은 초
		if not p.buffs.is_empty():
			parts.append("P%d <%s>" % [p.player_id, p.buff_text()])   # 물약 강화와 남은 초
	var t: String = "    ".join(parts)
	if t != _res_text:
		_res_text = t
		_res_label.text = t


func _show_message(text: String) -> void:
	_msg_token += 1
	var token := _msg_token
	_msg_label.text = text
	_msg_label.visible = true
	await get_tree().create_timer(2.2).timeout
	if token == _msg_token:
		_msg_label.visible = false


func _on_hp_changed(current: int, maximum: int, slot: int) -> void:
	_set_bar(_huds[slot]["hp"], current, maximum, "HP")


func _on_mp_changed(current: int, maximum: int, slot: int) -> void:
	_set_bar(_huds[slot]["mp"], current, maximum, "MP")


func _on_combo_changed(count: int, slot: int) -> void:
	if slot != 1:
		return
	_combo_label.visible = count >= 2
	_combo_label.text = "%d HIT" % count


func _on_xp_changed(level: int, current: int, needed: int, slot: int) -> void:
	if slot == 1:
		var rate: float = PlayerScript.xp_rate(level, _xp_zone())
		var tag: String = "" if rate >= 1.0 or level >= PlayerScript.MAX_LEVEL else " %d%%" % int(round(rate * 100.0))
		_set_bar(_xp_bar, current, needed, "Lv %d  XP%s" % [level, tag])   # 적정 레벨을 넘은 구역이면 받는 비율을 함께
	_refresh_status()


# 경험치를 줄일지 정하는 구역. 0이면 줄이지 않는다 (2회차와 미궁은 적이 원래 구역보다 세다)
func _xp_zone() -> int:
	if room == null or current_room_id == MAZE_ROOM or _ng_level() > 0:
		return 0
	return int(room.zone)


func _on_level_up(level: int, slot: int) -> void:
	var gains: String = ""
	for p in _actives():
		if p.player_id == slot:
			gains = String(p.level_gains)
	if level < PlayerScript.MAX_LEVEL:
		var rate: float = PlayerScript.xp_rate(level, _xp_zone())
		if rate < PlayerScript.xp_rate(level - 1, _xp_zone()):
			gains += "\n이 구역 적정 레벨을 채워서 여기서 얻는 경험치가 %d%%로 줄어요" % int(round(rate * 100.0))
	if gains != "":
		_show_message("%sLEVEL UP!  Lv %d   %s" % [_tag(slot), level, gains])
	else:
		_show_message("%sLEVEL UP!  Lv %d  (HP/MP restored)" % [_tag(slot), level])
	_ach_check()


func _item_name(id: String) -> String:
	if id == "":
		return "-"
	return PlayerScript.ITEMS[id]["name"]


func _refresh_status() -> void:
	if _status_label == null or not _status_panel.visible:
		return   # 닫혀 있으면 안 쓴다 (적이 죽거나 체력이 바뀔 때마다 긴 글을 다시 짜느라 멈칫했다). 열 때 다시 채운다
	var lines := PackedStringArray()
	lines.append("STATUS   (Tab to close)     I : Inventory / Equipment     B : 왕의 일기  %d / %d     %s" % [_diary_count(), DIARY_PAGES.size(), _trial_summary()])
	var count := 0
	for p in _actives():
		count += 1
		lines.append("")
		lines.append("P%d  %s   Lv %d   XP %d/%d   HP %d/%d   MP %d/%d" % [
			p.player_id, p.char_name(), p.level, p.xp, p.xp_needed(), p.hp, p.max_hp, p.mp, p.max_mp])
		lines.append("      STR %d  CON %d  INT %d  MND %d  LCK %d      ATK %d  MAG %d  DEF %d  MDEF %d" % [
			p.stats["str"], p.stats["con"], p.stats["int"], p.stats["mnd"], p.stats["lck"], p.atk, p.mag, p.defense, p.mdef])
		lines.append("      %s  /  %s  /  %s" % [
			_item_name(p.equipment["weapon"]), _item_name(p.equipment["shield"]), _item_name(p.equipment["armor"])])
	lines.append("")
	var ab := PackedStringArray()
	var ab_names := {"dash": "Dash", "double_jump": "Double Jump", "air_dash": "Air Dash", "glide": "Glide", "seal_break": "Seal Break", "key": "Key", "wall_climb": "Wall Climb", "slide": "Slide", "grapple": "Grapple", "dive": "Dive"}
	for k in ab_names.keys():
		ab.append("%s %s" % [ab_names[k], "ON" if _party_abilities[k] else "-"])
	# 능력이 10개라 4개 + 6개 두 줄로
	lines.append("Abilities:  " + "   ".join(ab.slice(0, 4)))
	lines.append("            " + "   ".join(ab.slice(4)))
	# 생존자 의뢰
	var ql: PackedStringArray = _quest_status_lines()   # 생존자 의뢰 (창 높이는 아래에서 정한 뒤 늘린다)
	if ql.size() > 0:
		lines.append("Quests  (생존자 %d / %d):" % [_rescued_count(), SURVIVOR_COUNT])
		lines.append_array(ql)
		call_deferred("_grow_status_panel", 24.0 * float(ql.size() + 1))

	lines.append("Shadow Shards:  %d / %d" % [_shards, SHARD_TOTAL])
	# 수집률과 보스전 최고 기록 (타임어택)
	var pr: Dictionary = _collection_progress()
	lines.append("수집률 %d%%   방 %d/%d   상자·조각 %d/%d   숨은 상자 %d/%d   보스 %d/%d   몬스터 %d/%d (N 도감)" % [
		int(pr["percent"]), int(pr["rooms"]), int(pr["rooms_total"]), int(pr["items"]), int(pr["items_total"]),
		int(pr["hidden"]), int(pr["hidden_total"]), int(pr["bosses"]), int(pr["bosses_total"]),
		int(pr.get("monsters", 0)), int(pr.get("monsters_total", 0))])
	var recs := PackedStringArray()
	for bid in BossScript.BOSSES.keys():
		if _boss_times.has(bid):
			recs.append("%s %s" % [String(BossScript.BOSSES[bid]["name"]), _fmt_clock(float(_boss_times[bid]))])
	if _rush_best > 0.0:
		recs.append("연속 도전 %s" % _fmt_clock(_rush_best))
	var rec_lines := 0
	if recs.size() > 0:
		lines.append("최고 기록:  " + "   ".join(recs.slice(0, 5)))
		rec_lines = 1
		if recs.size() > 5:
			lines.append("            " + "   ".join(recs.slice(5)))
			rec_lines = 2
	lines.append("업적:  %d / %d   (H: 목록)%s" % [_ach.size(), _ach_defs().size(), ("      %d회차" % (_ng + 1)) if _ng > 0 else ""])
	var ml: String = _mats_status_line()   # 대장간 재료
	if ml != "":
		lines.append(ml)
		call_deferred("_grow_status_panel", 24.0)
	_status_label.text = "\n".join(lines)
	_status_panel.size = Vector2(832, 180 + 62 * maxi(count, 1) + 22 * rec_lines)


# ---------------------------------------------------------------- 업적 / 2회차 (뉴 게임+)
# 업적은 세이브와 따로 user://achievements.cfg 에 남는다 (새 게임·F9 로도 지워지지 않는다. 스팀 업적과 같은 방식).
# 업적 번호(ACH_ 뒤 글자)는 그대로 스팀 업적 API 이름으로 쓴다. 스팀 SDK(GodotSteam)를 넣으면
# Engine 싱글톤 "Steam" 이 생기고, _ach_unlock 이 setAchievement/storeStats 를 불러 같이 풀린다 (없으면 게임 안에서만).
# 2회차: 왕을 쓰러뜨리면 user://ngplus.json 에 레벨·장비·가방·골드·물약·결정·동료를 남기고, 타이틀에 "N회차 시작"이 생긴다.
# 2회차에서는 지도·상자·능력·조각·보스가 처음부터이고, 적은 NG_ZONE_SHIFT 구역만큼 세다 (체력·공격·경험치 모두 구역 공식 그대로).
# 보스는 2회차에서 보스마다 특수 패턴 하나를 더 쓴다 (boss.gd NG_SKILLS, boss.ng).
const ACH_PATH := "user://achievements.cfg"
const NGPLUS_PATH := "user://ngplus.json"
const NG_ZONE_SHIFT := 4       # 회차마다 적이 몇 구역만큼 세지는지 (1구역 적 = 2회차에서 5구역 적 세기)
const NG_BOSS_HP := 0.5        # 회차마다 보스 체력 배율에 더하는 값 (기술 피해는 구역 공식으로 함께 세진다)
const NG_LOOT_SHIFT := 2       # 회차마다 떨어지는 장비 구역을 몇 구역 올려 주는지 (최대 8구역)
const NG_GOLD_BONUS := 0.5     # 회차마다 골드 배율에 더하는 값
const NG_MAX := 5              # 이 회차부터는 더 세지지 않는다
const VAULT_KEYS := ["bar1:T0", "throne1:T0", "lib1:T0"]   # 협동 금고 (여러 캐릭터가 차례로 여는 숨은 상자)
const ACH_GOLD := 10000        # 부자 업적: 한 번에 가진 골드
const ACH_FAST_CLEAR := 3.0 * 3600.0   # 빠른 클리어 업적: 플레이 시간(초)
# [번호, 이름, 설명]  보스별 업적(BOSS_<보스 번호>)은 _ach_defs 가 BossScript.BOSSES 를 보고 앞에 붙인다 (새 보스도 자동)
const ACH_LIST := [
	["ALL_BOSSES", "성의 주인들을 넘어", "모든 보스를 쓰러뜨렸다"],
	["COOP_BOSS", "함께라면", "2명 이상이 함께 보스를 쓰러뜨렸다"],
	["FULL_PARTY_BOSS", "네 개의 칼날", "4명이 함께 보스를 쓰러뜨렸다"],
	["PARTY_FULL", "모두 모였다", "네 영웅이 모두 파티에 합류했다"],
	["ALL_ABILITIES", "그림자를 걷는 자", "모든 이동 능력을 얻었다"],
	["FIRST_SECRET", "벽 너머의 비밀", "숨은 상자를 처음 찾았다"],
	["ALL_SECRETS", "보물 사냥꾼", "숨은 상자를 모두 찾았다"],
	["FIRST_VAULT", "손발이 맞는다", "협동 금고를 처음 열었다"],
	["ALL_VAULTS", "완벽한 연계", "협동 금고 3개를 모두 열었다"],
	["ALL_SHARDS", "그림자 조각", "그림자 조각 5개를 모두 모았다"],
	["COLLECT_100", "성의 모든 것", "수집률 100% (모든 방, 상자, 숨은 상자, 보스, 몬스터)"],
	["LEVEL_MAX", "정점", "최고 레벨에 올랐다"],
	["RICH", "황금 더미", "골드를 %d 모았다" % ACH_GOLD],
	["MONSTER_UNIQUE", "괴물의 유품", "몬스터 고유 전리품을 처음 얻었다"],
	["LEGENDARY", "전설의 무장", "전설 장비를 손에 넣었다"],
	["ENDING_NORMAL", "왕좌의 끝", "그림자 왕을 쓰러뜨렸다 (노멀 엔딩)"],
	["ENDING_TRUE", "아침이 오다", "진 엔딩을 보았다"],
	["FAST_CLEAR", "질주", "3시간 안에 엔딩을 보았다"],
	["NG_START", "다시, 성으로", "2회차를 시작했다"],
	["NG_CLEAR", "끝나지 않는 밤", "2회차 이상에서 엔딩을 보았다"],
	["DEX_HALF", "괴물 연구가", "몬스터 도감: 몬스터 종류의 절반을 쓰러뜨렸다"],
	["DEX_ALL", "괴물 박사", "몬스터 도감: 모든 몬스터 종류를 쓰러뜨렸다"],
	["DEX_WEAK_ALL", "약점을 꿰뚫는 눈", "몬스터 도감: 모든 몬스터와 보스의 약점을 밝혔다"],
	["DEX_COMPLETE", "완벽한 도감", "몬스터 도감: 모든 기록, 고유 전리품, 재료를 채웠다"],
	["MAZE_10", "그림자 속으로", "그림자 미궁 지하 10층에 닿았다"],
	["MAZE_30", "끝없는 미궁", "그림자 미궁 지하 30층에 닿았다"],
]
var _ng: int = 0                    # 지금 회차 - 1 (0 = 1회차)
var _ach: Dictionary = {}           # 푼 업적 번호 -> 푼 시각(유닉스 초)
var _ach_queue: Array = []          # 차례를 기다리는 알림 [이름, 설명, 시트]
var _ach_busy: bool = false
var _ach_layer: CanvasLayer = null
var _ach_view = null
var _pending_ng: Dictionary = {}    # 타이틀에서 "N회차 시작"을 고르면 여기에 이어받을 것을 담아 둔다


# 업적 정의 전체: [번호, 이름, 설명]
func _ach_defs() -> Array:
	var out: Array = []
	for bid in BossScript.BOSSES.keys():
		var b: String = String(bid)
		var title: String = String(BOSS_TITLES.get(b, BossScript.BOSSES[b]["name"]))
		out.append(["BOSS_" + b.to_upper(), title, "%s 을(를) 쓰러뜨렸다" % String(BossScript.BOSSES[b]["name"])])
	for a in ACH_LIST:
		out.append(a)
	return out


func _ach_load() -> void:
	_ach.clear()
	var cf := ConfigFile.new()
	if cf.load(ACH_PATH) != OK:
		return
	if cf.has_section("unlocked"):
		for k in cf.get_section_keys("unlocked"):
			_ach[String(k)] = int(cf.get_value("unlocked", k, 0))
	# 스팀을 나중에 붙여도 이미 푼 업적이 스팀에도 풀리도록 한 번 맞춘다
	for id in _ach.keys():
		_steam_unlock(String(id), false)
	_steam_store()


func _ach_save() -> void:
	var cf := ConfigFile.new()
	for id in _ach.keys():
		cf.set_value("unlocked", String(id), int(_ach[id]))
	cf.save(ACH_PATH)


# 스팀 연결 자리: GodotSteam 이 있으면 Engine 싱글톤 "Steam" 으로 같이 푼다
func _steam_unlock(id: String, store: bool = true) -> void:
	if not Engine.has_singleton("Steam"):
		return
	var steam: Object = Engine.get_singleton("Steam")
	steam.call("setAchievement", id)
	if store:
		_steam_store()


func _steam_store() -> void:
	if Engine.has_singleton("Steam"):
		Engine.get_singleton("Steam").call("storeStats")


func _ach_unlock(id: String) -> void:
	if _ach.has(id):
		return
	var def: Array = []
	for a in _ach_defs():
		if String(a[0]) == id:
			def = a
	if def.is_empty():
		return
	_ach[id] = int(Time.get_unix_time_from_system())
	_ach_save()
	_steam_unlock(id)
	_ach_toast(String(def[1]), String(def[2]), "ach_unlock")


# 화면 위 가운데에 업적 알림 (pixelfx ui/achievement 시트 + 아래 한글 이름). 여러 개면 차례로
func _ach_toast(title: String, desc: String, sheet: String) -> void:
	_ach_queue.append([title, desc, sheet])
	if _ach_busy:
		return
	_ach_busy = true
	while not _ach_queue.is_empty():
		var item: Array = _ach_queue.pop_front()
		await _ach_show_one(String(item[0]), String(item[1]), String(item[2]))
	_ach_busy = false


func _ach_show_one(title: String, desc: String, sheet: String) -> void:
	if _ach_layer == null or not is_instance_valid(_ach_layer):
		_ach_layer = CanvasLayer.new()
		_ach_layer.layer = 60
		_ach_layer.process_mode = Node.PROCESS_MODE_ALWAYS   # 대화·메뉴로 멈춰 있어도 알림은 흐른다
		add_child(_ach_layer)
	var root := Node2D.new()
	root.position = Vector2(576, 70)
	_ach_layer.add_child(root)
	var spr: AnimatedSprite2D = RoomScript.fx_make(sheet)
	if spr != null:
		root.add_child(spr)
		spr.play()
	RoomScript.sfx("level_up", 1.25, -3.0)
	var lb := Label.new()
	lb.text = "%s\n%s" % [title, desc]
	lb.position = Vector2(-300, 40)
	lb.size = Vector2(600, 50)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.add_theme_font_override("font", _font)
	lb.add_theme_font_size_override("font_size", 17)
	lb.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
	lb.add_theme_constant_override("outline_size", 6)
	lb.modulate = Color(1.0, 0.88, 0.55, 0.0)
	root.add_child(lb)
	var tw := root.create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(lb, "modulate:a", 1.0, 0.2)
	tw.tween_interval(1.9 if spr != null else 2.4)
	tw.tween_property(lb, "modulate:a", 0.0, 0.3)
	await tw.finished
	root.queue_free()


# 상태로 판단하는 업적을 한꺼번에 확인한다 (보스 처치, 줍기, 합류, 능력, 레벨업, 골드, 불러오기 뒤에 부른다)
func _ach_check() -> void:
	var all_bosses := true
	for rid in RoomsData.ROOMS.keys():
		var bid: String = String(RoomsData.ROOMS[rid].get("boss", ""))
		if bid == "":
			continue
		if _cleared.get(String(rid), false):
			_ach_unlock("BOSS_" + bid.to_upper())
		else:
			all_bosses = false
	if all_bosses:
		_ach_unlock("ALL_BOSSES")
	if _unlocked.size() >= ROSTER.size():
		_ach_unlock("PARTY_FULL")
	var all_ab := true
	for k in _party_abilities.keys():
		if ABILITIES_NOT_YET.has(k):
			continue
		if not _party_abilities[k]:
			all_ab = false
	if all_ab:
		_ach_unlock("ALL_ABILITIES")
	var secrets := 0
	var secrets_total := 0
	for rid in _room_info.keys():
		for k in _room_info[rid]["hidden"]:
			secrets_total += 1
			if _collected.has(String(k)):
				secrets += 1
	if secrets > 0:
		_ach_unlock("FIRST_SECRET")
	if secrets_total > 0 and secrets >= secrets_total:
		_ach_unlock("ALL_SECRETS")
	var vaults := 0
	for k in VAULT_KEYS:
		if _collected.has(String(k)):
			vaults += 1
	if vaults > 0:
		_ach_unlock("FIRST_VAULT")
	if vaults >= VAULT_KEYS.size():
		_ach_unlock("ALL_VAULTS")
	if _shards >= SHARD_TOTAL:
		_ach_unlock("ALL_SHARDS")
	if _ach_collection_percent() >= 100:
		_ach_unlock("COLLECT_100")
	for p in _actives():
		if int(p.level) >= PlayerScript.MAX_LEVEL:
			_ach_unlock("LEVEL_MAX")
	if gold >= ACH_GOLD:
		_ach_unlock("RICH")
	_dex_check_ach()   # 몬스터 도감 업적


# 수집률(%): 들어가 본 방, 상자·조각·오브, 숨은 상자, 쓰러뜨린 보스를 같은 무게로 센다
func _ach_collection_percent() -> int:
	var got := 0
	var total := 0
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		total += 1
		if _visited.has(id):
			got += 1
		if String(RoomsData.ROOMS[id].get("boss", "")) != "":
			total += 1
			if _cleared.get(id, false):
				got += 1
		if _room_info.has(id):
			for k in _room_info[id]["items"]:
				total += 1
				if _collected.has(String(k)):
					got += 1
			for k in _room_info[id]["hidden"]:
				total += 1
				if _collected.has(String(k)):
					got += 1
	for k in EnemyScript.KINDS.keys():   # 몬스터 도감: 쓰러뜨린 몬스터 종류
		total += 1
		if _dex_kills(String(k)) > 0:
			got += 1
	if total <= 0:
		return 0
	return int(floor(100.0 * float(got) / float(total)))


# 주운 장비로 푸는 업적 (몬스터 고유 전리품, 전설 장비)
func _ach_on_item(id: String) -> void:
	if not PlayerScript.ITEMS.has(id):
		return
	var it: Dictionary = PlayerScript.ITEMS[id]
	if String(it.get("monster", "")) != "":
		_ach_unlock("MONSTER_UNIQUE")
	if int(it.get("zone_min", 0)) >= 8:
		_ach_unlock("LEGENDARY")


# 엔딩을 봤을 때: 엔딩 업적과 다음 회차로 이어받을 것 저장
func _ach_on_ending(true_end: bool) -> void:
	_ach_unlock("ENDING_NORMAL")
	if true_end:
		_ach_unlock("ENDING_TRUE")
	if _play_time <= ACH_FAST_CLEAR:
		_ach_unlock("FAST_CLEAR")
	if _ng >= 1:
		_ach_unlock("NG_CLEAR")
	_write_ngplus_file()


# ---- 2회차
func _ng_level() -> int:
	return clampi(_ng, 0, NG_MAX)


# 적과 보스가 쓰는 구역 (2회차면 더 깊은 구역처럼 세다)
func _ng_zone(z: int) -> int:
	return z + NG_ZONE_SHIFT * _ng_level()


# 떨어지는 장비의 구역 (2회차면 조금 더 좋은 것, 최대 8구역)
func _loot_zone() -> int:
	var z: int = room.zone if room != null else 1
	return mini(z + NG_LOOT_SHIFT * _ng_level(), 8)


# 이어받을 것: 1번 플레이어 레벨·경험치·캐릭터, 캐릭터별 장비, 가방, 골드, 하트, 서브웨폰, 물약, 생명/마나의 결정, 동료
func _write_ngplus_file() -> void:
	var gear := {}
	for cid in PlayerScript.GEAR.keys():
		gear[cid] = PlayerScript.GEAR[cid].duplicate()
	var p1 = players[0]
	var data := {
		"ng": _ng + 1,
		"p1": {"char": String(p1.char_id) if p1 != null else "arden", "level": int(p1.level) if p1 != null else 1, "xp": int(p1.xp) if p1 != null else 0},
		"gear": gear,
		"presets": PlayerScript.presets_save_data(),   # 장비 프리셋
		"bag": _bag.duplicate(),
		"unlocked": _unlocked.duplicate(),
		"gold": gold,
		"hearts": PlayerScript.HEARTS,
		"subs": PlayerScript.SUBS.duplicate(),
		"pouch": PlayerScript.POUCH.duplicate(),
		"max_ups": PlayerScript.MAX_UPS.duplicate(),
		"mats": PlayerScript.MATS.duplicate(),
		"bestiary": _dex.duplicate(true),   # 몬스터 도감은 다음 회차에도 이어진다
	}
	var f := FileAccess.open(NGPLUS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


# 타이틀에 보여 줄 다음 회차 번호 (이어받을 파일이 없으면 0)
func _ngplus_cycle() -> int:
	if not FileAccess.file_exists(NGPLUS_PATH):
		return 0
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(NGPLUS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0
	return maxi(int(parsed.get("ng", 1)), 1) + 1


func _read_ngplus_file() -> Dictionary:
	if not FileAccess.file_exists(NGPLUS_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(NGPLUS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


# 새 게임을 시작하기 직전에 이어받은 것을 되돌린다 (_start_game 이 부른다). 지도·상자·능력·조각·보스는 처음부터
func _apply_ngplus_carry() -> void:
	var d: Dictionary = _pending_ng
	_pending_ng = {}
	_ng = clampi(int(d.get("ng", 1)), 1, 99)
	var p1d = d.get("p1", {})
	if p1d is Dictionary:
		_loaded_p1 = p1d
	PlayerScript.GEAR.clear()
	var gd = d.get("gear", {})
	if gd is Dictionary:
		for cid in gd.keys():
			if not PlayerScript.CHARS.has(String(cid)) or not (gd[cid] is Dictionary):
				continue
			var src: Dictionary = gd[cid]
			var slots: Dictionary = PlayerScript.gear_of(String(cid))
			for k in PlayerScript.EQUIP_KEYS:
				if src.has(k) and (String(src[k]) == "" or PlayerScript.ensure_item(String(src[k]))):   # 강화품(번호+N)도 이어받는다
					slots[k] = String(src[k])
	_bag.clear()
	var bd = d.get("bag", [])
	if bd is Array:
		for item in bd:
			if PlayerScript.ensure_item(String(item)) and _bag.size() < BAG_MAX:
				_bag.append(String(item))
	PlayerScript.presets_load(d.get("presets", {}))   # 장비 프리셋
	var ud = d.get("unlocked", [])
	if ud is Array:
		_unlocked.clear()
		for id in ROSTER:
			if ud.has(id):
				_unlocked.append(id)
		if _unlocked.is_empty():
			_unlocked.append("arden")
	gold = maxi(int(d.get("gold", 0)), 0)
	PlayerScript.HEARTS = clampi(int(d.get("hearts", PlayerScript.HEART_START)), 0, PlayerScript.HEART_MAX)
	var sd = d.get("subs", {})
	if sd is Dictionary:
		for cid in sd.keys():
			var sid: String = String(sd[cid])
			if PlayerScript.CHARS.has(String(cid)) and PlayerScript.SUBWEAPONS.has(sid):
				PlayerScript.SUBS[String(cid)] = sid
	var pd = d.get("pouch", null)
	if pd is Dictionary:
		PlayerScript.POUCH.clear()
		for k in pd.keys():
			var cid: String = String(k)
			if PlayerScript.CONSUMABLES.has(cid):
				PlayerScript.POUCH[cid] = clampi(int(pd[k]), 0, int(PlayerScript.CONSUMABLES[cid]["max"]))
	var md = d.get("max_ups", {})
	if md is Dictionary:
		PlayerScript.MAX_UPS = {"hp": maxi(int(md.get("hp", 0)), 0), "mp": maxi(int(md.get("mp", 0)), 0)}
	var matd = d.get("mats", {})   # 대장간 재료도 이어받는다
	if matd is Dictionary:
		PlayerScript.MATS = {}
		for k in matd.keys():
			if PlayerScript.MATERIALS.has(String(k)):
				PlayerScript.MATS[String(k)] = clampi(int(matd[k]), 0, PlayerScript.MAT_MAX)
	_dex_load(d.get("bestiary", {}))   # 몬스터 도감


# 2회차 시작 알림 (pixelfx 보라 리본) + 업적
func _announce_ngplus() -> void:
	await get_tree().create_timer(0.8).timeout
	_ach_toast("%d회차 시작" % (_ng + 1), "적이 더 강해졌다. 레벨과 장비는 그대로", "ngplus_toast")
	_ach_unlock("NG_START")


# 업적 목록 (타이틀의 "업적", 게임 중 H 키)
func _open_achievements(on_close: Callable = Callable()) -> void:
	if _ach_view != null and is_instance_valid(_ach_view):
		return
	_ach_view = AchView.new()
	add_child(_ach_view)
	var rows: Array = []
	for a in _ach_defs():
		var id: String = String(a[0])
		rows.append([String(a[1]), String(a[2]), _ach.has(id)])
	_ach_view.build(_font, rows, _ach_collection_percent() if room != null else -1)
	await _ach_view.closed
	_ach_view = null
	if on_close.is_valid():
		on_close.call()


# ---------------------------------------------------------------- 몬스터 도감 (N 키, DexView)
# 몬스터 종류(enemy.gd KINDS)와 보스("boss:<번호>")마다 처치 수, 약점(enemy.gd WEAKNESS / boss.gd BOSS_WEAKNESS),
# 고유 전리품(player.gd ITEMS "monster"), 재료(player.gd MAT_FROM / ZONE_MAT)를 찾았는지 기록한다. 세이브 키 "bestiary", 2회차에도 이어진다
# 약점은 그 약점으로 때리거나(weak_struck 신호) DEX_REVEAL_KILLS 마리를 쓰러뜨리면 밝혀진다 (보스는 한 번)
const DEX_REVEAL_KILLS := 5
const DEX_AI_DESC := {"melee": "다가와서 벤다", "shooter": "거리를 두고 쏜다", "lunger": "몸을 날려 덮친다", "lobber": "포물선으로 던진다",
	"heavy": "느리지만 묵직하다. 잘 밀리지 않는다", "spellblade": "검과 마법을 함께 쓴다", "caster": "떠다니며 따라오는 마탄을 쏜다",
	"flyer": "날아다니며 덮친다", "shield": "정면 공격을 방패로 막는다. 위나 뒤를 노리자", "bat": "천장에 매달렸다가 내리꽂는다",
	"specter": "벽을 뚫고 온다. 흐려진 동안은 맞지 않는다", "dread": "내려찍기 충격파와 먼 거리 돌진",
	"harpy": "높이 떠서 깃털을 던지고, 발톱으로 내리꽂는다"}
var _dex: Dictionary = {"kills": {}, "weak": {}, "loot": {}, "mats": {}}
var _dex_view = null


func _dex_kills(key: String) -> int:
	return int(_dex["kills"].get(key, 0))


func _dex_name(key: String) -> String:
	if key.begins_with("boss:"):
		var bid: String = key.substr(5)
		return String(BOSS_TITLES.get(bid, BossScript.BOSSES.get(bid, {}).get("name", bid)))
	return String(PlayerScript.MONSTER_NAMES.get(key, key))


func _dex_weak_of(key: String) -> String:
	if key.begins_with("boss:"):
		return String(BossScript.BOSS_WEAKNESS.get(key.substr(5), ""))
	return String(EnemyScript.WEAKNESS.get(key, ""))


func _dex_weak_known(key: String) -> bool:
	if _dex_weak_of(key) == "":
		return true
	var need: int = 1 if key.begins_with("boss:") else DEX_REVEAL_KILLS
	return _dex["weak"].has(key) or _dex_kills(key) >= need


# 이 몬스터의 고유 전리품 번호 (없으면 "")
var _dex_loot_cache: Dictionary = {}
func _dex_loot_of(variant: String) -> String:
	if _dex_loot_cache.is_empty():
		for k in PlayerScript.ITEMS.keys():
			var it: Dictionary = PlayerScript.ITEMS[k]
			var mon: String = String(it.get("monster", ""))
			if mon != "" and not it.has("plus") and not _dex_loot_cache.has(mon):
				_dex_loot_cache[mon] = String(k)
		_dex_loot_cache["_"] = ""   # 비어 있지 않다는 표시
	return String(_dex_loot_cache.get(variant, ""))


func _dex_mat_of(key: String) -> String:
	if key.begins_with("boss:"):
		var bid: String = key.substr(5)
		for rid in RoomsData.ROOMS.keys():
			if String(RoomsData.ROOMS[rid].get("boss", "")) == bid:
				return String(PlayerScript.ZONE_MAT.get(int(RoomsData.ROOMS[rid].get("zone", 1)), ""))
		return ""
	return String(PlayerScript.MAT_FROM.get(key, ""))


# 도감 순서: 몬스터(KINDS 순서) 다음 보스
func _dex_keys() -> Array:
	var out: Array = []
	for k in EnemyScript.KINDS.keys():
		out.append(String(k))
	for b in BossScript.BOSSES.keys():
		out.append("boss:" + String(b))
	return out


func _dex_count(key: String) -> void:
	var kills: Dictionary = _dex["kills"]
	var first: bool = not kills.has(key)
	kills[key] = int(kills.get(key, 0)) + 1
	if first:
		_ach_toast("몬스터 도감에 기록", _dex_name(key) + "   (N 키로 보기)", "dex_toast")   # pixelfx ui/achievement 양피지 리본
	elif not key.begins_with("boss:") and int(kills[key]) == DEX_REVEAL_KILLS and not _dex["weak"].has(key) and _dex_weak_of(key) != "":
		_show_message("도감: %s 의 약점이 밝혀졌다  →  %s" % [_dex_name(key), String(EnemyScript.WEAK_NAMES.get(_dex_weak_of(key), ""))])
	_dex_check_ach()


func _dex_on_kill(_pos: Vector2, _xp: int, variant: String) -> void:
	_dex_count(variant)


func _dex_on_boss_kill(_pos: Vector2, key: String) -> void:
	_dex_count(key)


# 약점 공격이 처음 들어갔을 때
func _dex_on_weak(kind: String, key: String) -> void:
	if _dex["weak"].has(key):
		return
	var known_before: bool = _dex_weak_known(key)
	_dex["weak"][key] = true
	if not known_before:
		_show_message("약점 발견!  %s  →  %s  (피해 증가)" % [_dex_name(key), String(EnemyScript.WEAK_NAMES.get(kind, kind))])
	_dex_check_ach()


func _dex_on_item(id: String) -> void:
	if not PlayerScript.ITEMS.has(id):
		return
	var base: String = PlayerScript.base_id(id)
	if not PlayerScript.ITEMS.has(base):
		return
	var mon: String = String(PlayerScript.ITEMS[base].get("monster", ""))
	for bid in BossScript.BOSSES.keys():   # 보스가 떨어뜨리는 장비 (BOSSES "drop")
		if String(BossScript.BOSSES[bid].get("drop", "")) == base:
			mon = "boss:" + String(bid)
	if mon != "" and not _dex["loot"].has(mon):
		_dex["loot"][mon] = true
		_dex_check_ach()


func _dex_on_mat(mid: String) -> void:
	if not _dex["mats"].has(mid):
		_dex["mats"][mid] = true
		_dex_check_ach()


# 세이브에서 되돌린다. 옛 세이브(도감 없음)는 가진 장비·가방·재료로 찾은 것을 채운다
func _dex_load(v) -> void:
	_dex = {"kills": {}, "weak": {}, "loot": {}, "mats": {}}
	if v is Dictionary:
		var kd = v.get("kills", {})
		if kd is Dictionary:
			for k in kd.keys():
				var n: int = maxi(int(kd[k]), 0)
				if n > 0:
					_dex["kills"][String(k)] = n
		for part in ["weak", "loot", "mats"]:
			_dex[part] = _true_set(v.get(part, {}))
	for cid in PlayerScript.GEAR.keys():
		for slot in PlayerScript.GEAR[cid].keys():
			_dex_on_item(String(PlayerScript.GEAR[cid][slot]))
	for item in _bag:
		_dex_on_item(String(item))
	for mid in PlayerScript.MATS.keys():
		if int(PlayerScript.MATS[mid]) > 0:
			_dex["mats"][String(mid)] = true


# 도감 업적 (DEX_*). _ach_check 와 도감이 바뀔 때 부른다
func _dex_check_ach() -> void:
	var kinds: Array = EnemyScript.KINDS.keys()
	var killed := 0
	var complete := true
	for k in kinds:
		var key: String = String(k)
		if _dex_kills(key) > 0:
			killed += 1
		else:
			complete = false
		var loot: String = _dex_loot_of(key)
		if loot != "" and not _dex["loot"].has(key):
			complete = false
		var mat: String = _dex_mat_of(key)
		if mat != "" and not _dex["mats"].has(mat):
			complete = false
	var weak_all := true
	for key in _dex_keys():
		if not _dex_weak_known(String(key)) or _dex_kills(String(key)) <= 0:
			weak_all = false
	if killed * 2 >= kinds.size() and killed > 0:
		_ach_unlock("DEX_HALF")
	if killed >= kinds.size():
		_ach_unlock("DEX_ALL")
	if weak_all:
		_ach_unlock("DEX_WEAK_ALL")
	if complete and weak_all:
		_ach_unlock("DEX_COMPLETE")


# 몬스터가 나오는 구역 (방 데이터의 pool/ranged/elite/minion, 없으면 room.gd ZONE_ENEMIES)
func _dex_zones() -> Dictionary:
	var out := {}
	for rid in RoomsData.ROOMS.keys():
		var d: Dictionary = RoomsData.ROOMS[rid]
		if String(d.get("kind", "")) == "hub":
			continue
		var z: int = int(d.get("zone", 1))
		var zd: Dictionary = RoomScript.ZONE_ENEMIES.get(z, {})
		var names: Array = []
		names.append_array(d.get("pool", zd.get("pool", [])))
		names.append(String(d.get("ranged", zd.get("ranged", ""))))
		names.append(String(d.get("elite", "")))
		names.append(String(d.get("minion", "")))
		var bid: String = String(d.get("boss", ""))
		if bid != "":
			names.append("boss:" + bid)
		for n in names:
			var key: String = String(n)
			if key == "":
				continue
			if not out.has(key):
				out[key] = []
			if not out[key].has(z):
				out[key].append(z)
	for key in out.keys():
		out[key].sort()
	return out


# 도감 한 줄씩 (DexView 가 그린다)
func _dex_rows() -> Array:
	var zones: Dictionary = _dex_zones()
	var rows: Array = []
	var no := 0
	for key in _dex_keys():
		no += 1
		var boss: bool = String(key).begins_with("boss:")
		var id: String = String(key).substr(5) if boss else String(key)
		var kills: int = _dex_kills(key)
		var seen: bool = kills > 0
		var w: String = _dex_weak_of(key)
		var r := {"key": key, "no": no, "boss": boss, "seen": seen, "kills": kills, "name": _dex_name(key) if seen else "???"}
		r["sheet"] = "res://assets/sprites/%s_%s.png" % ["boss" if boss else "enemy", id]
		var zl := PackedStringArray()
		for z in zones.get(key, []):
			zl.append("%d구역 %s" % [int(z), String(ZONE_NAMES[clampi(int(z) - 1, 0, ZONE_NAMES.size() - 1)])])
		r["where"] = ", ".join(zl)
		var lines := PackedStringArray()
		if boss:
			var bc: Dictionary = BossScript.BOSSES.get(id, {})
			r["sub"] = String(bc.get("name", id))
			lines.append("보스  ·  페이즈 %d" % (Array(bc.get("phases", [])).size() + 1))
			if _boss_times.has(id):
				lines.append("최고 기록  %s" % _fmt_clock(float(_boss_times[id])))
		else:
			var kc: Dictionary = EnemyScript.KINDS.get(id, {})
			r["sub"] = String(DEX_AI_DESC.get(String(kc.get("ai", "")), ""))
			lines.append("체력 x%.2f   공격 x%.2f   속도 x%.2f" % [float(kc.get("hp", 1.0)), float(kc.get("dmg", 1.0)), float(kc.get("spd", 1.0))])
			var st: String = String(kc.get("status", Dictionary(kc.get("shot", {})).get("status", "")))
			if st != "":
				lines.append("거는 상태 이상: %s" % String(PlayerScript.STATUS_LABELS.get(st, st)))
		r["lines"] = lines
		r["weak"] = String(EnemyScript.WEAK_NAMES.get(w, "")) if w != "" else "없음"
		r["weak_hint"] = String(EnemyScript.WEAK_HINTS.get(w, ""))
		r["weak_known"] = _dex_weak_known(key) and seen
		var need: int = 1 if boss else DEX_REVEAL_KILLS
		r["weak_need"] = maxi(need - kills, 0)
		r["loot"] = String(BossScript.BOSSES.get(id, {}).get("drop", "")) if boss else _dex_loot_of(id)
		if not PlayerScript.ITEMS.has(String(r["loot"])):
			r["loot"] = ""
		r["loot_found"] = _dex["loot"].has(key)
		r["loot_name"] = String(PlayerScript.ITEMS[r["loot"]]["name"]) if r["loot"] != "" else ""
		var mat: String = _dex_mat_of(key)
		r["mat"] = mat
		r["mat_found"] = mat != "" and _dex["mats"].has(mat)
		r["mat_name"] = String(PlayerScript.MATERIALS.get(mat, {}).get("name", "")) if mat != "" else ""
		rows.append(r)
	return rows


func _open_dex() -> void:
	if _transitioning or room == null or get_tree().paused:
		return
	if _dex_view != null and is_instance_valid(_dex_view):
		return
	_dex_view = DexView.new()
	add_child(_dex_view)
	var rows: Array = _dex_rows()
	var seen := 0
	var weak := 0
	for r in rows:
		if bool(r["seen"]):
			seen += 1
		if bool(r["weak_known"]):
			weak += 1
	_dex_view.build(_font, rows, "몬스터 도감     기록 %d / %d     약점 %d / %d     수집률 %d%%" % [seen, rows.size(), weak, rows.size(), _ach_collection_percent()])
	await _dex_view.closed
	_dex_view = null


# ---------------------------------------------------------------- 대화창
class DialogueBox extends CanvasLayer:
	signal finished
	var lines: Array = []
	var index: int = 0
	var _panel: ColorRect
	var _name: Label
	var _text: Label
	var _hint: Label
	var _active: bool = false
	var _opened_at: int = 0
	var speaker_colors: Dictionary = {}   # 이름 -> 색 (생존자)

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS  # 게임이 멈춘 동안에도 동작한다
		visible = false

	func build(font: Font) -> void:
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.07, 0.93)
		_panel.position = Vector2(110, 456)
		_panel.size = Vector2(932, 170)
		add_child(_panel)

		_name = Label.new()
		_name.position = Vector2(26, 12)
		_name.add_theme_font_override("font", font)
		_name.add_theme_font_size_override("font_size", 24)
		_panel.add_child(_name)

		_text = Label.new()
		_text.position = Vector2(26, 52)
		_text.size = Vector2(880, 90)
		_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_text.add_theme_font_override("font", font)
		_text.add_theme_font_size_override("font_size", 22)
		_panel.add_child(_text)

		_hint = Label.new()
		_hint.position = Vector2(800, 140)
		_hint.text = "Space / J / A  >>"
		_hint.add_theme_font_size_override("font_size", 14)
		_hint.modulate = Color(1, 1, 1, 0.5)
		_panel.add_child(_hint)

	func start(new_lines: Array) -> void:
		lines = new_lines
		index = 0
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		_show_line()
		get_tree().paused = true

	func _show_line() -> void:
		var l: Array = lines[index]
		var speaker := String(l[0])
		_name.text = speaker
		_text.text = String(l[1])
		_name.modulate = _speaker_color(speaker)

	func _speaker_color(s: String) -> Color:
		match s:
			"내레이션":
				return Color(0.7, 0.7, 0.8)
			"아르덴":
				return Color(0.85, 0.9, 1.0)
			"보르크":
				return Color(1.0, 0.75, 0.5)
			"리젤":
				return Color(0.85, 0.7, 1.0)
			"이안":
				return Color(0.7, 1.0, 0.75)
		if speaker_colors.has(s):   # 생존자는 저마다 색 (main.gd NPCS)
			return speaker_colors[s]
		return Color(1.0, 0.55, 0.55)

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 300:
			return  # 열리자마자 누르고 있던 키로 넘어가 버리지 않게
		var go := false
		if event is InputEventKey and event.pressed and not event.echo:
			go = event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_Z, KEY_E]
		elif event is InputEventMouseButton and event.pressed:
			go = true
		elif event is InputEventJoypadButton and event.pressed:
			go = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]
		if go:
			get_viewport().set_input_as_handled()
			_advance()

	func _advance() -> void:
		index += 1
		if index >= lines.size():
			_active = false
			visible = false
			get_tree().paused = false
			finished.emit()
		else:
			_show_line()


# ---------------------------------------------------------------- 지도 화면 (M / 패드 Start)
# ---------------------------------------------------------------- 인벤토리 / 장비창 (I)
# 왼쪽: 캐릭터별 장비 11칸 (헬멧 상의 하의 장갑 신발 / 귀걸이 x2 반지 x2 / 무기 방패)
# 오른쪽: 파티 공용 가방. 직업마다 쓸 수 있는 무기/방어구가 다르고, 양손 무기를 들면 방패 칸이 막힌다.
class InvMenu extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	const ORIGIN := Vector2(40, 24)
	const PANEL_SIZE := Vector2(1072, 620)
	const SLOT_POS := [Vector2(40, 86), Vector2(40, 166), Vector2(40, 246), Vector2(40, 326), Vector2(40, 406),
		Vector2(336, 86), Vector2(336, 166), Vector2(336, 246), Vector2(336, 326), Vector2(110, 490), Vector2(226, 490)]
	const BAG_POS := Vector2(650, 86)
	const COLS := 8
	const ROWS := 6
	const ITEM_STATS := ["atk", "mag", "def", "str", "con", "int", "mnd", "lck", "hp", "mp"]
	const STAT_NAMES := {"atk": "공격력", "mag": "마법력", "def": "방어력", "str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운", "hp": "체력", "mp": "마나"}
	const SLOT_ORDER := ["weapon", "shield", "helmet", "armor", "pants", "gloves", "boots", "ring", "earring"]

	var font: Font
	var _canvas: Control
	var _active: bool = false
	var _opened_at: int = 0
	var _chars: Array = []
	var _ci: int = 0
	var _levels: Dictionary = {}
	var _actives: Array = []
	var _bag: Array = []
	var _bag_max: int = 48
	var _zone: String = "bag"
	var _ei: int = 0
	var _bi: int = 0
	var _msg: String = ""
	var _msg_until: int = 0
	var _armed: int = -1
	var _stick_next: int = 0
	var _preview: Sprite2D = null   # 가운데 캐릭터 그림 (고른 색으로)
	var _preview_key: String = ""
	var _preview_t: float = 0.0
	var _ui: Dictionary = {}   # 도트 UI 그림 (assets/ui, tools/make_ui.py). 없으면 옛 사각형
	var _head_font: Font = null   # 제목용 도트 글꼴 (Galmuri11, 있으면)
	var _parmed: int = -1   # 장비 프리셋 덮어쓰기 확인 (한 번 더 누르면 저장)
	var _trig_down: Dictionary = {}   # 패드 LT/RT 를 한 번 누를 때 한 번만

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(f: Font) -> void:
		font = f
		_canvas = InvCanvas.new()
		_canvas.menu = self
		add_child(_canvas)
		for n in ["panel", "box", "slot", "rim", "sel", "header"]:
			var up := "res://assets/ui/%s.png" % n
			if ResourceLoader.exists(up):
				_ui[n] = load(up)
		if ResourceLoader.exists("res://assets/fonts/Galmuri11-Bold.ttf"):
			_head_font = load("res://assets/fonts/Galmuri11-Bold.ttf")
		_preview = Sprite2D.new()
		_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_preview.scale = Vector2(5.0, 5.0)
		_preview.position = ORIGIN + Vector2(210.0, 96.0 + 258.0)
		_preview.visible = false
		_canvas.add_child(_preview)

	func open(chars: Array, start_char: String, levels: Dictionary, actives: Array, bag: Array, bag_max: int) -> void:
		_chars = chars
		_levels = levels
		_actives = actives
		_ci = maxi(chars.find(start_char), 0)
		_bag = bag
		_bag_max = bag_max
		_zone = "bag"
		_bi = 0
		_ei = 0
		_armed = -1
		_parmed = -1
		_msg = ""
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _close() -> void:
		_active = false
		visible = false
		get_tree().paused = false

	func _process(delta: float) -> void:
		if _active:
			_update_preview(delta)
			_canvas.queue_redraw()

	# 가운데 캐릭터 그림: 무기 아이템 시트 → 캐릭터 시트 (무기 종류 시트는 건너뜀), 고른 색으로
	func _update_preview(delta: float) -> void:
		var ch: String = _char()
		var item_id: String = PS.base_id(String(_gear().get("weapon", "")))
		var key: String = ch + "|" + item_id
		var hd_path := "res://assets/sprites/hd/player_%s.png" % ch
		if ResourceLoader.exists(hd_path):   # 새 그림체(HD) 시트: 서 있는 줄(0행)을 2배로
			if key != _preview_key:
				_preview_key = key
				_preview.texture = load(hd_path)
				_preview.hframes = PS.HD_COLS
				_preview.vframes = maxi(1, int(_preview.texture.get_height() / 96))
				_preview.scale = Vector2(2.0, 2.0)
				_preview.position = ORIGIN + Vector2(210.0, 96.0 + 196.0)
				_preview.material = null
			_preview.visible = true
			_preview_t += delta
			var idle: Array = PS.HD_IDLE.get(ch, [4, 5.0])   # [장 수, 초당 장 수]
			_preview.frame = int(_preview_t * float(idle[1])) % int(idle[0])
			return
		if key != _preview_key:
			_preview_key = key
			_preview.scale = Vector2(5.0, 5.0)
			_preview.position = ORIGIN + Vector2(210.0, 96.0 + 258.0)
			var path := "res://assets/sprites/player_%s_%s.png" % [ch, item_id]
			if item_id == "" or not ResourceLoader.exists(path):
				path = "res://assets/sprites/player_%s.png" % ch
			if ResourceLoader.exists(path):
				_preview.texture = load(path)
				_preview.hframes = PS.SPRITE_COLS
				_preview.vframes = PS.SPRITE_ROWS
			else:
				_preview.texture = null
		_preview.visible = _preview.texture != null
		if not _preview.visible:
			return
		_preview_t += delta
		_preview.frame = int(_preview_t * 5.0) % 4   # 서 있는 모습
		_preview.material = PS.palette_material(ch, PS.color_of(ch))

	# 캐릭터 색 바꾸기: 풀린 팔레트를 차례로 (user://settings.cfg [colors] 에 저장)
	func _change_color(step: int) -> void:
		var ch: String = _char()
		var i: int = PS.cycle_color(ch, step)
		var locked: int = PS.palettes_locked()
		var text := "%s 색: %s" % [String(PS.CHARS[ch]["name"]), PS.palette_name(i)]
		if locked > 0:
			text += "   (잠긴 색 %d개는 업적으로 풀림)" % locked
		_say(text)
		RS.sfx("ui_move")
		var host: Node = get_parent()
		if host != null and host.has_method("_save_settings"):
			host.call("_save_settings")

	func _char() -> String:
		return String(_chars[_ci])

	func _gear() -> Dictionary:
		return PS.gear_of(_char())

	func _level() -> int:
		return int(_levels.get(_char(), 1))

	# 장비가 바뀌면 지금 그 캐릭터를 조종 중인 플레이어의 능력치를 다시 계산한다
	func _changed() -> void:
		for p in _actives:
			p.recalc_stats()
			p.queue_redraw()

	func _say(text: String) -> void:
		_msg = text
		_msg_until = Time.get_ticks_msec() + 2600

	# ---------- 위치 계산
	func slot_rect(i: int) -> Rect2:
		var v: Vector2 = SLOT_POS[i]
		return Rect2(ORIGIN + v + Vector2(4, 0), Vector2(56, 56))

	func bag_rect(i: int) -> Rect2:
		var col: int = i % COLS
		var row: int = int(floor(float(i) / float(COLS)))
		return Rect2(ORIGIN + BAG_POS + Vector2(float(col) * 50.0, float(row) * 50.0), Vector2(46, 46))

	# 장비 프리셋 칸 (무기·방패 칸 오른쪽)
	func preset_rect(i: int) -> Rect2:
		return Rect2(ORIGIN + Vector2(306, 492 + i * 40), Vector2(120, 32))

	func selected_id() -> String:
		if _zone == "equip":
			return String(_gear().get(String(PS.EQUIP_KEYS[_ei]), ""))
		if _bi < _bag.size():
			return String(_bag[_bi])
		return ""

	# ---------- 입력
	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var dir := Vector2i.ZERO
		var ok := false
		var cancel := false
		var discard := false
		var sort_it := false
		var recolor := false
		var step := 0
		var preset := -1          # 장비 프리셋 번호 (0, 1)
		var preset_store := false  # true 면 지금 장비를 저장, false 면 바꿔 입기
		if event is InputEventKey and event.pressed:
			if event.echo and event.keycode not in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_W, KEY_A, KEY_S, KEY_D]:
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_UP, KEY_W:
					dir = Vector2i(0, -1)
				KEY_DOWN, KEY_S:
					dir = Vector2i(0, 1)
				KEY_LEFT, KEY_A:
					dir = Vector2i(-1, 0)
				KEY_RIGHT, KEY_D:
					dir = Vector2i(1, 0)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_BACKSPACE, KEY_I, KEY_BRACKETLEFT, KEY_TAB:
					cancel = true
				KEY_X, KEY_DELETE:
					discard = true
				KEY_T:
					sort_it = true
				KEY_C:
					recolor = true
				KEY_Q, KEY_PAGEUP:
					step = -1
				KEY_E, KEY_PAGEDOWN:
					step = 1
				KEY_1, KEY_2:   # 1·2 프리셋 입기, Shift+1·2 지금 장비 저장
					preset = 0 if event.keycode == KEY_1 else 1
					preset_store = event.shift_pressed
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					dir = Vector2i(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					dir = Vector2i(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					dir = Vector2i(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					dir = Vector2i(1, 0)
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_RIGHT_STICK:
					cancel = true
				JOY_BUTTON_X:
					discard = true
				JOY_BUTTON_Y:
					sort_it = true
				JOY_BUTTON_BACK:
					recolor = true   # 캐릭터 색 바꾸기 (Back/View 버튼)
				JOY_BUTTON_LEFT_SHOULDER:
					step = -1
				JOY_BUTTON_RIGHT_SHOULDER:
					step = 1
				JOY_BUTTON_LEFT_STICK:   # L3: 다음 프리셋 입기
					preset = (PS.preset_last(_char()) + 1) % PS.PRESET_COUNT
		elif event is InputEventJoypadMotion and (event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT):
			# LT 프리셋 1에 저장, RT 프리셋 2에 저장 (끝까지 눌렀을 때 한 번)
			var was: bool = bool(_trig_down.get(event.axis, false))
			var now_down: bool = event.axis_value > 0.7
			_trig_down[event.axis] = event.axis_value > 0.3 and (was or now_down)
			get_viewport().set_input_as_handled()
			if was or not now_down:
				return
			preset = 0 if event.axis == JOY_AXIS_TRIGGER_LEFT else 1
			preset_store = true
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 \
				and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
			if Time.get_ticks_msec() >= _stick_next:
				_stick_next = Time.get_ticks_msec() + 180
				if event.axis == JOY_AXIS_LEFT_X:
					dir = Vector2i(1 if event.axis_value > 0.0 else -1, 0)
				else:
					dir = Vector2i(0, 1 if event.axis_value > 0.0 else -1)
		elif event is InputEventMouseMotion:
			if _hit(event.position):
				_armed = -1
			get_viewport().set_input_as_handled()
			return
		elif event is InputEventMouseButton and event.pressed and _preset_hit(event.position) >= 0 \
				and (event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT):
			# 프리셋 칸: 왼쪽 클릭 입기, 오른쪽 클릭 저장
			preset = _preset_hit(event.position)
			preset_store = event.button_index == MOUSE_BUTTON_RIGHT
		elif event is InputEventMouseButton and event.pressed:
			if _hit(event.position):
				if event.button_index == MOUSE_BUTTON_LEFT:
					ok = true
				elif event.button_index == MOUSE_BUTTON_RIGHT:
					if _zone == "bag":
						discard = true
					else:
						ok = true
			get_viewport().set_input_as_handled()
			if not (ok or discard):
				return
		else:
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
				get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if cancel:
			_close()
		elif preset >= 0:
			if preset_store:
				_preset_store(preset)
			else:
				_preset_wear(preset)
		elif step != 0:
			_parmed = -1
			if _chars.size() > 1:
				_ci = (_ci + step + _chars.size()) % _chars.size()
				_say("%s  (%s)" % [String(PS.CHARS[_char()]["name"]), String(PS.CHARS[_char()]["job"])])
		elif dir != Vector2i.ZERO:
			_move(dir)
		elif ok:
			_confirm()
		elif discard:
			_discard()
		elif sort_it:
			_bag.sort_custom(_sort_less)
			_say("가방을 정리했습니다")
		elif recolor:
			_change_color(1)

	func _preset_hit(pos: Vector2) -> int:
		for i in range(PS.PRESET_COUNT):
			if preset_rect(i).has_point(pos):
				return i
		return -1

	# 지금 장비를 프리셋에 저장 (이미 다른 장비가 저장돼 있으면 한 번 더 눌러야 덮어씀)
	func _preset_store(i: int) -> void:
		var ch: String = _char()
		if not PS.preset_of(ch, i).is_empty() and not PS.preset_matches(ch, i) and _parmed != i:
			_parmed = i
			RS.sfx("ui_move", 0.7)
			_say("한 번 더 누르면 프리셋 %d에 덮어씁니다" % (i + 1))
			return
		_parmed = -1
		PS.preset_save(ch, i)
		RS.sfx("ui_ok")
		_say("프리셋 %d에 지금 장비를 저장했습니다" % (i + 1))

	func _preset_wear(i: int) -> void:
		_parmed = -1
		var r: Dictionary = PS.preset_wear(_char(), i, _bag, _bag_max)
		if not bool(r["ok"]):
			RS.sfx("ui_move", 0.7)
			if String(r["why"]) == "비어 있음":
				_say("프리셋 %d이 비어 있습니다  (Shift+%d / 오른쪽 클릭으로 저장)" % [i + 1, i + 1])
			else:
				_say(String(r["why"]))
			return
		RS.sfx("ui_ok")
		_bi = clampi(_bi, 0, maxi(_bag.size() - 1, 0))
		_armed = -1
		if int(r["missing"]) > 0:
			_say("프리셋 %d 착용  (없는 장비 %d개는 그대로)" % [i + 1, int(r["missing"])])
		else:
			_say("프리셋 %d 착용" % (i + 1))
		_changed()

	func _sort_less(a, b) -> bool:
		var sa: int = SLOT_ORDER.find(String(PS.ITEMS[a]["slot"]))
		var sb: int = SLOT_ORDER.find(String(PS.ITEMS[b]["slot"]))
		if sa != sb:
			return sa < sb
		return PS.item_score(String(a)) > PS.item_score(String(b))

	func _hit(pos: Vector2) -> bool:
		for i in range(PS.EQUIP_KEYS.size()):
			if slot_rect(i).has_point(pos):
				_zone = "equip"
				_ei = i
				return true
		for i in range(_bag_max):
			if bag_rect(i).has_point(pos):
				_zone = "bag"
				_bi = i
				return true
		return false

	func _move(dir: Vector2i) -> void:
		RS.sfx("ui_move")   # 효과음
		_armed = -1
		if _zone == "bag":
			var col: int = _bi % COLS
			var row: int = int(floor(float(_bi) / float(COLS)))
			if dir.x != 0:
				var nc: int = col + dir.x
				if nc < 0:
					_zone = "equip"
					_ei = 5 + clampi(row, 0, 3)
				elif nc < COLS:
					_bi = row * COLS + nc
			else:
				var nr: int = clampi(row + dir.y, 0, ROWS - 1)
				_bi = nr * COLS + col
			return
		var c: Vector2 = slot_rect(_ei).get_center()
		var best: int = -1
		var best_s: float = 1000000.0
		for i in range(PS.EQUIP_KEYS.size()):
			if i == _ei:
				continue
			var d: Vector2 = slot_rect(i).get_center() - c
			var along: float = d.x * float(dir.x) + d.y * float(dir.y)
			if along <= 1.0:
				continue
			var perp: float = absf(d.x * float(dir.y) - d.y * float(dir.x))
			var s: float = along + perp * 2.0
			if s < best_s:
				best_s = s
				best = i
		if best >= 0:
			_ei = best
		elif dir.x > 0:
			_zone = "bag"
			_bi = clampi(_ei - 5, 0, 3) * COLS

	func _confirm() -> void:
		RS.sfx("ui_ok")   # 효과음
		var gear: Dictionary = _gear()
		if _zone == "bag":
			if _bi >= _bag.size():
				return
			var id: String = String(_bag[_bi])
			var why: String = PS.can_use(_char(), id)
			if why != "":
				_say(why)
				return
			var key: String = PS.target_key_in(gear, id)
			if key == "":
				_say("양손 무기를 든 상태에서는 방패를 쓸 수 없습니다")
				return
			var displaced: int = 0
			if String(gear.get(key, "")) != "":
				displaced += 1
			if key == "weapon" and PS.is_two_handed(id) and String(gear.get("shield", "")) != "":
				displaced += 1
			if displaced - 1 > _bag_max - _bag.size():
				_say("가방이 가득 찼습니다")
				return
			var removed: Array = PS.equip_in(gear, id, key)
			if removed.is_empty():
				_bag.remove_at(_bi)
			else:
				_bag[_bi] = removed[0]
				for k in range(1, removed.size()):
					_bag.append(removed[k])
			_bi = clampi(_bi, 0, maxi(_bag.size() - 1, 0))
			if PS.is_two_handed(id):
				_say("착용: %s   (양손 무기 - 방패 칸 사용 불가)" % PS.ITEMS[id]["name"])
			else:
				_say("착용: " + String(PS.ITEMS[id]["name"]))
			_changed()
		else:
			var ekey: String = String(PS.EQUIP_KEYS[_ei])
			var cur: String = String(gear.get(ekey, ""))
			if cur == "":
				return
			if _bag.size() >= _bag_max:
				_say("가방이 가득 찼습니다")
				return
			gear[ekey] = ""
			_bag.append(cur)
			_say("해제: " + String(PS.ITEMS[cur]["name"]))
			_changed()

	func _discard() -> void:
		if _zone != "bag" or _bi >= _bag.size():
			return
		RS.sfx("ui_move", 0.7)   # 효과음
		if _armed != _bi:
			_armed = _bi
			_say("한 번 더 누르면 버립니다")
			return
		var id: String = String(_bag[_bi])
		_bag.remove_at(_bi)
		_armed = -1
		_bi = clampi(_bi, 0, maxi(_bag.size() - 1, 0))
		_say("버림: " + String(PS.ITEMS[id]["name"]))

	# ---------- 그리기
	# 착용했을 때 달라지는 최종 능력치 (현재 장비와 비교)
	func _derived_delta(id: String, key: String) -> Dictionary:
		var gear: Dictionary = _gear()
		var after: Dictionary = gear.duplicate()
		PS.equip_in(after, id, key)
		var a: Dictionary = PS.stats_for(_char(), _level(), gear)
		var b: Dictionary = PS.stats_for(_char(), _level(), after)
		var out := {}
		for k in ["atk", "mag", "def", "mdef", "max_hp", "max_mp"]:
			out[String(k)] = int(b[String(k)]) - int(a[String(k)])
		return out

	func paint(c: Control) -> void:
		var ch: String = _char()
		var kit: Dictionary = PS.CHARS[ch]
		var gear: Dictionary = _gear()
		var st: Dictionary = PS.stats_for(ch, _level(), gear)
		var vs: Vector2 = c.get_viewport_rect().size
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
		var panel := Rect2(ORIGIN, PANEL_SIZE)
		if not _nine(c, "panel", panel, 16):
			c.draw_rect(panel, Color(0.05, 0.04, 0.1, 0.98))
			c.draw_rect(panel, Color(0.45, 0.38, 0.7), false, 2.0)
		_nine(c, "header", Rect2(ORIGIN + Vector2(PANEL_SIZE.x * 0.5 - 110.0, 12.0), Vector2(220, 40)), 12, 2, true)
		var hf: Font = _head_font if _head_font != null else font
		c.draw_string(hf, ORIGIN + Vector2(0, 42), "인벤토리", HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 24, Color(1.0, 0.9, 0.62))
		var who := "%s  (%s)   Lv %d" % [String(kit["name"]), String(kit["job"]), _level()]
		if _chars.size() > 1:
			who = "◀ Q   " + who + "   E ▶"
		c.draw_string(font, ORIGIN + Vector2(24, 40), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.95, 0.7))

		# 가운데 캐릭터 실루엣
		var cx: float = ORIGIN.x + 210.0
		var top: float = ORIGIN.y + 96.0
		var body: Color = kit["color"]
		c.draw_circle(Vector2(cx, top + 190.0), 150.0, Color(body.r, body.g, body.b, 0.06))
		var has_art: bool = _preview != null and _preview.visible   # 도트 그림이 있으면 _preview 가 고른 색으로 그린다
		if has_art and _preview.vframes <= PS.SPRITE_ROWS:   # 새 그림체(HD) 시트는 색 바꾸기가 꺼져 있어 안내를 숨김
			c.draw_string(font, Vector2(cx - 130.0, top + 360.0), "색: %s   (C / Back 바꾸기)" % PS.palette_name(PS.color_of(ch)),
				HORIZONTAL_ALIGNMENT_CENTER, 260.0, 16, Color(0.85, 0.8, 1.0, 0.85))
		var dark := Color(0.13, 0.11, 0.22)
		var edge := Color(body.r, body.g, body.b, 0.8)
		if not has_art:
			c.draw_circle(Vector2(cx, top + 44.0), 26.0, dark)
			c.draw_arc(Vector2(cx, top + 44.0), 26.0, 0.0, TAU, 28, edge, 2.0)
		var shapes := [Rect2(cx - 34.0, top + 76.0, 68.0, 120.0), Rect2(cx - 54.0, top + 80.0, 18.0, 100.0),
			Rect2(cx + 36.0, top + 80.0, 18.0, 100.0), Rect2(cx - 32.0, top + 198.0, 28.0, 130.0),
			Rect2(cx + 4.0, top + 198.0, 28.0, 130.0)]
		for r in shapes:
			if has_art:
				break
			c.draw_rect(r, dark)
			c.draw_rect(r, edge, false, 2.0)
		var wid: String = String(gear.get("weapon", ""))
		if wid != "" and not has_art:
			if not RS.draw_item_icon(c, wid, Vector2(cx + 70.0, top + 150.0), 2):
				_icon(c, Vector2(cx + 70.0, top + 150.0), "weapon", PS.rarity_color(wid), PS.is_two_handed(wid), 30.0, _wt(wid))
		var sid: String = String(gear.get("shield", ""))
		if sid != "" and not has_art:
			if not RS.draw_item_icon(c, sid, Vector2(cx - 70.0, top + 140.0), 2):
				_icon(c, Vector2(cx - 70.0, top + 140.0), "shield", PS.rarity_color(sid), false, 26.0)

		# 장비 칸
		for i in range(PS.EQUIP_KEYS.size()):
			var key: String = String(PS.EQUIP_KEYS[i])
			var r2: Rect2 = slot_rect(i)
			var id: String = String(gear.get(key, ""))
			var blocked: bool = PS.slot_blocked_in(gear, key)
			var hint_slot: String = key
			if key.begins_with("ring"):
				hint_slot = "ring"
			elif key.begins_with("ear"):
				hint_slot = "earring"
			_slot_box(c, r2, id, hint_slot, blocked, _zone == "equip" and _ei == i)
			c.draw_string(font, r2.position + Vector2(-8, 72), String(PS.EQUIP_LABELS[key]), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 13, Color(1, 1, 1, 0.65))

		# 능력치
		var sx: float = ORIGIN.x + 440.0
		var sy: float = ORIGIN.y + 100.0
		c.draw_string(font, Vector2(sx, sy), "능력치", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.75, 1.0))
		var lines := [
			["체력 HP", "%d" % int(st["max_hp"]), Color(1.0, 0.6, 0.65)],
			["마나 MP", "%d" % int(st["max_mp"]), Color(0.6, 0.8, 1.0)],
			["힘 STR", "%d" % int(st["str"]), Color(1, 1, 1)],
			["체질 CON", "%d" % int(st["con"]), Color(1, 1, 1)],
			["지능 INT", "%d" % int(st["int"]), Color(1, 1, 1)],
			["정신력 MND", "%d" % int(st["mnd"]), Color(1, 1, 1)],
			["행운 LCK", "%d" % int(st["lck"]), Color(1, 1, 1)],
			["공격력 ATK", "%d" % int(st["atk"]), Color(1.0, 0.8, 0.5)],
			["마법력 MAG", "%d" % int(st["mag"]), Color(0.8, 0.7, 1.0)],
			["방어력 DEF", "%d" % int(st["def"]), Color(0.6, 0.9, 1.0)],
			["마법방어 MDEF", "%d" % int(st["mdef"]), Color(0.7, 0.8, 1.0)],
			["치명타", "%d%%" % int(round(float(st["crit"]) * 100.0)), Color(1.0, 0.9, 0.5)],
		]
		for i in range(lines.size()):
			var ly: float = sy + 28.0 + float(i) * 24.0
			c.draw_string(font, Vector2(sx, ly), String(lines[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.7))
			c.draw_string(font, Vector2(sx + 130.0, ly), String(lines[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, 56.0, 16, lines[i][2])
		var two: bool = PS.is_two_handed(wid)
		var wl := PackedStringArray()
		for w in kit["weapons"]:
			wl.append(String(PS.WTYPE_LABELS[w]))
		var al := PackedStringArray()
		for a in kit["armors"]:
			al.append(String(PS.ATYPE_LABELS[a]))
		var rid: String = PS.ranged_id_for(ch, gear)
		var iy: float = sy + 28.0 + 12.0 * 24.0 + 14.0
		var el: String = PS.element_of(ch, gear)
		if el == "":
			c.draw_string(font, Vector2(sx, iy + 66.0), "K 원거리  " + String(PS.RANGED[rid]["label"]), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(1.0, 0.95, 0.5))
		else:   # 리젤: 지팡이 속성 (기술 이름은 무기 설명에)
			c.draw_string(font, Vector2(sx, iy + 66.0), "K 속성  %s · %s" % [PS.ELEMENT_NAMES[el], PS.ELEMENT_SKILLS[el]["k"]["label"]], HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, PS.ELEMENT_COLORS[el])
		c.draw_string(font, Vector2(sx, iy), "무기  " + " / ".join(wl), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(1, 0.85, 0.55))
		c.draw_string(font, Vector2(sx, iy + 22.0), "방어구  " + " / ".join(al), HORIZONTAL_ALIGNMENT_LEFT, 200.0, 14, Color(0.6, 0.85, 1.0))
		var shield_txt := "방패  " + ("사용 불가 (양손 무기)" if two else ("사용 가능" if bool(kit["shield"]) else "사용 불가 (직업)"))
		c.draw_string(font, Vector2(sx, iy + 44.0), shield_txt, HORIZONTAL_ALIGNMENT_LEFT, 200.0,
			14, Color(1, 0.5, 0.5) if (two or not bool(kit["shield"])) else Color(0.6, 1, 0.65))
		# 방어구 세트 효과 (같은 재질·단계 3부위 / 5부위)
		var set_n: int = int(st.get("set_count", 0))
		if set_n >= 2:
			var smat: String = String(st["set_mat"])
			var stier: int = int(st["set_tier"])
			c.draw_string(font, Vector2(sx, iy + 92.0), "%s  %d/5" % [PS.armor_set_name(smat, stier), set_n], HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
				Color(0.55, 1.0, 0.8) if set_n >= 3 else Color(0.7, 0.7, 0.8))
			c.draw_string(font, Vector2(sx, iy + 112.0), "3부위  " + PS.set_effect_text(smat, stier, "p3"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				Color(0.55, 1.0, 0.8) if set_n >= 3 else Color(1, 1, 1, 0.4))
			c.draw_string(font, Vector2(sx, iy + 130.0), "5부위  " + PS.set_effect_text(smat, stier, "p5"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
				Color(0.55, 1.0, 0.8) if set_n >= 5 else Color(1, 1, 1, 0.4))

		# 장비 프리셋 (마지막으로 입은 것은 금색 테두리, 지금 장비와 같으면 ●)
		var plast: int = PS.preset_last(ch)
		for i in range(PS.PRESET_COUNT):
			var pr: Rect2 = preset_rect(i)
			var pset: Dictionary = PS.preset_of(ch, i)
			var same: bool = PS.preset_matches(ch, i)
			if _nine(c, "box", pr, 10, 1):
				if i == plast:
					_nine(c, "rim", pr, 7, 1, false, Color(1.0, 0.85, 0.4))
			else:
				c.draw_rect(pr, Color(0.09, 0.08, 0.16))
				c.draw_rect(pr, Color(1.0, 0.85, 0.4) if i == plast else Color(0.35, 0.3, 0.55), false, 2.0)
			if _parmed == i:
				c.draw_rect(pr, Color(1.0, 0.6, 0.2, 0.25))
			var ptxt: String = "%s프리셋 %d" % ["● " if same else "", i + 1]
			c.draw_string(font, pr.position + Vector2(8, 21), ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
				Color(1, 1, 1, 0.4) if pset.is_empty() else Color(1.0, 0.95, 0.75))
			var pw: String = String(pset.get("weapon", ""))
			if pw != "" and PS.ITEMS.has(pw):
				RS.draw_item_icon(c, pw, pr.position + Vector2(pr.size.x - 17.0, pr.size.y * 0.5), 1)
			elif pset.is_empty():
				c.draw_string(font, pr.position + Vector2(0, 21), "비어 있음 ", HORIZONTAL_ALIGNMENT_RIGHT, pr.size.x, 12, Color(1, 1, 1, 0.3))
		c.draw_string(font, preset_rect(PS.PRESET_COUNT - 1).end + Vector2(-120, 14), "1·2 입기  Shift 저장", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Color(1, 1, 1, 0.4))

		# 가방
		c.draw_string(font, ORIGIN + BAG_POS + Vector2(0, -12), "가방  %d / %d" % [_bag.size(), _bag_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.8, 0.75, 1.0))
		for i in range(_bag_max):
			var r3: Rect2 = bag_rect(i)
			var bid: String = ""
			if i < _bag.size():
				bid = String(_bag[i])
			var skin: bool = _nine(c, "slot", r3, 7)
			if not skin:
				c.draw_rect(r3, Color(0.09, 0.08, 0.16) if bid != "" else Color(0.07, 0.06, 0.12))
			if bid != "":
				var ok_use: bool = PS.can_use(ch, bid) == ""
				var icol: Color = PS.slot_color(String(PS.ITEMS[bid]["slot"]))
				if not ok_use:
					icol = Color(0.5, 0.35, 0.35)
				if not (skin and _nine(c, "rim", r3, 7, 2, false, PS.rarity_color(bid) if ok_use else Color(0.45, 0.3, 0.3))):
					c.draw_rect(r3, PS.rarity_color(bid) if ok_use else Color(0.45, 0.3, 0.3), false, 2.0)
				# 도트 아이콘 (못 쓰는 장비는 붉게 어둡게). 그림 파일이 없으면 옛 도형
				if not RS.draw_item_icon(c, bid, r3.get_center(), 2, Color(1, 1, 1) if ok_use else Color(0.6, 0.42, 0.42)):
					_icon(c, r3.get_center(), String(PS.ITEMS[bid]["slot"]), icol, PS.is_two_handed(bid), 16.0, _wt(bid))
			elif not skin:
				c.draw_rect(r3, Color(0.2, 0.18, 0.3), false, 1.0)
			if _zone == "bag" and _bi == i:
				if not _nine(c, "sel", r3.grow(4.0), 9):
					c.draw_rect(r3.grow(2.0), Color(1.0, 0.9, 0.4), false, 3.0)
				if _armed == i:
					c.draw_rect(r3, Color(1.0, 0.2, 0.2, 0.3))

		# 설명 칸
		var dbox := Rect2(ORIGIN + Vector2(650, 396), Vector2(400, 188))
		if not _nine(c, "box", dbox, 10):
			c.draw_rect(dbox, Color(0.08, 0.07, 0.15))
			c.draw_rect(dbox, Color(0.35, 0.3, 0.55), false, 2.0)
		var sel: String = selected_id()
		if sel != "":
			var it: Dictionary = PS.ITEMS[sel]
			var tx: float = dbox.position.x + 14.0
			var ty: float = dbox.position.y + 26.0
			var usable: String = PS.can_use(ch, sel)
			c.draw_string(font, Vector2(tx, ty), String(it["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, PS.rarity_color(sel))
			var kind := String(PS.SLOT_LABELS[it["slot"]])
			if it.has("wtype"):
				kind += " · " + String(PS.WTYPE_LABELS[it["wtype"]]) + (" · 양손" if PS.is_two_handed(sel) else " · 한손")
			elif it.has("atype"):
				kind += " · " + String(PS.ATYPE_LABELS[it["atype"]])
			if not RS.draw_item_icon(c, sel, Vector2(dbox.end.x - 40.0, dbox.position.y + 40.0), 3):
				_icon(c, Vector2(dbox.end.x - 40.0, dbox.position.y + 40.0), String(it["slot"]), PS.slot_color(String(it["slot"])),
					PS.is_two_handed(sel), 44.0, _wt(sel))
			c.draw_string(font, Vector2(tx, ty + 22.0), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.6))
			var wsy: float = 0.0   # 무기면 종류의 성질 한 줄만큼 아래로
			if it.has("wtype"):   # 무기 종류의 성질 (리치·속도·모션)
				wsy = 16.0
				c.draw_string(font, Vector2(tx, ty + 40.0), PS.weapon_style_text(String(it["wtype"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.85, 0.75, 0.5, 0.85))
			# 2026-12-27: 줄을 먼저 다 모은 뒤 칸 높이에 맞춰 간격을 정한다 (줄이 많은 장비에서 맨 아래 비교 줄과 겹치던 것)
			# 새 설명 줄은 notes 에 [글, 색] 을 더하기만 하면 된다
			var stats: Array = []
			for k in ITEM_STATS:
				var v: int = PS.item_stat(sel, String(k))
				if v != 0:
					stats.append("%s  +%d" % [String(STAT_NAMES[k]), v])
			var notes: Array = []
			var wel: String = PS.weapon_element(sel)
			if wel != "" and usable == "":   # 지팡이·완드: 리젤이 K / 위+K / 아래+K 로 쓰는 속성 기술
				notes.append([PS.element_text(wel), PS.ELEMENT_COLORS[wel]])
			if wel == "" and it.has("ranged"):
				notes.append(["착용 시 K 원거리 → %s (리젤은 지팡이 속성)" % String(PS.RANGED[it["ranged"]]["label"]), Color(1.0, 0.95, 0.5)])
			elif it.has("status"):
				notes.append(["공격 시 가끔 %s" % String(PS.STATUS_LABELS.get(String(it["status"]), "")), Color(0.6, 1.0, 0.6)])
			elif it.has("holy"):
				notes.append(["성스러움: 끼면 공격이 성스러움 약점에 들어감", Color(1.0, 0.95, 0.7)])
			elif it.has("light"):   # 등불: 어두운 방의 불빛 반경
				notes.append(["등불 %d단계 · 어두운 방에서 더 멀리 보임" % int(it["light"]), Color(1.0, 0.82, 0.45)])
			if it.has("monster"):
				notes.append(["고유 전리품 · %s만 떨어뜨림" % String(PS.MONSTER_NAMES.get(String(it["monster"]), "몬스터")), Color(0.5, 0.95, 0.9)])
			if it.has("relic"):
				notes.append(["숨은 유물 · 세상에 하나뿐, 숨은 상자에서만 나옴", Color(0.35, 1.0, 0.85)])
			var piece: Dictionary = PS.set_piece(sel)
			if it.has("zone_min"):
				var zm: int = int(it["zone_min"])
				var ztxt: String = ("전설 · " if zm >= 8 else "") + "%d구역부터 나오는 후반 전리품" % zm
				if not piece.is_empty():
					ztxt = "%d구역 전리품 · %s" % [zm, PS.armor_set_name(String(piece["mat"]), int(piece["tier"]))]   # 세트 방어구는 세트 이름을 함께
				notes.append([ztxt, PS.rarity_color(sel)])
			elif not piece.is_empty():
				# 세트 방어구: 세트 이름 (3부위 / 5부위 효과는 왼쪽 능력치 아래에)
				notes.append([PS.armor_set_name(String(piece["mat"]), int(piece["tier"])) + "  (3·5부위 효과)", Color(0.55, 1.0, 0.8)])
			# 맨 아래: 못 쓰는 까닭, 또는 바꿔 끼면 달라지는 능력치 (한 줄에 3개)
			var warn: String = usable
			var hint_txt := ""
			var diffs: Array = []
			if warn == "" and _zone == "bag":
				var key2: String = PS.target_key_in(gear, sel)
				if key2 == "":
					warn = "양손 무기 착용 중에는 방패를 쓸 수 없습니다"
				else:
					hint_txt = "Enter / A : 착용"
					var d: Dictionary = _derived_delta(sel, key2)
					var names := {"atk": "공격력", "mag": "마법력", "def": "방어력", "mdef": "마법방어", "max_hp": "체력", "max_mp": "마나"}
					for k in ["atk", "mag", "def", "mdef", "max_hp", "max_mp"]:
						var dv: int = int(d[String(k)])
						if dv != 0:
							diffs.append(["%s %s%d" % [String(names[k]), "▲+" if dv > 0 else "▼", dv], Color(0.5, 1.0, 0.55) if dv > 0 else Color(1.0, 0.45, 0.45)])
			elif warn == "":
				hint_txt = "Enter / A : 해제"
			var stat_cols: int = 3 if stats.size() > 4 else 2   # 능력치가 많은 장비는 한 줄에 3개
			var stat_rows: int = int(ceilf(float(stats.size()) / float(stat_cols)))
			var foot_rows: int = 1 if warn != "" else int(ceilf(float(diffs.size()) / 3.0))
			var first: float = ty + 48.0 + (4.0 if stat_cols == 3 and wsy == 0.0 else wsy)   # 셋째 칸이 오른쪽 위 아이콘에 닿지 않게
			var last: float = dbox.end.y - 14.0
			var step: float = minf(20.0, (last - first) / float(maxi(stat_rows + notes.size() + foot_rows - 1, 1)))
			# 안내는 맨 아랫줄 오른쪽. 비교가 그 자리까지 차면 한 줄 위로 올리고, 그럴 자리도 없으면 뺀다 (창 맨 아래에도 같은 안내가 있음)
			var tail: int = diffs.size() - (foot_rows - 1) * 3 if not diffs.is_empty() else 0
			if hint_txt != "" and (tail > 2 or foot_rows == 0):
				var step2: float = minf(20.0, (last - first) / float(maxi(stat_rows + notes.size() + foot_rows, 1)))
				if step2 >= 16.0:
					step = step2
					foot_rows += 1
				else:
					hint_txt = ""
			for i in range(stats.size()):
				c.draw_string(font, Vector2(tx + float(i % stat_cols) * (126.0 if stat_cols == 3 else 190.0), first + float(int(i / float(stat_cols))) * step), String(stats[i]),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.95, 1.0))
			for i in range(notes.size()):
				c.draw_string(font, Vector2(tx, first + float(stat_rows + i) * step), String(notes[i][0]), HORIZONTAL_ALIGNMENT_LEFT, 372.0, 14, notes[i][1])
			var foot: float = last - float(foot_rows - 1) * step
			if warn != "":
				c.draw_string(font, Vector2(tx, last), warn, HORIZONTAL_ALIGNMENT_LEFT, 372.0, 14, Color(1, 0.5, 0.5))
			for i in range(diffs.size()):
				c.draw_string(font, Vector2(tx + float(i % 3) * 126.0, foot + float(int(i / 3.0)) * step), String(diffs[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, diffs[i][1])
			if hint_txt != "":
				c.draw_string(font, Vector2(tx + 250.0, last), hint_txt, HORIZONTAL_ALIGNMENT_RIGHT, 122.0, 13, Color(1, 1, 1, 0.45))
		else:
			var hint := "비어 있음"
			if _zone == "equip" and PS.slot_blocked_in(gear, String(PS.EQUIP_KEYS[_ei])):
				hint = "양손 무기를 들고 있어 방패 칸을 쓸 수 없습니다"
			c.draw_string(font, dbox.position + Vector2(14, 34), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.45))
		if Time.get_ticks_msec() < _msg_until:
			c.draw_string(font, ORIGIN + Vector2(0, 598), _msg, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 18, Color(1.0, 0.92, 0.55))
		c.draw_string(font, ORIGIN + Vector2(0, 614), "방향키 이동    Enter / J / A  착용·해제    X / Del  버리기(두 번)    T / Y  정렬    C / Back  색    Q E / LB RB  캐릭터 전환    1 2 / L3  프리셋 입기 (Shift / LT RT 저장)    I / Esc / B  닫기",
			HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 13, Color(1, 1, 1, 0.5))

	func _slot_box(c: Control, r: Rect2, id: String, slot: String, blocked: bool, selected: bool) -> void:
		var skin: bool = _nine(c, "slot", r, 7)
		if not skin:
			c.draw_rect(r, Color(0.09, 0.08, 0.16))
		if id != "":
			if not (skin and _nine(c, "rim", r, 7, 2, false, PS.rarity_color(id))):
				c.draw_rect(r, PS.rarity_color(id), false, 3.0)
			if not RS.draw_item_icon(c, id, r.get_center(), 2):
				_icon(c, r.get_center(), slot, PS.slot_color(slot), PS.is_two_handed(id), 24.0, _wt(id))
		else:
			if not skin:
				c.draw_rect(r, Color(0.35, 0.3, 0.55), false, 2.0)
			_icon(c, r.get_center(), slot, Color(1, 1, 1, 0.13), false, 22.0)
		if blocked:
			c.draw_rect(r, Color(0, 0, 0, 0.62))
			c.draw_line(r.position + Vector2(10, 10), r.end - Vector2(10, 10), Color(1, 0.35, 0.35), 4.0)
			c.draw_line(r.position + Vector2(r.size.x - 10.0, 10.0), r.position + Vector2(10.0, r.size.y - 10.0), Color(1, 0.35, 0.35), 4.0)
		if selected:
			if not _nine(c, "sel", r.grow(5.0), 9):
				c.draw_rect(r.grow(3.0), Color(1.0, 0.9, 0.4), false, 3.0)

	# 9칸 나눔 도트 그림을 r 에 sc 배로 그린다 (모서리 m 픽셀은 그대로, 변·가운데는 잘라 이어 붙임). 그림이 없으면 false
	func _nine(c: Control, n: String, r: Rect2, m: int, sc: int = 2, stretch_mid: bool = false, tint: Color = Color(1, 1, 1)) -> bool:
		var tex: Texture2D = _ui.get(n)
		if tex == null:
			return false
		var tw: int = tex.get_width()
		var th: int = tex.get_height()
		var mw: int = mini(m, tw / 2)
		var mh: int = mini(m, th / 2)
		var x0: float = round(r.position.x)
		var y0: float = round(r.position.y)
		var x1: float = round(r.end.x)
		var y1: float = round(r.end.y)
		var cw: float = float(mw * sc)
		var ch: float = float(mh * sc)
		var xs := [[x0, x0 + cw, 0, mw], [x0 + cw, x1 - cw, mw, tw - mw * 2], [x1 - cw, x1, tw - mw, mw]]
		var ys := [[y0, y0 + ch, 0, mh], [y0 + ch, y1 - ch, mh, th - mh * 2], [y1 - ch, y1, th - mh, mh]]
		for yi in range(3):
			for xi in range(3):
				var ax: float = xs[xi][0]
				var bx: float = xs[xi][1]
				var ay: float = ys[yi][0]
				var by: float = ys[yi][1]
				if bx <= ax or by <= ay:
					continue
				var sx: int = int(xs[xi][2])
				var sw: int = int(xs[xi][3])
				var sy: int = int(ys[yi][2])
				var shh: int = int(ys[yi][3])
				if sw <= 0 or shh <= 0:
					continue
				if stretch_mid or (xi != 1 and yi != 1):
					c.draw_texture_rect_region(tex, Rect2(ax, ay, bx - ax, by - ay), Rect2(sx, sy, sw, shh), tint)
					continue
				# 변·가운데는 원래 크기 조각을 이어 붙인다 (늘이면 도트가 뭉개짐)
				var stepx: float = float(sw * sc) if xi == 1 else bx - ax
				var stepy: float = float(shh * sc) if yi == 1 else by - ay
				var yy: float = ay
				while yy < by - 0.5:
					var hh: float = minf(stepy, by - yy)
					var xx: float = ax
					while xx < bx - 0.5:
						var ww: float = minf(stepx, bx - xx)
						var srw: float = float(sw) * ww / stepx if xi == 1 else float(sw)
						var srh: float = float(shh) * hh / stepy if yi == 1 else float(shh)
						c.draw_texture_rect_region(tex, Rect2(xx, yy, ww, hh), Rect2(sx, sy, srw, srh), tint)
						xx += stepx
					yy += stepy
		return true

	func _wt(id: String) -> String:
		if id == "":
			return ""
		return String(PS.ITEMS[id].get("wtype", ""))

	# 무기 종류마다 다른 모양: 검 / 대검 / 도끼 / 둔기 / 단검(아래로 든 칼날) / 지팡이 / 완드
	func _weapon_icon(c: Control, ctr: Vector2, col: Color, two: bool, h: float, wtype: String) -> void:
		var wood := Color(0.6, 0.45, 0.27)
		var steel := col
		var base: Vector2 = ctr + Vector2(-h * 0.85, h * 0.95)
		var tip: Vector2 = ctr + Vector2(h * 0.55, -h * 0.65)
		match wtype:
			"axe":
				c.draw_line(base, tip, wood, 4.0)
				var heads: Array = [1.0]
				if two:
					heads.append(-1.0)
				for sgn in heads:
					var m: float = float(sgn)
					c.draw_colored_polygon(PackedVector2Array([
						tip + Vector2(-0.15 * h * m, -0.5 * h), tip + Vector2(0.6 * h * m, -0.85 * h),
						tip + Vector2(0.85 * h * m, 0.1 * h), tip + Vector2(0.1 * h * m, 0.3 * h)]), steel)
			"mace":
				c.draw_line(base, tip, wood, 4.0)
				if two:
					c.draw_rect(Rect2(tip + Vector2(-h * 0.55, -h * 0.5), Vector2(h * 1.1, h * 0.8)), steel)
					c.draw_rect(Rect2(tip + Vector2(-h * 0.55, -h * 0.5), Vector2(h * 1.1, h * 0.8)), Color(0, 0, 0, 0.35), false, 2.0)
				else:
					c.draw_circle(tip, h * 0.45, steel)
					for i in range(8):
						var ang: float = float(i) * TAU / 8.0
						c.draw_line(tip + Vector2(cos(ang), sin(ang)) * h * 0.45, tip + Vector2(cos(ang), sin(ang)) * h * 0.75, steel, 2.0)
			"dagger":
				# 칼날이 아래를 향하게 거꾸로 쥔 단검
				c.draw_line(ctr + Vector2(0, -h * 0.95), ctr + Vector2(0, -h * 0.45), wood, 4.0)
				c.draw_line(ctr + Vector2(-h * 0.5, -h * 0.45), ctr + Vector2(h * 0.5, -h * 0.45), Color(0.85, 0.7, 0.4), 4.0)
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.2, -h * 0.4), ctr + Vector2(h * 0.2, -h * 0.4), ctr + Vector2(0, h * 1.0)]), steel)
			"staff":
				c.draw_line(ctr + Vector2(-h * 0.8, h * 1.05), ctr + Vector2(h * 0.55, -h * 0.55), wood, 4.0)
				c.draw_circle(ctr + Vector2(h * 0.65, -h * 0.7), h * 0.55, Color(steel.r, steel.g, steel.b, 0.28))
				c.draw_circle(ctr + Vector2(h * 0.65, -h * 0.7), h * 0.34, steel)
				c.draw_circle(ctr + Vector2(h * 0.6, -h * 0.76), h * 0.12, Color(1, 1, 1, 0.85))
			"wand":
				var wt: Vector2 = ctr + Vector2(h * 0.45, -h * 0.5)
				c.draw_line(ctr + Vector2(-h * 0.65, h * 0.75), wt, wood, 3.0)
				c.draw_line(wt + Vector2(-h * 0.35, 0), wt + Vector2(h * 0.35, 0), steel, 2.0)
				c.draw_line(wt + Vector2(0, -h * 0.35), wt + Vector2(0, h * 0.35), steel, 2.0)
				c.draw_circle(wt, h * 0.16, Color(1, 1, 1, 0.9))
			_:
				# 검(한손) / 대검(양손): 대검은 더 굵고 긴 칼날과 넓은 가드
				var w: float = 8.0 if two else 4.0
				c.draw_line(ctr + Vector2(-h * 0.7, h * 0.7), ctr + Vector2(h * 1.0, -h * 1.1), steel, w)
				var g1: Vector2 = ctr + Vector2(-h * 0.9, h * 0.1) if not two else ctr + Vector2(-h * 1.1, -h * 0.1)
				var g2: Vector2 = ctr + Vector2(-h * 0.1, h * 0.9) if not two else ctr + Vector2(h * 0.1, h * 1.1)
				c.draw_line(g1, g2, Color(0.85, 0.7, 0.4), 4.0)
				c.draw_circle(ctr + Vector2(-h * 1.0, h * 1.0), 3.0, wood)

	func _icon(c: Control, ctr: Vector2, slot: String, col: Color, two: bool, s: float, wtype: String = "") -> void:
		var h: float = s * 0.5
		match slot:
			"weapon":
				_weapon_icon(c, ctr, col, two, h, wtype)
			"shield":
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.8, -h * 0.9), ctr + Vector2(h * 0.8, -h * 0.9), ctr + Vector2(h * 0.8, h * 0.1),
					ctr + Vector2(0, h * 1.0), ctr + Vector2(-h * 0.8, h * 0.1)]), col)
				c.draw_line(ctr + Vector2(0, -h * 0.8), ctr + Vector2(0, h * 0.8), Color(0, 0, 0, 0.3), 2.0)
			"helmet":
				c.draw_circle(ctr + Vector2(0, -h * 0.1), h * 0.85, col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.85, -h * 0.1), Vector2(h * 1.7, h * 0.8)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.5, -h * 0.05), Vector2(h * 1.0, h * 0.25)), Color(0, 0, 0, 0.45))
			"armor":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.6, -h * 0.8), Vector2(h * 1.2, h * 1.7)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 1.05, -h * 0.8), Vector2(h * 0.45, h * 0.9)), col)
				c.draw_rect(Rect2(ctr + Vector2(h * 0.6, -h * 0.8), Vector2(h * 0.45, h * 0.9)), col)
				c.draw_line(ctr + Vector2(0, -h * 0.8), ctr + Vector2(0, h * 0.9), Color(0, 0, 0, 0.3), 2.0)
			"pants":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.7, -h * 0.9), Vector2(h * 1.4, h * 0.6)), col)
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.7, -h * 0.4), Vector2(h * 0.6, h * 1.4)), col)
				c.draw_rect(Rect2(ctr + Vector2(h * 0.1, -h * 0.4), Vector2(h * 0.6, h * 1.4)), col)
			"gloves":
				c.draw_rect(Rect2(ctr + Vector2(-h * 0.6, -h * 0.1), Vector2(h * 1.2, h * 1.0)), col)
				for i in range(4):
					c.draw_rect(Rect2(ctr + Vector2(-h * 0.6 + float(i) * h * 0.32, -h * 0.9), Vector2(h * 0.25, h * 0.9)), col)
			"boots":
				c.draw_colored_polygon(PackedVector2Array([
					ctr + Vector2(-h * 0.5, -h * 0.9), ctr + Vector2(h * 0.2, -h * 0.9), ctr + Vector2(h * 0.2, h * 0.2),
					ctr + Vector2(h * 0.9, h * 0.5), ctr + Vector2(h * 0.9, h * 0.9), ctr + Vector2(-h * 0.5, h * 0.9)]), col)
			"ring":
				c.draw_arc(ctr + Vector2(0, h * 0.15), h * 0.7, 0.0, TAU, 24, col, 4.0)
				c.draw_circle(ctr + Vector2(0, -h * 0.6), h * 0.28, Color(1, 1, 1, col.a))
			"earring":
				c.draw_arc(ctr + Vector2(0, -h * 0.4), h * 0.38, 0.0, TAU, 20, col, 3.0)
				c.draw_circle(ctr + Vector2(0, h * 0.5), h * 0.34, col)


class InvCanvas extends Control:
	var menu = null

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 도트 아이콘이 번지지 않게

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if menu != null and menu._active:
			menu.paint(self)


class MapView extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 효과음
	var _canvas = null
	var _active: bool = false
	var _opened_at: int = 0
	var game = null           # main (핀을 저장할 곳)
	var _cursor: String = ""  # 핀을 달 방 (지도를 열면 지금 방)
	var _mode: String = ""    # "" 둘러보기 / "icon" 아이콘 고르기 / "note" 메모 쓰기
	var _pick: int = 0        # 고르는 아이콘 (0 = 없음)
	var _note: LineEdit = null
	var _stick_ready: bool = true

	func _init() -> void:
		layer = 32
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_canvas = MapCanvas.new()
		add_child(_canvas)
		# 메모 입력 칸 (키보드, 한글 입력기 사용 가능)
		_note = LineEdit.new()
		_note.visible = false
		_note.max_length = MapPainter.PIN_NOTE_MAX
		_note.placeholder_text = "메모 (Enter 저장, Esc 취소)"
		_note.add_theme_font_override("font", font)
		_note.add_theme_font_size_override("font_size", 18)
		_note.process_mode = Node.PROCESS_MODE_ALWAYS
		_note.text_submitted.connect(_on_note_submitted)
		add_child(_note)

	func open(st: Dictionary) -> void:
		_cursor = String(st["current"])
		_mode = ""
		_note.visible = false
		_canvas.st = st
		_sync()
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _sync() -> void:
		_canvas.st["cursor"] = _cursor
		_canvas.st["pin_mode"] = _mode
		_canvas.st["pin_pick"] = _pick

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _close() -> void:
		_active = false
		visible = false
		_mode = ""
		_note.visible = false
		_note.release_focus()
		get_tree().paused = false

	func _pin_of(rid: String) -> Dictionary:
		var pins: Dictionary = _canvas.st.get("pins", {})
		var pin: Dictionary = pins.get(rid, {})
		return pin

	# 방향으로 가장 가까운 아는 방으로 커서를 옮긴다
	func _move(dir: Vector2) -> void:
		var st: Dictionary = _canvas.st
		var rooms: Dictionary = st["rooms"]
		if not rooms.has(_cursor):
			return
		var c: Vector2 = MapPainter.pos_of(rooms[_cursor])
		var best := ""
		var best_score := 1e9
		for rid in rooms.keys():
			var id: String = String(rid)
			if id == _cursor or not MapPainter.known(st, id):
				continue
			var v: Vector2 = MapPainter.pos_of(rooms[id]) - c
			var along: float = v.dot(dir)
			if along <= 0.0:
				continue
			var score: float = along + absf(v.cross(dir)) * 2.5
			if score < best_score:
				best_score = score
				best = id
		if best != "":
			_cursor = best
			RS.sfx("ui_move")
			_sync()

	func _start_edit() -> void:
		if not MapPainter.known(_canvas.st, _cursor):
			return
		_pick = int(_pin_of(_cursor).get("icon", 0))
		_mode = "icon"
		RS.sfx("ui_ok")
		_sync()

	func _save_pin(note: String) -> void:
		if game != null and game.has_method("_set_map_pin"):
			game._set_map_pin(_cursor, _pick, note)
		_mode = ""
		_note.visible = false
		_note.release_focus()
		RS.sfx("ui_ok")
		_sync()

	func _start_note() -> void:
		_mode = "note"
		_note.text = String(_pin_of(_cursor).get("note", ""))
		var vs: Vector2 = _canvas.get_viewport_rect().size
		_note.size = Vector2(420, 36)
		_note.position = Vector2(vs.x * 0.5 - 210.0, vs.y * 0.5 + 40.0)
		_note.visible = true
		_note.grab_focus()
		_note.caret_column = _note.text.length()
		_sync()

	func _on_note_submitted(t: String) -> void:
		if _mode == "note":
			_save_pin(t)

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		# 메모 쓰는 중: 글자는 입력 칸이 받고, Esc 만 여기서 (메모는 그대로 두고 아이콘만 저장)
		if _mode == "note":
			if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_save_pin(String(_pin_of(_cursor).get("note", "")))
			return
		var key := -1
		var btn := -1
		if event is InputEventKey and event.pressed and not event.echo:
			key = event.keycode
		elif event is InputEventJoypadButton and event.pressed:
			btn = event.button_index
		elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			get_viewport().set_input_as_handled()
			if absf(event.axis_value) < 0.3:
				_stick_ready = true
			elif absf(event.axis_value) > 0.6 and _stick_ready:
				_stick_ready = false
				var sgn: float = signf(event.axis_value)
				var sd: Vector2 = Vector2(sgn, 0) if event.axis == JOY_AXIS_LEFT_X else Vector2(0, sgn)
				if _mode == "icon":
					if sd.x != 0.0:
						_cycle(int(sd.x))
				else:
					_move(sd)
			return
		if key < 0 and btn < 0:
			return
		get_viewport().set_input_as_handled()
		var left: bool = key in [KEY_LEFT, KEY_A] or btn == JOY_BUTTON_DPAD_LEFT
		var right: bool = key in [KEY_RIGHT, KEY_D] or btn == JOY_BUTTON_DPAD_RIGHT
		var up: bool = key in [KEY_UP, KEY_W] or btn == JOY_BUTTON_DPAD_UP
		var down: bool = key in [KEY_DOWN, KEY_S] or btn == JOY_BUTTON_DPAD_DOWN
		var ok: bool = key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_J] or btn in [JOY_BUTTON_A, JOY_BUTTON_X]
		var back: bool = key in [KEY_ESCAPE, KEY_BACKSPACE] or btn in [JOY_BUTTON_B, JOY_BUTTON_BACK]
		if _mode == "icon":
			if left:
				_cycle(-1)
			elif right:
				_cycle(1)
			elif back:
				_mode = ""
				RS.sfx("ui_move", 0.8)
				_sync()
			elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_J]:
				_start_note()   # 키보드: 이어서 메모
			elif ok:
				_save_pin(String(_pin_of(_cursor).get("note", "")))   # 패드: 아이콘만
			return
		if Time.get_ticks_msec() - _opened_at <= 200:
			return
		if left:
			_move(Vector2.LEFT)
		elif right:
			_move(Vector2.RIGHT)
		elif up:
			_move(Vector2.UP)
		elif down:
			_move(Vector2.DOWN)
		elif ok:
			_start_edit()
		elif key in [KEY_DELETE, KEY_X] or btn == JOY_BUTTON_Y:
			if not _pin_of(_cursor).is_empty():
				_pick = 0
				_save_pin("")
		elif key in [KEY_M, KEY_SPACE, KEY_TAB] or back or btn == JOY_BUTTON_START:
			_close()

	func _cycle(d: int) -> void:
		var n: int = MapPainter.PIN_KINDS.size() + 1
		_pick = (_pick + d + n) % n
		RS.sfx("ui_move")
		_sync()


class MapCanvas extends Control:
	var st: Dictionary = {}

	func _draw() -> void:
		if st.is_empty():
			return
		var font: Font = st["font"]
		var rooms: Dictionary = st["rooms"]
		var vs := get_viewport_rect().size
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.02, 0.06, 0.93))
		var minp := Vector2(999, 999)
		var maxp := Vector2(-999, -999)
		for id in rooms.keys():
			var p: Vector2 = MapPainter.pos_of(rooms[id])
			minp = Vector2(minf(minp.x, p.x), minf(minp.y, p.y))
			maxp = Vector2(maxf(maxp.x, p.x), maxf(maxp.y, p.y))
		var cw := 84.0
		var ch := 38.0
		var total := Vector2((maxp.x - minp.x + 1.0) * cw, (maxp.y - minp.y + 1.0) * ch)
		var origin := Vector2((vs.x - total.x) * 0.5, 76.0 + maxf((vs.y - 190.0 - total.y) * 0.5, 0.0))

		draw_string(font, Vector2(0, 40), "MAP", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 26, Color(0.85, 0.8, 1.0))
		draw_string(font, Vector2(0, 62), "방향키 방 고르기   Enter 핀·메모   Del 핀 지우기   M / Esc 닫기", HORIZONTAL_ALIGNMENT_CENTER, vs.x, 14, Color(1, 1, 1, 0.5))
		var cz: int = int(st.get("curse_zone", 0))
		if cz > 0:
			draw_string(font, Vector2(0, vs.y - 112.0), "보랏빛 방 = 저주 구역 (%s)" % String(st.get("curse_text", "")), HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(0.9, 0.6, 1.0, 0.95))

		MapPainter.paint(self, st, origin, minp, cw, ch, Rect2(minp, maxp - minp + Vector2.ONE), false)
		_draw_pin_cursor(font, origin, minp, cw, ch)

		# 탐색 현황
		var pr: Dictionary = MapPainter.progress(st)
		var line := "탐색한 방  %d / %d      상자와 조각  %d / %d      숨은 상자  %d / %d      보스  %d / %d" % [
			int(pr["rooms"]), int(pr["rooms_total"]), int(pr["items"]), int(pr["items_total"]), int(pr["hidden"]), int(pr["hidden_total"]),
			int(pr["bosses"]), int(pr["bosses_total"])]
		draw_string(font, Vector2(0, vs.y - 92.0), line, HORIZONTAL_ALIGNMENT_CENTER, vs.x, 16, Color(0.85, 0.85, 1.0, 0.85))
		# 수집률 (오른쪽 위)
		draw_string(font, Vector2(0, 40), "수집률  %d%%" % int(pr["percent"]), HORIZONTAL_ALIGNMENT_RIGHT, vs.x - 40.0, 22, Color(1.0, 0.85, 0.45))

		# 범례 (두 줄)
		var white := Color(1, 1, 1, 0.85)
		var ly := vs.y - 66.0
		var lx := vs.x * 0.5 - 300.0
		draw_rect(Rect2(lx, ly, 18, 18), Color(0.9, 0.15, 0.15))
		draw_string(font, Vector2(lx + 24, ly + 15), "세이브", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 100, ly, 18, 18), Color(0.95, 0.85, 0.15))
		draw_string(font, Vector2(lx + 124, ly + 15), "워프", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 190, ly, 18, 18), Color(0.65, 0.2, 0.55))
		draw_string(font, Vector2(lx + 214, ly + 15), "보스", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_rect(Rect2(lx + 280, ly, 18, 18), Color(0.1, 0.1, 0.1), true)
		draw_rect(Rect2(lx + 280, ly, 18, 18), Color(1, 1, 1), false, 2.0)
		draw_circle(Vector2(lx + 289, ly + 9), 4.0, Color(1, 1, 1))
		draw_string(font, Vector2(lx + 304, ly + 15), "현재 위치", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_line(Vector2(lx + 400, ly + 9), Vector2(lx + 426, ly + 9), Color(0.4, 0.95, 0.5), 3.0)
		draw_string(font, Vector2(lx + 432, ly + 15), "문", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		draw_circle(Vector2(lx + 489, ly + 9), 5.0, MapPainter.ITEM_COLOR)
		draw_string(font, Vector2(lx + 500, ly + 15), "남은 상자", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)

		var ly2 := vs.y - 38.0
		MapPainter.diamond(self, Vector2(lx + 9, ly2 + 9), 7.0, MapPainter.SECRET_COLOR)
		draw_string(font, Vector2(lx + 24, ly2 + 15), "비밀 발견", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		var gx := lx + 130.0
		draw_string(font, Vector2(gx, ly2 + 15), "능력이 필요한 길:", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
		gx += 140.0
		for ab in ["dash", "double_jump", "seal_break", "key", "wall_climb", "slide"]:
			MapPainter.gate_icon(self, font, Rect2(gx, ly2 + 1, 16, 16), String(ab), false)
			var label: String = String(MapPainter.GATE_NAMES[ab])
			draw_string(font, Vector2(gx + 21, ly2 + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, white)
			gx += 30.0 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16.0


	# 지도 핀: 고른 방 테두리, 왼쪽 위에 방 이름과 메모, 핀을 고치는 창
	func _draw_pin_cursor(font: Font, origin: Vector2, base: Vector2, cw: float, ch: float) -> void:
		var rooms: Dictionary = st["rooms"]
		var cur: String = String(st.get("cursor", ""))
		if not rooms.has(cur):
			return
		var vs := get_viewport_rect().size
		var pv: Vector2 = MapPainter.pos_of(rooms[cur])
		var r := Rect2(origin + (pv - base) * Vector2(cw, ch), Vector2(cw, ch))
		var blink := 0.6 + 0.4 * sin(float(Time.get_ticks_msec()) * 0.01)
		draw_rect(r.grow(1.0), Color(1.0, 0.85, 0.35, blink), false, 3.0)
		var pins: Dictionary = st.get("pins", {})
		var pin: Dictionary = pins.get(cur, {})
		var visited: Dictionary = st["visited"]
		var title: String = String(rooms[cur].get("name", cur)) if visited.has(cur) else "가 보지 않은 방"
		draw_string(font, Vector2(40, 40), title, HORIZONTAL_ALIGNMENT_LEFT, 360, 18, Color(1.0, 0.9, 0.6))
		if not pin.is_empty():
			var ic: int = int(pin.get("icon", 0))
			var nx := 40.0
			if ic > 0:
				MapPainter.pin_icon(self, font, Vector2(48, 58), ic, false)
				nx = 62.0
			draw_string(font, Vector2(nx, 64), String(pin.get("note", "")), HORIZONTAL_ALIGNMENT_LEFT, 380, 15, Color(1, 1, 1, 0.9))
		var mode: String = String(st.get("pin_mode", ""))
		if mode == "":
			return
		# 핀 고치는 창
		var box := Rect2(vs.x * 0.5 - 240.0, vs.y * 0.5 - 70.0, 480.0, 160.0)
		draw_rect(box.grow(3.0), Color(0, 0, 0, 0.7))
		draw_rect(box, Color(0.07, 0.06, 0.12, 0.97))
		draw_rect(box, Color(0.8, 0.65, 0.35), false, 2.0)
		draw_string(font, Vector2(box.position.x, box.position.y + 26.0), "핀 달기 : " + title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 17, Color(1.0, 0.9, 0.6))
		var pick: int = int(st.get("pin_pick", 0))
		var n: int = MapPainter.PIN_KINDS.size() + 1
		var step := 56.0
		var x0: float = box.position.x + box.size.x * 0.5 - step * float(n - 1) * 0.5
		var iy: float = box.position.y + 62.0
		for i in range(n):
			var c := Vector2(x0 + step * float(i), iy)
			if i == pick:
				draw_rect(Rect2(c - Vector2(22, 22), Vector2(44, 44)), Color(1.0, 0.85, 0.35, 0.25 if mode == "note" else 0.45))
				draw_rect(Rect2(c - Vector2(22, 22), Vector2(44, 44)), Color(1.0, 0.85, 0.35), false, 2.0)
			if i == 0:
				draw_string(font, c + Vector2(-20, 6), "없음", HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color(1, 1, 1, 0.7))
			else:
				MapPainter.pin_icon(self, font, c, i, false, 1.6)
		var label: String = "없음 (메모만)" if pick == 0 else String(MapPainter.PIN_KINDS[pick - 1]["name"])
		draw_string(font, Vector2(box.position.x, iy + 38.0), label, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, Color(1, 1, 1, 0.85))
		if mode == "icon":
			draw_string(font, Vector2(box.position.x, box.end.y - 12.0), "←→ 아이콘   Enter 메모 쓰기   패드 A 저장   Esc 취소", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, Color(1, 1, 1, 0.55))


# 큰 지도(M)와 미니맵이 같이 쓰는 그리기 함수들
class MapPainter:
	# 지도 핀 종류 (번호 = 1부터, 0 은 아이콘 없음). 세이브에는 번호만 남는다: 순서를 바꾸지 말고 뒤에 더할 것
	const PIN_KINDS := [
		{"name": "중요", "color": Color(0.95, 0.3, 0.25)},
		{"name": "수상한 곳", "color": Color(0.35, 0.65, 1.0)},
		{"name": "보물", "color": Color(1.0, 0.8, 0.25)},
		{"name": "위험", "color": Color(0.85, 0.85, 0.85)},
		{"name": "즐겨찾기", "color": Color(1.0, 0.95, 0.4)},
		{"name": "나중에 다시", "color": Color(0.45, 0.9, 0.45)},
	]
	const PIN_NOTE_MAX := 24
	const ITEM_COLOR := Color(1.0, 0.82, 0.3)
	const SECRET_COLOR := Color(0.85, 0.45, 1.0)
	const GATE_COLORS := {
		"dash": Color(0.62, 0.32, 0.95),
		"double_jump": Color(0.3, 0.8, 1.0),
		"seal_break": Color(1.0, 0.45, 0.2),
		"key": Color(0.95, 0.8, 0.25),
		"wall_climb": Color(0.45, 0.9, 0.4),
		"slide": Color(0.95, 0.55, 0.75),
		"grapple": Color(0.75, 0.78, 0.86),
		"dive": Color(0.25, 0.45, 0.95),
	}
	const GATE_LETTERS := {"dash": "D", "double_jump": "J", "seal_break": "M", "key": "K", "wall_climb": "W", "slide": "S", "grapple": "G", "dive": "V"}
	const GATE_NAMES := {"dash": "대시", "double_jump": "이단 점프", "seal_break": "봉인", "key": "열쇠", "wall_climb": "벽 타기", "slide": "슬라이드", "grapple": "갈고리", "dive": "잠수"}

	static func pos_of(d: Dictionary) -> Vector2:
		var p: Array = d["pos"]
		return Vector2(float(p[0]), float(p[1]))

	# 가 본 방, 또는 가 본 방과 이어진 방(어두운 칸으로 보인다)
	static func known(st: Dictionary, id: String) -> bool:
		var visited: Dictionary = st["visited"]
		if visited.has(id):
			return true
		var rooms: Dictionary = st["rooms"]
		var d: Dictionary = rooms[id]
		if bool(d.get("hidden", false)):
			return false   # 숨겨진 방(진보스 우물)은 들어가 보기 전에는 지도에 나오지 않는다
		for side in d["exits"].keys():
			if visited.has(String(d["exits"][side])):
				return true
		for dg in d.get("doors", {}).keys():
			if visited.has(String(d["doors"][dg]["to"])):
				return true
		return false

	static func info_of(st: Dictionary, id: String) -> Dictionary:
		var all: Dictionary = st["info"]
		var info: Dictionary = all.get(id, {})
		return info

	static func items_left(st: Dictionary, id: String) -> int:
		var collected: Dictionary = st["collected"]
		var n := 0
		for k in info_of(st, id).get("items", []):
			if not collected.has(String(k)):
				n += 1
		return n

	# 숨은 상자를 열었거나 부서지는 벽을 부순 방
	static func found_secret(st: Dictionary, id: String) -> bool:
		var collected: Dictionary = st["collected"]
		var broken: Dictionary = st["broken"]
		var info: Dictionary = info_of(st, id)
		for k in info.get("hidden", []):
			if collected.has(String(k)):
				return true
		for k in info.get("breaks", []):
			if broken.has(String(k)):
				return true
		return false

	static func progress(st: Dictionary) -> Dictionary:
		var rooms: Dictionary = st["rooms"]
		var visited: Dictionary = st["visited"]
		var collected: Dictionary = st["collected"]
		var cleared: Dictionary = st.get("cleared", {})
		var out := {"rooms": 0, "rooms_total": rooms.size(), "items": 0, "items_total": 0, "hidden": 0, "hidden_total": 0, "bosses": 0, "bosses_total": 0, "percent": 0}
		for rid in rooms.keys():
			var id: String = String(rid)
			if visited.has(id):
				out["rooms"] += 1
			if String(rooms[id].get("boss", "")) != "":
				out["bosses_total"] += 1
				if cleared.has(id):
					out["bosses"] += 1
			var info: Dictionary = info_of(st, id)
			for k in info.get("items", []):
				out["items_total"] += 1
				if collected.has(String(k)):
					out["items"] += 1
			for k in info.get("hidden", []):
				out["hidden_total"] += 1
				if collected.has(String(k)):
					out["hidden"] += 1
		# 몬스터 도감: 한 번이라도 쓰러뜨린 몬스터 종류
		var dex_kills: Dictionary = st.get("dex_kills", {})
		var dex_kinds: Array = st.get("dex_kinds", [])
		out["monsters"] = 0
		out["monsters_total"] = dex_kinds.size()
		for k in dex_kinds:
			if int(dex_kills.get(String(k), 0)) > 0:
				out["monsters"] += 1
		# 수집률(%): 방, 상자와 조각, 숨은 상자, 보스, 몬스터 종류를 하나씩 같은 무게로
		var got: int = int(out["rooms"]) + int(out["items"]) + int(out["hidden"]) + int(out["bosses"]) + int(out["monsters"])
		var total_n: int = int(out["rooms_total"]) + int(out["items_total"]) + int(out["hidden_total"]) + int(out["bosses_total"]) + int(out["monsters_total"])
		out["percent"] = int(floor(100.0 * float(got) / float(maxi(total_n, 1))))
		return out

	# 방 칸 왼쪽 위에 핀 (메모만 있으면 작은 글 표시)
	static func _paint_pin(ci: CanvasItem, font: Font, st: Dictionary, id: String, r: Rect2, small: bool) -> void:
		var pins: Dictionary = st.get("pins", {})
		if not pins.has(id):
			return
		var pin: Dictionary = pins[id]
		var icon: int = int(pin.get("icon", 0))
		var c: Vector2 = r.position + (Vector2(4.0, 4.0) if small else Vector2(10.0, 10.0))
		if icon > 0:
			pin_icon(ci, font, c, icon, small)
		elif small:
			ci.draw_circle(c, 2.0, Color(1, 1, 1, 0.9))
		else:
			ci.draw_rect(Rect2(c - Vector2(6, 5), Vector2(12, 10)), Color(0.95, 0.92, 0.8))
			for ln in range(3):
				ci.draw_line(c + Vector2(-4, -3 + ln * 3), c + Vector2(4, -3 + ln * 3), Color(0.3, 0.25, 0.2), 1.0)

	static func diamond(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)

	static func gate_icon(ci: CanvasItem, font: Font, r: Rect2, ab: String, small: bool) -> void:
		var col: Color = GATE_COLORS.get(ab, Color(0.8, 0.8, 0.8))
		ci.draw_rect(r, col)
		ci.draw_rect(r, Color(0.02, 0.02, 0.06), false, 1.0)
		if not small:
			ci.draw_string(font, Vector2(r.position.x, r.position.y + r.size.y - 3.0), String(GATE_LETTERS.get(ab, "?")),
				HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y) - 3, Color(0.02, 0.02, 0.06))

	# 지도 핀 아이콘 (c = 가운데). small 이면 색 점만
	static func pin_icon(ci: CanvasItem, font: Font, c: Vector2, icon: int, small: bool, k: float = 1.0) -> void:
		if icon < 1 or icon > PIN_KINDS.size():
			return
		var col: Color = PIN_KINDS[icon - 1]["color"]
		var dark := Color(0.04, 0.03, 0.08)
		if small:
			ci.draw_circle(c, 3.0, dark)
			ci.draw_circle(c, 2.2, col)
			return
		var r: float = 7.0 * k
		match icon:
			1, 2:   # ! / ? 둥근 배지
				ci.draw_circle(c, r + 1.0, dark)
				ci.draw_circle(c, r, col)
				var fs: int = int(12.0 * k)
				ci.draw_string(font, c + Vector2(-r, fs * 0.38), "!" if icon == 1 else "?", HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, dark)
			3:   # 보물 상자
				var b := Rect2(c - Vector2(r, r * 0.7), Vector2(r * 2.0, r * 1.4))
				ci.draw_rect(b.grow(1.0), dark)
				ci.draw_rect(b, Color(0.6, 0.35, 0.15))
				ci.draw_rect(Rect2(b.position, Vector2(b.size.x, b.size.y * 0.4)), col)
				ci.draw_rect(Rect2(c - Vector2(1.5, 0.5) * k, Vector2(3.0, 3.0) * k), dark)
			4:   # 해골
				ci.draw_circle(c - Vector2(0, r * 0.15), r + 1.0, dark)
				ci.draw_circle(c - Vector2(0, r * 0.15), r, col)
				ci.draw_rect(Rect2(c + Vector2(-r * 0.55, r * 0.45), Vector2(r * 1.1, r * 0.6)), col)
				ci.draw_circle(c + Vector2(-r * 0.38, -r * 0.15), r * 0.28, dark)
				ci.draw_circle(c + Vector2(r * 0.38, -r * 0.15), r * 0.28, dark)
			5:   # 별
				var pts := PackedVector2Array()
				for i in range(10):
					var rr: float = (r + 1.5) if i % 2 == 0 else (r + 1.5) * 0.45
					var a: float = -PI * 0.5 + PI * 0.2 * float(i)
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
				ci.draw_colored_polygon(pts, col)
				pts.append(pts[0])
				ci.draw_polyline(pts, dark, 1.0)
			_:   # 나중에 다시: 원 안 화살표
				ci.draw_circle(c, r + 1.0, dark)
				ci.draw_circle(c, r, col)
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.35, -r * 0.55), c + Vector2(r * 0.55, 0), c + Vector2(-r * 0.35, r * 0.55)]), dark)

	# 방 칸과 연결선, 아이콘을 그린다. view(방 좌표) 안의 방만 그린다
	static func paint(ci: CanvasItem, st: Dictionary, origin: Vector2, base: Vector2, cw: float, ch: float, view: Rect2, small: bool) -> void:
		var rooms: Dictionary = st["rooms"]
		var visited: Dictionary = st["visited"]
		var cleared: Dictionary = st["cleared"]
		var abilities: Dictionary = st["abilities"]
		var current: String = String(st["current"])
		var font: Font = st["font"]
		var cell := Vector2(cw, ch)

		# 연결선 (문은 초록색 선, 양옆 통로는 밝은 막대)
		for rid in rooms.keys():
			var id: String = String(rid)
			var d: Dictionary = rooms[id]
			var pv: Vector2 = pos_of(d)
			if not view.has_point(pv) or not known(st, id):
				continue
			var c0: Vector2 = origin + (pv - base) * cell + cell * 0.5
			for side in d["exits"].keys():
				var to_id := String(d["exits"][side])
				if side != "right" or not rooms.has(to_id) or not view.has_point(pos_of(rooms[to_id])):
					continue
				if visited.has(id) or visited.has(to_id):
					var bw: float = cw * 0.2
					var bh: float = maxf(ch * 0.16, 2.0)
					ci.draw_rect(Rect2(c0.x + cw * 0.5 - bw * 0.5, c0.y - bh * 0.5, bw, bh), Color(0.75, 0.8, 1.0))
			for dg in d.get("doors", {}).keys():
				var to_id2 := String(d["doors"][dg]["to"])
				if not rooms.has(to_id2) or not (visited.has(id) or visited.has(to_id2)):
					continue
				var q: Vector2 = pos_of(rooms[to_id2])
				if q.y <= pv.y or not view.has_point(q):
					continue
				var c1: Vector2 = origin + (q - base) * cell + cell * 0.5
				ci.draw_line(c0 + Vector2(0, ch * 0.3), c1 - Vector2(0, ch * 0.3), Color(0.4, 0.95, 0.5), 2.0 if small else 3.0)

		# 방 칸
		for rid in rooms.keys():
			var id: String = String(rid)
			var d2: Dictionary = rooms[id]
			var pv2: Vector2 = pos_of(d2)
			if not view.has_point(pv2) or not known(st, id):
				continue
			var mx: float = cw * 0.05
			var my: float = ch * 0.08
			var r := Rect2(origin + (pv2 - base) * cell + Vector2(mx, my), cell - Vector2(mx, my) * 2.0)
			if not visited.has(id):
				ci.draw_rect(r, Color(0.12, 0.12, 0.2))
				ci.draw_rect(r, Color(0.3, 0.3, 0.5), false, 1.0)
				_paint_pin(ci, font, st, id, r, small)
				continue
			if String(d2.get("kind", "")) == "hub":
				ci.draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * 0.5)), Color(0.9, 0.15, 0.15))
				ci.draw_rect(Rect2(r.position + Vector2(0, r.size.y * 0.5), Vector2(r.size.x, r.size.y * 0.5)), Color(0.95, 0.85, 0.15))
			elif String(d2.get("boss", "")) != "":
				var done: bool = cleared.get(id, false)
				ci.draw_rect(r, Color(0.35, 0.2, 0.45) if done else Color(0.65, 0.2, 0.55))
				if not small:
					ci.draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 5.0), "BOSS", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(1, 1, 1, 0.85))
			else:
				ci.draw_rect(r, Color(0.2, 0.3, 0.85))
			ci.draw_rect(r, Color(0.04, 0.04, 0.12), false, 1.0 if small else 2.0)
			# 저주 구역: 보랏빛으로 물들이고 깜박이는 테두리 (휴식처는 저주가 닿지 않는다)
			var cz: int = int(st.get("curse_zone", 0))
			if cz > 0 and int(d2.get("zone", 0)) == cz and String(d2.get("kind", "")) != "hub":
				var cp2 := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005)
				ci.draw_rect(r, Color(0.55, 0.1, 0.75, 0.35 + 0.15 * cp2))
				ci.draw_rect(r.grow(-1.0), Color(0.85, 0.5, 1.0, 0.5 + 0.4 * cp2), false, 1.0 if small else 2.0)
				if not small and String(d2.get("boss", "")) == "":
					ci.draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 5.0), "저주", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color(1.0, 0.85, 1.0, 0.9))

			# 아직 없는 능력이 필요한 길 (오른쪽 위)
			var info: Dictionary = info_of(st, id)
			var gs: float = 6.0 if small else 13.0
			var gi := 0
			for ab in info.get("gates", []):
				if bool(abilities.get(String(ab), false)):
					continue
				gate_icon(ci, font, Rect2(r.end.x - (gs + 2.0) * float(gi + 1), r.position.y + 2.0, gs, gs), String(ab), small)
				gi += 1
			# 남은 상자 (오른쪽 아래), 찾은 비밀 (왼쪽 아래)
			if items_left(st, id) > 0:
				ci.draw_circle(Vector2(r.end.x - (3.5 if small else 8.0), r.end.y - (3.5 if small else 8.0)), 2.0 if small else 4.5, ITEM_COLOR)
			if found_secret(st, id):
				diamond(ci, Vector2(r.position.x + (4.0 if small else 9.0), r.end.y - (4.0 if small else 9.0)), 2.5 if small else 5.5, SECRET_COLOR)

			_paint_pin(ci, font, st, id, r, small)
			if id == current:
				var blink := 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
				ci.draw_rect(r.grow(2.0), Color(1, 1, 1, blink), false, 2.0 if small else 3.0)
				var frac: Vector2 = st.get("frac", Vector2(0.5, 0.5))
				var dot: Vector2 = r.position + r.size * frac
				ci.draw_circle(dot, 3.0 if small else 5.0, Color(0.02, 0.02, 0.06))
				ci.draw_circle(dot, 2.0 if small else 3.5, Color(1, 1, 1))


# 미니맵: 화면 오른쪽 위에 지금 방 둘레 5 x 5 칸을 보여 준다
class MiniMap extends Control:
	const W := 184.0
	const H := 96.0
	const COLS := 5.0
	const ROWS := 5.0
	var game = null

	const ALPHA := 0.5   # 미니맵 전체 투명도 (2026-12-18: 너무 진해서 배경이 안 보여 낮춤)
	const BACK_ALPHA := 0.15   # 미니맵 바탕 어둡기

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		modulate = Color(1, 1, 1, ALPHA)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if game == null or game.room == null:
			return
		var st: Dictionary = game._map_state()
		var rooms: Dictionary = st["rooms"]
		var cur: String = String(st["current"])
		if not rooms.has(cur):
			return
		var vs := get_viewport_rect().size
		var box := Rect2(vs.x - W - 18.0, 84.0, W, H)
		draw_rect(box.grow(3.0), Color(0.02, 0.02, 0.06, BACK_ALPHA))
		var cp: Vector2 = MapPainter.pos_of(rooms[cur])
		var base: Vector2 = cp - Vector2(floorf(COLS * 0.5), floorf(ROWS * 0.5))
		MapPainter.paint(self, st, box.position, base, W / COLS, H / ROWS, Rect2(base, Vector2(COLS, ROWS)), true)
		draw_rect(box.grow(3.0), Color(0.55, 0.5, 0.8, 0.8), false, 1.5)
		var font: Font = st["font"]
		draw_string(font, Vector2(box.position.x, box.end.y + 17.0), "M  지도", HORIZONTAL_ALIGNMENT_RIGHT, W, 12, Color(1, 1, 1, 0.5))


# 방 이름 배너: 새 방에 들어가면 화면 가운데 위에 고딕 띠와 방 이름이 잠깐 떴다 사라진다 (2026-12-18)
# 위 작은 줄은 구역 이름(방 이름과 같으면 생략). 띠는 금빛 테두리 + 양끝 마름모 장식, 코드로 그린다
class RoomBanner extends Control:
	const SHOW_TIME := 2.8    # 전체 시간 (초)
	const FADE_IN := 0.35
	const FADE_OUT := 0.7
	const TOP := 200.0        # 띠 가운데 높이 (위 가운데 보스 러시·미궁 글자(y 122)와 안 겹치게)
	const BAND_H := 46.0
	const GOLD := Color(0.86, 0.70, 0.38)
	const GOLD_DIM := Color(0.55, 0.42, 0.22)
	var font: Font = null
	var _title: String = ""
	var _sub: String = ""
	var _t: float = -1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func show_name(title: String, sub: String) -> void:
		_title = title
		_sub = "" if sub == title else sub
		_t = 0.0
		queue_redraw()

	func _process(delta: float) -> void:
		if _t < 0.0:
			return
		_t += delta
		if _t > SHOW_TIME:
			_t = -1.0
		queue_redraw()

	func _draw() -> void:
		if _t < 0.0 or _title == "":
			return
		var a: float = 1.0
		if _t < FADE_IN:
			a = _t / FADE_IN
		elif _t > SHOW_TIME - FADE_OUT:
			a = clampf((SHOW_TIME - _t) / FADE_OUT, 0.0, 1.0)
		var f: Font = font if font != null else ThemeDB.fallback_font
		var vs := get_viewport_rect().size
		var size_big: int = 26
		var tw: float = f.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_big).x
		# 띠가 왼쪽에서 펼쳐진다
		var grow: float = clampf(_t / FADE_IN, 0.0, 1.0)
		var bw: float = (tw + 120.0) * (0.6 + 0.4 * grow)
		var cx: float = vs.x * 0.5
		var band := Rect2(cx - bw * 0.5, TOP - BAND_H * 0.5, bw, BAND_H)
		draw_rect(band, Color(0.03, 0.02, 0.05, 0.62 * a))
		draw_line(band.position, Vector2(band.end.x, band.position.y), Color(GOLD, 0.9 * a), 2.0)
		draw_line(Vector2(band.position.x, band.end.y), band.end, Color(GOLD, 0.9 * a), 2.0)
		draw_line(band.position + Vector2(6, 4), Vector2(band.end.x - 6, band.position.y + 4), Color(GOLD_DIM, 0.6 * a), 1.0)
		draw_line(Vector2(band.position.x + 6, band.end.y - 4), band.end - Vector2(6, 4), Color(GOLD_DIM, 0.6 * a), 1.0)
		for side in [-1.0, 1.0]:
			var ex: float = cx + side * (bw * 0.5 + 10.0)
			var pts := PackedVector2Array([Vector2(ex, TOP - 9.0), Vector2(ex + 7.0, TOP), Vector2(ex, TOP + 9.0), Vector2(ex - 7.0, TOP)])
			draw_colored_polygon(pts, Color(GOLD, 0.95 * a))
			draw_line(Vector2(cx + side * bw * 0.5, TOP), Vector2(ex - side * 7.0, TOP), Color(GOLD, 0.8 * a), 2.0)
		# 글자 (그림자 + 본문)
		var ty: float = TOP + float(size_big) * 0.36
		draw_string(f, Vector2(cx - tw * 0.5 + 2.0, ty + 2.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_big, Color(0, 0, 0, 0.8 * a))
		draw_string(f, Vector2(cx - tw * 0.5, ty), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_big, Color(1.0, 0.94, 0.80, a))
		if _sub != "":
			var sw: float = f.get_string_size(_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(f, Vector2(cx - sw * 0.5 + 1.0, band.position.y - 7.0), _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.7 * a))
			draw_string(f, Vector2(cx - sw * 0.5, band.position.y - 8.0), _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(GOLD, 0.95 * a))


# ---------------------------------------------------------------- 서브웨폰 액자 (HUD, 캐릭터 이름 아래)
# 고딕풍 사각 액자 안에 지금 캐릭터의 서브웨폰 도트 아이콘(assets/items/sub_<번호>.png), 액자 밑에 하트 개수.
# 하트 아이콘은 assets/items/heart.png (없으면 코드로 그린 크리스탈 하트). 바뀔 때만 다시 그린다
class SubFrame extends Control:
	const PS := preload("res://scripts/player.gd")
	const BIG := 48.0          # 1번 플레이어 액자 한 변
	const SMALL := 30.0        # 2~4번 플레이어 액자 한 변
	const IRON := Color(0.30, 0.27, 0.34)
	const IRON_DARK := Color(0.12, 0.10, 0.15)
	const GOLD := Color(0.80, 0.63, 0.32)
	const GOLD_LIGHT := Color(1.0, 0.86, 0.5)
	const INSIDE := Color(0.06, 0.04, 0.09, 0.92)
	var game = null
	var slot: int = 1
	var small: bool = false
	var _key: String = ""
	static var _tex_cache: Dictionary = {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # 도트가 번지지 않게
		var s: float = SMALL if small else BIG
		size = Vector2(s, s + (14.0 if small else 20.0))

	func _process(_delta: float) -> void:
		var k: String = "%s|%d" % [_sub_id(), PS.HEARTS]
		if k != _key:
			_key = k
			queue_redraw()

	func _sub_id() -> String:
		if game == null or slot < 1 or slot > game.players.size():
			return ""
		var p = game.players[slot - 1]
		if p == null:
			return ""
		return PS.sub_of(String(p.char_id))

	static func _tex(path: String) -> Texture2D:
		if _tex_cache.has(path):
			return _tex_cache[path]
		var t: Texture2D = null
		if ResourceLoader.exists(path):
			t = load(path) as Texture2D
		_tex_cache[path] = t
		return t

	func _draw() -> void:
		var s: float = SMALL if small else BIG
		var box := Rect2(Vector2.ZERO, Vector2(s, s))
		# 액자: 그림자 / 쇠 테두리 / 금 안쪽 테 / 네 귀퉁이 장식 / 위쪽 뾰족 장식
		draw_rect(box.grow(2.0), Color(0, 0, 0, 0.55))
		draw_rect(box, IRON)
		draw_rect(box.grow(-2.0), IRON_DARK)
		draw_rect(box.grow(-3.0), GOLD, false, 1.0)
		draw_rect(box.grow(-4.0), INSIDE)
		var st: float = 4.0 if small else 6.0
		for c in [Vector2(0, 0), Vector2(s - st, 0), Vector2(0, s - st), Vector2(s - st, s - st)]:
			draw_rect(Rect2(c, Vector2(st, st)), GOLD)
			draw_rect(Rect2(c + Vector2(1, 1), Vector2(st - 2.0, st - 2.0)), IRON_DARK)
			draw_rect(Rect2(c + Vector2(st * 0.5 - 1.0, st * 0.5 - 1.0), Vector2(2, 2)), GOLD_LIGHT)
		var mid: float = s * 0.5
		var sp: float = 3.0 if small else 5.0
		draw_colored_polygon(PackedVector2Array([Vector2(mid - sp, 1), Vector2(mid, -sp - 1.0), Vector2(mid + sp, 1)]), GOLD)
		draw_colored_polygon(PackedVector2Array([Vector2(mid - sp, s - 1.0), Vector2(mid, s + sp + 1.0), Vector2(mid + sp, s - 1.0)]), GOLD)

		# 서브웨폰 아이콘 (하트가 모자라면 어둡게)
		var sid: String = _sub_id()
		var ctr := Vector2(mid, mid)
		if sid == "":
			draw_rect(Rect2(ctr - Vector2(4, 1), Vector2(8, 2)), Color(1, 1, 1, 0.25))
		else:
			var cost: int = int(PS.SUBWEAPONS.get(sid, {}).get("hearts", 1))
			var tint: Color = Color(1, 1, 1) if PS.HEARTS >= cost else Color(0.45, 0.42, 0.5)
			var icon: Texture2D = _tex("res://assets/items/hd/sub_%s.png" % sid)   # 새 도트 아이콘 32x32 먼저
			var isz: float = 24.0 if small else 32.0
			if icon == null:
				icon = _tex("res://assets/items/sub_%s.png" % sid)
				isz = 20.0 if small else 40.0
			if icon != null:
				draw_texture_rect(icon, Rect2(ctr - Vector2(isz, isz) * 0.5, Vector2(isz, isz)), false, tint)
			else:
				_fallback_icon(sid, ctr, 0.75 if small else 1.4, tint)

		# 액자 밑 하트 개수
		var hy: float = s + (3.0 if small else 4.0)
		var hs: float = 10.0 if small else 14.0
		var font: Font = ThemeDB.fallback_font
		var fsz: int = 11 if small else 15
		var txt: String = "%d" % PS.HEARTS
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		var x0: float = mid - (hs + 3.0 + tw) * 0.5
		var heart: Texture2D = _tex("res://assets/items/heart.png")
		if heart != null:
			draw_texture_rect(heart, Rect2(Vector2(x0, hy), Vector2(hs, hs)), false)
		else:
			_crystal_heart(Vector2(x0 + hs * 0.5, hy + hs * 0.5), hs)
		var base := Vector2(x0 + hs + 3.0, hy + hs * 0.5 + float(fsz) * 0.36)
		draw_string_outline(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, 4, Color(0, 0, 0, 0.9))
		draw_string(font, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color(1.0, 0.85, 0.85))

	# 그림 파일이 없을 때의 크리스탈 하트 (각진 면 + 빛)
	func _crystal_heart(c: Vector2, sz: float) -> void:
		var h: float = sz * 0.5
		var pts := PackedVector2Array([
			c + Vector2(0, -h * 0.45), c + Vector2(h * 0.45, -h), c + Vector2(h, -h * 0.55), c + Vector2(h, -h * 0.1),
			c + Vector2(0, h), c + Vector2(-h, -h * 0.1), c + Vector2(-h, -h * 0.55), c + Vector2(-h * 0.45, -h)])
		draw_colored_polygon(pts, Color(0.85, 0.12, 0.28))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 0.45), c + Vector2(h, -h * 0.1), c + Vector2(0, h)]), Color(0.6, 0.06, 0.2))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.45, -h), c + Vector2(-h, -h * 0.55), c + Vector2(-h * 0.5, -h * 0.2)]), Color(1.0, 0.6, 0.7))
		draw_rect(Rect2(c + Vector2(-h * 0.55, -h * 0.65), Vector2(maxf(1.0, h * 0.25), maxf(1.0, h * 0.25))), Color(1, 1, 1, 0.9))

	# 그림 파일이 없을 때의 서브웨폰 도형 (바닥에 떨어진 서브웨폰과 같은 모양)
	func _fallback_icon(sid: String, c: Vector2, k: float, tint: Color) -> void:
		match sid:
			"dagger":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3) * k, c + Vector2(14, 0) * k, c + Vector2(-4, 3) * k]), Color(0.9, 0.92, 0.95) * tint)
				draw_line(c + Vector2(-5, -7) * k, c + Vector2(-5, 7) * k, Color(0.85, 0.7, 0.4) * tint, 3.0 * k)
				draw_line(c + Vector2(-5, 0) * k, c + Vector2(-13, 0) * k, Color(0.5, 0.35, 0.25) * tint, 3.0 * k)
			"axe":
				draw_line(c + Vector2(-2, 12) * k, c + Vector2(-2, -12) * k, Color(0.6, 0.45, 0.28) * tint, 4.0 * k)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -12) * k, c + Vector2(12, -15) * k, c + Vector2(13, 2) * k, c + Vector2(-1, -2) * k]), Color(0.8, 0.82, 0.88) * tint)
			"holy_water":
				draw_circle(c + Vector2(0, 3) * k, 8.0 * k, Color(0.75, 0.85, 1.0, 0.9) * tint)
				draw_circle(c + Vector2(0, 4) * k, 5.5 * k, Color(0.45, 0.65, 1.0) * tint)
				draw_rect(Rect2(c + Vector2(-2.5, -10) * k, Vector2(5, 6) * k), Color(0.8, 0.88, 1.0) * tint)
				draw_rect(Rect2(c + Vector2(-3, -13) * k, Vector2(6, 3) * k), Color(0.55, 0.38, 0.22) * tint)
			"cross":
				draw_rect(Rect2(c + Vector2(-3, -12) * k, Vector2(6, 24) * k), Color(1.0, 0.85, 0.4) * tint)
				draw_rect(Rect2(c + Vector2(-12, -3) * k, Vector2(24, 6) * k), Color(1.0, 0.85, 0.4) * tint)
				draw_rect(Rect2(c + Vector2(-1, -10) * k, Vector2(2, 20) * k), Color(1, 1, 0.85) * tint)
			"shield":
				draw_circle(c, 12.0 * k, Color(0.85, 0.65, 0.25) * tint)
				draw_circle(c, 10.0 * k, Color(0.72, 0.76, 0.86) * tint)
				draw_circle(c, 3.0 * k, Color(1.0, 0.85, 0.4) * tint)
			"tome":
				draw_rect(Rect2(c + Vector2(-10, -12) * k, Vector2(20, 24) * k), Color(0.35, 0.22, 0.5) * tint)
				draw_rect(Rect2(c + Vector2(-10, -12) * k, Vector2(3, 24) * k), Color(0.85, 0.7, 0.35) * tint)
				draw_colored_polygon(PackedVector2Array([c + Vector2(2, -9) * k, c + Vector2(-3, 1) * k, c + Vector2(2, 1) * k, c + Vector2(-1, 9) * k, c + Vector2(6, -2) * k, c + Vector2(1, -2) * k]), Color(1.0, 0.95, 0.5) * tint)
			"stopwatch":
				draw_circle(c + Vector2(0, 2) * k, 11.0 * k, Color(0.85, 0.65, 0.25) * tint)
				draw_circle(c + Vector2(0, 2) * k, 8.5 * k, Color(0.95, 0.92, 0.82) * tint)
				draw_rect(Rect2(c + Vector2(-2, -13) * k, Vector2(4, 4) * k), Color(0.85, 0.65, 0.25) * tint)
				draw_line(c + Vector2(0, 2) * k, c + Vector2(0, -4) * k, Color(0.2, 0.15, 0.1) * tint, 2.0 * k)
				draw_line(c + Vector2(0, 2) * k, c + Vector2(5, 2) * k, Color(0.2, 0.15, 0.1) * tint, 2.0 * k)


# ---------------------------------------------------------------- 워프 메뉴
class WarpMenu extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	signal chosen(id: String)
	var entries: Array = []
	var index: int = 0
	var _active: bool = false
	var _opened_at: int = 0
	var _panel: ColorRect
	var _title: Label
	var _rows: Array = []
	var _hint: Label
	var _font: Font

	func _init() -> void:
		layer = 31
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_font = font
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.08, 0.94)
		_panel.position = Vector2(340, 90)
		_panel.size = Vector2(470, 480)
		add_child(_panel)

		_title = Label.new()
		_title.text = "WARP  -  이동할 워프 룸을 고르세요"
		_title.position = Vector2(24, 16)
		_title.add_theme_font_override("font", font)
		_title.add_theme_font_size_override("font_size", 20)
		_title.modulate = Color(0.8, 0.7, 1.0)
		_panel.add_child(_title)

		for i in range(12):   # 워프 룸 8곳 + 보스 재도전, 재도전 메뉴는 연속 도전 + 보스 10명
			var l := Label.new()
			l.position = Vector2(36, 60 + i * 32)
			l.add_theme_font_override("font", font)
			l.add_theme_font_size_override("font_size", 20)
			_panel.add_child(l)
			_rows.append(l)

		_hint = Label.new()
		_hint.text = "↑↓ 선택     Enter / Space / A 이동     Esc / B 취소"
		_hint.position = Vector2(24, 448)
		_hint.add_theme_font_override("font", font)
		_hint.add_theme_font_size_override("font_size", 14)
		_hint.modulate = Color(1, 1, 1, 0.55)
		_panel.add_child(_hint)

	# 다른 용도(보스 재도전)로 쓸 때 제목과 너비를 바꾼다
	func set_title(text: String, width: float) -> void:
		_title.text = text
		_panel.size.x = width
		_panel.position.x = (1152.0 - width) * 0.5

	func open(new_entries: Array, current_id: String) -> void:
		entries = new_entries
		index = 0
		for i in range(entries.size()):
			if String(entries[i]["id"]) == current_id:
				index = i
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		_refresh(current_id)
		get_tree().paused = true

	var _current: String = ""

	func _refresh(current_id: String = "") -> void:
		if current_id != "":
			_current = current_id
		for i in range(_rows.size()):
			var l: Label = _rows[i]
			if i < entries.size():
				var here := String(entries[i]["id"]) == _current
				l.text = ("> " if i == index else "   ") + String(entries[i]["label"]) + ("   (현재 위치)" if here else "")
				l.modulate = Color(1.0, 0.95, 0.6) if i == index else Color(0.75, 0.75, 0.85)
				l.visible = true
			else:
				l.visible = false

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var up := false
		var down := false
		var ok := false
		var cancel := false
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_UP, KEY_W:
					up = true
				KEY_DOWN, KEY_S:
					down = true
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_X, KEY_BACKSPACE:
					cancel = true
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					up = true
				JOY_BUTTON_DPAD_DOWN:
					down = true
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK:
					cancel = true
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 and event.axis == JOY_AXIS_LEFT_Y:
			if event.axis_value < 0.0:
				up = true
			else:
				down = true
		else:
			return
		get_viewport().set_input_as_handled()
		if entries.is_empty():
			if ok or cancel:
				_close("")
			return
		if up:
			RS.sfx("ui_move")   # 효과음
			index = (index - 1 + entries.size()) % entries.size()
			_refresh()
		elif down:
			RS.sfx("ui_move")   # 효과음
			index = (index + 1) % entries.size()
			_refresh()
		elif ok:
			_close(String(entries[index]["id"]))
		elif cancel:
			_close("")

	func _close(id: String) -> void:
		_active = false
		visible = false
		get_tree().paused = false
		chosen.emit(id)


# ---------------------------------------------------------------- 기록 랭킹 화면
# 보스 러시 랭킹(10위까지)과 보스별 처치 시간 랭킹(5위까지). ←→ 로 쪽을 넘긴다.
# 보스 러시를 끝내면 결과 화면으로도 열린다: 오른쪽에 이번 구간 기록, 들어간 순위 줄이 빛나고 pixelfx 이펙트
class RecordBoard extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 이펙트 시트, 효과음
	const BS := preload("res://scripts/boss.gd")
	signal closed
	const ROWS := 10
	const COLS := [24.0, 84.0, 214.0, 300.0, 380.0, 640.0]   # 순위, 시간, 보스 수, 레벨, 파티, 날짜
	var _font: Font
	var _active: bool = false
	var _opened_at: int = 0
	var _pages: Array = []      # "rush", "boss:knight", ...
	var _page: int = 0
	var _records: Dictionary = {}
	var _hl_key: String = ""
	var _hl_rank: int = 0
	var _splits: Array = []
	var _panel: ColorRect
	var _title: Label
	var _note: Label
	var _head: Array = []
	var _cells: Array = []      # 줄마다 [순위, 시간, 보스 수, 레벨, 파티, 날짜] 라벨
	var _split_title: Label
	var _split_label: Label
	var _hint: Label
	var _t: float = 0.0

	func _init() -> void:
		layer = 32
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func _label(parent: Node, pos: Vector2, size: int, col: Color) -> Label:
		var l := Label.new()
		l.position = pos
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		l.modulate = col
		parent.add_child(l)
		return l

	func build(font: Font) -> void:
		_font = font
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.55)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(dim)
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.08, 0.95)
		_panel.position = Vector2(76, 70)
		_panel.size = Vector2(1000, 520)
		add_child(_panel)
		var line := ColorRect.new()   # 위쪽 금빛 줄
		line.color = Color(0.85, 0.65, 0.25, 0.8)
		line.position = Vector2(0, 0)
		line.size = Vector2(1000, 3)
		_panel.add_child(line)
		_title = _label(_panel, Vector2(24, 14), 24, Color(1.0, 0.85, 0.45))
		_note = _label(_panel, Vector2(24, 48), 17, Color(0.85, 0.9, 1.0))
		var heads := ["순위", "시간", "보스", "레벨", "파티", "날짜"]
		for c in range(heads.size()):
			_head.append(_label(_panel, Vector2(COLS[c], 84), 15, Color(0.7, 0.65, 0.85)))
			_head[c].text = heads[c]
		for r in range(ROWS):
			var row: Array = []
			for c in range(COLS.size()):
				row.append(_label(_panel, Vector2(COLS[c], 112 + r * 34), 19, Color(0.8, 0.8, 0.88)))
			_cells.append(row)
		_split_title = _label(_panel, Vector2(752, 84), 15, Color(0.7, 0.65, 0.85))
		_split_title.text = "이번 구간 기록"
		_split_label = _label(_panel, Vector2(752, 112), 16, Color(0.85, 0.85, 0.95))
		_hint = _label(_panel, Vector2(24, 486), 14, Color(1, 1, 1, 0.55))
		_hint.text = "←→ 다른 보스 랭킹     Enter / Esc / A / B 닫기"

	# page_key: 처음 보여 줄 쪽 ("rush" 또는 "boss:<번호>"), hl_rank: 빛낼 순위(0 = 없음), splits: [[보스 번호, 초], ...], note: 제목 아래 한 줄
	func open(records: Dictionary, page_key: String, hl_rank: int, splits: Array, note: String) -> void:
		_records = records
		_pages = ["rush", "maze"]   # 보스 러시, 그림자 미궁, 보스별
		for bid in BS.BOSSES.keys():
			_pages.append("boss:" + String(bid))
		_page = maxi(_pages.find(page_key), 0)
		_hl_key = page_key
		_hl_rank = hl_rank
		_splits = splits
		_note.text = note
		_active = true
		_opened_at = Time.get_ticks_msec()
		_t = 0.0
		visible = true
		_refresh()
		get_tree().paused = true
		if hl_rank > 0 and page_key == "rush":
			_play_fx("rush_clear", Vector2(576, 44))
			if hl_rank == 1:
				_play_fx("record_best", Vector2(576, 330))
			RS.sfx("level_up")   # 효과음
		elif hl_rank > 0 and page_key == "maze":
			_play_fx("maze_clear", Vector2(576, 44))   # 그림자 미궁 결과 화면
			if hl_rank == 1:
				_play_fx("record_best", Vector2(576, 330))
			RS.sfx("level_up")

	func _play_fx(id: String, pos: Vector2) -> void:
		var spr: AnimatedSprite2D = RS.fx_make(id)
		if spr == null:
			return
		add_child(spr)
		spr.position = pos
		spr.play()

	static func _fmt(sec: float) -> String:
		var m: int = int(sec / 60.0)
		var r: float = sec - float(m) * 60.0
		return "%d:%04.1f" % [m, r]

	func _refresh() -> void:
		var key: String = String(_pages[_page])
		var rush: bool = key == "rush"
		var maze: bool = key == "maze"
		if rush:
			_title.text = "기록 랭킹  -  보스 러시"
		elif maze:
			_title.text = "기록 랭킹  -  그림자 미궁 (도달한 층)"
		else:
			_title.text = "기록 랭킹  -  %s" % String(BS.BOSSES[key.substr(5)]["name"])
		_title.text += "      (%d / %d)" % [_page + 1, _pages.size()]
		_head[2].visible = rush or maze
		_head[2].text = "층" if maze else "보스"
		var arr: Array = _records.get(key, [])
		var limit: int = ROWS if rush or maze else 5
		for r in range(ROWS):
			var row: Array = _cells[r]
			var has: bool = r < arr.size() and r < limit
			for c in range(row.size()):
				row[c].visible = r < limit
			if r >= limit:
				continue
			var hl: bool = key == _hl_key and _hl_rank == r + 1
			var col := Color(0.8, 0.8, 0.88)
			if hl:
				col = Color(1.0, 0.9, 0.45)
			elif has and r == 0:
				col = Color(1.0, 0.78, 0.4)
			for c in range(row.size()):
				row[c].modulate = col
			row[0].text = "%d위" % (r + 1)
			if not has:
				row[1].text = "-"
				for c in range(2, row.size()):
					row[c].text = ""
				continue
			var e: Dictionary = arr[r]
			row[1].text = _fmt(float(e.get("t", 0.0)))
			row[2].text = ("%d명" % int(e.get("n", 0))) if rush else (("B%dF" % int(e.get("f", 0))) if maze else "")
			row[3].text = "Lv %d" % int(e.get("lv", 1))
			row[4].text = String(e.get("party", ""))
			row[5].text = String(e.get("date", ""))
		# 이번 구간 기록 (보스 러시 결과로 열었을 때만)
		var show_split: bool = rush and _splits.size() > 0 and _hl_key == "rush"
		_split_title.visible = show_split
		_split_label.visible = show_split
		if show_split:
			var lines := PackedStringArray()
			for s in _splits:
				var bid: String = String(s[0])
				var nm: String = String(BS.BOSSES[bid]["name"]) if BS.BOSSES.has(bid) else bid
				lines.append("%s  %s" % [nm, _fmt(float(s[1]))])
			_split_label.text = "\n".join(lines)
		# 결과 화면이 아닌 쪽은 위 안내 줄을 비운다
		if _hl_key != "" and key != _hl_key:
			_note.modulate = Color(0.85, 0.9, 1.0, 0.35)
		else:
			_note.modulate = Color(0.85, 0.9, 1.0)

	func _process(delta: float) -> void:
		if not _active:
			return
		_t += delta
		# 들어간 순위 줄이 깜빡이며 빛난다
		var key: String = String(_pages[_page])
		if _hl_rank > 0 and key == _hl_key and _hl_rank <= _cells.size():
			var k: float = 0.75 + 0.25 * sin(_t * 6.0)
			for l in _cells[_hl_rank - 1]:
				l.modulate = Color(1.0, 0.9 * k + 0.1, 0.45 * k, 1.0)

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 300:
			get_viewport().set_input_as_handled()
			return
		var dir := 0
		var close := false
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_LEFT, KEY_A:
					dir = -1
				KEY_RIGHT, KEY_D:
					dir = 1
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E, KEY_J, KEY_Z, KEY_ESCAPE, KEY_X, KEY_BACKSPACE:
					close = true
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_LEFT_SHOULDER:
					dir = -1
				JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_RIGHT_SHOULDER:
					dir = 1
				JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_BACK:
					close = true
		else:
			return
		get_viewport().set_input_as_handled()
		if dir != 0:
			RS.sfx("ui_move")   # 효과음
			_page = (_page + dir + _pages.size()) % _pages.size()
			_refresh()
		elif close:
			_active = false
			visible = false
			get_tree().paused = false
			closed.emit()


# ---------------------------------------------------------------- 타이틀 화면
# 밤하늘(pixelfx 구름과 달) + 성 그림자 + 횃불 두 개. 메뉴: 이어하기 / 새 게임 / 설정 / 종료
# 조작: W/S·방향키·패드 십자/스틱 이동, Enter/Space/J/패드 A 결정, Esc/K/패드 B 뒤로, 설정에서는 좌우로 값 바꾸기
class TitleScreen extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 이펙트 시트, 효과음
	const PS := preload("res://scripts/player.gd")  # 난이도 목록
	signal chosen(action: String)                   # "continue", "new", "ngplus", "quit"
	signal option_changed(key: String, value: int)  # "bgm" / "sfx" (0~10), "full" (0/1)
	signal settings_requested                       # 설정은 공용 설정 메뉴(OptionsMenu)에서 연다
	signal ach_requested                            # "업적"을 골랐다 (main 이 목록을 띄우고 resume 을 부른다)
	const MENU_Y := 318.0
	const ROW_H := 52.0
	const SEL_COLOR := Color(1.0, 0.84, 0.45)
	const ROW_COLOR := Color(0.82, 0.8, 0.9)
	var _font: Font
	var _mode: String = "main"   # main, settings, confirm
	var _sel: int = 0
	var _has_save: bool = false
	var _summary: String = ""
	var _opt: Dictionary = {"bgm": 10, "sfx": 10, "full": 0}
	var _rows: Array = []   # [할 일, 글자]
	var _labels: Array = []
	var _menu: Control
	var _prompt: Label
	var _title_label: Label
	var _windows: Array = []
	var _active: bool = false
	var _opened_at: int = 0
	var _stick_latch: Dictionary = {}
	var _t: float = 0.0
	var ng_cycle: int = 0                 # 0 이 아니면 "N회차 시작" 메뉴 (build 전에 main 이 넣는다)
	var _confirm_action: String = "new"   # 확인 창에서 "예"를 고르면 할 일 (new / ngplus)
	var diff: int = 1                     # 난이도 (새 게임을 고르면 쉬움 / 보통 / 어려움을 먼저 묻는다)
	var _diff_desc: Label
	# 도트 타이틀 (assets/title/*.png, tools/make_title.py). 그림이 없으면 옛 도형 타이틀
	const ART_DIR := "res://assets/title/"
	const ART_SCALE := 3.0                 # 384x216 그림을 화면 1152x648 로
	const PIX_FONT := "res://assets/fonts/Galmuri11-Bold.ttf"   # 갈무리11 Bold (OFL), 12의 배수 크기로만 쓴다
	const PIX_MENU_Y := 296.0
	const PIX_MENU_CX := 204.0             # 메뉴 줄 가운데 x (로고 아래 왼쪽 칸, 오른쪽 절벽 끝에 주인공들이 서 있어 비켜 둠)
	const PIX_LOGO_CX := 252.0             # 로고 가운데 x
	var _menu_cx: float = 576.0
	var _pix: bool = false                 # 도트 타이틀을 쓰는 중
	var _menu_y: float = MENU_Y
	var _logo: TextureRect
	var _panel: NinePatchRect
	var _cursors: Array = []               # 고른 줄 양옆의 작은 칼
	var _bats: Array = []                  # [박쥐, 속도, 기준 y, 흔들림 위상]

	func _init() -> void:
		layer = 45
		process_mode = Node.PROCESS_MODE_ALWAYS   # 게임을 멈춰 둔 채로 동작한다

	func build(font: Font, has_save: bool, summary: String, bgm: int, sfx: int, full: bool) -> void:
		_font = font
		_has_save = has_save
		_summary = summary
		_opt = {"bgm": bgm, "sfx": sfx, "full": 1 if full else 0}

		var bg := ColorRect.new()
		bg.color = Color(0.035, 0.03, 0.07)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		_pix = ResourceLoader.exists(ART_DIR + "title_bg.png") and ResourceLoader.exists(ART_DIR + "title_logo.png")
		if _pix:
			_build_pixel_art()
		else:
			# 옛 타이틀: 밤하늘 (시트가 없으면 어두운 배경만) + 도형 성
			var sky: AnimatedSprite2D = RS.fx_make("title_sky", false, 2.0)
			if sky != null:
				sky.position = Vector2(576, 648)
				add_child(sky)
				sky.play()
			_add_castle()
		var n: int = 0
		for x in ([] if _pix else [330.0, 822.0]):
			var torch: AnimatedSprite2D = RS.fx_make("title_torch")
			if torch != null:
				torch.position = Vector2(x, 500.0)
				add_child(torch)
				torch.frame = n * 17   # 두 횃불이 똑같이 흔들리지 않게
				torch.play()
			n += 1
		if _pix:
			_add_party()
			# 불씨와 재가 화면 아래에서 올라온다 (pixelfx weather/ember-drift, 화면 3배)
			var embers: AnimatedSprite2D = RS.fx_make("title_embers", false, 1.5)
			if embers != null:
				embers.position = Vector2(576, 648)
				embers.modulate = Color(1, 1, 1, 0.7)   # 어두운 밤이라 불씨는 은은하게
				add_child(embers)
				embers.play()

		if _pix:
			_menu_y = PIX_MENU_Y
			var parts: PackedStringArray = _summary.split("    ", false)   # 요약은 두 줄로 나눠 액자를 좁게 (옆에 선 일행을 가리지 않게)
			if parts.size() > 3:
				_summary = "  ".join(parts.slice(0, 3)) + "\n" + "  ".join(parts.slice(3))
			_menu_cx = PIX_MENU_CX
			var pf: Font = _pixel_font()
			if pf != null:
				_font = pf
			# 확인·난이도 안내: 로고와 메뉴 사이, 메뉴 칸 너비로 줄바꿈
			_prompt = _make_label("", Vector2(PIX_LOGO_CX - 252.0, 206.0), 24, Color(1.0, 0.62, 0.55))
			_prompt.size = Vector2(504.0, 64.0)
			_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		else:
			_title_label = _make_label("그림자 성", Vector2(0, 88), 76, Color(0.86, 0.8, 1.0))
			_make_label("SHADOW CASTLE", Vector2(0, 186), 22, Color(0.75, 0.68, 0.95, 0.85))
			_prompt = _make_label("", Vector2(0, 262), 18, Color(1.0, 0.6, 0.55))
		_menu = Control.new()
		_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_menu)
		if _pix:
			_panel = NinePatchRect.new()
			_panel.texture = load(ART_DIR + "title_panel.png")
			_panel.patch_margin_left = 16
			_panel.patch_margin_top = 16
			_panel.patch_margin_right = 16
			_panel.patch_margin_bottom = 16
			_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_panel.scale = Vector2(ART_SCALE, ART_SCALE)
			_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_menu.add_child(_panel)
			if ResourceLoader.exists(ART_DIR + "title_cursor.png"):
				var ctex: Texture2D = load(ART_DIR + "title_cursor.png")
				for i in range(2):
					var cur := Sprite2D.new()
					cur.texture = ctex
					cur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					cur.scale = Vector2(-ART_SCALE if i == 1 else ART_SCALE, ART_SCALE)   # 오른쪽 칼은 뒤집어 안쪽을 가리킨다
					cur.z_index = 1
					_menu.add_child(cur)
					_cursors.append(cur)
		var hint_text: String = "W/S · ↑/↓  고르기      Enter · J · A  결정      Esc · B  뒤로"
		var hint: Label
		if _pix:
			hint = _make_label(hint_text, Vector2(PIX_LOGO_CX - 576.0, 618), 12, Color(1, 1, 1, 0.6))
		else:
			hint = _make_label(hint_text, Vector2(0, 612), 15, Color(1, 1, 1, 0.5))
			hint.add_theme_constant_override("outline_size", 4)

		_set_mode("main", 0)
		_active = true
		_opened_at = Time.get_ticks_msec()
		get_tree().paused = true

	# 도트 타이틀 배경 + 로고 (3배로 키워 그린다) + 하늘을 나는 박쥐
	func _build_pixel_art() -> void:
		var bgt := TextureRect.new()
		bgt.texture = load(ART_DIR + "title_bg.png")
		bgt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bgt.scale = Vector2(ART_SCALE, ART_SCALE)
		bgt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bgt)
		# 박쥐 두 마리가 달 앞을 천천히 가로지른다 (pixelfx critters/bat)
		var bat_info: Array = [[Vector2(-80, 170), 46.0], [Vector2(1300, 238), -34.0]]
		for b in bat_info:
			var bat: AnimatedSprite2D = RS.fx_make("title_bat", float(b[1]) < 0.0, 1.0 if float(b[1]) > 0.0 else 0.5)
			if bat == null:
				continue
			var start: Vector2 = b[0]
			bat.position = start
			bat.modulate = Color(0.75, 0.7, 0.85, 1.0) if float(b[1]) > 0.0 else Color(0.5, 0.45, 0.6, 1.0)   # 먼 박쥐는 어둡게
			add_child(bat)
			bat.frame = _bats.size() * 11
			bat.play()
			_bats.append([bat, float(b[1]), start.y, float(_bats.size()) * 2.0])
		_logo = TextureRect.new()
		_logo.texture = load(ART_DIR + "title_logo.png")
		_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_logo.scale = Vector2(ART_SCALE, ART_SCALE)
		_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lsz: Vector2 = _logo.texture.get_size() * ART_SCALE
		_logo.position = Vector2(roundf((PIX_LOGO_CX - lsz.x / 2.0) / ART_SCALE) * ART_SCALE, 24.0)   # 왼쪽 위, 메뉴 칸 가운데
		add_child(_logo)

	# 주인공 4명이 절벽 끝에서 성을 바라보는 뒷모습 (32x40 칸, 4프레임: 망토·머리카락·목도리가 바람에 흔들림)
	# 게임 속 새 도트(assets/sprites/hd/player_*.png)가 네 명 다 있으면 그 서 있는 동작을 쓴다. 없으면 옛 뒷모습 그림
	const PARTY_IDS := ["ian", "arden", "borg", "lisel"]
	const PARTY_SPOTS := [Vector2(388, 448), Vector2(448, 450), Vector2(516, 448), Vector2(586, 450)]   # 화면 기준 발밑
	const PARTY_SCALE := 2.0
	const PARTY_TINT := Color(0.66, 0.66, 0.8)   # 어두운 밤 배경에 맞춰 살짝 어둡고 푸르게

	# 성을 바라보는 뒷모습 (assets/title/party_back.png: 64칸 2열 4행 = 아르덴·보르크·리젤·이안, 숨쉬기 2장, 발 y61).
	# 게임 속 새 도트 기준 그림을 픽셀랩 8방향 돌리기로 뒤에서 본 모습. 없으면 아래 옆모습(_add_party_hd)
	const BACK_ROWS := {"arden": 0, "borg": 1, "lisel": 2, "ian": 3}
	const BACK_IDS := ["borg", "arden", "lisel", "ian"]   # 왼쪽부터 (보르크 도끼·리젤 지팡이가 왼쪽 손에 있어 겹치지 않게)
	const BACK_SPOTS := [Vector2(440, 448), Vector2(494, 450), Vector2(548, 448), Vector2(600, 450)]   # 화면 기준 발밑
	const BACK_SCALE := 2.0

	func _add_party_back() -> bool:
		var path: String = ART_DIR + "party_back.png"
		if not ResourceLoader.exists(path):
			return false
		var tex: Texture2D = load(path)
		for r in range(BACK_IDS.size()):
			var row: int = int(BACK_ROWS[BACK_IDS[r]])
			var sf := SpriteFrames.new()
			sf.add_animation("idle")
			sf.set_animation_loop("idle", true)
			sf.set_animation_speed("idle", 1.4 + float(r) * 0.15)   # 천천히 숨쉬기, 넷이 어긋나게
			for i in range(2):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(float(i) * 64.0, float(row) * 64.0, 64.0, 64.0)
				sf.add_frame("idle", at)
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = sf
			spr.centered = false
			spr.offset = Vector2(-32.0, -62.0)   # 발밑
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(BACK_SCALE, BACK_SCALE)
			spr.modulate = PARTY_TINT
			spr.position = BACK_SPOTS[r]
			add_child(spr)
			spr.play("idle")
			spr.frame = r % 2
		return true

	func _add_party_hd() -> bool:
		if _add_party_back():
			return true
		for id in PARTY_IDS:
			if not ResourceLoader.exists("res://assets/sprites/hd/player_%s.png" % id):
				return false
		for r in range(PARTY_IDS.size()):
			var tex: Texture2D = load("res://assets/sprites/hd/player_%s.png" % PARTY_IDS[r])
			var sf := SpriteFrames.new()
			sf.add_animation("idle")
			sf.set_animation_loop("idle", true)
			sf.set_animation_speed("idle", 4.0 + float(r) * 0.3)   # 넷이 똑같이 움직이지 않게
			for i in range(4):   # 96칸, 0행 = 서기 4장
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(float(i) * 96.0, 0.0, 96.0, 96.0)
				sf.add_frame("idle", at)
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = sf
			spr.centered = false
			spr.offset = Vector2(-48.0, -78.0)   # 발밑 (칸 위에서 78px)
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(PARTY_SCALE, PARTY_SCALE)
			spr.modulate = PARTY_TINT
			spr.position = PARTY_SPOTS[r]
			add_child(spr)
			spr.play("idle")
			spr.frame = r
		return true

	func _add_party() -> void:
		if _add_party_hd():
			return
		var path: String = ART_DIR + "title_party.png"
		if not ResourceLoader.exists(path):
			return
		var tex: Texture2D = load(path)
		# 그림(384x216) 칸 기준 발밑 x, y. 화면에서는 3배
		var spots: Array = [Vector2(153, 148), Vector2(170, 149), Vector2(187, 148), Vector2(203, 149)]
		for r in range(4):
			var sf := SpriteFrames.new()
			sf.add_animation("wind")
			sf.set_animation_loop("wind", true)
			sf.set_animation_speed("wind", 3.0 + float(r) * 0.4)   # 넷이 똑같이 흔들리지 않게
			for i in range(4):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(float(i) * 32.0, float(r) * 40.0, 32.0, 40.0)
				sf.add_frame("wind", at)
			if sf.has_animation("default"):
				sf.remove_animation("default")
			var spr := AnimatedSprite2D.new()
			spr.sprite_frames = sf
			spr.centered = false
			spr.offset = Vector2(-16.0, -39.0)   # 발밑
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			spr.scale = Vector2(ART_SCALE, ART_SCALE)
			var spot: Vector2 = spots[r]
			spr.position = Vector2(spot.x * ART_SCALE, (spot.y + 1.0) * ART_SCALE)
			add_child(spr)
			spr.play("wind")
			spr.frame = r

	# 도트 글꼴 (안티에일리어싱 끔). 없으면 null
	func _pixel_font() -> Font:
		if not ResourceLoader.exists(PIX_FONT):
			return null
		var f: FontFile = load(PIX_FONT)
		if f == null:
			return null
		f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		f.hinting = TextServer.HINTING_NONE
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		return f

	# 성 그림자: 가운데 높은 탑과 양옆 탑들, 창문 몇 개에 불빛
	func _add_castle() -> void:
		var pts := PackedVector2Array([
			Vector2(0, 648), Vector2(0, 540), Vector2(40, 540), Vector2(40, 500), Vector2(56, 500), Vector2(56, 512), Vector2(72, 512), Vector2(72, 500), Vector2(88, 500), Vector2(88, 540),
			Vector2(150, 540), Vector2(150, 440), Vector2(170, 400), Vector2(190, 440), Vector2(190, 540),
			Vector2(270, 540), Vector2(270, 470), Vector2(290, 470), Vector2(290, 480), Vector2(306, 480), Vector2(306, 470), Vector2(326, 470), Vector2(326, 540),
			Vector2(410, 540), Vector2(410, 390), Vector2(436, 330), Vector2(462, 390), Vector2(462, 540),
			Vector2(500, 540), Vector2(500, 300), Vector2(530, 300), Vector2(552, 250), Vector2(576, 205), Vector2(600, 250), Vector2(622, 300), Vector2(652, 300), Vector2(652, 540),
			Vector2(690, 540), Vector2(690, 390), Vector2(716, 330), Vector2(742, 390), Vector2(742, 540),
			Vector2(826, 540), Vector2(826, 470), Vector2(846, 470), Vector2(846, 480), Vector2(862, 480), Vector2(862, 470), Vector2(882, 470), Vector2(882, 540),
			Vector2(962, 540), Vector2(962, 440), Vector2(982, 400), Vector2(1002, 440), Vector2(1002, 540),
			Vector2(1064, 540), Vector2(1064, 500), Vector2(1080, 500), Vector2(1080, 512), Vector2(1096, 512), Vector2(1096, 500), Vector2(1112, 500), Vector2(1112, 540),
			Vector2(1152, 540), Vector2(1152, 648),
		])
		var poly := Polygon2D.new()
		poly.polygon = pts
		poly.color = Color(0.016, 0.012, 0.03)
		add_child(poly)
		for w in [Vector2(167, 452), Vector2(433, 400), Vector2(713, 420), Vector2(979, 456), Vector2(560, 330), Vector2(586, 330), Vector2(573, 268), Vector2(230, 560), Vector2(920, 575)]:
			var win := ColorRect.new()
			win.color = Color(1.0, 0.72, 0.3, 0.8)
			win.position = w
			win.size = Vector2(6, 10)
			win.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(win)
			_windows.append(win)

	func _make_label(text: String, pos: Vector2, size: int, color: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.position = pos
		l.size = Vector2(1152, float(size) + 16.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		if _pix:
			_pixel_style(l, size)
		else:
			l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
			l.add_theme_constant_override("outline_size", 8)
		l.modulate = color
		add_child(l)
		return l

	# 도트 글자: 부드러운 외곽선 대신 오른쪽 아래 도트 그림자
	func _pixel_style(l: Label, size: int) -> void:
		var d: int = 3 if size >= 24 else 2
		l.add_theme_color_override("font_shadow_color", Color(0.04, 0.01, 0.07, 0.95))
		l.add_theme_constant_override("shadow_offset_x", d)
		l.add_theme_constant_override("shadow_offset_y", d)
		l.add_theme_constant_override("shadow_outline_size", 0)
		l.add_theme_constant_override("outline_size", 0)

	func _set_mode(mode: String, sel: int) -> void:
		_mode = mode
		_rows.clear()
		match mode:
			"main":
				if _has_save:
					_rows.append(["continue", "이어하기"])
				if ng_cycle > 0:
					_rows.append(["ngplus", "%d회차 시작" % ng_cycle])
				_rows.append(["new", "새 게임"])
				_rows.append(["achievements", "업적"])
				_rows.append(["settings", "설정"])
				if not OS.has_feature("web"):   # 브라우저에서는 창을 못 닫는다
					_rows.append(["quit", "종료"])
				_prompt.text = ""
			"settings":
				_rows.append(["bgm", ""])
				_rows.append(["sfx", ""])
				_rows.append(["full", ""])
				_rows.append(["back", "돌아가기"])
				_prompt.text = ""
			"difficulty":
				for i in range(PS.DIFFICULTIES.size()):
					_rows.append(["d%d" % i, String(PS.DIFFICULTIES[i]["name"])])
				_prompt.text = "난이도를 고르세요\n(설정에서 언제든 바꿀 수 있어요)" if _pix else "난이도를 고르세요  (설정에서 언제든 바꿀 수 있어요)"
				sel = diff
			"confirm":
				_rows.append(["no", "아니오"])
				_rows.append(["yes", "예, 지우고 새로 시작"])
				_prompt.text = "저장된 진행 상황이 지워집니다. 새로 시작할까요?"
				if _confirm_action == "ngplus":
					_prompt.text = "저장된 진행 상황이 지워지고 %d회차를 시작합니다 (레벨·장비는 이어받음)" % ng_cycle
		_sel = clampi(sel, 0, _rows.size() - 1)
		for l in _labels:
			l.queue_free()
		_labels.clear()
		for i in range(_rows.size()):
			var lb := Label.new()
			lb.position = Vector2(_menu_cx - 576.0, _menu_y + float(i) * _row_step())   # 메뉴가 많으면 줄 간격을 좁힌다
			lb.size = Vector2(1152, 40)
			lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lb.add_theme_font_override("font", _font)
			if _pix:
				lb.add_theme_font_size_override("font_size", 24)
				_pixel_style(lb, 24)
			else:
				lb.add_theme_font_size_override("font_size", 28)
				lb.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
				lb.add_theme_constant_override("outline_size", 8)
			_menu.add_child(lb)
			_labels.append(lb)
		if mode == "difficulty":
			_diff_desc = Label.new()
			_diff_desc.position = Vector2(_menu_cx - 576.0, _menu_y + float(_rows.size()) * _row_step() + 8.0)
			_diff_desc.size = Vector2(1152, 24)
			_diff_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_diff_desc.add_theme_font_override("font", _font)
			if _pix:
				_diff_desc.add_theme_font_size_override("font_size", 12)
				_pixel_style(_diff_desc, 12)
			else:
				_diff_desc.add_theme_font_size_override("font_size", 16)
				_diff_desc.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
				_diff_desc.add_theme_constant_override("outline_size", 5)
			_diff_desc.modulate = Color(0.85, 0.85, 1.0, 0.85)
			_menu.add_child(_diff_desc)
			_labels.append(_diff_desc)
		# 이어하기 아래에 세이브 요약 (레벨, 구역, 시간, 조각)
		if mode == "main" and _has_save and _summary != "":
			var info := Label.new()
			info.text = _summary
			info.position = Vector2(_menu_cx - 576.0, _menu_y + (30.0 if _pix else 34.0))
			info.size = Vector2(1152, 20)
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			info.add_theme_font_override("font", _font)
			if _pix:
				info.add_theme_font_size_override("font_size", 12)
				_pixel_style(info, 12)
			else:
				info.add_theme_font_size_override("font_size", 13)
				info.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
				info.add_theme_constant_override("outline_size", 5)
			info.modulate = Color(1, 1, 1, 0.55)
			_menu.add_child(info)
			_labels.append(info)
			for i in range(1, _rows.size()):
				var row_lb: Label = _labels[i]
				row_lb.position.y += 30.0 if _summary.contains("\n") else 14.0   # 요약 줄 자리만큼 아래로
		_fit_panel()
		_refresh()

	func _row_step() -> float:
		if _pix:
			return 44.0 if _rows.size() <= 5 else 40.0
		return ROW_H if _rows.size() <= 4 else 44.0

	# 메뉴 액자를 줄 수에 맞춘다 (액자는 3배로 그려지므로 크기는 1/3 로)
	func _fit_panel() -> void:
		if _panel == null:
			return
		var bottom: float = _menu_y
		var widest: float = 0.0
		for i in range(_labels.size()):
			var lb: Label = _labels[i]
			bottom = maxf(bottom, lb.position.y + 30.0)
		for i in range(_rows.size()):
			widest = maxf(widest, _font.get_string_size(_row_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
		if _mode == "main" and _has_save and _summary != "":
			widest = maxf(widest, _font.get_multiline_string_size(_summary, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x - 110.0)   # 세이브 요약 줄도 액자 안에
		if _mode == "difficulty":
			for d in PS.DIFFICULTIES:
				widest = maxf(widest, _font.get_string_size(String(d["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var w: float = clampf(widest + 150.0, 276.0, 396.0)   # 양옆 칼 자리까지 (왼쪽 칸을 넘지 않게)
		w = ceilf(w / (ART_SCALE * 2.0)) * ART_SCALE * 2.0
		var top: float = _menu_y - 24.0
		var h: float = ceilf((bottom - top + 18.0) / ART_SCALE) * ART_SCALE
		_panel.position = Vector2(roundf((_menu_cx - w / 2.0) / ART_SCALE) * ART_SCALE, top)
		_panel.size = Vector2(w / ART_SCALE, h / ART_SCALE)

	func _row_text(i: int) -> String:
		var key: String = String(_rows[i][0])
		match key:
			"bgm":
				return ("배경 음악 %s" if _pix else "배경 음악   %s") % _bar(int(_opt["bgm"]))
			"sfx":
				return ("효과음 %s" if _pix else "효과음   %s") % _bar(int(_opt["sfx"]))
			"full":
				return "전체 화면   %s" % ("< 켬 >" if int(_opt["full"]) == 1 else "< 끔 >")
		return String(_rows[i][1])

	func _bar(v: int) -> String:
		if _pix:   # 좁은 액자에 맞춰 다섯 칸 (정확한 값은 옆 숫자로)
			var n: int = ceili(float(v) / 2.0)
			return "<%s%s> %d" % ["■".repeat(n), "□".repeat(5 - n), v]
		return "< %s%s >  %d" % ["■".repeat(v), "□".repeat(10 - v), v]

	func _refresh() -> void:
		for i in range(_rows.size()):
			var lb: Label = _labels[i]
			var txt: String = _row_text(i)
			if i == _sel:
				lb.text = txt if (_pix and _cursors.size() == 2) else "▶  " + txt + "  ◀"
				lb.modulate = SEL_COLOR
				if _pix and _cursors.size() == 2:
					var half: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 2.0
					var cy: float = lb.position.y + 21.0
					var c0: Sprite2D = _cursors[0]
					var c1: Sprite2D = _cursors[1]
					c0.position = Vector2(roundf(_menu_cx - half - 30.0), cy)
					c1.position = Vector2(roundf(_menu_cx + half + 30.0), cy)
			else:
				lb.text = txt
				lb.modulate = ROW_COLOR
		if _mode == "difficulty" and _diff_desc != null and is_instance_valid(_diff_desc):
			_diff_desc.text = String(PS.DIFFICULTIES[clampi(_sel, 0, PS.DIFFICULTIES.size() - 1)]["desc"])

	func _process(delta: float) -> void:
		_t += delta
		if _title_label != null:
			_title_label.modulate.a = 0.82 + 0.18 * sin(_t * 1.6)
		if _logo != null:
			var g: float = 0.92 + 0.08 * sin(_t * 1.6)
			_logo.modulate = Color(g, g, g, 1.0)
		# 고른 줄의 칼이 살짝 안쪽으로 찌른다 (3px = 그림 한 도트)
		if _cursors.size() == 2:
			var poke: float = 3.0 if fmod(_t, 0.8) < 0.4 else 0.0
			var c0: Sprite2D = _cursors[0]
			var c1: Sprite2D = _cursors[1]
			c0.offset.x = poke / ART_SCALE
			c1.offset.x = poke / ART_SCALE
		for b in _bats:
			var bat: AnimatedSprite2D = b[0]
			if not is_instance_valid(bat):
				continue
			bat.position.x += float(b[1]) * delta
			bat.position.y = float(b[2]) + 14.0 * sin(_t * 0.7 + float(b[3]))
			if float(b[1]) > 0.0 and bat.position.x > 1260.0:
				bat.position.x = -120.0
			elif float(b[1]) < 0.0 and bat.position.x < -120.0:
				bat.position.x = 1300.0
		for i in range(_windows.size()):
			var win: ColorRect = _windows[i]
			win.color.a = 0.6 + 0.25 * sin(_t * (2.0 + float(i) * 0.7) + float(i))

	func _input(event: InputEvent) -> void:
		if not _active or Time.get_ticks_msec() - _opened_at < 400:
			return
		var cmd: String = _command(event)
		if cmd == "":
			return
		get_viewport().set_input_as_handled()
		match cmd:
			"up":
				_move(-1)
			"down":
				_move(1)
			"left":
				_adjust(-1)
			"right":
				_adjust(1)
			"ok":
				_confirm()
			"back":
				_back()

	func _command(event: InputEvent) -> String:
		if event is InputEventKey:
			if not event.pressed:
				return ""
			match event.keycode:
				KEY_W, KEY_UP:
					return "up"
				KEY_S, KEY_DOWN:
					return "down"
				KEY_A, KEY_LEFT:
					return "left"
				KEY_D, KEY_RIGHT:
					return "right"
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
					return "" if event.echo else "ok"
				KEY_ESCAPE, KEY_BACKSPACE, KEY_K:
					return "" if event.echo else "back"
		elif event is InputEventJoypadButton:
			if not event.pressed:
				return ""
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					return "up"
				JOY_BUTTON_DPAD_DOWN:
					return "down"
				JOY_BUTTON_DPAD_LEFT:
					return "left"
				JOY_BUTTON_DPAD_RIGHT:
					return "right"
				JOY_BUTTON_A, JOY_BUTTON_START:
					return "ok"
				JOY_BUTTON_B:
					return "back"
		elif event is InputEventJoypadMotion:
			if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
				return ""
			var key: String = "%d:%d" % [event.device, event.axis]
			var v: float = event.axis_value
			if absf(v) < 0.35:
				_stick_latch.erase(key)
				return ""
			if absf(v) < 0.6 or _stick_latch.has(key):
				return ""
			_stick_latch[key] = true
			if event.axis == JOY_AXIS_LEFT_Y:
				return "down" if v > 0.0 else "up"
			return "right" if v > 0.0 else "left"
		return ""

	func _move(d: int) -> void:
		_sel = wrapi(_sel + d, 0, _rows.size())
		RS.sfx("ui_move")
		_refresh()

	func _adjust(d: int) -> void:
		if _mode != "settings":
			return
		var key: String = String(_rows[_sel][0])
		match key:
			"bgm", "sfx":
				var v: int = clampi(int(_opt[key]) + d, 0, 10)
				if v == int(_opt[key]):
					return
				_opt[key] = v
				option_changed.emit(key, v)
			"full":
				_opt["full"] = 1 - int(_opt["full"])
				option_changed.emit("full", int(_opt["full"]))
			_:
				return
		RS.sfx("ui_move")   # 효과음 크기를 바꾸면 바뀐 크기로 들린다
		_refresh()

	func _confirm() -> void:
		var key: String = String(_rows[_sel][0])
		match _mode:
			"main":
				match key:
					"continue":
						_finish("continue")
					"new", "ngplus":
						_confirm_action = key
						RS.sfx("ui_ok")
						_set_mode("difficulty", diff)   # 먼저 난이도를 고른다
					"achievements":
						RS.sfx("ui_ok")
						_active = false
						ach_requested.emit()
					"settings":
						RS.sfx("ui_ok")
						_active = false   # 설정 메뉴가 닫히면 resume() 으로 다시 받는다
						settings_requested.emit()
					"quit":
						_finish("quit")
			"difficulty":
				diff = clampi(_sel, 0, PS.DIFFICULTIES.size() - 1)
				option_changed.emit("diff", diff)   # main 이 설정에 저장하고 새 게임에 쓴다
				if _has_save:
					RS.sfx("ui_ok")
					_set_mode("confirm", 0)
				else:
					_finish(_confirm_action)
			"settings":
				if key == "back":
					_back()
				elif key == "full":
					_adjust(1)
			"confirm":
				if key == "yes":
					_finish(_confirm_action)
				else:
					_back()

	func _back() -> void:
		if _mode == "main":
			return
		var from: String = _mode
		RS.sfx("ui_move")
		_set_mode("main", 0)
		# 돌아온 자리에 커서를 둔다
		var back_to: String = "settings" if from == "settings" else _confirm_action
		for i in range(_rows.size()):
			if String(_rows[i][0]) == back_to:
				_sel = i
		_refresh()

	# 설정 메뉴를 닫고 타이틀로 돌아왔을 때
	func resume() -> void:
		_active = true
		_opened_at = Time.get_ticks_msec() - 250   # 닫은 키가 바로 메뉴를 고르지 않게 잠깐만 쉰다
		_refresh()

	# 화면을 어둡게 닫고 고른 것을 알린다
	func _finish(action: String) -> void:
		_active = false
		RS.sfx("ui_ok")
		var cover := ColorRect.new()
		cover.color = Color(0, 0, 0, 0)
		cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(cover)
		var tw := create_tween()
		tw.tween_property(cover, "color:a", 1.0, 0.5)
		await tw.finished
		get_tree().paused = false
		chosen.emit(action)


# ---------------------------------------------------------------- 설정 / 일시정지 메뉴
# 타이틀의 "설정"과 게임 중 Esc(패드 1번 Back)에서 함께 쓰는 메뉴
#   일시정지: 계속하기 / 설정 / 타이틀로 / 게임 종료
#   설정: 배경 음악, 효과음, 전체 화면, 창 크기, 1P·2P 키 설정 (user://settings.cfg 에 저장)
#   키 설정: 동작을 고르고 Enter 를 누른 뒤 새 키를 누른다. 같은 플레이어의 다른 동작과 겹치면 서로 바꾼다
class OptionsMenu extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	const PS := preload("res://scripts/player.gd")
	signal option_changed(key: String, value: int)   # "bgm"/"sfx" 0~10, "full" 0/1, "win" 창 크기 번호
	signal keys_changed                              # 키를 바꿨다 (저장)
	signal pause_action(action: String)              # "title", "quit"
	signal closed
	const PANEL_W := 640.0
	const PANEL_H := 560.0
	const SEL_COLOR := Color(1.0, 0.84, 0.45)
	const ROW_COLOR := Color(0.82, 0.8, 0.9)
	const WIN_NAMES := ["1152 x 648", "1280 x 720", "1600 x 900", "1920 x 1080"]
	const ACT_NAMES := {
		"left": "왼쪽", "right": "오른쪽", "up": "위", "down": "아래",
		"jump": "점프", "attack": "공격", "skill": "원거리 (MP)", "sub": "서브웨폰",
		"dodge": "회피", "item": "물약 마시기", "item_next": "물약 고르기",
		"interact": "상호작용 / 저장", "switch": "캐릭터 전환",
	}
	# 메뉴·시스템에 쓰는 키는 동작 키로 고를 수 없다
	const RESERVED := [KEY_ESCAPE, KEY_M, KEY_TAB, KEY_I, KEY_BRACKETLEFT, KEY_F9, KEY_F4, KEY_F6, KEY_F7, KEY_BACKSPACE]
	var _font: Font
	var _root: Control
	var _panel: ColorRect
	var _title: Label
	var _msg: Label
	var _hint: Label
	var _rows: Array = []      # [할 일, 이름]
	var _names: Array = []
	var _vals: Array = []
	var _page: String = "settings"   # pause, settings, keys, confirm
	var _sel: int = 0
	var _in_game: bool = false
	var _key_pid: int = 1
	var _waiting: bool = false   # 새 키를 기다리는 중
	var _confirm_what: String = ""
	var _opt: Dictionary = {"bgm": 10, "sfx": 10, "full": 0, "win": 0}
	var diff: int = 1   # 난이도 (main 이 open 전에 넣는다)
	var _paused_by_me: bool = false
	var _opened_at: int = 0
	var _stick_latch: Dictionary = {}
	var _msg_until: int = 0

	func _init() -> void:
		layer = 60   # 타이틀(45)·다른 메뉴보다 위
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_font = font
		_root = Control.new()
		_root.set_anchors_preset(Control.PRESET_FULL_RECT)
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_root)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.6)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(dim)
		_panel = ColorRect.new()
		_panel.color = Color(0.06, 0.05, 0.1, 0.96)
		_panel.size = Vector2(PANEL_W, PANEL_H)
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_panel)
		var edge := ReferenceRect.new()
		edge.border_color = Color(0.6, 0.5, 0.85, 0.8)
		edge.border_width = 2.0
		edge.editor_only = false
		edge.set_anchors_preset(Control.PRESET_FULL_RECT)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(edge)
		_title = _label(_panel, Vector2(0, 18), Vector2(PANEL_W, 40), 28, HORIZONTAL_ALIGNMENT_CENTER)
		_title.modulate = Color(0.86, 0.8, 1.0)
		_msg = _label(_panel, Vector2(0, PANEL_H - 70), Vector2(PANEL_W, 24), 16, HORIZONTAL_ALIGNMENT_CENTER)
		_msg.modulate = Color(1.0, 0.65, 0.55)
		_hint = _label(_panel, Vector2(0, PANEL_H - 38), Vector2(PANEL_W, 22), 14, HORIZONTAL_ALIGNMENT_CENTER)
		_hint.modulate = Color(1, 1, 1, 0.5)

	func _label(parent: Control, pos: Vector2, sz: Vector2, font_size: int, align: int) -> Label:
		var l := Label.new()
		l.position = pos
		l.size = sz
		l.horizontal_alignment = align as HorizontalAlignment
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 6)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	# in_game = 게임 중 일시정지로 열기 (아니면 타이틀에서 설정으로 바로)
	func open(in_game: bool, bgm: int, sfx: int, full: bool, win: int) -> void:
		_in_game = in_game
		_opt = {"bgm": bgm, "sfx": sfx, "full": 1 if full else 0, "win": win}
		_waiting = false
		_paused_by_me = not get_tree().paused
		get_tree().paused = true
		var vs: Vector2 = get_viewport().get_visible_rect().size
		_panel.position = ((vs - Vector2(PANEL_W, PANEL_H)) * 0.5).floor()
		visible = true
		_opened_at = Time.get_ticks_msec()
		RS.sfx("ui_ok")
		_set_page("pause" if in_game else "settings", 0)

	func _close() -> void:
		visible = false
		_waiting = false
		if _paused_by_me:
			get_tree().paused = false
		RS.sfx("ui_move")
		closed.emit()

	func _set_page(page: String, sel: int) -> void:
		_page = page
		_rows.clear()
		match page:
			"pause":
				_title.text = "일시정지"
				_rows.append(["resume", "계속하기"])
				_rows.append(["controls", "조작법"])
				_rows.append(["settings", "설정"])
				_rows.append(["title", "타이틀로"])
				if not OS.has_feature("web"):   # 브라우저에서는 창을 못 닫는다
					_rows.append(["quit", "게임 종료"])
			"controls":
				_title.text = "조작법"
				_rows.append(["back", "돌아가기"])
			"settings":
				_title.text = "설정"
				_rows.append(["bgm", "배경 음악"])
				_rows.append(["sfx", "효과음"])
				_rows.append(["full", "전체 화면"])
				_rows.append(["win", "창 크기"])
				_rows.append(["diff", "난이도"])
				_rows.append(["keys1", "1P 키 설정"])
				_rows.append(["keys2", "2P 키 설정"])
				_rows.append(["back", "돌아가기"])
			"keys":
				_title.text = "%dP 키 설정" % _key_pid
				for act in PS.KEY_ACTIONS:
					_rows.append(["k:" + String(act), String(ACT_NAMES.get(act, act))])
				_rows.append(["reset", "기본 키로 되돌리기"])
				_rows.append(["back", "돌아가기"])
			"confirm":
				_title.text = "타이틀로 갈까요?" if _confirm_what == "title" else "게임을 끝낼까요?"
				_rows.append(["no", "아니오"])
				_rows.append(["yes", "예"])
		_sel = clampi(sel, 0, _rows.size() - 1)
		for l in _names:
			l.queue_free()
		for l in _vals:
			l.queue_free()
		_names.clear()
		_vals.clear()
		var row_h: float = 29.0 if page == "keys" else 44.0
		var font_size: int = 18 if page == "keys" else 24
		var top: float = 76.0
		if page == "controls":
			top = PANEL_H - 108.0   # 조작법 표 아래에 "돌아가기"만
		for i in range(_rows.size()):
			var y: float = top + float(i) * row_h
			var nl := _label(_panel, Vector2(70, y), Vector2(PANEL_W - 140, row_h), font_size, HORIZONTAL_ALIGNMENT_LEFT)
			var vl := _label(_panel, Vector2(70, y), Vector2(PANEL_W - 140, row_h), font_size, HORIZONTAL_ALIGNMENT_RIGHT)
			_names.append(nl)
			_vals.append(vl)
		if page == "controls":
			_build_controls()
		match page:
			"keys":
				_hint.text = "W/S · ↑/↓ 고르기    Enter · J · A 키 바꾸기    Esc · B 뒤로"
			"settings":
				_hint.text = "W/S · ↑/↓ 고르기    A/D · ←/→ 바꾸기    Enter 결정    Esc · B 뒤로"
			_:
				_hint.text = "W/S · ↑/↓ 고르기    Enter · J · A 결정    Esc · B 뒤로"
		if page == "confirm":
			_show_msg("저장하지 않은 진행은 사라집니다. 마지막 저장 지점부터 이어집니다.", 60000)
		else:
			_msg.text = ""
		_refresh()

	# 조작법 표 (동작 | 1P 키 | 2P 키 | 패드). 바꾼 키도 그대로 보여 준다. 만든 글씨는 _names 에 넣어 쪽을 바꿀 때 지운다
	const PAD_NAMES := {
		"left": "왼쪽 스틱", "right": "왼쪽 스틱", "up": "왼쪽 스틱", "down": "왼쪽 스틱",
		"jump": "A", "attack": "X", "skill": "Y", "sub": "RT", "dodge": "B",
		"item": "LT", "item_next": "L3", "interact": "RB", "switch": "LB",
	}
	const CONTROL_EXTRA := [
		"위 + 공격 올려베기    공중에서 아래 + 공격 내려찍기 (MP)",
		"I 인벤토리 (2P [, 패드 R3)   Tab 상태창   M 지도 (패드 Start)",
		"N 몬스터 도감   B 왕의 일기   H 업적   Esc 일시정지 (패드 Back)",
		"2P 참가: Enter 또는 패드 아무 버튼    F9 두 번: 새 게임",
		"리젤: K / 위+K / 아래+K 속성 마법 (길게: 영창) · 위+회피 순간이동 · 위+서브웨폰 회복",
	]

	func _build_controls() -> void:
		var xs: Array = [60.0, 250.0, 370.0, 490.0]
		var heads: Array = ["동작", "1P", "2P", "패드"]
		var y: float = 66.0
		for c in range(4):
			var h := _label(_panel, Vector2(float(xs[c]), y), Vector2(180, 22), 15, HORIZONTAL_ALIGNMENT_LEFT)
			h.text = String(heads[c])
			h.modulate = SEL_COLOR
			_names.append(h)
		y += 24.0
		for act in PS.KEY_ACTIONS:
			var cells: Array = [String(ACT_NAMES.get(act, act)), key_name(PS.key_for(1, String(act))), key_name(PS.key_for(2, String(act))), String(PAD_NAMES.get(act, "-"))]
			for c in range(4):
				var l := _label(_panel, Vector2(float(xs[c]), y), Vector2(180, 20), 14, HORIZONTAL_ALIGNMENT_LEFT)
				l.text = String(cells[c])
				l.modulate = ROW_COLOR
				_names.append(l)
			y += 20.0
		y += 6.0
		for line in CONTROL_EXTRA:
			var e := _label(_panel, Vector2(40, y), Vector2(PANEL_W - 80, 20), 14, HORIZONTAL_ALIGNMENT_LEFT)
			e.text = String(line)
			e.modulate = Color(0.75, 0.72, 0.85)
			_names.append(e)
			y += 18.0

	func _value(i: int) -> String:
		var key: String = String(_rows[i][0])
		match key:
			"bgm", "sfx":
				var v: int = int(_opt[key])
				return "< %s%s >  %2d" % ["■".repeat(v), "□".repeat(10 - v), v]
			"full":
				return "< 켬 >" if int(_opt["full"]) == 1 else "< 끔 >"
			"win":
				var w: String = "< %s >" % WIN_NAMES[clampi(int(_opt["win"]), 0, WIN_NAMES.size() - 1)]
				return w + ("  (전체 화면 중)" if int(_opt["full"]) == 1 else "")
			"diff":
				return "< %s >" % PS.diff_name(diff)
		if key.begins_with("k:"):
			if _waiting and _rows[_sel][0] == key:
				return "[ 새 키를 누르세요 ]"
			return key_name(PS.key_for(_key_pid, key.substr(2)))
		return ""

	static func key_name(code: int) -> String:
		if code <= 0:
			return "-"
		var logical: int = DisplayServer.keyboard_get_keycode_from_physical(code as Key)
		var s: String = OS.get_keycode_string((logical if logical != 0 else code) as Key)
		return s if s != "" else "?"

	func _refresh() -> void:
		for i in range(_rows.size()):
			var nl: Label = _names[i]
			var vl: Label = _vals[i]
			var sel: bool = i == _sel
			nl.text = ("▶ " if sel else "   ") + String(_rows[i][1])
			vl.text = _value(i)
			var c: Color = SEL_COLOR if sel else ROW_COLOR
			nl.modulate = c
			vl.modulate = c

	func _show_msg(text: String, ms: int = 2500) -> void:
		_msg.text = text
		_msg_until = Time.get_ticks_msec() + ms

	func _process(_delta: float) -> void:
		if visible and _msg.text != "" and Time.get_ticks_msec() > _msg_until:
			_msg.text = ""

	func _input(event: InputEvent) -> void:
		if not visible:
			return
		if _waiting:
			if event is InputEventKey and event.pressed and not event.echo:
				get_viewport().set_input_as_handled()
				_capture_key(event as InputEventKey)
			elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_waiting = false
				_refresh()
			return
		if Time.get_ticks_msec() - _opened_at < 150:
			if event is InputEventKey or event is InputEventJoypadButton:
				get_viewport().set_input_as_handled()
			return
		var cmd: String = _command(event)
		if cmd == "":
			if event is InputEventKey or event is InputEventJoypadButton:
				get_viewport().set_input_as_handled()   # 메뉴가 열린 동안 다른 키는 게임으로 가지 않게
			return
		get_viewport().set_input_as_handled()
		match cmd:
			"up":
				_move(-1)
			"down":
				_move(1)
			"left":
				_adjust(-1)
			"right":
				_adjust(1)
			"ok":
				_confirm()
			"back":
				_back()

	func _command(event: InputEvent) -> String:
		if event is InputEventKey:
			if not event.pressed:
				return ""
			match event.keycode:
				KEY_W, KEY_UP:
					return "up"
				KEY_S, KEY_DOWN:
					return "down"
				KEY_A, KEY_LEFT:
					return "left"
				KEY_D, KEY_RIGHT:
					return "right"
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
					return "" if event.echo else "ok"
				KEY_ESCAPE, KEY_BACKSPACE, KEY_K:
					return "" if event.echo else "back"
		elif event is InputEventJoypadButton:
			if not event.pressed:
				return ""
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					return "up"
				JOY_BUTTON_DPAD_DOWN:
					return "down"
				JOY_BUTTON_DPAD_LEFT:
					return "left"
				JOY_BUTTON_DPAD_RIGHT:
					return "right"
				JOY_BUTTON_A:
					return "ok"
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
					return "back"
		elif event is InputEventJoypadMotion:
			if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
				return ""
			var key: String = "%d:%d" % [event.device, event.axis]
			var v: float = event.axis_value
			if absf(v) < 0.35:
				_stick_latch.erase(key)
				return ""
			if absf(v) < 0.6 or _stick_latch.has(key):
				return ""
			_stick_latch[key] = true
			if event.axis == JOY_AXIS_LEFT_Y:
				return "down" if v > 0.0 else "up"
			return "right" if v > 0.0 else "left"
		return ""

	func _move(d: int) -> void:
		_sel = wrapi(_sel + d, 0, _rows.size())
		RS.sfx("ui_move")
		_refresh()

	func _adjust(d: int) -> void:
		if _page != "settings":
			return
		var key: String = String(_rows[_sel][0])
		match key:
			"bgm", "sfx":
				var v: int = clampi(int(_opt[key]) + d, 0, 10)
				if v == int(_opt[key]):
					return
				_opt[key] = v
				option_changed.emit(key, v)
			"full":
				_opt["full"] = 1 - int(_opt["full"])
				option_changed.emit("full", int(_opt["full"]))
			"win":
				_opt["win"] = wrapi(int(_opt["win"]) + d, 0, WIN_NAMES.size())
				option_changed.emit("win", int(_opt["win"]))
			"diff":
				diff = wrapi(diff + d, 0, PS.DIFFICULTIES.size())
				option_changed.emit("diff", diff)
				_show_msg(String(PS.DIFFICULTIES[diff]["desc"]), 4000)
			_:
				return
		RS.sfx("ui_move")   # 효과음 크기를 바꾸면 바뀐 크기로 들린다
		_refresh()

	func _confirm() -> void:
		var key: String = String(_rows[_sel][0])
		match _page:
			"pause":
				match key:
					"resume":
						_close()
					"controls":
						RS.sfx("ui_ok")
						_set_page("controls", 0)
					"settings":
						RS.sfx("ui_ok")
						_set_page("settings", 0)
					"title", "quit":
						RS.sfx("ui_ok")
						_confirm_what = key
						_set_page("confirm", 0)
			"settings":
				match key:
					"full", "win", "diff":
						_adjust(1)
					"keys1", "keys2":
						RS.sfx("ui_ok")
						_key_pid = 1 if key == "keys1" else 2
						_set_page("keys", 0)
					"back":
						_back()
			"keys":
				if key == "back":
					_back()
				elif key == "reset":
					for act in PS.KEY_ACTIONS:
						PS.set_key(_key_pid, String(act), int(PS.KEYS[_key_pid][act]))
					if PS.KEY_BINDS.has(_key_pid):
						PS.KEY_BINDS.erase(_key_pid)
					keys_changed.emit()
					RS.sfx("ui_ok")
					_show_msg("%dP 키를 기본값으로 되돌렸습니다." % _key_pid)
					_refresh()
				elif key.begins_with("k:"):
					RS.sfx("ui_ok")
					_waiting = true
					_show_msg("바꿀 키를 누르세요. (Esc 취소)", 60000)
					_refresh()
			"controls":
				_back()
			"confirm":
				if key == "yes":
					visible = false
					RS.sfx("ui_ok")
					pause_action.emit(_confirm_what)
				else:
					_back()

	func _back() -> void:
		RS.sfx("ui_move")
		match _page:
			"keys":
				_set_page("settings", 5 if _key_pid == 1 else 6)
			"settings":
				if _in_game:
					_set_page("pause", 2)
				else:
					_close()
			"controls":
				_set_page("pause", 1)
			"confirm":
				_set_page("pause", 3 if _confirm_what == "title" else 4)
			_:
				_close()

	# 키 설정: 새 키를 받는다
	func _capture_key(ev: InputEventKey) -> void:
		var code: int = int(ev.physical_keycode)
		if code == 0:
			code = int(ev.keycode)
		var act: String = String(_rows[_sel][0]).substr(2)
		if code == KEY_ESCAPE:
			_waiting = false
			_show_msg("취소했습니다.")
			_refresh()
			return
		if code in RESERVED:
			_show_msg("%s 키는 메뉴용이라 쓸 수 없습니다. 다른 키를 누르세요." % key_name(code), 60000)
			return
		var other: int = 2 if _key_pid == 1 else 1
		for a in PS.KEY_ACTIONS:
			if PS.key_for(other, String(a)) == code:
				_show_msg("%dP의 '%s' 키입니다. 다른 키를 누르세요." % [other, String(ACT_NAMES.get(a, a))], 60000)
				return
		var old: int = PS.key_for(_key_pid, act)
		# 같은 플레이어의 다른 동작이 쓰던 키면 서로 바꾼다
		for a in PS.KEY_ACTIONS:
			if String(a) != act and PS.key_for(_key_pid, String(a)) == code:
				PS.set_key(_key_pid, String(a), old)
				_show_msg("'%s'와 키를 서로 바꿨습니다." % String(ACT_NAMES.get(a, a)))
				break
		PS.set_key(_key_pid, act, code)
		_waiting = false
		if _msg.text.begins_with("바꿀 키") or _msg.text.ends_with("누르세요."):
			_show_msg("%s → %s" % [String(ACT_NAMES.get(act, act)), key_name(code)])
		RS.sfx("ui_ok")
		keys_changed.emit()
		_refresh()


# ---------------------------------------------------------------- 엔딩 화면 (크레딧)
# 밤하늘 위로 크레딧이 올라가고, 끝나면 THE END. 진 엔딩이면 불꽃놀이가 자주, 노멀 엔딩이면 가끔 터진다 (pixelfx)
# Enter/Space/J/패드 A 를 누르고 있으면 빨리, Esc/패드 B 는 건너뛰기. 마지막 화면에서 결정 키를 누르면 타이틀로
class EndScreen extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	const SCROLL_SPEED := 46.0   # 크레딧이 올라가는 속도 (픽셀/초)
	var _font: Font
	var _roll: Control
	var _roll_h: float = 0.0
	var _final: Control
	var _skip_hint: Label
	var _fx: Node2D
	var _phase: int = 0   # 0 = 크레딧, 1 = THE END
	var _true_end: bool = false
	var _fw_timer: float = 0.0
	var _final_at: int = 0

	func _init() -> void:
		layer = 40
		process_mode = Node.PROCESS_MODE_ALWAYS

	func build(font: Font, true_end: bool, lines: Array, sub_text: String) -> void:
		_font = font
		_true_end = true_end
		var bg := ColorRect.new()
		bg.color = Color(0.02, 0.015, 0.04)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var sky: AnimatedSprite2D = RS.fx_make("title_sky", false, 2.0)
		if sky != null:
			sky.position = Vector2(576, 648)
			sky.modulate = Color(1, 1, 1, 0.45)
			add_child(sky)
			sky.play()
		_fx = Node2D.new()
		add_child(_fx)

		_roll = Control.new()
		_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_roll.position = Vector2(0, 660)
		add_child(_roll)
		var y: float = 0.0
		for l in lines:
			var kind: String = String(l[0])
			var size: int = 22
			var col := Color(0.92, 0.9, 1.0)
			var h: float = 36.0
			match kind:
				"title":
					size = 62
					col = Color(0.86, 0.8, 1.0)
					h = 88.0
				"sub":
					size = 24
					col = Color(0.75, 0.68, 0.95)
					h = 46.0
				"h":
					size = 17
					col = Color(1.0, 0.82, 0.45)
					h = 32.0
				"gap":
					h = 44.0
			if kind != "gap":
				var lb: Label = _label(String(l[1]), size, col)
				lb.position = Vector2(0, y)
				_roll.add_child(lb)
			y += h
		_roll_h = y

		_final = Control.new()
		_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_final.visible = false
		_final.modulate = Color(1, 1, 1, 0)
		add_child(_final)
		var t: Label = _label("THE END", 72, Color(0.95, 0.9, 1.0))
		t.position = Vector2(0, 220)
		_final.add_child(t)
		var s: Label = _label(sub_text, 22, Color(1.0, 0.85, 0.55) if true_end else Color(0.8, 0.75, 1.0))
		s.position = Vector2(0, 330)
		_final.add_child(s)
		var hnt: Label = _label("Enter / Space / A : 타이틀로", 16, Color(1, 1, 1, 0.5))
		hnt.position = Vector2(0, 540)
		_final.add_child(hnt)

		_skip_hint = _label("Enter 누르고 있기: 빨리     Esc / B: 건너뛰기", 14, Color(1, 1, 1, 0.35))
		_skip_hint.position = Vector2(0, 618)
		add_child(_skip_hint)

	func _label(text: String, size: int, color: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.size = Vector2(1152, float(size) + 16.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 6)
		l.modulate = color
		return l

	func _process(delta: float) -> void:
		if _phase == 0:
			var spd: float = SCROLL_SPEED * (5.0 if _fast_held() else 1.0)
			_roll.position.y -= spd * delta
			if _roll.position.y + _roll_h < 0.0:
				_show_final()
			return
		_fw_timer -= delta
		if _fw_timer <= 0.0:
			_fw_timer = randf_range(0.5, 1.1) if _true_end else randf_range(1.6, 2.8)
			var spr: AnimatedSprite2D = RS.fx_spawn_at(_fx, "end_firework", Vector2(randf_range(170.0, 982.0), randf_range(170.0, 330.0)))
			if spr != null:
				spr.z_index = 0   # 글자 뒤에서 터지게

	func _fast_held() -> bool:
		if Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J):
			return true
		for d in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(d, JOY_BUTTON_A):
				return true
		return false

	func _show_final() -> void:
		if _phase == 1:
			return
		_phase = 1
		_final_at = Time.get_ticks_msec()
		_roll.visible = false
		_skip_hint.visible = false
		_final.visible = true
		var tw := create_tween()
		tw.tween_property(_final, "modulate:a", 1.0, 1.5)
		RS.sfx("level_up", 0.8, -4.0)

	func _input(event: InputEvent) -> void:
		var ok := false
		var skip := false
		if event is InputEventKey and event.pressed and not event.echo:
			ok = event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]
			skip = event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]
		elif event is InputEventJoypadButton and event.pressed:
			ok = event.button_index == JOY_BUTTON_A or event.button_index == JOY_BUTTON_START
			skip = event.button_index == JOY_BUTTON_B
		if not ok and not skip:
			return
		get_viewport().set_input_as_handled()
		if _phase == 0:
			if skip:
				_show_final()
			return
		if ok and Time.get_ticks_msec() - _final_at > 1500:
			RS.sfx("ui_ok")
			get_tree().paused = false
			get_tree().reload_current_scene()   # 다시 불러오면 타이틀 화면부터


# ---------------------------------------------------------------- 왕의 일기장 창 (B)
# 왼쪽: 일기장 목록 (못 찾은 장은 ??? 와 놓인 구역), 오른쪽: 고른 장을 낡은 종이 위에 펼친다
# ↑↓ / W S / 패드 십자키로 고르기, Esc / B / Enter / Space / 패드 A·B 로 닫기
class DiaryView extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")   # 효과음
	const ROW_H := 36.0
	const INK := Color(0.2, 0.13, 0.11)
	var _active: bool = false
	var _opened_at: int = 0
	var _sel: int = 0
	var _pages: Array = []
	var _found: Dictionary = {}
	var _zone_names: Array = []
	var _rooms: Dictionary = {}
	var _rows: Array = []
	var _cursor: ColorRect
	var _count: Label
	var _title: Label
	var _sub: Label
	var _body: Label
	var _paper: ColorRect

	func _init() -> void:
		layer = 33
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		var dim := ColorRect.new()
		dim.color = Color(0.0, 0.0, 0.02, 0.72)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
		# 왼쪽 목록
		var left := ColorRect.new()
		left.color = Color(0.06, 0.04, 0.1, 0.96)
		left.position = Vector2(86, 50)
		left.size = Vector2(330, 548)
		add_child(left)
		var head := _label(font, "왕의 일기장", Vector2(20, 12), 24, Color(0.85, 0.72, 1.0))
		left.add_child(head)
		_count = _label(font, "", Vector2(20, 46), 15, Color(0.75, 0.7, 0.8))
		left.add_child(_count)
		_cursor = ColorRect.new()
		_cursor.color = Color(0.55, 0.35, 0.8, 0.35)
		_cursor.size = Vector2(310, ROW_H - 4.0)
		left.add_child(_cursor)
		for i in range(12):
			var r := _label(font, "", Vector2(20, 80.0 + ROW_H * i + 4.0), 17, Color(1, 1, 1))
			left.add_child(r)
			_rows.append(r)
		# 오른쪽: 낡은 종이 (테두리 -> 종이 -> 글)
		var edge := ColorRect.new()
		edge.color = Color(0.32, 0.22, 0.14)
		edge.position = Vector2(432, 50)
		edge.size = Vector2(634, 548)
		add_child(edge)
		_paper = ColorRect.new()
		_paper.color = Color(0.88, 0.8, 0.63)
		_paper.position = Vector2(6, 6)
		_paper.size = Vector2(622, 536)
		edge.add_child(_paper)
		var band := ColorRect.new()   # 위쪽이 조금 밝은 종이 (빛이 위에서 온다)
		band.color = Color(0.95, 0.9, 0.76, 0.6)
		band.position = Vector2(0, 0)
		band.size = Vector2(622, 64)
		_paper.add_child(band)
		_title = _label(font, "", Vector2(36, 20), 26, INK)
		_paper.add_child(_title)
		_sub = _label(font, "", Vector2(38, 58), 14, Color(0.42, 0.3, 0.22))
		_paper.add_child(_sub)
		var rule := ColorRect.new()
		rule.color = Color(0.45, 0.3, 0.2, 0.6)
		rule.position = Vector2(36, 84)
		rule.size = Vector2(550, 2)
		_paper.add_child(rule)
		_body = _label(font, "", Vector2(36, 100), 19, INK)
		_body.size = Vector2(550, 380)
		_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_paper.add_child(_body)
		var seal := ColorRect.new()   # 붉은 봉랍
		seal.color = Color(0.62, 0.13, 0.17)
		seal.position = Vector2(560, 482)
		seal.size = Vector2(30, 30)
		seal.rotation = 0.785
		_paper.add_child(seal)
		var hint := _label(font, "↑↓ 고르기      Esc / B : 닫기", Vector2(500, 606), 14, Color(1, 1, 1, 0.55))
		add_child(hint)

	func _label(font: Font, text: String, pos: Vector2, size: int, col: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.position = pos
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", col)
		return l

	# pages: 일기장 목록, found: 주운 장 (번호 문자열), page: 펼칠 장 (-1 = 지난번 장)
	func open(pages: Array, found: Dictionary, page: int, zone_names: Array, rooms: Dictionary) -> void:
		_pages = pages
		_found = found
		_zone_names = zone_names
		_rooms = rooms
		if page >= 0:
			_sel = page
		_sel = clampi(_sel, 0, maxi(_pages.size() - 1, 0))
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		_refresh()
		get_tree().paused = true

	func _zone_of(i: int) -> String:
		var rid: String = String(_pages[i]["room"])
		var z: int = int(_rooms.get(rid, {}).get("zone", 1))
		if z >= 1 and z <= _zone_names.size():
			return String(_zone_names[z - 1])
		return "성"

	func _refresh() -> void:
		_count.text = "찾은 장  %d / %d" % [_found.size(), _pages.size()]
		for i in range(_rows.size()):
			var r: Label = _rows[i]
			r.visible = i < _pages.size()
			if not r.visible:
				continue
			if _found.has(str(i)):
				r.text = "%2d.  %s" % [i + 1, String(_pages[i]["title"])]
				r.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
			else:
				r.text = "%2d.  ? ? ?" % (i + 1)
				r.add_theme_color_override("font_color", Color(0.5, 0.46, 0.56))
		_cursor.position = Vector2(10, 80.0 + ROW_H * _sel)
		if _sel >= _pages.size():
			return
		if _found.has(str(_sel)):
			_title.text = String(_pages[_sel]["title"])
			_sub.text = "왕의 일기 %d번째 장" % (_sel + 1)
			_body.text = String(_pages[_sel]["text"])
			_paper.modulate = Color(1, 1, 1)
		else:
			_title.text = "? ? ?"
			_sub.text = "%d번째 장 - 아직 찾지 못함" % (_sel + 1)
			_body.text = "아직 찾지 못한 장이다.\n\n%s 어딘가에서 찢어진 종이 한 장이 희미하게 빛나고 있다." % _zone_of(_sel)
			_paper.modulate = Color(0.62, 0.58, 0.66)

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		var move := 0
		var close := false
		if event is InputEventKey and event.pressed:
			if event.keycode in [KEY_UP, KEY_W]:
				move = -1
			elif event.keycode in [KEY_DOWN, KEY_S]:
				move = 1
			elif not event.echo:
				close = event.keycode in [KEY_ESCAPE, KEY_B, KEY_BACKSPACE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_E, KEY_TAB]
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_DPAD_UP:
				move = -1
			elif event.button_index == JOY_BUTTON_DPAD_DOWN:
				move = 1
			else:
				close = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK]
		if move != 0 and _pages.size() > 0:
			_sel = (_sel + move + _pages.size()) % _pages.size()
			RS.sfx("ui_move")
			_refresh()
		if close and Time.get_ticks_msec() - _opened_at > 350:
			_active = false
			visible = false
			get_tree().paused = false
		if event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 줍는 물건 (아이템, 능력 오브, 상자, 그림자 조각)
class Pickup extends Node2D:
	signal collected(pickup, who)
	var kind: String = "item"   # item, ability, chest, shard, heart, big_heart, gold, sub, potion, maxup, mat
	var id: String = ""
	var key: String = ""
	var color: Color = Color(1, 1, 1)
	var value: int = 0          # gold: 골드 양
	var falls: bool = false     # 떨어지는 중 (바닥에 닿으면 false)
	var dropped: bool = false   # 떨어진 물건: 튀어 올랐다가 바닥에 내려앉는다 (위치 = 바닥)
	var life: float = -1.0      # 0 보다 크면 그 시간이 지나면 사라진다 (마지막 3초는 깜빡임)
	var vel: Vector2 = Vector2.ZERO
	var _t: float = 0.0
	var _fx = null              # pixelfx 하트/동전 시트
	var _near: bool = false     # sub: 플레이어가 닿아 있음 (줍기 안내 화살표)

	func _ready() -> void:
		if kind == "sub":
			add_to_group("sub_pickups")   # 서브웨폰은 닿아도 자동으로 줍지 않는다 (main 이 상호작용 키로 줍는다)
		var fx_id := ""
		var size_mul := 0.5
		match kind:
			"heart":
				fx_id = "heart"
			"big_heart":
				fx_id = "heart"   # 작은 하트와 같은 크리스탈 하트 (같은 크기, 하트 5개)
			"gold":
				fx_id = "coin"
			"potion":
				fx_id = String(PlayerScript.CONSUMABLES.get(id, {}).get("icon", ""))
			"maxup":
				fx_id = String(PlayerScript.MAX_UP.get(id, {}).get("icon", ""))
				size_mul = 0.75
			"diary":
				fx_id = "diary_page"   # pickups/diary-page (pixelfx 새 효과, 떠 있는 일기장)
				size_mul = 0.75
		if fx_id != "":
			_fx = RoomScript.fx_make(fx_id, false, size_mul)
			if _fx != null:
				if kind == "maxup":
					_fx.position = Vector2(0, 14)   # 놓인 자리(상자 위치)에서 바닥에 맞춘다
				elif kind == "diary":
					_fx.position = Vector2(0, 16)   # 칸 가운데 -> 칸 바닥
				add_child(_fx)
				_fx.play()
				_fx.frame = randi() % 20
				if kind == "gold" and value >= 30:
					_fx.self_modulate = Color(1.0, 0.85, 1.0)   # 큰 금액은 살짝 다른 빛

	func _physics_process(delta: float) -> void:
		_t += delta
		if life > 0.0:
			life -= delta
			if life <= 0.0:
				queue_free()
				return
			visible = life > 3.0 or int(life * 10.0) % 2 == 0
		if falls:
			vel.y = minf(vel.y + 1100.0 * delta, 700.0)
			var step: Vector2 = vel * delta
			var q := PhysicsRayQueryParameters2D.create(global_position, global_position + step, 1 | 8)
			var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and Vector2(hit["normal"]) == Vector2.ZERO:
				# 벽 속에서 출발했다 (hit_from_inside 없이도 혹시 모를 때): 위로 꺼냄
				global_position.y -= 8.0
				vel.x = 0.0
			elif not hit.is_empty():
				var n: Vector2 = hit["normal"]
				if n.y < -0.5 and vel.y > 0.0:
					global_position = hit["position"]
					falls = false   # 바닥에 내려앉음
					vel = Vector2.ZERO
				else:
					vel.x = -vel.x * 0.4   # 벽에 부딪히면 튕긴다
			else:
				global_position += step
				if global_position.y > 6000.0:
					queue_free()   # 구덩이로 떨어짐
					return
		if _fx == null:
			queue_redraw()
		if kind == "sub":
			_near = false
			for p in get_tree().get_nodes_in_group("players"):
				if touches(p):
					_near = true
					break
			return
		for p in get_tree().get_nodes_in_group("players"):
			if touches(p):
				collected.emit(self, p)
				queue_free()
				return

	# 플레이어 몸이 닿았나. 떨어진 물건은 위치가 바닥이라 판정을 조금 위로 올린다
	func touches(p) -> bool:
		if p.is_down:
			return false
		var c: Vector2 = global_position + (Vector2(0, -14) if dropped else Vector2.ZERO)
		var box := Rect2(c - Vector2(16, 16), Vector2(32, 32))
		return box.intersects(p.hurt_rect())

	func _draw() -> void:
		var bob := sin(_t * 4.0) * 3.0
		if dropped:
			bob = -16.0 + bob * 0.5   # 바닥 위에 떠 있게
		if kind == "sub" and _near:
			# 줍기 안내: 위에서 까딱이는 금색 화살표와 밝은 테두리
			var ay: float = bob - 34.0 + sin(_t * 8.0) * 2.0
			draw_colored_polygon(PackedVector2Array([Vector2(-6, ay - 5), Vector2(6, ay - 5), Vector2(0, ay + 3)]), Color(1.0, 0.88, 0.45))
			draw_arc(Vector2(0, bob), 22.0, 0.0, TAU, 28, Color(1.0, 0.9, 0.55, 0.8), 2.0)
		match kind:
			"heart", "big_heart":
				var k: float = 1.7 if kind == "big_heart" else 1.0
				draw_circle(Vector2(-3.5 * k, bob - 2.0 * k), 4.5 * k, Color(0.9, 0.2, 0.3))
				draw_circle(Vector2(3.5 * k, bob - 2.0 * k), 4.5 * k, Color(0.9, 0.2, 0.3))
				draw_colored_polygon(PackedVector2Array([Vector2(-8.0 * k, bob), Vector2(8.0 * k, bob), Vector2(0, bob + 9.0 * k)]), Color(0.9, 0.2, 0.3))
				draw_circle(Vector2(-4.0 * k, bob - 3.0 * k), 1.5 * k, Color(1, 0.8, 0.8))
			"gold":
				draw_circle(Vector2(0, bob), 7.0, Color(0.95, 0.75, 0.2))
				draw_circle(Vector2(0, bob), 4.5, Color(1.0, 0.88, 0.4))
			"sub":
				draw_circle(Vector2(0, bob), 20.0, Color(1.0, 0.85, 0.4, 0.2 + 0.08 * sin(_t * 5.0)))
				if not RoomScript.draw_item_icon(self, "sub_" + id, Vector2(0, bob), 2):
					_sub_icon(Vector2(0, bob))
			"ability":
				draw_circle(Vector2(0, bob), 24.0, Color(1.0, 0.85, 0.3, 0.18))
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 14), Vector2(11, bob), Vector2(0, bob + 14), Vector2(-11, bob)]),
					Color(1.0, 0.85, 0.3))
				draw_circle(Vector2(0, bob), 4.0, Color(1, 1, 1))
			"shard":
				draw_circle(Vector2(0, bob), 26.0, Color(0.7, 0.4, 1.0, 0.2))
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 16), Vector2(9, bob - 2), Vector2(5, bob + 14), Vector2(-5, bob + 14), Vector2(-9, bob - 2)]),
					Color(0.75, 0.45, 1.0))
				draw_circle(Vector2(0, bob), 3.5, Color(1, 1, 1))
			"diary":
				if _fx == null:   # 이펙트 시트가 없을 때만 도형으로 (낡은 종이와 붉은 봉랍)
					draw_circle(Vector2(0, bob - 10.0), 22.0, Color(0.6, 0.4, 0.85, 0.16))
					draw_rect(Rect2(-11, bob - 26.0, 22, 30), Color(0.92, 0.85, 0.68))
					for ln in range(5):
						draw_line(Vector2(-7, bob - 21.0 + ln * 5.0), Vector2(7 - (6 if ln == 4 else 0), bob - 21.0 + ln * 5.0), Color(0.25, 0.18, 0.16), 1.0)
					draw_circle(Vector2(-5, bob - 1.0), 3.0, Color(0.72, 0.16, 0.2))
			"potion":
				if _fx == null:   # 이펙트 시트가 없을 때만 도형으로
					draw_circle(Vector2(0, bob - 6.0), 7.0, Color(0.85, 0.2, 0.3))
					draw_rect(Rect2(-2.5, bob - 17.0, 5, 6), Color(0.8, 0.85, 0.9))
					draw_rect(Rect2(-3, bob - 20.0, 6, 3), Color(0.55, 0.38, 0.22))
			"maxup":
				if _fx == null:
					var mc: Color = Color(0.95, 0.25, 0.35) if id == "hp_up" else Color(0.6, 0.35, 1.0)
					draw_circle(Vector2(0, bob), 22.0, Color(mc.r, mc.g, mc.b, 0.18))
					draw_colored_polygon(PackedVector2Array([
						Vector2(0, bob - 12), Vector2(10, bob - 3), Vector2(0, bob + 12), Vector2(-10, bob - 3)]), mc)
					draw_circle(Vector2(-3, bob - 4), 2.5, Color(1, 1, 1))
			"mat":
				# 대장간 재료: 재료 색 빛무리 위에 도트 아이콘 (assets/items/mat_<번호>.png)
				var mc2: Color = PlayerScript.MATERIALS.get(id, {}).get("color", Color(1, 1, 1))
				draw_circle(Vector2(0, bob), 16.0, Color(mc2.r, mc2.g, mc2.b, 0.16 + 0.06 * sin(_t * 5.0)))
				if not RoomScript.draw_item_icon(self, "mat_" + id, Vector2(0, bob), 2):
					draw_colored_polygon(PackedVector2Array([Vector2(-7, bob + 5), Vector2(0, bob - 7), Vector2(7, bob + 5)]), mc2)
			"chest":
				var ct: Texture2D = RoomScript._art_tex("res://assets/sprites/hd/chest.png")   # 새 도트 상자 (PixelLab, 1배)
				if ct != null:
					# 바닥에 붙여 그림 (2026-12-27: 상자 칸 위치는 바닥 14px 위라 예전 +10이면 4px 떠 보였음) + 바닥 접지 그림자
					var fy: float = 0.0 if dropped else 14.0
					var cw: float = float(ct.get_width())
					draw_rect(Rect2(-cw * 0.5 - 2.0, fy - 2.0, cw + 4.0, 3.0), Color(0.0, 0.0, 0.0, 0.4))
					draw_texture(ct, Vector2(-cw * 0.5, fy - float(ct.get_height())))
					return
				draw_rect(Rect2(-14, -6, 28, 16), Color(0.5, 0.32, 0.18))
				draw_rect(Rect2(-14, -12, 28, 7), Color(0.38, 0.24, 0.13))
				draw_rect(Rect2(-3, -8, 6, 8), Color(0.95, 0.8, 0.3))
			_:
				if kind == "item" and RoomScript.item_icon(id) != null:
					# 떨어진 장비: 등급 색 빛무리 위에 도트 아이콘
					var rc: Color = PlayerScript.rarity_color(id)
					draw_circle(Vector2(0, bob), 20.0, Color(rc.r, rc.g, rc.b, 0.16 + 0.06 * sin(_t * 5.0)))
					RoomScript.draw_item_icon(self, id, Vector2(0, bob), 2)
					return
				draw_colored_polygon(PackedVector2Array([
					Vector2(0, bob - 9), Vector2(8, bob), Vector2(0, bob + 9), Vector2(-8, bob)]), color)
				draw_circle(Vector2(0, bob), 2.5, Color(1, 1, 1))

	# 서브웨폰 아이콘 (단검 / 도끼 / 성수 / 십자가)
	func _sub_icon(c: Vector2) -> void:
		match id:
			"dagger":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3), c + Vector2(14, 0), c + Vector2(-4, 3)]), Color(0.9, 0.92, 0.95))
				draw_line(c + Vector2(-5, -7), c + Vector2(-5, 7), Color(0.85, 0.7, 0.4), 3.0)
				draw_line(c + Vector2(-5, 0), c + Vector2(-13, 0), Color(0.5, 0.35, 0.25), 3.0)
			"axe":
				draw_line(c + Vector2(-2, 12), c + Vector2(-2, -12), Color(0.6, 0.45, 0.28), 4.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -12), c + Vector2(12, -15), c + Vector2(13, 2), c + Vector2(-1, -2)]), Color(0.8, 0.82, 0.88))
			"holy_water":
				draw_circle(c + Vector2(0, 3), 8.0, Color(0.75, 0.85, 1.0, 0.9))
				draw_circle(c + Vector2(0, 4), 5.5, Color(0.45, 0.65, 1.0))
				draw_rect(Rect2(c + Vector2(-2.5, -10), Vector2(5, 6)), Color(0.8, 0.88, 1.0))
				draw_rect(Rect2(c + Vector2(-3, -13), Vector2(6, 3)), Color(0.55, 0.38, 0.22))
			"cross":
				draw_rect(Rect2(c + Vector2(-3, -12), Vector2(6, 24)), Color(1.0, 0.85, 0.4))
				draw_rect(Rect2(c + Vector2(-12, -3), Vector2(24, 6)), Color(1.0, 0.85, 0.4))
				draw_rect(Rect2(c + Vector2(-1, -10), Vector2(2, 20)), Color(1, 1, 0.85))
			"shield":
				draw_circle(c, 12.0, Color(0.85, 0.65, 0.25))
				draw_circle(c, 10.0, Color(0.72, 0.76, 0.86))
				draw_circle(c, 3.0, Color(1.0, 0.85, 0.4))
			"tome":
				draw_rect(Rect2(c + Vector2(-10, -12), Vector2(20, 24)), Color(0.35, 0.22, 0.5))
				draw_rect(Rect2(c + Vector2(-10, -12), Vector2(3, 24)), Color(0.85, 0.7, 0.35))
				draw_colored_polygon(PackedVector2Array([c + Vector2(2, -9), c + Vector2(-3, 1), c + Vector2(2, 1), c + Vector2(-1, 9), c + Vector2(6, -2), c + Vector2(1, -2)]), Color(1.0, 0.95, 0.5))
			"stopwatch":
				draw_circle(c + Vector2(0, 2), 11.0, Color(0.85, 0.65, 0.25))
				draw_circle(c + Vector2(0, 2), 8.5, Color(0.95, 0.92, 0.82))
				draw_rect(Rect2(c + Vector2(-2, -13), Vector2(4, 4)), Color(0.85, 0.65, 0.25))
				draw_line(c + Vector2(0, 2), c + Vector2(0, -4), Color(0.2, 0.15, 0.1), 2.0)
				draw_line(c + Vector2(0, 2), c + Vector2(5, 2), Color(0.2, 0.15, 0.1), 2.0)

# ---------------------------------------------------------------- 상점 창 (사기 / 팔기)
# ←→ 사기/팔기 탭, ↑↓ 고르기, Enter/A 사기(팔기는 한 번 더 눌러 확인), Q/E 또는 LB/RB 비교할 캐릭터, Esc/B 닫기
class ShopMenu extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const RS := preload("res://scripts/room.gd")   # 효과음 (RS.sfx)
	const SCORE_CAP_BASE := 16.0      # 1구역 휴식처에서 파는 장비의 최고 점수
	const SCORE_CAP_PER_ZONE := 8.0   # 구역이 하나 깊어질 때마다 늘어나는 점수
	const SELL_RATE := 0.25           # 되팔 때 받는 값 (사는 값의 비율)
	const PRICE_CURVE := 0.25         # 값 = 20 + 점수x8 + 점수²x이 값 (2026-12-13 밸런스: 0.5 -> 0.25, 후반 장비가 너무 비쌌음)
	const ORIGIN := Vector2(126, 54)
	const PANEL_SIZE := Vector2(900, 540)
	const ROWS := 11
	const ROW_H := 34.0
	const SHOW_STATS := ["atk", "mag", "def", "mdef", "max_hp", "max_mp", "str", "con", "int", "mnd", "lck"]
	const STAT_NAMES := {"atk": "공격력", "mag": "마법력", "def": "방어력", "mdef": "마법 방어", "max_hp": "체력", "max_mp": "마나",
		"str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운"}
	signal closed

	var font: Font
	var _canvas: Control
	var _active: bool = false
	var _opened_at: int = 0
	var _main = null
	var _stock: Array = []
	var _chars: Array = []
	var _ci: int = 0
	var _levels: Dictionary = {}
	var _actives: Array = []
	var _bag: Array = []
	var _bag_max: int = 48
	var _tab: String = "buy"
	var _index: int = 0
	var _scroll: int = 0
	var _armed: int = -1
	var _msg: String = ""
	var _msg_color: Color = Color(1, 1, 1)
	var _msg_until: int = 0
	var _stick_next: int = 0

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(f: Font) -> void:
		font = f
		_canvas = InvCanvas.new()   # 그리기는 인벤토리와 같은 캔버스를 쓴다 (menu.paint 호출)
		_canvas.menu = self
		add_child(_canvas)

	# 값 (골드). 점수가 높을수록 비싸진다
	static var zone: int = 1   # 지금 상점이 있는 구역 (물약 값이 구역마다 오른다, main _open_shop)

	static func price_of(id: String) -> int:
		if id.begins_with("use:"):
			return PS.consumable_price(id.substr(4), zone)
		var s: float = PS.item_score(id)
		var p: float = 20.0 + s * 8.0 + s * s * PRICE_CURVE
		return maxi(int(round(p / 10.0)) * 10, 10)

	# 구역 한정 상품인가 (ITEMS 의 shop_zone)
	static func is_local(id: String) -> bool:
		return not id.begins_with("use:") and int(PS.ITEMS[id].get("shop_zone", 0)) > 0

	static func sell_price_of(id: String) -> int:
		return maxi(int(round(float(price_of(id)) * SELL_RATE / 5.0)) * 5, 5)

	func open(main, stock: Array, chars: Array, start_char: String, levels: Dictionary, actives: Array, bag: Array, bag_max: int) -> void:
		_main = main
		_stock = stock
		_chars = chars
		_ci = maxi(chars.find(start_char), 0)
		_levels = levels
		_actives = actives
		_bag = bag
		_bag_max = bag_max
		_tab = "buy"
		_index = 0
		_scroll = 0
		_armed = -1
		_msg = ""
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _close() -> void:
		_active = false
		visible = false
		get_tree().paused = false
		closed.emit()

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _list() -> Array:
		return _stock if _tab == "buy" else _bag

	func _char() -> String:
		return String(_chars[_ci])

	func _say(text: String, col: Color = Color(1.0, 0.95, 0.7)) -> void:
		_msg = text
		_msg_color = col
		_msg_until = Time.get_ticks_msec() + 2600

	func _gold() -> int:
		return int(_main.gold) if _main != null else 0

	# ---------- 입력
	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var dir := Vector2i.ZERO
		var ok := false
		var cancel := false
		var step := 0
		if event is InputEventKey and event.pressed:
			if event.echo and event.keycode not in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_UP, KEY_W:
					dir = Vector2i(0, -1)
				KEY_DOWN, KEY_S:
					dir = Vector2i(0, 1)
				KEY_LEFT, KEY_A:
					dir = Vector2i(-1, 0)
				KEY_RIGHT, KEY_D:
					dir = Vector2i(1, 0)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_BACKSPACE, KEY_X, KEY_TAB, KEY_I:
					cancel = true
				KEY_Q, KEY_PAGEUP:
					step = -1
				KEY_E, KEY_PAGEDOWN:
					step = 1
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					dir = Vector2i(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					dir = Vector2i(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					dir = Vector2i(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					dir = Vector2i(1, 0)
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
					cancel = true
				JOY_BUTTON_LEFT_SHOULDER:
					step = -1
				JOY_BUTTON_RIGHT_SHOULDER:
					step = 1
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 \
				and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
			if Time.get_ticks_msec() >= _stick_next:
				_stick_next = Time.get_ticks_msec() + 180
				if event.axis == JOY_AXIS_LEFT_X:
					dir = Vector2i(1 if event.axis_value > 0.0 else -1, 0)
				else:
					dir = Vector2i(0, 1 if event.axis_value > 0.0 else -1)
		else:
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
				get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if cancel:
			RS.sfx("ui_move")   # 효과음
			_close()
		elif step != 0:
			if _chars.size() > 1:
				RS.sfx("ui_move")   # 효과음
				_ci = (_ci + step + _chars.size()) % _chars.size()
				_say("비교: %s  (%s)" % [String(PS.CHARS[_char()]["name"]), String(PS.CHARS[_char()]["job"])])
		elif dir.x != 0:
			RS.sfx("ui_move")   # 효과음
			_tab = "sell" if _tab == "buy" else "buy"
			_index = 0
			_scroll = 0
			_armed = -1
		elif dir.y != 0:
			var n: int = _list().size()
			if n > 0:
				RS.sfx("ui_move")   # 효과음
				_index = (_index + dir.y + n) % n
				_armed = -1
				_fix_scroll()
		elif ok:
			if _tab == "buy":
				_buy()
			else:
				_sell()

	func _fix_scroll() -> void:
		if _index < _scroll:
			_scroll = _index
		elif _index >= _scroll + ROWS:
			_scroll = _index - ROWS + 1
		_scroll = clampi(_scroll, 0, maxi(_list().size() - ROWS, 0))

	func _buy() -> void:
		if _index >= _stock.size():
			return
		var id: String = String(_stock[_index])
		var price: int = price_of(id)
		if _gold() < price:
			RS.sfx("ui_move", 0.6)   # 효과음 (낮은 소리 = 안 됨)
			_say("골드가 부족합니다  (%d G 필요)" % price, Color(1.0, 0.5, 0.45))
			return
		if id.begins_with("use:"):
			var cid: String = id.substr(4)
			if not PS.pouch_add(cid):
				RS.sfx("ui_move", 0.6)
				_say("더 들 수 없습니다  (최대 %d개)" % int(PS.CONSUMABLES[cid]["max"]), Color(1.0, 0.5, 0.45))
				return
			_main.add_gold(-price)
			RS.sfx("pickup")   # 효과음
			_say("%s 구입  (-%d G)   가진 개수 %d" % [String(PS.CONSUMABLES[cid]["name"]), price, PS.pouch_count(cid)])
			return
		if _bag.size() >= _bag_max:
			RS.sfx("ui_move", 0.6)
			_say("가방이 가득 찼습니다. 팔기 탭에서 정리하세요", Color(1.0, 0.5, 0.45))
			return
		_main.add_gold(-price)
		_bag.append(id)
		RS.sfx("pickup")   # 효과음
		_say("%s 구입  (-%d G)   인벤토리(I)에서 장착하세요" % [String(PS.ITEMS[id]["name"]), price])

	func _sell() -> void:
		if _index >= _bag.size():
			return
		var id: String = String(_bag[_index])
		var val: int = sell_price_of(id)
		if _armed != _index:
			_armed = _index
			RS.sfx("ui_move")
			_say("한 번 더 누르면 %s 을(를) %d G에 팝니다" % [String(PS.ITEMS[id]["name"]), val], Color(1.0, 0.8, 0.4))
			return
		_armed = -1
		_bag.remove_at(_index)
		_main.add_gold(val)
		RS.sfx("chest", 1.3)   # 효과음 (동전 소리 대신 밝은 상자 소리)
		_say("%s 판매  (+%d G)" % [String(PS.ITEMS[id]["name"]), val])
		if _index >= _bag.size():
			_index = maxi(_bag.size() - 1, 0)
		_fix_scroll()

	# ---------- 그리기
	func _use_color(cid: String) -> Color:
		match cid:
			"potion":
				return Color(0.95, 0.3, 0.35)
			"hi_potion":
				return Color(1.0, 0.45, 0.85)
			"ether":
				return Color(0.4, 0.7, 1.0)
			"antidote":
				return Color(0.45, 0.85, 0.45)
			"elixir":
				return Color(1.0, 0.8, 0.3)
			"mega_potion":
				return Color(0.9, 0.2, 0.25)
			"hi_ether":
				return Color(0.6, 0.5, 1.0)
			"party_heal":
				return Color(1.0, 0.55, 0.8)
			"panacea":
				return Color(0.85, 0.95, 1.0)
			"might":
				return Color(1.0, 0.55, 0.2)
			"ironskin":
				return Color(0.6, 0.72, 0.85)
			"haste":
				return Color(0.3, 0.85, 0.9)
			"return_scroll":
				return Color(0.45, 0.7, 1.0)
		return Color(1, 1, 1)

	func _item_kind(id: String) -> String:
		var it: Dictionary = PS.ITEMS[id]
		var s: String = String(PS.SLOT_LABELS.get(String(it["slot"]), String(it["slot"])))
		if it.has("wtype"):
			s += " / " + String(PS.WTYPE_LABELS.get(String(it["wtype"]), ""))
		elif it.has("atype"):
			s += " / " + String(PS.ATYPE_LABELS.get(String(it["atype"]), ""))
		if PS.is_two_handed(id):
			s += " (양손)"
		return s

	func paint(c: Control) -> void:
		var vs: Vector2 = c.get_viewport_rect().size
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
		var panel := Rect2(ORIGIN, PANEL_SIZE)
		c.draw_rect(panel, Color(0.06, 0.04, 0.05, 0.98))
		c.draw_rect(panel, Color(0.75, 0.55, 0.3), false, 2.0)
		c.draw_string(font, ORIGIN + Vector2(24, 38), "상점  -  떠돌이 상인", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.85, 0.55))
		c.draw_string(font, ORIGIN + Vector2(0, 38), "%d G" % _gold(), HORIZONTAL_ALIGNMENT_RIGHT, PANEL_SIZE.x - 28.0, 24, Color(1.0, 0.85, 0.3))
		c.draw_circle(ORIGIN + Vector2(PANEL_SIZE.x - 40.0 - float(str(_gold()).length() + 2) * 13.0, 30), 9.0, Color(1.0, 0.8, 0.25))   # 동전 표시

		# 탭
		var tabs := [["buy", "사기"], ["sell", "팔기"]]
		for i in range(2):
			var r := Rect2(ORIGIN + Vector2(24 + i * 130, 56), Vector2(120, 34))
			var on: bool = _tab == String(tabs[i][0])
			c.draw_rect(r, Color(0.35, 0.22, 0.12) if on else Color(0.14, 0.1, 0.09))
			c.draw_rect(r, Color(1.0, 0.8, 0.45) if on else Color(0.4, 0.32, 0.25), false, 2.0)
			c.draw_string(font, r.position + Vector2(0, 24), String(tabs[i][1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18,
				Color(1, 0.95, 0.8) if on else Color(0.7, 0.65, 0.6))
		c.draw_string(font, ORIGIN + Vector2(300, 80), "◀ ▶ 탭 바꾸기", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.45))

		# 목록
		var list: Array = _list()
		var lx: float = ORIGIN.x + 24.0
		var ly: float = ORIGIN.y + 104.0
		var lw: float = 470.0
		if list.is_empty():
			var empty_text: String = "팔 물건이 없습니다 (가방이 비어 있음)" if _tab == "sell" else "지금 팔 물건이 없습니다"
			c.draw_string(font, Vector2(lx + 12, ly + 26), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.75))
		for row in range(ROWS):
			var i: int = _scroll + row
			if i >= list.size():
				break
			var id: String = String(list[i])
			var r := Rect2(Vector2(lx, ly + float(row) * ROW_H), Vector2(lw, ROW_H - 4.0))
			var sel: bool = i == _index
			c.draw_rect(r, Color(0.3, 0.2, 0.12, 0.95) if sel else Color(0.1, 0.08, 0.08, 0.9))
			if sel:
				c.draw_rect(r, Color(1.0, 0.8, 0.45), false, 2.0)
			var is_use: bool = id.begins_with("use:")
			if is_use:
				var cu: String = id.substr(4)
				if not RS.draw_item_icon(c, "use_" + cu, r.position + Vector2(14, 15), 1):
					c.draw_circle(r.position + Vector2(14, 15), 6.0, _use_color(cu))   # 물약 색 동그라미 (그림이 없을 때)
				var have: String = "  (%d/%d)" % [PS.pouch_count(cu), int(PS.CONSUMABLES[cu]["max"])]
				c.draw_string(font, r.position + Vector2(28, 21), String(PS.CONSUMABLES[cu]["name"]) + have, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, Color(0.95, 0.92, 0.85))
			else:
				if not RS.draw_item_icon(c, id, r.position + Vector2(14, 15), 1):
					c.draw_rect(Rect2(r.position + Vector2(8, 9), Vector2(12, 12)), PS.rarity_color(id))
				var usable: bool = PS.can_use(_char(), id) == ""
				var name_col: Color = Color(0.95, 0.92, 0.85) if usable else Color(0.55, 0.52, 0.5)
				var nm: String = String(PS.ITEMS[id]["name"])
				if is_local(id):
					nm = "★ " + nm   # 이 구역 한정
				c.draw_string(font, r.position + Vector2(28, 21), nm, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 16, name_col)
			var val: int = price_of(id) if _tab == "buy" else sell_price_of(id)
			var val_col: Color = Color(1.0, 0.85, 0.35)
			if _tab == "buy" and val > _gold():
				val_col = Color(0.85, 0.4, 0.35)
			c.draw_string(font, r.position + Vector2(0, 21), "%d G" % val, HORIZONTAL_ALIGNMENT_RIGHT, lw - 12.0, 16, val_col)
		if _scroll > 0:
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly - 4.0), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))
		if _scroll + ROWS < list.size():
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly + float(ROWS) * ROW_H + 10.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))

		# 오른쪽: 고른 아이템 설명과 장착 비교
		var dx: float = ORIGIN.x + 520.0
		var dy: float = ORIGIN.y + 104.0
		c.draw_rect(Rect2(Vector2(dx, dy), Vector2(356, 374)), Color(0.09, 0.07, 0.08, 0.9))
		var ch: String = _char()
		var kit: Dictionary = PS.CHARS[ch]
		var who: String = "%s (%s)" % [String(kit["name"]), String(kit["job"])]
		if _chars.size() > 1:
			who = "◀ Q   " + who + "   E ▶"
		c.draw_string(font, Vector2(dx + 14, dy + 24), "비교: " + who, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.8, 0.85, 1.0))
		if _index < list.size() and String(list[_index]).begins_with("use:"):
			# 소모품 설명
			var cu2: String = String(list[_index]).substr(4)
			var cd: Dictionary = PS.CONSUMABLES[cu2]
			RS.draw_item_icon(c, "use_" + cu2, Vector2(dx + 316, dy + 66), 3)
			c.draw_string(font, Vector2(dx + 14, dy + 54), String(cd["name"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 20, _use_color(cu2))
			c.draw_string(font, Vector2(dx + 14, dy + 76), "소모품 (파티 공용 주머니)", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.72, 0.68))
			c.draw_multiline_string(font, Vector2(dx + 14, dy + 108), String(cd["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, -1, Color(0.9, 0.9, 0.95))
			# 설명이 두 줄 이상이면 아래 줄들을 그만큼 내린다
			var more: float = font.get_multiline_string_size(String(cd["desc"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15).y - font.get_height(15)
			c.draw_string(font, Vector2(dx + 14, dy + 134 + more), "가진 개수  %d / %d" % [PS.pouch_count(cu2), int(cd["max"])], HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.8, 0.85, 1.0))
			var how: String = "쓰러질 때 저절로 쓰입니다" if cu2 == "elixir" else "R 마시기 / F 고르기  (패드 LT / L3)"
			c.draw_string(font, Vector2(dx + 14, dy + 160 + more), how, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1, 1, 1, 0.55))
		elif _index < list.size():
			var id2: String = String(list[_index])
			var it: Dictionary = PS.ITEMS[id2]
			RS.draw_item_icon(c, id2, Vector2(dx + 316, dy + 66), 3)
			c.draw_string(font, Vector2(dx + 14, dy + 54), String(it["name"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 20, PS.rarity_color(id2))
			c.draw_string(font, Vector2(dx + 14, dy + 76), _item_kind(id2), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.72, 0.68))
			if is_local(id2):
				c.draw_string(font, Vector2(dx + 14, dy + 96), "★ %d구역 휴식처에서만 파는 한정 상품" % int(PS.ITEMS[id2]["shop_zone"]), HORIZONTAL_ALIGNMENT_LEFT, 300.0, 13, Color(1.0, 0.82, 0.4))
			var why: String = PS.can_use(ch, id2)
			var gear: Dictionary = PS.gear_of(ch)
			var key: String = PS.target_key_in(gear, id2)
			var y: float = dy + (122.0 if is_local(id2) else 104.0)
			if why != "":
				c.draw_string(font, Vector2(dx + 14, y), why, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.5, 0.45))
				y += 24.0
			elif key == "":
				c.draw_string(font, Vector2(dx + 14, y), "양손 무기를 들고 있어 방패를 쓸 수 없습니다", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.5, 0.45))
				y += 24.0
			else:
				var cur: String = String(gear.get(key, ""))
				var cur_name: String = "없음" if cur == "" else String(PS.ITEMS[cur]["name"])
				c.draw_string(font, Vector2(dx + 14, y), "지금 장착: " + cur_name, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.75, 0.75, 0.8))
				y += 26.0
				var lv: int = int(_levels.get(ch, 1))
				var before: Dictionary = PS.stats_for(ch, lv, gear)
				var g2: Dictionary = gear.duplicate()
				PS.equip_in(g2, id2, key)
				var after: Dictionary = PS.stats_for(ch, lv, g2)
				var shown := 0
				var changed := 0
				for k in SHOW_STATS:
					if int(after.get(k, 0)) != int(before.get(k, 0)):
						changed += 1
				# 달라지는 능력치가 많으면 아래 설명 줄(최대 2줄)까지 칸 안에 들어오게 간격을 좁힌다
				var gap: float = minf(22.0, (dy + 374.0 - 36.0 - y) / float(maxi(changed, 1)))
				for k in SHOW_STATS:
					var ks: String = String(k)
					var a: int = int(after.get(ks, 0))
					var b: int = int(before.get(ks, 0))
					if a == b:
						continue
					var col: Color = Color(0.5, 1.0, 0.55) if a > b else Color(1.0, 0.5, 0.45)
					var line: String = "%s   %d  →  %d   (%s%d)" % [String(STAT_NAMES[ks]), b, a, "+" if a > b else "", a - b]
					c.draw_string(font, Vector2(dx + 14, y), line, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, col)
					y += gap
					shown += 1
				if shown == 0:
					c.draw_string(font, Vector2(dx + 14, y), "능력치 변화 없음", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.7, 0.7, 0.75))
					y += 22.0
			var wel: String = PS.weapon_element(id2)
			if wel != "":   # 지팡이·완드의 속성 기술
				c.draw_string(font, Vector2(dx + 14, y + 6.0), PS.element_text(wel), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, PS.ELEMENT_COLORS[wel])
				y += 18.0
			if wel == "" and it.has("ranged"):
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "원거리 공격(K)이 바뀝니다 (리젤은 지팡이 속성)", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, Color(0.8, 0.7, 1.0))
			elif it.has("status"):
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "공격 시 가끔 %s" % String(PS.STATUS_LABELS.get(String(it["status"]), "")), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(0.6, 1.0, 0.6))
			elif it.has("holy"):
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "성스러움 약점 공격", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.95, 0.7))
			elif it.has("light"):   # 등불: 어두운 방의 불빛 반경
				c.draw_string(font, Vector2(dx + 14, y + 6.0), "등불 %d단계 · 어두운 방에서 더 멀리 보임" % int(it["light"]), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 14, Color(1.0, 0.82, 0.45))

		# 가방 칸 수 / 메시지 / 조작 안내
		c.draw_string(font, ORIGIN + Vector2(24, PANEL_SIZE.y - 46.0), "가방  %d / %d" % [_bag.size(), _bag_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.75, 0.8))
		if _msg != "" and Time.get_ticks_msec() < _msg_until:
			c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 46.0), _msg, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 16, _msg_color)
		var hint: String = "↑↓ 고르기   ◀▶ 사기/팔기   Enter / A  %s   Q/E (LB/RB) 비교 캐릭터   Esc / B 닫기" % ("사기" if _tab == "buy" else "팔기(두 번)")
		c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 18.0), hint, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 14, Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- 휴식처의 떠돌이 상인 (그리기만, 충돌 없음)
# 위치(position)는 발밑 바닥. 위로 그린다
class Merchant extends Node2D:
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# 새 도트 노점 (assets/sprites/hd/merchant_stall.png, PixelLab, 1배): 두건 상인 + 등불 + 탁자 + 차양
		var st: Texture2D = RoomScript._art_tex("res://assets/sprites/hd/merchant_stall.png")
		if st != null:
			# 숨쉬기(2026-12-20): merchant_idle.png = 노점 3장(가만히 · 어깨 1px · 머리 1px 더), 0 0 1 2 2 1 순서로 5장/초
			var idle: Texture2D = RoomScript._art_tex("res://assets/sprites/hd/merchant_idle.png")
			var pos := Vector2(12.0 - float(st.get_width()) * 0.5, -float(st.get_height()))
			if idle != null and idle.get_width() >= st.get_width() * 3:
				var seq: Array = [0, 0, 1, 2, 2, 1]
				var k: int = int(seq[int(_t * 5.0) % seq.size()])
				draw_texture_rect_region(idle, Rect2(pos, Vector2(st.get_width(), st.get_height())), Rect2(k * st.get_width(), 0, st.get_width(), st.get_height()))
			else:
				draw_texture(st, pos)
			var bf: Font = ThemeDB.fallback_font
			draw_string(bf, Vector2(-48, -float(st.get_height()) - 8.0), "SHOP", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, Color(1.0, 0.82, 0.45, 0.95))
			draw_string(bf, Vector2(-48, -float(st.get_height()) - 26.0), "E : Shop", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13, Color(1, 1, 1, 0.55))
			return
		var wood := Color(0.32, 0.2, 0.12)
		var wood_hi := Color(0.45, 0.3, 0.17)
		var cloth := Color(0.42, 0.12, 0.14)
		var cloak := Color(0.16, 0.12, 0.2)
		# 노점 탁자 (오른쪽)
		draw_rect(Rect2(10, -34, 56, 6), wood_hi)
		draw_rect(Rect2(14, -28, 6, 28), wood)
		draw_rect(Rect2(56, -28, 6, 28), wood)
		draw_rect(Rect2(10, -28, 56, 10), Color(0.26, 0.17, 0.1))
		# 탁자 위 물건: 동전 더미, 물약 병, 작은 상자
		for i in range(4):
			draw_circle(Vector2(24 + i * 4, -37 - i * 2), 4.0, Color(1.0, 0.8, 0.25))
		draw_rect(Rect2(40, -46, 8, 12), Color(0.3, 0.6, 0.9, 0.85))
		draw_rect(Rect2(42, -50, 4, 4), Color(0.6, 0.45, 0.3))
		draw_rect(Rect2(52, -44, 12, 10), Color(0.5, 0.32, 0.18))
		# 천막 기둥과 차양
		draw_rect(Rect2(-36, -120, 5, 120), wood)
		draw_rect(Rect2(64, -120, 5, 120), wood)
		var sway := sin(_t * 1.5) * 1.5
		var awn := PackedVector2Array([Vector2(-44, -124), Vector2(76, -124), Vector2(72, -104 + sway), Vector2(-40, -104 + sway)])
		draw_colored_polygon(awn, cloth)
		for i in range(6):
			var x0: float = -40.0 + float(i) * 19.0
			draw_colored_polygon(PackedVector2Array([Vector2(x0, -104 + sway), Vector2(x0 + 19, -104 + sway), Vector2(x0 + 9.5, -96 + sway)]),
				cloth if i % 2 == 0 else Color(0.75, 0.6, 0.35))
		# 두건 쓴 상인 (왼쪽)
		var bob := sin(_t * 2.0) * 1.0
		draw_colored_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(6, 0), Vector2(0, -50 + bob), Vector2(-20, -50 + bob)]), cloak)
		draw_circle(Vector2(-10, -58 + bob), 13.0, cloak)
		draw_colored_polygon(PackedVector2Array([Vector2(-22, -60 + bob), Vector2(-10, -78 + bob), Vector2(2, -60 + bob)]), cloak)
		draw_circle(Vector2(-10, -56 + bob), 8.0, Color(0.05, 0.04, 0.06))
		# 빛나는 눈
		var blink: float = 0.0 if fposmod(_t, 4.0) < 0.12 else 1.0
		draw_circle(Vector2(-13, -57 + bob), 1.6 * blink, Color(1.0, 0.85, 0.4))
		draw_circle(Vector2(-7, -57 + bob), 1.6 * blink, Color(1.0, 0.85, 0.4))
		# 손에 든 등불 (흔들림)
		var lx: float = -30.0 + sin(_t * 2.2) * 2.0
		draw_line(Vector2(-22, -38 + bob), Vector2(lx, -30), Color(0.3, 0.25, 0.2), 2.0)
		draw_circle(Vector2(lx, -24), 14.0 + sin(_t * 6.0), Color(1.0, 0.7, 0.3, 0.16))
		draw_rect(Rect2(lx - 4, -30, 8, 10), Color(1.0, 0.75, 0.35))
		# 간판
		var f: Font = ThemeDB.fallback_font
		draw_string(f, Vector2(-44, -132), "SHOP", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 18, Color(1.0, 0.82, 0.45, 0.95))
		draw_string(f, Vector2(-44, -150), "E : Shop", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13, Color(1, 1, 1, 0.55))


# ================================================================ 그림자 미궁 (엔드 콘텐츠)
# 워프 석상 메뉴의 "그림자 미궁"(보스를 MAZE_UNLOCK_BOSSES 명 쓰러뜨리면 보임)에서 들어간다.
# 층마다 이미 가 본 방 하나를 골라(가끔 좌우를 뒤집어) 미궁 층으로 바꿔 쓴다: 상자·조각·오브·석상·문은 지우고,
# 능력 문(M L Z)과 숨은 벽(f b x O R Y)은 빈칸으로, 왼쪽 가장자리는 벽으로, 오른쪽 가장자리는 쇠창살 문(G)으로 막는다.
# 방 안의 적을 모두 쓰러뜨리면 창살이 걷히고 출구 앞에 핏빛 균열이 열린다 (가장자리로 걸어 나가도 아래층).
# MAZE_BOSS_EVERY 층마다 쓰러뜨린 보스 하나가 기다리는 보스 층. 층이 깊을수록 적이 세지고(구역, 체력, 정예) 보상이 커진다.
# 균열에서 E: 아래층으로 / 미궁을 나가기. 전멸해도 주운 것은 그대로이고, 도달한 층이 기록 랭킹(records.json "maze")에 남는다
const MAZE_ROOM := "maze"            # 미궁 층의 방 번호 (rooms_data 에는 없고, 층마다 _maze_data 를 새로 만든다)
const MAZE_UNLOCK_BOSSES := 3        # 이만큼 보스를 쓰러뜨리면 워프 메뉴에 미궁이 보인다
const MAZE_BOSS_EVERY := 5           # 이 층마다 보스 층
const MAZE_ZONE_STEP := 3            # 이 층마다 적이 한 구역만큼 세진다
const MAZE_HP_STEP := 0.04           # 층마다 적·보스 체력 +4%
const MAZE_ELITE_STEP := 0.04        # 층마다 E 자리가 정예로 바뀔 확률 +4%
const MAZE_ELITE_MAX := 0.45
const MAZE_STALL_TIME := 120.0       # 이 시간이 지나고 남은 적이 2마리 이하면 층을 비운 것으로 친다 (닿을 수 없는 적 대비)
const MAZE_CHEST_BASE := 0.35        # 층을 비우면 보물 상자가 나올 확률 (+ 층 x MAZE_CHEST_STEP, 최대 MAZE_CHEST_MAX). 보스 층은 반드시
const MAZE_CHEST_STEP := 0.02
const MAZE_CHEST_MAX := 0.8
const MAZE_LOOT_STEP := 5            # 이 층마다 상자 장비가 한 구역 좋아진다 (최대 8구역)
const MAZE_BOSS_XP := 0.6            # 보스 층 경험치 (처음 처치의 60%)
const MAZE_BOSS_HEAL := 0.5          # 보스 층을 깨면 최대 체력의 50% 회복 (쓰러진 동료는 일어난다)
const MAZE_STRIP := {"C": ".", "T": ".", "H": ".", "D": ".", "J": ".", "U": ".", "V": ".", "S": ".", "W": ".",
	"M": ".", "L": ".", "Z": ".", "f": ".", "b": ".", "x": ".", "O": ".", "R": ".", "Y": ".", "h": ".", "t": ".", "j": "#",
	"1": ".", "2": ".", "3": ".", "4": ".", "5": ".", "6": ".", "7": ".", "8": ".", "9": "."}
var _maze_floor: int = 0             # 지금 층 (0 = 미궁 밖)
var _maze_data: Dictionary = {}      # 지금 층의 방 데이터 (room.gd setup 에 넘긴다)
var _maze_entry: String = "l"        # 이 층에 들어서는 입구
var _maze_cleared: bool = false      # 이 층의 적을 모두 쓰러뜨렸는지
var _maze_base_zone: int = 1         # 미궁 1층 적의 구역 (들어가 본 가장 깊은 구역)
var _maze_time: float = 0.0          # 이번 도전 시간 (메뉴로 멈춘 동안은 세지 않는다)
var _maze_floor_time: float = 0.0
var _maze_return: String = ""        # 미궁을 나가면 돌아갈 방 (들어온 워프 룸)
var _maze_last: String = ""          # 바로 전 층에 쓴 방 (연달아 같은 방이 나오지 않게)
var _maze_rift_pos: Vector2 = Vector2.INF   # 아래층 균열 (서는 자리)
var _maze_menu = null
var _maze_label: Label = null


func _maze_best() -> int:
	var arr: Array = _records.get("maze", [])
	return int(arr[0].get("f", 0)) if arr.size() > 0 and arr[0] is Dictionary else 0


# 워프 메뉴 줄 (아직 열리지 않았으면 "")
func _maze_menu_label() -> String:
	if _cleared_boss_rooms().size() < MAZE_UNLOCK_BOSSES:
		return ""
	var best: int = _maze_best()
	return "◈ 그림자 미궁  (최고 %s)" % (("B%dF" % best) if best > 0 else "-")


# 미궁 층으로 쓸 수 있는 방: 들어가 본 방 가운데 양쪽 입구(l, r)와 적이 있는 보통 방 / 보스 층은 쓰러뜨린 보스방
func _maze_templates(boss: bool) -> Array:
	if boss:
		return _cleared_boss_rooms()
	var out: Array = []
	for rid in RoomsData.ROOMS.keys():
		var id: String = String(rid)
		var d: Dictionary = RoomsData.ROOMS[id]
		if not _visited.has(id) or String(d.get("kind", "")) == "hub" or String(d.get("boss", "")) != "" or bool(d.get("arena", false)):
			continue
		var m: String = "".join(PackedStringArray(d.get("map", [])))
		if m.contains("l") and m.contains("r") and (m.contains("E") or m.contains("e") or m.contains("a")):
			out.append(id)
	return out


func _maze_zone() -> int:
	return _maze_base_zone + int(float(_maze_floor - 1) / float(MAZE_ZONE_STEP))


func _maze_start() -> void:
	if _transitioning or _maze_templates(false).is_empty():
		return
	var deepest := 1
	for rid in _visited.keys():
		var d: Dictionary = RoomsData.ROOMS.get(String(rid), {})
		if not d.is_empty() and String(d.get("kind", "")) != "hub":
			deepest = maxi(deepest, int(d.get("zone", 1)))
	_maze_base_zone = deepest
	_maze_return = current_room_id
	_maze_floor = 1
	_maze_time = 0.0
	_maze_last = ""
	_maze_make_floor()
	RoomScript.sfx("warp")
	_go(MAZE_ROOM, _maze_entry)


# 이번 층의 방 데이터를 만든다
func _maze_make_floor() -> void:
	var bosses: Array = _maze_templates(true)
	var boss_floor: bool = _maze_floor % MAZE_BOSS_EVERY == 0 and bosses.size() > 0
	var pool: Array = bosses if boss_floor else _maze_templates(false)
	if pool.size() > 1:
		pool.erase(_maze_last)
	var tid: String = String(pool[randi() % pool.size()])
	_maze_last = tid
	var src: Dictionary = RoomsData.ROOMS[tid]
	var lines: Array = src["map"]
	var joined: String = "".join(PackedStringArray(lines))
	# 움직이는 발판(m k)은 방향이 정해져 있어서 뒤집지 않는다. 보스방도 그대로
	var mirror: bool = not boss_floor and not joined.contains("m") and not joined.contains("k") and randf() < 0.5
	var elite_rate: float = minf(MAZE_ELITE_STEP * float(_maze_floor - 1), MAZE_ELITE_MAX)
	var rows: Array = []
	for line in lines:
		var s: String = String(line)
		if mirror:
			var rev := ""
			for i in range(s.length() - 1, -1, -1):
				rev += s[i]
			s = rev
		var out := ""
		for i in range(s.length()):
			var ch: String = s[i]
			if MAZE_STRIP.has(ch):
				ch = String(MAZE_STRIP[ch])
			elif mirror and ch == "l":
				ch = "r"
			elif mirror and ch == "r":
				ch = "l"
			elif mirror and ch == "/":
				ch = "\\"   # 뒤집은 방은 계단 방향도 바꾼다
			elif mirror and ch == "\\":
				ch = "/"
			elif ch == "E" and randf() < elite_rate:
				ch = "e"
			elif not boss_floor and (ch == "g" or ch == "G"):
				ch = "."
			out += ch
		rows.append(out)
	if not boss_floor:
		# 왼쪽 가장자리는 벽, 오른쪽 가장자리는 층을 비우면 걷히는 쇠창살 문
		for r in range(rows.size()):
			var row: String = rows[r]
			var last: int = row.length() - 1
			if row[0] != "#" and row[0] != "l" and row[0] != "r":
				row = "#" + row.substr(1)
			if row[last] != "#" and row[last] != "l" and row[last] != "r":
				row = row.substr(0, last) + "G"
			rows[r] = row
	var d: Dictionary = src.duplicate(true)
	d["name"] = "Shadow Labyrinth  B%dF" % _maze_floor
	d["map"] = rows
	d["kind"] = ""
	d["exits"] = {}
	d["doors"] = {}
	d["chests"] = []
	d["secrets"] = []
	d["hints"] = []
	d["intro"] = []
	d["outro"] = []
	d["unlock"] = ""
	d.erase("arena")
	d.erase("haven")
	if not boss_floor:
		d["boss"] = ""
	_maze_data = d
	if boss_floor:
		_maze_entry = "l" if Dictionary(src.get("exits", {})).has("left") else "r"
	else:
		_maze_entry = "l"


# 방을 불러온 뒤 (main _load_room 끝)
func _maze_on_load(id: String) -> void:
	if id != MAZE_ROOM:
		if _maze_floor > 0:
			_maze_floor = 0   # 미궁 밖으로 (불러오기 등): 조용히 끝낸다
		if _maze_label != null:
			_maze_label.visible = false
		return
	_maze_cleared = false
	_maze_floor_time = 0.0
	_maze_rift_pos = Vector2.INF
	var at: Vector2 = room.get_entry(_maze_entry)
	RoomScript.fx_spawn_at(room, "maze_descend", at + Vector2(0, 28), false, 1.0)   # 발밑 핏빛 균열 (pixelfx spawn-portal)
	if room.boss_id != "":
		_show_message("그림자 미궁 B%dF  -  보스 층" % _maze_floor)
	else:
		_show_message("그림자 미궁 B%dF  -  적을 모두 쓰러뜨리면 아래층 균열이 열린다" % _maze_floor)
	if _maze_floor >= 10:
		_ach_unlock("MAZE_10")
	if _maze_floor >= 30:
		_ach_unlock("MAZE_30")
	_maze_hud()


# 적·보스가 방에 들어가기 전에 미궁 층만큼 세게 만든다 (미궁 밖에서는 아무 것도 안 함)
func _maze_buff(n) -> void:
	if current_room_id != MAZE_ROOM or _maze_floor <= 0:
		return
	n.zone = _ng_zone(_maze_zone())
	n.hp_scale *= 1.0 + MAZE_HP_STEP * float(_maze_floor - 1)


func _maze_foes() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			n += 1
	return n


# 매 프레임 (미궁 층에서만). 아래층으로 넘어가면 true
func _maze_tick(alive: Array, delta: float) -> bool:
	_maze_time += delta
	_maze_floor_time += delta
	var left: int = _maze_foes()
	if not _maze_cleared and room.boss_id == "":
		if left == 0:
			_maze_clear_floor()
		elif _maze_floor_time > MAZE_STALL_TIME and left <= 2:
			_maze_clear_floor()
			_show_message("남은 적이 그림자 속으로 흩어졌다  -  아래층 균열이 열렸다")
	_maze_hud(left)
	for p in alive:
		var px: float = p.global_position.x
		if px < 6.0 or px > room.width_px - 6.0:
			if _maze_cleared:
				_maze_descend()
				return true
			# 아직 층을 비우지 않았다: 가장자리 밖으로 못 나간다
			p.global_position.x = clampf(px, 8.0, room.width_px - 8.0)
			p.velocity.x = 0.0
	return false


func _maze_hud(left: int = -1) -> void:
	if _maze_label == null:
		if _hud_layer == null:
			return
		_maze_label = Label.new()
		_maze_label.position = Vector2(326, 122)
		_maze_label.size = Vector2(500, 32)
		_maze_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_maze_label.add_theme_font_size_override("font_size", 22)
		_maze_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		_maze_label.add_theme_constant_override("outline_size", 6)
		_maze_label.modulate = Color(1.0, 0.55, 0.55)
		_hud_layer.add_child(_maze_label)
	_maze_label.visible = true
	var txt: String = "그림자 미궁  B%dF     %s" % [_maze_floor, _fmt_clock(_maze_time)]
	if _maze_cleared:
		txt += "     균열이 열렸다"
	elif left >= 0 and room != null and room.boss_id == "":
		txt += "     남은 적 %d" % left
	_maze_label.text = txt


# 층을 비웠다: 창살이 걷히고, 보상이 떨어지고, 출구 앞에 아래층 균열이 열린다
func _maze_clear_floor() -> void:
	_maze_cleared = true
	room.set_gate("left", false)
	room.set_gate("right", false)
	var boss_floor: bool = room.boss_id != ""
	var stand: Vector2 = room.get_entry(_maze_entry if boss_floor else "r")
	_maze_rift_pos = stand
	var rift: AnimatedSprite2D = RoomScript.fx_make("maze_rift")   # 핏빛 균열 (pixelfx arcane/portal, 계속 돈다)
	if rift != null:
		rift.position = stand + Vector2(0, 28)
		rift.z_index = -1
		room.add_child(rift)
		rift.play()
	_screen_fx("maze_clear", Vector2(576, 178))   # "FLOOR CLEAR" 리본 (pixelfx ui/quest-complete)
	RoomScript.sfx("level_up", 0.8)
	var inward: float = -1.0 if stand.x > room.width_px * 0.5 else 1.0
	_maze_reward(stand + Vector2(inward * 56.0, -24.0), boss_floor)


func _maze_reward(at: Vector2, boss: bool) -> void:
	var f: int = _maze_floor
	for i in range(2 + mini(int(f / 3.0), 6)):
		_spawn_drop("gold", at, _gold_amount(5, 10) + f * 2)
	if randf() < 0.5:
		_spawn_drop("heart", at)
	if randf() < 0.3:
		_spawn_drop("potion", at, 0, _roll_potion())
	if boss:
		_spawn_drop("big_heart", at)
		_drop_boss_mats(at)
	if boss or randf() < minf(MAZE_CHEST_BASE + MAZE_CHEST_STEP * float(f), MAZE_CHEST_MAX):
		var chars: Array = []
		for p in _actives():
			chars.append(p.char_id)
		var lz: int = mini(_maze_base_zone + int(float(f) / float(MAZE_LOOT_STEP)) + NG_LOOT_SHIFT * _ng_level(), 8)
		var pk := Pickup.new()   # 보물 상자: 위에서 떨어져 바닥에 내려앉는다
		pk.kind = "chest"
		pk.id = PlayerScript.roll_drop(chars, lz)
		pk.key = ""
		pk.falls = true
		pk.vel = Vector2(0.0, -200.0)
		pk.position = at
		pk.collected.connect(_on_pickup_collected)
		room.add_child(pk)


# 보스 층의 보스를 쓰러뜨렸다: 경험치·회복·보상, 능력·엔딩·보스방 기록은 없다
func _maze_boss_defeated(pos: Vector2) -> void:
	var cfg: Dictionary = BossScript.BOSSES[room.boss_id]
	_boss_root.visible = false
	RoomScript.bgm(RoomScript.bgm_for_room(_maze_data), 3.0)
	for p in _actives():
		p.gain_xp(int(float(cfg["xp"]) * MAZE_BOSS_XP))
		if p.is_down:
			p.revive_at(pos, MAZE_BOSS_HEAL)
		else:
			p.heal(int(float(p.max_hp) * MAZE_BOSS_HEAL))
	_show_message("%s 처치!  아래층 균열이 열렸다" % String(cfg["name"]))
	_maze_clear_floor()


func _maze_rift_near(p) -> bool:
	if current_room_id != MAZE_ROOM or _maze_rift_pos == Vector2.INF:
		return false
	return absf(p.global_position.x - _maze_rift_pos.x) < 40.0 and absf(p.global_position.y - _maze_rift_pos.y) < 60.0


func _maze_open_menu() -> void:
	if _maze_menu == null:
		_maze_menu = WarpMenu.new()   # 워프 메뉴와 같은 모양
		add_child(_maze_menu)
		_maze_menu.build(_font)
		_maze_menu.set_title("그림자 미궁 B%dF  -  어디로 갈까요?" % _maze_floor, 600.0)
		_maze_menu.chosen.connect(_on_maze_chosen)
	_maze_menu.set_title("그림자 미궁 B%dF  -  어디로 갈까요?" % _maze_floor, 600.0)
	var entries: Array = [
		{"id": "@down", "label": "▼ 아래층으로  (B%dF%s)" % [_maze_floor + 1, "  보스 층" if (_maze_floor + 1) % MAZE_BOSS_EVERY == 0 else ""]},
		{"id": "@home", "label": "▲ 미궁을 나가기  (기록 B%dF)" % _maze_floor},
	]
	_prompt_label.visible = false
	_maze_menu.open(entries, "")


func _on_maze_chosen(id: String) -> void:
	_warp_block_until = Time.get_ticks_msec() + 500
	if _transitioning or current_room_id != MAZE_ROOM:
		return
	if id == "@down":
		_maze_descend()
	elif id == "@home":
		_maze_leave()


func _maze_descend() -> void:
	if _transitioning:
		return
	_maze_floor += 1
	_maze_make_floor()
	RoomScript.sfx("warp")
	_go(MAZE_ROOM, _maze_entry)


# 도전을 끝내고 기록을 남긴다. 처치 메시지에 쓸 말을 돌려준다
var _maze_last_rank: int = 0
func _maze_end() -> String:
	var reached: int = _maze_floor
	var old_best: int = _maze_best()
	_maze_last_rank = _rank_add("maze", {"t": _maze_time, "f": reached})
	_maze_floor = 0
	if _maze_label != null:
		_maze_label.visible = false
	var msg: String = "그림자 미궁 B%dF 까지   %s" % [reached, _fmt_clock(_maze_time)]
	if reached > old_best:
		msg += "   최고 기록!"
	if _maze_last_rank > 0:
		msg += "   랭킹 %d위" % _maze_last_rank
	return msg


func _maze_leave() -> void:
	var reached: int = _maze_floor
	var t: float = _maze_time
	var msg: String = _maze_end()
	var rank: int = _maze_last_rank
	var back: String = _maze_return
	if not RoomsData.ROOMS.has(back):
		back = _save_room_id
	RoomScript.sfx("warp")
	await _go(back, "P")
	_write_save_file()   # 미궁에서 얻은 것을 바로 남긴다 (세이브 지점은 그대로)
	_show_message(msg)
	_record_board.open(_records, "maze", rank, [], "이번 기록  B%dF   %s" % [reached, _fmt_clock(t)] + (("   랭킹 %d위!" % rank) if rank > 0 else "   (랭킹 밖)"))


# ================================================================ 생존자 · 은신처 · 의뢰 · 보스 등장 대사
# 성 곳곳에 숨어 있는 생존자에게 말을 걸면(E) 생존자의 은신처(rooms_data "haven", 성 입구 휴식처 오른쪽 문)로 모인다.
# 은신처에서는 생존자마다 이야기 / 거래(상점 창 재사용) / 의뢰를 고를 수 있다.
# 세이브 키: "rescued"(구한 생존자), "quests"(의뢰 상태 active/done), "quest_prog"(처치 수)
const HAVEN_ROOM := "haven"
const SURVIVOR_COUNT := 5   # 마르타를 뺀, 성 곳곳에서 구할 수 있는 생존자 수

# room / cell: 처음 만나는 곳 (칸 좌표, 발밑이 바닥인 칸). haven: 은신처에서 서는 칸. 마르타는 처음부터 은신처에 있다
# shop: 거래 목록 종류 (_npc_stock). quest: QUESTS 번호
const NPCS := {
	"marta": {"name": "수녀 마르타", "room": "haven", "cell": [13, 18], "haven": [13, 18], "shop": "marta", "quest": "q_rescue",
		"color": Color(0.85, 0.85, 0.95),
		"greet": "빛이 당신을 지켜 주기를. 무엇이 필요하세요?",
		"talks": [
			[["수녀 마르타", "그림자 왕이 왕관을 쓴 밤, 성의 종이 거꾸로 울렸어요. 그때부터 죽은 자들이 잠들지 못하게 되었죠."]],
			[["수녀 마르타", "물약은 제가 예배당 우물물로 달인 거예요. 값은… 초를 살 돈만 받을게요."]],
			[["수녀 마르타", "그림자 조각을 다섯 모두 모으면 왕의 진짜 모습이 드러난다는 이야기가 있어요. 옛 기록이 틀리지 않았다면요."]],
		]},
	"godwin": {"name": "대장장이 고드윈", "room": "hall1", "cell": [22, 18], "haven": [18, 18], "shop": "godwin", "quest": "q_forge", "forge": true,
		"color": Color(1.0, 0.7, 0.45),
		"rescue": [
			["대장장이 고드윈", "으윽… 사람이냐? 해골이 아니고? 하하… 연회장 식탁 밑에서 사흘을 버텼다."],
			["아르덴", "성 입구 휴식처 아래에 생존자들이 모이는 은신처가 있습니다. 그리로 가세요."],
			["대장장이 고드윈", "은신처라… 좋다. 망치만 있으면 거기서도 칼은 두드릴 수 있지. 나중에 들르게!"],
		],
		"greet": "어서 와라. 쇠는 거짓말을 안 하지. 뭐가 필요해?",
		"talks": [
			[["대장장이 고드윈", "성문 기사단의 검은 내가 벼린 거다. 그 녀석들이 그림자에 먹혀 날 쫓아올 줄은 몰랐지만."]],
			[["대장장이 고드윈", "도끼는 무겁게, 단검은 가볍게. 대검은… 휘두르는 놈 팔이 버텨 주면 그만이다."]],
			[["대장장이 고드윈", "괴물한테서 쇳조각이며 뼛조각, 용비늘 같은 걸 모아 와. 골드랑 같이 주면 칼을 +5까지 벼려 주지."],
				["대장장이 고드윈", "롱소드에 강철을 먹이면 더 좋은 검이 되는 법. 바탕 장비와 재료만 있으면 뭐든 두드려 주마."]],
		]},
	"finn": {"name": "소년 핀", "room": "cata1", "cell": [20, 18], "haven": [23, 18], "shop": "", "quest": "q_locket",
		"color": Color(0.75, 1.0, 0.6),
		"rescue": [
			["소년 핀", "오, 오지 마! …아, 사람이구나. 엄마를 찾으러 들어왔다가 길을 잃었어요."],
			["아르덴", "여기는 위험해. 성 입구 휴식처 아래 은신처로 가 있으렴. 마르타 수녀님이 계셔."],
			["소년 핀", "…알았어요. 그런데 엄마가 준 목걸이를 묘지 어딘가에 떨어뜨렸어요."],
		],
		"greet": "형, 누나! 또 왔네요!",
		"talks": [
			[["소년 핀", "마르타 수녀님이 그러는데, 울면 그림자가 더 좋아한대요. 그래서 안 울어요."]],
			[["소년 핀", "고드윈 아저씨가 나무칼을 깎아 줬어요. 나도 크면 기사가 될 거예요."]],
		]},
	"nina": {"name": "견습 마법사 니나", "room": "lib1", "cell": [24, 5], "haven": [28, 18], "shop": "nina", "quest": "q_tome",
		"color": Color(0.6, 0.75, 1.0),
		"rescue": [
			["견습 마법사 니나", "책장 위라면 안전할 줄 알았는데… 책들이 날아다니며 물어뜯을 줄은 몰랐어요."],
			["리젤", "마탑 견습생이구나. 성 입구 휴식처 아래에 은신처가 있어. 거기서 기다려."],
			["견습 마법사 니나", "고마워요! 들고 나온 반지와 지팡이가 좀 있어요. 은신처에서 바꿔 드릴게요."],
		],
		"greet": "마법 도구가 필요하세요? 아니면 마력 이야기?",
		"talks": [
			[["견습 마법사 니나", "대서고의 사서는 원래 친절한 학자였어요. 금서를 너무 오래 읽은 게 탈이었죠."]],
			[["견습 마법사 니나", "마나의 결정은 마력이 굳은 덩어리예요. 깨뜨려 마시면 몸 안의 그릇이 커져요."]],
		]},
	"leo": {"name": "사냥꾼 레오", "room": "pris1", "cell": [8, 18], "haven": [33, 18], "shop": "leo", "quest": "q_warden",
		"color": Color(0.85, 0.8, 0.6),
		"rescue": [
			["사냥꾼 레오", "쉿. 간수 놈들이 순찰 도는 시간이야. …너희, 그림자 쪽 사람은 아니군."],
			["이안", "감옥에서 빠져나온 거야? 성 입구 휴식처 아래 은신처로 가. 거기라면 안전해."],
			["사냥꾼 레오", "빚을 졌군. 은신처에서 보자. 쓸 만한 단검과 가죽옷 몇 벌은 챙겨 두지."],
		],
		"greet": "사냥꾼은 빚을 잊지 않아. 뭘 줄까?",
		"talks": [
			[["사냥꾼 레오", "나는 왕의 사슴을 쏜 죄로 갇혔지. 그 사슴이 그림자였다는 건 아무도 믿지 않았어."]],
			[["사냥꾼 레오", "독 묻은 단검은 오래 싸울수록 빛이 난다. 한 번 긋고, 물러서고, 또 긋고."]],
		]},
	"haro": {"name": "병사 하로", "room": "bar1", "cell": [36, 18], "haven": [38, 18], "shop": "haro", "quest": "q_commander",
		"color": Color(0.8, 0.85, 0.95),
		"rescue": [
			["병사 하로", "흑기사단이 병영을 접수했을 때, 나만 무기고에 숨어 있었다… 부끄러운 일이지."],
			["아르덴", "살아남은 게 부끄러운 일은 아닙니다. 성 입구 휴식처 아래 은신처로 가세요."],
			["병사 하로", "…그렇게 하지. 무기고에서 챙긴 갑옷이 있다. 은신처에서 나눠 주겠네."],
		],
		"greet": "병사의 예를 표하지. 갑옷이 필요한가?",
		"talks": [
			[["병사 하로", "단장님은 누구보다 충직한 기사였다. 그림자는 가장 곧은 칼부터 휘게 만들지."]],
			[["병사 하로", "방패병은 정면에서 치지 마라. 뒤로 돌아가거나, 방패가 튕겨 나갈 때까지 두드려."]],
		]},
}

# type: rescue(생존자 need 명), kill(구역 zone 의 적 need 마리, zone 0 = 어디서든), fetch(room 의 cell 에 나타나는 물건 item), boss(방 room 의 보스)
# reward: gold, item(가방), use(물약 주머니), maxup(생명/마나의 결정), hearts
const QUESTS := {
	"q_rescue": {"giver": "marta", "title": "흩어진 생존자들", "type": "rescue", "need": 5,
		"offer": [["수녀 마르타", "성 곳곳에 아직 다섯 명쯤 숨어 있을 거예요. 모두 이곳으로 데려와 주시겠어요?"]],
		"remind": "아직 돌아오지 못한 사람들이 있어요.",
		"thanks": [["수녀 마르타", "모두 무사히 모였어요… 정말 고마워요. 예배당에 숨겨 둔 성물을 드릴게요."]],
		"after": "당신들 덕분에 이 지하가 다시 사람 사는 곳이 되었어요.",
		"reward": {"gold": 500, "use": ["elixir"], "maxup": "hp_up"}},
	"q_forge": {"giver": "godwin", "title": "대장간의 불씨", "type": "kill", "zone": 0, "need": 25,
		"offer": [["대장장이 고드윈", "칼을 두드리려면 숯과 쇳물이 필요해. 성의 괴물들은 묘하게 쇳조각을 품고 다니지."],
			["대장장이 고드윈", "아무 데서나 괴물 스물다섯 마리를 쓰러뜨리고 오게. 그만큼이면 좋은 검 한 자루가 나온다."]],
		"remind": "아직 쇳조각이 모자라. 더 사냥해 와.",
		"thanks": [["대장장이 고드윈", "됐다! 이 쇳조각들로 벼린 은빛 검이다. 그림자도 이건 무서워할걸."]],
		"after": "검이 무뎌지면 언제든 와라. …아, 갈아 주는 건 공짜 아니다.",
		"reward": {"gold": 200, "item": "silver_sword"}},
	"q_locket": {"giver": "finn", "title": "어머니의 목걸이", "type": "fetch", "item": "locket", "item_name": "어머니의 목걸이",
		"room": "cata2", "cell": [39, 15],
		"offer": [["소년 핀", "엄마 목걸이… 지하 묘지 깊은 곳, 늪이 있는 방에서 떨어뜨린 것 같아요. 찾아 주세요!"]],
		"remind": "목걸이는 늪이 있는 묘지 방에 있을 거예요…",
		"thanks": [["소년 핀", "이거예요! 엄마 목걸이…! 고마워요. 이건 묘지에서 주운 반짝이는 돌인데, 가지세요."]],
		"after": "목걸이를 차고 있으면 엄마가 옆에 있는 것 같아요.",
		"reward": {"gold": 100, "maxup": "hp_up"}},
	"q_tome": {"giver": "nina", "title": "날뛰는 책들", "type": "kill", "zone": 5, "need": 15,
		"offer": [["견습 마법사 니나", "대서고의 마물들이 금서의 마력을 먹고 점점 세지고 있어요."],
			["견습 마법사 니나", "대서고(5구역)에서 마물을 열다섯 마리만 쓰러뜨려 주세요. 흩어진 마력을 모아 결정을 만들어 드릴게요."]],
		"remind": "대서고의 마력이 아직 진해요.",
		"thanks": [["견습 마법사 니나", "마력이 잔잔해졌어요! 약속한 마나의 결정과, 제가 아끼던 룬 완드예요."]],
		"after": "언젠가 저도 리젤 언니처럼 마탑의 대마법사가 될 거예요.",
		"reward": {"maxup": "mp_up", "item": "rune_wand"}},
	"q_warden": {"giver": "leo", "title": "간수장의 열쇠", "type": "boss", "room": "boss6",
		"offer": [["사냥꾼 레오", "감옥 깊은 곳의 간수장… 그놈이 살아 있는 한 감옥의 사람들은 영영 못 나와."],
			["사냥꾼 레오", "놈을 쓰러뜨려 줘. 내 최고의 단검을 걸지."]],
		"remind": "간수장은 감옥 끝 방에 있다. 쇠사슬을 조심해.",
		"thanks": [["사냥꾼 레오", "해냈군! 약속대로 그림자 단검이다. 독이 마르지 않는 날이지."]],
		"after": "언젠가 숲으로 돌아가 다시 사슴을 쫓고 싶군. 진짜 사슴을.",
		"reward": {"gold": 400, "item": "shadow_dagger"}},
	"q_commander": {"giver": "haro", "title": "기사단의 명예", "type": "boss", "room": "barboss",
		"offer": [["병사 하로", "버려진 병영 맨 끝에 흑기사단 단장님이 계신다. 그림자에 먹힌 채로."],
			["병사 하로", "그분을 쉬게 해 드리게. 내 손으로는… 못 하겠네."]],
		"remind": "단장님은 병영 가장 안쪽 방에 계신다.",
		"thanks": [["병사 하로", "…그분도 이제 쉬시겠군. 고맙네. 기사단 무기고에서 가장 튼튼한 방패를 주지."]],
		"after": "언젠가 기사단을 다시 세울 걸세. 자네들 이름은 맨 앞에 적어 두지.",
		"reward": {"gold": 500, "item": "tower_shield"}},
}

# 보스가 깨어날 때 하는 말 (세이브마다 한 번). 지하 수로·병영 보스는 방 intro 대화가 대신한다
const BOSS_TAUNTS := {
	"knight": [["성문 수호 기사", "멈춰라. 이 문 너머는 왕의 땅… 산 자는 지나갈 수 없다."],
		["아르덴", "그 왕이 성을 그림자에 팔아넘겼다. 비켜라."]],
	"captain": [["진홍의 그림자 대장", "흐흐… 성문 녀석을 넘어왔다고? 그럼 이번엔 그림자가 얼마나 빠른지 보여 주지."]],
	"gravekeeper": [["망자의 묘지기", "쉿… 무덤들이 잠들어 있다. 너희도 곧 이 흙 아래 눕게 될 테니 조용히 해라."]],
	"clockwarden": [["시계탑 파수꾼", "째깍. 째깍. 침입자 확인. 남은 시간… 영(零)."]],
	"librarian": [["대서고의 사서", "책을 함부로 펼치는 자에게는 벌이 따르지. 너희 이야기의 마지막 장은 내가 쓰겠다."]],
	"warden": [["감옥의 간수장", "새 죄수들이군. 쇠사슬이 마침 남아돈다. 평생 묶여 지내라!"]],
	"wyrm": [["그림자 비룡", "…작은 것들이 성벽 끝까지 기어 올라왔구나. 왕께 바칠 마지막 제물로 삼아 주마."]],
	"tempest": [["폭풍의 여왕", "비룡도 왕도 내 하늘을 다스리지 못했다. 이 둥지에선 바람이 곧 법이다!"]],
	"undertaker": [["금서의 묘지기", "읽어서는 안 될 책은 묻어야 한다. 그 책을 읽은 자도 함께."]],
	"chaos": [["혼돈의 목소리", "들리느냐, 이 우물 밑바닥의 메아리가. 너희가 쓰러뜨린 자들도 모두 내 목소리로 노래한다!"]],
	"king": [["그림자 왕", "잘 왔다, 기사여. 내 성, 내 백성, 내 그림자… 모두 네 발자국을 지켜보았다."],
		["그림자 왕", "이 왕좌에 앉아 본 자만이 안다. 빛보다 어둠이 얼마나 정직한지."],
		["아르덴", "그 왕관을 벗겨 드리지. 성을 돌려받으러 왔다."]],
}

var _rescued: Dictionary = {}      # 구한 생존자 (번호: true)
var _quests: Dictionary = {}       # 의뢰 번호 -> "active" / "done"
var _quest_prog: Dictionary = {}   # 처치 의뢰 진행 수
var _npc_nodes: Array = []         # 지금 방의 생존자 그림
var _npc_menu = null
var _npc_busy: bool = false        # 대화/메뉴 중이면 다시 말 걸지 않는다
var _npc_talk_idx: Dictionary = {} # 이야기를 고를 때마다 다음 이야기로


func _make_npc_menu() -> void:
	_npc_menu = NpcMenu.new()
	add_child(_npc_menu)
	_npc_menu.build(_font)
	_forge_menu = ForgeMenu.new()   # 대장장이 고드윈의 강화·제작 창
	add_child(_forge_menu)
	_forge_menu.build(_font)
	for k in NPCS.keys():
		_dialogue.speaker_colors[String(NPCS[k]["name"])] = NPCS[k]["color"]


# 은신처의 상인 노점은 두지 않는다 (생존자들이 거래를 맡는다)
func _is_haven(id: String) -> bool:
	return RoomsData.ROOMS.has(id) and bool(RoomsData.ROOMS[id].get("haven", false))


# 방에 들어올 때: 아직 못 구한 생존자는 처음 만난 곳에 웅크리고 있고, 구한 생존자는 은신처에 선다
func _place_npcs() -> void:
	_npc_nodes.clear()
	if room == null:
		return
	for k in NPCS.keys():
		var nid: String = String(k)
		var d: Dictionary = NPCS[nid]
		var cell: Array = []
		var rescued: bool = nid == "marta" or _rescued.has(nid)
		if current_room_id == HAVEN_ROOM and rescued:
			cell = d["haven"]
		elif current_room_id == String(d["room"]) and not rescued:
			cell = d["cell"]
		if cell.is_empty():
			continue
		var n := Npc.new()
		n.npc_id = nid
		n.display = String(d["name"])
		n.name_color = d["color"]
		n.font = _font
		n.cower = not rescued
		n.position = Vector2(float(cell[0]) * RoomScript.TILE + RoomScript.TILE / 2.0, float(int(cell[1]) + 1) * RoomScript.TILE)
		n.face_left = n.position.x > room.width_px * 0.5
		room.add_child(n)
		_npc_nodes.append(n)
	_refresh_npc_marks()
	# 의뢰 물건 (받은 의뢰의 물건이 이 방에 있으면)
	for qk in QUESTS.keys():
		var q: Dictionary = QUESTS[qk]
		if String(q["type"]) != "fetch" or String(_quests.get(qk, "")) != "active" or String(q["room"]) != current_room_id:
			continue
		var key: String = "quest:" + String(q["item"])
		if _collected.has(key):
			continue
		var pk := Pickup.new()
		pk.kind = "quest"
		pk.id = String(q["item"])
		pk.key = key
		pk.color = Color(1.0, 0.82, 0.3)
		var c: Array = q["cell"]
		pk.position = Vector2(float(c[0]) * RoomScript.TILE + RoomScript.TILE / 2.0, float(c[1]) * RoomScript.TILE + RoomScript.TILE / 2.0)
		pk.collected.connect(_on_pickup_collected)
		room.add_child(pk)


# 머리 위 표시: ! 새 의뢰, ? 보고할 의뢰
func _refresh_npc_marks() -> void:
	for n in _npc_nodes:
		if not is_instance_valid(n):
			continue
		var mark := ""
		if not n.cower:
			var qid: String = String(NPCS[n.npc_id].get("quest", ""))
			if qid != "":
				var st: String = _quest_state(qid)
				mark = "!" if st == "new" else ("?" if st == "ready" else "")
		n.mark = mark


func _npc_near(p) -> Node:
	if _npc_busy:
		return null
	for n in _npc_nodes:
		if not is_instance_valid(n) or n.leaving:
			continue
		if absf(p.global_position.x - n.position.x) < 40.0 and absf(p.global_position.y - (n.position.y - 28.0)) < 60.0:
			return n
	return null


func _talk_npc(p, n) -> void:
	if _npc_busy or _transitioning:
		return
	_npc_busy = true
	_prompt_label.visible = false
	var nid: String = String(n.npc_id)
	var d: Dictionary = NPCS[nid]
	n.talking = true
	if n.cower:
		# 처음 만남: 구출 대화 뒤 빛에 싸여 은신처로 간다
		await _say(d.get("rescue", []))
		_rescued[nid] = true
		RoomScript.sfx("level_up", 1.2, -4.0)
		RoomScript.fx_spawn_centered(room, "revive", n.position + Vector2(0, -30))   # 빛 기둥 (pixelfx holy/resurrection)
		n.leave()
		_show_message("%s 구출!  생존자의 은신처로 갔습니다  (%d / %d)" % [String(d["name"]), _rescued_count(), SURVIVOR_COUNT])
	else:
		while true:
			var opts: Array = [["talk", "이야기"]]
			if String(d.get("shop", "")) != "":
				opts.append(["trade", "거래"])
			if bool(d.get("forge", false)):
				opts.append(["forge", "대장간 (강화 · 제작)"])
			var qid: String = String(d.get("quest", ""))
			if qid != "":
				var st: String = _quest_state(qid)
				var qlabel: String = "의뢰: " + String(QUESTS[qid]["title"])
				match st:
					"new":
						qlabel += "  (새 의뢰!)"
					"active":
						qlabel += "  (" + _quest_progress_text(qid) + ")"
					"ready":
						qlabel += "  (보고하기!)"
					"done":
						qlabel += "  (완료)"
				opts.append(["quest", qlabel])
			opts.append(["leave", "떠나기"])
			_npc_menu.open(String(d["name"]), String(d.get("greet", "")), opts, d["color"])
			var key: String = await _npc_menu.chosen
			if key == "talk":
				var talks: Array = d.get("talks", [])
				if not talks.is_empty():
					var i: int = int(_npc_talk_idx.get(nid, 0)) % talks.size()
					_npc_talk_idx[nid] = i + 1
					await _say(talks[i])
			elif key == "trade":
				_open_shop(p, _npc_stock(nid))
				await _shop_menu.closed
			elif key == "forge":
				if _open_forge(p):
					await _forge_menu.closed
			elif key == "quest":
				await _quest_talk(qid)
			else:
				break
	if is_instance_valid(n):
		n.talking = false
	_refresh_npc_marks()
	_refresh_status()
	_warp_block_until = Time.get_ticks_msec() + 600
	_npc_busy = false


func _rescued_count() -> int:
	var c := 0
	for k in NPCS.keys():
		if String(k) != "marta" and _rescued.has(String(k)):
			c += 1
	return c


# new(아직 안 받음) / active(진행 중) / ready(조건을 채움, 보고하면 보상) / done(보상 받음)
func _quest_state(qid: String) -> String:
	var st: String = String(_quests.get(qid, ""))
	if st == "done":
		return "done"
	if st != "active":
		return "new"
	return "ready" if _quest_met(qid) else "active"


func _quest_met(qid: String) -> bool:
	var q: Dictionary = QUESTS[qid]
	match String(q["type"]):
		"rescue":
			return _rescued_count() >= int(q["need"])
		"kill":
			return int(_quest_prog.get(qid, 0)) >= int(q["need"])
		"fetch":
			return _collected.has("quest:" + String(q["item"]))
		"boss":
			return _cleared.has(String(q["room"]))
	return false


func _quest_progress_text(qid: String) -> String:
	var q: Dictionary = QUESTS[qid]
	match String(q["type"]):
		"rescue":
			return "%d / %d" % [mini(_rescued_count(), int(q["need"])), int(q["need"])]
		"kill":
			return "%d / %d" % [mini(int(_quest_prog.get(qid, 0)), int(q["need"])), int(q["need"])]
		"fetch":
			return "찾음" if _quest_met(qid) else "찾는 중"
		"boss":
			return "처치" if _quest_met(qid) else "아직"
	return ""


func _quest_talk(qid: String) -> void:
	var q: Dictionary = QUESTS[qid]
	var giver: String = String(NPCS[String(q["giver"])]["name"])
	match _quest_state(qid):
		"new":
			await _say(q["offer"])
			_quests[qid] = "active"
			if String(q["type"]) == "kill":
				_quest_prog[qid] = 0
			RoomScript.sfx("ui_ok")
			if _quest_met(qid):
				_show_message("의뢰를 받았다: %s  (이미 조건을 채웠다! 다시 말을 걸어 보고하자)" % String(q["title"]))
			else:
				_show_message("의뢰를 받았다: %s   (Tab 으로 진행 확인)" % String(q["title"]))
		"active":
			await _say([[giver, String(q["remind"]) + "  (" + _quest_progress_text(qid) + ")"]])
		"ready":
			await _say(q["thanks"])
			_quests[qid] = "done"
			RoomScript.sfx("level_up")
			var got: String = _give_reward(q["reward"])
			_show_message("의뢰 완료: %s   %s" % [String(q["title"]), got])
		_:
			await _say([[giver, String(q["after"])]])


# 보상을 주고 받은 것을 글로 돌려준다
func _give_reward(r: Dictionary) -> String:
	var parts := PackedStringArray()
	if r.has("gold"):
		add_gold(int(r["gold"]))
		parts.append("%d G" % int(r["gold"]))
	if r.has("item"):
		var iid: String = String(r["item"])
		if PlayerScript.ITEMS.has(iid):
			if _bag.size() < BAG_MAX:
				_bag.append(iid)
				parts.append(String(PlayerScript.ITEMS[iid]["name"]) + " (가방)")
			else:
				add_gold(ShopMenu.price_of(iid))   # 가방이 가득이면 그 값만큼 골드로
				parts.append("%s 대신 %d G (가방 가득)" % [String(PlayerScript.ITEMS[iid]["name"]), ShopMenu.price_of(iid)])
	if r.has("use"):
		for cid in r["use"]:
			var c: String = String(cid)
			if PlayerScript.CONSUMABLES.has(c):
				if PlayerScript.pouch_add(c):
					parts.append(String(PlayerScript.CONSUMABLES[c]["name"]))
				else:
					add_gold(int(PlayerScript.CONSUMABLES[c]["price"]))
					parts.append("%d G" % int(PlayerScript.CONSUMABLES[c]["price"]))
	if r.has("maxup"):
		var mu: Dictionary = PlayerScript.MAX_UP.get(String(r["maxup"]), {})
		if not mu.is_empty():
			var stat: String = String(mu["stat"])
			PlayerScript.MAX_UPS[stat] = int(PlayerScript.MAX_UPS.get(stat, 0)) + 1
			for ap in _actives():
				ap.on_max_up(stat, int(mu["amount"]))
			parts.append(String(mu["name"]))
			if room != null and players[0] != null:
				RoomScript.fx_spawn_centered(room, "pickup", players[0].global_position)
	if r.has("hearts"):
		PlayerScript.add_hearts(int(r["hearts"]))
		parts.append("하트 %d" % int(r["hearts"]))
	_update_res_hud()
	return "+ " + ", ".join(parts)


# 적을 쓰러뜨리면 처치 의뢰가 올라간다
func _quest_on_kill() -> void:
	var zone: int = int(RoomsData.ROOMS.get(current_room_id, {}).get("zone", 0))
	for qk in QUESTS.keys():
		var qid: String = String(qk)
		var q: Dictionary = QUESTS[qid]
		if String(q["type"]) != "kill" or String(_quests.get(qid, "")) != "active":
			continue
		if int(q["zone"]) != 0 and int(q["zone"]) != zone:
			continue
		var before: int = int(_quest_prog.get(qid, 0))
		if before >= int(q["need"]):
			continue
		_quest_prog[qid] = before + 1
		if before + 1 >= int(q["need"]):
			_show_message("의뢰 조건 달성: %s  - 은신처의 %s에게 보고하자" % [String(q["title"]), String(NPCS[String(q["giver"])]["name"])])


# 생존자마다 파는 것이 다르다. 파티가 쓸 수 있는 장비 중 쓰러뜨린 보스 수에 맞는 등급까지, 무리마다 좋은 것 2개
func _npc_stock(nid: String) -> Array:
	var kind: String = String(NPCS[nid].get("shop", ""))
	var uses: Array = []
	match kind:
		"marta":
			# 은신처 약초상: 쓰러뜨린 보스 수 + 1 구역까지 열린 소모품 (상점과 같은 "zone" 기준)
			var mz := 1
			for bk in _cleared.keys():
				if RoomsData.ROOMS.has(String(bk)) and String(RoomsData.ROOMS[String(bk)].get("boss", "")) != "":
					mz += 1
			for cid in PlayerScript.POUCH_ORDER:
				if PlayerScript.consumable_open(String(cid), mz):
					uses.append(String(cid))
		"nina":
			uses = ["ether"]
		"leo":
			uses = ["potion", "antidote"]
	var out: Array = []
	for cid in uses:
		out.append("use:" + String(cid))
	if kind == "marta":
		return out
	var bosses := 0
	for k in _cleared.keys():
		if RoomsData.ROOMS.has(String(k)) and String(RoomsData.ROOMS[String(k)].get("boss", "")) != "":
			bosses += 1
	var cap: float = ShopMenu.SCORE_CAP_BASE + ShopMenu.SCORE_CAP_PER_ZONE * float(bosses) + 4.0
	var party: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			party.append(id)
	var groups := {}
	for k in PlayerScript.ITEMS.keys():
		var id: String = String(k)
		var it: Dictionary = PlayerScript.ITEMS[id]
		if int(it.get("drop", 0)) <= 0 or PlayerScript.item_score(id) > cap or not PlayerScript.usable_by_any(party, id):
			continue
		var slot: String = String(it["slot"])
		var wt: String = String(it.get("wtype", ""))
		var at: String = String(it.get("atype", ""))
		var ok := false
		match kind:
			"godwin":
				ok = slot == "shield" or wt in ["sword", "greatsword", "axe", "mace"]
			"nina":
				ok = wt in ["staff", "wand"] or slot == "ring" or slot == "earring" or at == "cloth"
			"leo":
				ok = wt == "dagger" or at == "leather" or slot == "boots"
			"haro":
				ok = slot == "shield" or at == "mail" or at == "plate"
		if not ok:
			continue
		var g: String = slot + ":" + wt + at
		if not groups.has(g):
			groups[g] = []
		groups[g].append(id)
	var items: Array = []
	for g in groups.keys():
		var arr: Array = groups[g]
		arr.sort_custom(func(a, b): return PlayerScript.item_score(String(a)) > PlayerScript.item_score(String(b)))
		for i in range(mini(2, arr.size())):
			items.append(String(arr[i]))
	items.sort_custom(_shop_sort_less)
	return out + items


# 보스가 깨어날 때 한마디 (세이브마다 한 번만)
func _boss_taunt() -> void:
	if room == null:
		return
	var bid: String = String(room.boss_id)
	var key: String = "taunt:" + bid
	if not BOSS_TAUNTS.has(bid) or _seen.has(key):
		return
	_seen[key] = true
	await _say(BOSS_TAUNTS[bid])


func _grow_status_panel(extra: float) -> void:
	if _status_panel != null:
		_status_panel.size.y += extra


# 상태창(Tab)에 붙는 의뢰 목록
func _quest_status_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for qk in QUESTS.keys():
		var qid: String = String(qk)
		var st: String = _quest_state(qid)
		if st == "new":
			continue
		var giver: String = String(NPCS[String(QUESTS[qid]["giver"])]["name"])
		var tail: String = "완료" if st == "done" else ("보고하기!" if st == "ready" else _quest_progress_text(qid))
		lines.append("  - %s  (%s)   %s" % [String(QUESTS[qid]["title"]), giver, tail])
	return lines


func _npc_save_data() -> Dictionary:
	return {"rescued": _rescued.duplicate(), "quests": _quests.duplicate(), "quest_prog": _quest_prog.duplicate()}


func _npc_load_data(d: Dictionary) -> void:
	_rescued.clear()
	var rd = d.get("rescued", {})
	if rd is Dictionary:
		for k in rd.keys():
			if NPCS.has(String(k)) and bool(rd[k]):
				_rescued[String(k)] = true
	_quests.clear()
	var qd = d.get("quests", {})
	if qd is Dictionary:
		for k in qd.keys():
			var v: String = String(qd[k])
			if QUESTS.has(String(k)) and (v == "active" or v == "done"):
				_quests[String(k)] = v
	_quest_prog.clear()
	var pd = d.get("quest_prog", {})
	if pd is Dictionary:
		for k in pd.keys():
			if QUESTS.has(String(k)):
				_quest_prog[String(k)] = maxi(int(pd[k]), 0)


# ---------------------------------------------------------------- 생존자 그림 (assets/sprites/npc_<번호>.png, tools/make_sprites.py ... npc)
# 시트: 48x48 프레임, 4열 x 3행 (서기 4, 말하기 4, 웅크림 2). 2배로 키워 그린다. 시트가 없으면 도형으로
class Npc extends Node2D:
	var npc_id: String = ""
	var display: String = ""
	var name_color: Color = Color(1, 1, 1)
	var font: Font = null
	var cower: bool = false     # 아직 구하지 못해 웅크리고 있다
	var talking: bool = false
	var leaving: bool = false
	var face_left: bool = false
	var mark: String = ""
	var _t: float = 0.0
	var _spr: Sprite2D = null

	func _ready() -> void:
		z_index = 1
		var path := "res://assets/sprites/npc_%s.png" % npc_id
		var hd_path := "res://assets/sprites/hd/npc_%s.png" % npc_id   # 새 그림체 (96칸, 1배, 같은 자리)
		var hd := ResourceLoader.exists(hd_path)
		if hd:
			path = hd_path
		if ResourceLoader.exists(path):
			_spr = Sprite2D.new()
			_spr.texture = load(path)
			_spr.hframes = 4
			_spr.vframes = 3
			_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_spr.scale = Vector2(1.0, 1.0) if hd else Vector2(2.0, 2.0)
			_spr.position = Vector2(0.0, -28.0)   # 시트의 발 위치는 가운데에서 14픽셀 아래
			_spr.flip_h = face_left
			add_child(_spr)

	func _process(delta: float) -> void:
		_t += delta
		if _spr != null:
			if cower:
				_spr.frame = 8 + int(_t * 2.0) % 2
			elif talking:
				_spr.frame = 4 + int(_t * 6.0) % 4
			else:
				_spr.frame = int(_t * 3.0) % 4
		queue_redraw()

	# 구출되면 빛에 싸여 사라진다 (은신처로 간다)
	func leave() -> void:
		leaving = true
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color(1.6, 1.5, 1.0, 0.0), 0.9)
		tw.tween_callback(queue_free)

	func _draw() -> void:
		if _spr == null:
			var col: Color = name_color.darkened(0.4)
			var h: float = 30.0 if cower else 46.0
			draw_rect(Rect2(-9, -h, 18, h), col)
			draw_circle(Vector2(0, -h - 8.0), 8.0, name_color)
		if font == null or leaving:
			return
		var top: float = -62.0
		if cower:
			# 도움을 청하는 말풍선
			var a: float = 0.6 + 0.4 * sin(_t * 4.0)
			draw_string(font, Vector2(-60, top - 4.0), "도와주세요…", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, Color(1, 1, 1, a))
			return
		draw_string(font, Vector2(-70, top - 4.0), display, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 14, Color(name_color.r, name_color.g, name_color.b, 0.9))
		if mark != "":
			var bob: float = sin(_t * 5.0) * 3.0
			var mc: Color = Color(1.0, 0.85, 0.3) if mark == "!" else Color(0.5, 1.0, 0.6)
			draw_string(font, Vector2(-20, top - 22.0 + bob), mark, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 26, mc)


# ---------------------------------------------------------------- 생존자와 이야기할 때 고르는 창
# ↑↓ (W/S, 패드 십자키) 고르기, Space/Enter/J/E/A 고르기, Esc/B 떠나기
class NpcMenu extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	signal chosen(key)
	var _font: Font
	var _panel: ColorRect
	var _name: Label
	var _greet: Label
	var _rows: Array = []
	var _opts: Array = []
	var _index: int = 0
	var _active: bool = false
	var _opened_at: int = 0

	func _init() -> void:
		layer = 31
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(font: Font) -> void:
		_font = font
		_panel = ColorRect.new()
		_panel.color = Color(0.03, 0.02, 0.07, 0.94)
		_panel.position = Vector2(110, 386)
		_panel.size = Vector2(932, 240)
		add_child(_panel)
		_name = Label.new()
		_name.position = Vector2(26, 12)
		_name.add_theme_font_override("font", font)
		_name.add_theme_font_size_override("font_size", 24)
		_panel.add_child(_name)
		_greet = Label.new()
		_greet.position = Vector2(26, 50)
		_greet.size = Vector2(880, 30)
		_greet.add_theme_font_override("font", font)
		_greet.add_theme_font_size_override("font_size", 20)
		_greet.modulate = Color(0.9, 0.9, 0.95)
		_panel.add_child(_greet)
		for i in range(5):
			var l := Label.new()
			l.position = Vector2(46, 92 + i * 28)
			l.add_theme_font_override("font", font)
			l.add_theme_font_size_override("font_size", 20)
			_panel.add_child(l)
			_rows.append(l)
		var hint := Label.new()
		hint.position = Vector2(640, 212)
		hint.text = "W/S  Up/Down   E / Space : choose   Esc : leave"
		hint.add_theme_font_size_override("font_size", 13)
		hint.modulate = Color(1, 1, 1, 0.5)
		_panel.add_child(hint)

	func open(who: String, greet: String, opts: Array, col: Color) -> void:
		_opts = opts
		_index = 0
		_name.text = who
		_name.modulate = col
		_greet.text = greet
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true
		_refresh()

	func _refresh() -> void:
		for i in range(_rows.size()):
			var l: Label = _rows[i]
			if i < _opts.size():
				l.visible = true
				var sel: bool = i == _index
				l.text = ("▶ " if sel else "   ") + String(_opts[i][1])
				l.modulate = Color(1.0, 0.9, 0.5) if sel else Color(0.75, 0.75, 0.8)
			else:
				l.visible = false

	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			return   # 열자마자 누르고 있던 키로 고르지 않게
		var move := 0
		var pick := false
		var back := false
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode in [KEY_W, KEY_UP]:
				move = -1
			elif event.keycode in [KEY_S, KEY_DOWN]:
				move = 1
			elif event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_E]:
				pick = true
			elif event.keycode == KEY_ESCAPE:
				back = true
		elif event is InputEventJoypadButton and event.pressed:
			if event.button_index == JOY_BUTTON_DPAD_UP:
				move = -1
			elif event.button_index == JOY_BUTTON_DPAD_DOWN:
				move = 1
			elif event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER]:
				pick = true
			elif event.button_index == JOY_BUTTON_B:
				back = true
		if move == 0 and not pick and not back:
			return
		get_viewport().set_input_as_handled()
		if move != 0:
			_index = wrapi(_index + move, 0, _opts.size())
			RS.sfx("ui_move")
			_refresh()
			return
		var key: String = "leave" if back else String(_opts[_index][0])
		RS.sfx("ui_ok" if not back else "ui_move")
		_active = false
		visible = false
		get_tree().paused = false
		chosen.emit(key)


# ---------------------------------------------------------------- 업적 목록 화면
# 두 줄로 업적을 늘어놓는다. 푼 것은 금빛 ★, 아직이면 흐린 ☆. Esc / H / Enter / 패드 B·A 로 닫는다
class AchView extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	signal closed
	var _was_paused: bool = false
	var _opened_at: int = 0
	var _done: bool = false

	func _init() -> void:
		layer = 55
		process_mode = Node.PROCESS_MODE_ALWAYS

	func build(font: Font, rows: Array, percent: int) -> void:
		_was_paused = get_tree().paused
		get_tree().paused = true
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.02, 0.06, 0.95)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var got := 0
		for r in rows:
			if bool(r[2]):
				got += 1
		var head: String = "업적   %d / %d" % [got, rows.size()]
		if percent >= 0:
			head += "        수집률 %d%%" % percent
		_label(font, head, Vector2(0, 22), Vector2(1152, 40), 28, Color(1.0, 0.84, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
		var per_col: int = int(ceil(float(rows.size()) / 2.0))
		var rh: float = minf(34.0, 520.0 / float(maxi(per_col, 1)))
		for i in range(rows.size()):
			var r: Array = rows[i]
			var col: int = 0 if i < per_col else 1
			var row: int = i - col * per_col
			var x: float = 60.0 + float(col) * 540.0
			var y: float = 76.0 + float(row) * rh
			var on: bool = bool(r[2])
			_label(font, ("★ " if on else "☆ ") + String(r[0]), Vector2(x, y), Vector2(210, 20), 15, Color(1.0, 0.82, 0.4) if on else Color(0.55, 0.52, 0.62), HORIZONTAL_ALIGNMENT_LEFT)
			_label(font, String(r[1]), Vector2(x + 214.0, y + 1.0), Vector2(320, 20), 13, Color(0.88, 0.86, 0.95) if on else Color(0.45, 0.43, 0.52), HORIZONTAL_ALIGNMENT_LEFT)
		_label(font, "Esc · H · Enter · 패드 B  닫기", Vector2(0, 612), Vector2(1152, 24), 15, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		_opened_at = Time.get_ticks_msec()
		RS.sfx("ui_ok")

	func _label(font: Font, text: String, pos: Vector2, sz: Vector2, size: int, color: Color, align: HorizontalAlignment) -> Label:
		var l := Label.new()
		l.text = text
		l.position = pos
		l.size = sz
		l.horizontal_alignment = align
		l.clip_text = true
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 5)
		l.modulate = color
		add_child(l)
		return l

	func _input(event: InputEvent) -> void:
		if _done or Time.get_ticks_msec() - _opened_at < 250:
			return
		var close := false
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_ESCAPE, KEY_H, KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_K, KEY_J, KEY_SPACE:
					close = true
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_START:
					close = true
		if not close:
			return
		get_viewport().set_input_as_handled()
		_done = true
		RS.sfx("ui_move")
		get_tree().paused = _was_paused
		closed.emit()
		queue_free()


# ---------------------------------------------------------------- 몬스터 도감 창 (N 키). 왼쪽 목록, 오른쪽 그림과 기록
class DexView extends CanvasLayer:
	const RS := preload("res://scripts/room.gd")
	const LIST_ROWS := 21
	signal closed
	var _rows: Array = []
	var _sel: int = 0
	var _top: int = 0
	var _font: Font = null
	var _was_paused: bool = false
	var _opened_at: int = 0
	var _done: bool = false
	var _list_labels: Array = []
	var _detail: Node2D = null
	var _spr: Sprite2D = null
	var _anim_t: float = 0.0

	func _init() -> void:
		layer = 55
		process_mode = Node.PROCESS_MODE_ALWAYS

	func build(font: Font, rows: Array, head: String) -> void:
		_font = font
		_rows = rows
		_was_paused = get_tree().paused
		get_tree().paused = true
		var bg := ColorRect.new()
		bg.color = Color(0.03, 0.02, 0.06, 0.99)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
		var panel := ColorRect.new()
		panel.color = Color(0.09, 0.07, 0.11, 0.9)
		panel.position = Vector2(372, 70)
		panel.size = Vector2(744, 530)
		add_child(panel)
		_label(head, Vector2(0, 18), Vector2(1152, 40), 24, Color(1.0, 0.84, 0.45), HORIZONTAL_ALIGNMENT_CENTER)
		for i in range(LIST_ROWS):
			_list_labels.append(_label("", Vector2(36, 72.0 + float(i) * 25.0), Vector2(320, 24), 15, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_LEFT))
		_label("W/S · ↑↓ 고르기     Esc · N · 패드 B  닫기", Vector2(0, 612), Vector2(1152, 24), 15, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
		_detail = Node2D.new()
		_detail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_detail)
		_refresh()
		_opened_at = Time.get_ticks_msec()
		RS.sfx("ui_ok")

	func _label(text: String, pos: Vector2, sz: Vector2, size: int, color: Color, align: HorizontalAlignment, parent: Node = null) -> Label:
		var l := Label.new()
		l.text = text
		l.position = pos
		l.size = sz
		l.horizontal_alignment = align
		l.clip_text = true
		l.add_theme_font_override("font", _font)
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.05))
		l.add_theme_constant_override("outline_size", 5)
		l.modulate = color
		if parent != null:
			parent.add_child(l)
		else:
			add_child(l)
		return l

	func _refresh() -> void:
		if _rows.is_empty():
			return
		_sel = clampi(_sel, 0, _rows.size() - 1)
		if _sel < _top:
			_top = _sel
		elif _sel >= _top + LIST_ROWS:
			_top = _sel - LIST_ROWS + 1
		for i in range(LIST_ROWS):
			var l: Label = _list_labels[i]
			var idx: int = _top + i
			if idx >= _rows.size():
				l.text = ""
				continue
			var r: Dictionary = _rows[idx]
			var mark: String = "▶ " if idx == _sel else "   "
			var tag: String = "♛" if bool(r["boss"]) else "No.%02d" % int(r["no"])
			l.text = "%s%s  %s" % [mark, tag, String(r["name"])]
			if bool(r["seen"]):
				l.text += "   x%d" % int(r["kills"])
			var col := Color(0.9, 0.88, 0.95) if bool(r["seen"]) else Color(0.45, 0.43, 0.52)
			if idx == _sel:
				col = Color(1.0, 0.85, 0.45)
			l.modulate = col
		_show_detail(_rows[_sel])

	func _show_detail(r: Dictionary) -> void:
		for c in _detail.get_children():
			c.queue_free()
		_spr = null
		var seen: bool = bool(r["seen"])
		var boss: bool = bool(r["boss"])
		# 그림: 시트 첫 줄(걷기)을 천천히 돌린다. 아직 못 쓰러뜨렸으면 검은 그림자
		var sheet: String = String(r["sheet"])
		if ResourceLoader.exists(sheet):
			_spr = Sprite2D.new()
			_spr.texture = load(sheet)
			_spr.hframes = 4
			_spr.vframes = 4
			_spr.frame = 0
			var sc: float = 2.2 if boss else 3.4
			_spr.scale = Vector2(sc, sc)
			_spr.position = Vector2(520, 250)
			_spr.modulate = Color(1, 1, 1) if seen else Color(0.16, 0.14, 0.22)   # 못 본 몬스터는 어두운 그림자
			_detail.add_child(_spr)
		else:
			_label("?", Vector2(440, 180), Vector2(160, 120), 72, Color(0.4, 0.38, 0.5), HORIZONTAL_ALIGNMENT_CENTER, _detail)
		var x: float = 680.0
		var y: float = 96.0
		_label(String(r["name"]), Vector2(x, y), Vector2(420, 34), 26, Color(1.0, 0.84, 0.45) if seen else Color(0.55, 0.52, 0.62), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		y += 38.0
		if seen:
			_label(String(r["sub"]), Vector2(x, y), Vector2(420, 22), 15, Color(0.8, 0.78, 0.88), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			y += 26.0
			_label("쓰러뜨린 수   %d" % int(r["kills"]), Vector2(x, y), Vector2(420, 22), 17, Color(0.95, 0.95, 1.0), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			y += 28.0
			for ln in r["lines"]:
				_label(String(ln), Vector2(x, y), Vector2(420, 22), 15, Color(0.8, 0.78, 0.88), HORIZONTAL_ALIGNMENT_LEFT, _detail)
				y += 24.0
		else:
			_label("아직 쓰러뜨리지 않았다", Vector2(x, y), Vector2(420, 22), 16, Color(0.6, 0.58, 0.68), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			y += 28.0
		if String(r["where"]) != "":
			var wl: Label = _label("나오는 곳   " + String(r["where"]), Vector2(x, y), Vector2(420, 40), 14, Color(0.7, 0.75, 0.85), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # 구역이 여럿이면 두 줄로 (창 밖으로 나가던 것)
			wl.size = Vector2(420, 40)
			y += 26.0
		# 약점
		y = maxf(y + 10.0, 330.0)
		_label("약점", Vector2(400, y), Vector2(120, 24), 18, Color(0.55, 0.95, 0.9), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		if bool(r["weak_known"]):
			_label(String(r["weak"]), Vector2(520, y), Vector2(560, 24), 18, Color(0.85, 1.0, 0.95), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			if String(r["weak_hint"]) != "":
				_label(String(r["weak_hint"]), Vector2(520, y + 26.0), Vector2(560, 22), 14, Color(0.7, 0.8, 0.85), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		else:
			var hint: String = "???   (약점으로 때리거나 %d마리 더 쓰러뜨리면 밝혀진다)" % int(r["weak_need"])
			_label(hint, Vector2(520, y), Vector2(560, 24), 15, Color(0.55, 0.52, 0.62), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		y += 66.0
		# 고유 전리품과 재료: 찾았으면 아이콘과 이름, 아니면 어두운 아이콘과 ???
		y = _drop_row("전리품", String(r["loot"]), String(r["loot_name"]), bool(r["loot_found"]), y)
		y = _drop_row("재료", "mat_" + String(r["mat"]) if String(r["mat"]) != "" else "", String(r["mat_name"]), bool(r["mat_found"]), y)

	func _drop_row(title: String, icon_id: String, item_name: String, found: bool, y: float) -> float:
		_label(title, Vector2(400, y + 8.0), Vector2(120, 24), 18, Color(0.95, 0.75, 0.5), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		if icon_id == "":
			_label("없음", Vector2(520, y + 8.0), Vector2(500, 24), 16, Color(0.55, 0.52, 0.62), HORIZONTAL_ALIGNMENT_LEFT, _detail)
			return y + 58.0
		var ic := DexIcon.new()
		ic.id = icon_id
		ic.found = found
		ic.position = Vector2(540, y + 20.0)
		_detail.add_child(ic)
		_label(item_name if found else "???   (아직 찾지 못했다)", Vector2(580, y + 8.0), Vector2(500, 24), 17, Color(0.95, 0.92, 0.85) if found else Color(0.55, 0.52, 0.62), HORIZONTAL_ALIGNMENT_LEFT, _detail)
		return y + 58.0

	func _process(delta: float) -> void:
		if _spr == null or not is_instance_valid(_spr):
			return
		_anim_t += delta
		_spr.frame = int(_anim_t * 6.0) % 4   # 걷기 4프레임

	func _move(d: int) -> void:
		if _rows.is_empty():
			return
		_sel = (_sel + d + _rows.size()) % _rows.size()
		RS.sfx("ui_move")
		_refresh()

	func _input(event: InputEvent) -> void:
		if _done:
			return
		var close := false
		if event is InputEventKey and event.pressed:
			match event.keycode:
				KEY_W, KEY_UP:
					_move(-1)
				KEY_S, KEY_DOWN:
					_move(1)
				KEY_A, KEY_LEFT, KEY_PAGEUP:
					_move(-LIST_ROWS)
				KEY_D, KEY_RIGHT, KEY_PAGEDOWN:
					_move(LIST_ROWS)
				KEY_ESCAPE, KEY_N, KEY_BACKSPACE, KEY_X, KEY_TAB:
					close = not event.echo and Time.get_ticks_msec() - _opened_at >= 250
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					_move(-1)
				JOY_BUTTON_DPAD_DOWN:
					_move(1)
				JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:
					close = Time.get_ticks_msec() - _opened_at >= 250
		get_viewport().set_input_as_handled()
		if not close:
			return
		_done = true
		RS.sfx("ui_move")
		get_tree().paused = _was_paused
		closed.emit()
		queue_free()


# 도감의 전리품·재료 아이콘 (못 찾았으면 검은 그림자)
class DexIcon extends Node2D:
	const RS := preload("res://scripts/room.gd")
	var id: String = ""
	var found: bool = false

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		var tint := Color(1, 1, 1) if found else Color(0.16, 0.14, 0.22)
		if not RS.draw_item_icon(self, id, Vector2.ZERO, 2, tint):
			draw_rect(Rect2(-14, -14, 28, 28), Color(0.4, 0.38, 0.5) if found else Color(0.15, 0.14, 0.2))


# ---------------------------------------------------------------- 대장간 (대장장이 고드윈: 장비 강화 +1~+5, 재료로 제작)
# 재료 규칙과 레시피는 player.gd "대장간" 구역 (MATERIALS, MAT_FROM, PLUS_MATS, RECIPES)
var _forge_menu = null


# 적을 쓰러뜨리면 그 몬스터 무리의 재료가 가끔 떨어진다. 정예는 꼭 여러 개
func _on_enemy_mat_drop(pos: Vector2, _xp: int, variant: String, is_elite: bool) -> void:
	var mid: String = String(PlayerScript.MAT_FROM.get(variant, ""))
	if mid == "":
		return
	if is_elite:
		_spawn_drop("mat", pos + Vector2(-8, -8), PlayerScript.MAT_DROP_ELITE, mid)
		return
	var best_luck := 0
	for p in _actives():
		if not p.is_down:
			best_luck = maxi(best_luck, p.luck)
	if randf() < PlayerScript.MAT_DROP_CHANCE + float(best_luck) * 0.002:
		_spawn_drop("mat", pos + Vector2(-8, -8), 1, mid)


# 보스는 그 구역의 재료를 여러 개 남긴다
func _drop_boss_mats(pos: Vector2) -> void:
	var z: int = clampi(room.zone if room != null else 1, 1, 8)
	var mid: String = String(PlayerScript.ZONE_MAT.get(z, "iron_scrap"))
	for i in range(2):
		_spawn_drop("mat", pos + Vector2(0, -20), int(PlayerScript.BOSS_MATS / 2.0), mid)


func _collect_mat(mid: String, n: int, who, at: Vector2) -> void:
	if not PlayerScript.MATERIALS.has(mid):
		return
	PlayerScript.mat_add(mid, n)
	_dex_on_mat(mid)   # 몬스터 도감: 재료를 찾았다
	RoomScript.fx_spawn_centered(room, "pickup", at + Vector2(0, -14), false, 0.5)
	RoomScript.sfx("pickup", 0.9, -3.0)
	_show_message(_tag(who.player_id) + "%s x%d   (가진 개수 %d, 은신처 대장간에서 써요)" % [String(PlayerScript.MATERIALS[mid]["name"]), n, PlayerScript.mat_count(mid)])


# 상태창(Tab) 한 줄: 가진 재료
func _mats_status_line() -> String:
	var parts := PackedStringArray()
	for k in PlayerScript.MAT_ORDER:
		var c: int = PlayerScript.mat_count(String(k))
		if c > 0:
			parts.append("%s %d" % [String(PlayerScript.MATERIALS[k]["name"]), c])
	if parts.is_empty():
		return ""
	return "재료:  " + "   ".join(parts)


func _open_forge(p) -> bool:
	if _transitioning or room == null or _forge_menu == null:
		return false
	var roster: Array = []
	for id in ROSTER:
		if _unlocked.has(id):
			roster.append(id)
	RoomScript.sfx("ui_ok")
	_forge_menu.open(self, roster, String(p.char_id), _bag, BAG_MAX)
	return true


# 장비를 바꾼 캐릭터의 능력치를 다시 계산한다 (ForgeMenu 가 부른다)
func _forge_refresh(char_id: String) -> void:
	for a in _actives():
		if String(a.char_id) == char_id:
			a.recalc_stats()
	_refresh_status()


# ---------------------------------------------------------------- 대장간 창
# ◀▶ 강화/제작 탭, ↑↓ 고르기, Enter/A 하기, Q/E 또는 LB/RB 강화 목록의 캐릭터, Esc/B 닫기
# 강화: 장착한 장비와 가방의 장비를 +1 씩 (최대 +5). 제작: 바탕 장비 1개 + 재료 + 골드 -> 새 장비 (강화 수치는 이어진다)
class ForgeMenu extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const RS := preload("res://scripts/room.gd")
	const ORIGIN := Vector2(126, 54)
	const PANEL_SIZE := Vector2(900, 540)
	const ROWS := 11
	const ROW_H := 34.0
	const ENHANCE_GOLD_RATE := [0.15, 0.25, 0.4, 0.6, 0.8]   # +1 ~ +5: 장비 값(상점 값) x 이 비율 (2026-12-15 밸런스: 합계 3.3배 -> 2.2배)
	const ENHANCE_GOLD_MIN := 30
	const CRAFT_GOLD_RATE := 0.4    # 제작: 새 장비 값 x 이 비율
	const STAT_NAMES := {"atk": "공격력", "mag": "마법력", "def": "방어력", "hp": "체력", "mp": "마나",
		"str": "힘", "con": "체질", "int": "지능", "mnd": "정신력", "lck": "행운"}
	signal closed

	var font: Font
	var _canvas: Control
	var _active: bool = false
	var _opened_at: int = 0
	var _main = null
	var _chars: Array = []
	var _ci: int = 0
	var _bag: Array = []
	var _bag_max: int = 48
	var _tab: String = "enhance"
	var _index: int = 0
	var _scroll: int = 0
	var _rows: Array = []        # 지금 탭의 줄 (사전)
	var _msg: String = ""
	var _msg_color: Color = Color(1, 1, 1)
	var _msg_until: int = 0
	var _stick_next: int = 0

	func _init() -> void:
		layer = 30
		process_mode = Node.PROCESS_MODE_ALWAYS
		visible = false

	func build(f: Font) -> void:
		font = f
		_canvas = InvCanvas.new()
		_canvas.menu = self
		add_child(_canvas)

	static func _round10(v: float) -> int:
		return maxi(int(round(v / 10.0)) * 10, 10)

	# +n 으로 올릴 때 드는 골드
	static func enhance_gold(id: String, n: int) -> int:
		var base_price: int = ShopMenu.price_of(PS.base_id(id))
		return maxi(_round10(float(base_price) * float(ENHANCE_GOLD_RATE[clampi(n, 1, 5) - 1])), ENHANCE_GOLD_MIN)

	static func craft_gold(out_id: String) -> int:
		return _round10(float(ShopMenu.price_of(out_id)) * CRAFT_GOLD_RATE)

	func open(main, chars: Array, start_char: String, bag: Array, bag_max: int) -> void:
		_main = main
		_chars = chars
		_ci = maxi(chars.find(start_char), 0)
		_bag = bag
		_bag_max = bag_max
		_tab = "enhance"
		_index = 0
		_scroll = 0
		_msg = ""
		_rebuild()
		_active = true
		_opened_at = Time.get_ticks_msec()
		visible = true
		get_tree().paused = true

	func _close() -> void:
		_active = false
		visible = false
		get_tree().paused = false
		closed.emit()

	func _process(_delta: float) -> void:
		if _active:
			_canvas.queue_redraw()

	func _char() -> String:
		return String(_chars[_ci])

	func _gold() -> int:
		return int(_main.gold) if _main != null else 0

	func _say(text: String, col: Color = Color(1.0, 0.95, 0.7)) -> void:
		_msg = text
		_msg_color = col
		_msg_until = Time.get_ticks_msec() + 2800

	# ---------- 목록 만들기
	func _rebuild() -> void:
		_rows = _enhance_rows() if _tab == "enhance" else _craft_rows()
		_index = clampi(_index, 0, maxi(_rows.size() - 1, 0))
		_fix_scroll()

	# 강화: 고른 캐릭터가 장착한 장비 -> 가방의 장비
	func _enhance_rows() -> Array:
		var out: Array = []
		var gear: Dictionary = PS.gear_of(_char())
		for k in PS.EQUIP_KEYS:
			var id: String = String(gear.get(k, ""))
			if id != "" and PS.ITEMS.has(id):
				out.append({"src": "gear", "char": _char(), "key": String(k), "id": id})
		for i in range(_bag.size()):
			var bid: String = String(_bag[i])
			if PS.ITEMS.has(bid):
				out.append({"src": "bag", "idx": i, "id": bid})
		return out

	# 제작: 바탕 장비를 가진 것 먼저, 그다음 아직 바탕이 없는 것
	func _craft_rows() -> Array:
		var have: Array = []
		var miss: Array = []
		for r in PS.recipes():
			var src: Dictionary = _find_input(String(r["in"]))
			var row := {"recipe": r, "id": String(r["out"]), "src": src}
			if src.is_empty():
				miss.append(row)
			else:
				have.append(row)
		return have + miss

	# 바탕 장비 찾기: 가방 먼저, 그다음 파티의 장착 장비. 강화 수치가 높은 것을 고른다
	func _find_input(base: String) -> Dictionary:
		var best := {}
		var best_plus := -1
		for i in range(_bag.size()):
			var id: String = String(_bag[i])
			if PS.base_id(id) == base and PS.plus_of(id) > best_plus:
				best_plus = PS.plus_of(id)
				best = {"src": "bag", "idx": i, "id": id}
		for c in _chars:
			var gear: Dictionary = PS.gear_of(String(c))
			for k in PS.EQUIP_KEYS:
				var gid: String = String(gear.get(k, ""))
				if gid != "" and PS.base_id(gid) == base and PS.plus_of(gid) > best_plus:
					best_plus = PS.plus_of(gid)
					best = {"src": "gear", "char": String(c), "key": String(k), "id": gid}
		return best

	# ---------- 입력
	func _input(event: InputEvent) -> void:
		if not _active:
			return
		if Time.get_ticks_msec() - _opened_at < 250:
			get_viewport().set_input_as_handled()
			return
		var dir := Vector2i.ZERO
		var ok := false
		var cancel := false
		var step := 0
		if event is InputEventKey and event.pressed:
			if event.echo and event.keycode not in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]:
				get_viewport().set_input_as_handled()
				return
			match event.keycode:
				KEY_UP, KEY_W:
					dir = Vector2i(0, -1)
				KEY_DOWN, KEY_S:
					dir = Vector2i(0, 1)
				KEY_LEFT, KEY_A:
					dir = Vector2i(-1, 0)
				KEY_RIGHT, KEY_D:
					dir = Vector2i(1, 0)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_Z:
					ok = true
				KEY_ESCAPE, KEY_BACKSPACE, KEY_X, KEY_TAB, KEY_I:
					cancel = true
				KEY_Q, KEY_PAGEUP:
					step = -1
				KEY_E, KEY_PAGEDOWN:
					step = 1
		elif event is InputEventJoypadButton and event.pressed:
			match event.button_index:
				JOY_BUTTON_DPAD_UP:
					dir = Vector2i(0, -1)
				JOY_BUTTON_DPAD_DOWN:
					dir = Vector2i(0, 1)
				JOY_BUTTON_DPAD_LEFT:
					dir = Vector2i(-1, 0)
				JOY_BUTTON_DPAD_RIGHT:
					dir = Vector2i(1, 0)
				JOY_BUTTON_A:
					ok = true
				JOY_BUTTON_B, JOY_BUTTON_BACK, JOY_BUTTON_START:
					cancel = true
				JOY_BUTTON_LEFT_SHOULDER:
					step = -1
				JOY_BUTTON_RIGHT_SHOULDER:
					step = 1
		elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.7 \
				and (event.axis == JOY_AXIS_LEFT_X or event.axis == JOY_AXIS_LEFT_Y):
			if Time.get_ticks_msec() >= _stick_next:
				_stick_next = Time.get_ticks_msec() + 180
				if event.axis == JOY_AXIS_LEFT_X:
					dir = Vector2i(1 if event.axis_value > 0.0 else -1, 0)
				else:
					dir = Vector2i(0, 1 if event.axis_value > 0.0 else -1)
		else:
			if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
				get_viewport().set_input_as_handled()
			return
		get_viewport().set_input_as_handled()
		if cancel:
			RS.sfx("ui_move")
			_close()
		elif step != 0:
			if _chars.size() > 1 and _tab == "enhance":
				RS.sfx("ui_move")
				_ci = (_ci + step + _chars.size()) % _chars.size()
				_index = 0
				_scroll = 0
				_rebuild()
				_say("강화할 장비: %s  (%s)" % [String(PS.CHARS[_char()]["name"]), String(PS.CHARS[_char()]["job"])])
		elif dir.x != 0:
			RS.sfx("ui_move")
			_tab = "craft" if _tab == "enhance" else "enhance"
			_index = 0
			_scroll = 0
			_rebuild()
		elif dir.y != 0:
			var n: int = _rows.size()
			if n > 0:
				RS.sfx("ui_move")
				_index = (_index + dir.y + n) % n
				_fix_scroll()
		elif ok and _index < _rows.size():
			if _tab == "enhance":
				_enhance(_rows[_index])
			else:
				_craft(_rows[_index])

	func _fix_scroll() -> void:
		if _index < _scroll:
			_scroll = _index
		elif _index >= _scroll + ROWS:
			_scroll = _index - ROWS + 1
		_scroll = clampi(_scroll, 0, maxi(_rows.size() - ROWS, 0))

	func _deny(text: String) -> void:
		RS.sfx("ui_move", 0.6)
		_say(text, Color(1.0, 0.5, 0.45))

	# 망치질: 소리 + 불꽃 (pixelfx impacts/anvil-strike). 메뉴가 게임을 멈춰도 이 창 안에서 재생된다
	func _strike() -> void:
		RS.sfx("parry", 0.8, 0.0)
		RS.sfx("level_up", 1.3, -6.0)
		var spr: AnimatedSprite2D = RS.fx_make("anvil_strike", false, 0.75)
		if spr != null:
			spr.position = Vector2(ORIGIN.x + 836.0, ORIGIN.y + 196.0)
			_canvas.add_child(spr)
			spr.play()

	# 장비 하나를 다른 번호로 바꾼다 (가방 칸 또는 장착 칸)
	func _replace(src: Dictionary, new_id: String) -> void:
		if String(src["src"]) == "bag":
			_bag[int(src["idx"])] = new_id
		else:
			var gear: Dictionary = PS.gear_of(String(src["char"]))
			gear[String(src["key"])] = new_id
			_main._forge_refresh(String(src["char"]))

	func _enhance(row: Dictionary) -> void:
		var id: String = String(row["id"])
		var n: int = PS.plus_of(id) + 1
		if n > PS.PLUS_MAX:
			_deny("이미 최대(+%d)까지 강화했습니다" % PS.PLUS_MAX)
			return
		var cost: Dictionary = PS.PLUS_MATS[n - 1]
		var g: int = enhance_gold(id, n)
		if not PS.has_mats(cost):
			_deny("재료가 모자랍니다:  " + PS.mats_text(cost))
			return
		if _gold() < g:
			_deny("골드가 부족합니다  (%d G 필요)" % g)
			return
		var new_id: String = PS.plus_id(PS.base_id(id), n)
		if not PS.ensure_item(new_id):
			return
		PS.take_mats(cost)
		_main.add_gold(-g)
		_replace(row, new_id)
		_strike()
		_say("강화 성공!  %s" % String(PS.ITEMS[new_id]["name"]), Color(1.0, 0.85, 0.4))
		_rebuild()

	func _craft(row: Dictionary) -> void:
		var r: Dictionary = row["recipe"]
		var src: Dictionary = _find_input(String(r["in"]))
		if src.is_empty():
			_deny("바탕 장비가 없습니다:  " + String(PS.ITEMS[String(r["in"])]["name"]))
			return
		var cost: Dictionary = r["mats"]
		var g: int = craft_gold(String(r["out"]))
		if not PS.has_mats(cost):
			_deny("재료가 모자랍니다:  " + PS.mats_text(cost))
			return
		if _gold() < g:
			_deny("골드가 부족합니다  (%d G 필요)" % g)
			return
		var new_id: String = PS.plus_id(String(r["out"]), PS.plus_of(String(src["id"])))   # 강화 수치는 이어진다
		if not PS.ensure_item(new_id):
			return
		# 장착 중인 한손 무기가 양손 무기로 바뀌는데 방패를 들고 있으면 가방으로 보낸다
		var to_bag: bool = String(src["src"]) == "gear" and String(src["key"]) == "weapon" and PS.is_two_handed(new_id) \
			and String(PS.gear_of(String(src["char"])).get("shield", "")) != ""
		if to_bag and _bag.size() >= _bag_max:
			_deny("가방이 가득 찼습니다 (방패를 든 채로는 양손 무기를 쥘 수 없어 가방에 넣어야 해요)")
			return
		PS.take_mats(cost)
		_main.add_gold(-g)
		if to_bag:
			_replace(src, "")
			_bag.append(new_id)
		else:
			_replace(src, new_id)
		_strike()
		var where: String = "  (방패를 들고 있어 가방에 넣었습니다)" if to_bag else ""
		_say("제작 완료!  %s%s" % [String(PS.ITEMS[new_id]["name"]), where], Color(1.0, 0.85, 0.4))
		_rebuild()

	# ---------- 그리기
	func _stat_line(id: String) -> String:
		var parts := PackedStringArray()
		for k in STAT_NAMES.keys():
			var v: int = int(PS.ITEMS[id].get(k, 0))
			if v != 0:
				parts.append("%s %d" % [String(STAT_NAMES[k]), v])
		return "  ".join(parts)

	func _where(src: Dictionary) -> String:
		if src.is_empty():
			return "없음"
		if String(src["src"]) == "bag":
			return "가방"
		return "%s 장착" % String(PS.CHARS[String(src["char"])]["name"])

	func paint(c: Control) -> void:
		var vs: Vector2 = c.get_viewport_rect().size
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62))
		var panel := Rect2(ORIGIN, PANEL_SIZE)
		c.draw_rect(panel, Color(0.07, 0.04, 0.03, 0.98))
		c.draw_rect(panel, Color(0.85, 0.45, 0.2), false, 2.0)
		c.draw_string(font, ORIGIN + Vector2(24, 38), "대장간  -  대장장이 고드윈", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.7, 0.45))
		c.draw_string(font, ORIGIN + Vector2(0, 38), "%d G" % _gold(), HORIZONTAL_ALIGNMENT_RIGHT, PANEL_SIZE.x - 28.0, 24, Color(1.0, 0.85, 0.3))

		var tabs := [["enhance", "강화"], ["craft", "제작"]]
		for i in range(2):
			var r := Rect2(ORIGIN + Vector2(24 + i * 130, 56), Vector2(120, 34))
			var on: bool = _tab == String(tabs[i][0])
			c.draw_rect(r, Color(0.4, 0.18, 0.08) if on else Color(0.14, 0.09, 0.07))
			c.draw_rect(r, Color(1.0, 0.65, 0.35) if on else Color(0.4, 0.3, 0.22), false, 2.0)
			c.draw_string(font, r.position + Vector2(0, 24), String(tabs[i][1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18,
				Color(1, 0.95, 0.8) if on else Color(0.7, 0.65, 0.6))
		var sub: String = "◀ ▶ 탭 바꾸기"
		if _tab == "enhance":
			var kit: Dictionary = PS.CHARS[_char()]
			sub = "%s (%s)%s" % [String(kit["name"]), String(kit["job"]), "   ◀ Q / E ▶" if _chars.size() > 1 else ""]
		c.draw_string(font, ORIGIN + Vector2(300, 80), sub, HORIZONTAL_ALIGNMENT_LEFT, 220.0, 14, Color(1, 1, 1, 0.55))

		# 왼쪽 목록
		var lx: float = ORIGIN.x + 24.0
		var ly: float = ORIGIN.y + 104.0
		var lw: float = 470.0
		if _rows.is_empty():
			var empty_text: String = "강화할 장비가 없습니다" if _tab == "enhance" else "만들 수 있는 것이 없습니다"
			c.draw_string(font, Vector2(lx + 12, ly + 26), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.7, 0.75))
		for row_i in range(ROWS):
			var i: int = _scroll + row_i
			if i >= _rows.size():
				break
			var row: Dictionary = _rows[i]
			var id: String = String(row["id"])
			var r := Rect2(Vector2(lx, ly + float(row_i) * ROW_H), Vector2(lw, ROW_H - 4.0))
			var sel: bool = i == _index
			c.draw_rect(r, Color(0.32, 0.16, 0.08, 0.95) if sel else Color(0.1, 0.07, 0.06, 0.9))
			if sel:
				c.draw_rect(r, Color(1.0, 0.65, 0.35), false, 2.0)
			if not RS.draw_item_icon(c, id, r.position + Vector2(14, 15), 1):
				c.draw_rect(Rect2(r.position + Vector2(8, 9), Vector2(12, 12)), PS.rarity_color(id))
			var nm: String = String(PS.ITEMS[id]["name"])
			var tail := ""
			var col: Color = Color(0.95, 0.92, 0.85)
			if _tab == "enhance":
				if String(row["src"]) == "gear":
					nm = "[%s] %s" % [String(PS.EQUIP_LABELS.get(String(row["key"]), "")), nm]
				var n: int = PS.plus_of(id) + 1
				if n > PS.PLUS_MAX:
					tail = "최대"
					col = Color(1.0, 0.8, 0.4)
				else:
					var ok_e: bool = PS.has_mats(PS.PLUS_MATS[n - 1]) and _gold() >= enhance_gold(id, n)
					tail = "+%d  %d G" % [n, enhance_gold(id, n)]
					if not ok_e:
						col = Color(0.6, 0.56, 0.52)
			else:
				var rc: Dictionary = row["recipe"]
				var has_in: bool = not (row["src"] as Dictionary).is_empty()
				var ok_c: bool = has_in and PS.has_mats(rc["mats"]) and _gold() >= craft_gold(id)
				tail = "%d G" % craft_gold(id)
				if not ok_c:
					col = Color(0.6, 0.56, 0.52) if has_in else Color(0.42, 0.4, 0.4)
				if ok_c:
					nm = "● " + nm   # 지금 만들 수 있음
			c.draw_string(font, r.position + Vector2(28, 21), nm, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 16, col)
			c.draw_string(font, r.position + Vector2(0, 21), tail, HORIZONTAL_ALIGNMENT_RIGHT, lw - 12.0, 15, Color(1.0, 0.85, 0.35))
		if _scroll > 0:
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly - 4.0), "▲", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))
		if _scroll + ROWS < _rows.size():
			c.draw_string(font, Vector2(lx + lw * 0.5 - 6.0, ly + float(ROWS) * ROW_H + 10.0), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))

		# 오른쪽: 고른 것의 설명, 비용
		var dx: float = ORIGIN.x + 520.0
		var dy: float = ORIGIN.y + 104.0
		c.draw_rect(Rect2(Vector2(dx, dy), Vector2(356, 300)), Color(0.09, 0.06, 0.05, 0.9))
		if _index < _rows.size():
			if _tab == "enhance":
				_paint_enhance(c, _rows[_index], dx, dy)
			else:
				_paint_craft(c, _rows[_index], dx, dy)

		# 가진 재료 (아래)
		var my: float = dy + 304.0
		c.draw_string(font, Vector2(dx + 4, my + 14), "가진 재료", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.75, 0.5))
		for i in range(PS.MAT_ORDER.size()):
			var mk: String = String(PS.MAT_ORDER[i])
			var px: float = dx + [0.0, 76.0, 152.0, 254.0][i % 4]   # 이름이 긴 재료(뒤쪽 두 칸)는 넓게
			var py: float = my + 28.0 + float(int(i / 4.0)) * 24.0
			if not RS.draw_item_icon(c, "mat_" + mk, Vector2(px + 10, py + 6), 1):
				c.draw_circle(Vector2(px + 10, py + 6), 6.0, PS.MATERIALS[mk]["color"])
			var cnt: int = PS.mat_count(mk)
			c.draw_string(font, Vector2(px + 20, py + 11), "%s %d" % [String(PS.MATERIALS[mk]["name"]), cnt], HORIZONTAL_ALIGNMENT_LEFT, 56.0 if i % 4 < 2 else 82.0, 12,
				Color(0.92, 0.9, 0.85) if cnt > 0 else Color(0.5, 0.48, 0.46))

		c.draw_string(font, ORIGIN + Vector2(24, PANEL_SIZE.y - 46.0), "가방  %d / %d" % [_bag.size(), _bag_max], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.75, 0.75, 0.8))
		if _msg != "" and Time.get_ticks_msec() < _msg_until:
			c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 46.0), _msg, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 16, _msg_color)
		var hint: String = "↑↓ 고르기   ◀▶ 강화/제작   Enter / A  %s   Esc / B 닫기" % ("강화" if _tab == "enhance" else "제작")
		c.draw_string(font, ORIGIN + Vector2(0, PANEL_SIZE.y - 18.0), hint, HORIZONTAL_ALIGNMENT_CENTER, PANEL_SIZE.x, 14, Color(1, 1, 1, 0.5))

	# 재료/골드 비용을 줄마다 (모자라면 붉게)
	func _paint_cost(c: Control, cost: Dictionary, gold_need: int, x: float, y: float) -> float:
		for k in PS.MAT_ORDER:
			if not cost.has(k):
				continue
			var need: int = int(cost[k])
			var have: int = PS.mat_count(String(k))
			RS.draw_item_icon(c, "mat_" + String(k), Vector2(x + 10, y - 5), 1)
			c.draw_string(font, Vector2(x + 24, y), "%s  %d / %d" % [String(PS.MATERIALS[k]["name"]), have, need], HORIZONTAL_ALIGNMENT_LEFT, 300.0, 15,
				Color(0.6, 1.0, 0.6) if have >= need else Color(1.0, 0.5, 0.45))
			y += 22.0
		c.draw_string(font, Vector2(x + 24, y), "골드  %d G" % gold_need, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 15,
			Color(1.0, 0.85, 0.35) if _gold() >= gold_need else Color(1.0, 0.5, 0.45))
		return y + 22.0

	func _paint_enhance(c: Control, row: Dictionary, dx: float, dy: float) -> void:
		var id: String = String(row["id"])
		RS.draw_item_icon(c, id, Vector2(dx + 316, dy + 66), 3)
		c.draw_string(font, Vector2(dx + 14, dy + 34), String(PS.ITEMS[id]["name"]), HORIZONTAL_ALIGNMENT_LEFT, 280.0, 20, PS.rarity_color(id))
		var where: String = "가방" if String(row["src"]) == "bag" else "%s 장착 중" % String(PS.CHARS[String(row["char"])]["name"])
		c.draw_string(font, Vector2(dx + 14, dy + 56), where, HORIZONTAL_ALIGNMENT_LEFT, 280.0, 14, Color(0.75, 0.72, 0.68))
		var n: int = PS.plus_of(id) + 1
		if n > PS.PLUS_MAX:
			c.draw_string(font, Vector2(dx + 14, dy + 100), "최대(+%d)까지 강화한 장비입니다" % PS.PLUS_MAX, HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(1.0, 0.8, 0.4))
			return
		var next_id: String = PS.plus_id(PS.base_id(id), n)
		PS.ensure_item(next_id)
		var y: float = dy + 100.0
		c.draw_string(font, Vector2(dx + 14, y - 10.0), "+%d 로 강화하면" % n, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 15, Color(1.0, 0.75, 0.5))
		y += 14.0
		for k in STAT_NAMES.keys():
			var a: int = int(PS.ITEMS[next_id].get(k, 0))
			var b: int = int(PS.ITEMS[id].get(k, 0))
			if a == b:
				continue
			c.draw_string(font, Vector2(dx + 14, y), "%s   %d  →  %d   (+%d)" % [String(STAT_NAMES[k]), b, a, a - b], HORIZONTAL_ALIGNMENT_LEFT, 330.0, 15, Color(0.5, 1.0, 0.55))
			y += 21.0
		y += 8.0
		c.draw_string(font, Vector2(dx + 14, y), "필요한 것", HORIZONTAL_ALIGNMENT_LEFT, 300.0, 14, Color(1.0, 0.75, 0.5))
		_paint_cost(c, PS.PLUS_MATS[n - 1], enhance_gold(id, n), dx + 14.0, y + 22.0)

	func _paint_craft(c: Control, row: Dictionary, dx: float, dy: float) -> void:
		var id: String = String(row["id"])
		var r: Dictionary = row["recipe"]
		var src: Dictionary = row["src"]
		RS.draw_item_icon(c, id, Vector2(dx + 316, dy + 66), 3)
		c.draw_string(font, Vector2(dx + 14, dy + 34), String(PS.ITEMS[id]["name"]), HORIZONTAL_ALIGNMENT_LEFT, 280.0, 20, PS.rarity_color(id))
		c.draw_string(font, Vector2(dx + 14, dy + 56), _kind(id), HORIZONTAL_ALIGNMENT_LEFT, 280.0, 14, Color(0.75, 0.72, 0.68))
		c.draw_string(font, Vector2(dx + 14, dy + 80), _stat_line(id), HORIZONTAL_ALIGNMENT_LEFT, 280.0, 13, Color(0.85, 0.9, 1.0))
		var it: Dictionary = PS.ITEMS[id]
		var y: float = dy + 102.0
		var wel: String = PS.weapon_element(id)
		if wel != "":   # 지팡이·완드의 속성 기술
			c.draw_string(font, Vector2(dx + 14, y), PS.element_text(wel), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, PS.ELEMENT_COLORS[wel])
			y += 18.0
		if wel == "" and it.has("ranged"):
			c.draw_string(font, Vector2(dx + 14, y), "원거리 공격(K)이 바뀝니다 (리젤은 지팡이 속성)", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, Color(0.8, 0.7, 1.0))
			y += 18.0
		elif it.has("status"):
			c.draw_string(font, Vector2(dx + 14, y), "공격 시 가끔 %s" % String(PS.STATUS_LABELS.get(String(it["status"]), "")), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, Color(0.6, 1.0, 0.6))
			y += 18.0
		elif it.has("holy"):
			c.draw_string(font, Vector2(dx + 14, y), "성스러움 약점 공격", HORIZONTAL_ALIGNMENT_LEFT, 330.0, 13, Color(1.0, 0.95, 0.7))
			y += 18.0
		y += 10.0
		c.draw_string(font, Vector2(dx + 14, y), "필요한 것", HORIZONTAL_ALIGNMENT_LEFT, 300.0, 14, Color(1.0, 0.75, 0.5))
		y += 24.0
		var in_name: String = String(PS.ITEMS[String(r["in"])]["name"])
		RS.draw_item_icon(c, String(r["in"]), Vector2(dx + 24, y - 5), 1)
		var have_in: bool = not src.is_empty()
		var in_text: String = "%s  (%s)" % [in_name, _where(src)]
		if have_in and PS.plus_of(String(src["id"])) > 0:
			in_text = "%s +%d  (%s, 강화 이어짐)" % [in_name, PS.plus_of(String(src["id"])), _where(src)]
		c.draw_string(font, Vector2(dx + 38, y), in_text, HORIZONTAL_ALIGNMENT_LEFT, 310.0, 15, Color(0.6, 1.0, 0.6) if have_in else Color(1.0, 0.5, 0.45))
		y += 22.0
		_paint_cost(c, r["mats"], craft_gold(id), dx + 14.0, y)

	func _kind(id: String) -> String:
		var it: Dictionary = PS.ITEMS[id]
		var s: String = String(PS.SLOT_LABELS.get(String(it["slot"]), String(it["slot"])))
		if it.has("wtype"):
			s += " / " + String(PS.WTYPE_LABELS.get(String(it["wtype"]), ""))
		elif it.has("atype"):
			s += " / " + String(PS.ATYPE_LABELS.get(String(it["atype"]), ""))
		if PS.is_two_handed(id):
			s += " (양손)"
		return s


# ================================================================ 모바일 터치 조작
# 휴대폰·태블릿(터치 화면)에서 1번 플레이어를 움직이는 화면 버튼.
# 버튼을 누르면 1번 플레이어의 키보드 키를 누른 것과 똑같은 입력을 만들어 보낸다
# (Input.parse_input_event). 그래서 게임 조작과 모든 메뉴(위아래 W/S, 확인 J, 뒤로 K)가 그대로 움직인다.
# PC 에서는 숨어 있다가 화면을 터치하면 나타난다.
class TouchPad extends CanvasLayer:
	const PS := preload("res://scripts/player.gd")
	const PAD_R := 108.0          # 방향 패드 반지름
	const PAD_DEAD := 20.0        # 가운데 이만큼은 방향 없음
	const ALPHA := 0.42
	var _font: Font
	var _canvas: Control
	var _touches: Dictionary = {}   # 손가락 번호 -> 버튼 id ("pad" 는 방향 패드)
	var _held: Dictionary = {}      # 지금 누르고 있는 키 코드 -> true
	var _pad_dir: Vector2 = Vector2.ZERO
	var _pad_touch: Vector2 = Vector2.ZERO
	var _shown: bool = false

	func _init() -> void:
		layer = 70   # 모든 메뉴보다 위
		process_mode = Node.PROCESS_MODE_ALWAYS   # 메뉴로 게임이 멈춰 있어도 눌린다

	func build(font: Font) -> void:
		_font = font
		_canvas = Control.new()
		_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_canvas)
		_canvas.draw.connect(_paint)
		_shown = OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
		visible = _shown

	# 버튼 목록: [id, 글자, 가운데, 반지름, 동작 이름 또는 키 코드]
	func _buttons() -> Array:
		var s: Vector2 = get_viewport().get_visible_rect().size
		var w: float = s.x
		var h: float = s.y
		var list: Array = [
			["jump", "점프", Vector2(w - 92, h - 92), 54.0, "jump"],
			["attack", "공격", Vector2(w - 212, h - 70), 50.0, "attack"],
			["dodge", "회피", Vector2(w - 92, h - 214), 42.0, "dodge"],
			["skill", "원거리", Vector2(w - 206, h - 188), 40.0, "skill"],
			["sub", "서브", Vector2(w - 318, h - 54), 34.0, "sub"],
			["interact", "행동", Vector2(w - 312, h - 146), 34.0, "interact"],
			["item", "물약", Vector2(w - 86, h - 320), 32.0, "item"],
			["item_next", "물약▶", Vector2(w - 168, h - 290), 28.0, "item_next"],
			["switch", "교체", Vector2(64, h - 296), 32.0, "switch"],
		]
		# 위쪽 가운데 작은 메뉴 줄
		var tops: Array = [["메뉴", KEY_ESCAPE], ["지도", KEY_M], ["가방", KEY_I], ["상태", KEY_TAB],
			["일기", KEY_B], ["도감", KEY_N], ["업적", KEY_H]]
		var bw := 58.0
		var x0: float = w * 0.5 - bw * float(tops.size()) * 0.5
		for i in tops.size():
			list.append(["top%d" % i, tops[i][0], Vector2(x0 + bw * (float(i) + 0.5), 20.0), -1.0, tops[i][1]])
		return list

	func _pad_center() -> Vector2:
		var s: Vector2 = get_viewport().get_visible_rect().size
		return Vector2(150.0, s.y - 150.0)

	func _hit(b: Array, pos: Vector2) -> bool:
		var c: Vector2 = b[2]
		var r: float = b[3]
		if r < 0.0:   # 위쪽 네모 버튼
			return absf(pos.x - c.x) < 28.0 and absf(pos.y - c.y) < 20.0
		return pos.distance_to(c) < r + 10.0

	func _code_of(b: Array) -> int:
		var v = b[4]
		if v is String:
			return PS.key_for(1, String(v))
		return int(v)

	func _send(code: int, down: bool) -> void:
		if down == _held.has(code):
			return
		if down:
			_held[code] = true
		else:
			_held.erase(code)
		var ev := InputEventKey.new()
		ev.keycode = code as Key
		ev.physical_keycode = code as Key
		ev.pressed = down
		Input.parse_input_event(ev)

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if not _shown:
				_shown = true
				visible = true
			var t := event as InputEventScreenTouch
			if t.pressed:
				_touch_down(t.index, t.position)
			else:
				_touch_up(t.index)
		elif event is InputEventScreenDrag:
			var d := event as InputEventScreenDrag
			if String(_touches.get(d.index, "")) == "pad":
				_pad_move(d.position)
		elif event is InputEventKey and _shown and not OS.has_feature("mobile"):
			# PC 에서 진짜 키보드를 쓰면 다시 숨긴다 (우리가 만든 입력은 device 가 같아 구분이 안 되므로 눌린 키로 판단)
			var k := event as InputEventKey
			if k.pressed and not _held.has(int(k.physical_keycode)) and _touches.is_empty():
				_shown = false
				visible = false

	func _touch_down(idx: int, pos: Vector2) -> void:
		if pos.distance_to(_pad_center()) < PAD_R + 40.0:
			_touches[idx] = "pad"
			_pad_move(pos)
			get_viewport().set_input_as_handled()
			return
		for b in _buttons():
			if _hit(b, pos):
				_touches[idx] = String(b[0])
				_send(_code_of(b), true)
				get_viewport().set_input_as_handled()
				_canvas.queue_redraw()
				return

	func _touch_up(idx: int) -> void:
		if not _touches.has(idx):
			return
		var id: String = String(_touches[idx])
		_touches.erase(idx)
		if id == "pad":
			_pad_touch = Vector2.ZERO
			_set_dir(Vector2.ZERO)
		else:
			for b in _buttons():
				if String(b[0]) == id:
					# 같은 키를 다른 손가락이 누르고 있으면 떼지 않는다
					var still := false
					for other in _touches.values():
						if String(other) == id:
							still = true
					if not still:
						_send(_code_of(b), false)
		get_viewport().set_input_as_handled()
		_canvas.queue_redraw()

	func _pad_move(pos: Vector2) -> void:
		var v: Vector2 = pos - _pad_center()
		_pad_touch = v.limit_length(PAD_R)
		var dir := Vector2.ZERO
		if v.length() > PAD_DEAD:
			var n: Vector2 = v.normalized()
			# 8방향: 비스듬히 누르면 두 키를 함께 누른다
			if n.x > 0.38:
				dir.x = 1.0
			elif n.x < -0.38:
				dir.x = -1.0
			if n.y > 0.38:
				dir.y = 1.0
			elif n.y < -0.38:
				dir.y = -1.0
		_set_dir(dir)
		_canvas.queue_redraw()

	func _set_dir(dir: Vector2) -> void:
		_pad_dir = dir
		_send(PS.key_for(1, "left"), dir.x < 0.0)
		_send(PS.key_for(1, "right"), dir.x > 0.0)
		_send(PS.key_for(1, "up"), dir.y < 0.0)
		_send(PS.key_for(1, "down"), dir.y > 0.0)
		_canvas.queue_redraw()

	# 앱이 뒤로 가거나 창이 바뀌면 눌린 키를 모두 뗀다
	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
			release_all()

	func release_all() -> void:
		_touches.clear()
		_pad_touch = Vector2.ZERO
		for code in _held.keys():
			_send(int(code), false)
		_pad_dir = Vector2.ZERO
		if _canvas != null:
			_canvas.queue_redraw()

	func _paint() -> void:
		var pc: Vector2 = _pad_center()
		var line := Color(1, 1, 1, ALPHA)
		var fill := Color(0.08, 0.06, 0.12, ALPHA * 0.8)
		var lit := Color(1.0, 0.84, 0.45, 0.55)
		# 방향 패드
		_canvas.draw_circle(pc, PAD_R, fill)
		_canvas.draw_arc(pc, PAD_R, 0.0, TAU, 48, line, 2.0)
		for a in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var on: bool = (a.x != 0.0 and a.x == _pad_dir.x) or (a.y != 0.0 and a.y == _pad_dir.y)
			var tip: Vector2 = pc + a * (PAD_R - 22.0)
			var side: Vector2 = Vector2(-a.y, a.x) * 14.0
			_canvas.draw_colored_polygon(PackedVector2Array([tip + a * 12.0, tip - a * 8.0 + side, tip - a * 8.0 - side]),
				lit if on else line)
		_canvas.draw_circle(pc + _pad_touch, 30.0, Color(1, 1, 1, ALPHA * 0.6))
		# 버튼
		var pressed: Dictionary = {}
		for v in _touches.values():
			pressed[String(v)] = true
		for b in _buttons():
			var c: Vector2 = b[2]
			var r: float = b[3]
			var on: bool = pressed.has(String(b[0]))
			var txt: String = String(b[1])
			var fs: int = 18 if r >= 40.0 else 15
			if r < 0.0:
				var rect := Rect2(c - Vector2(27, 17), Vector2(54, 34))
				_canvas.draw_rect(rect, lit if on else fill)
				_canvas.draw_rect(rect, line, false, 1.5)
				fs = 14
			else:
				_canvas.draw_circle(c, r, lit if on else fill)
				_canvas.draw_arc(c, r, 0.0, TAU, 40, line, 2.0)
			if _font != null:
				var tw: float = _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				_canvas.draw_string(_font, c + Vector2(-tw * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					Color(1, 1, 1, 0.85))

	func _process(_delta: float) -> void:
		if visible and _canvas != null and not _touches.is_empty():
			_canvas.queue_redraw()
