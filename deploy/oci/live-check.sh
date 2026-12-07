#!/usr/bin/env bash
# 공개 주소로 라이브를 송출해 영상 중계(MediaMTX)까지 이어지는지 확인한다.
# 확인용 계정으로 라이브를 시작하고 ffmpeg 로 WHIP 송출(신호는 HTTPS, 영상은 8189)을 한 뒤,
#   - 송출하는 동안 연결이 유지되고 방송이 live 인지
#   - 송출을 멈추면 서버가 미디어 서버 상태를 보고 방송을 자동으로 끝내는지(ended)
# 를 본다. 준비물: ffmpeg(whip 지원), jq. 로컬 연습 클러스터는 CA_FILE=target/oci-local/caddy-root.crt.
#   deploy/oci/live-check.sh https://nadri.me
set -uo pipefail

BASE=${1:?사용법: deploy/oci/live-check.sh <https://도메인>}
CURL=(curl -s ${CA_FILE:+--cacert "$CA_FILE"})
WORK=$(mktemp -d)
FFMPEG=
trap '[ -n "$FFMPEG" ] && kill "$FFMPEG" 2>/dev/null; rm -rf "$WORK"' EXIT
failed=0

check() { # 이름 기대값 실제값
  if [ "$2" = "$3" ]; then echo "  ok   $1: $3"; else echo "  FAIL $1: 기대 $2, 실제 $3"; failed=1; fi
}
api() { "${CURL[@]}" -b "$WORK/cookie" -c "$WORK/cookie" -H 'Content-Type: application/json' "$@"; }
status_of() { api "$BASE/api/broadcasts/$1" | jq -r .status; }

stamp=$(date +%s)
api -d "{\"username\":\"lc${stamp}\",\"password\":\"check-$stamp\"}" "$BASE/api/auth/signup" >/dev/null
started=$(api -d '{"title":"송출 확인"}' "$BASE/api/broadcasts/live")
id=$(jq -r .broadcast.id <<<"$started") key=$(jq -r .streamKey <<<"$started")
echo "[$BASE] 라이브 방송 $id"

# 서버는 시작 후 30초 안에 영상이 들어오지 않거나 끊긴 라이브를 끝낸다. 그보다 길게(40초) 송출한다.
# ffmpeg 의 WHIP 요청은 인증서 확인 옵션을 받지 않아, CA_FILE 이 있을 때만 OpenSSL 의 기본 인증서 파일(SSL_CERT_FILE)로 넘긴다
env ${CA_FILE:+SSL_CERT_FILE="$CA_FILE"} ffmpeg -loglevel error -re -f lavfi -i testsrc=size=320x240:rate=15 -f lavfi -i sine=frequency=440 \
  -c:v libx264 -profile:v baseline -pix_fmt yuv420p -bf 0 -g 15 -tune zerolatency \
  -c:a libopus -ar 48000 -ac 2 \
  -authorization "$key" -f whip "$BASE/api/broadcasts/$id/whip" 2>"$WORK/ffmpeg.log" &
FFMPEG=$!
sleep 40
check "송출 연결 유지(40초)" 송출중 "$(kill -0 "$FFMPEG" 2>/dev/null && echo 송출중 || echo "끊김: $(grep -m1 -oE "Server returned.*|certificate verify failed" "$WORK/ffmpeg.log")")"
check "송출 중 방송 상태" live "$(status_of "$id")"

kill "$FFMPEG" 2>/dev/null; wait "$FFMPEG" 2>/dev/null; FFMPEG=
for _ in $(seq 24); do [ "$(status_of "$id")" = ended ] && break; sleep 5; done
check "송출을 멈추면 자동 종료" ended "$(status_of "$id")"

# 공개 방송 목록에 남지 않게 확인용 방송을 지운다
api -X DELETE -o /dev/null "$BASE/api/broadcasts/$id"
check "확인용 방송 정리(지운 뒤 조회)" 404 "$(api -o /dev/null -w '%{http_code}' "$BASE/api/broadcasts/$id")"

exit $failed
