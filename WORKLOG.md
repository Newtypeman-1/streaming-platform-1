# 작업내역

인터넷 방송 플랫폼 나드리의 커밋별 작업 기록입니다.
번호는 `단계-순서`이고, 같은 이름의 태그가 커밋에 붙어 있습니다.

실행 방법은 [README.md](README.md)를 보세요.

## 기술 스택

| 구분 | 사용 |
|---|---|
| 언어 | Rust (Cargo 워크스페이스) |
| 백엔드 | axum, SeaORM |
| DB | PostgreSQL 17 (Docker) |
| 프론트엔드 | Dioxus (웹, WASM) |
| 라이브 | WebRTC (WHIP 송출 / WHEP 시청), MediaMTX (Docker) |
| 배포(로컬) | Docker 이미지, kind(Kubernetes), HPA + metrics-server |
| 부하 | k6 (Docker) |
| 테스트 | cargo test, Testcontainers |

## 1단계: 녹화 영상 업로드와 재생

### 001-01 프로젝트 뼈대, Cargo 워크스페이스와 PostgreSQL Docker
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-01)
- 작업: server(axum + SeaORM), web(Dioxus), shared(공용 API 타입) 워크스페이스 구성, docker-compose로 PostgreSQL 구동
- 이유: 서버와 웹이 같은 타입을 쓰는 구조와 DB 실행 환경을 먼저 고정
- 결과: 접속 정보는 .env로 분리(.env.example 제공), .env·업로드 폴더·빌드 결과물은 git 제외

### 001-02 방송 제목 규칙과 로컬 영상 저장소
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-02)
- 작업: 제목 검증(공백 제거, 빈 값 금지, 100자 이하), video/* 타입만 허용, UUID 파일명으로 저장하는 LocalVideoStorage
- 이유: 업로드 API 전에 입력 규칙과 저장 위치를 먼저 정함. 사용자 파일명과 저장소 밖 경로(../)는 쓰지 않음
- 결과: 테스트 11개 통과. 제목 길이는 바이트가 아니라 글자 수 기준

### 001-03 방송 REST API, 등록·목록·상세·영상 재생
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-03)
- 작업: POST/GET /api/broadcasts, GET /api/broadcasts/{id}, GET /api/broadcasts/{id}/video(Range 206 지원), SeaORM 마이그레이션
- 이유: 업로드는 디스크로 바로 스트리밍(최대 2GB)하고, 실패하면 저장한 파일을 지워 고아 파일을 남기지 않음
- 결과: 통합 테스트 11개 통과(Testcontainers PostgreSQL), 재시작 후 조회·재생 검증

### 001-04 Dioxus 웹 클라이언트, 목록·상세(재생)·등록 화면
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-04)
- 작업: `/` 목록, `/broadcasts/:id` 상세 재생, `/new` 업로드 화면
- 이유: 브라우저 File을 FormData로 그대로 보내 WASM 메모리에 올리지 않음, 개발 서버 프록시로 CORS 설정 생략
- 결과: 테스트 영상 업로드 후 자동 재생, 공백 제목 오류 표시, DB 재시작 후에도 목록 유지와 탐색 재생 직접 확인

### 001-05 README, 실행 방법과 직접 확인 절차
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-05)
- 작업: 실행 방법, 환경변수, 1단계 범위, 직접 확인 절차 정리
- 이유: 처음 받은 사람도 같은 순서로 실행하고 확인할 수 있게 함
- 결과: README.md 추가

### 001-06 API 서버 기본 포트 8080 → 8000
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-06)
- 작업: 서버 기본값, .env.example, Dioxus 프록시 주소, README 포트 변경
- 이유: 8080은 다른 로컬 프로그램과 dx serve 기본 포트와 자주 겹침
- 결과: 서버·환경변수 예시·프록시·문서의 포트를 8000으로 통일

### 001-07 작업내역 문서 WORKLOG.md 추가
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/001-07)
- 작업: 커밋별 번호·링크·작업·이유·결과를 적는 WORKLOG.md 추가
- 이유: README는 실행 안내로 두고, 커밋 단위 기록은 별도 문서로 공개
- 결과: 001-01~001-07 항목 작성

## 2단계: 휴대폰 라이브 송출과 시청

### 002-01 웹 개발 서버 포트 3000 → 3300
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/002-01)
- 작업: README의 웹 실행 포트와 접속 주소를 3300으로 변경
- 이유: 3000번은 Node.js 개발 서버가 쓰고 있어 겹침
- 결과: README의 `dx serve --port`와 접속 주소가 3300으로 통일됨. 3300에서 웹이 뜨고 `/api` 프록시가 동작하는 것 확인

### 002-02 라이브 중계 서버 MediaMTX와 휴대폰용 HTTPS(Caddy) 구성
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/002-02)
- 작업: docker-compose에 MediaMTX 1.21.4와 Caddy(`phone` 프로필) 추가, `mediamtx.yml`·`Caddyfile` 작성, `.env.example`에 `PUBLIC_HOST`·`MEDIAMTX_URL`·`MEDIAMTX_API_URL` 추가, README 환경변수·실행 순서 갱신
- 이유: 휴대폰 브라우저 WebRTC 송출을 중계할 미디어 서버가 필요함. 브라우저는 HTTPS(또는 localhost)에서만 카메라를 허용하므로 휴대폰용 HTTPS 주소도 필요함. MediaMTX 신호(8889)·API(9997) 포트는 127.0.0.1에만 열어 API 서버만 쓰게 함
- 결과: MediaMTX 기동 후 ffmpeg WHIP 송출 시 API에서 `ready: true` 확인. `https://<LAN IP>:3443` 접속 200 확인(IP 접속은 SNI가 없어 `default_sni` 지정이 필요했음)

### 002-03 라이브 방송 API: 송출 키, WHIP/WHEP 중계, 종료, 끊긴 방송 자동 종료
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/002-03)
- 작업: 방송 상태(`recorded`/`live`/`ended`)와 종료 시각 추가(마이그레이션), `POST /api/broadcasts/live`(송출 키 발급), `/whip`·`/whep`(SDP를 MediaMTX로 중계), `/end`, 5초마다 영상이 끊긴 라이브를 종료하는 정리 작업, 목록에서 방송 중인 라이브를 맨 앞에. 웹은 `videoUrl`이 없을 수 있게 된 것만 맞춤
- 이유: 로그인 없이도 방송을 연 화면만 송출·종료하도록 송출 키로 구분. SDP 교환을 API 서버가 맡아 권한 판단을 서버 코드 한곳에 둠. 휴대폰이 그냥 꺼지면 종료 요청이 오지 않으므로 미디어 서버 상태로 정리
- 결과: 도메인 단위 테스트 6개, 가짜 MediaMTX를 띄운 라이브 통합 테스트 17개 추가. 단위 17 · 녹화 API 11 · 라이브 API 17 모두 통과. 실제 MediaMTX에서 ffmpeg 송출이 API 서버를 거쳐 연결되고, 송출을 끊으면 유예 30초 뒤 자동 종료되는 것 확인. 기존 개발 DB의 녹화 방송은 `recorded`로 유지

### 002-04 웹 라이브 송출·시청 화면과 방송 상태 표시
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/002-04)
- 작업: 라이브 송출 화면(`/live`: 카메라 켜기, 전면/후면 전환, 시작·종료), 상세 화면의 라이브 플레이어(3초마다 상태 확인, 끊기면 재연결, 종료되면 종료 화면), 목록·상세의 `LIVE`·`종료`·`녹화` 배지. WebRTC 연결은 `assets/live.js`가 맡고 Dioxus는 `document::eval`로 부름. README에 2단계 범위와 휴대폰 확인 절차 추가
- 이유: 휴대폰 브라우저만으로 송출하고 다른 화면에서 시청하며, 방송 중·종료를 구분해 보여 주기 위함. 송출 화면을 떠나거나 탭을 닫으면(`pagehide` + `keepalive`) 바로 종료 요청을 보냄
- 결과: 브라우저 두 탭(카메라 대신 캔버스·사인파 스트림)으로 확인. 방송을 시작하면 목록 맨 앞에 `LIVE`가 붙고, 640×360 영상·오디오가 재생되고, 종료하면 시청 화면이 3초 안에 종료로 바뀜. 송출 화면을 떠나면 즉시 종료, LAN IP 경로(`<LAN IP>:8189/udp`)만으로도 재생 확인. 실제 휴대폰 송출은 아직 확인 전

## 3단계: 로그인·권한과 댓글

### 003-01 회원가입·로그인·로그아웃
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-01)
- 작업: `users`·`session` 테이블 추가(마이그레이션), `POST /api/auth/signup`·`/login`·`/logout`, `GET /api/auth/me`, 핸들러 인자로 로그인 사용자를 받는 `CurrentUser` 추출기. 비밀번호는 Argon2id 해시, 세션 토큰은 256비트 난수를 `HttpOnly; SameSite=Lax` 쿠키로 주고 DB에는 SHA-256만 저장
- 이유: 방송 소유자와 댓글 작성자를 구분하려면 서버가 요청한 사람을 알아야 함. 서버 세션이라 로그아웃 즉시 그 토큰이 무효가 되고, HttpOnly 쿠키라 웹 JS가 토큰을 다루지 않음. Argon2는 디버그 빌드에서 느려 `argon2`만 opt-level 3으로 빌드하고, 해시 계산은 `spawn_blocking`으로 돌림
- 결과: 회원 규칙 단위 테스트 7개, 인증 API 통합 테스트 9개 추가(가입 즉시 로그인·중복 409·규칙 위반 400·틀린 비밀번호와 없는 아이디 같은 401·로그아웃 후 같은 쿠키 거절·다른 세션 유지). 단위 24 · 녹화 API 11 · 인증 API 9 · 라이브 API 17 모두 통과

### 003-02 방송 소유자와 등록·수정·삭제·송출 제어 권한 검사
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-02)
- 작업: `broadcast.user_id`(소유자, 이전 방송은 NULL) 추가(마이그레이션). 녹화 등록·라이브 시작은 로그인 필요(`401`), 소유자가 방송 응답의 `owner`로 나옴. `PATCH`·`DELETE /api/broadcasts/{id}`(소유자만, 다른 사용자 `403`), 방송 중인 라이브 삭제는 `409`, 녹화 삭제 시 영상 파일도 삭제. 라이브 종료는 송출 키 대신 소유자 로그인으로 확인. 웹의 종료 요청(버튼·`pagehide`)은 송출 키 헤더 없이 쿠키로 보냄
- 이유: 방송 제어 권한을 화면이 아니라 서버가 요청마다 판단하기 위함. 송출(WHIP)은 ffmpeg 같은 송출 프로그램도 쓸 수 있게 소유자에게만 발급되는 송출 키를 유지. 소유자가 없는 옛 방송은 아무도 관리할 수 없게 함
- 결과: 소유자 규칙 단위 테스트 3개, 녹화 API 통합 테스트 8개(비로그인 등록 401·파일 없음, 비로그인 조회 가능, 소유자 수정·삭제, 비로그인 401·다른 사용자 403, 없는 방송 404 등), 라이브 통합 테스트 4개(비로그인 시작 401, 종료 비로그인 401·다른 사용자 403·송출 키만으론 401, 남의 키로 송출 401, 방송 중 삭제 409) 추가. 단위 27 · 녹화 API 19 · 인증 API 9 · 라이브 API 20 모두 통과. 웹 WASM 빌드 확인

### 003-03 방송 댓글 작성·조회·수정·삭제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-03)
- 작업: `comment` 테이블(방송·작성자 외래 키, 방송 삭제 시 함께 삭제) 추가(마이그레이션). `GET`·`POST /api/broadcasts/{id}/comments`, `PATCH`·`DELETE /api/comments/{id}`. 내용은 공백 제거 후 1~500자, 수정하면 `updatedAt` 기록
- 이유: 목록은 방송처럼 누구나 보고, 작성은 작성자를 남기기 위해 로그인 필요. 수정·삭제는 작성자만 하도록 서버에서 검사하고, 방송 소유자에게 남의 댓글 관리 권한은 주지 않음(이번 단계 범위 밖)
- 결과: 댓글 규칙 단위 테스트 4개, 댓글 통합 테스트 12개 추가(비로그인 작성 401, 목록 공개·오래된 순·방송별 분리, 400/404, 작성자 수정·삭제, 비로그인 401·다른 사용자(방송 소유자 포함) 403, 방송 삭제 시 댓글 삭제). 단위 31 · 녹화 API 19 · 인증 API 9 · 댓글 API 12 · 라이브 API 20 모두 통과

### 003-04 테스트 PostgreSQL 컨테이너가 포트 없이 뜨면 다시 띄우기
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-04)
- 작업: 통합 테스트 공용 준비물에서 PostgreSQL 컨테이너를 띄운 뒤 포트를 확인하고, 포트가 없으면 버리고 최대 3번 다시 띄움
- 이유: 테스트마다 컨테이너를 띄우는데, 3단계에서 테스트가 늘어 수십 개가 동시에 뜸. 이때 Docker가 가끔 포트를 연결하지 못한 컨테이너(`PortNotExposed`)를 내놓아 무관한 테스트가 실패함. 같은 컨테이너에 0.25초 간격으로 5초 동안 다시 물어도 포트가 생기지 않아, 기다리는 대신 컨테이너를 새로 띄움
- 결과: 수정 전 전체 테스트 연속 실행 4번 중 2번 이상 `PortNotExposed`로 실패, 같은 컨테이너에 다시 묻는 방식은 4번 중 1번 실패, 다시 띄우는 방식으로 바꾼 뒤 연속 5번 모두 통과(단위 31 · 녹화 API 19 · 인증 API 9 · 댓글 API 12 · 라이브 API 20)

### 003-05 웹 로그인·회원가입 화면과 방송 관리·댓글 UI
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-05)
- 작업: 로그인·회원가입 화면(`/login`, `/signup`), 헤더의 로그인 상태·로그아웃, 앱 시작 시 `/api/auth/me`로 로그인 상태 확인. 녹화 등록·라이브 시작 화면은 비로그인이면 로그인 안내. 상세 화면에 소유자 표시, 소유자에게만 제목 수정·삭제 버튼(방송 중엔 삭제 숨김), 댓글 목록·작성·내 댓글 수정·삭제(라이브 중엔 3초마다 갱신). README에 3단계 범위·공개 범위·API·세 역할 확인 절차(화면, curl) 추가
- 이유: 로그인과 댓글을 화면에서 쓸 수 있게 하기 위함. 버튼 노출은 편의일 뿐이고 권한은 서버가 검사하므로, 확인 절차에 API 직접 호출을 넣음
- 결과: 웹 WASM 빌드 경고 없음. 실제 서버·웹 개발 서버(프록시 경유)에서 확인: 비로그인 등록·시작·수정·삭제·종료·댓글 작성 401, 다른 사용자 방송 수정·삭제·종료 403, 방송 소유자의 남의 댓글 수정·삭제 403, 송출 키만으로 종료 401, 방송 중 삭제 409, 소유자·작성자 요청 성공, 로그아웃 후 같은 쿠키 401. 화면에서 비로그인·소유자·다른 사용자별 버튼 노출, 댓글 작성, 제목 수정 반영 확인. 다른 사용자로 로그인한 화면에서 숨겨진 수정·삭제 API를 직접 호출해도 403. `keepalive` 종료 요청에 쿠키가 실려 종료되는 것 확인. 서버 테스트 단위 31 · 녹화 API 19 · 인증 API 9 · 댓글 API 12 · 라이브 API 20 모두 통과

### 003-06 잘못된 JSON 본문도 오류 형식(`{status, detail}`)으로 응답
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-06)
- 작업: `Json<T>` 대신 쓰는 `JsonBody<T>` 추출기 추가. JSON 이 아니거나 필드가 맞지 않으면 `400` "요청 본문(JSON)이 올바르지 않습니다."를 `ErrorResponse` 형식으로 응답. 가입·로그인·제목 수정·라이브 시작·댓글 작성·수정에 적용. README 공개 범위 절에 한 줄 추가
- 이유: 3단계 마무리 점검에서 잘못된 JSON 요청이 axum 기본 응답(영문 텍스트, `415`/`422`)으로 나가 README가 약속한 오류 형식과 다른 것을 발견. 웹은 이런 요청을 보내지 않지만 이후 모바일 앱 등 다른 클라이언트가 같은 형식으로 처리할 수 있게 맞춤
- 결과: 잘못된 JSON 요청 통합 테스트 1개 추가. 단위 31 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 라이브 API 20 모두 통과. 실제 서버에서 필드 누락·`Content-Type` 누락 모두 `400` JSON 응답 확인. 같은 점검에서 로그인 상태로 라이브 송출 화면(가짜 카메라)을 시작해 시청 탭 재생(640px), 라이브 중 댓글 3초 갱신, 방송 중 삭제 버튼 숨김, 종료 버튼으로 종료, 댓글 수정·삭제, 방송 삭제 후 목록 이동, 회원가입 중복 아이디 오류 표시를 화면에서 확인

### 003-07 모든 통합 테스트에서 오류 응답 형식 검사
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/003-07)
- 작업: 테스트 공용 `TestApp::send`가 4xx·5xx 응답을 받으면 `Content-Type: application/json`이고 본문이 `ErrorResponse`(응답 코드와 같은 `status`, 비지 않은 `detail`)인지 검사
- 이유: 003-06의 오류 형식 불일치는 2단계(002-03)부터 있었지만, 테스트가 "형식은 맞고 값이 틀린 요청"만 다뤄서 놓침. API마다 테스트를 따로 붙이는 대신 공용 장치에 넣어, 이미 있는 실패 테스트 전부와 앞으로 만들 API가 오류 형식까지 확인받게 함
- 결과: 현재 코드에서 92개 모두 통과(단위 31 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 라이브 API 20)

## 4단계: 방송자 후원(도네이션)

### 004-01 후원 주문 - 금액과 받는 방송자 확인
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-01)
- 작업: `donation` 테이블(주문번호 유일, 방송 삭제 시 `broadcast_id`만 NULL, 결제 키 유일) 추가(마이그레이션). `POST /api/broadcasts/{id}/donations`(로그인)로 후원 주문을 만들고 주문번호·금액·받는 사람·상품명·결제창용 클라이언트 키를 응답. 금액은 1,000~1,000,000원, 받는 사람은 방송 소유자로 서버가 정하고 소유자 없는 방송·자기 방송은 `400`. 환경변수 `TOSS_CLIENT_KEY` 추가
- 이유: 결제창에 넘길 금액과 받는 사람을 화면이 아니라 서버가 먼저 정해 두고, 결제 승인 때 이 주문과 비교하기 위함. 후원은 돈이 오간 기록이라 방송을 지워도 남김
- 결과: 후원 규칙 단위 테스트 2개, 후원 통합 테스트 5개(비로그인 401, 주문 생성·결제 대기 상태, 금액 범위 400, 자기 방송 400, 없는 방송 404) 추가. 단위 33 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 5 · 라이브 API 20 모두 통과

### 004-02 결제 승인을 서버가 확인한 뒤 후원 확정
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-02)
- 작업: 토스페이먼츠 결제 승인 API 클라이언트(시크릿 키 Basic 인증) 추가. `POST /api/donations/confirm`(후원한 본인)은 결제창이 넘긴 `paymentKey`·`orderId`·`amount`를 받아 ① 금액이 주문과 같은지 ② 주문한 방송이 남아 있고 소유자가 주문 때 받는 사람과 같은지 확인한 뒤 결제 서비스에 승인을 요청하고, ③ 응답의 주문번호·금액·상태(`DONE`)가 주문과 같을 때만 `done`으로 확정. `POST /api/donations/{orderId}/fail`(후원한 본인)로 결제창 취소(`PAY_PROCESS_CANCELED`)는 `canceled`, 그 밖의 실패는 `failed`로 기록. 확정은 결제 대기(`pending`) 주문에만 적용되는 조건부 갱신. 외부 서버 연결 실패(`502`) 문구를 미디어·결제 서버별로 구분. 환경변수 `TOSS_SECRET_KEY`·`TOSS_API_URL` 추가
- 이유: 화면의 성공 표시나 successUrl 값은 조작될 수 있으므로, 서버가 결제 서비스에 직접 승인을 받아 금액·주문을 대조한 결과만 후원으로 인정하기 위함. 연결 실패는 승인 여부를 알 수 없어 실패로 단정하지 않고 결제 대기로 둠
- 결과: 후원 규칙 단위 테스트 1개(승인 결과 대조), 후원 통합 테스트 13개(승인 확인 후 확정, 금액 조작 시 승인 요청 없이 실패, 비로그인 401·남의 주문 403, 결제 서비스 거절 시 사유와 함께 400·실패 기록, 연결 실패 502·결제 대기 유지, 다시 확인해도 승인 요청 1번, 결제창 취소·실패 기록, 확정된 주문 실패 기록 409, 끝난 주문 승인 409, 남의 주문 실패 기록 403, 결제 서비스가 다른 금액 승인 시 확정 안 함, 방송 삭제 후 승인 409) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 18 · 라이브 API 20 모두 통과

### 004-03 결제 승인 통지(웹훅)로 확정하고 중복 통지는 한 번만 적립
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-03)
- 작업: `POST /api/payments/webhook`으로 토스페이먼츠의 결제 상태 변경 통지(`PAYMENT_STATUS_CHANGED`)를 받음. 통지에는 서명이 없으므로 내용은 주문번호·결제 키만 쓰고, 결제 서비스에 결제를 직접 조회해 승인 완료(`DONE`)·주문번호·금액이 주문과 같을 때 확정. 이미 확정된 주문은 상태를 바꾸지 않음(결제 대기 주문에만 적용되는 조건부 갱신). 결제 서비스에 없는 결제는 `400`, 이 서버의 주문이 아니거나 다른 종류의 통지·승인 전 단계 통지는 `200`으로 무시, 조회한 금액이 다르면 실패로 기록하고 `200`, 결제 서비스 연결 실패는 `502`(결제 서비스가 다시 보냄)
- 이유: 결제 승인 후 화면이 닫히거나 승인 응답이 끊겨도 통지로 후원을 확정하기 위함. 결제 서비스는 `200`을 받을 때까지 같은 통지를 다시 보내므로, 같은 통지가 여러 번 와도 주문 하나는 한 번만 확정되게 함. 통지 주소는 누구나 호출할 수 있어 내용을 믿지 않음
- 결과: 후원 통합 테스트 6개(통지 후 조회해 확정, 확정 뒤 같은 통지 3번에도 건수·합계·승인 시각 그대로, 없는 결제 통지 400·결제 대기 유지, 모르는 주문·다른 종류 통지 200, 승인 전 상태 통지 200·결제 대기 유지, 조회 금액 불일치 실패 기록·200) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 24 · 라이브 API 20 모두 통과

### 004-04 방송별 후원 내역과 합계
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-04)
- 작업: `GET /api/broadcasts/{id}/donations`(누구나)로 확정된 후원만 최근 승인 순 내역(후원자·금액·승인 시각)과 합계·건수를 응답. 없는 방송은 `404`
- 이유: 결제 대기·실패·취소 주문은 돈이 오가지 않았으므로 합계에 넣지 않고, 서버가 확정한 후원만 보여 주기 위함
- 결과: 후원 통합 테스트 3개(확정된 후원만 최근 순·결제 대기·취소 제외, 방송별 분리, 없는 방송 404) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 27 · 라이브 API 20 모두 통과

### 004-05 테스트 결제 승인 실패를 재현하는 설정
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-05)
- 작업: 환경변수 `TOSS_TEST_CODE`를 넣으면 결제 승인 요청에 토스페이먼츠 테스트 헤더(`TossPayments-Test-Code`)를 붙여 그 오류 코드로 승인이 거절되게 함. 라이브 키에서는 결제 서비스가 이 헤더를 무시함
- 이유: 테스트 결제창에서는 카드 인증이 늘 성공하므로, 결제 서비스가 승인을 거절하는 경우(카드사 거절 등)를 실제 테스트 환경에서 직접 확인하기 위함
- 결과: 후원 통합 테스트 1개(테스트 코드를 실어 보내 승인 거절 시 400·실패 기록) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 28 · 라이브 API 20 모두 통과

### 004-06 웹 후원 화면과 결제창 연동, README 4단계
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-06)
- 작업: 방송 상세 화면에 후원 합계·내역과 금액 선택(1,000·5,000·10,000·50,000원 또는 직접 입력)·**후원하기** 추가(비로그인은 로그인 안내, 방송 소유자에겐 버튼 없음). 후원하기는 서버에 주문을 만든 뒤 토스페이먼츠 결제창(SDK v2, 카드)을 띄움. 결제창이 돌아오는 `/donations/success`는 서버의 승인 확인 응답을 받은 뒤에만 "후원 완료"를 보여 주고, `/donations/fail`과 결제창 닫기는 서버에 취소·실패를 기록. README에 4단계 범위·결제 흐름·공개 범위·API·환경변수(테스트 키 발급)·성공·취소·실패·승인 통지 중복 확인 절차 추가
- 이유: 후원 흐름을 화면에서 쓸 수 있게 하되, 성공 표시는 서버가 결제 서비스에 확인한 결과에만 따르게 하기 위함. 로컬 서버에는 결제 서비스가 통지를 보낼 수 없으므로 통지 확인은 같은 형식의 요청을 직접 보내는 절차로 적음
- 결과: 웹 WASM 빌드 경고 없음. 실제 서버·웹 개발 서버에서 확인: 후원 영역 표시(합계·금액 선택·버튼), 유효하지 않은 클라이언트 키로 결제창 요청 시 실패로 기록되고 오류 표시, 취소 화면(`PAY_PROCESS_CANCELED`)에서 "후원을 취소했습니다"·방송으로 돌아가기, 성공 화면 주소의 금액을 바꾸면 "결제 금액이 주문과 다릅니다"로 확정 안 됨. 로컬 가짜 결제 API로 바꿔 성공 화면 "후원 완료" 뒤 상세 화면 합계 10,000원·1건 반영, 같은 승인 통지 3번 모두 `200`에도 합계·건수 그대로, 결제 서비스에 없는 결제 통지 `400`. 서버 테스트 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 28 · 라이브 API 20 모두 통과


### 004-07 fix: PC 결제창 닫기 오류 코드도 서버가 취소로 기록
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-07)
- 작업: 결제창 실패 기록 API가 `PAY_PROCESS_CANCELED`(모바일 결제창 닫기)와 함께 `USER_CANCEL`(PC 결제창 닫기 시 SDK 오류 코드)도 취소로 기록. 웹 결제창 스크립트에서 하던 코드 변환은 지우고 받은 코드를 그대로 서버에 보냄. README API 표 갱신
- 이유: 취소와 실패를 가르는 규칙이 화면 스크립트와 서버 두 곳에 나뉘어 있었고, 화면 쪽 규칙은 서버 테스트로 확인되지 않았음. 규칙을 서버 한 곳에 모음
- 결과: 후원 통합 테스트 1개(`USER_CANCEL` 기록 시 취소) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 29 · 라이브 API 20 모두 통과, 웹 WASM 빌드 정상. 실제 결제창을 닫는 동작은 테스트 키가 없어 확인하지 않음


### 004-08 fix: 승인 거절 응답을 받아도 결제를 조회해 이미 승인된 결제는 확정
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-08)
- 작업: 승인 확인 API가 결제 서비스의 승인 거절 응답을 받으면 바로 실패로 기록하지 않고, 결제를 조회해 승인 완료(`DONE`)면 금액·주문번호를 확인한 뒤 확정. 조회해도 승인되지 않았으면 이전처럼 실패로 기록하고 거절 사유를 알려 줌
- 이유: 첫 승인 요청이 성공했는데 응답만 끊긴 뒤 다시 확인하면 결제 서비스는 "이미 처리된 결제"(`ALREADY_PROCESSED_PAYMENT`)로 거절함. 이때 실패로 기록하면 결제 대기 주문만 확정하는 승인 통지도 이 주문을 확정하지 못해, 돈은 결제됐는데 후원은 실패로 남음. 토스페이먼츠 문서도 승인 실패를 받으면 조회로 상태를 확인한 뒤 판단하라고 안내함
- 결과: 후원 통합 테스트 1개(이미 승인된 결제는 승인이 거절돼도 확정) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 30 · 라이브 API 20 모두 통과


### 004-09 feat: 결제 승인 요청에 멱등키
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-09)
- 작업: 결제 승인 요청에 `Idempotency-Key` 헤더로 주문번호를 실어 보냄. 같은 주문의 승인을 다시 요청하면 같은 키가 나감
- 이유: 결제 서비스 오류나 끊긴 응답 뒤 다시 확인할 때, 결제 서비스가 같은 키의 첫 응답을 돌려줘 같은 결제가 두 번 승인되지 않게 하기 위함. 주문번호는 주문마다 하나이고 결제 서비스의 멱등키 조건(300자 이하)에 맞음
- 결과: 후원 통합 테스트 1개(결제 서비스 오류 뒤 다시 확인해도 같은 멱등키) 추가. 단위 34 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 모두 통과


### 004-10 fix: 결제 API에 HTTPS로 연결
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-10)
- 작업: 서버의 HTTP 클라이언트(reqwest)에 TLS(rustls)를 켬
- 이유: 기본 기능을 끄고 JSON만 켜 두어 TLS가 빠져 있었음. 그래서 `https://api.tosspayments.com`에 연결하지 못했고, 실제 테스트 결제를 마친 뒤 승인 확인이 "결제 서비스 요청 실패"(`502`)로 끝나 후원이 결제 대기로 남았음. 지금까지의 확인은 로컬 `http` 가짜 결제 API로만 해서 드러나지 않았음
- 결과: 결제 클라이언트 단위 테스트 1개(`https` 주소로 TLS 연결을 시도) 추가. 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 모두 통과


### 004-11 feat: 후원 결제를 주문서형 결제로 전환
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/004-11)
- 작업: 웹 후원을 토스페이먼츠 결제창(구버전, 카드 고정)에서 주문서형 결제(SDK v2 `widgets()`)로 바꿈. 금액을 고르고 **후원하기**를 누르면 서버가 주문을 만들고, 그 자리에 주문 금액으로 결제수단·약관 UI와 **결제하기**·**다른 금액 선택**을 보여 줌. 필수 약관에 동의하지 않으면 안내만 하고 주문은 유지, 다른 금액 선택은 그 주문을 취소로 기록. 키는 "주문서형, 결제창형 연동 키"(`test_gck_`·`test_gsk_`)로 바꾸고 README·`.env.example` 갱신. 서버의 승인 확인·통지 처리는 그대로
- 이유: 토스페이먼츠는 새 연동에 결제창(구버전) 대신 주문서형·결제창형 결제를 권장함. 결제수단을 한 번에 연동하고 결제 UI를 노코드로 바꿀 수 있음
- 결과: 웹 WASM 빌드 경고 없음. 실제 서버·웹 개발 서버와 테스트 키로 확인: 주문서에 결제수단(퀵계좌이체·카드·간편결제)과 약관 표시, 약관 미동의 시 "필수 약관에 동의해주세요." 후 주문 유지, 결제창 닫기와 다른 금액 선택은 `canceled`, 퀵계좌이체 테스트 결제는 서버 승인 확인 뒤 "후원 완료"·주문 `done`·방송 합계 15,000원 2건. API 개별 연동 키로는 SDK가 결제 UI를 그리지 않고 실패로 기록됨


## 5단계: 여러 인스턴스와 자동 스케일링

### 005-01 feat: 서버 상태 확인 API
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-01)
- 작업: `GET /api/health` 추가. DB에 닿으면 `200`, 닿지 않거나 2초 안에 응답이 없으면 `503`(오류 응답 형식 그대로)
- 이유: 여러 인스턴스 앞의 로드밸런서·오케스트레이터가 요청을 보내도 되는 인스턴스인지 판단할 곳이 필요함. DB 연결 대기(기본 30초)를 그대로 기다리면 확인 요청이 먼저 시간 초과되므로 짧게 끊음
- 결과: 통합 테스트 2개(DB 연결 시 `200`, DB 중지 시 `503`) 추가. 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 2 모두 통과


### 005-02 fix: 인스턴스가 동시에 떠도 마이그레이션이 충돌하지 않게
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-02)
- 작업: 서버가 뜰 때 PostgreSQL advisory lock을 잡고 마이그레이션을 적용한 뒤 잠금 연결을 닫음
- 이유: 빈 DB에 인스턴스 여러 개가 한꺼번에 뜨면 같은 마이그레이션을 동시에 적용하다 `duplicate key value violates unique constraint "pg_type_typname_nsp_index"`로 일부 인스턴스가 기동에 실패함. 잠금으로 하나씩 적용하게 하고, 잠금은 전용 연결에 걸어 그 연결을 닫으면 풀리므로 중간에 실패해도 남지 않음
- 결과: 통합 테스트 1개(빈 DB에 4개 동시 기동해 모두 성공) 추가. 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 3 모두 통과


### 005-03 feat: 응답에 처리한 인스턴스 이름 표시
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-03)
- 작업: 모든 응답에 `X-Instance` 헤더로 처리한 인스턴스 이름을 붙임. 이름은 `INSTANCE_NAME`, 없으면 `HOSTNAME`(컨테이너에서는 Pod 이름), 둘 다 없으면 `local`
- 이유: 여러 인스턴스 앞에서 요청이 실제로 나뉘어 처리되는지, 스케일이 바뀐 뒤 어느 인스턴스가 응답했는지 확인하기 위함
- 결과: 통합 테스트 1개(지정한 이름이 `X-Instance`로 나감) 추가. 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 4 모두 통과


### 005-04 feat: 종료 신호를 받으면 처리 중인 요청을 마치고 종료
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-04)
- 작업: 서버가 SIGTERM·Ctrl+C를 받으면 새 연결을 받지 않고, 처리 중인 요청에 응답한 뒤 종료
- 이유: 스케일 인 때 오케스트레이터는 인스턴스에 SIGTERM을 보냄. 바로 끝나면 그 인스턴스가 처리하던 요청(업로드·댓글 작성 등)이 끊김
- 결과: 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 4 모두 통과. 실제 종료 동작은 클러스터 스케일 인에서 확인(005-07)


### 005-05 build: 서버 컨테이너 이미지
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-05)
- 작업: 저장소 루트 `Dockerfile` 추가. Rust 이미지에서 서버만 릴리스 빌드하고(레지스트리·빌드 결과 캐시), `debian:bookworm-slim`에 실행 파일과 인증서만 담아 일반 사용자(`nadri`)로 실행. 기본값 `SERVER_PORT=8000`, `VIDEO_STORAGE_DIR=/data/videos`
- 이유: 서버를 여러 인스턴스로 띄우려면 어느 노드에서든 같은 실행 환경으로 뜨는 이미지가 필요함. 빌드 도구는 실행 이미지에 넣지 않음
- 결과: `docker build -t nadri-server:local .` 성공(이미지 38.7MB). 컨테이너로 실행해 로컬 PostgreSQL에 접속한 뒤 `/api/health` `200`·`X-Instance` 헤더(컨테이너 이름)·방송 목록 응답 확인, `docker stop` 시 "처리 중인 요청을 마치고 종료" 로그 후 정상 종료


### 005-06 feat: 로컬 Kubernetes 클러스터에서 여러 인스턴스와 자동 스케일링
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-06)
- 작업: `deploy/` 추가
  - `kind.yaml`: 노드 3개(컨트롤 플레인 1 + 워커 2) kind 클러스터. 모든 노드에 저장소의 `storage/videos`를 연결하고, Service 포트(30800)를 이 컴퓨터의 `127.0.0.1:8000`으로 염
  - `k8s/server.yaml`: 서버 Deployment(기본 2개, 노드에 고르게 분산, 상태 확인 API로 readiness·liveness, 종료 전 5초 대기), NodePort Service, HPA(CPU 사용률 50% 기준, 2~8개, 늘릴 때 즉시·줄일 때 1분 안정화)
  - `up.sh`: 클러스터 생성, metrics-server 설치, 이미지 빌드·노드에 적재, `.env`로 접속 정보 Secret 생성(클러스터 안에서는 `localhost` 대신 `host.docker.internal`), 배포 순으로 실행. `down.sh`: 클러스터 삭제
  - `watch.sh`: 시각·CPU 사용률·원하는/준비된 인스턴스 수·Pod 상태를 주기적으로 출력
- 이유: 부하에 따라 인스턴스 수가 자동으로 늘고 줄게 하기 위함. 상태는 인스턴스 밖에 둠: 로그인 세션·방송·라이브 상태·댓글·후원은 docker compose의 PostgreSQL, 업로드 영상은 모든 노드가 함께 보는 디렉터리, 라이브 중계는 docker compose의 MediaMTX. 서버 포트를 그대로 8000으로 열어 웹 개발 서버의 `/api` 프록시를 바꾸지 않아도 됨
- 결과: `deploy/up.sh`로 클러스터 생성·배포 확인. `localhost:8000`으로 보낸 요청 10건이 두 인스턴스에 5:5로 나뉨, HPA가 CPU 사용률을 읽음. 클러스터에서 회원가입·영상 업로드·댓글 작성 뒤 다른 인스턴스에서 로그인 확인·영상 재생(`206`)·댓글 조회. 송출 없이 시작한 라이브가 31초 뒤 `ended`로 바뀌어 클러스터에서도 MediaMTX 확인이 동작함


### 005-07 feat: 부하 발생·상태 유지 확인 스크립트
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-07)
- 작업: `deploy/load.js`(k6 시나리오: 방송 목록과 방송 하나의 상세·댓글을 반복, 요청마다 새 연결), `deploy/load.sh`(k6 Docker 이미지로 실행, `VUS`·`DURATION` 조절), `deploy/check.sh`(로그인 확인·방송 목록·댓글·영상 일부를 주기적으로 요청해 결과와 응답한 인스턴스 출력)
- 이유: 부하를 걸었을 때 인스턴스가 늘고 줄며, 그동안 로그인·목록·댓글이 그대로인지 반복해서 확인하기 위함. 부하 컨테이너는 kind 네트워크에서 노드로 바로 보냄. 이 컴퓨터의 8000 포트를 거치면 새 연결이 몰릴 때 Docker Desktop의 포트 전달 단계에서 연결이 시간 초과됨(`dial: i/o timeout`)
- 결과: 가상 사용자 50명 4분 부하에서 인스턴스가 2개에서 3·6·8개로 늘었고(CPU 290~363%/50%), 부하가 끝나고 약 1분 뒤 6·4·2개로 줄어듦. 요청 557,886건(초당 약 2,300건) 실패 0건, p95 21.7ms. 같은 시간 `check.sh` 60회 모두 로그인 유지·방송 11개·댓글 1개·영상 `206`, 응답한 인스턴스 8개


### 005-08 docs: README 5단계 실행 방법과 확인 결과
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/005-08)
- 작업: README에 5단계 구현 범위, 구성도, 상태를 두는 곳, 상태 확인 API, 클러스터 실행 방법(`deploy/up.sh`·`down.sh`), `INSTANCE_NAME` 환경변수, 직접 확인 절차(요청 분산, 부하 중 인스턴스 수 변화, 로그인·목록·댓글 유지)와 실제로 확인한 인스턴스 수 변화 기록, 문제 해결 추가
- 이유: 클러스터를 처음 띄우는 사람도 같은 순서로 스케일 아웃·인과 상태 유지를 확인할 수 있게 하기 위함
- 결과: 문서만 변경. 단위 35 · 녹화 API 20 · 인증 API 9 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 4 모두 통과


## 6단계: 클라우드 배포와 데스크톱 클라이언트

### 006-01 feat: HTTPS 로 접속하면 세션 쿠키에 Secure 를 붙임
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-01)
- 작업: 회원가입·로그인 응답에서 앞단 프록시가 붙인 `X-Forwarded-Proto: https`를 보고 세션 쿠키에 `Secure`를 붙임. 프록시 없이 받은 요청(개발 환경 `http://localhost`)에는 붙이지 않음
- 이유: 배포 환경은 HTTPS 프록시(Caddy) 뒤에서 동작함. 로그인 쿠키가 평문 HTTP 요청에 실려 나가지 않게 하고, 로컬 개발 서버에서는 지금처럼 로그인할 수 있게 하기 위함
- 결과: 단위 35 · 녹화 API 20 · 인증 API 11 · 댓글 API 12 · 후원 API 31 · 라이브 API 20 · 확장 4 모두 통과


### 006-02 feat: OCI VM 한 대에 서비스를 띄우는 배포 구성
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-02)
- 작업: `deploy/oci/` 추가
  - `compose.yml`: PostgreSQL · MediaMTX · API 서버 · Caddy. 밖으로 여는 포트는 80·443(Caddy)과 8189(WebRTC 영상)뿐이고, DB·MediaMTX 제어 API·서버 포트는 내부 네트워크에만 둠. 모든 서비스 `restart: unless-stopped`
  - `Caddyfile`: 도메인으로 HTTPS(Let's Encrypt 자동 발급·갱신), HTTP는 HTTPS로 넘김, `/api/*`는 서버로 프록시, 나머지는 웹 앱 정적 파일(하위 경로는 `index.html`)
  - `.env.example`: 도메인, VM 공인 IP, DB 계정, 결제 테스트 키, 서버 이미지 태그. 실제 값은 VM의 `/opt/nadri/.env`에만 둠
  - `setup-vm.sh`: VM 안 iptables에 80·443·8189 허용(재부팅 후 유지), Docker·compose 설치, `/opt/nadri` 생성
  - `deploy.sh`: 이 컴퓨터에서 서버 이미지(linux/arm64)와 웹 앱을 빌드해 VM에 올리고 `docker compose up -d`, 공개 주소의 `/api/health`로 확인
- 이유: Always Free VM 한 대에서 비밀 값과 서비스 주소만 바꿔 같은 구성으로 띄우기 위함. 빌드는 이 컴퓨터(arm64)에서 해 VM 자원을 서비스에만 씀
- 결과: 같은 구성을 이 컴퓨터에서 도메인 `localhost`로 띄워 확인. `/api/health` `200`, HTTP 요청은 `308`로 HTTPS 이동, 회원가입 응답 쿠키에 `Secure`, 웹 앱 하위 경로 `200`, WASM `zstd` 압축 전송(2.3MB를 633KB로)


### 006-03 feat: 데스크톱 클라이언트에서 방송 목록 조회와 재생
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-03)
- 작업: 워크스페이스에 `desktop` 크레이트(Dioxus desktop) 추가
  - `api.rs`: 서버 주소를 붙인 절대 주소로 방송 목록 조회, 녹화 영상 주소, 라이브 시청 신호(WHEP: SDP offer를 보내고 answer를 받음). 오류 응답은 서버의 오류 메시지를, JSON이 아닌 오류(프록시의 502 등)는 상태 코드를, 연결 실패는 서버 주소와 함께 안내
  - 서버 주소: 실행 시 `NADRI_SERVER_URL`, 빌드 시 `NADRI_SERVER_URL`, 기본값 `https://nadri.live` 순으로 먼저 있는 값
  - 화면: 왼쪽 방송 목록(상태·제목·방송한 사람·시각, 새로고침), 오른쪽 플레이어. 녹화 방송은 `<video>`, 라이브는 웹뷰의 WebRTC로 재생
- 이유: 웹뷰 안의 JS가 서버로 직접 요청하면 출처가 달라 막히므로(CORS) 서버 호출은 앱(Rust)이 하고, 웹뷰는 영상 재생만 맡음. 서버에 CORS 설정을 열지 않아도 됨
- 결과: API 테스트 8개 통과. 배포 구성(`deploy/oci/compose.yml`)을 이 컴퓨터에서 띄우고 macOS(arm64)에서 앱을 실행해 방송 목록 2개 표시, 녹화 방송 재생(640×360, 재생 시간 증가), ffmpeg로 송출한 라이브 재생(640×360, "라이브 재생 중") 확인


### 006-04 fix: 방송 목록 항목을 키보드·보조기기로 고를 수 있게 함
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-04)
- 작업: 데스크톱 앱 방송 목록의 각 항목을 클릭 가능한 목록 줄에서 버튼으로 바꿈. 모양은 그대로 유지
- 이유: 목록 줄은 마우스로만 고를 수 있어 키보드(Tab·Enter)나 화면 낭독기 같은 보조기기에서 방송을 고를 수 없었음
- 결과: macOS 접근성 트리에서 방송 항목이 버튼(이름: 상태·제목·방송한 사람·시각)으로 보이고, 접근성 동작으로 눌러 라이브·녹화 재생 확인. API 테스트 8개 통과


### 006-05 build: 데스크톱 클라이언트 OS별 설치 파일 빌드
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-05)
- 작업
  - `desktop/Dioxus.toml`: 번들 식별자(`live.nadri.desktop`)·게시자·분류. 실행 파일 이름을 `nadri`로 정해 앱 이름이 `Nadri.app`·`nadri.exe`가 되게 함
  - `.github/workflows/desktop.yml`: macOS arm64·macOS x64(`.dmg`), Windows x64(NSIS `-setup.exe`)를 빌드. Windows·macOS arm64에서는 클라이언트 테스트도 실행. `desktop-v*` 태그를 올리면 설치 파일과 `SHA256SUMS.txt`를 GitHub Release로 올림. 접속할 서버 주소는 저장소 변수 `NADRI_SERVER_URL`로 바꿀 수 있음
- 이유: Windows 설치 파일은 이 컴퓨터(macOS)에서 만들 수 없어 OS별 빌드 환경에서 만들고, 다운로드 페이지가 받을 수 있는 고정된 파일 이름과 위치(Release)가 필요함
- 결과: 이 컴퓨터에서 `dx bundle`로 `Nadri_0.1.0_aarch64.dmg`(4.3MB)와 `Nadri_0.1.0_x86_64.dmg` 생성. arm64 앱을 실행해 방송 목록 조회, 라이브(연속 2회)·녹화 재생 확인. 워크플로 문법은 actionlint로 검사


### 006-06 feat: 데스크톱 클라이언트 다운로드 페이지
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-06)
- 작업
  - `deploy/oci/download/index.html`: OS별 다운로드 링크(Windows x64 설치 파일, macOS arm64·x64 디스크 이미지), 지원 OS·아키텍처 표, Windows·macOS 설치·실행 방법, 서명하지 않은 앱의 첫 실행 경고(SmartScreen, Gatekeeper)를 넘기는 방법, SHA-256 체크섬 링크. 접속한 OS에 맞는 파일을 강조
  - `Caddyfile`: `/download/`는 다운로드 페이지, `/downloads/...`는 설치 파일로 제공
  - `deploy.sh`: 다운로드 페이지를 함께 올리고, `DESKTOP_RELEASE`(예: `desktop-v0.1.0`)를 주면 GitHub Release의 설치 파일과 체크섬을 받아 VM에 올림
- 이유: 사용자가 공개 주소에서 자기 OS에 맞는 설치 파일을 받아 혼자 설치할 수 있게 하기 위함
- 결과: 배포 구성을 이 컴퓨터에서 띄워 `/download`가 `308`로 `/download/`에 넘어가 `200`, 설치 파일·체크섬 `200`, 없는 파일 `404` 확인. 폭 375px 화면에서 가로 스크롤 없이 카드가 한 줄씩 표시됨


### 006-07 feat: 공개 주소 점검 스크립트
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-07)
- 작업: `deploy/oci/check.sh <도메인>` 추가. DNS A 레코드, HTTP에서 HTTPS로 이동(`308`), 인증서 발급자(Let's Encrypt), `/api/health`·방송 목록·웹 앱·다운로드 페이지·설치 파일 3개와 체크섬 응답을 확인하고 하나라도 실패하면 종료 코드 1
- 이유: 배포 뒤 외부 네트워크에서 도메인·HTTPS·다운로드를 같은 기준으로 반복해 확인하기 위함
- 결과: 다른 공개 사이트로 실행해 실패 항목을 `FAIL`로 표시하고 종료 코드 1로 끝나는 것 확인


### 006-08 fix: Windows 설치 파일에 WebView2 부트스트래퍼만 넣음
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-08)
- 작업: `desktop/Dioxus.toml`에 `webview_install_mode = EmbedBootstrapper`(조용히 설치) 지정. 다운로드 페이지의 Windows 설치 안내를 이 동작에 맞춤
- 이유: 기본 설정이 WebView2 오프라인 설치 파일 전체를 넣어 Windows 설치 파일이 252MB였음(macOS는 4.4MB). 대부분의 Windows 10·11에는 런타임이 이미 있으므로 없을 때만 설치 중에 내려받게 함
- 결과: GitHub Actions에서 세 환경 모두 빌드 성공. Windows 설치 파일 252MB에서 5.1MB로, macOS arm64 4.4MB · x64 4.7MB


### 006-09 fix: 서비스 도메인을 nadri.me 로 맞춤
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-09)
- 작업: 데스크톱 앱의 기본 서버 주소를 `https://nadri.me`로 바꿈. 배포 환경 예시(`NADRI_DOMAIN`), 설치 파일 Release 안내 주소, 점검 스크립트 예시도 같은 도메인으로 맞춤
- 이유: 실제로 등록한 도메인이 `nadri.me`(Cloudflare Registrar)라 설치 파일을 받은 앱이 다른 주소로 접속하지 않게 하기 위함
- 결과: 클라이언트 API 테스트 8개 통과


### 006-10 fix: 메모리 1GB·x86_64 VM 에서도 배포되게 함
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-10)
- 작업: `setup-vm.sh`에 스왑 2GB(재부팅 후에도 유지) 추가. `deploy.sh`가 VM의 CPU 아키텍처(`dpkg --print-architecture`)를 읽어 서버 이미지를 `linux/amd64` 또는 `linux/arm64`로 빌드
- 이유: 도쿄 리전에 A1(arm64) 재고가 없어 무료 대안 `VM.Standard.E2.1.Micro`(x86_64, 메모리 1GB)를 씀. 메모리가 작아 DB·미디어 서버·API·Caddy가 함께 뜰 때 메모리 부족이 생길 수 있고, 이미지 아키텍처가 맞지 않으면 실행되지 않음. 나중에 A1으로 옮겨도 스크립트를 고치지 않아도 됨
- 결과: VM(Ubuntu 24.04.5, x86_64, 952MB)에서 `setup-vm.sh` 실행 결과 Docker 29.1·Compose 2.40 설치, 스왑 2047MB, iptables에 80·443(TCP·UDP)·8189(TCP·UDP) 허용 후 저장. 외부에서 TCP 80·443·8189 응답, UDP 443·8189 도달 확인. 이 컴퓨터에서 `linux/amd64` 서버 이미지 빌드 성공(39MB)


### 006-11 fix: 다운로드 페이지가 Mac 의 칩에 맞는 파일 하나만 강조함
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-11)
- 작업: Mac에서 접속하면 Chrome·Edge는 클라이언트 힌트의 CPU 아키텍처(`arm`/`x86`)로, Safari·Firefox는 WebGL이 알려 주는 그래픽 칩 이름(Apple M 시리즈·Apple GPU는 Apple Silicon, Intel·AMD는 Intel)으로 칩을 판별해 맞는 카드 하나만 강조함. 판별하지 못하면 강조하지 않고 칩 확인 방법 안내를 보게 둠
- 이유: Mac 브라우저의 사용자 에이전트는 Apple Silicon에서도 "Intel Mac OS X"라서, 두 macOS 카드가 모두 "이 컴퓨터에 맞는 파일"로 표시되었음
- 결과: Apple Silicon Mac(M1 Pro)의 브라우저에서 Apple Silicon 카드만 강조됨. 판별 함수에 Chrome arm·x86, Safari "Apple GPU", Firefox "Apple M2", Intel·AMD 그래픽 이름, 알 수 없는 이름을 넣어 각각 Apple Silicon·Intel·강조 없음이 나오는 것 확인


### 006-12 docs: README 6단계 배포·데스크톱 클라이언트와 확인 결과
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-12)
- 작업: README에 6단계 내용 추가
  - 구현 범위, 공개 주소(`https://nadri.me`, 다운로드 페이지, Release)
  - 도메인 등록 정보와 비용(nadri.me, Cloudflare, 최초·갱신 US$16.56/년)
  - OCI VM(도쿄 리전, 잔여 한도, A1 재고 부족으로 E2.1.Micro를 고른 이유와 제약, Ubuntu를 고른 이유)
  - 구성도, DNS·TLS 구성, 배포 환경 변수, 재현 절차, 데스크톱 클라이언트 개발 방법
  - 직접 확인 절차와 결과, 문제 해결
  - 기술 표와 디렉터리 구조에 클라우드 배포·데스크톱 항목
- 이유: 공개 주소와 배포 구성을 다른 사람도 같은 순서로 재현하고, 확인한 OS·아키텍처별 결과를 남기기 위함
- 결과: 문서만 변경. 공개 주소 점검 10개 항목 통과. macOS 27.0.1(arm64)과 Windows 11 64비트(x64)에서 공개 링크로 받은 클라이언트의 설치·목록 조회·녹화·라이브 재생 성공


### 006-13 fix: 휴대폰에서 후면 카메라로 바꾸지 못하던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-13)
- 작업: 라이브 송출 화면에서 카메라를 바꿀 때 켜져 있는 카메라를 먼저 끈 뒤 새 카메라를 요청함. 새 카메라가 열리지 않으면 원래 카메라를 다시 켜서 미리보기가 꺼진 채로 남지 않게 함
- 이유: 휴대폰은 카메라를 한 번에 하나만 열 수 있는데, 전면 카메라를 켠 채로 후면 카메라를 요청해 "다른 앱이 카메라·마이크를 쓰고 있습니다"(`NotReadableError`)로 실패했음
- 결과: 카메라를 한 번에 하나만 열 수 있게 흉내 낸 브라우저 환경에서 같은 오류를 재현한 뒤, 수정 후 전면에서 후면으로 전환 성공, 후면이 열리지 않으면 오류 안내와 함께 전면 미리보기로 돌아옴, 전환을 반복해도 켜진 카메라는 하나, 미리보기를 끄면 모두 꺼짐


### 006-14 docs: README 에 휴대폰 카메라 전환 확인 결과 추가
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-14)
- 작업: README 6단계 확인 결과에 휴대폰 브라우저의 전면·후면 카메라 전환 결과를 추가
- 이유: 배포 후 휴대폰에서 찾은 문제(006-13)와 수정 뒤 확인 결과를 남기기 위함
- 결과: 문서만 변경. 수정본을 배포한 뒤 휴대폰 브라우저에서 `https://nadri.me` 라이브 송출 화면의 카메라 전환 성공(사용자 확인)


### 006-15 fix: 배포할 때 예전 웹 빌드 파일이 함께 올라가지 않게 함
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-15)
- 작업: `deploy.sh`가 웹 앱을 빌드하기 전에 빌드 결과 디렉터리를 비움
- 이유: dx는 빌드 결과 디렉터리에 예전 빌드의 해시 이름 파일(js·wasm)을 남겨 두어, 배포할 때마다 쓰지 않는 파일이 VM에 쌓였음
- 결과: 재배포 후 VM의 웹 앱 파일이 8개에서 현재 빌드의 5개로 줄어듦. 공개 주소 점검 10개 항목 통과, 기존 방송 데이터 유지


### 006-16 chore: 로컬 개발 컨테이너 이름을 nadri-1 로 정리
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/006-16)
- 작업: `docker-compose.yml`에 프로젝트 이름 `nadri-1`을 지정하고 컨테이너 이름을 `nadri-1-postgres`·`nadri-1-mediamtx`·`nadri-1-https`로 바꿈. README의 DB 확인 명령도 같은 이름으로 맞춤
- 이유: 프로젝트 이름이 폴더 이름(`twitch-copy`)에서 자동으로 정해지고 컨테이너는 옛 이름(`streaming-platform-*`)이라, 서비스 이름(나드리)과 맞지 않고 Docker 화면에서 알아보기 어려웠음
- 결과: 기존 개발 DB 볼륨을 `nadri-1_postgres-data`로 옮겨 `nadri-1-postgres`로 띄우고 사용자 7·방송 13·댓글 2건이 그대로인 것 확인


## 7단계: OCI VM 의 단일 노드 K3s 와 자동 확장

### 007-01 feat: 단일 노드 K3s 에 서비스 배포
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-01)
- 작업: K3s 서버 설정(`deploy/oci/k3s-config.yaml`, 내장 Traefik·ServiceLB·local-path·Gateway API CRD 끔, Metrics Server 유지), PostgreSQL·API 서버·Caddy 매니페스트(`deploy/oci/k3s/`)와 kustomization(설정 파일이 바뀐 Pod 만 교체, 비밀 값은 배포 디렉터리의 `.env` 에서 Secret 으로), 배포 디렉터리를 적용하는 `apply.sh`, VM 과 같은 K3s 를 Docker 컨테이너로 띄워 배포하는 `local.sh`, 배포 결과를 바깥에서 점검하는 `verify.sh`
- 이유: 7단계에서 VM 의 서비스를 K3s 로 옮기기 전에, 같은 K3s 버전·설정·매니페스트를 이 컴퓨터에서 먼저 돌려 볼 수 있게 하기 위함. Caddy 는 기존 HTTPS 프록시와 인증서를 그대로 쓰도록 hostPort 80·443 으로 받고, 서버 Service 는 compose 때와 같은 이름(`server`)이라 Caddyfile 을 바꾸지 않음
- 결과: 로컬 K3s v1.37.2 에서 노드 1대, `https://nadri.localhost:8443/api/health` 200 (`verify.sh` 2개 항목 통과)

### 007-02 feat: 준비된 서버 Pod 으로만 요청 보내기
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-02)
- 작업: 서버 Deployment 에 readinessProbe(`GET /api/health`, 3초마다, 2번 실패하면 제외)를 넣고 `verify.sh` 에 점검 항목 추가
- 이유: 막 뜬 Pod 이나 DB 에 닿지 않는 Pod 도 server Service 에 들어가 요청을 받았음
- 결과: 로컬 K3s 에서 `verify.sh` 3개 항목 통과

### 007-03 feat: CPU 사용률에 따라 서버 Pod 수 자동 조절
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-03)
- 작업: `autoscaling/v2` HPA 가 서버 Deployment 를 최소 2·최대 4개, CPU 목표 사용률 50% 로 조절. 서버 컨테이너에 CPU 요청량 100m(제한 500m)을 지정하고, Deployment 에서는 replicas 를 빼서 Pod 수를 HPA 만 정하게 함. `verify.sh` 에 HPA 설정·CPU 지표·replicas 점검 추가
- 이유: HPA 의 CPU 사용률은 요청량 대비 비율이라 요청량이 없으면 사용률을 계산하지 못하고, 배포 설정에 replicas 가 있으면 배포할 때마다 HPA 가 늘려 둔 Pod 수가 되돌아감
- 결과: 로컬 K3s 에서 HPA 가 `cpu: 1%/50%`, Pod 2개로 동작, `kubectl top pods` 로 Pod 별 CPU·메모리 확인, `verify.sh` 6개 항목 통과

### 007-04 fix: API 요청이 서버 Pod 하나로만 가던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-04)
- 작업: Caddy 가 서버로 보내는 연결을 재사용하지 않게 함(`keepalive off`). `verify.sh` 에 요청을 받은 Pod 수가 준비된 Pod 수와 같은지 점검 추가
- 이유: server Service 는 연결 단위로 Pod 을 고르는데 Caddy 가 연결 하나를 계속 재사용해, Pod 이 2개여도 요청이 한 Pod 으로만 가고 HPA 가 새로 띄운 Pod 도 요청을 받지 못했음
- 결과: 로컬 K3s 에서 HTTPS 요청 40번이 준비된 서버 Pod 2개에 모두 나뉨, `verify.sh` 7개 항목 통과

### 007-05 feat: 서버·DB Pod 이 바뀌어도 데이터 유지
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-05)
- 작업: PostgreSQL 데이터(`/var/lib/nadri/postgres`)와 업로드 영상(`/var/lib/nadri/videos`)을 노드 디스크에 두고 Pod 에 붙임. PostgreSQL 은 교체할 때 먼저 내리고 새로 띄움(Recreate). 영상 디렉터리는 서버 컨테이너 사용자에게 넘겨주는 init 컨테이너를 둠. Pod 교체 확인 스크립트 `replace-check.sh` 추가
- 이유: 데이터가 Pod 안에만 있어 DB Pod 이 바뀌면 계정·로그인 세션·방송·댓글·후원 주문이 모두 사라지고, 서버 Pod 이 바뀌면 업로드 영상이 사라졌음
- 결과: 로컬 K3s 에서 확인용 계정·녹화 방송·종료한 라이브·댓글·후원 주문을 만든 뒤 서버 Pod 을 모두 다시 띄우고 DB Pod 을 지워도, 같은 HTTPS 주소에서 로그인 세션·방송 상태·방송 목록·댓글·영상(같은 해시)·후원 주문이 그대로임(`replace-check.sh` 8개 항목 통과)

### 007-06 fix: 배포 직후 점검에서 CPU 지표가 없다고 실패하던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-06)
- 작업: `verify.sh` 가 HPA 의 CPU 사용률을 읽을 때 값이 없으면 5초 간격으로 최대 2분 기다림
- 이유: 새로 뜬 서버 Pod 은 Metrics Server 에 지표가 쌓이기까지 30초~1분 걸려, 배포·Pod 교체 직후에 점검하면 HPA 사용률이 `<unknown>` 이라 실패했음
- 결과: 로컬 K3s 에서 서버 Pod 을 다시 띄운 직후 점검해도 약 30초 뒤 7개 항목 모두 통과

### 007-07 feat: K3s 의 Caddy 가 웹 앱과 다운로드 페이지 제공
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-07)
- 작업: Caddy Pod 에 노드의 `/opt/nadri/site`(웹 앱 빌드·다운로드 페이지)를 읽기 전용으로 붙임. `local.sh` 가 웹 빌드와 다운로드 페이지를 모아 K3s 컨테이너의 같은 경로에 붙이고, `verify.sh` 에 웹 앱·다운로드 페이지 점검 추가
- 이유: K3s 의 Caddy 는 API 만 넘겨주고 웹 앱(`/`)과 다운로드 페이지(`/download/`)는 404 였음
- 결과: 로컬 K3s 에서 `/`·`/download/` 200, `verify.sh` 9개 항목 통과

### 007-08 feat: Caddy Pod 이 바뀌어도 HTTPS 인증서 유지
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-08)
- 작업: Caddy 의 인증서 저장 위치(`/data`)를 노드의 `/var/lib/nadri/caddy` 에 둠. `replace-check.sh` 가 Caddy Pod 도 지우고 교체 전후 인증서 지문을 비교
- 이유: Caddy Pod 이 바뀔 때마다 인증서를 새로 받아, 재시작이 잦으면 Let's Encrypt 발급 횟수 제한에 걸릴 수 있었음
- 결과: 로컬 K3s 에서 서버·DB·Caddy Pod 을 교체한 뒤에도 같은 인증서(같은 SHA-256 지문)를 내고 데이터도 그대로임(`replace-check.sh` 9개 항목 통과)

### 007-09 refactor: 로컬 점검에서 인증서 확인을 끄지 않음
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-09)
- 작업: `local.sh` 가 배포 후 Caddy 내부 루트 인증서를 `target/oci-local/caddy-root.crt` 로 꺼내고, `verify.sh`·`replace-check.sh` 는 인증서 확인을 끄는 대신(`TLS_INSECURE`) 그 루트 인증서를 믿게 함(`CA_FILE`)
- 이유: 라이브 송출 확인에 쓰는 ffmpeg 는 인증서 확인을 끌 수 없어, 로컬 연습 클러스터에서도 인증서를 실제로 확인하는 방식으로 맞추기 위함
- 결과: 로컬 K3s 에서 `CA_FILE` 을 주면 `verify.sh` 9개·`replace-check.sh` 9개 항목 통과, 주지 않으면 HTTPS 점검이 실패함

### 007-10 feat: K3s 에서 라이브 영상 중계
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-10)
- 작업: MediaMTX 를 K3s 에 띄움. 신호·제어(8889·9997)는 `mediamtx` Service 로 서버만 쓰고, 영상(8189 UDP·TCP)은 노드의 hostPort 로 받음. 설정(`mediamtx.yml`)은 ConfigMap, 공인 IP 는 Secret 에서 읽음. 공개 주소로 WHIP 송출을 해 보는 `live-check.sh` 추가
- 이유: K3s 의 서버가 미디어 서버에 닿지 않아 송출 연결이 5XX 로 실패하고, 끊긴 라이브도 자동으로 끝나지 않았음
- 결과: 로컬 K3s 에서 ffmpeg 로 `https://nadri.localhost:8443` 에 WHIP 송출 40초 유지·방송 live, 송출을 멈추면 방송이 자동으로 ended (`live-check.sh` 3개 항목 통과). `verify.sh` 9개·`replace-check.sh` 9개 항목도 통과

### 007-11 fix: 서버 Pod 이 교체되는 동안 일부 요청이 실패하던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-11)
- 작업: 서버 Pod 이 종료 신호를 받기 전에 5초 기다리게 하고(preStop), 처리 중인 요청을 마칠 시간을 30초로 둠. `replace-check.sh` 가 서버 Pod 을 순차 교체하는 동안 방송 목록을 계속 요청해 실패한 응답을 셈
- 이유: 종료되는 Pod 이 Service 목록에서 빠지기 전에 먼저 꺼져, 배포·스케일 인 때 그 Pod 으로 간 요청이 502 로 실패했음(교체 중 49번 중 2번)
- 결과: 로컬 K3s 에서 서버 Pod 순차 교체 중 요청 약 70번이 모두 200 (3번 반복), `replace-check.sh` 10개·`verify.sh` 9개 항목 통과

### 007-12 feat: 부하 도구와 자동 확장·축소 확인
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-12)
- 작업: 공개 주소에 k6 부하를 거는 `load.sh`(5단계 시나리오 `deploy/load.js`: 방송 목록과 상세·댓글을 반복, 실패 1% 이상이면 실패)와, 부하 전·중·후 HPA CPU 사용률·Pod 수를 10초마다 찍고 확장·축소를 판정하는 `scale-check.sh` 추가
- 이유: 부하 조건과 전·중·후 결과를 같은 방법으로 재현하고 기록하기 위함
- 결과: 로컬 K3s 에서 가상 사용자 30명·4분 부하 중 CPU 사용률이 최대 495%/50% 까지 올라 Pod 이 2개에서 4개(최대)로 늘었고, 요청 807,663번 중 실패 0(p95 16.6ms). 부하가 끝나고 1분 안에 사용률이 1% 로 내려간 뒤, 축소 안정화 시간(기본 5분)이 지나 5분 44초 만에 2개로 줄어듦

### 007-13 feat: 최대 Pod 수를 노드 할당 가능 자원 안에서 정함
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-13)
- 작업: K3s 설정에서 K3s 자신(`kube-reserved` CPU 200m·메모리 400Mi)과 OS(`system-reserved` CPU 100m·메모리 200Mi) 몫을 할당 가능 자원에서 뺌. PostgreSQL(100m·128Mi)·MediaMTX(50m·64Mi)·Caddy(50m·64Mi)에 요청량을 지정. `verify.sh` 가 할당 가능 자원에서 서버 외 Pod 의 요청량을 빼고도 서버 Pod 을 최대 수까지 띄울 수 있는지 계산해 점검
- 이유: 서버 외 구성요소에는 요청량이 없고 K3s·OS 몫도 빼지 않아, 최대 Pod 수를 정할 근거가 없고 노드가 실제로 감당할 수 있는지도 확인할 수 없었음
- 결과: 로컬 K3s 에서 할당 가능 CPU 가 10 에서 9700m 으로 줄고, 최대 4개까지 늘어도 할당 가능량 안에 들어감(최대 수를 1000 으로 바꾸면 점검이 넘침으로 실패). `verify.sh` 11개 항목 통과

### 007-14 docs: README 7단계 K3s 구성·최대 Pod 수 산정·로컬 확인 결과
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-14)
- 작업: README 에 7단계 구현 범위, 구성도, 상태를 두는 곳, 최대 Pod 수 산정 근거(A1.Flex 2 OCPU·12GB 기준), 단일 VM 장애의 영향, 로컬 연습 클러스터 재현 절차, 부하 조건과 전·중·후 결과를 추가하고, 메모리 1GB VM 에서 K3s 가 유지되지 않아 OCI VM 적용을 VM 교체 뒤로 미룬 사정을 적음
- 이유: 다른 사람이 같은 순서로 재현하고, 최대 Pod 수를 왜 4개로 정했는지와 VM 한 대 구성의 한계를 알 수 있게 하기 위함
- 결과: 문서만 변경. 로컬 K3s 에서 `verify.sh` 11개·`replace-check.sh` 10개·`live-check.sh` 3개 항목 통과, 부하 중 Pod 2개에서 4개, 부하 종료 5분 44초 뒤 2개. 서버 테스트 141개 통과

### 007-15 feat: OCI VM 에 단일 노드 K3s 설치
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-15)
- 작업: `setup-vm.sh` 를 이 컴퓨터에서 실행하는 방식으로 바꾸고, Docker 대신 K3s v1.37.2 를 설치함(`k3s-config.yaml` 을 올려 `/etc/rancher/k3s/config.yaml` 로 둠). VM 안 iptables 에 80·443·8189 와 K3s Pod 대역(10.42.0.0/16) 허용을 거절 규칙 앞에 넣고 저장 파일에도 남김. 데이터·배포 디렉터리 생성. K3s API 를 SSH 터널로 이 컴퓨터의 kubectl 에 잇는 `kubeconfig.sh` 추가
- 이유: OCI Ubuntu 이미지의 iptables 가 INPUT·FORWARD 끝에서 나머지를 모두 거절해, Pod 와 노드 사이의 요청과 hostPort 로 들어온 요청이 막혔음. K3s API 포트(6443)는 VM 밖으로 열지 않고 SSH 터널로만 씀
- 결과: OCI A1 VM(arm64, 1 OCPU·6GB, Ubuntu 24.04)에서 노드가 약 30초 만에 Ready, Metrics Server 동작, `verify.sh` 노드 수 1

### 007-16 feat: DNS 를 옮기기 전에 새 VM 을 점검
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-16)
- 작업: `verify.sh`·`replace-check.sh`·`load.sh` 가 `RESOLVE=<도메인>:443:<새 VM IP>` 를 받으면 도메인은 그대로 두고 요청만 그 VM 으로 보냄(curl `--resolve`, k6 컨테이너 `--add-host`, 인증서 지문도 그 IP 에서 읽음)
- 이유: 공개 도메인이 아직 예전 VM 을 가리키는 동안 새 VM 을 같은 HTTPS 주소·인증서로 점검하고, 부하가 운영 중인 예전 VM 으로 가지 않게 하기 위함
- 결과: A1 VM 에 `RESOLVE` 로 부하를 보냈을 때 예전 VM 의 Caddy 로그는 늘지 않고 새 VM 이 요청 228번을 처리함

### 007-17 feat: OCI VM 배포를 K3s 로 전환
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-17)
- 작업: `deploy.sh` 가 매니페스트·설정(`k3s/`, `kustomization.yaml`, `Caddyfile`, `mediamtx.yml`)을 VM 의 `/opt/nadri` 로 올리고, 서버 이미지를 K3s 의 containerd 에 넣은 뒤 `apply.sh` 로 적용함. 마지막 상태 확인은 DNS 와 상관없이 `.env` 의 공인 IP 로 함. Docker Compose 구성(`compose.yml`)과 `.env` 의 `SERVER_TAG` 를 없앰
- 이유: 7단계부터 VM 의 서비스를 K3s 에서 운영하기 위함. 서버 이미지 태그는 이제 kustomization 이 정함
- 결과: A1 VM 에 배포 완료, `RESOLVE` 로 새 VM 을 점검해 `verify.sh` 노드·HTTPS·웹 앱·다운로드·readinessProbe·요청 분산·HPA 항목 통과

### 007-18 fix: 1 OCPU VM 에서 최대 Pod 수가 노드에 들어가지 않던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-18)
- 작업: A1(1 OCPU·6GB)에서 잰 값으로 K3s 예약량을 `kube-reserved` CPU 100m·메모리 700Mi, `system-reserved` CPU 100m·메모리 300Mi 로 바꿈. 서버 컨테이너의 CPU 제한을 500m 에서 250m 으로 낮춤
- 이유: 2코어를 가정한 예약량(CPU 300m)으로는 할당 가능 CPU 가 700m 이었음. 서버 외 요청량 400m 를 빼면 서버 Pod 이 3개까지만 들어가 최대 4개가 넘쳤음(`verify.sh`: CPU -100m). 대기 중 노드 전체 CPU 는 약 30m 였고, 메모리는 k3s 서버 약 470MB + containerd 약 185MB 로 예전 예약량(400Mi)보다 컸음. CPU 가 1코어라 제한 500m 이면 Pod 2개로 이미 코어를 다 써서 4개로 늘려도 쓸 수 있는 CPU 가 늘지 않았음
- 결과: A1 VM 의 할당 가능 CPU 800m, 최대 4개까지 할당 가능량 안에 들어감. `verify.sh` 11개 항목 통과

### 007-19 fix: 공개 주소 라이브 확인에서 ffmpeg 가 인증서 확인에 실패하던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-19)
- 작업: `live-check.sh` 가 `CA_FILE` 이 있을 때만 ffmpeg 에 `SSL_CERT_FILE` 을 넘김
- 이유: `CA_FILE` 이 없으면 `SSL_CERT_FILE` 을 빈 값으로 넘겨, OpenSSL 이 믿을 인증서가 하나도 없어 공개 주소의 Let's Encrypt 인증서도 확인에 실패했음(`certificate verify failed`)
- 결과: `https://nadri.me` 에서 ffmpeg WHIP 송출 40초 유지·방송 live, 송출을 멈추면 자동 ended

### 007-20 feat: 라이브 확인이 끝나면 확인용 방송 삭제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-20)
- 작업: `live-check.sh` 가 마지막에 확인용 방송을 지우고, 지운 뒤 조회가 404 인지 점검
- 이유: 운영 중인 공개 주소에서 확인하면 "송출 확인" 방송이 공개 방송 목록에 남았음
- 결과: `https://nadri.me` 에서 `live-check.sh` 4개 항목 통과, 확인 후 방송 목록은 기존 방송 3개 그대로

### 007-21 docs: README 7단계 OCI A1 이전·배포 절차·VM 확인 결과
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/007-21)
- 작업: README 7단계에 운영 VM(A1.Flex, arm64, 1 OCPU·6GB) 정보, VM 배포 재현 절차(`setup-vm.sh`, `.env`, `deploy.sh`, `kubeconfig.sh`, 점검 순), E2.1.Micro 에서 A1 로 옮긴 순서, A1 기준 최대 Pod 수 산정 근거, 공개 주소 확인 결과와 부하 전·중·후 기록을 추가. 6단계의 VM·배포 절차에는 7단계로 옮겼다는 안내를 붙임
- 이유: 공개 주소가 A1 의 K3s 로 옮겨 가 실제 운영 환경 기준으로 재현 절차와 결과를 남기기 위함
- 결과: 문서만 변경. `https://nadri.me` 에서 공개 주소 점검 10개, `verify.sh` 11개, `live-check.sh` 4개 항목 통과, 이전 전 A1 에서 `replace-check.sh` 10개 항목 통과, 부하(가상 사용자 30명·4분, 요청 114,366번 실패 0) 중 Pod 2개에서 4개, 부하 종료 5분 26초 뒤 2개

## 8단계: 코드 정리

### 008-01 fix: 데스크톱 앱이 방송 시각을 UTC 로 보여 주던 문제
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-01)
- 작업: 데스크톱 앱의 방송 목록·플레이어에 보이는 시각을 RFC 3339 로 읽어 컴퓨터의 현지 시간대로 바꿔 보여 줌(`chrono`). 읽을 수 없는 값은 그대로 보여 줌
- 이유: 서버는 시각을 UTC(`+00:00`)로 주는데, 앱이 문자열 앞부분만 잘라 보여 줘 한국에서는 9시간 이르게 보였음. 웹은 이미 브라우저 시간대로 바꿔 보여 주고 있었음
- 결과: 시간대 변환 단위 테스트 1개 추가. 데스크톱 단위 1 · API 8, 서버 단위 35 · 녹화 API 20 · 인증 11 · 댓글 12 · 후원 31 · 라이브 20 · 스케일링 4 모두 통과. 웹 WASM 빌드 확인

### 008-02 refactor: 입력 제한값을 shared 로 모아 서버와 웹이 함께 쓰기
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-02)
- 작업: 아이디(3~20자)·비밀번호(8~64자) 길이, 제목(100자)·댓글(500자) 길이, 후원 금액(1,000~1,000,000원) 범위를 `shared` 상수로 옮김. 서버 검사·DB 열 길이와 웹 화면의 `maxlength`·금액 입력 범위·안내 문구가 같은 상수를 씀
- 이유: 같은 값이 서버와 웹에 따로 적혀 있어, 한쪽만 바꾸면 화면 안내와 서버 검사가 어긋날 수 있었음
- 결과: 값은 그대로. 서버 단위 35 · 녹화 API 20 · 인증 11 · 댓글 12 · 후원 31 · 라이브 20 · 스케일링 4, 데스크톱 9 모두 통과. 웹 WASM 빌드 확인. 로컬 웹에서 회원가입 안내(3~20자, 8~64자), 댓글 입력 500자 제한, 후원 금액 입력 범위와 안내(1,000원 ~ 1,000,000원)가 같은 값으로 나오는 것 확인

### 008-03 refactor: API 주소를 shared 로 모으고 웹 API 호출 방식 통일
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-03)
- 작업: `shared` 에 방송 목록·상세(`broadcast_url`)·라이브 시작·회원가입·로그인·로그아웃·내 정보 주소를 추가. 서버의 `Location` 헤더, 웹·데스크톱의 API 호출이 이 주소를 씀. 웹의 API 호출은 모두 `send` 헬퍼 하나를 거침
- 이유: 댓글·후원·라이브 주소만 `shared` 함수를 쓰고 나머지는 여러 곳에 문자열로 적혀 있었음. 웹 API 호출도 헬퍼를 쓰는 곳과 직접 보내는 곳이 섞여 있었음
- 결과: 방송 주소 단위 테스트 1개 추가. shared 1, 서버 단위 35 · 녹화 API 20(`Location` 헤더 포함) · 인증 11 · 댓글 12 · 후원 31 · 라이브 20 · 스케일링 4, 데스크톱 9 모두 통과. 웹 WASM 빌드 확인. 로컬 웹에서 회원가입·로그인·방송 상세·댓글 작성이 동작하는 것 확인

### 008-04 refactor: 결제 승인 완료 판단을 Payment::is_done 으로 모으기
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-04)
- 작업: 결제 객체에 승인 완료(`DONE`) 여부를 알려 주는 `Payment::is_done` 을 추가하고, 후원 확정 검증·승인 거절 뒤 재조회·결제 통지가 이를 씀
- 이유: 같은 판단을 세 곳에서 문자열 `"DONE"` 과 직접 비교하고 있어, 기준이 바뀌면 한 곳을 빠뜨릴 수 있었음
- 결과: 승인 완료 판단 단위 테스트 1개 추가. 서버 단위 36 · 녹화 API 20 · 인증 11 · 댓글 12 · 후원 31(승인·재조회·통지 포함) · 라이브 20 · 스케일링 4, shared 1, 데스크톱 9 모두 통과

### 008-05 refactor: 서버 오류 변환과 목록 응답 정리
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-05)
- 작업: 댓글 목록·후원 내역에서 작성자·후원자·승인 시각이 없으면 항목을 빼던 것을 `expect` 로 바꿈. 방송·후원 오류를 HTTP 응답으로 바꾸는 곳의 와일드카드를 오류 종류 나열로 바꾸고, 후원·결제 오류 변환을 다른 변환과 같은 자리로 옮김. 결제 클라이언트의 `impl` 블록을 하나로 합침
- 이유: 항상 있어야 하는 값이 없을 때 목록에서 조용히 빠지면 후원 합계·건수가 어긋나도 드러나지 않음. 와일드카드는 새 오류가 생겨도 400 으로 처리돼 컴파일러가 알려 주지 못함
- 결과: 응답은 그대로. 서버 단위 36 · 녹화 API 20 · 인증 11 · 댓글 12 · 후원 31 · 라이브 20 · 스케일링 4, shared 1, 데스크톱 9 모두 통과

### 008-06 refactor: 웹 브라우저 호출 헬퍼 정리
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-06)
- 작업: JS 값 헬퍼(라이브의 `js_str`, 후원의 `js`)와 확인 창(`confirm`, 댓글 모듈 안에 있었음)을 `browser.rs` 로 모음. 결제하기 버튼도 결제 UI 그리기와 같은 `call_payment` 로 결제 JS 를 부름. 라이브 플레이어는 종료만 알리고 방송 정보는 넘기지 않음(받는 쪽이 다시 불러옴)
- 이유: 같은 일을 하는 헬퍼가 여러 곳에 흩어져 있었고, 넘긴 값을 받는 쪽이 쓰지 않았음
- 결과: 웹 WASM 빌드 경고 없음. 서버·shared·데스크톱 테스트 모두 통과(서버 단위 36 · API 98, shared 1, 데스크톱 9). 로컬 웹에서 댓글 작성 후 목록 갱신, 후원 주문서 영역 표시 확인

### 008-07 chore: 웹 화면과 README 의 서비스 이름을 나드리로
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-07)
- 작업: 웹 헤더 로고, 브라우저 탭 제목(`Dioxus.toml`), README 제목을 `streaming-platform` 에서 나드리로 바꿈
- 이유: 데스크톱 앱과 도메인은 이미 나드리인데 웹 화면과 README 만 처음 저장소 이름으로 나왔음
- 결과: 로컬 웹에서 헤더 로고와 탭 제목이 나드리로 나오는 것 확인. 서버·shared·데스크톱 테스트 모두 통과, 웹 WASM 빌드 확인

### 008-08 chore: 데스크톱 앱 0.1.1
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-08)
- 작업: 데스크톱 앱 버전을 0.1.1 로 올림(`desktop/Cargo.toml`, 나머지 크레이트는 0.1.0 그대로). README 의 설치 파일 Release 링크를 `desktop-v0.1.1` 로 바꿈
- 이유: 008-01 의 방송 시각 수정을 설치 파일로 내보내기 위함. 버전을 올리지 않으면 새 설치 파일도 0.1.0 으로 표시됨
- 결과: 데스크톱 테스트 9개 통과

### 008-09 docs: README 와 작업내역 문장 다듬기
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-09)
- 작업: README 의 엠대시와 여러 원인을 한 문장에 몰아 쓴 곳을 나누고, 본문의 화살표를 문장으로 풀어 씀. 작업내역의 작업·이유·결과 줄도 같은 기준으로 고침. 항목 제목은 커밋 제목과 같게 그대로 둠
- 이유: 화살표로 이은 줄과 긴 문장은 순서와 인과를 다시 읽어야 알 수 있었음
- 결과: 문서만 변경. 내용과 수치는 그대로

### 008-10 docs: 서비스 소개 문장 정리
- [링크](https://github.com/Newtypeman-1/streaming-platform-1/commit/008-10)
- 작업: README 첫 문단과 권한 설명, 작업내역 첫머리의 소개 문장을 나드리 자체 설명으로 고침
- 이유: 소개 문장이 다른 서비스를 기준으로 나드리를 설명하고 있었음
- 결과: 문서만 변경
