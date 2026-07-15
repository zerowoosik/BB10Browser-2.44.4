# WPE 2.44.4 최적화 계획 Codex 교차검증

- 작성일: 2026-07-15
- 대상 앱: `/Users/zerowoo6/blackberry/dev/BB10Browser44`
- 대상 엔진: `/Users/zerowoo6/blackberry/dev/BB10Browser_2444`
- 원본 검토 문서: `WPE2444_OPTIMIZATION_PLAN_20260715.md`
- 검토 방식: 앱 소스, 엔진 패치/빌드 스크립트, CMake/Ninja 설정, retention-v7 artifact, 현재 기기 설정의 읽기 전용 교차검증
- 작업 범위: 분석과 문서화만 수행. 소스 수정, 빌드, 설치는 수행하지 않음

## 1. 결론

원본 문서는 후보 목록과 과거 실측을 정리한 자료로는 유용하지만, 현재 상태의 실행 계획으로 그대로 사용하기에는 다음 문제가 있다.

1. b10/b11 측정값은 현재 앱의 기준선이 아니다.
2. b10/b11 결과에서 병목 원인을 단정한 부분은 인과관계가 과대해석됐다.
3. 앱이 노브 값을 읽더라도 현재 WPE가 소비하지 않아 실제로는 작동하지 않는 설정이 있다.
4. `-mtune`은 CMake 캐시 문제 외에 현재 Clang driver 전달 문제까지 있어 단순 fresh configure만으로 해결되지 않는다.
5. 현재 GPU 동기화 설정은 이미 매우 공격적이어서 더 푸는 방향보다 렌더링 정확성 유지가 우선이다.
6. PGO와 allocator 교체는 현재 즉시 실행할 최적화가 아니라 별도 연구 과제다.

현재 가장 현실적인 순서는 다음과 같다.

1. 현재 HEAD와 현재 설정으로 새 기준선을 만든다.
2. 진단 실행과 성능 측정 실행을 분리한다.
3. 실제로 작동하는 무빌드 노브부터 한 개씩 시험한다.
4. 앱-only로 네이버 전용 preconnect와 선별 콘텐츠 필터를 정리한다.
5. 다음 WPE 빌드는 완전히 새로운 named volume 계열에서 빌드 진실성, 무효 노브 연결, `--gc-sections`를 우선 처리한다.
6. PGO, mimalloc, bmalloc, VFPv4/FMA는 측정 근거가 생길 때까지 보류한다.

## 2. 원본 문서에서 바로잡아야 할 부분

### 2.1 b10/b11은 현재 기준선이 아님

원본 문서는 다음 값을 현재 기준선으로 정의한다.

```text
FCP:      4110ms
load:    11570ms
prefault: 922ms
```

그러나 현재 `BB10Browser44` 소스 HEAD는 `73a9c82`이며, b10 기준 커밋 `9954d86`보다 48개 커밋 뒤다. 그동안 다음 영역이 변경됐다.

- 터치 및 관성 스크롤
- 축 잠금과 수평 제스처
- 타일 보존과 선행 업로드
- GPU upload/fence 정책
- 페이지 이동 및 새 창 처리
- 진단 기능과 성능 probe
- 콘텐츠 필터, 호환성 스크립트, 페이지 시작 정책

따라서 b10/b11 수치는 당시 빌드의 역사적 결과로 보존할 수는 있지만, 현재 앱의 FCP/load 기준선으로 사용하면 안 된다.

### 2.2 b11 결과의 해석이 과함

b11의 Pixman NEON, libjpeg-turbo SIMD, GLib `posix_spawn` 묶음이 3회 측정에서 이득을 내지 못한 사실은 유효하다.

다만 여기서 다음을 확정할 수는 없다.

- CPU 래스터가 모든 로드 구간에서 병목이 아니다.
- 이미지 디코딩이 스크롤이나 이미지가 많은 페이지에서도 병목이 아니다.
- Nicosia painting thread 증가가 스크롤에 효과가 없다.

b11은 세 변경을 한 번에 적용했고 FCP/load만 측정했다. 이 결과가 직접 입증하는 것은 "그 묶음이 당시 네이버 FCP/load를 개선하지 못했다"까지다.

### 2.3 b10의 2.3초를 필터와 DNS에 전부 귀속할 수 없음

b10에는 콘텐츠 필터와 DNS prefetch 외에도 Page Cache, 진단/패키징, startup 정책 등 여러 변경이 함께 들어갔다. 따라서 `13900ms -> 11570ms` 전체가 콘텐츠 필터와 DNS 효과라는 결론은 성립하지 않는다.

현재 콘텐츠 필터의 단독 효과는 다음과 같이 다시 분리해야 한다.

1. 동일 앱과 동일 설정을 사용한다.
2. `content-filter.txt`만 ON/OFF 한다.
3. compiled store가 준비된 실행과 최초 컴파일 실행을 구분한다.
4. 검색, 로그인, 이미지, 뉴스 이동 회귀 여부를 함께 기록한다.

### 2.4 현재 GPU 상태는 원본 문서의 기본값 표와 다름

2026-07-15 검토 시점 기기 override는 다음과 같다.

```text
upload-budget=0
upload-band-kb=512
texture-budget-mb=128
gpu-fence=0
```

의미는 다음과 같다.

- `upload-budget=0`: upload 누적량에 따른 `glFinish()` drain 비활성
- `gpu-fence=0`: 정기 GPU fence 비활성
- upload band와 texture budget도 코드의 안전 기본값보다 공격적

따라서 원본 문서의 "1MB마다 glFinish가 발생하므로 GPU가 막혀 있다"는 설명은 현재 기기 설정에는 적용되지 않는다. GPU는 JS 실행과 DOM hydration을 대신할 수 없지만 paint/upload/compositing 성능에는 관여한다. 현재는 동기화를 더 해제할 여지가 사실상 없으며, 타일 깨짐과 검은 화면을 늘릴 가능성이 더 크다.

### 2.5 앱 설정 파일은 존재하지만 WPE에서 소비하지 않는 노브

`main.c`는 다음 환경변수를 설정한다.

```text
BB10_WPE_MAX_CONNECTIONS_PER_HOST
BB10_WPE_MAX_CONNECTIONS_TOTAL
BB10_WPE_MEMORY_RESOURCE_CACHE_MB
BB10_WPE_NETWORK_TRACE
```

그러나 현재 retention-v7 WPE artifact와 엔진 패치에는 이 값을 읽는 코드가 없다. 반면 `BB10_WPE_UPLOAD_FINISH_BYTES`는 실제 엔진 소비 코드가 있다.

현재 판정은 다음과 같다.

| 설정 파일 | 앱 로그 | 실제 엔진 적용 | 필요한 작업 |
|---|---|---|---|
| `max-connections-per-host.txt` | 값이 출력됨 | 적용 안 됨 | WPE/Soup 패치 및 재빌드 |
| `max-connections-total.txt` | 값이 출력됨 | 적용 안 됨 | WPE/Soup 패치 및 재빌드 |
| `memory-resource-cache-mb.txt` | 값이 출력됨 | 적용 안 됨 | WebCore cache 패치 및 재빌드 |
| `network-trace.txt` | ON/OFF 출력됨 | 적용 안 됨 | WPE/Soup trace 패치 및 재빌드 |
| `upload-budget.txt` | 값이 출력됨 | 적용됨 | 빌드 없이 조절 가능 |

따라서 연결 수 32나 RAM cache 128MB를 설정 파일에 쓰는 것만으로는 현재 앱이 빨라지지 않는다. 앱 로그만 보면 적용된 것처럼 보일 수 있으므로 다음 WPE 빌드에서 소비 여부 검증 게이트가 필요하다.

### 2.6 진단 실행과 속도 측정 실행을 분리해야 함

검토 시점 기기에는 다음 값이 켜져 있었다.

```text
app-diagnostics=on
performance-probe=on
```

이 상태는 문제 분석에는 유용하지만 순수 속도 측정에는 적합하지 않다.

- performance probe는 30초 동안 250ms 간격으로 WebProcess event loop를 측정한다.
- app diagnostics는 FCP polling, load-finished, waterfall, heartbeat 등의 추가 작업을 수행한다.
- 진단 실행에서 얻은 FCP/load와 진단 OFF 실행의 FCP/load를 같은 계열로 비교하면 안 된다.

권장 구분:

```text
진단 프로필: app-diagnostics=on, performance-probe=on, jsc-compile-report=all
속도 프로필: app-diagnostics=off, performance-probe=off, jsc-compile-report=off
```

`network-trace.txt`는 현재 무효이므로 진단에는 앱의 PerformanceResourceTiming waterfall을 사용한다.

### 2.7 `-mtune`은 두 단계 문제가 있음

첫 번째 문제는 원본 문서의 진단대로 CMake cache다.

- `qnx-clang17-toolchain.cmake`는 ARM tuning을 `CMAKE_C_FLAGS_INIT`과 `CMAKE_CXX_FLAGS_INIT`에 넣는다.
- `_INIT`은 최초 configure에서 cached `CMAKE_<LANG>_FLAGS`를 초기화할 때 사용된다.
- retention 계열은 기존 build volume과 cache를 복제했기 때문에 뒤늦게 추가한 `-mtune`이 들어가지 않았다.
- `-O2`는 `CACHE ... FORCE` 경로라 실제 적용됐다.
- 매니페스트의 `mtune=cortex-a15`는 실제 build command readback이 아니라 하드코딩된 문자열이다.

두 번째 문제는 현재 QNX Clang 17 driver 전달 경로다.

- 현재 정확한 QNX target invocation에 `-mtune=cortex-a15` 또는 `-mtune=krait`를 넣어도 `clang -###`의 cc1 인자에 `-tune-cpu`가 나타나지 않았다.
- `-Xclang -tune-cpu -Xclang cortex-a15` 형식은 cc1에 전달됐다.

즉 fresh configure로 build.ninja에 `-mtune`이 보이게 만드는 것만으로 코드 생성이 달라진다고 보장할 수 없다.

다음 WPE 빌드 전에 필요한 검증:

1. 새로운 빈 build volume에서 fresh configure
2. `CMakeCache.txt` 검증
3. `ninja -t commands`에서 플래그 검증
4. `clang -###`에서 실제 cc1 `-tune-cpu` 검증
5. 작은 C/C++ probe의 assembly 또는 object 차이 검증
6. 검증에 실패하면 build 중단
7. 매니페스트는 readback 결과로만 생성

`CACHE FORCE`로 모든 값을 덮는 방식보다 프로필 플래그를 CMake command line에 명시하고, 새 build volume을 사용하는 방식을 권장한다.

## 3. 현재 실제로 가능한 최적화

### 3.1 빌드 없이 가능한 항목

| 항목 | 판정 | 권장 방법 | 주요 리스크/주의 |
|---|---|---|---|
| `jsc-ram` 증가 | 가능, 우선 시험 | 512 -> 768 -> 1024MB 순서 | WebProcess memory pressure, GC, free RAM 감시 |
| RegExp JIT ON | 가능 | 단독 A/B | 기대 이득은 미측정, 50~300ms 보장 불가 |
| Naver preconnect | 가능 | `preconnect.txt=naver` | 현재는 비-Naver 사이트에도 Pstatic link를 삽입 |
| 콘텐츠 필터 ON/OFF | 가능 | 현재 룰셋의 단독 효과 측정 | 최초 컴파일 실행 제외 |
| Concurrent JIT OFF | 가능, 후순위 | 단독 A/B | 듀얼코어 경합과 JIT 지연의 부호가 불명확 |
| Baseline/DFG threshold | 가능, 후순위 | 한 값씩 변경 | compile time만으로 실행 이득 판단 금지 |
| Nicosia painting threads 2 | 가능, 조건부 | page load가 아닌 scroll FPS로 측정 | 현재 타일/GPU 안정성 문제를 먼저 고정 |
| Cache model 1 | 기술적으로 가능 | 현재는 사용하지 않음 | eMMC write 및 과거 `vm_pageio` 리셋 위험 |

#### JSC RAM 권장값

`JSC_forceRAMSize`는 해당 RAM을 선점하는 hard allocation이 아니라 JSC heap/GC 휴리스틱에 사용하는 기기 RAM 크기다.

128MB에서 hydration GC thrash가 발생했고 512MB에서 개선된 기록은 512MB 이상 시험의 근거가 된다. 하지만 512MB에서 1024MB가 반드시 더 빠르다는 증거는 아니다.

앱은 WebProcess memory pressure 기본 한도를 별도로 256MB로 설정하므로 다음 순서가 적절하다.

```text
512MB baseline
768MB 시험 및 안정성 관찰
1024MB 시험은 768MB가 안정적이고 GC 지표가 개선될 때만 수행
```

#### JSC compile report 해석 주의

`jsc-compile-report=all`은 실제로 동작하며 JIT compilation 비용을 보는 데 유용하다. 하지만 다음 판정 규칙은 사용하면 안 된다.

```text
compile < 300ms -> JIT 후보 전부 폐기
compile > 1s   -> PGO/allocator 우선
```

JIT compile time은 JIT가 이후 실행 시간을 얼마나 절약했는지 보여주지 않는다. RegExp JIT 비용도 Baseline/DFG compilation 합계와 동일하지 않다.

### 3.2 앱-only 빌드로 가능한 항목

#### A. Naver host-scoped preconnect

현재 `preconnect.txt=naver` 노브는 이미 존재하지만 document-start script가 모든 사이트에 설치된다. production 적용 전 다음 조건을 추가하는 것이 적절하다.

```text
location.hostname이 naver.com 또는 허용된 Naver 계열일 때만
ssl.pstatic.net / mm.pstatic.net preconnect 삽입
```

무빌드 A/B에서 이득이 없으면 앱 수정도 생략한다.

#### B. 선별 콘텐츠 필터 확대

현재 asset은 6,768개 룰이다. 확대 자체는 앱-only로 가능하지만 전체 공개 필터를 무작정 넣는 방식은 권장하지 않는다.

권장 절차:

1. 현재 waterfall에서 오래 걸리거나 불필요한 third-party host를 추출
2. 해당 host 중심으로 소규모 룰 추가
3. `assets/content-blocker.json` 갱신
4. `CONTENT_FILTER_IDENTIFIER` 변경
5. 최초 한 번 compiled store 생성
6. 앱 재시작 후 `source=compiled-store` 상태에서 측정
7. Naver 검색, 로그인, 뉴스, 이미지, 링크 이동 회귀 확인

필터를 확대했는데 identifier를 유지하면 이전 compiled store를 재사용해 새 룰이 적용되지 않은 것으로 오판할 수 있다.

#### C. 사소한 진단 로그 교정

현재 콘텐츠 필터 코드 기본값은 ON이지만 설정 파일이 없을 때 로그 source가 `default-off`로 출력된다. 성능에는 영향이 없지만 다음 진단에서 혼선을 막기 위해 앱-only 수정 대상으로 둘 수 있다.

### 3.3 WPE/WebCore 재빌드가 필요한 항목

#### A. build truth와 매니페스트 검증

가장 먼저 해야 할 엔진 작업이다.

- 기존 retention-v7 build volume을 수정하지 않음
- 새 source/build/ccache/artifact named volume 사용
- build volume은 빈 상태에서 시작
- host bind mount 사용 금지
- CMakeCache와 Ninja command 검증 실패 시 compile 중단
- 매니페스트는 하드코딩 대신 실제 readback으로 생성

플래그를 수정하는 코드는 작지만, 새 플래그가 모든 compile command에 들어가면 ccache key가 달라지므로 실제 엔진 artifact 생성 비용은 거의 전체 재빌드에 가깝다.

#### B. 현재 무효 노브의 엔진 소비 코드 추가

다음 네 항목을 실제 WebKit/Soup 경로에 연결해야 한다.

- 호스트당 최대 연결 수
- 전체 최대 연결 수
- WebCore memory resource cache 크기
- resource/network trace

패치 후에는 환경변수 문자열이 artifact에 존재하는지만 확인하지 말고, 생성된 Soup session/cache 설정에 적용됐다는 runtime 로그나 inspection gate가 필요하다.

#### C. `-ffunction-sections -fdata-sections -Wl,--gc-sections`

현재 mixed Clang object + QNX GCC linker에서도 가능한 후보다. LTO보다 현실적이고 비교적 저위험이다.

다만 원본 문서의 66MB는 strip 전 `libWPEWebKit` 크기다. 실제 패키지 DSO는 약 37MB이므로 예상되는 prefault와 paging 절감은 문서보다 작을 가능성이 높다.

검증 항목:

- exported WebKit API와 version script
- JSC registration/constructor 누락
- child process 시작
- JIT/DFG smoke
- Naver load와 장시간 scroll
- 최종 stripped DSO와 prefault byte/time 차이

#### D. 실제 backend tuning probe

`-mtune=cortex-a15`은 바로 production 적용할 수 있는 확정 최적화가 아니다. driver wrapper가 이를 실제 cc1 tuning option으로 변환하는지 먼저 검증해야 한다.

`-mtune=krait`은 계속 probe-only로 유지하며 `-mcpu=krait`은 사용하지 않는다.

#### E. SLP vectorization 재활성화 실험

원본 문서는 QNX system malloc의 정렬 때문에 전역 `-fno-slp-vectorize`가 필요했고 allocator 교체로 이를 회수할 수 있다고 설명한다. 하지만 현재 근거만으로 이 인과관계는 확정되지 않는다.

기존 정렬 SIGBUS는 특정 경로에 다음 수술식 대응을 넣어 해결됐다.

- aligned allocation
- 특정 함수 `noinline`
- 특정 함수 `optnone`

따라서 allocator 전체 교체 전에 별도 named-volume 실험에서 기존 수술식 패치를 유지하고 전역 `-fno-slp-vectorize`만 제거하는 편이 더 직접적이다.

리스크는 다른 코드에서 잠복 정렬 SIGBUS가 나타날 수 있다는 점이다. disassembly gate와 실기기 장시간 soak가 필수이며 다른 엔진 변경과 같은 artifact에 섞지 않는다.

## 4. 현재는 권장하지 않는 항목

### 4.1 prefault와 첫 HTTP 요청 중첩

코드 확인 결과 현재 순서는 완전히 직렬이다.

```text
native loading frame
-> browser_prefault_runtime()
-> child environment
-> WPE loader
-> WebView/context
-> navigation
```

따라서 앱-only로 중첩시키는 것은 기술적으로 가능하다. 그러나 권장하지 않는다.

prefault는 WebKit/ICU/Cairo 등의 약 37MB를 순차적으로 읽어 무작위 demand page-in과 `vm_pageio@301` 리셋을 피하기 위한 안전장치다. 이 중간에 WebProcess 시작과 첫 HTTP 요청을 겹치면 다음이 동시에 발생할 수 있다.

- DSO sequential read
- WebProcess demand paging
- Soup/TLS/DNS 작업
- 페이지 cache 및 child process startup I/O

또한 앱이 별도로 먼저 연 HTTP 연결을 WebKit NetworkProcess가 그대로 재사용한다는 보장이 없다. 이론상 prefault 0.9초를 숨기는 이득보다 기존 안정성 장치를 훼손할 위험이 크다.

### 4.2 PGO

PGO는 이론적으로 가능한 최적화지만 현재 toolchain에는 QNX ARM target용 compiler-rt profile runtime이 준비돼 있지 않다.

필요한 선행 작업:

- profile runtime QNX ARM 포팅 및 링크
- WebProcess 종료/크래시에서도 `.profraw` 보존
- device에서 profile 회수 경로
- `llvm-profdata` host/target version 일치
- profile-use 빌드 검증

따라서 "하루짜리 스파이크 후 바로 10~20%" 후보로 간주하면 안 된다. compiler-rt 포팅을 포함한 별도 연구 과제로 분리한다.

### 4.3 mimalloc 정적 인터포지션

현재 저비용 최적화로 볼 수 없다.

- QNX 포팅과 mmap/mprotect 경로 확인 필요
- 실행 파일과 shared object 사이 symbol preemption 검증 필요
- libc 또는 다른 DSO가 할당한 메모리를 mimalloc `free`로 넘길 위험
- 반대 방향 cross-allocator free 위험
- 모든 WPE child process에서 동일 정책 유지 필요

allocator가 실제 병목이라는 allocation/GC 프로파일이 생기기 전에는 착수하지 않는다.

### 4.4 bmalloc QNX 포팅

기술적으로는 가능하지만 규모가 크고 위험한 R&D 작업이다.

- `BPlatform.h` QNX 분기
- VM allocation/deallocation
- commit/decommit 및 page size
- memory pressure와 scavenger
- executable/JSC allocator 상호작용
- 여러 WebKit child process 검증

`USE_SYSTEM_MALLOC=ON`이라는 사실만으로 QNX malloc이 현재 네이버 load 병목이라고 결론 낼 수 없다.

### 4.5 VFPv4/FMA

현재는 제외한다.

- `vdiv` 정적 명령 수는 FMA가 유효하다는 증거가 아님
- C++ slow path, constant folding, JIT 생성 코드의 숫자 결과 일관성 문제
- `-ffp-contract` 정책 변경에 따른 웹 호환성 위험
- 정확한 hot FP workload 측정 없음

### 4.6 LTO/ThinLTO

현재 구성은 Clang으로 object를 만들고 QNX GCC 9.3 linker로 링크한다. LLVM bitcode를 그대로 처리하는 LTO 경로가 아니며 lld 전환은 QNX linker specification과 runtime 호환성 위험이 크다.

### 4.7 idiv, symbolic binding, relocation 최적화

- 정적 call-site 수는 동적 실행 빈도가 아니므로 idiv가 수학적으로 완전히 0이라고 단정할 수는 없다.
- 다만 현재 hot counter가 없고 예상 이득이 작아 full WPE rebuild 우선순위가 아니다.
- `-Bsymbolic-functions`와 `-fno-semantic-interposition`은 "모든 내부 호출이 이미 직접"이라는 원본 설명만으로 완전 기각할 수는 없지만, 예상 이득이 작고 interposition 호환성 위험이 있다.
- RELATIVE relocation 비용 10ms라는 수치도 현재 직접 측정값이 아니다.
- prefault는 dlopen 이전에 DSO 바이트를 읽는 작업이므로 relocation 축소가 prefault 시간을 직접 줄이지 않는다.

### 4.8 Cache model 1

기술적으로 작동하지만 현재 안정성 목표에는 맞지 않는다.

- Page Cache는 이미 사용 중
- HTTP disk cache는 eMMC write를 늘림
- 이전 `vm_pageio` 및 reset 회피 설계와 충돌
- cold FCP/load에는 큰 이득이 없고 재방문이라는 다른 지표를 개선

## 5. 권장 실행 순서

### 단계 0: 현재 기준선 재작성

- 현재 HEAD 및 설치 버전 기록
- 모든 공유 설정 파일 값 기록
- GPU 설정 고정
- 같은 페이지와 같은 zoom 사용
- FCP, loadEvent, prefault, scroll FPS, 검은 화면/타일 손상 여부를 분리 기록

과거 b10/b11 값은 참고 열에만 남긴다.

### 단계 1: 진단 실행 1회

```text
app-diagnostics=on
performance-probe=on
jsc-compile-report=all
```

확인할 것:

- Baseline/DFG compile time
- event-loop delay
- ResourceTiming waterfall
- WebProcess memory pressure
- load가 90% 부근에서 멈추는 리소스

진단 실행의 FCP/load는 성능 기준선으로 사용하지 않는다.

### 단계 2: 무빌드 A/B

모든 진단을 끄고 한 번에 하나씩 시험한다.

1. `jsc-ram=768`
2. `jsc-regexp-jit=on`
3. `preconnect=naver`
4. 현재 콘텐츠 필터 ON/OFF 단독 비교
5. 필요할 때만 concurrent JIT와 threshold
6. GPU 안정 기준을 확보한 후 painting threads 2로 scroll 시험

각 프로필은 교차 순서로 최소 3회, 가능하면 5회 이상 측정한다. 최초 실행이나 네트워크 이상값을 제외할 때는 삭제하지 말고 제외 이유를 기록한다.

### 단계 3: 앱-only

무빌드 A/B에서 이득이 확인된 항목만 코드화한다.

1. Naver host-scoped preconnect
2. waterfall 기반 선별 콘텐츠 필터 확대
3. compiled-store identifier 갱신
4. 설정/로그 표현 정리

prefault와 HTTP 요청 중첩은 이 단계에서 구현하지 않는다.

### 단계 4: 새 WPE 빌드 계열

기존 2.40.5, 2.42.5 및 retention-v7 상태를 변경하지 않는다.

1. 새 source/build/ccache/artifact named volume 생성
2. 빈 build volume에서 fresh configure
3. flag/manifest truth gate
4. 연결 수, resource cache, network trace 소비 코드 추가
5. `--gc-sections` 프로필
6. 별도 artifact로 backend tuning probe
7. 별도 artifact로 SLP 재활성화 probe

각 엔진 변경은 가능하면 별도 artifact로 만들고 한 번에 여러 가설을 섞지 않는다.

### 단계 5: 장기 연구 항목

다음은 위 단계에서 CPU/GC/allocation 병목이 실측될 때만 연다.

- compiler-rt profile runtime 및 PGO
- mimalloc
- bmalloc QNX 포팅
- VFPv4/FMA

## 6. 최종 분류표

| 항목 | 분류 | 최종 판정 |
|---|---|---|
| JSC RAM 768MB | 설정 | 우선 시험 |
| JSC RAM 1024MB | 설정 | 768MB 안정 후 조건부 시험 |
| RegExp JIT | 설정 | 시험 가치 있음 |
| Naver preconnect | 설정 | 이미 가능, 단 production host scope 필요 |
| Concurrent JIT/threshold | 설정 | 후순위 A/B |
| Nicosia painting threads 2 | 설정 | 스크롤 전용 조건부 시험 |
| 콘텐츠 필터 ON/OFF | 설정 | 현재 필터 단독 효과 확인용 |
| 콘텐츠 필터 확대 | 앱-only | 선별 확대 권장 |
| Naver host scope | 앱-only | 무빌드 결과가 좋으면 적용 |
| prefault/HTTP 중첩 | 앱-only | 기술적으로 가능하나 비추천 |
| max connections | WPE | 현재 노브는 무효, 엔진 연결 필요 |
| memory resource cache | WPE | 현재 노브는 무효, 엔진 연결 필요 |
| network trace | WPE | 현재 노브는 무효, 엔진 연결 필요 |
| CMake/manifest truth | WPE build system | 최우선 수정 |
| `--gc-sections` | WPE | 현실적인 저위험 후보 |
| `-mtune` | WPE/toolchain | driver probe 후 조건부 |
| SLP 재활성화 | WPE | 별도 고위험 probe |
| PGO | 별도 연구 | 현재 즉시 불가능 |
| mimalloc | 별도 연구 | 병목 증거 전 보류 |
| bmalloc | 별도 연구 | 대형 포팅, 보류 |
| VFPv4/FMA | 제외 | 근거와 안전성 부족 |
| LTO/ThinLTO | 제외 | 현재 linker 구성과 부적합 |
| idiv | 제외/후순위 | hot counter 없고 기대치 작음 |
| GPU fence/drain 추가 해제 | 제외 | 현재 이미 0 |
| Cache model 1 | 제외 | eMMC/reset 위험 |

## 7. 반드시 유지할 빌드 경계

다음 규칙은 최적화 선택과 무관하게 고정한다.

- 2.40.5와 2.42.5 프로젝트, 컨테이너, 이미지, volume을 수정하거나 재사용하지 않는다.
- Mac 엔진 소스는 `/Users/zerowoo6/blackberry/dev/BB10Browser_2444`만 사용한다.
- Windows 엔진 소스는 `C:\bb10dev\BB10Browser_2444`만 사용한다.
- Docker build는 named volume만 사용한다.
- host bind mount는 사용하지 않는다.
- 새 최적화 프로필은 별도 source/build/ccache/artifact volume으로 분리한다.
- `-mtune=krait`은 probe-only로 유지한다.
- `-mcpu=krait`은 사용하지 않는다.
- 기존 retention-v7 artifact는 비교 및 롤백 기준으로 보존한다.

## 8. 참고 코드 위치

- JSC RAM: `BB10Browser44/main.c:2401`
- network/cache 환경변수 설정: `BB10Browser44/main.c:2615`
- 콘텐츠 필터 설치: `BB10Browser44/main.c:5107`
- Naver preconnect: `BB10Browser44/main.c:5193`, `main.c:5315`, `main.c:5515`
- WebProcess memory pressure: `BB10Browser44/main.c:7774`
- prefault/startup 순서: `BB10Browser44/main.c:11342`
- Clang toolchain flags: `BB10Browser_2444/tools/wpe/qnx-clang17-toolchain.cmake:23`
- Clang driver wrapper: `BB10Browser_2444/tools/clang17/qnx-clang17-driver.sh:63`
- manifest hardcoding: `BB10Browser_2444/tools/wpe/build-wpe2444-bootstrap.sh:1718`
- GPU upload env consumer: `BB10Browser_2444/tools/wpe/patch-wpe2444-gpu-backpressure.sh:123`

## 9. 한 줄 권고

지금은 위험한 엔진 최적화를 넓게 벌이기보다, 현재 빌드 기준선을 다시 만든 뒤 `JSC RAM 768MB`, `RegExp JIT`, `Naver preconnect`, 선별 콘텐츠 필터를 먼저 검증하고, 다음 격리 WPE 빌드에서는 build truth와 실제로 작동하지 않는 network/cache 노브부터 바로잡는 것이 가장 합리적이다.
