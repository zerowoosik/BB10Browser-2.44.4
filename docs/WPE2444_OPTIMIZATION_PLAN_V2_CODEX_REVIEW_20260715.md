# WPE 2.44.4 최적화 계획 V2 재검증 결과 및 V3 교정 지침

검증일: 2026-07-15  
검토 대상: `/Users/zerowoo6/blackberry/dev/BB10Browser44/docs/WPE2444_OPTIMIZATION_PLAN_V2_20260715.md`  
앱 기준: 검증 당시 `BB10Browser44` HEAD `73a9c82`, `main.c` 11,501줄  
엔진 기준: `bb10browser-2444-artifacts-retention-v7-r1`  
문서 목적: Claude가 V2를 다시 검토하고, 잘못된 전제를 제거한 V3 실행 계획을 작성하기 위한 독립 handoff  
이번 검증에서 수행한 변경: **없음** — 소스 수정, 빌드, BAR 패키징, 설치, 기기 설정 변경을 하지 않았다.

---

## 1. 최종 판정

V2는 V1보다 크게 개선됐고, 현재 HEAD를 기준선으로 다시 잡은 점, 무효 노브를 구분하려 한 점,
격리 Docker volume과 no-bind 원칙을 명시한 점은 유지할 가치가 있다.

그러나 **그대로 실행해서는 안 된다.** V2의 최상위 우선순위를 무효화하는 P0 오류가 네 가지 있다.

1. ICU 28MB가 매 실행 prefault된다는 전제가 실제 runtime 파일명과 맞지 않는다.
2. 현재 retention-v7에서 `mem-limit-mb`가 사용하는 periodic footprint 값은 항상 0이다.
3. 진단을 끈 단계 0에서는 문서가 요구하는 FCP/loadEvent/prefault를 측정할 수 없다.
4. Soup의 실제 현재값은 앱 로그의 6/17이 아니라 엔진에 하드코딩된 6/256이다.

따라서 V2는 분석 참고자료로만 보존하고, 아래 교정을 반영한 V3를 만든 뒤 실행해야 한다.

---

## 2. 검증 범위와 기준

### 2.1 Mac에서 확인한 파일

- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/tools/runtime/assemble-runtime.sh`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/tools/windows/Build-WPE2444Bar.ps1`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/tools/windows/Audit-WPE2444Bar.ps1`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/deps/build-http2-stack.sh`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/build-wpe2444-bootstrap.sh`
- `/Users/zerowoo6/blackberry/dev/AGENTS.md`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/AGENTS.md`

### 2.2 Windows에서 read-only로 확인한 기준

- source volume: `bb10browser-2444-source-retention-v7-r1`
- build volume: `bb10browser-2444-build-retention-v7-r1`
- artifact volume: `bb10browser-2444-artifacts-retention-v7-r1`
- deps volume: `bb10browser-2444-deps-retention-v7-r1`
- release runtime volume: `bb10browser44-runtime-b45-release-r1`
- image: `bb10browser-clang17-qnx:2444-r1`

검증 snapshot SHA256:

| 대상 | SHA256 |
|---|---|
| unstripped artifact `/artifacts/bootstrap/libWPEWebKit-2.0.so.1.3.5` | `504fdd56c6568a247abdb3b052e150f2062dc71c45883cef4f366c40037b50e3` |
| stripped release runtime `/runtime/lib/libWPEWebKit-2.0.so.1` | `240a423bb228e8f8927a7e456af277bf89fb0b3d00efdc7291d0607eebf6a7ae` |
| runtime `/runtime/lib/libicudata.so.66` | `148ded8c484e0debe2b826104217360068cf9f399a0b8855930d547a83abb618` |
| source `SoupNetworkSession.cpp` | `737d2e91707ac7549a389c0e495e19bfd28d0e1e066b877c603cf10c29e48c9b` |
| source `MemoryFootprintGeneric.cpp` | `64180d6cebda727b16372b5dca02bca56d635f446d472e6288587ae2d34770b8` |
| source `MemoryPressureHandler.cpp` | `ce733ba866c8c9e1470b2d9f6e305d1feb9db9647e9d573023be5360e2945e6e` |
| build `/build/bootstrap/CMakeCache.txt` | `b21d364fac2396dfc963af79e4bd38f849faa53e1bb517c4e011f5eff0592cd8` |
| build `/build/bootstrap/build.ninja` | `c55b0f80ae2a8d7334bc0a3673decd92823d1d25dfce8552e36b6d70f5a4b3a6` |

volume 이름만으로 provenance를 판단하지 말고 위 SHA와 함께 대조한다. named volume은 이후 작업으로 내용이
바뀔 가능성이 있기 때문이다.

검증 당시 Tailscale 주소 `100.120.185.56`은 timeout이었고 LAN 주소 `192.168.0.9`는 동작했다.
이 사실은 영구 주소 변경을 뜻하지 않는다. 이후 명령은 `$WINDOWS_HOST`로 변수화하고 실제 사용 주소를
결과 기록에 남겨야 한다.

### 2.3 판정 원칙

- 앱이 환경변수를 설정하거나 로그를 출력하는 것과 엔진이 실제로 소비하는 것을 구분한다.
- 소스 문자열 존재만으로 기능 동작을 인정하지 않는다.
- CMake 설정, 실제 compiler/link command, object disassembly, packaged DSO, 기기 설치 파일을 연결해 본다.
- 속도 향상 추정치는 쓰지 않고 실측 전에는 가설로 남긴다.
- 실패·검은 화면·타일 손상·입력 먹통은 이상값이 아니라 해당 프로필의 결과로 기록한다.

---

## 3. P0 오류 1 — ICU 28MB prefault 전제가 틀림

### 3.1 V2의 주장

V2 §3.1은 `libicudata.so.66.1` 28MB가 매 실행 순차적으로 읽히며 prefault 922ms의 상당 부분일
수 있다고 판단했다. 그 결과 ICU prefault 제외를 저비용 우선 실험, ICU trim을 Tier 3 최우선으로 뒀다.

### 3.2 실제 확인 결과

앱의 prefault 목록은 다음 파일명을 연다.

```text
lib/libicudata.so.66.1
lib/libicui18n.so.66.1
lib/libicuuc.so.66.1
lib/libcairo.so.2
```

근거: `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:1994-2011`

하지만 runtime assembler는 라이브러리를 ELF SONAME으로 복사한다.

```text
libicudata.so.66      28,040,400 bytes
libicui18n.so.66       2,797,632 bytes
libicuuc.so.66         1,629,368 bytes
libcairo.so.11602        533,780 bytes
```

근거:

- `/Users/zerowoo6/blackberry/dev/BB10Browser44/tools/runtime/assemble-runtime.sh:30-43`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/tools/runtime/assemble-runtime.sh:56-63`
- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/deps/build-http2-stack.sh:129-143`

`browser_prefault_runtime()`은 `open()`이 실패하면 로그 없이 다음 파일로 넘어간다.

근거: `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:2037-2057`

따라서 현재 runtime에서 ICU 28MB는 prefault되지 않는다. runtime에 실제 존재하는 prefault 대상의
파일 크기 합계는 대략 39MB이며 기존 aggregate 관측과 부합한다. 존재만으로 모든 파일의 `open/read`
성공을 자동 증명하지 않으므로 Stage -1에서 파일별 결과를 다시 기록해야 한다.

### 3.3 영향

다음 V2 항목은 삭제하거나 우선순위를 낮춰야 한다.

- “ICU 28MB가 prefault 922ms의 상당 부분”
- “ICU만 prefault 목록에서 빼는 가장 싼 실험”
- “ICU data trim을 Tier 3 1순위”
- 결론의 “ICU data 28MB 최대 신규 후보”

`.66.1`을 `.66`으로 단순 수정해서는 안 된다. 그렇게 하면 지금까지 하지 않던 28MB eager read를
새로 추가해 시작이 느려질 수 있다.

### 3.4 먼저 필요한 교정

앱-only로 다음을 구현한다.

- prefault 파일별 실제 경로
- `open()` 성공/실패와 errno
- 파일별 읽은 바이트와 elapsed ms
- 개별 라이브러리 prefault enable/disable 노브
- 총 prefault 시간과 navigation 시작 시각
- staging/BAR 내부에 모든 prefault 대상 경로가 존재하는지 검사

현재 `Audit-WPE2444Bar.ps1`은 ELF `DT_NEEDED` closure만 검사하므로 하드코딩 prefault 경로 오류를
잡지 못한다.

### 3.5 ICU trim의 올바른 분류

ICU 66은 `ICU_DATA_FILTER_FILE`을 지원하므로 기술적으로 trim은 가능하다. 그러나 일반 브라우저는
ko/en만 필요하다는 전제가 성립하지 않는다.

최소 호환성 범위:

- `Intl` locale, 숫자, 통화, 달력, collation, timezone
- normalization과 Unicode property
- ko/en/ja/zh/th line·word·grapheme break
- UTF-8, windows-1252, EUC-KR, Shift_JIS, GBK, Big5
- root locale과 CJK break dictionary
- Naver, Google, Telegram, DuckDuckGo 및 다국어 테스트 페이지

현재 deps source에는 `data/in/icudt66l.dat`가 있지만 `data/locales/root.txt`가 없어 prebuilt data 경로로
진행된다. 이 상태에서는 filter가 적용되지 않을 수 있다. ICU data-source archive, prebuilt `.dat` 제거,
별도 deps volume, filter JSON SHA가 필요하다.

추가 규칙:

- ICU 66 filter schema는 `includelist`가 아니라 구형 `whitelist` 계열을 확인한다.
- 현재 stamp `bb10-qnx-icu66-data-library-v4`에 filter/profile SHA를 포함한다.
- 생성된 `rules.mk`, SONAME, ICU data entry symbol, 크기, SHA를 보존한다.
- ICU trim은 시작속도 최우선이 아니라 패키지 크기·호환성 연구로 분류한다.

공식 참고: https://unicode-org.github.io/icu/userguide/icu_data/buildtool.html

---

## 4. P0 오류 2 — 현재 `mem-limit-mb`는 기능상 no-op

### 4.1 V2의 주장

V2 §3.2와 §4.2는 다음을 전제로 한다.

- `JSC_forceRAMSize=512MB`
- WebProcess memory limit 256MB
- 두 숫자가 적대적으로 충돌함
- `mem-limit`과 `jsc-ram`을 쌍으로 올려야 함

### 4.2 실제 확인 결과

retention-v7은 다음 상태다.

```text
ENABLE_PERIODIC_MEMORY_MONITOR=ON
USE_SYSTEM_MALLOC=ON
```

QNX 빌드에는 `Source/WTF/wtf/generic/MemoryFootprintGeneric.cpp`가 들어가며,
`USE(SYSTEM_MALLOC)`인 현재 경로의 `WTF::memoryFootprint()`는 0을 반환한다.

실제 retention-v7 object disassembly:

```asm
WTF::memoryFootprint():
    movs r0, #0
    bx   lr
```

disassembly provenance:

```text
artifact volume: bb10browser-2444-artifacts-retention-v7-r1
DSO: /artifacts/bootstrap/libWPEWebKit-2.0.so.1.3.5
DSO SHA256: 504fdd56c6568a247abdb3b052e150f2062dc71c45883cef4f366c40037b50e3
symbol: _ZN3WTF15memoryFootprintEv
address: 0x00d24494
```

현재 QNX patch는 `MemoryPressureHandlerUnix.cpp`의 별도 `processMemoryUsage()`만 `private_mem`으로
바꿨다. periodic `measurementTimerFired()`가 호출하는 `memoryFootprint()`와 연결되지 않았다.

근거:

- `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/build-wpe2444-bootstrap.sh:952-1002`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:7742-7814`

따라서 현재 artifact에서 `mem-limit=256/512/768`은 periodic footprint policy에 영향을 주지 않는다.
앱이 WebKit API를 호출하고 설정 로그를 남긴다는 사실만으로 동작을 인정하면 안 된다.

### 4.3 V2 설명의 추가 오류

footprint를 고친 뒤에도 다음 표현은 부정확하다.

- 256MB “근처”에서 pressure가 시작되는 것이 아니다.
- 기본 conservative threshold는 limit의 0.33, strict threshold는 0.5다.
- 현재 upstream 기본 fraction 0.33/0.5를 그대로 유지할 경우, limit 256MB라면 약 84MB와
  128MB에서 policy가 바뀐다. 향후 fraction을 명시 설정하면 이 값도 달라진다.
- `JSC_forceRAMSize`는 JSC heap/GC 휴리스틱이고 `mem-limit`은 WebProcess footprint policy이므로
  숫자를 서로 맞출 필요가 없다.
- poll interval은 30초라 약 12초짜리 첫 로드만으로 효과를 판정할 수 없다.
- `private_mem`이 GPU/shared texture까지 모두 포함한다는 보장이 없다.

또한 `kill_threshold=0`은 해당 WPE 2.44.4 구현에서 `nullopt`로 저장된 뒤
`thresholdForMemoryKill()`의 실제 RAM 기반 fallback으로 이어진다. 현재 footprint가 0이라 발동하지 않을
뿐, footprint 수정 뒤에도 “완전 비활성”이라고 가정해서는 안 된다.

공식 소스 참고:

- https://github.com/WebKit/WebKit/blob/main/Source/WebKit/UIProcess/API/glib/WebKitMemoryPressureSettings.cpp
- https://github.com/WebKit/WebKit/blob/main/Source/WTF/wtf/MemoryPressureHandler.cpp

### 4.4 빠진 메모리 정책

V2는 `jsc-ram`, `mem-limit`, `mem-guard`의 3자 상호작용만 언급하지만 앱에는 별도 governor가 있다.

```text
system free RAM < 800MB  cache clear 시도
system free RAM < 680MB  조건부 suspend
system free RAM > 720MB  resume
system free RAM < 300MB  emergency WebProcess 종료
```

근거:

- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:124-152`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:5914-5954`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:6615-6754`

`mem-guard=300`은 WebProcess footprint가 아니라 시스템 전체 free RAM floor다.

### 4.5 교정 순서

1. 현재 artifact에서는 `jsc-ram=512`와 `768`만 독립 A/B한다. 1024는 768 안정성 확인 뒤 별도 시험한다.
2. 새 WPE source/build/ccache/artifact profile에서 QNX `WTF::memoryFootprint()`를 구현한다.
3. counter가 private RSS인지, private memory인지, lazy VA와 shared/GPU allocation을 어떻게 다루는지 정의한다.
4. footprint, 계산된 threshold, policy 전환, `releaseMemory()` 시간·회수량, GC count/pause를 기록한다.
5. 기기 `pidin mem`과 counter를 비교한다.
6. 정상 working footprint를 기준으로 mem-limit 후보를 역산한다.
7. `jsc-ram 512/768 × mem-limit 후보 2개`의 2×2 factorial로 상호작용을 확인한다.
8. 각 조합은 최소 3~5분 hydration·스크롤·idle soak를 수행한다.

V2의 A→B→C→D는 D에서 두 변수를 동시에 바꾸므로 원인 귀속도 불가능하다.

---

## 5. P0 오류 3 — 단계 0은 현재 측정 불가능

V2 단계 0은 다음 상태에서 FCP, loadEvent, prefault, scroll FPS를 기록하라고 한다.

```text
app-diagnostics=off
performance-probe=off
```

그러나 현재 코드에서는:

- `app-diagnostics=off`이면 `app_log()`가 즉시 반환한다.
- prefault 결과는 `app_log()` 한 줄뿐이다.
- 500ms FCP polling도 diagnostics OFF에서 중단된다.
- waterfall/FCP/loadEvent JavaScript probe도 중단된다.
- loading cover가 FCP가 아니라 load-finished 또는 20초 timeout까지 남아 사용자에게 보이는 동작도 달라진다.

근거:

- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:1254-1262`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:2056`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:4522-4532`
- `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:4630-4634`

또 V2 단계 1에서 요구하는 파일별 prefault 시간, pressure event 횟수, GC pause/count는 현재 수집 경로가
없다. `jsc-compile-report`는 GC telemetry가 아니다.

### 필요한 Stage -1 — 앱-only 경량 측정 경로

- `startup-timing` 독립 노브
- prefault aggregate 및 파일별 결과 1회 기록
- FCP, loadEvent 1회 기록
- 작은 고정 버퍼 또는 `/dev/shmem` 사용
- DOM/login/touch/heartbeat/full waterfall/performance probe와 분리
- release와 timing profile의 loading-cover 동작을 동일하게 유지
- 타이밍 노브 OFF일 때 모든 계측 비용이 제거되는지 확인

이 Stage -1 앱-only 빌드가 완료되기 전에는 V2 단계 0의 새 기준선을 만들 수 없다.

---

## 6. P0 오류 4 — Soup 실제 기본값과 no-op 지도가 틀림

### 6.1 실제 Soup 설정

현재 앱은 파일이 없어도 다음 환경변수를 설정한다.

```text
BB10_WPE_MAX_CONNECTIONS_PER_HOST=6
BB10_WPE_MAX_CONNECTIONS_TOTAL=17
```

근거: `/Users/zerowoo6/blackberry/dev/BB10Browser44/main.c:2615-2684`

그러나 retention-v7 엔진은 이 환경변수를 읽지 않고 다음을 직접 SoupSession에 전달한다.

```cpp
static const int maxConnections = 256;
static const int maxConnectionsPerHost = 6;
```

근거: source volume의 `/src/Source/WebCore/platform/network/soup/SoupNetworkSession.cpp:100-107`

따라서 현재 실제값은 **per-host 6 / total 256**이다. 앱 로그의 6/17은 의도값이지 적용값이 아니다.

### 6.2 consumer 구현 시 생길 회귀

엔진이 지금 앱 환경변수를 읽도록만 수정하면 설정 파일이 없는 기본 실행도 256→17로 줄어든다.
이는 현재 동작 보존이 아니라 큰 정책 변경이다.

교정 규칙:

- 설정 파일 없음: env를 unset하거나 엔진 fallback 6/256 유지
- 명시적 설정이 있을 때만 override
- `total >= per-host`와 안전 범위 검증
- Soup property getter를 이용한 실제 적용값 runtime gate
- 17/32/64/256은 각각 명시적 A/B profile로 비교
- total=32는 현재 기준에서 연결 확대가 아니라 축소라는 사실을 기록

### 6.3 no-op 지도 재감사

V2의 “정확히 네 개”라는 표현도 틀렸다.

확인된 missing-consumer 환경변수에는 최소 다음이 포함된다.

- `BB10_WPE_MAX_CONNECTIONS_PER_HOST`
- `BB10_WPE_MAX_CONNECTIONS_TOTAL`
- `BB10_WPE_MEMORY_RESOURCE_CACHE_MB`
- `BB10_WPE_NETWORK_TRACE`
- `BB10_WPE_IPC_TRACE`

`BB10_WPE_IPC_TRACE`는 앱이 설정하지만 engine/backend/wrapper의 consumer가 없다.
`mem-limit-mb`는 API consumer는 있으나 footprint가 0이라 **별도 유형의 기능상 no-op**이다.
`BB10_WPE_CHILD_LOG_DIR`도 사용 경로를 별도로 재감사해야 하며, 확인 전에는 작동 또는 no-op으로 단정하지
않는다.

network/IPC trace는 성능 최적화가 아니라 진단 기능이다. 구현한다면 기본 OFF, bounded output,
Authorization/Cookie/본문 redaction을 요구하고 connection/cache 변경과 다른 artifact로 분리한다.

---

## 7. P1 교정 및 빠진 항목

### 7.1 build truth는 Tier 3 3순위가 아니라 선행 gate

`-mtune` 표기 문제만이 아니다. 모든 새 엔진 빌드가 실제 C/CXX/link/feature 상태를 증명해야 한다.

매니페스트 입력:

- `CMakeCache.txt`
- `ninja -t commands`
- compiler `-###`
- representative object disassembly
- `readelf -h/-A/-d/-Ws`
- 실제 link command와 version script
- CMake feature summary

매니페스트에 하드코딩한 `printf` 값을 사실로 취급해서는 안 된다.

### 7.2 완전한 volume 격리

새 프로필마다 다음을 모두 새 이름으로 만든다.

- source volume
- build volume — 이전 build clone이 아니라 빈 volume
- ccache volume
- deps/prefix volume
- artifact volume
- runtime volume
- 고유 container name과 BAR output name

host bind mount는 금지하며 container 시작 전에 `Assert-NoBind.ps1`을 실행하고 inspect 결과를 보존한다.
2.40.5/2.42.5 프로젝트·이미지·container·volume은 새 2.44.4 빌드의 입력, mount, clone source로
재사용하지 않는다. 필요할 때 기존 결과를 read-only 참고하는 것만 허용하고 어떤 상태도 변경하지 않는다.

### 7.3 artifact에서 설치 파일까지 provenance

`Build-WPE2444Bar.ps1` 기본값은 retention-v7 artifact/deps다. 새 artifact를 만든 뒤 인자를 생략하면
이전 엔진을 다시 패키징할 수 있다.

반드시 명시:

- `-ArtifactVolume`
- `-DepsVolume`
- `-RuntimeVolume`
- `-ContainerName`
- `-OutputBar`
- `-BuildFlavor`

검증 chain:

```text
artifact DSO SHA
  = runtime staging DSO SHA
  = BAR 내부 DSO SHA
  = 기기 /apps/.../native DSO SHA
```

BAR SHA, package version, native executable SHA, 설정 snapshot도 각 실행 결과에 기록한다.

### 7.4 compiler/링커 후보 표현 교정

- 확인된 것은 plain driver `-mtune=cortex-a15`가 cc1에 전달되지 않는다는 사실이다.
- trivial `t.c` object가 같았다는 사실을 모든 WebKit 코드 생성의 1비트 동일성으로 일반화하지 않는다.
- backend `-Xclang -tune-cpu -Xclang <cpu>` 효과는 아직 미측정이다.
- raw `-mtune=krait`은 probe에서도 no-op이므로 실제 backend tune probe와 구분한다.
- `-mcpu=krait` 금지는 유지한다.
- V2의 `PLT 2,114/66MB`는 stale 숫자다. 37MB로 고치거나 파일 크기 분모 자체를 제거한다.
- 정적 `idiv` call-site만으로 동적 hotness나 상한을 확정하지 않는다. 낮은 우선순위는 유지하되 근거를
  “프로파일 근거 없음/기대치 낮음”으로 바꾼다.

### 7.5 `--gc-sections`와 SLP

`--gc-sections` 별도 profile gate:

- 모든 relevant TU의 `-ffunction-sections -fdata-sections`
- 실제 libWPEWebKit link의 `-Wl,--gc-sections`
- baseline 대비 dynsym/versioned export/SONAME/DT_NEEDED ABI diff
- stripped packaged DSO 크기 비교
- WebProcess/NetworkProcess 시작, JIT smoke, filter compile, navigation, 장시간 soak

SLP 별도 profile gate:

- 기존 수술식 alignment patch 유지
- 다른 변경과 혼합 금지
- 완전 분리 ccache/build/artifact
- 알려진 함수뿐 아니라 전체 navigation·child restart·memory pressure soak에서 SIGBUS 확인
- 전역 `-fno-slp-vectorize` 제거가 자동으로 안전하다고 표현하지 않기

### 7.6 Windows 검증 명령

V2의 inline base64 방식은 큰 스크립트에서 Windows `cmd.exe` 명령 길이 제한에 걸릴 수 있다.

권장:

- `docker create → docker cp → Assert-NoBind → docker start`
- 또는 no-bind `docker run -i ... bash -s < script.sh`
- device 명령은 Windows PLINK helper 또는 검증된 `-m` script 사용
- Mac에서 BB10 기기로 직접 SSH하지 않기

---

## 8. 교정된 실행 순서

### Stage -1 — 앱-only 측정 인프라

1. 경량 startup timing 노브
2. 파일별 prefault 계측
3. prefault staging/BAR path audit
4. release와 timing profile의 loading-cover 동작 통일
5. 설치 BAR·실행 파일·config SHA snapshot

### Stage 0 — 새 기준선

1. cold와 warm 실행 분리
2. ABBA 또는 BAAB 순서
3. 각 조건 최소 5회 권장
4. 평균뿐 아니라 중앙값·범위·실패·timeout 기록
5. 다른 BB10Browser/BerryBrowser/WebProcess 종료 확인
6. 시작 전 free RAM, Wi-Fi, 로그인 상태, 배터리·온도, 고정 대기시간 기록

### Stage 1 — 설정-only 단일 노브 A/B

아래 항목은 현재 consumer가 존재하는지 readback한 뒤 진행한다. consumer가 없거나 적용값을 확인할 수
없는 항목은 Stage 4로 이동한다.

1. `jsc-ram`: 512 vs 768 — mem-limit과 묶지 않음
2. RegExp JIT
3. host-scoped preconnect
4. content filter on/off — compiled-store 조건 고정
5. Nicosia painting thread 1 vs 2 — load가 아니라 jank 기준
6. JSC 1024는 768 안정성 확인 뒤 별도

현재 artifact에서 `mem-limit` A/B는 금지한다.

### Stage 2 — 엔진 선행 gate

1. build truth/readback 인프라
2. 완전히 새 named volumes와 no-bind audit
3. artifact→runtime→BAR→device SHA provenance

### Stage 3 — QNX memory pressure 수정

1. `WTF::memoryFootprint()` 구현
2. QNX counter 신뢰성 검증
3. footprint/policy/releaseMemory/GC telemetry
4. threshold와 kill semantics 명시
5. 그 뒤 JSC RAM × mem-limit 2×2 및 3~5분 이상 soak

### Stage 4 — 실제 consumer 작업

1. Soup connection knob — 설정 없음은 실제 6/256 보존
2. memory resource cache knob
3. network/IPC trace는 별도 diagnostics artifact
4. 각 knob는 runtime getter/log로 적용 확인

### Stage 5 — 독립 엔진/의존성 연구

1. `--gc-sections`
2. SLP 재활성화
3. backend `-tune-cpu`
4. ICU trim — 마지막, 별도 deps/runtime profile과 광범위한 호환성 matrix

개별 winner를 찾은 뒤에만 combined profile을 만들고 전체 회귀 테스트를 다시 수행한다.

---

## 9. 측정 규약과 실패 gate

### 9.1 시작·로드

- prefault aggregate 및 파일별 시간
- prefault 종료→navigation 시작 간격
- FCP
- loadEvent
- timeout/미완료 횟수
- cold/warm 분리

### 9.2 스크롤·입력

- 평균 FPS만 사용하지 않기
- p50/p95/p99 frame interval
- 16.7ms·33ms 초과 프레임 수
- 최대 frame gap
- touch 시작→첫 화면 이동 latency
- loading 중/완료 후 분리
- touch/trackpad 분리
- 고정 스크롤 거리·시간 또는 재현 가능한 script

### 9.3 메모리

- 앱/WebProcess/NetworkProcess private memory
- system free RAM
- pressure policy 전환 횟수
- GC count/pause와 `releaseMemory()` 시간
- governor cache-clear/suspend/resume
- mem-guard emergency trip

### 9.4 실패로 처리할 항목

다음은 이상값으로 제거하지 않는다.

- 기기 리셋 또는 kernel fault
- WebProcess/NetworkProcess 비정상 종료·재시작
- 5초 이상 복구되지 않는 검정/흰 화면
- 복구되지 않는 타일 깨짐·뒤틀림
- 터치·트랙패드·키 입력 먹통
- 페이지 이동·새 창·뒤로/앞으로·핀치 회귀
- Naver 검색, Google, Telegram, 로그인·쿠키 회귀
- 메모리 governor 또는 emergency guard 발동

속도가 빨라도 위 항목이 나오면 해당 프로필은 실패다.

---

## 10. 절대 금지 경계

- 2.40.5와 2.42.5 프로젝트·Docker image·container·volume·artifact를 수정, 재사용, prune,
  writable mount, 중지, 재시작하지 않는다.
- Mac 엔진 소스는 `/Users/zerowoo6/blackberry/dev/BB10Browser_2444`만 사용한다.
- Windows 엔진 소스는 `C:\bb10dev\BB10Browser_2444`만 사용한다.
- host bind mount를 사용하지 않는다.
- retention-v7 기준 volume을 덮어쓰거나 새 profile의 build/deps/runtime로 재사용하지 않는다.
- 계측 전에 ICU prefault 파일명을 `.66`으로 고치지 않는다.
- footprint 수정·검증 전에 `mem-limit` 효과를 주장하거나 최적화 실험으로 취급하지 않는다.
- 한 engine artifact에 여러 최적화를 섞지 않는다.
- 사용자의 별도 명시 요청 없이 이 handoff만으로 빌드·설치·배포·기기 설정 변경을 시작하지 않는다.

---

## 11. Claude에게 요구하는 산출물

Claude는 이 문서와 실제 소스를 다시 대조한 뒤 다음을 작성한다.

1. V2 각 주요 항목을 `유지 / 수정 / 삭제 / 보류`로 매핑한 표
2. P0 네 항목을 반영한
   `/Users/zerowoo6/blackberry/dev/BB10Browser44/docs/WPE2444_OPTIMIZATION_PLAN_V3_20260715.md`
3. 각 단계의 범위 구분: 설정-only / 앱-only / WPE / dependency
4. 각 엔진 profile의 새 source/build/ccache/deps/artifact/runtime volume 이름
5. 각 실험의 단일 변수, baseline, 측정값, rollback, stop gate
6. artifact/BAR/device SHA provenance 절차
7. 추정 성능 숫자가 아닌 실측 기록 양식

Claude가 즉시 코드를 수정하거나 빌드를 시작하기보다는 먼저 V3 문서를 제안하고, P0 사실을 다시
확인한 뒤 사용자 승인을 받는 것이 이 handoff의 목적이다.

---

## 12. 현재 사실과 향후 조건부 사실

### 지금 이미 확인된 사실

- 현재 ICU `.so.66.1` prefault 경로는 runtime `.so.66`과 맞지 않는다.
- 현재 ICU 28MB는 full-prefault되지 않는다.
- 현재 QNX periodic `memoryFootprint()`는 0이다.
- 현재 `mem-limit-mb`는 periodic footprint policy에서 기능상 no-op이다.
- diagnostics OFF 상태에서는 현재 FCP/loadEvent/prefault timing을 수집할 수 없다.
- 현재 Soup 실제값은 per-host 6 / total 256이다.
- 현재 app의 6/17 env는 엔진이 소비하지 않는다.
- current missing-consumer map은 네 개보다 많다.

### 구현하고 검증한 뒤에만 참이 될 수 있는 사실

- ICU trim이 시작속도를 유의미하게 개선한다.
- `mem-limit`을 올리면 GC thrash가 감소한다.
- JSC RAM과 mem-limit을 특정 숫자로 맞추는 것이 최적이다.
- total connection 32가 현재보다 빠르다.
- `--gc-sections`, SLP, backend tune이 실기기 성능을 개선한다.
- ICU를 수 MB로 줄여도 일반 브라우저 호환성이 유지된다.

이 두 목록을 섞지 않는 것이 V3 작성의 핵심이다.

---

## 부록 A — 핵심 evidence snapshot과 read-only 재검증

아래 명령은 host bind mount를 사용하지 않고 기존 named volume을 read-only로 마운트한다. 검증 가능한
Windows 주소를 `$WINDOWS_HOST`에 넣는다. 이번 검증에서는 `192.168.0.9`가 동작했다.

```bash
export WINDOWS_HOST=192.168.0.9
export BB10_KEY=/Users/zerowoo6/blackberry/dev/bb10_build_ed25519
```

### A.1 ICU runtime 파일명 확인

```bash
ssh -i "$BB10_KEY" -o IdentitiesOnly=yes "WOOSIK@$WINDOWS_HOST" \
  "docker run --rm \
   --mount type=volume,src=bb10browser44-runtime-b45-release-r1,dst=/runtime,readonly \
   bb10browser-clang17-qnx:2444-r1 \
   ls -l /runtime/lib/libicudata.so.66 /runtime/lib/libicui18n.so.66 \
         /runtime/lib/libicuuc.so.66 /runtime/lib/libcairo.so.11602"
```

검증 snapshot:

```text
libicudata.so.66   28,040,400 bytes
libicui18n.so.66    2,797,632 bytes
libicuuc.so.66      1,629,368 bytes
libcairo.so.11602     533,780 bytes
```

prefault 코드가 요구하는 `.66.1`과 `libcairo.so.2`는 이 runtime에 없다.

### A.2 QNX `memoryFootprint()` disassembly

```bash
ssh -i "$BB10_KEY" -o IdentitiesOnly=yes "WOOSIK@$WINDOWS_HOST" \
  "docker run --rm \
   -e LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64 \
   --mount type=volume,src=bb10browser-2444-toolchain-r1,dst=/toolchain,readonly \
   --mount type=volume,src=bb10browser-2444-artifacts-retention-v7-r1,dst=/artifacts,readonly \
   bb10browser-clang17-qnx:2444-r1 \
   /toolchain/qnx800/bin/arm-blackberry-qnx8eabi-objdump -d \
   --start-address=0x00d24494 --stop-address=0x00d244a0 \
   /artifacts/bootstrap/libWPEWebKit-2.0.so.1.3.5"
```

검증 snapshot:

```text
00d24494 <_ZN3WTF15memoryFootprintEv>:
  d24494: 2000  movs r0, #0
  d24496: 4770  bx   lr
```

### A.3 Soup 실제 기본값 확인

```bash
ssh -i "$BB10_KEY" -o IdentitiesOnly=yes "WOOSIK@$WINDOWS_HOST" \
  "docker run --rm \
   --mount type=volume,src=bb10browser-2444-source-retention-v7-r1,dst=/src,readonly \
   bb10browser-clang17-qnx:2444-r1 \
   sed -n 96,110p /src/Source/WebCore/platform/network/soup/SoupNetworkSession.cpp"
```

검증 snapshot:

```cpp
static const int maxConnections = 256;
static const int maxConnectionsPerHost = 6;

m_soupSession = adoptGRef(soup_session_new_with_options(
    "max-conns", maxConnections,
    "max-conns-per-host", maxConnectionsPerHost,
```

### A.4 snapshot SHA 재확인

```bash
ssh -i "$BB10_KEY" -o IdentitiesOnly=yes "WOOSIK@$WINDOWS_HOST" \
  "docker run --rm \
   --mount type=volume,src=bb10browser-2444-artifacts-retention-v7-r1,dst=/artifacts,readonly \
   --mount type=volume,src=bb10browser-2444-source-retention-v7-r1,dst=/src,readonly \
   --mount type=volume,src=bb10browser-2444-build-retention-v7-r1,dst=/build,readonly \
   --mount type=volume,src=bb10browser44-runtime-b45-release-r1,dst=/runtime,readonly \
   bb10browser-clang17-qnx:2444-r1 sha256sum \
   /artifacts/bootstrap/libWPEWebKit-2.0.so.1.3.5 \
   /src/Source/WebCore/platform/network/soup/SoupNetworkSession.cpp \
   /src/Source/WTF/wtf/generic/MemoryFootprintGeneric.cpp \
   /src/Source/WTF/wtf/MemoryPressureHandler.cpp \
   /build/bootstrap/CMakeCache.txt /build/bootstrap/build.ninja \
   /runtime/lib/libWPEWebKit-2.0.so.1 /runtime/lib/libicudata.so.66"
```

SHA가 §2.2 표와 다르면 volume 내용이 검증 이후 바뀐 것이므로, 이 문서의 artifact 사실을 현재 상태에
그대로 적용하지 말고 전체 P0 감사를 다시 수행한다.
