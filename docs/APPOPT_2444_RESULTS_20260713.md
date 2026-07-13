# WPE 2.44.4 앱-only 및 외부 라이브러리 A/B 결과

측정일: 2026-07-13  
기기: `BLACKBERRY-2DEB` / Q20 / BB10 10.3.3  
페이지: `https://m.naver.com/`  
Windows 빌드 노드: `WOOSIK@192.168.0.9`

## 범위와 격리

- `BB10Browser44`와 `BB10Browser_2444`만 변경했다.
- 2.40.5 및 2.42.5 프로젝트, 이미지, 컨테이너, 볼륨은 변경하지 않았다.
- Docker는 named volume과 `docker cp`만 사용했다. bind mount는 사용하지 않았다.
- 외부 라이브러리는 기존 `bb10browser-2444-deps-r1`을 read-only로 복제한
  `bb10browser-2444-deps-appopt-r1`에서만 재빌드했다.
- WebKit 및 JSC 본체는 외부 라이브러리 A/B에서 재빌드하지 않았다.

## 프로필

### b10 앱-only

- DNS prefetch 활성화
- Page Cache 활성화
- cache model은 `document-viewer` 유지
- 6,768-rule content filter와 별도 compiled-store ID 적용
- event-loop delay 성능 probe 추가
- BAR runtime staging의 WebKit DSO만 strip
- WebGL, Video/MediaSource, WebAudio, Media Stream 등 heavy feature는 비활성 유지

BAR:

```text
C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-Rooted.bar
SHA256 7D2559F26C8536AC1816C60FE4B6CBB4756EC24D2AADE07710DC536E20E684F1
```

### b11 외부 라이브러리

b10 설정과 앱 코드를 그대로 두고 아래 라이브러리만 교체했다.

- Pixman 0.42.2: QNX CPU 감지에서 ARMv7/NEON 활성화
- libjpeg-turbo 2.1.5.1: ARM SIMD/NEON 활성화
- GLib 2.74.7: QNX `posix_spawn()` 경로 활성화

ABI 및 코드 검증:

```text
Pixman SONAME  libpixman-1.so.42
JPEG SONAME    libjpeg.so.8
GLib SONAME    libglib-2.0.so.0
GLib           HAVE_POSIX_SPAWN=1, UND/JUMP_SLOT posix_spawn 확인
Pixman/JPEG    ARM NEON attribute와 실제 NEON/SIMD code 확인
```

BAR:

```text
C:\bb10dev\BB10Browser44\BB10Browser44-WPE2444-AppOptLibs-Rooted.bar
SHA256 84408D7CD1578DF63E5000DB879E64CFAE4376371ADA2F75B62DFE131B4592F4
```

BAR audit는 ELF 60개, NEEDED edge 294개, missing 0개로 통과했다.

## 측정 결과

단위는 ms다. b9은 기존 단일 기준 측정이며, b10과 b11 평균은 각각 유효 3회다.

| 프로필 | FCP 실행값 | FCP 평균 | load 실행값 | load 평균 | prefault 평균 |
|---|---:|---:|---:|---:|---:|
| b9 기존 기준 | 4318 | 4318 | 13900 | 13900 | 1507 |
| b10 앱-only | 4140, 4111, 4080 | 4110 | 11598, 11593, 11518 | 11570 | 922 |
| b11 외부 라이브러리 | 4231, 4249, 4363 | 4281 | 11541, 11789, 11837 | 11722 | 910 |

b10은 b9 단일 기준보다 FCP 약 4.8%, load 약 16.8%, prefault 약 38.8% 단축됐다.

b11은 b10보다 FCP 약 4.2%, load 약 1.3% 느렸다. prefault는 약 1.3%, 12ms
단축됐으나 오차 수준이다. 따라서 b11에서 초기 페이지 로딩 속도 향상은 입증되지
않았다.

b11 설치 직후 첫 실행은 FCP 19,553ms, load 43,475ms였다. 개별 네트워크
리소스가 평소보다 3~7초씩 걸렸고 이후 3회에는 재현되지 않았으므로 cold/network
이상값으로 제외했다. 이 실행도 크래시는 없었고 최종 `load-finished`까지 통과했다.

## 판정

- 설정 및 앱-only 묶음은 현재 측정에서 명확한 개선으로 유지한다.
- 외부 라이브러리 묶음은 빌드, ABI, 실기기 실행과 안정성 검증을 통과했다.
- 외부 묶음은 초기 로딩 속도 이득이 입증된 상태는 아니다.
- Pixman NEON과 JPEG SIMD는 스크롤, 래스터, 이미지 디코딩에서 이득이 날 수
  있고 GLib `posix_spawn()`은 child-process 생성 안정성에 의미가 있으므로 b11을
  설치 상태로 유지해 실제 사용감과 장시간 안정성을 추가 평가한다.
- 최종 테스트 후 앱은 종료했다. 설치 버전은 `1.0.0.5`다.

## 재현 명령

외부 라이브러리 빌드 및 검증:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass `
  -File C:\bb10dev\BB10Browser_2444\tools\windows\Run-AppOptDepsRebuild.ps1 `
  -Jobs 4

powershell -NoProfile -ExecutionPolicy Bypass `
  -File C:\bb10dev\BB10Browser_2444\tools\windows\Run-AppOptDepsRebuild.ps1 `
  -VerifyOnly
```

b11 BAR 패키징:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass `
  -File C:\bb10dev\BB10Browser44\tools\windows\Build-WPE2444Bar.ps1 `
  -DepsVolume bb10browser-2444-deps-appopt-r1 `
  -RuntimeVolume bb10browser44-runtime-appopt-libs-r1 `
  -OutputBar BB10Browser44-WPE2444-AppOptLibs-Rooted.bar
```

관련 커밋:

```text
BB10Browser44      9954d86  Apply proven app-only loading optimizations
BB10Browser44      28fc19a  Package isolated optimized dependency profile
BB10Browser_2444   c56a2cd  Add isolated app optimization dependency rebuild
BB10Browser_2444   51b94fb  Use explicit verifier after optimized dependency rebuild
```
