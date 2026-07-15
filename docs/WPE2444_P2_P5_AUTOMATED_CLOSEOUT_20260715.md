# WPE 2.44.4 P2-P5 자동 작업 종료 보고서

작성일: 2026-07-15  
대상 앱: `BB10Browser44`  
대상 엔진: WPE WebKit 2.44.4 / JavaScriptCore / QNX ARMv7

## 1. 최종 결론

- P2, P3, P4 변경은 하나의 clean WPE/JSC 빌드에 누적했다.
- P2 메모리 관측 경로는 통합 엔진에서도 정상 동작한다.
- P3 연결 수와 RAM cache override는 엔진에 runtime knob로 들어갔지만, 자동 A/B 결과가 기본값 승격 기준을 충족하지 못해 최종 `settings.conf`에는 넣지 않았다.
- P4 `--gc-sections`와 `cortex-a15` tune은 ABI를 바꾸지 않았고, unstripped WPE DSO를 9.20% 줄였으며 자동 로딩 측정에서 의미 있는 열화를 만들지 않았다. 최종 엔진에 유지했다.
- P5 PGO는 현재 혼합 Clang 17/QNX GCC 툴체인에 QNX용 LLVM profile runtime이 없어 제외했다. PGO 바이너리를 만들거나 기본값으로 가장하지 않았다.
- 최종 Release와 Debug BAR는 정확히 같은 통합 WPE 엔진을 사용한다.
- 2.40.5와 2.42.5 프로젝트, 컨테이너, 볼륨, 산출물은 사용하거나 수정하지 않았다.

## 2. 소스와 격리 기준

### 소스 커밋

- 통합 엔진 빌드 orchestration 커밋: `cc86c0a`
- 엔진 저장소 최종 HEAD: `47dd414a2bad2901b548bff183673f7260a6bc9f`
  - `77384c5`: 실제 ARM 플래그를 쓰는 tune probe와 post-build validation resume 추가
  - `47dd414`: standalone validation에 원래 QNX tool runtime 환경 복원
- 최종 BAR 앱 런타임 커밋: `d1d492e1b9f463022598d35ef106fa4f73676391`
  - Release에서 명시적 network/IPC trace를 `/dev/shmem`에 수집
  - P3 readback의 빈 로그 배열 처리 보완

Mac과 Windows 저장소의 위 HEAD가 각각 일치함을 확인했다.

### 통합 빌드 named volume

- `bb10browser-2444-source-p234-integrated-r1`
- `bb10browser-2444-build-p234-integrated-r1`
- `bb10browser-2444-ccache-p234-integrated-r1`
- `bb10browser-2444-artifacts-p234-integrated-r1`
- `bb10browser-2444-deps-p234-integrated-r1`

최종 BAR runtime volume:

- `bb10browser44-runtime-b54-p234-final-release-r1`
- `bb10browser44-runtime-b55-p234-final-debug-r1`

모든 빌드/검증/조립 컨테이너에서 bind mount가 없음을 검사했다. 임시 컨테이너는 모두 제거됐고 위 named volume만 남겼다.

## 3. P2 메모리 경로

통합 엔진에 포함된 내용:

- QNX `/proc/self/as`와 `DCMD_PROC_INFO.private_mem` 기반 footprint
- periodic monitor: runtime opt-in
- system malloc: 명시적 opt-in
- memory kill: 이중 opt-in
- monitor/trace/kill 기본값: 모두 off

기존 P2 r3 전체 soak:

- 17/17 alive
- 15개 memory trace sample
- 15개 positive footprint sample
- kill enabled 0

통합 엔진 1분 smoke:

- 결과: `C:\bb10dev\BB10Browser44\device-results\p234-integrated-r1-p2-smoke\20260715-154755`
- 6/6 alive
- 최종 alive: true
- 6/6 positive footprint
- kill enabled: 0

## 4. 통합 빌드와 post-build 검증 복구

clean 통합 빌드는 `5771/5771` 컴파일, 링크, 설치까지 완료했다. 최초 runner 종료 코드는 엔진 실패가 아니라 tune probe가 실제 빌드 ARM 플래그를 빠뜨린 검증 결함이었다.

- 잘못된 probe: 플래그 없는 QNX 기본 `target-cpu=arm1022e`
- 실제 빌드와 같은 probe: `thumbv7`, `target-cpu=generic`, `tune-cpu=cortex-a15`, `+neon`, `+soft-float-abi`

검증식을 실제 빌드 플래그로 수정했다. 이미 완성된 DSO는 재컴파일하지 않고 `Resume-WPE2444IntegratedValidation.ps1`로 manifest, ARM attribute, ABI 검사와 export만 재개했다.

검증 산출물:

- `C:\bb10dev\BB10Browser_2444\artifacts\p234-integrated-r1-20260715-145758`
- unstripped 통합 엔진 SHA-256: `6d3535109e5564544d6862f392fd5509055ec5e5ea6387b22bae9b78f17ed764`

## 5. P3 네트워크와 RAM cache

엔진 effective-value readback:

- host8: Soup 전체 256 / 호스트당 8
- cache64: Soup 전체 256 / 호스트당 6 / RAM resource cache 64MB
- 결과: `C:\bb10dev\BB10Browser44\device-results\p3-readback\20260715-151025`

첫 1쌍 결과는 두 후보가 약 30% 빨랐지만 반복 ABBA에서 그대로 재현되지 않았다.

| 후보 | P1 평균 loadEvent | 후보 평균 loadEvent | 관찰 | 판정 |
|---|---:|---:|---|---|
| host8 | 36.987초 | 41.543초 | resources 모두 25 | 기본값 제외 |
| RAM cache64 | 39.814초 | 32.468초 | P1 resources 25, 후보 13 | 작업량 불일치로 기본값 제외 |

P3 구현과 knob는 남겨 두되, 최종 P1 설정에는 다음 키가 없다.

- `max-connections-per-host`
- `max-connections-total`
- `memory-resource-cache-mb`

따라서 실제 기본값은 Soup 256/6과 WebKit의 기존 document-viewer 정책을 유지한다.

## 6. P4 컴파일 최적화

최종 통합 엔진 플래그:

- `-O2`
- `-march=armv7-a`
- `-mthumb`
- `-mfpu=neon`
- `-mfloat-abi=softfp`
- `-fno-slp-vectorize`
- `-ffunction-sections`
- `-fdata-sections`
- `-Wl,--gc-sections`
- Clang cc1 `tune-cpu=cortex-a15`

SLP vectorization은 QNX malloc 8-byte alignment와 16-byte vector access의 기존 SIGBUS 위험 때문에 계속 off다.

### 크기와 ABI

| 항목 | P2 기준 | 통합 P4 | 차이 |
|---|---:|---:|---:|
| unstripped WPE DSO | 66,408,484 bytes | 60,295,852 bytes | -6,112,632 bytes (-9.2046%) |
| dynamic contract diff | - | 0 | 동일 |
| defined dynamic export diff | - | 0 | 동일 |

ABI 보고서:

- `C:\bb10dev\BB10Browser_2444\artifacts\p234-integrated-r1-20260715-145758\p4-abi-comparison.txt`
- exports: 921
- dynamic entries: 34

### 현재 네이버 2회 자동 비교

모든 실행은 P1 설정, resources 25, diagnostics off 조건이다.

| 엔진 | prefault 평균 | FCP 평균 | loadEvent 평균 |
|---|---:|---:|---:|
| P2 B51 | 946.5ms | 5.311초 | 14.569초 |
| 통합 B53 | 856.0ms | 5.375초 | 14.436초 |

- prefault: 약 9.6% 단축
- FCP: 약 1.2% 증가
- loadEvent: 약 0.9% 단축

2회와 실시간 사이트라는 한계가 있으므로 작은 차이는 오차 범위로 본다. 9.2% DSO 크기 절감, ABI 동일, 자동 로딩 비열화를 함께 근거로 P4 통합 엔진을 최종 후보로 채택했다.

## 7. P5 판정

현재 PGO가 불가능한 증거:

- Clang instrumented object 생성은 가능
- `__llvm_profile*` unresolved symbol 3개
- ARM/QNX LLVM profile runtime archive 0개
- 최종 QNX GCC link driver가 `-fprofile-instr-generate`를 인식하지 못함

probe 산출물:

- `C:\bb10dev\BB10Browser_2444\artifacts\p5-pgo-probe-r6-20260715-104220`

향후 PGO를 하려면 QNX용 compiler-rt profile runtime 포팅, 계측 빌드, 실기기 학습, 최적화 재빌드가 필요하다. 현재 작업에서는 관련 없는 dependency, allocator, ICU를 재빌드하지 않았다.

## 8. 최종 BAR

### Release

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B54-P234-Final-Release-Rooted.bar`
- 크기: 38,992,740 bytes
- BuildId/version: 44 / `1.0.0.44`
- BAR SHA-256: `a65f7e5454145d4b50b91b377b6076eee67331b04c227929c0b3d896a9e65df0`
- stripped engine SHA-256: `966f886d436c6c9f66f5b9cac572733870bdae1ac0820b66fd67f2c30ef250a3`
- entry SHA-256: `bc2fade5788af68891259072a711c5edc15065665bb8769ba31a705a0c483d8a`

### Debug

- 파일: `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B55-P234-Final-Debug-Rooted.bar`
- 크기: 39,195,444 bytes
- BuildId/version: 45 / `1.0.0.45`
- BAR SHA-256: `1ed2914392f2f371968d9a756e773b908348cdfb1d651a84ffbeb2f150ffcfa5`
- stripped engine SHA-256: `966f886d436c6c9f66f5b9cac572733870bdae1ac0820b66fd67f2c30ef250a3`
- entry SHA-256: `bbca413475ee69b21def7ca45dd7c246cdf37a530f7ee5c11681474b39465da5`

두 BAR 모두:

- ELF 60개
- dependency edge 306개
- missing dependency 0개
- embedded `settings.conf` SHA-256: `6b9bc3efe1ddd52e86a8aefd1a5610237550b25167e22c1d87a0a23b7ad45bbb`
- devmode descriptor 없음

## 9. 실기기 최종 상태

설치 앱:

- Release: `com.example.BB10Browser44.testRel_10Browser44d41af1d8`
- Debug: `com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b`

실기기에서 회수한 Release 엔진 SHA가 BAR staging SHA와 일치했다. Release/Debug 장치 엔진의 POSIX `cksum`도 모두 `3486890688`, 34,053,212 bytes로 일치했다.

최종 공유 설정:

- `/accounts/1000/shared/misc/BB10Browser44/settings.conf`
- 적용한 P1 profile SHA-256: `4e68b6013cceac45718e92cceebf4be5a13a4de5759211b5ecb790a73950797e`
- legacy `*.txt`: 제거
- P2-P5 실험 키: 없음
- performance/diagnostic/network/IPC probe: off

최종 프로세스 감사에서 `BB10Browser44`, `WPEWebProcess`, `WPENetworkProcess` 실행 항목은 0개였다.

## 10. 물리 조작이 필요한 후보

다음 touch 후보는 코드와 별도 profile만 준비했으며 생산 기본값으로 적용하거나 검증 완료라고 기록하지 않았다.

- `touch-early-scroll-priority=on`
- `touch-tap-slop-px=8`
- `touch-axis-decision-px=24`
- `touch-dispatch-ms=16`

현재 P1에서는 early priority가 off이고 나머지는 코드 기본값이다. 첫 터치 지연, 세로/가로 축 잠금, 핀치, 트랙패드 감도는 사용자가 실제 화면을 조작하는 별도 A/B가 필요하다.
