# BlackBerry Q20에서 WPE 2.44.4 YouTube 60fps 재생 가능성

최종 갱신: 2026-07-24

대상: `BB10Browser44` / BlackBerry Q20 / MSM8960 / QNX 8.0.0

범위: 기술 타당성 검증. 사용자 요청에 따라 PGO는 제외

## 1. 최종 결론

현재 브라우저에서는 YouTube 영상을 프레임 수와 관계없이 재생할 수 없다.
현재 WPE 엔진은 `ENABLE_VIDEO=OFF`로 빌드됐고 GStreamer 미디어 런타임도
없다. YouTube 전용 호환 레이어 역시 모바일 홈·검색 목록을 표시하기
위한 생성자 표면만 제공하고 모든 코덱을 지원하지 않는다고 보고한다.

그러나 이것이 Q20 하드웨어의 성능 부족을 의미하지는 않는다. 실기기에는
Qualcomm OpenMAX H.264 하드웨어 디코더, QNX `mm-renderer`, Screen 출력
플러그인, MP4/HLS reader, HTTP streamer가 있고, BB10 NDK에도 공개
`mm/renderer.h` API와 `libmmrndclient`가 들어 있다. 따라서 하드웨어
가속을 이용한 네이티브 영상 재생 실험은 충분히 시도할 가치가 있다.

현재 증거로 내릴 수 있는 정직한 판정은 다음과 같다.

- H.264/AAC 직접 MP4 또는 HLS 480p30·720p30: 성공 가능성이 높다.
- H.264/AAC 직접 영상 720p60: 가능성은 있지만 실제 디코더 펌웨어와
  화면 출력 경로에서 아직 입증되지 않았다.
- YouTube 사이트 전체를 안정적인 60fps로 재생: 미디어 파이프라인과
  스트리밍 통합 작업 후에만 가능성을 판단할 수 있다. 설정값이나
  앱-only 수정으로 해결되는 항목은 아니다.
- CPU 소프트웨어 디코딩 720p60과 1080p60은 현실적인 제품 목표가 아니다.

가장 먼저 할 일은 작은 네이티브 `mm-renderer` 720p60 검증 프로그램이다.
WPE, JavaScript, DASH, YouTube 호환성 문제를 섞기 전에 실제 하드웨어가
60fps를 지속할 수 있는지부터 분리해서 확인해야 한다.

## 2. 현재 빌드가 실제로 지원하는 범위

현재 엔진 기능 프로필은 다음과 같다.

```text
ENABLE_VIDEO=OFF
ENABLE_WEB_AUDIO=OFF
ENABLE_SERVICE_WORKER=OFF
ENABLE_WEBASSEMBLY=OFF
ENABLE_WEBGL=OFF
ENABLE_GPU_PROCESS=OFF
```

`assets/browser-integration.js`의 YouTube list-only 레이어는 사이트가
홈·검색 목록을 만들 때 참조하는 `Audio`, `HTMLVideoElement`,
`HTMLMediaElement` 형태만 보충한다.

- `canPlayType()`은 빈 문자열을 반환한다.
- `play()`는 실제 재생을 시작하지 않는다.
- Media Source Extensions 파이프라인이 없다.
- BAR에 디코더나 오디오·비디오 sink가 포함되지 않는다.

UA, RAM 상한, 캐시, texture budget, frame pacing 또는 JavaScript 설정을
바꾸는 것만으로 이 상태가 영상 재생으로 바뀌지는 않는다.

## 3. MSM8960과 QNX 미디어 경로의 근거

### 3.1 Qualcomm 공식 사양

Qualcomm은 MSM8960을 Snapdragon S4 Plus로 분류하며 최대 1080p HD
영상을 지원한다고 명시한다. S4 개요 문서에서 더 구체적으로 보장하는
재생·스트리밍 등급은 1080p 30fps이다.

이는 720p60을 공식 보장하는 문구는 아니다. 다만 다음 처리량 비교 때문에
720p60은 충분히 검증할 가치가 있다.

```text
1920 x 1080 x 30 = 62.21 million pixels/s
1280 x  720 x 60 = 55.30 million pixels/s

1080p30: 120 x 68 x 30 = 244,800 16x16 macroblocks/s
 720p60:  80 x 45 x 60 = 216,000 16x16 macroblocks/s
```

720p60의 원시 픽셀·H.264 매크로블록 처리량은 1080p30보다 낮다. 이것은
가능성을 뒷받침하지만 성공을 보장하지는 않는다. Qualcomm 펌웨어가
30fps 상한을 둘 수 있고 H.264 profile/level, reference frame 수,
bitrate, 메모리 대역폭, 색상 변환, Screen 합성, 발열 제한도 영향을 준다.

### 3.2 Q20 실기기에서 확인한 구성요소

연결된 Q20을 읽기 전용으로 조사한 결과 다음 파일이 실제로 존재한다.

```text
/base/bin/mm-renderer
/base/lib/libmmrndclient.so.1
/base/usr/lib/libmmrndcore.so.1
/base/lib/libomxctx.so
/base/lib/libvideoUtils_asic_8960.so
/base/lib/dll/mmedia/e7_video_decoder.so
/base/lib/dll/mmedia/e7_audio_decoder.so
/base/lib/dll/mmedia/aac_parser.so
/base/lib/dll/mmedia/mp4_reader.so
/base/lib/dll/mmedia/hls_reader.so
/base/lib/dll/mmedia/http_streamer.so
/base/lib/dll/mmedia/screen_writer.so
```

BB10 NDK에도 다음 개발 파일이 있다.

```text
qnx6/usr/include/mm/renderer.h
qnx6/armle-v7/lib/libmmrndclient.so
```

`e7_video_decoder.so` 문자열 검사에서는 다음이 확인됐다.

- `OMX.qcom.video.decoder.avc`
- AVC/H.264 입력 초기화
- frame width, height, rate 처리
- QNX Screen/native image 연동
- 하드웨어 자원 중재 메시지

따라서 BB10 기본 미디어 스택이 CPU 디코딩만 사용하는 것이 아니라
MSM8960의 Qualcomm H.264 하드웨어 디코더를 사용하는 강한 근거가 있다.

## 4. MP4 한 개 재생보다 YouTube가 훨씬 어려운 이유

YouTube HTML5 재생은 일반적으로 MPEG-DASH, Media Source Extensions,
적응형 화질 변경, buffering, seeking, 분리된 음성·영상 stream을 사용한다.
WPE의 정식 미디어 구조는 GStreamer에 의존하며 MSE도 media segment를
GStreamer 전용 backend에 전달한다.

QNX 하드웨어 디코더는 디코딩 문제를 해결하지만 다음 기능을 자동으로
제공하지 않는다.

- `HTMLMediaElement` 동작과 이벤트
- MSE 및 fMP4/WebM segment append
- YouTube 적응형 stream 선택
- 음성·영상 동기화와 seeking
- 재생 위치, fullscreen, visibility, suspend/resume, teardown
- WebCore에서 QNX Screen video window로 이어지는 안정적인 bridge
- H.264/AAC만 선택하고 VP9/AV1은 거절하는 정확한 codec negotiation

YouTube IFrame API도 디코더가 아니다. HTML5 player와 미디어 재생이
가능한 브라우저가 전제이므로 현재의 `ENABLE_VIDEO=OFF`를 우회하지 못한다.

## 5. 가능한 구현 경로

### 경로 A — QNX 네이티브 플레이어 bridge

가장 먼저 권장하는 경로다. YouTube 목록·검색 UI는 WPE에서 유지하고
재생이 요청될 때 네이티브 Screen window와 `mm-renderer`를 사용한다.

장점:

- 실제 720p30/60 하드웨어 능력을 가장 빨리 확인할 수 있다.
- 기기에 포함된 H.264/AAC/MP4/HLS stack을 사용한다.
- zero-copy 또는 적은 복사 횟수의 Screen 합성이 가능하다.
- 이미 바쁜 WebProcess CPU core에서 영상 디코딩을 분리한다.

한계:

- 첫 단계는 허가된 직접 MP4/HLS URL을 대상으로 하며 모든 YouTube
  watch page를 자동 지원하지 않는다.
- 비공개·회전하는 YouTube stream URL을 추출하는 방식은 쉽게 깨지고
  제품 구조로 적합하지 않다.
- DASH 음성·영상 결합, control, seek, lifecycle과 page-player handoff는
  별도 앱 통합 작업이 필요하다.

따라서 이 경로는 먼저 하드웨어 성능을 검증하고, 필요하면 일반 직접
미디어 플레이어 기능을 만드는 데 적합하다.

### 경로 B — WPE + GStreamer + MSE

QNX용 GStreamer runtime을 포팅하고 WPE를 video와 Media Source
Extensions가 켜진 상태로 다시 빌드한 뒤, GStreamer 출력을
Qualcomm/QNX 하드웨어 경로에 연결한다.

최소 예상 범위:

- GStreamer core/base/good와 필요한 bad plugin
- registry/scanner 또는 static registry 전략
- H.264/AAC parser와 fMP4/DASH 지원
- 하드웨어 decoder wrapper 또는 QNX `mm-renderer` 연동
- QNX Screen sink/overlay
- WebKit `ENABLE_VIDEO=ON`, `ENABLE_MEDIA_SOURCE=ON`
- event, seeking, buffering, A/V sync, fullscreen, suspend/resume, teardown
- 초기에는 검증된 H.264/AAC만 광고하는 보수적 codec 정책

이 경로가 YouTube 전체 호환성을 위한 표준적인 방향이지만 dependency와
WPE/WebCore를 모두 다시 빌드해야 한다. 기존 브라우저 포팅보다 통합 비용과
안정성 위험이 훨씬 크다.

## 6. 60fps 성공 판정 조건

화면이 60Hz이거나 브라우저 compositor가 60fps를 보고하는 것만으로는
영상 60fps 성공이 아니다. 다음 조건을 모두 검사해야 한다.

1. 실제 59.94/60fps로 인코딩된 입력 파일
2. 하드웨어 디코더 사용 확인
3. 30fps frame 중복이 아닌 초당 59.94/60개의 실제 frame 표시
4. warm-up 후 제한된 dropped/late frame
5. 정상적인 A/V sync와 재생 시간
6. 수 분 동안 안정적인 CPU, GPU, RAM, 온도와 clock
7. 터치, 브라우저 UI와 WebProcess를 굶기지 않는 상태
8. suspend/resume, seek, 페이지 이탈, decoder teardown 정상 동작

출력은 별도 Screen video plane/window가 가장 적합하다. frame을 CPU
메모리로 꺼낸 뒤 일반 OpenGL texture로 매번 올리는 방식은 복사와 texture
대역폭을 늘리므로 이 SoC에서 피해야 한다.

## 7. 단계별 검증 계획

| 단계 | 작업 | 예상 비용 | 통과 조건 |
|---|---|---:|---|
| P0 | 실기기 decoder, `mm-renderer`, Screen, NDK inventory | 완료 | 하드웨어 stack 존재 |
| P1 | 480p30·720p30·720p60 H.264/AAC MP4용 최소 네이티브 플레이어 | 1~2일 | 실제 frame, drop, CPU, 발열 측정 |
| P2 | 네이티브 Screen 출력으로 HTTP range와 HLS 재생 | 2~4일 | buffering, seek, A/V sync 안정 |
| P3 | 일반 직접 미디어 재생을 BB10Browser44에 통합 | 3~7일 | page-player 전환과 lifecycle 정상 |
| P4 | QNX GStreamer + WebKit MSE prototype | 2~6주 이상 | 하드웨어 decode 기반 MSE fMP4 재생 |
| P5 | YouTube end-to-end 호환 및 장시간 검증 | P4 이후 | watch page 안정 재생 |

P1을 P4보다 먼저 해야 한다. 기본 하드웨어 stack이 720p60을 지속하지
못한다면 수 주짜리 파이프라인 작업 전에 제품 목표를 720p30으로 정할 수
있다.

## 8. 자원 사용 전략

RAM, CPU, GPU를 더 쓰면 부차적인 stall을 줄일 수 있지만 존재하지 않는
미디어 파이프라인을 대신하지는 못한다.

- RAM: 네트워크·미디어 buffer를 늘리되 명시적인 상한과 QNX low-memory
  대응을 둔다.
- CPU: WebProcess가 JavaScript와 layout을 처리할 여유를 남기고 H.264
  720p60을 CPU로 디코딩하지 않는다.
- GPU/Screen: native video plane과 zero-copy buffer를 우선하고 매 frame을
  일반 texture로 재업로드하지 않는다.
- Decoder: 실기기 시험을 통과한 format과 level만 지원한다고 광고한다.
- 발열: 짧은 성공이 아닌 지속 부하 시험으로 판정한다.

## 9. 결정

현재 증거는 720p60 네이티브 하드웨어 smoke test를 진행하기에 충분하다.
반면 현재 단계에서 브라우저 YouTube 60fps를 약속하기에는 부족하다.

비용 대비 가장 올바른 다음 작업은 다음과 같다.

1. 작은 NDK `mm-renderer` + Screen 검증 프로그램을 만든다.
2. 통제된 H.264 480p30, 720p30, 720p60 파일을 각각 재생한다.
3. 표시·누락 frame, CPU, RAM, 온도와 장시간 안정성을 측정한다.
4. 그 결과를 근거로 네이티브 player 통합 또는 대형 GStreamer/MSE
   포팅을 선택한다.

## 10. 공식 참고자료

- Qualcomm Snapdragon S4 제품군:
  <https://www.qualcomm.com/processors/products/s4-s1>
- Qualcomm Snapdragon S4 개요(1080p30 재생·스트리밍):
  <https://www.qualcomm.com/media/documents/files/snapdragon-s4-processors-overview.pdf>
- WPE/GTK WebKit multimedia 구조:
  <https://docs.webkit.org/Ports/WebKitGTK%20and%20WPE%20WebKit/Multimedia.html>
- WebKit Media Source Extensions 구조:
  <https://docs.webkit.org/Deep%20Dive/Modules/MediaSourceExtensions.html>
- QNX Multimedia Renderer API:
  <https://www.qnx.com/developers/docs/7.1/com.qnx.doc.mm_renderer/topic/manual/mm-renderer_api.html>
- YouTube HTML5/VP9 사례:
  <https://developers.google.com/media/pdf/Youtube-HTML5-VP9-Case-Study.pdf>
- YouTube IFrame Player API:
  <https://developers.google.com/youtube/iframe_api_reference>
