# 그림자 성 (Shadow Castle) — 세션 인계 문서

새 세션은 이 파일과 `DEVLOG.md`, `README.md`를 먼저 읽고 이어서 작업하세요.

## 프로젝트
- 혼자 하는 PC 2D 메트로바니아(주인공 4명을 Q로 바꿔 가며 씀. 2P 참가·코옵은 2027-01-03에 뺌) (악마성 + 이스 + 테일즈), 다크 판타지 도트 스타일(현재는 코드로 그린 도형 플레이스홀더), 스팀 출시 목표
- 엔진: Godot 4.7, GDScript. 사용자는 한국어 사용, 바이브 코딩(고도 에디터를 직접 다루지 않음)
- 사용자 PC 프로젝트 경로: `C:\Users\USER\OneDrive\Desktop\sexfolder\goy\새-게임-프로젝트` (이 저장소와 같은 구조)

## 작업 규칙
- AI는 고도를 실행할 수 없음. 항상 "고도에서 실행해 보지 못했다"고 밝히고, 정적 검증만 함 (괄호 균형, 탭 들여쓰기, `:=` Variant 추론 위험)
- GDScript는 **탭 들여쓰기**. Variant가 나오는 곳은 `:=` 대신 명시 타입 또는 타입 없는 `var`
- 스크립트 파일 세트 고정: main.gd, player.gd, enemy.gd, boss.gd, room.gd, rooms_data.gd. 새 스크립트 파일은 만들지 않음
- 고도 에디터에서 스크립트 탭이 열려 있으면 외부 변경을 이전 내용으로 덮어씀. 수정 후 "탭을 닫고 다시 불러오세요"라고 안내하고, 커밋 후 파일 크기로 반영 여부 확인
- 사용자 설명은 한국어, 요청 하나씩 구현 후 간단히 보고

## 구조
- `scripts/rooms_data.gd`: 방 데이터 55개. 문자열 지도(48x22, 보스방 40폭). 문자: `#` 벽 `.` 빈칸 `P` 시작 `l/r` 가장자리 도착 `S` 저장 `W` 워프 `E/e/a` 적 `B` 보스 `g/G` 문 `M` 봉인 `L` 잠금 `b` 보르크가 부수는 벽 `x` 누구나 부수는 벽 `O` 아르덴 화살 과녁 벽 `R` 리젤 봉인 룬 벽 `Y` 이안 비밀 손잡이 벽 `C` 상자 `H` 조각 `D/J` 오브 `U/V` 벽 타기/슬라이드 오브 `Q` 갈고리 사슬 오브 `o` 갈고리 고리 `N` 심연 잠수 오브 `v` 깊은 물(잠수 능력 없으면 떠밀려 올라옴) `n` 사슬 셔터(쇠판 벽, 132px 안의 고리 `o`에 갈고리를 걸면 뜯겨 열림, 세이브 키는 숨은 벽과 같은 `방:b열_행`) `1`–`9` 문 `=` 얇은 발판 `-` 난간 발판 `/` `\` 계단(지도 문자열에서는 `\\`) `f` 가짜 벽 `T` 숨겨진 상자(`secrets` 목록) `Z` 그림자 장막(대시로만 통과) `^` 가시 `K` 떨어지는 천장 `m`+`_` 움직이는 가로 발판과 길 `k`+`:` 움직이는 세로 발판과 길 `~` 독 늪 `w` 물(지나갈 수 있지만 느림, 보스 B가 물 옆이면 B 칸도 물) `j` 금 간 바닥(내려찍기로 무너짐) `h` 기도 자리 상자 `t` 전멸 상자
  - 방 키: name, kind("hub"), zone, enemy, boss, unlock, pos, exits, doors, chests, secrets, hints, intro, outro, map, (선택) pool/ranged/elite(이 방의 E/a/e 적), bgm(이 방 곡), minion(보스가 부르는 졸개), kneel/purge(h/t 상자 아이템), bg(이 방만 쓰는 배경 그림 이름 → `assets/bg/<이름>_far.png`/`_mid.png`, 없으면 구역 배경)
  - 월드는 뱀 모양 행 배치. 시작: room1(0,0) → tut1 → tut2 → rest0(허브) → tut3 → boss1(5,0)
- `scripts/room.gd`: 방 그리기/충돌/안내문(`hints`)
  - 숨은 상자 감추기: `f` 가짜 벽과 `T`가 든 작은 막힌 구멍(벽/`f`/`b`/`Z`로 둘러싸인 빈칸 24칸 이하, `_cover_secret_pockets`)은 드러나기 전 FakeCover 노드(z 4)가 진짜 벽과 똑같이 덮어 그림(상자·사람도 가려짐). 닿으면 이어진 칸 전체가 드러남. 숨은 벽(`SECRET_WALLS`: b 보르크 무거운 근접 2타, x 누구나 아무 공격 2타, O 아르덴 화살 1발, R 리젤 마법탄 1발, Y 이안 옆에서 E)도 보통 벽과 똑같이 그리고, 여는 캐릭터가 `SECRET_SENSE`(136px, x는 절반) 안에 오면 작은 표시(금/과녁/룬/손잡이)가 보임. 붙은 같은 종류는 한꺼번에 열림(`open_wall_group`). 맞는 판정은 player.gd `_hit_in_box`와 Wave 벽 충돌에서 `hit_by(공격자, heavy, ranged)`. 세이브 키는 종류와 상관없이 `방:b열_행`. 리젤 순간이동(`_cast_blink`)은 숨은 벽 앞에서 멈춤(벽 너머로 못 감, 보통 `#` 벽은 그대로 넘음). 협동 금고(여러 캐릭터를 Q로 바꿔 가며 차례로 열어야 하는 숨은 상자): bar1 오른쪽 위(이안 Y → 리젤이 `##` 두 칸 벽 순간이동 → 아르덴 O → 보르크 b, 생명의 결정), throne1 왼쪽 위 탑(아르덴 O → 굴뚝 벽 타기(이안 또는 벽 타기 능력) → 리젤 R → 보르크 b, 불사조 부적), lib1 오른쪽(누구나 x → 보르크 b → 리젤 R → 이안 Y, 마나의 결정). 안쪽은 `f`로 채워 바깥에서는 통짜 벽으로 보임. 숨은 상자 보상 등급(2026-12-12): 1~2구역 가짜 벽 상자는 쓸만한 1~2단계, 3~5구역 2~3단계, 6구역 4단계 방어구, 7구역 7구역 무기·반지, 8구역 전설. 캐릭터 벽·장막·능력 게이트처럼 어렵게 얻는 상자는 한 단계 위, 협동 금고: bar1·throne1은 전설(이클립스 귀걸이·타이탄 클리버), lib1은 5구역이라 7구역급 공허의 지팡이(2026-12-13). 4단계·7구역·전설 장비는 PR 34 ITEMS에 있으니 PR 34가 먼저 병합돼야 함. 부서지거나 드러날 때 `wall_crumble` 이펙트(pixelfx ice/ice-shatter 돌 색)
  - 얇은 발판은 충돌 층 8(한쪽 방향), 플레이어·적 collision_mask = 1|8. 플레이어는 S+점프로 발판 아래로 내려감(`_drop_time`). floor_max_angle 50도·floor_snap 18
  - 계단(2026-12-18 다시 씀): `/`(오른쪽으로 올라감) `\`(왼쪽으로) 칸을 비스듬히 이어 놓음. 맨 아래 칸은 바닥(또는 발판) 위, 맨 위 칸 바로 옆(올라가는 쪽) 같은 줄에 벽/발판 = 층계참. room.gd `_build_stairs`가 45도 한쪽 방향 경사면(계단 층 `STAIR_LAYER` 32, 경사만큼 돌린 얇은 직사각형)을 만들고, player.gd `_update_stair_mask`/`_stair_wants`가 캐릭터마다 켜고 끔: 아래 끝에서 W를 누르면 올라탐, 안 누르면 계단 밑으로 지나감, 위 끝에서 걸어 나가면 저절로 내려옴, 위에서 떨어지면 내려앉음, 아래에서 점프하면 뚫고 올라옴, S+점프로 내려감. 적은 계단을 안 밟음(밑으로 다님). 그림 `_draw_stairs`(뾰족 아치가 새겨진 받침 띠 + 디딤돌 + 난간). 미궁 뒤집기는 `/`↔`\` 바꿈. 지금: tut3(안내 "W : climb the stairs")·hall1(큰 계단 4)·lib1(계단 4)
  - 숨은 상자 자리(2026-12-19 사용자 요청 "너무 눈에 띈다, 적당한 두께의 벽 속에 넣어라"): 천장·구석에 따로 튀어나온 상자 덩어리를 두지 말 것. 옆벽을 바깥 벽 포함 4칸 두께(안쪽 3칸)로 천장부터 13행 근처까지 내리고, 그 안에 `여는 면(O/x/b/Y/R/Z/f) + 빈칸 + T` 2줄 구멍을 넣음(T는 구멍 아랫줄, 발판은 여는 면 앞까지 이어 붙임). 벽 기둥이 지나가는 발판은 3칸 이상 남게 자름. 25개 방(room1·tut2·tut3·cata2·clock1·pris1·pris2·wall1·wall2·royal1·throne1·royal3·royal4·loop0a~5a·aq4·sky2·sky3·lib1 왼쪽)이 이 모양. lib1 오른쪽·bar1 협동 금고는 그대로(위만 얇은 벽), lib2는 천장 쪽 두꺼운 띠, bar3·wall1의 `j`는 바닥 줄 아래 구멍
  - 숨은 상자 더 감추기(2026-12-26, 사용자 "숨긴 곳이 티 나고 너무 먹기 쉽다"): 걸어 들어가기만 하면 열리던 `f` 가짜 벽 상자 20곳(room1·tut2·hall1·hall2·cata1·cata2·clock2·wall2·royal3·loop0b~5b·aq1~3·sky1·sky4)을 모두 바닥 밑 금 간 칸으로 옮김: 바닥 줄(19행) `jj` + 그 아래 20행 `..T.`(내려찍기로 깨고 떨어지면 상자, 금 표시는 68px 안에서만). 자리는 방 이름 시드로 문·입구·석상·가시·늪·계단 밑동·시련 제단에서 떨어진 곳. 옛 구멍은 벽으로 메우고 벽에서 튀어나와 보이던 덩어리(aq1~3·sky1·sky4·loopNb 오른쪽 위·hall2·cata1 오른쪽 위·wall2/cata2 바닥 둔덕)는 없앰. 이단 점프 재방문 상자(tut2 왼쪽·tut3 오른쪽 아래)와 캐릭터 벽 상자(O/x/b/R/Y/Z)는 그대로. T 순서가 바뀐 방은 secrets 목록도 행 우선 순서로 다시 맞춤(옛 세이브의 숨은 상자 기록이 한두 개 어긋날 수 있음)
  - 벽 기둥 없애기(2026-12-26 밤, 사용자 "상자 도트가 벽 끝에 비친다, 숨긴 곳이 뻔하고 필요 없이 맵만 메운다"): 옆벽 4칸 기둥 속 캐릭터 벽 상자 21곳(tut3·cata2·clock1·lib1 왼쪽·pris1·pris2·wall1·wall2·throne1 오른쪽·royal1·royal3·royal4·loop0a 오른쪽 위·loop1a~5a·aq4·sky2·sky3)의 기둥을 걷어내 바깥 벽 1칸으로 되돌리고, 상자는 모두 바닥 밑 금 간 칸(`jj` + `..T.`)으로 옮김(lib1은 위쪽 4칸 틀도 1칸으로). 남은 벽 속 상자: 협동 금고 bar1·throne1 왼쪽·lib1 오른쪽, 이단 점프·벽 타기·대시 게이트(tut1·rest1·hall1·tut2·tut3 오른쪽 아래·loop0a 왼쪽 아래·lib2 위). 그래서 VAULT_KEYS는 bar1:T0·throne1:T0·lib1:T0. 상자 그림(41px)이 칸보다 넓어 옆 진짜 벽 위로 삐져나오던 것은 room.gd `draw_fake_cover`가 숨은 구멍 둘레 8칸의 `#`도 덮개에서 다시 그려 막음. lib1 계단 위에 붙어 있던 상자 발판은 25~28열로 옮김
  - 천장 구멍 고침(2026-12-27, 사용자 "아무것도 없는데 왜 뚫어 뒀냐"): hall2·cata1의 슬라이드 게이트 입구(2칸 구멍)가 처음 만들 때부터 실수로 천장 줄(0행)에 들어가 있었고, 19행 통로는 위가 트인 도랑이라 슬라이드 없이도 들어갔음. 0행은 막고, 입구는 19행(hall2 11~12열, cata1 28~29열), 1칸 높이 통로와 상자는 20행으로 내림. cata1 secrets 순서 [relic_gravelight, mp_up]
  - 숨은 유물(2026-12-26, 사용자 "상자에서 얻는 건 진짜 희귀한 고유 아이템"): 숨은 상자 41곳의 평범한 장비를 상자 전용 고유 장비 `relic_*` 41종으로 바꿈(player.gd ITEMS "relic": true, drop 0, 상점 X, 청록 등급 `rarity_color`, 설명 칸 "숨은 유물" 줄). 능력치는 그 구역 장비의 약 1.25배 + 특수 하나(상태 이상·성스러움·등불 2·원거리 구슬). 아이콘 `assets/items/hd/relic_*.png`는 바탕 장비 HD 아이콘 색을 돌리고 청록 테두리·반짝임을 얹은 것. 전설 금고(bar1·throne1·royal1·royal3·royal4)와 생명/마나 결정은 그대로
  - 조건 숨은 상자(2026-12-18, room.gd "조건 상자"): `h` 기도 자리(바닥의 희미한 십자 `SecretMark`, 그 위에서 S를 `KNEEL_TIME` 1.6초 누르면 player.gd `is_kneeling` → 나타남, 아이템 방 키 "kneel") · `t` 전멸 상자(그 방 적을 다 잡으면 나타남, 방 키 "purge"). 둘 다 `secret_appear` 신호 → main `_on_cond_secret`, pixelfx `curse_purify` 빛기둥, 세이브 키 `방:h0`·`방:t0`(T 번호와 따로라 T 순서 걱정 없음), 지도 숨은 상자 수에 들어감. 시련 방(적을 치움)에는 `t`를 넣지 말 것. `j` 금 간 바닥(SECRET_WALLS "plunge"): 누구나 공중 S+공격(내려찍기)으로 1번에 무너짐, 가까우면 금 표시, 아래 막힌 구멍(벽/j로 둘러싼 T)이 드러남. 지금: tut3 h(안내 있음)·royal3 h · hall1 t·cata1 t · bar3 j(화약고 뚜껑)·wall1 j(유골함)
  - 방 꾸밈(2026-12-19, room.gd "방 꾸밈" 구역 `_build_decor`, 사용자 "맵이 휑하다"): 지도 문자 없이 방 이름 시드로 자동 배치(보스방 제외). 바닥 배경(부서진 기둥·기사 석상·잔해·해골·무기 걸이·항아리·책 더미, 밟지 않음, z -3, 조금 어둡게), 바닥 장애물(무너진 석재·석관·쓰러진 기둥, StaticBody 층 1, 1칸 높이라 뛰어 올라섬, 방마다 2~3개, 휴식처·결투장 X, 둘레 3칸·위 6줄 안에 `#` 벽이 있으면 안 둠 = 능력 게이트를 디딤돌로 못 넘게), 천장(샹들리에+pixelfx candle 불꽃·철창·깃발, 흔들림 `DecorChain`)·거미줄, 캐릭터 앞 어두운 쇠사슬(z 20). 구역별 목록 `DECOR_ZONE_FLOOR`/`DECOR_ZONE_SOLID`, 돌 색은 구역 벽 그림 평균 색으로 물들임(`_decor_zone_tint`). 문·입구·석상·상자·적·안내문·함정·계단 밑·숨은 벽 둘레와 main `_decor_avoid_cells`(일기장·시련 제단/룬/적 자리·NPC)는 비움. 그림 `python3 tools/make_decor.py` → `assets/decor/<이름>.png`(2배). 시험용 `decor_spots`
  - 발판 배치(2026-12-20, 사용자 "발판이 재미있게 뛰어 다닐 구조가 아니다", "문이 붕 떠 있다"): 본편 방 43개(휴식처·보스방·곁방 14·hall1·lib1·chaoswell 제외)의 똑같은 `#####` 블록 줄을 걷어내고 높이·길이·간격이 다른 발판(`=` 판자, `-` 난간, 1줄 `###` 돌 블록, 17개 방은 바닥에서 올라가는 계단 + 층계참)을 양쪽에서 지그재그로 꼭대기까지 오르게 다시 놓음. 상자·조각·오브·적·숨은 벽 앞·일기장·시련 룬·NPC를 받치는 발판, 벽에 붙은 발판, 안내문 둘레 발판은 그대로. 검사 기준: 한 번 점프 위 3칸·옆 3~5칸, 이단 점프 위 7칸으로 닿는 곳이 바뀌지 않음(능력 게이트를 발판으로 못 넘음). 문 숫자 바로 아래는 반드시 바닥(`#`)이어야 함(cata1 문 2를 구덩이 위에서 41열로 옮김). 얇은 발판 그림은 배경과 헷갈리지 않게 밝은 윗면·그림자·양 끝 마개
  - 점프 높이 약 120px(3.75칸): 발판끼리 세로 3칸, 가로 4칸 이내로 배치. 보스방에는 발판을 넣지 않음
  - (옛 기록) 쐐기 계단은 2026-12-10에 길을 막아서 뺐다가 2026-12-18에 위 방식으로 되살림. 언덕 아래 숨은 상자는 `f` 가짜 벽 두 줄로 감쌈(room1·wall2)
- `scripts/player.gd`: 캐릭터 4종, 아이템/장비/능력치, 원거리(RANGED), 콤보와 방향 전환
  - 무기 종류별 공격 `WEAPON_STYLES`(reach/speed/dmg/knock/up/fx/armor/breaker/crit/proj_*): 캐릭터 공격 데이터는 start 무기 종류 기준, 다른 종류는 비율로 바꿈. 피해 배율은 기술 피해와 공격력 둘 다에 곱함(`style_mult`/`_styled_power`, 2026-12-15)(`_styled_attack`, 마법 기술은 `"spell": true`면 리치 고정). 스프라이트 `player_<캐릭터>_<무기종류>.png`(make_sprites.py `GRIPS`/`CHAR_WEAPONS`, 없으면 `player_<캐릭터>.png`). 무기 종류별 시트는 프레임 96x96(`GRIP_F`, 큰 무기가 안 잘리게, 가운데 정렬이라 코드는 그대로), 무기 크기는 리치 순서에 맞춤(GRIPS `over`의 wlen 등: 단검 7·완드 8·검 13·둔기 14·도끼 19·지팡이 22·대검 26, 2026-12-14). 무기 아이템마다 다른 그림 `player_<캐릭터>_<아이템 번호>.png`(make_sprites.py `WEAPON_LOOKS`: 색·모양은 make_items.py 아이콘과 맞춤, 강화품 +N은 원래 번호 그림). player.gd `_update_sprite`가 아이템 시트 → 무기 종류 시트 → 캐릭터 시트 순으로 찾음. 새 무기를 ITEMS에 넣으면 WEAPON_LOOKS에도 추가. 이펙트 cleave(대검)/staff_sweep(지팡이)/smash(둔기)/thrust 작게(단검)
  - 캐릭터 색 바꾸기(2026-12-16): player.gd "캐릭터 색 바꾸기" 구역. `PALETTE_SLOTS`(캐릭터별 옷 main·둘째 sub 원래 색 hex, make_sprites.py CHARS 색과 같음)를 팔레트 셰이더(`PALETTE_SHADER`, 정확한 색 찾아 바꾸기, 최대 16색)로 바꿈 → 무기 아이템 시트까지 모두 적용. `PALETTES` 8종(기본·진홍·숲·하늘 + 업적 해금 칠흑 BOSS_KNIGHT·백은 ENDING_NORMAL·황금 ALL_BOSSES·그림자 왕 NG_START, 캐릭터별 덮어쓰기 키). `COLORS`(캐릭터 → 번호)는 settings.cfg [colors]에 저장(세이브와 따로), `ACH_DONE` = main `_ach`. 인벤토리 C / 패드 Back으로 바꾸고 가운데에 고른 색 도트 미리보기(InvMenu `_preview`). make_sprites.py에서 옷 색을 바꾸면 PALETTE_SLOTS도 고칠 것
- `scripts/enemy.gd`: 몬스터 종류(KINDS). `jumper: true`인 것만 점프 추격 (도적/구울/죄수/가고일)
  - 맵 확장 몬스터: shieldbearer(ai shield, 정면 공격 1/6 피해, 4번 막으면 방패가 튕겨 나감, 느리게 돌아섬), bat(ai bat, 천장에 매달렸다 내리꽂음, 시트 예고 행 = 매달림), specter(ai specter, 벽 통과·`_fade`로 흐려지면 무적), dread_knight(ai dread, 정예용, 내려찍기 + 땅 타는 충격파 `Bolt.ground`, 돌진). `sprite_scale` 키로 그림 크기. 이펙트 shield_block/dread_slam/dread_flame (pixelfx)
- `scripts/boss.gd`: 보스 AI와 8가지 스타일. 상단 튜닝 상수 HP_MULT 1.9, COOLDOWN_MULT 0.7, RECOVER_MULT, PHASE_TEMPO, CHAIN_CHANCE. 첫 보스(`EASY_BOSSES` knight)를 뺀 보스는 강화 배율 HARD_HP 1.3·HARD_DMG 1.25·HARD_TEMPO 1.1·HARD_COOLDOWN 1.02(2026-12-15 0.85에서 늘림)·HARD_IDLE 1.2(기술 사이 쉬는 시간)·HARD_RECOVER 0.8·HARD_CHAIN +0.1 (구역별 비율 `HARD_RAMP`만큼만). 연출: 등장 컷인 `INTRO_TIME`, 2페이즈 포효 `RAGE_TIME`(state "rage", `phase_changed` 신호), 포효 뒤 보스별 "rage_skill". 보스 체력 바는 main.gd `_make_boss_bar`(화면 아래), 컷인 `_play_boss_cutin`, 흔들림 `_shake_camera`
- `scripts/main.gd`: 게임 흐름, HUD, 지도(M), 상태창(Tab), 워프 메뉴, 인벤토리 UI(InvMenu/InvCanvas 내부 클래스)
  - HUD: 체력·MP 바 두 줄 + 경험치(기력 바 없음). 이름 아래 고딕 사각 액자 `SubFrame` 내부 클래스(서브웨폰 아이콘 `assets/items/sub_<id>.png`, 밑에 하트 개수와 `assets/items/heart.png`, 파일 없으면 도형). `_res_label`은 골드·물약·상태 이상만
  - 지도: MapPainter(큰 지도와 미니맵 공통 그리기), MiniMap(HUD 오른쪽 위), `_build_room_info`(방별 상자/숨은 상자/벽/능력 게이트 키), `DJ_GATE_ROOMS`(이단 점프 게이트 방 목록, 새 게이트 방을 만들면 추가), `ABILITY_GATE_ROOMS`(벽 타기/슬라이드 게이트 방 목록)
  - 지도 핀·메모(2026-12-16): 큰 지도(M)에서 방향키로 방 고르기 → Enter 핀 창(←→ 아이콘 6종 `MapPainter.PIN_KINDS`, Enter 다음 메모 LineEdit 최대 `PIN_NOTE_MAX` 24자, 패드 A는 아이콘만 저장) / Del·X·패드 Y 지우기. 저장 `_map_pins`(방 → {icon, note}), `_set_map_pin`, 세이브 키 "map_pins"(세이브 지점에서 저장). 방 칸 왼쪽 위에 아이콘(메모만 있으면 쪽지), 미니맵은 색 점(`MapPainter._paint_pin`). PIN_KINDS 순서는 세이브 번호라 뒤에만 추가

## 시스템 요약
- 직업: 아르덴=기사(검/대검, 가죽/사슬, 방패 O), 보르크=전사(대검/도끼/둔기, 사슬/판금, 방패 O), 리젤=마법사(지팡이/완드, 천, 방패 X), 이안=도적(단검/검, 천/가죽, 방패 X)
- 레벨업 성장: player.gd CHARS의 "grow"(레벨당), "key"(직업 중요 능력치). 기사 힘·체질 2.0, 전사 힘·체질 2.5, 마법사 지능 2.5·정신력 2.0, 도적 힘 1.8·행운 2.0. 오른 수치는 `level_gains` → main `_on_level_up` 안내문
- 레벨·구역 밸런스(2026-12-12): MAX_LEVEL 30, xp_needed = 40 + 30n + 1.5n²(n = 레벨-1), 한 번 훑으면 구역 1~8 들어갈 때 Lv 약 1·5·8·10·15·17·21·23. 적 enemy.gd 상단 ZONE_HP_GROWTH 0.5·CONTACT 12+10zf·SHOT 8+6zf·XP_GROWTH 0.5, 보스 기술 피해 x(1+0.2zf)(boss.gd ZONE_DMG, main이 boss.zone 지정), 플레이어가 받는 피해 최소 25%(player.gd MIN_DAMAGE_RATE). 2026-12-13: 받는 피해 = 피해x80/(80+방어)(`DEF_SCALE`), 장비 방어 1/3이 MDEF에(`ARMOR_MDEF_RATE`), 2단계 드롭 2구역·3단계 4구역부터(`drop_zone_min`), 골드 구역 배율 1.0(`GOLD_PER_ZONE`), 값 점수² 0.25(`PRICE_CURVE`), 리젤 hp 0.85. 2026-12-15: 5·7구역 본편 방에 적 8마리 추가(lib2·loop3a·loop3b·wall2·loop5a·loop5b)
- 구역 적정 레벨(2026-12-27): player.gd `ZONE_LEVELS`(구역 1~8 = 6·9·11·14·17·20·23·26), `xp_rate(레벨, 구역)`: 닿으면 경험치 50%, +3 25%, +6 10%(`XP_OVER_RATES`). `gain_xp(양, 구역)`의 구역 0 = 안 줄어듦(보스 첫 처치, 2회차, 미궁; main `_xp_zone`). 워프 메뉴에 적정 레벨, 경험치 바에 받는 비율 표시
- 보스 강화 비율(2026-12-27): boss.gd `HARD_RAMP`(구역 1~8 = 0·0.3·0.45·0.6·0.7·0.8·0.9·1.0)만큼만 HARD_* 배율이 걸림(`hard_rate`, `_hard(배율)`). 예전 `hard` 변수는 없어짐
- 능력치: STR/CON/INT/MND/LCK. ATK=STR/2+무기, MAG=INT/2+무기, DEF=CON/2+직업+방어구, MDEF=MND/2+장비 방어x0.34, 치명타=min(0.3, LCK*0.004) 피해 x1.5, 드롭 확률=0.15+운*0.005
- 장비 11칸: helmet, armor, pants, gloves, boots, ear1, ear2, ring1, ring2, weapon, shield. 양손 무기(hands=2)는 방패 칸 차단
- 아이템 108종+ (`ITEMS`), 방어구는 재질 4 x 부위 5 x 3단계 자동 생성 (`cloth1_helmet`, `plate3_armor` ...)
- 후반 전리품 (ITEMS 키 `zone_min`): 그 구역부터만 적에게서 떨어지고(`roll_drop(chars, zone)`) 상점에서는 팔지 않음. 6구역 4단계 방어구(`cloth4_*` 등 20), 7구역 4단계 무기 7·방패·반지 2, 8구역 전설 8(주황 등급 `rarity_color`). 아이콘은 make_items.py `MAT` 4단계와 `LATE_ITEMS`
- 몬스터 고유 전리품 (ITEMS 키 `monster` = KINDS 이름, drop 0): 몬스터 25종마다 1개, 일반 3%·정예 25%(player.gd `UNIQUE_DROP_CHANCE`/`UNIQUE_DROP_ELITE`), main `_on_enemy_unique_drop`(killed 신호에 bind). 설명용 이름 `MONSTER_NAMES`, 아이콘 make_items.py `MONSTER_ITEMS`. 새 몬스터를 KINDS에 넣으면 여기에도 추가
- 마법 피해(마법탄, 보스 비접지 투사체)는 MDEF 적용
- 상태 이상(독 poison/화상 burn/빙결 freeze): 규칙 room.gd `STATUS_INFO`와 `status_*` 정적 함수. player/enemy/boss 모두 `apply_status(kind, 시간, 한 번 피해)`, `clear_status(kind)`, `has_status(kind)`, 변수 `statuses`. 적 KINDS·보스 BOSSES·탄의 "status"/"status_time", 무기 ITEMS "status", RANGED "status"/"stun_hit". 플레이어 take_damage 5·6번째 인자로 상태 이상 전달. 이펙트 status_burn/poison/frost (pixelfx overlay)
- 원거리(K): 아르덴 활, 보르크 투척 도끼(직선), 리젤 마탄, 이안 단검. 오브 반지(lightning/flame/frost_orb) 착용 시 교체(리젤은 지팡이 속성이 먼저)
- 능력 게이트: 보스 보상 dash(boss2)→double_jump(boss3)→air_dash→seal_break→key→glide. rest2의 아래 문은 그림자 장막(Z) 안(대시 필요), rest3의 아래 문은 5칸 기둥 위(이단 점프 필요). tut2/tut3(이단 점프), hall1/loop0a(대시)에 재방문 숨은 상자. 높이 게이트는 5칸(160px): 일반 점프 최대 약 144px, 이단 점프 약 206px 이상
- 탐색 능력(오브): 벽 타기 `wall_climb`(clock2 U, 모두 이안처럼 벽에 붙고 벽 점프), 슬라이드 `slide`(lib2 V, 땅에서 S+회피, 몸 높이 24px로 낮아져 1칸 높이 통로 통과, 일어설 자리가 없으면 기어감 `_crouched`/`_can_stand`). 게이트: tut1·rest1 천장 굴뚝(벽 타기), hall2·cata1 바닥 아래 통로(슬라이드), 모두 숨은 상자. 먼지 이펙트 `dust_kick`(pixelfx impacts/dust-kick, 벽 차기는 90도 돌려 씀). 새 숨은 상자 T는 기존 T보다 지도 뒤쪽(행 우선 순서)에 둬야 세이브 키가 안 밀림
- 갈고리 사슬 `grapple`(2026-12-18, 7~8시간 확장 계획 1번): 방 문자 `o` 고리(room.gd `hook_points`/`_build_hooks`/`HookNode`, 그룹 "grapple_hooks", 2배 도트). player.gd "갈고리 사슬" 구역: 공중에서 E(Enter/RB)로 `GRAPPLE_RANGE` 230px 안·몸보다 위·사이에 벽 없는 고리에 걸기(금빛 조준 표시), A/D 흔들기(`GRAPPLE_PUMP`, 사슬 길이 밖으로 못 나가는 원 운동), W/S 감기/풀기, 점프로 놓으면 위로 튀고 기세 유지(`_fling`), 이단 점프·공중 대시 되돌려 줌. 걸 때 pixelfx `hook_latch`(impacts/hit-spark 강철 색). 얻는 곳은 아직 없음(2막 9구역 보스 보상 예정, `Q` 오브 문자는 준비됨), main `ABILITIES_NOT_YET`이 업적 "모든 능력"에서 뺌 — 얻는 곳을 넣으면 지울 것. 테스트: F6 켜고 끄기(main `_test_toggle_ability`). 연습 고리 5개: 은신처(haven) 천장
- 심연 잠수 `dive`(2026-12-18, 확장 계획 2번): 방 문자 `v` 깊은 물(room.gd `deep_tiles`, water_tiles에도 들어감, 더 어두운 물결 `DEEP_BODY`/`DEEP_GLINT`) → player.gd `touch_deep`. 능력이 없으면 `DEEP_BUOY` 260으로 떠밀려 올라오고 한 번 안내. 능력이 있으면 물속에서 W/S로 자유롭게 오르내림(`DIVE_SPEED` 190, 가만히 있으면 `DIVE_SINK` 35로 천천히 가라앉음, 바닥에서도 W로 떠오름), 물속 이동 느려짐이 0.85(`DIVE_SLOW`), 움직이면 머리 위 거품 pixelfx `dive_bubbles`(새 효과 water/breath-bubbles, 원본 tools/pixelfx/water/breath-bubbles.js). 얻는 곳은 아직 없음(2막 10구역 보스 보상 예정, `N` 오브 문자 준비됨), `ABILITIES_NOT_YET`에 들어 있음. 테스트: F7 켜고 끄기
- 곁방(2026-12-18, 확장 계획 3번 첫 묶음, 1~4구역 6개): 부모 방 바닥 줄의 문 숫자 → 막다른 곁방(문 1로 돌아감). 앞쪽은 지금도 갈 수 있고(일반 상자 1개), 안쪽 보상(생명/마나의 결정)은 2막 능력이 있어야 감. cellar1 물에 잠긴 창고(1구역, tut1 문 1, (1,1), 잠수) · rafter1 들보 방(1, tut2 문 1, (2,1), 가시 바닥 위 고리 + 사슬 셔터) · loft1 샹들리에 다락(2, rest1 문 1, (6,1), 높은 회랑 셔터) · sump1 납골 웅덩이(3, rest2 문 2, (10,1), 잠수) · shrine1 잠긴 성소(4, aq3 문 1, (5,4), 잠수, 왼쪽으로) · gear1 톱니 수직굴(4, aq2 문 1, (6,4), 천장 셔터 `n` 가로줄 + 아래 고리). 잠수 방은 깊은 물 아래 벽 밑 물길(3칸 높이)로 마른 방에 나옴. 지도 게이트 표시는 main `_build_room_info`가 `n`(갈고리)·`v`(잠수) 문자로 자동. 깊은 웅덩이(6칸 넘게)는 물 바닥 거품을 수면 밑 4칸에 둠
- 곁방 두 번째 묶음(2026-12-18, 5~8구역 8개, 합계 14개): inkwell 잉크 저수조(5, rest4 문 2, (10,5), 잠수) · stacks 금서 서가(5, lib2 문 2, (9,5), 회랑 셔터) · cells 매달린 감방(6, bar2 문 1, (6,6), 가시 바닥+셔터) · drain 병영 배수로(6, bar3 문 1, (5,8), 잠수) · eyrie 돌풍 해치(7, wall2 문 3, (9,9), 천장 셔터) · cistern7 얼어붙은 저수조(7, wall1 문 3, (10,9), 잠수) · vault8 가라앉은 보물고(8, throne1 문 2, (7,13), 잠수 뒤 셔터, 전설 Sunbreaker) · crypt8 맹세를 깬 자의 묘실(8, rest8 문 1, (9,14), 셔터 뒤 잠수). 5~8구역 대부분은 첫 묶음 지도를 좌우 뒤집어 씀. 안쪽 보상: 생명/마나 결정 각 2, 4단계 장비 2, 7구역 대검 Nightfall, 전설 Sunbreaker
- 기력(energy)은 없앴음: 돌진 찌르기·내려찍기는 MP를 씀(기술 "cost" x `SKILL_MP_RATE` 0.5), 근접 타격마다 MP `HIT_MP`(+콤보 보너스), 받아치기 `PARRY_MP`
- 공중 올려베기 점프는 체공 한 번에 한 번, 절반 힘(AIR_HOP_MULT). 올려베기 연타로 높이를 올리지 못하게
- 콤보 중 방향 전환: 타격 구간 이후 방향키 + 공격 입력 시 회전 (`_buffered_face`, `can_turn`)
- 근접 공격 이펙트(pixelfx 시트): 플레이어 player.gd `_spawn_melee_fx`(slash/slash_gold/slash_ember/slash_up/thrust, 착지 smash), 적 enemy.gd `_melee_fx_id`/`_melee_hit_fx`(claw/slash_blood), 보스 boss.gd `_melee_fx`(slash_shadow/thrust_blood/smash_dark). 기준점은 공격하는 쪽 발밑, 오른쪽 보기

## 맵 확장 (지하 수로 / 버려진 병영)
- 지하 수로 aq1~aq4 (구역 4, pos (7,3)~(4,3)): rest3 바닥 문 2 → aq1 문 1. 해골·박쥐·원령, 정예 방패병, 곡 ruins2
- 버려진 병영 bar1~bar4 (구역 6, pos (7,7)~(4,7)): rest5 바닥 문 2 → bar1 문 1. 방패병·간수·박쥐, 석궁병, 정예 흑기사, 곡 fortress. bar4가 흑기사 방
- 새 구역 보스방(둘 다 막다른 방, 오른쪽으로 들어오므로 문은 오른쪽 끝의 `g`: 전투 중 닫히고 처치하면 열림)
  - aqboss (3,3), aq4 왼쪽 끝 → 거대어 `leviathan`(style "fish"). 방 48x25, 가운데 38x10칸 물(`w`), 양쪽 둑과 물 위 발판 두 층(2026-12-27 넓힘), 배경 `"bg": "cistern"`. 거대어는 `collision_mask = 0`, `_fish_move`/`_fish_clamp`로 room.gd `water_rect` 안만 헤엄침. 기술 breach(플레이어 아래로 가라앉았다 솟구침, 공중에 있는 동안이 공격 기회), fishdash, spit(수면 위로 머리를 내밀고 물방울 탄), pillar(물기둥 pixelfx `fish_geyser`, 예고 끝에 솟도록 GEYSER_ERUPT로 중간부터 재생), 2페이즈 tidalwave. 몸 크기 `size` 키(320x116). 그림은 긴 바다뱀 `tools/leviathan_rig.py` → `boss_leviathan.png`(240x200칸 8열 5행: 헤엄/돌진/예고/뱉기·포효/솟구침, 솟구침은 velocity.y로 칸을 고름), boss.gd `_fish_rig`/`_fish_frame`
  - barboss (3,7), bar4 왼쪽 끝 → 흑기사 단장 `commander`(style "knight", 3페이즈). 새 기술 cleave(내려찍기 + 양옆으로 땅을 타는 그림자 불길 `Projectile.flame`, 2페이즈부터 두 겹), 3페이즈 summon은 방 키 `minion`(방패병)
- 물(room.gd `_build_water`/`_check_water`/`_draw_water`, TrapNode kind "water", 거품 줄기 pixelfx `water_stream`, 물결·깊이 색은 `WATER_SHADER`, 이어진 물 칸 한 덩어리마다 `_water_runs`): 몸 가운데가 물 칸이면 player.gd `touch_water` → 걷기 WATER_SLOW 0.55, 중력 0.3배·가라앉는 속도 최대 140, 점프 대신 헤엄(WATER_STROKE 0.75, 0.28초 간격, 연타로 수면까지 올라가 뛰어나옴). 높은 곳에서 떨어지면 물보라 `fish_splash`(떨어진 자리의 수면 `_water_surface`에 그림. 한 방에 수면 높이가 둘일 수 있으니 `water_rect` 윗변을 쓰지 말 것)
- 8구역 확장 왕좌 앞 회랑(2026-12-13): rest7 문 1 → throne1 (7,12) → royal1 맹세의 회랑 (8,12) → royal2 근위대의 결투장 (9,12) → royal3 그림자 예배당 (10,12) 문 1 → royal4 왕의 회랑 (10,13) → rest8 마지막 안식처 (9,13, 허브: 세이브·워프·상인) → boss8 왕좌의 방 (8,13, 오른쪽에서 들어옴, 오른쪽 끝 `g`). 정예: royal1·royal2·royal4 흑기사, royal3 마법 기사. 보상: royal1 이안 Y 금고 Eclipse Fang, royal2 상자 Eclipse Aegis, royal3 리젤 R 금고 Starlight Earring + 가짜 벽 hp_up, royal4 보르크 b 금고 Starfall Staff + 상자 mp_up
- 결투장(방 키 `"arena": true`, room.gd `_update_arena`/`_arena_seal`): 파티가 가장자리에서 `ARENA_MARGIN` 6칸 안쪽으로 들어오면 양쪽 `g`/`G` 문이 닫히고 곡이 boss로, 그 방 적이 모두 쓰러지면 열림(`_arena_won`, 게임을 끌 때까지 기억). 닫힐 때 pixelfx `arena_seal`(arcane/magic-circle-cast 그림자 색, 36번 프레임부터), 열릴 때 `wall_crumble`. 안내는 main `_show_message`를 has_method로 부름. 워프 메뉴는 휴식처 이름이 "Save & Warp Room"이 아니면 이름을 덧붙임

## 밸런스 (2026-12-16)
- 성스러움 장비 ITEMS `"holy": true`(은검, 성자의 묵주 saint_rosary 3구역 상점): player.gd `has_holy`가 근접 `_attack_tags`·탄 `Wave.tags`에 holy 추가
- 물약 값 player.gd `consumable_price(c, zone)`(CONSUMABLES "price_zone"), 상점 `ShopMenu.zone`. 새 물약도 "price_zone"을 적으면 구역마다 오름
- 난이도 키 "gold"/"drop"(어려움 1.3/1.25). 피해 바닥값 `MIN_TOTAL_RATE` 0.2(원래 피해 기준)
## 어두운 방 · 등불 (2026-12-16)
- 방 키 `"dark": true`(cata2·loop1b·aq4·loop4a): room.gd "어두운 방" 구역. `DarkVeil` 노드(z `DARK_Z` 40)가 방 전체를 셰이더 `DARK_SHADER`로 덮고, 불빛 반경 안만 뚫음(2px 도트 단위, 밝기 5단계 + 바이어 디더). 불빛: 캐릭터(`DARK_BASE` 120px + 등불 단계 x `DARK_STEP` 60), 벽 횃불 110·촛대 70(부수면 꺼짐), 최대 16개
- 등불 = 귀걸이 칸 장신구, ITEMS 키 `"light"` 1~3: lantern_charm 1(1구역 상점), old_lantern 2(3구역 상점), sunstone_lantern 3(6구역부터 드롭). player.gd `lantern_level()`. 등불을 단 캐릭터 손에 pixelfx `lantern`(새 효과 pickups/hand-lantern, 원본 tools/pixelfx/pickups/hand-lantern.js)
- 아이콘 make_items.py EARRINGS kind 'lantern'

## 몬스터 도감 (N 키, 2026-12-15)
- main.gd "몬스터 도감" 구역 + `DexView`/`DexIcon` 내부 클래스. 몬스터 종류(enemy.gd KINDS 순서) 다음 보스("boss:<번호>")
- 기록 `_dex` = {kills, weak, loot, mats}, 세이브 키 "bestiary", 2회차 파일에도 이어짐. 옛 세이브는 가진 장비·가방·재료로 전리품/재료 발견을 채움(`_dex_load`)
- 처치 수: `_spawn_enemy`/`_spawn_boss`가 killed/defeated에 `_dex_on_kill`/`_dex_on_boss_kill` 연결. 처음 잡으면 pixelfx `dex_toast`(ui/achievement 양피지 "BESTIARY NEW ENTRY") 알림
- 약점(실제 피해 배율): enemy.gd `WEAKNESS`/`WEAK_MULT` 1.3/`WEAK_NAMES`/`WEAK_HINTS`, boss.gd `BOSS_WEAKNESS`/`WEAK_MULT` 1.2. 종류 heavy·ranged·magic·fire·frost·holy. player.gd가 때리기 전에 `e.weak_mult(태그)`를 부름(근접 `_attack_tags`, 탄 `Wave.tags()`, 성수 불길 holy+fire). 들어가면 pixelfx `weak_hit`(ui/crit-number 청록 "WEAK! x1.3") + `weak_struck` 신호 → `_dex_on_weak`. 약점은 약점으로 때리거나 `DEX_REVEAL_KILLS` 5마리(보스 1번) 잡으면 도감에 밝혀짐. **새 몬스터·보스를 넣으면 WEAKNESS/BOSS_WEAKNESS에도 추가**
- 전리품: ITEMS "monster"(몬스터), BOSSES "drop"(보스)을 주우면 `_dex_on_item`. 재료: `_collect_mat` → `_dex_on_mat`(MAT_FROM / 보스는 ZONE_MAT)
- 수집률: `MapPainter.progress`와 `_ach_collection_percent`에 몬스터 종류(한 번이라도 잡은 KINDS)도 같은 무게로 셈(`_map_state` "dex_kills"/"dex_kinds"). 업적 DEX_HALF·DEX_ALL·DEX_WEAK_ALL·DEX_COMPLETE(`_dex_check_ach`)

## 시련의 방 (2026-12-16)
- main.gd "시련의 방" 구역: `TRIALS`(방 → title, type "slay"(waves·spawns)/"runes"(runes 칸), time 초(0 = 없음), nohit, altar 칸, reward 아이템 번호 또는 hp_up/mp_up). 지도 문자 없이 방+칸 [x, y](바로 아래가 바닥인 빈칸)
- 흐름: `_trial_on_enter`(_load_room 끝, 제단 pixelfx `trial_altar`) → 제단에서 E `_trial_start`(방의 보통 적 치움) → `_trial_tick`(_physics_process: 시간, 체력이 줄면 무피격 실패, 룬 밟기) → `_trial_end`. 첫 달성 보상은 Pickup 키 "trial:<방>"(상자/결정), 다시 깨면 `TRIAL_REPEAT_GOLD`x구역 + 하트. 세이브 키 "trials"
- 지금: hall2·cata2·clock2·lib2·pris2·wall1. 새 시련은 TRIALS에 한 줄

## 7구역 곁가지: 폭풍 둥지 (선택 구역·선택 보스, 2026-12-15)
- 종탑(wall2) 바닥 문 2 → sky1 문 1 (8,11) → 왼쪽으로 sky2 (7,11) · sky3 (6,11) · sky4 (5,11) → skyboss (4,11, 오른쪽에서 들어옴, 오른쪽 끝 `g`). 모두 구역 7, 방 키 pool [harpy, gargoyle, harpy, imp], ranged harpy, elite gargoyle, 적 20마리(2026-12-16 31에서 줄임)
- 상자: sky1 lich_wand(숨은 nightfang, 가짜 벽), sky2 executioner_axe(숨은 mp_up, 그림자 장막 Z = 대시), sky3 abyssal_shield(숨은 abyss_ring, x 벽 · 가시 구덩이 위 가로 발판), sky4 void_staff(숨은 hp_up, 가짜 벽 · 떨어지는 천장 K)
- 새 적 `harpy`(enemy.gd ai "harpy", FLOATERS): 플레이어 비스듬히 위(`HARPY_HOVER`)에 떠서 조준 깃털 3발(shot "aim": true), 가까우면 내리꽂기(`HARPY_DIVE`). 약점 ranged, 재료 용비늘, 고유 전리품 Harpy Talons(장갑), 쓰러질 때 pixelfx `harpy_feathers`
- 선택 보스 `tempest` 폭풍의 여왕(boss.gd, style mage, hover 44): swoop(땅까지 활강 후 잠깐 머묾, `_dive_drop`), thunder(플레이어 발밑 낙뢰, pixelfx `storm_strike`, `STORM_BOLT` 0.76초에 맞춰 중간부터 재생), gust(밀어내기 + 깃털 부채), cyclone(바닥을 가는 회오리 Projectile `cyclone`, pixelfx `storm_cyclone`, 2페이즈 양쪽). 2회차 ng_tempest(방 전체 낙뢰 2줄 + 양쪽 회오리). 약점 ranged. 드롭 Tempest Plume(귀걸이) + 생명의 결정(BOSSES `bonus_maxup`) + 장비 굴림 2(`bonus_loot`, main `_spawn_boss_bonus`), 능력 보상 없음. 곡 `boss_tempest.ogg`(make_bgm.py), 배경 room.gd `_draw_boss_decor` "tempest", 스프라이트 make_sprites.py `body_harpy`(`python3 tools/make_sprites.py assets/sprites storm`)

## 5구역 곁가지: 봉인된 납골당 (선택 보스, 2026-12-18)
- 독서 지하실 A(loop3a) 왼쪽 끝 → undercrypt "Sealed Ossuary" (8,7, 구역 5, 오른쪽에서 들어옴, 오른쪽 끝 `g`). 선택 보스 `undertaker` 금서의 묘지기(boss.gd, style necro, 예전 묘지기 그림 = make_sprites.py BOSSES['undertaker']). 약점 holy, 2회차 ng_gravefield, 곡은 BOSSES "song" boss_gravekeeper(main `_on_boss_fight_started`가 "song" 키를 먼저 봄). 드롭 Undertaker's Bell(귀걸이) + 마나의 결정 + 장비 굴림 2, 능력 보상 없음. 배경은 묘지기와 같은 묘지 장식
- 보르크 도끼(2026-12-18): 큰 도끼 그림과 아이콘은 모두 양날(make_sprites.py `wl_double` 기본 True, make_items.py `double` 기본 True). Rusty Double Axe / Double Axe

## 숨겨진 진보스: 혼돈의 목소리 (2026-12-16)
- 왕실 묘지 cata2 바닥 문 2 = 옛 우물(문 정보 `"well": true`, room.gd `_draw_well`, `well_open`) → chaoswell "Abyssal Well" (8,3, 구역 8, 방 키 `"hidden": true` = 들어가기 전엔 지도에 안 나옴). 돌아가는 문 1
- 열리는 조건: 왕의 일기 12장 + 그림자 조각 5개 (main.gd "숨겨진 진보스" 구역 `_chaos_open`/`_chaos_awaken_check`/`_chaos_door_ok`). 처음 채워지면 알림 한 번(`_seen` "chaos_awake"), 모자라면 우물에서 개수 안내. 싸우는 동안(`_boss_clock_on`)은 문 1을 막음
- 보스 `chaos` "Voice of Chaos"(boss.gd, style mage, hover 40, 3페이즈 [0.66, 0.33], hp 2100): maw(발밑 촉수, 독·화상·빙결 중 하나 `CHAOS_STATUS`, pixelfx `chaos_maw` `MAW_ERUPT`), echo(쓰러진 보스 기술 흉내: 불길/톱니/회오리/뼈 손/그림자 검/마도서 `_echo_kind`), voidpull(2페이즈~, `VOID_PULL` 150으로 끌어당긴 뒤 몸 둘레 폭발, pixelfx `chaos_vortex`/`chaos_burst`, 회피 중엔 안 끌려감), 2회차 ng_chaos(방 전체 아가리 2줄 + 불길). 약점 holy. 드롭 Heart of Chaos(`chaos_heart` 반지, 주황 등급), 능력 보상 없음. 졸개 shade
- 이펙트 pixelfx 자홍 팔레트: chaos_maw(shadow-tendrils), chaos_burst(dark-explosion), chaos_vortex(void-orb), chaos_seal(hex-sigil, 봉인 안내·깨어남). 곡 `boss_chaos.ogg`(make_bgm.py), 배경 `_draw_boss_decor` "chaos", 스프라이트 `python3 tools/make_sprites.py assets/sprites chaos`(`body_chaos`)

## 그림자 미궁 (엔드 콘텐츠, 2026-12-16)
- main.gd "그림자 미궁" 구역(생존자 구역 바로 앞). 워프 메뉴 "◈ 그림자 미궁"(`@maze`, 보스 `MAZE_UNLOCK_BOSSES` 3명 처치 후) → `_maze_start`
- 방 번호 `MAZE_ROOM` "maze"는 rooms_data에 없음: 층마다 `_maze_make_floor`가 들어가 본 방(양쪽 l·r 입구 + 적, 휴식처·보스·결투장 제외)을 복사해 `_maze_data`로 만듦. 상자·조각·오브·석상·문 숫자 지움, M/L/Z와 숨은 벽(f b x O R Y)은 빈칸, 50% 좌우 뒤집기(m/k 발판 방 제외), 왼쪽 가장자리 벽·오른쪽 가장자리 `G` 창살. `_load_room`은 `id == MAZE_ROOM`이면 `_maze_data`를 씀, `_visited`에 안 넣음
- `MAZE_BOSS_EVERY` 5층마다 쓰러뜨린 보스방 하나(보스 층, `_maze_boss_defeated`: 경험치 60%·체력 50% 회복·재료·상자, 능력/엔딩/_cleared 없음)
- 세기: 적·보스 구역 = 들어가 본 가장 깊은 구역 + (층-1)/3(`_maze_buff`, `_spawn_enemy`/`_spawn_boss`에서), 체력 +4%/층, E가 정예 e로 바뀔 확률 4%/층(최대 45%)
- 층 비우기(`_maze_tick`): 적 0(또는 120초 뒤 2마리 이하) → 창살 열림, 출구 앞 핏빛 균열(pixelfx `maze_rift`), "FLOOR CLEAR"(`maze_clear`), 보상(`_maze_reward`: 골드·하트·물약·상자 35%+2%/층, 상자 장비 구역 +1/5층). 균열에서 E → 아래층 / 미궁 나가기(`_maze_menu`), 가장자리로 나가도 아래층. 들어설 때 발밑 `maze_descend`
- 기록: records.json "maze"(도달 층 f, 시간 t, 10위, `_rank_better`), 기록 랭킹 화면 2쪽, 전멸(`_party_wipe`)·나가기(`_maze_leave`) 때 `_maze_end`. 업적 MAZE_10·MAZE_30. 화면 위 가운데 `_maze_label`(층·시간·남은 적)

## 왕의 일기장 (수집)
- main.gd `DIARY_PAGES` 12장(room, cell [칸x, 칸y], title, text 영어), 지도 문자 없이 방+칸으로 배치(`_spawn_diary_pages`, Pickup kind "diary"). 세이브 키 "diary", 변수 `_diary`
- B 키 `DiaryView`(목록+읽기), 주우면 바로 열림. 12장 다 모으면 엔딩 뒤 `DIARY_ENDING`. 이펙트 diary_page/diary_collect (pixelfx)
- 이야기 줄기: 회색 역병, 딸 마렌, 지하 우물의 목소리, 왕의 "영원"을 바친 계약, 그림자를 다섯 조각으로 찢음(그림자 조각과 이어짐). 새 장을 넣을 때 이 흐름에 맞출 것

## 하트·골드·장식
- 서브웨폰 7종 `player.gd SUBWEAPONS`: dagger(1하트), axe(1, 직선·관통·벽 통과), holy_water(2, 깨지면 푸른 불길 HolyFire), cross(3, 부메랑). 2026-12-16 새 3종(`"rare": true` = 장식 무작위 드롭에서 빠지고 SUB_ROOMS에서만): shield 날아가는 방패(2, 부메랑, `blocker`로 적 탄 Bolt/Projectile을 막아 없앰, 회오리 제외, pixelfx 새 효과 `sub_shield` 원본 tools/pixelfx/projectiles/shield-throw.js, 약점 heavy), tome 번개 책(2, "kind" thunder: 앞쪽 가까운 적 3마리에 `SubBolt` 낙뢰 + 굳힘, pixelfx `sub_thunder` 18번 프레임부터, 약점 ranged·magic), stopwatch 시간 멈추는 시계(5, "kind" timestop: 방 안 적 apply_stun 2.6초 + 빙결, 보스는 빙결 1.6초만, pixelfx `sub_timestop`). 배치 room.gd SUB_ROOMS aq2 방패·lib2 번개 책·bar2 시계. 아이콘 make_items.py sub_shield/tome/stopwatch, main.gd 도형 대체 그림 2곳. 캐릭터마다 하나(`PlayerScript.SUBS`), 하트는 파티 공용(`PlayerScript.HEARTS`, 최대 99, 시작 5)
- 골드: main.gd `gold`, `add_gold(n)` (상점은 음수로 깎음), 세이브 키 gold/hearts/subs
- 부술 수 있는 장식(torch/candle/barrel/crate): room.gd `_place_props`가 지도 수정 없이 방 이름 시드로 자동 배치(보스방 제외), `Prop` 내부 클래스, 그룹 "props", 어떤 공격으로도 부서짐, `prop_broken` 신호 → main `_on_prop_broken`이 드롭. 방에 다시 들어오면 되살아남
- 서브웨폰 고정 위치 `room.gd SUB_ROOMS` (tut2 단검, hall1 도끼, cata1 성수, clock1 십자가): 첫 장식이 금빛 횃불, 한 번 주우면 "방:sub" 키로 기억. 그 밖에 장식에서 4% 확률
- 드롭: main `_spawn_drop`(튀어 올라 바닥에 내려앉음, 12초 뒤 사라짐), 적 처치/장식/상자/보스. 이펙트 시트(pixelfx): torch, candle, heart(크리스탈 하트 `pickups/crystal-heart`, pixelfx 저장소에 없는 새 효과), coin, obj_break, holy_flame
- 서브웨폰 줍기: 닿아도 자동으로 바뀌지 않음. 바닥 서브웨폰(Pickup 그룹 "sub_pickups", 사라지지 않음)에 닿으면 금색 화살표와 안내문, 상호작용 키(E/Enter/RB)로 바꿔 듦(main.gd `_sub_pickup_near`/`_take_sub`). 들던 것은 그 자리에 드롭으로 떨어져 다시 바꿀 수 있음(방을 나가면 사라짐)
- 드롭: main `_spawn_drop`(튀어 올라 바닥에 내려앉음, 12초 뒤 사라짐), 적 처치/장식/상자/보스. 이펙트 시트(pixelfx): torch, candle, heart, coin, obj_break, holy_flame

## 소모품·최대치 증가
- 소모품 `player.gd CONSUMABLES`(potion/hi_potion/ether/antidote/elixir), 파티 공용 주머니 `PlayerScript.POUCH`(종류별 최대 9, 영약 3, 시작 회복 물약 2), 고른 것 `pouch_sel`(플레이어별). `use_selected_item`/`apply_consumable`, 안내는 `notice` 신호 → main `_show_message`
- 부활의 영약: `_die()`에서 저절로 쓰여 체력 50%로 되살아남(이펙트 `revive`)
- 해독제 훅: player.gd에 `has_status(kind) -> bool`, `clear_status(kind)`(PR 21 상태 이상)와 이어짐. 그 전에는 "독에 걸리지 않았습니다"
- 얻는 곳: 상점 맨 위("use:" 번호, 주머니로 들어감), 적 처치 5%(`POTION_DROP_CHANCE`), 장식 3%, `_roll_potion`. 주머니가 가득이면 그 자리에서 마시거나 골드로
- 물약 종류 늘리기(2026-12-16): CONSUMABLES 13종. 최상급 회복 mega_potion(5구역)·고급 마나 hi_ether(4)·생명의 향수 party_heal(파티 모두, 4)·만병통치약 panacea(cure "all", 3)·힘 might(공격·마력 +25% 60초, 2)·강철 피부 ironskin(받는 피해 -30% 60초, 2)·신속 haste(이동 +25% 45초, 3)·귀환 두루마리 return_scroll. 키 "zone" = 상점에 나오고 드롭되기 시작하는 구역(`consumable_open`), 은신처 마르타는 쓰러뜨린 보스 수+1 구역. 드롭 `_roll_potion`이 RARE_POTION_CHANCE 0.15로 RARE_POTIONS 중 하나. 강화는 player.gd `BUFFS`/`buffs`(recalc_stats·take_damage·이동 속도), 쓰러지면 `clear_buffs`, HUD `buff_text`, 발밑 pixelfx `buff_<이름>`(새 효과 status/buff-aura). 귀환 두루마리는 main `use_return_scroll`(보스전·결투장·재도전·같은 방이면 거절, 두루마리 안 줄어듦) → `_recall_to_save`(pixelfx `recall_out`). 바닥 그림 `item_return_scroll`(새 효과 pickups/return-scroll), 아이콘 make_items.py `scroll_icon`. 물약 값의 구역별 조정은 밸런스 작업에서
- 생명/마나의 결정 `MAX_UP`(hp_up +20, mp_up +10, 파티 공용 `MAX_UPS`, `stats_for`에 더함). 지도 `secrets`/`chests` 목록에 "hp_up"/"mp_up"을 적으면 상자 대신 떠 있는 결정(room.gd `_chest_kind`, Pickup kind "maxup"). 지금: hp_up tut1·tut2·hall2·wall2, mp_up rest1·cata1·loop0a
- 세이브 키 "pouch", "max_ups". 이펙트(pixelfx): item_* 물약 5색(pickups/potion), vessel_hp/mp(pickups/gem-spin), use_hp/mp/cure(holy/heal), revive(holy/resurrection)
## 저주 구역 이벤트 (main.gd "저주 구역" 구역)
- 플레이 시간 `CURSE_FIRST` 300초 뒤 첫 저주, 걷힌 뒤 `CURSE_EVERY` 420초마다. 들어가 본 구역 중 적이 사는 구역 하나(`_curse_candidates`)에 `CURSE_TIME` 240초. 휴식처·보스방 제외, 같은 구역 연달아 X
- 적: enemy.gd `cursed`/`make_cursed()`(CURSE_HP 1.6, CURSE_DMG 1.35 몸통·탄 `_shot_mult`, CURSE_SPEED 1.12, CURSE_XP 1.5), 발밑 pixelfx `curse_aura`. main `_spawn_enemy`가 `_is_curse_room()`으로 정하고, 저주가 막 내리면 `_curse_on_enter`가 방 안 적에 make_cursed
- 보상 `_on_curse_kill`(killed 신호에 적·종류·정예 bind): 골드 추가, 장비 +15%, 하트, 고유 전리품·대장간 재료(`_on_enemy_mat_drop`이 있으면) 한 번 더. `CURSE_PURGE` 12마리 → `_curse_purify` 큰 보상(`_drop_boss_mats`가 있으면 재료 묶음) + 저주 해제
- 표시: `_curse_label`(화면 위 가운데, 45초 전 예고), 방 들어갈 때 `curse_fall`(방마다 한 번), 정화 `curse_purify`, 지도 `_map_state` "curse_zone"/"curse_text" → MapPainter 보랏빛 방. 세이브 키 "curse"

## 함정 (room.gd `_build_traps` 구역, `TrapNode`/`TrapPlatform` 내부 클래스)
- `^` 가시: 바닥 위 칸. 닿으면 SPIKE_DMG+구역xSPIKE_DMG_ZONE 피해(방어력 무시, `_hazard_hit`)와 위로 튕김. 회피·무적 중엔 안 맞음
- `K` 떨어지는 천장: 천장 바로 아래, 가로로 이어진 K가 한 덩어리. 아래에 오면 흔들림(CRUSH_SHAKE) → 낙하 → 바닥 쿵(pixelfx `crusher_dust`, 화면 흔들림) → 다시 올라감. 비고체, 떨어지는 동안만 피해
- `m` + `_`: 같은 줄 `_` 끝까지 왕복하는 가로 발판. `k` + `:`: 발판 맨 왼쪽 칸 기둥의 `:` 끝까지 왕복하는 세로 발판. AnimatableBody2D, 얇은 발판과 같은 층 8(S+점프로 내려감)
- `~` 독 늪: 바닥 줄(`#`)을 한 칸 파서 넣음. 발이 잠기면 player.gd `touch_swamp` → 느려짐(SWAMP_SLOW 0.5, 점프 0.8), 0.5초마다 2 피해(`hazard_dot`, 경직 없음). 거품 pixelfx `swamp_bubble`. 상태 이상(독)이 생기면 그쪽으로 바꿀 자리
- 배치: tut3·loop1a·pris1·pris2·wall1·throne1 가시, clock1·wall1·throne1 떨어지는 천장, clock2 가로 발판(가시 구덩이 위), clock1 세로 발판(오른쪽 끝, 위 난간으로), cata2·loop5a·loop5b 독 늪

## 생존자·은신처·의뢰 (main.gd 끝 "생존자 · 은신처" 구역)
- 은신처 방 `haven`(rooms_data 맨 끝, `"kind": "hub"` + `"haven": true` = 상인 노점 없음), rest0 문 1 ↔ haven 문 1
- `NPCS`(이름, 처음 만나는 방/칸, 은신처 칸, shop 종류, quest), `QUESTS`(type rescue/kill/fetch/boss, reward gold/item/use/maxup/hearts), `BOSS_TAUNTS`(보스 깨어날 때 대사, `_seen`의 "taunt:<id>"로 한 번)
- 구출 `_talk_npc`(웅크린 NPC → 구출), 은신처 메뉴 `NpcMenu` 내부 클래스, 그림 `Npc` 내부 클래스(시트 4열x3행: 서기/말하기/웅크림), 거래는 `_open_shop(p, _npc_stock(id))`
- fetch 의뢰 물건은 Pickup kind "quest"(키 "quest:<item>", `_collected`). 처치 의뢰는 `_on_enemy_killed` → `_quest_on_kill`(구역 zone, 0이면 어디서나)
- 세이브 키 "npc": {rescued, quests, quest_prog}
## 업적·2회차 (main.gd "업적 / 2회차" 구역, `AchView` 내부 클래스)
- 업적: `ACH_LIST` + 보스별 `BOSS_<보스 번호>`(`_ach_defs`가 BossScript.BOSSES에서 자동 생성, 새 보스도 자동). 세이브와 따로 `user://achievements.cfg`(새 게임·F9로 안 지워짐). 번호는 그대로 스팀 업적 API 이름: `_steam_unlock`이 Engine 싱글톤 "Steam"(GodotSteam)이 있으면 setAchievement/storeStats, 시작할 때 이미 푼 것도 다시 맞춤. 스팀웍스에 같은 이름으로 업적을 등록하면 됨
- 풀기: 상태 업적은 `_ach_check()`(보스 처치, 줍기, 합류, 능력, 레벨업, 불러오기 뒤), 사건 업적은 `_ach_unlock(번호)`. 협동 금고 키 `VAULT_KEYS`(bar1:T0, throne1:T1, lib1:T1 — 금고 위치를 바꾸면 고칠 것). 수집률은 `_ach_collection_percent`(방·상자·조각·오브·숨은 상자·보스)
- 알림: 화면 위 가운데 pixelfx `ach_unlock`(ui/achievement 핏빛 리본) + 한글 이름, 차례로. 목록: 타이틀 "업적", 게임 중 H 키, 상태창에 개수
- 2회차: 왕 처치 → `_ach_on_ending`이 `user://ngplus.json`에 1번 플레이어 레벨·경험치·캐릭터, 장비(GEAR), 가방, 골드, 하트, 서브웨폰, 물약, 생명/마나의 결정, 동료 저장 → 타이틀 "N회차 시작"(`_pending_ng` → `_start_game`의 `_apply_ngplus_carry`). 지도·상자·능력·조각·보스는 처음부터. 세이브 키 "ng"(회차-1)
- 2회차 세기: 적·보스 구역 +`NG_ZONE_SHIFT`(4)x회차(체력·공격·경험치 모두 구역 공식), 보스 체력 x(1+`NG_BOSS_HP` 0.5x회차), 장비 드롭 구역 +2x회차(최대 8, `_loot_zone`), 골드 x(1+0.5x회차). `NG_MAX` 5회차까지
- 2회차 보스 특수 패턴: boss.gd `NG_SKILLS`(보스 → 기술), `boss.ng`(main `_spawn_boss`가 `_ng_level()`), 1페이즈부터 skill_list에 추가. 코드는 boss.gd "2회차 특수 패턴" 구역 `_ng_prepare`(예고: pixelfx `ng_omen` 저주 문양)/`_ng_start`/`_ng_active`. 기사 ng_blades(검기 낮게-높게-낮게), 도적 대장 ng_shadowstep(등 뒤 순간이동 베기 3연속), 묘지기 ng_gravefield(방 전체 망자의 손 2줄 엇갈려, pixelfx `ng_hands`), 시계탑 ng_timestop(모두 빙결 1.6초 + 톱니 양옆 2번, pixelfx `ng_timestop`), 사서 ng_tomestorm(두 갈래 나선 탄 48발), 간수장 ng_chainprison(모두 끌어당김 + 충격파 2번), 비룡 ng_meteor(불덩이 14개, 화상), 왕 ng_eclipse(방 가운데 순간이동, 탄 고리 3겹 + 유도탄), 거대어 ng_maelstrom(위쪽 반원 물방울 2번), 흑기사 단장 ng_legion(내려찍기 + 불길 3겹 + 양쪽 높은 검기, 2페이즈부터 방패병). 새 보스는 NG_SKILLS에 넣어야 특수 패턴이 생김

## 대장간 (대장장이 고드윈: 강화 · 제작, 2026-12-13)
- 규칙은 player.gd "대장간" 구역, 창은 main.gd 끝 `ForgeMenu` 내부 클래스. 은신처에서 고드윈(NPCS `"forge": true`)에게 E → "대장간 (강화 · 제작)"
- 재료 7종 `MATERIALS`/`MAT_ORDER`: 쇳조각(1~2구역)·뼛조각(3, 박쥐)·톱니 태엽(4)·마력 가루(5, 원령)·강철(6·병영)·용비늘(7)·그림자 정수(8). 파티 공용 `PlayerScript.MATS`(최대 99, 세이브 키 "mats", `reset_pouch`가 비움). 몬스터 → 재료 `MAT_FROM`(새 몬스터를 KINDS에 넣으면 여기도), 일반 25%(+행운x0.002) 1개, 정예 2개, 보스 그 구역 재료(`ZONE_MAT`) 4개. 바닥 드롭 Pickup kind "mat"(value = 개수), 아이콘 `assets/items/mat_<번호>.png`(make_items.py `MATERIAL_ITEMS`). Tab 상태창에 재료 한 줄
- 강화 +1~+5(`PLUS_MAX`): 단계마다 모든 능력치 +10%(주 능력치 atk/mag/def 또는 가장 큰 값은 최소 +1). 재료 `PLUS_MATS`(+1 쇳조각 … +5 용비늘·그림자 정수), 골드 `ForgeMenu.enhance_gold` = 원래 장비 값 x 0.15/0.25/0.4/0.6/0.8(2026-12-15 낮춤). 실패 없음
- 강화품 번호는 `원래번호+N`(예 `iron_sword+3`). **ITEMS는 `static var`** 로 바뀌었고 강화품은 `PlayerScript.ensure_item(id)`가 그때 넣는다(세이브 불러올 때 장비·가방도 이걸로 확인). `base_id`/`plus_of`/`plus_id`. 강화품은 drop 0, shop_zone·monster 키 없음. 아이콘은 room.gd `item_icon`이 `+` 앞 번호로 찾음. ITEMS를 훑는 새 코드(수집률 등)는 `"plus"` 키가 있는 항목을 빼고 셀 것
- 제작 `RECIPES`(바탕 장비 1개 + 재료 → 새 장비, 43줄) + 방어구 단계 올리기 자동 60줄(`ARMOR_STEP_MATS`, 1→2→3→4단계). 골드 `ForgeMenu.craft_gold` = 새 장비 값 x 0.4. 바탕은 가방 → 파티 장착 순으로 강화가 가장 높은 것, 강화 수치는 새 장비로 이어짐. 장착 중 한손 → 양손 무기가 되는데 방패를 들고 있으면 가방으로. 몬스터 고유 장비로 7·8구역 장비 만들기(흑기사 대검 → 타이탄 클리버 등)
- 이펙트 `anvil_strike`(pixelfx 새 효과 impacts/anvil-strike, 원본 `tools/pixelfx/impacts/anvil-strike.js`), 창 안에서 재생(게임이 멈춰도 CanvasLayer가 ALWAYS)

## 방어구 세트 효과 · 난이도 (2026-12-15)
- 세트: player.gd "방어구 세트 효과" 구역 `ARMOR_SETS`(cloth 현자/leather 그림자 사냥꾼/mail 기사단/plate 철벽, p3·p5). 같은 재질·같은 단계(`cloth1_helmet`~`plate4_boots`, 강화품 포함) 3부위/5부위. 능력치 보너스 x 단계, 특수(`SET_SPECIAL`: crit, mp_cost, atk_rate, dmg_cut)는 단계 무관. `set_piece`/`armor_set_of`/`set_bonus`가 `stats_for`에 더해짐, stats에 `set_mat/set_tier/set_count/dmg_cut/mp_cost_rate`. 플레이어 `set_dmg_cut`(take_damage), `set_mp_rate`(기술·K MP), 켜지면 `notice` 안내. 이름은 `armor_set_name`(Node.set_name과 겹치지 않게). 인벤토리 능력치 아래에 세트 줄, 설명 칸에 세트 이름. 상점·몬스터 고유 방어구는 세트 아님
- 난이도: player.gd `DIFFICULTIES`(쉬움 taken 0.6·enemy_hp 0.75·boss_hp 0.75 / 보통 1 / 어려움 1.4·1.3·1.3·xp 1.2), `static var DIFFICULTY`, `diff(key)`, `diff_name`. 적용: take_damage·hazard_dot(받는 피해), gain_xp, main `_spawn_enemy`/`_spawn_boss`의 hp_scale에 곱함(다른 배율 위에 얹기). 타이틀 새 게임/N회차 → `TitleScreen` "difficulty" 단계, 설정 메뉴 "난이도" 줄(게임 중 바꾸면 바로, 적 체력은 다음 방부터). 저장: 세이브 키 "difficulty", settings.cfg [game] difficulty(`_opt_diff`, 새 게임 기본값)

## 모바일(안드로이드) 테스트 빌드 (2026-12-18)
- 터치 조작: main.gd 끝 `TouchPad` 내부 클래스(CanvasLayer 70). 휴대폰에서만 보이고(PC는 화면을 터치하면 나타남), 버튼이 1번 플레이어 키(`PlayerScript.key_for(1, 동작)`)와 메뉴 키(Esc/M/I/Tab/B/N/H)를 `Input.parse_input_event`로 보냄. 그래서 게임과 모든 메뉴가 키보드와 똑같이 움직임(메뉴 확인 = 공격 J, 뒤로 = 원거리 K). 새 단축키를 만들면 `_buttons()`의 위쪽 메뉴 줄에 넣을 것
- project.godot: 가로 화면 `window/handheld/orientation=4`, 안드로이드에서 터치→마우스 흉내 끔(마우스 클릭 = 공격이라서), 모바일은 `gl_compatibility` 렌더러, ETC2/ASTC 가져오기 켬
- `export_presets.cfg` "Android" 프리셋(그래들 없음, arm64, 서명 끔). AI 빌드: 고도 4.8 리눅스 + 내보내기 템플릿, 가짜 SDK 폴더(platform-tools/adb, build-tools/36.1.0/apksigner, platforms/android-36 빈 파일)를 editor settings `android_sdk_path`에 넣고 `--headless --export-debug "Android" build/ShadowCastle.apk` → uber-apk-signer로 디버그 서명

## 윈도우 데모 빌드 (2026-12-27)
- `export_presets.cfg` "Windows Demo"(custom feature `demo`, project.godot `config/name.demo` = "그림자 성" → 창 제목·저장 폴더 이름). 고도 4.8 리눅스 + 윈도우 템플릿으로 `--headless --import` 뒤 `--headless --export-release "Windows Demo" build/ShadowCastle.exe`, exe와 pck를 같이 zip으로 묶어 itch.io에 올림
- 테스트 키 F4(무적)·F6·F7은 `OS.is_debug_build()`일 때만 움직임 = 에디터에서는 그대로, 릴리스 내보내기에서는 꺼짐. 새 테스트 키도 이렇게 막을 것
- 브라우저판: "Web Demo" 프리셋(스레드 없음, 호환 렌더러). 웹에서는 시스템 글꼴이 없어 main.gd가 `assets/fonts/NanumGothic.ttf`를 쓰고 "종료" 메뉴를 숨김. 새 방·보스를 넣은 뒤 웹판에서도 한글이 네모로 안 나오는지 볼 것

## 조작
- H 업적 목록 (게임 중), N 몬스터 도감
- 장비 프리셋(2026-12-16): 인벤토리에서 1·2 입기, Shift+1·2 저장(다른 게 있으면 두 번), 프리셋 칸 왼쪽 클릭 입기·오른쪽 클릭 저장, 패드 L3 다음 프리셋 입기·LT/RT 1·2 저장. player.gd "장비 프리셋" 구역 `PRESETS`/`PRESET_LAST`/`preset_wear`(가방+그 캐릭터 장비에서 찾음, 강화로 번호가 바뀐 것도 원래 번호로, 없으면 지금 것 유지), 캐릭터별 `PRESET_COUNT` 2벌. 세이브·2회차 키 "presets"
- P1: A/D 이동, Space 점프, J 공격, K 원거리(MP), L 서브웨폰(하트), R 물약 마시기, F 물약 고르기, Shift 회피, E 상호작용, Q 전환, W/S, I 인벤토리
- 패드: A 점프, X 공격, Y 특수, RT 서브웨폰, LT 물약, L3 물약 고르기, B 회피, RB 상호작용, LB 전환, R3 인벤토리, Start 지도
- Esc(패드 Back) 일시정지 메뉴(계속하기/설정/타이틀로/게임 종료). M 지도, Tab 상태창, F9 두 번 새 게임(세이브 삭제). 인벤토리: Q/E 캐릭터, Enter/J/A 착용, X/Del 버리기(두 번), T/Y 정렬, C/패드 Back 캐릭터 색

## 도전 요소 (보스 재도전·타임어택·수집률)
- 보스 재도전: 워프 석상 메뉴 맨 아래 "★ 보스 재도전"(id "@rematch", 보스를 하나라도 잡으면 보임) → `_rematch_menu`(WarpMenu 재사용, `set_title`). 한 보스 또는 "보스 연속 도전"(쓰러뜨린 보스 전부, 사이에 회복 없음). main.gd `_rematch` 사전, `_load_room`의 `cleared_now`(재도전 방이면 보스가 다시 나옴), `_rematch_defeated`(경험치 REMATCH_XP 0.5 + 골드, 아이템·능력·엔딩 없음, 출발한 방으로 돌아온 뒤 자동 저장). 전멸하면 `_party_wipe`가 재도전을 끝냄(잃는 것 없음). 다른 방에서 열려면 `_open_rematch_menu()`
- 타임어택: `_boss_clock`(보스가 깨어날 때부터, INTRO_TIME 뺌, 멈춘 동안 안 셈) → `_record_boss_time`, 보스별 최고 기록 `_boss_times`, 연속 도전 최고 `_rush_best`. 세이브 키 "boss_times", "rush_best". 표시는 처치 메시지, 재도전 메뉴, 상태창(Tab)
- 보스 러시·기록 랭킹(PR 37 위): 재도전 메뉴의 "보스 러시"(@rush)는 쓰러뜨린 보스 전부와 차례로(사이에 회복 없음). 진행 중 화면 위 가운데 시계 `_rush_label`(`_rush_clock_text`: "보스 러시 3 / 9  합계", 재도전은 이번 싸움 시간). 구간 기록 `_rematch["splits"]`. 랭킹은 세이브와 따로 `user://records.json`(`RECORDS_PATH`, `_records`: "rush" 10위까지 `RANK_RUSH`, "boss:<번호>" 5위까지 `RANK_BOSS`, 항목 t/n/party/lv/date/splits). 새 게임을 해도 남음. `_rank_add`(보스 러시는 보스 수 많은 쪽 → 빠른 쪽), 모든 보스 처치(첫 싸움 포함)가 보스별 랭킹에 들어감(`_record_boss_time`). 화면 `RecordBoard`(main.gd 내부 클래스, ←→ 쪽 넘기기): 재도전 메뉴 "◆ 기록 랭킹 보기"(@records)와 보스 러시 결과 화면(이번 구간 기록, 들어간 순위 줄 깜빡임). 이펙트 pixelfx `rush_clear`(ui/quest-complete "RUSH CLEAR"), `record_best`(ui/crit-number 금빛 "NEW BEST!", 1위 갱신 때, `_screen_fx`)
- 수집률: `MapPainter.progress`가 방/상자·조각/숨은 상자/보스를 같은 무게로 세어 "percent". 지도(M) 오른쪽 위, 상태창, 엔딩 크레딧에 표시

## 스킬 이펙트 팩 (2026-12-26)
- 사용자가 준 도트 이펙트 팩 3개를 `python3 tools/skill_fx.py [이름]`으로 고쳐 `assets/fx/`에 넣음. 원본 시트 `tools/fx_src/`(.gdignore), 색 `RAMPS`(밝기 7단계 바꾸기), 어떤 시트를 어떻게 자르고 칠하는지는 `SHEETS`(`add(...)`). 끝에 room.gd FX_SHEETS에 넣을 줄을 찍어 줌. `bone` 색 시트(hit_magic·cast_circle·muzzle·boss_pillar·boss_vortex)는 코드에서 `self_modulate`로 색을 입힘
- 근접(player.gd `_spawn_melee_fx`, 새 그림체일 때): 가로 `arc_h_*`·세로 `arc_v_*`·올려베기 `arc_up_*`(steel 아르덴·이안 / ember 보르크 / arcane 리젤), 회전 마무리 `whirl_*`, 이안 마무리 `flurry_venom`, 아르덴 대검 세로 `cleave_gold`. 기준점 = 몸 가운데
- 내려찍기 착지 `PLUNGE_FX`(문양 크기 = 실제 충격 범위), W+K 아르덴 `guard_cross`·보르크 `guard_whirl`·이안 `smoke_vortex`, 보르크 S+K `slam_ember` + 땅을 타는 `wave_ember`(pixelfx shadow-flames 불씨 색), 받아치기 `riposte`, 마법 시전 `cast_circle`, 리젤 마탄 `bolt_arcane`, 활·포탑 `muzzle`
- 탄이 부딪힌 자리: room.gd `fx_impact`(마법탄 = 탄 색 파동 `hit_magic`, 쇠붙이 = `ricochet`). player Wave·enemy Bolt·boss Projectile의 `_impact`
- 보스: 룬 예고 `boss_sigil`(`boss_pillar`는 지금 안 씀), 내리꽂기 착지 `boss_crash`, 탄 고리·왕의 일식 `boss_vortex`(`_timed_fx`가 예고 끝에 터지게 빠르기를 맞춤), 간수장 사슬 `boss_lance`, 지진 `slam_ember`+`wave_ember`. 시트가 있으면 옛 네모 도형은 안 그림

## 관절 보스 · 패링 · 하트 공격 도트 (2026-12-27)
- 간수장(warden)·사서(librarian)는 `python3 tools/boss_rig.py [warden] [librarian]`이 `tools/hd_src/boss/<번호>/base.png`를 관절별로 잘라 만든 시트 `assets/sprites/hd/boss_<번호>.png`(256칸 16열x6행, 발 y166: 서기 / 걷기 / 큰 공격(예고 8+타격 8) / 찌르기·들기 / 휘두르기 / 막기 또는 사라짐 8 + 포효 8. `sheet()`에는 줄마다 핵심 자세 8개만 적고 `dense()`가 사이를 채움. 간수장 팔꿈치는 앞으로만 굽고(elb 0 이하), 철퇴는 어깨에 걸치고 다님). `pixellab_hd.py boss`로 다시 만들면 덮어쓰니 주의. boss.gd는 시트 폭이 4096이면 `_rig`, 기술 → 행은 `RIG_ROW`, 칸은 `_rig_frame()`
- 발밑 그림자 지우기: `python3 tools/boss_rig.py unshadow`(numpy+scipy). 새 적·보스 시트를 만들면 다시 돌릴 것
- 받아치기: 원 대신 `parry_ready`(칼날 빛), 튕겨내면 `deflect`(pixelfx 새 효과 impacts/deflect), 탄은 room.gd `fx_deflected`가 그림만 튕겨 날림(피해 없음). 방어 마법은 몸빛 `_guard_tint`, 맞으면 `guard_hit`(빛 방패가 막고 부서짐, impacts/guard-ward). 막기·튕겨내기 동작은 플레이어 HD 시트 15행 guard 8장·16행 parry 6장, `python3 tools/hero_guard.py`가 시트의 무기 세운 그림으로 만들어 붙임(pixellab_hd.py로 시트를 다시 만들면 다시 돌릴 것), `_guard_pose`/`_guard_anim`. 보스 막기 자세도 원 대신 푸른 몸빛
- 하트 공격: 던지는 5종은 `sub_<모양>_fly`(pixelfx 새 효과 projectiles/sub-throw, 크기는 `scale` 0.6으로 다시 찍음), 성수 깨짐 `sub_flask_burst`, 번개 책·시계는 `_raise_sub`로 손 위에 아이콘. 피해·범위는 그대로

## 아르덴 공격·방어 동작 시트 (2026-12-27)
- `python3 tools/arden_rig.py` → `assets/sprites/hd/player_arden_act.png`(144x112칸 16열 13행, 몸 가운데 x72, 발 y86). 머리·가슴·어깨 갑옷은 player_arden.png 서기 그림에서 자르고 팔다리·검·망토는 새로 그림. 핵심 자세는 `sheet()`에 (프레임, {값})으로 적음
- 행: 0~2 콤보 1·2·3타(가로·내려·회전), 3 올려베기, 4 방어 마법 쓰기, 5 방어 태세 되풀이, 6 막기, 7 받아치기 자세, 8 튕겨내기, 9 내려찍기 낙하, 10 점프(칸은 velocity.y로 고름), 11 착지(`LAND_TIME`, 움직이면 바로 끊김), 12 이단 점프 공중제비(`FLIP_TIME`). 공격 줄은 0~4 예비 / 5~9 타격 / 10~15 거두기로 판정 시간에 맞춤
- player.gd `ACT_*`, `_act_frame`/`_hd_sheet`(그림 바꿔 끼우기). `player_<캐릭터>_act.png`가 있으면 그 캐릭터도 자동으로 씀(네 명 모두 있음, 아래 "주인공 네 명 동작 시트"). 방어 마법 동작 `_guard_cast`는 움직이거나 공격하면 끊김, 피해·범위·시간은 그대로
- 무적(F4) 중에는 하트·MP를 쓰지 않고 MP가 늘 가득, 이동 `GOD_SPEED` 1.6배
- 화살 `proj_arrow` 그림은 pixelfx 시트를 60%로 줄인 것(배율은 플레이어·적 모두 0.5)

## 주인공 네 명 동작 시트 · 생존자 색 (2026-12-27)
- 보르크·리젤·이안: `python3 tools/hero_rig.py` → `player_{borg,lisel,ian}_act.png`(아르덴과 같은 칸·행 순서, 13행. 이안만 콤보 4타 회전이 있어 행 13이 하나 더 있음). 캐릭터별 색·무기는 `SPEC`, 자세는 `rows_borg/rows_lisel/rows_ian`
- 다리는 arden_rig.py `leg()`가 그림(정강이받이 `plate`, 부츠 `boot`, 무릎, 뒷발 들기 `heel_up`, 어두운 외곽선), hero_rig.py도 씀. 자세 키 `mir`는 온몸을 뒤집어 왼쪽을 보게 함(회전 베기에서 실제로 한 바퀴 돌아 보이게)
- player.gd `ACT_SPIN` = 캐릭터별 회전하는 타(아르덴·리젤 3타, 이안 4타, 보르크 없음). 탄을 쏘는 기본 공격(리젤)은 탄이 나가는 순간에 휘두르는 칸이 오게 `a1`을 당김
- 생존자 창백한 얼굴: tools/sprite_cleanup.py `flesh()`/`NINA`로 니나(청록 옷·갈색 머리)·마르타·레오·고드윈 살색을 고침. 레오 등의 알아보기 힘든 석궁은 `leo_quiver()`가 화살통으로 바꿈. NPC 시트를 다시 만들면 다시 돌릴 것

## 몬스터 공격 동작 · 이펙트 (2026-12-26)
- 공격 동작 시트 `assets/sprites/hd/enemy_<종류>_act.png`(포탑 뺀 25종): `python3 tools/enemy_rig.py [종류]`가 걷기 시트 첫 칸을 관절 조각으로 잘라 만듦(numpy+scipy, 종류별 자세 `tools/enemy_rig_data.py`). 160x128칸 8열, 칸 가운데 = 걷기 시트 칸 가운데. 행: 0 예고, 1 타격(0~1번 칸이 이미 뻗은 그림 = 피해가 들어가는 순간), 2 서서 숨쉬기(mage 떠 있기, bat 매달리기), 3 걷기(spellblade만), 4·5 두 번째 공격(harpy 깃털, dread_knight 돌진). 발밑 그림자 없음. 걷기 시트를 바꾸면 다시 돌릴 것
- enemy.gd "공격 동작 시트" 구역: `_strike(행)`이 타격 동작과 이펙트를 같이 시작, `_act_frame`이 칸을 고름(-1이면 예전 시트), `STRIKE_ENDS`가 칸 시간. 시트가 없으면 예전 그림. 피해·범위·예고 시간은 그대로, 쏘는 적은 쏜 뒤 0.3초·마검사는 0.35초 발을 멈춤
- 종류별 이펙트 `MOB_FX`(휘두르는 순간), 탄 그림과 나오는 자리 `SHOT_LOOK`(판정은 그대로, 그림만 손끝에서 시작), 주문 모으기 `CHARGE_AT`. **새 몬스터를 넣으면 MOB_FX(쏘는 적은 SHOT_LOOK도)에 추가**. 색 없는 베기 `arc_*_bone`(tools/skill_fx.py), `claw_venom/shadow/frost`, 순간이동 `mob_blink`, 탄 `mob_bone/knife/feather/crescent/skull`(pixelfx 새 효과 projectiles/mob-shot)

## 거대어 수조 · 타격음 · 도트 다듬기 (2026-12-27)
- 방별 배경: 방 키 `"bg": "이름"` → `assets/bg/<이름>_far.png`·`_mid.png`(없으면 구역 배경), 배경 위 이펙트 `BG_ART_FX`. 수조 배경은 `python3 tools/cistern_bg.py`, 배수관 물줄기 pixelfx `drain_fall`(원본 tools/pixelfx/water)
- 소리(tools/make_sfx.py): `strike` 때리고 맞는 타격음, `plunge` 내려찍기 휘두름, `slam` 내려찍기 착지(+ `crusher_dust` + 화면 흔들림 `_shake`). 무적(F4)이어도 맞으면 소리·흔들림은 남
- 아르덴 3타: 회전 칸 6장이 동작 시간의 13~67%에 나뉘어 보이게 함(player.gd `_act_frame`), 3타 길이 0.58·판정 끝 0.30. 한 타가 끝나고 `CHAIN_KEEP` 0.3초 안에 누르면 다음 타로 이어짐(모든 캐릭터)
- `python3 tools/sprite_cleanup.py [시트]`: 자동 생성 시트에 섞인 흰 줄·불꽃 얼룩·잘린 몸, 주인공 구르기를 고침. 다듬은 PNG에는 "cleaned" 표시가 있어 건너뜀. pixellab_hd.py·hero_guard.py로 시트를 다시 만들면 다시 돌릴 것

## 보스 고유 기술 (2026-12-27)
- 보스 13명은 기술이 거의 겹치지 않는다. boss.gd "보스마다 하나뿐인 기술" 구역: 예고 시작 `_sig_prepare`(맞을 자리를 미리 깖) → 발동 `_sig_start` → 발동 중 `_sig_active`. 새 기술은 SKILL_DEFS + BOSSES "skills" + `SIG_RANGE`(쓰기 좋은 거리) + 이 세 함수. 옛 공용 기술 leap·fan·rain·seeker는 없앰, nova는 왕만
- 고유 기술: 기사 gatefall(쇠창살) / 도적 대장 smokebomb·clonedance / 묘지기 boneslam·gravehands·bonerain·miasma·ribs / 시계탑 piston·pendulum·timebomb·rewind·clockhands / 사서 bookorbit·pagestorm·runeseal·frostverse / 간수장 macecombo·ironball·cagefall·ballspin / 비룡 tailsweep·clawrush·firebombs·flyby·sunbeam / 왕 kingrend·kingdash·shadowswords·darkbeam·starfall / 거대어 tidalwave / 단장 greatsweep·execute·volley·ghostcharge / 폭풍의 여왕 featherfall·chainbolt / 금서의 묘지기 reap·scythe·belltoll·coffins·wisps / 혼돈 gaze·tendrils(echo는 다른 보스 고유 기술을 흉내)
- `Hazard` 내부 클래스(`_haz`, 그룹 "boss_hazards"): 예고 → 판정 → 사라짐. mode: swing 시계추 / hand 시곗바늘 / tether 철구 / orbit / beam / gaze / ring 종소리 / flood 해일. 시간은 실제 초(`_real`). 포효·쓰러짐 때 `_clear_hazards`. 던지는 물건은 `_throw`(Projectile art·fall·hang·orbit·back_at·bounces·pool)
- 예고 그림은 `Warn` 내부 클래스(warn_floor 바닥 띠 / warn_lane 갈매기 / warn_shaft / warn_mark 느낌표 / warn_ring / draw_chain, 시트 `warn_*`). 붉은 네모(draw_rect)로 예고하지 말 것. 고유 기술의 최소 예고 `SIG_LEAD` 0.62초·붙어 치기 0.45초
- 페이즈 전환 포효 뒤에는 보스마다 "rage_skill"
- 거대어 해일(사용자가 그림에 표시한 규칙): 수면에서 `FLOOD_UP` 176px까지 덮음 = 아래 줄 발판은 맞고 **맨 위 줄 발판에서만 피함**, 구르기·점프로 못 넘김(`strict`). 예고 `FLOOD_WARN` 4.5초(실제 초). 방의 발판 높이를 바꾸면 FLOOD_UP도 고칠 것 물속도 바닥까지 모두 맞음(2026-12-27): 물속 예고·물살은 `_draw_flood_deep`, 앞머리는 pixelfx 새 효과 `undertow`(원본 tools/pixelfx/water/undertow.js)
- 이펙트: `python3 tools/boss_fx.py [이름]`(pixelfx 새 효과 projectiles/boss-throw·impacts/warn-mark + 기존 효과 색 바꾸기, pixelfx를 저장소 옆에 클론), 이펙트 팩에서 king_rend·solar_beam·chain_bolt(`tools/skill_fx.py`)

## 리젤 지팡이 속성 기술 (2026-12-27)
- 리젤의 K·위+K·아래+K는 든 지팡이·완드의 속성(불·얼음·번개·비전)에 따라 바뀜. player.gd `STAFF_ELEMENT`(지팡이 → 속성. 없으면 ITEMS "ranged" → "status" → 비전 차례로 정함, **새 지팡이를 넣으면 여기에도 추가**), `ELEMENT_SKILLS`(속성 → k 탄 / upk 떨어지는 마법 / downk 앞으로 달리는 벽), `weapon_element`/`element_of`/`element_text`. 든 지팡이 속성이 늘 먼저, 오브 반지 속성은 지팡이를 안 들었을 때만(2026-12-27 사용자: 번개만 나가던 것). 서브웨폰(번개 책 등)은 K와 상관없음
- 내부 클래스 `SpellFall`(가까운 적 자리로 떨어짐, "hits" 초마다 원 안 피해, 번개는 "strikes" 마리), `SpellWall`(바닥을 따라 달림, 벽에 닿으면 사라짐, 숨은 룬 벽을 엶. 옆방으로 이어진 방 끝(벽 칸 없음)도 `_room_edge`로 벽처럼 부딪혀 `_crash`)
- 예전 위+K 순간이동은 위+회피(`updodge`), 아래+K 회복은 위+서브웨폰(`upsub`)으로 옮김
- 이펙트 `spell_wall_*`·`spell_fall_*`(room.gd FX_SHEETS): `python3 tools/element_fx.py <pixelfx 폴더>`, 벽은 pixelfx 새 효과 `tools/pixelfx/projectiles/element-wall.js`

## 리젤 영창 · 보스방 장식 · 묘지기 관절 시트 (2026-12-27)
- 영창(리젤만): K를 누르고 있으면 모으고 떼면 나감. player.gd "리젤 영창" 구역 `CHARGE_TAP` 0.16초(이보다 짧으면 예전 그대로)·`CHARGE_FULL` 1.5초, `_begin_charge`/`_update_charge`/`_end_charge`, 모은 정도 0~1을 `_charged(sp, c)`가 기술 수치로 바꿈. 위·아래는 누른 순간에 정해지고, 맞기·구르기·근접 공격·캐릭터 바꾸기·대화로 끊김(MP는 뗄 때만 씀)
- 탄: 반경 +14c·피해 x(1+1.6c), 큰 그림 `spell_big_<속성>`, 부딪히면 `Wave._blast`(`spell_burst_<속성>`, 피해 60%). 떨어지는 마법: "count" 개(큰 것 1→3, 낙뢰 3→6). 월: 단계표 `WALL_STAGES`(1·2·3단 = 소리·고리가 나는 때)로 달리는 시간 x1·1·1.05, 방어벽이 남는 길이 약 180·310·530px(사용자: 700은 너무 길다, 이 이상 늘리지 말 것), 물결 1·2·3겹, 3단은 끝에서 폭발(반경 80, 월 피해의 절반), 높이는 1·1.06·1.12배(2026-12-27 사용자 "2단 3단 차이가 없다") + 지나간 자리에 `SpellBarrier`(`BARRIER_TIME` 1.5초, 56px마다 한 칸, 0.5초마다 월 피해의 30%와 밀어내기, 적의 탄은 `Wave.shots_of`로 찾아 없앰, 회오리 제외). 2026-12-27 사용자가 너무 크고 넓다고 해서 줄임: 크기는 이 이상 키우지 말고 세기는 피해 배율로
- 이펙트 16장: `python3 tools/element_fx.py <pixelfx 폴더> [이름 ...]`, 방어벽은 pixelfx 새 효과 `tools/pixelfx/projectiles/element-barrier.js`
- 보스방 장식: 도형 대신 도트 18장 `assets/decor/boss/*.png`(`python3 tools/boss_decor.py`). room.gd `BOSS_DECOR` 표(보스 → 장식)와 `_draw_boss_decor`, 도깨비불 같은 움직이는 것은 `_place_boss_fx`(pixelfx). 새 보스방 장식도 도형 말고 여기에 추가
- 망자의 묘지기: `python3 tools/gravekeeper_rig.py` → `hd/boss_gravekeeper.png`(간수장·사서와 같은 256칸 16x6 관절 시트, 행 2 내려치기·3 영혼 등불 들기·4 퍼 올려 던지기). 옛 거상 그림(tools/make_colossus.py)은 시트가 없을 때만 씀

## 리젤 달리기 (2026-12-27)
- 리젤은 한 걸음이 5장이라 두 걸음(왼발·오른발)이 10장. 시트 17~18행 `run_full`(초당 20장), player.gd `_update_sprite_hd`가 이 행이 있는 캐릭터면 run 대신 씀. 이안도 같은 방식(아래). 아르덴·보르크는 4장씩 8장이라 그대로
- `python3 tools/pixellab_hd.py runfull lisel 6 10`(runraw 6~15번). 시트를 다시 만들면(sheet·runloop) 막기 행처럼 다시 돌릴 것. 달리기를 새로 뽑을 때는 8장 안에 두 걸음이 다 드는지 먼저 확인

## 이안 서기·달리기 (2026-12-27)
- 서기: `python3 tools/sprite_cleanup.py ian_idle`이 player_ian.png 0행을 0번 칸 자세에서 8장 숨쉬기로 다시 만듦(몇 번 돌려도 같음). 장 수·빠르기는 player.gd `HD_IDLE`(인벤토리 미리보기도 씀). 시트를 다시 만들면 다시 돌릴 것
- 달리기: 리젤처럼 두 걸음 10장이 17~18행 `run_full`(초당 20장). PixelLab animate-with-text-v3로 달리는 자세에서 시작해 뽑은 `runraw` 16장 중 4~13번, `python3 tools/pixellab_hd.py runfull ian 4 10`. 시트를 다시 만들면 다시 돌릴 것. 서 있는 기준 그림에서 뽑으면 걷기처럼 나오니 달리는 그림을 첫 장으로 줄 것. 관절 인형·기존 그림 짜깁기 달리기는 사용자가 "로봇임?", "픽셀랩으로 그리면 되잖아"라고 해서 뺐음

## 문지기 기사 관절 시트 (2026-12-27)
- `python3 tools/knight_rig.py [미리보기 폴더]` → `hd/boss_knight.png`(256x**288**칸 16열 11행, 발 y198. 다른 관절 보스(256칸 6행)와 다름). 기준 그림을 잘라 쓰고 팔·허벅지·검만 새로 그림. 손·발 자리를 적으면 팔꿈치·무릎은 두 마디 계산으로 굽음, 자세는 `sheet_poses()`
- 행: 0 서기 · 1 걷기 · 2 내려찍기 · 3 돌진(9~12 달리는 고리) · 4 가로 베기 · 5 방패 들기 8 + 포효 8 · 6 검 꽂기(쇠창살, 12~15 버티는 고리) · 7 올려 베기(검기) · 8~10 거두기(8장씩)
- boss.gd `_knight_frame`(기술 → 줄 `KNIGHT_ROW`, 연속 베기 `KNIGHT_FRENZY`), 칼 궤적 `_knight_fx`. 피해·범위·예고 시간은 그대로. `pixellab_hd.py boss knight`로 다시 만들면 덮어쓰니 주의

## 이펙트 시트 미리 읽기 (2026-12-27)
- 큰 이펙트 시트를 처음 쓰는 순간 읽으면 30~110ms 멈춤(메테오 끊김의 원인). room.gd `fx_warm(번호들)`이 미리 읽음: PC는 스레드로 두 장씩, 웹은 스레드가 없어 그 자리에서(까만 방 이동 화면). 부르는 곳: main.gd `_warm_fx`(`_load_room` 끝), player.gd `recalc_stats`(장비 바꿈), `_take_sub`
- **새 이펙트를 넣으면** 캐릭터 기술은 player.gd `fx_ids_for`, 보스 기술은 room.gd `FX_WARM_SKILL`(모든 보스 공통은 `FX_WARM_BOSS`), 적은 `MOB_FX`/`FX_WARM_ENEMY`, 누구나 쓰는 것은 `FX_WARM_COMMON`에 추가. 빠져도 그림은 나오고 처음 한 번만 멈칫함
- 메테오(불·얼음)는 불덩이 `spell_drop_*`(초당 60장, 머리가 늘 기준점)와 바닥 폭발 `spell_fall_*`로 나뉨. 불덩이는 player.gd `SpellFall._place_drop`이 화면 프레임마다 옮김(값 `DROP_TIME`·`DROP_FROM`은 tools/element_fx.py `HIT`·`FROM`과 같아야 함). 빠르게 움직이는 큰 이펙트는 시트 안에서 움직이지 말고 이렇게 노드를 옮길 것(30장/초 시트는 144Hz 화면에서 끊겨 보임)
- FX_SHEETS 9번째 값(선택) = 앞에서 이만큼의 칸은 반 칸 길이(30장/초 시트의 앞부분만 60장/초, `spell_fall_arcane`)
- 한글 글: 기본 글꼴에는 한글이 없어 낱말마다 시스템 글꼴을 찾느라 글 하나에 5~12ms가 걸렸음. main.gd `_ready`가 `_font`를 기본 글꼴의 fallbacks에 이어 둠(지우지 말 것). `_refresh_status`는 상태창이 열려 있을 때만 글을 만듦. 첫 처치·약점·레벨업 글자는 `_warm_text`가 방에 들어올 때 미리 그림

## 나머지 보스 8명 동작 시트 (2026-12-27)
- 도적 대장·흑기사 단장·그림자 왕·금서의 묘지기 `python3 tools/act_humans.py [이름]`, 시계탑·폭풍의 여왕·비룡·혼돈 `python3 tools/act_beasts.py [이름]` → `hd/boss_<번호>.png`(문지기 기사와 같은 256x288칸 16열, 발 y198). 공용 부품(자르기·두 마디 관절·망토·시트 묶기)은 `tools/act_rig.py`
- 행: 0 서기 · 1 걷기 · 2 포효 8 + 덤 8(막기 또는 사라지기) · 3부터 공격(예고 8 + 타격 8) · 그 아래 거두기(공격마다 8장, 한 줄에 둘). 공격 줄 수는 boss.gd `ACT_ATTACKS`
- boss.gd `ACT_SKILL`(기술 → [줄, 방식]): hit 한 번 치기 / hold 치고 버티기(12~15 되풀이) / run 달리기 / beat 연속 타격. 새 기술은 여기에 한 줄. `_act_frame`이 칸을 고름. 비룡 입 자리 `_mouth`. 피해·범위·예고 시간은 그대로(비룡 숨결·불덩이가 나오는 자리만 입으로 옮김)
- `pixellab_hd.py boss <번호>`로 다시 만들면 덮어쓰니 주의. sprite_cleanup.py·boss_rig.py unshadow는 폭 4096 시트를 건너뜀

## 이안 독 함정 도트 (2026-12-27)
- 아래+K 함정(player.gd `Trap`): 시트 `venom_trap`(칸 0~11 펼치기 / 12~35 끓는 고리 / 36~47 접기, 칸은 `_frame()`이 고름)과 적을 찌를 때 `venom_bite`. 둘 다 1배(size_mul 0.5). pixelfx 새 효과 `tools/pixelfx/traps/venom-trap.js`(`kind` trap / bite, bite는 앞 14장만 잘라 씀)
- 공중에서 쓰면 바닥까지 떨어진 뒤 펼쳐지고, 계단에서는 비탈에 맞춰 기운다. 피해·범위·시간은 그대로

## 맵 함정 도트 (2026-12-27)
- 바닥 가시 `^`·떨어지는 천장 `K`·움직이는 발판 `m`/`k`와 길: `python3 tools/make_traps.py` → `assets/traps/*.png`(1배). 독 늪 겉면 `swamp_top.png`/`swamp_deep.png`는 pixelfx 새 효과 `tools/pixelfx/nature/bog-surface.js`(64x32 칸 4열 24장, 초당 10장, kind top/deep)
- room.gd `trap_tex`(그림이 없으면 옛 도형)·`draw_trap_row`(왼쪽/가운데/오른쪽/한 칸짜리를 너비만큼 이어 그림). 피해·판정·움직임은 그대로

## 접촉 피해 (2026-12-27)
- 몬스터 전부와 보스 전부 몸에 닿으면 피해. 칼 든 적(SWING_AIS)은 enemy.gd `SWING_CONTACT` 0.7배(휘두르기보다 약함), 포탑은 KINDS dmg 0.6. 돌진 중 1.5배, 굳어 있는 적·흐려진 원령은 없음
- 보스: boss.gd `contact_damage` 10에 기술처럼 `_d()` 배율. 판정은 몸 크기 x `CONTACT_BOX`. `_contact_on()`: 잠듦·등장·포효·쓰러짐·backstab으로 사라진 동안·끌어당기는 기술(`CONTACT_PULLS`) 발동 중에는 없음. 새 끌어당기기 기술은 여기에 추가
- 플레이어: 구르기 무적이면 통과, 내려찍는 중과 착지 뒤 `PLUNGE_SAFE` 0.35초는 player.gd `contact_safe()`로 안 맞음

## 혼자 하는 게임 · 맞딜 막기 (2027-01-03)
- 2P 참가를 뺌: main.gd `players`는 한 칸, 참가·나가기·P2~P4 체력 바·2P 키·인원 체력 배율·동료 부활·인원 업적(COOP_BOSS, FULL_PARTY_BOSS)이 없음. 연결된 모든 패드(device -1)가 같은 플레이어를 움직임. Enter는 메뉴 확인에만 씀. 캐릭터 4명과 협동 금고(Q로 바꿔 가며 열기)는 그대로
- 맞딜 막기: ① boss.gd `PRESS_*` 붙어서 계속 맞으면(최대 체력 10%, 빈틈 recover에 맞은 것은 안 셈) 다음 차례에 공통 기술 `shove` 밀쳐 내기(예고 0.5초 `SHOVE_LEAD`, 그림은 포효 `_look_state`, 거대어 제외) ② player.gd `TRADE_MULT` 때리다가 잇따라 맞으면 받는 피해 x1 → 1.25 → 1.7 → 2.2 → 2.7, 4초(`TRADE_RESET`) 안 맞으면 풀림 ③ `BOSS_HIT_RATE` 보스전 피해는 최대 체력 비례 바닥값(기술 피해 1마다 0.45%). 보스전인지는 그룹 "boss_awake"로 앎
- 보스 체력: 기사 320→520, 시계탑 620→1150, 사서 680→850, 간수장 950→1150, 단장 1050→1400, 폭풍의 여왕 880→1200, 금서의 묘지기 820→1000
- 시험 기준: 구역 적정 레벨 + 그 구역 상점·드롭 최고 장비로 가만히 서서 공격만 누르는 봇이 보스를 잡는 동안 잃는 체력(최대 체력 배수). 바꾸기 전 평균 0.5 안팎 → 바꾼 뒤 대부분 1 이상(물약 없이 쓰러짐). 보스 수치를 바꾸면 이 기준을 다시 볼 것

## 보스 새 기술 26개 (2027-01-03)
- 보스 13명에 둘씩 더함(앞 = 처음부터, 뒤 = 2페이즈부터, 거대어는 둘 다 처음부터). 피하는 방법이 서로 다르다
  - 기사 shieldpush 방패 밀기(앞에서 때리면 막힘, 뒤로 돌기)·keyturn 열쇠가 세 번 돌고 불티 / 도적 대장 bladefan 공중 단검 부채·deathmark 쫓아오는 표식 / 묘지기 skullroll 벽에 튕기는 해골·tombs 묘비에서 원혼 / 시계탑 steamvents 번갈아 뿜는 김·gearwall 낮은/높은 톱니 벽 / 사서 bookpress 덮이는 책·pagecage 낱장 감옥 / 간수장 shackles 족쇄 덫·chainnet 비스듬한 사슬 / 비룡 heatwind 밀어내는 열풍·firewall 조여 오는 불길 / 왕 swordline 좌우 검·judgement 방 반쪽씩 / 거대어 whirlpool 소용돌이·bubblemines 거품 기뢰 / 단장 bombard 뒤쫓는 포격·earthbreak 온 바닥 세 박자 / 폭풍의 여왕 windcut 바람 칼날·stormeye 움직이는 안전지대 / 금서의 묘지기 scythewheel 나선 낫·requiem 혼불 촛대 둘레만 안전 / 혼돈 implode 등 뒤에서 모이는 별·mimic 지나온 길을 밟는 그림자
- 코드는 boss.gd `_sig2_prepare`/`_sig2_start`/`_sig2_active`(각각 `_sig_*` 끝에서 부름). `Hazard` 새 mode: zone(가운데 띠만 안전, `half`/`half_from`/`vel`) line(비스듬한 줄) spiral press rise pull mimic, 옵션 track(예고 중 쫓아옴)·tile(바닥에 까는 시트)·burst_fx·fx_cut. `Projectile.orbit_on`(플레이어 머리 위 반원)·`art_rot`
- 달려가야 피하는 기술의 최소 예고는 `SIG_LEAD_OF`(실제 초). 예고를 줄이지 말 것: judgement·requiem은 이 시간이 있어야 안전한 쪽까지 닿는다
- 이펙트 14장은 `python3 tools/boss_fx.py <이름>`(pixelfx, 새 효과 tools/pixelfx/melee/cut-line.js, projectiles/boss-throw.js에 모양 7개 추가)

## 미완료 / 다음 후보
- 하트/서브웨폰/부술 수 있는 장식: 구현됨 (아래 "하트·골드·장식" 참고). 원거리 K는 MP, 서브웨폰은 하트
- 상점: 휴식처 두 석상 사이 상인(main.gd `_place_merchant`, `ShopMenu`, `Merchant`). 판매 목록 `_shop_stock`(소모품 → 이 구역 한정 상품 → 공통 장비. 공통은 구역별 점수 상한, 한정 상품은 ITEMS의 `"shop_zone": 구역`(drop 0, 구역마다 3개, 목록에 ★, `ShopMenu.is_local`)), 값 `ShopMenu.price_of`, 되팔기 1/4. 골드 `gold`/`add_gold`
- 파일 세이브: `user://savegame.json` (main.gd `_write_save_file`/`_read_save_file`), 세이브 지점에서 저장, F9 두 번 = 새 게임(타이틀 건너뜀). 플레이 시간 `play_time`도 저장
- 설정 메뉴: main.gd `OptionsMenu`(타이틀 "설정"과 게임 중 Esc 공용). 배경 음악·효과음 0~10, 전체 화면, 창 크기 `WINDOW_SIZES`, 키 바꾸기(겹치면 서로 바꿈, 메뉴 키 `RESERVED` 금지). 바꾼 키는 player.gd `KEY_BINDS`/`key_for`/`set_key`(InputMap 키보드 입력만 교체, 패드 고정), settings.cfg [keys] p1_jump=물리 키코드
- 타이틀 화면: main.gd `TitleScreen`(이어하기/새 게임/설정/종료, 밤하늘·횃불 pixelfx 시트 `title_sky`/`title_torch`). 2026-12-19 도트 타이틀: `tools/make_title.py`(PIL)가 `assets/title/`에 배경 title_bg(384x216, 3배로 그림. 2026-12-27 다시: 사용자 참고 그림 분위기의 보랏빛 노을 골짜기. 안개 낀 호수·숲, 오른쪽 바위 언덕 위 성(왼쪽 노을빛을 받음), 단풍나무, 앞 절벽에 선 일행. numpy로 칠하고 바이어 디더 72색으로 줄임, 주인공 테두리는 노을빛 오른쪽). 같은 날 다시: 배경은 PixelLab(generate-image-v2, 참고 그림 구도를 글로만 설명)으로 뽑은 그림 `tools/hd_src/title/pixellab_v31.png`를 어둡고 암울하게 색만 바꾸고 성 창문 불빛만 살린 것(`title_bg_dark.png`와 같음). **make_title.py를 돌리면 title_bg가 옛 그림으로 덮이니 그 뒤 title_bg_dark.png를 다시 복사할 것.** 일행은 성을 바라보는 뒷모습 `assets/title/party_back.png`(64칸 2열 4행 아르덴·보르크·리젤·이안, 숨쉬기 2장, 발 y61, 2배, `_add_party_back`/`BACK_SPOTS`). 게임 속 새 도트 기준 그림(tools/hd_src/<캐릭터>/base.png)을 PixelLab generate-8-rotations-v3로 돌린 것(원본 tools/hd_src/title/back/, 이름의 방향이 한 칸 어긋나 nw_ = 완전 뒷모습). 없으면 HD 시트 옆모습(`_add_party_hd`), 그것도 없으면 옛 title_party(`_add_party`)·로고 title_logo(왼쪽 위)·메뉴 액자 title_panel(NinePatch 16, 메뉴는 로고 아래 왼쪽 칸 `PIX_MENU_CX`)·칼 커서 title_cursor·주인공 4명 뒷모습 title_party(32x40 칸 4행x4프레임, 바람에 망토 흔들림, `_add_party`) 생성(`python3 tools/make_title.py`). 글꼴 갈무리11 Bold `assets/fonts/Galmuri11-Bold.ttf`(OFL, 12·24 크기만). 이펙트 pixelfx `title_embers`(새 효과 weather/ember-drift, 원본 tools/pixelfx/weather/ember-drift.js)·`title_bat`(critters/bat). 그림이 없으면 옛 도형 타이틀(`_pix` false) 설정은 `user://settings.cfg`(음악·효과음 0~10, 전체 화면), room.gd `bgm_user_db`/`sfx_user_db`로 적용
- 엔딩: 왕 처치 → 엔딩 대화 → `EndScreen` 크레딧(main.gd `CREDITS` 상수, 보스 목록, 기록) → THE END + 불꽃놀이(`end_firework`) → 타이틀로
- 문 도트(2026-12-15): `python3 tools/make_tiles.py doors`로 `assets/tiles/door_zone<N>.png`(방 사이 문 28x40, 보스 창살 닫힘/열림, 봉인 M, 자물쇠 L, 열린 틀, 각 16x64를 2배). room.gd `DOOR_ART`/`_door_tex`/`_draw_gate_doors`(세로 줄 `_gate_columns`, 4칸이 아니면 위·가운데·아래로 잘라 씀). 문이 닫히고 열릴 때 `set_gate`가 pixelfx `gate_slam`/`gate_rise`(impacts/gate-slam, 원본 tools/pixelfx). 재질은 make_tiles.py `DOOR_THEMES`
- 벽·배경 도트: `tools/make_tiles.py`(PIL)로 `assets/tiles/zone<N>.png`(32px 칸 8열x2행: 벽 무늬 8 + 윗/아랫/왼/오른 테두리), `assets/bg/zone<N>_far.png`(하늘·달, 스크롤 0.1), `zone<N>_mid.png`(성 안쪽 벽, 창 투명, 스크롤 0.5) 생성. room.gd `draw_wall_tile`(진짜 벽·가짜 벽 덮개·부서지는 벽 공용, 새 벽 문자도 이걸로), `BgLayer` 내부 클래스(패럴랙스), 배경 촛대 불꽃 `BG_FLAMES`(make_tiles.py 출력과 맞출 것)·pixelfx `bg_wisp`/`bg_arcane`/`bg_brazier`/`candle`. 9구역 이상은 1~8구역 그림 재사용, 파일 없으면 옛 색 도형
- 도트 다시 찍기(2026-12-18): 플레이어 4명은 make_sprites.py "새 플레이어 도트" 구역 `hero_draw`(캐릭터 스펙 'hero' = 손으로 찍은 머리·몸통 격자 14x20 + 명암 팔다리 `limb`/IK 다리·망토·로브·목도리, 자세 사전은 예전과 같음). 옷 색을 바꾸면 player.gd PALETTE_SLOTS도 고칠 것. 사람형 적 17종은 `enemy_hero`(예전 스펙 색으로 머리 틀 `EH_HEADS` 7 + 몸통 틀 `EH_TORSOS` 4, 12x13 격자), 사람형 보스 6명은 `boss_hero`(같은 틀을 `scale2x`로 24x26, 깃털 `boss_plume`·왕관 `boss_crown`·어깨 갑옷 `pauldron`). 짐승·기계형(body_fn)과 NPC는 예전 그림 + 명암 팔다리(`tones3`) + 같은 색 덩어리 명암 `rim_shade`(outline 안, numpy+scipy 필요). 묘지기(gravekeeper)는 뼈의 거상 `tools/make_colossus.py`(프레임 288x320, BOSSES "sprite_scale" 1.0, "size" 90x190, 키 큰 몸은 _ready에서 위로 올림), make_sprites.py는 `COLOSSUS_BOSSES`를 건너뜀
- 새 그림체(어두운 도트, PixelLab, 2026-12-19): `tools/pixellab_hd.py gen|sheet [캐릭터]`. 기준 그림 `tools/hd_src/<캐릭터>/base.png`(64칸, 오른쪽 보기) → 동작별 프레임(PixelLab animate-with-text-v3, 키는 환경 변수 PIXELLAB_KEY) → `assets/sprites/hd/player_<캐릭터>.png`(96칸 8열 7행 idle/run/jump/attack/hit/dodge/shoot, 발 y78, 1배). player.gd "새 그림체 시트" 구역 `HD_ANIMS`/`_update_sprite_hd`가 이 시트가 있으면 먼저 씀(무기별 그림·색 바꾸기는 꺼짐). 시트가 없으면 예전 그림 그대로. 몬스터 26종 `enemy [종류]`(64칸 기준 그림 → 걷기 4·공격 8, `enemy_<종류>.png` 96칸 4x4 = 예전 48칸 2배 자리, enemy.gd가 hd/ 시트면 배율 1/2), 보스 12명 `boss [번호]`(128 기준 → 192칸 4x4 서기·걷기·예고·공격, 발 y134, boss.gd 배율 1/2, 뼈의 거상 gravekeeper는 빼고 예전 그림). 시트를 만들 때 동작 프레임 색을 기준 그림 색으로 맞추고(`_lock`) 공격 8장 중 덜 번쩍이는 2장씩 고름(`_pick`). 새 공격 이펙트(pixelfx): 리젤 기본 베기 `slash_arcane`, 이안 단검 콤보 마무리 `dagger_flurry`, 치명타 `crit_hit`(player.gd `_hit_in_box`)
- 애니메이션 다듬기(2026-12-19): 플레이어 HD 시트 9행(+attack2·attack3). player.gd `HD_ATK_DIR`(캐릭터별 콤보 1·2·3타 h 가로 / v 세로 / up 올려베기, 보르크는 v,h,up), `_hd_atk_row`, 시트 높이로 행 수(`_hd_rows`). 가로 베기 이펙트 `slash_h`/`slash_h_ember`(보르크)/`slash_h_arcane`(리젤) = slash 시트를 위아래 뒤집고 납작하게. 달리기는 `pixellab_hd.py runloop <캐릭터>`(16장 만들고 끊김 없는 8장 고리 고름), 적·보스 걷기 `walkloop <종류>`/`bosswalk <번호>`. 포탑 turret = 돔 포탑(enemy.gd "돔 포탑" 구역 `_setup_turret`/`_update_turret`, `assets/sprites/hd/turret_dome.png`+`turret_barrel.png`, 포신이 플레이어를 따라 돌고 포구에서 쏨). NPC HD `assets/sprites/hd/npc_<번호>.png`(96칸 4x3, 1배, `npc`/`npc_sheet` 모드), main.gd Npc가 먼저 씀. 배경 `tools/hd_bg.py [구역]`이 `tools/hd_src/bg/z<N>_far/mid.png`(PixelLab)로 `assets/bg/zone<N>_*.png`를 만듦(make_tiles.py를 다시 돌리면 덮어쓰니 주의), room.gd BG_FLAMES는 새 그림 촛대 자리
- 3타·대시·점프·던지기(2026-12-19 밤): 플레이어 HD 시트 13행 = idle·run·jump·attack·hit·dodge·shoot(6장)·attack2·attack3·dash·throw·cast·uplift. 3타 마무리는 한 바퀴 회전 베기(`HD_ATK_DIR` 셋째 "spin", 이펙트는 앞쪽 큰 가로 궤적 + 등 뒤 궤적 `spin_back`), 올려베기(W+공격)는 uplift 행 + slash_up. 대시 능력이 있고 앞으로 회피하면 dash 행 + 잔상(`_dash_ghost`), 없으면 구르기. 점프는 2~3 오름·4~5 꼭대기·6~7 떨어짐(앞 두 장은 땅 자세라 안 씀), 대시는 3~4 출발 뒤 5~7 반복, 착지 순간 `_land_pose` 0.08초 웅크림. 서브웨폰은 `_shoot_kind` "throw"(단검·도끼·성수·십자가·방패, 손으로 던짐)·"cast"(번개 책·시계), 기본 원거리 K만 "shoot". 몬스터·보스 시트 발밑 그림자는 `pixellab_hd.py unshadow`가 지움(enemy/boss 시트를 만들 때 자동)
- 걷기·달리기·활·던지기·석상·배경 v2(2026-12-19 밤): 방향키 한 번 = 걷기(`WALK_RATE` 0.72, HD 시트 14행 walk), 같은 방향 두 번(`DOUBLE_TAP` 0.3초 안) = 달리기(`RUN_RATE` 1.12, run 행, `_running`). 원거리·서브웨폰은 `_launch_proj`가 자세를 먼저 시작하고 `SHOOT_RELEASE`(활 0.36·던지기 0.34초) 뒤에 탄을 만듦(`SHOOT_LEN` 활 0.6·던지기 0.52·주문 0.5). 던진 무기는 손 높이(y -16, 앞 40)에서 나감. 세이브 여신상·워프 아치 새 그림 `assets/sprites/hd/statue_save.png`/`statue_warp.png`(PixelLab, 1배, 원본 tools/hd_src/statue): room.gd `_draw_statue`가 hd/를 먼저 씀, 있으면 옛 기둥·그리핀은 안 그림, 구슬 `HD_SAVE_ORB_UP`, 포털 `HD_WARP_PORTAL`. 배경 v2: `python3 tools/hd_bg.py v2 [구역]`이 `tools/hd_src/bg2/z<N>_mid_px.png`(PixelLab pixen 512x384)에서 끊김 없는 되풀이 구간을 찾아 어둡게(`DIM`) `assets/bg/zone<N>_mid.png`로. 창까지 그림 안에 그려져 far는 거의 안 보임, `BG_FLAMES` 비움(그림 안 횃불). BgLayer는 멈춘 동안에도 돎(처음 방이 까맣던 문제). aq4의 잘못 놓인 S(세이브 보석) 지움
- 오브젝트 새 도트(2026-12-20): `assets/sprites/hd/prop_barrel.png`·`prop_crate.png`(room.gd Prop `_tex`, 1배, 바닥 가운데), `chest.png`(main.gd Pickup "chest"), `merchant_stall.png`(main.gd Merchant, 두건 상인+노점 한 장). 원본 tools/hd_src/props. 아르덴 장궁은 `BOW_LEN` 0.85·`BOW_RELEASE` 0.61·`BOW_CURVE`(끝까지 당긴 4번 장을 버틴 뒤 5번 = 화살이 떠난 장, shoot_05에서 화살을 지움). 이안 달리기·대시는 두건이 펄럭이지 않게 다시 뽑음. 달리기는 `_move_anim`/`_move_t`로 첫 장부터
- 활 자세·적 애니메이션·아이템·인벤토리 도트(2026-12-20): 아르덴 shoot 행 = 꼿꼿이 선 올림픽 궁술 자세(PixelLab 시드 71, tools/hd_src/arden/shoot_*), 화살은 어깨 높이(y -18, 앞 40). 몬스터 기준 그림이 왼쪽을 보던 4종(automaton·bonethrower·skeleton·soldier)은 칸마다 좌우 뒤집음(`pixellab_hd.py` `FACE_LEFT`, 뒤로 걷던 원인). 활·석궁(`BOW_ENEMIES` archer·crossbow)은 예고·공격 행을 몸을 젖히지 않은 당기기·놓기 그림으로, enemy.gd `SHOOT_TELL` 0.45초 전부터 당기며 머리 위 느낌표, 떨림·늘이기 없음. 칼 든 적(ai melee·heavy, `SWING_AIS`)은 붙어서 꾸미는 휘두르기 반복을 없애고 `_special`에서 느낌표 예고(`SWING_WIND` 0.4/heavy 0.55) → `_swing`이 공격 행과 같은 순간 앞쪽 상자에 피해, 몸통 접촉 피해는 2026-12-27에 다시 넣음("접촉 피해" 참고). 상인 숨쉬기 `assets/sprites/hd/merchant_idle.png`(노점 3장, 0 0 1 2 2 1 순서 5장/초). 세이브 여신상 앞 파란 수정은 그리지 않음(손 위 구슬은 그대로, room.gd `SHOW_SAVE_ORB`). 아이템 아이콘 새 도트 235장 `assets/items/hd/<번호>.png`(32x32, `tools/pixellab_items.py`, 옛 아이콘을 color_image로), room.gd `item_icon`이 hd/를 먼저 쓰고 `draw_item_icon`은 32px이면 `HD_ICON_SIZES`(1배 24·2배 32·3배 48), HUD 서브웨폰도 hd/sub_*. 인벤토리 창 도트 UI `assets/ui/*.png`(`tools/make_ui.py`: panel·box·slot·rim·sel·header 9칸 나눔), InvMenu `_nine`(모서리 그대로, 변·가운데는 조각을 이어 붙임, 2배), 장비 칸 56px, 가운데 캐릭터는 HD 시트 서기 2배(색 바꾸기 안내 숨김), 제목은 Galmuri11 글꼴이 있으면 그걸로
- 칼 든 적·서브웨폰·활 걷기(2026-12-20 낮): 칼 든 적 7종(grunt·soldier·skeleton·automaton·guard·sentinel·dread_knight)은 다리를 땅에 붙인 새 공격 동작(`tools/hd_src/enemy/<종류>/swing_*`, `pixellab_hd.py` `SWING`)으로 1행 예고 4장·2행 공격 4장, 그림 전체 돌리기(`_pose`) 안 씀. enemy.gd `SWING4`/`_swing4`: 예고·공격 시간 진행도로 칸을 고르고 늘이기·떨림 없음. 기술 중(`_wind`/`_dash_t`/`_recover`)에는 `_decide_direction`을 건너뜀 = 방향·점프를 다시 맞추지 않음, 따라 점프는 플레이어가 높은 땅에 서 있을 때만. 던지는 서브웨폰은 player.gd `SUB_TEX` → Wave `tex`(새 도트 아이콘, `_draw_tex`), 서브웨폰 이름 한글. 아르덴 HD 시트 15행 `shootwalk`(활을 당긴 채 걷기, BOW_CURVE 2~4번 동안 땅에서 움직이면). 직업 조사 `topic_ko`(은/는). 장비 설명 칸 추가 줄은 능력치 아래 `ly`부터 차례로
- 오브젝트 옆모습(2026-12-27): prop_barrel(PixelLab 옆모습, 원본 tools/hd_src/props/barrel_side_src.png, 아래 그림자 지우고 바닥 평평하게)·prop_crate(손으로 그린 정면 40x36)·chest(옆모습, chest_side_src.png). 3/4 위에서 본 그림이라 떠 보이던 것. room.gd Prop과 main.gd Pickup "chest"는 바닥에 3px 어두운 접지 그림자, 상자는 칸 위치(바닥 14px 위) 기준 +14에 바닥을 맞춤(떨어진 상자는 0)
- 도트 스프라이트: `tools/make_sprites.py`(PIL)로 `assets/sprites/player_<id>.png`(6열x7행), `enemy_<variant>.png`(4열x4행, 48x48), `boss_<id>.png`(4열x4행 서기/걷기/예고/공격, 96x96, 2배x보스 scale) 생성. 오른쪽 보기+flip_h. player.gd/enemy.gd/boss.gd `_update_sprite`, 시트 없으면 옛 `_draw` 도형. 플레이어 4, 적 21, 보스 8 모두 있음
- 아이템 아이콘 도트: `tools/make_items.py`(PIL, make_sprites.py 붓 재사용)로 `assets/items/<ITEMS 번호>.png`, `use_<소모품>.png`, `sub_<서브웨폰>.png`, HUD 하트 `heart.png`(20x20, 123장) 생성. room.gd `item_icon(id)`/`draw_item_icon(ci, id, 가운데, 정수 배, 색)`(없으면 false → 옛 도형). 인벤토리 2~3배, 상점 1배(설명 3배), 바닥 드롭·서브웨폰 2배. 새 아이템을 ITEMS에 넣으면 make_items.py에도 그림을 추가할 것
- 휴식처 석상 도트: `tools/make_statues.py`(PIL)로 `assets/sprites/statue_save.png`(여신상 96x136), `statue_pillar.png`(기둥 32x48, 가운데 16줄 되풀이), `statue_warp.png`(아치 문 64x92), `statue_griffin.png`(40x56). room.gd `_draw_statue`/`_draw_statue_pillar`(2배), 빛은 `_place_hub_fx`의 pixelfx `save_orb`(arcane-orb 푸른 색)·`warp_portal`(arcane/portal). 그림이 없으면 옛 도형
- 휴식처 석상 도트: `tools/make_statues.py`(PIL)로 `assets/sprites/statue_save.png`(여신상 96x136), `statue_pillar.png`(기둥 32x48, 가운데 16줄 되풀이), `statue_warp.png`(아치 문 64x92), `statue_griffin.png`(40x56). room.gd `_draw_statue`/`_draw_statue_pillar`(2배), 빛은 `_place_hub_fx`의 pixelfx `save_orb`(arcane-orb 푸른 색)·`warp_portal`(arcane/portal). 그림이 없으면 옛 도형
- 아이템 아이콘 도트: `tools/make_items.py`(PIL, make_sprites.py 붓 재사용)로 `assets/items/<ITEMS 번호>.png`, `use_<소모품>.png`, `sub_<서브웨폰>.png`, HUD 하트 `heart.png`(20x20, 123장) 생성. room.gd `item_icon(id)`/`draw_item_icon(ci, id, 가운데, 정수 배, 색)`(없으면 false → 옛 도형). 인벤토리 2~3배, 상점 1배(설명 3배), 바닥 드롭·서브웨폰 2배. 새 아이템을 ITEMS에 넣으면 make_items.py에도 그림을 추가할 것
- 인벤토리 설명 칸(2026-12-27): 새 설명 줄은 InvMenu.paint의 `notes`에 [글, 색]을 더하기만 하면 간격이 저절로 맞음. draw_string을 자리 고정으로 따로 넣지 말 것(맨 아래 비교 줄과 겹침)
- 효과음: `assets/sfx/*.wav` 24종(합성, `tools/make_sfx.py`), 재생은 `RoomFx.sfx("이름", 음높이, dB)` (room.gd 맨 아래, 전체 볼륨 `SFX_VOLUME_DB`)
- 배경 음악(zone1·zone2·zone3·zone7·zone8·boss·ruins2·fortress는 악마성·이스 풍 록/오케스트라로 새로 작곡, `Tune` 클래스에 음 이름으로 멜로디 작성, 배치는 make_bgm.py `TRACKS`, 방 데이터 "bgm" 키로 방별 곡 지정 가능): `assets/bgm/*.ogg` 11곡(zone1~8, hub, boss, boss_final, 합성, `tools/make_bgm.py`, numpy+scipy+ffmpeg), 재생은 `RoomScript.bgm("이름")` 크로스페이드(room.gd 맨 아래, `BGM_VOLUME_DB`). main.gd `_load_room` 끝에서 방에 맞는 곡, 보스전 시작/처치 때 전환. 보스 곡은 `boss_<boss_id>.ogg`(make_bgm.py `BOSS_TRACKS`, `boss_tune` 뼈대), 없으면 `boss.ogg`
- 사용자 플레이 후 밸런스 조정 (보스 난이도, 드롭률 등)
- 오류 보고 시 줄 번호와 함께 받아 수정
