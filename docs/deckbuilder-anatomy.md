# Deckbuilder Kit 해부 노트 (Phase 1 Step 1.1~1.3)

> 작성일: 2026-12-17 · 대상: `addons/deckbuilder_kit/` v1.0.0 + `addons/inventory_kit/` v1.2.0 (MIT)
> 출처: `https://github.com/BennyTheHeal/godot-deckbuilder-kit` (2026-12-17 shallow clone, 데모·테스트 포함), `https://github.com/BennyTheHeal/godot-inventory-kit`
> 목적: 키트 구조를 파악하고, 분수 규칙(`BattleRules`)을 어디에 끼울 수 있는지 / 정수 고정 모델이라 어디서 막히는지 확인한 뒤 **채택 경로 A/B를 결정**한다.

---

## 1. 설치·확인 결과

| 항목 | 결과 |
| --- | --- |
| 설치 위치 | `addons/deckbuilder_kit/`(260 KB), `addons/inventory_kit/`(5.7 MB, 자리표시자 아트 포함) |
| 플러그인 | `project.godot`의 `[editor_plugins]`에 `deckbuilder_kit/plugin.cfg`, `inventory_kit/plugin.cfg` **On** |
| Autoload | **없음.** 두 플러그인 모두 에디터 전용(Deckbuilder Kit은 Inventory Kit 존재 경고만, Inventory Kit은 인스펙터 플러그인만 등록). 런타임 클래스는 전부 `class_name` 전역 클래스 |
| 전역 클래스 | Deckbuilder Kit **16개**(`DBCard`, `DBCardData`, `DBCardLibrary`, `DBDeck`, `DBEffect`, `DBEnemyData`, `DBFighter`, `DBIntent`, `DBRelic`, `DBResult`, `DBStatus`, `DBText`, `DBCombat`, `DBCardPicker`, `DBCardView`, `DBCombatView`) + Inventory Kit 48개(`IK*`) |
| 원본 테스트 | 클론한 저장소에서 `run_tests.gd` 실행 → **45 passed, 0 failed (9112 ms)** (데모 런·전투·UI·저장 포함) |
| 데모 | `demo/cards/cards_demo.tscn` — "The Crystal Mine"(전투 2·야영지·정예·상인·보스, 카드 30종) |

---

## 2. 폴더 구조와 전역 클래스

```
addons/deckbuilder_kit/
├─ core/                 # 순수 로직 (리소스·상태·전투)
│  ├─ card_data.gd       # DBCardData — 카드 정의(리소스)
│  ├─ effect.gd          # DBEffect — 카드 효과 1개(리소스)
│  ├─ card.gd            # DBCard — 전투 중 카드 인스턴스(업그레이드 여부)
│  ├─ card_library.gd    # DBCardLibrary — id별 카드 목록 + 보상 뽑기 offer()
│  ├─ deck.gd            # DBDeck — 덱(추가·삭제·업그레이드·저장)
│  ├─ enemy_data.gd      # DBEnemyData — 적 정의(HP·의도 배열·패턴)
│  ├─ intent.gd          # DBIntent — 적 의도 1개(효과 목록)
│  ├─ fighter.gd         # DBFighter — 전투 중 플레이어/적(HP·block·status·intent)
│  ├─ status.gd, relic.gd, result.gd, text.gd
├─ nodes/combat.gd       # DBCombat — 턴·더미·에너지·카드 사용·적 턴·보상 (685줄)
├─ ui/
│  ├─ combat_view.gd     # DBCombatView — 완성된 전투 화면 (1000줄)
│  ├─ card_view.gd       # DBCardView — 카드 1장 그리기
│  ├─ fighter_view.gd    # DBFighterView — 적/플레이어 초상·의도·HP·block
│  └─ card_picker.gd     # DBCardPicker — 카드 목록/보상 3장 중 1장 오버레이
└─ translations/         # CSV(영어 문자열 중심)
```

---

## 3. 카드 리소스 모델

- **`DBCardData`** (`core/card_data.gd:2`): `id`(17), `title`(18), `description`(21), `cost`(24), `type`(ATTACK/SKILL/POWER/STATUS/CURSE, 7·27), `rarity`(STARTER/COMMON/UNCOMMON/RARE/SPECIAL, 9·28), `effects: Array[DBEffect]`(30), 키워드 `exhaust/ethereal/retain/innate/unplayable`(33~41), 업그레이드 규칙(44~47).
- **`DBEffect`** (`core/effect.gd:2`): `kind`(8~30: DAMAGE, BLOCK, DRAW, ENERGY, STATUS, HEAL, LOSE_HP, ADD_CARD, CLEANSE, **CUSTOM**), `amount: int`(49), `hits: int`(53), `status/card/pile`(54~56), `custom_id: StringName`(57). `get_amount()`은 `int` 반환(106).
  - **커스텀 효과 지점:** `DBEffect.custom(&"id")`(100) → `DBCombat._resolve()`의 `Kind.CUSTOM` 분기(`nodes/combat.gd:510~512`)에서 시그널 `custom_effect(effect, source, targets, card, events)`(`nodes/combat.gd:39`)를 발행. 게임 코드가 이 시그널을 받아 원하는 효과를 실행하고 `events` 배열에 기록을 넣는다.
- **`DBCard`** (`core/card.gd:1`): `data` + `upgraded` 래퍼. `get_cost()` 등.
- **`DBCardLibrary`** (`core/card_library.gd:2`): `cards` 목록, `rarity_weights`(9~10), `get_card(id)`(20), `get_reward_pool(rarity=-1)`(30, STARTER/SPECIAL 제외), `offer(count, rng, rare_bonus)`(45~71) — 희귀도 가중 랜덤으로 **중복 없는 count장** 선택, `validate()`(74).
- **`DBDeck`** (`core/deck.gd:1`): 카드 추가·제거·업그레이드·정렬·`to_save()`/`load_save()`.

---

## 4. 적 의도·사이클 데이터

- **`DBEnemyData`** (`core/enemy_data.gd:2`): `max_hp: int`(18), `hp_variance`(20), `intents: Array[DBIntent]`(21), `pattern`(7·22: `CYCLE` / `RANDOM` / `RANDOM_NO_REPEAT` 추정), `first_intent`(24), `start_statuses`(26), `gold_min/max`(27~28), `is_elite`(30).
- **`DBIntent`** (`core/intent.gd:2`): `id`, `title`, `effects: Array[DBEffect]`(11), `weight: float`(13), `hidden`(15). `get_kind()`(33~67)는 효과에서 아이콘 종류(ATTACK/DEFEND/BUFF/DEBUFF…)를 추론.
- **의도 선택:** `DBCombat._choose_intent(enemy)`(`nodes/combat.gd:419~437`). `CYCLE`이면 `intent_index`를 0→1→…→(n-1)→0 순환, 랜덤 패턴이면 `_weighted_pick`(439~453)으로 가중 선택. 의도 표시는 `DBFighterView`(의도 아이콘+텍스트, `ui/fighter_view.gd:20~58`), 피해 미리보기는 `DBCombat.preview_intent()`(`nodes/combat.gd:314`).
- **차이:** 키트의 의도는 "효과 목록(공격·방어·버프…)"이고 수치는 `int`. 우리 게임은 **정확히 하나의 분수 공격** + `from_balance`에 따른 **페이즈별 사이클 교체**(보스 각성)라서 데이터 형태가 다르다.

---

## 5. 손패/더미/에너지/턴 흐름 함수

| 기능 | 위치 (`addons/deckbuilder_kit/`) |
| --- | --- |
| 설정값 `max_energy=3`, `draw_per_turn=5`, `hand_limit=10`, `reward_card_count=3` | `nodes/combat.gd:47~53` |
| 전투 시작(덱 복사·섞기·Innate·첫 의도·첫 턴) | `nodes/combat.gd:95~137` `start()` (`_shuffle` 665) |
| 플레이어 턴 시작(block 제거·에너지 충전·5장 드로우) | `nodes/combat.gd:340~357` `_start_player_turn()` |
| 드로우(더미 비면 버리기 더미 섞기, 손패 10 초과 시 버리기로) | `nodes/combat.gd:258~279` `draw()` |
| 카드 사용 가능 검사(턴·에너지·타깃) | `nodes/combat.gd:154~169` `can_play()` (`NOT_ENOUGH_ENERGY` 등 `DBResult.Code`) |
| 카드 사용(비용 차감·효과 적용·버리기/소진) | `nodes/combat.gd:171~195` `play_card()` |
| 효과 적용(종류별 switch, CUSTOM 시그널) | `nodes/combat.gd:466~512` `_resolve()` |
| 턴 종료(손패 버리기·적 턴·다음 턴) | `nodes/combat.gd:231~255` `end_turn()` |
| 적 턴 | `nodes/combat.gd:359~383` `_enemy_turn()` |
| 승/패 판정(적 HP 0 / 플레이어 HP 0) | `nodes/combat.gd:592~612` `_check_end()`, `_end()` |
| 이벤트 로그(화면 연출용) | `_event()` 673, `last_events`, `card_drawn`/`card_played`/`turn_started`/`combat_ended` 시그널(25~42) |
| 전투 화면 구축 | `ui/combat_view.gd:154` `_build()` (적·플레이어·손패·에너지·더미·로그·보상 레이어) |
| 손패 부채꼴 배치 | `ui/combat_view.gd:692` `_layout_hand(delta)` |
| 카드 클릭/드래그/조준 | `ui/combat_view.gd:729` `_on_card_pressed()`, 740 `_start_aim()`, 794 `_input()`, 832 `_unhandled_input()` |
| 키보드 E 턴 종료 | `ui/combat_view.gd:879~884` `_is_end_turn()`, `_unhandled_input()` 836 |
| 카드 1장 그리기 | `ui/card_view.gd:38~127` (비용 원·제목·아트 아이콘·타입·설명 라벨), `setup()` 128, `refresh()` 136, `set_playable()` 160 |
| 적/플레이어 표시 | `ui/fighter_view.gd` — 의도 행(20~58), HP 바·block 배지·상태 아이콘 |

---

## 6. "3장 중 1장" 보상 구현 위치

- 뽑기: `DBCardLibrary.offer(count, rng, rare_bonus)` (`core/card_library.gd:45~71`) — 슬롯마다 희귀도 가중 롤 → 남은 풀에서 그 희귀도 카드 균등 선택, 중복 없음, 희귀도에 카드가 없으면 전체 남은 풀에서 대체.
- 전투 보상 생성: `DBCombat._make_rewards()` (`nodes/combat.gd:615~629`) — 골드 + `library.offer(reward_card_count, rng, elite_rare_bonus)`.
- 선택 UI: `DBCombatView._show_end()` (`ui/combat_view.gd:595~625`)에서 `_picker.open(..., cards, true, "Skip")`, `DBCardPicker.pick()` (`ui/card_picker.gd:115`) → `picked` 시그널 → `_on_reward_picked()` (`ui/combat_view.gd:626~629`) → `finished(outcome, picked_card)`.
- **채택할 패턴:** 고정 시드 RNG 공유, 희귀도 가중 + 중복 없음 + 해당 희귀도 소진 시 대체, 3장 모두 서로 다름. 우리 `BattleRules.draw_reward_cards(pool, weights, rng, count=3)`가 같은 규칙을 순수 함수로 구현한다.

---

## 7. 숫자가 `int`로 박힌 지점 (분수 확장 장애물)

| 위치 | 내용 |
| --- | --- |
| `core/effect.gd:49` `var amount: int`, `:106` `get_amount() -> int` | 모든 효과 수치가 정수 |
| `core/card_data.gd:24` `cost: int`, `:26` `upgraded_cost: int` | 비용만 정수(우리도 정수라 OK) |
| `core/fighter.gd:9~10` `max_hp: int`, `hp: int`, `:11` `block: int` | HP·방어가 정수. `heal(amount: int)`(104), `compute_block`/`compute_damage` 계열 보정이 전부 정수 합·곱 |
| `core/enemy_data.gd:18` `max_hp: int`, `:20` `hp_variance: int` | 적 체력 정수 |
| `nodes/combat.gd:281~297` `compute_damage() -> int`, `compute_block() -> int` | 상태이상 배수(float)를 곱한 뒤 `int(...)` 내림 |
| `nodes/combat.gd:545~557` `_deal()` — `mini(target.block, amount)`, `hp -= loss` | block이 피해를 정수로 흡수하는 구조(우리 게임의 '흡수'와 이름만 같고 의미가 정반대) |
| `nodes/combat.gd:592~599` `_check_end()` | 승리 조건이 "적 HP 0", 패배 조건이 "플레이어 HP 0" — 우리는 **적 균형 0** / **하트 0**, 과잉 방어는 균형 감소 없음 |
| `ui/card_view.gd:153` `_cost.text = str(card.get_cost())` | 카드 표시가 정수 비용·효과 문장 기반 |
| `ui/fighter_view.gd` HP 바·block 배지 | `block` 정수 표시, 분수 방패 합계·대분수·흡수 합산 표시 불가 |
| `ui/combat_view.gd:447~566` `_play_events()`·`_show_event()` | 이벤트 종류가 `damage/block/status/...` 정수 기반, `_float(point, text)`도 정수 피해 중심 |
| `ui/combat_view.gd:39~81` `intent_icons` | 의도가 `DBIntent.Kind`(ATTACK 등) 아이콘. 분수 의도 말풍선("공격 1과 1/4") 미지원 |

---

## 8. 분수 규칙을 끼워 넣을 수 있는 개조 지점 (경로 A로 갈 경우)

1. `DBEffect.Kind.CUSTOM` + `custom_effect` 시그널(`nodes/combat.gd:39`, `510~512`): 카드 효과를 전부 `custom("shield_1_2")` 식으로 두고 `BattleRules.apply_card()`를 호출.
2. `DBCombat`의 `enemies`/`player`를 HP 대신 균형/하트로 매핑: `enemy.max_hp = balance`, `player.max_hp = hearts`(HP 0 = 승/패 조건과 일치). 단, **과잉 방어(방패 > 공격)는 균형을 깎지 않는다**는 규칙은 `_deal()`(545)의 "block이 피해를 흡수"와 정반대라 `_deal`·`_enemy_turn`·`_check_end`를 분수 판정으로 교체해야 한다.
3. 적 의도: `DBIntent.effects`로는 분수(5/4 등)를 표현할 수 없어 `DBEnemyData`/`DBFighterView`/`preview_intent()`를 분수 의도 전용으로 바꿔야 한다.
4. 보상: `_make_rewards()`(615)의 `library.offer()` 대신 `BattleRules.draw_reward_cards()` 호출, `DBCardPicker`/`DBCardView`는 분수 카드용 `card_view.gd`로 교체.
5. 전투 화면: `DBCombatView._build()`(154)·`_show_event()`(489)가 Inventory Kit 아이콘(`database`), HP 바·block 배지·상태 아이콘·영어 문자열(`DBText.t`)을 전제로 하므로 분수 UI(방패 마법진·의도 말풍선·소담·힌트 펄스)로 고치려면 사실상 재작성.
6. Inventory Kit 의존: `DBCombatView`는 `database: IKItemDatabase`(28)와 48개 `IK*` 클래스, 5.7 MB 자산을 요구 — 분수 카드·코드 벡터 UI에는 쓰지 않는 무게다.

---

## 9. 채택 경로 결정: **B — 자체 전투 UI + 자체 규칙 레이어**

> 결정일: 2026-12-17 · 근거: [technical-design.md](technical-design.md) §6 "Deckbuilder Kit 구조가 분수 규칙과 맞지 않으면 전투 UI를 자체 구현"

**결정 이유 (5줄):**

1. 키트의 핵심 모델이 **정수 HP·block·피해 흡수**에 고정되어 있다(`DBEffect.amount: int`, `DBFighter.hp/block: int`, `_deal()`의 `block` 흡수). 우리 게임은 **분수 방패 vs 분수 공격의 정확 비교**, "과잉 방어는 적이 흡수해 다음 공격에 합산"이라는 정반대 의미의 흡수 규칙, 균형(◆)·하트(♥) 이중 자원이라 키트의 승패·피해 코드를 거의 모두 우회해야 한다.
2. **적 의도가 단일 분수 + 페이즈별 사이클 교체**다. 키트의 `DBIntent`(효과 목록, 정수)와 `DBEnemyData.pattern`(고정/랜덤)으로는 대분수 의도·보스 각성 시 사이클 인덱스 분리를 자연스럽게 표현할 수 없다.
3. 완성된 전투 화면(`DBCombatView`, 1000줄)은 **Inventory Kit 아이콘·HP 바·block 배지·영어 문자열** 전제라, 분수 카드 코드 벡터·방패 마법진·의도 말풍선·소담·힌트 펄스 UI로 바꾸려면 대부분 다시 써야 한다. 5.7 MB Inventory Kit도 웹 PCK 3 MB 예산에 부담이다.
4. 대신 **설계 아이디어는 그대로 채택**한다: 데이터 주도 카드/적 JSON, 시드 고정 RNG, 희귀도 가중 + 중복 없는 보상 `offer`(→ `BattleRules.draw_reward_cards`), 에너지 3·드로우 5·손패 10·드로우/버림 더미 재섞기, "거부 코드" 스타일(`no_energy`), 이벤트 로그(`events`) 기반 연출 분리, 같은 시드=같은 결과.
5. 따라서 **규칙·상태·UI를 모두 자체 구현(경로 B)** 하되, 키트 소스와 45개 테스트는 `addons/deckbuilder_kit/`에 참고 구현으로 남겨 두고(웹 빌드에서는 제외), 이 노트의 함수 위치·패턴을 따른다.

**경로 B 구성:** `scripts/battle_rules.gd`(순수 함수) + `scripts/battle.gd`(전투 상태·입력) + `scripts/card_view.gd`(분수 카드 코드 벡터) + `scripts/enemy_view.gd`(적 코드 벡터·의도 말풍선) + `scripts/sodam.gd`. 손패 부채꼴·호버 들림·드래그는 자체 구현(추후 Card Paths 검토).

> 참고: `addons/deckbuilder_kit/`·`addons/inventory_kit/`은 참고용으로 프로젝트에 두되, 최종 웹 빌드(`tools/build_web.py`)에서는 제외하고 `CREDITS.md`에 MIT·AI 고지와 함께 기록한다.
