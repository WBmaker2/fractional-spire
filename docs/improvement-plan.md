# 개선 구현 계획 — 개선 후보·로드맵 실행 (2026-12-17)

> 기준 문서: [improvement-roadmap.md](improvement-roadmap.md) · [PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md) · [final-evidence.md](final-evidence.md)
> 목표: 로드맵의 **미수정 개선 후보 5건 + 1~3순위 중 코드·문서로 구현 가능한 항목 전부**를 구현하고, godot-ai MCP·ego-browser·자동 테스트로 검증한 뒤 재배포한다.
> 사람이 직접 해야 하는 항목(실제 학생 플레이테스트, 실제 태블릿 터치, 소리 청취)은 이번에도 **미실시로 명시**한다.

---

## 0. 작업 원칙

1. 한 Work Package(WP)씩 구현 → 해당 테스트/확인 → 다음 WP. 규칙·데이터 변경은 테스트를 함께 추가한다.
2. `feel.gd` 밖에서 Spark·GodotxLabelUp·Juice·PulseLiteUI를 직접 부르지 않는다(게이트 grep 유지).
3. 웹 예산(PCK 3 MB, gzip 10.5 MB)·"로그인·서버 없음" 원칙 유지.
4. 모든 변경은 `docs/UPDATELOG.md`·`CHANGELOG.md`·`data/updates.json`·README에 기록하고 커밋·푸시·재배포한다.
5. godot-ai MCP로 스크립트 진단·headless 실행·게임 실행/`game_eval`/스크린샷을 확인하고, 마우스·터치 경로는 ego-browser로 검증한다.

---

## 1. Work Package 목록

### WP1 — 손패 슬라이드·자동 선택 (로드맵 §2.1)
- **변경:** `scripts/battle.gd` — 손패 컨테이너를 수동 배치 Control로 바꾸고 카드 인스턴스 uid로 재사용. 카드 제거 시 남은 카드가 0.16초 슬라이드, 이동 중 클릭은 0.16초 동안 무시(다른 카드 오클릭 방지), 카드를 낸 뒤 선택 인덱스를 다음 카드로 자동 이동.
- **수용 기준:** 카드 두 장 연속 클릭 시 빗나감·오작동 0회, 움직임 줄이기면 즉시 이동, 키보드 ←→+Enter 동작 유지.

### WP2 — 소담 다시 보기·일시정지 규칙 요약·현재 덱 보기·세로 회전 안내 (로드맵 §2.2, 1순위)
- **변경:** `scripts/sodam.gd`(클릭 시그널), `scripts/battle.gd`(마지막 소담 팁 저장·클릭 시 말풍선 재표시, 일시정지 메뉴에 "규칙 요약"·"현재 덱 보기" + 닫기 가능한 정보 패널), 신규 `scripts/orientation_guard.gd` 자동 로드(세로 비율이면 "가로로 돌려 주세요" 안내, `project.godot` 등록).
- **수용 기준:** 소담 클릭으로 설명 재표시, 일시정지에서 규칙 5줄·현재 덱 목록 확인, 600×900 창에서 회전 안내 표시.

### WP3 — 힌트 정확화·오답 비교·단계별 힌트·통분 과정 보기 (로드맵 §2.3, 2순위)
- **변경:**
  - `scripts/battle_rules.gd`: `max_shield(hand, energy)`(최대 방패 합계·조합), `conversion_line(plays)`(통분 변환 줄), `explain_gap(shield, intent)`(오답 비교 한 줄).
  - `scripts/battle.gd`: `none` 힌트에 최대 합계·부족분 안내, `min_over`에 흡수 경고, 오답/힌트에 통분·비교 보조 줄(설정 `show_steps`), 단계별 힌트(설정 `hint_progressive`: 1단계 넛지 카드 1장 → 2단계 전체 조합), 피드백 라벨 2줄 자동 줄바꿈.
  - `scripts/user_settings.gd`: `hint_progressive`(기본 false), `show_steps`(기본 true), `tts_enabled`(기본 false), `difficulty`(기본 "standard") 저장. `scripts/settings_panel.gd`: "힌트 방식"·"통분 과정 보기"·"읽어 주기" 옵션 추가.
- **수용 기준:** `max_shield`·`conversion_line`·`explain_gap` 단위 테스트 통과, `none`/`min_over` 문구 수치 검증, 단계별 힌트 1→2단계 동작.

### WP4 — 도감 안내·미리보기·보상 토스트 (로드맵 §2.4)
- **변경:** `scripts/title.gd` — 도감에 "잠긴 카드는 1·2층 보상에서 얻어요" 안내, 획득 카드 타일 클릭 시 큰 카드 미리보기(카드/오버레이), 분수 합 클릭 시 합 상세 + 통분 과정 표시. `scripts/battle.gd` — 보상 카드 선택 후 "덱에 추가! — {이름}" 토스트 0.85초 표시 후 다음 층 이동.
- **수용 기준:** 도감 타일·합 클릭 미리보기, 보상 토스트·딜레이 확인.

### WP5 — 카드 가독성 (로드맵 §2.5)
- **변경:** `scripts/card_view.gd` — 설명 글자 최소 12px·글자 크기 설정 연동, 종류 아이콘(방패·지팡이·룬) 그리기, 오라/드로우 설명 축약 표시, `SettingsData.changed` 시 다시 그리기.
- **수용 기준:** 1024×768·"글자 크게"에서 설명·아이콘 확인, 테스트 유지.

### WP6 — 난이도 모드·전이 측정·세이브 v2·오늘의 탑 (로드맵 2순위)
- **변경:**
  - `scripts/user_settings.gd`: `difficulty` 프리퍼런스. `scripts/title.gd`: 난이도 순환 버튼(수련/표준/도전) + 설명, "오늘의 탑" 토글(날짜 시드 `YYYYMMDD`).
  - `scripts/run_state.gd`: `start_new_run(seed, difficulty, daily)` — 수련(하트 6/6), 표준(5/5), 도전(4/4·힌트 2회·자동 힌트 끔). `use_hint()`·`hints_left`·`daily_mode`·`daily_seed()`·`phase2_first_try` 기록(`record_phase2_attempt`), 스냅샷에 포함, `record_final_clear`에 난이도·전이 결과 포함.
  - `scripts/save_game.gd`: `SAVE_VERSION=2`(+v1→v2 마이그레이션), `stats`에 `phase2_first_try_success/total`, `best`는 표준 난이도만 갱신, `mode_clears`·`daily_best` 저장.
  - `scripts/battle.gd`: 도전 난이도 힌트 제한·자동 힌트 끔, 보스 2페 의도 첫 등장 시 첫 시도 결과 기록, 결과/도감 표시, HUD에 난이도 표시.
- **수용 기준:** 난이도별 하트·힌트 제한 테스트, v1 세이브 마이그레이션 테스트, 2페 첫 시도 집계 테스트, 오늘의 탑 시드 결정성 테스트.

### WP7 — 콘텐츠 확장 v1.1 (로드맵 2순위)
- **변경:** `data/cards.json`에 분모 8 가문 수호 카드 3종(`r_eighth` 1/8 비용 0 일반, `r_three_eighths` 3/8 비용 2 고급, `r_five_eighths` 5/8 비용 2 고급) + 드로우 2 카드 `r_twin_runes` "쌍둥이 룬"(draw 2, 비용 1, 고급) 추가 → 도감 16종·보상 풀 16종. `tests/test_content_db.gd`·`tests/test_balance_sim.gd` 갱신, `docs/balance-sim.md`에 v1.1 재시뮬레이션 결과 추가, `learning-loop-contract.md`에 v1.1 확장 메모.
- **수용 기준:** 로더 테스트 통과, 시작 덱 시뮬레이션 55% 이상 유지, 새 카드 조합(예: 5/8 + 1/8 = 3/4) 테스트.

### WP8 — 접근성·성능 (로드맵 3순위)
- **변경:** `scripts/feel.gd` `speak(text)`(웹 `JavaScriptBridge` + `speechSynthesis`, ko-KR, 설정 `tts_enabled`일 때만, 힌트·판정 문구 읽기), `scripts/enemy_view.gd`·`scripts/battle_backdrop.gd`·`scripts/magic_circle.gd` 정지/움직임 줄이기 시 불필요한 매 프레임 `queue_redraw` 중단.
- **수용 기준:** TTS 토글 시 웹 콘솔 오류 0(데스크톱에서는 무동작), reduced motion에서 정적 1회만 그림.

### WP9 — 품질: UI 회귀 테스트·테스트 러너·CI/CD (로드맵 0·3순위)
- **변경:** 신규 `tests/test_improvements.gd`(규칙·난이도·전이·세이브 마이그레이션·대화 등), 신규 `tests/test_ui_regression.gd`(Battle 씬 인스턴스화 → `request_end_turn` 후 버튼 활성, 오버레이 지연·`clear_pops`, 힌트 문구 갱신, 손패 uid 정렬 등), `tests/run_all.sh`에 두 스위트 추가 및 `GODOT_BIN` 환경변수 지원, `tests/test_save_game.gd` v2 대응, `.github/workflows/ci.yml`(push 시 headless 테스트), `.github/workflows/deploy.yml`(수동 실행: 빌드→Pages 배포). `tools/qa_smoke.sh`(ego-browser 스모크 안내/실행).
- **수용 기준:** 전체 스위트 통과, GitHub Actions CI 초록불 확인.

### WP10 — PWA·오프라인 (로드맵 3순위)
- **변경:** `tools/build_web.py` 후처리 — `manifest.webmanifest`, `sw.js`(핵심 파일 캐시, 버전별 캐시 정리), `index.html`에 manifest 링크·SW 등록 스크립트 추가. 로컬 서버에서 서비스 워커 등록 확인.
- **수용 기준:** `navigator.serviceWorker.ready` 성공, 새로고침·오프라인 캐시 동작, 크기 예산 유지.

### WP11 — 문서와 기록
- 신규 `docs/teacher-guide.md`(5분 도입·칠판 질문·오늘의 탑 활용), `docs/architecture.md`(모듈·상태 흐름·후속 분리 계획), `docs/improvement-plan.md`(이 문서).
- 갱신: `PLAYTEST_RESULTS.md`(재테스트), `final-evidence.md`, `improvement-roadmap.md`(완료 표시), `balance-sim.md`, `learning-loop-contract.md`(v1.1 메모), `README.md`, `data/updates.json`, `CHANGELOG.md`, `docs/UPDATELOG.md`.

### WP12 — 검증·커밋·재배포
- `bash tests/run_all.sh` 전체 통과 → godot-ai MCP로 오류 로그 0·주요 흐름 `game_eval` 확인 → ego-browser로 배포/로컬 빌드에서 1280×720·1024×768·600×900(세로 안내) 확인, 마우스 전용 1층(힌트 버튼·턴 종료 버튼·도감·일시정지 규칙/덱·소담 클릭), 보상 토스트, 새 카드·난이도·오늘의 탑 확인 → 커밋·푸시 → `deploy_pages.sh` 재배포 → 배포 URL 200·해시 일치 확인.

---

## 2. 범위 밖(이번에도 사람이 직접 해야 함)

| 항목 | 사유 |
| --- | --- |
| 실제 학생 3~5명 플레이테스트 | 실제 사람 관찰 필요 (`docs/PLAYTEST_RESULTS.md` §5) |
| 실제 태블릿 터치 하드웨어 점검 | 실기 필요(마우스 에뮬레이션 경로만 검증) |
| 소리·TTS 음성 청취 | 청력 확인 필요(TTS 호출·오류 0만 검증) |
| 고대비 테마 | 이번 범위에서 제외(향후 접근성 반복) |
| `battle.gd` 전면 분리 | 손패 레이아웃(HandView) 일부 분리 + 구조 문서화까지 수행, 나머지는 후속 |

---

## 2.5 후속 선택 과제 구현 (2026-12-17, v1.1.0)

이전 계획에서 범위 밖/후속으로 남겼던 항목을 추가 구현했다.

| WP | 내용 | 변경 파일 | 검증 |
| --- | --- | --- | --- |
| WP13 고대비 테마 | 설정에 `고대비 테마` 추가(저장·기본값 복원). `HighContrastOverlay`가 `BackBufferCopy`+후처리 셰이더로 화면 전체의 명암·채도를 높이고, `CardView`는 고대비 팔레트(흰 카드·검정 글자·굵은 테두리·진한 아이콘/라벨), `BattleHud`는 피드백 외곽선 9px로 강화 | `scripts/high_contrast_overlay.gd`, `shaders/high_contrast.gdshader`, `scripts/user_settings.gd`, `scripts/settings_panel.gd`, `scripts/card_view.gd`, `scripts/battle_hud.gd`, `project.godot` | `test_prefs`, `test_ui_regression`(오버레이 on/off), ego-browser 설정·전투 스크린샷 |
| WP14 `battle.gd` 전면 분리 | `battle.gd`는 규칙·상태·입력·힌트·런 흐름만 담당하는 컨트롤러(1,207줄)로 축소. UI는 `BattleHud`(무대·HUD·버튼·피드백·기록), `BattleHandView`(손패 배치·슬라이드·클릭 큐), `BattleDialogue`(배너·말풍선·타자기·다시 보기·보상 팁), `BattleOverlays`(보상·결과·패배·토스트), `BattlePauseMenu`(일시정지·규칙·덱)로 분리. 신호로만 연결 | `scripts/battle.gd`, `scripts/battle_hud.gd`, `scripts/battle_hand_view.gd`, `scripts/battle_dialogue.gd`, `scripts/battle_overlays.gd`, `scripts/battle_pause_menu.gd`, `tests/test_ui_regression.gd` | `test_ui_regression` 67개(기존 손패·버튼·힌트·오버레이·일시정지 회귀 유지), godot-ai·ego-browser 재생 확인 |
| WP15 보상 카드 첫 획득 안내 | `RunState.choose_reward()`가 처음 얻은 오라·드로우 카드를 `pending_card_tip`에 예약(스냅샷 포함, `take_pending_card_tip()`로 1회 소비). 다음 층 첫 턴에 `BattleDialogue.show_reward_tip()`이 카드별 한 줄 설명(오라 ×2/×3, 드로우 장수·비용)을 표시하고 소담 클릭으로 다시 보기 가능 | `scripts/run_state.gd`, `scripts/battle_dialogue.gd`, `scripts/battle.gd` | `test_improvements`(예약·스냅샷·재도전 복원), `test_ui_regression`(2층 첫 턴 말풍선·문구) |
| WP16 실제 학생 데이터 기반 밸런스 | `BalanceMetrics` 자동 로드가 기기 로컬 익명 집계(런·난이도·층·판정·의도·힌트·2페 첫 시도·보상 제시/선택·카드 사용)를 기록. 설정의 `학습 기록 보기·내보내기` 팝업에서 요약 확인·JSON 내보내기(웹 다운로드). `tools/balance_report.py`가 여러 JSON을 합쳐 의도·카드·2페 지표와 임계값 기반 점검 후보 리포트 생성. **실제 학생 데이터 0건이라 수치 조정은 하지 않음(근거 없이 수치 변경 금지)** | `scripts/balance_metrics.gd`, `scripts/settings_panel.gd`, `scripts/run_state.gd`, `scripts/battle.gd`, `tools/balance_report.py`, `project.godot`, `docs/balance-data-guide.md` | `test_balance_metrics`(26), `test_ui_regression`(통계 기록·파일 생성), `balance_report.py` 샘플 리포트 실행 |

- **테스트:** 12개 스위트 713개 통과(`test_balance_metrics` 26개 신규, `test_prefs` 25개, `test_improvements` 64개, `test_ui_regression` 67개).
- **남은 사람 확인:** 실제 학생 3~5명 테스트로 데이터를 모은 뒤 `balance_report.py`로 점검 후 수치 조정, 실제 태블릿 터치, 소리/TTS 귀 확인.

---

## 3. 검증 체크리스트

- [x] `bash tests/run_all.sh` 전체 통과 (기존 525 + 신규 → 11개 스위트 666개)
- [x] `tests/test_ui_regression.gd`가 이전 치명 버그(턴 1 이후 버튼 비활성)를 잡아낸다
- [x] 게이트 grep: `feel.gd` 밖 플러그인 직접 호출 0건
- [x] godot-ai MCP: 편집기 오류 로그 0, 실행·`game_eval` 확인
- [x] ego-browser: 마우스 전용 1층 클리어(힌트·턴 종료 버튼), 소담 클릭, 일시정지 규칙/덱, 도감 미리보기·통분, 보상 토스트, 난이도·오늘의 탑, 600×900 세로 안내
- [x] 웹 빌드 크기 예산(PCK ≤ 3 MB, gzip ≤ 10.5 MB) 유지 — PCK 1.19 MB, gzip 전체 10.18 MB
- [x] CI 워크플로 추가·통과 확인(2분 27초), 수동 배포 워크플로 성공(58초), 재배포 후 배포 URL HTTP 200·`index.pck` 1.19MB 정상 제공
- [x] `UPDATELOG`·`CHANGELOG`·`updates.json`·README 기록 완료

### 구현 완료 메모 (2026-12-17)

- **WP1~WP12 모두 코드/문서 반영 완료.** 다만 아래 항목은 계획보다 범위를 조정했다.
  - WP7 콘텐츠 확장: 분모 8 가문 3종(`r_eighth` 1/8 비용 0, `r_three_eighths` 3/8 비용 2, `r_five_eighths` 5/8 비용 2)과 `r_twin_runes`(드로우 2, 비용 1)를 추가해 **도감 16종·카드 21항목·보상 16종**이 되었다. 새 키워드(방패 유지)는 넣지 않았다. 무작위 보상 2장 하한 시나리오 B는 풀이 넓어져 4/3 정확 조합률이 38.93%로 내려가 테스트 하한을 35%로 조정했고, 시작 덱 A(모든 의도 55% 이상)와 대표 조합 C(55% 이상)는 유지했다.
  - WP9 CI/CD: GitHub Actions `ci.yml`(headless 11개 스위트)과 수동 `deploy.yml`(Web 템플릿 설치→빌드→gh-pages 게시)을 추가했고 둘 다 실제 실행해 통과를 확인했다. 로컬 배포 스크립트 `tools/deploy_pages.sh`도 유지한다.
  - WP11 문서: `teacher-guide.md`·`architecture.md`를 추가하고 로드맵/증거/플레이테스트/밸런스/학습 계약 문서를 갱신했다.
  - 범위 밖 유지: 고대비 테마, `battle.gd` 전면 분리(문서화와 손패 레이아웃 분리 준비까지), 보상 카드 첫 획득 사용 안내(소담 2층 첫 턴 설명)는 후속 과제로 남겼다.
  - 사람 확인이 필요한 항목(실제 학생 3~5명 테스트, 실제 태블릿 터치, 실제 소리/TTS 음성 청취)은 이번에도 **미실시**로 명시했다.
- **구현 중 추가로 잡은 문제:** 로컬 브라우저 검증에서 ① HUD에 난이도 줄이 늘면서 전투 기록 패널과 겹침 → 기록 패널 y=212로 이동 ② 설정의 게임 안내 문구가 오른쪽 열과 겹침 → 문구 축약 ③ 규칙 요약 마지막 줄이 스크롤 밖으로 잘림 → 패널 높이 확대 ④ 보상 선택 시 큰 플로팅 텍스트가 카드 이름을 덮음 → 토스트만 남기고 `Feel.reward_pick(..., show_pop=false)` ⑤ 세로 화면 안내 카드가 작음 → 카드·글자 확대 ⑥ 서비스 워커 교체 시 첫 로드에서 이전 캐시 자산이 섞일 수 있음 → `controllerchange` 시 1회 새로고침. 모두 수정 후 최종 빌드에서 재확인했다.
