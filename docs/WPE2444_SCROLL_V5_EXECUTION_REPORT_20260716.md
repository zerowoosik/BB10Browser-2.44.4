# WPE 2.44.4 스크롤 우선 V5 실행 보고서 (2026-07-16)

## 1. 결론과 현재 기기 상태

- 설치본: `BB10Browser44-WPE2444-B63-LayerOnlyV5-Release-Rooted.bar`
- 패키지 버전: `1.0.0.53`
- 앱 커밋(패키징 입력): `dc41891`
- 엔진 커밋: `a7cafeb`
- 기기 프로필: `feel-p1-layer-v5`
- 현재 프로세스: 앱, `WPENetworkProcess`, `WPEWebProcess` 모두 실행 중
- 진단: Release 실사용 성능을 위해 `app-diagnostics=off`, `performance-probe=off`
- 롤백: `feel-p1-drain16`을 적용하고 앱을 재시작하면 layer-only 경로만 즉시 끌 수 있다.

이 버전은 Claude 실행 보고서의 v3 ACK 차단과 v4 compositor 자체 스핀을 모두 제거한다. 빌드, ABI 감사, BAR 의존성 감사, rooted 설치와 초기 프로세스 생존까지 완료했다. 로딩 중 반복 터치의 체감과 오른쪽 스크롤바의 손가락 추종은 실기기 사용자 조작 판정이 남아 있다.

## 2. 기존 구현이 실패한 이유

### V1

스크롤 중 scene commit을 모았다가 큐 30개에서 한 프레임에 배출했다. 그 결과 약 200ms짜리 burst frame이 실측됐다. 손가락을 놓은 직후 화면이 한꺼번에 멈추는 구조적 문제였다.

### V3

`m_client.didRenderFrame()` 호출을 막았다. BB10 backend에서 이 호출은 단순 통계 콜백이 아니라 표시 버퍼 반환/ACK 계약이다. ACK가 끊기자 다음 `eglSwapBuffers()`가 영구 대기해 compositor가 멈췄다.

### V4

ACK는 복원했지만, 보류 큐가 있는 동안 `scheduleUpdate()`를 매 compositor frame마다 다시 호출했다. compositor가 실질적으로 60fps 자체 루프를 유지하면서 듀얼코어 Q20의 WebProcess와 앱 메인 스레드를 굶겼다. 큐 24개 또는 2초 초과 시 강제 전체 배출하는 안전핀도 다시 긴 stall을 만들었다.

### 오른쪽 스크롤바

기존 스크롤바는 WebCore 기본 스크롤바를 숨긴 뒤 페이지 안에 고정 `div`를 삽입하는 방식이었다. 위치 갱신은 메인 스레드의 `scroll` 이벤트와 `setTimeout(0)`을 기다렸으므로 로딩, JS, layout이 바쁠 때 손가락보다 늦게 움직였다.

## 3. V5 변경

### 엔진

1. `didRenderFrame()` ACK 경로는 upstream 동작을 그대로 유지한다.
2. 직접 터치 또는 settle 중 들어온 scene state는 compositor 소유 큐에 보존한다.
3. 모션 중에는 scene state와 texture upload를 적용하지 않고 기존 layer만 합성한다. 아직 없는 영역은 P234의 흰색 clear가 보인다.
4. 모션 중 `scheduleUpdate()`를 자체 반복하지 않는다.
5. 앱이 상태 파일에 기록한 마지막 입력 시각과 settle deadline을 읽어, 마지막 입력 350ms 뒤 한 번만 깨우는 `RunLoop::Timer`를 사용한다.
6. idle로 전환되면 scene state를 표시/ACK된 프레임당 1개씩 재생한다. 실제로 한 state를 적용한 프레임만 다음 프레임을 예약한다.
7. resize만 즉시 전체 반영 예외다.

목표는 “페이지 hydration보다 retained-layer 스크롤 우선, 손을 놓으면 화면 채우기”다. V3의 swap 교착과 V4의 무페이싱 자체 스핀은 코드 경로에서 제거됐다.

### 앱과 스크롤바

1. `scroll-settle-ms` 노브를 추가했고 현재 350ms다. 허용 범위는 80~2000ms다.
2. `scroll-indicator=async`를 기본으로 했다.
3. 메인 스레드 JS `div` 스크롤바 대신 3px WebCore scrollbar를 사용한다. async scrolling tree의 scrollbar layer가 위치를 갱신하므로 페이지 JS/layout을 기다리지 않는 것이 목표다.
4. 롤백용 `scroll-indicator=legacy-js`는 남겼다.
5. 현재 렌더링 관련 값은 active/loading 16ms, texture 128MB, upload band 512KB, drain 16MB, GPU fence 0이다.

## 4. 빌드와 감사 결과

엔진 빌드는 `-j8`, Clang 17 혼합 툴체인, 격리 named volume만 사용했다. bind mount는 사용하지 않았다.

- source: `bb10browser-2444-source-p234-scroll-r6`
- build: `bb10browser-2444-build-p234-scroll-r6`
- ccache: `bb10browser-2444-ccache-p234-scroll-r6` (`r5`에서 복제)
- artifacts: `bb10browser-2444-artifacts-p234-scroll-r6`
- deps: `bb10browser-2444-deps-p234-scroll-r6`
- runtime: `bb10browser44-runtime-b63-layer-only-v5-release-r1`

검사 결과:

- layer-only V5 binary marker: 통과
- P2/P3/P4 integrated marker: 통과
- Release60 JIT marker: 통과
- ABI: `exports=921`, `dynamic=34`, 통과
- BAR 감사: `elf_files=60`, `needed_edges=306`, `missing=0`
- BAR SHA-256: `79175ddc22869f513925a6085bfb3ea0c129911e0c8d1aefabe3d4690ee32546`
- engine SHA-256: `c437461c7a4b5b2e189daa7d6937f5eac1a82be9ec8b7ea00ca29c902a3561fb`

## 5. 기기 적용값

핵심 값:

```ini
layer-only-scroll=on
smooth-first=on
scroll-settle-ms=350
scroll-indicator=async
active-frame-ms=16
loading-frame-ms=16
texture-budget-mb=128
upload-band-kb=512
upload-budget=16777216
gpu-fence=0
render-downscale=100
zoom-level=150
```

현재 세션의 RAM 상태 파일 `/dev/shmem/bb10browser-scroll-<pid>.txt` 생성도 확인했다. 진단을 끈 Release이므로 `debug.log`와 자식 stderr 파일이 없는 것은 의도된 상태다.

## 6. 남은 실기기 판정과 합격 기준

사용자 조작 없이는 다음 네 항목을 최종 합격 처리하지 않는다.

1. 네이버가 로딩되는 동안 세로 스크롤을 5~10회 연속 수행해도 입력이 멎거나 앱이 먹통이 되지 않는다.
2. 오른쪽 3px 스크롤바가 실제 손가락/트랙패드 스크롤 위치와 같은 프레임 수준으로 움직이고, 페이지가 멈춘 뒤 뒤늦게 따라오지 않는다.
3. 스크롤 중 미렌더 영역은 검정이 아니라 흰색이며, 손을 놓은 뒤 타일이 점진적으로 채워진다.
4. 손을 놓고 2초 이내에 페이지 hydration이 다시 진행되고, 앱·Network·Web 세 프로세스가 살아 있다.

추가로 장시간 연속 스크롤에서는 held scene state가 늘 수 있다. V5는 이를 1 state/frame으로 배출해 burst를 피하지만, 매우 긴 모션 뒤 화면 채움이 오래 밀리는지가 다음 관찰점이다. 문제가 확인될 때만 ACK를 건드리지 않는 시간 예산형 idle drain을 별도 V6로 검토한다.

## 7. 롤백

엔진을 다시 빌드하거나 BAR를 재설치할 필요 없이 다음 프로필을 적용하고 앱을 재시작한다.

```powershell
.\tools\device\Apply-AppOptSettings.ps1 -Profile feel-p1-drain16
```

완전한 바이너리 롤백 기준은 layer-only 코드가 없는 B58이다. B63 BAR와 이전 B58~B62 BAR, 각 엔진 named volume은 서로 덮어쓰지 않고 보존했다.
