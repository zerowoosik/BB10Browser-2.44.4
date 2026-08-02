# Codex 답변서 — 근거가 기록되지 않은 변경들 (2026-08-02)

대상 질문서: `docs/CODEX_QUESTIONS_UNDOCUMENTED_EVIDENCE_20260802.md`

검토한 저장소 상태:

- 앱: `C:\bb10dev\BB10Browser44`, HEAD `42048b622aea4148171c804d09bebc4dee9c95d7`
- 엔진: `C:\bb10dev\BB10Browser_2444`, HEAD `a4a876a`

아래의 비교값은 별도 표기가 없으면 각 결과 디렉터리의
`site-comparisons.csv`가 기록한 중앙값이다. `A → B`는 control 중앙값에서
candidate 중앙값으로의 변화이며, 괄호의 `n=x/y`는 control/candidate 유효
반복 수다. 시험을 했다는 사실과 그 결과가 프로덕션 승격을 충분히 뒷받침한다는
판단은 구분했다.

## 결론 요약

| 항목 | 실제 상태 |
|---|---|
| Baseline JIT | off/5000/DFG와 제한된 비교는 있음. 그러나 concurrent on/off, scale 50/75, 기본 500과 1000의 비교는 없음. baseline이 off보다 일관되게 이겼다고 할 수 없음. |
| WebProcess prewarm | 축소된 workload로 Naver는 빨라졌지만 Daum은 느려짐. RSS/Slack 메모리 비용 증거 없음. |
| visible tiles | 6개 사이트의 단발 후보 측정은 있음. 5개 사이트 load가 개선되고 Telegram은 회귀했으나 반복이 부족함. |
| 트랙패드 96/0.65 | `~80ms → ~32ms`는 계산값. 변경 후 실기기 원본 로그는 있으나 이전값과의 A/B 및 체감/거리 비교는 없음. |
| settle 200ms | 변경 후 물리 트랙패드 검증 증거 없음. 미검증 승격으로 보는 것이 맞음. |
| prepaint 3/6/10 | B-A-B-A를 시도했으나 8개 중 5개만 유효. Naver 초기 로드는 크게 회귀하고 스크롤 tail은 개선; Reddit 초기 로드와 p95/max는 개선. 메모리 증거 없음. |
| E1 후보들 | 대부분 실제 측정 후 off/0 유지. `qnx-render-timer-fallback`만 성능 측정 증거 없음. |
| PGO | 순차 before/after는 있으나 interleaved PGO-only A/B는 없음. 4개 일반 사이트 중앙값은 E3가 더 짧았지만 Slack은 비교 불가. |
| E4 image priority | 실기기 ABBA 기록 있음. Naver만 좋아지고 Daum/Telegram/YouTube load는 나빠져 E5 배제와 정합함. |
| mimalloc | 독립 프로브는 통과했고 microbenchmark에서는 나쁘지 않음. 실제 WebProcess/site A/B가 없어 “성능이 나빠 탈락”했다는 증거는 없음. |
| B164 fingerprint | 질문서의 인식이 맞음. 새 CRLF 지문은 4215 bytes / `d86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f`. |

## A. 프로덕션 기본값 승격

### A-1. Baseline JIT — `8bd45a8`

#### 남아 있는 측정

주 증거:

- `C:\bb10dev\BB10Browser44\device-results\b149-no-touch-ab-20260730-120551\manifest.json`
- `C:\bb10dev\BB10Browser44\device-results\b149-no-touch-ab-20260730-120551\profile-coverage.csv`
- `C:\bb10dev\BB10Browser44\device-results\b149-no-touch-ab-20260730-120551\site-comparisons.csv`

실행 순서는 다음과 같다.

`baseline1000 → jit-off → baseline5000 → dfg3000 → baseline1000`

즉 baseline1000만 처음과 끝에 배치했고 각 후보는 한 번만 실행했다. 엄밀한
ABBA/ABCCBA가 아니다. 프로파일별 6개 사이트 시도 결과는 차례대로 유효/실패가
`4/2, 3/3, 2/4, 3/3, 3/3`이었다. 시도 사이트는 Naver, Daum, YouTube,
Telegram, Google, DCInside였고 비교 가능한 행은 아래와 같다.

**jit-off 대 baseline1000**

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| DCInside | `17648.5 → 14244` (`-3404.5`, `-19.291%`) | `5224 → 4813` (`-411`, `-7.868%`) | `38 → 45` (`7`, `18.421%`) | `252 → 167` (`-85`, `-33.73%`) | `2/1` |
| Google | `5480 → 11063` (`5583`, `101.88%`) | `2345 → 4493` (`2148`, `91.599%`) | 비교 행 없음 | 비교 행 없음 | `2/1` |
| Naver | `15980 → 15852` (`-128`, `-0.801%`) | `5974 → 6411` (`437`, `7.315%`) | `119 → 90` (`-29`, `-24.37%`) | `279 → 221` (`-58`, `-20.789%`) | `1/1` |

**baseline5000 대 baseline1000**

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| DCInside | `17648.5 → 20254` (`2605.5`, `14.763%`) | `5224 → 5960` (`736`, `14.089%`) | `38 → 34` (`-4`, `-10.526%`) | `252 → 170` (`-82`, `-32.54%`) | `2/1` |
| Google | `5480 → 7969` (`2489`, `45.42%`) | `2345 → 8000` (`5655`, `241.151%`) | 비교 행 없음 | 비교 행 없음 | `2/1` |

baseline5000에는 유효 Naver 비교가 없다.

**dfg3000 대 baseline1000**

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| DCInside | `17648.5 → 20770` (`3121.5`, `17.687%`) | `5224 → 6059` (`835`, `15.984%`) | `38 → 34` (`-4`, `-10.526%`) | `252 → 128` (`-124`, `-49.206%`) | `2/1` |
| Google | `5480 → 9011` (`3531`, `64.434%`) | `2345 → 3104` (`759`, `32.367%`) | 비교 행 없음 | 비교 행 없음 | `2/1` |
| Naver | `15980 → 24133` (`8153`, `51.02%`) | `5974 → 9319` (`3345`, `55.993%`) | `119 → 156` (`37`, `31.092%`) | `279 → 367` (`88`, `31.541%`) | `1/1` |

이 기록은 threshold 5000과 DFG 후보보다 baseline1000이 load/FCP에서 낫다는
방향은 보여준다. 그러나 후보당 실질적으로 한 번이며 사이트별 유효 수가 다르다.

후속 경로
`C:\bb10dev\BB10Browser44\device-results\b162-final-jit-worker128-abccba-20260801-r1`
은 이름과 달리 앞의 세 프로파일까지만 끝났다. 순서는
`production-baseline → production-worker-128 → production-jit-off`이고 완전한
ABCCBA가 아니다. JIT-off 비교는 Daum/Naver 각각 `1/1`뿐이다.

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 |
|---|---:|---:|---:|---:|
| Daum | `10226 → 10024` (`-202`, `-1.975%`) | `4426 → 4319` (`-107`, `-2.418%`) | `126 → 142` (`16`, `12.698%`) | `331 → 268` (`-63`, `-19.033%`) |
| Naver | `11250 → 10917` (`-333`, `-2.96%`) | `4010 → 3871` (`-139`, `-3.466%`) | `62 → 67` (`5`, `8.065%`) | `164 → 170` (`6`, `3.659%`) |

따라서 **baseline JIT가 JIT-off보다 일관되게 이겼다는 증거는 없다.** load/FCP와
스크롤 지표가 서로 엇갈린 제한된 데이터다.

#### threshold 1000, concurrent JIT, scale 100

- threshold 1000 대 5000은 위 기록이 있다.
- threshold 1000 대 JSC의 기존/default 500 비교는 **증거 없음**.
- `jsc-concurrent-jit=on` 대 `off`를 나머지 조건을 고정해 비교한 기록은
  **증거 없음**. 위 매트릭스는 모든 후보에서 concurrent JIT를 off로 고정했다.
- `jsc-jit-scale` 구현은 앱
  `C:\bb10dev\BB10Browser44\main.c:4443-4457`에 있다. 50/75/100을 각각
  `JSC_jitPolicyScale=0.50/0.75/1.00`으로 내보낸다. 따라서 100은 JSC 정책을
  축소하지 않는 중립값이다.
- scale 50/75/100 A/B는 **증거 없음**. 100을 고른 근거는 “추가 scale을 하지
  않는다”는 의미 외에 측정으로 남아 있지 않다.

### A-2. WebProcess prewarm — `f3402ae`

`8394799`의 1,100회 합성 loop 제거 뒤 결과다. 즉 아래 데이터는 이미
`workload=dom-minimal calls=0`인 축소 버전을 측정한다.

#### Naver

증거:

- `C:\bb10dev\BB10Browser44\device-results\b151-appfast-naver-abba-v4-20260730-173900\manifest.json`
- 같은 디렉터리의 `site-comparisons.csv`

전체 프로파일 순서는
`baseline, prewarm, baseline, prewarm, naver-media, baseline, naver-media,
combined, baseline, combined`다. prewarm 부분은 A-B-A-B이고 전체 요약은
baseline 네 번과 prewarm 두 번을 집계했다.

| 지표 | baseline → prewarm | 반복 |
|---|---:|---:|
| controller nav | `16770 → 13658` (`-3112`, `-18.557%`) | `4/2` |
| controller commit | `502 → 615` (`113`, `22.51%`) | `4/2` |
| native load finished | `14961 → 13539.5` (`-1421.5`, `-9.501%`) | `4/2` |
| FCP | `4993.5 → 4918` (`-75.5`, `-1.512%`) | `4/2` |
| DOMContentLoaded | `14639.5 → 13172.5` (`-1467`, `-10.021%`) | `4/2` |
| load event | `14777 → 13344` (`-1433`, `-9.698%`) | `4/2` |
| scroll p50 | `98 → 127` (`29`, `29.592%`) | `4/2` |
| scroll p95 | `205.5 → 240.5` (`35`, `17.032%`) | `4/2` |
| scroll max | `330.5 → 2594` (`2263.5`, `684.871%`) | `4/2` |

#### Daum

증거:

- `C:\bb10dev\BB10Browser44\device-results\b151-prewarm-daum-abab-v1-20260730-180000\manifest.json`
- 같은 디렉터리의 `site-comparisons.csv`

순서는 A-B-A-B-A-B였고 candidate 한 번이 reject되어 유효 수는 `3/2`다.

| 지표 | baseline → prewarm | 반복 |
|---|---:|---:|
| controller nav | `14539 → 15358.5` (`819.5`, `5.637%`) | `3/2` |
| controller commit | `994 → 1222.5` (`228.5`, `22.988%`) | `3/2` |
| native load finished | `12729 → 15212.5` (`2483.5`, `19.511%`) | `3/2` |
| FCP | `5319 → 6063.5` (`744.5`, `13.997%`) | `3/2` |
| DOMContentLoaded | `12371 → 14811` (`2440`, `19.724%`) | `3/2` |
| load event | `12700 → 15184.5` (`2484.5`, `19.563%`) | `3/2` |
| scroll p50 | `146 → 211` (`65`, `44.521%`) | `3/2` |
| scroll p95 | `370 → 345` (`-25`, `-6.757%`) | `3/2` |
| scroll max | `596 → 407.5` (`-188.5`, `-31.628%`) | `3/2` |

즉 Naver 첫 load는 `1421.5ms` 줄었지만 Daum은 `2483.5ms` 늘었다. 전역적으로
명확한 승자라고 할 수 없다. 이 두 A/B에는 RSS/commit/process memory 항목이
없다. prewarm on/off의 상시 메모리 비용이나 Slack 종료 시점 차이를 분리해 잰
기록은 **증거 없음**.

### A-3. visible-tile loading — `1c87508`

증거:

- `C:\bb10dev\BB10Browser44\device-results\b149-no-touch-ab-20260730-130212\manifest.json`
- 같은 디렉터리의 `site-comparisons.csv`

순서는
`baseline → large-image → visible-tiles → prepaint246 → prepaint3610 → baseline`이다.
visible-tiles는 한 번만 실행됐고 baseline이 앞뒤에 있지만 다른 후보가 사이에
있다. 사이트별 candidate는 모두 1회다.

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| Daum | `15149.5 → 14881` (`-268.5`, `-1.772%`) | `6804 → 6681` (`-123`, `-1.808%`) | `151 → 161` (`10`, `6.623%`) | `292.5 → 305` (`12.5`, `4.274%`) | `2/1` |
| DCInside | `20344 → 14025` (`-6319`, `-31.061%`) | `6356.5 → 4615` (`-1741.5`, `-27.397%`) | `51.5 → 34` (`-17.5`, `-33.981%`) | `278 → 235` (`-43`, `-15.468%`) | `2/1` |
| Google | `10341 → 3132` (`-7209`, `-69.713%`) | `4882 → 1748` (`-3134`, `-64.195%`) | 비교 행 없음 | 비교 행 없음 | `1/1` |
| Naver | `19400 → 15738` (`-3662`, `-18.876%`) | `7794.5 → 6609` (`-1185.5`, `-15.209%`) | `135.5 → 146` (`10.5`, `7.749%`) | `339.5 → 331` (`-8.5`, `-2.504%`) | `2/1` |
| Telegram | `5870 → 7597` (`1727`, `29.421%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/1` |
| YouTube | `11028 → 10013` (`-1015`, `-9.204%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `1/1` |

load는 6개 중 5개에서 개선됐고 Telegram은 회귀했다. 스크롤은 혼합이다.
candidate 단발이므로 방향성 증거는 있으나 강한 승격 근거는 아니다.

### A-4. 트랙패드 타이밍 — `5fca59b`

코드 주석 위치:

- `C:\bb10dev\BB10Browser44\main.c:21452`

`raw_y=1`의 `~80ms → ~32ms`는 timestamp 실측이 아니라 decay, impulse,
최근접 반올림 조건으로부터 계산한 dispatch 가능 시점이다.

변경 후 실기기 원본 로그는 남아 있다.

- `C:\bb10dev\BB10Browser44\device-results\b158-trackpad-manual-20260731-224301\trackpad-interaction.log`

같은 시각의
`C:\bb10dev\BB10Browser44\device-results\b158-trackpad-manual-20260731-224119`와
`C:\bb10dev\BB10Browser44\device-results\b158-trackpad-manual-20260731-224217`
디렉터리에는 설정/pre-capture만 있고 완성 결과 로그가 없다. 분석 결과 파일은
보존되지 않았다. 현재 원본에
`analyze-interaction-metrics.py --kind trackpad`를 다시 실행하면 다음 값이 나온다.

```text
records=280
interactions=30
dispatched=30
present_expected=30
presented=25
missing=5
input_to_move: n=30 p50=0 p95=0 p99=0 max=0
input_to_dispatch: n=30 p50=5 p95=24 p99=46 max=46
input_to_dispatch_return: n=30 p50=10 p95=36 p99=68 max=68
input_to_swap: n=25 p50=73 p95=296 p99=339 max=339
dispatch_to_swap: n=25 p50=71 p95=276 p99=332 max=332
dispatch_to_scroll: n=25 p50=54 p95=250 p99=308 max=308
max_loop_gap: n=30 p50=46 p95=79 p99=89 max=89
max_glib: n=30 p50=19 p95=64 p99=66 max=66
max_loop_work: n=30 p50=48 p95=97 p99=121 max=121
gap_count_over_33=43
gap_count_over_50=6
gap_count_over_100=0
freeze_candidates_ge_100=9
missing_sequence=43,44,60,61,62
```

이는 변경 후 한 세션의 절대값이지 120/0.75 대 96/0.65 A/B가 아니다. 변경 전
물리 로그와 같은 동작을 교대 측정한 기록은 **증거 없음**.

코드는 isolated impulse 종료 때 남은 velocity/fraction을 flush해 명목상 총 이동
거리를 보존하도록 되어 있다. 그러나 decay 0.75와 0.65의 실제 관성 거리 및
사용자 체감 비교는 **증거 없음**. 따라서 “거리/느낌이 바뀌지 않았다”고 실측으로
단정할 수 없다.

### A-5. scroll-settle 350 → 200ms — `06aae03`

선정 논리와 제한 고지는 다음에 있다.

- `C:\bb10dev\BB10Browser44\docs\WPE2444_SLACK_LOWMEM_REDDIT_TILES_B163_REPORT_20260802.md`
- 앱 `C:\bb10dev\BB10Browser44\main.c:248`은 이 값을 live rollback knob로 유지한다.

커밋 후인 2026-08-02에 생성된 물리 trackpad interaction 로그는 찾지 못했다.
기존 `b158-trackpad-manual-20260731-224301`은 이 커밋 전이다. 자동 Reddit
`scrollTo()` 데이터는 물리 settle 경로를 통과하지 않으므로 답이 될 수 없다.

결론: 실기기 물리 확인 결과는 **증거 없음**. 200ms는 설계상 96ms handoff 뒤
회복을 150ms 앞당기는 선택이지만, 물리 입력 관점에서는 아직 미검증 승격으로
보는 것이 맞다.

### A-6. idle prepaint 2/4/6 → 3/6/10 — `42048b6`

#### 교대 A/B

증거:

- `C:\bb10dev\BB10Browser44\device-results\b164-prepaint-ab-clean-20260802-r4\manifest.json`
- 같은 디렉터리의 `profile-coverage.csv`, `rejected-evidence.csv`,
  `site-comparisons.csv`

순서는 candidate3610 → baseline246 → candidate3610 → baseline246, 즉 B-A-B-A다.
8개의 사이트 결과 중 5개만 accept되고 3개가 reject됐다. Naver는 control 2회,
candidate 1회, Reddit은 control 1회, candidate 1회다.

| 사이트/지표 | 2/4/6 → 3/6/10 |
|---|---:|
| Naver controller nav | `10539 → 12772` (`2233`, `21.188%`) |
| Naver controller pre-nav | `132 → 120` (`-12`, `-9.091%`) |
| Naver controller commit | `579.5 → 577` (`-2.5`, `-0.431%`) |
| Naver controller FCP | `3755 → 5339` (`1584`, `42.184%`) |
| Naver controller DOM | `10314.5 → 12572` (`2257.5`, `21.887%`) |
| Naver controller load | `10410 → 12655` (`2245`, `21.566%`) |
| Naver native commit | `447.5 → 457` (`9.5`, `2.123%`) |
| Naver native load finished | `10407 → 12652` (`2245`, `21.572%`) |
| Naver native FCP | `3623 → 5219` (`1596`, `44.052%`) |
| Naver native DOM | `10182.5 → 12452` (`2269.5`, `22.288%`) |
| Naver native load event | `10278 → 12535` (`2257`, `21.96%`) |
| Naver scroll p50 | `92.5 → 77` (`-15.5`, `-16.757%`) |
| Naver scroll p95 | `211 → 192` (`-19`, `-9.005%`) |
| Naver scroll max | `3729.5 → 240` (`-3489.5`, `-93.565%`) |
| Naver frames >34ms | `35 → 35` (`0`, `0%`) |
| Naver frames >50ms | `33 → 27` (`-6`, `-18.182%`) |
| Reddit controller nav | `26013 → 22584` (`-3429`, `-13.182%`) |
| Reddit controller pre-nav | `1501 → 2847` (`1346`, `89.674%`) |
| Reddit controller commit | `2072 → 3259` (`1187`, `57.288%`) |
| Reddit controller FCP | `3630 → 4781` (`1151`, `31.708%`) |
| Reddit controller DOM | `6702 → 6335` (`-367`, `-5.476%`) |
| Reddit controller load | `25982 → 22490` (`-3492`, `-13.44%`) |
| Reddit native commit | `571 → 412` (`-159`, `-27.846%`) |
| Reddit native load finished | `24512 → 19737` (`-4775`, `-19.48%`) |
| Reddit native FCP | `2129 → 1934` (`-195`, `-9.159%`) |
| Reddit native DOM | `5201 → 3488` (`-1713`, `-32.936%`) |
| Reddit native load event | `24481 → 19643` (`-4838`, `-19.762%`) |
| Reddit scroll p50 | `217 → 244` (`27`, `12.442%`) |
| Reddit scroll p95 | `2222 → 2114` (`-108`, `-4.86%`) |
| Reddit scroll max | `34350 → 17918` (`-16432`, `-47.837%`) |
| Reddit frames >34ms | `35 → 35` (`0`, `0%`) |
| Reddit frames >50ms | `33 → 35` (`2`, `6.061%`) |

Naver에서는 초기 load/FCP가 명확히 나빠졌고 스크롤 p50/p95/max가 좋아졌다.
Reddit에서는 native 초기 load/FCP와 p95/max가 좋아졌지만 p50과 >50ms frame 수는
나빠졌다. 따라서 “초기 로드 회귀가 없다”는 결론은 낼 수 없다.

#### 후속 단발 회귀 확인

증거:

- `C:\bb10dev\BB10Browser44\device-results\b164-prepaint-3610-regression-20260802-r3\01-production-prepaint-3610\results.json`

이는 control 없는 candidate 단발이다.

- Naver: native `FCP=3838`, `load_finished=10784`, scroll
  `p50=86`, `p95=184`, `max=267`
- Daum: native `FCP=4470`, `load_finished=10192`, scroll
  `p50=145`, `p95=180`, `max=223`
- YouTube: native `load_finished=7271`, FCP/scroll 없음
- Telegram: native `load_finished=3850`, FCP/scroll 없음
- Reddit: native `load_finished=19744`, navigation false로 scroll count 0
- 이 실행에서는 UI/Web/Network가 끝까지 healthy였지만 RSS/commit 표본은 없다.

#### 메모리와 기존 기록의 정합성

이 B164 A/B에는 프로세스 RSS, system free memory, texture/tile memory가 없다.
3/6/10이 Slack의 133~148MB 저메모리 구간에서 종료를 앞당기는지에 대한 증거는
**없음**.

`idle-raster/upload 3→4`와 `prepaint viewports 2/4/6→3/6/10`은 서로 다른
노브이므로 앞선 제외 결과가 기계적으로 후자를 금지하지는 않는다. 그러나 둘 다
idle 시 CPU/타일/업로드 자원을 늘리는 방향이고, 실제 B164 결과에서도 Naver
초기 load/FCP 회귀가 나타났다. 따라서 기존 “hydration과 경쟁” 우려와 모순이
해소된 것이 아니라 trade-off가 다시 관찰된 상태다. 이 자료만으로 3/6/10을 전역
프로덕션 승자로 확정한 것은 근거가 부족하다.

## B. 구현 후보의 실제 측정 여부

### B-1. E1 런타임 노브

#### `large-image-async-visible`

측정함. 증거:

- `C:\bb10dev\BB10Browser44\device-results\b158-automated-optimization-ab-20260731-234022\large-image\manifest.json`
- `C:\bb10dev\BB10Browser44\device-results\b158-automated-optimization-ab-20260731-234022\large-image-analysis\site-comparisons.csv`

순서 `baseline → large-image → large-image → baseline`의 ABBA다. 유효 수는
baseline 10, candidate 9이며 Naver candidate 한 건이 reject됐다.

| 사이트 | native load finished | FCP | 반복 |
|---|---:|---:|---:|
| Daum | `13884.5 → 14010` (`125.5`, `0.904%`) | `5686.5 → 5919` (`232.5`, `4.089%`) | `2/2` |
| Naver | `14356 → 14588` (`232`, `1.616%`) | `4663.5 → 4758` (`94.5`, `2.026%`) | `4/3` |
| Telegram | `4510 → 4621` (`111`, `2.461%`) | 비교 행 없음 | `2/2` |
| YouTube | `9862 → 11652` (`1790`, `18.15%`) | 비교 행 없음 | `2/2` |

모든 load가 느려져 off 유지 근거가 있다.

#### `image-decoder-priority-boost`

측정함. 현 E5 계열 앱 측정 증거:

- `C:\bb10dev\BB10Browser44\device-results\b158-automated-optimization-ab-20260731-234022\image-priority\manifest.json`
- `C:\bb10dev\BB10Browser44\device-results\b158-automated-optimization-ab-20260731-234022\image-priority-analysis\site-comparisons.csv`

순서 `baseline → image-priority → image-priority → baseline`의 ABBA다. baseline
10, candidate 9이며 한 건이 reject됐다.

| 사이트 | native load finished | FCP | 반복 |
|---|---:|---:|---:|
| Daum | `13728.5 → 13705` (`-23.5`, `-0.171%`) | `5926 → 6002` (`76`, `1.282%`) | load `2/1` |
| Naver | `15571 → 17615` (`2044`, `13.127%`) | `5863 → 6408.5` (`545.5`, `9.304%`) | `4/4` |
| Telegram | `5976 → 5637` (`-339`, `-5.673%`) | 비교 행 없음 | `2/2` |
| YouTube | `14054 → 12267.5` (`-1786.5`, `-12.712%`) | `7682 → 8085` (`403`, `5.246%`) | load `2/2`, FCP `1/1` |

사이트별 혼합이고 핵심 Naver가 회귀해 off 유지와 정합한다. E4 원본 결과는 C-2에
별도로 적었다.

#### `loading-style-frame-coalesce`

측정함. 증거:

- `C:\bb10dev\BB10Browser44\device-results\b160-style-dns-screening-20260801-101526\manifest.json`
- 같은 디렉터리의 `site-comparisons.csv`

전체 순서는
`baseline → style-cache → style-coalesce → dns-link → dns-link →
style-coalesce → style-cache → baseline`이다. candidate는 사이트당 2회, baseline은
Daum만 1회이고 나머지는 2회다.

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| Daum | `10216 → 12899.5` (`2683.5`, `26.268%`) | `4389 → 5363.5` (`974.5`, `22.203%`) | `108 → 162.5` (`54.5`, `50.463%`) | `227 → 397` (`170`, `74.89%`) | `1/2` |
| Naver | `12980 → 12742` (`-238`, `-1.834%`) | `4579 → 4352.5` (`-226.5`, `-4.946%`) | `87.5 → 97.5` (`10`, `11.429%`) | `194 → 223.5` (`29.5`, `15.206%`) | `2/2` |
| Telegram | `5406.5 → 5308.5` (`-98`, `-1.813%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |
| YouTube | `11128 → 8795.5` (`-2332.5`, `-20.961%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |

Daum과 스크롤 회귀 때문에 off 유지 근거가 있다.

#### `messageport-handler-coalescing`

측정함. 증거:

- `C:\bb10dev\BB10Browser44\device-results\b159-worker-screening-20260801-033721\manifest.json`
- 같은 디렉터리의 `profile-coverage.csv`, `site-comparisons.csv`

16-profile 대칭 순서는
`baseline, worker128, worker256, worker512, messageport, 128+messageport,
256+messageport, 512+messageport, 512+messageport, 256+messageport,
128+messageport, messageport, worker512, worker256, worker128, baseline`이다.
독립 messageport와 각 조합 모두 4개 사이트에서 사이트당 2회 유효했다.

독립 messageport 결과:

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| Daum | `11136 → 13850` (`2714`, `24.371%`) | `4936.5 → 5926.5` (`990`, `20.055%`) | `115 → 154` (`39`, `33.913%`) | `235.5 → 291` (`55.5`, `23.567%`) | `2/2` |
| Naver | `13332.5 → 14311` (`978.5`, `7.339%`) | `4582.5 → 4816` (`233.5`, `5.095%`) | `89.5 → 92` (`2.5`, `2.793%`) | `226 → 263` (`37`, `16.372%`) | `2/2` |
| Telegram | `4264 → 6898.5` (`2634.5`, `61.785%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |
| YouTube | `11080.5 → 12545.5` (`1465`, `13.221%`) | `7840 → 7719` (`-121`, `-1.543%`) | 비교 행 없음 | 비교 행 없음 | load `2/2`, FCP `1/1` |

load가 네 사이트 모두 느려져 off 유지 근거가 명확하다.

#### `worker-microtask-budget`

측정함. 128/256/512는 위 B159 대칭 매트릭스, 32/64/96은 B-4의 B161
ABCCBA에 있다. 결과가 사이트별로 엇갈려 0 유지와 정합한다.

#### `dom-cache-preserve-hits`

측정함. 증거:

- `C:\bb10dev\BB10Browser44\device-results\b155-e3-production-dom-abba-r3\manifest.json`
- `C:\bb10dev\BB10Browser44\device-results\b155-e3-production-dom-abba-r3-analysis\site-comparisons.csv`

순서 `baseline → dom-cache → dom-cache → baseline`의 ABBA다. baseline 10,
candidate 8이고 candidate Naver 두 건이 reject됐다.

| 사이트 | native load finished | FCP | 반복 |
|---|---:|---:|---:|
| Daum | `14906 → 16392.5` (`1486.5`, `9.972%`) | `6428.5 → 7357` (`928.5`, `14.443%`) | `2/2` |
| Naver | `14032.5 → 17069` (`3036.5`, `21.639%`) | `4509 → 5960.5` (`1451.5`, `32.191%`) | `4/2` |
| Telegram | `5561.5 → 5787.5` (`226`, `4.064%`) | 비교 행 없음 | `2/2` |
| YouTube | `12082 → 12215.5` (`133.5`, `1.105%`) | 비교 행 없음 | `2/2` |

모든 load가 느려져 off 유지 근거가 있다.

#### `qnx-render-timer-fallback`

설정 파서와 off 기본값은 앱 `main.c:3728`, `main.c:8101`,
`config/settings.conf:29`에 있다. 이를 on으로 둔 프로파일, 결과 디렉터리 또는
성능 비교는 찾지 못했다. **증거 없음**.

### B-2. style/selector 캐시

4096/2048 조합은 측정했다. 2048/1024 조합은 **증거 없음**.

증거는 B160 경로의 `production-style-cache`다.

- `C:\bb10dev\BB10Browser44\device-results\b160-style-dns-screening-20260801-101526\manifest.json`
- 같은 디렉터리의 `profile-coverage.csv`, `site-comparisons.csv`

전체 순서는 B-1에 적은 대칭 순서이며 style-cache 후보는 사이트당 2회다.

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| Daum | `10216 → 11713.5` (`1497.5`, `14.658%`) | `4389 → 5031` (`642`, `14.627%`) | `108 → 136` (`28`, `25.926%`) | `227 → 237.5` (`10.5`, `4.626%`) | `1/2` |
| Naver | `12980 → 12489.5` (`-490.5`, `-3.779%`) | `4579 → 4278.5` (`-300.5`, `-6.563%`) | `87.5 → 77` (`-10.5`, `-12%`) | `194 → 196.5` (`2.5`, `1.289%`) | `2/2` |
| Telegram | `5406.5 → 5247.5` (`-159`, `-2.941%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |
| YouTube | `11128 → 8688` (`-2440`, `-21.927%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |

4096/2048은 Naver/Telegram/YouTube load를 줄였지만 Daum load/FCP/scroll을
악화했다. RSS/commit 증가량을 함께 잰 기록은 **증거 없음**. 따라서 1024/512를
“측정된 최적 메모리 지점”이라고 할 수는 없고, 혼합 성능 결과 뒤 보수적 기본값을
유지한 상태다.

### B-3. `fcp-image-admission`

“설정 파일에 없어서 기기 A/B가 불가능하다”는 부분은 정확하지 않다.

- 앱 `C:\bb10dev\BB10Browser44\main.c:3720`이 설정 파일에 키가 없어도
  `e1_boolean_setting("fcp-image-admission", false)`를 등록한다.
- `C:\bb10dev\BB10Browser44\tools\windows\Run-WPE2444LiveBenchmark.ps1:1385-1387`
  에 `production-fcp-image-admission` 프로파일이 있고, `:1481`에서 설정을 실행
  파일에 주입한다.
- 일반 `config/settings.conf`에 노출되지 않은 hidden/default-off 후보인 것은
  맞다. 의도적으로 숨겼는지 단순 누락인지 설명하는 커밋 본문/문서는 **증거 없음**.

실제 A/B 시도는 두 번 있었으나 둘 다 candidate 시작 단계에서 controller ready가
오지 않아 결과 0건으로 끝났다.

1. `C:\bb10dev\BB10Browser44\device-results\b161-e5-fcp-image-abba-20260801-1518\02-production-fcp-image-admission\summary.json`
   - `status=failed`
   - `error=Live controller did not publish ready for UI pid=414232674`
   - `result_count=0`, `protocol_miss_count=96`
2. `C:\bb10dev\BB10Browser44\device-results\b162-fcp-image-admission-abba-r1\02-production-fcp-image-admission\summary.json`
   - `status=failed`
   - `error=Live controller did not publish ready for UI pid=626917479`
   - `result_count=0`, `protocol_miss_count=96`

두 캠페인 모두 baseline 뒤 candidate에서 중단돼 ABBA가 완성되지 않았다. 따라서
기능을 켜려는 시도는 있었지만 성능 수치는 **증거 없음**.

### B-4. worker microtask 32/64/96

값 추가 뒤 실제 측정했다.

증거:

- `C:\bb10dev\BB10Browser44\device-results\b161-worker-32-64-96-abccba-20260801\manifest.json`
- 같은 디렉터리의 `profile-coverage.csv`, `site-comparisons.csv`

순서는
`baseline → 32 → 64 → 96 → 96 → 64 → 32 → baseline`의 ABCCBA다.
baseline/32/64는 각 사이트 `2/2`, 96은 Naver candidate 한 건 reject로 Naver만
`2/1`이고 나머지는 `2/2`다.

| budget | 사이트 | native load finished | FCP |
|---:|---|---:|---:|
| 32 | Daum | `10060.5 → 10612` (`551.5`, `5.482%`) | `4369 → 4490` (`121`, `2.77%`) |
| 32 | Naver | `12548 → 10955` (`-1593`, `-12.695%`) | `4366 → 3818` (`-548`, `-12.552%`) |
| 32 | Telegram | `4201.5 → 4255.5` (`54`, `1.285%`) | 비교 행 없음 |
| 32 | YouTube | `8289.5 → 8554.5` (`265`, `3.197%`) | 비교 행 없음 |
| 64 | Daum | `10060.5 → 11684` (`1623.5`, `16.137%`) | `4369 → 5082` (`713`, `16.32%`) |
| 64 | Naver | `12548 → 11836` (`-712`, `-5.674%`) | `4366 → 4156` (`-210`, `-4.81%`) |
| 64 | Telegram | `4201.5 → 4284.5` (`83`, `1.975%`) | 비교 행 없음 |
| 64 | YouTube | `8289.5 → 10190` (`1900.5`, `22.927%`) | 비교 행 없음 |
| 96 | Daum | `10060.5 → 11176.5` (`1116`, `11.093%`) | `4369 → 4633` (`264`, `6.043%`) |
| 96 | Naver | `12548 → 10829` (`-1719`, `-13.699%`) | `4366 → 3780` (`-586`, `-13.422%`) |
| 96 | Telegram | `4201.5 → 4774.5` (`573`, `13.638%`) | 비교 행 없음 |
| 96 | YouTube | `8289.5 → 7594` (`-695.5`, `-8.39%`) | 비교 행 없음 |

Naver는 세 값 모두 좋아졌지만 Daum/Telegram은 모두 나빠졌고 YouTube도 값별로
엇갈렸다. 전역 winner가 없어 0 유지와 정합한다. 정확히 32/64/96을 선택한
계기를 설명하는 측정 또는 커밋 본문은 **증거 없음**. 엔진 커밋은 단지 허용값을
0/128/256/512에서 32/64/96까지 확장한다.

### B-5. link DNS prefetch와 preconnect

`production-dns-link`는 측정했다.

증거:

- `C:\bb10dev\BB10Browser44\device-results\b160-style-dns-screening-20260801-101526\manifest.json`
- 같은 디렉터리의 `site-comparisons.csv`

B160 대칭 순서 안에서 dns-link 후보는 사이트당 2회, baseline은 Daum 1회,
나머지 2회다.

| 사이트 | native load finished | FCP | scroll p50 | scroll p95 | 반복 |
|---|---:|---:|---:|---:|---:|
| Daum | `10216 → 12920.5` (`2704.5`, `26.473%`) | `4389 → 5455.5` (`1066.5`, `24.299%`) | `108 → 139.5` (`31.5`, `29.167%`) | `227 → 266` (`39`, `17.181%`) | `1/2` |
| Naver | `12980 → 14141.5` (`1161.5`, `8.948%`) | `4579 → 4825` (`246`, `5.372%`) | `87.5 → 108.5` (`21`, `24%`) | `194 → 247` (`53`, `27.32%`) | `2/2` |
| Telegram | `5406.5 → 5658.5` (`252`, `4.661%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |
| YouTube | `11128 → 11934` (`806`, `7.243%`) | 비교 행 없음 | 비교 행 없음 | 비교 행 없음 | `2/2` |

네 사이트 load가 모두 나빠져 `dns-prefetch=naver` 유지 근거가 명확하다.

`production-preconnect-naver`는 다음 경로에서 ABBA를 시도했으나 첫 A의 두 번의
시도에 debug tail/maps/slog만 남고 `run.json`도 생성되지 않았다.

- `C:\bb10dev\BB10Browser44\device-results\b164-preconnect-naver-20260802\20260802-110337-884cd421-preconnect-ABBA`

로그에는 `APP_TERMINATION_SIGNAL signal=015`가 있고 B 프로파일까지 도달하지
못했다. 따라서 preconnect 성능 결과는 **증거 없음**.

## C. 엔진 작업

### C-1. PGO E1 대 E3

찾은 가장 가까운 before/after는 다음 두 캠페인이다.

- 비-PGO E1:
  `C:\bb10dev\BB10Browser44\device-results\b147-e1-cache-aware-final-20260730-0710\results.csv`
- PGO-use E3:
  `C:\bb10dev\BB10Browser44\device-results\b147-e3-cache-aware-final-20260730-0725\results.csv`
- 각 디렉터리의 `effective-settings.txt`는 byte-for-byte 동일했다.

사이트 순서는 같지만 E1 전체를 끝낸 뒤 E3 전체를 실행한 순차 before/after다.
E1/E3를 A-B-A 또는 ABBA로 교대한 시험은 아니다. cache/time/network drift를
제거하지 못한다.

`native_load_finished_ms`의 원본 유효값 배열과 중앙값은 다음과 같다.

| 사이트 | E1 raw → median | E3 raw → median | median delta |
|---|---:|---:|---:|
| Naver | `[28592,27976,31438] → 28592` | `[25116,24999,24495] → 24999` | `-3593` |
| Daum | `[33102,27610,35685] → 33102` | `[30153,27683,29880] → 29880` | `-3222` |
| YouTube | `[42546,32571] → 37558.5` | `[35494,37732] → 36613` | `-945.5` |
| Telegram | `[15038,14176] → 14607` | `[15418,9829] → 12623.5` | `-1983.5` |

이 구형 결과의 `first_contentful_paint_ms`는 모두 `-1`이라 FCP 비교는 없다.

Slack은 성능 비교가 성립하지 않는다.

- E1: controller navigation `123343`에서 load-timeout이었으나 UI/Web/Network는
  관찰됐다.
- E3: navigation wait `300155` 뒤 app process가 관찰되지 않았고 summary는
  unbound terminal ACK 실패다.

따라서 일반 4개 사이트에서 E3 중앙값이 짧아진 순차 자료는 있지만, 엄밀한
PGO-only 교대 A/B는 **증거 없음**. PGO 파이프라인의 성공 판정은 profile-use
provenance, 빌드 gate, ABI/서명/기능 생존을 통과한 것이지 통계적 성능 gate를
통과한 것이 아니다.

Slack `r06` 누락으로 Slack 경로가 profile에 직접 들어가지 않은 것은 맞다.
그 결과가 Slack에서 실제 회귀를 만들었는지 비교한 자료는 **증거 없음**. 미학습
경로의 코드 배치가 불리할 가능성은 일반적 위험 추론일 뿐 이 저장소에서 측정된
결론은 아니다.

### C-2. E4 image decode priority

기기에서 측정한 뒤 E5에서 제외한 흐름과 결과가 정합한다.

증거:

- 원본:
  `C:\bb10dev\BB10Browser44\device-results\b154-e4-image-priority-abba-r2`
- 분석:
  `C:\bb10dev\BB10Browser44\device-results\b154-e4-image-priority-abba-r2-analysis`
- E5 제외 gate:
  `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-qnx-fcp-image-admission-e5.sh:70`

순서는 `baseline1000 → image-priority-on → image-priority-on → baseline1000`의
ABBA다. 전체 20개 결과 중 18개 accept, 2개 reject다. 분석기의 비교 catalog에
legacy 이름 `image-priority-on`이 없어 생성 `site-comparisons.csv`는 비었지만
원본 `results.json`에는 아래 값이 있다.

| 사이트 | baseline raw/median | E4 raw/median | 결과 |
|---|---:|---:|---:|
| Daum load | `[10935] → 10935` | `[13159,10325] → 11742` | `807` 느림 |
| Daum FCP | `[4907] → 4907` | `[5712,4731] → 5221.5` | `314.5` 느림 |
| Naver load | `[15810,15225,12345] → 15225` | `[13793,14515,13771,14196] → 13994.5` | `-1230.5` |
| Naver FCP | `[6438,4664,5570] → 5570` | `[4581,5050,5559,4778] → 4914` | `-656` |
| Telegram load | `[3816,6588] → 5202` | `[6276,5650] → 5963` | `761` 느림 |
| YouTube load | `[10257,11096] → 10676.5` | `[9766,14628] → 12197` | `1520.5` 느림 |

Naver는 개선됐지만 나머지 세 사이트 load는 회귀했다. E5 스크립트가 E4 marker를
발견하면 `E5 excludes the E4 image priority experiment`로 실패시키는 것은 이
혼합/회귀 자료와 정합한다. 다만 “이 수치 때문에 배제했다”는 명시적 커밋 본문은
**증거 없음**.

### C-3. mimalloc

#### 원본 기기 프로브

최종 원본 경로:

`C:\bb10dev\BB10Browser_2444\artifacts\mimalloc-qnx-arm-v232-r14-20260727-004310\device-validation-20260726-154352Z`

핵심 파일:

- `MIMALLOC_DEVICE_VALIDATION_MANIFEST.txt`
- `functional-probe.log`
- `stress-probe.log`
- `device-result-sha256.txt`

manifest 원본 값:

```text
process_cold_runs=30
warm_cache_runs=100
process_cold_elapsed_median_us=1470996
warm_cache_elapsed_median_us=1017259
stress_seconds=900
stress_iterations=4669
external_sample_count=39
external_sample_last_elapsed_us=874250402
private_reservation_first_bytes=90112
private_reservation_last_bytes=134819840
private_reservation_peak_bytes=134918144
resident_first_bytes=184320
resident_last_bytes=134942720
resident_peak_bytes=134975488
status=device-rooted-package-functional-stress-passed
```

`stress-probe.log`의 직접 비교값:

```text
stress_system_churn_us=310137038
stress_mimalloc_churn_us=274832107
elapsed_ms=902619
current_rss=134217728
current_commit=134217728
peak_rss=138412032
peak_commit=138412032
result=pass
```

고정 hash:

```text
functional-probe.log=589621fb97f79b0ec9c538cb0d5571a0f16ab315a8be4016618629dba1b7fe07
stress-probe.log=96449e751052e9a586126ac504bd6762601189bff8743839da5670ba01fd05a4
MIMALLOC_DEVICE_VALIDATION_MANIFEST.txt=8f73740c47ba70acfb63296809b1d24717950e0ff1b8294759c7a026ed01dc08
installed-functional-mimalloc-qnx-arm-probe=0103359dd104dacf46f3e2fd080de113046501b9b00ff86d41d25149a429d3c0
installed-mimalloc-qnx-arm-probe=0103359dd104dacf46f3e2fd080de113046501b9b00ff86d41d25149a429d3c0
```

#### 무엇을 증명하고 무엇을 증명하지 않는가

이 결과는 명시적 `mi_*` API, 정적 링크, pthread-key TLS를 쓴 독립 프로브의
기능/장시간 stress 생존과 churn microbenchmark를 증명한다. 오히려 위 stress
churn은 mimalloc 값 `274832107`이 system 값 `310137038`보다 작다.

반면 실제 WebProcess에서 system allocator와 mimalloc을 교대해 Naver/Slack/
YouTube load, typing, RSS를 비교한 기록은 **증거 없음**. 따라서 “성능이 좋지
않아서 탈락했다”는 판정 수치도 **증거 없음**.

동적 TLS 문제는 QNX/BB10 loader의 DSO/dlopen 경로에서 compiler TLS
(`PT_TLS`, `.tdata/.tbss`, TLS relocation)에 안전하게 의존할 수 없다는
portability/loader 위험이다. 구현은 compiler TLS를 pthread-key TLS로 바꾸고
TLS segment/relocation이 있으면 gate에서 거부해 이 위험을 줄였다. 이는 성능이
나쁘다는 증거가 아니다.

system 기본 유지의 실증적 의미는 “실제 브라우저 A/B에서 아직 이기지 못했다”가
아니라 “실제 브라우저 A/B를 완료하지 못해 승격 조건을 충족하지 못했다”에 가깝다.
교차 free/ABI/전역 interposition 위험 때문에 explicit API 범위만 검증했고,
PGO 계보에서는 불확실한 allocator를 제외했다.

엔진 근거:

- `C:\bb10dev\BB10Browser_2444\tools\wpe\finalize-wpe2444-e2-postbuild-v1.sh:1169-1173`
  의 `allocator_policy=system`, `mimalloc_compile_time=off`
- `C:\bb10dev\BB10Browser_2444\tools\wpe\build-wpe2444-bootstrap.sh`의 동일한
  promotion gate들

즉 최종 판정은 **프로브 성공 + production 성능 미검증 + ABI/운영 위험 때문에
미승격**이며, 측정된 성능 패배가 아니다.

## D. B164 설정 fingerprint 블로커

질문서의 인식은 맞다.

현재 Mac 소스 `C:\bb10dev\BB10Browser44\config\settings.conf` 대응 파일은 LF
기준 `4053` bytes, SHA-256
`7f9696b97114bceebba10fbcef928456c85976b559bd9c4b38b69a8c84e3985b`다. Windows
staging CRLF로 정규화하면 다음과 같다.

```text
bytes=4215
sha256=d86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f
```

현재 B163 고정값은 다음이다.

```text
bytes=4214
sha256=05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585
```

갱신이 필요한 실행 코드 지점:

1. `C:\bb10dev\BB10Browser44\tools\windows\Build-WPE2444Bar.ps1:87-92`
   - hash 분기와 `$expectedHotBaselineSettingsBytes`
2. `C:\bb10dev\BB10Browser44\tools\windows\Audit-WPE2444Bar.ps1:97-102`
   - hash 분기와 `$expectedHotBaselineSettingsBytes`
3. `C:\bb10dev\BB10Browser44\tools\windows\Build-WPE2444E5ConsolidatedBar.ps1:34-38`
   - `$expectedAppSettingsSha256`

단순히 `BuildId >= 163`의 값을 덮어쓰면 과거 B163 BAR 재감사가 깨진다. 새 B164
계층을 추가해야 한다.

```powershell
$expectedHotBaselineSettingsSha256 = if ($BuildId -ge 164) {
    'd86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f'
} elseif ($BuildId -ge 163) {
    '05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585'
} else {
    '84d16f8e901edfd2b43253ca00010eaecaf4986286f205846f34f5ccb612db24'
}
$expectedHotBaselineSettingsBytes = if ($BuildId -ge 164) {
    [long]4215
} else {
    [long]4214
}
```

Audit 쪽은 `$ExpectedBuildId`, E5 consolidated 쪽은 그 스크립트의 `$BuildId`에
맞춰 같은 164/163/이전 분기를 쓰면 된다.

추가 확인 결과:

- `Build-WPE2444Bar.ps1`의 `settings_sha256` 및
  `hot_baseline_settings_sha256` provenance 행은 staging된 실제 파일에서 동적으로
  생성되므로 별도 고정값 수정이 필요 없다.
- `Audit-WPE2444E5ConsolidatedBar.ps1`은 caller가 넘긴
  `ExpectedSettingsSha256`을 사용하므로 자체 새 상수는 없다.
- `Run-WPE2444LiveBenchmark.ps1`과 `Run-WPE2444NoTouchAB.ps1`의 기본
  3/6/10 및 rollback control `production-prepaint-246`은 이미 `42048b6`에서
  함께 갱신됐다. `production-prepaint-246`은 의도적인 control이므로 3/6/10으로
  바꾸면 안 된다.
- `Build/Audit-WPE2444E4ImageDecodeBar.ps1`의 과거 B160 지문과 B163 보고서의
  과거 hash는 역사적 artifact/evidence라 갱신 대상이 아니다.

따라서 현재 상태에서 B164 일반 BAR 패키징은 질문서가 적은 identity mismatch로
중단되는 것이 맞다.

## E. “증거 없음” 항목만의 다음 측정 순서

아래에는 이미 충분히 패배가 측정된 large-image, DOM cache, MessagePort,
DNS-link 등은 넣지 않았다. 새 엔진 빌드가 필요 없는 것과 이미 프로덕션에 승격된
것을 우선했다.

| 순서 | 아직 없는 증거 | 방법/비용 | 우선 이유 |
|---:|---|---|---|
| 0 | B164 패키징 지문 | 위 3개 스크립트의 BuildId 164 분기 수정; 앱 빌드만 | 측정 전에 BAR 생성 자체를 막는 선행 블로커 |
| 1 | settle 200 대 350의 물리 입력, trackpad 96/0.65 대 120/0.75의 거리/체감 | 설정 교대 + 물리 trackpad 로그. 최근접 반올림까지 비교하려면 이전/현재 앱 BAR만 교대; 엔진 빌드 없음 | 이미 프로덕션이고 사용자 입력 반응에 직접 영향 |
| 2 | prepaint 3/6/10의 반복 load/scroll 및 RSS/Slack 생존 | 2/4/6↔3/6/10 ABBA를 최소 3 cycle, Naver/Reddit/Slack별 process RSS와 system free memory 동시 수집; 설정만 | 이미 프로덕션이며 현재 자료에 Naver 초기 load 회귀와 메모리 공백이 있음 |
| 3 | prewarm 상시 메모리 비용과 다사이트 일관성 | on/off ABBA, Naver/Daum/Slack, 시작 전·FCP·load·idle RSS/commit; 설정만 | 이미 프로덕션인데 기존 결과가 Naver/Daum에서 반대 방향 |
| 4 | JIT의 남은 격리 비교 | baseline1000↔off ABBA, concurrent on↔off, scale 50/75/100, threshold 500↔1000을 각각 한 변수씩; 설정과 process restart만 | 이미 프로덕션이나 현재 승격 근거가 부분적 |
| 5 | PGO의 엄밀한 효과 | 보존된 E1/E3 BAR가 있으면 새 엔진 빌드 없이 A-B-B-A 설치 교대; 동일 캐시 정책과 사이트 순서. 없으면 엔진 재빌드 필요 | 이미 프로덕션이고 작업 규모가 컸으나 현재는 순차 before/after뿐 |
| 6 | `fcp-image-admission` 성능 | 기존 E5 엔진에서 controller-ready 실패 원인만 먼저 고친 뒤 ABBA; 설정 주입 가능, 엔진 빌드 없음 | 기능은 이미 엔진에 있으나 두 시도 모두 결과 0 |
| 7 | `qnx-render-timer-fallback` | on/off ABBA; 설정만 | 성능 증거가 완전히 없지만 미승격 후보라 우선순위 낮음 |
| 8 | style/selector 2048/1024 및 cache별 RSS | 1024/512↔2048/1024 ABBA + RSS; 설정만 | 4096/2048은 측정됐지만 중간값과 메모리 trade-off가 없음 |
| 9 | `preconnect=naver` | 첫 A에서의 signal 015 원인을 제거한 뒤 ABBA; 설정만 | 현재 시도는 B에 도달하지 못해 결과 0, 미승격 후보 |
| 10 | mimalloc 실제 WebProcess 성능/안전성 | system/mimalloc을 동일 엔진 계보에서 선택 가능한 형태로 통합하고 site/RSS/typing soak A/B; 엔진 빌드 필요 | 비용과 ABI 위험이 가장 크고 아직 프로덕션 미승격 |

visible-tiles에는 약하지만 실제 단발 증거가 있고, worker 32/64/96과 E4에는
교대 증거가 있으므로 이 “증거 없음 전용” 목록에서는 제외했다. 다만 승격 확신을
높이려면 visible-tiles 반복 ABBA와 B164 prepaint 반복을 함께 수행하는 편이 좋다.
