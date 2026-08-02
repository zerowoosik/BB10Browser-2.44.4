# Codex 답변서 2 — 다음 최적화 경로 (2026-08-02)

대상 질문서:
`C:\bb10dev\BB10Browser44\docs\CODEX_QUESTIONS_NEXT_OPTIMIZATION_20260802.md`

검토 기준:

- 앱: `C:\bb10dev\BB10Browser44`, HEAD
  `42048b622aea4148171c804d09bebc4dee9c95d7`
- 엔진: `C:\bb10dev\BB10Browser_2444`, HEAD `a4a876a`
- 현재 프로덕션 엔진: E5 consolidated / PGO-use(E3 계보)
- 기기: BlackBerry Q20 / QNX 8 / ARMv7 softfp

이 문서에서 `증거 없음`은 저장소·Windows 보존 결과·현재 기기 읽기 전용 확인 중
해당 결론을 뒷받침하는 원본을 찾지 못했다는 뜻이다. 새 계산이나 해석은 반드시
`이번 답변의 계산` 또는 `가설`로 구분했다.

## 결론 요약

| 질문 | 결론 |
|---|---|
| WebCore 계측을 한 번도 안 썼나 | 아니다. B160에서 Naver·Daum·YouTube·Telegram에 coarse phase 계측을 실제로 켰다. 다만 로그가 실행 사이에 누적됐고 JSC GC 계측도 동시에 켜져 있었다. 현재 E5에 추가된 style subphase의 실기기 출력은 `증거 없음`이다. |
| 지금 다시 켤 수 있나 | 기존 E5 Debug BAR에서 설정만으로 가능하다. 엔진 재빌드는 필요 없다. Release는 앱의 `build-release-quiet`가 강제로 끈다. |
| Naver/Daum 반대 반응을 조사했나 | 기존 문서의 정식 원인 분석은 `증거 없음`. 이번에 B160 원본을 분리하면 Naver는 적은 횟수의 매우 긴 style/layout stall, Daum은 매우 많은 incremental update 호출이라는 구조 차이가 보인다. 인과관계 확정은 아니다. |
| 일을 줄이는 최적화가 있었나 | 있었다. 현재 6,768-rule 콘텐츠 필터 자체가 광고·추적 JS/자원을 차단한다. Naver A/B에서 필터를 끄면 요청 `+10`, FCP `+267ms`, loadEvent `+3054ms`, free RAM 중앙값 `-19MB`였다. 다만 현재 사이트별 차단 URL/KB/script 수는 `증거 없음`이다. |
| 현재 A/B 신뢰도 | 후보당 1~2회인 많은 결과로 1~3초를 확정하기에는 부족하다. 같은 캠페인 안의 baseline도 `1.146~2.990초` 범위로 움직였다. |
| `fcp-image-admission` 실패 원인 | 엔진 크래시가 아니다. 앱 `main.c`의 clean-profile 검사가 `fcp-image-admission=off`만 허용하면서 하네스는 `on`을 넣는다. 그래서 controller ready가 구조적으로 나오지 않았다. 앱 BAR만 수정하면 된다. |
| preconnect 실패 원인 | 후보 B에 도달하기 전 Release BAR의 A에서 실패했다. Release가 `startup-timing`을 강제 off하는데 startup 하네스는 이를 필요로 한다. Debug BAR로 재실행하면 되고 엔진 빌드는 필요 없다. |
| mimalloc을 지금 설정으로 켤 수 있나 | 현재 E5/PGO wrapper는 selector를 지우는 `system-allocator-clear-only`다. 현재 엔진에서는 설정만으로 켤 수 없다. 다만 mimalloc이 들어간 옛 E1 BAR/볼륨은 Windows에 남아 있어 구형 E1 계보의 A/B는 새 엔진 빌드 없이 가능하다. |
| Brotli가 꺼져 있나 | 아니다. 현재 B163 E5 BAR에 Brotli decoder가 들어 있고, 과거 Q20 실응답 decode도 통과했다. |
| 바로 할 일 | ① phase 로그 격리/통계 하네스 보강, ② 현재 프로덕션 후보 rollback A/B, ③ E5 phase/style/image 계측, ④ 앱-only 실패 하네스 수정, ⑤ 그 결과가 요구할 때만 엔진 1회 통합 빌드다. |

---

## 1. WebCore 단계별 계측

### 1-1. 실제로 켜서 수집한 결과

**있다.** 질문서의 “아직 안 썼다”는 전제는 coarse phase 계측에 대해서는
사실이 아니다.

원본 결과 디렉터리:

1. `C:\bb10dev\BB10Browser44\.device\site-tests\20260801-111026-e4bb78e3-b160-phase-naver`
2. `C:\bb10dev\BB10Browser44\.device\site-tests\20260801-111329-cd9dd7f1-b160-phase-daum`
3. `C:\bb10dev\BB10Browser44\.device\site-tests\20260801-111643-5912c7b1-b160-phase-youtube`
4. `C:\bb10dev\BB10Browser44\.device\site-tests\20260801-111946-d90ea796-b160-phase-telegram`

각 디렉터리의 근거 파일은 `child.stderr.log`, `timing.log`,
`settings.test.conf`, `result.json`이다. 네 `result.json` 모두
`success=true`이고, 75초 뒤 UI/Web/Network process가 모두 살아 있었다.

네 실행의 실제 공통 설정은 다음과 같다.

```text
child-log-dir=/dev/shmem
content-filter=on
image-decoder-priority-boost=off
jsc-concurrent-jit=off
jsc-jit=baseline
jsc-ram=768
webcore-phase-report-ms=5000
jsc-baseline-threshold=1000
jsc-jit-scale=100
app-diagnostics=on
diagnostic-trace=off
jsc-gc-telemetry=on
webcore-phase-telemetry=on
```

#### 원본 출력 예시 — Naver 첫 보고 구간

아래는 Naver `child.stderr.log`의 마지막 `page-commit` 뒤 원문을 변경하지 않고
옮긴 것이다.

```text
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=page-commit generation=1 first_eligible_display_sequence=2 clock_valid=1
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=phase-summary generation=1 window_us=5546578 phase=html-parse calls=5 total_us=804742 max_us=506615 over_8ms=4 over_16ms=4 over_33ms=4 over_100ms=3
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=phase-summary generation=1 window_us=5546578 phase=script-parse-eval calls=34 total_us=629492 max_us=457263 over_8ms=9 over_16ms=4 over_33ms=1 over_100ms=1
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=phase-summary generation=1 window_us=5546578 phase=style-resolve calls=9 total_us=1049490 max_us=1026324 over_8ms=2 over_16ms=1 over_33ms=1 over_100ms=1
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=phase-summary generation=1 window_us=5546578 phase=layout calls=3 total_us=208488 max_us=205467 over_8ms=1 over_16ms=1 over_33ms=1 over_100ms=1
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=phase-summary generation=1 window_us=5546578 phase=render-update calls=2 total_us=213524 max_us=213524 over_8ms=1 over_16ms=1 over_33ms=1 over_100ms=1
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=first-frame-complete proxy=post-swap-return-not-presentation generation=1 display_sequence=2 since_commit_us=5823555 clock_valid=1
```

다른 사이트의 원본 first-frame marker:

```text
Daum:    event=first-frame-complete proxy=post-swap-return-not-presentation generation=1 display_sequence=2 since_commit_us=5413630 clock_valid=1
YouTube: event=first-frame-complete proxy=post-swap-return-not-presentation generation=1 display_sequence=1 since_commit_us=1883439 clock_valid=1
Telegram:event=first-frame-complete proxy=post-swap-return-not-presentation generation=1 display_sequence=2 since_commit_us=4036805 clock_valid=1
```

YouTube의 `page-commit` 한 줄은 stderr 동시 출력이 섞여 다음처럼 손상돼 있다.

```text
[WEBKIT] BB10_WPE2444_WEBCORE_PHASE_TELEMETRY_V1 event=page-commit generation=Unable to interpret GL_VERSION string:
```

이는 로그 행 단위 atomicity가 보장되지 않는다는 추가 계측 품질 문제다.

#### 75초 구간 합계

아래 표는 원본 한 줄이 아니라, 각 파일의 **마지막** `event=page-commit` 이후
모든 `phase-summary` reset window를 합산한 이번 답변의 계산이다. `max_us`는
구간의 최대값이고 threshold 횟수는 합계다.

Naver (`phase-summary` 원본 행 310개):

| phase | calls | total_us | max_us | >=8ms | >=16.667ms | >=33.333ms | >=100ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| html-parse | 50 | 6547722 | 3997525 | 8 | 8 | 8 | 7 |
| script-parse-eval | 52 | 8480515 | 3954216 | 22 | 14 | 10 | 9 |
| style-resolve | 332 | 29028132 | 1688045 | 309 | 275 | 263 | 95 |
| layout | 60 | 4605866 | 2062719 | 53 | 47 | 30 | 3 |
| render-update | 670 | 35041052 | 3863569 | 275 | 275 | 271 | 133 |
| raf-callbacks | 335 | 3022 | 1008 | 0 | 0 | 0 | 0 |
| render-finalize | 335 | 1001143 | 15108 | 5 | 0 | 0 | 0 |

Daum (`phase-summary` 원본 행 344개):

| phase | calls | total_us | max_us | >=8ms | >=16.667ms | >=33.333ms | >=100ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| html-parse | 46 | 5046005 | 1464450 | 11 | 11 | 10 | 8 |
| script-parse-eval | 49 | 4726728 | 1404019 | 21 | 15 | 13 | 9 |
| style-resolve | 5115 | 12697602 | 896397 | 228 | 220 | 67 | 14 |
| layout | 3015 | 10972295 | 2399119 | 271 | 166 | 17 | 6 |
| render-update | 27485 | 47193777 | 510643 | 775 | 424 | 323 | 59 |
| raf-callbacks | 3064 | 5679548 | 507622 | 18 | 4 | 3 | 1 |
| render-finalize | 3064 | 1697134 | 8057 | 1 | 0 | 0 | 0 |

YouTube (`phase-summary` 원본 행 84개):

| phase | calls | total_us | max_us | >=8ms | >=16.667ms | >=33.333ms | >=100ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| html-parse | 90 | 1241859 | 750354 | 7 | 5 | 4 | 4 |
| script-parse-eval | 57 | 5508304 | 1888476 | 21 | 16 | 11 | 7 |
| style-resolve | 49 | 513662 | 165179 | 5 | 4 | 3 | 3 |
| layout | 16 | 171222 | 74531 | 3 | 3 | 1 | 0 |
| render-update | 105 | 2236961 | 633521 | 71 | 7 | 5 | 5 |
| raf-callbacks | 105 | 1272082 | 633521 | 62 | 1 | 1 | 1 |
| render-finalize | 105 | 6042 | 1007 | 0 | 0 | 0 | 0 |

Telegram (`phase-summary` 원본 행 112개):

| phase | calls | total_us | max_us | >=8ms | >=16.667ms | >=33.333ms | >=100ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| html-parse | 40 | 105754 | 72517 | 2 | 2 | 1 | 0 |
| script-parse-eval | 25 | 714095 | 613377 | 5 | 1 | 1 | 1 |
| style-resolve | 100 | 1174385 | 228632 | 22 | 14 | 11 | 3 |
| layout | 54 | 634527 | 98704 | 16 | 12 | 5 | 0 |
| render-update | 319 | 3269325 | 301149 | 84 | 35 | 18 | 4 |
| raf-callbacks | 319 | 1812941 | 216545 | 55 | 15 | 7 | 1 |
| render-finalize | 319 | 173239 | 15108 | 5 | 0 | 0 | 0 |

같은 실행의 native/page timing 원문 값:

| 사이트 | NAV_COMMIT nav_ms | NAV_LOAD_FINISHED nav_ms | FCP | DOMContent | loadEvent | resourceCount | transferKB |
|---|---:|---:|---:|---:|---:|---:|---:|
| Naver | 613 | 14781 | 6147 | 14558 | 14659 | 13 | 0 |
| Daum | 1074 | 13255 | 6179 | 12999 | 13223 | 26 | 0 |
| YouTube | 2820 | 9526 | -1 | 6015 | 7155 | 9 | 631 |
| Telegram | 974 | 4944 | -1 | 3763 | 4956 | 13 | 674 |

Naver/Daum의 `transferKB=0`은 실제 트래픽 0이라는 뜻이 아니다.
`PerformanceResourceTiming.transferSize`가 cross-origin/Timing-Allow-Origin 및
구현 제한 때문에 0을 돌려주는 기존 함정이다.

#### 합계 해석의 제한

- `render-update` 안에 style/layout 등이 중첩될 수 있다. 모든 `total_us`를 더해
  “총 CPU 시간”이라고 하면 안 된다.
- 이 합계는 initial load만이 아니라 마지막 commit부터 75초 dwell 종료까지다.
- first-frame marker도 물리 패널 표시 시점이 아니라 코드에 명시된
  `post-swap-return-not-presentation` proxy다.
- B160은 `jsc-gc-telemetry=on`도 동시에 사용했으므로 깨끗한 phase-only 실행이
  아니다.

#### 누적 로그 결함

보존된 로그는 서로 완전한 byte-prefix 관계다.

| 실행 | bytes | SHA-256 |
|---|---:|---|
| `20260731-004727-5ced4dd8-e4-phase-naver-e3` | 76865 | `1e4e5ec36b10cf25483aba7283f030ad8c98a82c2874381da0692501ddef7e3d` |
| `20260731-032046-fdf77753-b154-e4-phase-naver-r1` | 106596 | `d37d32919c8a2c3718fe8298cc289bbd6c85f51fc26072809d77741d4afdb32c` |
| B160 Naver | 175268 | `1ef955a0ffc5108e56211974e0b4fe5400a0b489785d4c489c2c3e707d7e784d` |
| B160 Daum | 253247 | `5b2e53e8a819fead15995a9f4c58d29949dd534ec62631d974d49e6b2942037c` |
| B160 YouTube | 277636 | `1a9b5ad5809540c0129e5785f6903ac679885a05d2e65799d5425456979a9740` |
| B160 Telegram | 304263 | `f5c79b69cdf2105e627d5cd04073f1b3a0124caf991254957ab05d73e0fc061f` |

예를 들어 Daum의 첫 175268 bytes SHA가 Naver 전체 SHA와 같고, YouTube의 첫
253247 bytes SHA가 Daum 전체 SHA와 같다. 따라서 단순히 파일 전체를 합산하면
이전 사이트가 계속 중복된다. 위 표는 마지막 `page-commit`에서 앞 구간을 버린
뒤 계산했다.

`Run-WPE2444SiteTest.ps1:708-721`은 보존 모드에서 기존 RAM 로그를 옮긴 뒤
실행하고 `:824-842`에서 wildcard로 다시 읽는다. 구현 의도와 달리 결과가 누적된
정확한 QNX 파일 lifecycle 원인은 추가 확인이 필요하지만, **실행별 격리가 깨진
사실 자체는 위 byte-prefix로 확정**된다.

#### current E5 style subphase

현재 E5 artifact가 style subphase 문자열을 포함한다는 빌드 gate는 있다.

- 엔진:
  `C:\bb10dev\BB10Browser_2444\tools\wpe\finalize-wpe2444-e5-consolidated-v1.sh:150-166`
- 구현:
  `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-webcore-style-subphase-telemetry-v1.sh`

그러나 위 B160 마지막 실행 구간에는 다음 phase가 하나도 없다.

```text
style-resolve-preparation
style-resolve-full-body
style-resolve-incremental-body
style-resolve-full-rebuild-prelude
style-tree-resolve
style-render-tree-update
style-compositing-update
sync-image-decode
```

누적된 더 오래된 prefix에는 `sync-image-decode`가 있지만 B160 현재 구간의 값이
아니다. **현재 E5 엔진에서 style subphase와 sync-image-decode를 실제 사이트에
켜서 수집한 증거는 없음**이다.

### 1-2. 왜 결과가 최적화 결정에 쓰이지 않았나

계측을 켤 수 없었던 것은 아니다. coarse 결과는 수집했지만 다음 문제 때문에
결정 가능한 실험이 되지 못했다.

1. 실행별 child stderr가 누적됐다.
2. phase와 JSC GC telemetry를 동시에 켰다.
3. 한 사이트당 한 번이며 telemetry off control이 없다.
4. initial load와 75초 dwell 합계가 분리되지 않았다.
5. phase들이 중첩되는데 exclusive-time parser가 없다.
6. 현재 E5의 상세 style subphase는 아직 실기기에서 수집하지 않았다.

따라서 기술적 불가능이 아니라 **수집·분석 하네스 완성도가 부족한 상태에서 다른
후보 A/B가 우선된 것**에 가깝다.

또 질문서의 “네트워크 무활동 70% = CPU 70%”도 그대로 확정하면 안 된다.
기존 문서
`C:\bb10dev\BB10Browser44\docs\WPE2444_JIT_VERIFICATION_JS_DOM_HANDOFF_20260726.md:357-361`
가 이미 timer 대기, main-thread queue, async dependency, compositor/Worker를
포함할 수 있다고 정정했다. phase+process CPU time을 같이 재야 한다.

### 1-3. 출력 경로, Debug/Release, SIGTERM 생존

출력 흐름은 다음과 같다.

1. 엔진 `reportIfNeededSlow()`가 `fprintf(stderr, ...)`로 쓴다.
   - 엔진:
     `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-webcore-phase-telemetry-v1.sh:679-717`
2. WebProcess wrapper가 phase telemetry일 때 WebProcess stderr만
   `/dev/shmem/wpe-child-1-12.stderr.log`로 `O_APPEND` open한다.
   - 앱:
     `C:\bb10dev\BB10Browser44\tools\runtime\wpe-process-env-wrapper.c:154-210`
3. SiteTest가 앱을 종료/설정 복원하기 전에 그 RAM 파일을 읽어 Windows의
   `child.stderr.log`에 쓴다.
   - 하네스:
     `C:\bb10dev\BB10Browser44\tools\windows\Run-WPE2444SiteTest.ps1:822-842`

이미 emit된 report는 SIGTERM과 무관하게 RAM 파일과 Windows copy에 남는다.
반면 엔진에는 SIGTERM handler나 process-exit final flush가 없다. 마지막 5초
미만의 미보고 counter는 잃을 수 있다. 다만 page 전환 전과 first-frame에서
forced report를 실행하고, 이후 report interval마다 이미 출력된 행은 남는다.

빌드 flavor:

- Debug: 설정으로 opt-in 가능.
- Release: 앱
  `C:\bb10dev\BB10Browser44\main.c:1917-1951`의
  `build-release-quiet`가 `webcore-phase-telemetry=off`를 강제한다.
- Release에서도 엔진 코드는 들어 있지만 현재 앱 정책상 설정만으로 켤 수 없다.
  Release 계측이 꼭 필요하면 앱 진단 정책 수정과 앱 BAR 재빌드가 필요하며 엔진
  재빌드는 필요 없다.

### 1-4. 계측 오버헤드

계측 on/off를 같은 조건에서 교대한 로드 시간 자료는 **증거 없음**이다.

코드상 off 경로는 cached byte 확인만 하고 clock/counter/log를 건드리지 않는다.
on 경로는 각 Scope마다 `clock_gettime(CLOCK_MONOTONIC)`을 입구/출구에서 호출하고
counter를 갱신하며 report마다 stderr를 쓴다.

- off/on 구현:
  `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-webcore-phase-telemetry-v1.sh:129-242`
- interval 범위 `1000~60000ms`, 기본 `5000ms`:
  같은 파일 `:536-559`

따라서 오버헤드는 0이 아니며 반드시 측정해야 한다. 권장 방식은 JSC GC telemetry를
off로 고정하고 `phase off → on → on → off`를 최소 4 cycle 반복하는 것이다.
clean timing과 diagnostic phase 결과는 같은 run에서 동시에 “무오버헤드”일 수
없으므로, 먼저 overhead를 정량화한 뒤 diagnostic run은 원인 분석용으로만 쓴다.

### 1-5. 지금 E5 Debug에서 Naver를 수집하는 정확한 방법

현재 E5 Debug BAR가 설치돼 있다면 **엔진·앱 재빌드가 모두 필요 없다.** Windows에서:

```powershell
Set-Location C:\bb10dev\BB10Browser44

.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b164-e5-phase-naver-isolated-r1 `
  -StartUrl https://m.naver.com `
  -ExpectedHost m.naver.com `
  -DName com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b `
  -JscJit baseline `
  -JscConcurrentJit off `
  -JscGcTelemetry off `
  -WebCorePhaseTelemetry on `
  -JscRamMB 768 `
  -JscBaselineThreshold 1000 `
  -ContentFilter on `
  -WebfontBlock on `
  -DomProbe off `
  -CapabilityProbe off `
  -TelegramWorkerStorageProbe off `
  -WaitSeconds 75 `
  -PreserveDeviceArtifacts
```

주의:

- `-CleanPerformance`와 telemetry on은 하네스가 의도적으로 함께 받지 않는다.
- 현재 runner에는 `-WebCorePhaseReportMs` 매개변수가 없다. 기존 설정 5000ms를
  쓰거나 Windows 스크립트에 매개변수를 추가하면 된다. 후자는 BAR/엔진 빌드가
  필요 없는 하네스 수정이다.
- 재실행 전에는 child log를 run token별 새 파일로 만들거나, 최소한 결과 parser가
  마지막 `page-commit` 이후만 읽도록 먼저 고쳐야 한다.
- Debug가 설치돼 있지 않으면 보존된 B163 E5 Debug BAR를 설치하면 된다. 이는
  기존 BAR 설치이지 엔진 재빌드가 아니다.

---

## 2. 후보가 사이트마다 제로섬처럼 보인 이유

### 2-1. 기존 분석과 이번에 확인된 구조 차이

Naver와 Daum의 반대 반응을 script 수, DOM node 수, image 수, third-party domain
수까지 분해한 기존 정식 보고서는 **증거 없음**이다.

이번 답변에서 B160 phase 원본을 분리하면 최소한 다음 차이가 보인다.

| 지표 (75초 구간) | Naver | Daum | 비율/특징 |
|---|---:|---:|---|
| resourceCount | 13 | 26 | Daum 2배. 단, 로드된 PerformanceResourceTiming 항목만 셈 |
| style-resolve calls | 332 | 5115 | Daum 15.4배 |
| layout calls | 60 | 3015 | Daum 50.3배 |
| render-update calls | 670 | 27485 | Daum 41.0배 |
| raf-callback calls | 335 | 3064 | Daum 9.1배 |
| style max_us | 1688045 | 896397 | Naver 단일 stall이 더 큼 |
| script total_us | 8480515 | 4726728 | Naver가 더 큼 |
| html total_us | 6547722 | 5046005 | Naver가 더 큼 |

새 계산으로 평균을 보면 Naver style call은 약 `87434us`, Daum은 약 `2482us`다.
Naver는 **적은 횟수의 길고 큰 burst**, Daum은 **매우 많은 짧은 incremental
update**에 가깝다.

다음은 이 데이터와 맞는 **가설**이지 확정 원인이 아니다.

- cache 확대/coalesce/worker budget은 Naver의 큰 burst 중복을 줄일 여지가 있다.
- 반대로 Daum의 잦은 incremental pipeline에서는 추가 bookkeeping, batching
  대기, main-thread 재스케줄이 누적될 수 있다.
- prewarm처럼 startup 일을 앞당기는 후보도 Naver의 긴 초기 stall에는 가려질 수
  있지만 Daum의 더 촘촘한 초기 update와 직접 경쟁할 수 있다.

이 가설을 확정하려면 current E5 style subphase, WebProcess CPU delta, DOM/image/
script type count를 같은 ABBA에서 수집해야 한다. 현재 script 수·bytes, DOM 규모,
이미지 수, third-party domain 수의 동등 조건 실측은 **증거 없음**이다.

### 2-2. “일을 줄이는” 방향

이미 일부 수행했다. 현재 콘텐츠 필터는 단순 CSS 광고 숨김이 아니라 네트워크
요청을 차단한다.

현재 asset:

- `C:\bb10dev\BB10Browser44\assets\content-blocker.json`
  - `1063623 bytes`
  - 6,768 rules: block `6707`, ignore-previous-rules `61`
  - SHA-256
    `83dea6715bc526b1e1e067592da8dfc06c99aad9bd182e5cd91aac1650cd95df`
- manifest:
  `C:\bb10dev\BB10Browser44\assets\content-blocker-adguard-manifest.json`
  - AdGuard Base+EasyList, Mobile Ads, Tracking Protection, List-KR
- fallback:
  `C:\bb10dev\BB10Browser44\assets\content-blocker-fallback.json`
  - Google Analytics/Tag Manager, 여러 tracker, Naver/Daum 광고 도메인 포함
- webfont:
  `C:\bb10dev\BB10Browser44\assets\webfont-blocker.json`
  - 8 rules

실제 Naver on/off A/B:

- 원본:
  `C:\bb10dev\BB10Browser44\device-results\p0p1-b47\`
- 정리:
  `C:\bb10dev\BB10Browser44\docs\P0_P1_REMOTE_RESULTS_20260715.md`
- 순서: `A-B-B-A-A-B`, A=`content-filter=on`, B=`off`

필터를 끈 B - A 중앙 차이:

```text
FCP       +267ms
loadEvent +3054ms
requests  +10
free RAM  -19MB
```

즉 현재 필터는 실제로 일을 줄였고 on 유지 근거가 있다.

그러나 다음은 **증거 없음**이다.

- current E5 Naver/Daum/Reddit 각각에서 실제 차단한 URL 수
- 차단 byte 수
- 차단 script 수와 그 실행 CPU 시간
- filter rule별 hit count

현재 app의 `PerformanceResourceTiming`은 통과해 로드된 자원만 보고 content
blocker의 block decision callback을 노출하지 않는다. `transferSize`도 Naver/Daum
에서 0이 될 수 있다.

정확한 차단량을 재는 비용:

| 방법 | 비용 | 한계 |
|---|---|---|
| filter on/off + resourceCount/phase/CPU 비교 | 설정만 | 실제 차단 URL/byte를 직접 열거하지 못함 |
| app 진단에 resource type/`nextHopProtocol`/duration 목록 추가 | 앱 BAR | 차단된 요청 자체는 보이지 않고 허용된 요청만 보임 |
| controlled proxy/server log | 기타, 엔진 빌드 없음 | HTTPS 및 실제 다중 도메인 전체를 잡기 어렵고 환경을 바꿈 |
| WebKit ContentExtensions/NetworkProcess에 block-decision 계측 | 엔진 재빌드 | 가장 정확하지만 비용 큼 |

강화는 전역 blanket rule보다 사이트별 tracker subset으로 해야 한다. 승격 gate는:

1. 최종 HTTPS host와 commit/load generation 일치
2. DOM substantial 및 로그인/검색/입력 요소 생존
3. 자동 reload loop, fatal marker, WebProcess 종료 없음
4. Naver/Daum/Reddit의 load/FCP, phase CPU, resourceCount 개선
5. Reddit 스크롤 screenshot/tile integrity
6. Telegram/Slack 인증·workspace shell 같은 known-sensitive flow 확인
7. 파손 시 domain exception 하나로 즉시 rollback 가능

---

## 3. 측정 잡음 대비 효과 크기

### 3-1. baseline 변동 원인

질문서의 다음 배열은 “같은 baseline을 같은 조건에서 반복한 배열”이 아니다.

```text
10407, 12548, 12980, 14032.5, 15225, 15980, 28592
```

서로 다른 날짜, app/engine 계보, candidate 순서, cache/site/network 상태의 캠페인을
합친 값이다. 특히 `28592`는 구형 비-PGO E1 B147이고 `10407`은 B164 E5
prepaint control이다. 이를 하나의 모집단으로 두고 2.7배 변동이라고 부르면 lineage
효과까지 잡음으로 섞인다.

같은 캠페인 내부에서 확인되는 drift도 크다.

- B160:
  `C:\bb10dev\BB10Browser44\device-results\b160-style-dns-screening-20260801-101526`
  - Naver baseline raw `[11694,14266]`, median `12980`, range `2572`
  - 실행 순서의 Naver load:
    `11694,10906,10979,14243,14040,14505,14073,14266`
- B161:
  `C:\bb10dev\BB10Browser44\device-results\b161-worker-32-64-96-abccba-20260801`
  - Naver baseline raw `[11053,14043]`, median `12548`, range `2990`
- B164:
  `C:\bb10dev\BB10Browser44\device-results\b164-prepaint-ab-clean-20260802-r4`
  - Naver control raw `[10980,9834]`, median `10407`, range `1146`
- B147 E1/E3:
  - E1 Naver `[28592,27976,31438]`
  - E3 Naver `[25116,24999,24495]`

네트워크 시간대, cold/warm cache, 온도/클럭, 사이트 변경, engine lineage 각각의
기여율을 분리한 factor experiment는 **증거 없음**이다. 따라서 어떤 요인이
지배적이라고 확정할 수 없다.

### 3-2. 필요한 반복 수와 통계 출력

후보당 1~2회로 1~3초 차이를 확정하는 것은 일반적으로 타당하지 않다. 같은
캠페인의 n=2 baseline으로 계산한 sample SD도 약 `0.81~2.11초`다. n=2라 SD
자체도 불안정하지만, 현재 판정력의 규모를 보여준다.

이번 답변의 보수적 계획 계산은 독립 두 군, 양측 alpha 0.05, power 0.8의 근사식

```text
n/arm ≈ 2 * (1.96 + 0.84)^2 * sigma^2 / delta^2
```

을 썼다.

| 목표 차이 | sigma=0.81s | sigma=2.11s |
|---|---:|---:|
| 2초 검출 | 약 3회/arm | 약 18회/arm |
| 1초 검출 | 약 11회/arm | 약 70회/arm |

이는 저장소의 기존 실측 결과가 아니라 **이번 답변의 sample-size 계획값**이다.
paired ABBA의 상관이 좋으면 줄 수 있지만 현재 paired variance 자료가 없으므로 그
감소량은 `증거 없음`이다.

권장 운영:

1. 먼저 ABBA 4 cycle, 즉 8회/arm을 pilot으로 수행한다.
2. 시간 순서가 가까운 paired delta를 계산한다.
3. 2초 후보의 CI가 0을 포함하고 observed SD가 큰 경우 최대 18회/arm까지 늘린다.
4. 1초 후보가 20회/arm에서도 불분명하면 Q20에서는 추가 투자 가치가 낮다고
   중단한다. 70회/arm을 무조건 소모하지 않는다.

`site-comparisons.csv`/summarizer에는 다음을 추가할 수 있다. Windows 분석
스크립트 변경뿐이라 BAR/엔진 빌드가 필요 없다.

- raw vector와 유효/거부/누락 수
- median, MAD, IQR, p10/p90
- 순서가 가까운 paired B-A delta
- paired median과 bootstrap/permutation 95% CI
- sequence에 따른 drift slope
- cold/warm cache, 시작 free RAM, brightness, device/app/engine SHA

승격 기준은 작은 p-value 하나가 아니라 다음을 함께 써야 한다.

- 핵심 사이트 median이 `>2초` 또는 `>10~15%` 개선
- paired delta 방향이 대부분 일치하고 95% CI가 0을 제외
- Naver만을 우선할 경우에도 Daum/Reddit에 `>10%` 치명 회귀 없음
- scroll/input 및 process memory가 악화되지 않음

### 3-3. 더 안정적인 지표

WebProcess CPU time은 수집 가능하다. Q20의 `pidin`은 `%u` user CPU seconds,
`%v` system CPU seconds를 제공한다.

```sh
pidin -p <WPEWebProcessPID> -F %a,%u,%v
```

이번 답변 작성 중 읽기 전용 확인에서 장시간 실행 중 WebProcess 한 건은 다음처럼
출력됐다.

```text
pid name sid start time utime stime cutime cstime
1021071494 /WPEWebProcess.bin 1 Aug 02 12:13 1h10m 3m56s 0.000 0.000
```

기존 결과 디렉터리에 before/after CPU delta를 저장한 자료는 **증거 없음**이다.
현재 `Run-WPE2444SiteTest.ps1:773-801`의 memory timeline은 `%a,%c,%d,%m,%n`만
수집한다. 여기에 `%u,%v` 시작/종료를 추가하는 것은 Windows 하네스 수정만으로
가능하다.

제약:

- `pidin` 표시 해상도는 seconds 단위라 75초 이상의 load/soak에는 유용하지만
  subsecond 차이에는 부적합하다.
- phase counter는 microseconds지만 서로 중첩된다.
- wall-clock/FCP는 사용자가 느끼는 결과이므로 CPU 지표로 대체하지 말고 같이 봐야
  한다.

가장 좋은 조합은 `wall/FCP + WebProcess user/system CPU delta + non-overlapping
style subphase + process memory`다.

### 3-4. 프로덕션 승격값 재검토 우선순위

| 우선 | 항목 | 현재 증거 | 권고 |
|---:|---|---|---|
| 1 | prepaint `3/6/10` | B164 Naver load `10407→12652` (`+2245`, `+21.572%`), FCP `3623→5219` (`+1596`, `+44.052%`), candidate n=1 | 최우선으로 `2/4/6`과 반복. 재현되면 즉시 rollback |
| 2 | prewarm on | Naver load `-1421.5ms`, Daum `+2483.5ms`; Naver scroll max `+2263.5ms`; memory 없음 | on/off 반복 + RSS. 전역 winner로 취급하지 않음 |
| 3 | baseline JIT | off와 혼합 결과, concurrent on/scale/500 threshold 없음 | baseline/off부터 깨끗한 ABBA. 그 뒤 concurrent on을 별도 시험 |
| 4 | visible-tiles on | 6사이트 candidate 각 1회; 5사이트 load 개선, Telegram `+1727ms` | 방향성은 있으나 반복 필요. scroll/Reddit tile integrity 포함 |

현재 데이터만으로 가장 위험한 승격은 prepaint `3/6/10`이다. Naver 초기 로드가
최우선 목표라면 반복 결과가 나오기 전의 보수적 control은 `2/4/6`이다.

---

## 4. 아직 시험하지 못한 조합

### 4-1. baseline JIT + concurrent JIT

나머지 조건을 고정한
`jsc-jit=baseline, jsc-concurrent-jit=on` 대 off A/B는 **증거 없음**이다.

측정 가치는 있다. baseline compile은 DFG보다 싸므로 background compile이 main
thread stall을 줄일 가능성이 있지만, Q20은 듀얼코어라 Network/painting/main과
두 번째 core를 두고 경쟁할 수도 있다. 어느 쪽이 이기는지는 측정 전에는 모른다.

비용:

- load-only SiteTest: 설정만 + process restart, 엔진 빌드 없음
- 현재 LiveBenchmark의 full scroll controller: 앱 clean profile이
  `jsc-concurrent-jit=off`를 exact-required로 두므로 그대로는 on을 거부한다.
  full controller 시험은 clean whitelist 앱 수정 후 앱 BAR, 또는 별도 host/device
  하네스가 필요하다. 엔진 빌드는 필요 없다.

권장 행렬:

```text
A: baseline, threshold=1000, scale=100, concurrent-jit=off
B: baseline, threshold=1000, scale=100, concurrent-jit=on
```

JSC GC telemetry와 WebCore telemetry는 clean timing pass에서 둘 다 off로 둔다.
그 뒤 diagnostic pass를 따로 실행한다.

### 4-2. 실패한 하네스 두 개

#### `fcp-image-admission`

원본:

1. `C:\bb10dev\BB10Browser44\device-results\b161-e5-fcp-image-abba-20260801-1518\02-production-fcp-image-admission\FAILURE.json`
2. `C:\bb10dev\BB10Browser44\device-results\b162-fcp-image-admission-abba-r1\02-production-fcp-image-admission\FAILURE.json`

두 원문 공통:

```text
current_stage=controller-ready
completed_results=0
protocol_miss_count=96
```

UI pid는 각각 `414232674`, `626917479`였다. 같은 `initial-device.txt`에는 각각
다음 core process가 모두 살아 있다.

```text
B161 UI=414232674 Network=414257256 Web=414261360 brightness=19.146
B162 UI=626917479 Network=626950264 Web=626954393 brightness=21.882
```

정확한 원인은 코드에서 확인된다.

- candidate 하네스:
  `C:\bb10dev\BB10Browser44\tools\windows\Run-WPE2444LiveBenchmark.ps1:1385-1387`
  가 `fcp-image-admission=on`을 넣는다.
- 앱 clean gate:
  `C:\bb10dev\BB10Browser44\main.c:8083`은
  `fcp-image-admission=off`를 exact-required로 둔다.
- `main.c:8222-8223`은 clean gate가 false면 live benchmark controller 자체를
  비활성화한다.

따라서 이는 엔진 기능 실패가 아니라 **후보를 켜면 controller를 스스로 끄는 앱
검증 코드 충돌**이다.

수정은 `fcp-image-admission`을 exact-required 목록에서 빼고, large-image 등과
같이 `off|on` one-of allowlist로 검증하면 된다.

- 전체 LiveBenchmark 수정 비용: 앱 BAR만, 엔진 재빌드 없음
- controller 없이 load/phase만 먼저 보는 우회: 기존 SiteTest + 설정만
- 기능의 실제 성능: 두 캠페인 모두 result 0이므로 여전히 **증거 없음**

#### `production-preconnect-naver`

원본:

`C:\bb10dev\BB10Browser44\device-results\b164-preconnect-naver-20260802\20260802-110337-884cd421-preconnect-ABBA`

`bar.provenance.json`:

```text
build_id=163
build_flavor=Release
diagnostic_profile=release-off
```

`variant-A.settings.conf`에는 `preconnect=off`, `startup-timing=on`이 있다.
두 attempt 결과는:

```text
attempt-01: DEBUG_TAIL_UNAVAILABLE
attempt-02: APP TERMINATION_SIGNAL signal=015
```

후보 B(`preconnect=naver`)에는 도달하지 않았다. `signal=015`는 SIGTERM이며 이
자료만으로 app crash라고 할 수 없다. Release 앱은
`main.c:1917-1951`에서 `startup-timing=off`를 강제하는데 startup-only 하네스는
`Run-WPE2444InteractionAB.ps1:956-986`에서 이를 on으로 요구하고 timing file을
기다린다. 가장 직접적인 원인은 **Release 진단 강제-off와 startup 하네스의
프로필 불일치**다.

수정 비용:

- 기존 B163 E5 Debug BAR로 같은 ABBA 재실행: 빌드 없음
- runner에 `StartupOnly`이면 Debug provenance를 요구하는 preflight 추가:
  Windows 스크립트만, 빌드 없음
- 엔진 재빌드: 필요 없음

참고로 더 오래된 P0/P1 Naver preconnect A/B는 이미 부정적이었다.

```text
off → naver: FCP +424ms, loadEvent +5758ms, 3쌍 중 2쌍 느림
```

근거:
`C:\bb10dev\BB10Browser44\device-results\p0p1-b47\` 및
`docs\P0_P1_REMOTE_RESULTS_20260715.md`. 현재 구현을 다시 재는 가치는 있지만
기존 부정적 증거도 함께 판정해야 한다.

### 4-3. 구현됐지만 성공 측정이 없는 항목

| 항목 | 상태 | 최초 측정 비용 |
|---|---|---|
| baseline + concurrent JIT on | `증거 없음` | 설정만(load); full controller는 앱 BAR/대체 하네스 |
| JIT scale 50/75 | parser만 있음, A/B `증거 없음` | 설정만 |
| baseline threshold 500 대 1000 | 1000 대 5000은 있음. 500 대 1000은 `증거 없음` | 설정만 |
| `qnx-render-timer-fallback=on` | 구현/기본 off, 성능 `증거 없음` | 설정만 |
| style/selector `2048/1024` | app parser 범위에는 들어가지만 기존 clean controller allowlist는 endpoint `1024/512`, `4096/2048`만 허용. A/B `증거 없음` | SiteTest/새 host 하네스는 설정만; 기존 controller 사용 시 앱 BAR |
| `fcp-image-admission` | 두 번 시도, result 0 | 앱 BAR gate 수정 후 설정 A/B |
| current host-scoped preconnect | A에서 하네스 실패 | 기존 Debug BAR + 설정 |
| WebCore telemetry on/off overhead | `증거 없음` | 설정만 |
| current E5 style subphase/sync-image-decode | 엔진에 구현, 실제 출력 `증거 없음` | Debug 설정만 |
| render-downscale 125/150/200 | 구현, 현 계보 A/B `증거 없음` | 설정만 |

---

## 5. mimalloc 재평가

### 5-1. 실제 WebProcess A/B를 완주하는 경로

질문서의 이해가 맞다. 현재 E5/PGO 엔진에는 mimalloc FastMalloc 경로가 컴파일돼
있지 않다.

현재 wrapper:

`C:\bb10dev\BB10Browser44\tools\runtime\wpe-process-env-wrapper.c:113-151`

PGO build에서는 `BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY=1` 분기로 들어가 다음을
모두 unset한다.

```text
LD_PRELOAD
BB10_WPE_PROCESS_ALLOCATOR
BB10_WPE_MIMALLOC_COLLECT
BB10_WPE_WEBPROCESS_ALLOCATOR
BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT
```

엔진 build gate도 다음을 고정한다.

- `allocator_policy=system`
- `mimalloc_compile_time=off`
- E2/E3 입력·mount에서 mimalloc 흔적 금지

근거:
`C:\bb10dev\BB10Browser_2444\tools\wpe\build-wpe2444-bootstrap.sh:1144-1159`
및 E2/E3 finalizer gate.

따라서 현재 E5에서 `webprocess-allocator=mimalloc`만 쓰면 성능이 바뀌지 않는다.

다만 Windows에 과거 E1 산출물은 아직 있다.

- Docker volume:
  `bb10browser-2444-artifacts-e1-integrated-r3`
- 기존 BAR:
  - `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B141-E1Integrated-Debug-Rooted.bar`
  - `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B141-E1Integrated-Release-Rooted.bar`
  - `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B147-E1SameAppHotBaseline-Debug-Rooted.bar`
  - `C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B147-E1SameAppHotBaseline-Release-Rooted.bar`

E1은 runtime default가 system이고 같은 엔진에서 selector로 mimalloc을 켤 수 있다.
그러므로 두 경로를 구분해야 한다.

| 목적 | 필요한 것 |
|---|---|
| mimalloc의 실제 WebProcess 안전성/방향을 옛 E1에서 먼저 확인 | 기존 E1 Debug BAR 설치 + `system↔mimalloc` 설정 ABBA. 새 엔진 빌드 없음 |
| 현재 E5+PGO와 같은 계보에서 정확히 비교 | mimalloc explicit-lazy 경로와 runtime selector가 들어간 새 엔진 1개 + 그 엔진을 담은 앱 BAR 필요 |

첫 번째는 저비용 screening이지만 E1과 E5/PGO 차이 때문에 현 제품의 정확한 효과를
보장하지 않는다. 두 번째를 하려면 기존 PGO의 system-only gate를 의도적으로
재설계하고 ABI/audit를 다시 통과해야 한다.

### 5-2. churn probe의 정확한 패턴

원본:

`C:\bb10dev\BB10Browser_2444\tools\mimalloc\mimalloc-qnx-arm-probe.c`

패턴:

1. cross-thread free
   - main thread가 384개를 할당
   - size `16 + ((index * 97) % 16384)`
   - worker thread가 검증 후 free
2. thread-exit ownership
   - worker가 384개를 할당
   - size `32 + ((index * 131) % 32768)`
   - worker 종료 뒤 main이 검증/free
3. churn
   - 128 slots × 64 rounds
   - size `8 + (((round + 1) * (index + 17) * 37) % 8192)`
   - 각 round에서 모두 allocate, 첫/마지막 byte touch, 모두 free
4. stress
   - cross-thread + system churn + mimalloc churn을 900초 반복
   - `stress_iterations=4669`
5. large block
   - 8 × 2MiB, 각 4KiB page touch 후 free/collect

결과 원본:

`C:\bb10dev\BB10Browser_2444\artifacts\mimalloc-qnx-arm-v232-r14-20260727-004310\device-validation-20260726-154352Z\stress-probe.log`

```text
stress_system_churn_us=310137038
stress_mimalloc_churn_us=274832107
elapsed_ms=902619
stress_iterations=4669
result=pass
```

차이는 `-35304931us`, system 대비 약 `11.383%`다.

이 패턴은 작은/중간 객체 반복 할당과 cross-thread free라는 면에서는 브라우저와
닮았다. 그러나 다음은 닮지 않았다.

- DOM/JSC 객체의 복잡한 수명 분포와 long-lived cache
- GLib/libsoup/graphics 등 여러 DSO의 allocator ownership
- 실제 fragmentation과 page lifetime
- GC와 allocation burst의 상호작용
- load/scroll 중 CPU scheduling

따라서 microbenchmark `11.383%`를 page load `11.383%` 개선으로 옮길 수 없다.
실제 페이지 전체 효과는 **증거 없음**이다.

### 5-3. ABI/교차 free 위험

현재 E1 설계는 global interposition이 아니다.

- engine:
  `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-webprocess-mimalloc-e1.sh`
- WebProcess의 WTF `FastMalloc.cpp`만 explicit `mi_malloc`, `mi_calloc`,
  `mi_realloc`, `mi_free`, aligned/size API로 분기
- selector는 process 시작 시 한 번 cache
- UI/NetworkProcess는 system allocator 유지
- `LD_PRELOAD` 없음, 표준 malloc/free symbol interposition 없음
- compiler TLS를 없애고 explicit-lazy pthread-key init 사용

따라서 같은 FastMalloc family 안의 cross-thread free 위험은 probe로 상당히 줄었다.
그래도 다음 위험은 남는다.

- libc/GLib/다른 DSO에서 malloc한 pointer가 WTF `fastFree`로 넘어오는 경계
- 반대로 FastMalloc/mimalloc pointer가 외부 API의 `free/realloc`로 넘어가는 경계
- custom deleter/aligned allocation/size-query pairing 불일치
- static mimalloc copy가 둘 이상 들어가는 경우의 ownership
- thread/process teardown 순서와 long soak fragmentation

즉 explicit API는 **전역 interposition 위험을 크게 줄이지만 allocator-family
mismatch 가능성을 0으로 만들지는 않는다.** 실제 WebProcess A/B는 crash뿐 아니라
RSS/commit 증가, long scroll, page reload, process teardown까지 봐야 한다.

### 5-4. phase 계측보다 먼저 할 이유

없다. 우선순위는 phase 계측이 앞이다.

- phase 계측: 설정만, 즉시 현재 E5 병목을 분류, 다음 결정을 바꿈
- mimalloc E1 screening: 설치/설정만 가능하지만 구형 계보라 current effect가 아님
- current mimalloc: 엔진 빌드와 ABI risk가 큼

phase+CPU 결과가 allocator 밖의 style/layout/render에 대부분 귀속되면 mimalloc을
중단할 수 있다. 반대로 phase가 설명하지 못하는 CPU가 크고 allocation/GC 압력이
동반될 때만 current-engine 통합을 검토하는 것이 합리적이다.

---

## 6. 놓친 최적화 축

### 6-1. 항목별 상태

#### A. 이미지 decode-to-scale

현재 E5 `fcp-image-admission`은 일반적인 offscreen image 최적화 전체가 아니다.
engine marker의 범위는 정확히 다음이다.

```text
scope=author-loading-lazy-native-near-viewport-only
timeout-ms=1500
pending-cap=24
release-batch=4
fcp-release=enabled
fail-open=enabled
```

근거:
`C:\bb10dev\BB10Browser_2444\tools\wpe\finalize-wpe2444-e5-consolidated-v1.sh:157-160`

또 image path는 `subsamplingLevelValue`를
`createFrameImageAtIndex()`로 전달한다.

- `C:\bb10dev\BB10Browser_2444\tools\wpe\patch-wpe2444-qnx-fcp-image-admission-e5.sh:756-763`

그러나 실제 Naver/Reddit에서 source pixel 대비 decoded pixel이 줄었는지,
JPEG/PNG decoder가 요청을 실제 축소 decode했는지에 대한 증거는 **없음**이다.

권장 순서:

1. 현재 E5 `sync-image-decode` 시간부터 설정으로 수집
2. app JS diagnostic으로 `naturalWidth*naturalHeight` 대 rendered size의 근사
   inventory — 앱 BAR
3. 정확한 decoded pixel/time telemetry가 필요하면 엔진 빌드
4. image decode가 실제 상위 병목일 때만 decode-to-scale/runtime knob를 같은 엔진
   빌드에 포함

이 축은 현실적이고 일반적인 최적화지만, 현재 데이터 없이 바로 구현하면 앞선
image-priority처럼 사이트별 회귀를 반복할 수 있다.

#### B. JS 실행량 자체 감소

이미 한 것:

- 6,768-rule content blocker
- font preload 제거/document-start fast policy
- webfont blocker

전역 `defer`/`async` 강제는 시도한 기록이 **증거 없음**이며 권장하지 않는다.
parser-blocking script, `document.write`, module/dependency 순서, hydration timing을
바꾸기 때문에 Slack/Naver 같은 앱을 쉽게 파손한다. app의 document-start JS도
parser가 실행하기 전 모든 script를 안정적으로 가로챌 수 없다.

가장 안전한 경로는 사이트별로 알려진 analytics/tracker 도메인만 content filter에
추가하고 예외 rule을 같이 두는 것이다. 이는 filter asset 변경이라 앱 BAR만
필요하다. 진짜 parser scheduling policy 변경은 엔진 빌드가 필요하고 위험이 크다.

#### C. 폰트

`webfont-block=on`, `webfont-blocker.json` 8 rules, font preload removal이 이미 있다.
현재 E5에서 webfont on/off만 격리한 A/B는 **증거 없음**이다. 설정만으로 가능하다.
깨짐 기준은 icon font, 입력창 glyph, 한국어 fallback, layout shift다.

#### D. HTTP/2와 연결 재사용

기능은 runtime에 들어 있다. 현재 B163 E5 Release staging:

`C:\bb10dev\BB10Browser44\.staging-BB10Browser44-WPE2444-B163-E5Consolidated-Release-Rooted-20260802-042854\lib`

```text
libnghttp2.so.38  149144 bytes
libsoup-3.0.so.0  541896 bytes
```

즉 HTTP/2 capability 자체가 빠진 상태는 아니다. 그러나 Naver/Daum 실요청의
negotiated protocol, connection reuse 횟수, per-origin connection 수는
**증거 없음**이다. 현재 network trace는 적용한 connection limit을 보여줄 뿐
ALPN/reuse를 기록하지 않는다.

최초 확인은 app performance diagnostic에 `nextHopProtocol`, connect timing,
resource type/origin 집계를 추가하는 앱 BAR로 할 수 있다. cross-origin 값이
비거나 WPE 2.44 API가 충분하지 않으면 controlled server log 또는
NetworkProcess/libsoup 엔진 계측으로 넘어간다.

#### E. TLS session resumption

동작 여부와 hit rate는 **증거 없음**이다.

먼저 동일 controlled HTTPS origin의 첫/반복 navigation을 서버 로그와 함께
비교하면 엔진 빌드 없이 확인할 수 있다. 실제 public site 전체의 GnuTLS/Soup
session cache key와 resume result가 필요하면 NetworkProcess 계측이 필요하다.

#### F. Brotli

질문서의 “비활성” 전제는 현재 제품에는 틀리다. B163 E5 staging에:

```text
libbrotlicommon.so.1 134132 bytes
libbrotlidec.so.1     36684 bytes
```

manifest:

`C:\bb10dev\BB10Browser44\.staging-BB10Browser44-WPE2444-B163-E5Consolidated-Release-Rooted-20260802-042854\lib\build-provenance\BROTLI_BUILD_MANIFEST.txt`

```text
profile=bb10browser-2444-http-brotli-r1
brotli_version=1.1.0
libsoup_version=3.4.4
runtime=libbrotlidec+libbrotlicommon
encoder_runtime=excluded
```

Q20 실응답 decode 증거:

`C:\bb10dev\BB10Browser44\.device\site-tests\20260716-152000-4f879181-brotli-local-decode\debug.recovered-after-ssh-timeout.log`

```text
Content-Encoding: br
title=BB10 Brotli OK
preview=BB10_BROTLI_DECODE_OK
SHA-256=EEE93526A0008DD5EB6C82744C789D85B09E7E43579BA4AB599EE3C428675B9E
```

따라서 Brotli는 새 최적화 후보가 아니라 이미 적용된 capability다.

#### G. 렌더링 해상도/스케일

코드:

- `C:\bb10dev\BB10Browser44\main.c:2720-2732`
- `C:\bb10dev\BB10Browser44\main.c:4621-4636`
- page zoom `main.c:10119-10137`

`render-downscale=100`은 720×720 native backing이다. 값이 125이면 width/height를
각각 `100/125`, 150이면 `100/150`으로 줄여 Screen이 upscale한다.

이론적 pixel area:

| render-downscale | pixel area 비율 | 이론적 감소 |
|---:|---:|---:|
| 100 | 100% | 0% |
| 125 | 64% | 36% |
| 150 | 44.444% | 55.556% |
| 200 | 25% | 75% |

이는 코드 기하 계산일 뿐 실제 CPU/GPU/FPS 개선 수치가 아니다. 현 E5의 125/150/
200 A/B는 **증거 없음**이다.

`zoom-level=150`은 별도의 WebKit page zoom이다. 현재는 native 720×720 backing에
page zoom 1.5를 적용한 것이지 render-downscale 150이 아니다.

125/150은 설정만으로 시험할 가치가 있지만 text/image blur, Reddit tile seam,
hit-testing, screenshot 품질을 load/FPS와 같이 봐야 한다. 200은 품질 위험이 커서
125가 이긴 뒤에만 시험한다.

#### H. 추가로 빠진 측정 축

- cold cache와 warm cache의 명시적 분리
- 시작/종료 thermal/frequency 및 brightness metadata
- WebProcess user/system CPU delta
- content-filter block hit/type/byte 수
- HTTP/2 ALPN/reuse와 TLS resumption
- source/decoded/rendered image pixel 수
- 현재 E5 style exclusive subphase
- 장시간 steady-scroll frame pacing과 initial hydration을 분리한 판정

이들은 새 최적화보다 먼저 필요한 관측 축이다.

### 6-2. PGO 재학습 가치

현재 자료에서 가장 가까운 E1 대 E3 비교:

- E1:
  `C:\bb10dev\BB10Browser44\device-results\b147-e1-cache-aware-final-20260730-0710\results.csv`
- E3:
  `C:\bb10dev\BB10Browser44\device-results\b147-e3-cache-aware-final-20260730-0725\results.csv`

native load median:

| 사이트 | E1 | E3 | delta |
|---|---:|---:|---:|
| Naver | 28592 | 24999 | -3593 |
| Daum | 33102 | 29880 | -3222 |
| YouTube | 37558.5 | 36613 | -945.5 |
| Telegram | 14607 | 12623.5 | -1983.5 |

그러나 E1 전체 후 E3 전체를 실행한 순차 before/after이며 ABBA가 아니다. 따라서
PGO-only 인과 효과는 **증거 없음**이다. Slack `r06`도 profile에서 빠졌고 Slack
효과는 비교 불가다.

interaction profile을 포함하면 scroll/input 코드 배치가 좋아질 가능성은 일반적으로
있다. 하지만 이 프로젝트에서 기대 수치는 **증거 없음**이며 다음은 PGO로 해결되지
않는다.

- 너무 많은 style/layout 호출 같은 algorithmic work
- 이미지 pixel 작업량
- 지원되지 않는 media/API
- Q20의 CPU/GPU 물리 한계

비용은 매우 크다.

1. 최종 source/knob를 먼저 동결
2. E2 instrumented 엔진 전체 빌드
3. 기기에서 여러 사이트 load+scroll+typing+trackpad training
4. profile merge/coverage gate
5. E3 profile-use 엔진 전체 빌드
6. Debug/Release BAR와 ABBA

즉 PGO 재학습은 본질적으로 최소 두 번의 엔진 빌드다. 현재는 하지 않는 것이
맞다. 먼저 보존된 E1/E3 BAR로 엄밀한 A/B가 가능한지 확인하고, PGO가 측정 잡음을
넘어 실제로 이겼으며 interaction CPU가 남은 병목일 때만 3개월차에 검토한다.

재학습한다면 특정 Naver/Slack만 빠르게 하는 profile이 아니라 Naver, Daum,
Reddit, YouTube, Telegram 및 로컬 generic DOM/JS fixture에서 load·scroll·typing을
균형 있게 수집해야 전체 웹에 일반화된다.

### 6-3. 물리적 하한과 중단점

현재 자료로 Naver의 이론적 최소 시간을 계산할 수는 없다.

- 70% network gap은 순수 CPU time이 아니다.
- phase는 중첩되고 Network/GC/모든 decode/process startup을 다 포함하지 않는다.
- first-frame은 physical presentation timestamp가 아니다.
- 현재 E5 exclusive style subphase가 아직 없다.

따라서 “파싱+style+layout 최소 X초”라는 수치는 **증거 없음**이다.

현재 확인 가능한 것은 empirical floor뿐이다. B164 control 한 회의 Naver native
load `9834ms`, control median `10407ms`, FCP median `3623ms`는 이미 관찰된 값이지만
cache/network/site 상태가 고정된 이론적 하한은 아니다.

현실적인 중단 기준은 다음이다.

1. 측정 하네스 보강 뒤 8회/arm pilot, 필요 시 18회/arm까지 수행
2. 설정/app-only 후보를 모두 재검토
3. phase가 명확히 지목한 경우에만 runtime-off knob를 묶은 엔진 빌드 1회
4. 그 뒤에도 어떤 후보도 Naver/Daum/Reddit에서 `>2초` 또는 `>10~15%`의
   반복 가능한 개선을 내지 못하면 load 엔진 미세조정을 중단
5. 1초 미만의 효과를 증명하려고 수십 회와 추가 엔진 빌드를 반복하지 않음

“모든 현대 웹사이트가 항상 60fps”는 Q20에서 현실적인 완료 기준이 아니다. B160
Naver에는 >=33ms render-update 271회, >=100ms 133회가 있었고 B164 scroll에도
>34ms frame이 남았다. 현실적 목표는 **로드/hydration 중이 아닌 steady-state의
보이는 타일 스크롤과 입력 응답에서 60fps에 최대한 근접**하는 것이다.

---

## 7. 다음 3개월 로드맵

| 순서 | 작업 | 비용 (설정만/앱BAR/엔진빌드) | 기대 효과 | 근거 | 실패 시 다음 |
|---:|---|---|---|---|---|
| 1 | child stderr를 run-token별로 격리하고 마지막 commit parser, report-ms 인자, style/phase aggregate를 추가 | Windows 하네스만, 재빌드 없음 | 직접 속도 0; 잘못된 누적 합계를 제거하고 다음 결정을 가능하게 함 | B160 로그가 76865→106596→175268→253247→277636→304263 byte-prefix로 누적 | 격리가 안 되면 Debug wrapper의 파일명을 token화하는 앱 BAR |
| 2 | summarizer에 raw/MAD/IQR/paired delta/CI/drift/reject를 추가하고 `pidin %u,%v` CPU delta 저장 | Windows 하네스만, 재빌드 없음 | 직접 속도 0; 1~3초 가짜 winner 제거 | 같은 캠페인 baseline range `1146~2990ms` | CPU 초 해상도가 부족하면 phase만 사용; 고해상도는 앱 diagnostic 검토 |
| 3 | telemetry off/on overhead ABBA 후 E5 phase+style+sync-image 수집: Naver·Daum·Reddit | 설정만, Debug process restart | 병목을 script/style/layout/render/image로 분류. 직접 개선 없음 | coarse B160은 이미 style/render 장시간을 보였지만 current E5 상세값 없음 | overhead가 크면 report 10~30초, 짧은 diagnostic run; 그래도 크면 계측 설계 재검토 |
| 4 | prepaint `2/4/6 ↔ 3/6/10` 반복 + RSS + Reddit tile integrity | 설정만 | 재현 시 Naver load 약 `2245ms`, FCP `1596ms` 회귀 회수 가능 | B164 `10407→12652`, `3623→5219` | 재현 안 되면 3/6/10 유지 판단을 CI로 기록; 새 중간값은 만들지 않음 |
| 5 | prewarm on/off, visible-tiles on/off를 각각 독립 ABBA | 설정만 | prewarm의 Daum `+2483.5ms`/Naver `-1421.5ms` trade-off와 visible single-shot 재판정 | 기존 결과가 혼합이고 memory/반복 부족 | global winner 없으면 per-site 적용이 안전한지 앱 수준에서만 검토, 아니면 conservative off/on 유지 |
| 6 | baseline JIT off/on 격리 후 concurrent on, threshold 500, scale 75/50을 한 변수씩 | 설정만(load); full controller clean allowlist가 필요하면 앱 BAR | 효과 미정, `증거 없음`; 잘못 승격된 JIT 정책 rollback 가능 | baseline 승격 증거가 부분적이고 concurrent/scale 미측정 | 2초/10%를 못 넘으면 baseline/off 중 더 안정적인 값 확정 후 JIT 탐색 종료 |
| 7 | fcp-image clean gate 충돌 수정 후 Debug ABBA | 앱 BAR만 | 실제 효과 `증거 없음`; initial/FCP 전 image 작업을 줄일 가능성 검증 | engine 기능은 존재, 두 실패는 process crash가 아니라 `off` exact gate 충돌 | Naver/Daum 혼합 또는 tile 파손이면 off 확정 |
| 8 | preconnect를 기존 Debug BAR로 재실행하고 StartupOnly Release preflight 추가 | 설정+Windows 하네스, 재빌드 없음 | 현재 구현 효과 미정; 과거 결과는 FCP `+424ms`, load `+5758ms`로 부정적 | B164 실패는 A/Release에서 발생 | 다시 패배하면 preconnect off 영구 확정 |
| 9 | current content filter on/off 재확인 후, 사이트별 tracker subset 한 단계 강화 | 기존 비교는 설정만; rule asset 강화는 앱 BAR | 기존 on은 요청 10개·load 3054ms 절감 방향. 추가 강화 효과는 `증거 없음` | `p0p1-b47`, 현재 6,768 rules | 파손/효과 없음이면 기존 rule로 즉시 rollback, 전역 script reorder는 하지 않음 |
| 10 | webfont on/off와 render-downscale 125/150 A/B, screenshot/scroll 포함 | 설정만 | font 효과 미정; downscale pixel area 이론상 36%/55.556% 감소, 실제 효과 `증거 없음` | 구현은 이미 있고 current E5 비교 없음 | blur/tile seam/hit-test 회귀 시 100 유지 |
| 11 | HTTP/2 `nextHopProtocol`/reuse, TLS repeat, resource type/bytes, image natural/rendered pixel 진단 | 앱 BAR; controlled server는 빌드 없음 | 직접 속도 0; network/image engine 작업 필요 여부 결정 | capability는 있으나 실사이트 사용률 `증거 없음` | public API가 값을 못 주면 한 번의 엔진 계측 후보에 포함하거나 controlled server로 종료 |
| 12 | 옛 E1 BAR에서 system↔mimalloc WebProcess ABBA와 reload/scroll/teardown soak | 기존 BAR+설정, 새 엔진 빌드 없음 | whole-page 효과 `증거 없음`; micro-churn만 `11.383%` 개선 | E1 BAR/volume 보존, 실제 browser A/B 공백 | crash/RSS 증가/2초 미만이면 mimalloc 종료; current engine에 넣지 않음 |
| 13 | 1~12가 image/allocator의 큰 병목을 입증한 경우에만 runtime-off 후보를 한 번에 넣은 통합 엔진 | 엔진 1회 + Debug/Release 앱 BAR | decode-to-scale 등은 가설상 큰 폭 후보이나 현재 수치 `증거 없음` | 긴 엔진 빌드는 측정으로 정당화할 때만 수행 | 3사이트에서 10~15%를 못 넘으면 추가 엔진 최적화 종료 |
| 14 | 보존 E1/E3의 엄밀한 PGO A/B; 승리와 interaction 병목이 모두 확인될 때만 interaction 포함 재학습 | 보존 BAR면 설치/설정; 재학습은 E2+E3 엔진 2회 | 기존 순차 delta `-945.5~-3593ms`, 인과효과는 `증거 없음` | 현재 profile은 unattended load 위주, Slack r06 실패 | PGO-only 승리가 잡음을 못 넘으면 재학습 취소 |

### 엔진 빌드를 묶는 원칙

엔진 빌드는 위 1~12의 결과가 나온 뒤 source를 동결하고 한 번에 한다. 포함할 수
있는 후보도 각각 runtime default off와 독립 knob를 가져야 같은 엔진 한 개로 A/B
할 수 있다.

예:

```text
필수 관측: decoded-pixel/exclusive phase/network protocol telemetry
조건부 후보: decode-to-scale/FCP image policy
조건부 후보: mimalloc selector — 옛 E1 browser A/B와 ABI soak를 먼저 통과한 경우만
```

PGO 재학습은 이와 다르게 instrumented E2와 profile-use E3 두 엔진이 본질적으로
필요하다. 한다면 모든 engine source 후보를 E2 전에 확정해 E2→훈련→E3 한 세트로
끝내야 한다.

## 최종 권고

지금은 새 엔진을 빌드할 때가 아니다. 가장 정보 가치가 큰 일은 이미 들어 있는 E5
phase/style/image 계측을 제대로 격리해 쓰고, 현재 프로덕션 승격값을 통계적으로
재검증하는 것이다. 특히 Naver가 최우선이면 prepaint `3/6/10` rollback 검증이
계측 다음이다.

그 결과가 image decode 또는 allocator를 명확히 지목하지 않으면 mimalloc,
decode-to-scale, PGO 재학습 엔진 빌드는 하지 않는다. 설정/app-only 후보와 한 번의
근거 기반 통합 엔진 뒤에도 반복 가능한 `>2초` 또는 `>10~15%` 개선이 없으면,
이 하드웨어에서 로딩 최적화는 의미 있는 지점까지 왔다고 판정하고 추가 시간은
미디어 호환성·사이트 파손 방지·steady-state 입력/스크롤 품질에 쓰는 것이 맞다.
