# V2 Codex 재검증에 대한 판정 — 교차검증 종료 문서

작성일: 2026-07-15
검토 대상: `WPE2444_OPTIMIZATION_PLAN_V2_CODEX_REVIEW_20260715.md`
앱 HEAD: `73a9c82` / `main.c` 11,501줄
엔진 artifact: `bb10browser-2444-artifacts-retention-v7-r1`
이번 작업에서 수행한 변경: **없음** — 소스 수정, 빌드, 패키징, 설치, 기기 설정 변경 없음.
전부 read-only 검증.

---

## 0. 판정 요약

**Codex의 P0 4건 전부 독립 검증으로 확인됐다. V2는 실행하면 안 된다.**

| P0 | 주장 | 판정 | 내 독립 검증 |
|---|---|---|---|
| 1 | ICU 28MB prefault 전제가 틀림 | **확인** | prefault 13개 중 **4개 MISS**. 실제 40,941,764 bytes(39MB)만 읽힘 |
| 2 | `mem-limit-mb`는 기능상 no-op | **확인** | `memoryFootprint()` 4바이트 `movs r0,#0; bx lr`. artifact SHA 일치 |
| 3 | 단계 0은 측정 불가 | **확인** | `app_log()`가 diagnostics OFF에서 즉시 return |
| 4 | Soup 실제값은 6/256 | **확인** | 소스에 하드코딩. soup 디렉터리에 앱 env 참조 0건 |

추가로 **Codex가 옳고 내가 틀린 것 2건**, **양쪽 다 놓친 것 3건**, **미해결 모순 1건**이 있다.

V1 → V2 → V2검증을 거치며 내 제안의 오답률은 개선되지 않았다. V2에서 내가 새로 만든
"최대 신규 후보"(ICU 28MB)와 "핵심 통찰"(jsc-ram↔mem-limit 적대) **둘 다 틀렸다.**
이 문서는 그 사실을 기록으로 남긴다.

---

## 1. P0-1 — ICU prefault: 확인, 그리고 정량화

### 근거

`browser_prefault_runtime()` (`main.c:1994-2011`)은 13개 경로를 연다.
`assemble-runtime.sh`의 `copy_soname()`은 ELF SONAME으로 복사한다.
`open()` 실패 시 **로그 없이 `continue`** (`main.c:2044-2046`).

`bb10browser44-runtime-b45-release-r1` 전수 대조:

```
HIT     36,959,584  lib/libWPEWebKit-2.0.so.1
MISS             -  lib/libicudata.so.66.1      ← 실제 파일: libicudata.so.66
MISS             -  lib/libicui18n.so.66.1      ← 실제 파일: libicui18n.so.66
MISS             -  lib/libicuuc.so.66.1        ← 실제 파일: libicuuc.so.66
MISS             -  lib/libcairo.so.2           ← 실제 파일: libcairo.so.11602
HIT        488,028  lib/libpixman-1.so.42
HIT        328,788  lib/libjpeg.so.8
HIT      1,176,672  lib/libglib-2.0.so.0
HIT        538,616  lib/libsoup-3.0.so.0
HIT        149,144  lib/libnghttp2.so.38
HIT      1,286,288  lib/libepoxy.so.0
HIT          7,316  libexec/wpe-webkit-2.0/WPEWebProcess.bin
HIT          7,328  libexec/wpe-webkit-2.0/WPENetworkProcess.bin

총 prefault = 40,941,764 bytes (39.05 MiB), 9/13 성공
```

Codex의 "약 39MB"와 정확히 일치한다.

### V2에서 삭제할 항목

- ~~"ICU 28MB가 prefault 922ms의 상당 부분"~~ — **거짓. ICU는 prefault되지 않는다.**
- ~~"ICU만 prefault 목록에서 빼는 가장 싼 실험"~~ — 이미 빠져 있다.
- ~~"ICU data trim을 Tier 3 1순위"~~
- ~~결론의 "ICU data 28MB 최대 신규 후보"~~

### Codex가 짚지 않은 부분 (내 보강)

MISS 4개 중 **`libicuuc.so.66`(1.6MB)과 `libicui18n.so.66`(2.8MB)은 데이터가 아니라 코드다.**
`libcairo`(0.5MB)도 코드다. 합쳐 약 4.9MB의 **실행 코드가 prefault되지 않는다.**

이게 중요한 이유: b79/b81의 prefault 도입 목적은 성능이 아니라 **`vm_pageio@301` 커널 리셋
회피**였다(`main.c:1980` 주석). 코드 페이지를 demand-page하다 커널이 죽는 문제였다.
ICU/cairo 코드는 지금 그 보호를 못 받고 있다.

그런데 리셋은 (보고에 따르면) 멈췄다. 그렇다면 둘 중 하나다:
- ICU/cairo 페이징은 애초에 트리거가 아니었다 → prefault 범위를 **줄여도** 된다
- 리셋이 다른 이유로 멈췄다 → prefault의 실제 기여가 불명

**어느 쪽이든 `.66.1`→`.66` 수정은 하면 안 된다.** Codex 지적대로 지금까지 안 하던
30MB eager read를 새로 추가하게 된다. 이건 "버그 수정"이 아니라 **정책 변경**이다.

계측 후 오히려 **prefault 대상 축소**가 답일 수 있다 — 39MB 중 37MB가 libWPEWebKit 하나다.

---

## 2. P0-2 — `mem-limit-mb` no-op: 확인, 경로까지 추적

### 근거

artifact SHA가 Codex 것과 **일치**: `504fdd56c6568a247abdb3b052e150f2062dc71c45883cef4f366c40037b50e3`
(같은 바이트를 보고 있음을 확인)

```
심볼: 262869: 00d24495  4 FUNC LOCAL DEFAULT 13 _ZN3WTF15memoryFootprintEv

00d24494 <_ZN3WTF15memoryFootprintEv>:
  d24494:	2000      	movs	r0, #0
  d24496:	4770      	bx	lr
```

소스가 이유를 그대로 설명한다 (`Source/WTF/wtf/generic/MemoryFootprintGeneric.cpp`):

```cpp
size_t memoryFootprint()
{
#if !USE(SYSTEM_MALLOC) && (OS(LINUX) || OS(FREEBSD))
    return bmalloc::api::memoryFootprint();
#else
    return 0;
#endif
}
```

`USE_SYSTEM_MALLOC=ON` + `OS(QNX)` = **이중 탈락** → 0.

### 경로 확인 (Codex 주장의 핵심)

```cpp
// Source/WTF/wtf/MemoryPressureHandler.cpp:212
void MemoryPressureHandler::measurementTimerFired()
{
    size_t footprint = memoryFootprint();          // ← 0
    auto killThreshold = thresholdForMemoryKill();
    if (killThreshold && footprint >= *killThreshold) { shrinkOrDie(...); return; }
    setMemoryUsagePolicyBasedOnFootprint(footprint);   // ← 항상 0
    ...
}
```

QNX 패치(`BB10_WPE2444_QNX_PROCFS_PRIVATE_MEMORY`)가 고친 것은
`Source/WTF/wtf/unix/MemoryPressureHandlerUnix.cpp:112`의 `processMemoryUsage()`이고,
이 함수는 오직 다음에서만 쓰인다:

```
:158, :160   platformReleaseMemory()의 bytesFreed 로깅
:176         MemoryUsage { processMemoryUsage(), memoryFootprint() }  진단 struct
```

**`measurementTimerFired()`와 연결되지 않는다.** `ENABLE_PERIODIC_MEMORY_MONITOR=ON`이지만
모니터가 보는 값은 영구히 0이다. `mem-limit-mb=256/512/768`은 periodic policy에 영향이 없다.

### V2에서 틀린 것 (Codex 지적 수용)

- ~~"`jsc-ram`과 `mem-limit`이 적대적으로 충돌한다"~~ — **거짓.** 한쪽이 아예 안 돈다.
  V2가 "핵심 발견"으로 내세운 항목이 성립하지 않는다.
- ~~"256MB '근처'에서 pressure 시작"~~ — 실제는 fraction 기반(conservative 0.33 / strict 0.5).
- ~~"kill threshold는 0.0으로 비활성 상태(kill_disabled=1)"~~ — **거짓.** 소스 확인:

```cpp
std::optional<size_t> MemoryPressureHandler::thresholdForMemoryKill()
{
    if (m_configuration.killThresholdFraction)
        return m_configuration.baseThreshold * (*m_configuration.killThresholdFraction);
    switch (m_processState) {
    case Inactive: return thresholdForMemoryKillOfInactiveProcess(m_pageCount);
    case Active:   return thresholdForMemoryKillOfActiveProcess(m_pageCount);
    }
}
```
  `0.0` → nullopt → **RAM 기반 fallback으로 넘어간다.** 지금 발동 안 하는 이유는
  footprint가 0이어서일 뿐이다. footprint를 고치면 kill이 살아난다. Codex 경고가 맞다.

### 양쪽 다 놓친 것 (내 보강) — `USE_SYSTEM_MALLOC=ON`의 세 번째 대가

지금까지 이 설정의 비용을 둘로만 봤다:

1. 모든 할당이 QNX 범용 malloc 경유 (성능)
2. 8바이트 정렬 → `-fno-slp-vectorize` 전역 강제

**세 번째가 있다: WebKit의 footprint 회계 자체가 죽는다.**
→ periodic memory monitor 무력화
→ `mem-limit-mb` 노브, `WebKitMemoryPressureSettings` API 호출, b43 시절 256MB 튜닝이
  **전부 사문(死文)**

즉 **현재 WebKit 측 메모리 압박 전략은 아무 일도 하지 않는다.** 실제로 메모리를 규제하는
것은 앱측 governor뿐이다 (`main.c:124-152`, 전부 **시스템 free RAM** 기준):

```
BROWSER_GOV_CACHE_CLEAR_MB      800   free RAM < 800MB → cache clear 시도
BROWSER_GOV_SUSPEND_MB          680   free RAM < 680MB → 조건부 suspend
BROWSER_GOV_RESUME_MB           720   free RAM > 720MB → resume
BROWSER_MEM_GUARD_EMERGENCY_MB  300   free RAM < 300MB → emergency WebProcess 종료
BROWSER_MEM_GUARD_DEFAULT_MB    400   (기기 override: mem-guard.txt=300)
BROWSER_MEM_GUARD_MIN_MB        300   클램프 하한
```

Codex의 governor 값 4개 전부 확인됐다.

**이것이 `jsc-ram` 실험의 위험도를 바꾼다.** V2와 Codex 모두 "512→768 A/B"를 권하지만,
현재 **WebKit 측 backstop이 존재하지 않는다.** JSC 힙이 커져도 트림할 주체가 없고,
유일한 안전망은 free RAM 800/680/300 governor와 mem-guard다. 즉 `jsc-ram` 상향은
"WebKit이 알아서 조절하겠지"가 성립하지 않는 상태에서의 상향이다.
**768 시험 시 free RAM governor 발동 횟수를 반드시 같이 기록해야 한다.**

---

## 3. 미해결 모순 — b43 주석 vs 현재 바이너리

`main.c:144-147`:

```c
/* b43: 1024 disabled WebKit's own trims entirely — the phone dies at the
 * system level long before a footprint reading approaches 1GB. 256MB puts
 * the conservative/strict trim thresholds where the runaway actually runs
 * (readings 70-140MB), so the engine self-regulates again. */
#define BROWSER_WEBPROC_MEM_LIMIT_MB 256
```

이 주석은 **실측 관측을 주장한다** — "readings 70-140MB", "1024는 트림을 껐고 256은 살렸다".
그러나 현재 artifact에서 footprint는 영구히 0이다. **트림이 살아날 수가 없다.**

나는 이걸 "b43은 footprint가 작동하던 2.40.5 엔진에서 관측된 화석"으로 설명하려 했으나,
`dev/BB10Browser/tools/wpe/wpe-configure-probe.sh:133`에도 `-DUSE_SYSTEM_MALLOC=ON`이 있어
**이 설명은 성립하지 않는다.** (다만 이건 probe 스크립트이지 production 빌드 설정이라는
보장이 없다 — 2.40.5 트랙은 격리 대상이라 더 파지 않았다.)

**따라서 이 모순은 미해결이다.** 가능성:
- b43 관측이 다른 엔진/빌드에서 이루어졌다
- 70-140MB는 footprint가 아니라 다른 계측(앱 free RAM, `processMemoryUsage()` 로그)의 값이었다
- 주석이 관측이 아니라 추론이었다

**`mem-limit`을 건드리기 전에 이걸 먼저 해소해야 한다.** 코드가 X라고 주장하는데 바이너리가
Y인 상태이고, 어느 쪽이 stale인지 모르면 그 위에 실험을 쌓을 수 없다.
Codex는 이 모순을 지적하지 않았다.

---

## 4. P0-3 — 단계 0 측정 불가: 확인

`app_log()` (`main.c:1254-1262`):

```c
static void app_log(const char *format, ...)
{
    ...
    if (!g_app_diagnostics_enabled) {
        return;                    // ← 즉시 return
    }
```

prefault 결과는 `app_log("GATE0_PREFAULT files=%d mb=%lld ms=%lld ...")` **한 줄이 전부**다.
diagnostics OFF면 prefault 시간을 알 수 없다. FCP/loadEvent probe도 같이 죽는다.

**V2 단계 0("diagnostics OFF에서 FCP/load/prefault 기록")은 물리적으로 불가능하다.**
Codex의 Stage -1(앱-only 경량 측정 경로)이 선행되어야 한다는 결론이 맞다.

추가로 Codex 지적대로 loading cover 동작이 diagnostics 유무로 달라져(FCP 대신
load-finished/20초 timeout) **사용자가 보는 것 자체가 프로필마다 다르다.** timing 프로필과
release 프로필의 cover 동작을 통일해야 비교가 성립한다.

---

## 5. P0-4 — Soup 6/256: 확인

`Source/WebCore/platform/network/soup/SoupNetworkSession.cpp`:

```cpp
SoupNetworkSession::SoupNetworkSession(PAL::SessionID sessionID)
{
    // These values match Chrome 81. https://stackoverflow.com/a/30064610
    static const int maxConnections = 256;
    static const int maxConnectionsPerHost = 6;

    m_soupSession = adoptGRef(soup_session_new_with_options(
        "max-conns", maxConnections,
        "max-conns-per-host", maxConnectionsPerHost,
        "timeout", 0, nullptr));
```

`grep -rn 'BB10_WPE_MAX_CONNECTIONS' /src/Source/WebCore/platform/network/soup/` → **0건**

**실제값은 per-host 6 / total 256.** 앱 로그의 6/17은 의도값이지 적용값이 아니다.

Codex의 회귀 경고가 특히 날카롭다: **엔진이 앱 env를 읽도록만 고치면, 설정 파일이 없는
기본 실행도 256→17로 떨어진다.** 이건 현상 보존이 아니라 대규모 정책 변경이다.
V2가 "무효 노브 연결"을 Tier 3 2순위로 둔 것은 이 함정을 모른 채였다.

그리고 **V2의 `total=32` 제안은 확대가 아니라 256→32 축소였다.** 방향이 반대였다.

### no-op 지도 재감사 — "정확히 네 개"는 틀림

V2 §1.2의 "Codex의 4개 목록이 정확하다. 무효 판정은 위 4개뿐이다"는 **거짓**이다.

engine artifact 문자열 검사 결과:

| 환경변수 | lib | 판정 |
|---|---|---|
| `BB10_WPE_MAX_CONNECTIONS_PER_HOST` | 0 | 무효 |
| `BB10_WPE_MAX_CONNECTIONS_TOTAL` | 0 | 무효 |
| `BB10_WPE_MEMORY_RESOURCE_CACHE_MB` | 0 | 무효 |
| `BB10_WPE_NETWORK_TRACE` | 0 | 무효 |
| `BB10_WPE_IPC_TRACE` | 0 | **무효 (V2 누락)** |
| `BB10_WPE_CHILD_LOG_DIR` | 0 | **env는 무효** (아래) |

`BB10_WPE_CHILD_LOG_DIR`은 Codex가 "재감사 필요"로 남긴 항목이다. 확인 결과:
- **env var 자체는 consumer가 없다** (lib 0, backend 0, wrapper 0)
- 그러나 **앱이 `g_child_log_dir` 변수를 직접 쓴다** (`main.c:1308, 6137, 6558`에서
  `%s/wpe-child-0-9.stderr.log` 경로 조립)
- 즉 "앱이 자식 로그를 어디서 **읽을지**"는 작동하고, "자식에게 어디에 **쓰라고** 알리는"
  env는 죽어 있다. 자식이 실제로 어디에 쓰는지는 별도 확인 필요.

`mem-limit-mb`는 또 다른 유형이다 — **API consumer는 있으나 footprint가 0이라 기능상 no-op.**
"문자열 존재 = 작동"도 아니고 "문자열 부재 = 무효"도 아니다(backend 사례). **세 가지 유형을
구분해야 한다:**

1. consumer 없음 (위 6개)
2. consumer 있으나 입력이 죽음 (`mem-limit-mb`)
3. 엔진에 없지만 앱 backend가 소비 (`GPU_FENCE`, `RENDER_SCALE_PCT`, `MIN_FRAME_MS`) — **작동함**

---

## 6. Codex 리뷰에서 부정확하거나 과한 부분

전부 사소하며 결론을 바꾸지 않는다.

### 6.1 §7.4 `-mtune` 일반화 비판 — 절반만 맞다

Codex: *"trivial `t.c` object가 같았다는 사실을 모든 WebKit 코드 생성의 1비트 동일성으로
일반화하지 않는다."*

**프레이밍 비판은 타당하다.** V2가 md5 동일성을 근거로 내세운 것은 표본이 함수 하나였다.

그러나 **결론은 유지된다.** 결정적 근거는 md5가 아니라 cc1 인자다:
```
-mtune=cortex-a15  →  cc1의 "-tune-cpu": 0회,  "-target-cpu": generic
```
`-tune-cpu`가 cc1에 도달하지 않으면 LLVM 서브타겟에 tuning 정보가 전달되지 않고,
스케줄링 모델은 `-target-cpu generic` 그대로다. 이건 **표본과 무관하게 일반적**이다.
"plain `-mtune`은 이 드라이버 경로에서 코드 생성에 영향을 줄 수 없다"는 유지하되,
근거를 md5가 아니라 cc1 인자로 기술한다.

`-Xclang -tune-cpu` 경로의 효과가 미측정이라는 Codex 지적은 맞다.

### 6.2 §7.4 "PLT 2,114/66MB는 stale 숫자"

**분자는 맞고 분모가 틀렸다.** JUMP_SLOT 재배치는 strip으로 사라지지 않으므로 2,114는
packaged DSO에서도 동일하다. 다만 "66MB"라는 분모가 stale이고, Codex 제안대로 분모를
아예 빼는 게 낫다. 결론(Bsymbolic 레버 없음)은 유지.

### 6.3 §12 "정적 idiv call-site만으로 상한을 확정하지 않는다"

동적 hotness를 정적 개수로 확정할 수 없다는 것은 맞다. 다만 **64비트 나눗셈 41개는
ARMv7 SDIV/UDIV가 32비트 전용이라 실행 빈도와 무관하게 원천적으로 가속 대상이 아니다.**
이 부분은 상한이 정해진다. 32비트 73개에 대해서는 Codex 표현("프로파일 근거 없음/기대치
낮음")을 수용한다. 실무 결론(제외/후순위)은 양쪽 동일.

---

## 7. V2 항목 처분표

| V2 항목 | 처분 | 사유 |
|---|---|---|
| ICU 28MB prefault = 최대 신규 후보 | **삭제** | prefault 안 됨. 4/13 MISS |
| ICU prefault 제외 실험 | **삭제** | 이미 제외되어 있음 |
| ICU trim Tier 3 1순위 | **보류** | 패키지 크기·호환성 연구로 재분류. 시작속도 근거 없음 |
| `jsc-ram`↔`mem-limit` 적대 | **삭제** | footprint=0이라 mem-limit이 안 돎 |
| `mem-limit` 쌍 실험(A/B/C/D) | **삭제** | 현재 artifact에서 금지. D는 2변수 동시 변경이라 귀속 불가 |
| kill threshold 비활성 | **삭제** | nullopt → RAM 기반 fallback |
| 단계 0 (diagnostics OFF 기준선) | **수정** | Stage -1(경량 timing 경로) 선행 필요 |
| 단계 1 판정 규칙 | **삭제 유지** | V2에서 이미 폐기함 (compile time ≠ 실행 이득) |
| `jsc-ram` 512 vs 768 A/B | **유지 (조건부)** | 단독 변수. **free RAM governor 발동 기록 필수** — WebKit backstop 부재 |
| `jsc-ram` 1024 | **보류** | 768 안정성 확인 후 |
| RegExp JIT | **유지** | 단독 A/B. 기대치 미측정 |
| host-scoped preconnect | **유지** | 현재 `off`. Tier 2에서 host scope 추가 |
| content filter 단독 ON/OFF | **유지** | compiled-store 조건 고정 |
| painting threads 2 | **유지 (조건부)** | scroll jank 기준. load 지표 아님 |
| `max-connections-total=32` | **삭제** | 실제 256 → 32는 **축소**. 방향 반대 |
| `memory-resource-cache-mb=128` | **삭제** | consumer 없음 |
| `network-trace=on` | **삭제** | consumer 없음. waterfall 사용 |
| "무효 노브는 정확히 4개" | **수정** | 최소 6개 + 유형 3종 구분 |
| 무효 노브 엔진 연결 (Tier 3 2순위) | **수정** | 설정 없음 = 기존 6/256 보존해야. 안 그러면 회귀 |
| build truth / manifest readback | **승격** | Tier 3 3순위 → **선행 gate** |
| `--gc-sections` | **유지** | 37MB 기준으로 기대치 재산정 |
| SLP 재활성화 probe | **유지** | 별도 artifact, 수술식 패치 유지한 채 |
| `-mtune` 적용 | **삭제** | plain `-mtune`은 cc1 미도달. `-Xclang -tune-cpu`는 별도 미측정 probe |
| PGO / mimalloc / bmalloc / VFPv4 | **보류 유지** | V2와 동일 |
| idiv / Bsymbolic / relocation / LTO / cache-model=1 | **제외 유지** | 근거만 6.2/6.3대로 교정 |
| prefault/HTTP 중첩 | **제외 유지** | V2와 동일 |
| **b43 주석 vs 바이너리 모순 해소** | **신규 추가** | `mem-limit` 작업의 선행 조건 |
| **prefault 대상 축소 검토** | **신규 추가** | 39MB 중 37MB가 libWPEWebKit. 확대가 아니라 축소가 답일 수 있음 |

---

## 8. 방법론 교훈 — 이 3라운드에서 실제로 배운 것

기록으로 남길 가치가 있는 것은 개별 항목이 아니라 **오답의 패턴**이다.

| 라운드 | 내가 만든 "핵심 발견" | 실측 결과 |
|---|---|---|
| V1 | `+idiv` — "확실한 미사용 하드웨어" | 73/736,843, 전부 콜드 경로. ~0 |
| V1 | Bsymbolic/PLT — "확인 가치 큼" | visibility 이미 hidden. 레버 없음 |
| V2 | ICU 28MB prefault — "최대 신규 후보" | prefault 안 됨 (파일명 불일치) |
| V2 | `jsc-ram`↔`mem-limit` 적대 — "핵심 통찰" | mem-limit이 아예 안 돎 |

**공통 실패 모드: 코드가 의도를 선언하는 것을 보고 그것이 실행된다고 가정했다.**

- `setenv()`가 있다 → 누군가 읽는다고 가정 (읽는 사람 없었음)
- prefault 목록에 있다 → 열린다고 가정 (파일명 불일치로 조용히 실패)
- `set_memory_limit()` API를 호출한다 → 효과가 있다고 가정 (입력이 0)
- 매니페스트가 `mtune=cortex-a15`라고 쓴다 → 적용됐다고 가정 (printf였음)
- 주석이 "readings 70-140MB"라고 한다 → 현재도 그렇다고 가정 (미해결)

**이 코드베이스에서 유효한 유일한 증거는 바이너리와 실행 결과다.** 소스, 로그, 주석,
매니페스트는 전부 의도의 진술이며 다수가 실제와 어긋나 있다. 앞으로 어떤 제안이든
다음 순서를 거치지 않으면 제출하지 않는다:

1. 이 값을 **읽는 코드**가 존재하는가 (문자열 아님 — 실행 경로)
2. 그 코드의 **입력이 유효**한가 (`memoryFootprint()` 사례)
3. 그 경로가 **현재 artifact**에 있는가 (SHA 대조)
4. 기기의 **실제 설정**이 코드 기본값과 같은가

---

## 9. Codex 리뷰에서 수용하는 절차 규칙

전부 동의하며 재기술하지 않는다. 특히:

- **provenance SHA 대조** (§2.2) — volume 이름은 provenance가 아니다. 이번 검증에서
  artifact SHA `504fdd56...`가 Codex 것과 일치함을 확인했다.
- **Stage -1 선행** (§5) — 측정 경로 없이는 기준선도 없다.
- **완전 volume 격리** (§7.2), **artifact→BAR→device SHA chain** (§7.3)
- **`Build-WPE2444Bar.ps1` 인자 명시** (§7.3) — 기본값이 retention-v7이라 생략하면 이전 엔진 재패키징
- **실패 gate** (§9.4) — 검은 화면·타일 손상·입력 먹통·리셋은 이상값이 아니라 실패
- **금지 경계** (§10) — 특히 "계측 전에 ICU prefault 파일명을 `.66`으로 고치지 않는다"
- **Windows 명령 길이** (§7.6) — base64 인라인은 큰 스크립트에서 cmd 한계에 걸린다.
  `docker run -i ... bash -s < script.sh` 권장. (이번 검증의 스크립트는 통과했으나
  한계에 근접한 것이 있었다)

---

## 10. 다음 문서

Codex §11은 V3 작성을 요청했으나 **이 문서는 V3가 아니다.** 이유:

1. §3의 b43 모순이 미해결이다. `mem-limit` 관련 계획을 세울 근거가 없다.
2. Stage -1 측정 경로가 없어 어떤 실험도 결과를 읽을 수 없다.
3. V2에서 내가 만든 신규 항목 2개가 모두 틀렸다. 3라운드 연속으로 검증 없는 신규 제안이
   틀린 상태에서 V3를 쓰는 것은 4번째 오답을 만드는 일이다.

**V3는 Stage -1이 구현되고 첫 실측이 나온 뒤에 쓰는 것이 맞다.** 그전까지 실행 가능한
것은 §7 처분표의 "유지" 항목 중 무빌드 A/B(`jsc-ram` 512 vs 768, RegExp JIT, preconnect,
content filter 단독)뿐이고, 이들도 Stage -1 없이는 prefault/FCP를 못 읽으므로
**loadEvent와 체감·실패 gate로만 판정**해야 한다.

교차검증은 이 문서로 종료한다. 실행 착수는 사용자 승인 후.

---

## 부록 — 이번 검증 재현 명령

```bash
export WINDOWS_HOST=192.168.0.9
export BB10_KEY=/Users/zerowoo6/blackberry/dev/bb10_build_ed25519
```

### A.1 prefault 대상 존재 여부 (P0-1)

```bash
# 13개 경로를 runtime volume과 대조. MISS 4개 확인.
ssh -i "$BB10_KEY" "WOOSIK@$WINDOWS_HOST" \
  "docker run --rm --mount type=volume,src=bb10browser44-runtime-b45-release-r1,dst=/runtime,readonly \
   bb10browser-clang17-qnx:2444-r1 ls /runtime/lib/libicudata.so.66 /runtime/lib/libicudata.so.66.1"
# → .so.66 존재, .so.66.1 없음
```

### A.2 `memoryFootprint()` (P0-2)

```bash
# 심볼 주소 확인 후 디스어셈블. tail로 자르지 말 것 — 함수가 4바이트라 잘림.
arm-blackberry-qnx8eabi-readelf -Ws "$L" | grep _ZN3WTF15memoryFootprintEv
arm-blackberry-qnx8eabi-objdump -d --start-address=0x00d24490 --stop-address=0x00d2449a "$L"
```
`LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64` 필요.

### A.3 periodic 경로 추적 (P0-2)

```bash
grep -n -A14 'void MemoryPressureHandler::measurementTimerFired' \
  /src/Source/WTF/wtf/MemoryPressureHandler.cpp
grep -nE 'processMemoryUsage|memoryFootprint' \
  /src/Source/WTF/wtf/unix/MemoryPressureHandlerUnix.cpp
```

### A.4 기기 실제 설정

```bash
ssh -i "$BB10_KEY" "WOOSIK@$WINDOWS_HOST" \
  "C:\bb10dev\bb10ssh\putty\plink.exe -batch -i C:\bb10dev\bb10ssh\private.ppk \
   root@169.254.0.1 \"cd /accounts/1000/shared/misc/BB10Browser44 && \
   for f in *.txt; do echo \\\"\$f = \$(cat \$f)\\\"; done\""
```

### A.5 노브 consumer 3종 구분

```bash
grep -aFc "BB10_WPE_<NAME>" libWPEWebKit-2.0.so.1.3.5        # 엔진
grep -oE 'BB10_WPE_[A-Z_]+' tools/runtime/wpe-bb10-backend.c        # 앱 backend
grep -oE 'BB10_WPE_[A-Z_]+' tools/runtime/wpe-process-env-wrapper.c # wrapper
```
**엔진에 없다고 무효가 아니다** (backend 사례). **있다고 작동도 아니다** (입력이 0일 수 있음).
