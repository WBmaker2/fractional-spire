# 업데이트 내역 — 분수 마법 카드 배틀: 균형의 탑

## 2026-12-17

- **Phase 0 완료 — 프로젝트 초기화 + 분수 연산 라이브러리.** Godot 4.8 Compatibility 프로젝트(`project.godot`)를 만들고 기준 해상도 1280×720·stretch `canvas_items`+`expand`·기본 글꼴 Noto Sans KR을 설정했다. `scenes/main.tscn` 자리표시자 화면이 F5로 실행된다. `scripts/frac.gd`(`class_name Frac`)에 최대공약수·약분·비교·덧셈·뺄셈·정수배·대분수 변환·표시 문자열 함수를 구현했고, `tests/test_frac_ops.gd` headless 테스트 53개가 전부 통과한다(일부러 틀린 테스트로 실패 출력도 확인 후 되돌림). `data/` 폴더와 `.gitignore`를 만들고 첫 커밋(`docs: 설계 문서`)을 남겼으며, 편집기 세션을 godot-ai MCP에 연결했다.
- 두 번째 구현 추천 앱 **분수 마법 카드 배틀: 균형의 탑 (Fractional Spire)** 프로젝트 폴더 `fractional-spire/`를 만들고 **설계 문서와 구현 계획 문서**를 추가했다. (게임 코드는 아직 없음 — 새 세션에서 Phase 0부터 구현 시작)
- 설계 문서: `intake.md`(조건·기본값·적합성), `design-brief.md`(한 페이지 디자인 브리프), `learning-loop-contract.md`(학습 계약·카드 12종·적 3종·판정/흡수/힌트/별 규칙·시작 덱 조합 가능성 표·우회/제거 검사·전이·6가지 테스트), `level-plan.md`(3개 층 데이터·첫 30초·Teach-Test-Twist·텔레그래프·턴 예시·보상 규칙)
- 기술 문서: `technical-design.md`(프로젝트 구조·데이터 스키마·`Frac`/`BattleRules`/힌트 부분집합 탐색·보상 뽑기·Deckbuilder Kit 채택 전략·에셋 연결 지점·접근성·웹 빌드·테스트·위험), `asset-guide.md`(Deckbuilder Kit·Card Paths·Dialogue Manager 등 신규 에셋과 선행 프로젝트 재사용 에셋의 설치·사용법·라이선스·크레딧)
- 진행 안내: `implementation-plan.md`(Phase 0~6 단계별 수업 교재, Step별 할 일·확인·게이트, 새 세션 시작 프롬프트, 진행 체크리스트), `playtest-script.md`(플레이테스트 관찰표·질문·증거표)
- 프로젝트 안내 `README.md`, `CHANGELOG.md` 추가.
- 선행 프로젝트 분수 젬 마스터(구현·배포 완료)의 검증된 패턴(`feel.gd`, `user_settings.gd`, `scene_transition.gd`, `tools/build_web.py`, `tests/`)을 재사용하도록 문서에 명시했다.
