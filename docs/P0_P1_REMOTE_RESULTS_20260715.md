# BB10Browser44 P0/P1 원격 최적화 결과 — 2026-07-15

## 결론

사용자 화면 조작 없이 수행할 수 있는 P0/P1 범위를 완료했다.

- 최종 앱: B47 Release, package version `1.0.0.37`
- 채택: JSC RAM 힌트 `512MB → 768MB`
- 유지: RegExp JIT `off`, Naver preconnect `off`, 콘텐츠 필터 `on`, 웹폰트 필터 `on`, Nicosia painting thread `1`
- 생산 진단: `app-diagnostics=off`, `performance-probe=off`, `dom-probe=off`
- P0 계측: `/dev/shmem/bb10browser44-timing.log`만 사용; timer polling과 flash routine log 없음
- 화면 유지: `SCREEN_PROPERTY_IDLE_MODE=SCREEN_IDLE_MODE_KEEP_AWAKE`, runtime rollback knob `keep-awake.txt`

측정 완료 뒤 최종 `p1-optimized` 실사용 프로필은 `startup-timing=off`로 내렸다. 따라서 최종 앱에는 P0 `PerformanceObserver`와 post-load 질의도 실행되지 않으며, 재측정할 때만 `p0-benchmark` 프로필로 다시 켠다.

최종 프로필 실행은 06:07:48부터 06:14:04까지 6분 16초간 사용자 입력 없이 유지했다. 5분 idle timeout을 지난 뒤에도 PID `927547527`가 실행 중이었고, 같은 세션 로그의 Screen property set/flush 결과는 모두 `0`이었다.

스크롤 FPS/painting thread 수처럼 손으로 화면을 움직여야 판정 가능한 항목은 이번 결과에 포함하지 않았다.

## 구현 및 provenance

| 항목 | 값 |
|---|---|
| 앱 소스 커밋 | `d2c47ba` (B47 paint timing), 후속 runner `5d21d16` |
| WPE/dependency | 기존 2.44.4 retention-v7 artifact를 read-only 사용; 재빌드 없음 |
| Runtime volume | `bb10browser44-runtime-b47-p0p1-release-r1` |
| Assembly container | `bb10browser44-b47-p0p1-release-assemble-r1` |
| Bind mount | 없음 |
| BAR | `BB10Browser44-WPE2444-P0P1-B47-Release-Rooted.bar` |
| BAR SHA-256 | `acc7599ea104e8f60a038a7e4a27cb0efb43b8de2d1411915a18181e5e284261` |
| BAR audit | ELF 60개, NEEDED edge 306개, 누락 0 |
| 설치 dname | `com.example.BB10Browser44.testRel_10Browser44d41af1d8` |

P0 경량 로그에는 다음이 실제 실행값으로 기록된다.

- Screen keep-awake set/flush 결과
- prefault 13개 파일의 HIT/MISS/bytes/duration과 합계
- JSC tier/RAM, Nicosia thread, filter compiled-store, preconnect 설정
- navigation start/commit/load-finished
- timer-free `PerformanceObserver`가 보존한 FCP와 한 번의 post-load Performance API snapshot
- 실패, WebProcess 종료, 여유 RAM

## P0 기준선

B47 기준선 1회:

| prefault | FCP | loadEvent | native load-finished | load 종료 여유 RAM |
|---:|---:|---:|---:|---:|
| 0.917초 | 5.770초 | 14.106초 | 14.089초 | 1008MB |

prefault는 9 HIT / 4 MISS, 40,941,764 bytes였다. 기존 문서의 검증과 일치하며 `.66.1` ICU 3개와 `libcairo.so.2`는 계속 MISS다. 이번 작업은 이 파일명을 고쳐 eager read 범위를 바꾸지 않았다.

## P1 단일 변수 ABBA 결과

각 항목을 `A-B-B-A-A-B` 순서로 실행했다. 총 24/24회가 유효했고, 모든 회차에서 BAR SHA와 설정 SHA를 기록했다. Naver 응답 시간이 실험 도중 크게 변했으므로 전체 시간대 중앙값만 보지 않고 인접한 A/B 쌍의 `B-A` 중앙 차이를 우선했다.

| 실험 | A | B | FCP B-A 중앙 | loadEvent B-A 중앙 | 추가 관찰 | 판정 |
|---|---|---|---:|---:|---|---|
| JSC RAM | 512MB | 768MB | **-171ms** | **-125ms** | FCP 3쌍 모두 개선, 여유 RAM 중앙 -6MB | **768MB 채택** |
| RegExp JIT | off | on | +79ms | +11ms | 일관된 이득 없음, 여유 RAM 중앙 -18MB | off 유지 |
| Naver preconnect | off | naver | +424ms | +5758ms | 3쌍 중 2쌍에서 느림, 외부 변동 큼 | off 유지 |
| 콘텐츠 필터 | on | off | +267ms | +3054ms | 요청 +10개, 여유 RAM 중앙 -19MB | on 유지 |

JSC RAM의 단순 그룹 중앙값도 같은 방향이었다.

- 512MB: FCP 4.826초, loadEvent 13.023초
- 768MB: FCP 4.675초, loadEvent 12.982초

이는 FCP 약 3.1% 개선이지만 loadEvent 개선은 약 0.3%라서, 큰 속도 향상으로 과장하면 안 된다.

## 최종 조합 재검증

`768MB / RegExp off / preconnect off / filter on`으로 3/3회 유효:

| 지표 | 3회 값 | 중앙값 |
|---|---|---:|
| prefault | 1.017 / 1.034 / 1.030초 | 1.030초 |
| FCP | 6.408 / 6.353 / 6.900초 | 6.408초 |
| loadEvent | 16.916 / 18.163 / 18.134초 | 18.134초 |
| 여유 RAM | 981 / 980 / 967MB | 980MB |

이 절대값은 Naver가 느려진 후반 시간대 결과라 초기 기준선과 직접 성능 비율을 계산하면 안 된다. 이 3회는 승자 조합의 반복 안정성, 설정 SHA 일치, 오류·크래시·메모리 가드 부재를 확인한 것이다.

## 적용 파일과 재현

- P0 원본 기준선: `tools/device/p0-benchmark-settings`
- 최종 채택값: `tools/device/p1-optimized-settings`
- 단일 프로필 runner: `tools/windows/Run-P0P1Benchmark.ps1`
- ABBA matrix: `tools/windows/Run-P0P1Matrix.ps1`
- Windows raw 결과: `device-results/p0p1-b47/`

최종 설정 적용:

```powershell
Set-Location C:\bb10dev\BB10Browser44
.\tools\device\Apply-AppOptSettings.ps1 -Profile p1-optimized -Device 169.254.0.1
```

## 남은 경계

- `nicosia-painting-threads=2`는 scroll FPS/jank와 화면 손상을 직접 보며 판단해야 하므로 원격 P1 승자에 넣지 않았다.
- `JSC RAM=1024MB`는 768MB의 이득이 작고 WebKit memory-footprint backstop이 현재 artifact에서 작동하지 않으므로 시험하지 않았다.
- Soup 연결 노브, memory resource cache, network trace는 현재 엔진 consumer가 없어 이번 범위에서 건드리지 않았다.
- WPE/JSC/ICU 재빌드는 수행하지 않았다.
