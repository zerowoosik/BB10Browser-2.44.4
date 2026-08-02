# WPE 2.44.4 다음 최적화 추천 실행순서 — B165 기준 (2026-08-02)

근거 문서:

- `docs/CODEX_ANSWERS_UNDOCUMENTED_EVIDENCE_20260802.md`
- `docs/CODEX_ANSWERS_NEXT_OPTIMIZATION_20260802.md`
- 같은 파일의 2026-08-02 16:13 초안에 대한 재검토 결과

이 문서는 B164/B165 인터페이스 변경이 완료된 뒤의 실제 저장소와 Windows BAR
산출물을 다시 확인해, 다음 최적화 작업의 최종 실행순서를 정리한 것이다. 최우선
목표는 JS/DOM 초기 로딩이며, 이미 프로덕션에 들어간 설정의 회귀 검증을 새
미승격 후보보다 먼저 한다.

## 1. 현재 확인된 기준 상태

### 소스와 엔진

| 항목 | 확인값 |
|---|---|
| Mac 앱 HEAD | `bde1b01dfeb5e4ae590c89465e2c3d16343e22cc` |
| Windows `win/main` | `bde1b01dfeb5e4ae590c89465e2c3d16343e22cc` |
| 엔진 HEAD | `a4a876a55d732063961ae4d876141767adf1e78d` |
| 현재 엔진 계보 | E5 consolidated / 기존 PGO-use(E3) |
| 설정 SHA-256 | `d86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f` |
| E5 BAR 엔진 SHA-256 | `e433ac2bfdb9288610160e756ba196ce7ae8f7a5b4369557e9105267e3f0f10a` |

Mac의 tracked source는 clean이며 Mac과 Windows Git HEAD도 일치한다. 질문·답변·
계획 문서는 아직 untracked이므로 최종 정리 커밋에서 별도로 다룬다.

### B164/B165 인터페이스 변경

B164 `5a4eece`:

- reload 아이콘을 얇은 원호와 접선 방향 화살촉으로 교체
- AD 토글을 화면 오른쪽 끝으로 이동하고 URL 영역 확대
- 한/A·Shift·Alt badge를 반투명으로 바꿔 AD 토글과 겹쳐도 보이게 함
- Shift badge를 U+2191 글꼴 glyph로 변경
- B164부터 새 settings 지문을 쓰고 B163 이전 지문은 그대로 보존

B165 `bde1b01`:

- URL 편집창을 passive/active 두 상태로 분리
- passive 상태는 하늘색이고 caret이 없음
- 첫 field tap 또는 키 입력 때 caret을 URL 끝에서 활성화
- `|` 문자 대신 측정된 글자 폭 위치에 3×26px caret을 직접 그림
- active 상태 URL 오른쪽에 전체 삭제 `×` 버튼 추가
- 긴 URL은 caret 활성화 시 오른쪽 끝이 바로 보이도록 변경

### Windows BAR 감사

다음 BAR 네 개가 Windows에 존재한다.

```text
BB10Browser44-WPE2444-B165-E5Consolidated-Debug-Rooted.bar
BB10Browser44-WPE2444-B165-E5Consolidated-Release-Rooted.bar
BB10Browser44-WPE2444-B165-E5Consolidated-E3AppBase-Debug-Rooted.bar
BB10Browser44-WPE2444-B165-E5Consolidated-E3AppBase-Release-Rooted.bar
```

최종 E5 Debug/Release provenance는 모두 `status=pass`, `build_id=165`,
`app_commit=bde1b01...`이다.

| flavor | BAR SHA-256 | diagnostic profile |
|---|---|---|
| Debug | `9c59b016c3932207c74276d76a80fc000c82f33bc47a2daa44b5893f7cf4bb9a` | `debug-opt-in` |
| Release | `f49d2c8c10fc91798041067e7f54d6c030f779dd2af579202a4cb19422cafa4c` | `release-off` |

이는 **소스 동기화·패키징·정적 감사 성공** 증거다. 이번 재검토에서는 B165가
현재 기기에 설치됐는지와 실제 화면 모양·touch 동작까지 독립적으로 확인하지
않았으므로, 아래 0단계 물리 smoke를 생략하면 안 된다.

## 2. B165에서 먼저 보완할 사항

정적 감사에서 명시적 GL resource 정리 누락 두 곳이 보인다.

- `g_chrome_icon_textures`가 3개에서 4개로 늘었지만 종료 코드는 여전히 앞의
  3개만 `glDeleteTextures(3, ...)`로 지운다.
- B164가 추가한 `g_badge_fill_texture`는 초기화 실패 때만 삭제되고 정상 종료
  경로에서는 삭제되지 않는다.

context 파괴가 최종적으로 회수할 가능성은 있지만, 이 앱은 과거 EGL/KGSL
정리 문제를 겪었으므로 명시적 teardown 계약을 유지해야 한다. 다음 app-only
묶음에서 네 icon texture와 badge texture를 모두 지우고 0으로 초기화한다.

또한 현재 `main.c` clean profile은 여전히 다음을 exact-required로 고정한다.

```text
jsc-concurrent-jit=off
fcp-image-admission=off
webfont-block=on
```

따라서 full live controller에서 이 후보들을 켜는 실험은 아직 거부된다.
`render-downscale`도 controller profile/provenance에 명시적으로 포함되지 않았다.
다음 앱 BAR에서 실험하려는 값만 one-of allowlist로 제한해야 한다.

## 3. 빌드 횟수 원칙

| 구분 | 원칙 |
|---|---|
| Windows 하네스 | Mac에서 수정 후 Windows로 push. BAR·엔진 빌드 없음 |
| 설정 A/B | 설치된 Debug의 settings 교대와 process restart만 사용 |
| 다음 앱 변경 | 아래 앱 항목을 **B166 Debug/Release 한 쌍**으로 묶음 |
| 일반 엔진 | phase 결과가 큰 병목을 지목한 경우에만 runtime-default-off 후보를 묶어 1회 |
| PGO 재학습 | 모든 엔진 source가 확정된 마지막에만 E2+훈련+E3 두 엔진으로 수행 |

B165는 이미 완료된 UI 변경 cycle이므로 이후 기능 변경에 B165 번호를 재사용하지
않는다. 다음 논리적 앱 변경은 B166이며, 같은 변경의 빌드 재시도만 B166을 유지한다.

## 4. 최종 추천 실행순서

### 0단계 — B165 인터페이스 물리 smoke와 source 정리

비용: 기존 BAR 설치·기기 확인, 엔진 빌드 없음.

확인 항목:

1. Debug와 Release의 BuildId·settings·engine provenance 일치
2. reload 화살표가 번지지 않고 back/forward와 같은 굵기로 보이는지
3. AD 토글이 오른쪽 4px 여백 안에 있고 전체 영역이 눌리는지
4. 한/A·Shift·Alt badge가 AD 위에서도 읽히며 badge 부분을 눌러도 AD가 동작하는지
5. URL editor가 처음에는 하늘색·caret 없음으로 열리는지
6. 첫 field tap과 첫 키 입력이 caret을 URL 끝에서 활성화하는지
7. 긴 URL의 오른쪽 끝, Left/Right, Backspace, Enter, Escape가 정상인지
8. active 상태의 `×`가 주소 전체만 지우고 AD 영역과 충돌하지 않는지
9. 앱 재실행을 반복해 UI/GL 오류와 KGSL context 이상이 없는지

source 보완:

- 네 번째 chrome icon texture까지 모두 삭제
- `g_badge_fill_texture` 정상 종료 삭제
- 관련 배열 길이는 숫자 `3/4`를 반복하지 말고 배열 원소 수로 계산

물리 UX에 수정이 더 필요하면 이 단계에서 모아 B166에 함께 넣는다. B165를 다시
여러 번 패키징하지 않는다.

### 1단계 — 측정 하네스 수리

비용: Windows용 PowerShell source만 수정, BAR·엔진 빌드 없음.

1. child stderr 격리
   - 대상 process를 정상 종료한 뒤 기존 RAM 로그를 이동
   - launch 직전 기존 `wpe-child-*.stderr.log`가 없는지 강제 확인
   - launch 시 WebProcess PID와 시작 파일 크기를 기록
   - 종료 시 같은 PID가 유지됐을 때 새 구간만 수집
   - PID가 교체되거나 파일이 이전 run prefix를 포함하면 해당 결과 거부
   - 이 방법이 B165에서 다시 실패할 때만 run-token filename 지원을 B166에 포함
2. `Run-WPE2444SiteTest.ps1`에 `-WebCorePhaseReportMs` 추가
3. `%u,%v` WebProcess user/system CPU 시작·종료값 추가
   - PID continuity가 없으면 delta를 계산하지 않음
4. `Summarize-WPE2444NoTouchAB.ps1` 통계 확장
   - raw vector, 유효·거부 수, median, MAD, IQR
   - 시간순 paired B-A delta, 95% CI, drift slope
   - cache 상태, 시작 free RAM, app/engine/settings SHA
5. `StartupOnly`·phase telemetry 실행은 Debug provenance만 허용하는 preflight 추가
6. 수정된 device helper에서 `rmdir` 문자열이 없는지 실행 전 정적 검사

완료 gate:

- 같은 로컬 fixture를 연속 두 번 실행해 두 child log가 byte-prefix 관계가 아님
- 이전 run과 현재 run의 PID·로그 byte 범위가 결과 JSON에 남음
- synthetic A=A 교대에서 거짓 차이가 나오지 않음

### 2단계 — B166 앱-only 변경을 한 번에 패키징

비용: 앱 Debug/Release BAR 한 쌍. 엔진 빌드 없음.

B166에 묶을 항목:

1. 0단계의 GL texture teardown 수정과 확정된 UI 보완
2. `fcp-image-admission=off|on` clean one-of
3. `jsc-concurrent-jit=off|on` clean one-of
4. `webfont-block=off|on` clean one-of
5. `render-downscale=100|125|150` 명시적 clean one-of
6. 각 후보의 LiveBenchmark/NoTouch profile과 결과 provenance
7. 1단계에서 host-only 격리가 실패한 경우에만 child-log run token
8. E5 consolidated Build/Audit가 BuildId 166을 허용하도록 version gate 추가

패키징 gate:

- 같은 BuildId 166으로 Debug와 Release 모두 생성
- 기능·runtime 설정은 동일하고 diagnostics만 Debug opt-in/Release off
- B166 일반/E5 감사 모두 pass
- B163 과거 BAR 재감사와 B165 재감사도 pass
- Debug/Release의 settings와 engine SHA가 동일
- 두 BAR를 모두 설치하되 진단 A/B는 Debug에서 수행

### 3단계 — E5 phase/style/image 계측

비용: Debug 설정 교대만. 엔진 빌드 없음.

먼저 Naver에서 phase `off→on→on→off`를 **한 ABBA block**으로 정의하고 이
block을 4회 반복한다. 즉 off/on 각각 8회다. GC telemetry는 off로 고정한다.
계측 on의 load/FCP overhead와 방향 일관성을 먼저 기록한다.

그 뒤 Naver·Daum·Reddit을 동일 조건으로 수집한다.

- initial navigation 구간과 75초 dwell을 분리
- 마지막 page commit 이후 새 run 구간만 사용
- `render-update` 안의 style/layout 중첩을 단순 합산하지 않음
- first-frame은 physical display가 아니라 post-swap proxy로 표기
- wall/FCP, WebProcess CPU, memory, style subphase, sync-image-decode를 함께 보관

병목 분류:

| 관측 결과 | 다음 후보 |
|---|---|
| script parse/eval 비중 큼 | content filter·JIT 5단계 |
| style/layout 비중 큼 | 현재 style 정책 rollback/세부 subphase 분석 |
| sync image decode 비중 큼 | FCP image admission, 이후 decode-to-scale |
| render/update 비중 큼 | visible tiles·prepaint·downscale |
| phase 밖 CPU와 GC/allocation 압력 큼 | 옛 E1 mimalloc screening |
| CPU보다 network wait가 큼 | HTTP/2 reuse·TLS resume·resource 진단 |

### 4단계 — 이미 프로덕션인 설정부터 재검증

비용: 설정만. 각 비교는 ABBA block 4회, 즉 8회/arm pilot.

순서:

1. prepaint `2/4/6 ↔ 3/6/10`
   - Naver·Reddit load/FCP/scroll
   - WebProcess memory와 system free RAM
   - Reddit tile integrity와 Slack 저메모리 영향
2. `webprocess-prewarm=off|on`
   - Naver·Daum·Slack
   - 시작/FCP/load/idle memory
3. `loading-visible-tiles-only=off|on`
   - Naver·Daum·Reddit·Telegram
   - load와 scroll/tile integrity 동시 판정
4. 입력 정책
   - `scroll-settle-ms=200↔350` 물리 trackpad
   - 현재/이전 trackpad 거리·반응과 typing tail 확인

prepaint의 현재 자료는 Naver candidate 1회라 확정값이 아니다. 3/6/10에서 Naver
load `+2245ms`, FCP `+1596ms` 회귀가 반복되고 CI가 0을 제외하면 2/4/6 rollback을
우선한다. Reddit scroll max 개선만으로 Naver 초기 로드 회귀를 덮지 않는다.

### 5단계 — 아직 제대로 시험하지 않은 설정

3단계 병목과 연결되는 항목만 한 변수씩 시험한다.

1. JIT
   - baseline↔off 재검증
   - baseline+concurrent off↔on
   - 그 뒤 threshold 500↔1000, scale 75↔100을 각각 독립 비교
2. `fcp-image-admission=off|on`
3. `render-downscale=100↔125`; 125가 성능과 화질을 모두 통과할 때만 150
4. `webfont-block=on|off`

render-downscale는 load/FPS뿐 아니라 글자·이미지 blur, Reddit tile seam,
hit-testing과 screenshot을 같이 판정한다. webfont는 아이콘 폰트, 한글 fallback,
layout shift가 하나라도 깨지면 기각한다.

### 6단계 — 실제 작업량 줄이기

조건: script/third-party resource가 상위 병목일 때.

현재 6,768-rule filter는 Naver에서 filter off 대비 FCP `267ms`, loadEvent
`3054ms`, 요청 10개, free RAM 19MB 방향의 이득 증거가 있다. 이는 Naver
한 사이트의 증거이며 모든 사이트에서 제로섬이 아니라는 뜻은 아니다.

강화할 경우 전역 script 순서 변경이나 강제 `defer/async`는 하지 않는다.
사이트별 analytics/tracker subset을 한 단계씩 추가하고 Naver·Daum·Reddit·
Telegram·Slack의 로그인·입력·navigation과 파손 여부를 확인한다. 파손 시 domain
exception 하나로 즉시 되돌릴 수 있어야 한다.

### 7단계 — 낮은 우선순위 screening

1. preconnect
   - 기존 Debug BAR로 먼저 재실행
   - 과거 Naver FCP `+424ms`, loadEvent `+5758ms` 패배를 뒤집지 못하면 종료
2. mimalloc
   - phase 밖 CPU와 allocation/GC 압력이 있을 때만 옛 E1 Debug에서
     system↔mimalloc A/B
   - load, reload, scroll, teardown, RSS를 모두 확인
   - crash/RSS 증가 또는 load·CPU·입력 tail에서 10~15%/2초급 이득이 없으면
     current E5에 넣지 않음

### 8단계 — 조건부 통합 엔진 1회

다음 조건을 모두 만족할 때만 새 엔진을 만든다.

1. 3단계가 engine 내부의 구체적인 상위 병목을 반복해서 지목
2. 설정/app-only 후보로 그 병목을 충분히 줄일 수 없음
3. Naver뿐 아니라 Daum·Reddit에서도 이득 가능성이 있음
4. 각 새 기능이 runtime default off와 독립 knob를 가짐
5. rollback 엔진/BAR가 보존됨

포함 가능한 예:

- 실제 decoded pixel/time 계측과 검증된 decode-to-scale
- exclusive style/image/network 계측 보강
- 옛 E1 browser A/B와 ABI soak를 통과한 경우에만 mimalloc selector

한 엔진으로 후보를 개별 A/B한 뒤 승자 조합을 정한다. 이 1회 통합 엔진에서도
반복 가능한 `>2초` 또는 `>10~15%` 개선이 없으면 추가 일반 엔진 미세조정을
중단한다.

### 9단계 — PGO는 마지막 조건부 작업

보존 E1/E3 BAR의 동일 조건 ABBA로 PGO-only 효과가 측정 잡음을 넘는지 먼저
검증한다. interaction CPU 병목도 남아 있을 때만 최종 source를 동결하고:

```text
E2 profile-generate 엔진 → 다사이트 load/scroll/typing 훈련 → profile merge →
E3 profile-use 엔진 → Debug/Release BAR → E1/E3 ABBA
```

를 한 세트로 수행한다. PGO 전에 engine source나 knob를 다시 바꾸면 profile을
재수집해야 하므로 순서를 뒤집지 않는다.

## 5. 공통 판정 기준

- ABBA block 4회 = 조건별 8회 pilot
- 유효 결과 수, reject 이유와 raw vector를 반드시 보존
- PID 교체, 잘못된 host/generation, navigation 실패는 성능 표본에서 제외
- 핵심 승격은 paired 방향 일치와 95% CI가 0을 제외해야 함
- 실사용 가치 기준은 `>2초` 또는 `>10~15%`; 둘 중 하나를 일관되게 만족
- Naver 우선 후보도 Daum·Reddit에 10% 이상의 치명 회귀가 없어야 함
- load winner가 input/scroll, memory, tile integrity를 망가뜨리면 승격하지 않음
- 1초 후보가 20회/arm에서도 불명확하면 추가 반복을 중단

## 6. 최종 중단점

B166 앱-only, 설정 A/B, 조건부 통합 엔진 1회까지 완료했는데도 Naver·Daum·
Reddit에서 반복 가능한 `>2초` 또는 `>10~15%` 개선이 없다면 Q20의 일반 웹 로딩
최적화는 의미 있는 지점까지 왔다고 판정한다.

그 이후에는 미디어 호환성, 사이트 파손 방지, steady-state 입력과 스크롤 품질에
시간을 쓴다. 모든 현대 사이트의 상시 60fps는 Q20의 현실적인 완료 기준이 아니며,
목표는 초기 hydration이 끝난 뒤 보이는 타일 스크롤과 입력에서 60fps에 최대한
근접하는 것이다.
