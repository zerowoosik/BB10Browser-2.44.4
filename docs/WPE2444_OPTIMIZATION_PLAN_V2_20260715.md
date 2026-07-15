# [폐기됨] WPE 2.44.4 최적화 계획 V2 — Codex 교차검증 반영판

> **이 문서는 폐기됐다. `WPE2444_V2_REVIEW_VERDICT_20260715.md`를 볼 것.**
>
> Codex 재검증(`WPE2444_OPTIMIZATION_PLAN_V2_CODEX_REVIEW_20260715.md`)의 P0 4건이
> 전부 독립 실측으로 확인됐다. **V2가 내세운 신규 발견 2건이 모두 거짓이다:**
> - "ICU 28MB prefault = 최대 신규 후보" → prefault 13개 중 ICU 4개 전부 **MISS**
>   (`.so.66.1` vs 실제 `.so.66`, `open()` 실패 시 조용히 `continue`). 실제 39MB만 읽힘
> - "`jsc-ram`↔`mem-limit` 적대 = 핵심 통찰" → `WTF::memoryFootprint()`가 `movs r0,#0; bx lr`.
>   `USE_SYSTEM_MALLOC=ON`이라 periodic monitor가 통째로 무력. mem-limit은 기능상 no-op
>
> 그 외 확인된 오류: 단계 0은 측정 불가(`app_log()`가 diagnostics OFF에서 즉시 return),
> Soup 실제값은 6/17이 아니라 **6/256 하드코딩**(→ `total=32`는 확대가 아니라 축소),
> 무효 노브는 "정확히 4개"가 아니라 최소 6개, kill threshold는 비활성이 아니라 RAM 기반 fallback.

작성일: 2026-07-15
앱 HEAD: `73a9c82` (Resolve Telegram image capability probe) / `main.c` 11,501줄
엔진 artifact: `bb10browser-2444-artifacts-retention-v7-r1`
기기: `BLACKBERRY-2DEB` / Q20 / BB10 10.3.3 / 페이지 `https://m.naver.com/`

## 이 문서의 지위

- **`WPE2444_OPTIMIZATION_PLAN_20260715.md`(V1)를 대체한다.** V1은 폐기.
- `WPE2444_OPTIMIZATION_CODEX_REVIEW_20260715.md`(Codex 리뷰)의 지적을 실측으로
  검증한 결과를 반영했다.
- **Codex 리뷰는 검증 가능한 주장 12건 중 12건이 맞았다.** V1의 오류를 다수 잡았다.
- 검증은 전부 Windows 노드(`WOOSIK@192.168.0.9`) SSH를 통한 read-only 검사로 수행.
  소스 수정·빌드·설치 없음.

---

## 1. Codex 리뷰 판정 — 12/12 확인됨

| # | Codex 주장 | 판정 | 실측 근거 |
|---|---|---|---|
| §2.1 | b10/b11은 현재 기준선이 아님. HEAD는 b10에서 48커밋 뒤 | **맞음** | `git log -1` = `73a9c82`. `git rev-list --count 9954d86..HEAD` = **48**. `main.c` 193줄 추가/32줄 삭제 |
| §2.2 | b11 해석 과대 | **맞음** | 3회 측정 + 3개 변경 동시 적용 + FCP/load만 측정. "래스터가 병목 아님"은 결론이 아니라 정황 |
| §2.3 | b10의 2.3초를 필터+DNS에 전부 귀속 불가 | **맞음** | b10에 Page Cache·진단·패키징·startup 정책이 함께 들어감 |
| §2.4 | 현재 기기 GPU 설정이 코드 기본값과 다름 | **맞음** | 아래 1.1 |
| §2.5 | 앱이 쓰지만 엔진이 안 읽는 노브 4개 | **맞음** | 아래 1.2 |
| §2.6 | 현재 진단이 켜져 있어 측정 오염 | **맞음** | `app-diagnostics.txt=on`, `performance-probe.txt=on` |
| §2.7 | `-mtune`이 cc1에 전달 안 됨 | **맞음, 그리고 더 강함** | 아래 1.3 |
| §3.1 | WebProcess memory pressure 한도가 256MB | **맞음** | `main.c:148` `#define BROWSER_WEBPROC_MEM_LIMIT_MB 256` |
| §3.1 | `preconnect.txt` 노브가 이미 존재 | **맞음** | `main.c:5315`, 스크립트 `main.c:5193`. 현재 `off` |
| §3.3.C | 패키지 DSO는 66MB가 아니라 ~37MB | **맞음** | staged `libWPEWebKit-2.0.so.1` = **36,959,584 bytes** |
| §4.1 | prefault→navigation은 완전 직렬 | **맞음** | `main.c:11342` `browser_prefault_runtime()` |
| §4.7 | RELATIVE 10ms는 측정값이 아님 / relocation 축소는 prefault를 줄이지 않음 | **맞음** | V1의 10ms는 추정. prefault는 dlopen 이전 바이트 read라 relocation과 무관 |

### 1.1 현재 기기 실제 설정 (2026-07-15 실측)

**V1의 근본 오류: 코드 기본값 표를 실행 중 설정처럼 서술했다.** 실제 기기:

```
upload-budget.txt      = 0        ← V1의 "1MB마다 glFinish로 GPU가 막혀 있다"는 거짓
gpu-fence.txt          = 0        ← 정기 fence 이미 해제
upload-band-kb.txt     = 512      ← 코드 기본값 128보다 공격적
texture-budget-mb.txt  = 128
app-diagnostics.txt    = on       ← 측정 오염 중
performance-probe.txt  = on       ← 측정 오염 중
cache-model.txt        = document-viewer
nicosia-painting-threads.txt = 1
preconnect.txt         = off
content-filter.txt     = on
dns-prefetch.txt       = naver
network-trace.txt      = off      ← 어차피 무효 (1.2)
mem-guard.txt          = 300
webfont-block.txt      = on
kinetic-scroll.txt     = off
idle-prepaint-viewports.txt = 6
active-frame-ms.txt / loading-frame-ms.txt = 16
ua.txt                 = safari
prefault-libs.txt      = on
```

`jsc-*.txt`와 `mem-limit-mb.txt`는 **하나도 없다** → JSC/메모리 노브는 전부 코드 기본값
(`forceRAMSize=512MB`, `regexp_jit=false`, `jit=dfg`, `mem_limit=256MB`).

**GPU 동기화는 이미 전부 풀려 있다. 더 풀 여지가 없다.** Codex §2.4 결론이 맞다.

### 1.2 노브 소비 지도 — 완전 감사

엔진 artifact(lib + WebProcess + NetworkProcess)와 앱측 backend 소스를 전수 grep한 결과.
Codex는 4개를 지목했고, 정확히 그 4개다.

| 노브 | 소비 위치 | 상태 |
|---|---|---|
| `upload-budget` (`BB10_WPE_UPLOAD_FINISH_BYTES`) | 엔진 lib | 작동 |
| `upload-band-kb` (`BB10_WPE_UPLOAD_BAND_KB`) | 엔진 lib | 작동 |
| `texture-budget-mb` (`BB10_WPE_TEXTURE_BUDGET_MB`) | 엔진 lib | 작동 |
| `tile-coalesce` (`BB10_WPE_COALESCE_TILE_UPDATES`) | 엔진 lib | 작동 |
| `smooth-first` (`BB10_WPE_SMOOTH_FIRST`) | 엔진 lib + backend | 작동 |
| `gpu-fence` (`BB10_WPE_GPU_FENCE`) | **앱측 backend** | 작동 |
| `render-downscale` (`BB10_WPE_RENDER_SCALE_PCT`) | **앱측 backend** | 작동 |
| `min-frame-ms` (`BB10_WPE_MIN_FRAME_MS`) | **앱측 backend** | 작동 |
| `rlimit-*` (`BB10_WPE_RLIMIT_*`) | env wrapper | 작동 |
| `max-connections-per-host.txt` | **없음** | **무효** |
| `max-connections-total.txt` | **없음** | **무효** |
| `memory-resource-cache-mb.txt` | **없음** | **무효** |
| `network-trace.txt` | **없음** | **무효** |

> V1 보강: `GPU_FENCE`/`RENDER_SCALE_PCT`/`MIN_FRAME_MS`는 엔진 lib에 문자열이 없어
> 무효처럼 보이지만 **앱측 `tools/runtime/wpe-bb10-backend.c`가 소비한다.** 정상.
> 무효 판정은 위 4개뿐이다.

**V1 §4.4의 `max-connections-total=32`, `memory-resource-cache-mb=128` 제안은 폐기.
V1 §4.1의 측정 계획이 `network-trace.txt=on`에 의존했는데 그것도 무효다.**
리소스 타이밍은 앱의 PerformanceResourceTiming waterfall을 써야 한다 (Codex §2.6).

### 1.3 `-mtune`은 no-op — Codex보다 강한 결론

Clang 17.0.6 / `--target=arm-unknown-nto-qnx8.0.0eabi`에서 직접 측정:

```
A) -mtune=cortex-a15         → cc1의 "-tune-cpu": 0회.  "-target-cpu"는 "generic"
B) 프로젝트 driver 경유       → 0회
C) -Xclang -tune-cpu 형식     → 1회 (이 형식만 전달됨)

D) 오브젝트 바이트 비교:
   -mtune 없음   md5 = aa43fa7318dcb529fdef8500ab5804af
   -mtune=a15    md5 = aa43fa7318dcb529fdef8500ab5804af   ← 동일
```

**`-mtune`은 코드 생성을 1비트도 바꾸지 않는다.**

따라서 V1 §3.1의 "`-mtune` 미적용 버그"는 **성능 버그가 아니라 진실성 버그다.**
`_INIT`→`FORCE`로 고쳐 build.ninja에 `-mtune`이 보이게 만들어도 결과는 동일하다.
고칠 가치는 **빌드 기록의 정직성**에 있지 속도에 있지 않다. 우선순위를 그에 맞게 낮춘다.

(매니페스트가 `mtune=cortex-a15`를 하드코딩 `printf`로 출력하는 것은 여전히 사실이며,
readback으로 바꿔야 한다. `build-wpe2444-bootstrap.sh:1718` 부근.)

---

## 2. Codex 리뷰에서 약한 부분

### 2.1 §2.2의 painting threads 언급은 허수아비

Codex는 "b11로 Nicosia painting thread 증가가 스크롤에 효과가 없다고 확정할 수 없다"고
반박했으나, V1은 그런 주장을 한 적이 없다. V1은 *로드*에 대해 ~0이고 *스크롤*에는
도움될 수 있다고 썼다. 결론은 같으므로 실무 영향 없음.

### 2.2 §4.7의 idiv 기각 근거가 실측을 반영하지 않음

Codex: *"정적 call-site 수는 동적 실행 빈도가 아니므로 idiv가 수학적으로 완전히 0이라고
단정할 수는 없다."*

형식적으로 맞다. 그러나 V1의 근거는 정적 개수만이 아니라 **호출자 분포**였다:

```
JSC::MarkedSpace::initializeSizeClassForStepSize   call_once → 실행 1회
JSC::JSBigInt::*                                   네이버 BigInt 미사용
WebCore::BMPImageReader::processNonRLEData         BMP 서빙 없음
WebCore::TiledBackingStore::*                      타일 좌표, 로드당 수백 회
```

여기에 더해 **64비트 나눗셈 41개는 ARMv7 SDIV/UDIV가 32비트 전용이라 idiv로 원천적으로
가속 불가**다. 실행 빈도를 몰라도 이건 상한이 정해진다.

실무 결론은 Codex와 동일(제외)하므로 다투지 않는다. 다만 기각 근거는 "기대치가 작아서"가
아니라 **"가속 대상이 콜드 경로이고 절반은 원천적으로 대상 외"**로 기록한다.

---

## 3. 양쪽 다 놓친 것

### 3.1 `libicudata.so.66` 28MB가 매 실행 prefault된다 — **최대 신규 후보**

`main.c:1992` `browser_prefault_runtime()`의 대상 목록:

```c
"lib/libWPEWebKit-2.0.so.1",     // 36,959,584 bytes
"lib/libicudata.so.66.1",        // 28,040,400 bytes   ← 28MB
"lib/libicui18n.so.66.1",        //  2,797,632 bytes
"lib/libicuuc.so.66.1",
"lib/libcairo.so.2",
...
```

staged 런타임 총 84MB 중 **ICU data 혼자 28MB**이고, 매 실행 순차로 읽힌다.
prefault 922ms의 상당 부분이 여기 있을 수 있다.

ICU 66 full data는 전 로케일·전 collation·전 timezone·전 converter를 담는다.
이 앱이 필요한 것은 대략 ko/en + 필수 항목이다. ICU data filtering
(`ICU_DATA_FILTER_FILE`)으로 수 MB까지 줄이는 것이 통상 가능하다.
**엔진 재빌드 없이 ICU만 재빌드하면 된다** — DSO의 `--gc-sections`보다 규모가 크고
리스크 구조가 단순하다.

기존 ICU 빌드 통제권은 이미 있다 (`Fix ICU pkgdata output filename on QNX`,
`Normalize ICU data link on QNX` 커밋 이력).

**주의:**
- WebKit이 ICU에서 쓰는 것: collation, normalization, **break iteration(줄바꿈 - 필수)**,
  **converters(EUC-KR 등 레거시 한글 인코딩 - 필수)**, timezone.
- `brkitr`와 한국어 관련 converter를 지우면 텍스트 레이아웃/인코딩이 깨진다.
- 드라이버에 `-DU_DISABLE_RENAMING=1`이 있으므로 심볼 처리 주의.
- **prefault가 파일 크기에 비례하는지 먼저 확인할 것.** 데이터가 demand-page된다면
  prefault를 안 걸면 그만이지, 굳이 trim이 필요 없을 수도 있다.
  → 저비용 선행 실험: **`libicudata`를 prefault 목록에서만 빼고 측정** (앱-only).

> 이 항목은 **가설**이다. prefault 로그의 파일별 소요를 먼저 볼 것.

### 3.2 `jsc-ram`과 `mem-limit-mb`는 함께 움직여야 한다

Codex는 256MB 사실을 찾았지만 "그러니 768부터"로만 처리했다. 실제 관계는 **적대적**이다:

| 값 | 현재 | 역할 |
|---|---|---|
| `JSC_forceRAMSize` | 512MB | JSC에게 "이 기계 RAM은 512MB" → GC 힙 성장 휴리스틱 |
| `webkit_memory_pressure_settings_set_memory_limit` | **256MB** | WebProcess 풋프린트가 이에 근접하면 압박 → 캐시 해제 + full GC |

JSC는 512MB 기계 기준으로 힙을 키우려 하는데, 압박 핸들러는 256MB 풋프린트(JS 힙 +
DOM + 텍스처 전부 합산)에서 조인다. **`jsc-ram`만 1024로 올리면 이 불일치가 커진다** —
JSC는 더 게을러지고 압박은 똑같이 일찍 터져서, 압박 유발 full GC가 늘어 오히려
느려질 수 있다.

`mem-limit-mb.txt` 노브가 존재한다 (`main.c:7786`, 범위 128–1536, 현재 파일 없음 → 256).
kill threshold는 0.0으로 비활성 상태(`kill_disabled=1`).

**따라서 올바른 실험은 단독이 아니라 쌍이다.** 아래 4.2 참조.

기기에 `mem-guard.txt = 300`도 설정돼 있어 3자 상호작용을 확인해야 한다.

---

## 4. 수정된 계획

### 단계 0 — 새 기준선 (필수 선행)

V1의 FCP 4110 / load 11570 / prefault 922는 **48커밋 전 앱의 값이다. 폐기.**

```
app-diagnostics.txt   = off
performance-probe.txt = off
```
현재 HEAD + 현재 설정으로 유효 5회. FCP / loadEvent / prefault / scroll FPS /
검은 화면·타일 손상을 분리 기록. b10/b11은 참고 열로만 보존.

### 단계 1 — 진단 1회 (별도 프로필, 성능 기준선 아님)

```
app-diagnostics.txt   = on
performance-probe.txt = on
jsc-compile-report.txt = all
```

확인:
- Baseline/DFG compile time
- event-loop delay
- **PerformanceResourceTiming waterfall** (`network-trace.txt`는 무효)
- **prefault 파일별 소요** ← 3.1 판정용
- WebProcess memory pressure 이벤트 빈도 ← 3.2 판정용

**V1의 판정 규칙은 폐기한다** (Codex §3.1 지적 수용):
~~`compile < 300ms → JIT 후보 폐기` / `compile > 1s → PGO 우선`~~
JIT compile time은 JIT가 절약한 실행 시간을 알려주지 않는다. RegExp JIT 비용은
Baseline/DFG 합계와 다르다. 컴파일 시간은 **참고 지표**일 뿐 판정 기준이 아니다.

### 4.1 Tier 1 — 빌드 없음

경로: `/accounts/1000/shared/misc/BB10Browser44/`. 진단 OFF 상태에서 **한 번에 하나씩**,
교차 순서로 최소 3회(가능하면 5회). 이상값은 삭제하지 말고 제외 사유를 기록.

| 순서 | 노브 | 값 | 비고 |
|---|---|---|---|
| 1 | `mem-limit-mb` + `jsc-ram` | 아래 4.2 | 쌍으로 |
| 2 | `jsc-regexp-jit` | `on` | 단독. 기대치 미측정 |
| 3 | `preconnect` | `naver` | 현재 `off`. 단 비-naver 사이트에도 스크립트 삽입됨(→ Tier 2) |
| 4 | `content-filter` | `on`/`off` | 현재 룰셋의 **단독** 효과 분리. compiled-store 준비된 실행만 |
| 5 | `jsc-concurrent-jit` | `off` | 후순위. 부호 불명 |
| 6 | `jsc-dfg-threshold` / `jsc-baseline-threshold` | 한 값씩 | 후순위 |
| 7 | `nicosia-painting-threads` | `2` | **scroll FPS로만 측정.** load 지표 아님 |

**폐기**: `max-connections-total`, `memory-resource-cache-mb` (무효 노브),
`network-trace` (무효), `cache-model=1` (eMMC write + `vm_pageio` 리셋 이력과 충돌).

### 4.2 메모리 쌍 실험 (Tier 1 최우선)

현재: `forceRAMSize=512` / `mem_limit=256` / `mem-guard=300`

```
A. baseline           jsc-ram 없음(512),  mem-limit-mb 없음(256)
B. 압박 완화 단독      jsc-ram 없음(512),  mem-limit-mb = 512
C. 쌍 상향            jsc-ram = 768,      mem-limit-mb = 512
D. 추가 상향          jsc-ram = 1024,     mem-limit-mb = 768   ← C가 안정적일 때만
```

B를 먼저 보는 이유: **현재 불일치(512 vs 256) 자체가 원인일 수 있다.** JSC를 더 풀기
전에 압박 쪽을 맞춰보는 게 논리적으로 앞선다.

관찰: free RAM(`stat("/proc")` st_size), pressure 이벤트 빈도, GC 지표, 리셋 여부.

> b70 기록("128MB는 hydration 내내 GC thrash")은 **512 이상을 시험할 근거**이지
> 512→1024가 반드시 빠르다는 증거가 아니다 (Codex §3.1 수용).

### 4.3 Tier 2 — 앱만 빌드

무빌드 A/B에서 이득이 확인된 것만 코드화.

| 항목 | 내용 |
|---|---|
| **libicudata prefault 제외 실험** | 3.1. 목록에서만 빼고 측정. 가장 싼 검증 |
| Naver host-scoped preconnect | `location.hostname`이 naver 계열일 때만 삽입 (현재 전 사이트) |
| 선별 콘텐츠 필터 확대 | waterfall에서 느린 third-party host 추출 → 소규모 추가 → **`CONTENT_FILTER_IDENTIFIER` 반드시 변경** (안 바꾸면 이전 compiled store 재사용으로 오판) |
| 진단 로그 교정 | content filter 기본 ON인데 로그 source가 `default-off`로 출력됨 |

**prefault/HTTP 중첩은 구현하지 않는다** (Codex §4.1 수용). prefault는 `vm_pageio@301`
리셋 회피 안전장치이고, 중첩하면 sequential read + demand paging + TLS/DNS + child
startup I/O가 동시에 발생한다. 앱이 먼저 연 연결을 NetworkProcess가 재사용한다는 보장도
없다. 0.9초 은닉 이득보다 안정성 훼손 위험이 크다.

### 4.4 Tier 3 — 엔진/의존성 빌드

새 source/build/ccache/artifact named volume. 빈 build volume에서 fresh configure.
bind mount 금지. retention-v7은 롤백 기준으로 보존.

| 우선 | 항목 | 비고 |
|---|---|---|
| 1 | **ICU data trim** | 3.1. 엔진 재빌드 불필요, ICU만. Tier 2 실험이 prefault 비례를 확인한 뒤 |
| 2 | 무효 노브 4개 엔진 연결 | Soup session/WebCore cache에 실제 적용됐다는 runtime 로그 게이트 필수. 문자열 존재 확인만으로 불충분 |
| 3 | build truth / manifest readback | `-mtune`이 no-op이므로 **성능 아닌 정직성** 작업. 우선순위 하향 |
| 4 | `--gc-sections` | **37MB 기준으로 기대치 재산정.** 66MB 기준 논지 폐기. version script / JSC constructor / child 시작 / JIT smoke 게이트 |
| 5 | SLP 재활성화 probe | 아래 |
| — | `-mtune` 적용 | **무의미** (1.3). `-Xclang -tune-cpu` 형식이 필요하고, 그마저 이득 미측정 |

**SLP 재활성화 (Codex §3.3.E 수용)**: V1은 "allocator 교체로 16바이트 정렬을 얻어
`-fno-slp-vectorize`를 회수"라고 했으나, 기존 SIGBUS는 이미 수술식으로 해결됐다
(aligned allocation + `noinline` + `optnone`). **allocator 전체 교체 전에, 수술식 패치를
유지한 채 전역 `-fno-slp-vectorize`만 제거하는 별도 probe가 더 직접적이다.**
리스크: 다른 경로의 잠복 정렬 SIGBUS. disassembly gate + 장시간 soak 필수, 다른 변경과
같은 artifact에 섞지 말 것.

### 4.5 장기 연구 (병목 실측 전 착수 금지)

Codex §4.2~4.5 전면 수용. V1은 이들을 과대평가했다.

| 항목 | 이유 |
|---|---|
| PGO | compiler-rt profile runtime이 QNX ARM에 없다. **"하루 스파이크 후 10~20%"는 틀린 프레이밍.** 포팅 + `.profraw` 보존 + 회수 경로 + version 일치까지 포함한 별도 과제 |
| mimalloc | QNX 포팅 + symbol preemption 검증 + cross-allocator free 위험 + 전 child process 일관성. allocation/GC 프로파일 없이 착수 금지 |
| bmalloc QNX 포팅 | 대형 R&D. `USE_SYSTEM_MALLOC=ON`이라는 사실만으로 QNX malloc이 병목이라 결론 낼 수 없다 |
| VFPv4/FMA | `vdiv` 정적 수는 FMA 유효 증거가 아님. `-ffp-contract` 변경은 JS 숫자 일관성/웹 호환성 위험 |

### 4.6 제외 확정

`idiv`(2.2), `-Bsymbolic-functions`/`-fno-semantic-interposition`(PLT 2,114/66MB, 기대치 작음),
relocation 최적화(prefault와 무관), LTO/ThinLTO(GCC 9.3 링커), `cache-model=1`(eMMC/reset),
GPU fence·drain 추가 해제(**이미 전부 0**), `-mcpu=krait`.
`-mtune=krait`은 probe-only 유지.

---

## 5. 기대치 — V1 §8 전면 폐기

V1의 "시나리오 A 9% / B 16%" 추정은 다음 이유로 무효다:

1. 기준선(4110/11570/922)이 48커밋 전 앱의 것이다.
2. `-mtune`·`--gc-sections`·relocation 기대치가 66MB 기준이었다 (실제 37MB).
3. `idiv`가 포함돼 있었다 (~0).
4. prefault 개선 근거가 relocation 축소였다 (무관).
5. Tier 1 항목 절반이 무효 노브였다.

**새 추정을 제시하지 않는다.** 단계 0의 새 기준선과 단계 1의 분해가 나오기 전까지
숫자를 만드는 것은 V1이 저지른 실수의 반복이다.

---

## 6. 유지할 빌드 경계 (Codex §7 전면 수용)

- 2.40.5 / 2.42.5 프로젝트·컨테이너·이미지·volume을 수정하거나 재사용하지 않는다.
- Mac 엔진 소스는 `/Users/zerowoo6/blackberry/dev/BB10Browser_2444`만.
- Windows 엔진 소스는 `C:\bb10dev\BB10Browser_2444`만.
- Docker는 named volume만. host bind mount 금지.
- 새 프로필은 별도 source/build/ccache/artifact volume.
- `-mtune=krait` probe-only, `-mcpu=krait` 사용 금지.
- retention-v7 artifact는 비교·롤백 기준으로 보존.
- **device 접근은 Windows 노드의 PLINK 경유** (`C:\bb10dev\bb10ssh\putty\plink.exe`,
  key `C:\bb10dev\bb10ssh\private.ppk`, `root@169.254.0.1`). Mac에서 직접 SSH 금지.
- 설치는 사용자가 직접. 대형 빌드 전 확인 필수.

---

## 7. 검증 방법 메모

### 7.1 Windows 노드 (셸이 cmd — 중첩 인용이 깨짐)

```bash
B64=$(base64 < script.sh | tr -d '\n')
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 WOOSIK@192.168.0.9 \
  "docker run --rm --mount type=volume,src=<vol>,dst=/artifacts,readonly \
   bb10browser-clang17-qnx:2444-r1 bash -lc \"echo $B64 | base64 -d | bash\""
```

### 7.2 기기 설정 읽기

```bash
ssh -i .../bb10_build_ed25519 WOOSIK@192.168.0.9 \
  "C:\bb10dev\bb10ssh\putty\plink.exe -batch -i C:\bb10dev\bb10ssh\private.ppk \
   root@169.254.0.1 \"cd /accounts/1000/shared/misc/BB10Browser44 && \
   for f in *.txt; do echo \\\"\$f = \$(cat \$f)\\\"; done\""
```

### 7.3 노브 소비 여부 확인

```bash
grep -aFc "BB10_WPE_<NAME>" libWPEWebKit-2.0.so.1.3.5   # 엔진
grep -oE 'BB10_WPE_[A-Z_]+' tools/runtime/wpe-bb10-backend.c | sort -u   # 앱 backend
```
**엔진에 없다고 무효가 아니다.** backend/wrapper를 반드시 같이 볼 것.

### 7.4 `-mtune` 전달 확인

```bash
clang-17 --target=arm-unknown-nto-qnx8.0.0eabi -march=armv7-a -mtune=cortex-a15 \
  -O2 -c t.c -o t.o -### 2>&1 | tr ' ' '\n' | grep -c 'tune-cpu'    # → 0
```
오브젝트 md5 비교가 최종 판정.

### 7.5 나눗셈 호출 지점 (grep 함정)

objdump 실제 형식: `blx 20d344 <__udivsi3@plt+0x4>`
- `bl`이 아니라 **`blx`**, `@plt`가 아니라 **`@plt+0x4`**
- 심볼은 `__aeabi_idiv`가 아니라 **`__divsi3`/`__udivsi3`**

```bash
grep -cE "blx?\s+[0-9a-f]+\s+<(__divsi3|__udivsi3)@plt" dis.txt
```
readelf는 `LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64` 필요.

---

## 8. 한 줄 결론

Codex 리뷰가 V1보다 정확하다. 지금 할 일은 **새 기준선 재작성 → 진단 1회 →
`mem-limit`/`jsc-ram` 쌍 실험 → RegExp JIT → preconnect → 필터 단독 효과**이고,
엔진 쪽은 **ICU data 28MB(신규 발견)와 무효 노브 4개 연결**이 `--gc-sections`나
`-mtune`보다 앞선다. PGO·allocator·VFPv4는 병목 실측 전까지 열지 않는다.
