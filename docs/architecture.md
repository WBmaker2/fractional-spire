# 아키텍처 — 분수 마법 카드 배틀: 균형의 탑

> 기준: 2026-12-17 · Godot 4.8 (Compatibility) · GDScript · 웹(WebGL2, 스레드 없음)
> 관련 문서: [improvement-plan.md](improvement-plan.md) · [technical-design.md](technical-design.md) · [final-evidence.md](final-evidence.md)

---

## 1. 한눈에 보기

```
┌─────────────────────────── Godot 프로젝트 (project.godot) ───────────────────────────┐
│ Autoload                                                                              │
│  SettingsManager · DialogueManager · SettingsData · OrientationGuard · SaveGame       │
│  RunState · Spark/GodotxLabelUp/Juice/PulseLiteUI → Feel 래퍼 · Audio · Transition    │
│                                                                                       │
│  data/*.json ──► CardDB / EnemyDB / TowerDB (검증 로더) ──► Frac / BattleRules        │
│                                                        (순수 함수: 정수 분수 연산)    │
│                                                                                       │
│  scenes/title.tscn ── 시작·도감·난이도·오늘의 탑 ──► scenes/battle.tscn               │
│       │  (settings.tscn, credits.tscn 오버레이)          │  전투·보상·결과·일시정지    │
│       └──────────────────────────────────────────────────┘                            │
└───────────────────────────────────────────────────────────────────────────────────────┘
```

- **순수 함수 규칙과 UI를 분리:** `Frac`(정수 분수 연산)와 `BattleRules`(판정·카드 적용·힌트 탐색·최대 방패·통분/비교 문구·보상 뽑기)는 씬/노드에 의존하지 않아 headless 테스트가 쉽다.
- **상태는 RunState·SaveGame:** 한 판의 덱·하트·층·스냅샷·난이도·힌트 횟수·전이 측정은 `RunState`, 도감·최고 기록·난이도별 기록·오늘의 탑·누적 통계는 `SaveGame`(JSON, `user://fractional_spire_save.json`)에 둔다.
- **연출은 Feel만:** Spark·GodotxLabelUp·Juice·PulseLiteUI 직접 호출은 `scripts/feel.gd` 안에만 둔다(게이트 grep 검사).

---

## 2. 자동 로드와 책임

| 자동 로드 | 스크립트 | 책임 |
| --- | --- | --- |
| `SettingsManager` | `addons/settings_menu` | 볼륨·전체 화면·VSync (`user://settings.cfg`) |
| `DialogueManager` | `addons/dialogue_manager` | `dialogues/spire.dialogue` 큐 대사 로드 |
| `SettingsData` | `scripts/user_settings.gd` | 움직임 줄이기·글자 크기 3단계·음소거·**힌트 방식**·**통분 과정 보기**·**읽어 주기(TTS)**·**난이도** (`user://fractional_spire_prefs.cfg`) |
| `OrientationGuard` | `scripts/orientation_guard.gd` | 세로 비율이면 "가로로 돌려 주세요" 안내(CanvasLayer 100)를 띄우고 `get_tree().paused`로 일시정지, 가로로 돌리면 해제 |
| `HighContrastOverlay` | `scripts/high_contrast_overlay.gd` + `shaders/high_contrast.gdshader` | CanvasLayer 90. `BackBufferCopy`+후처리 셰이더로 고대비 테마(명암·채도 강화)를 켜고 끔 |
| `SaveGame` | `scripts/save_game.gd` | v2 JSON 저장/복원·v1 이전·손상 필드별 복구·`mode_clears`·`daily_best`·`phase2_first_try_*` |
| `BalanceMetrics` | `scripts/balance_metrics.gd` | 기기 로컬 전용 익명 학습·밸런스 집계(`user://fractional_spire_metrics.json`). 런·층·판정·의도·힌트·2페 첫 시도·보상 제시/선택·카드 사용, 요약·JSON 내보내기. 서버 전송 없음 |
| `RunState` | `scripts/run_state.gd` | 런 상태·층 스냅샷·보상·난이도별 하트/힌트·오늘의 탑 시드·보스 2페 첫 시도 기록 |
| `Feel` | `scripts/feel.gd` | 연출 래퍼(파티클·플로팅 텍스트·흔들림·효과음·`clear_pops()`·`speak()` TTS) |
| `Audio` | `scripts/audio.gd` | 효과음 재생·배경 음악 루프 |
| `Transition` | `scripts/scene_transition.gd` | 셰이더 씬 전환 |
| `_mcp_game_helper` | `addons/godot_ai` | 개발용 godot-ai MCP 연결(웹 빌드 복사본에서는 제거) |

---

## 3. 데이터와 규칙

### 3.1 데이터 파일

| 파일 | 내용 | 로더 |
| --- | --- | --- |
| `data/cards.json` | 카드 21항목(시작 5 + 보상 16, 도감 16종). v1.1에서 분모 8 가문(1/8·3/8·5/8)과 `쌍둥이 룬`(드로우 2) 추가 | `CardDB` |
| `data/enemies.json` | 적 3종(슬라임·골렘·탑지기 2페이즈) | `EnemyDB` |
| `data/tower.json` | 3개 층, 첫 손패, 마력 3, 드로우 6, 손패 한도 10, 힌트 10초 | `TowerDB` |
| `data/updates.json` | 타이틀 업데이트 내역 모달 | `title.gd` |

### 3.2 `BattleRules`의 순수 함수 (핵심)

| 함수 | 역할 |
| --- | --- |
| `resolve_defense(shield, intent)` | perfect / over(흡수=초과분) / under 판정 |
| `apply_card(state, card)` | 마력·방패 누적·오라 배수(다음 수호 1장)·드로우 수 계산(원본 불변) |
| `next_intent(base, absorbed)` | 다음 턴 공격 = 기본 + 흡수 |
| `find_exact_subsets(hand, energy, need)` | 완전 탐색 힌트: exact → min_over → none |
| `max_shield(hand, energy)` | 이번 손패·마력으로 가능한 최대 방패 합계(오라 최대 1장) |
| `shortfall(have, need)` | `max(need - have, 0)` |
| `conversion_line(plays)` | 통분 보조 줄: `1/2 + 1/3 = 3/6 + 2/6 = 5/6` |
| `explain_gap(shield, intent)` | 오답 비교 한 줄: `공격 3/4 vs 방패 1/3 — 3/4 = 9/12, 1/3 = 4/12 → 5/12 부족` |
| `build_formula` / `build_sum_key` | 판정 등식·도감 합 키 |
| `stars_for(cleared, hearts)` | 별 1~3 |
| `draw_reward_cards(pool, weights, rng, count)` | 시드 고정·중복 없는 보상 3장 |

**불변식(테스트로 고정):** 모든 비교·합은 정수 분수(`Frac`)만 사용, 모든 적 의도는 시작 덱만으로 마력 3 안에서 정확 조합 가능, 우회(큰 방패만) 300런 승리 0.

---

## 4. 화면·흐름

### 4.1 타이틀 (`scripts/title.gd`)

- 밤하늘·탑 배경(코드 드로잉), "탑에 오르기"(펄스), 최고 기록, 시작 상세 문구.
- **난이도 버튼**(수련→표준→도전 순환, `SettingsData`에 저장)과 **오늘의 탑 토글**(오늘 날짜 시드, 표준 고정). 오늘의 탑 기록이 있으면 시작 상세에 표시.
- **분수 도감 모달:** 도감 16종(8열 2행), 잠금 안내 문구, 보유 카드 클릭 → 큰 카드 미리보기, 발견한 분수 합 버튼 클릭 → 합 상세 + 통분 과정.
- 설정·크레딧·업데이트 내역 오버레이. `Esc`로 모달 닫기, `Enter`로 시작(모달/오버레이 열림 중에는 무시).

### 4.2 전투 (`scripts/battle.gd` = BattleController + UI 컴포넌트)

`battle.gd`는 규칙 연결·상태·입력·힌트·런 흐름만 담당하고, 화면은 신호로 연결된 5개 컴포넌트로 분리했다.

| 컴포넌트 | 스크립트 | 책임 |
| --- | --- | --- |
| 컨트롤러 | `scripts/battle.gd` | 전투 상태 공개 변수, 턴/카드/힌트/승패/보상 흐름, 키보드 입력, RunState·SaveGame·BalanceMetrics 연결 |
| `BattleHud` | `scripts/battle_hud.gd` | 카메라·배경·마법진·적·HUD(층/난이도/하트/마력/더미)·방패 패널·피드백·전투 기록·턴 종료/힌트/다시 도전 버튼, 고대비 피드백 스타일 |
| `BattleHandView` | `scripts/battle_hand_view.gd` | 손패 카드 뷰를 uid로 재사용한 수동 배치, 0.16초 슬라이드, 이동 중 클릭 큐(0.175초), 카드 사각형 제공. 카드 클릭은 `card_requested(hand_index)` 신호 |
| `BattleDialogue` | `scripts/battle_dialogue.gd` | 층 시작·각성 배너, 소담 말풍선(타자기·블립·클릭 닫기·다시 보기), 보상 첫 획득 카드 한 줄 설명. `DialogueManager` 대사 + 내장 fallback |
| `BattleOverlays` | `scripts/battle_overlays.gd` | 보상·최종 결과·패배·간단 종료 오버레이, 보상 카드 선택 신호, "덱에 추가!" 토스트, `trigger_primary_action()` |
| `BattlePauseMenu` | `scripts/battle_pause_menu.gd` | 일시정지 메뉴, 규칙 요약·현재 덱 보기 정보 패널, Esc 계층 처리, 신호(재도전·설정·타이틀·닫힘·정보 요청) |

컨트롤러가 소유한 공개 상태(`floor_num`, `hand`, `energy`, `hearts`, `outcome`, `balance`, `shield`, `current_intent` 등)와 `request_play_card`·`request_end_turn`·`request_hint`·`start_battle` API는 그대로이며, `ui` 노드는 `battle.hud`·`battle.hand_view`·`battle.dialogue`·`battle.overlays`·`battle.pause_menu`로 접근한다.

```
start_battle → _start_player_turn(true)
  ├─ 손패: 고정 첫 손패(있으면) + draw_per_turn까지 드로우
  ├─ 적 의도: EnemyDB.intent_at(balance, cycle_idx) + 흡수분
  └─ 2페(각성) 의도가 처음 나오면 _phase2_pending_key 기록
플레이어:
  카드 클릭/키 → request_play_card(hand_index)
    ├─ BattleRules.apply_card → 방패/배수/드로우
    ├─ 방패 피드백 "방패 N" 즉시 갱신 + 통분 줄은 판정/힌트에서 표시
    └─ _hand_uids 유지, 선택 인덱스를 다음 카드로 이동
  턴 종료 → request_end_turn()
    ├─ 판정 → _feedback_label(2~3줄, 통분/비교 보조 줄) + Feel + Speak
    ├─ 2페 첫 시도면 RunState.record_phase2_attempt(result=="perfect")
    ├─ 균형 0 → _handle_victory(0.62초 연출 후 clear_pops → 보상/결과 오버레이)
    ├─ 하트 0 → _handle_defeat(0.55초 후 clear_pops → 패배 요약)
    └─ 다음 턴: 손패 버리기 → 페이즈/사이클 갱신 → _ending_turn=false → _refresh_all()
```

**손패 수동 배치(BattleHandView):** `BattleHandView`는 `Control`. 카드마다 고유 `hand_uid`를 두고 `views`(순서)와 `hand_uids`(병렬)를 유지한다. 카드를 내면 빠진 카드만 즉시 분리하고 남은 카드는 0.16초 슬라이드 트윈으로 제자리 이동한다. 이동 중 카드를 누르면 `queued_index`에 저장했다가 0.175초 뒤 그 인덱스로 `card_requested`를 보낸다. 움직임 줄이기면 즉시 이동한다. 새 카드는 아래에서 살짝 떠오르며 들어온다.

**보상 첫 획득 카드 안내:** `RunState.choose_reward()`가 처음 얻은 오라·드로우 카드를 `pending_card_tip`에 예약한다(층 스냅샷에 포함되어 재도전 시에도 유지). 다음 층 첫 턴이 시작되면 컨트롤러가 2.9초 뒤(일시정지·오버레이 중이면 미룸) `take_pending_card_tip()`으로 꺼내 `BattleDialogue.show_reward_tip(card)`로 소담 한 줄 설명을 띄운다. 표시한 문구는 `last_speech_text`에 남아 소담 클릭으로 다시 볼 수 있다.

**힌트:** `request_hint(explain, auto)`
- 도전 모드는 힌트 2회 제한(자동 힌트 없음). `RunState.use_hint()`가 차감하고 HUD 버튼이 `힌트 (H) N/2`로 표시되며 0이면 비활성.
- `SettingsData.hint_progressive`면 같은 턴 첫 힌트는 1단계(가장 큰 카드 1장 펄스 + 넛지 문구), 두 번째 힌트(또는 `explain=true`)는 전체 조합. 카드를 내거나 턴이 바뀌면 단계 초기화.
- `none`: `max_shield`·`shortfall`로 "최대 X, Y 부족 + 하트 1개를 잃게 되니 턴을 넘겨도 괜찮아요" 안내.
- `min_over`: "최소 초과 … 지금 내면 다음 공격에 …가 더해져요" 경고 + 통분 줄.

**일시정지:** `BattlePauseMenu`가 `PauseLayer`(계속하기·규칙 요약·현재 덱 보기·이 층 다시 도전·설정·타이틀로)와 그 위 `PauseInfoLayer`(RichTextLabel BBCode)를 소유한다. `Esc`는 정보 패널 → 일시정지 → 게임 순으로 닫고, 버튼 동작은 신호로 컨트롤러에 전달한다.

**소담 다시 보기:** `Sodam.clicked` 시그널. `BattleDialogue.replay_last_speech()`가 마지막 대사(`last_speech_text`)를 말풍선에 다시 타자기로 표시하고, 말풍선을 클릭하면 닫힌다. 아직 대사가 없으면 힌트 사용법을 안내한다.

**보상:** 승리 후 0.62초(움직임 줄이기 0.15초) 연출 뒤 `Feel.clear_pops()` → 보상 3장. 카드 선택 시 `Feel.reward_pick(..., show_pop=false)`로 소리·파티클만 내고 하단 토스트 "덱에 추가! — {이름}"을 0.85초 보여 준 뒤 다음 층으로 전환.

### 4.3 결과·난이도·전이

- 최종 결과: 별·남은 하트·완벽/과잉/실패·턴·힌트 + 난이도/오늘의 탑 + `2페 첫 시도 정확 방어 N/M`.
- `SaveGame` v2: `best`(표준 일반 런만), `mode_clears`(난이도별), `daily_best`(날짜별), `stats.phase2_first_try_success/total`. v1 파일은 자동 이전.
- 패배: `on_floor_failed`에서 2페 첫 시도 누적을 저장하고, `retry_floor()`는 층 시작 스냅샷(난이도·남은 힌트·2페 기록 포함)을 복원한다.

---

## 5. 접근성·성능

- 설정: 볼륨 3종·음소거, 움직임 줄이기, **고대비 테마**, 글자 크기 3단계, 힌트 방식(바로 답/단계별), 통분 과정 보기, 읽어 주기(웹 음성 합성 ko-KR), 전체 화면·VSync, **학습 기록 보기·JSON 내보내기**.
- **고대비 테마:** `SettingsData.high_contrast`가 켜지면 `HighContrastOverlay`(CanvasLayer 90)의 후처리 셰이더가 명암·채도를 높이고, `CardView`는 흰 카드·검정 글자·굵은 테두리·진한 아이콘의 고대비 팔레트로 그리며, `BattleHud` 피드백은 외곽선을 9px로 강화한다. 설정 변경 시 `SettingsData.changed`로 즉시 반영된다.
- 키보드: `Enter` 시작/카드, `←→`·`A/D` 선택, `1~9`·`0`, `E` 턴 종료, `H` 힌트, `R` 재도전/한 판 더, `Esc` 일시정지/닫기, `M` 음소거. 마우스·터치(`InputEventScreenTouch`) 모두 지원.
- 움직임 줄이기: 파티클·흔들림·히트스톱·플로팅 텍스트·타자기·호버 들림을 끄고, `EnemyView`·`BattleBackdrop`·`MagicCircle`·`Sodam`·타이틀 배경·카드 펄스는 매 프레임 `queue_redraw`를 멈추고 상태 변경/설정 변경 때만 다시 그린다.
- `Feel.speak(text)`: `SettingsData.tts_enabled`이고 웹일 때만 `speechSynthesis` 호출(ko-KR). 데스크톱·미지원 브라우저에서는 무동작.

---

## 6. 웹 빌드·PWA·배포

`tools/build_web.py`:
1. 런타임 파일만 `build/release-src`로 복사(`addons/godot_ai`, 참고 키트, `docs/`, `tests/`, `tools/`, `.github` 제외). Dialogue Manager 에디터 전용 폴더 제거, `[editor_plugins]`·MCP 자동 로드 제거.
2. 사용된 문자만 Noto Sans KR 서브셋(`uvx` 또는 `pyftsubset`).
3. `Godot --headless --import` 2회 → `--export-release Web` → `build/web`.
4. PWA 파일 생성: `manifest.webmanifest`, `sw.js`(PCK 해시 기반 캐시 이름, navigation은 network-first·자산은 cache-first, 오프라인 fallback), `index.html`에 manifest 링크·서비스 워커 등록(기존 컨트롤러가 새 워커로 교체되면 한 번 새로고침).

배포: 로컬은 `./tools/deploy_pages.sh`(gh-pages force push), GitHub Actions는 `.github/workflows/ci.yml`(푸시 시 headless 11개 스위트)과 `deploy.yml`(수동 실행: 빌드→gh-pages 게시).

---

## 7. 테스트 구조

| 스위트 | 범위 |
| --- | --- |
| `test_frac_ops` | 정수 분수 연산·표기 |
| `test_content_db` | 카드 21항목·도감 16종·적·탑 데이터 검증 |
| `test_battle_rules` | 판정·카드 적용·보상·별 |
| `test_hint_solver` | 완전 탐색 힌트(오라·마력·경계) |
| `test_balance_sim` | 10,000회 몬테카를로(시작 덱·무작위 보상·대표 조합) |
| `test_save_game` | v2 저장·손상 복구·v1 이전·난이도/오늘의 탑/2페 통계 |
| `test_run_flow` | 런 흐름·보상·재도전·우회 0/300·정확 정책 |
| `test_dialogue` | `.dialogue` 큐 7종 |
| `test_prefs` | 설정 저장·기본값·난이도/학습 옵션 |
| `test_improvements` | `max_shield`·`conversion_line`·`explain_gap`·난이도/힌트 제한/오늘의 탑/전이/신규 카드 |
| `test_balance_metrics` | 로컬 통계 기록·요약·JSON 내보내기·손상/버전 복구 |
| `test_ui_regression` | Battle 씬을 실제로 띄워 컴포넌트 분리·고대비 오버레이·손패 슬라이드·큐 클릭·턴 종료 후 버튼 활성·힌트 문구·오버레이 지연·일시정지 규칙/덱·토스트·도전 모드 힌트 제한·보상 첫 획득 카드 안내·로컬 통계 기록 |

실행: `bash tests/run_all.sh` (`GODOT_BIN` 환경변수로 Godot 경로 지정 가능). 총 12개 스위트.

### 7.1 밸런스 데이터 파이프라인

`BalanceMetrics` → (설정 화면 요약·JSON 내보내기) → 교사가 파일 수집 → `tools/balance_report.py`(의도 실패율·과잉률, 카드 선택률, 2페 첫 시도, 임계값 점검 후보) → 가설·최소 변경 → 자동 테스트·시뮬레이션 재검증. 자세한 기준과 절차는 [balance-data-guide.md](balance-data-guide.md). 실제 학생 데이터가 없으면 수치를 바꾸지 않는다(현재 미실시).

---

## 8. 구조 분리 현황

`battle.gd`(약 2,181줄)를 컨트롤러(1,207줄)와 5개 UI 컴포넌트(`BattleHud` 314줄·`BattleHandView` 168줄·`BattleDialogue` 290줄·`BattleOverlays` 319줄·`BattlePauseMenu` 258줄)로 분리했다. 남은 컨트롤러에는 규칙 호출·턴/런 흐름·힌트 문구·패배 요약이 있으며, 힌트 문구 포맷터와 패배 요약 빌더를 별도 순수 모듈로 더 뺄 수 있다. UI 회귀 테스트(`tests/test_ui_regression.gd`)가 컴포넌트 경계와 기존 동작을 함께 검증한다.
