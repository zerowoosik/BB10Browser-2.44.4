# 층화 재분석 결과와 무조작 적용 내역 + 물리 테스트 런북

작성일: 2026-07-15 (저녁)
실행 근거: `WPE2444_SCROLL_BUILD_DOCS_REVIEW_20260715.md` Part C 전체 집행
원칙: 무조작으로 검증 가능한 것은 적용 완료, 물리 조작이 필요한 것은 패치·프로필·명령까지 준비.
**기기 설정과 설치 상태는 건드리지 않았다** (사용 중이므로).

---

## 1. 층화 재분석 (Part C #0) — 완료, 판정 나옴

기기의 기존 로그(`early-scroll-diag-20260715-*`, b35 `*-image-a-success-diag-20260714-0817`)를
회수해 NAV_LOAD_FINISHED(t_ms=248514885) 기준으로 층화했다.
도구: `tools/device/analyze-scroll-diag.py` (이번에 저장소 편입, 실로그로 검증).

| 층 | n | total med/p95 | paint med/p95/max | swap med/p95/max |
|---|---:|---|---|---|
| **b50 로딩 중** | 32 | 40/81 | **32/69/78** | 3/18/25 |
| **b50 로드 후** | 37 | 27/43 | **20/35/95** | 3/**28/63** |
| **b35 로드 후** | 36 | 28/45 | **20/30/50** | 3/**18/19** |
| b35 로딩 중 | 7 | 24/28 | 21/23/23 | 3/9/9 |

(slow-frame ≥20ms만 로깅되므로 전부 tail 통계. b35 로딩 중 n=7 = 커버 때문에
로딩 중 스크롤이 거의 없었다는 예측과 일치)

### 판정

1. **P4 엔진 회귀 기각.** 로드 후 paint가 med 20=20, p95 30→35로 동일.
   회귀 문서 §5.2의 "paint p95 30→68" 악화는 **전부 로딩 중 표본**에서 왔다.
   → **B51 vs B54 엔진 A/B(리뷰 Part C #5)는 취소.** 필요 조건이 사라짐.
2. **swap tail 회귀는 실재.** 로드 후에도 p95 18→28, max 19→63.
   fence4/drain16 → 0/0 변경과 시기·기전이 일치.
   → **upload-budget=16MB A/B가 1순위 물리 테스트.**
3. 체감 악화의 주성분: progressive 노출(paint 2배 구간에서 스크롤) + swap tail + 터치 축 오분류.
4. touch MOVE→다음 slow-frame 종료 (tail join): med 56 / p95 150 / max 173ms.
5. **input→present 계측에 대한 정정**: 리뷰 문서 A.3에서 "앱-only"로 분류했으나
   present는 엔진 쪽(compositor-direct-slow가 이미 측정)이라 앱 단독 계측은 불가.
   대신 touch.log와 at_ms가 같은 단조 시계이므로 **로그 조인으로 계산** —
   analyze-scroll-diag.py의 `--touch` 옵션으로 구현했다. 전 프레임(<20ms 포함) 계측은
   엔진 trace 확장이 필요하며 layer-only compositor 작업(gate됨)과 함께 간다.

---

## 2. 무조작 적용 완료 내역

| 항목 | 내용 | 상태 |
|---|---|---|
| 층화 분석 | 위 §1 | **완료** |
| 분석 도구 편입 | `tools/device/analyze-scroll-diag.py` — 층화 + touch join + gate 사용법 주석 | **완료** |
| 터치 축 패치 (b58) | `touch-axis-min-px` (기본 6, 0=구동작 롤백). 축 판정을 한 축이 6px 이상 움직일 때까지 보류, 판정 시 touch-down부터 누적 재생(기존 메커니즘). 샘플 수 게이트는 실측 노이즈(-4,2/-3,1/-2,0 연속)가 계속 작아서 **거리 게이트만** 채택. `GATE9_TOUCH_AXIS_LOCK`에 samples/min_px 추가, `GATE9_TOUCH_AXIS_MIN` 설정 로그 추가 | **코드 완료** (빌드·검증 대기) |
| A/B 프로필 5종 | `tools/device/profiles/scroll-diag-{baseline,drain16,band128,loading33,prepaint2}.conf` — 기기 현재 설정 스냅샷 기반 + 진단 3종 on + 변수 1개씩 | **완료** |
| `Build-WPE2444Bar.ps1` | 위험 기본값(구식 P3 볼륨) 제거 → ArtifactVolume/DepsVolume 필수 인자화(누락 시 throw) | **완료** |
| `Export-WPE2444Artifacts.ps1` | 하드코딩(artifacts-r1) 제거 → `-ArtifactVolume` 필수 인자화 | **완료** |
| git remote | 양쪽 저장소에 `winlan`(192.168.0.9) 추가 — Tailscale 죽어도 push 가능 | **완료** |
| 빌드 문서 | LAN 폴백/§9.6 갱신/스크롤 gate+last-good 표/rollback 블록/PERIODIC_MEMORY_MONITOR/appopt b11 병기/Brotli 착수조건/상호참조 | **완료** |
| 회귀 문서 | §14 층화 결과 + 교정된 결론 + 갱신된 실행 순서 append | **완료** |
| 기본 설정 문서화 | `config/settings.conf`와 touch 후보 프로필에 `touch-axis-min-px=6` 명기, 후보 프로필 tap-slop을 기기 실험값(2)으로 정렬 | **완료** |

빌드/설치: 아래 §4 참조 (Docker 상태에 따라).

---

## 3. 물리 테스트 런북 (사용자 조작 필요 — 준비 완료)

각 세션: 프로필 적용 → 앱 재시작 → m.naver.com → **로드 완료 후** 세로 드래그 3회 +
로딩 중 드래그 2회 → 앱 종료 → 로그 회수 → 분석. 이상값 삭제 금지(실패 gate 항목은
그 프로필의 실패로 기록). 배터리 잔량과 기기 온기를 세션 메모에 남길 것.

### 세션 1 — swap tail 판정 (1순위)

```powershell
# 프로필 적용 (Windows)
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\device\Apply-AppOptSettings.ps1 `
  -Profile scroll-diag-baseline -Device 169.254.0.1
# → 제스처 → 로그 회수 후:
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\device\Apply-AppOptSettings.ps1 `
  -Profile scroll-diag-drain16 -Device 169.254.0.1
# → 동일 제스처
```

판정: drain16의 **로드 후 swap p95/max**가 baseline 대비 뚜렷이 줄고(목표: b35 수준 18/19)
paint가 그대로면 → `upload-budget=16777216`을 프로덕션 승격. swap이 그대로면 fence=4를
별도 세션으로 (두 값 동시 변경 금지).

### 세션 2 — b58 터치 패치 검증 (BAR 설치 후)

체크: ①세로 스크롤 시작이 이전과 같이 즉각적인가 ②2~4px 노이즈 가로 오분류가
사라졌는가 (`GATE9_TOUCH_AXIS_LOCK ... axis=horizontal total=-4,2` 류가 로그에서 소멸)
③네이버 가로 캐러셀이 여전히 동작하는가 ④탭/클릭 정상 ⑤`touch-axis-min-px=0`으로
롤백했을 때 구동작 복원.

### 세션 3 (선택) — B54 재설치: progressive 유무 체감 + rollback 리허설

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\windows\Install-Rooted.ps1 `
  -BarRel BB10Browser44-WPE2444-B54-P234-Final-Release-Rooted.bar -DeviceHost 169.254.0.1
```
층화가 인과를 이미 증명했으므로 이 세션은 "어느 쪽 UX를 선호하는가" 판정용:
느리지만 완성된 화면(B54) vs 빠르지만 로딩 중 janky(B56/58).

### 세션 4 — 로딩 중 스크롤 완화 knob (각각 단독)

`scroll-diag-band128` → `scroll-diag-loading33` → `scroll-diag-prepaint2` 순.
각각 로딩 중 층의 paint p95와 체감(로딩 중 드래그 2회)으로 판정.
loading33은 양방향 가설(paint 예산 2배 vs 스크롤 30fps 상한) — 체감 우선.

### 분석 (모든 세션 공통, Mac)

```bash
python3 tools/device/analyze-scroll-diag.py \
  --timing <회수한 timing.log> --stderr <회수한 web.stderr.log> --touch <회수한 touch.log>
```

---

## 4. 빌드 상태

b58 앱(터치 패치)의 BAR 조립은 앱-only이며 Docker가 살아 있으면 무조작으로 가능:

```powershell
Set-Location C:\bb10dev\BB10Browser44
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\windows\Build-WPE2444Bar.ps1 `
  -ArtifactVolume bb10browser-2444-artifacts-p234-integrated-r1 `
  -DepsVolume bb10browser-2444-deps-p234-integrated-r1 `
  -RuntimeVolume bb10browser44-runtime-b58-touch-axis-release-r1 `
  -ContainerName bb10browser44-b58-touch-axis-release-assemble-r1 `
  -OutputBar BB10Browser44-WPE2444-B58-TouchAxis-Release-Rooted.bar `
  -BuildId 48 -BuildFlavor Release
```

결과는 본문 하단 §5에 기록.

## 5. 실행 로그 (2026-07-15 저녁)

- 층화 분석: **완료** (§1)
- 커밋: 앱 `451a573`, 엔진 `57f0bb3` — **양쪽 `winlan`(192.168.0.9)으로 push 완료,
  Windows HEAD 일치 확인**
- winlan remote에는 `remote.winlan.{upload,receive}pack = powershell -NoProfile -Command …`
  설정이 필요했다 (`win` remote와 동일 — Windows cmd가 scp식 경로의 작은따옴표를 못 벗김).
  두 저장소 모두 설정 완료.
- **B58 BAR: 조립 완료** (Docker Desktop 재기동 후 §4 명령 그대로 실행, AUDIT_OK):

  ```text
  파일:      C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-B58-TouchAxis-Release-Rooted.bar
  BuildId:   48 / Release
  BAR SHA:   2C0684DCEAFDBE740D631F5E61DE0DDE8FB59DC01FDBD73F55419086526ABCE9
  엔진 SHA:  966F886D…F250A3   ← B54~B57과 동일 (엔진 무변경 증명)
  entry SHA: 26776A7EAAAF9161…F99E5B60
  감사:      AUDIT_OK elf=60 edges=306 missing=0
  검증:      runtime 볼륨의 앱 바이너리에서 touch-axis-min-px / GATE9_TOUCH_AXIS_MIN /
             min_px=%d 문자열 확인, entry SHA 일치
  ```

  변경분은 터치 축 패치 하나뿐이다. **설치는 미실시** — 런북 세션 2에서 설치·검증.
- 기기: 설정·설치 무변경. 현재 설치본 B56/B57(progressive), 설정은 터치 후보 활성 상태 그대로.
