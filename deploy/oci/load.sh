#!/usr/bin/env bash
# 공개 주소의 API 에 부하를 건다(k6, Docker). 시나리오는 5단계와 같은 deploy/load.js:
# 가상 사용자마다 방송 목록 → 방송 하나의 상세·댓글을 쉬지 않고 반복한다. 실패한 요청이 1% 이상이면 0 이 아닌 값으로 끝난다.
#   deploy/oci/load.sh https://nadri.me                  # 가상 사용자 30명, 4분
#   VUS=50 DURATION=3m deploy/oci/load.sh https://nadri.me
# 로컬 연습 클러스터(https://nadri.localhost:8443)는 CA_FILE 의 루트 인증서를 믿고, 이 컴퓨터의 8443 포트로 보낸다.
set -euo pipefail
cd "$(dirname "$0")/.."

BASE=${1:?사용법: deploy/oci/load.sh <https://도메인>}
host=${BASE#https://}; host=${host%%[:/]*}
args=()
[[ $host == *localhost ]] && args+=(--add-host "$host:host-gateway")
# DNS 를 옮기기 전 새 VM 에 보낼 때: RESOLVE=<도메인>:443:<새 VM IP>
[ -n "${RESOLVE:-}" ] && args+=(--add-host "$host:${RESOLVE##*:}")
# k6 는 Go 프로그램이라 SSL_CERT_FILE 의 인증서를 믿는다
[ -n "${CA_FILE:-}" ] && args+=(-v "$CA_FILE:/ca.crt:ro" -e SSL_CERT_FILE=/ca.crt)

# 바깥에서는 TLS 연결을 재사용한다. 요청마다 새로 연결하면 VM 의 CPU 를 서버 Pod 보다 Caddy 의 TLS 처리가 먼저 쓴다.
# 서버 Pod 으로 나누는 일은 Caddy → server Service 구간이 한다(Caddyfile 의 keepalive off).
docker run --rm -i "${args[@]}" \
  -e VUS="${VUS:-30}" -e DURATION="${DURATION:-4m}" -e BASE_URL="$BASE" \
  grafana/k6:1.4.2 run --quiet --no-connection-reuse=false - < load.js
