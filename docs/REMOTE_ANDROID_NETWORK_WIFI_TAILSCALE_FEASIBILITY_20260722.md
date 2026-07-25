# 원격 Android(scrcpy/reDroid) 네트워크 설계 — Wi-Fi·LAN·Tailscale 타당성

작성일: 2026-07-22  
상태: 설계 및 검증 계획(네트워크·서비스 설정 변경 없음)  
연관 문서: `REMOTE_ANDROID_SCRCPY_FEASIBILITY_20260716.md`

---

## 1. 결론

- 이 문서에서 말하는 **LAN은 랜선만 뜻하지 않는다.** 같은 공유기/로컬 IP망에 연결된
  Ethernet과 Wi-Fi를 모두 포함한다.
- **Q20은 Wi-Fi로 사용해도 된다.** 가장 좋은 로컬 구성은 `Q20은 Wi-Fi`,
  `reDroid Linux 호스트는 공유기에 Ethernet`으로 연결하는 방식이다.
- Q20과 호스트가 둘 다 Wi-Fi여도 동작할 가능성은 높다. 다만 같은 데이터를 무선으로
  두 번 중계하므로 혼잡·재전송·지연 변동에 더 취약하다.
- **Tailscale을 이용한 외부 접속도 가능하다.** 그러나 Q20에 Tailscale을 직접 설치하는
  구성이 아니라, Q20 근처의 Linux 중계기/지원 라우터와 reDroid 호스트 사이에
  Tailscale 터널을 두는 구성이 현실적이다.
- Tailscale은 스트리밍 기술을 대신하지 않는다. `scrcpy + 호스트 게이트웨이`가 영상과
  입력을 처리하고, Tailscale은 그 트래픽이 인터넷을 안전하게 통과할 사설 경로를 만든다.
- 개발 순서는 **로컬 Wi-Fi 합격 → Tailscale 직접 연결(direct) 합격 → 원격 환경 합격**이
  맞다. 로컬에서도 목표 지연을 못 맞추면 VPN은 문제를 해결하지 못하고 지연만 추가한다.

### 최종 판단표

| 사용 형태 | 가능성 | 판단 |
|---|---:|---|
| Q20 Wi-Fi + 호스트 Ethernet, 같은 공유기 | 높음 | **로컬 권장안** |
| Q20 Wi-Fi + 호스트 Wi-Fi, 같은 공유기 | 높음 | 가능하나 혼잡 시험 필요 |
| 서로 다른 장소 + Tailscale 직접 경로 | 중상 | **원격 권장안**, 중계기 필요 |
| 서로 다른 장소 + Tailscale DERP 릴레이 | 중하 | 접속은 되지만 실시간 조작 성능은 조건부 |
| Q20에 Tailscale 직접 설치 | 낮음 | 공식 BB10 클라이언트가 없어 초기 범위에서 제외 |
| ADB 또는 scrcpy 포트를 공인 인터넷에 직접 노출 | 기술적으로 가능 | **보안상 금지** |

---

## 2. 여기서 LAN이 뜻하는 것

LAN(Local Area Network)은 케이블 종류가 아니라 **통신 범위와 라우팅 경계**를 뜻한다.
예를 들어 아래 세 장치가 같은 `192.168.0.0/24` 사설망에 있고 상호 통신이 허용되면,
Ethernet과 Wi-Fi가 섞여 있어도 같은 LAN이다.

```text
Q20  -- Wi-Fi -->  공유기/AP  -- Ethernet -->  Linux 호스트
192.168.0.30                                  192.168.0.20
```

반대로 같은 공유기나 같은 SSID처럼 보여도 다음 조건이면 직접 연결되지 않을 수 있다.

- Q20이 게스트 Wi-Fi에 연결되어 있음
- 공유기의 AP/client isolation이 켜져 있음
- 유선망과 무선망이 서로 다른 VLAN/서브넷으로 분리됨
- 메시 Wi-Fi 또는 확장기가 무선 클라이언트 간 통신을 막음
- 방화벽이 Q20에서 게이트웨이 포트로 가는 연결을 차단함

따라서 “같은 Wi-Fi 이름”보다 **Q20에서 호스트의 LAN IPv4와 게이트웨이 포트에 실제로
접속되는지**가 판정 기준이다.

---

## 3. 로컬 Wi-Fi 권장 구성

```mermaid
flowchart LR
    Q["BlackBerry Q20\nWi-Fi"] <-->|"입력 / H.264 영상"| AP["공유기·AP"]
    AP <-->|"Ethernet 권장"| H["Linux 호스트"]
    H --> G["원격 Android 게이트웨이"]
    G -->|"ADB: loopback only"| R["Docker reDroid"]
    R --> S["scrcpy-server"]
```

호스트 게이트웨이는 다음 역할을 맡는다.

1. reDroid 컨테이너와 ADB 연결을 관리한다.
2. 정확히 고정한 버전의 `scrcpy-server`를 실행한다.
3. 영상 스트림을 Q20에 전달하거나 `mm-renderer`용 MPEG-TS로 재포장한다.
4. Q20의 터치·키보드 입력을 scrcpy 제어 메시지로 변환한다.
5. 인증 토큰, 재접속, 상태 확인과 로그를 처리한다.

ADB는 `127.0.0.1` 또는 컨테이너 전용 네트워크에만 두고, Q20에는 게이트웨이 포트 하나만
보여야 한다. Q20이 reDroid의 ADB에 직접 접속하도록 설계하지 않는다.

### 3.1 Wi-Fi로 충분한가

720×720 H.264 영상은 초기 시험에서 2/4/8 Mbit/s를 사용한다. 4 Mbit/s는 약
0.5 MB/s이고 8 Mbit/s도 약 1 MB/s이므로, 정상적인 Wi-Fi에서 **순수 대역폭은 큰 문제가
아니다.** 더 중요한 것은 무선 혼잡, 패킷 손실, 재전송과 순간 지연이다. TCP 기반 영상은
손실이 생길 때 이전 패킷 재전송을 기다리면서 화면이 순간적으로 밀릴 수 있다.

권장 설정은 다음과 같다.

- Q20에서 연결 가능하고 수신 감도가 충분하면 혼잡이 적은 5 GHz를 먼저 시험한다.
- reDroid 호스트는 가능하면 공유기에 Ethernet으로 연결해 무선 구간을 한 번으로 줄인다.
- 게스트 SSID를 피하고 AP/client isolation을 끈다.
- 호스트에 DHCP 예약 주소를 주고 Q20 앱에는 게이트웨이 주소를 명시적으로 저장한다.
- Wi-Fi 확장기·다단 메시·혼잡한 2.4 GHz 채널은 초기 기준 시험에서 제외한다.
- 스트리밍 중 Q20의 Wi-Fi 절전이나 화면 자동 잠금이 연결을 끊지 않는지 확인한다.
- 공유기 QoS는 필수 조건이 아니며, 실제 혼잡이 확인된 뒤에만 적용한다.

### 3.2 로컬 목표

기존 계획의 합격선을 유지한다.

| 항목 | 목표 | 최소 합격선 |
|---|---:|---:|
| 해상도 | 720×720 | 720×720 |
| 표시 속도 | 25 fps | 20 fps |
| 입력→화면 변화 p95 | 150 ms 이하 | 200 ms 이하 |
| 첫 화면 | 3초 이하 | 5초 이하 |
| 연속 시험 | 30분 무중단 | 충돌·지속 메모리 증가 없음 |

이 수치는 네트워크 지연만이 아니라 Android 렌더링, H.264 인코딩, 전송, Q20 디코딩과
표시를 모두 포함한 **input-to-photon** 기준이다.

---

## 4. Tailscale은 어디에 넣는가

Tailscale은 WireGuard 기반의 암호화된 사설 오버레이망을 만든다. 두 Tailscale 노드가
가능하면 UDP 직접 경로를 사용하고, 직접 연결이 불가능하면 peer relay 또는 DERP로
우회한다. 세 방식 모두 Tailscale 노드 사이에서는 종단간 암호화되지만, 일반적으로
직접 경로가 가장 낮은 지연과 높은 처리량을 제공한다.

공식 설치 문서가 열거하는 Linux, Windows, macOS, Android, iOS 등의 지원 대상에 BB10은
없다. 따라서 2026-07-22 기준으로 **Q20용 공식 Tailscale 클라이언트는 없다고 판단**한다.
QNX용 Tailscale/WireGuard를 새로 포팅하는 것은 별도 연구 프로젝트이며 초기 원격 Android
뷰어의 선행 조건으로 삼지 않는다.

또한 reDroid 호스트에 Tailscale을 설치하기만 해서는 Q20이 호스트의 `100.x` Tailscale
주소에 접속할 수 없다. Q20이 그 경로를 알지 못하기 때문이다. Q20 쪽에도 Tailscale과
일반 LAN 사이를 이어 주는 장치가 필요하다.

### 4.1 권장안: Q20 근처의 애플리케이션 중계기

```mermaid
flowchart LR
    Q["Q20"] <-->|"로컬 Wi-Fi"| B["Q20 측 중계기\nLinux 미니PC·라즈베리파이·지원 라우터"]
    B <-->|"Tailscale direct 우선\nWireGuard 암호화"| H["원격 Linux 호스트"]
    H --> G["원격 Android 게이트웨이"]
    G --> R["Docker reDroid + scrcpy-server"]
```

중계기는 Q20이 접속할 LAN 주소와 단일 게이트웨이 포트를 열고, 받은 연결을 Tailscale의
원격 호스트 게이트웨이로 전달한다. 이 방식은 다음 이점이 있다.

- Q20 운영체제에 VPN 클라이언트나 특수 라우트를 설치할 필요가 없다.
- 전체 네트워크가 아니라 원격 Android 서비스 포트 하나만 허용할 수 있다.
- Q20은 중계기의 고정 LAN IPv4만 알면 되고, MagicDNS 이름 해석은 중계기가 담당한다.
- 장애가 Q20↔중계기, Tailscale, 호스트 게이트웨이 중 어디인지 분리하기 쉽다.

개인용 한 대를 연결하는 현재 목적에는 이 구성이 가장 단순하다. 중계기는 상시 켜진
Linux 소형 장치가 가장 예측 가능하다. 휴대가 필요하면 Tailscale을 정식 지원하는 여행용
라우터를 검토할 수 있다. 스마트폰에 Tailscale을 설치했다고 해서 핫스팟에 붙은 Q20의
트래픽이 자동으로 tailnet에 전달된다고 가정해서는 안 된다.

### 4.2 대안: 두 장소를 site-to-site로 연결

집과 사무실처럼 고정된 두 LAN 전체를 연결하려면 양쪽에 Linux subnet router를 두는
site-to-site 구성이 가능하다. 이 경우 Q20 자체에 Tailscale을 설치하지 않고도 다른
사이트의 사설 주소로 접속할 수 있다.

다만 다음 작업이 추가된다.

- 양쪽 Linux 라우터의 IP forwarding, route advertise/accept 설정
- Tailscale 관리자 승인과 최소 권한 grants
- Q20 측 공유기/DHCP의 정적 라우트 또는 중계기를 기본 게이트웨이로 쓰는 구성
- 양쪽 LAN CIDR 중복 방지
- SNAT/반환 경로 및 TCP MSS/MTU 검증

고정 사이트 여러 장치를 연결할 때는 유용하지만, Q20 한 대만 연결할 때는 애플리케이션
중계기보다 구성과 장애 범위가 크다.

### 4.3 맞지 않는 방식

- **Exit node**: 인터넷 전체의 출구를 바꾸는 기능이다. 원격 Android 서비스 하나에
  접속하려는 목적에는 subnet router나 애플리케이션 중계기가 맞다.
- **Q20에서 `100.x` 주소 직접 입력**: Q20 쪽 라우터가 tailnet 경로를 제공하지 않으면
  도달하지 않는다.
- **공인 IP 포트포워딩**: ADB, scrcpy 원시 소켓 또는 인증 없는 게이트웨이를 인터넷에
  노출하지 않는다.
- **Tailscale을 reDroid 컨테이너 안에 설치**: VPN과 인증 수명주기는 Linux 호스트가
  관리하고, reDroid는 ADB가 외부에 노출되지 않는 내부 실행 환경으로 유지한다.

---

## 5. Tailscale 성능 판단

Tailscale은 물리적인 인터넷 지연을 없애지 않는다. Q20에서 보낸 입력이 원격 호스트까지
가고, 바뀐 Android 화면이 다시 Q20으로 돌아오므로 원격 사용의 추가 지연은 대략 한 번의
WAN 왕복시간(RTT)과 지터·재전송 비용에 해당한다.

```text
원격 input-to-photon
  ≈ 로컬 input-to-photon 기준값
  + Tailscale 경로에서 추가된 RTT
  + WAN 지터/재전송/큐잉 비용
```

예를 들어 로컬 p95가 150 ms이고 중계기↔호스트 Tailscale RTT가 40 ms라면, 다른 병목이
없어도 원격 p95는 대략 190 ms 이상에서 시작한다고 보는 것이 안전하다. 이는 예측식이며
실제 합격 여부는 고속 카메라 측정으로 판정한다.

### 연결 형태별 기대

| Tailscale 경로 | 기대 | 이 프로젝트의 처리 |
|---|---|---|
| `direct` | 가장 낮은 지연·높은 처리량 | **원격 정식 합격 경로** |
| `peer-relay` | 중간 홉 때문에 direct보다 불리 | 실제 수치가 합격선이면 허용 |
| `DERP relay` | 추가 지연 및 처리량 제한 가능 | 장애 시 접속용; 실시간 합격은 별도 실측 |

Tailscale 공식 문서도 direct를 우선 경로로 설명하며, DERP 사용 시 추가 지연과 처리량
제한이 생길 수 있다고 명시한다. 연결은 처음에 relay로 보였다가 direct로 전환될 수
있으므로 스트림을 시작한 뒤 상태를 다시 확인한다.

중계기와 원격 호스트에서 아래 명령으로 경로를 확인한다.

```bash
tailscale ping <remote-host>
tailscale status
tailscale netcheck
```

- `tailscale ping`/`status`에 `direct`가 나타나는지 확인한다.
- `relay` 또는 DERP 지역만 계속 나타나면 양쪽 UDP 차단, hard NAT, 방화벽을 조사한다.
- direct가 불가능하고 DERP 성능이 부족하면 가까운 위치의 peer relay를 두는 방안을
  검토한다. 직접 DERP 서버 운영은 초기 범위에서 제외한다.

### 원격 합격선 제안

| 항목 | 원격 목표 | 원격 최소 합격선 |
|---|---:|---:|
| 해상도 | 720×720 | 720×720 |
| 표시 속도 | 25 fps | 20 fps |
| 입력→화면 변화 p95 | 200 ms 이하 | 250 ms 이하 |
| 첫 화면 | 3초 이하 | 5초 이하 |
| 유효 처리량 | 설정 영상 bitrate의 2배 이상 | 30분 동안 지속 |

p95가 250~350 ms이면 읽기·단순 메시징은 가능할 수 있지만 드래그와 빠른 타이핑은 크게
나빠질 가능성이 있다. 350 ms를 반복해서 넘거나 20 fps를 유지하지 못하면 이 프로젝트의
“대화형 원격 Android” 합격으로 보지 않는다. 이 경계는 제품 표준이 아니라 본 프로젝트의
검증 기준이다.

---

## 6. 보안 경계

Tailscale의 종단간 암호화는 **Tailscale이 설치된 두 노드 사이**에 적용된다. 권장 원격
구성에서는 중계기↔원격 호스트 구간이 암호화되지만, Q20↔중계기 로컬 Wi-Fi 구간은
Tailscale 터널 밖이다.

따라서 다음을 함께 적용한다.

1. Q20 로컬 구간은 신뢰 가능한 WPA2-AES Wi-Fi를 사용하고 공개/게스트 AP를 피한다.
2. 게이트웨이는 매 세션 임의 토큰 또는 상호 인증을 요구한다.
3. 가능하면 Q20↔중계기에도 애플리케이션 TLS를 적용한다.
4. 중계기 LAN 포트는 Q20의 고정/예약 IP에서만 접근하도록 방화벽을 제한한다.
5. Tailscale grants는 `Q20 중계기 → Android 호스트의 게이트웨이 TCP 포트`만 허용한다.
6. ADB는 loopback/컨테이너 내부에만 바인딩하고 tailnet에도 노출하지 않는다.
7. reDroid 데이터 디렉터리의 Android 계정·토큰은 호스트 디스크 보호와 백업 정책을
   적용한다.

개념적인 최소 권한 grant는 다음 형태다. 실제 태그 소유자와 포트는 배포 시 확정한다.

```json
{
  "grants": [
    {
      "src": ["tag:q20-relay"],
      "dst": ["tag:android-host"],
      "ip": ["tcp:38443"]
    }
  ]
}
```

Tailscale이 연결을 제한해도 게이트웨이 자체의 세션 인증은 유지한다. VPN 가입 장치가
잘못 승인되거나 중계기가 탈취되는 경우까지 고려하면 네트워크 권한만으로는 충분하지 않다.

---

## 7. 검증 계획

### N0 — 로컬 연결 확인(반나절)

- Linux 호스트를 Ethernet, Q20을 일반 Wi-Fi에 연결한다.
- 게스트망/client isolation을 끄고 Q20에서 게이트웨이 health endpoint를 연다.
- 호스트 주소를 DHCP 예약하고 재부팅 후에도 같은 주소로 연결되는지 확인한다.
- 이 단계에서는 reDroid ADB를 LAN에 열지 않는다.

**합격:** 30분 동안 게이트웨이 연결이 끊기지 않고 재접속이 정상 동작한다.

### N1 — 로컬 영상·입력 기준선(1일)

- 720×720, 2/4/8 Mbit/s, 20/25/30 fps 조합을 실제 scrcpy 스트림으로 시험한다.
- 호스트 Ethernet/Q20 Wi-Fi와 양쪽 Wi-Fi를 각각 측정한다.
- 240 fps 카메라로 입력→화면 변화 p50/p95를 측정한다.
- 프레임 backlog, 디코드 fps, 표시 fps, 재접속 횟수를 함께 기록한다.

**합격:** 최소 720×720 20 fps와 p95 200 ms 이하. 권장안은 25 fps와 150 ms 이하.

### N2 — Tailscale 중계 경로 구성(반나절~1일)

- Q20 근처 Linux 중계기와 원격 reDroid Linux 호스트에 Tailscale을 설치한다.
- Tailscale은 reDroid 컨테이너가 아닌 호스트에서 실행한다.
- 단일 게이트웨이 포트만 전달하고 grants로 양쪽 태그를 제한한다.
- `tailscale ping`, `status`, `netcheck` 결과를 시험 기록에 저장한다.

**합격:** 스트림 부하 중 경로가 `direct`를 유지하고 중계기만 게이트웨이 포트에 접근한다.

### N3 — 원격 성능·복구 시험(1일)

- 실제 다른 인터넷 회선에서 2/4/8 Mbit/s 스트림을 시험한다.
- direct, 가능한 peer-relay, DERP fallback 상태를 구분해 기록한다.
- Wi-Fi 전환, 일시적인 인터넷 단절, 호스트·중계기 재부팅 후 자동 복구를 확인한다.
- 30분 연속 조작과 2시간 유휴 후 재개를 시험한다.

**합격:** 720×720 20 fps 이상, input-to-photon p95 250 ms 이하, 첫 화면 5초 이하.

### N4 — 보안 마감(반나절)

- ADB와 scrcpy 원시 포트가 LAN·tailnet·공인 IP 어디에도 노출되지 않았는지 확인한다.
- 허용되지 않은 tailnet 장치와 다른 LAN 클라이언트에서 접속 거부를 확인한다.
- 세션 토큰 만료, 중복 로그인, 로그의 민감정보 마스킹을 확인한다.

---

## 8. 시험 매트릭스

| ID | Q20 측 | 호스트 측 | 경로 | 목적 |
|---|---|---|---|---|
| L1 | Q20 Wi-Fi | Ethernet | 같은 LAN | 로컬 최선 기준 |
| L2 | Q20 Wi-Fi | Wi-Fi | 같은 AP | 완전 무선 실사용성 |
| L3 | Q20 Wi-Fi | Ethernet | 게스트/격리망 | 연결 거부가 정상인지 확인 |
| V1 | Q20 + Linux 중계기 | 원격 Linux/reDroid | Tailscale direct | 원격 주 합격 경로 |
| V2 | Q20 + Linux 중계기 | 원격 Linux/reDroid | peer relay | 우회 경로 성능 |
| V3 | Q20 + Linux 중계기 | 원격 Linux/reDroid | DERP | 최악 조건·복구용 |
| M1 | Q20 + 여행용 라우터 | 원격 Linux/reDroid | 모바일/공용 회선 | 휴대 사용은 후속 범위 |

각 시험 결과에는 영상 설정, Wi-Fi 대역, AP/ISP, Tailscale 연결 형태, RTT, fps,
input-to-photon p50/p95, 첫 화면 시간과 끊김 횟수를 함께 적는다. “VPN이 된다”는 접속 성공만
뜻하므로, 이 수치가 없는 결과는 성능 판정에 쓰지 않는다.

---

## 9. 구현 우선순위와 Go/No-Go

1. **로컬 Wi-Fi부터 구현한다.** Q20 Wi-Fi + 호스트 Ethernet으로 디코드·표시 관문을
   먼저 판정한다.
2. 로컬 합격 후 호스트 게이트웨이의 네트워크 경계를 단일 포트와 세션 인증으로 고정한다.
3. Q20 측 Linux 중계기를 추가하고 Tailscale direct 경로에서 같은 시험을 반복한다.
4. direct가 자주 DERP로 떨어지면 NAT/UDP 환경을 개선하거나 peer relay를 검토한다.
5. 고정된 두 장소 전체를 연결해야 할 때만 site-to-site subnet router로 확장한다.
6. Q20용 Tailscale/QNX 포팅과 공인 인터넷 직접 노출은 현재 범위에서 제외한다.

**Go:** 로컬 Wi-Fi가 720×720 20 fps/p95 200 ms를 통과하고, Tailscale direct가
20 fps/p95 250 ms를 통과한다.  
**조건부 Go:** direct는 합격하지만 DERP는 미달한다. 이 경우 DERP는 비상 접속으로만
표시하고 정식 원격 사용에는 direct를 요구한다.  
**No-Go:** 로컬 Wi-Fi부터 최소선에 미달하거나, 실제 사용 회선에서 direct를 안정적으로
만들 수 없고 relay 경로도 최소선을 넘지 못한다.

---

## 10. 최종 권고

Q20에서 Wi-Fi 사용은 예외가 아니라 **기본 설계**로 잡아도 된다. 로컬에서는 Q20만
무선으로 두고 reDroid Linux 호스트를 공유기에 유선 연결하는 구성이 가장 안정적이다.

외부에서는 Tailscale이 적합하지만, `Q20 → Tailscale` 직접 구조가 아니라
`Q20 → 로컬 중계기 → Tailscale → 원격 호스트 게이트웨이 → reDroid` 구조를 사용한다.
이렇게 하면 BB10용 VPN 포팅 없이 공인 포트를 열지 않고도 원격 Android에 접근할 수 있다.
다만 Tailscale이 영상 디코드나 지연 문제를 해결해 주지는 않으므로, 로컬 성능 관문을 먼저
통과시키는 것이 전체 계획의 전제다.

---

## 11. 근거 자료

- [Tailscale 설치 지원 플랫폼](https://tailscale.com/docs/install)
- [Tailscale 연결 형태: direct, peer relay, DERP](https://tailscale.com/docs/reference/connection-types)
- [Tailscale 연결 성능 문제 진단](https://tailscale.com/docs/reference/troubleshooting/poor-performance-tailnet)
- [Tailscale 암호화 구조](https://tailscale.com/docs/concepts/tailscale-encryption)
- [Tailscale을 설치할 수 없는 장치 연결](https://tailscale.com/docs/reference/devices-without-tailscale)
- [Tailscale subnet router](https://tailscale.com/docs/features/subnet-routers)
- [Tailscale site-to-site networking](https://tailscale.com/docs/features/site-to-site)
- [Tailscale grants](https://tailscale.com/docs/features/access-control/grants)

