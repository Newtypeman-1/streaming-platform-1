#!/usr/bin/env bash
# K3s 에 배포한 서비스를 바깥에서 확인한다. kubectl 은 KUBECONFIG 가 가리키는 클러스터를 본다.
#   deploy/oci/verify.sh https://nadri.me
# 모두 통과하면 0, 하나라도 실패하면 1 로 끝난다.
set -uo pipefail

BASE=${1:?사용법: deploy/oci/verify.sh <https://도메인>}
failed=0

check() { # 이름 기대값 실제값
  if [ "$2" = "$3" ]; then echo "  ok   $1: $3"; else echo "  FAIL $1: 기대 $2, 실제 $3"; failed=1; fi
}

# 로컬 연습 클러스터는 Caddy 내부 인증서를 쓰므로 TLS_INSECURE=1 로 인증서 확인을 끈다
CURL=(curl -s ${TLS_INSECURE:+-k})
status() { "${CURL[@]}" -o /dev/null -w '%{http_code}' "$@"; }

echo "[$BASE]"
check "노드 수" 1 "$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')"
check "상태 확인 /api/health" 200 "$(status "$BASE/api/health")"
server() { kubectl get deployment nadri-server -o jsonpath="{.spec.template.spec.containers[0].$1}" 2>/dev/null; }
check "서버 준비 확인(readinessProbe)" /api/health "$(server readinessProbe.httpGet.path)"

exit $failed
