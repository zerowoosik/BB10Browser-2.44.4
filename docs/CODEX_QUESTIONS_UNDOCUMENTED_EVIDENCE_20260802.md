# Codex 질문서 — 근거가 기록되지 않은 변경들 (2026-08-02)

아래 프롬프트를 Codex에 그대로 붙여넣으면 된다.

---

## (여기부터 복사)

BB10 WPE WebKit 브라우저 프로젝트의 최근 작업(2026-07-26 ~ 08-02)을 검토 중이다.
저장소 두 개다.

- 앱: `C:\bb10dev\BB10Browser44` (HEAD `42048b6`, 141커밋)
- 엔진: `C:\bb10dev\BB10Browser_2444` (HEAD `a4a876a`, 116커밋)

여러 설정이 프로덕션 기본값으로 승격됐는데, **승격 커밋 본문이 전부 비어 있고
문서에도 측정 수치가 없다.** 아래 항목별로 "그 판단의 근거가 어디에 있는지"를
확인하고 싶다.

### 답변 규칙 (중요)

1. 각 항목마다 **증거 위치를 경로로** 답할 것.
   예: `C:\bb10dev\BB10Browser44\.device\no-touch-ab\<디렉터리>\summary.json`,
   site-test 결과 디렉터리, 로그 파일 경로 등.
2. 수치가 있으면 **원본 숫자 그대로** 옮길 것(반올림·요약 금지).
   비교라면 A/B 양쪽 값과 반복 횟수를 함께.
3. **근거를 못 찾으면 "증거 없음"이라고 명확히 쓸 것.** 추론이나 그럴듯한
   설명으로 채우지 말 것. 이게 이 질문서의 핵심 목적이다.
4. 측정이 있었다면 **순서 교대(A→B→A) 여부와 반복 횟수**를 밝힐 것. 이 기기는
   같은 설정에서도 사이트 로딩 편차가 크다(같은 조건에서 22.9초와 47.4초가 나온
   기록 있음). 단발 측정이면 그렇다고 명시.

---

## A. 프로덕션 기본값으로 승격된 항목 (커밋 본문 전부 비어 있음)

### A-1. Baseline JIT 승격 — 커밋 `8bd45a8`

`jsc-jit` off → baseline, `jsc-concurrent-jit` on → off, 신규
`jsc-baseline-threshold=1000`, `jsc-jit-scale=100`.

- 어떤 A/B로 baseline이 이겼나? 비교 대상은 off / baseline / dfg 중 무엇이었나?
- threshold를 1000으로 정한 근거는? (허용값에 5000, dfg 3000 프로파일도 있음)
- `jsc-jit-scale=100`은 무엇을 하는 값이고 왜 100인가?
- 측정 사이트와 지표(load-finished? FCP? 스크롤?)는?

### A-2. WebProcess prewarm 승격 — 커밋 `f3402ae`

`webprocess-prewarm` off → on. 그 전 커밋 `8394799`에서 1,100회 합성 루프를
제거하고 `workload=dom-minimal calls=0`으로 축소한 뒤 승격됐다.

- 축소 후 실제로 측정한 이득은 얼마인가? (첫 로드 단축 ms)
- 상시 prewarm의 메모리 비용은 측정했나? Slack 저메모리 종료 문제와 상충하지
  않는지 확인했나?

### A-3. visible-tile loading 승격 — 커밋 `1c87508`

`loading-visible-tiles-only` off → on.

- no-touch 매트릭스 결과 수치는? 어느 사이트에서 얼마나 개선됐나?

### A-4. 트랙패드 타이밍 — 커밋 `5fca59b`

`trackpad-kinetic-idle-ms` 120 → 96, `trackpad-resample-decay` 0.75 → 0.65,
반올림을 절삭에서 최근접 오차확산으로 변경.

- 코드 주석의 "raw_y=1 샘플이 ~80ms → ~32ms"는 **계산값인가 실측인가?**
- 실기기 트랙패드로 체감 확인을 했나? `analyze-interaction-metrics.py
  --kind trackpad` 출력이 남아 있나?
- decay 0.65가 관성 스크롤 거리/느낌을 바꾸지는 않았나?

### A-5. scroll-settle 350 → 200ms — 커밋 `06aae03`

B163 보고서(§4)에 선정 논리는 있으나, **같은 보고서가 "자동 probe는 DOM
scrollTo()를 쓰므로 물리 스크롤 settle 경로를 직접 A/B하지 않는다. 실기기
트랙패드로 최종 체감 확인한다"고 적어놨다.**

- 그 실기기 트랙패드 확인을 실제로 했나? 결과는?
- 안 했다면 200ms 승격은 아직 미검증 상태로 봐야 하나?

### A-6. idle prepaint 확대 — 커밋 `42048b6` (가장 최근)

`idle-prepaint-viewports` 2/4/6 → 3/6/10.

**배경 정정**: 이건 사용자가 명시적으로 요청한 UX 변경이다 — "화면이 멈춰 있을
때 아래쪽을 더 미리 로드해서, 스크롤로 내렸을 때 느리다는 느낌을 줄이고 싶다."
따라서 **왜 했는지는 명확하다. 묻고 싶은 것은 부작용을 쟀는지다.**

- 확대 후 **초기 로딩 시간**이 느려지지 않았는지 측정했나?
  (`production-prepaint-246` 프로파일이 이미 있으니 교대 A/B 가능)
- **메모리 사용량**은? Slack은 시스템 여유 메모리 133~148MB에서 OS가 앱을
  강제 종료하는 것으로 확인됐다. prepaint 뷰포트를 6→10으로 늘리면 타일
  메모리가 늘어나는데, 저메모리 종료가 더 빨리 오지 않는지 확인했나?
- 참고로 상충하는 기존 기록이 두 개 있다. 이것들과 어떻게 정합하는지 설명 필요:
  - `docs/WPE2444_SCROLL_BUILD_DOCS_REVIEW_20260715.md:107` —
    "로딩 중 6뷰포트 prepaint가 hydration paint와 CPU 경쟁" → 6에서 2로 **줄이는**
    A/B를 권고했고, 그래서 2/4/6이 됐다.
  - `docs/WPE2444_SLACK_LOWMEM_REDDIT_TILES_B163_REPORT_20260802.md:110` —
    idle raster/upload를 3→4로 **올렸더니 초기 로드가 7~11% 느려져서** 승격
    제외했다(같은 날, 이 커밋 2시간 전).
- 목표가 "스크롤 시 느린 느낌 감소"이므로, **스크롤 체감 지표로 개선이
  확인됐는지**가 핵심이다. 스크롤 probe p50/p95가 개선됐나?

---

## B. 구현했으나 한 번도 켜보지 않은 것들

앱 기본 설정에서 아래가 전부 off/최소값이다. 각각 **측정을 해보고 끈 것인지,
아직 안 해본 것인지** 구분해서 답해달라.

### B-1. E1 런타임 노브 (커밋 `5d3722b`에서 추가, 전부 기본 off)

- `large-image-async-visible=off`
- `image-decoder-priority-boost=off`
- `loading-style-frame-coalesce=off` (Document.cpp의 50ms 스타일 재계산 병합)
- `messageport-handler-coalescing=off`
- `worker-microtask-budget=0`
- `dom-cache-preserve-hits=off`
- `qnx-render-timer-fallback=off`

로딩 시간의 약 70%가 네트워크 무활동 CPU 구간이고 그 안에 스타일 계산과 이미지
디코드가 포함된다. 특히 앞의 셋은 그 구간을 직접 겨냥한 것으로 보이는데, A/B
기록이 있나?

### B-2. style/selector 캐시가 허용 범위의 최솟값

- `style-dedup-cache-entries=1024` (범위 1024~4096)
- `selector-query-cache-entries=512` (범위 512~2048)

확장 가능하게 만들어놓고 최저치를 쓰고 있다.

- 2048/1024, 4096/2048 조합을 측정해봤나?
- 최솟값을 고른 근거가 메모리 절약이라면, 그 트레이드오프를 측정한 기록이 있나?

### B-3. `fcp-image-admission` — 설정 파일에 노출되지 않음

E5 엔진에 들어간 신규 기능인데(`BB10_WPE2444_QNX_FCP_IMAGE_ADMISSION_E5`,
env `BB10_WPE_FCP_IMAGE_ADMISSION`, 기본 off), `config/settings.conf`에 키가
없어서 기기에서 A/B를 할 수 없다.

- 의도적으로 감춘 것인가, 노출을 빠뜨린 것인가?
- 엔진에 넣었는데 측정을 안 한 이유가 있나?

### B-4. worker microtask budget V2 — 값만 추가하고 미사용

E5에서 `Microtasks.cpp` 파서에 32/64/96을 추가했다(기존 0/128/256/512).
그런데 프로덕션은 여전히 `worker-microtask-budget=0`이다.

- 32/64/96을 추가한 계기가 된 측정이 있나? 어떤 사이트에서?

### B-5. link DNS prefetch — 구현·프로파일 완비, 측정 기록 없음

커밋 `4578961`이 `dns-prefetch=on`에 WebKit 페이지 내 링크 DNS 추측
(`webkit_settings_set_enable_dns_prefetching`)을 추가했고,
`production-dns-link` 프로파일도 만들었다. 프로덕션은 여전히
`dns-prefetch=naver`(시작 시 7개 호스트만)이고 `preconnect=off`다.
마지막 커밋에서 형제 후보 `production-preconnect-naver`까지 추가됐다.

- `production-dns-link-vs-production-baseline` A/B를 실제로 돌렸나? 결과는?
- 안 돌렸다면 왜 후보만 계속 추가되고 측정이 밀렸나?

---

## C. 엔진 쪽 — 대규모 작업인데 성능 수치가 없음

### C-1. PGO (E2 생성 → E3 사용 → E5 반영) — 약 58커밋

엔진 저장소에 PGO 파이프라인 커밋이 58개다. 기기에서 프로파일을 수집해
(`r01~r05`, `r07`, 6개 런, Slack `r06`은 실패로 제외) 병합하고 E3/E5 엔진에
`-fprofile-use`로 반영했다. **그런데 엔진 저장소 어디에도 PGO 적용 전후의
성능 비교 수치가 없다.**

- PGO 엔진 vs 비-PGO 엔진을 실제로 A/B 했나? 결과 경로와 수치는?
- 안 했다면, 이 큰 작업의 효과를 무엇으로 판단했나?
- Slack 학습 런(`r06`)이 빠져서 프로파일에 Slack 코드 경로 커버리지가 없다.
  Slack 사용 시 PGO가 오히려 불리하게 작용할 가능성은 검토했나?

### C-2. E4 image decode — 만들고 E5에서 배제

`patch-wpe2444-qnx-image-decode-e4.sh`(디코더 스레드를 우선순위 11/RR로 일시
승격). E5 패치가 E4 마커를 발견하면 **빌드를 실패시킨다**("E5 excludes the E4
image priority experiment").

- E4를 기기에서 측정한 뒤 배제한 것인가, 아니면 측정 없이 E5 설계에서
  빠진 것인가?
- 측정했다면 수치는?

### C-3. mimalloc 최종 판정의 근거

명시적 `mi_*` API 전용 + 정적 링크 + `BB10_WPE_PROCESS_ALLOCATOR=mimalloc`
선택자 방식까지 구현했고, 서명된 진단 BAR로 기기 프로브까지 완료했다
(`mimalloc_device_results` 해시가 고정돼 있음). 그 뒤 E2부터 컴파일 자체를
차단했다(`mimalloc_compile_time=off`).

- **"성능이 좋지 않다"는 판정의 실제 수치가 어디에 있나?**
  엔진 저장소에는 그 문장이 없고, 런북에는 "실측이 이길 때까지 system이
  기본"이라는 조건만 있다.
- 기기 프로브 결과(RSS/commit 샘플링 포함) 원본은 어디에 있나?
- 탈락 사유가 성능인가, 위험(교차 free/ABI)인가, 아니면 측정 자체를 못 해서인가?

---

## D. 즉시 조치가 필요한 블로커 (질문 아님, 확인 요청)

마지막 커밋 `42048b6`이 `config/settings.conf`를 바꿨는데 고정된 설정 지문을
갱신하지 않았다. 직접 계산해 확인했다.

- 현재 파일: CRLF 기준 **4215 바이트**
- `Build-WPE2444Bar.ps1:88` / `Audit-WPE2444Bar.ps1:98`이 BuildId ≥ 163에
  요구하는 값: **4214 바이트**, SHA-256 `05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585`

이 상태로 B164를 패키징하면 `Staged hot-baseline settings identity mismatch`로
중단된다. B163 때 커밋 `206aa7c`가 했던 것처럼 새 SHA/바이트수를 다시 고정해야
한다.

- 이 인식이 맞나?
- 맞다면 재고정 시 함께 갱신해야 할 다른 지점(프로파일 기준값, provenance 행
  등)이 더 있나?

---

## E. 마지막으로

위 항목 중 **"증거 없음"으로 답한 것들만 모아서**, 다음에 측정한다면 어떤
순서로 하는 게 좋을지 제안해달라. 판단 기준은 두 가지다.

1. 측정 비용 (재빌드 필요 여부 — 설정만으로 되는 것이 우선)
2. 되돌리기 어려움 (이미 프로덕션 기본값이 된 것이 미승격 후보보다 우선)

## (여기까지 복사)
