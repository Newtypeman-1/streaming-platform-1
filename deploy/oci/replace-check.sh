#!/usr/bin/env bash
# 서버·DB·Caddy Pod 을 교체해도 로그인 세션·업로드 영상·방송 상태·댓글·후원 주문과 HTTPS 인증서가 남는지
# 같은 HTTPS 주소로 확인한다. 확인용 계정 두 개와 방송·댓글·후원 주문을 새로 만든 뒤,
# 서버 Pod 을 모두 다시 띄우고 DB·Caddy Pod 을 지운다.
# kubectl 은 KUBECONFIG 가 가리키는 클러스터를 쓴다. 로컬 연습 클러스터는 CA_FILE=target/oci-local/caddy-root.crt.
#   deploy/oci/replace-check.sh https://nadri.me
# 모두 통과하면 0, 하나라도 실패하면 1 로 끝난다.
set -uo pipefail

BASE=${1:?사용법: deploy/oci/replace-check.sh <https://도메인>}
# DNS 를 옮기기 전 새 VM 을 점검할 때는 RESOLVE=<도메인>:443:<새 VM IP> 로 그 VM 에 보낸다(curl --resolve)
CURL=(curl -s ${CA_FILE:+--cacert "$CA_FILE"} ${RESOLVE:+--resolve "$RESOLVE"})
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
failed=0

check() { # 이름 기대값 실제값
  if [ "$2" = "$3" ]; then echo "  ok   $1: $3"; else echo "  FAIL $1: 기대 $2, 실제 $3"; failed=1; fi
}
as() { local who=$1; shift; "${CURL[@]}" -b "$WORK/$who" -c "$WORK/$who" "$@"; }
json() { as "$1" -H 'Content-Type: application/json' -d "$3" "$BASE$2"; }
certificate() { # 이 주소가 내는 인증서의 지문
  local host=${BASE#https://} name port
  name=${host%%:*} port=${host##*:}
  [ "$port" = "$host" ] && port=443
  # *.localhost 는 이 컴퓨터(로컬 연습 클러스터)
  [[ $name == *localhost ]] && host=127.0.0.1:$port || host=$name:$port
  [ -n "${RESOLVE:-}" ] && host=${RESOLVE##*:}:$port
  echo | openssl s_client -connect "$host" -servername "$name" 2>/dev/null \
    | openssl x509 -noout -fingerprint -sha256 2>/dev/null | cut -d= -f2
}
# 종료 중인(Terminating) Pod 은 뺀다
server_pods() {
  kubectl get pods -l app=nadri-server -o json \
    | jq -r '.items[] | select(.metadata.deletionTimestamp == null) | .metadata.name' | sort
}

# 1. 확인용 데이터
stamp=$(date +%s)
owner=rc${stamp}o viewer=rc${stamp}v
json owner /api/auth/signup "{\"username\":\"$owner\",\"password\":\"check-$stamp\"}" >/dev/null
json viewer /api/auth/signup "{\"username\":\"$viewer\",\"password\":\"check-$stamp\"}" >/dev/null
ffmpeg -loglevel error -f lavfi -i testsrc=duration=1:size=160x120:rate=10 -pix_fmt yuv420p "$WORK/video.mp4"
recorded=$(as owner -F title=교체확인 -F "video=@$WORK/video.mp4;type=video/mp4" "$BASE/api/broadcasts" | jq -r .id)
live=$(json owner /api/broadcasts/live '{"title":"교체확인 라이브"}' | jq -r .broadcast.id)
as owner -X POST "$BASE/api/broadcasts/$live/end" >/dev/null
comment="교체 전에 쓴 댓글 $stamp"
json viewer "/api/broadcasts/$recorded/comments" "{\"body\":\"$comment\"}" >/dev/null
order=$(json viewer "/api/broadcasts/$recorded/donations" '{"amount":1000}' | jq -r .orderId)
video_before=$(as viewer "$BASE/api/broadcasts/$recorded/video" | shasum | cut -c1-12)
certificate_before=$(certificate)
echo "[$BASE] 방송 $recorded(녹화)·$live(라이브 종료), 후원 주문 $order"

# 2. 서버 Pod 을 모두 다시 띄운다(배포와 같은 순차 교체). 그동안 방송 목록을 계속 요청해 실패한 응답을 센다.
before=$(server_pods)
while :; do "${CURL[@]}" -o /dev/null -w '%{http_code}\n' "$BASE/api/broadcasts"; sleep 0.1; done > "$WORK/codes" &
requests=$!
kubectl rollout restart deployment/nadri-server >/dev/null
kubectl rollout status deployment/nadri-server --timeout=300s >/dev/null
sleep 5
kill "$requests"; wait "$requests" 2>/dev/null
check "서버 Pod 교체 중 실패한 요청($(grep -c . "$WORK/codes")번 중)" 0 "$(grep -vc '^200$' "$WORK/codes")"

# 3. DB·Caddy Pod 지우기(이 동안은 서비스가 잠시 멈춘다)
kubectl delete pod -l 'app in (postgres, caddy)' --wait=true >/dev/null
kubectl rollout status deployment/postgres --timeout=300s >/dev/null
kubectl rollout status deployment/caddy --timeout=300s >/dev/null
kubectl rollout status deployment/nadri-server --timeout=300s >/dev/null
until [ "$("${CURL[@]}" -o /dev/null -w '%{http_code}' "$BASE/api/health")" = 200 ]; do sleep 2; done
check "서버 Pod 이 모두 바뀜" 0 "$(comm -12 <(echo "$before") <(server_pods) | grep -c .)"

# 4. 같은 주소로 다시 읽기
check "로그인 세션(/api/auth/me)" "$owner" "$(as owner "$BASE/api/auth/me" | jq -r .username)"
check "녹화 방송 상태" recorded "$(as viewer "$BASE/api/broadcasts/$recorded" | jq -r .status)"
check "라이브 방송 상태" ended "$(as viewer "$BASE/api/broadcasts/$live" | jq -r .status)"
check "방송 목록에 있음" 2 "$(as viewer "$BASE/api/broadcasts" | jq "[.[] | select(.id == $recorded or .id == $live)] | length")"
check "댓글" "$comment" "$(as viewer "$BASE/api/broadcasts/$recorded/comments" | jq -r '.[0].body')"
check "업로드 영상" "$video_before" "$(as viewer "$BASE/api/broadcasts/$recorded/video" | shasum | cut -c1-12)"
check "HTTPS 인증서(다시 받지 않음)" "$certificate_before" "$(certificate)"
check "후원 주문" "$order" "$(json viewer "/api/donations/$order/fail" '{"code":"REPLACE_CHECK","message":"교체 확인용 주문"}' | jq -r .orderId)"

exit $failed
