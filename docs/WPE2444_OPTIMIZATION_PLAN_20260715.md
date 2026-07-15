# [폐기됨] WPE 2.44.4 최적화 계획 — 비용 계층별 정리

> **이 문서는 폐기됐다. `WPE2444_OPTIMIZATION_PLAN_V2_20260715.md`를 볼 것.**
>
> Codex 교차검증(`WPE2444_OPTIMIZATION_CODEX_REVIEW_20260715.md`)이 지적한
> 검증 가능한 오류 12건이 전부 실측으로 확인됐다. 주요 오류:
> - 기준선(FCP 4110 / load 11570 / prefault 922)이 48커밋 전 앱의 값
> - 코드 기본값 표를 실행 중 설정처럼 서술 (기기는 `upload-budget=0`, `gpu-fence=0`)
> - Tier 1 항목 중 `max-connections-*`, `memory-resource-cache-mb`, `network-trace`는
>   엔진이 읽지 않는 무효 노브
> - `-mtune`은 이 Clang/QNX 타겟에서 no-op (오브젝트 바이트 동일) → "미적용 버그"는
>   성능이 아닌 정직성 문제
> - `--gc-sections`/PGO 기대치가 66MB 기준이었으나 실제 패키지 DSO는 37MB
> - §8 기대치 추정 전체 무효
>
> 아래 내용 중 §1(실측)과 §2(철회 목록)는 여전히 유효하나, V2가 이를 포함한다.

작성일: 2026-07-15
대상: `BB10Browser44` (앱) + `BB10Browser_2444` (엔진)
기기: `BLACKBERRY-2DEB` / Q20 / BB10 10.3.3 / 페이지 `https://m.naver.com/`

이 문서는 **실측으로 확인된 사실**과 **미검증 가설**을 분리한다. Codex 교차검증 시
"검증됨" 항목은 재확인 불필요, "가설" 항목은 반드시 의심할 것.

---

## 0. 이 문서를 읽는 법 — 저자의 오판율 공개

2026-07-13~15 사이 제안된 최적화 9건 중 **6건이 실측으로 무효화**됐다.
무효화는 전부 Windows 노드 SSH를 통한 ELF 직접 검사로 이루어졌고, 빌드는 한 번도
돌리지 않았다. 따라서 이 문서의 **"가설" 항목은 기본적으로 신뢰하지 말 것.**
특히 "하드웨어를 더 쓰자"류의 ISA 논지는 이미 한 번 통째로 무너졌다.

**교훈: ISA 확장 미사용 ≠ 낭비.** 워크로드가 그걸 필요로 하지 않아서 안 쓰이는 것일 수 있다.

---

## 1. 검증된 사실 (재확인 불필요)

### 1.1 측정 baseline (`APPOPT_2444_RESULTS_20260713.md`)

| 프로필 | FCP 평균 | load 평균 | prefault 평균 |
|---|---:|---:|---:|
| b9 기존 기준 (단일 측정) | 4318 | 13900 | 1507 |
| b10 앱-only (3회) | 4110 | 11570 | 922 |
| b11 외부 라이브러리 (3회) | 4281 | 11722 | 910 |

**현재 기준선: FCP 4110ms / load 11570ms / prefault 922ms.**

### 1.2 baseline에서 도출되는 두 개의 강한 추론

- **b11이 아무 이득을 못 냈다** (Pixman NEON + libjpeg-turbo SIMD + GLib posix_spawn).
  래스터·이미지 디코딩이 병목이었다면 NEON/SIMD가 숫자로 나왔어야 한다.
  → **로드 구간에서 CPU 래스터/디코딩은 병목이 아니다.**
- **b10의 최대 이득은 콘텐츠 필터 + DNS prefetch였다** (load 13900→11570, 약 2.3초).
  → **요청 수 감소가 현재까지 유일하게 입증된 큰 레버다.**

### 1.3 엔진 ELF 실측 (2026-07-15)

대상: `bb10browser-2444-artifacts-retention-v7-r1` 볼륨의
`libWPEWebKit-2.0.so.1.3.5`, 66,407,252 bytes, strip 전(`.symtab` 존재).

```
디스어셈블 명령어 라인   11,757,080
전체 bl/blx              736,843
sdiv/udiv                0
vdiv (하드웨어 FP 나눗셈) 4,196
```

ARM build attributes:
```
Tag_CPU_name:            "7-A"        ← 튜닝 이름 없음
Tag_CPU_arch:             v7
Tag_CPU_arch_profile:     Application
Tag_THUMB_ISA_use:        Thumb-2
Tag_FP_arch:              VFPv3        ← Krait은 VFPv4
Tag_Advanced_SIMD_arch:   NEONv1       ← Krait은 NEONv2
Tag_DIV_use:              (없음)        ← 하드웨어 정수 나눗셈 미사용
```

동적 링크:
```
R_ARM 재배치 총합         247,471
  └ RELATIVE              243,003   (vtable/포인터 테이블)
  └ JUMP_SLOT (PLT)         2,114
  └ GLOB_DAT                  194
동적 심볼                   2,798
DYNAMIC flags             SYMBOLIC 없음 / BIND_NOW 없음 / TEXTREL 없음
SONAME                    libWPEWebKit-2.0.so.1
```

### 1.4 빌드 설정 실측

`bb10browser-2444-build-retention-v7-r1` 볼륨.
CMakeCache 경로: `/build/bootstrap/CMakeCache.txt` (mtime 2026-07-13 09:26:03)
build.ninja mtime: 2026-07-14 04:15:02

```
CMAKE_CXX_FLAGS          = -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp
                           -fPIC -Wno-ignored-attributes
CMAKE_CXX_FLAGS_RELEASE  = -O2 -DNDEBUG -fno-slp-vectorize
ENABLE_JIT               = ON
ENABLE_DFG_JIT           = ON
ENABLE_FTL_JIT           = OFF
ENABLE_C_LOOP            = OFF
ENABLE_WEBASSEMBLY       = OFF
USE_SYSTEM_MALLOC        = ON      ← 중요
표준                      -std=c++20
```

build.ninja 전수 카운트:
```
-march=armv7-a              1,636회
-mtune=...                      0회   ← 매니페스트 주장과 불일치
-fvisibility=hidden         1,625회
-fvisibility-inlines-hidden 1,608회
```

링커 플래그: `-Wl,-rpath-link`(16), `-Wl,-rpath`(8), `-Wl,--disable-new-dtags`(8),
`-Wl,-soname`(2), `-Wl,--no-undefined`(2), `-Wl,--version-script`(1).
**`--gc-sections` 없음. `-Bsymbolic-functions` 없음.**

> 주의: WebCore DEFINES에 `-DPAS_BMALLOC=1`이 있으나 이는 bmalloc **타겟**의
> interface define이 새어나온 것이다. `USE_SYSTEM_MALLOC=ON`이므로 bmalloc
> 할당 경로는 비활성이다. 이걸 보고 "bmalloc 켜져 있네"로 오판하지 말 것.

### 1.5 앱 런타임 기본값 (`main.c`)

노브 경로: `/accounts/1000/shared/misc/BB10Browser44/<name>.txt`
(폴백: 샌드박스 `data/<name>.txt`)

모든 line 번호는 2026-07-15 기준 `main.c` (11,340줄)에서 검증됨.

| 노브 | 현재 기본값 | 허용 범위 | 기본값 정의 | 읽는 위치 |
|---|---|---|---|---|
| `jsc-jit.txt` | dfg | off/baseline/dfg | main.c:2208–2209 | main.c:2213 |
| `jsc-regexp-jit.txt` | **false** | bool | main.c:2210 | main.c:2231 |
| `jsc-concurrent-jit.txt` | true | bool | main.c:2211 | main.c:2235 |
| `jsc-jit-scale.txt` | 100 | 50/75/100 | main.c:2294 | main.c:2296 |
| `jsc-baseline-threshold.txt` | default(500) | 10–5000 | — | main.c:2329 |
| `jsc-dfg-threshold.txt` | default(1000) | 20–20000 | — | main.c:2341 |
| `jsc-ram.txt` | **512 (MB)** | 64–1024 | main.c:2411 | main.c:2413 |
| `cache-model.txt` | **0 = document-viewer** | 0/1/2 | main.c:1661 | main.c:1956 |
| `nicosia-painting-threads.txt` | **1** | 0–8 | main.c:1629 | main.c:2536 |
| `memory-resource-cache-mb.txt` | auto(-1) | 0–128 | main.c:2634 | main.c:2654 |
| `max-connections-per-host.txt` | 6 | 1–32 | main.c:2632 | main.c:2638 |
| `max-connections-total.txt` | 17 | 8–128 | main.c:2633 | main.c:2646 |
| `upload-budget.txt` | 1MB | 0–64MB | main.c:2560 | main.c:2562 |
| `upload-band-kb.txt` | 128 | 32–1024 | main.c:2582 | main.c:2584 |
| `render-downscale.txt` | 100 | 100–400 | main.c:1620 | — |
| `device-scale-factor.txt` | 1.0 | 0.5–4.0 | main.c:1621 | — |
| `app-diagnostics.txt` | off | bool | — | docs/WPE2444_RUNTIME.md |
| `jsc-compile-report.txt` | off | baseline/dfg/all | — | main.c:2267 |
| `network-trace.txt` | off | bool | — | main.c:2662 |

관련 주석 (설계 근거가 담긴 곳):
- main.c:1656 — b82, cache model을 document-viewer로 둔 이유 (vm_pageio@301 리셋 회피)
- main.c:1980 — b79/b81, prefault 도입 이유
- main.c:2401 — b70, `forceRAMSize=128MB`가 GC thrash를 유발한 기록

JSC env 실제 설정값 (main.c:2239–2247):
```
JSC_useJIT=true  JSC_useBaselineJIT=true  JSC_usePollingTraps=true
JSC_useDFGJIT=true  JSC_useFTLJIT=false  JSC_useOMGJIT=false
JSC_useRegExpJIT=false  JSC_useConcurrentJIT=true  JSC_useWebAssembly=false
JSC_forceRAMSize=536870912
```

---

## 2. 철회된 제안 — **재제안 금지**

Codex가 아래를 제안하면 이 절을 근거로 기각할 것.

| 제안 | 기각 근거 (전부 실측) |
|---|---|
| `-march=armv7-a+idiv` | 32비트 나눗셈 호출 지점 **73개 / 736,843개 = 0.0099%**. 상한을 후하게 잡아도 ~12ms/11,570ms. 아래 2.1 참조 |
| `-Wl,-Bsymbolic-functions` | `-fvisibility=hidden` 1,625회 이미 적용 + version-script 존재. 66MB에 PLT 2,114개뿐 → 내부 호출은 이미 직접 호출 |
| `-fno-semantic-interposition` | 위와 동일 |
| 재배치 축소로 prefault 개선 | RELATIVE 243,003개 처리 비용은 합쳐서 10ms대 |
| `jitPolicyScale > 100` | JSC `scaleJITPolicy()`가 자체적으로 [0.0, 1.0] 클램프. 앱의 50/75/100 제한은 **올바름** |
| LTO / ThinLTO | Clang이 오브젝트 생성 → **QNX GCC 9.3이 링크**. GCC는 LLVM 비트코드를 못 읽음. lld 전환은 QNX 링크 스펙 리스크가 이득 초과 |
| GPU를 로딩에 활용 | WPE 2.44는 Cairo로 CPU 래스터. GPU는 합성만. 게다가 `upload-budget`이 1MB마다 `glFinish` 강제(2012 Adreno 드라이버 보호). 스켈레톤 구간은 GPU가 1ms도 못 줄임 |

### 2.1 idiv 기각 상세 (가장 오래 붙들었던 오답)

```
32비트 나눗셈 (idiv가 고칠 수 있음): 73   (__divsi3 25 + __udivsi3 48)
64비트 나눗셈 (idiv가 못 고침):      41   (__divdi3 10 + __udivdi3 31)
전체 bl/blx:                    736,843
비교: strncmp 호출 지점             92   ← 32비트 나눗셈 전부보다 많음
```

호출자 분포 (nearest preceding function symbol):
```
 8  WebCore::TiledBackingStore::invalidate
 6  WebCore::TiledBackingStore::createTiles
 4  JSC::MarkedSpace::initializeSizeClassForStepSize   ← call_once, VM 초기화 1회
 4  WebCore::TiledBackingStore::coverageRatio
 4  JSC::JSBigInt::absoluteDivWithDigitDivisor         ← 네이버 BigInt 미사용
 3  JSC::JSBigInt::toStringGeneric
 2  std::to_chars<int>
 2  WebCore::TiledBackingStore::tileCoordinateForPoint
 2  WebCore::TiledBackingStore::adjustForContentsRect
 2  WebCore::TiledBackingStore::tileDistance
 2  WebCore::BMPImageReader::processNonRLEData         ← BMP 서빙하는 곳 없음
 2  WTF::double_conversion::FastDtoa
```

기각 논리 2가지:
1. **64비트 나눗셈은 idiv로 못 고친다.** ARMv7 SDIV/UDIV는 32비트 전용. 41개는 애초에 대상 외.
2. **32비트 73개는 전부 콜드 경로.** 타일 좌표(로드당 수백 회), `call_once` 초기화,
   BigInt, BMP. 네이버 하이드레이션 경로에 없다.

근본 원인: Clang이 상수 나눗셈을 곱셈-역수로 강도 감소시킨다. WebKit 레이아웃은
고정소수점(상수 분모)이라 여기 전부 걸린다. **빌드 누락이 아니라 컴파일러가 옳은 것.**

### 2.2 축소된 제안 (죽지는 않았으나 기대치를 낮출 것)

| 제안 | 원래 주장 | 수정된 기대치 |
|---|---|---|
| `jsc-regexp-jit.txt=on` | "가장 유력" | **50~300ms.** YARR JIT vs 인터프리터가 배수인 건 정규식 자체에서만 맞고, 정규식은 실제 로드 JS 시간의 1~5% |
| `nicosia-painting-threads.txt=2` | "코어 하나가 논다" | **로드엔 ~0.** b11이 래스터가 병목 아님을 이미 증명. 스크롤에는 도움 가능 |
| `cache-model.txt=1` | "재방문 차원이 다름" | **콜드 로드엔 ~0, 오히려 소폭 손해**(55MB 캐시 쓰기 I/O). 재방문이라는 **다른 지표**를 바꿈. 현재 측정 대상 아님 + b82 리셋 리스크 |

---

## 3. 살아있는 버그

### 3.1 `-mtune`이 한 번도 적용된 적 없음 + 매니페스트가 거짓

- `RELEASE60_JIT_BUILD_MANIFEST.txt`는 `mtune=cortex-a15`를 출력하지만
  build.ninja 1,636개 라인 전부에 `-mtune`이 없다.
- 원인: `tools/wpe/qnx-clang17-toolchain.cmake`가 `-mtune=cortex-a15`를
  `CMAKE_C_FLAGS_INIT` / `CMAKE_CXX_FLAGS_INIT`으로 넣는데, **`_INIT`은 캐시가
  없을 때만 적용된다.** retention 체인은 전부 볼륨 클론이라 최초 bootstrap
  (-O1, JIT off) 시점의 CMakeCache를 상속했다. 빌드 디렉터리가 아직도
  `/build/bootstrap`인 것이 증거.
- `CMAKE_CXX_FLAGS_RELEASE`만 `CACHE STRING "" FORCE`라서 `-O2`는 진짜로 적용됐다.
- 매니페스트의 `mtune=cortex-a15` 줄은 `build-wpe2444-bootstrap.sh`의 하드코딩
  `printf`다. 검증이 아니다. (`-O2`/JIT 플래그는 CMakeCache를 실제 grep해서 검증함)

**함정: 이걸 고치기 전에는 어떤 ARM 플래그 변경도 클론 볼륨에서 조용히 무시된다.**
"적용했는데 효과 없음"으로 오판하게 된다. **Tier 3 작업의 전제조건.**

수정 범위:
1. toolchain.cmake의 ARM 플래그를 `CACHE ... FORCE`로 전환 (또는 fresh configure 강제)
2. 매니페스트가 `printf` 대신 build.ninja/CMakeCache를 readback하도록 변경
3. `-O2`/JIT처럼 ARM 플래그도 검증 게이트 추가

---

## 4. Tier 1 — 빌드 없음 (가장 저렴)

파일 하나 쓰고 앱 재시작. 경로: `/accounts/1000/shared/misc/BB10Browser44/`

### 4.1 먼저: 측정 분해 — **다른 모든 것의 전제**

현재 FCP/load 두 숫자만 있다. **11.5초가 네트워크인지 CPU인지 모르면 Tier 2/3 전부가
추측이다.** b11 첫 실행이 FCP 19,553ms / load 43,475ms였고 개별 리소스가 3~7초씩
걸렸다는 기록은 네트워크 비중이 클 가능성을 시사한다.

```
jsc-compile-report.txt   = all      ← baseline/DFG 컴파일에 실제 몇 ms 쓰는지
network-trace.txt        = on       ← 리소스별 타이밍
app-diagnostics.txt      = on       ← performance-probe의 전제 (마스터 노브)
performance-probe.txt    = on       ← event-loop delay
```

판정 기준:
- 컴파일 시간이 **작으면(<300ms)** → JIT 관련 항목(4.3, 4.4) 전부 폐기, 네트워크로 전환
- 컴파일 시간이 **크면(>1s)** → Tier 3의 PGO/할당자 우선순위 상승

> 주의: 진단을 켜면 로드 타이밍 자체가 교란된다(`WPE2444_RUNTIME.md` 참조:
> 500ms FCP 폴링, waterfall, 하트비트). **측정용 실행과 A/B용 실행을 분리할 것.**

### 4.2 최우선 후보: `jsc-ram.txt = 1024`

**근거:**
- 현재 512MB. 기기는 앱 실행 중 약 1GB 여유.
- `forceRAMSize`는 RAM을 예약하지 않는다. JSC에게 "이 기계는 메모리가 이만큼"이라
  알려주는 값이고, JSC는 이걸로 GC 힙 성장 휴리스틱을 잡는다. 낮으면 GC를 자주 돈다.
- main.c:2401 b70 주석이 방향을 증언: *"128MB는 하이드레이션 내내 GC thrash —
  JIT 티어로 못 사는 느림"*. 512는 그걸 피해 Berry 봉투를 가져온 값이지
  **2.44.4에서 최적으로 측정된 값이 아니다.**
- 사용자 관찰 "네이버 스켈레톤이 엄청나게 느리다" = 스켈레톤 페인트 후 실제 콘텐츠까지의
  구간 = JS 실행 + DOM 구축 + **GC**. GPU/네트워크 증상이 아니다.

**리스크:** MemoryPressureHandler 및 staged governor와의 상호작용. 리셋 이력
(vm_pageio@301) 감시 필요. 롤백은 파일 삭제.

### 4.3 `jsc-regexp-jit.txt = on`

기대치 50~300ms (2.2 참조). 2.40.5 production split을 관성으로 계승한 값이고
2.44.4에서 재검증된 적 없다. 2.44.4에는 YARR JIT가 쓰는 것과 동일한 executable
allocator / QNX icache flush 패치(`BB10_WPE2444_QNX_JIT_CACHEFLUSH_V1`)가 들어가
있고 baseline+DFG가 그 위에서 안정적이다. 공짜 테스트.

### 4.4 방향이 열린 A/B (측정 없이는 부호도 모름)

| 노브 | 시도 | 가설 |
|---|---|---|
| `jsc-concurrent-jit.txt` | off | 듀얼코어에서 DFG 컴파일 스레드 + Nicosia 페인트 + 네트워크 프로세스가 코어 2개 경합. 로드 구간엔 손해일 수 있음 |
| `jsc-dfg-threshold.txt` | 3000 | 로드 JS는 대부분 1회 실행 → 티어업을 늦추면 낭비 컴파일 감소. 반대일 수도 |
| `jsc-baseline-threshold.txt` | 1000 | 위와 동일 |
| `memory-resource-cache-mb.txt` | 128 | 서브리소스를 RAM에 더 유지 ("램 공격적 사용"의 두 번째 축) |
| `max-connections-total.txt` | 32 | 네이버는 다중 호스트. HTTP/2라 per-host는 덜 중요 |

### 4.5 Tier 1 실행 규칙

- **한 번에 하나만.** b10/b11이 3회 평균을 썼으므로 동일하게 유효 3회.
- b11 설치 직후 첫 실행이 FCP 19,553 / load 43,475였던 전례가 있다.
  **cold/network 이상값은 제외하되 제외 사실을 기록할 것.**
- `app-diagnostics.txt=on`은 타이밍을 교란한다. A/B 측정 시엔 off.

---

## 5. Tier 2 — 앱만 빌드 (중간 비용)

`BB10Browser44` 재빌드. WPE 엔진은 건드리지 않음.
빌드 규칙은 `bb10browser-workflow-rules` 메모리 참조 (buildId 자동 증가, 설치는 사용자가 직접).

### 5.1 최우선: 콘텐츠 필터 확장

**근거: 지금까지 측정된 최대 단일 이득이다.** b10에서 필터 + DNS prefetch가
load 13900→11570 (약 2.3초)를 만들었다. 현재 6,768룰에서 멈춰 있다.
`docs/ADGUARD_FILTER_SNAPSHOT.md` 참조.

b11 결과(CPU 최적화 = 0 이득)와 b10 결과(요청 감소 = 2.3초)를 붙여 읽으면,
**Tier 3 전부를 합친 것보다 이쪽이 클 가능성이 있다.**

검토 대상:
- 룰셋 확대 (서드파티 트래커/광고 도메인)
- 컴파일된 content extension의 startup 비용 확인 (compiled-store ID 캐시가 이미 있음)
- 차단이 네이버 기능을 깨지 않는지 회귀 확인

### 5.2 prefault와 첫 네트워크 요청 중첩 — **미검증, 조사 필요**

prefault가 922ms이고 그동안 네트워크가 놀고 있다면, 첫 요청을 prefault와 겹치게
만들어 대부분을 회수할 수 있다.

**현재 직렬 여부를 확인하지 않았다.** main.c:1980의 b79/b81 prefault 구현과
WebView 생성/내비게이션 시작 순서를 확인해야 한다.
`prefault → WebProcess 기동 → 내비게이션` 직렬이면 실제 건이다.

> 이 항목은 **가설**이다. 확인 전에 착수 금지.

### 5.3 소규모

- 네이버 주요 호스트 preconnect
- `jsc-ram.txt` 상한(현재 1024) 확대 필요 여부 — Tier 1 4.2 결과에 따라
- ~~`jitPolicyScale` 범위 확대~~ — JSC가 클램프하므로 무의미 (2절 참조)

---

## 6. Tier 3 — 엔진 빌드 (가장 비싼 비용)

`BB10Browser_2444`. named volume만 사용, bind mount 금지 (`AGENTS.md`).
대형 빌드 전 사용자 확인 필수.

### 6.0 전제조건: 3.1의 `_INIT` 버그를 먼저 고칠 것

**이걸 안 고치면 아래 모든 플래그 작업이 조용히 무시되고 매니페스트는 계속
적용됐다고 거짓말한다.** 비용 거의 0. Tier 3의 첫 작업이어야 한다.

### 6.1 할당자 — 빌드측에서 유일하게 살아남은 항목

`USE_SYSTEM_MALLOC=ON` 확인됨 (1.4절). 결과:
- bmalloc 비활성 → FastMalloc이 QNX 범용 malloc으로 폴백
- WebKit은 DOM 노드/JSC 셀 백킹스토어/`WTF::String`을 대량 할당. bmalloc은 정확히
  그 패턴용 per-thread 캐시 할당자다. 네이버 하이드레이션 = 수백만 객체.
- **연쇄 피해**: QNX malloc 8바이트 정렬 → Clang SLP가 16바이트 정렬 `vst1.64` 생성
  → SIGBUS(`WebsiteDataStoreConfiguration`) → `-fno-slp-vectorize`를 **엔진 전체에**
  강제 중. (단, 루프 벡터화는 살아있음. SLP만 꺼진 것이므로 이 손실 자체는 수 % 수준)

두 갈래:

| 경로 | 내용 | 리스크 |
|---|---|---|
| **싼 길**: mimalloc 정적 인터포지션 | WPEWebProcess에 정적 링크해 malloc 인터포즈. mmap만 필요. 기본 16바이트 정렬이라 `-fno-slp-vectorize`도 회수 가능. WebKit 소스 수술 없음 | libc 내부가 자기 malloc으로 잡은 포인터를 mimalloc `free`로 넘기면 크래시(고전적 인터포지션 위험). **QNX `ldqnx`의 심볼 우선순위가 ELF 규칙을 따르는지 선행 확인 필수** |
| **정공법**: bmalloc QNX 포팅 | 2.44 bmalloc은 Linux/Darwin/Windows/PlayStation/Haiku OS 추상화 보유. `BPlatform.h` + `VMAllocate.h`(mmap/munmap/`posix_madvise`/mprotect)에 QNX 분기 추가 | 규모 미확정. 착수 전 스파이크 필요 |

**기대치: 미측정.** Tier 1 4.1의 결과가 CPU 바운드를 가리킬 때만 착수.

### 6.2 PGO — 최대 레버, 실현가능성 미검증

- 66MB 라이브러리 + Krait L1 icache 16KB. 이 규모에서는 코드 레이아웃이 거의 전부.
- 브라우저 엔진 PGO 업계 통상치 10~20% (CPU 바운드 작업 대비).
- 절차: `-fprofile-generate=` 계측 빌드 → 기기에서 네이버 수 회 로드 →
  `LLVM_PROFILE_FILE`로 `.profraw` 회수 → 호스트 `llvm-profdata merge` →
  `-fprofile-use=` 재빌드.
- **단일 관문: compiler-rt profile 런타임을 QNX ARM에 링크할 수 있는가.**
  안 되면 대안 없음 (AutoFDO는 perf 필요, QNX엔 없음).
- **하루짜리 스파이크로 판정 가능. 착수 전 반드시 스파이크.**

### 6.3 `-ffunction-sections -fdata-sections -Wl,--gc-sections`

- LTO와 달리 GCC 9.3 링커로 가능. 현재 미적용 확인됨(1.4절).
- 66MB 축소 → 페이징 압력/prefault 감소. **저위험, 기대치 소.**
- 6.0 수정 후에 시도.

### 6.4 `-mtune=cortex-a15` (실제로 적용)

- 현재 적용 안 됨(3.1). 6.0 수정하면 자동으로 들어옴.
- 가치는 명령어 스케줄링뿐. Krait은 A15와 유사한 3-wide OoO라 프록시로 타당.
- **기대치 미측정. `-mtune=krait`는 probe-only, `-mcpu=krait`는 배제 상태 유지**
  (memory: `bb10-node-and-device-access` 계열 규칙).

### 6.5 VFPv4 / FMA — **권장하지 않음**

- `vdiv` 4,196개로 FP는 정수 나눗셈보다 훨씬 많이 쓰인다. 표면상 매력적.
- **그러나:** Clang 기본 `-ffp-contract=on`이 `a*b+c`를 `vfma`로 융합 → IEEE double
  곱셈+덧셈과 비트 단위로 달라진다. JSC는 C++ 경로(LLInt slow path, DFG 상수 폴딩)와
  JIT 생성 코드가 **동일한 결과**를 내야 한다. 어긋나면 재현 불가능한 JS 정확도 버그.
- 하려면 `-ffp-contract=off` 필수 → 이득 대폭 축소.
- **idiv 논지가 실측으로 무너진 직후다. 측정 없이 FP 이득을 예측하지 않는다.**
  프로파일 없이 착수 금지.

### 6.6 Tier 3에서 하지 말 것

2절 전체 + LTO. 특히 `+idiv`는 2.1에서 실측 기각됨.

---

## 7. 권장 실행 순서

```
1. Tier 1 §4.1   측정 분해 (jsc-compile-report=all, network-trace=on)   ← 다른 전부의 전제
2. Tier 1 §4.2   jsc-ram.txt=1024                                        ← 스켈레톤 직격 가설
3. Tier 1 §4.3   jsc-regexp-jit.txt=on
4. Tier 3 §6.0   _INIT/매니페스트 버그 수정 (코드만, 빌드 없음)
5. Tier 2 §5.1   콘텐츠 필터 확장                                        ← 입증된 최대 레버
6. Tier 2 §5.2   prefault/네트워크 중첩 여부 조사 (코드 읽기)
7. Tier 3 §6.2   PGO 실현가능성 스파이크
8. Tier 3 §6.1   할당자 (1번이 CPU 바운드를 가리킬 때만)
```

1~3은 오늘 가능하다. 4는 빌드 없이 코드만. 5부터가 실제 비용.

---

## 8. 전체 기대치 — 정직한 추정

**시나리오 A (네트워크 지배, b11 증거가 가리키는 쪽)**: CPU ~4s / 네트워크 ~6.5s / 시작 ~1s
→ Tier 3 전부 합쳐 중첩 보정 후 약 **-1.1s → load ~10.5s (약 9%)**

**시나리오 B (CPU 지배)**: CPU ~7s / 네트워크 ~3.5s / 시작 ~1s
→ 약 **-1.9s → load ~9.7s (약 16%)**

FCP는 덜 움직인다 (**5~12%**, 3.6~3.9s). prefault는 922ms → ~670ms로
**가장 신뢰도가 높다**(유일하게 직접 측정되는 값).

**항목들은 선형 가산되지 않는다.** PGO는 다른 최적화가 건드린 동일 코드의 레이아웃을
개선하고, 할당자를 바꾸면 PGO 프로파일 대상이 달라진다. 실제 누적은 단순합의 70~80%.

**배수 단위 변화는 이 목록에 없다.** 그건 네트워크 경로(요청 수/호스트 수/TLS 핸드셰이크)
또는 아키텍처 변경(WPE 2.46 Cairo→Skia + GPU 래스터, libstdc++ 9.3 제약 재등장하는
별개 포팅 프로젝트)에나 있다.

---

## 9. 재현 명령

### 9.1 Windows 노드 접속

```bash
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 WOOSIK@192.168.0.9
```

**셸이 cmd다.** `docker run ... bash -lc "..."` 중첩 인용이 깨진다. base64로 감쌀 것:

```bash
B64=$(base64 < script.sh | tr -d '\n')
ssh -i ... WOOSIK@192.168.0.9 \
  "docker run --rm --mount type=volume,src=<vol>,dst=/artifacts,readonly \
   bb10browser-clang17-qnx:2444-r1 bash -lc \"echo $B64 | base64 -d | bash\""
```

### 9.2 ELF 검사 (read-only 마운트만, AGENTS.md 준수)

```bash
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
RE=/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf   # LD_LIBRARY_PATH 없으면 libctf-nobfd.so.0 오류
OD=/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-objdump
$RE -A "$L"                     # ARM build attributes
$RE -d "$L" | grep -i symbolic  # DYNAMIC flags
$RE -r "$L" | grep -c JUMP_SLOT
```

### 9.3 나눗셈 호출 지점 카운트 — **grep 형식 함정 주의**

objdump 실제 출력 형식:
```
blx	20d344 <__udivsi3@plt+0x4>
```
- **`bl`이 아니라 `blx`** (ARM/Thumb 인터워킹, PLT 스텁이 ARM 코드)
- **`@plt`가 아니라 `@plt+0x4`** (오프셋 붙음)
- 심볼명은 `__aeabi_idiv`가 **아니라** `__divsi3`/`__udivsi3` 계열 (Clang QNX EABI libcall 이름)

올바른 패턴:
```bash
grep -cE "blx?\s+[0-9a-f]+\s+<(__divsi3|__udivsi3)@plt" dis.txt
```
잘못된 패턴(둘 다 0을 반환해 오판을 유발함):
```bash
grep -cE "bl.*<__aeabi_idiv>"      # 심볼명 틀림
grep -cE "bl.*<__divsi3@plt>"      # blx + 오프셋 누락
```

### 9.4 빌드 설정 확인

```bash
grep -E '^(ENABLE_JIT|USE_SYSTEM_MALLOC|CMAKE_CXX_FLAGS)' /build/bootstrap/CMakeCache.txt
grep -oE '\-mtune=[a-z0-9-]+' /build/bootstrap/build.ninja | sort | uniq -c   # 현재 0건
grep -oE '\-march=[a-z0-9.+-]+' /build/bootstrap/build.ninja | sort | uniq -c
```

---

## 10. Codex 교차검증 요청 사항

우선 확인 요망:

1. **§2.1 idiv 기각이 타당한가.** 정적 호출 지점 수는 실행 빈도가 아니다.
   `TiledBackingStore` 계열 24개가 실제로 콜드인지 반박 가능한가?
2. **§3.1 `_INIT` 진단이 맞는가.** CMake 동작 이해가 정확한가?
   `CMAKE_C_FLAGS_INIT`이 기존 캐시에서 무시되는 게 확실한가?
3. **§6.1 mimalloc 인터포지션이 QNX `ldqnx`에서 성립하는가.** 실행 파일 심볼이
   공유 라이브러리 심볼을 인터포즈하는 ELF 규칙을 QNX가 따르는가?
4. **§6.2 compiler-rt profile 런타임의 QNX ARM 링크 가능성.**
5. **§5.2 prefault/네트워크 직렬 여부** — main.c 실제 확인 필요.
6. **§1.2의 두 추론이 과대해석인가.** b11이 0 이득이었다는 것만으로
   "래스터가 병목이 아니다"를 결론지어도 되는가? (b11은 3회 평균)

반박 시 근거를 실측으로 제시할 것. 이 문서의 §1은 전부 실측이며 §2는 실측 기반 기각이다.
§5.2, §6.1, §6.2와 §8은 **가설/추정**이다.
