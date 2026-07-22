# WPE 2.44.4 Input/Resume R3 · B124 실행 보고서

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 결론

V15R2 실사용 로그에서 이전의 타일 완료 폭주는 재발하지 않았다. 이번 R3는 엔진을 다시 추측성으로 변경하지 않고, 로그로 확인된 앱 입력·Screen 합성·foreground 복귀 문제를 수정한다.

- 트랙패드의 희소한 Q20 joystick packet을 16ms 간격으로 재표본화한다.
- 작은 주소창 표시 시 Site View를 축소하지 않고 720×720 그대로 아래로 이동·crop한다.
- foreground 복귀 시 WebKit zoom을 두 번 바꾸던 전체 relayout/tile invalidation을 제거한다.
- 직접 터치·트랙패드 이동 중 CPU raster 0타일과 GPU upload 0타일 정책은 유지한다.
- 입력이 끝난 뒤 CPU raster와 GPU upload 회복량만 3→4타일로 높인다.
- 페이지 유휴 animation도 16ms, 최대 약 60fps로 변경한다.

앱 Debug/Release는 같은 소스와 BuildId 124로 컴파일·BAR 감사를 통과했고, Q20 rooted USB `169.254.0.1`에 모두 설치됐다. 두 차례 Debug 네이버 자동 시험에서 commit/load 완료, 앱·WebProcess·NetworkProcess 생존, 치명 오류 0을 확인했다. Release도 진단 비활성 상태에서 35초 생존을 확인했다. 실제 손가락·트랙패드 감도와 화면 off 뒤의 시각적 복귀 시간은 물리 조작 확인이 남아 있다.

## 2. 변경 전 실사용 로그 판정

보존한 원본:

- Windows: `C:\bb10dev\BB10Browser44\.device\manual-tests\20260723-v15r2-user-session1`
- 분석 사본: `/private/tmp/bb10-v15r2-debug.log`
- 분석 사본: `/private/tmp/bb10-v15r2-child.stderr.log`

핵심 수치:

| 표식 | 수치 | 판정 |
|---|---:|---|
| `completion-watchdog-fired-v3` | 0 | 무진전 타일 watchdog 재발 없음 |
| `pending-upload=await-completion-direct-v3` | 3 | 이벤트 기반 대기만 소수 발생 |
| `scroll-state-v9 accepted` | 2 | 고정 슬롯 상태 수신 정상 |
| `scroll-state-v9 rejected` | 0 | 상태 suffix 손상 재발 없음 |
| trackpad start / end | 87 / 87 | 60ms 기준 때문에 모든 희소 packet이 별도 gesture가 됨 |
| `APP CRASH_SIGNAL` | 1 | 첫 Debug 기동에서 signal 5, 자동 재기동 후 장시간 실행 성공 |

따라서 V15R1의 `painting completion -> WebProcess updateScene()` 폭주를 다시 수정할 근거는 없었다. V15R2의 `Buffer one-shot completion -> compositor coalescing scheduler`는 유지했다.

## 3. 원인과 수정

### 3.1 트랙패드가 packet마다 끊김

Q20 optical trackpad packet의 주된 간격은 약 250~350ms인데 앱은 60ms 무입력마다 sequence를 종료했다. WebCore의 smooth axis/native kinetic이 매 packet마다 시작·종료되어 이동이 끊겼다.

R3 동작:

- gesture idle 판정: 60ms → 360ms
- raw packet: 즉시 큰 delta 한 번이 아니라 velocity impulse로 변환
- 16ms마다 bounded delta 방출
- main thread stall 뒤 한 프레임에 큰 이동을 몰아넣지 않도록 catch-up을 최대 48ms로 제한
- packet 사이 velocity decay로 움직임 연결
- 작은 주소창 show/hide는 누적 48px가 한 방향으로 확인된 후에만 전환
- sign noise가 들어오면 기존 속도를 감쇠해 급격한 반전 방지

이 방식은 packet 총 이동량을 여러 display frame에 분산한다. 실제 손가락/트랙패드 감도는 실기기 조작으로 최종 확인해야 한다.

### 3.2 작은 주소창이 페이지를 세로 압축

이전 코드는 작은 주소창 높이만큼 Site Screen window의 위치를 내리는 동시에 높이를 `720-inset`으로 줄였다. WPE source/buffer는 720px이므로 Screen이 전체 페이지를 줄어든 destination에 재표본화했고, 페이지가 늘어나거나 찌그러져 보였다.

R3는 다음만 수행한다.

- Site window `POSITION.y = inset`
- Site window `SIZE = 720×720` 유지
- 화면 아래쪽은 display 경계에서 crop
- WPE backend size, buffer size, source rectangle은 변경하지 않음

따라서 작은 주소창 animation은 WebKit relayout이나 Screen scale을 발생시키지 않는다.

### 3.3 화면을 오래 끈 뒤 foreground가 느림

이전 `browser_force_repaint()`는 zoom을 `150.0% -> 150.1% -> 150.0%`로 변경했다. 150% zoom, 긴 페이지, retained tile 구성에서는 전체 layout과 타일 invalidation을 유발할 수 있다. loading cover, memory governor resume, foreground 두 pass에서 반복 호출되어 복귀 직후 작업량이 커졌다.

R3는 zoom 변경을 완전히 제거하고 다음만 재확인한다.

- WPE visible/focused/in-window activity
- 동일 device scale
- 동일 720×720 backend size
- Screen window/z-order/visibility
- compositor와 Screen flush

foreground 복귀는 0/32/128/384ms의 bounded 네 pass로 수행한다. 무한 timer나 1분 대기 경로는 없다.

### 3.4 Debug 자체가 입력을 방해함

Debug flavor가 `dom-probe`를 강제로 켜 전체 DOM/outerHTML을 직렬화할 수 있었다. 이는 입력 지연 측정과 경쟁한다. R3에서는 Debug 자동 진단 목록에서만 제외했고, 명시적 `dom-probe=on` knob는 유지했다. 다른 Debug 진단은 그대로다.

## 4. 자원·프레임 설정

| 항목 | R3 값 | 이유 |
|---|---:|---|
| active/loading frame | 16ms | 직접 입력과 로딩 최대 약 60fps |
| idle animation frame | 16ms | 유휴 CSS/JS compositor animation도 최대 약 60fps |
| WebCore resource RAM cache | 128MB | 현재 P3 엔진이 허용하는 실제 최대값. 160MB는 무효 처리됨 |
| JSC RAM | 768MB | 유지 |
| painting threads / outstanding cap | 2 / 2 | MSM8960 두 코어에서 입력·JS와 과도한 경쟁 방지 |
| direct physical raster | 0타일 | 손가락/트랙패드 이동을 렌더링과 분리 |
| native kinetic raster | visible 1타일 | 흰 빈 영역 회복과 관성 사이 절충 |
| idle raster | 3→4타일 | 입력 종료 후 화면 채우기 가속 |
| raster recovery interval | 16ms | 유휴 회복을 display cadence에 맞춤 |
| idle GPU upload | 3→4타일 | 준비된 타일 표시 가속 |
| texture budget | 160MB | 유지 |
| upload band / drain | 512KB / 16MB | 유지 |
| GPU fence | 0 | 유지 |
| idle prepaint | 6 / 10 / 20 viewport | 유지 |
| kinetic friction | 2.40 | 3.20보다 감속을 완만하게 함 |

중요한 경계:

- 60fps 설정은 무진전 타일을 매 프레임 재시도하라는 뜻이 아니다.
- V15R2의 미완료 타일은 painting completion event로 다시 예약하며, watchdog은 유실 복구 전용이다.
- 직접 입력 상태에서는 CPU raster 0타일과 GPU upload 0타일이 우선하므로 공격적인 3→4 설정은 입력이 끝난 뒤에만 적용된다.

## 5. 빌드와 감사

앱 커밋:

- `01f72175a029f3263213e61a6333838ac9e713f3f` — `Smooth trackpad input and foreground resume`

엔진:

- V15R2 strip engine SHA-256: `a37f8a0053ea025b0a50535fbbf77b50f80250524b3d7382bad4c8f9efc3fc1f`
- artifact volume: `bb10browser-2444-artifacts-idle-compositor-v15-r2`
- deps volume: `bb10browser-2444-deps-idle-compositor-v15-r2`

조건:

- Windows Docker named volume만 사용
- bind mount 미사용
- PGO 미사용
- BuildId 124 유지
- Brotli와 Worker Runtime R2 요구
- Debug/Release 기능 설정 동일, 진단 profile만 다름

| Flavor | BAR | BAR SHA-256 | entry SHA-256 | 감사 |
|---|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-InputR3-Debug-Rooted.bar` | `a32337b3ce81d62ddb9a994258718308c509217fb6295361368feb5b89bb58e9` | `05487260ed2c67fc89d416e70975e7e33d71826be3134a2173dc75a341ed5543` | ELF 62, NEEDED 314, missing 0 |
| Release | `BB10Browser44-WPE2444-B124-InputR3-Release-Rooted.bar` | `9e2bc85e4ca7b513cb478784109a412eba9d739e68dec3a611731ad9f73edb6b` | `fcba734706c44e85364507ffb3891205b708c127b96a5f638d3a40e88a59db07` | ELF 62, NEEDED 314, missing 0 |

공통 settings SHA-256:

- `505e8512dccad420be48656038270b201c1ecf8a71c3df348155d685f4286f46`

감사에서 다음 R3 표식도 확인했다.

- `trackpad_resampler=velocity-decay-16ms-r1`
- `compact_chrome_geometry=translate-crop-native-r1`
- `foreground_wake=activity-same-size-no-zoom-r1`
- `GATE9_TRACKPAD_SCROLL_END ... resampler=velocity-decay`
- `GATE9_FORCE_COMPOSITOR_WAKE ...`

## 6. 설치·시험 상태

### 6.1 실기기 설치

경로는 Windows → rooted USB `root@169.254.0.1`만 사용했다. Development Mode 및 `.2` SSH 우회는 사용하지 않았다.

| Flavor | package | 설치 결과 | 버전 |
|---|---|---|---|
| Debug | `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b` | `progress::100`, `result::success` | `1.0.0.124` |
| Release | `com.example.BB10Browser44.testRel_10Browser44d41af1d8` | `progress::100`, `result::success` | `1.0.0.124` |

공유 설정은 기존 파일을 보존한 채 R3 키만 병합했다.

- 기기 백업: `/accounts/1000/shared/misc/BB10Browser44/settings.conf.bak-inputr3-20260723-0808`
- Windows 백업: `C:\bb10dev\BB10Browser44\.device\inputr3-settings.original.conf`
- 실제 적용 설정 SHA-256: `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`
- 기존 `start-url=https://slack.com/`과 사용자 설정 유지

### 6.2 Debug 자동 사이트 시험

| 시험 | launch 감지 | 결과 | 프로세스 | 치명 표식 |
|---|---:|---|---|---:|
| `20260723-081210-0972642b-inputr3-naver-90s` | 1.765초 | commit/load 완료 | 앱·WebProcess·NetworkProcess 생존 | 0 |
| `20260723-082112-3843a194-inputr3-bgfg-naver` | 2.153초 | commit/load 완료, 180초 생존 | 앱·WebProcess·NetworkProcess 생존 | 0 |

두 시험 모두 다음 수치가 0이었다.

- `APP CRASH_SIGNAL`
- `completion-watchdog-fired`
- `pending-upload=await-completion`
- `scroll-state-v9 rejected`
- WebProcess termination
- `EGL_BAD`, `GL_ERROR`, `GL_INVALID`

시험 종료 후 공유 설정은 매번 원본과 바이트 단위로 같게 복원됐다. 두 파일의 SHA-256은 모두 `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`이고 `cmp` 결과도 동일하다.

두 번째 시험 중 기본 브라우저를 실행해 Debug를 60초 이상 백그라운드에 둔 뒤 재호출했다. 프로세스 생존과 치명 오류 0은 확인했지만, 당시 Navigator 로그에 실제 `FOREGROUND` 이벤트가 기록되지 않았다. 화면 잠금/꺼짐 상태에서는 원격 `launchApp`이 시각적 foreground 전환을 보장하지 않으므로 이 결과를 “화면 off 뒤 1초 복귀”의 합격 증거로 사용하지 않는다.

### 6.3 Release 무진단 생존 시험

Release를 별도로 실행한 뒤 35초 시점에 다음을 확인했다.

- Release package PID 생존
- Release `WPENetworkProcess.bin` 생존
- 진단 로그 미생성은 Release 정책대로 정상

시험 후 사용자가 물리 조작할 수 있도록 Debug를 다시 실행해 네이티브 홈에 두었다.

### 6.4 남은 실기기 확인

자동화로 확인하지 못한 항목은 실제 손가락·트랙패드 입력과 화면 잠금/해제가 필요한 아래 항목이다.

1. 16ms 트랙패드 재표본화의 체감 감도와 관성
2. 작은 주소창 표시/숨김 중 페이지 비율 불변
3. 실제 화면 off 60초 뒤 retained frame과 입력 복귀 시간
4. 연속 터치 스크롤 중 끊김·늘어짐·검은 화면 재발 여부

## 7. 실제 조작 합격 기준

1. 화면이 보이기 시작한 직후 세로 drag가 렌더링과 별개로 움직임
2. 빠른 touch flick 뒤 native kinetic이 이어짐
3. 트랙패드 한 stroke가 60ms 단위로 끊기지 않음
4. 작은 주소창 show/hide 때 페이지 글자와 이미지 비율이 변하지 않음
5. 장시간 화면 off 뒤 1초 이내에 retained frame과 입력이 복귀함
6. 정지 후 반복 refresh, watchdog 반복, `scroll-state-v9 rejected`, GL/EGL 치명 오류가 없음
