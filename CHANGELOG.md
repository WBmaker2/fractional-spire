# 변경 이력 (CHANGELOG)

## v1.1.0 — 2026-12-17 (후속 선택 과제: 고대비·전투 화면 분리·보상 카드 안내·로컬 밸런스 기록)

### 추가·개선
- **고대비 테마** (`scripts/high_contrast_overlay.gd`, `shaders/high_contrast.gdshader`, `scripts/user_settings.gd`, `scripts/settings_panel.gd`, `scripts/card_view.gd`, `scripts/battle_hud.gd`, `project.godot`): 설정에 `고대비 테마`(저장·기본값 복원), 화면 후처리 셰이더(명암·채도 강화), 카드 고대비 팔레트(흰 카드·검정 글자·굵은 테두리·진한 종류 라벨/아이콘), 피드백 외곽선 9px
- **`battle.gd` 전면 분리** (`scripts/battle.gd` + 신규 `battle_hud.gd`·`battle_hand_view.gd`·`battle_dialogue.gd`·`battle_overlays.gd`·`battle_pause_menu.gd`): 컨트롤러는 규칙·상태·입력·힌트·런 흐름만 담당하고(2,181줄 → 1,207줄), 무대/HUD·손패·대화·오버레이·일시정지는 신호로 연결된 컴포넌트로 분리
- **보상 첫 획득 카드 소담 안내** (`scripts/run_state.gd`, `scripts/battle_dialogue.gd`, `scripts/battle.gd`): 처음 얻은 오라·드로우 카드를 `pending_card_tip`에 예약(층 스냅샷 포함), 다음 층 첫 턴에 카드별 한 줄 설명(×2/×3, 드로우 장수·비용)을 말풍선으로 표시·소담 클릭으로 다시 보기
- **로컬 학습·밸런스 기록** (`scripts/balance_metrics.gd` 자동 로드, `scripts/settings_panel.gd`, `scripts/run_state.gd`, `scripts/battle.gd`, `project.godot`): 기기 로컬 익명 집계(런·난이도·층·판정·의도·힌트·2페 첫 시도·보상 제시/선택·카드 사용), 설정의 `학습 기록 보기 · 내보내기` 팝업(요약·JSON 다운로드), 서버 전송 없음
- **밸런스 리포트 도구** (`tools/balance_report.py`, `docs/balance-data-guide.md`): 여러 기기 JSON을 합쳐 요약·의도별 실패/과잉률·카드 선택률·2페 첫 시도율·임계값 점검 후보 생성. **실제 학생 데이터 0건이라 수치 조정은 보류(미실시)**
- **테스트** (`tests/test_balance_metrics.gd` 신규 26개, `tests/test_ui_regression.gd` 확장 67개, `tests/test_improvements.gd` 확장 64개, `tests/test_prefs.gd` 확장 25개, `tests/run_all.sh` 12개 스위트): 분리된 컴포넌트·고대비 오버레이·보상 카드 팁·로컬 통계·내보내기 검증
- **문서** (`docs/teacher-guide.md`, `docs/balance-data-guide.md`, `docs/architecture.md`, `docs/improvement-plan.md`, `docs/improvement-roadmap.md`, `docs/PLAYTEST_RESULTS.md`, `docs/final-evidence.md`, `docs/balance-sim.md`, `docs/learning-loop-contract.md`, `data/updates.json`, `README.md`), 증거 스크린샷 `docs/screenshots/followup/` 5장

### 검증·배포
- `bash tests/run_all.sh` → 12개 스위트 713개 통과
- godot-ai MCP `project_run`·`game_eval`로 고대비 오버레이 on/off·컴포넌트 5종·일시정지 규칙 확인
- ego-browser 최종 로컬 빌드에서 고대비 테마 설정/전투/보상, 학습 기록 팝업, 리팩터링 후 고정 시드 1층 리플레이 확인
- `tools/balance_report.py` 샘플 JSON 리포트 생성 확인
- 웹 빌드 `index.pck` 1.24 MB(1,266.2 KB), 전체 gzip 10.22 MB(예산 이내)
- GitHub Actions CI 통과(12개 스위트, 2분 36초) · 배포 워크플로 성공(1분 10초)
- 재배포: https://wbmaker2.github.io/fractional-spire/ (Pages `built`, HTTP 200, `index.pck` 1.24 MB = 1,296,544 bytes 정상 제공)
- 실제 학생 3~5명 플레이테스트·실제 학생 데이터 수집·수치 조정·태블릿 터치·소리/TTS 귀 확인은 미실시

## v1.0.0 — 2026-12-17 (개선 로드맵 전면 구현: 손패·힌트·도감·난이도·오늘의 탑·PWA)

### 추가·개선
- **손패 슬라이드·큐 클릭·자동 선택** (`scripts/battle.gd`): 수동 배치 `Hand`, 카드 uid 재사용, 0.16초 슬라이드, 이동 중 클릭 큐 처리(0.175초), 다음 카드 선택 이동, 움직임 줄이기 즉시 이동
- **소담 다시 보기·일시정지 정보** (`battle.gd`, `sodam.gd`): 소담 클릭으로 마지막 설명 재표시, 말풍선 클릭 닫기, 일시정지에 규칙 요약·현재 덱 보기(RichTextLabel)
- **세로 화면 안내** (`scripts/orientation_guard.gd`, `project.godot` 자동 로드): 세로 비율이면 "가로로 돌려 주세요" 오버레이·게임 일시정지, 가로 복귀 시 재개
- **힌트·학습 보조** (`battle_rules.gd`, `battle.gd`, `user_settings.gd`): `max_shield`·`shortfall`·`conversion_line`·`explain_gap`, 막을 수 없는 턴 최대/부족 안내, 최소 초과 흡수 경고, 통분·오답 비교 줄, 단계별 힌트(`hint_progressive`), 통분 과정 보기(`show_steps`), 읽어 주기(`tts_enabled`·`Feel.speak`)
- **도감·보상** (`title.gd`, `battle.gd`): 도감 8열 16종·잠금 안내·보유 카드 미리보기·분수 합 통분 상세, 보상 선택 "덱에 추가!" 토스트 0.85초, `Feel.reward_pick` 팝 제거 옵션
- **카드 가독성** (`card_view.gd`): 설명 최소 12px·글자 크기 배율·축약 문구·종류 아이콘, `InputEventScreenTouch` 지원
- **난이도·오늘의 탑·전이** (`run_state.gd`, `save_game.gd`, `title.gd`, `battle.gd`): 수련/표준/도전(하트 6/5/4, 도전 힌트 2회·자동 힌트 끔), 날짜 시드 오늘의 탑·날짜별 최고 기록, 보스 2페 첫 시도 정확 방어 기록·결과 표시, 세이브 v2(v1 자동 이전·`mode_clears`·`daily_best`·2페 누적 통계)
- **콘텐츠 v1.1** (`data/cards.json`): `r_eighth`(1/8 비용 0)·`r_three_eighths`(3/8 비용 2)·`r_five_eighths`(5/8 비용 2)·`r_twin_runes`(드로우 2 비용 1) → 도감 16종·카드 21항목·보상 16종
- **설정 화면** (`settings_panel.gd`): 3열 레이아웃 정리, 힌트 방식·통분 과정 보기·읽어 주기 옵션, 기본값 초기화 확장
- **성능** (`enemy_view.gd`, `battle_backdrop.gd`, `magic_circle.gd`, `sodam.gd`, `card_view.gd`, `title.gd`): 움직임 줄이기에서 매 프레임 `queue_redraw` 중지
- **PWA** (`tools/build_web.py`): `manifest.webmanifest`·`sw.js` 생성, 오프라인 캐시·홈 화면 설치·워커 교체 시 1회 새로고침, `GODOT_BIN`/`UVX_BIN`·`pyftsubset` 대체 지원
- **테스트·자동화**: `tests/test_improvements.gd`(57), `tests/test_ui_regression.gd`(54), `tests/run_all.sh` 11개 스위트·`GODOT_BIN` 지원, `tools/qa_smoke.sh`, `.github/workflows/ci.yml`·`deploy.yml`
- **문서**: `docs/teacher-guide.md`·`docs/architecture.md` 신규, `improvement-plan.md`·`improvement-roadmap.md`·`balance-sim.md`·`learning-loop-contract.md`·`PLAYTEST_RESULTS.md`·`final-evidence.md`·`README.md`·`data/updates.json` 갱신, 증거 스크린샷 `docs/screenshots/improvements/` 14장

### 수정 (검증 중 발견)
- HUD 난이도 줄 추가로 전투 기록 패널과 겹침 → 기록 패널 y=212
- 설정 게임 안내 문구가 오른쪽 열과 겹침 → 문구 축약 / 규칙 요약 잘림 → 정보 카드 높이 확대
- 보상 선택 시 큰 플로팅 텍스트가 카드 이름을 덮음 → 토스트만 표시
- 세로 안내 카드가 작음 → 카드·글자 확대
- 서비스 워커 교체 직후 첫 로드 캐시 혼합 가능성 → `controllerchange` 1회 새로고침

### 검증·배포
- `bash tests/run_all.sh` → 11개 스위트 666개 통과
- godot-ai MCP `project_run`·`game_eval`·로그 확인, ego-browser 최종 빌드 검증(도감·난이도·힌트·손패·일시정지·소담·보상 토스트·세로 안내·오프라인 PWA)
- 웹 빌드 `index.pck` 1.22 MB, 전체 gzip 10.18 MB(예산 이내)
- 재배포: https://wbmaker2.github.io/fractional-spire/ (Pages `built`, `index.pck` 1.19MB 정상 제공)
- GitHub Actions CI 통과(Linux, Godot 4.8, 11개 스위트, 2분 27초)와 수동 배포 워크플로 성공(58초), 각각 YAML 따옴표·Web 템플릿 설치 오류 수정 후 초록불
- 실제 학생 3~5명 플레이테스트·실제 태블릿 터치·소리/TTS 귀 확인은 미실시

## v0.9.1 — 2026-12-17 (개선·발전 방향 문서)

### 추가
- `docs/improvement-roadmap.md`: 현재 기준선, 개선 원칙, 미수정 개선 후보 5건의 구체 해결안, 0~3순위 로드맵(실제 학생 테스트·UI 회귀 테스트·세로 회전 안내·단계별 힌트·통분 과정 보기·난이도 모드·전이 측정·오늘의 탑·카드 확장·구조 분리·CI/CD·접근성), 제품 발전 방향, 성공 지표, 하지 않을 것, 1주 스프린트 계획
- `README.md` 문서 지도에 `PLAYTEST_RESULTS.md`·`improvement-roadmap.md` 연결

### 비고
- 게임 코드·웹 빌드·배포(`gh-pages`)는 변경 없음

## v0.9.0 — 2026-12-17 (초등학생 입장 실사용자 테스트 반영)

### 수정 (AI 초등 5학년 페르소나 실사용자 테스트에서 발견)
- `scripts/battle.gd`: 턴 종료 처리에서 `_ending_turn = false`를 `_refresh_all()`보다 먼저 설정 → **1턴 이후 마우스로 "턴 종료·힌트·다시 도전" 버튼이 눌리지 않던 치명적 버그 수정**
- `scripts/battle.gd`·`scripts/feel.gd`: 승리·패배 확정 뒤 0.62초(움직임 줄이기 0.15초) 연출 후 `Feel.clear_pops()`(GodotxLabelUp 비우기)로 플로팅 텍스트를 정리하고 보상/결과/패배 오버레이 표시 → 문구·카드 겹침 제거, 연출 중 입력 무시
- `scripts/battle.gd`: 수호 카드 사용 시 중앙 피드백을 이전 힌트 대신 "방패 N"으로 즉시 갱신
- `scripts/battle.gd`: 피드백 글자 23→25px + 어두운 외곽선 6px로 가독성 개선

### 추가
- `docs/PLAYTEST_RESULTS.md`: AI 초등 5학년 페르소나 테스트 방법·과제별 관찰·수정 내역·개선 후보·6가지 테스트 상태(실제 학생 테스트는 미실시로 명시)
- `docs/screenshots/playtest-ai/`: 페르소나 테스트 증거 스크린샷 11장(수정 전후 비교 포함)
- `docs/screenshots/reward*`·`result*` 최신 빌드 스크린샷으로 갱신

### 검증·배포
- `bash tests/run_all.sh` → 9개 스위트 525개 통과
- 수정 빌드 재배포 후 배포 URL에서 마우스만으로 1층 2턴(힌트 버튼→카드→턴 종료 버튼)·2층 1턴 진행, 패배 요약→"이 층 다시 도전" 1.4초 복귀, 고정 시드 전체 런(★★☆) 재확인
- 실제 학생(3~5명) 플레이테스트는 미실시

## v0.8.1 — 2026-12-17 (GitHub 저장소·Pages 배포)

### 배포
- GitHub 공개 저장소: https://github.com/WBmaker2/fractional-spire (`main`: 소스, `gh-pages`: 웹 빌드)
- GitHub Pages: **https://wbmaker2.github.io/fractional-spire/** — HTTP 200, `index.pck` 1.14 MB·`index.wasm`·`index.js` 정상 제공, `index.html` `lang="ko"`
- `tools/deploy_pages.sh` 실행으로 `gh-pages` 브랜치 배포 완료, Pages 빌드 상태 `built` 확인
- ego-browser로 배포 URL에서 타이틀 → 시작 → 1층 완벽 방어(`1`, `E`) 동작 확인

## v0.8.0 — 2026-12-17 (Phase 6: 웹 빌드·QA·증거)

### 추가
- `export_presets.cfg`: Web 프리셋(스레드 없음, `export_path="build/web/index.html"`)
- `tools/build_web.py`: 클린 런타임 복사, Dialogue Manager 에디터 부분 정리, Noto Sans KR 서브셋, Web 내보내기, `lang="ko"`·`.nojekyll`·라이선스, 크기 리포트
- `tests/replay_record.gd`: 기본 시드 전체 런의 키 입력 순서 기록(QA 리플레이용)
- `docs/final-evidence.md`, `docs/PLAYTEST_RESULTS.md`(사람 플레이테스트 미실시 명시), `docs/screenshots/` 12장(타이틀·1층 배너·1층·완벽 방어·보상·2층 배너·골렘·2층 보상·보스·각성·결과·태블릿)

### 수정 (QA에서 발견)
- `scripts/battle.gd`: `Camera2D`를 항상 뷰포트 중심에 두고 창 크기 변경 시 재중심화 → 4:3·세로 긴 창에서 화면 밀림/손패 잘림 해결. 오버레이 라벨 중복 `add_child` 제거
- `scripts/enemy_view.gd`: 골렘·탑지기 몸통 변환을 행렬 합성으로 수정(왼쪽 위에 그려지던 문제)
- `scripts/title.gd`: Enter 시작 시 입력 소비를 씬 전환보다 먼저 처리

### 검증
- 웹 빌드 크기: `index.pck` 1,166.7 KB(1.14 MB), 전체 gzip 10.13 MB (목표 달성)
- ego-browser(로컬 서버)에서 처음 → 3개 층 → 보스 클리어(★★☆) 실제 키보드·마우스 재생, 1280×720·1024×768·948×884 확인
- `bash tests/run_all.sh` → 9개 스위트 525개 통과
- 사람 플레이테스트는 미실시(다음 단계)

## v0.7.0 — 2026-12-17 (Phase 5: 프레임·접근성·대화)

### 추가
- 애드온: `settings_menu` (SettingsManager), `dialogue_manager` v4.2.0, `art/icons/`(@icons SVG 13종)
- `scripts/settings_panel.gd`, `scenes/settings.tscn`: 설정 오버레이(볼륨·음소거·움직임 줄이기·글자 크기·전체 화면·VSync·기본값)
- `scripts/credits_panel.gd`, `scenes/credits.tscn`: 크레딧·업데이트 내역 탭 오버레이
- `dialogues/spire.dialogue`: 층 시작 3종·첫 과잉 방어·보스 각성·승리·패배 대사(소담)
- `tests/test_dialogue.gd`(24개), `tests/test_prefs.gd`(17개)
- `CREDITS.md`: 사용 에셋·라이선스(CC BY 4.0 문구 포함)·AI 고지·직접 만든 요소

### 변경
- `scripts/battle.gd`: 일시정지 오버레이(Esc — 계속하기·이 층 다시 도전·설정·타이틀로), ←→/A·D 카드 선택 + Enter 사용, HUD 조작 안내, Dialogue Manager 대사 + 타자기 블립(층 배너·각성 배너·첫 과잉 방어 말풍선·승리/패배 오버레이), 설정 패널 연결
- `scripts/title.gd`: 설정·크레딧·업데이트 내역 버튼 활성화(설정/크레딧 오버레이, 업데이트는 크레딧 패널 탭), @icons 아이콘 적용
- `scripts/run_state.gd`: `first_over_seen`(런당 첫 과잉 방어 설명 1회)
- `scripts/feel.gd`: `blip()` 타자기 블립 소리
- `project.godot`: 자동 로드 `SettingsManager`·`DialogueManager` 추가, 플러그인 `settings_menu`·`dialogue_manager` On, `[settings_menu]` 오디오 버스 설정

### 검증
- `bash tests/run_all.sh` → 9개 스위트 525개 통과
- godot-ai MCP: 설정 토글·저장, 크레딧·업데이트 탭, 대화 타자기, 일시정지→설정→닫기, 키보드만으로 1층 클리어, 마우스 카드·보상 선택, 첫 과잉 방어 말풍선, 움직임 줄이기 정상 동작

## v0.6.0 — 2026-12-17 (Phase 4: 손맛·프레젠테이션)

### 추가
- 애드온: `saltmire_spark`, `godotx_label_up`, `saltmire_juice`, `pulselite_ui` (+ `shaders/universal_transition.gdshader`, `sounds/spire_theme.mp3`, `sounds/dialogue_blip.ogg`)
- `scripts/feel.gd` (`Feel` 자동 로드): Spark·LabelUp·Juice·PulseLiteAPI 래퍼 — 카드 사용·완벽/과잉/실패 방어·보스 각성·보상·승리·패배 연출
- `scripts/audio.gd` (`Audio` 자동 로드): 효과음 재생 풀 + 배경 음악(첫 입력에 시작)
- `scripts/scene_transition.gd` (`Transition` 자동 로드): 셰이더 와이프 씬 전환(움직임 줄이기 시 짧은 페이드)
- `scripts/battle_backdrop.gd` (`BattleBackdrop`): 별·달·아치 창·먼 탑·수정·룬 무대 배경(층·각성에 따른 색 변화)
- `scripts/magic_circle.gd` (`MagicCircle`): 방패 마법진(방패가 쌓일수록 밝아지고 판정 때 번쩍임)
- `scripts/sodam.gd` (`Sodam`): 견습 마법사 소담 코드 벡터(idle·think·cast·cheer·worry)
- `sounds/`: 합성 효과음 7종(`card_draw`, `shield_cast`, `perfect`, `over`, `fail`, `awaken`, `hit`)

### 변경
- `scripts/card_view.gd`: 내부 장식선·값 색 룬 마름모·호버 스케일 들림·힌트/선택 금빛 펄스·그림자 개선
- `scripts/enemy_view.gd`: 적 3종 코드 벡터(슬라임·골렘·탑지기), 궤도 수정·균형 파편·피격 흔들림·격파 무너짐·각성 연출
- `scripts/battle.gd`: 카메라 셰이크, 배경·마법진·소담 배치, 카드가 마법진으로 날아가는 연출, `Feel.*` 연출 호출, 보상/결과/패배 오버레이 버튼 `Feel.wire_buttons`·별 팝·테마 색 테두리
- `scripts/title.gd`: 타이틀에 소담 배치, `Feel` 버튼 사운드·`Transition` 전환
- `project.godot`: 자동 로드 `Spark`·`GodotxLabelUp`·`Juice`·`PulseLiteUI`·`Audio`·`Feel`·`Transition` 등록, 플러그인 4종 On

### 검증
- 게이트 grep: `Spark.`·`GodotxLabelUp.`·`Juice.`·`PulseLiteUI.` 직접 호출은 `scripts/feel.gd` 안에만 있음(밖 0건)
- `bash tests/run_all.sh` → 7개 스위트 484개 통과
- godot-ai MCP: 타이틀(소담·탑·달), 전투(아치 창·수정·마법진·적 코드 벡터·소담), 카드 사용/완벽 방어 플로팅 텍스트·파티클, 보상 오버레이 희귀도 배지, 골렘(2층), 각성 탑지기(3층) 화면 확인

## v0.5.0 — 2026-12-17 (Phase 3: 학습 콘텐츠·런 흐름)

### 추가
- `scripts/run_state.gd` (`RunState` 자동 로드): 덱·하트·층·층 시작 스냅샷·시드·보상 3장 생성·재도전 복원·최종 기록 요약
- `scripts/save_game.gd` (`SaveGame` 자동 로드): `user://fractional_spire_save.json` 기록·도감 저장/복원, 손상 JSON 복구
- `scripts/title.gd`, `scenes/title.tscn`: 밤하늘·균형의 탑 코드 드로잉 타이틀, "탑에 오르기"(펄스), 분수 도감 모달(카드 12종·발견한 분수 합), 업데이트 내역 모달(`data/updates.json`), 최고 기록
- `scripts/user_settings.gd` (`SettingsData`), `scripts/pulse_ring.gd`, `scripts/ui_kit.gd` (`UiKit`) — 선행 프로젝트 패턴 재사용
- `data/updates.json`
- `tests/test_save_game.gd`(46개), `tests/test_run_flow.gd`(74개), `tests/sim_run.gd`(전체 런 시뮬레이터)
- `docs/phase3-gate.md`: 우회 검사 실측·MCP 실제 입력 검증·게이트 체크

### 변경
- `scenes/battle.tscn`/`scripts/battle.gd`: 3개 층 연속 런, 층 배너, 보스 각성 배너, 보상 3장 선택 오버레이, 패배 요약·"이 층 다시 도전"/"처음부터", 보스 결과(별 1~3·"한 판 더"/"타이틀로"), 10초 idle·H·버튼 힌트(카드 금색 테두리), 연속 2회 방어 실패 자동 힌트, 분수 합 도감 즉시 등록
- `scripts/card_view.gd`: 희귀도 배지를 오른쪽 위로 옮겨 설명 문구와 겹치지 않게 함
- `scripts/card_db.gd`: 도감 카드 순서를 수호(작은 값 → 큰 값) → 드로우 → 오라로 정렬
- `project.godot`: 자동 로드 `SettingsData`·`SaveGame`·`RunState` 등록, 메인 씬 `res://scenes/title.tscn`

### 검증
- `bash tests/run_all.sh` → 7개 스위트 484개 통과
- 우회(큰 방패만, 300런): 승리 0 · 패배 300, 정상 정확 조합 정책(100런): 99승 1패
- godot-ai MCP 실제 입력: 타이틀→1층 클리어→보상→2층 재도전·패배 요약→보스 각성·흡수→★★★ 결과→한 판 더→타이틀→도감→10초 자동 힌트

## v0.4.0 — 2026-12-17 (Phase 2: 전투 규칙 + 그레이박스)

### 추가
- `scripts/battle_rules.gd` (`BattleRules`): `resolve_defense`, `apply_card`, `next_intent`, `stars_for`, `build_formula`, `build_sum_key`, `draw_reward_cards`, `find_exact_subsets`, `combo_energy`
- `scripts/battle.gd`, `scripts/card_view.gd` (`CardView`), `scripts/enemy_view.gd` (`EnemyView`), `scenes/battle.tscn`: 그레이박스 전투 화면(손패·마력·방패 합계·의도 말풍선·균형 아이콘·수정 심장·전투 기록·턴 종료·힌트·다시 시작·승패 오버레이)
- `tests/test_battle_rules.gd`(95개), `tests/test_hint_solver.gd`(76개), `tests/test_balance_sim.gd`(29개), `tests/run_all.sh`
- `docs/balance-sim.md`: 밸런스 시뮬레이션 방법·5장/6장 결과 표·대표 보상 조합 결과

### 변경 (밸런스 조정)
- 턴 시작 드로우 **5장 → 6장** (`data/tower.json` `draw_per_turn`, 1층 고정 첫 손패 6장 `s_half, s_half, s_quarter, s_third, s_sixth, s_focus`). 손패 최대 10장·마력 3·시작 덱·카드 값·비용·적 의도는 유지
- 관련 설계 문서(learning-loop-contract, level-plan, technical-design, design-brief, README, implementation-plan)의 손패 수치를 6장으로 갱신

### 검증
- `bash tests/run_all.sh` → 5개 스위트 364개 통과, 종료 코드 0
- godot-ai MCP로 실행한 그레이박스에서 실제 키 입력으로 1층 클리어(완벽 방어 2회, 턴 2, 하트 5), 과잉 방어 흡수 합산, 방어 실패 5회 패배, `R` 재시작 확인

## v0.3.0 — 2026-12-17 (Phase 1: Deckbuilder Kit 해부 + 콘텐츠 데이터)

### 추가
- `docs/deckbuilder-anatomy.md`: Deckbuilder Kit·Inventory Kit 구조, 전역 클래스, 카드/효과/적 의도/턴 흐름/보상 위치, 정수 고정 지점과 개조 지점(줄 번호), 경로 B 결정 이유
- `data/cards.json`: 카드 17항목(도감 12종 = 시작 5종 + 신규 7종, 보상 풀 12종), 시작 덱 10장, 층별 희귀도 가중치(1층 62/30/8, 2층 45/40/15)
- `data/enemies.json`: 분수 슬라임·결정 골렘·균열의 탑지기(1페/각성 2페) 의도 사이클
- `data/tower.json`: 3개 층, 1층 고정 첫 손패, 기본 시드·하트·마력·드로우·손패 한도·치유·힌트 시간·별 기준
- `scripts/card_db.gd` (`CardDB`), `scripts/enemy_db.gd` (`EnemyDB`), `scripts/tower_db.gd` (`TowerDB`): JSON 로더와 검증(잘못된 kind·0 이하 분모·음수 비용 등은 경고 후 건너뜀, 선택 필드는 기본값 보완)
- `tests/test_content_db.gd`: 실제 데이터·검증·누락 파일 테스트 110개
- `addons/deckbuilder_kit/`, `addons/inventory_kit/`: 해부·참고용으로 설치(게임 코드·웹 빌드에는 미사용)

### 결정
- 채택 경로 **B**: 자체 전투 UI + 자체 규칙 레이어. 키트는 정수 HP·방어·피해 흡수 모델과 Inventory Kit 의존 UI라 분수 판정·흡수·균형/하트 규칙에 맞지 않음. 시드 고정 RNG·가중 보상·데이터 주도 설계 아이디어만 채택

### 검증
- 키트 원본 테스트: 45 passed, 0 failed (9112 ms)
- `tests/test_content_db.gd`: `passed=110 failed=0`, 종료 코드 0

## v0.2.0 — 2026-12-17 (Phase 0: 프로젝트 초기화 + 분수 연산 라이브러리)

### 추가
- Godot 4.8 Compatibility 프로젝트 설정(`project.godot`): 이름 "분수 마법 카드 배틀", 1280×720, stretch `canvas_items` + `expand`, 기본 글꼴 Noto Sans KR, 자리표시자 `scenes/main.tscn`
- `scripts/frac.gd` (`class_name Frac`): `gcd`, `simplify`, `eq`, `cmp`, `add`, `sub`, `mul`, `to_mixed_parts`, `to_text`(대분수·가분수 병기), `improper_text`, `key`와 Dictionary 편의 함수
- `tests/test_frac_ops.gd`: 분수 연산 headless 테스트 53개
- `.gitignore`, `data/` 폴더, README 실행·테스트 방법, godot-ai MCP 편집기 연결

### 검증
- `Godot --headless --path . -s res://tests/test_frac_ops.gd` → `passed=53 failed=0`, 종료 코드 0
- 일부러 틀린 테스트 1개로 `failed=1`·종료 코드 1 확인 후 되돌림

## v0.1.0 — 2026-12-17 (설계 단계, 구현 전)

### 추가
- 프로젝트 설계 문서: `docs/intake.md`, `docs/design-brief.md`, `docs/learning-loop-contract.md`, `docs/level-plan.md`, `docs/technical-design.md`, `docs/asset-guide.md`, `docs/playtest-script.md`
- 단계별 구현 계획·수업 교재: `docs/implementation-plan.md` (Phase 0~6, Step별 할 일·확인·게이트, 새 세션 시작 프롬프트)
- 프로젝트 안내 `README.md`, 업데이트 내역 `docs/UPDATELOG.md`

### 결정
- 게임: **분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)** — 덱빌딩 로그라이크 교육용 웹 게임 (Godot 4.8 / GDScript / GL Compatibility / 한국어)
- 위치: `/Volumes/ External Drive 256G/Dev2/opencode/fractional-spire/` (두 번째 구현 추천 앱)
- 기반 에셋: **Deckbuilder Kit**(+Inventory Kit) · **Card Paths**(선택) · 선행 프로젝트(분수 젬 마스터)에서 재사용하는 필·UI 에셋 · **Dialogue Manager** 등 — `docs/asset-guide.md` 참고
- 학습 규칙: 적 공격 분수와 **정확히 같은 합**의 방패만 완벽 방어(균형 −1). 과잉 방어의 초과분은 적이 흡수해 다음 공격에 합산, 부족하면 하트 −1
- 캠페인: 3개 층(분수 슬라임 Teach → 결정 골렘 Test/Twist → 보스 탑지기 각성 2페이즈 Transfer), 한 판 5~8분
