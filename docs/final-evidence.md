# 최종 증거 정리 — 분수 마법 카드 배틀: 균형의 탑 (Phase 6)

> 정리일: 2026-12-17 · 대상 빌드: `build/web/` (Godot 4.8 stable, WebGL2 / 스레드 없음) — **개선 로드맵(v1.0.0) + 후속 선택 과제(v1.1.0) 반영**
> 스크린샷: [`docs/screenshots/`](screenshots/) · 개선 증거: [`docs/screenshots/improvements/`](screenshots/improvements/) · 후속 과제 증거: [`docs/screenshots/followup/`](screenshots/followup/) · 플레이테스트 상태: [PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md) (사람 플레이테스트는 **미실시**)
> 밸런스 데이터: [balance-data-guide.md](balance-data-guide.md) (로컬 익명 통계 수집·리포트 도구 구현, 실제 학생 데이터 0건으로 수치 조정은 보류)
> 구조: [architecture.md](architecture.md) · 교사 안내: [teacher-guide.md](teacher-guide.md) · 구현 계획/검증: [improvement-plan.md](improvement-plan.md)

---

## 1. 빌드 명령과 결과

```bash
# 웹 빌드 (클린 복사 → Dialogue Manager 에디터 부분 정리 → Noto Sans KR 서브셋 → Web 내보내기 → 크기 리포트)
python3 tools/build_web.py
```

- 빌드 스크립트: `tools/build_web.py` (선행 프로젝트 `fraction-gems` 패턴 재사용, `export_presets.cfg` Web 프리셋 `variant/thread_support=false`, `html/canvas_resize_policy=2`).
- 런타임 제외: `addons/godot_ai`(개발 도구), `addons/deckbuilder_kit`·`addons/inventory_kit`(참고 구현), `tests/`, `docs/`, `tools/`, `build/`, md 문서. Dialogue Manager의 에디터 전용 폴더(`views`·`components`·`nodes`·`assets`·`example_balloon`)는 복사본에서 제거하고 런타임 코어(+`compiler`, `utilities`, `l10n`)만 포함.
- `project.godot` 복사본에서 `[editor_plugins]`와 `_mcp_game_helper` 제거, `index.html`의 `lang="ko"` 확인, `.nojekyll`·`NotoSansKR-OFL.txt` 포함.
- **PWA:** `manifest.webmanifest`, `sw.js`(PCK 해시 기반 캐시 이름, navigation network-first·자산 cache-first, 오프라인 fallback) 생성, `index.html`에 manifest 링크·서비스 워커 등록(기존 워커 교체 시 1회 새로고침).

| 파일 | 크기 | gzip |
| --- | ---: | ---: |
| `index.pck` | **1,266.2 KB (1.24 MB)** — 목표 3 MB 이하 ✓ (v1.1.0 최종 빌드, GitHub Actions 배포 워크플로로 게시) | 1.08 MB |
| `index.wasm` | 31,262.1 KB | 9.08 MB |
| `index.js` | 276.2 KB | 0.07 MB |
| `index.html`·PWA(`sw.js`·manifest) 외 아이콘·워클릿·라이선스 | ~73 KB | — |
| **전체** | **32.10 MB** | **10.22 MB** — 목표 10.5 MB 이하 ✓ |

- 빌드 로그에서 스크립트 파싱 오류 0건 (Dialogue Manager `test_scene.tscn`의 UID 경고만 있고 빌드·실행에 영향 없음).
- 글꼴 서브셋: `build/glyphs.txt` 기준 게임에 쓰인 한글·기호만 포함(Noto Sans KR 9.9 MB → 서브셋).

## 2. 브라우저 실행 QA (ego-browser, 로컬 서버)

```bash
cd build/web && python3 -m http.server 8765 --bind 127.0.0.1
# ego-browser로 http://127.0.0.1:8765/ 열기 (Chrome/Chromium 헤드리스 대신 ego lite 사용)
```

### 2.1 전체 런(처음 → 보스 클리어) 실제 키보드·마우스 입력 재생

시드 고정(`default_seed = 20261217`)이라 같은 키 순서가 같은 결과를 낸다. `tests/replay_record.gd`로 기본 시드의 정확 조합 플레이 키 순서를 뽑아 웹 빌드에서 실제 키보드·마우스로 재생했다.

| 층 | 키 입력 순서 | 결과 |
| --- | --- | --- |
| 1층 분수 슬라임 | `1`, `e`, `4`, `1`, `e` → 보상 0번(온전한 수호진) 클릭 | `완벽 방어! 1/2 = 1/2`, `완벽 방어! 1/2 + 1/4 = 3/4` → 보상 3장(온전한 수호진·6분원 수호진·1과 1/4 수호진) |
| 2층 결정 골렘 | `6`, `5`, `e`, `1`, `3`, `e`, `1`, `2`, `1`, `1`, `e` → 보상 2번(온전한 수호진) 클릭 | 3턴 모두 완벽 방어 → 보상 3장(5/6 수호진·1과 1/4 수호진·온전한 수호진) |
| 3층 균열의 탑지기 | `5`, `e`, `4`, `4`, `e`, `1`, `3`, `1`, `e`, `e`, `3`, `4`, `e` | 1=1, 5/6 → **각성** → 1과 1/4, 1과 1/3 → **승리** |

- 최종 결과 화면: **★★☆**, 남은 수정 심장 4/5, 완벽 방어 9회 · 과잉 방어 0회 · 방어 실패 1회, 클리어 턴 10 · 힌트 0회, 소담 대사, "새 최고 기록!", "한 판 더 (R)" 펄스, "타이틀로" — 시뮬레이션(`replay_record.gd`: victory, hearts 4, perfect 9, over 0, under 1, turns 10)과 일치.
- 스크린샷: `title_1280x720.png`, `floor1_banner_1280x720.png`, `floor1_slime_1280x720.png`, `perfect_defense_1280x720.png`, `reward_1280x720.png`, `floor2_banner_1280x720.png`, `floor2_golem_1280x720.png`, `reward_floor2_1280x720.png`, `floor3_boss_1280x720.png`, `boss_awaken_1280x720.png`, `result_1280x720.png`.
- **v1.0.0 추가 검증(로컬 최종 빌드, ego-browser):** 타이틀 난이도 순환·오늘의 탑 토글, 도감 16칸·잠금 안내·카드 미리보기·분수 합 통분 상세, 설정 새 옵션 3종, 도전 모드 시작(하트 4/5·힌트 2/2)·힌트 버튼(2/2→1/2)·통분 줄, 마우스 카드 클릭·손패 슬라이드·자동 선택, 과잉 방어 비교 줄·첫 과잉 말풍선·소담 클릭 재표시·말풍선 닫기, 일시정지 규칙 요약(스크롤 없이 5개)·현재 덱 보기, 고정 시드 1층 리플레이 → 보상 오버레이(새 1/8 카드 포함) → "덱에 추가!" 토스트 → 2층, 600×900 세로 회전 안내·복귀, 서비스 워커 캐시 후 **오프라인 새로고침으로 타이틀 실행** 확인. 증거: `docs/screenshots/improvements/` 14장. godot-ai MCP `project_run`·`game_eval`로 타이틀·전투 실행과 난이도/도감/미리보기/합 상세/일시정지/토스트 평가도 확인했다.
- **v1.1.0 후속 과제 검증:** 설정의 **고대비 테마** 켜기/끄기와 고대비 전투·보상 화면(`docs/screenshots/followup/`), 설정의 **학습 기록 보기·내보내기** 팝업, 분리된 전투 컴포넌트(`hud`·`hand_view`·`dialogue`·`overlays`·`pause_menu`)로 고정 시드 1층 리플레이→보상 오버레이 재확인, godot-ai MCP `game_eval`로 고대비 오버레이 on/off·컴포넌트 5종·일시정지 규칙 확인. `tools/balance_report.py`는 샘플 JSON으로 의도·카드·2페 지표·점검 후보 리포트 생성을 확인했다. 실제 학생 데이터는 0건이므로 수치 조정은 하지 않았다.

### 2.2 화면 크기·비율 대응

| 창 크기 | 확인 내용 | 스크린샷 |
| --- | --- | --- |
| 1280×720 | 설계 기준 해상도. 전체 UI 정상 | `*_1280x720.png` |
| 1024×768 (태블릿 가로 4:3) | 제목·전투 화면 모두 정상 표시(세로 여유 공간은 배경·하단 손패가 채움) | `tablet_1024x768_title.png`, `tablet_1024x768_battle.png` |
| 948×884 (세로가 긴 창) | 전투 손패·버튼 잘림 없이 표시(세로 확장) | QA 중 확인(문서 미수록) |

- 자동 힌트(10초 idle) 동작: 1280×720 QA 중 10초 대기 후 `힌트: 1/2 + 1/4 = 3/4` 문구와 해당 카드 금색 펄스가 표시됨(`fs_web_1280.png` 확인).
- 보상 카드 마우스 클릭 → 전환 → 다음 층 진입 확인(1층→2층, 2층→3층).

### 2.3 QA 중 발견·수정한 버그

| 증상 | 원인 | 수정 |
| --- | --- | --- |
| 4:3·세로 긴 웹 창에서 전투 화면이 아래로 밀리고 손패·버튼이 화면 밖으로 잘림 | `Camera2D`를 (640, 360)에 고정 → 논리 뷰포트가 1280×720보다 커지면(expand) 카메라가 화면을 아래로 이동시킴 | `scripts/battle.gd`: 카메라를 항상 `get_viewport_rect().size * 0.5`에 두고 `viewport.size_changed` 때마다 재중심화 |
| 골렘·탑지기가 화면 왼쪽 위(EnemyView 원점)에 그려지고 상단이 잘림 | `_draw_golem`/`_draw_warden` 안의 `draw_set_transform`이 호출부의 몸통 변환을 덮어씀 | `scripts/enemy_view.gd`: `draw_set_transform_matrix(parent_xf * local_xf)`로 부모 변환 합성 |
| 보상/결과/패배 오버레이에서 `Can't add child ... already has a parent` 오류 로그 | `_overlay_make_label()`이 이미 추가한 라벨을 호출부에서 다시 `add_child` | `scripts/battle.gd`: 중복 `add_child` 제거 |
| 타이틀에서 Enter 시작 시 `set_input_as_handled on null` 오류 | 씬 전환으로 노드가 트리에서 빠진 뒤 `get_viewport()` 호출 | 입력 소비를 씬 전환/액션 호출보다 먼저 표시 |
| 크레딧 화면에 선행 프로젝트 문구가 표시됨 | 파일 복사가 새로 쓴 내용을 덮어씀 | `scripts/credits_panel.gd`를 이 프로젝트 문구로 다시 작성 |
| 웹 빌드에서 Dialogue Manager 자동 로드 실패 | 빌드 복사본에서 `compiler/`를 제거해 `DMCompiler`·`DMResolvedLineData` 타입 누락 | `tools/build_web.py`: `compiler/`는 유지하고 에디터 전용 폴더만 정리 |
| **1턴 이후 마우스로 "턴 종료·힌트·다시 도전" 버튼이 눌리지 않음**(AI 초등 페르소나 테스트에서 발견) | `request_end_turn()`이 `_ending_turn = false`로 되돌리기 전에 `_refresh_all()`을 호출해 버튼이 비활성으로 남음 | `scripts/battle.gd`: `_ending_turn = false`를 `_refresh_all()`보다 먼저 설정, 재배포 후 마우스 전용 플레이 확인 |
| 승리 직후 "완벽 방어!" 플로팅 글자가 보상 오버레이 문구·카드와 겹침 | 오버레이가 같은 프레임에 열리고 LabelUp 레이어가 위에 표시 | 승리·패배 확정 뒤 0.62초 연출 후 `Feel.clear_pops()`하고 오버레이 표시, 연출 중 입력 무시 |
| 카드 사용 후 이전 "힌트: …" 문구가 남음 / 힌트·판정 문구가 가늘어 읽기 어려움 | 피드백 갱신 누락, 23px 외곽선 없음 | 수호 카드 사용 시 "방패 N"으로 갱신, 25px + 어두운 외곽선 6px, 2~3줄 보조 줄에 맞춰 글자 크기·영역 조정 |
| v1.0.0 로컬 검증에서 전투 기록 패널이 HUD와 겹침 | HUD에 난이도 줄이 추가되며 높이가 늘어남 | `LogPanel`을 y=212로 이동 |
| 설정의 게임 안내 문구가 오른쪽 열과 겹침 / 규칙 요약 마지막 줄이 잘림 | 고정 폭 라벨 오버플로, 정보 카드 높이 부족 | 안내 문구 축약, 정보 카드 높이 580·스크롤 420으로 확대 |
| 보상 선택 시 큰 플로팅 텍스트가 카드 이름을 덮음 | `Feel.reward_pick()` 기본 플로팅 팝 | `show_pop=false` 옵션 추가, 하단 "덱에 추가!" 토스트만 표시 |
| 서비스 워커 교체 직후 첫 로드에서 이전 캐시 자산이 섞일 수 있음 | 새 워커 활성화 전까지 이전 워커가 cache-first로 응답 | 기존 컨트롤러가 있을 때 `controllerchange`에서 1회 새로고침 |
| v1.1.0 고대비 전투에서 카드 상단 종류 라벨이 흰 카드 위에서 흐림 | 고대비 팔레트에서 종류 라벨 색 대비 부족 | `card_view.gd`: 고대비일 때 종류 라벨을 진하게(`accent.darkened(0.34)`) |

## 3. 자동 테스트 결과

```bash
bash tests/run_all.sh
```

| 스위트 | 검사 수 | 결과 |
| --- | ---: | --- |
| `test_frac_ops` | 53 | 통과 |
| `test_content_db` | 115 | 통과 |
| `test_battle_rules` | 95 | 통과 |
| `test_hint_solver` | 76 | 통과 |
| `test_balance_sim` | 29 | 통과 |
| `test_save_game` | 64 | 통과 |
| `test_run_flow` | 75 | 통과 |
| `test_dialogue` | 24 | 통과 |
| `test_prefs` | 25 | 통과 |
| `test_improvements` | 64 | 통과 |
| `test_balance_metrics` | 26 | 통과 |
| `test_ui_regression` | 67 | 통과 |
| **합계** | **713** | **ALL TESTS PASSED** |

- **UI 회귀 스위트:** 이전 치명 버그(턴 1 이후 버튼 비활성), 손패 슬라이드·큐 클릭·자동 선택, 힌트 문구 갱신, 단계별 힌트, 통분 보조 줄·막을 수 없는 턴 문구, 소담 다시 보기, 일시정지 규칙/덱, 토스트, 오버레이 지연, 도전 모드 힌트 2회 제한, **컴포넌트 분리(HUD·손패 뷰·대화·오버레이·일시정지), 고대비 오버레이 on/off, 보상 첫 획득 카드 소담 안내, 로컬 통계 기록**을 headless Battle 씬에서 검사한다.
- **규칙·상태 스위트:** `max_shield`·`shortfall`·`conversion_line`·`explain_gap`, 난이도별 하트/힌트, 오늘의 탑 시드 결정성, 2페 첫 시도 기록·스냅샷 복원, 보상 카드 설명 예약·스냅샷, v1→v2 세이브 이전, 신규 카드 조합, 로컬 밸런스 통계 저장·내보내기·손상 복구를 검사한다.
- 게이트 grep: `Spark.`·`GodotxLabelUp.`·`Juice.`·`PulseLiteUI.` 직접 호출은 `scripts/feel.gd` 밖에 0건.
- CI/CD: `.github/workflows/ci.yml`(push/PR/manual, Godot 4.8 설치→import→`tests/run_all.sh`) — **GitHub Actions CI 통과 확인(Linux, Godot 4.8, 12개 스위트; v1.1.0 2분 36초)**, `.github/workflows/deploy.yml`(수동 실행, Godot 4.8·Web 템플릿·fonttools 설치→빌드→gh-pages 게시) — **v1.1.0 배포 워크플로 성공(1분 10초)**, `tools/qa_smoke.sh`(ego-browser 스모크). `GODOT_BIN` 환경변수로 Godot 경로 지정 지원. 첫 CI 실행은 워크플로 YAML의 `run:` 따옴표 오류로, 첫 배포 워크플로 실행은 Web export 템플릿 미설치로 실패했고 각각 수정 후 통과했다.
- 접근성: godot-ai MCP에서 설정 토글·저장 파일 생성, 크레딧/업데이트 탭, 일시정지(Esc)→설정→닫기, **키보드만으로 1층 클리어**(Enter·→·Enter·E), 마우스 클릭 카드·보상 선택, 첫 과잉 방어 말풍선, 움직임 줄이기 상태 정상 동작(오류 0) 확인. v1.0.0에서 힌트 방식·통분 과정 보기·읽어 주기(TTS)·난이도 옵션을 추가하고 움직임 줄이기에서 정적 장면 리드로우를 중지했다.

## 4. 6가지 통합 테스트 (증거 상태)

| # | 테스트 | 증거 | 상태 |
| ---: | --- | --- | --- |
| 1 | 자발적 플레이 | 타이틀·보상·별·도감·"한 판 더" 구성. AI 초등 페르소나 시뮬레이션에서 동기 요소 확인([PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md)). **실제 학생 플레이테스트 미실시** | ☐ 사람 확인 필요 |
| 2 | 첫 30초 | 고정 첫 손패 6장, 1층 배너·첫 의도 1/2, 자동 힌트(10초)·`H`. AI 페르소나: 첫 카드 약 12초·첫 완벽 방어 30초 내. **실제 학생 관찰 미실시** | ☐ 사람 확인 필요 |
| 3 | 학습 제거 | 우회 시뮬레이션 300런 승리 0회(큰 방패만), 정확 조합 정책 100/100런 승리(시드 1~100) — [phase3-gate.md](phase3-gate.md), `test_run_flow` | ☑ 시뮬레이션 |
| 4 | 우회 불가 | 같은 근거(0/300) + 과잉 방어 흡수 다음 턴 합산 QA + v1.0.0 오답 비교 줄·최소 초과 경고 | ☑ 시뮬레이션·QA |
| 5 | 공정성 | 판정 순간 부족·초과 분수, 통분/비교 보조 줄, 다음 의도 `기본 + 흡수`, 패배 요약·힌트 예시, 최대 방패·부족분 안내, 소담 다시 보기·규칙 요약 — QA·테스트 확인 | ☑ 자동·QA |
| 6 | 교실 적합 | 한 판 5~8분(시뮬 평균 10턴), 로그인 없음, 난이도 3종·오늘의 탑·도감 16종·PWA 오프라인·세로 회전 안내, 일시정지·음소거·움직임 줄이기·키보드/마우스 확인. **실제 태블릿 터치 하드웨어·학생 관찰·소리/TTS 청취 미실시** | ◐ 부분 확인 |

## 5. 남은 위험·다음 단계

- **사람 플레이테스트(필수 잔여):** [playtest-script.md](playtest-script.md)로 학생 3~5명을 관찰·기록해 [PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md)를 채운다. 특히 (a) 첫 과잉 방어 설명 이해도, (b) 힌트 문구 `1/2 + 1/3 = 5/6`의 도움 정도, (c) 보스 2페 대분수 3종 첫 시도 성공 수, (d) 6장 드로우 난이도.
- **터치 하드웨어:** Godot 웹은 터치를 마우스로 에뮬레이트하므로 탭 경로(카드·보상 클릭)는 검증했으나, 실제 태블릿 가로에서 탭 정확도·카드 폭·44px 버튼 체감은 실기 확인 필요.
- **웹 오디오·TTS:** 첫 입력 후 배경 음악·효과음 재생(브라우저 자동재생 정책 대응)과 읽어 주기(`speechSynthesis`, ko-KR) 호출 경로를 넣었고 로그 오류는 없었으나, 실제 소리 크기·겹침·발음은 브라우저에서 귀로 확인 필요.
- **후속 개선(선택):** 카드 패턴 병기(색 외 모양 구분 보강), 남은 컨트롤러의 힌트 포맷터·패배 요약 빌더 추가 분리, 실제 학생 데이터 수집 후 [balance-data-guide.md](balance-data-guide.md) 절차로 밸런스 수치 조정(현재 실제 학생 데이터 0건으로 보류).
- **배포 완료:** GitHub 공개 저장소 https://github.com/WBmaker2/fractional-spire (`main` 소스, `gh-pages` 웹 빌드) · GitHub Pages **https://wbmaker2.github.io/fractional-spire/** — HTTP 200, `index.pck` 1.24 MB(1,296,544 bytes, 로컬 빌드와 동일 크기) 정상 제공, Pages `built`, `deploy.yml` 배포 워크플로 성공. ego-browser로 로컬 최종 빌드에서 AI 초등 페르소나 테스트(마우스 전용 진행·패배 재도전·고정 시드 전체 런)와 v1.0.0·v1.1.0 개선 기능(도감·난이도·힌트·일시정지·PWA 오프라인·고대비·학습 기록)을 확인.
