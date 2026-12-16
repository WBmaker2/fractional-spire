# 기술 설계 — 분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)

> 대상: Godot 4.8 stable (GL Compatibility) / PC 웹 + 태블릿 가로 / GDScript
> 기반 에셋: **Deckbuilder Kit** (+ 포함 Inventory Kit), **Card Paths**, Saltmire Spark·Juice, GodotX Label Up, PulseLite UI Sounds, Universal Transition Shader, Settings Menu Lite, Dialogue Manager 등
> 선행 프로젝트: `/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/` (구현·배포 완료) — `feel.gd`, `user_settings.gd`, `scene_transition.gd`+전환 셰이더, `ui_kit.gd`, `credits_panel.gd`, `tools/build_web.py`, `tests/*.gd`, 코드 벡터 마스코트 패턴을 **복사·개조해 재사용**
> 작성일: 2026-12-17 · 상태: 설계 완료, 구현 전

---

## 1. 기술 목표

| 항목 | 목표 |
| --- | --- |
| 엔진 | Godot 4.8 stable (`/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot`) |
| 렌더러 | GL Compatibility (WebGL2, 스레드 없음) |
| 해상도 | 기준 1280×720, stretch `canvas_items` + `expand`. 가로 전용(세로는 회전 안내) |
| 프레임 | 태블릿 웹 60fps 목표, 최소 30fps |
| 빌드 크기 | 원본 PCK **3MB 이하**, gzip 전체 **10.5MB 이하**(wasm gzip 약 9MB 포함) 목표 |
| 입력 | 마우스(클릭·드래그), 터치(탭·드래그), 키보드(1~9 카드, E 턴 종료, H 힌트, Esc 일시정지, M 음소거, ←→ 카드 이동·Enter 선택) |
| 언어 | 한국어. 한글은 Noto Sans KR 서브셋(선행 프로젝트 `tools/build_web.py` 방식) |
| 저장 | `user://fractional_spire_save.json`(기록·도감) + `user://fractional_spire_prefs.cfg`(접근성) + `user://settings.cfg`(Settings Menu Lite) |
| 네트워크 | 없음. 계정·광고·분석·외부 링크 없음 |
| 금지 기술 | C#/.NET, GDExtension, Forward+ 전용 효과(Lit·3D 컴포지터), 서버 |

---

## 2. 프로젝트 구조 (목표)

```
fractional-spire/
├─ project.godot
├─ export_presets.cfg            # Web (threads off)
├─ README.md · CHANGELOG.md · CREDITS.md
├─ docs/                         # 설계·계획·기록 (이 폴더)
├─ addons/
│  ├─ deckbuilder_kit/           # Deckbuilder Kit (MIT) — 포함: inventory_kit/
│  ├─ inventory_kit/             # Deckbuilder Kit이 함께 요구하는 플러그인
│  ├─ (선택) card_paths/         # Card Paths (MIT) — 손패 부채꼴 연출 교체용
│  ├─ saltmire_spark/ · saltmire_juice/ · (선택) saltmire_trail/
│  ├─ godotx_label_up/ · pulselite_ui/ · settings_menu/
│  ├─ (권장) dialogue_manager/ + typewriter blips 소리
│  ├─ (선택) fancy_styleboxes/ · art/icons (@icons)
├─ scenes/
│  ├─ title.tscn                 # 타이틀(시작·도감·설정·크레딧·업데이트 내역)
│  ├─ battle.tscn                # 전투 화면(적·의도·방패 마법진·손패·HUD·소담) — Deckbuilder Kit 전투 화면 개조 또는 자체 구현
│  ├─ reward.tscn                # 카드 보상 3장 중 1장
│  ├─ result.tscn                # 결과(별·기록·다시 하기) / 패배 화면
│  ├─ settings.tscn · credits.tscn
│  └─ overlays/                  # pause_menu, compendium_modal, floor_banner
├─ scripts/
│  ├─ frac.gd                    # class_name Frac — 순수 함수: gcd·eq·cmp·add·sub·mul·to_mixed·parse
│  ├─ battle_rules.gd            # class_name BattleRules — 순수 함수: 방어 판정·흡수·균형·보상 뽑기·힌트 조합 탐색
│  ├─ card_db.gd · enemy_db.gd   # class_name CardDB / EnemyDB — data/*.json 로더·검증
│  ├─ run_state.gd               # 런 상태(층·덱·하트·기록) — 자동 로드 RunState
│  ├─ battle.gd                  # 전투 화면 로직(플레이어 턴·카드 사용·턴 종료·적 턴·연출 호출)
│  ├─ card_view.gd               # 카드 그리기(코드 벡터: 프레임·비용 원·분수·이름)
│  ├─ enemy_view.gd              # 적 코드 벡터(슬라임·골렘·탑지기) + 의도 말풍선
│  ├─ sodam.gd                   # 마스코트 소담(코드 벡터: idle·think·cast·cheer·worry)
│  ├─ feel.gd                    # Spark·GodotxLabelUp·Juice·PulseLiteUI 래퍼(유일한 호출 지점)
│  ├─ audio.gd · ui_kit.gd · scene_transition.gd · pulse_ring.gd  # 선행 프로젝트에서 복사·개조
│  ├─ user_settings.gd           # SettingsData(움직임 줄이기·글자 크기·음소거)
│  ├─ save_game.gd               # class_name SaveGame — 기록·도감 JSON 저장/복원
│  └─ dialogue.gd                # (권장) Dialogue Manager 연결 또는 대안 말풍선
├─ shaders/universal_transition.gdshader
├─ data/
│  ├─ cards.json                 # 카드 12종(시작 5 + 보상 12종 목록)
│  ├─ enemies.json               # 적 3종(균형·페이즈·의도 사이클)
│  └─ tower.json                 # 층 구성·보상 규칙·시드·치유량
├─ art/                          # (최소) 아이콘·배경. 카드·적·소담은 코드 벡터
├─ sounds/                       # 대화 블립·효과음·BGM(직접 합성 또는 OGG)
├─ tests/
│  ├─ test_frac_ops.gd · test_battle_rules.gd · test_hint_solver.gd · test_run_flow.gd · test_save_game.gd
│  └─ test_balance_sim.gd        # 손패 10,000회 시뮬레이션(의도별 정확 조합 확률)
├─ tools/build_web.py · deploy_pages.sh   # 선행 프로젝트에서 복사·개조
└─ build/web/                    # 내보내기 결과 (git 제외 가능)
```

---

## 3. 화면 흐름

```
title.tscn ──(시작)──▶ battle.tscn(1층) ──(완벽 방어로 균형 0)──▶ reward.tscn(3장 중 1장)
   │                         ▲                                        │
   ├─ 도감 모달               │ (층 재도전 / 처음부터)                  ▼
   ├─ settings.tscn          result.tscn(패배/결과) ◀── battle.tscn(2층) ─▶ reward.tscn ─▶ battle.tscn(3층 보스)
   └─ credits.tscn                                                                              │
                                                                                               ▼
                                                                          result.tscn(별 1~3 · 한 판 더 / 타이틀)
```

- v1은 등불 지도 같은 별도 맵 화면 없이 **타이틀 → 3층 연속 런**으로 단순화한다. 층 전환은 `Universal Transition Shader`(ColorRect 와이프, 최상위 CanvasLayer) + 층 배너 오버레이.
- `battle.tscn` 하나를 재사용해 `RunState.current_floor`에 따라 적·의도·보상 규칙을 바꾼다.
- 결과·패배·일시정지·보상 선택은 같은 씬의 CanvasLayer 오버레이 또는 별도 씬으로 두어 재시작이 2초 안에 끝나게 한다.

---

## 4. 데이터 모델

### 4.1 분수 (`scripts/frac.gd`, class_name `Frac`)

```gdscript
class_name Frac

static func gcd(a: int, b: int) -> int:
    a = abs(a); b = abs(b)
    while b != 0:
        var t := b; b = a % b; a = t
    return a if a != 0 else 1

# num/den을 dict {"num": int, "den": int}로 다루거나, 정적 함수 인자로 (a_num, a_den, b_num, b_den) 형태 사용
static func eq(a_num: int, a_den: int, b_num: int, b_den: int) -> bool:
    return a_num * b_den == b_num * a_den

static func cmp(a_num: int, a_den: int, b_num: int, b_den: int) -> int:
    var l := a_num * b_den
    var r := b_num * a_den
    return 0 if l == r else (1 if l > r else -1)

static func add(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
    var n := a_num * b_den + b_num * a_den
    var d := a_den * b_den
    var g := gcd(n, d)
    return {"num": n / g, "den": d / g}

static func sub(a_num: int, a_den: int, b_num: int, b_den: int) -> Dictionary:
    var n := a_num * b_den - b_num * a_den
    var d := a_den * b_den
    var g := gcd(abs(n), d)
    return {"num": n / g, "den": d / g}

static func mul(a_num: int, a_den: int, k: int) -> Dictionary:
    var n := a_num * k
    var g := gcd(n, a_den)
    return {"num": n / g, "den": a_den / g}

# "1과 1/4" / "1/2" / "3" 표시. 가분수면 대분수, (선택) 괄호 병기
static func to_text(num: int, den: int, show_improper: bool = false) -> String:
    if den == 1:
        return str(num)
    var whole := num / den
    var rem := num % den
    var s := ""
    if whole > 0:
        s = ("%d와 %d/%d" % [whole, rem, den]) if rem > 0 else str(whole)
        if show_improper and rem > 0:
            s += " (%d/%d)" % [num, den]
    else:
        s = "%d/%d" % [num, den]
    return s
```

> **규칙:** 모든 비교·합계·차이는 `Frac` 정적 함수만 사용한다(부동소수 금지). 표시용 문자열은 `to_text`.

### 4.2 카드 데이터 (`data/cards.json`)

```json
{
  "version": 1,
  "cards": [
    {"id": "s_half", "name": "반원 수호진", "kind": "shield", "num": 1, "den": 2, "cost": 1,
     "rarity": "starter", "desc": "방패 +1/2"},
    {"id": "s_sixth", "name": "6분원 수호진", "kind": "shield", "num": 1, "den": 6, "cost": 0,
     "rarity": "starter", "desc": "방패 +1/6"},
    {"id": "s_focus", "name": "집중의 룬", "kind": "draw", "draw": 1, "cost": 0,
     "rarity": "starter", "desc": "카드 1장을 뽑아요"},
    {"id": "r_five_quarters", "name": "1과 1/4 수호진", "kind": "shield", "num": 5, "den": 4, "cost": 3,
     "rarity": "uncommon", "desc": "방패 +1과 1/4"},
    {"id": "r_double", "name": "통분의 지팡이", "kind": "aura", "next_shield_multiplier": 2, "cost": 1,
     "rarity": "uncommon", "desc": "이번 턴 다음 수호 카드를 2회 발동"},
    {"id": "r_triple", "name": "삼중 통분", "kind": "aura", "next_shield_multiplier": 3, "cost": 2,
     "rarity": "rare", "desc": "이번 턴 다음 수호 카드를 3회 발동"}
  ],
  "starter_deck": ["s_half", "s_half", "s_half", "s_quarter", "s_quarter", "s_quarter",
                   "s_third", "s_third", "s_sixth", "s_focus"],
  "reward_pool": ["r_half", "r_quarter", "r_third", "r_sixth", "r_focus", "r_two_thirds",
                  "r_three_quarters", "r_whole", "r_five_sixths", "r_five_quarters", "r_double", "r_triple"],
  "rarity_weights": {"floor1": {"common": 62, "uncommon": 30, "rare": 8},
                     "floor2": {"common": 45, "uncommon": 40, "rare": 15}}
}
```

- `r_half` 등 "추가" 카드는 `name`을 시작 카드와 같게 두되 `id`만 다르게(도감에선 같은 카드로 합산).
- 로더(`CardDB`)는 알 수 없는 `kind`·0 이하 분모·음수 비용을 건너뛰고 `push_warning`.

### 4.3 적 데이터 (`data/enemies.json`)

```json
{
  "version": 1,
  "enemies": [
    {"id": "slime", "name": "분수 슬라임", "floor": 1, "balance_max": 2, "damage": 1,
     "cycles": [{"from_balance": 2, "intents": [[1, 2], [3, 4]]}],
     "intro": "슬라임이 몸을 둥둥 띄웠어요! 공격과 똑같은 합의 방패를 만들어요.",
     "defeat": "슬라임이 반짝이며 균형을 되찾았어요!"},
    {"id": "golem", "name": "결정 골렘", "floor": 2, "balance_max": 3, "damage": 1,
     "cycles": [{"from_balance": 3, "intents": [[5, 6], [3, 4], [5, 4]]}],
     "intro": "골렘의 공격이 커졌어요. 1과 1/4은 5/4와 같아요!",
     "defeat": "골렘의 수정이 고르게 빛나요!"},
    {"id": "warden", "name": "균열의 탑지기", "floor": 3, "balance_max": 4, "damage": 1,
     "cycles": [
       {"from_balance": 4, "intents": [[1, 1], [5, 6], [3, 4]]},
       {"from_balance": 2, "is_awakened": true, "intents": [[5, 4], [7, 6], [4, 3]]}
     ],
     "intro": "탑의 마지막 수호자, 탑지기가 길을 막아섰어요!",
     "awaken_line": "탑지기가 각성했어요! 이제 분모가 다른 대분수 공격이 와요.",
     "defeat": "탑의 균형이 회복되었어요!"}
  ]
}
```

- 의도는 `[num, den]` 가분수. 표시할 때 `Frac.to_text`로 대분수 변환.
- `cycles`는 `from_balance` 내림차순으로 검사해 현재 균형 이하인 첫 사이클을 사용. 각 사이클은 자체 인덱스(0부터)를 가진다 — 페이즈가 바뀌면 새 사이클의 0번 의도부터 시작.
- 한 턴의 실제 공격 = `Frac.add(사이클 의도, 흡수)`.

### 4.4 세이브 (`user://fractional_spire_save.json`)

```json
{
  "version": 1,
  "best": {"clears": 0, "max_stars": 0, "min_turns": 0, "best_perfect": 0, "best_hearts_left": 0},
  "discovered_cards": ["s_half", "r_double"],
  "discovered_sums": ["1/2+1/3=5/6", "1/2+1/2+1/4=5/4"],
  "seen_intro": ["slime", "golem", "warden"],
  "stats": {"perfect_total": 0, "over_total": 0, "fail_total": 0, "runs": 0}
}
```

- 저장 시점: 카드 보상 획득 직후, 런 종료(승리·패배) 직후, 도감 발견 직후.
- 손상된 JSON은 `push_warning` 후 기본값으로 복구(선행 프로젝트 `save_game.gd` 패턴 복사).

---

## 5. 핵심 알고리즘 (`scripts/battle_rules.gd`, class_name `BattleRules` — 순수 함수, 테스트 대상)

### 5.1 방어 판정

```gdscript
# shield, intent: {"num": int, "den": int}
# 반환: {"result": "perfect"|"over"|"under", "diff": {"num": int, "den": int}, "absorb": {"num": int, "den": int}}
static func resolve_defense(shield: Dictionary, intent: Dictionary) -> Dictionary:
    var c := Frac.cmp(shield.num, shield.den, intent.num, intent.den)
    if c == 0:
        return {"result": "perfect", "diff": {"num": 0, "den": 1}, "absorb": {"num": 0, "den": 1}}
    if c > 0:
        return {"result": "over", "diff": Frac.sub(shield.num, shield.den, intent.num, intent.den),
                "absorb": Frac.sub(shield.num, shield.den, intent.num, intent.den)}
    return {"result": "under", "diff": Frac.sub(intent.num, intent.den, shield.num, shield.den),
            "absorb": {"num": 0, "den": 1}}
```

- perfect: `balance -= 1`, `absorbed = 0`
- over: `absorbed = diff` (다음 턴 공격에 합산), `balance` 변화 없음
- under: `hearts -= 1`, `absorbed = 0`

### 5.2 카드 사용 시뮬레이션 (방패 합계 계산)

```gdscript
# state: {"shield": Frac, "multiplier": int, "energy": int}
# card: CardDB 카드 dict. 반환: 새 state 또는 오류 코드
static func apply_card(state: Dictionary, card: Dictionary) -> Dictionary:
    if state.energy < card.cost: return {"error": "no_energy"}
    var s := state.duplicate(true)
    s.energy -= card.cost
    match card.kind:
        "shield":
            var addv: Dictionary = Frac.mul(card.num, card.den, s.multiplier)
            s.shield = Frac.add(s.shield.num, s.shield.den, addv.num, addv.den)
            s.multiplier = 1          # 배수는 다음 수호 카드 1장에만
        "aura":
            s.multiplier = card.next_shield_multiplier   # 덮어쓰기
        "draw":
            s.draw_pending = card.get("draw", 1)         # 실제 드로우는 UI/덱 레이어가 처리
    return s
```

- **힌트/시뮬레이션과 실제 게임이 같은 순수 함수를 사용**하도록 카드 효과 계산을 `BattleRules`에 모은다(분수 젬 마스터에서 규칙 모듈을 분리한 경험 재사용).
- `shield`·`intent`는 항상 기약분수로 유지(표시·비교 단순화).

### 5.3 정확 조합 힌트 탐색 (`find_exact_subsets`)

입력: 손패 카드 배열(각 카드 cost, kind, num/den, next_shield_multiplier), 남은 마력, 남은 필요량 `need = intent − 현재 방패`(need > 0일 때만).

- 카드 수 ≤ 10, 마력 ≤ 3 → **완전 탐색**으로 충분(최대 2^10 = 1,024 부분집합 × 오라 적용).
- 수호 카드 부분집합 S(비용 합 ≤ 마력)마다:
  - 오라 없음: 합계 = Σ value, 비용 = Σ cost.
  - 오라 1장 포함(비용 + aura.cost ≤ 마력): 합계 = Σ value + (multiplier − 1) × max(S의 value), 비용 = Σ cost + aura.cost. (오라를 두 장 이상 겹치는 조합은 힌트에서 생략 — 실제 플레이에선 가능하나 덮어쓰기 규칙상 이득이 거의 없음)
- 합계 == need → 정확 조합(비용이 작은 것, 카드 수가 적은 것 우선). 없으면 합계 > need 중 **초과가 가장 작은** 조합(최소 초과), 없으면 "방어 불가" 안내.
- 반환: `{"status": "exact"|"min_over"|"none", "cards": [손패 인덱스...], "aura": 인덱스 또는 -1, "total": Frac, "excess": Frac}`
- 성능: 10장 × 1,024 부분집합 × 오라 2종 → 수천 번 연산으로 즉시 끝.

### 5.4 보상 3장 뽑기 (시드 고정)

```gdscript
# pool: CardDB.reward_ids, weights: {"common":62,"uncommon":30,"rare":8}, rng: RandomNumberGenerator
# 1) 희귀도 가중 랜덤으로 카드 1장 선택 → 2) 나머지 풀에서 중복 없이 2장 더 선택(같은 카드 id 제외)
# 반환: 길이 3의 card id 배열 (서로 다름)
```
- 런 시작 시드 = `tower.json`의 기본 시드(또는 "오늘의 탑" 날짜 시드). 보상·첫 손패·덱 셔플은 런 시드 기반 RNG를 공유해 재현 가능(테스트용 `seed_override`).
- **첫 손패 고정:** 1층 첫 턴은 덱을 섞되 `1/2`·`1/4`·`1/3`·`1/6`·`집중의 룬`을 한 장씩 포함하도록 강제(Teach 보장).

### 5.5 전투 상태 흐름 (battle.gd)

```
[층 시작] RunState에서 덱·하트·층 로드 → EnemyDB 사이클 준비 → 덱 셔플 → 첫 손패 6장
플레이어 턴 시작: shield=(0/1), energy=3, multiplier=1, draw 6 (첫 턴은 이미 뽑음)
  → 적 의도 = cycle_intent + absorbed; absorbed=(0/1)
  → 입력 대기 (카드 사용 / 턴 종료 / 힌트 / 일시정지)
  → 카드 사용: BattleRules.apply_card → 비용 차감·방패 갱신·드로우 → LabelUp/Spark/Juice
  → 턴 종료: resolve_defense
       perfect → balance-1, 연출·"완벽 방어! 공식" → balance==0이면 승리(보스는 사이클 전환 후 계속)
       over → absorbed=diff, "초과 N → 흡수" → absorbed 표시
       under → hearts-1, "N 부족!" → hearts==0이면 패배
  → 적 턴 연출 → 사용 카드·남은 손패 버리기 → 사이클 인덱스 +1 → 다음 턴 시작 (중복 방지 위해 마지막 남은 카드 처리)
```

- **완벽 방어 공식 표시:** 플레이어가 이번 턴에 실제로 낸 수호 카드들의 **낸 순서**와 배수를 기록해 `1/2 + 1/3 = 5/6`, `1/2 + 1/2 + 1/4 = 1과 1/4`처럼 보여 준다. (통분 과정을 과하게 설명하지 않고 등식만 깔끔하게. 필요하면 보조 줄 `= 3/6 + 2/6 = 5/6`을 힌트/도감에.)
- **분수 합 도감:** 완벽 방어가 발생할 때마다 `"1/2+1/3=5/6"` 키를 만들어 처음이면 저장.

---

## 6. Deckbuilder Kit 채택 전략 (Phase 1 첫 관문)

Deckbuilder Kit은 덱빌딩 전투 전반(에너지·손패·뽑기/버리기/소진 더미·적 의도·키워드·상태이상·유물·보상·덱 저장·전투 화면·키보드/게임패드)을 순수 GDScript로 제공하고, **Inventory Kit이 함께 포함**되어 두 플러그인을 모두 켜야 한다. 카드 효과는 리소스로 조합하며 **커스텀 효과가 시그널로 내 코드를 호출**할 수 있고, 스토어 다운로드에는 자리표시자 아이콘과 데모("The Crystal Mine")가 포함되며 데모 씬·45개 테스트는 GitHub 저장소에 있다고 안내되어 있다.

**Phase 1에서 먼저 확인할 것 (설치 후 `docs/deckbuilder-anatomy.md` 작성):**
1. 다운로드에 실제로 들어 있는 폴더 구성(`addons/deckbuilder_kit`, `addons/inventory_kit`, 데모 씬 유무), 플러그인 활성화 후 Autoload·전역 클래스 이름.
2. 카드 리소스 구조(비용·효과 목록·커스텀 효과 시그널 이름), 적 의도·사이클 데이터 구조, 보상("3장 중 1장") 구현 위치, 덱/더미/손패 노드 구조.
3. 숫자(방패·공격)가 int로 고정되어 있는지, 분수 값으로 확장할 지점.

**권장 구현 경로 (A → 실패 시 B):**

- **A. 규칙 레이어만 자체 구현 + Deckbuilder Kit의 카드/더미/턴/의도/보상 UI 재사용 (권장)**
  - 카드의 `block`/`damage` 숫자 대신 **커스텀 효과 시그널**로 `BattleRules.apply_card`를 호출하고, 방패 합계·적 의도·판정·흡수·균형은 우리 `run/battle` 로직이 관리.
  - 가능하면 Deckbuilder Kit의 전투 화면(드래그·클릭 선택·조준 화살표·E 턴 종료·키보드/게임패드)과 손패/더미 UI를 그대로 쓰고, 카드 앞면만 `card_view.gd`(분수 카드)로 교체.
  - 적 의도 표시는 우리 `enemy_view.gd` 말풍선으로 대체하거나 커스텀 의도 타입을 추가.
  - 보상 화면은 Deckbuilder Kit의 "3장 중 1장" UI를 쓰거나 `reward.tscn`으로 단순 대체(카드 3장 중 1장은 구현 난도가 낮음).
- **B. Deckbuilder Kit 구조가 분수 규칙과 맞지 않으면 전투 UI를 자체 구현**
  - `battle.tscn`을 직접 만들고 손패 부채꼴·드래그·선택은 **Card Paths**(MIT, 3.9KB) 또는 **SimpleCards**(MIT, 87KB)/**Interactive Card Fan**(MIT, 30KB)로 구현. 카드 더미·에너지·턴 종료·적 의도는 `battle.gd`에서 직접 관리.
  - 이 경우에도 Deckbuilder Kit의 코드·테스트·데모는 **참고 구현**으로 남겨 두고, 데이터 구조(키워드·효과 리소스 분리, 시드 고정 테스트)를 배운다.

> 어느 경로든 **분수 판정·에너지·흡수·힌트·보상 뽑기·세이브는 `BattleRules` 순수 함수**로 두고 headless 테스트로 검증한다. 게임 코드에서 플러그인 API를 직접 부르지 않고 `feel.gd`(연출)·`battle.gd`(전투)·`card_view.gd`(그리기)로 분리한다.

### Card Paths 사용 메모 (선택)
- `CardPath` 노드를 만들고 곡선 점을 카드가 흐를 자리에 배치 → 카드를 자식으로 넣으면 곡선을 따라 균등 배치, 드래그 후 놓으면 가장 가까운 점에 스냅, 클릭으로 선택/해제. 그림자·기본 손맛 포함.
- Deckbuilder Kit의 손패 UI를 쓰면 Card Paths는 보상 화면 3장 부채꼴 연출이나 카드 도감 배열에만 써도 좋다(과설치 금지).

---

## 7. 에셋 연결 지점 (상세 사용법은 [asset-guide.md](asset-guide.md))

| 시점 | 호출(예) | 에셋 |
| --- | --- | --- |
| 수호 카드 사용(마법진) | `Spark.at(마법진, "pickup")`, 카드 값에 맞는 색 | Saltmire Spark |
| 방패 합계·판정 문구 | `GodotxLabelUp.show(마법진 좌표, "방패 1과 1/4", 스타일)`, `show_xy(...)` | GodotX Label Up |
| 완벽 방어 | Juice 흔들림·히트스톱·플래시(설치 후 실제 함수명 확인) + Spark `explode`/`confetti` + LabelUp `"완벽 방어!"` | Saltmire Juice, Spark |
| 과잉/실패 | 작은 흔들림 + LabelUp `"1/12 부족!"`, `"1/4 초과 → 흡수"` | Juice, Label Up |
| 버튼·보상·코인 | `PulseLiteUI.wire_buttons(self)`, `PulseLiteUI.play("coin_pickup" / "reward" / "level_up")` | PulseLite UI Sounds |
| 층 전환·타이틀→전투 | ColorRect + `shaders/universal_transition.gdshader` (선행 프로젝트 `scene_transition.gd` 복사) | Universal Transition Shader |
| 설정 | `SettingsManager`(볼륨·전체화면·VSync) + `user_settings.gd`(움직임 줄이기·글자 크기·음소거) | Settings Menu Lite |
| 층 시작·승리·패배 대사(권장) | Dialogue Manager `.dialogue` 파일 + 소담 대사 + 타자기 블립 | Dialogue Manager, Typewriter Dialogue Blips |
| UI 패널·아이콘(선택) | Fancy StyleBoxes, @icons SVG | Fancy StyleBoxes, @icons |
| BGM·효과음 | gdfxr 생성 효과음, ChiptunePlayer 또는 직접 합성(선행 프로젝트 `audio.gd` 방식) | gdfxr, ChiptunePlayer |
| 웹 내보내기 점검 | build_web.py + (선택) Greenlight·Web Export Optimizer·Web Export Doctor·Minimize Web Build | 웹 4종 |

```gdscript
# scripts/feel.gd (스케치 — 선행 프로젝트와 동일한 래퍼 패턴)
extends Node

func shield_cast(fx_pos: Vector2, text: String) -> void:
    if not SettingsData.reduced_motion:
        Spark.burst(fx_pos)
    GodotxLabelUp.show(fx_pos, text, null)

func perfect_guard() -> void:
    if SettingsData.reduced_motion:
        return
    # Juice의 실제 함수명은 설치 후 확인해 이 래퍼 안에서만 호출
    pass

func punch_small() -> void: ...
```

---

## 8. 접근성·입력·설정

| 항목 | 구현 |
| --- | --- |
| 키보드 | 숫자 1~9: 손패 카드 사용, ←→+Enter: 카드 선택·사용, E: 턴 종료, H: 힌트, Esc: 일시정지, M: 음소거 |
| 마우스/터치 | 카드 탭 → 사용(또는 드래그해 마법진으로), 버튼 최소 44~48px, 카드 폭 150px↑ |
| 색각 | 카드 값은 숫자로 항상 표시. 희귀도·계열은 색+문구/아이콘 병기 |
| 움직임 줄이기 | 화면 흔들림·히트스톱·파티클·플로팅 텍스트 최소화. 설정에 저장 |
| 글자 크기 | UI 배율 3단계(0.9/1.0/1.15). 카드·의도 분수 숫자는 최소 28px 유지 |
| 소리 | Master/Music/SFX 볼륨, 음소거 토글, 설정 저장 |
| 일시정지 | 언제든 Esc/버튼. 일시정지 중 UI 사운드 동작(PulseLite) |
| 한글 텍스트 | 가장 긴 문구("정확히 막을 수 없어요 — 최소 초과: 1/12 (3/4)")로 줄바꿈·버튼 폭 테스트 |

---

## 9. 웹 빌드 설정

- Export Preset: **Web** · Variant: `web_nothreads`(스레드 끔) · Export Path `build/web/index.html`.
- 선행 프로젝트의 `tools/build_web.py`를 복사·개조: 런타임 파일만 클린 복사, 에디터 전용·테스트·문서 제외, **Noto Sans KR 글자 서브셋**(게임에 쓰인 글자만), `index.html`의 `lang="ko"` 확인, 크기 리포트.
- 확인: `cd build/web && python3 -m http.server 8765 --bind 127.0.0.1` → 브라우저.
- (선택) Greenlight로 웹 프리셋 점검, Web Export Optimizer로 용량 분석, Web Export Doctor로 200/500MB 제한 검사.
- **용량 원칙:** 카드·적·소담·마법진은 코드 벡터(용량 거의 0). 카드 팩(135MB Mechanized Magic 등)은 통째로 넣지 않는다. BGM은 직접 합성하거나 OGG 1~2곡만.

---

## 10. 테스트 전략

**규칙 단위 테스트 (headless, `tests/*.gd`, SceneTree 스크립트):**

- `test_frac_ops.gd`: eq·cmp·add·sub·mul·to_text(대분수/가분수/정수) 경계값. 예: `add(1,2,1,3) = 5/6`, `sub(5,6,3,4) = 1/12`, `mul(1,4,2) = 1/2`, `to_text(5,4) = "1과 1/4"`.
- `test_battle_rules.gd`: resolve_defense(perfect/over/under와 diff·absorb), apply_card(방패 누적·비용 부족·오라 덮어쓰기·1/6 0비용·draw), 5/4=1/2+1/2+1/4 같은 조합.
- `test_hint_solver.gd`: 정확 조합 존재(5/6→1/2+1/3), 오라 포함(1과 1/4→지팡이+1/2+1/4), 최소 초과(3/4 손패에 1/2·1/4 없음), 방어 불가, 마력 초과 조합 제외.
- `test_run_flow.gd`: 보상 3장 중복 없음·시드 재현, 하트/균형/페이즈 전환(보스 균형 2에서 각성·2페 의도 시작), 별 계산, 흡수 다음 턴 합산, 방어 실패 시 흡수 초기화.
- `test_balance_sim.gd`: 시작 덱에서 무작위 손패(Phase 2 조정 후 6장) 10,000회 → 의도별 정확 조합 존재율·과잉 방어 가능율·평균 필요 마력. 목표: 정확 조합 존재율 55% 이상(카드 보상 포함 시 더 높게). 5장 기준 4/3 의도가 39%로 낮아 6장 드로우로 조정함([balance-sim.md](balance-sim.md)).
- `test_save_game.gd`: 라운드트립, 손상 JSON 복구, 도감 발견 저장.
- 실행 예:
  ```bash
  "/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_frac_ops.gd
  ```
- **수동 QA:** [playtest-script.md](playtest-script.md) — 시작→1층 첫 카드→완벽 방어→보상→2층 대분수→보스 각성→승리/패배→층 재도전→일시정지→음소거→reduced motion→새로고침 후 기록 유지.

---

## 11. 알려진 위험과 확인 필요 항목

| 위험/미확인 | 대응 |
| --- | --- |
| Deckbuilder Kit 실제 구조(다운로드 전) — Inventory Kit 의존, int 수치 고정 여부, 커스텀 효과 시그널 | Phase 1에서 설치·해부 노트(`docs/deckbuilder-anatomy.md`) 작성. 맞지 않으면 경로 B(자체 전투 UI + Card Paths)로 전환. 어느 쪽이든 `BattleRules` 순수 함수는 공통 |
| Card Paths(3.9KB)와 Deckbuilder Kit 손패 UI 중복 | 손패 UI는 한쪽만 사용. Card Paths는 보상·도감 부채꼴 등 연출용으로만 써도 됨 |
| Saltmire Juice의 정확한 함수 인자 | 설치 후 `addons/saltmire_juice/`의 `func` 목록·README 확인 후 `feel.gd`에 래핑 |
| "정확 조합이 손에 없는" 운 나쁜 턴 | 손패 6장·덱 10장, 힌트가 최소 초과 안내, 하트 5·과잉 방어로 버티기, 보상으로 덱 보강, 시뮬레이션 테스트로 존재율 확인 |
| 흡수 규칙이 어렵게 느껴질 수 있음 | 판정 순간 `초과 1/4 → 다음 공격에 흡수`와 다음 의도에 `기본 3/4 + 흡수 1/4`를 함께 표시. 첫 발생 시 소담이 한 줄 설명. 플레이테스트에서 이해도 확인 |
| 과도한 텍스트·숫자 과부하 | 카드·의도·방패는 큰 분수 숫자 중심, 설명은 소담 대사 1줄·힌트로 제한. 분수 합 도감은 등식만 |
| 한글 글꼴 용량 | `tools/build_web.py`에서 Noto Sans KR 서브셋(선행 프로젝트 9.9MB→143KB) |
| 4.8에서 Dialogue Manager·Deckbuilder Kit 동작 | 4.8 상태 모두 ok(4.6+/4.7+). Phase 1·5에서 실제 실행 확인. 문제 시 대안 말풍선(선행 프로젝트 5.3 방식) |
| AI 고지 에셋 사용 | Deckbuilder Kit(AI 도구로 제작, 코드 MIT), Saltmire 3종, Label Up, PulseLite, Settings Menu Lite, Typewriter blips 등 — `CREDITS.md`·크레딧 화면에 기록, PulseLite 소리 CC BY 4.0 문구 필수 |
| 웹 오디오 자동재생 정책 | "시작" 버튼 입력 뒤 오디오 재생 시작(선행 프로젝트 `audio.gd` 패턴) |
