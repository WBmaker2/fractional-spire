# 최종 증거 정리 — 분수 마법 카드 배틀: 균형의 탑 (Phase 6)

> 정리일: 2026-12-17 · 대상 빌드: `build/web/` (Godot 4.8 stable, WebGL2 / 스레드 없음)
> 스크린샷: [`docs/screenshots/`](screenshots/) · 플레이테스트 상태: [PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md) (사람 플레이테스트는 **미실시**)

---

## 1. 빌드 명령과 결과

```bash
# 웹 빌드 (클린 복사 → Dialogue Manager 에디터 부분 정리 → Noto Sans KR 서브셋 → Web 내보내기 → 크기 리포트)
python3 tools/build_web.py
```

- 빌드 스크립트: `tools/build_web.py` (선행 프로젝트 `fraction-gems` 패턴 재사용, `export_presets.cfg` Web 프리셋 `variant/thread_support=false`, `html/canvas_resize_policy=2`).
- 런타임 제외: `addons/godot_ai`(개발 도구), `addons/deckbuilder_kit`·`addons/inventory_kit`(참고 구현), `tests/`, `docs/`, `tools/`, `build/`, md 문서. Dialogue Manager의 에디터 전용 폴더(`views`·`components`·`nodes`·`assets`·`example_balloon`)는 복사본에서 제거하고 런타임 코어(+`compiler`, `utilities`, `l10n`)만 포함.
- `project.godot` 복사본에서 `[editor_plugins]`와 `_mcp_game_helper` 제거, `index.html`의 `lang="ko"` 확인, `.nojekyll`·`NotoSansKR-OFL.txt` 포함.

| 파일 | 크기 | gzip |
| --- | ---: | ---: |
| `index.pck` | **1,170.1 KB (1.14 MB)** — 목표 3 MB 이하 ✓ (사용자 테스트 수정 반영 최종 빌드, 배포본과 SHA-256 일치) | 0.99 MB |
| `index.wasm` | 31,262.1 KB | 9.08 MB |
| `index.js` | 276.2 KB | 0.07 MB |
| `index.html` 외 아이콘·워클릿·라이선스 | ~66 KB | — |
| **전체** | **31.99 MB** | **10.13 MB** — 목표 10.5 MB 이하 ✓ |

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
| 카드 사용 후 이전 "힌트: …" 문구가 남음 / 힌트·판정 문구가 가늘어 읽기 어려움 | 피드백 갱신 누락, 23px 외곽선 없음 | 수호 카드 사용 시 "방패 N"으로 갱신, 25px + 어두운 외곽선 6px |

## 3. 자동 테스트 결과

```bash
bash tests/run_all.sh
```

| 스위트 | 검사 수 | 결과 |
| --- | ---: | --- |
| `test_frac_ops` | 53 | 통과 |
| `test_content_db` | 111 | 통과 |
| `test_battle_rules` | 95 | 통과 |
| `test_hint_solver` | 76 | 통과 |
| `test_balance_sim` | 29 | 통과 |
| `test_save_game` | 46 | 통과 |
| `test_run_flow` | 74 | 통과 |
| `test_dialogue` | 24 | 통과 |
| `test_prefs` | 17 | 통과 |
| **합계** | **525** | **ALL TESTS PASSED** |

- 게이트 grep: `Spark.`·`GodotxLabelUp.`·`Juice.`·`PulseLiteUI.` 직접 호출은 `scripts/feel.gd` 밖에 0건.
- 접근성: godot-ai MCP에서 설정 토글·저장 파일 생성, 크레딧/업데이트 탭, 일시정지(Esc)→설정→닫기, **키보드만으로 1층 클리어**(Enter·→·Enter·E), 마우스 클릭 카드·보상 선택, 첫 과잉 방어 말풍선, 움직임 줄이기 상태 정상 동작(오류 0) 확인.

## 4. 6가지 통합 테스트 (증거 상태)

| # | 테스트 | 증거 | 상태 |
| ---: | --- | --- | --- |
| 1 | 자발적 플레이 | 타이틀·보상·별·도감·"한 판 더" 구성. AI 초등 페르소나 시뮬레이션에서 동기 요소 확인([PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md)). **실제 학생 플레이테스트 미실시** | ☐ 사람 확인 필요 |
| 2 | 첫 30초 | 고정 첫 손패 6장, 1층 배너·첫 의도 1/2, 자동 힌트(10초)·`H`. AI 페르소나: 첫 카드 약 12초·첫 완벽 방어 30초 내. **실제 학생 관찰 미실시** | ☐ 사람 확인 필요 |
| 3 | 학습 제거 | 우회 시뮬레이션 300런 승리 0회(큰 방패만), 정확 조합 정책 99/100런 승리 — [phase3-gate.md](phase3-gate.md) | ☑ 시뮬레이션 |
| 4 | 우회 불가 | 같은 근거(0/300) + 과잉 방어 흡수 다음 턴 합산 QA | ☑ 시뮬레이션·QA |
| 5 | 공정성 | 판정 순간 부족·초과 분수, 다음 의도 `기본 + 흡수`, 패배 요약·힌트 예시, 10초 힌트 — QA·테스트 확인 | ☑ 자동·QA |
| 6 | 교실 적합 | 한 판 5~8분(시뮬 평균 10턴), 로그인 없음, 일시정지·음소거·움직임 줄이기·키보드/마우스 확인. **실제 태블릿 터치 하드웨어·학생 관찰 미실시** | ◐ 부분 확인 |

## 5. 남은 위험·다음 단계

- **사람 플레이테스트(필수 잔여):** [playtest-script.md](playtest-script.md)로 학생 3~5명을 관찰·기록해 [PLAYTEST_RESULTS.md](PLAYTEST_RESULTS.md)를 채운다. 특히 (a) 첫 과잉 방어 설명 이해도, (b) 힌트 문구 `1/2 + 1/3 = 5/6`의 도움 정도, (c) 보스 2페 대분수 3종 첫 시도 성공 수, (d) 6장 드로우 난이도.
- **터치 하드웨어:** Godot 웹은 터치를 마우스로 에뮬레이트하므로 탭 경로(카드·보상 클릭)는 검증했으나, 실제 태블릿 가로에서 탭 정확도·카드 폭·44px 버튼 체감은 실기 확인 필요.
- **웹 오디오:** 첫 입력 후 배경 음악·효과음 재생(브라우저 자동재생 정책 대응)을 코드로 넣었고 로그 오류는 없었으나, 실제 소리 크기·겹침은 브라우저에서 귀로 확인 필요.
- **배포 완료:** GitHub 공개 저장소 https://github.com/WBmaker2/fractional-spire (`main` 소스, `gh-pages` 웹 빌드) · GitHub Pages **https://wbmaker2.github.io/fractional-spire/** — HTTP 200, `index.pck` 1.14 MB(배포본 SHA-256 = 로컬 빌드) 정상 제공. ego-browser로 타이틀 → 시작 → 1층 완벽 방어와 AI 초등 페르소나 테스트(마우스 전용 1·2층 진행, 패배→재도전, 고정 시드 전체 런) 확인.
