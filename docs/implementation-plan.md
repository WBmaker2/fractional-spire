# 구현 계획 & 단계별 수업 — 분수 마법 카드 배틀: 균형의 탑

> **이 문서는 "새 프로젝트 세션"에서 선생님처럼 한 단계씩 진행하기 위한 교재이자 계획표입니다.**
> 작성일: 2026-12-17 · 상태: **설계 완료, 구현 전** · 기준: Godot 4.8 / GDScript / GL Compatibility 웹
> 선행 프로젝트: `/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/` (구현·배포 완료) — 검증된 패턴을 복사·개조해 재사용합니다.

---

## 0. 새 세션에서 이 문서를 쓰는 방법

### 0.1 새 세션 시작 프롬프트 (복사해서 붙여넣기)

```
/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire 프로젝트를 시작하자.
README.md와 docs/의 문서들(intake, design-brief, learning-loop-contract, level-plan,
technical-design, asset-guide, implementation-plan)을 먼저 읽어 줘.
참고로 선행 프로젝트 /Volumes/ External Drive 256G/Dev2/godot/fraction-gems/의
feel.gd, user_settings.gd, scene_transition.gd, tools/build_web.py, tests/ 패턴을 재사용할 수 있어.

이번 세션에서는 Phase 0부터 시작해서 한 번에 한 Step씩만 진행해 줘.
각 Step마다 ① 무엇을 왜 하는지 쉬운 설명 ② 내가 직접 할 일(클릭·명령·코드)과 복사용 코드
③ 실행해서 확인하는 방법 ④ 자주 막히는 곳을 알려 줘.
내가 "됐어"라고 확인하면 다음 Step으로 넘어가 줘. 건너뛰거나 여러 Step을 한꺼번에 하지 마.
```

- 특정 Phase부터 이어서 할 때는 "Phase 2 Step 2.3부터 이어서…"처럼 시작 지점만 바꿉니다.
- 한 Step이 끝날 때마다 **실행 결과(확인 방법 통과)**를 먼저 확인하고 다음으로 넘어갑니다.
- 진행 상황은 이 문서 §10의 체크리스트와 프로젝트 `docs/UPDATELOG.md`·`CHANGELOG.md`에 기록합니다.

### 0.2 이번 프로젝트에서 새로 배우는 것 / 이어받는 것

| 구분 | 내용 |
| --- | --- |
| **새로 배우는 에셋** | **Deckbuilder Kit** (+Inventory Kit) — 덱빌딩 전투 뼈대와 커스텀 카드 효과 / **Card Paths** — 곡선 손패·보상 부채꼴 / **Dialogue Manager** + Typewriter blips — 소담 대사(선행 프로젝트에선 대안 말풍선으로 건너뜀) / (선택) Fancy StyleBoxes·gdfxr·ChiptunePlayer |
| **새로 배우는 게임 제작 기술** | 덱빌딩 상태 기계(턴·손패·더미·의도 사이클·보상 3장 뽑기), 적 페이즈 전환, **손패 부분집합 합 탐색(힌트)**, **시드 기반 몬테카를로 밸런스 시뮬레이션**(손패 10,000회), "정확히 같은 값" 판정·흡수 규칙 |
| **이어받는 패턴(선행 프로젝트 복사·개조)** | `feel.gd` 래퍼(Spark·LabelUp·Juice·PulseLite 유일 호출 지점), `user_settings.gd`(움직임 줄이기·글자 크기·음소거), `scene_transition.gd`+`universal_transition.gdshader`, `ui_kit.gd`, `pulse_ring.gd`, `audio.gd`, `credits_panel.gd`+`data/updates.json`, `tools/build_web.py`(Noto Sans KR 서브셋), `tests/*.gd` headless 패턴, 코드 벡터 마스코트(`lumi.gd`→`sodam.gd`), 무효/부족 분수 표시 철학 |
| **이어받지 않는 것(이번엔 새로 설계)** | 매치-3 보드 알고리즘·등불 에너지 규칙(이번엔 카드 전투·덱빌딩) |

### 0.3 전체 로드맵

| Phase | 이름 | 핵심 산출물 | 예상 시간 | 완료 게이트(다음으로 넘어가는 조건) |
| ---: | --- | --- | ---: | --- |
| 0 | 프로젝트 초기화 + 분수 연산 라이브러리 | `project.godot`(Compatibility 1280×720), `scripts/frac.gd`, `tests/test_frac_ops.gd` | 1~2h | F5 실행, 분수 테스트 전부 통과 |
| 1 | Deckbuilder Kit 해부 + 콘텐츠 데이터 | `docs/deckbuilder-anatomy.md`, 채택 경로 A/B 결정, `data/cards.json`·`enemies.json`·`tower.json`, 로더+테스트 | 2~3h | 키트 구조 파악·경로 결정, 데이터 로더 테스트 통과 |
| 2 | 전투 규칙 + 그레이박스 | `battle_rules.gd`+테스트, `test_balance_sim.gd`, 그레이박스 전투 화면(1층 플레이 가능) | 4~6h | 규칙 테스트 전부 통과, 1층을 실제 입력으로 완벽 방어 2회 클리어·패배·재시작 |
| 3 | 학습 콘텐츠·런 흐름 | 3층·보스 2페, 보상 3장 중 1장, 힌트 UI, 패배 재도전, 도감, 세이브, 타이틀 | 4~6h | 1~3층 클리어 가능, 우회(큰 방패만) 실패, 힌트·도감·세이브 동작 |
| 4 | 손맛·프레젠테이션(에셋 조합 본편) | `feel.gd` 연결, 소담 5반응, 적 3종+의도 말풍선+각성 연출, 카드 모션(Card Paths), 전환·오디오, 결과 프레임 | 4~6h | 상업적 느낌 7가지 통과, `feel.gd` 밖 플러그인 직접 호출 0 |
| 5 | 프레임·접근성·대화 | 설정·움직임 줄이기·글자 크기, Dialogue Manager 소담 대사, 크레딧·업데이트 내역, 접근성 | 3~4h | 키보드만·터치만으로 1층 클리어, reduced motion·한글 텍스트 핏·크레딧 |
| 6 | 웹 빌드·QA·플레이테스트 | `build/web`, QA 기록, 플레이테스트 결과, `final-evidence.md`, (선택) 배포 | 3~4h | 웹에서 처음→보스 클리어, 6가지 테스트 증거 |

**총 예상: 4~5일(하루 4~6시간 집중 기준).** 각 Phase는 이전 Phase 게이트를 통과해야 시작합니다.

---

## 1. Phase 0 — 프로젝트 초기화 + 분수 연산 라이브러리 (1~2h)

**배우는 것:** 새 프로젝트 세팅, 순수 함수 라이브러리 확장(선행 프로젝트 `frac.gd`에 덧셈·뺄셈·비교·대분수 표시 추가), 테스트 주도.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 0.1 | `/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire/`에 Godot 4.8 프로젝트 생성: 렌더러 **Compatibility**, 이름 "분수 마법 카드 배틀", 기준 해상도 1280×720, stretch `canvas_items`+`expand`. `git init` 후 첫 커밋(`docs: 설계 문서`) | Godot 4.8에서 열리고 F5 빈 씬 실행 |
| 0.2 | `scripts/frac.gd`에 `class_name Frac`: `gcd`, `eq`, `cmp`, `add`, `sub`, `mul`, `simplify`, `to_text`(대분수 `1과 1/4`, `(5/4)` 병기), `to_mixed_parts`. 선행 프로젝트 `fraction-gems/scripts/frac.gd`의 `gcd·eq`를 참고해 확장 | — |
| 0.3 | `tests/test_frac_ops.gd` headless 테스트: `add(1,2,1,3)=5/6`, `sub(5,6,3,4)=1/12`, `sub(5,4,1,2)=3/4`, `mul(1,4,3)=3/4`, `cmp(3,4,5,6)=-1`, `to_text(5,4)="1과 1/4"`, `to_text(5,4,true)="1과 1/4 (5/4)"`, `gcd(12,18)=6` 등 15개 이상 | `--headless -s` 실행 `passed=N failed=0`, 종료 코드 0 |
| 0.4 | `data/` 폴더와 `docs/` 확인, README에 실행 명령·테스트 명령 기록 | — |

실행 명령 예:
```bash
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_frac_ops.gd
```

**Phase 0 게이트:** 프로젝트 4.8 실행 + 분수 연산 테스트 전부 통과. 일부러 틀린 테스트 1개로 실패 출력도 확인 후 되돌리기.

---

## 2. Phase 1 — Deckbuilder Kit 해부 + 콘텐츠 데이터 (2~3h)

**배우는 것:** 덱빌딩 에셋 설치·구조 분석, "에셋을 그대로 쓸지 / 규칙만 우리 것으로 바꿀지" 판단, 데이터 주도 콘텐츠(JSON 로더 + 검증).

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 1.1 | **Deckbuilder Kit**(+포함된 Inventory Kit) 다운로드 → `addons/deckbuilder_kit`, `addons/inventory_kit` 복사 → Project Settings → Plugins에서 **둘 다 On** → Autoload·전역 클래스·오류 로그 확인. 다운로드에 든 데모 씬과 GitHub 저장소(`BennyTheHeal/godot-deckbuilder-kit`, `godot-inventory-kit`)의 데모·테스트·문서도 확인 | 플러그인 2개 On, 데모 실행 또는 핵심 스크립트 로드 성공 |
| 1.2 | `docs/deckbuilder-anatomy.md` 작성: ① 폴더·Autoload·전역 클래스 ② 카드 리소스(비용·효과·커스텀 효과 시그널) ③ 적 의도·사이클 데이터 ④ 손패/더미/에너지/턴 흐름 함수 ⑤ "3장 중 1장" 보상 구현 위치 ⑥ 숫자(방어·공격)가 int로 박힌 지점. **개조 지점에 줄 번호 표시** | 노트만 보고 "어디에 분수 규칙을 끼울지" 말할 수 있음 |
| 1.3 | **채택 경로 결정:** A(Deckbuilder Kit 뼈대 + 커스텀 효과 시그널로 `BattleRules` 호출, 카드 앞면만 교체) 또는 B(자체 전투 UI + Card Paths). [technical-design.md](technical-design.md) §6 기준으로 결정하고 결정 이유를 `deckbuilder-anatomy.md`에 기록 | 경로 A/B 결정문 5줄 |
| 1.4 | `data/cards.json`(카드 12종·시작 덱·보상 풀·희귀도 가중치), `data/enemies.json`(적 3종·페이즈·의도 사이클), `data/tower.json`(층·보상 규칙·시드·치유량) 작성 — [learning-loop-contract.md](learning-loop-contract.md) §3.3~3.4, [level-plan.md](level-plan.md) §7 값 그대로 | JSON 파싱 오류 없음 |
| 1.5 | `scripts/card_db.gd`(`CardDB`), `scripts/enemy_db.gd`(`EnemyDB`): JSON 로더 + 검증(알 수 없는 kind·0 이하 분모·음수 비용 건너뛰고 `push_warning`, 기본값 보완). `tests/test_content_db.gd`: 시작 덱 10장·보상 풀 12종·적 3종·보스 사이클 2개·의도 표시 문자열(5/4→"1과 1/4") 검사 | 로더 테스트 통과 |

**Phase 1 게이트:** Deckbuilder Kit 해부 노트 + 경로 결정 + 데이터 로더 테스트 통과.

---

## 3. Phase 2 — 전투 규칙 + 그레이박스 (4~6h)

**배우는 것:** 규칙 순수 함수(`BattleRules`), 판정·흡수·페이즈, **부분집합 합 탐색 힌트**, **몬테카를로 밸런스 시뮬레이션**, UI와 규칙 분리.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 2.1 | `scripts/battle_rules.gd`(`class_name BattleRules`): `resolve_defense(shield, intent)`(perfect/over/under + diff + absorb), `apply_card(state, card)`(shield 누적·multiplier 1회 적용·aura 덮어쓰기·draw_pending), `next_intent(base, absorbed)`, `stars_for(...)` | — |
| 2.2 | `tests/test_battle_rules.gd`: 5/6=1/2+1/3 -> perfect, 3/4 vs 5/6 -> under diff 1/12, 1 vs 5/6 -> over absorb 1/6, 오라 ×2로 1/4→1/2, 오라 2장 덮어쓰기, 0비용 1/6, 비용 부족 오류 등 20개 이상 | 전부 통과 |
| 2.3 | `find_exact_subsets(hand, energy_left, need)`(수호 카드 부분집합 + 오라 1장 적용, exact/min_over/none) + `tests/test_hint_solver.gd`: 5/6→1/2+1/3, 1과 1/4→지팡이+1/2+1/4, 3/4 손패 최소 초과, 방어 불가 | 전부 통과 |
| 2.4 | `tests/test_balance_sim.gd`: 시작 덱 무작위 손패(5장 → 시뮬레이션 후 6장으로 조정) 10,000회 → 의도별(1/2, 3/4, 5/6, 1, 5/4, 7/6, 4/3) 정확 조합 존재율·최소 초과 가능율·정확 조합 평균 마력 출력. 목표 55% 이상(부족한 의도는 카드 구성·손패 수·보상 풀 조정하고 수치를 `docs/balance-sim.md`에 기록) | 시뮬레이션 결과 기록 |
| 2.5 | 그레이박스 전투 화면: `scenes/battle.tscn` + `scripts/battle.gd` + `card_view.gd`(간단한 사각 카드+분수+비용), `enemy_view.gd`(간단한 원+의도 말풍선). 마력 3·손패 5·방패 합계·턴 종료(E/버튼)·판정·흡수·균형·하트·승리/패배·`R` 재시작. 연출·사운드 없음 | 1층을 마우스·키보드로 완벽 방어 2회 클리어, 일부러 실패(부족/과잉) 시 분수 diff 표시 |
| 2.6 | 무작위 손패에서 정확 조합이 없을 때 흐름 확인(과잉 방어로 버티기·하트 소진 패배) | 최소 3판 직접 플레이, 메모 |

**그레이박스 게이트:** 규칙·힌트 테스트 전부 통과, 1층을 실제 입력으로 클리어·패배·2초 재시작, 흡수 규칙이 다음 턴 의도에 합산됨.

---

## 4. Phase 3 — 학습 콘텐츠·런 흐름 (4~6h)

**배우는 것:** 런 상태(`RunState`)·보상 뽑기·층 전환·보스 각성·패배 재도전·세이브·도감·힌트 UI.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 3.1 | `scripts/run_state.gd`(`RunState` 자동 로드): 덱(시작 덱 10장)·하트 5·현재 층·층 시작 스냅샷(패배 재도전용)·완벽/과잉/실패 횟수·클리어 턴·힌트 사용. `scripts/save_game.gd`: `user://fractional_spire_save.json` 기록·도감·손상 JSON 복구 + `tests/test_save_game.gd` | 세이브 테스트 통과 |
| 3.2 | 3층 콘텐츠 연결: `enemy_db` 의도 사이클(고정) → 전투, 보스 균형 2에서 각성(사이클 교체·`awaken_line` 배너), 층 시작 배너·소담 한 줄(임시 Label). 1층 첫 손패 고정 6장(1/2·1/2·1/4·1/3·1/6·집중의 룬) | 1→2→3층 연속 진행, 보스 각성 확인 |
| 3.3 | 보상 화면(`reward.tscn` 또는 오버레이): 층 1·2 승리 후 하트 +1(최대 5), 시드 고정 RNG로 3장 뽑기(중복 없음·층별 가중치), 카드 1장 선택 → 덱 추가. `tests/test_run_flow.gd`: 보상 3장 중복·시드 재현·별 계산·페이즈·흡수 초기화 | 시드 같은 두 런이 같은 보상 3장 |
| 3.4 | 힌트 UI: 10초 idle(`HINT_IDLE_SECONDS=10`, 선행 프로젝트처럼 마우스 hover는 idle 초기화 금지)·`H` 키·힌트 버튼 → `find_exact_subsets` 결과로 카드 금색 펄스 + `1/2 + 1/3 = 5/6` 문구, 없으면 최소 초과/방어 불가 안내 | 10초 기다리면 힌트, 카드 사용 후 다시 대기 |
| 3.5 | 판정 피드백 문구: `완벽 방어! 5/6 = 1/2 + 1/3`(실제 낸 카드 순서), `1/12 부족! (공격 5/6 vs 방패 3/4)`, `1/4 초과 → 다음 공격에 흡수`, 다음 의도에 `기본 3/4 + 흡수 1/4`. 전투 기록(최근 5줄) 표시 | 세 경우 모두 숫자 확인 |
| 3.6 | 패배/결과: 패배 요약(완벽·과잉·실패 횟수, 가장 많이 어긋난 계산 예시) + "이 층 다시 도전"(층 시작 스냅샷 복원, 2초 이내) / "처음부터". 보스 격파 결과: 별(`stars_for`), 남은 하트·완벽 방어·클리어 턴, 최고 기록 저장, "한 판 더" | 지고 다시 도전, 이기고 한 판 더 |
| 3.7 | 타이틀(`title.tscn`)+분수 도감: 시작(펄스), 도감 모달(카드 12종 수집, 분수 합 도감 `1/2+1/3=5/6`), 설정·크레딧 버튼 자리. 완벽 방어 때 `discovered_sums` 등록 | 도감에 첫 조합 등록·유지 |
| 3.8 | **우회 검사 실측:** 같은 카드/큰 방패만 내는 스크립트 플레이로 1~3층 승리 불가(흡수·하트 소진) 확인, 결과를 `docs/phase3-gate.md`에 기록. 시작 덱 시뮬레이션 결과로 필요 시 수치 조정 | 우회 0승, 정상 플레이 클리어 |

**Phase 3 게이트:** 1~3층 클리어 가능, 큰 방패만으로는 승리 불가, 힌트·판정 문구·보상·재도전·세이브·도감 동작.

---

## 5. Phase 4 — 손맛·프레젠테이션: 에셋 조합 본편 (4~6h)

**배우는 것:** 선행 프로젝트 `feel.gd` 패턴으로 플러그인 API를 한곳에 모으기, 코드 벡터 적·마스코트·카드 모션, Card Paths, 전환·오디오.

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 4.1 | addons에 Spark·Label Up·Juice·PulseLite 설치·On. 선행 프로젝트 `feel.gd` 복사·개조(게임 코드에 플러그인 API 직접 호출 0, `reduced_motion`이면 효과 끔) | Autoload Spark·GodotxLabelUp·Juice·PulseLiteUI |
| 4.2 | 카드 코드 벡터 마무리(`card_view.gd`): 크림 프레임, 비용 원, 큰 세로형 분수, 이름, 희귀도 배지, hover 들림·선택 금색 테두리·사용 시 마법진으로 날아가는 Tween | 카드가 게임 카드처럼 보임 |
| 4.3 | 방패 마법진·의도 말풍선: 현재 방패 합계를 큰 분수(`방패 1과 1/4`)로, 적 의도 `공격 5/6`(대분수 변환), 흡수 시 `기본 3/4 + 흡수 1/4` 표기. Label Up으로 변화 순간 강조 | 세 값이 항상 한눈에 |
| 4.4 | Spark·Juice·PulseLite 연결: 카드 사용 `pickup`+`button_click`, 완벽 방어 `explode`/`confetti`+흔들림·히트스톱+`reward`, 과잉 `coin_pickup`·작은 흔들림, 실패 `error`+작은 흔들림, 보스 각성 강한 흔들림 1회 | 완벽 방어가 "터진다" |
| 4.5 | 소담(`sodam.gd`): 코드 벡터 마법사(뾰족 모자·지팡이·망토) — idle(둥둥), think(같이 고민), cast(지팡이 번쩍), cheer(점프), worry(이동/하트 위험). 하트 1·정확 조합 없음·완벽 방어에 반응 | 상태마다 표정·자세 변화 |
| 4.6 | 적 코드 벡터(`enemy_view.gd`): 슬라임(둥둥·찌그러짐), 골렘(수정 회전·흔들림), 탑지기(2페이즈 각성 시 색·실루엣·마법진 변화). 균형 아이콘 ◆ 감소 시 파편·흔들림, 격파 시 무너짐 | 적 3종 구분·각성 연출 |
| 4.7 | Card Paths(선택): 보상 3장 부채꼴 배치·드래그 스냅, 도감 카드 배열. (자체 손패 경로 B면 손패에 적용) | 보상 화면 카드가 곡선으로 펼쳐짐 |
| 4.8 | 오디오: 카드 뽑기·방패·완벽 방어·실패 효과음(gdfxr 또는 직접 합성), PulseLite 보상·레벨업, BGM 1루프(ChiptunePlayer 또는 직접 합성·OGG). 첫 입력에 오디오 시작 | 소리 겹침·음량 균형 OK |
| 4.9 | 전환: 선행 프로젝트 `scene_transition.gd`+`universal_transition.gdshader` 복사·개조 — 타이틀→전투→보상→결과 전환, 층 배너 | 부드러운 와이프, 전환 중 입력 차단 |
| 4.10 | 결과 프레임: 별 1~3 팝, 완벽 방어 그래프/숫자, "한 판 더" 펄스, 패배 화면 원인 요약. **상업적 느낌 7가지 점검**(아래) | 대표 encounter에 임시 도형 없음 |

**상업적 느낌 7가지 체크(스크린샷 + 60초 플레이):**
1. 장르를 5초 안에 알아보는가(적 의도·손패 카드·마력·턴 종료). 2. 아바타(소담)와 세계(균형의 탑)가 화면에 있는가. 3. 타이틀·시작·결과·한 판 더가 있는가. 4. 카드·적·소담에 idle/선택/사용/피격/승리·패배 모션이 있는가. 5. 손맛(파티클·숫자·흔들림·소리)이 같은 순간에 터지는가. 6. 대표 encounter(1층)에 임시 사각형·회색 상자가 남아 있지 않은가. 7. 읽기 쉬운가(분수 숫자·한글 크기, 태블릿 크기에서도).

**Phase 4 게이트:** 7가지 통과 + `feel.gd` 밖에서 플러그인 API 직접 호출 0(게이트 grep).

---

## 6. Phase 5 — 프레임·접근성·대화 (3~4h)

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 5.1 | 설정: Settings Menu Lite(`SettingsManager`: 볼륨·전체화면·VSync) + 선행 프로젝트 `user_settings.gd`(움직임 줄이기·글자 크기 3단계·음소거). 설정 씬에서 함께 조절·저장 | 재실행 후 유지, reduced motion에서 흔들림·파티클·플로팅 텍스트 꺼짐 |
| 5.2 | **Dialogue Manager 설치·On** → `res://dialogues/*.dialogue`에 층 시작(소담 안내), 첫 과잉 방어 설명, 보스 각성, 승리/패배 한 줄. `DialogueLabel`+Typewriter blip 연결. 30분 이상 막히면 선행 프로젝트 대안(Label+Tween+블립)으로 전환하고 기록 | 층 시작·각성·승패 때 타자기 대사 |
| 5.3 | UI 다듬기: Fancy StyleBoxes 패널(선택), @icons SVG(하트·별·힌트·설정·잠금), `ui_kit.gd` 일관 스타일, 버튼 최소 44px | HUD·보상·결과·설정이 한 스타일 |
| 5.4 | 크레딧(`credits.tscn`): [asset-guide.md](asset-guide.md) §6 문구 전체(PulseLite CC BY 4.0 포함) + 업데이트 내역 탭(`data/updates.json`, 선행 프로젝트 `credits_panel.gd` 복사) | 크레딧에서 모든 에셋·라이선스 확인 |
| 5.5 | 접근성·입력 점검: 키보드(1~9, ←→+Enter, E, H, Esc, M), 터치(탭·드래그, 44px↑), 색+숫자, 가장 긴 한국어 문구 줄바꿈, 일시정지(계속·층 다시 도전·설정·타이틀) | 키보드만·터치만으로 1층 클리어, 캡처 확인 |
| 5.6 | `README.md`·`CREDITS.md`·`docs/UPDATELOG.md`·`CHANGELOG.md` 갱신, 업데이트 내역 모달 | — |

**Phase 5 게이트:** 설정·대화·크레딧·접근성 모두 동작, 키보드만·터치만으로 각각 1층 클리어.

---

## 7. Phase 6 — 웹 빌드·QA·플레이테스트 (3~4h)

| Step | 할 일 | 확인 |
| --- | --- | --- |
| 6.1 | `export_presets.cfg` Web(스레드 없음) + 선행 프로젝트 `tools/build_web.py` 복사·개조(런타임만 클린 복사, Noto Sans KR 글자 서브셋, `lang="ko"`, 테스트·문서·에디터 전용 제외, 크기 리포트). `build/web/` 생성 | `index.pck` 3MB 이하·gzip 전체 10.5MB 이하 목표 확인 |
| 6.2 | (선택) Greenlight·Web Export Optimizer·Web Export Doctor로 프리셋·용량 점검. `cd build/web && python3 -m http.server 8765 --bind 127.0.0.1` 후 브라우저 실행(ego lite 브라우저 사용) | 브라우저에서 타이틀→보스 클리어 |
| 6.3 | 실제 입력 QA: 시작→1층 첫 카드→완벽 방어→보상→2층 대분수→보스 각성→승리/패배→층 재도전→일시정지→음소거→reduced motion→새로고침 후 기록 유지. 1280×720·1024×768 태블릿 터치 | [playtest-script.md](playtest-script.md) 체크·캡처 |
| 6.4 | 플레이테스트(최소 3명, 가능하면 5명): 조용히 관찰, 첫 혼동·첫 성공·첫 실패·다시 하고 싶은지 기록 | `docs/PLAYTEST_RESULTS.md` 작성 |
| 6.5 | 증거 정리: `docs/final-evidence.md`(명령·캡처·발견·남은 위험), `docs/screenshots/`(타이틀·1층 플레이·완벽 방어·보상·보스 각성·결과·태블릿) | 6가지 통합 테스트 증거 |
| 6.6 | (선택) GitHub Pages 배포: 선행 프로젝트 `tools/deploy_pages.sh` 방식 참고. 배포 후 실제 URL 재확인 | 공개 URL 동작 |

**6가지 통합 테스트(최종 확인):** ① 자발적 플레이 ② 첫 30초 ③ 학습 제거 ④ 우회 불가 ⑤ 공정성 ⑥ 교실 적합 — [learning-loop-contract.md](learning-loop-contract.md) §8의 실측 버전.

**Phase 6 게이트:** 웹에서 전체 런(1~3층) 플레이 가능 + QA·플레이테스트·증거 문서 작성 + `UPDATELOG.md`·`CHANGELOG.md` 갱신.

---

## 8. Phase별 새 세션 프롬프트 예시

| 상황 | 프롬프트 |
| --- | --- |
| Phase 0 시작 | `fractional-spire 프로젝트 시작. README와 docs를 읽고 Phase 0 Step 0.1부터 한 단계씩 설명하며 같이 진행해 줘.` |
| Phase 1 시작 | `Phase 0 끝났어. Phase 1에서 Deckbuilder Kit을 설치하고 구조를 해부하는 것부터 한 단계씩 진행해 줘.` |
| Phase 2 중간 | `Phase 2 Step 2.3까지 했어. 힌트 탐색에서 오라 카드 조합이 빠져. 같이 고치고 2.4로 넘어가자.` |
| Phase 4 시작 | `Phase 3 게이트 통과했어. Phase 4에서 feel.gd로 Spark·Label Up·Juice·PulseLite를 연결하는 것부터 설명하며 진행해 줘.` |
| Phase 5 시작 | `Phase 4 끝. Phase 5에서 설정·Dialogue Manager 대화·크레딧을 한 단계씩 진행해 줘.` |
| Phase 6 시작 | `Phase 5 끝. Phase 6 웹 빌드·QA·플레이테스트를 한 단계씩 진행해 줘.` |

---

## 9. 자주 막히는 지점과 해결 팁

| 증상 | 원인 | 해결 |
| --- | --- | --- |
| Deckbuilder Kit 관련 클래스 이름을 못 찾음 | Inventory Kit 플러그인을 안 켬 / 이중 `addons/addons` 폴더 | Plugins에서 Deckbuilder Kit·Inventory Kit 둘 다 On, `res://addons/<이름>/plugin.cfg` 구조 확인 |
| Deckbuilder Kit 숫자(방어·공격)가 int라 분수 불가 | 키트 기본 모델이 정수 | 경로 A: 커스텀 효과 시그널로 `BattleRules.apply_card` 호출·방패 합계는 우리 상태로 관리. 벽이 크면 경로 B(자체 전투 UI)로 전환 |
| `Spark`/`Juice`/`GodotxLabelUp` 이름을 못 찾음 | 플러그인 Off | Plugins On, Autoload 목록 확인. 함수 이름은 각 애드온 스크립트 `func` 검색 후 `feel.gd`에 래핑 |
| 완벽 방어가 안 됨(같은 값인데) | 문자열 비교·부동소수 비교 | 반드시 `Frac.eq`/`cmp` 정수 연산. 방패는 기약분수로 유지 |
| 통분의 지팡이 배수가 이상함 | 오라 2장 겹침 규칙 미구현 | 나중에 낸 배수가 덮어씀, 수호 카드 1장에만 적용 후 1로 초기화 |
| 과잉 방어인데 다음 의도가 안 커짐 | 흡수 합산·초기화 순서 오류 | 턴 시작 시 `의도 = 기본 + 흡수; 흡수 = 0`; perfect/under는 흡수 0 |
| 보스가 각성해도 1페이즈 의도가 나옴 | 사이클 인덱스 공유 | 페이즈별 사이클 인덱스 분리(각성 시 새 사이클 0번부터) |
| 힌트가 가끔 틀림 | 오라·이미 쌓인 방패·마력 조건 누락 | `need = 공격 − 현재 방패`, 보유 마력 기준, 오라 1장 포함 부분집합까지 탐색. 테스트로 고정 |
| 정확 조합이 없어 자꾸 맞음 | 손패 6장 운 | 최소 초과 조합 안내, 하트 5·과잉 방어로 버티기, 시뮬레이션으로 존재율 점검(목표 55%+), 보상 카드로 덱 보강 |
| 웹에서 소리가 안 남 | 브라우저 자동재생 정책 | "시작" 버튼 입력 뒤 오디오 재생 시작(선행 프로젝트 `audio.gd` 패턴) |
| 웹 빌드가 큼 | WAV·고해상도 카드 이미지·미사용 파일 | 카드는 코드 벡터, BGM은 직접 합성·OGG, `build_web.py`로 클린 복사·글꼴 서브셋 |
| 한글 글자 깨짐/넘침 | 폰트·글자 크기 | Noto Sans KR 서브셋 확인, 가장 긴 문구로 줄바꿈·버튼 폭 테스트 |
| 4.8에서 Dialogue Manager가 막힘 | 설정·노드 연결 문제 | 30분 룰: 선행 프로젝트 대안(Label+Tween+블립)으로 전환하고 기록 |
| 큰 방패만 내는데 이긴다? | 밸런스 허점 | 흡수 규칙·균형 −1은 perfect만인지 확인, 스크립트 우회 플레이로 재검증 |

---

## 10. 진행 현황 체크리스트

| 항목 | 상태 |
| --- | --- |
| Phase 0/1 설계 문서 (intake·design-brief·learning-loop-contract·level-plan·technical-design·asset-guide) | ☑ 완료 (2026-12-17) |
| 구현 계획·플레이테스트 스크립트 문서 | ☑ 완료 (2026-12-17) |
| Phase 0 프로젝트 초기화 + 분수 연산 라이브러리 | ☑ 완료 (2026-12-17) |
| Phase 1 Deckbuilder Kit 해부 + 콘텐츠 데이터 | ☑ 완료 (2026-12-17) — 경로 B 결정 |
| Phase 2 전투 규칙 + 그레이박스 | ☑ 완료 (2026-12-17) — 드로우 6장 조정 |
| Phase 3 학습 콘텐츠·런 흐름 | ☑ 완료 (2026-12-17) — 우회 0/300, 정상 99/100 |
| Phase 4 손맛·프레젠테이션 | ☑ 완료 (2026-12-17) — 플러그인 직접 호출 0건 |
| Phase 5 프레임·접근성·대화 | ☑ 완료 (2026-12-17) — 대화는 Dialogue Manager 런타임 + 자체 말풍선/타자기 블립 |
| Phase 6 웹 빌드·QA·플레이테스트 | ◐ 웹 빌드·QA·증거 완료 (2026-12-17) — 사람 플레이테스트·배포는 미실시 |

> 각 Phase를 마칠 때마다 이 표를 갱신하고 `docs/UPDATELOG.md`·`CHANGELOG.md`에 기록합니다.
