# WPE 2.44.4 P0~P5 이후 스크롤 회귀 분석과 현재 변경 상태

작성일: 2026-07-15  
대상 앱: `BB10Browser44`  
대상 엔진: WPE WebKit 2.44.4 / JavaScriptCore / QNX ARMv7  
분석 범위: Mac 소스, Windows 산출물, 실기기 설정, P0 이전 보존 로그, 2026-07-15 실기기 조작 로그

## 1. 최종 판정

사용자가 느낀 회귀는 단순 착각이 아니다. 현재 로그에서는 직접 스크롤 구간의 중앙 FPS가 낮아지고, 특히 `paint`와 `eglSwapBuffers`의 긴 꼬리 지연이 이전 보존 로그보다 커졌다.

다만 현재 증거로는 “P0~P5 전체가 스크롤을 느리게 만들었다”고 묶어서 말하면 틀린다.

1. **P0, P1, P2, P3, P5는 주원인으로 보기 어렵다.**
   - P0 계측은 생산 설정에서 꺼져 있다.
   - P1의 실질 채택값은 JSC RAM `512MB → 768MB`이고, 이번 실행에는 메모리 압박이 없었다.
   - P2 monitor/trace/kill은 모두 opt-in이며 현재 꺼져 있다.
   - P3 연결·RAM cache 노브는 최종 설정에 없어서 기존 엔진 기본값을 유지한다.
   - P5 PGO는 적용되지 않았다.
2. **P0~P5 가운데 가장 강한 회귀 후보는 P4다.**
   - P4는 처음으로 Clang cc1에 `tune-cpu=cortex-a15`을 실제 전달했다.
   - `-ffunction-sections`, `-fdata-sections`, `--gc-sections`도 WPE/JSC 전체 코드 배치를 바꿨다.
   - 즉 페인트·compositor 핫코드까지 전부 영향을 받는 유일한 P0~P5 변경이다.
   - 하지만 P4 채택 때 확인한 것은 FCP/loadEvent 2회와 ABI·크기뿐이며, **물리 스크롤 A/B는 하지 않았다.** 따라서 현재는 “최우선 의심 대상”이지 확정 원인은 아니다.
3. **P0~P5 이후 앱 변경이 체감 악화를 확대했다.**
   - `cover-fcp=on`으로 화면이 loadEvent보다 약 9.9초 먼저 노출된다.
   - 사용자는 그동안 WebCore가 JS hydration, paint, tile 갱신을 수행하는 화면을 직접 스크롤하게 됐다.
   - 현재 `smooth-first`는 layer commit만 빠르게 할 뿐, 같은 compositor 프레임의 paint/updateScene을 완전히 분리하지 못한다.
4. **현재 기기 전용 터치 후보도 별도의 불규칙함을 만든다.**
   - `touch-tap-slop-px=2`, `touch-early-scroll-priority=on`이 적용돼 있다.
   - 2~4px의 첫 움직임만으로 일부 세로 동작이 가로 제스처로 잘못 잠겼다.
   - 이것은 터치 반응의 일관성을 해치지만, 50~126ms paint stall의 주원인은 아니다.

따라서 가장 정확한 현재 결론은 다음과 같다.

> **기존에도 있던 compositor/paint 병목이 현재 더 긴 tail latency로 나타나고 있다. P0~P5 중에는 P4가 유일한 엔진 전역 회귀 후보이며, 후속 progressive first-paint가 그 병목을 로딩 중부터 사용자에게 노출했다.**

## 2. 기준점과 현재 버전

### 2.1 P0 시작 직전

- 앱 기준 커밋: `73a9c82` (`Resolve Telegram image capability probe`)
- P0 첫 커밋: `5ee5121` (`Add P0 startup timing and screen keep-awake`)
- P0/P1이 재사용한 엔진: 기존 retention-v7 artifact
- 엔진 저장소의 P0~P4 시작 전 기준: `993115b`

중요한 점은 retention, smooth-first, 선행 tile upload 같은 스크롤 관련 엔진 패치는 이미 `993115b` 이전에 들어 있었다는 것이다. P0~P5가 그것들을 새로 추가한 것은 아니다.

### 2.2 현재 소스와 엔진

- 앱 HEAD: `197d8eb` (`Clarify independent first-paint cover probe`)
- 엔진 HEAD: `47dd414`
- 현재 실기기 timing 로그의 앱 버전: `b50-progressive-first-paint`
- 통합 엔진 unstripped SHA-256: `6d3535109e5564544d6862f392fd5509055ec5e5ea6387b22bae9b78f17ed764`
- 최종 BAR의 stripped 엔진 SHA-256: `966f886d436c6c9f66f5b9cac572733870bdae1ac0820b66fd67f2c30ef250a3`

Windows에는 다음 비교용 BAR가 실제로 남아 있다.

- `BB10Browser44-WPE2444-B51-P2-Memory-R3-Release-Rooted.bar`
- `BB10Browser44-WPE2444-B54-P234-Final-Release-Rooted.bar`
- `BB10Browser44-WPE2444-B56-P234-Progressive-Release-Rooted.bar`

따라서 P4 묶음의 회귀 여부는 WPE 전체를 다시 컴파일하기 전에, 동일한 최신 앱을 B51 엔진과 B54 엔진에 각각 조립하는 BAR-only 비교로 먼저 판정할 수 있다.

## 3. P0~P5에서 실제로 바뀐 내용

| 단계 | 실제 변경 | 현재 활성 상태 | 스크롤 회귀 관련 판정 |
|---|---|---|---|
| P0 | `/dev/shmem` startup timing, prefault 파일별 기록, PAGE_TIMING observer, keep-awake | 생산 timing/diagnostics off, keep-awake만 on | 계측 OFF 상태에서는 프레임 병목 아님 |
| P1 | JSC RAM 512→768MB 채택, RegExp JIT off 유지, preconnect off 유지, filter on 유지 | 활성 | 메모리 압박이 없었고 input/paint stall과 직접 연결되지 않음 |
| P2 | QNX `/proc/self/as` + `DCMD_PROC_INFO.private_mem`, monitor/trace/kill opt-in | 전부 off | per-frame 실행 경로가 아니므로 주원인 아님 |
| P3 | Soup 연결 수와 RAM resource cache를 runtime env로 읽는 consumer 추가 | override 키 없음 | 기본 Soup 256/6, document-viewer 유지. 주원인 아님 |
| P4 | `--gc-sections`, 실제 cc1 `tune-cpu=cortex-a15`, 전역 코드 재링크 | 활성 | **P0~P5 중 최우선 회귀 후보** |
| P5 | PGO probe | 적용 안 됨 | 원인 불가 |

### 3.1 P0

P0는 다음을 추가했다.

- `startup-timing` 독립 노브
- prefault 13개 경로의 HIT/MISS/bytes/time
- NAV_START/NAV_COMMIT/NAV_LOAD_FINISHED
- timer-free PAGE_TIMING observer
- Screen keep-awake

최종 생산 프로필은 `startup-timing=off`, `app-diagnostics=off`, `performance-probe=off`다. 따라서 정상 재실행에서는 이 계측이 지속적으로 CPU를 잡아먹지 않는다.

### 3.2 P1

유일한 성능 채택값은 JSC RAM `768MB`다.

- 512MB: FCP 4.826초, loadEvent 13.023초
- 768MB: FCP 4.675초, loadEvent 12.982초

이득은 작았지만 방향은 나쁘지 않았다. 이번 스크롤 실행에서도 여유 RAM이 load-finished 시점 약 894MB, 이후에도 대체로 764MB 이상이었고 memory guard, kill, GL OOM이 없었다. 따라서 현재 회귀를 단순 RAM 부족이나 768MB 설정으로 설명할 근거는 없다.

### 3.3 P2

P2는 QNX에서 `WTF::memoryFootprint()`를 구현했지만, opt-in 환경변수가 없으면 기존처럼 0을 반환하도록 설계됐다. periodic monitor, trace, kill도 현재 모두 off다.

함수 호출 시 opt-in 확인 정도의 미세 오버헤드는 있을 수 있지만, 이번에 관측된 50~126ms 프레임 지연을 설명할 규모는 아니다.

### 3.4 P3

현재 최종 설정에는 다음 키가 없다.

- `max-connections-per-host`
- `max-connections-total`
- `memory-resource-cache-mb`

따라서 현재 effective 기본값은 Soup 전체 256, 호스트당 6, document-viewer RAM resource cache 비활성이다.

과거 앱 로그의 `per_host=6 total=17`은 당시 엔진에 consumer가 없어 실제 Soup에 적용되지 않던 값이다. 그러므로 “P3 이후 17에서 256으로 증가해 느려졌다”는 설명은 성립하지 않는다. 실제 엔진은 전후 모두 기본 256/6이었다.

### 3.5 P4

P4 최종 플래그는 다음과 같다.

```text
-O2
-march=armv7-a
-mthumb
-mfpu=neon
-mfloat-abi=softfp
-fno-slp-vectorize
-ffunction-sections
-fdata-sections
-Wl,--gc-sections
Clang cc1 tune-cpu=cortex-a15
```

P4 전에도 명령줄에 평범한 `-mtune=cortex-a15`가 있었지만 QNX Clang driver가 이를 cc1에 전달하지 않았다. P4부터 driver가 다음처럼 명시적으로 전달한다.

```text
-Xclang -tune-cpu -Xclang cortex-a15
```

즉 P4는 단순 문서 정리가 아니라 실제 기계어 스케줄링을 바꿨다. Q20의 Krait 계열 CPU는 Cortex-A15와 같은 ARMv7 ISA를 사용하지만 같은 마이크로아키텍처는 아니다. ISA/ABI는 안전해도 페인트 루프의 instruction scheduling이 반드시 빨라진다고 보장할 수 없다.

또한 section 단위 GC는 unstripped DSO를 66,408,484 bytes에서 60,295,852 bytes로 9.20% 줄였지만 코드 배치도 바꾼다. 크기 감소는 확인됐어도 hot-path latency 개선은 별개의 문제다.

채택 당시 비교는 다음 두 번뿐이었다.

| 엔진 | prefault 평균 | FCP 평균 | loadEvent 평균 |
|---|---:|---:|---:|
| P2 B51 | 946.5ms | 5.311초 | 14.569초 |
| P4 통합 B53 | 856.0ms | 5.375초 | 14.436초 |

스크롤 FPS, paint p95, swap p95, input-to-present는 측정하지 않았다. 현재 회귀가 이 검증 구멍을 통과했을 가능성이 있다.

### 3.6 P5

PGO는 QNX용 LLVM profile runtime 부재로 적용되지 않았다. 현재 바이너리는 PGO 바이너리가 아니므로 이번 회귀 원인이 될 수 없다.

## 4. P0~P5 이후 추가된 앱 변경

### 4.1 Progressive first-paint

커밋:

- `1011f19` — `Restore progressive first-paint navigation`
- `197d8eb` — `Clarify independent first-paint cover probe`

현재 동작은 다음과 같다.

1. 초기/복구 내비게이션에는 흰 native cover를 표시한다.
2. commit이 오면 child surface를 renderable 상태로 허용한다.
3. 독립 FCP probe가 FCP를 발견하면 cover를 제거한다.
4. 일반 페이지 이동은 이전 surface를 유지한 채 새 surface commit을 기다린다.

이번 실행값:

- NAV_START: `t_ms=248500212`
- NAV_COMMIT: 450ms
- FCP: 4.802초
- cover hide: `t_ms=248505451`
- loadEvent: 14.673초
- FCP 이후 loadEvent까지: **9.871초**

이 변경은 “화면을 늦게 한꺼번에 보여주는 현상”을 고쳤지만, 그 대신 사용자가 약 9.9초 동안 로딩 중인 페이지를 직접 조작하게 한다. 이것은 요구한 방향과 맞지만, 진짜 async scroll이 아니면 기존 CPU/paint 병목을 그대로 체감하게 된다.

### 4.2 현재 기기 터치 후보

현재 공유 설정은 저장소의 기본 P1이 아니라 Q20 물리 A/B 후보이며 다음 값이 추가돼 있다.

```text
touch-tap-slop-px=2
touch-axis-decision-px=24
touch-dispatch-ms=16
touch-early-scroll-priority=on
```

로그에서 다음과 같이 아주 작은 첫 샘플만으로 가로축이 잠긴 사례가 있었다.

```text
total=-4,2  -> horizontal
total=-3,1  -> horizontal
total=-2,0  -> horizontal
total=-3,2  -> horizontal
```

세로로 내리려는 손가락의 초기 노이즈가 가로 TouchEvent 경로로 들어가면 “처음 안 움직이다가 이상하게 반응하는” 느낌이 생긴다. 다만 올바르게 세로축이 잠긴 경우 input lock은 보통 2~20ms였고 immediate layer commit도 주로 0~1ms였다.

## 5. 실기기 로그 비교

### 5.1 사용한 로그

현재 진단:

- `/accounts/1000/shared/misc/BB10Browser44/early-scroll-diag-20260715-timing.log`
- `/accounts/1000/shared/misc/BB10Browser44/early-scroll-diag-20260715-debug.log`
- `/accounts/1000/shared/misc/BB10Browser44/early-scroll-diag-20260715-touch.log`
- `/accounts/1000/shared/misc/BB10Browser44/early-scroll-diag-20260715-web.stderr.log`

역사 비교:

- `/accounts/1000/shared/misc/BB10Browser44/debug.image-a-success-diag-20260714-0817.log`
- `/accounts/1000/shared/misc/BB10Browser44/stderr.image-a-success-diag-20260714-0817.log`

역사 로그는 b35 시점이며 정확한 P0 직전 retention-v7 A/B 로그는 아니다. 또한 b35는 GPU fence 4, upload drain 16MB, performance probe on 등 현재와 설정이 다르다. 따라서 아래 표는 회귀 방향을 보여주는 참고 자료이지 P4 단독 인과 증명은 아니다.

### 5.2 정량 비교

| 지표 | 역사 b35 | 현재 b50 | 해석 |
|---|---:|---:|---|
| direct-scroll 표본 | 20 | 21 | 유사한 표본 수 |
| gesture FPS 중앙값 | 32.9fps | **25.0fps** | 현재 낮음 |
| 전체 가중 FPS | 29.3fps | **27.8fps** | 둘 다 60fps와 멂 |
| 20fps 미만 표본 | 3/20 | **7/21** | 현재 저속 구간 증가 |
| slow compositor total p95 | 43.9ms | **80.6ms** | 현재 tail 약 1.8배 |
| paint p95 | 30.0ms | **68.2ms** | 현재 주된 악화 지점 |
| paint 최대 | 50ms | **95ms** | 60fps budget의 5.7배 |
| swap p95 | 17.1ms | **24.6ms** | 현재 GPU/driver tail 증가 |
| swap 최대 | 19ms | **63ms** | 현재 긴 driver stall 존재 |
| compositor total 최대 | 78ms | **126ms** | 현재 최악 프레임 악화 |

60fps 프레임 예산은 16.7ms다. 현재 paint 하나만으로 50~95ms가 걸리는 프레임이 반복되며, 일부 프레임은 swap까지 20~63ms 걸린다.

### 5.3 현재 병목 위치

현재 느린 프레임의 대표 사례:

```text
total=67ms  paint=65ms
total=99ms  paint=67ms swap=24ms
total=116ms setup=20ms paint=53ms swap=25ms did=18ms
total=126ms paint=95ms swap=23ms
total=66ms  swap=63ms
```

반대로 다음 경로는 대체로 빠르다.

- 터치 down → 축 잠금: 대체로 2~20ms
- scrolling tree immediate layer commit: 대체로 0~1ms
- synchronous scroll reason bypass: 이번 로그에서 0

즉 현재 주원인은 앱 이벤트 수집 속도가 아니라 WebCore compositor frame 안의 paint/updateScene 및 일부 swap이다.

## 6. 왜 화면 로딩과 스크롤이 분리되지 않는가

현재 smooth-first는 다음까지 수행한다.

- 직접 스크롤 상태를 RAM 파일로 전달
- scrolling thread layer commit을 즉시 반영
- 직접 스크롤 중 일부 tile upload 제한
- 기존 tile 보존 및 지연 upload 재예약

하지만 `ThreadedCompositor::renderLayerTree()`의 한 프레임 안에서 다음이 계속 실행된다.

```text
direct layer position 반영
-> scene/update 상태 처리
-> paint
-> swap
```

따라서 layer 위치는 즉시 바뀌어도 같은 프레임의 paint가 60ms 걸리면 화면은 60ms 동안 갱신되지 않는다. 이름은 smooth-first지만 아직 “compositor-only async scroll”은 아니다.

사용자가 원하는 방식은 다음과 같아야 한다.

```text
터치·관성 스크롤 중
  기존 layer/tile 위치만 즉시 이동
  paint·tile update는 보류하고 병합
  미렌더 영역은 흰색 허용

손을 놓은 뒤
  프레임마다 제한된 paint/tile batch만 처리
  새 visible tile 준비 전 기존 tile 유지
```

이 최종 분리는 WebCore/WPE 재빌드가 필요하다.

## 7. 회귀가 사전 검증에서 발견되지 않은 이유

1. P0/P1은 사용자 조작 없이 FCP/loadEvent를 측정하는 범위였다.
2. P2는 메모리 soak, P3는 네트워크/load, P4는 DSO 크기·ABI·FCP/load만 확인했다.
3. 최종 보고서에도 터치 후보와 scroll FPS는 물리 조작 필요 항목으로 남겨 뒀다.
4. 그런데 P4는 모든 WebCore/JSC 코드를 다시 스케줄링하는 전역 변경이었다.
5. 전역 변경을 채택하면서 scroll p95/p99를 release gate로 넣지 않아, 로딩 수치는 비열화인데 스크롤 tail만 나빠지는 경우를 걸러내지 못했다.

따라서 이는 “빌드가 잘못됐다”기보다 **검증 지표가 load 중심으로 치우친 문제**다.

## 8. 원인별 신뢰도

| 후보 | 신뢰도 | 근거 |
|---|---|---|
| active scroll 중 paint/updateScene이 같이 실행 | **확정** | 현재 phase timing에서 paint 50~95ms 반복 |
| progressive FCP가 로딩 중 병목을 일찍 노출 | **확정** | FCP 4.802s, load 14.673s |
| 2px에서 가로축 오분류 | **확정** | 실제 axis-lock 로그 다수 |
| P4 cc1 cortex-a15 tune / code layout 회귀 | **강한 후보** | 유일한 P0~P5 전역 hot-code 변경, scroll A/B 누락 |
| GPU fence/drain 0으로 swap tail 증가 | **조건부 후보** | b35의 fence4/drain16보다 현재 swap tail이 큼. 단 P0 직전 동일 조건 비교가 아님 |
| JSC RAM 768 | 낮음 | RAM 압박 없음, P1 load A/B는 소폭 개선 |
| P2 메모리 경로 | 매우 낮음 | opt-in off |
| P3 Soup/cache | 매우 낮음 | override 없음, 기본값 전후 동일 |
| P5 PGO | 불가 | 적용되지 않음 |
| 진단 로그만의 영향 | 보조 | 진단은 오버헤드를 더하지만 50~126ms stall 전체를 설명하지 못함 |

## 9. 가장 싼 확정 절차

### A. P4 묶음 A/B — WPE 재빌드 없이 가능

목표는 최신 앱·동일 설정·동일 진단으로 엔진만 바꾸는 것이다.

1. 현재 앱 HEAD를 사용한다.
2. A BAR는 기존 B51 P2 엔진으로 조립한다.
3. B BAR는 기존 B54 P234 엔진으로 조립한다.
4. 둘 다 새롭고 서로 분리된 runtime/staging named volume을 사용한다.
5. bind mount를 사용하지 않는다.
6. 동일 네이버 진입 시점에 사용자가 같은 세로 드래그를 수행한다.
7. gesture FPS 중앙값, paint p95, swap p95, total p95를 비교한다.

이 비교는 기존 엔진 artifact를 재사용하므로 WPE 5,771개 전체 재컴파일이 필요 없다. 앱/BAR 조립과 설치만 필요하다.

판정:

- B51이 명확히 부드러우면 P4 묶음 회귀가 확인된다.
- 차이가 없으면 P4보다 progressive exposure와 기존 compositor 구조가 주원인이다.
- P4 묶음이 원인으로 확인된 뒤 `gc-sections`와 `cortex-a15 tune`을 분리하려면 추가 엔진 빌드가 필요할 수 있다.

### B. GPU backpressure 설정 A/B — 빌드 불필요

현재:

```text
gpu-fence=0
upload-budget=0
```

첫 시험은 fence를 그대로 두고 upload drain만 복구한다.

```text
gpu-fence=0
upload-budget=16777216
```

swap p95/max가 줄고 paint가 그대로라면 GPU queue tail에 효과가 있는 것이다. 그 다음에만 `gpu-fence=4`를 별도 시험한다. 두 값을 동시에 바꾸면 원인을 구분할 수 없다.

### C. 터치 축 판정 — 앱-only

8px dead zone을 되살리는 방식은 피한다.

- 2px에서 compositor 우선권은 즉시 예약
- 축 확정만 2개 샘플 또는 누적 6px까지 보류
- 축을 정하면 touch-down부터 누적 이동량을 전부 재생

이렇게 하면 초기 움직임을 잃지 않으면서 2~4px 노이즈의 가로 오분류를 줄일 수 있다.

### D. 최종 compositor 분리 — WPE/WebCore 재빌드

P4 A/B와 GPU 설정 A/B 후에도 paint stall이 남으면 다음 엔진 패치를 적용한다.

1. direct-scroll active 상태의 render pass를 layer-only로 제한
2. non-critical scene state와 tile update를 coalesce
3. retained coverage가 있으면 paint를 다음 프레임으로 연기
4. coverage가 없을 때만 emergency visible tile 1개 허용
5. release/settle 시 프레임당 bounded batch로 따라잡기
6. 새 visible tile 업로드 전 기존 tile 제거 금지

## 10. 권장 실행 순서

| 순서 | 작업 | 비용 | 사용자 조작 |
|---:|---|---|---|
| 1 | 앱 재실행으로 임시 진단 OFF 적용 | 설정 | 없음 |
| 2 | 최신 앱 + B51 엔진 / 최신 앱 + B54 엔진 BAR-only A/B 준비 | 앱/BAR only | 설치 후 동일 드래그 필요 |
| 3 | P4 엔진 A/B 스크롤 측정 | 기존 외부 라이브러리 재사용 | 필요 |
| 4 | upload-budget 0 vs 16MB A/B | 설정값 | 필요 |
| 5 | 2px early priority 유지 + 축 판정 보정 | 앱-only | 클릭·세로·가로 검증 필요 |
| 6 | layer-only direct compositor 패치 | WPE/WebCore 빌드 | 최종 스크롤 검증 필요 |

## 11. 현재 진단 상태

분석용으로 잠시 켰던 값:

- `app-diagnostics=on`
- `startup-timing=on`
- `diagnostic-trace=on`
- `keep-awake=on`

로그 보존 후 `/accounts/1000/shared/misc/BB10Browser44/settings.conf`는 진단 전 백업으로 복원했다.

현재 설정 파일은 다음이 off다.

- `app-diagnostics`
- `startup-timing`
- `diagnostic-trace`
- `performance-probe`
- `dom-probe`
- `network-trace`
- `webkit-ipc-trace`

설정은 다음 앱 실행부터 적용된다. 진단을 켠 상태로 이미 실행 중인 프로세스는 종료할 때까지 기존 in-memory 값을 유지할 수 있다.

## 12. 관련 파일과 커밋

앱:

- `main.c`
- `config/settings.conf`
- `tools/device/profiles/p1-optimized.conf`
- `tools/device/profiles/touch-response-candidate.conf`
- `docs/P0_P1_REMOTE_RESULTS_20260715.md`
- `docs/WPE2444_P2_P5_AUTOMATED_CLOSEOUT_20260715.md`
- `docs/WPE2444_P2_P5_CLOSEOUT_VERIFICATION_20260715.md`

엔진:

- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/patch-wpe2444-p2-memory.sh`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/patch-wpe2444-p3-network-cache.sh`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/qnx-clang17-toolchain.cmake`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/clang17/qnx-clang17-driver.sh`

핵심 커밋:

- 앱 P0 시작 전: `73a9c82`
- 앱 P0 시작: `5ee5121`
- P1 결과: `cfeac43`
- 통합 설정/P2-P3 프로필: `627ab69`
- 물리 터치 후보: `81e00be`
- P2~P5 종료 보고: `6e1eff1`
- progressive first-paint: `1011f19`, `197d8eb`
- 엔진 P0~P4 전 기준: `993115b`
- 엔진 통합 P2/P3/P4: `cc86c0a`, 최종 `47dd414`

## 13. 한 줄 결론

**P0~P5 전체를 되돌릴 이유는 없다. 먼저 기존 B51/B54 엔진을 최신 동일 앱에 넣어 P4만 BAR-only로 A/B하고, P4가 아니면 현재 로그가 가리키는 layer-only compositor 분리를 진행하는 것이 비용과 정확도 면에서 가장 낫다.**


---

## 14. [추가 2026-07-15 저녁] 층화 재검증 — §5.2 표의 교정

§5.2 비교는 로딩 중/후 표본을 섞었다. b35는 커버가 load-finished까지 있어 모든 표본이
로드 후였고, 현재 b50은 progressive 때문에 로딩 중 표본이 섞인다. 같은 로그를
NAV_LOAD_FINISHED(t_ms=248514885) 기준으로 층화한 결과
(도구: `tools/device/analyze-scroll-diag.py`):

| 층 | 표본 | total med/p95 | paint med/p95/max | swap med/p95/max |
|---|---:|---|---|---|
| b50 로딩 중 | 32 | 40/81 | **32/69/78** | 3/18/25 |
| b50 로드 후 | 37 | 27/43 | **20/35/95** | 3/**28/63** |
| b35 로드 후 | 36 | 28/45 | **20/30/50** | 3/**18/19** |
| b35 로딩 중 | 7 | 24/28 | 21/23/23 | 3/9/9 |

### 교정된 결론

1. **§5.2의 paint 악화(30→68 p95)는 전부 로딩 중 표본에서 온다.** 로드 후끼리 비교하면
   paint med 20=20, p95 30→35로 통계적으로 동일. **§8의 "P4 강한 후보" 판정은 기각한다**
   — P4 엔진은 로드 후 paint를 느리게 하지 않았다. §9.A의 B51/B54 엔진 A/B는
   불필요해졌다 (swap A/B가 실패로 남을 때만 재고).
2. **swap tail 회귀는 층화 후에도 남는다** (로드 후 p95 18→28, max 19→63).
   §9.B(upload-budget=16MB 복원)가 1순위 물리 테스트로 승격된다.
3. 체감 회귀의 주성분 = progressive가 사용자를 "paint가 2배 느린 로딩 구간"에 노출한 것
   (§1.3과 일치) + 실재하는 swap tail + 터치 축 오분류(§4.2).
4. touch MOVE→다음 slow-frame 종료 tail join: n=13 med=56 p95=150 max=173ms —
   로딩 중 스크롤에서 사용자가 느끼는 반응 지연의 정량치.

### 갱신된 실행 순서 (§10 대체)

| 순서 | 작업 | 비용 |
|---:|---|---|
| 1 | upload-budget=16MB A/B (`scroll-diag-drain16.conf`) | 설정 |
| 2 | 터치 축 보정 검증 (b58 앱: `touch-axis-min-px=6`, 기본 활성) | 앱 빌드 완료 후 설치 |
| 3 | (선택) B54 재설치 — progressive 유무 체감 비교 겸 rollback 리허설 | 설치 1회 |
| 4 | band128 / loading33 / prepaint2 개별 A/B | 설정 |
| 5 | ~~B51 vs B54 엔진 A/B~~ — 층화로 기각. swap A/B 실패 시에만 부활 | — |
| 6 | layer-only compositor 분리 — 1~4 소진 후에도 로딩 중 paint가 문제로 남으면 | 엔진 빌드 |
