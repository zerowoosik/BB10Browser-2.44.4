# WPE 2.44.4 Input Scheduler R4 · Build 124 실행 보고서

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 범위와 결론

R4는 검증된 V15R2 엔진과 R3의 타일·주소창·foreground 동작을 유지한 앱 재빌드다. 엔진 관성 스크롤을 중복 구현하지 않고, 실사용 로그에서 확인된 두 앱 측 입력 지연만 수정했다.

1. 로딩 중 GLib/WebKit callback batch가 새 BPS 입력 확인을 오래 미루는 문제
2. Q20 optical trackpad packet 사이에서 R3 보간 속도가 너무 빨리 소멸하는 문제

Debug/Release는 같은 커밋과 BuildId 124로 빌드·감사·rooted 설치됐다. 네이버 90초 자동 시험에서 commit/load 완료, 앱·WebProcess·NetworkProcess 생존, 치명 오류와 타일 재시도 폭주 0을 확인했다. 실제 손가락·트랙패드 체감과 화면 off 복귀는 물리 조작 확인이 남아 있다.

R3 기준 보고서:

- `docs/WPE2444_INPUT_RESUME_B124_EXECUTION_REPORT_20260723.md`

## 2. 확인한 원인

### 2.1 첫 입력 전 GLib batch

기존 main loop는 직접 입력이 이미 활성화된 뒤에는 GLib callback을 최대 2ms/8개로 제한했다. 그러나 첫 touch/trackpad event를 받기 전에는 한 번에 최대 128개 callback을 시간 제한 없이 처리할 수 있었다. 페이지 hydration 중 callback queue가 길면 새 BPS 입력이 큐에 도착해도 다음 poll까지 지연될 수 있었다.

### 2.2 R3 trackpad decay

V15R2 실사용 로그에서 Q20 joystick packet의 주된 간격은 약 241~400ms였고 중앙값은 약 317ms였다. R3의 frame decay `0.86/16ms` 반감기는 약 73.5ms라서 packet 사이에 보간 속도가 거의 사라졌다.

R3 이전의 60ms phase 종료는 87개 packet을 사실상 87개 독립 gesture로 만들었다. R3의 360ms grouping은 이를 해결했지만, 속도 자체가 packet 사이에서 너무 빨리 사라지는 문제는 남았다.

## 3. R4 변경

### 3.1 bounded GLib main-loop slice

- 일반 main-loop GLib 처리: 기본 최대 6ms
- 직접 touch/trackpad/kinetic 상태: 기존 최대 2ms 유지
- 6ms 제한에 도달하면 다음 loop에서 BPS를 timeout 0으로 먼저 poll
- BPS poll 직후 남은 GLib backlog를 다시 최대 6ms 처리
- 따라서 입력 확인 주기를 제한하면서 로딩 callback 처리량은 연속 slice로 유지
- rollback/tuning knob: `main-loop-glib-budget-ms=6` (허용 3~12ms)

한 callback 자체가 6ms보다 오래 blocking하는 경우 C 함수 중간을 선점할 수는 없다. R4가 제거하는 것은 여러 callback을 무제한 batch로 이어 실행하던 지연이다.

### 3.2 trackpad resampler R2

- 16ms 재표본화와 360ms packet grouping 유지
- frame decay: `0.86 -> 0.93`
- decay 반감기: 약 `73.5ms -> 152.8ms`
- impulse를 항상 `1-decay`로 계산해 고립 packet의 총 이동량 보존
- 360ms packet-group 경계에서 남은 속도가 0에 가까워질 때까지 기다리지 않음
- 최근 16ms axis sample과 남은 속도를 `PhaseEnded`로 WebCore native kinetic에 전달
- 앱 synthetic kinetic은 계속 OFF, WebCore만 유일한 관성 소유자
- tuning knob: `trackpad-resample-decay=0.93` (허용 0.85~0.98)

### 3.3 첫 trackpad packet의 설정 I/O 제거

기존에는 첫 trackpad packet 처리 중 다음 설정을 처음 읽고 로그를 초기화했다.

- trackpad enable
- scale
- dispatch interval
- kinetic idle
- resample decay
- joystick direction

R4는 이를 앱 시작 시 미리 읽어 cache한다. 첫 실제 packet은 파일 I/O 없이 계산·dispatch 경로로 들어간다.

## 4. 유지한 엔진·자원 정책

- V15R2 completion-driven tile scheduling 유지
- 직접 touch/trackpad 중 CPU raster 0타일, GPU upload 0타일 유지
- WebCore native kinetic 중 visible raster 1타일 유지
- idle raster/upload 3→4타일, 16ms recovery 유지
- RAM resource cache 128MB
- JSC RAM 768MB
- painting threads / outstanding cap 2 / 2
- texture budget 160MB
- upload band 512KB, drain 16MB
- GPU fence 0
- idle prepaint 6 / 10 / 20 viewport
- active/loading/idle animation 16ms

추가 자원 확대는 하지 않았다. 현재 문제는 메모리 부족보다 입력 확인 시점과 packet pacing이었고, 자동 시험 중 free RAM도 commit 시 약 919MB, load 완료 시 약 833MB였다.

## 5. 주소창·foreground 정적 재검증

작은 주소창 경로는 다음을 유지한다.

- Site window `POSITION.y`만 0~36px 이동
- Site window `SIZE`는 항상 720×720
- WPE backend/buffer/source size는 변경하지 않음
- 아래쪽은 display 경계에서 crop
- 직접/관성/settle 중 주소창 geometry 변경 보류
- 입력 좌표는 이동된 y를 뺀 뒤 720×720 좌표로 전달

따라서 720×684로 축소해 페이지가 세로로 늘어나던 R3 이전 경로는 복원되지 않았다.

foreground 경로도 zoom nudge 없이 activity, 동일 device scale/size, Screen window와 flush만 재확인한다. 실제 화면 off→unlock 체감은 정적 분석만으로 합격 처리하지 않는다.

## 6. 빌드·감사·설치

앱 커밋:

- `ead4068` — `Bound input scheduling and smooth trackpad handoff`

공통 입력:

- engine artifact: `bb10browser-2444-artifacts-idle-compositor-v15-r2`
- dependencies: `bb10browser-2444-deps-idle-compositor-v15-r2`
- engine SHA-256: `a37f8a0053ea025b0a50535fbbf77b50f80250524b3d7382bad4c8f9efc3fc1f`
- settings SHA-256: `92b03a51a873194c950a528423748ca0687da6e5552c870bc1d86b567e33ca34`
- Docker named volume만 사용, bind mount 미사용
- PGO 미사용
- BuildId 124 유지

| Flavor | BAR | SHA-256 | entry SHA-256 | 감사 |
|---|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-InputR4-Debug-Rooted.bar` | `0ade3f1e3c0b992da7222b02cc5569fa8c5ce132e4a8dac5031e9edfbf4c5c3f` | `747adb0e917b7f8d8f6c097cd6f2af71a9459a381167b434fd207ac50ca14ad2` | ELF 62, NEEDED 314, missing 0 |
| Release | `BB10Browser44-WPE2444-B124-InputR4-Release-Rooted.bar` | `2450f5ddff50d2777d2f760b439067777211250423e18ebc41076f4eb0785c21` | `c35ed1b07f16cd992869241e81d9f429d868dd4517ac650fbf4e06d1fa0bfdac` | ELF 62, NEEDED 314, missing 0 |

rooted USB `169.254.0.1` 설치 결과:

- Debug: `progress::100`, `result::success`, `1.0.0.124`
- Release: `progress::100`, `result::success`, `1.0.0.124`

## 7. 자동 시험

R4 Debug 네이버 시험:

- Windows: `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-085051-0581d0c5-inputr4-naver-90s`
- 로컬 분석: `/private/tmp/bb10-inputr4-naver-90s`
- launch 감지: 1.782초
- commit: 0.599초
- load finished: 37.476초
- 앱·WebProcess·NetworkProcess: 모두 생존
- settings 원복: byte-identical, SHA-256 `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`

동일 자동 runner의 R3 참고값은 45.095초와 68.868초였다. 사이트·네트워크 편차가 크므로 R4의 37.476초를 속도 개선 증명으로 보지는 않지만, 6ms slice가 로딩을 악화시켰다는 증거도 없다.

치명 표식:

| 표식 | 횟수 |
|---|---:|
| `APP CRASH_SIGNAL` | 0 |
| `completion-watchdog-fired` | 0 |
| `pending-upload=await-completion` | 0 |
| `scroll-state-v9 rejected` | 0 |
| `EGL_BAD` | 0 |
| `GL_ERROR` / `GL_INVALID` | 0 |
| WebProcess termination | 0 |

Release도 별도 실행 후 35초 시점에 앱과 NetworkProcess 생존을 확인했다. 진단은 Release compile profile에서 비활성 상태다.

## 8. 남은 물리 검증

다음 항목은 자동 시험으로 합격 처리하지 않는다.

1. 화면이 보이기 시작한 직후 세로 drag의 즉시성
2. 빠른 touch flick 후 WebCore native kinetic 체감
3. trackpad 연속 stroke의 끊김과 관성 handoff
4. 작은 주소창 show/hide 중 페이지 비율 불변
5. 실제 화면 off 60초 뒤 unlock 후 1초 내 입력 복귀

Debug interaction metrics는 `/dev/shmem/bb10browser-interaction-<pid>.log`에 기록된다. 물리 조작 직후 debug/child/interaction 로그를 함께 회수해 최종 판정한다.
