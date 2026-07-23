# WPE 2.44.4 Input/Geometry R5 · Build 124 실행 보고서

최종 갱신: 2026-07-23  
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 범위와 현재 판정

R5는 검증된 V15R2 엔진과 R4 입력 스케줄러를 그대로 사용하고, 작은 주소창 애니메이션 중 BB10 Screen 자식창의 크기를 매 프레임 다시 쓰던 앱 경로만 수정한 앱-only 재빌드다.

- BuildId: Debug/Release 모두 124
- WPE/JSC/의존 라이브러리: 재빌드하지 않음
- Docker: named volume만 사용, bind mount 없음
- PGO: 사용하지 않음
- 자동 네이버 시험 2회: commit/load 완료, 앱/WebProcess/NetworkProcess 생존
- 실제 손가락/트랙패드/화면 off 복귀 체감: 아직 R5 물리 조작 전이므로 미판정

## 2. 보존한 이전 실제 조작 세션 분석

기기 재부팅 전에 `/dev/shmem/bb10browser-interaction-1000419417.log`와 shared `touch.log`를 회수했다. 이 로그는 R5가 아니라 V15R2 이전 물리 조작 세션이며, R3/R4 수정의 근거로만 사용한다.

분석 입력:

- 기기 원본: `/dev/shmem/bb10browser-interaction-1000419417.log`
- Windows 보존: `C:\bb10dev\BB10Browser44\.device\manual-tests\20260723-v15r2-user-session1`
- 로컬 분석: `/private/tmp/bb10-v15r2-user-session1`
- 상호작용: 182회, dispatch 179회

| 지표 | 전체 | loading | loaded |
|---|---:|---:|---:|
| input→dispatch p50 | 3ms | 1ms | 4ms |
| input→dispatch p95 | 54ms | 46ms | 54ms |
| input→swap p50 | 121ms | 69ms | 129ms |
| input→swap p95 | 526ms | 435ms | 526ms |
| 새 present 미관측 | 63/179 | 16/29 | 47/150 |
| max GLib p95 | 22ms | 13ms | 24ms |
| max loop work p95 | 69ms | 47ms | 72ms |

핵심은 평균적인 앱 입력 수신보다 WebCore scroll 적용과 다음 화면 반영이 훨씬 늦었다는 점이다. 또한 구형 경로는 Q20 trackpad packet마다 약 60~80ms 뒤 PhaseEnded를 보냈기 때문에 연속 이동과 native kinetic 인계가 끊겼다.

R4에서 이미 적용한 대응:

1. 일반 GLib callback batch 6ms, 직접 입력 중 2ms로 제한
2. trackpad 360ms packet group과 16ms resampler
3. decay 0.93 및 최근 속도를 WebCore native kinetic으로 인계
4. 첫 trackpad packet의 설정 파일 I/O 사전 수행

앱 synthetic kinetic은 계속 끈다. 엔진 로그에서 WebCore native kinetic이 실제 활성화되는 것이 확인됐으므로 두 관성 구현을 동시에 켜면 안 된다.

## 3. R5 주소창 geometry 수정

R3/R4는 작은 주소창 노출 시 Site 자식창의 높이를 720으로 고정하고 `POSITION.y=0..36`만 바꾸도록 설계했다. 그러나 구현은 매 애니메이션 프레임에 같은 `SCREEN_PROPERTY_SIZE=720x720`도 다시 썼다.

R5 동작:

1. `SCREEN_PROPERTY_POSITION`은 필요한 프레임마다 갱신
2. 현재 `SCREEN_PROPERTY_SIZE`를 읽음
3. 이미 720x720이면 SIZE 쓰기를 생략
4. WPE 또는 Navigator가 다른 크기로 바꾼 경우에만 720x720으로 복구
5. force 경로의 position/size readback 검증은 유지
6. buffer/source/WPE backend 크기는 주소창 애니메이션에서 건드리지 않음

따라서 작은 주소창은 Site View를 축소하지 않고 아래로 평행 이동하며, 화면 아래쪽은 display 경계에서 crop된다.

## 4. 빌드·감사·설치

앱 커밋:

- `510afa1` — `Keep compact chrome as pure Screen translation`

공통 엔진 입력:

- artifact volume: `bb10browser-2444-artifacts-idle-compositor-v15-r2`
- dependency volume: `bb10browser-2444-deps-idle-compositor-v15-r2`
- engine SHA-256: `a37f8a0053ea025b0a50535fbbf77b50f80250524b3d7382bad4c8f9efc3fc1f`
- settings SHA-256: `92b03a51a873194c950a528423748ca0687da6e5552c870bc1d86b567e33ca34`

| Flavor | BAR | SHA-256 | entry SHA-256 | 감사 |
|---|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-InputR5-Debug-Rooted.bar` | `15ed8fa4672c9cda261f219f542c2eb50c8a9b1100c150335a57ddc5fec700d4` | `913757edade3684d3a9891adcc5e10a6619a5df8758df9398c2f719feff64ab5` | ELF 62, NEEDED 314, missing 0 |
| Release | `BB10Browser44-WPE2444-B124-InputR5-Release-Rooted.bar` | `a7973302170c10155c7fe5839a612917013472daadc98d63446f6853157433ce` | `7dd72a27102a442d8c3d43a462fcfd54306ffde86b2e294fbc6e318142c52856` | ELF 62, NEEDED 314, missing 0 |

rooted USB `169.254.0.1` 설치:

- Debug: `progress::100`, `result::success`, `1.0.0.124`
- Release: `progress::100`, `result::success`, `1.0.0.124`

## 5. 자동 네이버 시험

### 5.1 90초 시험

- Windows: `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-091538-ed462478-inputr5-naver-90s`
- 로컬: `/private/tmp/bb10-inputr5-naver-90s`
- launch 감지: 1.823초
- navigation commit: 0.535초
- FCP: 5.792초
- load event: 17.566초
- load finished: 17.564초
- 종료 시 앱/WebProcess/NetworkProcess 생존
- crash, EGL/GL 오류, WebProcess termination: 0
- 설정 원복 SHA-256: `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`, byte-identical

첫 renderer event에서 completion 대기 후 1초 watchdog가 1회 발화했다. 이후 90초 동안 반복되지 않았고 load와 frame 진행이 완료됐다. 이는 무한 재시도 폭주가 아니라 누락된 초기 completion을 한 번 복구한 동작이다.

### 5.2 45초 반복 시험

- Windows: `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-092021-06ca4549-inputr5-naver-repeat-45s`
- 로컬: `/private/tmp/bb10-inputr5-naver-repeat-45s`
- launch 감지: 4.000초
- navigation commit: 0.369초
- FCP: 5.463초
- load event: 19.323초
- load finished: 19.342초
- 종료 시 앱/WebProcess/NetworkProcess 생존
- completion 대기 1회, watchdog 발화 0회
- 설정 원복 SHA-256: `3521986c565e1d071b7519f1e018ca9a75999bd6636233ed89152508323dd6cc`

### 5.3 Screen geometry 증거

90초 시험의 destination 로그 26개:

- `height=720`: 26/26
- `mismatch=0`: 26/26
- Site 자식창이 등록된 적용 13회: `size_preserved=1`, `size_repaired=0`
- 매 프레임 동일 SIZE 재쓰기: 0

따라서 자동 경로에서는 compact 주소창이 Site View를 684~719px로 축소하지 않았다.

## 6. Release 확인

R5 Release를 단독 실행해 35초 뒤 다음 프로세스가 생존함을 확인했다.

- `com.example.BB10Browser44.testRel_10Browser44d41af1d8`
- `WPENetworkProcess.bin`

Release는 기능 설정은 Debug와 같고 앱 진단/interaction metrics만 compile profile에서 비활성이다.

## 7. 남은 물리 검증

자동 시험만으로 다음을 합격 처리하지 않는다.

1. 화면이 보이기 시작한 직후 세로 drag가 즉시 따라오는지
2. 빠른 touch flick 뒤 손을 떼도 WebCore native kinetic이 계속되는지
3. trackpad 연속 이동이 packet 사이에서 멈추지 않는지
4. trackpad를 빠르게 움직인 뒤 native kinetic handoff가 보이는지
5. 작은 주소창 show/hide 중 글자·이미지 비율이 변하지 않는지
6. 화면 off 60초 뒤 unlock 후 첫 drag가 1초 안에 반응하는지

현재 R5 Debug는 원래 제품 설정을 복원한 상태로 실행해 두며, 위 물리 조작 직후 app/child/interaction 로그를 함께 회수해 최종 판정한다.
