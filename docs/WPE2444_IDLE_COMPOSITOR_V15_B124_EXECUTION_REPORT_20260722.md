# WPE 2.44.4 Idle Compositor V15 / B124 실행 보고서

최종 갱신: 2026-07-23
대상: BB10Browser44 / WPE WebKit 2.44.4 / BlackBerry Q20

## 1. 최종 결론

V15R1은 실패한 구현이다. 짧은 자동 유휴 시험에서는 치명 오류가 없었지만, 실제 스크롤 시험에서 심한 버벅임과 정지 화면의 반복 갱신이 확인됐다. 따라서 이전 보고서의 V15R1 성공 판정은 폐기한다.

V15R2에서는 다음 두 원인을 수정했다.

1. 모든 painting 완료가 WebProcess의 전체 scene update를 요청하던 폭주 경로를 제거했다.
2. 가변 길이 scroll-state 기록의 이전 suffix가 잠깐 노출되어 정상 직접 스크롤 상태가 거부되던 문제를 고정 크기 기록으로 제거했다.

V15R2 엔진과 BuildId 124 Debug/Release는 빌드·감사·설치됐고, 정적 페이지 35초와 네이버 90초 자동 시험에서 다음을 확인했다.

- 앱, WebProcess, NetworkProcess 생존
- GL/EGL 치명 오류 0건
- `scroll-state-v9 rejected` 0건
- 미완료 타일 대기 표식 0건
- 1초 watchdog 발화 0건
- 정지 화면의 무진전 재시도 폭주 미재현
- Release 단독 20초 실행 생존

다만 자동 시험은 실제 손가락 및 트랙패드 입력을 만들지 않는다. 체감 부드러움과 관성 스크롤은 다음 실조작 시험에서 최종 판정해야 한다.

## 2. V15R1 실패 원인

### 2.1 painting 완료가 WebProcess scene update를 폭주시킴

V15R1은 새 Nicosia Buffer마다 scene completion target을 연결했다. 각 painting 완료가 다음 경로로 전달됐다.

`PaintingThread -> Buffer -> SceneIntegration -> CompositingCoordinator::updateScene()`

이 경로는 단순 합성기 깨우기가 아니라 WebProcess main thread의 scene 갱신을 요청한다. 여러 타일이 동시에 그려지는 페이지에서는 타일 완료 수만큼 메인 스레드 일이 생겨 입력, JavaScript, layout과 경쟁했다. 사용자가 본 반복 refresh와 심한 스크롤 버벅임은 이 구조와 일치한다.

### 2.2 V9 scroll-state의 가변 길이 갱신

앱은 `/dev/shmem` 상태 파일을 다음 순서로 갱신했다.

1. 새 문자열 길이만큼 `pwrite()`
2. 그 길이로 `ftruncate()`

새 기록이 이전 기록보다 짧으면 두 호출 사이에 이전 suffix가 남았다. backend가 그 순간 파일을 읽으면 필드가 더 붙은 손상 기록으로 판단해 정상 직접 스크롤 우선 상태를 거부할 수 있었다.

### 2.3 30fps는 근본 원인이 아님

`idle-animation-frame-ms=0`으로 유휴 animation도 60fps로 실행한 A/B에서 입력 체감이 개선되지 않았고, 오히려 CPU/GPU 경쟁이 늘었다. 따라서 유휴 30fps 정책은 폭주의 원인이 아니다.

## 3. V15R2 구현

### 3.1 타일 완료는 합성기의 coalescing scheduler만 깨움

V15R2는 실제 compositor pass에서 확인한 미완료 queue-front Buffer 하나에만 one-shot 완료 handler를 등록한다.

`PaintingThread -> Buffer one-shot completion -> CoordinatedGraphicsScene -> ThreadedCompositor::updateViewport() -> CompositingRunLoop::scheduleUpdate()`

`scheduleUpdate()`는 lock으로 보호되고 `Idle/Scheduled/InProgress` 상태를 합쳐 처리한다. 같은 시점의 여러 요청이 WebProcess 전체 scene update로 증폭되지 않는다.

보호 장치:

- Buffer 등록 직전에 painting이 끝나는 race를 즉시 callback으로 닫음
- callback은 `ThreadSafeWeakPtr`를 사용해 파괴된 scene을 참조하지 않음
- `detach()`와 callback의 `m_client` 접근을 lock으로 직렬화
- 정상 스케줄러는 completion event이며 watchdog은 유실 복구 전용
- watchdog은 정체 epoch당 1회, 1,000ms
- 실제 upload 진전 또는 queue 해소 후에만 다음 epoch 사용 권한 복원

변경되는 WPE 소스는 정확히 6개다.

1. `NicosiaBuffer.h`
2. `NicosiaBuffer.cpp`
3. `CoordinatedBackingStore.h`
4. `CoordinatedBackingStore.cpp`
5. `CoordinatedGraphicsScene.h`
6. `CoordinatedGraphicsScene.cpp`

진단 표식:

- `pending-upload=await-completion-direct-v3`
- `pending-upload=completion-watchdog-fired-v3`
- `idle-animation=throttled-v1`

### 3.2 scroll-state는 223바이트 고정 슬롯

V15R2 앱은 상태 파일을 항상 223바이트로 초기화하고 게시한다.

- buffer 전체를 0으로 초기화
- `pwrite(..., 223, 0)` 한 번만 수행
- `ftruncate()` 제거
- backend의 strict head/tail publication 검증 유지
- 표식: `GATE9_SCROLL_STATE_PUBLICATION version=v10 mode=fixed-slot bytes=223`

실기기 자식 로그에서 `scroll-state-v9 accepted publication=2`가 확인됐고 거부 표식은 없었다.

## 4. 스크롤 우선 및 자원 정책

기본 BlackBerry 브라우저의 실제 scroll/compositor 구현은 OS `weblauncher` 내부라 압축 해제된 앱에서 복사할 수 없다. 적용 가능한 구조적 원칙은 다음과 같이 유지했다.

- 이벤트 dispatcher, scrolling, compositor에 QNX user-interactive QoS 적용
- 직접 터치·트랙패드·관성 중 CPU raster 0타일
- 직접 이동 중 GPU upload 0타일
- 관성 중 visible 1타일만 허용
- 이전 frame/tile을 새 visible tile 준비 전까지 보존
- 화면 밖 retained tile draw 제외
- 입력 상태는 RAM 고정 슬롯으로 backend에 전달
- loading, 직접 입력, 관성 경로는 16ms 목표

속도를 위해 올린 안전 범위의 자원값:

| 항목 | V15R2 값 | 판단 |
|---|---:|---|
| WebCore RAM resource cache | 128MB | 96MB에서 상향. CSS/JS/이미지 재사용과 재디코드 감소 |
| JSC RAM | 768MB | 유지 |
| Nicosia painting threads | 2 | MSM8960/Krait 두 코어에 맞춤. 더 늘리면 JS/입력과 경쟁 |
| painting outstanding cap | 2 | 유지 |
| GPU texture budget | 160MB | 유지 |
| upload band | 512KB | 유지 |
| upload drain | 16MB | 유지 |
| GPU fence | 0 | 유지 |
| idle prepaint | 6 / 10 / 20 viewport | 유지 |

1024KB upload, 무제한 drain, painting worker 3개 이상, 과도한 동시 prepaint는 과거 GL/tile 손상 또는 입력·로딩 경쟁 위험이 있어 적용하지 않았다. 이번 상향은 재사용 효과가 크고 부작용 범위가 명확한 RAM resource cache 128MB로 제한했다.

공유 설정은 기존 `start-url=https://slack.com/` 등 사용자값을 그대로 두고 다음 두 키만 원자적으로 갱신했다.

- `memory-resource-cache-mb=128`
- `idle-animation-frame-ms=33`

갱신 후 공유 설정 SHA-256: `3220a74dd17ed1c8a6ed6f0f9083a5031e9081afda6049bce9ebe7ce2521bf4e`

## 5. 빌드와 provenance

엔진 커밋:

- `60eac350b319b96638da8da17c42b20fc29482f5` — `Route V15 tile completion to compositor`

앱 커밋:

- `a84a4628d59b2d67daff933f17c8884ad7d19e76` — `Keep V15 scroll priority state coherent`

빌드 조건:

- Windows Docker named volume만 사용, bind mount 없음
- `-j8`
- PGO 미사용
- ARM Baseline/DFG/Concurrent JIT 유지
- Brotli 및 Worker Runtime R2 유지
- WebAssembly 런타임 비활성 유지

V15R2 전용 볼륨:

- source: `bb10browser-2444-source-idle-compositor-v15-r2`
- deps: `bb10browser-2444-deps-idle-compositor-v15-r2`
- build: `bb10browser-2444-build-idle-compositor-v15-r2`
- ccache: `bb10browser-2444-ccache-idle-compositor-v15-r2`
- artifacts: `bb10browser-2444-artifacts-idle-compositor-v15-r2`

검증:

- V14와 public dynamic defined ABI 동일
- V14와 NEEDED/SONAME 동일
- source marker 6개, source+DSO hash 7개
- 원본 엔진 SHA-256: `fae1ecb611e3d4bc923d0b8c98de53995fb1db4aae9c035205b5816ce491da3f`
- 패키지용 strip 엔진 SHA-256: `a37f8a0053ea025b0a50535fbbf77b50f80250524b3d7382bad4c8f9efc3fc1f`

## 6. BAR 및 설치 결과

Debug와 Release 모두 BuildId 124이며 기능 설정은 같다. Debug만 진단이 켜지고 Release는 진단이 꺼진다.

| Flavor | BAR | BAR SHA-256 | entry SHA-256 |
|---|---|---|---|
| Debug | `BB10Browser44-WPE2444-B124-V15R2-Debug-Rooted.bar` | `98218d9b2f69c43f10c3c9577ea2357a17cff274f927e01de1381b59a89873ef` | `9d942d1d993b364cdfdf14db1a7e67f097f9853f6e318acf4e0ff5368f44d1b4` |
| Release | `BB10Browser44-WPE2444-B124-V15R2-Release-Rooted.bar` | `c633d226543af952de1bffd59a99af97a2c278ea53255679b8babb08a232437e` | `2f0fa8768bf82b8b8f415c95509ad9d1b29b817ac6445c486299a876a0d12f80` |

공통:

- settings SHA-256: `4967fa06b118e15636faa01f495775d1c130b184a4fab89165857c0d6c28e16f`
- ELF 62개, NEEDED edge 314개, 누락 0
- rooted USB `root@169.254.0.1`
- Development Mode 미사용
- 두 앱 모두 `progress::100`, `result::success`, `actual_app_version::1.0.0.124`

설치 package:

- Debug: `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b`
- Release: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`

## 7. 실기기 자동 검증

### 7.1 결과 요약

| 시험 | commit | load-finished | 프로세스 | 타일 대기 | watchdog | 상태 거부 | GL/EGL 치명 오류 |
|---|---:|---:|---:|---:|---:|---:|---:|
| example.com 35초 | 0.535초 | 1.587초 | 모두 생존 | 0 | 0 | 0 | 0 |
| m.naver.com 90초 | 0.439초 | 44.263초 | 모두 생존 | 0 | 0 | 0 | 0 |

네이버 시험은 재현성을 위해 content filter와 webfont block을 끈 진단 설정으로 수행했으므로 44.263초를 제품 설정의 절대 성능값으로 사용하면 안 된다. 이 시험의 목적은 부하 중 생존과 폭주 재현 여부 확인이다.

증거 폴더:

- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-000947-5d581502-v15r2-example-static`
- `C:\bb10dev\BB10Browser44\.device\site-tests\20260723-001125-e023b250-v15r2-naver-90s`

각 시험은 공유 설정을 사전에 백업하고 종료 후 byte-identical SHA-256으로 복원했다. Release는 별도로 진단 없이 20초 단독 실행해 앱 프로세스 생존을 확인했다.

### 7.2 자동 시험이 증명하지 못하는 것

- 실제 손가락 drag의 지연과 프레임 균일성
- 트랙패드 반복 입력의 감도
- 빠른 fling 이후 native kinetic 체감
- 장거리 실제 스크롤 중 흰 빈 영역의 전환 품질

위 항목은 실제 Screen 입력을 요구한다. 기기의 root Screen API로 입력 주입 helper를 별도 제작할 수 있지만 제품 코드에 시험용 경로를 추가하지 않았으며, 이번 판정에는 포함하지 않았다.

## 8. 30fps와 60fps 범위

`idle-animation-frame-ms=33`은 다음 조건에서만 적용된다.

- 페이지 load 완료
- 직접 입력 없음
- native kinetic 없음
- 유휴 상태의 사이트 CSS/JS compositor animation

다음 경로는 계속 16ms, 최대 약 60fps 목표다.

- 로딩 중
- 손가락 직접 drag
- 트랙패드 직접 이동
- native kinetic

유휴 animation을 60fps로 바꾸는 것은 가능하지만 MSM8960에서 입력/JS/tile과 GPU 시간을 경쟁한다. V15R2 실제 입력 검증 전에는 33ms를 안전 기본값으로 유지한다.

## 9. 다음 실조작 합격 기준

1. 네이버 화면이 보이기 시작한 직후 세로 drag 5회
2. 빠른 fling 5회와 관성 종료 확인
3. 트랙패드 상하 이동 10초
4. 스크롤을 멈춘 뒤 30초 동안 반복 refresh가 없는지 확인
5. 장거리 이동 후 화면 확대/찢김/검정 전환이 없는지 확인
6. Debug 로그에서 `scroll-state-v9 rejected`, 반복 watchdog, GL/EGL 오류 확인

이 시험에서 체감 버벅임이 남더라도 V15R1의 scene-update 폭주와 동일하다고 바로 판단하면 안 된다. R2 로그에서 입력 dispatch 간격, 직접 상태 유지, raster/upload 억제 여부를 분리해 확인해야 한다.

## 10. 롤백

V15R2에서 실제 입력 회귀가 확인되면 V14 artifact로 BuildId 124 앱을 재패키징할 수 있다.

- `bb10browser-2444-artifacts-kinetic-recovery-v14-r1`
- `bb10browser-2444-deps-kinetic-recovery-v14-r1`

V15R2 볼륨과 BAR는 V14를 덮어쓰지 않은 독립 산출물이다.
