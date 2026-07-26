# WPE 2.44.4 로딩 병목 조사: 세 갈래 시도와 결론 (B135~B138)

작성일: 2026-07-26
대상: BB10Browser44 / BlackBerry Q20 / 엔진 계보 `sampling-profiler-v1-r1`
선행 문서: `WPE2444_ARM_JIT_AND_LAUNCH_FAILURE_B133_20260725.md`
(JIT 실활성화·softfp ABI·naver 시간배분 측정은 그쪽 §7-A/7-B/7-C 참조)

이 문서는 Codex 교차 검증용이다. 모든 주장에 재현 명령 또는 실측 근거를 붙였다.

## 1. 요약

선행 측정("naver 로드의 약 70%는 네트워크 무활동 CPU 구간, JS 실행 속도는
무죄")을 받아 값싼 레버 세 개를 순서대로 시도했고, **셋 다 막혔다.**

| 시도 | 결과 | 최종 원인 |
|---|---|---|
| ① JSC 샘플링 프로파일러 | 배선 성공, **메인 VM 샘플 0** | 메인 스레드에서 샘플 채집 실패(신호 기반 suspend 의심). 워커 VM만 잡힘 |
| ② mimalloc LD_PRELOAD | 빌드 성공, **로드 자체가 거부** | QNX 로더가 preload 라이브러리의 동적 TLS(`__tls_get_addr`) 미지원 |
| ③ 로딩 커버 조기 해제 | **개선 여지 없음** | 커버는 이미 신호 기반 최속 해제. 빠르면 4초, 늦으면 24.5초 — 늦는 원인은 커버가 아니라 엔진의 콘텐츠 준비 지연 |

세 실패가 가리키는 결론은 하나다: **병목은 WebProcess의 CPU 작업(파싱·
레이아웃·디코드) 그 자체이고, 이 플랫폼에서 그것을 우회하는 값싼 방법은
소진됐다.** 남은 경로는 전부 엔진 빌드 규모다(§6).

## 2. 빌드 이력 (이 조사 구간)

| BuildId | app_version | 내용 | 설치 |
|---|---|---|---|
| B135 | b135-sampling-profiler-r1 | `-DENABLE_SAMPLING_PROFILER=ON` 엔진(+57,132B, 심볼 78개). 전체 재빌드 1692타깃 | Debug만 (당시) |
| B136 | b136-profiler-preload-r1 | 앱 노브 2개: `sampling-profiler`, `wpe-preload` (커밋 `21e6f5b`) | Debug+Release |
| B137 | b137-mimalloc-bundle-r1 | BAR에 libmimalloc.so 번들 (`-IncludeMimalloc`, 커밋 `bbb678e`) | Debug+Release |
| B138 | b138-mimalloc-linked-r1 | mimalloc을 `-lgcc_s`로 재링크(139,460B, 커밋 `5acfc5d`) | **Debug+Release (현재 기기 상태, 1.0.0.138)** |

B135에서 Release를 빌드하지 않은 것은 규칙 위반이었다. **2026-07-26부터
빌드 가능한 상황이면 Debug/Release를 항상 쌍으로 빌드한다**(설치 보류는
별개 판단이며 사유를 명시한다). B136부터 적용됨.

## 3. ① 샘플링 프로파일러 — 배선은 완성, 채집이 죽어 있음

### 3.1 만든 것 (재사용 가능)

- `main.c` 노브 `sampling-profiler=on` → `JSC_useSamplingProfiler=true` +
  `JSC_samplingProfilerPath=/dev/shmem`.
- **SIGTERM 생존 확인**: path가 설정되면 JSC가 VM 생성 시
  `registerForReportAtExit()`(VM.cpp:385)로 atexit 훅을 걸어, 하네스가
  SIGTERM으로 앱을 죽여도 `/dev/shmem/JSCSampilingProfile-<ptr>.txt`가
  실제 생성된다(파일명 오타는 upstream 원문).

### 3.2 실측 — 대조실험으로 확정한 실패

- naver 로드: VM 덤프 4개 중 3개 **Total samples: 0**, 1개만 57샘플
  (fetch/WebSocket/postMessage = 앱 capability-probe 워커 VM).
- **대조실험**: jstest.html은 5.2초간 연속으로 JS를 돈다(실측 dbl 978ms +
  int 3672ms + str 571ms). 1ms 간격이면 ~5,200샘플이 나와야 하나
  **메인 페이지 VM은 또 0**, 워커 VM만 76샘플.
- 결론: 덤프 경로는 정상이고 **메인 JS 스레드에서 샘플 채집 자체가 안 된다.**
  워커 스레드에서는 되므로 완전 사망이 아니라 메인 스레드 한정 실패다.
  이 프로파일러는 신호(SIGUSR1 계열)로 스레드를 세워 레지스터를 읽는
  구조라, 메인 스레드의 신호 마스크/핸들러 충돌이 유력하다. QNX 블록에
  `#define SA_RESTART 0`(ThreadingPOSIX.cpp, V13 패치) 등 신호 관련 개조가
  이미 있는 점과 정합.
- **교훈: 도구가 출력 파일을 만드는 것과 유효한 데이터를 담는 것은 별개다.
  알려진 부하로 도구부터 검증하라.** 이 대조실험이 없었으면 "naver는 JS를
  거의 안 쓴다"는 오판을 했을 것이다.

### 3.3 고치려면

WebProcess 메인 스레드의 SIGUSR1 블록 마스크/경합 핸들러 조사(반나절
디버깅 + 엔진 재빌드 1회). 우선순위 낮음 — 프로파일러는 수단이지 목적이
아니다.

## 4. ② mimalloc — 크로스빌드 성공, 로드가 3중으로 막힘

### 4.1 QNX ARM 크로스빌드 레시피 (확보됨, 재현 가능)

mimalloc v2.1.7 기준. 필요한 수정 3건 + 링크 규칙:

1. `cfree` 심볼 충돌 — QNX libc가 다른 프로토타입으로 선언 → mimalloc 쪽
   함수명 변경(`src/alloc-override.c`).
2. `madvise`/`MADV_DONTNEED` 부재 → prelude 헤더를 `-include`로 주입:
   `posix_madvise`/`POSIX_MADV_DONTNEED`로 매핑.
3. **컴파일·링크 분리 필수**: clang이 `-shared`까지 하면 **호스트
   /usr/bin/ld**가 잡혀 "relocations in generic ELF (EM: 40)".
   `clang-17 --target=arm-unknown-nto-qnx8.0.0eabi -c` 후
   `arm-blackberry-qnx8eabi-gcc -shared -lgcc_s -lc`로 링크.
   gcc 드라이버는 `QNX_HOST/QNX_TARGET/QNX_PREBUILT/QNX_PREBUILT_GCCLIB/
   QNX_CONFIGURATION` 전부 요구하고, binutils는
   `LD_LIBRARY_PATH=$QNX_HOST/arm-blackberry-qnx8eabi/lib64` 필요.
- 결과물: ELF ARM DYN 139,460B, `malloc/free/calloc/realloc` T 심볼 4개,
  NEEDED=`libgcc_s.so.1, libc.so.3, libsocket.so.3`.
- 빌드 중 경고 `src/prim/unix/prim.c:675 "define a way to get process
  info"` = mimalloc에 QNX 전용 prim이 없다는 신호.

### 4.2 로드 차단 진단 3단계 (각 단계가 이전 가설을 기각)

1. **가설 "미서명 파일 차단"**: 직접 만든 실행 파일은 `/dev/shmem`,
   `/var/android`, 앱 native 디렉터리 어디서도 `Operation not permitted`.
   신뢰된 시스템 명령(`ls`)에 preload를 걸어도
   `ldd:FATAL: Could not preload library`.
   → BAR에 번들해 서명 경로로 설치(B137, `-IncludeMimalloc`, BAR 감사
   ELF 62→63 통과). **그래도 FATAL — 가설 기각.**
2. **가설 "의존성 누락"**: 미해결 심볼 31개 중 `__divdi3`/`__udivsi3`/
   `__aeabi_idiv0`가 libgcc 소속인데 NEEDED에 없었음 → `-lgcc_s` 재링크
   (B138). **그래도 FATAL — 가설 기각.**
3. **남은 원인 = `__tls_get_addr` (동적 TLS)**: mimalloc은 스레드별 힙을
   TLS로 구현한다. QNX 로더가 LD_PRELOAD 라이브러리의 동적 TLS를
   지원하지 않는 것으로 판단. **링크 옵션으로 해결 불가 →
   LD_PRELOAD 인터포지션 경로 자체를 폐기.**

### 4.3 남은 유효 경로

- **엔진에 정적 링크**: 빌드 시 함께 링크하면 TLS가 정식 초기화 경로를
  타므로 문제가 사라진다. WebKit `USE_SYSTEM_MALLOC` 배선을 건드리는
  엔진 빌드 작업. §4.1 레시피 재사용.
- bmalloc QNX 포팅(정공법, 더 큼).
- 잔존 자산: `wpe-preload` 노브, `-IncludeMimalloc` 스위치, B138에 번들된
  libmimalloc.so(프리로드 안 걸면 무해)는 유지.

## 5. ③ 로딩 커버 — 이미 최적, 조기 해제는 무의미

### 5.1 실제 동작 (assets/browser-integration.js + main.c)

커버는 타이머가 아니라 **신호 기반**으로 걷힌다. document-start에 주입된
부트스트랩이 MutationObserver + DOMContentLoaded + load 이벤트 + 실제
가시 콘텐츠 탐지(`pageOwnedVisualContent`: 텍스트/이미지/배경 있는 요소
검사)로 `__bb10ProgressiveWhite.ready`를 세우고, 앱이 500ms 간격 폴링
(`loading-cover-poll` 노브)으로 읽어 커버를 내린다. Paint Timing API가
있으면 FCP도 쓴다. 20초는 마지막 흰-화면 안전망(`20s-white-fallback`)일
뿐이다.

### 5.2 실측 — 해제 시점은 콘텐츠 준비 시점과 같다

| 측정(naver, jit off) | 커버 해제 | 신호 |
|---|---:|---|
| tier-off1 | **4.0초** | fcp |
| naveroff | 17.6초 | document-visual-ready |
| ab-off-m2 | 19.9초 | document-visual-ready |
| ab-off-m1 | 24.5초 | document-visual-ready |

같은 사이트가 4초에도, 24.5초에도 걷힌다. **커버 로직은 준비되는 즉시
걷고 있으며, 늦는 회차는 엔진이 그 시점까지 그릴 콘텐츠를 못 만든 것이다.**
따라서 커버를 강제로 일찍 걷으면 흰 화면 노출 시간만 늘어난다 —
B56(2026-07-15)이 FCP 시점 강제 해제로 물렸던 것과 같은 결말이며, 이번
측정이 그 원인을 수치로 확인했다.

### 5.3 결론

이 항목은 **개선 대상이 아니라 이미 완성된 상태**다. 체감을 바꾸려면
커버가 아니라 "콘텐츠 준비 4→24.5초 편차"의 원인(= §1의 CPU 구간)을
줄여야 한다.

## 6. 남은 경로와 권고

값싼 레버 소진. 남은 것은 전부 엔진 빌드 규모:

1. **mimalloc 정적 링크** (권고 1순위) — 레시피 §4.1 확보, 모든 사이트
   공통 효과, 30초 구간 내내 지속되는 할당 부하가 근거(freemem 지속 감소
   실측). 기대치는 로드 5~20%(선행 문서 산정), 0% 가능성 포함.
2. **엔진 단계별 타이머 삽입** — 파싱/스타일/레이아웃/디코드에 직접
   계측을 심어 30초의 내역을 확정. 프로파일러가 죽어 있으므로 유일한
   내역 파악 수단.
3. bmalloc QNX 포팅 / 프로파일러 SIGUSR1 수리 — 후순위.

## 7. 기기·저장소 상태 (2026-07-26 조사 종료 시점)

- 기기: Debug=B138, Release=B138 (1.0.0.138, 동일 엔진). 설정
  `jsc-jit=off`, `sampling-profiler=off`, `wpe-preload` 없음 — 실험 노브
  전부 꺼짐, 일상 사용 안전.
- 앱 저장소 HEAD `5acfc5d`(win 동기화됨). 엔진 저장소 HEAD `bbdee09`.
- 신규 노브 요약: `sampling-profiler`(진단), `wpe-preload`(자식 프로세스
  LD_PRELOAD, exec 가능 경로 필수), 빌드 스위치 `-IncludeMimalloc`.

## 8. Codex 검증 포인트

1. 프로파일러 대조실험: B138 Debug에서 `sampling-profiler=on` 후
   jstest.html 로드(§선행 문서의 역터널 방식) → 하네스 종료 후
   `/dev/shmem/JSCSampilingProfile-*.txt`의 메인 VM `Total samples: 0`,
   워커 VM만 수십 샘플.
2. mimalloc NEEDED: 컨테이너에서
   `arm-blackberry-qnx8eabi-readelf -d .../libmimalloc.so`
   (LD_LIBRARY_PATH 필요) → `libgcc_s.so.1` 존재; `-u`로 `__tls_get_addr`
   미해결 확인.
3. 기기 로드 거부 재현: `LD_PRELOAD=/apps/<debug앱>/native/lib/libmimalloc.so ls`
   → `ldd:FATAL`.
4. 커버 신호: `assets/browser-integration.js`의
   `installProgressiveWhiteBootstrap`(MutationObserver/DOMContentLoaded/
   load/20s fallback), main.c `browser_probe_loading_paint`의 500ms 폴링.
5. 커버 실측: `.device/site-tests/*ab-off-*` 로그의
   `GATE0_LOADING_COVER_RETIRE_ARM` 타임스탬프 − `GATE8_COMMIT_BEGIN`.
6. 기기 버전: 두 앱의 `PACKAGE_INPUTS.txt`에 `build_id_override=138`.
