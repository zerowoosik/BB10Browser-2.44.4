# Codex 질문서 2 — 다음 최적화 경로 (2026-08-02)

앞선 답변서 `docs/CODEX_ANSWERS_UNDOCUMENTED_EVIDENCE_20260802.md`를 받은 뒤
후속 질문이다. 아래 프롬프트를 Codex에 그대로 붙여넣으면 된다.

---

## (여기부터 복사)

BB10 WPE WebKit 브라우저의 다음 최적화 경로를 정하려 한다.
앞선 답변서(`docs/CODEX_ANSWERS_UNDOCUMENTED_EVIDENCE_20260802.md`)는 잘 받았다.
그 내용을 전제로 한 후속 질문이다.

- 앱: `C:\bb10dev\BB10Browser44` (HEAD `42048b6`)
- 엔진: `C:\bb10dev\BB10Browser_2444` (HEAD `a4a876a`, E5 프로덕션)
- 기기: BlackBerry Q20 (듀얼코어 1.2GHz Krait, QNX 8, ARMv7 softfp)

### 답변 규칙 (앞 질문서와 동일)

1. 증거는 **경로로** 답할 것. 수치는 **원본 그대로**.
2. 없으면 **"증거 없음"**이라고 명확히 쓸 것. 추론으로 채우지 말 것.
3. 실행 가능성을 물을 때는 **재빌드 필요 여부**를 반드시 구분해서 답할 것
   (설정만 / 앱 BAR만 / 엔진 재빌드).

---

## 1. WebCore 단계별 계측 — 왜 아직 안 썼나 (최우선)

이 프로젝트에서 아직 답이 안 나온 가장 큰 질문은 이것이다.

> naver 로드 시간의 약 70%가 네트워크 무활동 CPU 구간인데, **그 CPU가 정확히
> 무엇을 하고 있는가?**

2026-07-26에 샘플링 프로파일러로 답하려 했으나 메인 VM 샘플이 0으로 실패했고,
그때의 결론은 "엔진에 단계별 타이머를 직접 심는 수밖에 없다"였다.

**그런데 그 계측기가 그 뒤에 실제로 만들어져 지금 E5 엔진에 들어가 있다.**

- 엔진: `tools/wpe/patch-wpe2444-webcore-phase-telemetry-v1.sh`
  (마커 `BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1`)
  → `Phase::HTMLParse`, `ScriptParseEvaluate`, `StyleResolve`, `Layout`,
  `RenderingRequest`
- 엔진: `tools/wpe/patch-wpe2444-webcore-style-subphase-telemetry-v1.sh`
  (마커 `BB10_WPE2444_WEBCORE_STYLE_SUBPHASE_TELEMETRY_V1`)
  → `StyleResolvePreparation`, `StyleResolveFullBody`,
  `StyleResolveIncrementalBody`, `StyleResolveFullRebuildPrelude`,
  `StyleTreeResolve`, `StyleRenderTreeUpdate`, `StyleCompositingUpdate`
  + `sync-image-decode` 카운터/시간
- 앱: `config/settings.conf`의 `webcore-phase-telemetry=off`,
  `webcore-phase-report-ms=5000`
- 앱: `main.c:3746`이 노브를 읽고 `main.c:3921`이
  `BB10_WPE_WEBCORE_PHASE_TELEMETRY`와 `BB10_WPE_WEBCORE_PHASE_REPORT_MS`를
  자식 프로세스로 내보낸다.

질문:

1-1. 이 계측을 **실제로 켜서 수집한 결과가 있나?** 결과 디렉터리 경로와
     원본 출력(단계별 시간/횟수)을 그대로 보여달라. 없으면 "증거 없음".

1-2. 없다면 왜 안 켰나? 기술적 제약이 있나(오버헤드, 출력 경로, Release에서
     비활성 등), 아니면 단순히 우선순위에서 밀린 건가?

1-3. **출력이 어디로 나가나?** `reportIfNeededSlow`가 stderr인가, 로그 파일인가,
     `/dev/shmem`인가? Debug/Release 어느 쪽에서 동작하나? 앞선 세션에서
     `jsc-compile-report`와 샘플링 프로파일러가 SIGTERM에 결과를 잃은 전례가
     있으니, **하네스가 앱을 SIGTERM으로 종료해도 리포트가 남는지** 확인 필요.

1-4. 계측 자체의 오버헤드는 측정됐나? (계측 on/off의 로드 시간 차이)
     오버헤드가 크면 "관측이 대상을 바꾸는" 문제가 생긴다.

1-5. 지금 이걸 naver에 켜서 돌리려면 **정확히 무엇을 하면 되나?** 명령/설정을
     구체적으로. 재빌드가 필요한가?

**이 항목이 이 질문서에서 가장 중요하다.** 답이 "켤 수 있는데 안 켰다"면
이것부터 하는 게 맞고, "켤 수 없다"면 그 이유가 다음 계획을 바꾼다.

---

## 2. 지금까지의 후보들이 모두 "제로섬"인 이유

앞선 답변서의 A/B 표를 보면 일관된 패턴이 있다. **일을 재배치하는 후보는
사이트마다 승패가 갈리고, 특히 Daum이 거의 항상 희생된다.**

| 후보 | Naver | Daum |
|---|---|---|
| prewarm | `-1421.5ms` 개선 | `+2483.5ms` 악화 |
| style cache 4096/2048 | `-490.5ms` 개선 | `+1497.5ms` 악화 |
| style-frame-coalesce | `-238ms` 개선 | `+2683.5ms` 악화 |
| worker budget 32 | `-1593ms` 개선 | `+551.5ms` 악화 |
| prepaint 3/6/10 | `+2245ms` 악화 | (미측정) |

2-1. 이 패턴에 대한 분석이 어디 기록돼 있나? Naver와 Daum의 어떤 구조적 차이가
     이런 반대 반응을 만드는지 조사한 적 있나? (예: 스크립트 수/크기, DOM 규모,
     이미지 수, 서드파티 도메인 수 등의 실측 비교)

2-2. **"일을 재배치"가 아니라 "일을 줄이는" 방향은 시도한 적 있나?** 구체적으로:
     - 콘텐츠 차단 규칙 확대(광고뿐 아니라 분석/추적 스크립트 도메인 차단)로
       JS 실행량 자체를 줄이는 A/B
     - 현재 `content-filter=on`이 실제로 몇 개 요청/몇 KB/몇 개 스크립트를
       막고 있는지 실측
     - 차단 강화 시 사이트 파손 위험을 어떻게 판정할지
     이 방향의 기록이 있나? 없으면 "증거 없음".

---

## 3. 측정 잡음 대비 효과 크기 문제

답변서의 baseline naver `native load finished` 값을 캠페인별로 모으면 다음과
같다.

```
10407, 12548, 12980, 14032.5, 15225, 15980, 28592
```

같은 사이트, 같은 baseline인데 최소·최대가 약 2.7배 차이다. 반면 후보들이
움직이는 폭은 대체로 1~3초다.

3-1. 이 변동의 원인을 분해한 적 있나? (네트워크 시간대, 캐시 상태, 기기 온도,
     엔진 계보 차이, 사이트 자체 변경 등) 어떤 요인이 지배적인가?

3-2. 현재 하네스의 **후보당 유효 반복 수**는 대부분 1~2회다. 이 표본으로
     1~3초 차이를 판정하는 것이 통계적으로 타당한가?
     - 유효 판정에 필요한 최소 반복 수를 추정할 수 있나?
     - `site-comparisons.csv`가 중앙값만 주는데, 분산/신뢰구간을 함께 내도록
       하네스를 바꿀 수 있나?

3-3. wall-clock 대신 **더 안정적인 지표**를 쓸 수 있나? 예를 들어 WebProcess의
     CPU time(기기에서 `pidin`으로 수집 가능), 또는 위 1번의 단계별 누적 시간.
     네트워크 변동에 덜 흔들리는 지표로 A/B를 하면 필요한 반복 수가 줄어든다.

3-4. **지금까지 "승/패"로 판정한 것들 중 이 잡음 수준에서 재검토가 필요한
     것은 무엇인가?** 특히 프로덕션에 승격된 것들(baseline JIT, prewarm,
     visible-tiles, prepaint 3/6/10) 중에서.

---

## 4. 아직 시험 안 된 조합

4-1. **`jsc-concurrent-jit=on` + `jsc-jit=baseline`**
     지금까지 모든 JIT 매트릭스가 concurrent를 off로 **고정**하고 돌렸다.
     DFG 시절에는 듀얼코어에서 컴파일 스레드가 메인 스레드 CPU를 뺏는 것이
     문제였지만, baseline은 컴파일이 훨씬 싸므로 결론이 다를 수 있다.
     이 조합을 측정한 기록이 있나? 없다면 측정 가치가 있다고 보나?

4-2. **실패한 두 하네스**
     - `fcp-image-admission`: 두 캠페인 모두
       `Live controller did not publish ready for UI pid=...`,
       `result_count=0`, `protocol_miss_count=96`
     - `production-preconnect-naver`: 첫 A에서 `APP_TERMINATION_SIGNAL signal=015`,
       `run.json` 미생성

     둘 다 **기능은 이미 들어가 있는데 수치만 못 받은** 상태다.
     각각의 실패 원인이 무엇인가? 하네스 문제인가 기능 자체의 문제인가?
     고치는 비용은?

4-3. 위 4-1/4-2 외에, **구현은 됐는데 한 번도 측정 안 된 조합**이 더 있나?
     (앞 답변서에서 `qnx-render-timer-fallback`이 그런 경우로 확인됐다.)

---

## 5. mimalloc 재평가

앞선 답변서가 중요한 사실을 알려줬다. 기기 프로브 실측에서 **mimalloc이 시스템
할당자보다 빨랐다**:

```
stress_system_churn_us   = 310137038
stress_mimalloc_churn_us = 274832107   (약 11% 빠름)
elapsed_ms = 902619, stress_iterations = 4669, result = pass
```

그리고 탈락 사유는 성능이 아니라 "실제 브라우저 A/B 미완료 + ABI/교차 free 위험"
이었다.

5-1. 실제 WebProcess A/B를 **완주하려면 정확히 무엇이 필요한가?**
     엔진 재빌드가 필요한가, 아니면 기존 E5에 `BB10_WPE_PROCESS_ALLOCATOR`
     선택자가 이미 들어 있어 설정으로 전환 가능한가?
     (`webprocess-allocator=system|mimalloc` 노브는 앱에 있으나 E5 엔진에
     mimalloc이 컴파일돼 있지 않은 것으로 이해했다 — 맞나?)

5-2. 위 churn 벤치마크는 **어떤 할당 패턴**을 측정한 것인가? 브라우저의 실제
     할당 패턴(작은 객체 대량 + 스레드 간 free)과 얼마나 닮았나?

5-3. ABI/교차 free 위험은 구체적으로 무엇인가? explicit `mi_*` API + 정적 링크
     구성에서도 여전히 남는 위험인가?

5-4. 비용/이득으로 볼 때 위 1번(단계별 계측)보다 먼저 할 이유가 있나?

---

## 6. 우리가 놓치고 있는 것

6-1. 지금까지의 최적화 시도는 **JIT / 할당자 / 타일·prepaint / 캐시 크기 /
     프리페치**에 집중돼 있다. 이 기기(2012년 듀얼코어 1.2GHz)에서 2026년
     웹사이트를 띄우는 문제로 볼 때, **아예 다루지 않은 축**이 있나?

     생각해볼 만한 것들 — 각각에 대해 이미 검토했는지, 안 했다면 왜인지:
     - 이미지 디코드 시 축소 디코드(decode-to-scale)로 픽셀 작업량 감소
     - JS 실행 자체를 줄이는 방향(스크립트 차단, `defer`/`async` 강제)
     - 폰트/서브셋(이미 `webfont-block=on`)
     - HTTP/2 실제 사용 여부와 연결 재사용률 실측
     - TLS 세션 재개(session resumption) 동작 여부
     - 압축(Brotli는 비활성으로 기록돼 있음 — 재검토 가치 있나?)
     - 렌더링 해상도/스케일(`render-downscale=100`, `zoom-level=150`의
       실제 픽셀 비용)

6-2. **PGO 재학습**의 가치는 어떻게 보나? 현재 프로파일은
     `collection_mode=unattended-load-only`라 **페이지 로드만** 학습했고
     스크롤·입력 경로가 없으며, Slack(`r06`)도 실패로 빠졌다.
     상호작용을 포함해 재학습하면 스크롤 성능이 개선될 여지가 있나?
     비용(전체 파이프라인 재실행)에 비해 기대값은?

6-3. 지금 상태에서 **"이건 물리적으로 더 못 줄인다"**고 말할 수 있는 하한이
     있나? 예를 들어 naver 로드에서 순수 파싱+스타일+레이아웃의 이론적 최소
     시간 같은 것. 그 하한과 현재값의 격차가 남은 개선 여지다.

---

## 7. 요청

위 답변을 종합해서, **다음 3개월 로드맵**을 제안해달라. 형식은 다음과 같이.

| 순서 | 작업 | 비용 (설정만/앱BAR/엔진빌드) | 기대 효과 | 근거 | 실패 시 다음 |
|---|---|---|---|---|---|

우선순위 기준:

1. **정보 가치** — 결과가 다음 결정을 바꾸는가 (측정 > 추측)
2. **비용** — 재빌드 없는 것 우선
3. **되돌리기** — 이미 프로덕션인 것의 검증이 미승격 후보보다 우선
4. **효과 크기** — 위 3번의 잡음 수준(±2초)을 넘는 개선이 기대되는가

그리고 마지막에, **"이 이상은 이 하드웨어에서 의미 있는 개선이 어렵다"고
판단되는 지점**이 있다면 솔직하게 적어달라. 무한정 최적화를 이어가는 것보다
언제 멈출지 아는 것이 중요하다.

## (여기까지 복사)
