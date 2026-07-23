# WPE 2.44.4 Input/Resume R6 · Build 124 실행 보고서

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 판정

R6는 R5의 순수 Screen 이동 주소창과 V15R2 엔진을 유지하면서, 트랙패드 관성 인계 구간과 foreground 복귀 때 발생하던 중복 WPE resize를 앱·런타임 계층에서 수정했다.

- BuildId: Debug/Release 모두 124
- 앱 버전 표식: `b124-input-resume-r6`
- WPE/JSC/WebCore: 재빌드하지 않음
- 기존 V15R2 engine artifact/dependency named volume 재사용
- bind mount 없음, PGO 없음
- Debug/Release 기능 설정 동일; Debug 진단만 활성
- 자동 네이버 시험: 성공
- 실제 손가락·트랙패드·주소창·화면 off/on 시험: 사용자가 아직 조작하지 않았으므로 **미검증**

## 2. 수정 근거

### 2.1 트랙패드 관성 인계

이전 앱 resampler는 packet group을 360ms 동안 유지하면서 속도를 계속 감쇠했다. 반면 WebCore native kinetic의 입력 표본 창은 약 96ms여서, PhaseEnded 시점에는 마지막 유효 표본이 너무 오래됐거나 속도가 거의 사라질 수 있었다.

R6는 다음처럼 정렬했다.

1. `trackpad-kinetic-idle-ms=96`
2. `trackpad-resample-decay=0.82`
3. 각 sparse packet의 최근 속도를 96ms 표본 창 안에서 16ms 단위로 보간
4. 바로 PhaseEnded를 보내 WebCore native kinetic에 인계
5. 앱 자체 synthetic kinetic은 계속 끔

엔진의 기존 native kinetic 자체는 실제 로그에서 `active=1` 및 최대 속도 제한 4200까지 동작한 것이 확인됐다. R6의 목적은 관성을 새로 구현하는 것이 아니라 앱 입력 표본의 종료 시점을 엔진 캡처 창과 맞추는 것이다.

### 2.2 foreground 장기 정지

이전 foreground 복구는 네 차례의 restore pass마다 Site/Chrome scale과 720×720 size를 다시 전달하고, repaint 경로에서도 같은 값을 한 번 더 전달했다. 최대 여덟 차례의 동일 resize가 WPE backend에서 Screen buffer/source/destination 속성을 다시 쓰게 하므로, 복귀 직후 retile·재합성·재샘플링을 유발할 수 있었다.

R6 변경:

1. `browser_force_repaint()`의 동일 scale/size dispatch 제거
2. 네 차례 foreground restore pass의 동일 scale/size dispatch 제거
3. activity state, pacing wake, Screen window 복원, 순수 position 이동/readback, Screen flush는 유지
4. backend에서 이미 같은 720×720이면 `GATE6_WEBVIEW_RESIZE_SKIP ... reason=unchanged` 후 즉시 반환

따라서 화면 off/on 복귀는 WPE viewport를 다시 만들지 않고 기존 720×720 Site View를 깨워 위치만 복원한다.

## 3. 빌드·감사·설치

앱 커밋:

- `b07d9d7` — `Align trackpad inertia and foreground wake`

공통 엔진:

- artifact volume: `bb10browser-2444-artifacts-idle-compositor-v15-r2`
- dependency volume: `bb10browser-2444-deps-idle-compositor-v15-r2`
- engine SHA-256: `a37f8a0053ea025b0a50535fbbf77b50f80250524b3d7382bad4c8f9efc3fc1f`
- settings SHA-256: `ef974d1ec3db9dae7fceb13979dbcade896caeb03013b8b537008db7ab6e1605`

| Flavor | BAR | SHA-256 | entry SHA-256 | 감사 |
|---|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-InputR6-Debug-Rooted.bar` | `84521ac87c019f03fc3a79f412a30e0d5f211eb5ada07182ce27b1a4a2c782ef` | `e5968703f466dcfc86083ebd23bd3bed6b460bb6430e5a6b8e80c1da4ae7c035` | ELF 62, NEEDED 314, missing 0 |
| Release | `BB10Browser44-WPE2444-B124-InputR6-Release-Rooted.bar` | `f4937c8a93f786b54e04946a1d867a11bf9b108b4b1aefe3e2520dddf397e675` | `3067490e4a7e3dec5c6a0cf38aaefd1318dff1d588554002a61be4cd341b583` | ELF 62, NEEDED 314, missing 0 |

rooted USB `169.254.0.1` 설치:

- Debug: `progress::100`, `result::success`, `1.0.0.124`
- Release: `progress::100`, `result::success`, `1.0.0.124`

## 4. 자동 네이버 시험

- Windows: `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-094907-495e5e87-inputr6-naver-60s`
- 로컬 분석 사본: `/private/tmp/bb10-inputr6-naver-60s`
- launch 감지: 1.891초
- navigation commit: 0.509초
- FCP: 5.838초
- DOMContentLoaded: 13.307초
- load event: 17.594초
- app load finished: 17.788초
- 종료 시 앱/WebProcess/NetworkProcess 생존
- crash, EGL/GL 오류, WebProcess termination: 0
- 설정 원복 SHA-256: `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`, byte-identical

검증 증거:

- backend 동일 크기 skip: 1회
- 실제 backend resize: 0회
- Site 자식창 등록 뒤 destination 로그: 높이 720, mismatch 0, `size_preserved=1`, `size_repaired=0`
- 초기 pending upload completion 대기와 1초 watchdog 복구가 각각 1회 있었으나 이후 60초 동안 반복되지 않음
- 검색된 `signal=` 두 건은 프로세스 신호가 아니라 `paint_signal` 필드이므로 크래시가 아님

## 5. 현재 기기 상태

자동 시험 후 제품 설정을 원복하고 R6 Debug를 다시 실행했다. 현재 앱과 NetworkProcess는 살아 있으나 WebProcess는 생성되지 않은 네이티브 시작 화면 상태다. 사용자가 사이트를 열거나 실제 스크롤한 세션으로 간주하지 않는다.

## 6. 남은 물리 검증

다음 항목은 자동 결과만으로 합격 처리하지 않는다.

1. 화면이 보이기 시작한 직후 세로 drag가 바로 따라오는지
2. 빠른 touch flick 후 손을 떼도 native kinetic이 이어지는지
3. trackpad의 느린 연속 이동과 빠른 이동이 packet 사이에서 끊기지 않는지
4. 빠른 trackpad 이동 뒤 native kinetic handoff가 보이는지
5. 작은 주소창 show/hide 중 페이지 비율이 변하지 않고 평행 이동/crop만 되는지
6. 화면을 약 60초 끈 뒤 unlock하고 첫 drag가 즉시 반응하는지

실조작 직후 app/child/interaction 로그를 회수해 R6의 최종 판정을 내린다.
