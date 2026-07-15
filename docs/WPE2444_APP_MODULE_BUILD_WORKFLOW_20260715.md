# BB10Browser44 앱·모듈·WPE/JSC 빌드 절차

작성일: 2026-07-15

대상: `BB10Browser44` + `BB10Browser_2444`

엔진: WPE WebKit 2.44.4 / JavaScriptCore / QNX ARMv7

목적: 설정 변경부터 앱-only, 의존성 모듈, WPE/JSC 전체 빌드, BAR 설치까지의 재현 가능한 기준을 한 문서에 고정한다.

## 1. 결론부터

현재 생산 경로는 다음과 같다.

```text
Mac에서 소스 수정·커밋
  -> direct Git remote로 Windows 프로젝트 폴더에 push
  -> Windows Docker named volume에서 모듈/WPE/JSC 빌드
  -> Docker 안에서 앱·BB10 backend·process wrapper 컴파일
  -> Windows BB10 NDK의 blackberry-nativepackager로 BAR 생성
  -> Windows USB 경유 rooted installer로 Q20에 설치
```

핵심 규칙은 다섯 가지다.

1. Mac은 소스 편집, Windows는 빌드·패키징·기기 접근을 담당한다.
2. `BB10Browser`, WPE 2.40.5, WPE 2.42.5 프로젝트와 기존 볼륨은 읽거나 수정하지 않는다.
3. Docker 빌드에는 host bind mount를 사용하지 않는다. 소스는 `git archive`/`docker cp`, 빌드 상태는 전용 named volume으로 전달한다.
4. 새 실험은 source/build/ccache/artifact/deps/runtime 볼륨을 전부 새 이름으로 만든다.
5. BAR 생성 시 `-ArtifactVolume`, `-DepsVolume`, `-RuntimeVolume`, `-BuildId`, `-BuildFlavor`를 항상 명시한다.

## 2. 빌드 층과 재빌드 범위

| 변경 대상 | 필요한 작업 | WPE/JSC 재빌드 |
|---|---|---:|
| 기기 공유 `settings.conf`의 기존 knob 값 | 설정 적용 + 필요한 경우 앱 재시작 | 불필요 |
| BAR에 포함되는 기본 `config/settings.conf`만 변경 | 앱/BAR-only | 불필요 |
| `main.c`, `bbutil.c`, `hangul.c`, 아이콘, 필터, JS asset | 앱/BAR-only | 불필요 |
| `wpe-bb10-backend.c`, `wpe-process-env-wrapper.c` | 앱/BAR-only | 불필요 |
| TLS module, CA bundle만 교체 | 격리 TLS 입력 갱신 + 앱/BAR-only | 보통 불필요 |
| GLib, libsoup3, nghttp2, ICU, Cairo, codec 등 DSO | dependency module 빌드 + 앱/BAR 조립 | ABI/feature에 따라 결정 |
| WebCore, WTF, JavaScriptCore, Nicosia, WPE port 소스 | WPE/JSC 전체 빌드 + 앱/BAR 조립 | 필요 |
| JIT/CLoop/DFG, compiler flag, LTO/PGO, ABI 관련 옵션 | clean WPE/JSC 전체 빌드 + 앱/BAR 조립 | 필요 |
| BAR만 다시 서명·BuildId 변경 | 같은 runtime을 재사용하지 말고 새 runtime volume으로 앱/BAR 조립 | 불필요 |

현재 포트에서 JavaScriptCore는 별도 배포 DSO가 아니다. WPE WebKit 빌드 안에서 함께 컴파일되어 최종 `libWPEWebKit-2.0.so.1`에 들어가므로 JSC 소스나 JIT 변경은 앱-only로 처리할 수 없다.

## 3. 경로와 저장소 역할

### 3.1 Mac 편집 저장소

```text
/Users/zerowoo6/blackberry/dev/BB10Browser44
/Users/zerowoo6/blackberry/dev/BB10Browser_2444
```

### 3.2 Windows 빌드 저장소

```text
C:\bb10dev\BB10Browser44
C:\bb10dev\BB10Browser_2444
```

Windows 접속:

```text
기본(Tailscale): WOOSIK@100.120.185.56
LAN 폴백:        WOOSIK@192.168.0.9
Mac SSH key:     /Users/zerowoo6/blackberry/dev/bb10_build_ed25519
```

2026-07-15 검증에서 Tailscale 주소는 timeout, LAN 주소만 동작했다. 명령을 실행하기 전에
어느 주소가 살아 있는지 확인하고, 아래 예시의 주소는 실제 사용 주소로 치환한다.
git remote는 두 개가 등록돼 있다: `win`(Tailscale), `winlan`(LAN). Tailscale이 죽어 있으면
`git push winlan main`을 사용한다.

기기 접속은 Windows에서만 한다.

```text
root@169.254.0.1
PuTTY tools: C:\bb10dev\bb10ssh\putty
PPK:          C:\bb10dev\bb10ssh\private.ppk
```

### 3.3 현재 확인된 Git 기준

2026-07-15 작성 시점에 Mac과 Windows HEAD가 일치했다.

```text
BB10Browser44:    197d8eb16c709b7946c3e2ab264349f61eb3609c
BB10Browser_2444: 47dd414a2bad2901b548bff183673f7260a6bc9f
```

`BB10Browser44`의 `197d8eb`은 문서만 바꾼 커밋이다. 마지막 B56/B57 앱 바이너리의 소스 커밋 `1011f191...`과 실행 코드는 동일하다.

## 4. 실제 권위가 있는 빌드 파일

### 앱/BAR

```text
BB10Browser44/tools/windows/Build-WPE2444Bar.ps1
BB10Browser44/tools/windows/Audit-WPE2444Bar.ps1
BB10Browser44/tools/runtime/assemble-runtime.sh
BB10Browser44/tools/windows/Install-Rooted.ps1
BB10Browser44/bar-descriptor.xml
```

현재 생산 앱은 Momentics `Makefile/common.mk`로 컴파일하지 않는다. 해당 파일은 초기 Core Native scaffold/reference이고, 실제 앱·backend·wrapper 컴파일은 `assemble-runtime.sh`가 담당한다.

### dependency modules

```text
BB10Browser_2444/tools/deps/build-http2-stack.sh
BB10Browser_2444/tools/deps/build-wpe-deps-stack.sh
BB10Browser_2444/tools/deps/rebuild-appopt-libs.sh
BB10Browser_2444/tools/deps/verify-appopt-libs.sh
BB10Browser_2444/tools/windows/Run-AppOptDepsRebuild.ps1
```

### WPE/JSC

```text
BB10Browser_2444/tools/wpe/build-wpe2444-bootstrap.sh
BB10Browser_2444/tools/wpe/qnx-clang17-toolchain.cmake
BB10Browser_2444/tools/clang17/qnx-clang17-driver.sh
BB10Browser_2444/tools/windows/Run-WPE2444P4Experiment.ps1
BB10Browser_2444/tools/windows/Compare-WPE2444P4Abi.ps1
BB10Browser_2444/tools/windows/Resume-WPE2444IntegratedValidation.ps1
BB10Browser_2444/tools/windows/Assert-NoBind.ps1
```

## 5. 툴체인 경계

### 5.1 WPE/JSC

```text
Builder image: bb10browser-clang17-qnx:2444-r1
Frontend:      Clang/LLVM 17.0.6
Target triple: arm-unknown-nto-qnx8.0.0eabi
Sysroot:       QNX 8 ARM / BB10
Link driver:   QNX GCC 9.3
C++ headers/runtime: 같은 GCC 9.3 계열 libstdc++
```

Clang은 C/C++20 소스를 object로 만들고, 최종 링크는 QNX GCC 9.3 driver와 QNX runtime이 담당한다. Clang 17만 단독으로 쓰는 빌드가 아니다.

현재 통합 엔진 플래그:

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

`-fno-slp-vectorize`는 QNX malloc의 8-byte 정렬과 Clang의 16-byte NEON store 사이에서 발생한 SIGBUS 재발을 막는 correctness 조건이다. 제거하면 안 된다.

### 5.2 앱·backend·wrapper

`assemble-runtime.sh`는 다음 compiler를 직접 쓴다.

```text
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-gcc  # GCC 9.3
```

공통 ARM 플래그:

```text
-O2 -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp -fPIC
```

- Release 앱: `-DNDEBUG`, 마지막에 `strip --strip-unneeded`
- Debug 앱: `-g`, 앱 binary는 strip하지 않음
- 두 flavor 모두 WPE runtime DSO는 BAR staging 사본만 strip
- unstripped WPE DSO는 artifact volume에 보존

Debug flavor도 BB10 development mode package가 아니다. 앱 ID와 이름, 아이콘, debug symbol 정책만 분리하고 `Audit-WPE2444Bar.ps1`가 `Application-Development-Mode: false`와 `testRel_` package ID를 강제한다.

## 6. Docker 격리 규칙

### 6.1 금지

다음 형태는 사용하지 않는다.

```powershell
docker run -v C:\bb10dev\BB10Browser_2444:/project ...
docker run --mount type=bind,src=C:\...,dst=/project ...
```

### 6.2 허용

```text
host source -> git archive 또는 임시 copy stage -> docker cp -> /project
빌드 입출력 -> Docker named volume
최종 export -> docker cp
```

컨테이너를 시작하기 전에 반드시 확인한다.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass `
  -File C:\bb10dev\BB10Browser_2444\tools\windows\Assert-NoBind.ps1 `
  -Container <container-name>
```

`No bind mounts: <container-name>`가 나오지 않으면 빌드하지 않는다.

### 6.3 새 실험의 볼륨 세트

예를 들어 `p234-scroll-r2`라면 다음을 모두 별도로 만든다.

```text
bb10browser-2444-source-p234-scroll-r2
bb10browser-2444-build-p234-scroll-r2
bb10browser-2444-ccache-p234-scroll-r2
bb10browser-2444-artifacts-p234-scroll-r2
bb10browser-2444-deps-p234-scroll-r2
bb10browser44-runtime-bXX-p234-scroll-release-r2
bb10browser44-runtime-bYY-p234-scroll-debug-r2
```

원본 volume은 clone container에 read-only로만 마운트한다. compiler container에는 새 writable volume만 준다. build/ccache/artifact/runtime volume이 이미 비어 있지 않으면 이어 쓰지 말고 새 revision 이름을 만든다.

## 7. Mac에서 Windows로 소스 전달

앱과 엔진 저장소 각각 수행한다.

```bash
cd /Users/zerowoo6/blackberry/dev/BB10Browser44
git status
git push win main      # Tailscale 죽어 있으면: git push winlan main

cd /Users/zerowoo6/blackberry/dev/BB10Browser_2444
git status
git push win main      # Tailscale 죽어 있으면: git push winlan main
```

remote는 direct Windows worktree다.

```text
BB10Browser44    -> WOOSIK@100.120.185.56:C:/bb10dev/BB10Browser44
BB10Browser_2444 -> WOOSIK@100.120.185.56:C:/bb10dev/BB10Browser_2444
```

빌드 전 확인:

```bash
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 \
  -o IdentitiesOnly=yes WOOSIK@100.120.185.56 \
  'git -C C:\bb10dev\BB10Browser44 rev-parse HEAD && git -C C:\bb10dev\BB10Browser_2444 rev-parse HEAD'
```

중요: `Build-WPE2444Bar.ps1`는 `git archive HEAD`만 컨테이너에 복사한다. untracked 파일과 커밋하지 않은 수정은 BAR에 들어가지 않는다. 앱 코드나 asset 변경은 반드시 커밋 후 push한다.

## 8. 빌드 없이 설정만 바꾸는 경우

기기 공유 설정은 BAR 내부 기본값보다 우선한다.

```text
/accounts/1000/shared/misc/BB10Browser44/settings.conf
```

전체 profile 적용 예:

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\device\Apply-AppOptSettings.ps1 `
  -Profile p1-optimized `
  -Device 169.254.0.1
```

개별 helper:

```text
Set-FrameRate.ps1
Set-MemoryGuard.ps1
Set-TextureBudget.ps1
```

각 script의 `restart_required` 출력을 따른다. 컴파일된 knob 자체가 없는 경우에는 설정 파일만 추가해도 효과가 없으며, 해당 knob가 앱 코드인지 WPE 코드인지 먼저 확인해야 한다.

## 9. 앱-only / BAR 빌드

### 9.1 현재 재사용할 엔진 기준

최종 P234 엔진:

```text
Artifact volume: bb10browser-2444-artifacts-p234-integrated-r1
Deps volume:     bb10browser-2444-deps-p234-integrated-r1
Unstripped WPE SHA-256:
6d3535109e5564544d6862f392fd5509055ec5e5ea6387b22bae9b78f17ed764
```

현재까지 이 엔진을 사용한 검증된 BAR:

| BAR | app commit | BuildId | flavor | runtime volume |
|---|---|---:|---|---|
| B54 P234 Final | `d1d492e...` | 44 | Release | `bb10browser44-runtime-b54-p234-final-release-r1` |
| B55 P234 Final | `d1d492e...` | 45 | Debug | `bb10browser44-runtime-b55-p234-final-debug-r1` |
| B56 Progressive | `1011f191...` | 46 | Release | `bb10browser44-runtime-b56-progressive-release-r1` |
| B57 Progressive | `1011f191...` | 47 | Debug | `bb10browser44-runtime-b57-progressive-debug-r1` |

B54~B57의 stripped engine SHA-256은 모두 다음으로 동일하다.

```text
966f886d436c6c9f66f5b9cac572733870bdae1ac0820b66fd67f2c30ef250a3
```

### 9.2 사전 조건

```powershell
docker version
docker image inspect bb10browser-clang17-qnx:2444-r1
docker volume inspect bb10browser-2444-toolchain-r1
docker volume inspect bb10browser-2444-artifacts-p234-integrated-r1
docker volume inspect bb10browser-2444-deps-p234-integrated-r1
Test-Path C:\bb10dev\BB10Browser44-Inputs\TLS-OpenSSL11-r1\SHA256SUMS.txt
```

2026-07-15 마지막 read-only 확인에서는 Windows Git HEAD는 일치했으나 Docker Desktop Linux engine이 정지되어 있었다. 다음 빌드 전 Docker Desktop을 시작하고 위 검사를 다시 통과시켜야 한다.

### 9.3 Release 예시

아래 B58/BuildId 48은 예시다. 실제로는 기존 BAR·BuildId·runtime volume과 겹치지 않는 다음 번호를 선택한다.

```powershell
Set-Location C:\bb10dev\BB10Browser44

powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Build-WPE2444Bar.ps1 `
  -ArtifactVolume bb10browser-2444-artifacts-p234-integrated-r1 `
  -DepsVolume bb10browser-2444-deps-p234-integrated-r1 `
  -RuntimeVolume bb10browser44-runtime-b58-app-release-r1 `
  -ContainerName bb10browser44-b58-app-release-assemble-r1 `
  -OutputBar BB10Browser44-WPE2444-B58-App-Release-Rooted.bar `
  -BuildId 48 `
  -BuildFlavor Release
```

### 9.4 Debug 예시

```powershell
Set-Location C:\bb10dev\BB10Browser44

powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Build-WPE2444Bar.ps1 `
  -ArtifactVolume bb10browser-2444-artifacts-p234-integrated-r1 `
  -DepsVolume bb10browser-2444-deps-p234-integrated-r1 `
  -RuntimeVolume bb10browser44-runtime-b59-app-debug-r1 `
  -ContainerName bb10browser44-b59-app-debug-assemble-r1 `
  -OutputBar BB10Browser44-WPE2444-B59-App-Debug-Rooted.bar `
  -BuildId 49 `
  -BuildFlavor Debug
```

### 9.5 스크립트가 자동으로 하는 일

1. artifact/deps/TLS 입력 존재 확인
2. 빈 runtime volume 확인
3. `git archive HEAD`로 tracked 앱 소스만 준비
4. `docker cp`로 `/project` 전달
5. bind mount가 없는지 inspect
6. 앱, BB10 WPE backend, process wrapper 컴파일
7. dependency DSO와 engine/process 실행 파일을 runtime으로 조립
8. staging용 WPE DSO strip, unstripped artifact는 보존
9. TLS module/OpenSSL 1.1/CA bundle과 `settings.conf` 추가
10. runtime SHA-256 manifest와 provenance 생성
11. `blackberry-nativepackager`로 non-devmode BAR 생성
12. ELF dependency closure와 BAR manifest 자동 감사

### 9.6 ArtifactVolume/DepsVolume은 필수 인자다 (2026-07-15부터)

과거에는 기본값이 역사적 P3 volume이라 인자를 생략하면 과거 엔진을 조용히 재포장했다.
2026-07-15에 `Build-WPE2444Bar.ps1`에서 기본값을 제거했다: `-ArtifactVolume`과 `-DepsVolume`을
생략하면 스크립트가 즉시 throw한다. `Export-WPE2444Artifacts.ps1`도 같은 이유로
`-ArtifactVolume`이 필수다.

## 10. TLS 입력

일반 BAR 빌드는 다음 격리 입력만 읽는다.

```text
C:\bb10dev\BB10Browser44-Inputs\TLS-OpenSSL11-r1
```

필수 파일:

```text
lib\gio\modules\libgioopenssl.so
lib\libssl.so.1.1
lib\libcrypto.so.1.1
lib\libintl.so.1
cacert.pem
SHA256SUMS.txt
```

초기에는 `Prepare-WPE2444TlsInputs.ps1`가 승인된 기존 runtime을 read-only source로 사용해 이 폴더로 복사했다. 정상 앱 빌드 때마다 2.42.5 프로젝트를 다시 읽지 않는다. 입력을 갱신할 때는 새 `TLS-...-rN` 폴더를 만들고 manifest/hash를 다시 생성하며 기존 폴더를 덮어쓰지 않는다.

## 11. dependency module 빌드

### 11.1 현재 HTTP stack

| 모듈 | 버전/상태 |
|---|---|
| ICU | 66.1 |
| libffi | 3.4.6 |
| GLib/GIO | 2.74.7 |
| SQLite | 3.45.3 |
| libxml2 | 2.10.4 |
| libpsl | 0.21.5 |
| nghttp2 | 1.52.0 |
| libsoup | 3.4.4 / Soup3 |
| HTTP/2 | 활성, libsoup NEEDED에서 nghttp2 검사 |
| Brotli | 현재 비활성 (`-Dbrotli=disabled`) |

검증된 B54 runtime의 실제 SONAME에는 `libsoup-3.0.so.0`, `libnghttp2.so.38`, `libsqlite3.so.8`이 들어 있다.

### 11.2 현재 WPE 공통 dependency

```text
expat 2.6.2
FreeType 2.13.2
Fontconfig 2.14.2
HarfBuzz 2.7.4
Pixman 0.42.2
Cairo 1.16.0
libjpeg-turbo 2.1.5.1
libpng 1.6.43
libwebp 1.3.2
libxslt 1.1.39
libgpg-error 1.47
libgcrypt 1.10.3
libtasn1 4.19.0
libepoxy 1.5.10
libwpe 1.14.1
```

### 11.3 app-optimization module rebuild

**주의: 이 묶음(b11, 2026-07-13 실측)은 초기 로딩에서 이득이 0이었다** — FCP/load 모두
비개선(오히려 FCP 4.2% 느림). 재시도한다면 로딩이 아니라 스크롤/래스터/디코딩 특화
가설과 그에 맞는 측정으로만 한다. `docs/APPOPT_2444_RESULTS_20260713.md` 참조.

현재 준비된 목적형 rebuild는 다음 세 항목이다.

```text
Pixman ARM NEON
libjpeg-turbo ARM SIMD
GLib QNX posix_spawn
```

새 target volume을 지정한 예:

```powershell
Set-Location C:\bb10dev\BB10Browser_2444

powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Run-AppOptDepsRebuild.ps1 `
  -Jobs 8 `
  -SourceVolume bb10browser-2444-deps-p234-integrated-r1 `
  -TargetVolume bb10browser-2444-deps-appopt-r2

powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Run-AppOptDepsRebuild.ps1 `
  -Jobs 8 `
  -SourceVolume bb10browser-2444-deps-p234-integrated-r1 `
  -TargetVolume bb10browser-2444-deps-appopt-r2 `
  -VerifyOnly
```

주의: target volume은 새롭거나 script의 올바른 clone marker가 있어야 한다. 이미 다른 parent에서 복제된 volume을 재사용하지 않는다.

검증 gate:

```text
기존/신규 SONAME 동일
신규 SHA-256이 실제로 변경됨
Pixman/JPEG NEON ARM attribute와 실제 symbol 확인
GLib가 posix_spawn undefined symbol/JUMP_SLOT을 가짐
WPE2444_APPOPT_LIBS_VERIFY_OK
```

### 11.4 전체 dependency bootstrap runner의 성격

다음 runner는 초기 `deps-r1` bootstrap용이며 대상 volume 이름을 하드코딩한다.

```text
Run-HTTP2DepsBuild.ps1
Run-WPEDepsBuild.ps1
```

최종 검증 volume에 그대로 실행하지 않는다. 새 dependency 계열을 만들 때는 runner에 `SourceVolume/TargetVolume/Revision` 인자를 추가하거나 새 실험 전용 runner를 만든 뒤 새 volume만 writable로 마운트한다.

또한 dependency script는 이미 설치된 `.so`를 marker로 보고 `Already installed` 처리하는 부분이 많다. 기존 volume을 단순 clone한 뒤 script를 다시 실행했다고 해서 대상 module이 재빌드되었다고 간주하면 안 된다. 목적형 rebuild script가 명시적으로 이전 output/build directory를 제거하고, 전후 SHA가 달라졌음을 검증해야 한다.

### 11.5 dependency만 바꾼 뒤 WPE를 다시 빌드해야 하는 기준

| 변경 | 처리 기준 |
|---|---|
| 같은 SONAME/ABI의 내부 최적화 | 새 deps volume으로 앱/BAR-only A/B 가능 |
| NEEDED closure 추가/삭제 | BAR audit 후 기기 smoke 필수 |
| header/API/compile feature 변경 | WPE configure부터 clean rebuild 권장 |
| ICU/GLib/libsoup major 또는 ABI 변경 | WPE/JSC 전체 rebuild 필수 |
| libwpe/backend ABI 변경 | WPE/JSC + backend + 앱 전체 rebuild 필수 |

### 11.6 Brotli를 넣는 경우

**착수 조건**: 네트워크(전송량)가 병목으로 실측될 때만. naver/pstatic은 br을 서빙하므로
text asset 전송량 ~15-20% 절감 후보이지만, Krait에서 br 디코드가 gzip보다 느리므로
순효과는 A/B로만 판정한다. 2026-07-15 기준 착수 근거 없음 — 후보로만 유지.

현재 빌드는 Brotli가 적용되지 않았다. `libsoup 3 + nghttp2`는 활성이나 `build-http2-stack.sh`가 libsoup에 `-Dbrotli=disabled`를 전달하고, FreeType도 `--without-brotli`로 빌드한다.

HTTP Content-Encoding Brotli를 활성화하려면:

1. Brotli source/version/hash를 고정한다.
2. QNX ARM `libbrotlicommon`/`libbrotlidec`를 새 deps volume에 빌드한다.
3. libsoup를 `brotli=enabled`로 clean rebuild한다.
4. pkg-config, SONAME, `readelf -d`, 실제 `Content-Encoding: br` 응답을 검증한다.
5. 새 dependency closure로 앱/BAR를 조립한다.
6. ABI가 같더라도 production 채택 전에는 WPE configure 재실행 또는 최소한 동일 엔진 BAR A/B와 장치 HTTPS smoke를 수행한다.

기존 P234 deps volume을 덮어쓰지 않는다.

## 12. WPE/JSC 전체 빌드

### 12.1 초기 bootstrap 순서

완전히 새 환경을 복구할 때의 순서다.

```powershell
Set-Location C:\bb10dev\BB10Browser_2444

.\tools\windows\Build-Clang17Image.ps1
.\tools\windows\Initialize-2444Volumes.ps1
.\tools\windows\Run-Clang17QnxSmoke.ps1
.\tools\windows\Seed-WPE2444Source.ps1
.\tools\windows\Run-HTTP2DepsBuild.ps1 -Jobs 8
.\tools\windows\Run-WPEDepsBuild.ps1 -Jobs 8
```

`Seed-WPE2444Source.ps1`가 고정하는 upstream:

```text
URL: https://wpewebkit.org/releases/wpewebkit-2.44.4.tar.xz
SHA-256: cd6042c63a6f883cc1586e5cea94e846aaaee6a864c14988e8af4ef4f362ba3b
```

위 초기 scripts는 `source-r1`, `deps-r1` 등 기존 이름을 사용하므로 이미 완성된 현재 환경에서는 재실행하지 않는다. 새 복구/실험에는 revision을 분리한 runner가 필요하다.

### 12.2 현재 통합 P234를 만든 명령

역사적 재현 명령은 다음이다.

```powershell
Set-Location C:\bb10dev\BB10Browser_2444
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Run-WPE2444P4Experiment.ps1 `
  -Profile Integrated `
  -Jobs 8
```

이 profile은 P2 memory + P3 network/cache + P4 gc-sections/tune을 한 번의 clean WPE/JSC 빌드에 누적했다.

하지만 runner는 다음 target을 하드코딩한 one-shot script다.

```text
bb10browser-2444-source-p234-integrated-r1
bb10browser-2444-build-p234-integrated-r1
bb10browser-2444-ccache-p234-integrated-r1
bb10browser-2444-artifacts-p234-integrated-r1
bb10browser-2444-deps-p234-integrated-r1
```

이 볼륨들은 이미 채워져 있으므로 위 명령을 지금 그대로 재실행하면 안 된다. 새 WPE/WebCore/JSC 변경은 `r2` 이상의 별도 slug와 볼륨 세트를 쓰도록 runner를 먼저 parameterize한다.

### 12.3 새 엔진 revision의 안전한 방식

1. parent source와 deps volume을 확정하고 SHA/clone marker를 기록한다.
2. parent는 read-only로 mount한 짧은 clone container에서 새 source/deps volume으로 복사한다.
3. build/ccache/artifact volume은 완전히 빈 상태로 만든다.
4. 새 patch를 source volume에 적용하되 marker가 정확히 한 번 들어갔는지 검사한다.
5. compiler container에는 새 writable volume만 mount한다.
6. `BB10_JOBS=8`로 clean configure/build/install한다.
7. 성공 marker, ABI, ARM attribute, dependency closure, SHA manifest를 모두 확인한다.
8. 새 artifact/deps volume을 명시해 Release/Debug BAR를 각각 새 runtime volume으로 조립한다.

compiler flag, JIT, allocator, WTF/JSC, WebCore/Nicosia 변경은 ccache가 있더라도 빈 build volume에서 configure부터 다시 수행한다.

### 12.4 현재 엔진 기능 profile

```text
ENABLE_JIT=ON
ENABLE_PERIODIC_MEMORY_MONITOR=ON   # P2가 추가. footprint/monitor/kill은 runtime opt-in (기본 off)
ENABLE_DFG_JIT=ON
ENABLE_FTL_JIT=OFF
ENABLE_C_LOOP=OFF
ENABLE_WEBASSEMBLY=OFF
USE_SYSTEM_MALLOC=ON
USE_SOUP2=OFF            # Soup3
ENABLE_SERVICE_WORKER=OFF
ENABLE_VIDEO=OFF
ENABLE_WEB_AUDIO=OFF
ENABLE_WEBGL=OFF
ENABLE_GPU_PROCESS=OFF
USE_GBM=OFF
USE_LIBDRM=OFF
```

QNX JIT에는 OfflineASM/ARM/QNX runtime path와 instruction-cache flush patch가 포함된다. P5 PGO는 QNX용 LLVM profile runtime 부재로 production build에 포함되지 않는다.

### 12.5 성공 조건

통합 P234 reference build는 `5771/5771` compile 후 link/install까지 완료했다. 미래 source에서는 target 수가 달라질 수 있으므로 숫자만 성공 판정으로 쓰지 않는다.

필수 end marker:

```text
WPE2444_P2_MEMORY_BINARY_OK
WPE2444_P3_NETWORK_CACHE_BINARY_OK
WPE2444_P4_GC_SECTIONS_BINARY_OK
WPE2444_P4_TUNE_CPU_BINARY_OK
WPE2444_P234_INTEGRATED_BINARY_OK
WPE2444_RELEASE60_JIT_BINARY_OK
WPE2444_BOOTSTRAP_OK
```

필수 산출물:

```text
install/lib/libWPEWebKit-2.0.so.1.3.5
install/libexec/wpe-webkit-2.0/WPEWebProcess
install/libexec/wpe-webkit-2.0/WPENetworkProcess
install-sha256.txt
P2_MEMORY_BUILD_MANIFEST.txt
P3_NETWORK_CACHE_BUILD_MANIFEST.txt
P234_INTEGRATED_BUILD_MANIFEST.txt
p4-abi-comparison.txt
p4-tune-cc1.txt
release60-jit-arm-attributes.txt
```

P4 ABI gate는 baseline과 candidate의 `SONAME/NEEDED` 및 defined dynamic exports diff가 모두 0이어야 한다.

## 13. runtime/BAR 구성

검증된 B54 runtime의 주요 구성은 다음과 같다.

```text
BB10Browser44                         # 앱 entry
lib/libWPEWebKit-2.0.so.1            # stripped runtime engine
lib/libWPEBackend-bb10.so             # Screen/EGL backend
lib/libsoup-3.0.so.0
lib/libnghttp2.so.38
lib/libglib-2.0.so.0 / libgio-2.0.so.0
lib/libicu*.so.66
lib/libcairo.so.11602 / libpixman-1.so.42
lib/libjpeg.so.8 / libpng16.so.16 / libwebp*.so
lib/libwpe-1.0.so.1
lib/libssl.so.1.1 / libcrypto.so.1.1
lib/cacert.pem
libexec/wpe-webkit-2.0/WPEWebProcess(.bin)
libexec/wpe-webkit-2.0/WPENetworkProcess(.bin)
data/settings.conf
lib/build-provenance/*
```

`assemble-runtime.sh`는 deps volume의 실제 `.so` 파일을 SONAME 이름으로 복사하고, QNX zlib/libstdc++/libgcc, engine artifact, wrappers/backend/app을 합친다. BAR 감사는 staging과 BB10 system library를 기준으로 모든 DT_NEEDED edge를 닫는다.

## 14. BAR 감사와 provenance

`Build-WPE2444Bar.ps1`가 마지막에 자동 실행하지만 필요하면 별도 재검사할 수 있다.

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Audit-WPE2444Bar.ps1 `
  -BarRel <bar-file> `
  -StagingDir <staging-directory>
```

통과 조건:

```text
AUDIT_OK
ELF dependency missing=0
BAR entry=native/BB10Browser44
Application-Development-Mode=false
Package-Id=testRel_...
launcher/berrybrowser-wpe entry 없음
```

각 BAR 옆의 다음 파일을 보존한다.

```text
<bar-file>.provenance.json
```

여기에는 app commit, BuildId, artifact/deps/runtime volume, TLS manifest hash, flavor, BAR/engine/settings/entry SHA-256이 들어 있다. volume 이름만으로 build provenance를 판단하지 않는다.

## 15. rooted Q20 설치

BAR 생성은 설치가 아니다. 기기가 Windows USB에 연결된 뒤 별도 수행한다.

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Install-Rooted.ps1 `
  -BarRel <bar-file> `
  -DeviceHost 169.254.0.1
```

이 script는:

```text
PSCP로 BAR를 /var/android에 복사
sud_install_package_2 -T 180 실행
/pps/system/installer/upd/current/job.<bar> 확인
```

성공 기준은 installer job의 `progress::100`, `result::success`다. Developer Mode에 의존하는 `blackberry-deploy -installApp`를 사용하지 않는다.

설치 후 최소 검증:

1. 올바른 Release/Debug package ID인지 확인
2. 기기 `/apps/.../native/lib/libWPEWebKit-2.0.so.1` hash/cksum을 staging과 대조
3. `BB10Browser44`, `WPEWebProcess`, `WPENetworkProcess`가 예상대로 실행되는지 확인
4. HTTPS/CA, 네이버 FCP/loadEvent, 터치/스크롤, 종료 후 잔존 process 확인
5. **정량 스크롤 gate (2026-07-15 회귀의 교훈 — load 지표만 보면 스크롤 tail 회귀가 통과한다)**:
   `tools/device/profiles/scroll-diag-baseline.conf` 적용 → 동일 페이지에서 세로 드래그 3회 →
   로그 회수 후 `tools/device/analyze-scroll-diag.py` 실행 → **loaded 층의 paint p95 / swap p95**를
   last-good 표와 비교. 30% 이상 악화 시 해당 BAR은 실패로 기록한다.
   last-good (2026-07-15, B56/P234): loaded paint med/p95 = 20/35, swap p95/max = 28/63
   (참고: b35/retention-v7-era loaded swap은 18/19 — fence/drain 복원 시 이 수준이 목표)
   **loading 층과 mixed 값으로는 gate 판정하지 않는다** — progressive first-paint 때문에
   loading 층은 구조적으로 2배 느리다.

문제 발생 시 rollback (last-good BAR):

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass `
  -File .\tools\windows\Install-Rooted.ps1 `
  -BarRel BB10Browser44-WPE2444-B54-P234-Final-Release-Rooted.bar `
  -DeviceHost 169.254.0.1
```
(B54 = P234 엔진 + progressive 이전 앱. progressive 유무 A/B 겸용)

## 16. 비용 기준 선택표

| 상황 | 선택 | 상대 비용 |
|---|---|---:|
| 기존 knob A/B | 설정만 적용 | 매우 낮음 |
| 앱 UI/input/navigation/logging 수정 | 앱-only + BAR | 낮음 |
| backend/wrapper 환경 수정 | 앱-only + BAR | 낮음 |
| 같은 ABI dependency 최적화 | module build + BAR | 중간 |
| Soup/GLib/ICU feature/ABI 변경 | modules + clean WPE/JSC + BAR | 높음 |
| WebCore/Nicosia/JSC/JIT 수정 | clean WPE/JSC + BAR | 매우 높음 |
| PGO | compiler-rt 포팅 + 계측 빌드 + 실기기 학습 + 재빌드 | 현재 차단 |

## 17. 실패 복구 규칙

### Docker daemon 오류

```text
failed to connect to the docker API at npipe:////./pipe/dockerDesktopLinuxEngine
```

컴파일 실패가 아니라 Docker Desktop Linux engine이 꺼진 상태다. source나 volume을 손대지 말고 Docker Desktop 상태부터 복구한다.

### 컨테이너 이름 충돌

runner가 `Unexpected existing container`로 멈추면 즉시 삭제하지 않는다. 먼저 `docker inspect`, `docker logs`, 종료 코드, mount를 확인한다. 완료/실패 증거를 회수한 뒤 같은 실험을 재개할지 새 revision으로 갈지 결정한다.

### volume이 비어 있지 않음

검증된 volume을 청소해서 재사용하지 않는다. 새 `rN` 이름을 만든다. 기존 artifact와 unstripped DSO는 rollback과 symbolization을 위해 보존한다.

### CPU 사용률만 높은 상태

Docker Desktop/vmmem CPU가 높다는 사실은 빌드 성공 증거가 아니다. build log의 마지막 Ninja target, process tree, container exit, end marker, install tree를 확인한다.

### artifact export helper 주의

`Export-WPE2444Artifacts.ps1`는 초기 `bb10browser-2444-artifacts-r1`을 하드코딩한다. P234나 미래 artifact를 export할 때 그대로 쓰지 말고 `ArtifactVolume` parameter를 추가하거나 해당 volume을 read-only mount한 전용 export container를 사용한다.

### 과거 project 보호

일반 빌드에서 다음 경로/volume을 source, parent, writable mount로 사용하지 않는다.

```text
/Users/zerowoo6/blackberry/dev/BB10Browser
/Users/zerowoo6/blackberry/dev/WPE_42
C:\bb10dev\BB10Browser
C:\bb10dev\berrybrowser-wpe
2.40.5/2.42.5 관련 Docker volume/container
```

이미 격리된 TLS input처럼 provenance가 확정된 복사본만 사용한다.

## 18. 최종 체크리스트

### 빌드 전

- [ ] Mac 변경이 commit됨
- [ ] app/engine을 각각 `win`에 push함
- [ ] Mac/Windows HEAD 일치
- [ ] Docker Linux engine 정상
- [ ] 새 실험 이름과 BuildId가 기존 것과 겹치지 않음
- [ ] 새 writable volume이 비어 있음
- [ ] 2.40.5/2.42.5 경로를 사용하지 않음
- [ ] bind mount가 없음

### 엔진/모듈 후

- [ ] build/install exit code 0
- [ ] 성공 marker 확인
- [ ] source/deps manifest와 SHA 보존
- [ ] ARMv7/Thumb/NEON/softfp attribute 확인
- [ ] JIT/DFG/CLoop CMake gate 확인
- [ ] ABI/SONAME/NEEDED/export gate 확인
- [ ] unstripped artifact 보존

### BAR 후

- [ ] 명시한 artifact/deps/runtime volume이 provenance와 일치
- [ ] Release/Debug flavor와 ID/icon 분리
- [ ] devmode false
- [ ] dependency missing 0
- [ ] BAR/engine/settings/entry SHA 보존
- [ ] rooted installer `progress::100`, `result::success`
- [ ] 기기 engine checksum 대조

## 18.5 관련 문서

- 성능 회귀 의심 시: `WPE2444_P0_P5_SCROLL_REGRESSION_ANALYSIS_20260715.md` +
  층화 재검증 `WPE2444_STRATIFICATION_RESULTS_20260715.md` (측정 층화·A/B 절차)
- 스크롤 gate 도구: `tools/device/analyze-scroll-diag.py`
- A/B 프로필: `tools/device/profiles/scroll-diag-*.conf`

## 19. 현재 기준에서 다음 빌드를 할 때의 권장 선택

- 앱 코드만 바뀌었으면 P234 engine/deps를 명시한 새 B번호의 app-only Release/Debug BAR를 만든다.
- dependency 최적화는 P234 deps를 read-only parent로 한 새 target volume에서만 수행한다.
- WebCore/JSC/compositor를 다시 고치면 `p234-integrated-r1`을 덮어쓰지 말고 새 source/build/ccache/artifact/deps `r2` 계열에서 `-Jobs 8` clean build한다.
- Brotli는 현재 꺼져 있으므로 적용했다고 기록하지 않는다. 별도 dependency 실험으로 추가하고 HTTP `br` 응답까지 검증한다.
- 최종 BAR 조립 때 `Build-WPE2444Bar.ps1` 기본 artifact/deps 값은 사용하지 않는다.
