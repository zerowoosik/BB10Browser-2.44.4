# WPE 2.44.4 ARM JIT 검증 및 JS/DOM 최적화 인수인계

작성일: 2026-07-26 KST  
대상 앱: `BB10Browser44`  
대상 엔진: WPE WebKit 2.44.4 / JavaScriptCore / QNX ARMv7 softfp  
문서 목적: 새 Codex 채팅에서 현재 상태를 다시 추측하지 않고 JIT 검증, 프로파일링,
JS/DOM 최적화 및 allocator A/B를 이어서 진행하기 위한 단일 인수인계 문서

## 1. 이 문서의 범위와 시점

이 문서는 다음 작업을 정리한다.

- Claude가 작성한 ARM JIT/자식 프로세스 기동 문서와 관련 패치 전체 검토
- 앱/엔진 Git 계보, 빌드 매니페스트, 바이너리 심볼 및 런타임 로그 교차 검증
- B133 ARM JIT, B134 softfp ABI, B135 Sampling Profiler 결과 검토
- 2026-07-26 완료된 JIT Off/Baseline Naver 비교 재검증
- JIT가 실제로 동작하지만 페이지 로딩은 느려진 이유 분석
- 앞으로 JS 실행, DOM/style/layout 및 입력 반응을 개선할 현실적인 순서
- 프로파일러 마무리와 mimalloc A/B의 진행 조건

검증 중 Claude가 실기기를 사용하고 있었으므로 Codex는 기기 실행·종료·터치·설정
변경을 중단하고 Mac/Windows의 코드, 산출물과 이미 생성된 로그만 읽었다.

설치 상태와 공유 설정은 이후 Claude 작업으로 바뀔 수 있다. 따라서 이 문서의
“설치 상태”는 반드시 기록 시점의 스냅샷으로 취급하고 새 채팅에서 다시 확인해야 한다.

## 2. 작업 경계와 경로

### 2.1 프로젝트

```text
Mac 앱:
/Users/zerowoo6/blackberry/dev/BB10Browser44

Mac 엔진/도구:
/Users/zerowoo6/blackberry/dev/BB10Browser_2444

Windows 앱/빌드:
C:\bb10dev\BB10Browser44

Windows 엔진/도구:
C:\bb10dev\BB10Browser_2444
```

### 2.2 연결

```text
Windows 기본:
WOOSIK@192.168.0.9

Windows SSH key:
/Users/zerowoo6/blackberry/dev/bb10_build_ed25519

BB10 USB root SSH:
root@169.254.0.1
```

Tailscale 주소는 사용자가 명시했을 때만 사용한다. 기기를 다른 채팅이나 Claude가
조작 중이면 먼저 사용자에게 확인하고, 동시에 앱 실행·종료·설정 변경을 하지 않는다.

### 2.3 절대 유지할 사용자 요구

- 2.40.5와 2.42.5 프로젝트, Docker 이미지·컨테이너·volume을 건드리지 않는다.
- 2.44.4의 모든 새 엔진 실험은 별도 source/build/ccache/artifact named volume을 쓴다.
- 엔진 빌드에 host bind mount를 사용하지 않는다.
- PGO는 사용자 요청에 따라 진행하지 않는다.
- 같은 기능을 수정하다 재빌드하는 재시도에서는 build number를 다시 올리지 않는다.
- 최종 기능 빌드는 Debug/Release build number를 동일하게 맞춘다.
- 기능 설정은 Debug/Release가 같아야 하며, 진단만 Debug에서 켠다.
- 최종 빌드 요청이면 특별한 지시가 없는 한 Debug와 Release를 모두 빌드·설치한다.
- BB10 작업에서 live sub-agent는 최대 50개이며, 요청이 없으면 sub-agent를 만들지 않는다.

## 3. 검증 당시 Git 상태

2026-07-26 09:38 KST 이후 확인한 상태:

```text
앱 HEAD:
21e6f5bd6299f38a62d498786ca2c262f46a9c5b
21e6f5b feat: B136 sampling-profiler switch and child preload knob

엔진/도구 HEAD:
bbdee090d3466eabc3325929c3b1bdf8fdfa466d
bbdee09 Fix nm library path in sampling-profiler verification
```

앱과 엔진 worktree는 확인 시점에 tracked/untracked 변경 없이 clean이었다. 다만 다른
채팅이 작업 중일 수 있으므로 새 작업 전 반드시 `git status`, `git log -1`, Mac/Windows
HEAD 일치 여부를 다시 확인한다.

주요 앱 커밋:

```text
21e6f5b B136 Sampling Profiler 스위치 + WPE child LD_PRELOAD 노브
48d1066 JIT이 실제 페이지에서 느린 이유/Naver breakdown/B135 상태 문서화
4c25d39 B135 Sampling Profiler 엔진 BAR 계보
1f78121 B134 softfp JIT 결과 문서화
91a805f B134 softfp JIT ABI 엔진 연결
ff00e29 B133 ARM JIT/launch failure 문서화
cd1d84f B133 ARM JIT 엔진 BAR 연결 및 심볼 검증
```

## 4. 검토한 자료

주 문서:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/docs/
WPE2444_ARM_JIT_AND_LAUNCH_FAILURE_B133_20260725.md
```

검토한 엔진 패치:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/
patch-wpe2444-qnx-arm-jit-gate-v1.sh
patch-wpe2444-qnx-launch-failure-v1.sh
patch-wpe2444-qnx-softfp-jit-abi-v1.sh
patch-wpe2444-qnx-flat-shm-cache-v1.sh
patch-wpe2444-qnx-messageport-dispatch-v1.sh
patch-wpe2444-qnx-short-digest-v1.sh
patch-wpe2444-qnx-worker-microtask-fairness-v1.sh
```

최근 JIT tier A/B 원자료:

```text
C:\bb10dev\BB10Browser44\.device\site-tests\
20260726-091038-423cf745-tier-bl1
20260726-091222-b4b5609e-tier-off1
20260726-091408-f70fa8be-tier-bl2
```

각 폴더의 `result.json`, `timing.log`, `child.stderr.log`,
`settings.test.conf`를 서로 대조했다.

## 5. JIT 계보 최종 판정

### 5.1 B132 이전 “JIT ON”은 실제 JIT가 아니었다

이 주장은 확인됐다.

- CMake에는 `ENABLE_JIT=ON`, `ENABLE_DFG_JIT=ON`이 기록돼 있었다.
- 그러나 32-bit `JSVALUE32_64`의 upstream `PlatformEnable.h` 조건은
  Linux hardfp ARM만 허용했고 QNX softfp는 마지막에 JIT를 강제로 0으로 만들었다.
- 기존 엔진 바이너리는 JSC JIT 심볼 0개, DFG 심볼 0개였고 LLInt만 있었다.
- 과거 검증은 `ARMv7Assembler`, `ExecutableAllocator`, `JITCode` 문자열 존재만
  검사했는데 이 문자열은 LLInt-only 빌드에도 있어 거짓 양성이었다.

따라서 B132와 그 이전의 “JIT 성능 측정”은 실제로는 LLInt-only 측정이었다.

### 5.2 B133부터 Baseline/DFG가 실제로 포함됐다

이 주장도 확인됐다.

- `PlatformEnable.h`의 32-bit ARM 조건에 QNX가 들어갔다.
- 엔진에서 JIT 심볼 약 321개, DFG 심볼 약 1,966~1,967개, LLInt 심볼 12개가 측정됐다.
- 런타임 compile report에는 실제 Baseline/DFG 함수 컴파일이 기록됐다.
- DFG hot loop가 LLInt보다 수배 빨라진 결과는 설정 문자열만 바꾼 것으로 만들 수 없다.

즉 B133/B134 Debug에서 JIT가 실제 실행되는 것은 확정이다.

### 5.3 B133 DFG는 softfp ABI 때문에 오답이었다

B133의 DFG 산술 오답 원인 분석은 타당하다.

- upstream ARMv7 JIT의 일부 C call 경계가 hardfp를 가정했다.
- BB10/QNX 사용자 공간과 현재 dependency는 softfp ABI다.
- double 인자와 반환값이 d0/d1 계열 FPR이 아니라 r0/r1 등 GPR pair를 통해야 한다.
- Baseline은 주로 EncodedJSValue GPR pair 경로를 사용해 통과했으나 DFG의 일부
  C helper 경계에서 값이 틀어졌다.

### 5.4 B134 softfp 패치는 확인된 테스트 경로를 고쳤다

B134의 패치는 다음을 수행한다.

- double 인자를 even-aligned GPR pair로 전달
- softfp double 반환값을 r0/r1에서 FPR destination으로 이동
- DFG 테스트에서 LLInt와 동일한 결과를 회복

단, 문서의 “정확도 해결됨”은 범위가 너무 넓다. 현재 증거는 custom
double/int/string/hash 테스트가 통과했다는 뜻이며, JavaScriptCore 전체 테스트와
모든 DFG C helper 경계를 검증한 것은 아니다. Release 기본으로 채택하기 전 더 넓은
정확성·장시간 웹앱 검증이 필요하다.

### 5.5 현재 제품 기본은 JIT Off가 맞다

검증 당시 실기기의 공유 설정은 다음이었다.

```text
jsc-jit=off
jsc-concurrent-jit=on
jsc-ram=768
```

`jsc-jit=off`이면 concurrent JIT도 실제 런타임에서 비활성화된다.

주의: 패키지 기본값은 현재도 다음과 같다.

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/config/settings.conf
jsc-jit=dfg
```

따라서 실기기 공유 설정이 삭제되면 B134 이상 JIT 엔진에서는 DFG가 다시 기본으로
켜질 수 있다. 제품 안전 기본을 Off로 결정했다면 패키지 기본값과 main.c의 compiled
fallback도 `off`로 맞춰야 한다.

## 6. B134 DFG 결과

### 6.1 custom hot-loop 중앙값

| 티어 | double | integer | string/allocation |
|---|---:|---:|---:|
| JIT Off | 978ms | 3,672ms | 571ms |
| DFG | 305ms | 476ms | 745ms |

해석:

- 반복 double 연산: DFG 약 3.2배
- 반복 integer 연산: DFG 약 7.7배
- 문자열·할당 중심 작업: DFG가 약 23% 느림

따라서 “JIT 자체가 작동하지 않는다”가 아니라, hot arithmetic에는 매우 잘 작동하지만
할당·DOM·문자열 및 첫 실행 비용에는 도움이 없거나 악화될 수 있다는 결과다.

### 6.2 Naver DFG 비교

순서 교대 측정에서 JIT Off 대비 DFG의 commit→load-finished가 대략 12~19초
느렸다. 표본이 작고 live Naver 네트워크 편차가 있으나 모든 유효 pair에서 DFG가
빠르지 않았다.

이 측정은 Debug compile report와 진단이 켜진 상태이므로 “정확히 30~40% 느리다”를
제품 성능 수치로 단정하면 안 된다. 다만 현재 기본 DFG 채택을 정당화할 증거는 없다.

## 7. 2026-07-26 Baseline/Off 완료 결과

### 7.1 원자료

| 실행 | 티어 | FCP | loadEvent | NAV load-finished |
|---|---|---:|---:|---:|
| tier-bl1 | Baseline | 5.006초 | 14.633초 | 14.756초 |
| tier-off1 | Off | 4.069초 | 11.988초 | 12.151초 |
| tier-bl2 | Baseline | 4.762초 | 13.968초 | 14.109초 |

Baseline 두 회 평균:

```text
FCP             4.884초
loadEvent      14.301초
load-finished  14.433초
```

Off 한 회 대비:

```text
FCP             +0.815초, 약 +20.0%
loadEvent       +2.313초, 약 +19.3%
load-finished   +2.282초, 약 +18.8%
```

### 7.2 Baseline이 실제 실행된 증거

```text
tier-bl1: Baseline compile log 622줄, 보고된 합계 약 775.543ms
tier-bl2: Baseline compile log 612줄, 보고된 합계 약 676.815ms
tier-off1: Baseline compile log 0줄
```

런타임 게이트도 다음과 일치했다.

```text
Baseline:
JSC_CONFIG baseline=1 dfg=0

Off:
JSC_CONFIG baseline=0 dfg=0
```

### 7.3 메모리와 계측 오염

`NAV_START` 부근의 여유 RAM:

```text
Baseline 평균: 약 872MB
Off:           약 966MB
차이:          약 -94MB
```

child stderr 크기:

```text
Baseline: 약 92~94KB
Off:      약 8KB
```

Debug가 `jsc-compile-report`와 여러 진단을 강제해 Baseline 실행에 컴파일 리포트
문자열 생성과 로그 출력 비용이 추가됐다. 보고된 컴파일 시간만 약 0.68~0.78초다.
따라서 약 19~20%라는 수치는 깨끗한 production A/B가 아니다.

그럼에도 다음 결론은 유효하다.

- Baseline은 실제로 실행됐다.
- 이 테스트에서는 Off보다 빠르지 않았다.
- 계측 오버헤드를 빼도 “명확한 승자”라고 볼 근거가 없다.
- 제품 기본값은 계속 Off가 안전하다.

## 8. JIT이 켜졌는데 더 느린 이유

JIT은 무료 가속기가 아니라 먼저 관찰하고 기계어로 번역한 뒤, 같은 코드가 충분히
반복될 때 번역 비용을 회수하는 tiering 시스템이다.

이번 기기와 사이트에서 느려진 주요 이유:

1. **짧게 한 번 실행되는 함수가 많다.**  
   Naver 초기 로딩은 작은 모듈 초기화, hydration, event handler 등록처럼 한 번
   실행되는 함수가 많다. Baseline만 켜도 600개 이상을 컴파일했지만 다시 충분히
   실행되지 않아 비용을 회수하지 못했다.

2. **MSM8960은 dual-core다.**  
   WebProcess main thread, Nicosia paint, Worker, NetworkProcess와 JIT compilation이
   두 코어를 나눠 쓴다. DFG concurrent compilation은 다른 중요한 작업의 CPU 시간을
   빼앗을 수 있다.

3. **메모리와 cache footprint가 증가했다.**  
   JIT code, profiling metadata, inline cache, compilation IR 때문에 Baseline에서도
   여유 RAM이 약 94MB 낮았다. OOM 수준은 아니지만 메모리 대역폭, CPU cache와 GC
   압력에는 불리하다.

4. **페이지 병목의 상당 부분은 JIT 대상이 아니다.**  
   HTML 파싱, DOM mutation, style recalculation, layout, 이미지 디코드, paint 및
   compositor scheduling은 JS 산술 JIT만으로 빨라지지 않는다.

5. **Debug compile report가 추가 비용을 만들었다.**  
   이 오버헤드는 차이의 일부일 뿐 전체 2초 이상 차이를 모두 설명하지는 않는다.

따라서 “JIT 포팅 실패”가 아니라 “실제 JIT가 실행됐지만 해당 cold-load workload가
번역 비용을 회수하지 못했다”가 현재 가장 정확한 설명이다.

## 9. 과장하거나 확정하면 안 되는 결론

### 9.1 “JS 실행은 병목에서 완전히 배제됐다”

너무 강한 표현이다.

DFG hot-loop 실험이 반증한 것은 “느림의 대부분이 반복 산술 JS이고 DFG만 켜면
해결된다”라는 가설이다. 다음은 여전히 JS/JSC 비용이다.

- JS source parsing
- bytecode generation
- LLInt/Baseline 실행
- built-in과 DOM binding 호출
- 문자열·객체·배열 할당
- GC
- Promise/microtask와 Worker dispatch

### 9.2 “네트워크 gap 70%는 전부 CPU 사용 시간”

ResourceTiming에서 네트워크 요청이 없던 시간은 순수 CPU busy time과 동일하지 않다.
timer 대기, main-thread queue, layout/paint scheduling, 비동기 dependency 대기,
compositor와 Worker 진행도 포함될 수 있다. native/WebCore phase 계측이 필요하다.

### 9.3 “B134로 모든 DFG 정확도가 해결됐다”

검증된 테스트 경로는 통과했지만 전체 JSC correctness suite와 실제 장시간 사이트의
모든 C helper 경계가 검증된 것은 아니다.

## 10. Launch-failure 패치 검토

정적 코드상 패치 방향은 타당하다.

- WebProcess identifier가 invalid면 crash recovery 경로로 전환
- NetworkProcess identifier가 invalid면 termination recovery 경로로 전환
- 이전 fatal `g_error` 대신 warning/recovery로 처리

그러나 해당 graceful failure 분기가 실기기에서 의도적으로 재현돼 끝까지 실행된
증거는 부족하다. “자식이 즉시 죽은 것이 확정된 유일 원인”보다는 “코드와 당시 로그에
가장 잘 맞는 고신뢰 원인”으로 표현하는 것이 안전하다.

ProcessProviderLibWPE 실패 경로의 client FD ownership도 libwpe가 소유권을 가져가는지
별도 확인할 필요가 있다. 소유권이 이전되지 않는 실패라면 client FD가 남을 가능성이
있다. 현재는 가능성이지 확인된 leak은 아니다.

## 11. B135/B136 Sampling Profiler 상태

### 11.1 B135

- `ENABLE_SAMPLING_PROFILER=ON` 엔진이 별도 계보로 빌드됨
- JIT/softfp/launch 패치 계보 유지
- 엔진 증가량은 약 56KB
- B135 시점에는 앱 runtime switch와 확실한 dump 경로가 없었음

### 11.2 B136

B136 앱 커밋 `21e6f5b`는 다음을 추가했다.

```text
sampling-profiler.txt
JSC_useSamplingProfiler=true
JSC_samplingProfilerPath=/dev/shmem

wpe-preload.txt
LD_PRELOAD=<absolute path>
```

프로파일러 기본값은 Off다. 출력 파일명의 `JSCSampilingProfile-*` 오탈자는 upstream
파일명일 수 있으므로 실제 생성 파일을 wildcard로 확인해야 한다.

### 11.3 아직 확인해야 할 dump 문제

B136 주석은 VM의 atexit dump에 의존한다. 일반적인 SIGTERM의 기본 종료는 C atexit
handler 실행을 보장하지 않는다. WPE child가 SIGTERM을 받아 정상 `exit()`로
정리되는지 실측하지 않았다면 dump가 없을 수 있다.

따라서 다음 중 하나를 검증해야 한다.

- site-test가 WebProcess에 정상 종료 IPC를 보내 VM을 소멸시킴
- WebProcess SIGTERM handler가 실제 `exit()` 경로를 사용함
- 명시적인 periodic/manual sampling dump hook 추가

프로파일러 활성 로그만으로 완료 판정하지 말고 `/dev/shmem`에 non-empty report가
생기고 함수/sample이 들어 있는지 확인한다.

### 11.4 Sampling Profiler가 알려주지 않는 것

JSC Sampling Profiler는 주로 JS 실행 stack과 JIT tier의 시간을 보는 도구다.
다음 native 병목을 직접 증명하는 malloc/WebCore profiler는 아니다.

- libc `malloc/free`
- WebCore DOM node allocation
- style/layout C++ 함수
- image decoder
- Cairo/Nicosia raster
- GPU upload/compositor

DOM 및 allocator 판단에는 별도의 native phase timer, allocation counter 또는
native sampling이 필요하다.

### 11.5 B136 `wpe-preload` 주의

현재 코드는 absolute path이고 readable이면 WPE child에 `LD_PRELOAD`를 전달한다.
진단용이라고 주석은 적혀 있지만 Release compile guard나 허용 directory 제한은
코드에서 확인되지 않았다.

제품 적용 전 권장:

- Debug 또는 명시적 experimental profile에서만 허용
- app/native 또는 `/dev/shmem`의 검증된 파일만 allowlist
- candidate library SHA-256/SONAME/ABI 기록
- 설정이 없으면 반드시 `LD_PRELOAD` 제거
- Release 기본값은 항상 미설정

## 12. 프로파일러 → mimalloc A/B 판정

진행 순서는 타당하지만 자동으로 이어 붙이면 안 된다.

### 12.1 진행 가능한 순서

1. Sampling Profiler switch와 실제 dump를 완성
2. 먼저 `jsc-jit=off`로 Naver/Telegram profile 수집
3. 필요하면 동일 workload를 Baseline으로 한 번 더 수집
4. JS hot path와 native/DOM 구간을 분리
5. allocator 병목을 보여주는 별도 계측을 추가
6. 그 뒤 mimalloc을 격리된 A/B artifact로 시험

### 12.2 mimalloc은 실험으로만 진행

현재 단계에서 mimalloc을 제품 기본으로 채택하면 안 된다.

확인할 위험:

- QNX mmap/mprotect/page size/TLS 포팅
- QNX dynamic linker의 symbol preemption
- libc/다른 DSO가 할당한 포인터를 mimalloc에서 free하는 교차 allocator 문제
- 반대 방향의 cross-allocator free
- UI/Web/Network child 사이 allocator 정책 불일치
- aligned allocation과 기존 SLP/SIGBUS 수술 경로
- 장시간 fragment, memory pressure, child relaunch

별도 named source/build/ccache/artifact volume과 즉시 롤백 가능한 BAR가 필요하다.
첫 시험은 WPEWebProcess 범위로 제한하고, 모든 child에 한꺼번에 적용하지 않는 편이
안전하다.

## 13. 앞으로 JS/DOM을 더 빠르게 할 현실적인 방법

### 13.1 최우선: JS와 WebCore 병목을 분리

두 종류의 계측을 함께 써야 한다.

```text
JSC Sampling Profiler:
JS 함수, LLInt/Baseline/DFG, Promise/microtask hot path

WebCore/native phase telemetry:
HTML parse, script evaluate, style recalc, layout, image decode,
paint/raster, GC, main-thread queue, first presented frame
```

JSC profile만 보고 DOM이나 allocator 결론을 내리지 않는다.

### 13.2 Hot-only JIT

전역 DFG보다 가능성이 높다.

- DFG 기본 Off
- Baseline warm-up threshold를 높여 one-shot 함수 컴파일 억제
- 1,000 → 2,000 → 4,000처럼 한 값씩 A/B
- Naver cold load와 Telegram 2~5분 사용을 서로 다른 metric으로 판단
- compile report는 진단 실행에서만 사용하고 성능 실행에서는 완전히 Off

목표는 초기 페이지의 600개 이상 Baseline 컴파일을 크게 줄이고, 오랫동안 반복되는
웹앱 함수만 tier-up시키는 것이다.

사이트 이동 중 JSC 옵션을 즉시 바꾸는 것은 기존 VM에 안전하게 적용된다고 가정하면
안 된다. 먼저 session/profile 단위로 시험하고, per-site 적용은 WebProcess 재생성
비용까지 포함해 설계한다.

### 13.3 RegExp JIT 독립 시험

과거 RegExp JIT A/B는 엔진 자체에 JIT code가 없던 계보라 판정 가치가 낮다.
B134 이상 엔진에서 다시 시험할 가치는 있다.

현재 앱 코드는 `jit_on && regexp_jit`일 때만 RegExp JIT를 켜므로 일반 Baseline 비용을
피한 “regexp-only” 모드는 없다. JSC가 `useJIT=false`,
`useRegExpJIT=true` 조합을 허용하는지 microbenchmark와 정확성 테스트로 먼저
검증하고, 가능하면 별도 모드로 만든다.

### 13.4 DOM/style/layout update 병합

실제 체감 개선 가능성이 큰 WebCore 작업이다.

- 로딩 중 반복 `scheduleRenderingUpdate`를 frame boundary 기준으로 coalesce
- style/layout을 한 frame에 여러 번 실행하지 않도록 중복 invalidation 병합
- user input과 visible damage를 최우선
- 화면 밖 image decode/raster/prepaint는 입력 중 지연
- 입력이 끝나면 loading throughput을 즉시 복구
- visible text/caret paint는 억제하지 않음

JS가 DOM을 20번 바꿀 때 layout을 20번 하는 대신 한 frame에서 한 번 계산하도록
만드는 방향이다. 절대 load time과 입력 반응 모두 개선될 수 있다.

### 13.5 사이트별 경량화

전체 엔진을 빠르게 만드는 것보다 실행할 작업을 줄이는 방식이 더 큰 이득을 낼 수 있다.

- 광고·분석·추적 스크립트 선별 차단
- 필요 없는 widget과 웹폰트 차단
- 화면 밖 이미지와 animation 지연
- Naver/Telegram별 호환성을 보존하는 최소 rule만 적용
- site update 때 깨지지 않도록 rule version과 rollback 유지

현재 content filter와 webfont filter는 이미 On이다. 전체 공개 필터를 무작정 확대하지
말고 waterfall/profile에서 비용이 큰 nonessential origin과 script만 추가한다.

### 13.6 캐시와 코드 재사용

패키지 설정에는 다음이 들어 있다.

```text
ram-http-cache=on
ram-http-cache-limit-mb=192
memory-resource-cache-mb=128
page-cache=on
```

확인할 사항:

- 192MB RAM HTTP cache가 실제 NetworkProcess session에 적용되는지
- 128MB resource cache가 WebCore memory cache까지 실제 소비되는지
- 동일 WebProcess/VM에서 JSC CodeCache가 재사용되는지
- Page Cache 복원과 일반 reload를 구분해 측정하는지

RAM HTTP cache는 첫 방문의 JS 실행을 빠르게 하지는 않지만 대형 JS/CSS의 재다운로드를
줄인다. persistent eMMC cache는 과거 reset/page I/O 위험 때문에 별도 안전성 검증
없이 켜지 않는다.

### 13.7 입력과 Worker scheduling

키보드·터치·트랙패드 이벤트가 들어오면 짧은 interaction window를 두고:

- input/DOM event task 우선
- background timer/analytics/Worker 후순위
- offscreen raster와 image decode 지연
- visible text/caret tile 즉시 허용
- 종료 후 정상 loading 처리량 복구

를 적용한다.

Telegram처럼 Worker를 적극 사용하는 사이트는 main thread와 Worker 한 개가 두 코어를
나눠 쓰는 구성이 현실적이다. Worker 수를 무작정 늘리면 오히려 main thread와
메모리 대역폭을 경쟁한다.

### 13.8 엔진 빌드 후보

프로파일 근거가 생긴 뒤 한 항목씩 시험한다.

| 후보 | 기대 방향 | 위험/비용 |
|---|---|---|
| JSC target만 `-O3` | LLInt/JSC helper 개선 후보 | code size와 I-cache 회귀 |
| JSC runtime 일부 ARM mode | Thumb보다 실행 효율 개선 후보 | interworking, 크기, inline asm 검증 |
| 높은 Baseline threshold | cold compile 감소 | hot code tier-up 지연 |
| RegExp-only JIT | regex-heavy framework 개선 | runtime 조합 검증 필요 |
| 실제 WebCore resource cache 연결 | 재방문/동일 세션 개선 | engine consumer patch |
| mimalloc | native small allocation 개선 후보 | 높은 ABI/교차 free 위험 |
| bmalloc QNX 포팅 | 장기 allocator 개선 | 대형 R&D, VM/scavenger 포팅 |

다음은 현재 우선순위가 낮거나 제외한다.

- FTL JIT: ARM32 `JSVALUE32_64`에서 사용할 수 없음
- 전역 WebCore `-O3`: code size/I-cache 회귀 위험
- 무작정 CPU thread 증가: dual-core 경쟁과 발열
- GPU 자원 추가 확대: JS/DOM을 실행하지 않음
- 전역 SLP: 기존 QNX alignment SIGBUS 이력
- LTO/ThinLTO: 현재 mixed Clang/QNX GCC linker 구성과 부적합
- PGO: 사용자 요청으로 제외

## 14. 권장 실행 순서

### 단계 0: 안전 기본 정리

- 공유 설정뿐 아니라 패키지/compiled 기본 `jsc-jit=off`
- Sampling Profiler와 `LD_PRELOAD` 기본 Off
- 진단은 Debug 전용

### 단계 1: 프로파일러 완료

- B136 runtime switch가 child까지 전달되는지 확인
- `/dev/shmem/JSCSampilingProfile-*` non-empty dump 확인
- SIGTERM이 dump를 잃으면 explicit dump/normal shutdown 추가
- JIT Off Naver와 Telegram profile 수집

### 단계 2: WebCore/native 계측

- parse/script/style/layout/decode/paint/GC 시간을 RAM-only로 수집
- Release 성능 실행에서는 모두 Off
- “network gap = CPU” 같은 간접 추정 대신 phase를 직접 측정

### 단계 3: Hot-only JIT A/B

- Off
- Baseline default threshold
- Baseline high threshold 1~2개
- 필요할 때만 DFG high threshold
- RegExp-only 가능성 별도 microbenchmark

### 단계 4: DOM/update scheduling

- rendering update와 style/layout coalescing
- input/visible 우선, offscreen 작업 지연
- Naver load 중 터치/스크롤과 Telegram 입력으로 검증

### 단계 5: 사이트별 경량화와 cache truth

- profile에 잡힌 비핵심 JS만 선별 차단
- RAM HTTP/resource cache가 실제 backend에 적용됐는지 검증
- cold/warm/revisit를 구분

### 단계 6: 빌드 최적화

- JSC-only `-O3`
- JSC ARM mode probe
- allocator native 병목이 확인될 때만 mimalloc A/B

## 15. A/B 방법과 판정 기준

### 15.1 실행 조건

- 한 번에 변수 하나만 변경
- 최소 ABBA, 가능하면 각 profile 3~5회
- 첫 설치 직후 cold 이상치는 삭제하지 말고 별도 표기
- 동일 UA, filter, cache, zoom, start URL, 네트워크 조건
- 성능 A/B에서는 compile report, DOM dump, detailed trace를 Off
- Debug가 진단을 강제하면 release-like diagnostic-off 실험 BAR를 별도로 사용

### 15.2 서로 분리할 metric

```text
Cold page:
NAV_COMMIT, FCP/document-visual-ready, DOMContent, loadEvent

Long-lived web app:
2~5분 후 클릭/스크롤/채팅 전환, Worker RPC latency

Input:
event arrival, WPE dispatch, DOM input, first presented frame p50/p95/max

Memory/stability:
free RAM, WebProcess footprint, GC count/pause, temperature,
child relaunch, SIGBUS/SIGSEGV/EGL/FD growth
```

`loadEvent` 하나만으로 체감 속도를 판정하지 않는다.

### 15.3 중단 기준

- JS 정확성 차이
- Telegram/YouTube/Naver 기능 회귀
- 입력 p95 또는 visual-ready가 반복적으로 악화
- WebProcess relaunch/검은 화면/타일 손상
- 지속적인 FD 또는 memory 증가
- 장시간 발열 후 thermal throttling

## 16. 비용 대비 현재 우선순위

| 순위 | 작업 | 비용 |
|---|---|---|
| 1 | Sampling Profiler dump 완성 + JIT Off profile | 앱-only/진단 |
| 2 | WebCore phase 및 GC/allocation 계측 | WPE/JSC 진단 빌드 |
| 3 | 높은 Baseline threshold A/B | 설정 |
| 4 | RegExp-only 가능성 검증 | 설정 + 소규모 앱/JSC |
| 5 | DOM/style/layout update coalescing | WebCore 빌드 |
| 6 | 사이트별 비핵심 JS 경량화 | 앱-only |
| 7 | cache consumer truth 및 재사용 | 앱/WPE |
| 8 | JSC-only `-O3`/ARM mode | JSC 포함 전체 WPE 빌드 |
| 9 | mimalloc 격리 A/B | allocator 포팅 + WPE 빌드 |
| 10 | bmalloc QNX 포팅 | 장기 연구 |

전체 사이트에서 즉시 2배를 보장할 방법은 없다. 그러나 profile 기반으로 cold-load
중복 작업과 사이트별 비핵심 JS를 줄이고, 장시간 웹앱에는 hot-only JIT를 적용하면
Naver 첫 화면 및 Telegram 조작 체감에서 20~40% 수준의 개선 가능성은 남아 있다.
이는 목표 범위이지 보장된 측정값이 아니다.

## 17. 새 채팅이 가장 먼저 할 일

1. 이 문서와 아래 원문을 읽는다.
2. 앱/엔진 `git status`, `git log -1`, Mac/Windows HEAD를 확인한다.
3. 다른 채팅이나 Claude가 기기를 조작 중인지 사용자에게 확인한다.
4. B136 이후 커밋, BAR, 설치 상태와 공유 `settings.conf`를 다시 확인한다.
5. Sampling Profiler report가 실제 생성됐는지 확인한다.
6. report가 없다면 mimalloc로 넘어가지 말고 dump 경로부터 완성한다.
7. report가 있어도 JSC profile만으로 allocator 병목을 선언하지 않는다.
8. 모든 engine 실험은 2.44.4 전용 새 named volume, no bind mount로 진행한다.

새 채팅 시작용 요청 예시:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/docs/
WPE2444_JIT_VERIFICATION_JS_DOM_HANDOFF_20260726.md

이 문서를 전부 읽고 현재 Mac/Windows HEAD와 B136 이후 상태를 먼저 재검증해.
다른 작업자가 기기를 조작 중이면 기기는 건드리지 말고, Sampling Profiler dump
완료 여부부터 확인한 뒤 문서의 단계 1부터 이어서 진행해. PGO는 하지 말고,
2.40.5/2.42.5 및 기존 volume은 절대 건드리지 마.
```

## 18. 참고 문서

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/docs/
WPE2444_ARM_JIT_AND_LAUNCH_FAILURE_B133_20260725.md
WPE2444_PERFORMANCE_RESOURCE_AND_INPUT_FEASIBILITY_20260724.md
WPE2444_OPTIMIZATION_CODEX_REVIEW_20260715.md
WPE2444_OPTIMIZATION_PLAN_V2_CODEX_REVIEW_20260715.md
WPE2444_APP_MODULE_BUILD_WORKFLOW_20260715.md

/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/
patch-wpe2444-qnx-arm-jit-gate-v1.sh
patch-wpe2444-qnx-softfp-jit-abi-v1.sh
patch-wpe2444-qnx-launch-failure-v1.sh
```

