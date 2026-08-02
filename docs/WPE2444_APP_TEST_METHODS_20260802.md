# WPE 2.44.4 앱·성능 테스트 표준 방법 (2026-08-02)

이 문서는 BB10Browser44에서 지금까지 사용한 테스트 방법을 하나로 정리하고,
다음 앱-only/설정/엔진 후보를 같은 조건으로 다시 검증하기 위한 표준 절차를
정한다. 특히 자동 스크롤, 물리 터치, Q20 트랙패드, 물리 키보드는 서로 다른
경로를 통과하므로 결과를 섞어 해석하지 않는다.

이 문서는 **기존 코드의 수정 지시서가 아니다.** Claude가 진행 중인 source/UI/
하네스 변경에는 손대지 않고, Codex가 실제로 단말에 접근해 무엇을 읽고 어떤
방법으로 앱·스크롤·입력을 시험했는지만 재현 가능하게 기록한다.

기준 소스는 앱 저장소 `525521f`이다. 이 HEAD에는 다음 host-side 하네스 보강이
들어 있다.

- 단일 run child log 격리 확인
- 임의의 안전한 단일 설정 키 override
- WebCore phase report 주기 지정
- UI/Web/Network 누적 CPU 수집
- 단일 설정 ABBA runner와 3개 후보 campaign-set runner

마지막으로 감사된 B165 BAR의 앱 commit은 `bde1b01`이다. 이후 `bd33eee`에서
UI texture teardown 누락을 고쳤지만 이 변경은 다음 앱 BAR에 들어가야 단말에
반영된다. 즉 host-side 테스트 도구가 최신이라는 사실과 단말 앱이 최신이라는
사실은 별도로 확인해야 한다.

## 1. 가장 중요한 구분

| 시험 | 실제로 측정하는 것 | 측정하지 못하는 것 |
|---|---|---|
| 단일 site test | commit, load-finished, DOM/프로세스 생존, 선택적 CPU·메모리·phase | 물리 스크롤 감각, 실제 화면 FPS |
| no-touch/live benchmark | 같은 Debug 프로세스의 다사이트 탐색과 3 viewport 자동 스크롤 | 터치·트랙패드 입력 경로, Release 성능 |
| 자동 scroll probe | `scrollTo()` 왕복 중 rAF 간격과 lazy DOM/이미지 증가 | physical scroll settle, 손가락/트랙패드 latency |
| interaction A/B | 실제 터치·트랙패드 입력부터 dispatch/scroll/swap까지 | 사람이 느끼는 화질과 정확한 화면 내용 |
| keyboard A/B | 실제 Q20 key arrival부터 DOM 처리·scene·swap까지 | 입력된 문자열·caret가 화면에서 올바른지는 자동 판정 불가 |
| memory timeline/monitor | system free memory, process data size, 프로세스·밝기·저장소 상태 | 정확한 private RSS/PSS |
| UI·tile 수동 확인 | 깨짐, 빈 타일, blur, caret, hit target, 체감 | 재현 가능한 정량 통계 |

`Run-WPE2444LiveBenchmark.ps1`의 `scroll_frame_p50_ms`를 바로 “실제 FPS”라고
부르면 안 된다. 이는 36회 rAF callback 사이의 간격이다. QNX display에 실제로
제시된 모든 frame을 세는 계측이 아니며, 결과 schema도
`bounded-three-viewport-rAF-scroll-probe`라고 명시한다.

## 2. 공통 실행 환경과 안전 규칙

### 2.1 실행 위치

- 소스와 문서는 Mac의 `/Users/zerowoo6/blackberry/dev/BB10Browser44`가 기준이다.
- BAR 감사·설치·단말 테스트는 Windows의 `C:\bb10dev\BB10Browser44`에서 한다.
- Q20 USB SSH 주소는 `169.254.0.1`이다. Windows의 LAN/Wi-Fi 주소가 바뀌어도
  단말 SSH 주소로 대신 쓰지 않는다.
- 로컬 HTTP fixture만 Windows USB interface 주소(통상 `169.254.0.2`)를 쓴다.

### 2.2 실제 접속 경로

단말로 Mac에서 직접 SSH한 것이 아니라 항상 다음 두 단계로 접근했다.

```text
Mac Codex
  → Windows build node의 OpenSSH (WOOSIK@Windows-IP)
    → Windows의 PLINK/PSCP
      → USB로 연결된 Q20 root@169.254.0.1
```

Mac에서 Windows로 들어갈 때 사용한 형식은 다음과 같다.

```bash
ssh -i /Users/zerowoo6/blackberry/dev/bb10_build_ed25519 \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=accept-new \
  -o ConnectTimeout=10 \
  WOOSIK@172.30.1.63
```

`172.30.1.63`은 사용자가 마지막으로 알려 준 Windows 주소다. 네트워크가 다시
바뀌면 현재 주소로 교체한다. 프로젝트의 일반 기본 주소는 `192.168.0.9`였으며,
Tailscale 주소는 사용자가 명시했을 때만 쓴다.

Windows PowerShell에 들어간 뒤 Q20 연결을 확인한 형식은 다음과 같다.

```powershell
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

& $plink -batch -ssh root@169.254.0.1 -i $key `
  'echo DEVICE_SSH_OK; date; uname -a'
```

BB10의 오래된 SSH server 때문에 Windows OpenSSH가 실패하면 PLINK를 사용했다.
Windows OpenSSH를 직접 쓸 때는 다음 legacy option이 필요할 수 있다.

```powershell
ssh -i C:\bb10dev\bb10ssh\private `
  -o IdentitiesOnly=yes `
  -o HostKeyAlgorithms=+ssh-rsa `
  -o PubkeyAcceptedAlgorithms=+ssh-rsa `
  root@169.254.0.1
```

Q20 root private key는 Windows에만 두고 Mac이나 문서 작업 폴더로 복사하지 않았다.
대부분은 shell에 직접 들어가기보다 Windows의 project runner를 Mac SSH로 호출했고,
runner 내부에서 PLINK/PSCP가 Q20을 제어하게 했다.

### 2.3 Q20에서 읽었던 상태

성능 run 전후에 다음 경로와 명령을 읽었다.

```text
pidin ar
  UI, WPEWebProcess, WPENetworkProcess PID와 동시 실행 package 확인

/pps/services/backlight/display0/state
  CurrentBrightness가 0보다 큰지 확인

/proc/meminfo
  MemTotal, MemFree 확인

pidin -p <PID> -F ...
  process data-size와 누적 user/system CPU 확인

/accounts/1000/shared/misc/BB10Browser44/settings.conf
  현재 적용 settings와 SHA-256 확인

/accounts/1000/shared/misc/BB10Browser44/debug.log
/accounts/1000/shared/misc/BB10Browser44/stderr.log
/dev/shmem/bb10browser44-timing.log
/dev/shmem/wpe-child-*.stderr.log
  앱, navigation, Web/Network process 증거 회수
```

장시간 상태 확인은 `Monitor-WPE2444Unattended.ps1`로 한 번의 SSH session 안에서
읽기만 했다. monitor는 앱을 실행·종료하거나 설정을 바꾸지 않고 process,
brightness, memory, storage, crash marker를 NDJSON으로 기록한다.

### 2.4 앱을 원격으로 띄운 방법

Windows runner가 다음 PPS launch payload를 ASCII 파일로 만들었다.

```text
@control
msg::launchApp
dat:json:{"dname":"com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b"}
id::<run별 고유 ID>
```

이 파일을 PSCP로 Q20의 `/var/tmp`에 올린 뒤 다음처럼 Navigator control channel에
전달했다.

```sh
cat /var/tmp/<launch-file>.pps > /pps/system/navigator/control
```

실행 여부는 fixed sleep 하나만 믿지 않고 `pidin ar`에서 exact DName entry를
찾아 확인했다. 새 run 전에 같은 DName entry PID에 `SIGTERM`을 보내고 자식까지
사라질 때까지 기다렸다. 강제 종료는 하지 않았다.

설정 A/B 때는 shared `settings.conf`를 Windows로 먼저 회수하고 hash를 남겼다.
candidate 파일은 임시 이름으로 업로드한 뒤 `chmod`와 atomic `mv`로 적용했고,
시험이 끝나면 원본 파일을 같은 방식으로 복원하고 hash를 다시 비교했다.

### 2.5 금지 사항

- QNX에서 `rmdir`를 사용하지 않는다.
- `slay`, `pkill`, `kill -9`, `SIGKILL`로 브라우저를 끄지 않는다.
- 앱 전체 데이터, cookie, login state 또는 shared storage를 성능 run 사이에
  임의로 지우지 않는다.
- 다른 BB10Browser44 Debug/Release package가 동시에 실행된 상태에서 A/B하지
  않는다.
- 화면이 꺼졌거나 잠긴 상태의 run을 유효 표본으로 쓰지 않는다.

현행 runner는 exact DName의 entry process에 `SIGTERM`을 보내고, 자식 process와
EGL/KGSL teardown이 끝날 때까지 기다린다. 15초 안에 정리되지 않으면 강제 종료로
넘어가지 않고 run을 실패시킨다. 이는 반복 강제 종료로 KGSL context가 누적되는
문제를 막기 위한 의도된 동작이다.

`Run-P0P1Benchmark.ps1`, `Run-P0P1Matrix.ps1`, `Run-P2MemorySoak.ps1`과 이를
직접 호출하는 옛 P3 계열은 과거 B48 전후 결과 재현용이다. 그중 일부는 아직
`slay`를 쓰므로 현행 단말 시험에 실행하지 않는다. 필요한 기능은 아래의
`Run-WPE2444SiteTest.ps1` 또는 read-only monitor로 옮긴 뒤 사용한다.

### 2.6 run 전 체크리스트

1. Mac `main`과 Windows `win/main`의 commit이 일치하는지 확인한다.
2. BAR provenance의 BAR/app/engine/settings hash와 BuildId/flavor가 감사 결과와
   일치하는지 확인한다.
3. 설치된 package가 시험하려는 Debug 또는 Release인지 확인한다.
4. 다른 브라우저 package와 불필요한 앱을 모두 종료한다.
5. 화면을 직접 깨우고 잠금을 해제한다. 자동화는 `CurrentBrightness > 0`을
   확인할 수 있지만 잠금 해제나 물리 입력을 대신하지 않는다.
6. `keep-awake=on`을 확인하고, run 중 USB를 빼거나 화면을 끄지 않는다.
7. 동일 Wi-Fi, 동일 site URL, 동일 cache 정책, 동일 run 수를 사용한다.
8. 첫 run의 냉각·DNS·cache 편향을 줄이기 위해 A-B-B-A 순서와 run 사이 cooldown을
   사용한다.
9. 기존 settings hash를 저장하고 종료 경로에서 정확히 복원되는지 확인한다.

## 3. 테스트 선택표

| 목적 | 우선 도구 | 사용자 조작 |
|---|---|---|
| BAR 정적 동일성 | `Audit-WPE2444Bar.ps1`, E5 audit | 없음 |
| 앱 설치·전면 실행 | `Install-Rooted.ps1`, `Launch-Rooted.ps1` | 설치 직전 앱 종료가 필요할 수 있음 |
| Naver 한 번 진단 | `Run-WPE2444SiteTest.ps1` | 없음 |
| 단일 knob 반복 A/B | `Run-WPE2444SettingsAB.ps1` | 없음 |
| fcp-image/JIT/webfont 일괄 A/B | `Run-WPE2444ABCampaignSet.ps1` | 없음 |
| 다사이트 load와 자동 scroll | `Run-WPE2444NoTouchAB.ps1` + live benchmark | 없음, 화면은 켜져 있어야 함 |
| 결과 비교표 | `Summarize-WPE2444NoTouchAB.ps1` | 없음 |
| touch/trackpad latency | `Run-WPE2444InteractionAB.ps1` | 각 phase의 실제 gesture |
| 물리 keyboard latency | 같은 interaction runner의 keyboard phase | 지시된 개수만 실제 타이핑 |
| Slack 장시간 생존·메모리 | site test memory timeline + monitor | 로그인/워크스페이스 진입은 수동 |
| 현재 상태 read-only 감시 | `Monitor-WPE2444Unattended.ps1` | 없음 |
| WebCore 병목 분류 | site test phase telemetry | 없음 |
| Brotli 전송 호환 | `Run-WPE2444BrotliTest.ps1` | 없음 |
| Reddit tile·UI 화질 | 자동 scroll 회귀 + 물리 수동 확인 | 실제 스크롤과 눈으로 확인 |
| PGO 학습 | `Collect-WPE2444PgoTraining.ps1` | 별도 승인된 PGO cycle에서만 |

## 4. BAR 감사, 설치, 기본 smoke

### 4.1 정적 감사

새 BAR는 설치 전에 다음을 확인한다.

- BuildId와 Debug/Release flavor
- app entry SHA-256
- engine SHA-256
- packaged settings SHA-256
- 필요한 E1/E3/E5 feature marker
- ELF dependency closure와 누락 library 0건

감사 명령의 상세 flag는 해당 Build script가 provenance에 기록한 호출과 같은 값을
쓴다. 과거 B163/B164/B165를 재감사할 때는 새 BuildId 지문으로 덮어쓰지 않고
각 version gate가 보존되는지도 확인한다.

### 4.2 설치와 실행

Windows PowerShell에서 다음 형식을 사용한다.

```powershell
.\tools\windows\Install-Rooted.ps1 `
  -BarRel BB10Browser44-WPE2444-B165-E5Consolidated-Debug-Rooted.bar

.\tools\windows\Launch-Rooted.ps1 `
  -DName com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b `
  -WaitSeconds 8
```

설치 성공 문자열만으로 끝내지 말고 설치된 entry/engine/settings hash를 provenance와
다시 맞춘다. 새 설치가 끝나면 Debug를 곧바로 전면 실행해 화면이 꺼지지 않게 한다.

### 4.3 B165/B166 UI smoke

다음 항목은 자동 load 결과로 대체할 수 없다.

1. reload 화살표가 back/forward와 비슷한 굵기로 선명한지 확인한다.
2. AD toggle이 오른쪽 여백 안에 있고 label과 badge가 겹친 부분도 눌리는지 본다.
3. 한/A·Shift·Alt badge가 AD 위에서도 읽히는지 확인한다.
4. URL editor 첫 진입은 하늘색이고 caret가 없어야 한다.
5. 첫 field tap 또는 첫 물리 key가 URL 끝의 caret를 활성화해야 한다.
6. 긴 URL의 오른쪽 끝, Left/Right, Backspace, Enter, Escape를 확인한다.
7. `×`가 URL만 지우고 AD 영역과 충돌하지 않는지 확인한다.
8. 앱을 정상 종료·재실행해 GL/KGSL 오류나 badge/icon 유실이 없는지 본다.

## 5. 단일 사이트 load·DOM·phase·메모리 시험

기본 도구는 `tools/windows/Run-WPE2444SiteTest.ps1`이다. 결과는
`.device\site-tests\<timestamp>-<name>`에 남는다.

### 5.1 Naver 기본 진단

```powershell
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b165-naver-r01 `
  -StartUrl https://m.naver.com/ `
  -ExpectedHost m.naver.com `
  -DomProbe off `
  -CapabilityProbe off `
  -TelegramWorkerStorageProbe off `
  -WaitSeconds 75
```

최소 유효 조건은 올바른 HTTPS host/generation의 commit과 load-finished, UI/Web/
Network 생존, fatal marker 없음이다. `result.json`의
`child_log_isolation=clean`도 확인한다. `leftover-detected`이면 site test가 끝까지
실행됐더라도 성능 표본에서는 제외한다.

### 5.2 WebCore phase와 메모리 동시 수집

```powershell
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b165-naver-phase-r01 `
  -StartUrl https://m.naver.com/ `
  -ExpectedHost m.naver.com `
  -DomProbe off `
  -CapabilityProbe off `
  -TelegramWorkerStorageProbe off `
  -WebCorePhaseTelemetry on `
  -WebCorePhaseReportMs 5000 `
  -JscGcTelemetry off `
  -CollectMemoryTimeline `
  -MemoryPollSeconds 5 `
  -WaitSeconds 75
```

phase telemetry 자체의 overhead가 있으므로 `off-on-on-off`를 한 block으로 두고
최소 네 block을 반복한다. phase on 자료는 병목의 비율을 보는 진단이고, 최종
성능 승격은 telemetry off 결과로 판단한다.

### 5.3 단일 숨은 knob 시험

전용 parameter가 없는 키는 마지막에 적용되는 `SettingOverrides`를 쓴다.

```powershell
$override = @{ 'fcp-image-admission' = 'on' }
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b165-fcp-image-on-r01 `
  -StartUrl https://m.naver.com/ `
  -ExpectedHost m.naver.com `
  -DomProbe off `
  -CapabilityProbe off `
  -TelegramWorkerStorageProbe off `
  -SettingOverrides $override `
  -WaitSeconds 75
```

키와 값은 runner의 allowlist 형식 검사를 통과해야 한다. 이 기능은 한 run을 쉽게
만들기 위한 것이지 여러 설정을 한꺼번에 바꾸는 허가가 아니다.

### 5.4 주요 산출물

| 파일 | 내용 |
|---|---|
| `result.json` | 성공 여부, host/generation, 설정, 프로세스 생존, hash, 격리 상태 |
| `timing.log` | native navigation, PAGE_TIMING, phase/scroll marker |
| `debug.log` | 앱 gate와 loading cover 상태 |
| `child.stderr.log` | Web/Network child 진단 |
| `cpu-usage.log` | UI/Web/Network의 수집 시점 누적 user/system CPU |
| `memory-timeline.log` | MemFree와 UI/Web/Network data-size 시계열 |
| `system.log` | memory run 종료 직전 slog2 tail |
| `processes.log` | 최종 프로세스 구성 |
| `webprocess-map.log` | WebProcess와 엔진 load map |
| `settings-before.conf`/`settings-test.conf` | 적용 전후 설정 증거 |
| `dom-dump.html` | opt-in DOM probe 결과; 민감정보 redaction 후 보관 |

`pidin`의 process code column에는 shared mapping이 포함된다. memory timeline의
data-size를 private RSS나 PSS라고 바꾸어 적지 않는다. CPU 값도 fresh process의
수집 시점 누적값이므로 run 간 PID continuity가 깨지면 비교하지 않는다.

`-CleanPerformance`는 단순히 “진단만 off”가 아니라 JIT 등 일부 값을 고정하는
통제 profile이다. 현재 설치된 production settings를 그대로 재는 목적이라면
무심코 붙이지 않는다.

## 6. 단일 설정 ABBA 시험

`Run-WPE2444SettingsAB.ps1`은 site test를 A-B-B-A 순서로 반복한다. 한 block에
A 2회, B 2회가 있고, `-Blocks 4`이면 조건별 8회다.

```powershell
.\tools\windows\Run-WPE2444SettingsAB.ps1 `
  -CampaignName fcp-image-naver `
  -Key fcp-image-admission `
  -BaselineValue off `
  -CandidateValue on `
  -StartUrl https://m.naver.com/ `
  -ExpectedHost m.naver.com `
  -Blocks 4 `
  -WaitSeconds 75
```

결과는 `.device\settings-ab\<timestamp>-<campaign>`에 남는다.

- `runs.jsonl`: 각 run의 raw record
- `summary.json`: A/B raw vector, median, MAD, block 내 paired delta, 방향 일치율
- `<run>.console.log`: launch/result와 오류

현재 runner는 load/commit/loading-cover/WebProcess CPU의 간단한 pilot 통계를
낸다. 95% CI, IQR, drift slope는 아직 내지 않으므로 작은 차이를 최종 승격 근거로
쓰지 않는다. `failed=false`뿐 아니라 각 run의 site `result.json`에서 host,
generation, child-log 격리, process 생존도 확인한다.

세 후보를 순서대로 돌릴 때는 다음을 쓸 수 있다.

```powershell
.\tools\windows\Run-WPE2444ABCampaignSet.ps1 -Blocks 4 -WaitSeconds 75
```

현재 campaign set은 다음 세 가지다.

1. `fcp-image-admission: off ↔ on`
2. `jsc-concurrent-jit: off ↔ on`
3. `webfont-block: on ↔ off`

`all-done.txt`는 script가 끝까지 도달했다는 marker일 뿐 세 campaign이 모두
유효하다는 뜻은 아니다. 각 campaign의 `summary.json`, valid run 수와 console
log를 별도로 확인한다.

## 7. 다사이트 no-touch A/B와 자동 스크롤

### 7.1 실행 구조

`Run-WPE2444NoTouchAB.ps1`은 Debug BAR를 한 번 설치하고 profile마다 settings를
바꾼 뒤 exact DName만 정상 재시작한다. 내부의 `Run-WPE2444LiveBenchmark.ps1`이
Naver, Daum, YouTube, Telegram, Google, DCInside, Namuwiki, Ruliweb, Reddit,
Slack을 지정된 횟수만큼 탐색한다. Slack은 다른 결과를 오염시키지 않도록 마지막에
둔다.

prepaint 2/4/6 대 3/6/10처럼 세 키가 함께 움직이는 profile은 단일-key runner가
아니라 이 경로를 쓴다. 네 ABBA block 예시는 다음과 같다.

```powershell
$profiles = @()
1..4 | ForEach-Object {
  $profiles += @(
    'production-prepaint-246',
    'production-baseline',
    'production-baseline',
    'production-prepaint-246'
  )
}

.\tools\windows\Run-WPE2444NoTouchAB.ps1 `
  -DebugBarRel BB10Browser44-WPE2444-B165-E5Consolidated-Debug-Rooted.bar `
  -Profiles $profiles `
  -NaverRuns 1 `
  -DaumRuns 1 `
  -YouTubeRuns 1 `
  -TelegramRuns 1 `
  -SlackRuns 0 `
  -GoogleRuns 0 `
  -DcInsideRuns 0 `
  -NamuwikiRuns 0 `
  -RuliwebRuns 0 `
  -RedditRuns 1 `
  -OutputRoot C:\bb10dev\BB10Browser44\device-results\b165-prepaint-abba
```

이미 정확한 Debug가 설치돼 있으면 `-SkipDebugInstall`과
`-ExpectedInstalledEngineSha256 <64자리 hash>`를 함께 쓸 수 있다. hash 확인 없이
설치를 건너뛰지 않는다.

### 7.2 자동 scroll probe의 실제 동작

Windows의 live benchmark는 Debug 앱의 controller를 통해 새 URL을 요청했다.
UI PID마다 다음 RAM control/ack channel을 사용했으며, Windows가 명령을 게시하고
앱이 navigation state와 generation을 돌려줄 때까지 polling했다.

```text
/dev/shmem/bb10browser44-live-control-<UI-PID>
/dev/shmem/bb10browser44-live-ack-<UI-PID>
```

앱은 Debug live-controller profile에서 document-start JavaScript scroll probe를
top frame에만 설치한다. 이것이 사람이 폰을 만질 수 없을 때 스크롤을 대신한
방법이다. 구체적으로 다음을 수행한다.

1. page load 완료 뒤 1.5초 기다린다.
2. `document.scrollingElement`을 찾고 현재 위치에서 최대 3 viewport 아래를
   목표로 잡는다. 남은 scroll range가 64px보다 작으면 `no-scroll-range`다.
3. 18 rAF step으로 내려가고 18 step으로 원위치한다.
4. 원위치 복귀 후 1.2초 기다린 뒤 결과를 보낸다.
5. rAF interval p50/p95/max, 34/50ms 초과 frame 수를 기록한다.
6. 전후 DOM node, resource, transfer KB, image/complete image, scroll height를
   비교한다.

이는 lazy hydration, 화면 밖 이미지, 긴 페이지의 tile 회귀를 잡는 데 유용하다.
그러나 DOM `scrollTo()`를 쓰고 touch event를 합성하지 않으므로 다음을 직접
검증하지 않는다.

- physical scroll 종료 뒤 `scroll-settle-ms=200/350` 경로
- Q20 trackpad impulse/decay
- touch axis lock과 tap slop
- compositor가 실제 display에 낸 FPS
- 사람이 보는 tile seam, blank strip, blur

또한 top document만 움직이므로 Telegram/Slack처럼 자체 내부 scroll container를
쓰는 웹앱의 message list를 반드시 움직인다고 볼 수 없다. 그런 사이트는 자동
probe 성공과 별도로 실제 trackpad/touch로 내부 pane을 확인했다.

### 7.3 결과 요약

```powershell
.\tools\windows\Summarize-WPE2444NoTouchAB.ps1 `
  -ResultRoot C:\bb10dev\BB10Browser44\device-results\b165-prepaint-abba
```

주요 결과는 다음과 같다.

- `profile-coverage.csv`: profile별 유효 run과 site 수
- `site-comparisons.csv`: site·metric별 control/candidate median과 변화율
- `overall-comparisons.csv`: 여러 site 변화의 median과 pilot verdict
- `rejected-evidence.csv`: navigation/scroll evidence가 불완전한 run
- `comparison-summary.json`: 전체 요약

현재 summarizer는 성공한 navigation과 완료된 scroll probe만 받아들인다. 단발
candidate 또는 site당 한두 번의 결과는 방향 탐색용이며 확정값이 아니다.

## 8. 물리 터치·트랙패드 시험

표준 runner는 `Run-WPE2444InteractionAB.ps1`이다. 이 runner는 ABBA 또는 BAAB
네 run을 만들고, 각 run에서 기본 5회의 독립 gesture를 요구한다.

일반 interaction phase 순서는 다음과 같다.

1. `loading-vertical`: 페이지 로딩 중 세로 touch drag
2. `loaded-vertical`: load 완료 뒤 세로 touch drag
3. `trackpad`: 위/아래 optical trackpad burst
4. `horizontal`: 명확한 가로 touch slide

한 번 길게 연속 조작하지 말고, console이 요구한 횟수만큼 gesture를 분리한다.
각 gesture 뒤 settle될 시간을 두고 Windows console에서 Enter를 누른다. runner가
`INPUT-DISPATCH-SUMMARY` 수를 확인해 부족한 횟수만 다시 요구한다.

호출에는 BAR/provenance와 설치될 entry/engine/settings의 SHA-256이 모두 필요하다.
다음은 형식 예시다.

```powershell
.\tools\windows\Run-WPE2444InteractionAB.ps1 `
  -BarRel <Debug-BAR> `
  -ProvenanceRel <Debug-BAR.provenance.json> `
  -ExpectedBarSha256 <BAR-SHA256> `
  -ExpectedInstalledEntrySha256 <ENTRY-SHA256> `
  -ExpectedInstalledEngineSha256 <ENGINE-SHA256> `
  -ExpectedInstalledSettingsSha256 <SETTINGS-SHA256> `
  -E1Experiment T1 `
  -Order ABBA `
  -GesturesPerPhase 5 `
  -ResultSet b165-trackpad-ab
```

현재 generic interaction runner의 legacy single-variable 목록은 prefault,
connection-limit, RAM cache, DNS/preconnect 등으로 제한돼 있다. `scroll-settle-ms`
같은 새 임의 키는 이 runner가 자동 A/B하지 않는다. B158에서 사용한 별도
Start/Finish capture는 `interaction-metrics=on`으로 앱을 띄우고 실제 trackpad
burst 뒤 PID별 RAM log를 회수하는 방식이었다. 그 script는 B158 settings hash에
고정된 역사적 도구이므로 재사용하지 말고, settle 200/350 재검증이 필요하면 같은
안전 계약으로 generic variant를 먼저 추가한다.

회수한 `interaction.log`는 Mac 또는 Windows의 Python에서 분석한다.

```bash
python3 tools/device/analyze-interaction-metrics.py \
  --kind trackpad \
  A1=/path/to/run-01-A/interaction.log \
  B1=/path/to/run-02-B/interaction.log \
  B2=/path/to/run-03-B/interaction.log \
  A2=/path/to/run-04-A/interaction.log
```

주요 값은 `input_to_dispatch`, `input_to_swap`, `dispatch_to_scroll`, max loop gap,
34/50/100ms 초과 gap, missing presentation이다. p50만 좋아지고 p95·missing이
나빠지면 입력 개선으로 승격하지 않는다.

## 9. 물리 키보드 시험

키보드는 JS synthetic event나 원격 문자열 주입으로 대체하지 않는다. Q20의 실제
key가 BPS → 앱 → WPE → WebProcess → DOM → scene/swap 경로를 통과해야 한다.

안정적인 입력란은 package 안의 `assets/pgo-general-core.html`을 쓴다.

```powershell
.\tools\windows\Run-WPE2444InteractionAB.ps1 `
  -BarRel <Debug-BAR> `
  -ProvenanceRel <Debug-BAR.provenance.json> `
  -ExpectedBarSha256 <BAR-SHA256> `
  -ExpectedInstalledEntrySha256 <ENTRY-SHA256> `
  -ExpectedInstalledEngineSha256 <ENGINE-SHA256> `
  -ExpectedInstalledSettingsSha256 <SETTINGS-SHA256> `
  -E1Experiment T1 `
  -Order ABBA `
  -KeyboardTypingPhase `
  -PackagedKeyboardFixture `
  -ProductionE3Profile `
  -KeyboardSamplesPerPhase 10 `
  -ResultSet b165-keyboard-t1-ab
```

사용자 동작 규칙은 다음과 같다.

1. console이 요청할 때 phone의 같은 physical input field에 focus한다.
2. 요청된 개수만큼 서로 다른 소문자 ASCII letter 또는 digit를 입력한다.
3. modifier, key repeat, 붙여넣기, IME/JS bridge를 쓰지 않는다.
4. 정해진 개수보다 더 입력하지 않는다.
5. runner가 `7/10`처럼 부족한 arrival을 보고하면 빠진 3개만 추가한다.
6. 입력이 끝나면 실제 문자열, caret, 마지막 글자가 화면에 보이는지 눈으로
   확인한 뒤 console에서 Enter를 누른다.

runner는 arrival/dispatch/presentation 수, input→dispatch, dispatch→handled,
handled→scene, scene→swap, input→swap p50/p95와 visible upload 비율을 기록한다.
정량 window가 완전해도 typed text와 caret correctness는 사람 확인이 남으므로
`overall_comparison_valid=false`가 정상이다.

## 10. Slack·웹앱 생존과 메모리 시험

### 10.1 자동으로 할 수 있는 부분

공개 Slack URL 또는 안전하게 준비한 workspace URL로 site test를 실행하고 메모리
timeline을 켠다. URL에 token, magic link, workspace secret를 문서나 파일명에
넣지 않는다.

```powershell
.\tools\windows\Run-WPE2444SiteTest.ps1 `
  -Name b165-slack-survival-r01 `
  -StartUrl https://app.slack.com/ `
  -ExpectedHost app.slack.com `
  -CollectMemoryTimeline `
  -MemoryPollSeconds 5 `
  -WaitSeconds 180
```

확인할 것은 다음이다.

- UI/Web/Network가 끝까지 살아 있는가
- `MEMORY_CORE_EXITED` 또는 OS kill에 가까운 system log가 있는가
- system free memory가 계속 하강하는가, plateau를 만드는가
- WebProcess data-size가 반복 reload마다 누적되는가
- navigation generation과 final host가 기대값인가

공개 landing page 생존은 로그인한 전체 workspace 생존을 증명하지 않는다.
실제 workspace 진입, channel list, message composer, scroll은 사용자가 수동으로
확인해야 한다. engine stopped가 재현되면 그 직후 read-only monitor와 system log를
보존한다.

### 10.2 read-only monitor

앱을 건드리지 않고 현재 상태만 한 번 읽을 때:

```powershell
.\tools\windows\Monitor-WPE2444Unattended.ps1 -SingleSample
```

장시간 관찰할 때 `-DurationHours`, `-PollSeconds`를 지정한다. monitor는 UI/Web/
Network, brightness, free memory, shared/apps free storage와 crash marker를 기록할
뿐 앱 종료·재실행·설정 변경을 하지 않는다. 화면이 이미 꺼졌다면 켜 주지는 못한다.

## 11. Reddit·긴 페이지 tile/이미지 시험

자동 probe는 긴 페이지의 lazy load가 실제로 진행되는지 먼저 확인한다.

- `scroll_dom_node_delta > 0`
- `scroll_image_delta`와 `scroll_complete_image_delta`
- `lazy_resource_delta`, `lazy_transfer_kb`
- `scroll_height_delta`
- `scroll_returned_to_start=true`
- scroll p95/max와 50ms 초과 frame 수

그 다음 실기기에서 다음 순서로 본다.

1. 같은 Reddit listing을 열고 첫 화면이 안정될 때까지 기다린다.
2. 한 viewport 안팎의 trackpad scroll burst를 5회 분리해 아래로 이동한다.
3. 각 burst 뒤 0.2~1초 멈춰 blank tile이 채워지는 시간을 본다.
4. 같은 거리를 위로 돌아가 이미 본 이미지가 다시 비거나 깨지는지 확인한다.
5. touch drag로 같은 구간을 반복해 trackpad와 차이가 있는지 본다.
6. 흰 구멍, checkerboard, tile seam, 잘못된 이미지 위치, 늦은 decode, blur를
   각각 구분해 기록한다.

현재 repository의 canonical runner는 화면 screenshot을 자동 판정하지 않는다.
과거 screen-capture 실험 파일이 있다고 해서 tile 화질이 자동 검증된 것으로
처리하지 않는다. 정량 scroll 결과와 물리 시각 판정을 함께 통과해야 한다.

무한 feed는 “시간이 지나면 페이지 전체를 모두 미리 로드”할 수 있는 유한 문서가
아니다. 목표는 현재 viewport 주변의 충분한 prepaint와 이미 방문한 tile의 안정적
재사용이며, DOM/이미지 증가가 무제한 메모리 증가로 바뀌지 않게 함께 본다.

## 12. 네트워크·압축·미디어 시험

### 12.1 Brotli

```powershell
.\tools\windows\Run-WPE2444BrotliTest.ps1 `
  -HostAddress 169.254.0.2 `
  -DeviceHost 169.254.0.1
```

Windows가 임시 HTTP endpoint를 열고 `Content-Encoding: br` payload를 Q20이
decode해 DOM marker를 만드는지 검증한다. 이것은 Brotli 호환 시험이지 일반
인터넷 다운로드 속도 시험은 아니다.

### 12.2 YouTube

live benchmark의 YouTube 성공은 navigation/load와 자동 scroll 생존만 뜻한다.
결과에는 `video_playback=not-measured`가 명시된다. 다음은 별도 수동 gate다.

- 영상이 실제 재생되는가
- audio가 나오는가
- seek/pause/resume이 되는가
- 5분 이상 재생 중 WebProcess가 생존하는가
- frame drop, A/V sync, CPU·메모리 증가가 어느 정도인가

compile-time `ENABLE_VIDEO`, `ENABLE_WEB_AUDIO`, codec/MediaSource 지원은 앱 설정
knob만으로 켤 수 없다. 이 문서는 기능이 없는 build를 load 성공만으로 “YouTube
완료”라고 판정하지 않는다.

## 13. PGO 시험의 위치

`Collect-WPE2444PgoTraining.ps1`은 B142 E2 profile-generate 계보에 고정된 역사적
collector다. 일반 앱 A/B나 현재 B165/B166 smoke에 실행하지 않는다.

PGO를 다시 할 때만 다음 순서를 쓴다.

```text
최종 engine source 고정
→ E2 profile-generate BAR 감사·설치
→ 일반 사이트 load + 자동/물리 scroll + typing + 웹앱 dwell 훈련
→ profile 파일 완전성·role·hash 검증과 merge
→ E3 profile-use 엔진/BAR
→ 같은 조건의 E1/E3 ABBA
```

훈련 site는 특정 사이트만 빠르게 만드는 patch가 아니라 일반 parser/JS/style/
render hot path를 대표하도록 구성한다. 다만 실제로 훈련하지 않은 경로에는 효과가
작을 수 있으므로 Naver만이 아니라 Daum, Reddit, YouTube, Telegram과 local core
fixture를 섞는다.

## 14. 결과 해석과 승격 기준

### 14.1 무효 표본

다음 중 하나면 성능 통계에서 제외하고 이유를 남긴다.

- 잘못된 BAR/engine/settings hash
- `CurrentBrightness=0`
- 다른 BB10Browser44 package가 동시에 실행됨
- expected host 또는 navigation generation 불일치
- commit/load/scroll evidence 불완전
- UI/Web/Network 중 하나가 종료됨
- child log isolation이 `clean`이 아님
- startup retry가 발생한 run을 정상 first-attempt와 섞음
- physical gesture/key count 부족
- settings 복원 실패
- 사용자 조작이 A와 B에서 다름

### 14.2 승격 기준

- ABBA 네 block을 기본 pilot로 사용한다: 조건별 8회.
- raw vector, 유효/거부 수, median, MAD와 paired 방향을 보존한다.
- 핵심 승격은 반복 가능한 `2초 이상` 또는 `10~15% 이상` 개선을 우선한다.
- Naver 우선 후보라도 Daum·Reddit·Telegram에 치명적인 회귀가 없어야 한다.
- load가 좋아도 input p95, missing presentation, memory, tile integrity가 나빠지면
  승격하지 않는다.
- 1초 내외 후보가 충분히 반복해도 방향이 일정하지 않으면 추가 build를 하지 않는다.
- Debug 수치는 후보 선별용이다. 최종 Release에서는 기능, UI, navigation,
  keyboard/trackpad 체감과 장시간 생존을 다시 확인한다.

현재 Release에는 Debug live controller와 진단 timing이 강제로 꺼진다. 따라서
Debug controller 숫자를 Release의 절대값이라고 부르지 않는다. 현행 안전 runner로
Release 정량 비교가 없는 경우 Release는 최종 기능·생존 smoke로 명확히 표기한다.

## 15. 한 후보의 권장 전체 순서

1. BAR provenance와 과거 BuildId 재감사를 통과시킨다.
2. Debug 설치 후 UI/URL/AD/reload 기본 smoke를 한다.
3. Naver·Daum·Reddit 단일 site test로 crash와 host를 확인한다.
4. 한 변수 ABBA로 load/cover/WebProcess CPU 방향을 본다.
5. 다사이트 no-touch ABBA와 자동 3-viewport scroll을 수행한다.
6. 필요할 때만 phase telemetry와 memory timeline으로 병목을 분류한다.
7. touch·trackpad·keyboard 후보는 반드시 물리 interaction phase를 수행한다.
8. Slack/Telegram/YouTube/Reddit의 실제 UI와 장시간 생존을 수동 확인한다.
9. 승자 settings를 복원 가능한 production profile로 고정한다.
10. 동일 source/settings의 Debug와 Release를 모두 감사·설치·최종 smoke한다.

## 16. 결과 문서에 반드시 남길 값

- 날짜와 campaign 이름
- 앱 commit, engine commit/hash, BAR hash, BuildId/flavor
- 시작/복원 settings SHA-256
- site URL은 origin/host까지만, 민감 path/query/token은 redaction
- A/B 순서, block 수, site별 run 수
- cache/storage 정책과 Wi-Fi 조건
- 시작 brightness, 화면 켜짐 여부와 사용자 조작 여부
- raw 결과 디렉터리와 summary 파일
- 유효/거부 수와 거부 이유
- load/FCP/cover/CPU/memory/scroll/input p50·p95의 정의
- 자동으로 증명된 항목과 사람이 확인한 항목의 구분
- 승격/유지/rollback 결정과 이유

이 문서 자체와 시험 결과 문서는 사용자의 요청에 따라 commit하지 않아도 된다.
다만 source나 runner를 실제로 바꾼 경우에는 해당 코드와 provenance 변경을 별도
commit으로 남기고, 문서가 가리키는 commit/hash를 다시 갱신한다.
