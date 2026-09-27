# WPE 2.44.4 B270/E33 성능 분석 및 E34 실행 Handoff

> 2026-09-27 현황: [작업 완료 범위·남은 항목·커밋/push 대상](WPE2444_WORK_STATUS_AND_PUSH_HANDOFF_20260927.md)을 먼저 확인한다. 이 문서의 8월 경로·브랜치·미추적 파일·미실행 계획은 당시 기록이다. 현재 앱과 엔진에는 각각 E35 실험 브랜치가 있으며, 제품 기준은 B270/E33이다.

> 2026-09-07 후속: E35/B276 호출 캐시 분리 후보의 빌드·실기기 pilot을 완료했다. 전체 사이트 로딩 개선을 입증하지 못해 B270 Debug/Release로 복구했다. 이전 세션 타이밍 오인을 막는 측정 도구 수정도 포함했다. [상세 결과](WPE2444_B276_E35_CALL_IC_RESULT_20260907.md).

최종 갱신: 2026-08-27
대상: BB10Browser44 / BlackBerry Q20 / WPE WebKit 2.44.4  
현재 단계: E34/B271 실기기 비교 완료 및 성능 악화로 폐기, 최종 기준선은 B270/E33

> 2026-08-27 closeout: E34 clean O2 + section GC 후보는 전체 정적 감사와
> Debug/Release 빌드·설치를 통과했지만, 동일 조건 실기기 중앙값에서 Naver
> 25.1%, Daum 31.9%, YouTube 2.3% 느려졌고 Telegram만 5.0% 빨라졌다.
> 네 사이트 동일 가중 기하평균은 12.6% 느려 채택하지 않았으며, 기기는
> B270 Debug/Release 1.0.0.270으로 롤백했다. 아래 E34 실행 절차는 역사적
> 근거일 뿐 다시 실행하지 않는다. 거절된 E34/B271 전용 도구는 최종 main에서
> 제거했다.

> 최종 저장소 정합성: Mac과 Windows의 유일한 작업 브랜치는 `main`이며,
> Windows 활성 경로는 `C:\bb10dev\BB10Browser44`다. 아래에 남은 E30 및
> `codex/e28-youtube-mse` 표기는 당시 실행 이력을 설명하는 역사 자료이며
> 현재 빌드 대상으로 사용하지 않는다. 최종 B270 진입 스크립트의 기본
> `AppRoot`도 활성 `main` 경로로 교정했다.

## 1. 새 세션이 가장 먼저 할 일

다음 파일을 순서대로 전부 읽는다.

1. `/Users/zerowoo6/.codex/skills/bb10-windows-build/SKILL.md`
2. `/Users/zerowoo6/blackberry/dev/AGENTS.md`
3. `/Users/zerowoo6/blackberry/dev/BB10Browser_2444/AGENTS.md`
4. 이 문서

그 뒤 아래 두 저장소의 상태를 읽기만 하고 비교한다.

```bash
git -C /Users/zerowoo6/blackberry/dev/BB10Browser44 status --branch --short
git -C /Users/zerowoo6/blackberry/dev/BB10Browser_2444 status --branch --short
```

절대 `git clean`, `git reset --hard`, `git checkout -- <path>`, 미추적 파일 삭제를 하지 않는다.

## 2. 사용자의 현재 목표와 범위

사용자가 원하는 것은 작은 설정 값을 계속 바꾸는 작업이 아니다.

- WPE/WebKit/JSC 자체의 소스와 실제 빌드 계보를 분석한다.
- 네이버·다음처럼 JS·DOM·스타일·이미지가 많은 사이트의 첫 화면을 최대한 앞당긴다.
- 목표는 우선 실제 화면 노출/사용 가능 시점을 5초 안쪽으로 접근시키는 것이다.
- YouTube·Telegram 등 기존 사이트별 호환성과 재생 동작은 보존한다.
- YouTube에서는 YouTube 순정 컨트롤만 사용해야 한다.
- Slack CAPTCHA 분석은 사용자가 나중에 별도로 보기로 했으므로 이번 성능 작업 범위에서 제외한다.
- 사용자가 GitHub `origin` push는 직접 한다. Codex는 `origin`에 push하지 않는다.

2026-08-27 closeout에서는 E34 후보를 실기기 비교한 뒤 폐기했고, 최종
B270 Debug/Release를 다시 설치했다. 런타임 소스는 B270 기준에서 변경하지
않았으며, 최종 정리는 빌드 진입점과 문서·폐기 후보 도구에만 한정했다.

## 3. 작업 경로와 연결

### 3.1 앱 작업 트리

현재 성능/미디어 계보를 담고 있는 유일한 앱 작업 트리:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44
```

상태:

```text
branch: main
Mac/Windows HEAD: 동일해야 함
origin/main: 사용자가 직접 push할 때까지 과거 공개 상태 유지
```

이 작업 트리의 `win` remote는 Windows 활성 저장소를 가리킨다.

```text
WOOSIK@192.168.0.9:C:/bb10dev/BB10Browser44
```

별도 `winlan` remote와 E30 작업 브랜치는 제거했다. 최종 B270 진입
스크립트는 기본적으로 `C:\bb10dev\BB10Browser44`를 사용한다. 과거 계보
스크립트에 남은 E10/E23/E30 기본값은 재현용 역사 자료이므로 일괄 치환하지
말고, 최종 빌드는 B270 진입점에서 수행한다.

### 3.2 엔진 도구 저장소

```text
Mac:     /Users/zerowoo6/blackberry/dev/BB10Browser_2444
Windows: C:\bb10dev\BB10Browser_2444
branch:  codex/e9-qnx-native-media-log2
HEAD:    dd4bc713fbb1425f48857d9c37c10ede40cafd37
win/codex/e9-qnx-native-media-log2 대비 ahead 1
```

현재 미추적 파일:

```text
tools/wpe/patch-wpe2444-qnx-gstreamer-gl-coalescing-e13.sh
```

이 파일은 사용자의 기존 작업이다. 삭제·덮어쓰기·자동 포함 금지.

### 3.3 Windows 연결

현재 기본 연결은 LAN이다.

```bash
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=accept-new \
  -o ConnectTimeout=10 \
  WOOSIK@192.168.0.9
```

Tailscale `100.120.185.56`은 사용자가 명시적으로 요청할 때만 사용한다.

## 4. 절대 경계

- Mac에서 소스를 수정하고 Windows에서 빌드·패키징·기기 작업을 한다.
- 2.40.5·2.42.5 프로젝트, 이미지, 컨테이너, 볼륨을 건드리지 않는다.
- WPE 2.44.4 엔진 Docker 작업은 named volume만 사용한다.
- host bind mount는 read-only라도 금지다.
- Docker Desktop, WSL, Windows를 재시작하지 않는다.
- 기기 데이터·쿠키·캐시를 삭제하지 않는다.
- uninstall하지 않고 update-in-place만 사용한다.
- DEBUG가 전체 PASS하기 전에 RELEASE를 설치하지 않는다.
- 최종 변경은 DEBUG와 RELEASE를 같은 논리 빌드 번호, 같은 기능 설정으로 만든다. 진단만 DEBUG에 둔다.
- Release 빌드에는 지속 로그를 남기지 않는다.
- 기기 잠금·비밀번호·사용자 입력을 우회하지 않는다.
- GitHub `origin`에는 push하지 않는다. Windows 동기화는 승인된 `win` 계보만 사용한다.

## 5. 현재 앱 작업 트리의 미추적 파일

2026-08-26 기준:

```text
docs/WPE2444_YOUTUBE_IMPLEMENTATION_AND_REMOTE_DEBUG_HANDOFF_20260812.md
tools/media/audit-wpe2444-clean-release-o2-gc-e34-r1.sh
tools/media/patch-wpe2444-clean-release-o2-gc-e34-r1.sh
tools/media/patch-wpe2444-qnx-media-eos-lifetime-e31-r1.sh
tools/windows/Build-WPE2444B248QnxMediaEOSLifetimeBars.ps1
tools/windows/Build-WPE2444E31QnxMediaEOSLifetimeEngine.ps1
tools/windows/Build-WPE2444E34CleanReleaseO2GCEngine.ps1
tools/windows/Finalize-WPE2444E31QnxMediaEOSLifetimeEngine.ps1
tools/windows/Finalize-WPE2444E34CleanReleaseO2GCEngine.ps1
```

이 문서도 새 미추적 파일로 추가된다. E31·YouTube handoff와 E34 파일은 서로 다른 작업일 수 있으므로 한 커밋에 무조건 묶지 않는다.

## 6. 현재 제품/엔진 계보

B270 앱은 B253/E33 엔진 위에 B259부터 B269까지의 앱 변경을 계승한다.

```text
lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269
```

E33 실제 Windows named volume:

```text
source:
  bb10browser-2444-source-e33-qnx-native-media-intermediate-hole-r1
build:
  bb10browser-2444-build-e33-qnx-native-media-intermediate-hole-r1
artifacts:
  bb10browser-2444-artifacts-e33-qnx-native-media-intermediate-hole-r1
deps:
  bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1
tools:
  bb10browser-2444-tools-e9-qnx-native-media-log2-r1
toolchain:
  bb10browser-2444-toolchain-r1
image:
  sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba
```

## 7. 가장 중요한 확정 사항: E6부터 O1 빌드 회귀

Windows의 실제 `CMakeCache.txt`를 read-only로 비교했다.

### 7.1 정상 E3/E4/E5 계보

```text
CMAKE_C_FLAGS_RELEASE=
  -O2 -DNDEBUG -fno-slp-vectorize
  -ffunction-sections -fdata-sections
  -fprofile-use=/pgo-profile/wpe2444-e2-merged.profdata ...

CMAKE_CXX_FLAGS_RELEASE=
  -O2 -DNDEBUG -fno-slp-vectorize
  -ffunction-sections -fdata-sections
  -fprofile-use=/pgo-profile/wpe2444-e2-merged.profdata ...

CMAKE_SHARED_LINKER_FLAGS includes:
  -Wl,--gc-sections -Wl,-z,noexecstack
```

### 7.2 현행 E33

```text
CMAKE_C_FLAGS_RELEASE=
  -O1 -DNDEBUG -fno-slp-vectorize
  -fprofile-use=/pgo-profile/wpe2444-e2-merged.profdata ...

CMAKE_CXX_FLAGS_RELEASE=
  -O1 -DNDEBUG -fno-slp-vectorize
  -fprofile-use=/pgo-profile/wpe2444-e2-merged.profdata ...

function/data sections 없음
--gc-sections 없음
```

실제 엔진 크기:

```text
E3:  70,831,776 bytes
E33: 84,023,288 bytes
delta: +13,191,512 bytes, 약 +18.6%
```

미디어 기능 증가가 포함되어 있어 크기 차이 전체를 GC 누락 탓으로 돌리면 안 된다. 다만 E33이 O1이고 section GC가 빠진 사실은 확정이다.

### 7.3 정확한 원인

`/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/windows/Run-WPE2444E6QnxMedia.ps1`이 E5 build volume을 복제한 뒤 미디어 기능을 켜려고 CMake를 다시 실행했다.

이때 다음 변수를 내보내지 않았다.

```text
BB10_WPE2444_RELEASE60_JIT=1
BB10_WPE2444_GC_SECTIONS=1
```

`tools/wpe/qnx-clang17-toolchain.cmake`은 첫 변수가 없으면 Release를 O1으로, 두 번째 변수가 없으면 function/data sections와 linker GC를 빼도록 한다.

E6 audit는 VIDEO/WEB_AUDIO/QNX media/PGO warning만 확인하고 최적화 레벨과 linker GC를 확인하지 않았다. E7부터 E33까지 E6 build volume을 계승했기 때문에 회귀도 그대로 계승됐다.

이것이 현재 최우선 수정 대상이다. 미세 설정 A/B보다 먼저 동일 E33 소스를 clean O2+GC로 전부 다시 빌드해야 한다.

## 8. E34 초안 상태와 실행 금지 조건

현재 다음 E34 초안이 앱 작업 트리에 미추적으로 존재한다.

```text
tools/media/patch-wpe2444-clean-release-o2-gc-e34-r1.sh
tools/media/audit-wpe2444-clean-release-o2-gc-e34-r1.sh
tools/windows/Build-WPE2444E34CleanReleaseO2GCEngine.ps1
tools/windows/Finalize-WPE2444E34CleanReleaseO2GCEngine.ps1
```

의도는 올바르다.

- E33 source를 새 source volume으로 복제
- build volume은 빈 상태에서 시작
- Release O2
- `-fno-slp-vectorize` 유지
- function/data sections와 `--gc-sections` 복원
- PGO off
- ccache off
- 전체 1,660 compile command와 8 final link를 audit
- E33 미디어 기능/ABI/NEEDED를 유지

그러나 이 초안은 아직 실행하면 안 된다.

### 8.1 확정된 규칙 위반

두 PowerShell 파일에 다음 host bind mount가 남아 있다.

```text
type=bind,src=$AppRoot,dst=/inputs,readonly
```

발견 위치:

```text
Build-WPE2444E34CleanReleaseO2GCEngine.ps1:171
Build-WPE2444E34CleanReleaseO2GCEngine.ps1:330
Build-WPE2444E34CleanReleaseO2GCEngine.ps1:581
Finalize-WPE2444E34CleanReleaseO2GCEngine.ps1:175
```

엔진 `AGENTS.md`는 read-only bind도 허용하지 않고 named volume만 허용한다.

새 세션은 먼저 아래 방식 중 하나로 입력 전달을 바꿔야 한다.

1. E34 전용 immutable input named volume을 만든다.
2. disposable seed container 또는 `docker cp`로 정규화한 patch/audit를 input volume에 넣는다.
3. 실제 build/audit container에는 input volume을 read-only로 mount한다.
4. 모든 E34 스크립트에서 `type=bind`가 0건인지 정적 검사한다.
5. 입력 volume marker와 patch/audit SHA-256을 검증한다.

기존 E34 출력 volume은 2026-08-26 확인 당시 Windows에 존재하지 않았다. 즉 E34는 빌드된 적이 없다.

### 8.2 E34 초안 수정 시 주의

- 초안의 고정 SHA-256은 파일 수정 후 반드시 다시 계산한다.
- `-fno-slp-vectorize`는 유지한다. QNX ARM malloc의 8-byte 정렬과 Clang NEON 16-byte store 사이 SIGBUS 이력이 있다.
- O3, LTO, SLP, Krait CPU 변경을 E34에 함께 넣지 않는다.
- E34는 오직 O1 회귀와 section GC 누락을 고치는 단일 축이어야 한다.
- 오래된 E2 PGO profile을 E34 clean 기준에 넣지 않는다.
- `-Resume`은 출력 volume이 완전하고 marker가 검증될 때만 사용한다.
- 아직 E34 엔진을 앱 BAR에 넣는 B271 계열 packager는 준비되지 않았다.

## 9. JSC에서 확인한 구조적 성능 제한

E33 source volume에서 직접 확인했다.

### 9.1 LLInt property IC 전체 compile-out

`Source/JavaScriptCore/llint/LLIntSlowPaths.cpp`:

```cpp
static ALWAYS_INLINE bool useLLIntICsForPlatform()
{
#if OS(QNX) && CPU(ARM_THUMB2)
    return false;
#else
    return Options::useLLIntICs();
#endif
}
```

이 gate는 다음을 모두 비활성화한다.

- iterator open/next property get
- try/get/get-direct by id
- put by id
- private name get/put
- private brand set/check

### 9.2 Baseline call IC도 virtual-only

`Source/JavaScriptCore/bytecode/CallLinkInfo.cpp`도 동일 QNX ARM gate를 사용한다.

```cpp
if (!useLLIntICsForPlatform())
    setVirtualCall(vm);
```

즉 Baseline 함수 호출 specialization도 막힌다.

현재 앱 설정은 다음이다.

```text
jsc-jit=baseline
jsc-llint-ics=off
jsc-baseline-threshold=1000
jsc-concurrent-jit=off
jsc-concurrent-gc=auto
jsc-regexp-jit=off
```

ARM32에서는 JSC `Options.cpp`가 concurrent GC를 강제로 false로 만든다. 따라서 `auto`는 실제로 off다.

### 9.3 IC를 전부 끈 이유

B212 YouTube 광고에서 본영상으로 전환할 때 `slow_path_put_by_id`의 오래된 `StructureID` decode 경로에서 크래시한 이력이 있다. 런타임 옵션 off로도 위험 블록을 완전히 막지 못해 E17에서 fail-closed compile-out했다.

문제는 확인된 크래시가 PUT 계열이었는데 GET과 함수 호출까지 함께 꺼졌다는 점이다.

안전한 후속 실험 순서:

1. call IC만 복원
2. GET 계열 IC 복원
3. PUT/private write는 계속 off
4. YouTube 광고→콘텐츠 soak, GC stress, Naver/Daum hydration A/B
5. `StructureID` metadata lifetime을 보강한 뒤에만 PUT 실험

최신 WebKit도 유사한 decode-before-update 구조를 유지하므로 단순 upstream cherry-pick으로 해결되지 않는다.

### 9.4 CSS selector JIT

E33의 `PlatformEnable.h`는 CSS selector JIT를 QNX ARM Thumb2에서 켜지 않는다. 소스 일부에는 ARM Thumb2 assembler 경로가 있지만 ABI/register/softfp 검증이 필요하다. 최신 upstream은 selector JIT를 x86_64/ARM64로 더 좁혔다.

이는 잠재 후보지만 E34와 섞으면 안 된다.

### 9.5 DFG/O3를 우선하지 않는 이유

기존 실기기/마이크로 결과:

- hot arithmetic: 큰 개선
- string/allocation: 약 23% 악화
- Naver: DFG가 명확히 빠르지 않음
- JSC/LLInt만 O3: 더 빠르다는 증거 없이 제외

현 단계에서는 O2 회귀 복원과 selective IC가 우선이다.

## 10. HTML parser, 앱 메인 루프, 스타일 병목

### 10.1 HTML parser

E33 `HTMLParserScheduler` 기본값:

```text
hard time limit: 500ms
yield check: 4096 tokens마다
parser-blocking script 전 yield:
  elapsed >= 16ms
  processed tokens >= 256
```

Naver 실제 최대 HTML parse는 506.615ms였다. 소스의 500ms cap과 일치한다.

500ms를 바로 50ms로 낮추면 FCP는 좋아질 수 있지만 yield/resume 횟수가 늘어 총 load가 악화될 수 있다. 앱 메인 루프 지연을 먼저 측정한다.

### 10.2 앱 메인 루프

현재 순서:

1. `bps_get_event(..., 최대 16ms)`
2. GLib main context pump
3. 기본 GLib budget 6ms, 최대 128 callback
4. 이전 pump가 cap에 걸렸을 때만 다음 BPS wait 0ms

parser는 0ms timer로 resume한다. 새 GLib timer/IO가 uncapped pump 직후 준비되면 최대 16ms BPS 대기를 낼 수 있다.

후속 후보:

- loading 중에만 BPS wait를 2~4ms로 축소
- `g_main_context_pending/prepare/query` 기반 ready/timeout 계측
- zero-timer scheduled→dispatch latency 기록
- interaction 중 기존 2ms budget 유지
- 이 결과를 얻은 뒤 pre-FCP parser budget 50~100ms 실험

### 10.3 스타일/레이아웃

Naver 첫 5.546초 계측:

```text
html-parse:        804.742ms, max 506.615ms
script-parse-eval: 629.492ms, max 457.263ms
style-resolve:   1,049.490ms, max 1,026.324ms
layout:            208.488ms, max 205.467ms
render-update:      213.524ms
first-frame proxy: 5.823555s after commit
```

한 번의 style resolve가 약 1.026초를 차지했다. selector JIT가 도움이 될 가능성은 있지만 첫 구간 전체를 5초 줄일 수 있는 단일 해법은 아니다.

Daum 75초 계측은 다음처럼 작은 작업이 매우 많이 반복됐다.

```text
style calls:  5,115
layout calls: 3,015
render update calls: 27,485
```

Naver는 적은 수의 큰 burst, Daum은 많은 incremental update 성격이다. 하나의 전역 cache/coalescing 설정이 양쪽에 반대로 작용한 이유다.

## 11. 화면이 늦게 보이는 앱 측 원인

### 11.1 native loading cover

현재 cover는 WebKit ready push를 받은 뒤 실제 surface ACK가 올 때까지 흰 native layer를 유지한다.

- ACK mismatch/부재 시 500ms 간격 repaint
- 최대 5회 repaint
- 5회 뒤에도 ACK가 없으면 cover를 숨기는 fail-open timeout이 없음

따라서 WebKit FCP와 사용자가 실제로 보는 시간이 달라질 수 있다. B270에서 아래 타임라인을 아직 측정하지 않았다.

```text
NAV_START
COMMIT
loading-ready bind/push
COVER_RETIRE_ARM
surface ACK
COVER_HIDE
system screenshot visible
```

성능 목표는 `loadEvent`만 보면 안 되고 실제 `COVER_HIDE + screenshot`을 포함해야 한다.

### 11.2 주입 JS

현재 asset 크기:

```text
browser-common.js:           7,722 bytes, top frame
input-bridge.js:            17,985 bytes, all frames
browser-integration.js:    228,872 bytes
browser-site-compat.js:      2,289 bytes
```

정상 production split에서 228KB integration bundle은 YouTube top document allowlist에만 들어간다. Naver/Daum은 이 대형 파일을 파싱하지 않는다.

확인할 앱 측 후보:

- `font_preload_script`는 document subtree를 최대 3초 감시한다.
- added node마다 font link용 `querySelectorAll()`을 실행한다.
- `webfont-block=on`이 이미 네트워크 요청을 막으므로 observer가 중복일 수 있다.
- 우선 observer를 head/one-shot으로 제한한 단독 A/B를 한다.
- input bridge all-frame 18KB는 입력 호환성 때문에 즉시 제거하지 않는다. iframe parse 비용 계측 후 lazy child-frame 경로를 검토한다.

## 12. 이미지 경로

현재 deps는 이미 다음 최적화를 포함한다.

- libjpeg-turbo 2.1.5.1
- JPEG NEON SIMD
- pixman ARM NEON
- GLib posix_spawn
- libwebp 1.3.2
- libpng 1.6.43

즉 단순히 JPEG SIMD를 켜는 빠진 스위치는 없다.

현재 설정:

```text
image-async-decode-threshold-kb=256
large-image-async-visible=off
image-decoder-priority-boost=off
jpeg-subsampling-max-level=1
webp-subsampling-max-level=0
fcp-image-admission=off
```

기존 결과:

- 큰 visible image blanket async: 모든 사이트 load 악화
- decoder priority boost: Naver load 약 +2.044초, FCP 약 +0.546초
- 따라서 전역 async/priority는 다시 켜지 않는다.

후속 소스 후보:

1. RenderImage/CSS background/SVG의 실제 표시 크기와 device scale을 decoder에 전달
2. JPEG/WebP를 target-size 기반으로 처음부터 축소 decode
3. animated WebP와 canvas 원본 해상도 계약은 유지
4. visible critical image와 offscreen image queue를 분리
5. encoded size, target size, decoded bytes, queue wait, first-visible을 계측

## 13. 네트워크·캐시·bytecode

QNX flat shared-memory HTTP cache는 `/dev/shmem` file-per-record 구조다.

- cold Naver navigation commit: 약 931ms
- warm commit: 약 320ms
- warm commit은 약 66% 개선됐지만 최종 load는 JS/DOM 지배라 같은 비율로 줄지 않음

각 record read에는 open/read/SHA1 verify가 필요하고 startup namespace scan/stat도 있다. process-memory LRU 또는 index화는 warm visit을 개선할 수 있지만 cold first visit 5초 목표의 1순위는 아니다.

현재 `CachedScriptSourceProvider`는 JSC cached bytecode 저장/복원 override가 없다. URL + ETag/content hash + exact engine version으로 persistent bytecode cache를 연결할 수 있다. 이 역시 warm reload용이며 cold visit에는 효과가 없다.

콘텐츠 필터는 유지한다.

기존 Naver on→off 결과:

```text
requests: +10
FCP: +267ms
loadEvent: +3,054ms
free RAM median: -19MB
```

현재 B270은 보수적으로 알려진 Naver telemetry만 차단한다. 사이트 기능을 깨뜨릴 수 있는 광범위 script 차단을 근거 없이 추가하지 않는다.

## 14. 기존 성능 측정과 5초 목표의 의미

O2 E5/B160 계열 production A/B에서 대략:

```text
Naver FCP:      4.28~4.58s
Naver load:    12.49~12.98s
Daum FCP:       4.389s
Daum load:     10.216s
```

따라서:

- 실제 첫 화면/사용 가능 시점 5초 안쪽은 가능성이 있다.
- 모든 JS/hydration/loadEvent를 5초 안에 끝낸다고 약속할 근거는 없다.
- 현행 B270/E33은 O1 회귀 상태인데 동일 production 기준 성능 측정이 없다.
- 먼저 exact B270/E33 baseline을 새로 측정해야 한다.

측정 지표를 분리한다.

```text
1. navigation start
2. commit
3. DOMContentLoaded
4. WebKit FCP/first-frame proxy
5. surface ACK
6. native cover hide
7. system screenshot에서 실제 content visible
8. first usable/input response
9. native load finished/loadEvent
10. CPU, RSS, free RAM
```

## 15. 기존에 실패하거나 혼합된 실험

다음 결과를 무시하고 다시 전역 default로 켜지 않는다.

| 후보 | 결과 |
|---|---|
| large visible image async | 네 사이트 모두 load 악화 |
| decoder priority boost | Naver 악화, 사이트별 혼합 |
| style frame coalesce | Daum load/FCP/scroll 크게 악화 |
| MessagePort handler coalesce | 네 사이트 load 악화 |
| worker budgets | Naver 개선, Daum/Telegram 악화 |
| style/selector cache 4096/2048 | Naver 약 490ms 개선, Daum 약 1,498ms 악화 |
| prewarm | Naver 약 1.42s 개선, Daum 약 2.48s 악화 |
| RegExp JIT | clean winner 없음, 오래된 Naver 단독에서 악화 |
| DFG | hot arithmetic만 유리, Naver 실페이지 winner 아님 |
| mimalloc | 독립 churn 약 11.38% 개선, 실제 WebProcess ABBA 없음 |

서로 다른 실험의 개선 시간을 더해 예상치를 만들지 않는다.

## 16. 권장 실행 순서

### Phase 0 — 현 상태 고정

1. 세 Git 작업 트리 status/head/remote를 다시 캡처한다.
2. E34 관련 네 파일과 이 문서를 다른 미추적 E31/YouTube 파일과 구분한다.
3. `origin` push 금지 상태를 명시한다.
4. Windows E33 source/build/artifact volume과 SHA를 read-only로 다시 확인한다.

### Phase 1 — E34 초안 안전 수정

1. 모든 host bind를 immutable E34 input named volume로 바꾼다.
2. `rg -n 'type=bind'` 결과가 0건인지 gate에 넣는다.
3. patch/audit/PowerShell normalized SHA를 갱신한다.
4. E34 clean build 정책 외의 코드는 바꾸지 않는다.
5. static parse와 `-ValidateOnly`를 먼저 통과시킨다.

### Phase 2 — E34 clean full build

목표 플래그:

```text
Release
-march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp
-O2 -DNDEBUG -fno-slp-vectorize
-ffunction-sections -fdata-sections
-Wl,--gc-sections -Wl,-z,noexecstack
PGO off
ccache off
```

검증:

- 새 source/build/artifact volume만 사용
- 1,660 compile command
- 8 final link
- compile graph 전체에 O1/O3/LTO/PGO/ccache 없음
- public symbols/NEEDED/softfp ABI 유지
- E7/E8/E17/E26~E33 marker 유지
- E33 parent artifact와 새 E34 artifact SHA가 다름
- full audit manifest와 completion hash 생성

### Phase 3 — 앱 BAR 통합

E34 엔진만으로는 기기 성능을 잴 수 없다. 아직 없는 B271 계열 packager를 별도 작성해야 한다.

- B270 기능/설정/YouTube 호환을 그대로 복제
- 엔진 artifact만 E33→E34로 교체
- 기능 변경을 함께 넣지 않음
- DEBUG부터 package/update-in-place
- DEBUG boot/smoke 전체 PASS 전 RELEASE 금지
- PASS 후 같은 B271 논리 번호와 동일 기능값으로 RELEASE 생성·설치

### Phase 4 — E33 대 E34 성능 A/B

최소 대상:

- Naver cold/warm
- Daum cold/warm
- YouTube watch playback/scroll/fullscreen/native controls
- YouTube Shorts playback/swipe/aspect
- Telegram load/basic interaction

Slack CAPTCHA는 이번 비교 범위가 아니다. CAPTCHA 조작이나 데이터 삭제를 하지 않는다.

순서:

1. pilot ABBA로 계측·자동화 정상 여부 확인
2. winner 후보는 사이트/arm당 accepted run 8개 수준으로 확인
3. production 측정은 heavy telemetry off
4. phase telemetry는 별도 diagnostic run으로 분리
5. 실제 시스템 screenshot을 열어 cover hide 뒤 페이지가 보이는지 판정

E34가 broad winner가 아니면 그 위에 다른 최적화를 쌓지 않는다.

### Phase 5 — 새 PGO

E34 O2+GC winner가 확정된 뒤 현재 소스와 workload로 새 profile을 만든다.

- Naver
- Daum
- YouTube
- Telegram
- scroll/input/playback 대표 경로

E2 old profile을 재사용하지 않는다. PGO-only 단일 축 ABBA로 판단한다.

### Phase 6 — selective JSC IC

다음 순서를 각각 별도 엔진으로 시험한다.

1. call IC only
2. call + GET IC
3. PUT lifetime fix candidate

각 단계에서 YouTube ad→content, GC stress, Naver/Daum hydration, Telegram을 검사한다. PUT/private write를 첫 실험부터 켜지 않는다.

### Phase 7 — 후속 소스 후보

효과/위험 순서:

1. loading-only BPS/GLib scheduling
2. font preload observer 축소
3. cover ACK fail-safe와 실제 visible timeline
4. target-size JPEG/WebP decode
5. adaptive style/selector cache
6. CSS selector JIT ARM32 실험
7. persistent JSC bytecode cache
8. process-memory HTTP LRU
9. mimalloc 실제 WebProcess 격리 ABBA

## 17. 현재 미해결 사항

- B270/E33 exact production Naver/Daum baseline이 없다.
- B270 cover ACK→actual screenshot timeline이 없다.
- E34 초안은 host bind 문제 때문에 실행 불가 상태다.
- E34용 B271 BAR integration wrapper가 없다.
- selective call/GET IC의 실제 실페이지 효과는 아직 측정하지 않았다.
- style 1.026초 stall 내부가 selector matching, invalidation, cascade 중 무엇인지 세부 telemetry가 없다.
- HTML fast path bailout reason telemetry가 없다.
- image decode target size/queue wait telemetry가 없다.
- mimalloc은 독립 probe만 있고 current WebProcess 비교가 없다.
- 기기에 현재 실제로 설치된 build/flavor는 이 진단 세션에서 재확인하지 않았다.

## 18. 참고 코드/문서

앱:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/main.c
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/config/settings.conf
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/docs/CODEX_ANSWERS_NEXT_OPTIMIZATION_20260802.md
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/docs/CODEX_ANSWERS_UNDOCUMENTED_EVIDENCE_20260802.md
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/docs/WPE2444_B130_LOADING_AND_YOUTUBE_STATIC_RESULT_20260725.md
```

엔진 도구:

```text
/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/windows/Run-WPE2444E6QnxMedia.ps1
/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/wpe/qnx-clang17-toolchain.cmake
/Users/zerowoo6/blackberry/dev/BB10Browser_2444/tools/deps/rebuild-appopt-libs.sh
```

공식 upstream 참고:

```text
https://raw.githubusercontent.com/WebKit/WebKit/main/Source/WebCore/html/parser/HTMLParserScheduler.cpp
https://raw.githubusercontent.com/WebKit/WebKit/main/Source/JavaScriptCore/llint/LLIntSlowPaths.cpp
https://raw.githubusercontent.com/WebKit/WebKit/main/Source/WTF/wtf/PlatformEnable.h
```

## 19. 새 세션 시작용 짧은 프롬프트

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44/.codex-worktrees/e28-youtube/docs/WPE2444_B270_E33_PERFORMANCE_HANDOFF_20260826.md를 전부 읽고, bb10-windows-build 절차와 /Users/zerowoo6/blackberry/dev/AGENTS.md, /Users/zerowoo6/blackberry/dev/BB10Browser_2444/AGENTS.md를 따른다. 먼저 세 작업 트리 status와 E33 Windows named volume을 read-only로 재확인한다. E34 초안은 host bind mount가 남아 있으므로 절대 그대로 실행하지 말고 immutable input named volume 방식으로 고친다. GitHub origin에는 push하지 말고, 다른 미추적 파일은 건드리지 않는다. 첫 실행 목표는 E33 동일 소스의 clean O2+function/data sections+gc-sections, PGO off, ccache off E34 단일 축 build와 full audit이다.
```
