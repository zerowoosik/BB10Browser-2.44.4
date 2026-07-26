# WPE 2.44.4 ARM JIT 실활성화 + 자식 프로세스 기동 실패 무해화 (B133)

작성일: 2026-07-25
대상: BB10Browser44 / BlackBerry Q20 (MSM8960 Krait, QNX 8, ARMv7 Thumb2 softfp)
엔진 계보: `bb10browser-2444-qnx-arm-jit-v1-r1` (부모: `qnx-flat-shm-cache-v1-r1`)
상태: **JIT 게이트 성공 / DFG 티어는 softfp ABI 불일치로 산술 오답 → 제품 기본 OFF 유지. 런처 패치는 정상.**

이 문서는 Codex 교차 검증용이다. 모든 주장에 검증 명령을 붙였다.

## 1. 요약

두 가지 엔진 변경을 하나의 실험 계보로 배포한다.

1. **ARM JIT 게이트 (BB10_WPE2444_QNX_ARM_JIT_GATE_V1)** — 지금까지 모든
   "release60-jit" 엔진은 cmake `ENABLE_JIT=ON`에도 불구하고 실제로는
   JIT 없는 LLInt 인터프리터 전용으로 출하됐다. upstream
   `PlatformEnable.h`의 32비트 게이트가 QNX+softfp를 강제 차단했기 때문.
   한 줄 게이트 패치로 baseline+DFG JIT가 처음으로 바이너리에 들어간다.
2. **런처 우아한 실패 (BB10_WPE2444_QNX_LAUNCH_FAILURE_V1)** — 멀티태스킹
   자원 압박에서 자식 프로세스(WebProcess 등) 기동이 실패하면 glib
   런처의 `g_error()`가 UI 프로세스 전체를 abort시켰다(기기 실측 4회,
   `CRASH_SIGNAL signal=005`). 3개 fatal 경로를 실패 보고로 강등해
   WebKit의 기존 크래시 복구 경로를 타게 했다.

## 2. 근거 사슬 (왜 이 변경인가)

### 2.1 런치 크래시 (실측)

- 기기 로그 4건: `CRASH_SIGNAL signal=005 code=0x00000000 addr=0x00000000`,
  전부 Release flavor, 최근 2건은 2026-07-25 11:29 런치 +4초.
  - 위치: `/accounts/1000/appdata/com.example.BB10Browser44.testRel_10Browser44d41af1d8/data/logs/debug.log`
- `si_code=0`(SI_USER) + `addr=0` = 하드웨어 trap이 아니라 `raise(SIGTRAP)`.
  ARM에서 GLib `_g_log_abort()`→`G_BREAKPOINT()`가 정확히 이 시그니처.
- slog 실측: 두 Release 인스턴스가 각각 시작 5.2초/4.9초 뒤 소멸
  (`navprocInf Proc: -@571048034` / `-@571080802`), 자식 프로세스 로그 없음.
- 엔진 소스 전수 grep 결과, UI 프로세스에서 런치 시점에 도달 가능한
  `g_error`는 자식 기동 실패 계열뿐:
  - `Source/WebKit/UIProcess/Launcher/glib/ProcessLauncherGLib.cpp:142`
    (`ProcessProviderLibWPE` 경로), `:253` (spawn 실패), `:261`
    ("Spawned process died immediately")
  - `ConnectionUnix.cpp`의 PID 소켓 g_error들은 `#if USE(GLIB) && OS(LINUX)`
    안이라 QNX에선 죽은 코드 (패치 불필요).
- 메시지가 안 남았던 이유(B132에서 별도 수정 완료): g_error는 stderr에만
  쓰고 abort하는데 Release는 stderr 미리다이렉트, Debug는 다음 런이
  truncate. B132부터 GLib writer가 fatal을 crash 로그로 미러링한다.

### 2.2 JIT 부재 (실측)

- 출하 엔진(nm, unstripped `libWPEWebKit-2.0.so.1.3.5`):
  `_ZN3JSC3JIT` 0개, `_ZN3JSC3DFG` 0개, Yarr JIT 0개,
  `llint_entry` 12개 → **asm LLInt 인터프리터 전용**.
- 반면 CMakeCache는 `ENABLE_JIT:BOOL=ON / ENABLE_DFG_JIT:BOOL=ON /
  ENABLE_C_LOOP:BOOL=OFF`, 매니페스트 `RELEASE60_JIT_BUILD_MANIFEST.txt`는
  `jit=baseline+dfg` 선언 — 선언과 바이너리 불일치.
- 원인: upstream `Source/WTF/wtf/PlatformEnable.h` 611-622행.
  32비트(JSVALUE32_64)에서 JIT 허용 조합이
  `CPU(ARM_THUMB2) && CPU(ARM_HARDFP) && OS(LINUX)`뿐이고, 그 외는
  `#undef ENABLE_JIT / #define ENABLE_JIT 0`으로 cmake 값을 폐기.
  BB10은 QNX + softfp라 무조건 차단.
- 과거 빌드 검증이 통과한 이유: bootstrap.sh의 "binary check"가
  `grep -aEq 'ARMv7Assembler|ExecutableAllocator|JITCode'` — LLInt 전용
  빌드에도 존재하는 문자열(JITCode 컨테이너 클래스 등)이라 무의미했다.
  이번 계보부터 nm 심볼 카운트 검증으로 교체.
- 결과: 제품 JS는 전부 인터프리터 실행이었고, naver DOMContent 40-46초의
  1순위 원인 후보. (부수: 과거 "RegExp JIT ON이 더 느림" A/B는 JIT 없는
  빌드에서 env만 바꾼 no-op이므로 무효.)
- softfp 리스크 평가: JSC 소스 전체에 `ARM_HARDFP` 참조 0건(코드가 호출
  규약으로 분기하지 않음), LLInt asm의 C 호출은 이미 softfp로 동작 중,
  32비트 JIT→C double 전달은 `moveDoubleToInts` 계열(GPR 페어) 사용.
  최종 판정은 기기 math 스모크로 한다.

## 3. 변경 목록 (정확한 파일/마커)

### 3.1 엔진 저장소 `BB10Browser_2444` (커밋 `92b5205`)

| 파일 | 변경 | 마커 |
|---|---|---|
| `tools/wpe/patch-wpe2444-qnx-arm-jit-gate-v1.sh` | 신규. `PlatformEnable.h` 32비트 JIT 게이트에 `|| OS(QNX)` 추가. 전제조건(cacheFlush/offlineasm 패치 존재) 검사 포함 | `BB10_WPE2444_QNX_ARM_JIT_GATE_V1` |
| `tools/wpe/patch-wpe2444-qnx-launch-failure-v1.sh` | 신규. `ProcessLauncherGLib.cpp` 3개 `g_error` → `g_warning` + `didFinishLaunchingProcess(0, Identifier{})` + `closeWithRetry(server)` + return. `RELEASE_ASSERT(m_processID)`도 동일 강등. WebProcessProxy/NetworkProcessProxy의 invalid-identifier 복구 가드 존재를 사전 검증 | `BB10_WPE2444_QNX_LAUNCH_FAILURE_V1` |
| `tools/wpe/build-wpe2444-bootstrap.sh` | 두 패치의 env 게이트 적용 블록(`BB10_WPE2444_QNX_ARM_JIT_GATE_V1`, `BB10_WPE2444_QNX_LAUNCH_FAILURE_V1`) + nm 심볼 검증/매니페스트 생성 블록. JIT 게이트는 `RELEASE60_JIT=1` 필수(exit 25) | 매니페스트 2종 (아래) |
| `tools/windows/Run-WPE2444InputGateV20.ps1` | `-ArmJitV1` 스위치: 부모 `qnx-flat-shm-cache-v1-r1`에서 5개 볼륨 클론, flat-shm env 세트 + 신규 플래그 2개, 검증 프로그램(부모 대비 dynsym ABI/NEEDED 동일 + 후보 JIT 심볼 >100/DFG >500 + 부모 JIT 심볼 =0 + fatal 문자열 부재) | — |

생성 매니페스트 (artifacts 볼륨 → BAR `native/lib/build-provenance/`):

- `QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt` — `jit_tiers=llint+baseline+dfg`,
  `measured_jsc_jit_symbols=<nm 실측>`, `measured_jsc_dfg_symbols=<실측>`,
  `measured_llint_entry_symbols=<실측>` (하드코딩 선언이 아니라 측정값)
- `QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt` —
  `fatal_g_error_paths=3-converted-to-failed-launch`
- 해시 파일: `qnx-arm-jit-gate-v1-sha256.txt`(2행),
  `qnx-launch-failure-v1-sha256.txt`(2행)

bootstrap 검증이 강제하는 것: `Spawned process died immediately. This
should not happen.` 문자열이 바이너리에 **없어야** 하고(구 fatal 경로 제거
증명), 새 경고 문자열이 **있어야** 한다.

### 3.2 앱 저장소 `BB10Browser44` (커밋 `cd1d84f`)

- `Build-WPE2444Bar.ps1` / `Audit-WPE2444Bar.ps1`:
  `-RequireQnxArmJitGateV1`, `-RequireQnxLaunchFailureV1` 스위치(기본
  false), 매니페스트 게이트 검증(측정 심볼 행은 `=[1-9][0-9]*` 정규식),
  역가드(스위치 없이 증거 존재 시 throw), PACKAGE_INPUTS/provenance 항목.
- `main.c` `APP_VERSION` = `b133-arm-jit-v1-r1`, `bar-descriptor.xml`
  buildId 133.
- 앱 로직 변경 없음 — `jsc-jit` 노브(off/baseline/dfg)와
  `JSC_usePollingTraps=true`는 이전부터 준비돼 있었고, JIT 엔진이 들어오는
  순간 재설치 없는 킬스위치가 된다.

## 4. 빌드 방법 (재현 가능)

Windows 노드 `C:\bb10dev\BB10Browser_2444` (HEAD `92b5205`):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass `
  -File C:\bb10dev\BB10Browser_2444\tools\windows\Run-WPE2444InputGateV20.ps1 `
  -ArmJitV1 -Slug qnx-arm-jit-v1-r1 -Jobs 8
```

- 생성 볼륨: `bb10browser-2444-{source,deps,build,ccache,artifacts}-qnx-arm-jit-v1-r1`
- env: `RELEASE60_JIT=1, PATCH_BASE=0, GPU_BACKPRESSURE=1, GC_SECTIONS=1,
  TUNE_CPU=cortex-a15, WEBASSEMBLY=1, QNX_ARM_JIT_GATE_V1=1,
  QNX_LAUNCH_FAILURE_V1=1`
- 기대 로그 라인: `WPE2444_QNX_ARM_JIT_GATE_V1_PATCH_OK`,
  `WPE2444_QNX_LAUNCH_FAILURE_V1_PATCH_OK`,
  `WPE2444_QNX_ARM_JIT_GATE_V1_BINARY_OK jit_symbols=... dfg_symbols=...`,
  `WPE2444_QNX_LAUNCH_FAILURE_V1_BINARY_OK`,
  `WPE2444_QNX_ARM_JIT_V1_ARTIFACT_ABI_NEEDED_OK ...`
- 실측 결과 (2026-07-25):
  `WPE2444_QNX_ARM_JIT_GATE_V1_BINARY_OK jit_symbols=321 dfg_symbols=1966 llint_symbols=12`
  (부모 flat-shm 엔진은 jit=0/dfg=0 → 이 계보에서 처음으로 JIT가 실제로 들어감),
  `WPE2444_QNX_LAUNCH_FAILURE_V1_BINARY_OK`, `WPE2444_QNX_ARM_JIT_V1_COMPLETE=1`.
  unstripped 엔진 SHA-256 `d3e4422a0839a425dbb1dd3211cb9c08f8e1df363d2b97bb948247f53702dad1`.
  부모 대비 dynsym ABI/NEEDED 동일(cmp 통과).
- 첫 시도는 DFG 소스 2곳(`DFGStaticExecutionCountEstimationPhase.cpp:55` pow,
  `DFGOperations.cpp:3534` fmod)의 QNX 수학 오버로드 모호성으로 실패 → 같은 패치
  스크립트에 `BB10_WPE2444_QNX_DFG_POW_DOUBLE` / `BB10_WPE2444_QNX_DFG_FMOD_INTS_DOUBLE`
  추가 후 `-Resume`으로 증분 재개(커밋 `5487160`). DFG 소스가 이 포트에서 처음
  컴파일되므로 기존 QNX 수학 패치 세트가 닿지 않았던 것.

## 5. BAR 조립·설치 (B133)

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Build-WPE2444Bar.ps1 `
  -ArtifactVolume bb10browser-2444-artifacts-qnx-arm-jit-v1-r1 `
  -DepsVolume bb10browser-2444-deps-qnx-arm-jit-v1-r1 `
  -RuntimeVolume bb10browser44-runtime-b133-arm-jit-v1-<flavor소문자> `
  -ContainerName bb10browser44-b133-arm-jit-v1-<flavor소문자>-assemble `
  -OutputBar BB10Browser44-WPE2444-B133-ArmJitV1-<Flavor>-Rooted.bar `
  -BuildId 133 -BuildFlavor <Flavor> `
  -RequireQnxArmJitGateV1 -RequireQnxLaunchFailureV1
```

설치는 `tools\windows\Install-Rooted.ps1 -BarRel <bar>`.

실측 (2026-07-25):

| flavor | BAR SHA-256 | engine SHA-256 | 설치 |
|---|---|---|---|
| Debug | `8BE09867616F4AB2C700D64C19E8D8CBED9F5EA66E17D6E4807D3CB95D42A207` | `8D8E587A0469C4D57AADFBAD5D9910CFA2F1E8EA8DACB4CF8C9D457840A1E670` | 설치됨 (1.0.0.133) |
| Release | `6C2203365BF689A7E0857852CCCDEB4A03A2EB43B7BE296E1966CF6710F3119D` | 동일 | **의도적으로 미설치** (§6.4) |

조립 과정에서 `assemble-runtime.sh`의 계보 체인(부모 매니페스트의 엔진 해시가
활성 엔진과 달라지는 것을 허용하는 예외)과 provenance 복사 목록에 두 신규
매니페스트를 추가해야 했다 (커밋 `ba41fd8`, `1fd8424`).

## 6. 검증 (기기) — 실측

측정 도구: `Run-WPE2444SiteTest.ps1 -JscJit <tier>`. JS 정확도/속도는
`jstest.html`(더블 항등식 + 정수 해시 + 문자열 처리, 결과를 `document.title`에
기록 → 앱의 DOM 프로브가 회수). 파일은 Windows 로컬 HTTP(127.0.0.1:8124)를
PLINK 역터널(`-R 8124:127.0.0.1:8124`)로 기기에 노출해 제공했다.
(`file://`는 앱이 커밋은 하지만 DOM 프로브가 값을 못 읽었고, USB IP 직결은
기기→PC 방향 연결이 막혀 실패. 역터널이 유일하게 동작한 경로.)

### 6.1 JS 정확도·속도 (동일 페이지, 동일 기기, B133 Debug)

| jsc-jit | 판정 | double 루프 | 정수 루프 | 문자열 | 정수 결과값 |
|---|---|---:|---:|---:|---|
| off (LLInt) | **JSTEST-PASS** | 1598ms | 2675ms | 392ms | 401123110 |
| baseline | **JSTEST-PASS** | 1624ms | 2827ms | 396ms | 401123110 |
| dfg | **JSTEST-FAIL** | 454ms | 3010ms | 311ms | **1965615857** |

판정:

- **DFG는 확실히 동작한다** — double 루프가 1598ms→454ms (3.5배).
  JIT 코드가 실제로 실행되지 않으면 나올 수 없는 수치다.
- **그러나 결과가 틀린다.** 실패 항목은 `double-identities`
  (`sqrt(x²) - x + sin²+cos² == 1`의 20만 회 누적이 정답 200000에서 벗어남)이고,
  정수 루프의 최종값도 401123110 → 1965615857로 달라졌다. 정수 루프 역시
  `% 1000000007`이 double 도메인이라 C 런타임 `fmod` 호출을 탄다.
- **원인 (소스로 확정)**: `Source/JavaScriptCore/jit/CCallHelpers.h`의
  `#if CPU(ARM_THUMB2)` 분기가 주석까지 달아 명시한다 —
  *"ARM (hardfp, which we require) passes FP arguments in FP registers."*
  즉 ARMv7 JIT는 double 인자를 d0/d1…에 싣고, 반환값도
  `FPRInfo::returnValueFPR = ARMRegisters::d0`에서 읽는다.
  우리 툴체인·런타임은 **softfp**라 C 함수는 double을 r0/r1 GPR 페어로 주고받는다.
  → JIT↔C 경계에서 double이 통째로 어긋난다.
- baseline이 통과하는 이유: baseline 티어는 값을 EncodedJSValue(GPR 페어)로
  박싱해 넘기므로 raw double ABI에 노출되지 않는다. DFG만 double 특화 경로에서
  raw `double`을 FPR로 넘긴다.
- baseline의 속도 이득은 이 마이크로벤치에서 **측정 오차 범위**(1598→1624,
  2675→2827). 이 벤치가 C 런타임 호출(Math.*, fmod)에 지배되기 때문으로 보이며,
  baseline의 실제 이득 여부는 별도 벤치가 필요하다. 현재 근거로는
  "baseline JIT = 유의미한 속도 향상"이라고 말할 수 없다.

### 6.2 naver 로드 (참고용, 각 1회)

| 조건 | load-finished |
|---|---:|
| B133 + jsc-jit=off | 22.9초 |
| B133 + jsc-jit=dfg | 21.0초 |

사이트 변동폭 안이고, DFG는 어차피 오답이므로 **성능 결론으로 쓸 수 없다.**
(문서 §9.6의 5회 median 기준도 충족하지 못한다.)

### 6.3 런처 패치 / 안정성

- 모든 시험에서 `app_process_alive / web_process_alive / network_process_alive`
  전부 true, `fatal_marker=false`, `CRASH_SIGNAL` 0건, `GLIB_FATAL` 0건.
- 새 엔진에서 LLInt 경로 회귀 없음(off 판정 PASS, naver 정상 로드).
- 런처 우아한 실패 경로는 이번 시험 동안 **발동 조건이 오지 않아** 실지 검증은
  미완이다(바이너리 수준 증명만 확보: fatal 문자열 제거 + 경고 문자열 존재).
  멀티태스킹 압박 재현 시 `GLIB_WARNING ... Spawned child process died
  immediately after launch`가 남고 앱은 살아있어야 한다.

### 6.4 기기 최종 상태 (의도적)

| 앱 | 설치 빌드 | 엔진 | 위험 |
|---|---|---|---|
| Debug | B133 (1.0.0.133) | JIT 포함 | `jsc-jit=off`로 무력화 |
| Release | B132 (1.0.0.132) | LLInt 전용 | 없음 |

**B133 Release는 조립만 하고 설치하지 않았다.** DFG가 조용히 틀린 산술을
내놓는 엔진을 상용 앱으로 올릴 수 없기 때문이다. 기기 `settings.conf`는
`jsc-jit=off`로 복원했고(시험 전 백업본에서 이 키만 교체), 나머지 값은
시험 전과 동일하다.

## 7. 사용법 / 롤백

- **티어 전환(재설치 불필요)**: 기기
  `/accounts/1000/shared/misc/BB10Browser44/settings.conf`의
  `jsc-jit=off|baseline|dfg`.
  **경고: 키가 없으면 앱 컴파일 기본값이 `dfg`다**(main.c의 `jit_dfg = true`).
  B133 엔진에서 dfg는 산술 오답을 내므로, 이 엔진을 쓰는 동안
  `jsc-jit` 키를 절대 지우지 말 것. softfp 포팅 전에 B133 계열을 더
  배포한다면 앱 기본값을 `off`로 바꾸는 편이 안전하다(§8). `jsc-concurrent-jit=on|off`,
  `jsc-regexp-jit`(이제 진짜 의미 있음 — 재평가 필요), `jsc-ram=64..1024`.
- **엔진 롤백**: B132 BAR 재설치(flat-shm 엔진, LLInt-only). BAR 조립
  차원 롤백은 `-ArtifactVolume/-DepsVolume`을 flat-shm 계보로 되돌리고
  두 -Require 스위치를 빼면 된다(역가드가 실수 방지).
- **주의**: `webassembly` 노브는 계속 off 유지(별도 검증 전).

## 7-A. 후속: softfp 포팅 완료 결과 (B134, 같은 날)

`BB10_WPE2444_QNX_SOFTFP_JIT_ABI_V1` 패치로 §8이 예고한 포팅을 실제로 수행했고,
엔진 계보 `qnx-softfp-jit-v1-r1`, BuildId 134로 배포했다.
엔진 SHA-256 `5a17467254a7097f1acba3eb2728fea53ac4908e1887f0a841b9aded93d77b9a`,
Debug BAR `EA089AF61217A97D5F9FA6DE3593A5AA426A2E72C8B0AA8CDB0773DAD5C84092`.

**정확도: 해결됨.** dfg에서 `JSTEST-PASS`, intval=401123110 (LLInt와 동일).

**핫루프 성능 (3회 median, 모두 B134):**

| 티어 | double | 정수 | 문자열 |
|---|---:|---:|---:|
| off | 978ms | 3672ms | 571ms |
| dfg | 305ms (3.2x) | 476ms (7.7x) | 745ms (0.77x) |

설치 직후 1회차는 워밍업 이상치(dbl 2247ms)이므로 반드시 버릴 것.

**실제 페이지 로드: 일관되게 악화.** naver commit→load-finished를 **순서 교대**로 재측정
(첫 단발 측정 off 37.5 vs dfg 64.0은 dfg가 설치 직후 콜드 캐시라 무효):

| 라운드 | off | dfg |
|---|---:|---:|
| 웜업 | 41.8s | 54.3s |
| 측정1 | 47.1s | 58.2s |
| 측정2 | 37.3s | (미완) |

모든 쌍에서 dfg가 12~16초(30~40%) 느리다. 페이지 로드 JS는 대부분 한 번만 실행되는 콜드 코드라
DFG 컴파일 비용만 물고 이득이 없는 것으로 보인다. 듀얼코어에서 concurrent JIT가
메인 스레드 CPU를 잠식하는 영향도 의심된다.

**왜 페이지 로드에서는 느려지는가 (메커니즘 정리):**

1. **번역 비용 자체** — 페이지 로드 JS는 대부분 1회 실행 코드라 DFG 컴파일
   비용을 회수할 재실행이 없다. 벤치마크의 첫 실행이 2247ms(인터프리터
   1598ms보다 느림)였다가 2회차에 305ms로 떨어진 것이 이 구조의 축소판 —
   페이지 로드는 본질적으로 "전부 첫 실행"이다.
2. **듀얼코어 자리 다툼** — `jsc-concurrent-jit=on`의 컴파일 스레드가
   메인 스레드 + nicosia 페인팅 스레드 2개 + NetworkProcess와 코어 2개를
   나눠 쓴다. 다코어에서 공짜인 동시 컴파일이 여기서는 레이아웃/페인트의
   CPU를 뺏는다.
3. **프로파일링(감시) 오버헤드** — 티어업 판단용 실행 카운터·값 프로파일
   기록이 아직 번역되지 않은 코드 전체에 붙는다.
4. **메모리/GC 압박** — JIT 코드·프로파일 메타데이터·컴파일 IR 할당이
   GC 빈도를 올린다. 할당 많은 문자열 벤치가 571→745ms로 악화된 것과 정합.

**결론: 제품 기본은 `jsc-jit=off` 유지.** 정확도는 이제 보장되므로 JS 연산이 무거운
웹앱에서는 `dfg`를 켤 수 있다. 또한 이 실험은 "naver 40초의 원인이 JS 실행 속도"라는
가설을 **반증**한다 — 병목은 다른 곳에 있다.

## 7-B. 후속: naver 로드 시간 배분 실측 (같은 날)

JS 실행이 배제된 뒤 "그럼 40초는 어디로 가나"를 앱 내장 `GATE6_WATERFALL`
프로브(진단 ON이면 load+10초 자동 실행)로 측정했다. B134 Debug, `jsc-jit=off`.

| 측정 | 요청수 | span | gap(네트워크 무활동) | netBusy | DOMContent | load |
|---|---:|---:|---:|---:|---:|---:|
| ab-off-m1 | 43 | 57.1s | **39.7s (70%)** | 17.4s | 43.5s | 47.4s |
| ab-off-m2 | 35 | 47.0s | **32.4s (69%)** | 14.5s | 33.8s | 37.6s |

- **시간의 약 70%는 네트워크가 아무것도 안 하는 CPU 구간.** 요청 35~43개로
  대역폭 병목도 아님. 초기 자원은 ~8초에 수신 완료, 이후 30초+ 요청 0건.
- 그 구간 동안 freemem이 1086→1045MB로 꾸준히 감소(지속 할당 = WebProcess가
  계속 일하는 중), LOAD_PROGRESS는 90%에서 13초 정지.
- **재프레이밍: 화면은 20초에 준비된다** — `GATE0_LOADING_COVER_RETIRE_ARM
  reason=document-visual-ready`가 19.9초. 37초 중 뒤 17초는 load 이벤트
  꼬리(백그라운드 완료)다. 체감 개선 목표는 "37초→"가 아니라 "20초→".
- 남은 용의자: JS 파싱/바이트코드 생성, 스타일·레이아웃, 이미지 디코드.
  (JS *실행*은 §7-A로 배제됨.)
- 계측 함정: `transferKB`는 cross-origin 리소스에서 과소집계(Timing-Allow-Origin
  부재 시 0), WPE에 paint timing 미구현이라 FCP는 -1 — `document-visual-ready`
  로그로 대체.

## 7-C. 후속: 샘플링 프로파일러 엔진 (B135, 2026-07-26)

위 CPU 구간의 내역을 가르기 위해 `-DENABLE_SAMPLING_PROFILER=ON` 엔진을
빌드했다. 계보 `sampling-profiler-v1-r1`(부모 `qnx-softfp-jit-v1-r1`), B135
Debug 설치됨(1.0.0.135). Release는 계속 B132.

- 포팅 불필요: `HAVE_MACHINE_CONTEXT`가 QNX+ARM에 이미 정의됨
  (PlatformHave.h:232). cmake가 명시적으로 OFF였을 뿐. 전체 재빌드(1692
  타깃, 약 1.5시간 — 이 정의가 WebCore까지 전파).
- **크기 실측: unstripped 67,022,920 → 67,080,052 = +57,132 bytes(56KB,
  0.085%).** 프로파일러 심볼 78개. 기존 수정(JIT/softfp/런처) 전부 유지.
- 진단 전용 계보 — 제품 BAR에는 넣지 않는다.
- **미완(다음 작업 시작점)**: ①앱에 `JSC_useSamplingProfiler`를 켜는 노브가
  없음(main.c/wrapper에 0건) — `sampling-profiler` 노브 추가 필요(앱-only).
  ②JSC 프로파일러는 **VM 정상 소멸 시에만 덤프**하는데 site-test 하네스는
  SIGTERM으로 종료시킴 — `jsc-compile-report`가 출력 0건이었던 것과 같은
  함정. 주기 덤프 또는 종료 훅을 함께 구현해야 결과가 남는다.
- 빌드 스크립트 함정 추가: 러너 verify에서 `arm-blackberry-qnx8eabi-nm` 사용
  시 `LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64`
  누락 → libbfd 로드 실패로 무언 종료(커밋 `bbdee09`에서 수정).

**→ 후속 조사(2026-07-26)는 별도 문서로 이어진다:**
`WPE2444_LOAD_BOTTLENECK_DEAD_ENDS_B135_B138_20260726.md` —
프로파일러 채집 실패(대조실험), mimalloc LD_PRELOAD 3중 차단(TLS),
커버 조기 해제 무의미 판정, B136~B138 빌드 이력과 남은 엔진급 경로.

## 8. 남은 것

**다음 작업 = JSC ARMv7 JIT를 softfp 호출 규약으로 포팅.** 범위는 좁고 명확하다:

1. `jit/CCallHelpers.h`의 `#if CPU(ARM_THUMB2)` FPRReg 인자 분기 —
   softfp에서는 double 인자를 FPR이 아니라 **GPR 페어**로 실어야 한다.
   이미 있는 `crossSources/crossDestinations` 기계(FPR→GPR 교차 이동)가
   정확히 이 용도이고, `pushRegArg(FPRReg, GPRReg)` 오버로드도 존재한다
   (현재 `static_assert(!numCrossSources)`로 막혀 있음). 즉 **상부 구조는
   이미 있고 ARM 분기만 하드코딩으로 hardfp를 가정**하고 있다.
2. 반환값: C 함수에서 돌아온 double을 `FPRInfo::returnValueFPR`(d0)에서
   읽는 지점들을 softfp에서는 r0/r1 → `moveIntsToDouble(r0, r1, dst)`로
   바꿔야 한다. 확인된 소비 지점은 `dfg/DFGSpeculativeJIT.h:1102`(moveDouble),
   `:2330-2331`(FPRResult) 3곳 + FTL(우리는 OFF).
   `MacroAssemblerARMv7`에 `moveIntsToDouble`/`moveDoubleToInts`가 이미 있다.
3. 대안(권장 안 함): 엔진 전체를 hardfp로 빌드 — BB10 시스템 라이브러리와
   기존 deps가 전부 softfp라 ABI가 갈라진다. 사실상 불가.

그 다음 순서: baseline 단독 이득 정량화(제대로 된 벤치) → RegExp JIT 재-A/B
(LLInt 시절 판정 무효) → `jsc-ram=768` 재튜닝 → mimalloc/PGO.

기타: `ENABLE_SAMPLING_PROFILER=OFF` 유지 중(다음 실험에서 ON 후보).

## 9. Codex 검증 포인트

1. 엔진 심볼:
   `docker run --rm -v bb10browser-2444-artifacts-qnx-arm-jit-v1-r1:/a:ro
   bb10browser-clang17-qnx:2444-r1 bash -lc "llvm-nm-17 --defined-only
   /a/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5 | grep -c _ZN3JSC3DFG"`
   → 0이 아니어야 함 (부모 flat-shm 아티팩트에서는 0).
2. fatal 문자열 부재:
   같은 방식으로 `grep -aF 'Spawned process died immediately. This should
   not happen.'` → 없음. 새 문자열 `Spawned child process died immediately
   after launch` → 있음.
3. 게이트 소스: 소스 볼륨 `Source/WTF/wtf/PlatformEnable.h`에
   `BB10_WPE2444_QNX_ARM_JIT_GATE_V1` 마커와
   `(CPU(ARM_HARDFP) && OS(LINUX)) || OS(QNX)` 조건.
4. 런처 소스: `ProcessLauncherGLib.cpp`에 마커 3회, `g_error(` 잔존 0회
   (해당 함수 내).
5. BAR provenance: `PACKAGE_INPUTS.txt`에
   `require_qnx_arm_jit_gate_v1=1`, `qnx_arm_jit_gate_v1_source_engine_sha256=<채워짐>`.
6. 기기 설치본: `/apps/<pkg>/native/lib/build-provenance/QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt`의
   measured_* 행이 1 이상.
