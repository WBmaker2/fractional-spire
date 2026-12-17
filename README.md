# 분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)

> 적의 공격 분수와 **정확히 같은 방패**를 만들어 "완벽 방어!"를 터뜨리는 **덱빌딩 로그라이크** — Godot 4.8 · GDScript · 웹(Compatibility) · 한국어
> **배포됨:** https://wbmaker2.github.io/fractional-spire/ (GitHub: https://github.com/WBmaker2/fractional-spire)
> **현재 상태 (2026-12-17, v1.1.0):** **Phase 0~6 + 개선 로드맵 + 후속 선택 과제 구현 완료 (사람 플레이테스트·실제 학생 데이터 수집은 미실시).** 3개 층 연속 런·힌트·보상·재도전·세이브·도감(16종)에 더해 **손패 슬라이드·연속 클릭 큐·자동 선택, 소담 다시 보기, 일시정지 규칙 요약·현재 덱 보기, 세로 화면 안내, 정확한 힌트(최대 방패·부족분·최소 초과 경고·통분/비교 보조 줄·단계별 힌트), 통분 과정 보기·읽어 주기(TTS), 난이도(수련·표준·도전), 오늘의 탑(날짜 시드), 보스 2페 첫 시도 전이 기록, 도감 미리보기·통분 상세, 보상 토스트, PWA 오프라인 실행, 고대비 테마, 보상 첫 획득 카드 소담 안내, 로컬 학습 기록·내보내기·밸런스 리포트 도구, 전투 화면 컴포넌트 분리, UI 회귀 테스트, GitHub Actions CI/CD** 를 구현했다. 웹 빌드: `build/web/` (index.pck **1.24 MB**, gzip 전체 **10.22 MB**). ego-browser에서 최종 빌드의 마우스·키보드 흐름, 1280×720·600×900 세로 회전 안내, 오프라인 새로고침, 고대비 테마를 확인했다. 자동 테스트 **12개 스위트 713개** 통과. 증거: [docs/final-evidence.md](docs/final-evidence.md) · 개선 증거: [docs/screenshots/improvements/](docs/screenshots/improvements/) · 후속 증거: [docs/screenshots/followup/](docs/screenshots/followup/) · 구조: [docs/architecture.md](docs/architecture.md) · 교사 안내: [docs/teacher-guide.md](docs/teacher-guide.md) · 밸런스 데이터: [docs/balance-data-guide.md](docs/balance-data-guide.md) · **AI 초등 5학년 페르소나 테스트**([docs/PLAYTEST_RESULTS.md](docs/PLAYTEST_RESULTS.md))에서 찾은 문제도 수정·재검증. **남은 일: 실제 학생 3~5명 플레이테스트·실제 학생 데이터 수집 후 밸런스 수치 조정·실제 태블릿 터치·소리/TTS 청취**(미실시).
> **두 번째 구현 추천 앱** — 첫 번째(분수 젬 마스터, 등치분수 매치-3)는 `/Volumes/ External Drive 256G/Dev2/godot/fraction-gems/`에서 구현·배포 완료.

---

## 한 줄 소개

견습 마법사 **소담**이 되어, 적 수호자가 예고한 공격 분수(예: `5/6`, `1과 1/4`)를 보고 손에 든 분수 카드를 통분해 더해 **정확히 같은 합의 방패**를 만듭니다. 정확히 같으면 **완벽 방어**로 적의 균형이 1칸 무너지고, 넘치면 **초과분을 적이 흡수해 다음 공격에 더하며**, 모자라면 수정 심장(하트)을 하나 잃습니다.

- **장르:** 덱빌딩 로그라이크 — *Slay the Spire*(적 의도·턴당 마력 3·뽑기/버리기/소진 더미·3장 중 1장 카드 보상) × *Balatro*(곡선 손패·카드 손맛)
- **교과:** 초5~중1 수학 — 분모가 다른 분수의 덧셈·뺄셈(통분), 등치분수, 대분수·가분수 (분수 젬 마스터의 다음 단계)
- **분량:** 3개 층(분수 슬라임 → 결정 골렘 → 보스 탑지기 2페이즈) · 한 판 5~8분
- **기기:** PC 웹(마우스·키보드) + 태블릿 가로(터치)
- **기반 에셋:** **Deckbuilder Kit**(+Inventory Kit) · **Card Paths** · Saltmire Spark·Juice · GodotX Label Up · PulseLite UI Sounds · Universal Transition Shader · Settings Menu Lite · Dialogue Manager 등

---

## 새 세션에서 시작하는 방법

1. 새 프로젝트 세션을 이 폴더(`/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire`)에서 엽니다.
2. 아래 프롬프트를 붙여넣습니다.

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

- Phase를 이어서 할 때는 "Phase 2 Step 2.3부터 이어서…"처럼 시작 지점만 바꿉니다.
- 진행하면서 바뀐 것은 `docs/UPDATELOG.md`와 `CHANGELOG.md`에 기록합니다.

---

## 실행·테스트 방법 (Phase 0)

```bash
# 1) 에디터에서 열기 (godot-ai MCP가 켜진 편집기 세션에 연결됩니다)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --editor --path .

# 2) 첫 실행: 씬 실행(F5) — 현재 main.tscn 자리표시자 화면이 뜹니다

# 3) 분수 연산 라이브러리 headless 테스트 (passed=53 failed=0, 종료 코드 0)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_frac_ops.gd

# 4) 콘텐츠 데이터 로더 테스트 (passed=115 failed=0, 종료 코드 0)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_content_db.gd

# 5) 전투 규칙 · 힌트 탐색 · 밸런스 시뮬레이션 테스트 (모두 통과)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_battle_rules.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_hint_solver.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_balance_sim.gd

# 6) 세이브·런 흐름 테스트 (64 + 75개, v1→v2 이전·난이도·오늘의 탑 포함)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_save_game.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_run_flow.gd

# 7) 대화(.dialogue) 리소스·설정 저장 테스트 (24 + 25개)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_dialogue.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_prefs.gd

# 7b) 개선 규칙·상태(64개) + 로컬 밸런스 통계(26개) + 전투 UI 회귀(67개)
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_improvements.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_balance_metrics.gd
"/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot" --headless --path . -s res://tests/test_ui_regression.gd

# 8) 전체 테스트 한 번에 실행 (12개 스위트, 713개 검사 · GODOT_BIN으로 Godot 경로 지정 가능)
bash tests/run_all.sh

# 9) 웹 빌드 → build/web/ (Godot 4.8 Web, 스레드 없음 · 글꼴 서브셋 · PWA manifest/sw · 크기 리포트)
python3 tools/build_web.py

# 10) 웹 빌드 로컬 실행 (브라우저에서 http://127.0.0.1:8765/)
cd build/web && python3 -m http.server 8765 --bind 127.0.0.1

# 11) ego-browser 웹 스모크(타이틀→도감→전투 시작 스크린샷)
bash tools/qa_smoke.sh http://127.0.0.1:8765/

# 12) 실제 학생 데이터(기기 로컬 내보내기 JSON) 밸런스 리포트
python3 tools/balance_report.py metrics/*.json
```

- 게임 조작: `Enter`(타이틀 시작·선택 카드 내기) · `←→`/`A·D` 카드 선택 · `1~9` 카드 사용 · `E` 턴 종료 · `H` 힌트(10초 idle 자동 힌트도 있음, 도전 모드는 힌트 2회·자동 힌트 없음) · `R` 이 층 다시 도전/한 판 더 · `Esc` 일시정지·모달 닫기 · `M` 음소거. 마우스/터치로 카드·버튼 클릭, 소담 클릭으로 마지막 설명 다시 보기, 말풍선 클릭으로 닫기.
- **v1.0.0~v1.1.0 기능 요약:** 타이틀에서 난이도(수련·표준·도전)·오늘의 탑 선택, 분수 도감 16종(잠금 안내·카드 미리보기·분수 합 통분 상세), 설정에서 **고대비 테마**·힌트 방식(바로 답/단계별)·통분 과정 보기·읽어 주기(TTS)·**학습 기록 보기·내보내기**, 일시정지에서 규칙 요약·현재 덱 보기, 세로 화면 회전 안내, 보상 "덱에 추가!" 토스트·**처음 얻은 오라/드로우 카드 소담 안내**, PWA 오프라인 실행, 전투 화면 컴포넌트 분리(BattleController+HUD·손패·대화·오버레이·일시정지). 전체 구조는 [docs/architecture.md](docs/architecture.md), 교실 활용은 [docs/teacher-guide.md](docs/teacher-guide.md), 밸런스 데이터 절차는 [docs/balance-data-guide.md](docs/balance-data-guide.md)를 보세요.
- F5(메인 씬)는 `scenes/title.tscn`입니다. 타이틀에서 "탑에 오르기"로 시작합니다.
- 구현 진행 기록은 [docs/UPDATELOG.md](docs/UPDATELOG.md), Phase 3 검증은 [docs/phase3-gate.md](docs/phase3-gate.md), 밸런스는 [docs/balance-sim.md](docs/balance-sim.md), 최종 QA·증거는 [docs/final-evidence.md](docs/final-evidence.md), 구현 계획·검증은 [docs/improvement-plan.md](docs/improvement-plan.md)를 보세요.
- **배포:** https://wbmaker2.github.io/fractional-spire/ — `main` 브랜치(소스)와 `gh-pages` 브랜치(웹 빌드)로 구성. 로컬 재배포는 `./tools/deploy_pages.sh` 실행 후 GitHub Pages 빌드 완료를 확인합니다. GitHub Actions: `.github/workflows/ci.yml`(푸시 시 headless 테스트), `.github/workflows/deploy.yml`(수동 빌드→Pages).

- 참고: `addons/deckbuilder_kit/`·`addons/inventory_kit/`은 해부·참고용으로만 두고 게임 코드와 웹 빌드에는 사용하지 않습니다(경로 B — [docs/deckbuilder-anatomy.md](docs/deckbuilder-anatomy.md) §9).

- 프로젝트 설정: 렌더러 `gl_compatibility`(웹 호환), 이름 "분수 마법 카드 배틀", 기준 해상도 1280×720, stretch `canvas_items` + `expand`, 기본 글꼴 Noto Sans KR.

---

## 문서 지도 (`docs/`)

| 문서 | 내용 | 읽을 때 |
| --- | --- | --- |
| [intake.md](docs/intake.md) | 사용자 결정·기본값·학습 목표·제약·적합성 검사 | 설계 배경 |
| [design-brief.md](docs/design-brief.md) | 한 문장 요약, 동사, 루프 계약, 실패·보상, 공간, 범위, 아트 방향, 체크 | 설계 전체 파악 |
| [learning-loop-contract.md](docs/learning-loop-contract.md) | 학습 루프 계약, 조항별 증명 표, **카드 12종·적 3종·판정·흡수·힌트·별 규칙**, 시작 덱 조합 가능성 표, 우회·제거 검사, 전이, 6가지 테스트 | 규칙을 구현할 때 |
| [level-plan.md](docs/level-plan.md) | 3개 층 데이터(적·의도 사이클·보상), 첫 30초, Teach-Test-Twist, 텔레그래프, 실패·힌트, 턴 예시, 전이 | 콘텐츠를 만들 때 |
| [technical-design.md](docs/technical-design.md) | 프로젝트 구조, 데이터 모델·스키마, 핵심 알고리즘(`Frac`·`BattleRules`·힌트 탐색·보상 뽑기), **Deckbuilder Kit 채택 전략**, 에셋 연결, 접근성, 웹 빌드, 테스트, 위험 | 코드를 쓰기 전·중 |
| [asset-guide.md](docs/asset-guide.md) | 에셋 20여 종의 역할·설치·사용법·라이선스·크레딧 문구(CC BY 4.0 포함) | 에셋을 붙일 때마다 |
| [implementation-plan.md](docs/implementation-plan.md) | **단계별 수업 교재.** Phase 0~6, Step별 할 일·확인·게이트, 새 세션 프롬프트, 막히는 지점, 진행 현황 | 매 세션 시작 |
| [playtest-script.md](docs/playtest-script.md) | Phase 6 플레이테스트 관찰표·질문·6가지 테스트 증거표 | Phase 6 |
| [PLAYTEST_RESULTS.md](docs/PLAYTEST_RESULTS.md) | AI 초등 5학년 페르소나 테스트 결과·발견 문제와 수정(실제 학생 테스트는 미실시 명시) | 테스트 후 |
| [final-evidence.md](docs/final-evidence.md) | 웹 빌드 크기·브라우저 전체 런 QA·수정한 버그·6가지 테스트 증거 상태 | 최종 확인 |
| [improvement-roadmap.md](docs/improvement-roadmap.md) | 남은 개선 후보 해결안·0~3순위 로드맵·발전 방향·성공 지표·구현 현황 | 다음 작업 계획 |
| [improvement-plan.md](docs/improvement-plan.md) | v1.0.0 개선 로드맵 구현 계획(WP1~WP12)·수용 기준·검증 체크리스트·구현 완료 메모 | 구현·검증할 때 |
| [architecture.md](docs/architecture.md) | 자동 로드·데이터·순수 규칙·전투 흐름·손패/힌트/일시정지 구조·세이브 v2·PWA·테스트 구조 | 코드 구조 파악 |
| [teacher-guide.md](docs/teacher-guide.md) | 교사용 5분 도입 안내·칠판 질문 3개·난이도/오늘의 탑 활용·관찰 포인트·학습 기록 내보내기 | 수업에 쓸 때 |
| [balance-data-guide.md](docs/balance-data-guide.md) | 기기 로컬 익명 통계 수집·내보내기·`balance_report.py` 리포트·점검 기준·조정 절차 (실제 학생 데이터 수집 후 사용) | 밸런스 조정할 때 |
| [UPDATELOG.md](docs/UPDATELOG.md) | 이 프로젝트의 업데이트 내역 | 변경할 때마다 |

참고 문서(프로젝트 밖):
- [교육용 웹 게임 에셋 조합 아이디어 1 — 분수 마법 카드 배틀](../../godot/godot-asset-store/education-web-game-ideas-2026-12-15.md)
- [Godot 에셋 스토어 카탈로그](../../godot/godot-asset-store/README.md)
- 선행 프로젝트 [분수 젬 마스터](../../godot/fraction-gems/README.md) — 구현·배포 완료(재사용 패턴: `feel.gd`, `user_settings.gd`, `scene_transition.gd`, `tools/build_web.py`, `tests/`)

---

## 단계별 로드맵 (요약)

| Phase | 이름 | 무엇을 배우나 | 예상 |
| ---: | --- | --- | ---: |
| 0 | 프로젝트 초기화 + 분수 연산 라이브러리 | Compatibility 프로젝트, `Frac` 확장(덧셈·뺄셈·비교·대분수), headless 테스트 | 1~2h |
| 1 | Deckbuilder Kit 해부 + 콘텐츠 데이터 | 에셋 설치·구조 분석, 채택 경로 A/B 결정, `cards.json`·`enemies.json` 로더 | 2~3h |
| 2 | 전투 규칙 + 그레이박스 | `BattleRules`(판정·흡수·페이즈), **힌트 부분집합 탐색**, **몬테카를로 밸런스 시뮬레이션**, 1층 플레이 가능 | 4~6h |
| 3 | 학습 콘텐츠·런 흐름 | 3층·보스 2페, 보상 3장 중 1장, 힌트 UI(10초·H), 패배 재도전, 도감, 세이브, 타이틀 | 4~6h |
| 4 | 손맛·프레젠테이션(에셋 조합) | `feel.gd`(Spark·LabelUp·Juice·PulseLite), 소담·적 코드 벡터, 카드 모션, Card Paths, 전환·오디오 | 4~6h |
| 5 | 프레임·접근성·대화 | 설정·움직임 줄이기·글자 크기, **Dialogue Manager** 소담 대사, 크레딧·업데이트 내역, 접근성 | 3~4h |
| 6 | 웹 빌드·QA·플레이테스트 | `build_web.py`(글꼴 서브셋), 웹 내보내기(스레드 끔), 실제 입력 QA, 플레이테스트, 증거 | 3~4h |

자세한 Step은 [docs/implementation-plan.md](docs/implementation-plan.md)에 있습니다.

---

## 에셋 스택 (2026-12-15 스토어 스냅샷 기준)

| 구분 | 에셋 | 역할 | 라이선스 |
| --- | --- | --- | --- |
| 코어(신규) | **Deckbuilder Kit** (+ 포함 Inventory Kit) | 덱빌딩 전투 뼈대(에너지·더미·의도·보상·전투 화면) | MIT (AI 고지) |
| 손패 연출(선택, 신규) | **Card Paths** | Balatro풍 곡선 손패·보상 부채꼴 | MIT |
| 재사용 | **Saltmire Spark**, **GodotX Label Up**, **Saltmire Juice** | 파티클·플로팅 텍스트·화면 흔들림/히트스톱 | MIT |
| 재사용 | **PulseLite UI Sounds** | 버튼·보상 UI 사운드 | MIT + 소리 CC BY 4.0 |
| 재사용 | **Universal Transition Shader** | 타이틀·층 전환 | CC0 |
| 재사용 | **Settings Menu Lite** | 볼륨·화면 설정 저장 | MIT |
| 신규(권장) | **Dialogue Manager**, **Typewriter Dialogue Blips** | 소담 대사·타자기 블립 | MIT |
| 선택 | Fancy StyleBoxes, @icons, Saltmire Trail, gdfxr, ChiptunePlayer | UI 패널·아이콘·잔상·효과음·BGM | MIT / CC0 |
| 웹(선택) | Greenlight, Web Export Optimizer, Web Export Doctor, Minimize Web Build | 웹 내보내기 점검·최적화 | MIT |

- 모든 에셋은 **4.8 웹(Compatibility) 안전** 기준. C# 전용·GDExtension·Forward+ 전용은 사용하지 않습니다.
- 설치 순서·사용법·라이선스 원문은 [docs/asset-guide.md](docs/asset-guide.md)에 있습니다.
- 실행 환경 메모: Godot 4.8 stable `/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot`, 웹 템플릿 `~/Library/Application Support/Godot/export_templates/4.8.stable/`.

---

## 핵심 규칙 요약 (구현 기준)

- **분수 연산:** 모든 수는 `(분자, 분모)` 정수. 비교는 교차곱, 합은 통분 후 약분. 부동소수 금지
- **턴:** 마력 3, 카드 6장 뽑기(손패 최대 10), 방패 0에서 시작. 카드 사용 → `턴 종료(E)` (Phase 2 밸런스 시뮬레이션 결과에 따라 5장 → 6장으로 조정 — [docs/balance-sim.md](docs/balance-sim.md))
- **판정:**
  - `방패 == 공격` → **완벽 방어**: 적 균형 −1, 흡수 0 (`완벽 방어! 5/6 = 1/2 + 1/3`)
  - `방패 > 공격` → **과잉 방어**: 초과분을 적이 흡수해 **다음 공격에 합산**
  - `방패 < 공격` → **방어 실패**: 하트 −1 (`1/12 부족!`)
- **적:** 1층 슬라임(균형 2, `1/2→3/4`) · 2층 골렘(균형 3, `5/6→3/4→1과 1/4`) · 3층 보스(균형 4, 1페 `1→5/6→3/4` / 균형 2에서 각성, 2페 `1과 1/4→1과 1/6→1과 1/3`)
- **보상·별:** 1·2층 승리 후 하트 +1(최대 5)과 카드 보상 3장 중 1장. ★ 1=클리어, ★★=하트 4+, ★★★=하트 5(무피해)
- **힌트:** 10초 idle·`H`·힌트 버튼 → 손패에서 정확 조합(또는 최소 초과/방어 불가)을 카드 펄스+등식으로 안내
- 자세한 내용: [docs/learning-loop-contract.md](docs/learning-loop-contract.md) §3, [docs/level-plan.md](docs/level-plan.md)

---

## 폴더 구조 (설계 시점)

```
fractional-spire/
├─ README.md
├─ CHANGELOG.md
└─ docs/
   ├─ UPDATELOG.md
   ├─ intake.md
   ├─ design-brief.md
   ├─ learning-loop-contract.md
   ├─ level-plan.md
   ├─ technical-design.md
   ├─ asset-guide.md
   ├─ implementation-plan.md
   └─ playtest-script.md
```

구현을 시작하면 [technical-design.md](docs/technical-design.md) §2의 구조(`scripts/`, `scenes/`, `addons/`, `data/`, `tests/`, `art/`, `sounds/`, `tools/`, `build/`)가 만들어집니다.
