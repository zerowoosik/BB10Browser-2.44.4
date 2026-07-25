# 원격 안드로이드(scrcpy 방식) 타당성 조사 — BerryCore FFmpeg 확인

작성일: 2026-07-16
동기: 이 기기 안에서의 웹 성능은 25배 CPU 격차로 상한이 있음(별도 문서). 무거운 웹앱/
안드로이드 앱을 쓰려면 "서버에서 안드로이드를 돌리고 화면만 원격으로 받는" 방식이 필요.
scrcpy 프로토콜(H.264 스트림 + 경량 입력 메시지)이 후보였고, 그 핵심 관문인 H.264
디코드가 이 기기에서 가능한지를 BerryCore의 FFmpeg로 확인하려 함.

이 문서는 **조사 기록**이다. 아무것도 빌드/설치하지 않았고, 기기에 남긴 임시 파일은 정리했다.

---

## 1. 결론 요약

- **방향은 유효.** BerryCore가 이 기기용 **NEON 활성 FFmpeg(H.264 디코더 포함)**를 이미
  갖고 있고, 공유 라이브러리 `libavcodec.so.58`이 기기에 실제로 설치돼 있다. FFmpeg를
  처음부터 크로스컴파일할 필요가 없어졌다 — scrcpy 재구현에서 제일 무거운 조각이
  "빌드"에서 "링크"로 내려간다.
- **그러나 오늘 성능 측정은 못 했다.** root ssh 셸에서는 `/accounts`와 `/apps/*/native`가
  모두 **noexec**라 ffmpeg 실행 자체가 차단된다("Operation not permitted"). 실제 디코드
  fps는 libavcodec을 링크한 소형 벤치 앱을 BAR로 패키징·설치해야만 나온다.
- **앞선 계획 정정**: "ssh로 ffmpeg 한 번 돌려 하루 만에 판정"은 틀렸다. 벤치마크
  자체가 BAR 1개를 요구한다. 규모는 여전히 하루지만 "명령 한 줄"은 아니다.

---

## 2. 확인된 사실 (실측)

### 2.1 BerryCore FFmpeg의 정체

- 패키지 `dev/BerryCore/berrycore/packages/ffmpeg-6.1.2.zip` 내용물은 CLI 2개뿐:
  `bin/ffmpeg`(15.7MB, 정적), `bin/ffprobe`(15.6MB). ELF 32-bit ARM, QNX 인터프리터
  `/usr/lib/ldqnx.so.2`.
- **그러나 기기에 실제 설치된 형태는 다르다**: `/accounts/1000/shared/misc/berrycore/`에
  `bin/ffmpeg`(**188KB**, 공유 라이브러리 링크 방식) + `lib/libavcodec.so.58.54.100`,
  `libavutil.so.56.31.100`, `libswscale` 등이 별도로 존재. **우리에게 유용한 건 이
  공유 라이브러리 쪽.**

### 2.2 빌드 설정 (zip 바이너리 strings에서 추출)

```
--arch=arm --enable-cross-compile --cross-prefix=arm-blackberry-qnx8eabi-
--target-os=qnx --disable-shared --enable-static
--extra-cflags='-mcpu=cortex-a9 -mfpu=neon-vfpv3 -mfloat-abi=softfp
                -D__QNXNTO__ -D__QNX__ -O2 -fstack-protector'
--enable-swscale --enable-swresample --enable-pthreads
(코덱 라이브러리는 대부분 --disable: x264/x265/vpx/opus/mp3lame 등 인코더·외부코덱 제외)
```

의미:
- **NEON 켜짐**(`-mfpu=neon-vfpv3`) — 소프트웨어 H.264 디코드의 필수 가속.
- **우리 툴체인 계열과 동일 크로스 접두사**(`arm-blackberry-qnx8eabi-`) — ABI 호환 기대 근거.
- cortex-a9 튜닝(Krait보다 보수적이나 ARMv7 호환, 안전).
- H.264 **디코더**는 바이너리에 포함 확인(`h264`/`H264` 심볼). 외부 x264는 인코더라 무관.

### 2.3 실행 차단 (핵심 제약)

| 시도 경로 | 결과 |
|---|---|
| `/base/bin/`에 복사 | **읽기전용 파일시스템**(rcfs). 쓰기 불가 |
| `/accounts/1000/shared/misc/berrycore/bin/ffmpeg` 직접 실행 | `Operation not permitted` (noexec) |
| `/apps/*/native/`에 복사 후 실행 | `Operation not permitted` (noexec) |
| device 순정 ksh에서 `. env.sh` (source) | `Operation not permitted` |

- BerryCore 바이너리(`file`, `head`, `ldd` 등)도 우리 root ssh 셸에서 "cannot execute".
  → BerryCore는 **자체 앱 샌드박스의 보안 컨텍스트**에서 실행된다. 우리가 붙은 root ssh
  셸에는 그 컨텍스트가 없어 exec 권한 검사에 막힌다.
- 이는 TGXBB10에서 "device sh로 앱을 직접 못 띄우고 launcher control(`/pps/services/
  launcher/control`)로만 띄웠던" 것과 같은 벽이다.

### 2.4 BerryCore 실행 환경 (참고: `env.sh`)

```
NATIVE_TOOLS=/accounts/1000/shared/misc/berrycore
QNX_TARGET=$NATIVE_TOOLS/target_10_3_1_995/qnx6
LD_LIBRARY_PATH=$QNX_TARGET/armle-v7/usr/lib:$NATIVE_TOOLS/lib
PATH=$NATIVE_TOOLS/bin:$NATIVE_TOOLS/sbin:$PATH
```

라이브러리·헤더 경로는 이걸로 파악됨. 링크 시 재료 위치의 근거가 된다.

---

## 3. 이 조사가 바꾼 것

### 3.1 리스크 재평가

| 항목 | 조사 전 | 조사 후 |
|---|---|---|
| FFmpeg를 이 기기용으로 빌드 가능한가 | 불확실(하루 스파이크) | **해소** — NEON+H.264 빌드가 이미 존재 |
| 디코드가 실시간(720²@25-30) 나오는가 | 불확실 | **여전히 불확실** — 실측이 noexec에 막힘 |
| 벤치마크 방법 | ssh로 ffmpeg 실행 | **BAR 필요**(libavcodec 링크 벤치 앱) |

### 3.2 scrcpy 뷰어 부품표 갱신

| 부품 | 이전 계획 | 갱신 |
|---|---|---|
| H.264 디코드 | FFmpeg **포팅**(빌드) | **BerryCore `libavcodec.so.58` + 헤더 링크** ← 크게 경감 |
| 프로토콜(핸드셰이크/프레임헤더/터치) | 신규 C 수백 줄 | 동일 |
| 화면 표시(YUV→화면) | Screen YV12 or GLES 셰이더 | 동일(미검증) |
| 입력 캡처(터치/키보드/트랙패드) | BB10Browser44 재활용 | 동일 |
| 앱 껍데기·BAR | 기존 파이프라인 | 동일 |
| PC측(redroid+adb+scrcpy-server) | 기성품 | 동일 |

**순 이득**: 제일 무거운 조각이 링크로 내려감. 단 libavcodec.so.58을 우리 앱에서
직접 링크할 때 ABI/의존성 폐쇄가 맞는지는 별도 확인 필요(BerryCore libavutil/swscale
동반 필요, 우리 앱의 다른 .so와 심볼 충돌 여부).

---

## 4. 다음에 (만약 진행한다면 — 지금은 안 함)

1. **디코드 벤치 BAR (하루 규모, 관문)**
   - 최소 C 앱: BerryCore `libavcodec.so.58`/`libavutil`/`libswscale` + 헤더 링크.
   - 고정 H.264 elementary stream(예: 720×720 baseline 몇 초)을 앱 assets에 포함.
   - `avcodec_send_packet`→`receive_frame` 루프를 최대 속도로 돌려 **초당 디코드 프레임
     수** 측정. 화면 표시 없이 순수 디코드부터.
   - 판정선: 실사용 목표 25-30fps 대비. 미달 시 해상도/프로파일/fps를 서버측에서 낮추는
     여지 확인(scrcpy-server 옵션).
   - 주의: BAR로 패키징해야 exec 컨텍스트를 얻는다(§2.3). ssh 직접 실행 불가.

2. **YUV 표시 경로 스파이크**
   - 디코드 출력(YUV420)을 Screen YV12 pixmap으로 직접 or GLES 셰이더 변환.
   - BB10 비디오 재생이 YV12를 쓰던 전례 → Screen 직접 경로 우선 시도.

3. **1·2 통과 시** 프로토콜(TCP 소켓, adb forward 경유) + 입력 전달 + "오래된 프레임
   버리고 최신만 표시" 지연 방지 정책.

## 5. 유의점 / 열린 질문

- **ABI 호환 미검증**: BerryCore가 `arm-blackberry-qnx8eabi-`로 빌드됐다는 건 우리
  2.44.4 스택(같은 접두사)과 접두사가 같다는 것이지, libc/libstdc++ 버전 폐쇄까지
  동일하다는 증명은 아니다. 링크·실행 단계에서 실측 필요.
- **noexec 우회는 BAR가 유일**해 보인다. BerryCore가 어떻게 자기 바이너리를 exec하는지
  (자체 런처의 보안 컨텍스트)는 우리가 복제할 대상이 아님 — 우리는 우리 BAR 안에서
  libavcodec을 링크해 쓰면 된다.
- 이 방식은 본질적으로 **집/사무실 LAN 솔루션**(별도 문서의 지연·대역폭 논의 참조).
- 대안: BerryCore lib에 의존하지 않고 우리 툴체인으로 libavcodec을 직접 빌드하는 길도
  있으나(FFmpeg는 GCC 9.3 친화 순수 C), BerryCore 것을 재사용하는 게 초기 비용이 낮다.

## 6. 정리 완료 사항

- 기기 `/apps/.../native`에 복사했던 `ffmpeg-bc`, `libavcodec.so.58` 임시 파일 삭제 확인.
- 기기 설정/설치 상태 무변경. 브라우저는 별도 문서 상태(B62, layer-only off) 그대로.
