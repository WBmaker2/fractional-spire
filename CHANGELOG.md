# 변경 이력 (CHANGELOG)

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
