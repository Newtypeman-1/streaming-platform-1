#!/usr/bin/env bash
# 공개 주소에 부하를 걸어 HPA 가 서버 Pod 을 늘리고, 부하가 끝나면 최소 수로 다시 줄이는지 확인한다.
# 부하 전·중·후의 HPA CPU 사용률과 Pod 수를 10초마다 찍는다. kubectl 은 KUBECONFIG 가 가리키는 클러스터를 쓴다.
#   deploy/oci/scale-check.sh https://nadri.me
# 부하 크기는 load.sh 와 같다(VUS, DURATION). 줄어드는 데는 기본 축소 안정화 시간(5분)이 걸린다.
set -uo pipefail

BASE=${1:?사용법: deploy/oci/scale-check.sh <https://도메인>}
WORK=$(mktemp -d)
LOAD=
trap '[ -n "$LOAD" ] && kill "$LOAD" 2>/dev/null; rm -rf "$WORK"' EXIT
failed=0

check() { # 이름 기대값 실제값
  if [ "$2" = "$3" ]; then echo "  ok   $1: $3"; else echo "  FAIL $1: 기대 $2, 실제 $3"; failed=1; fi
}
replicas() { kubectl get deployment nadri-server -o jsonpath='{.spec.replicas}'; }
row() { # 단계
  local cpu ready pods
  cpu=$(kubectl get hpa nadri-server -o jsonpath='{.status.currentMetrics[0].resource.current.averageUtilization}')
  ready=$(kubectl get deployment nadri-server -o jsonpath='{.status.readyReplicas}')
  pods=$(kubectl get pods -l app=nadri-server --no-headers | awk '{print $3}' | sort | uniq -c | awk '{printf "%s:%s ", $2, $1}')
  printf '%s  %-6s %-10s %-8s %-6s %s\n' "$(date +%H:%M:%S)" "$1" "${cpu:-?}%/$target%" "$(replicas)" "${ready:-0}" "$pods"
}

min=$(kubectl get hpa nadri-server -o jsonpath='{.spec.minReplicas}')
target=$(kubectl get hpa nadri-server -o jsonpath='{.spec.metrics[0].resource.target.averageUtilization}')
echo "[$BASE] HPA 최소 $min · CPU 목표 $target%"
printf '%-8s  %-6s %-10s %-8s %-6s %s\n' 시각 단계 CPU 원하는수 준비 Pod상태
row 전

"$(dirname "$0")/load.sh" "$BASE" > "$WORK/k6.log" 2>&1 &
LOAD=$!
peak=$min
while kill -0 "$LOAD" 2>/dev/null; do
  sleep 10
  row 부하
  now=$(replicas)
  [ "${now:-0}" -gt "$peak" ] && peak=$now
done
wait "$LOAD"; k6=$?; LOAD=
grep -E 'http_reqs|http_req_failed|http_req_duration' "$WORK/k6.log" | sed 's/^ */  k6 /'
check "부하 중 실패한 요청 1% 미만(k6)" 통과 "$([ "$k6" = 0 ] && echo 통과 || echo "실패(종료 코드 $k6)")"
check "부하 중 Pod 이 최소($min개)보다 늘어남" 늘어남 "$([ "$peak" -gt "$min" ] && echo 늘어남 || echo "그대로($peak개)")"

# 부하가 끝난 뒤 최소 수로 줄 때까지(최대 15분)
stopped=$(date +%s)
until [ "$(replicas)" = "$min" ] || [ $(($(date +%s) - stopped)) -gt 900 ]; do
  sleep 10
  row 후
done
elapsed=$(($(date +%s) - stopped))
check "부하가 끝나고 $((elapsed / 60))분 $((elapsed % 60))초 뒤 Pod 수" "$min" "$(replicas)"
echo "  부하 중 최대 Pod 수: $peak"

exit $failed
