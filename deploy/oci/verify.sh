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

# 로컬 연습 클러스터는 Caddy 내부 인증서를 쓰므로 CA_FILE=target/oci-local/caddy-root.crt 로 그 루트 인증서를 믿게 한다
CURL=(curl -s ${CA_FILE:+--cacert "$CA_FILE"})
status() { "${CURL[@]}" -o /dev/null -w '%{http_code}' "$@"; }

echo "[$BASE]"
check "노드 수" 1 "$(kubectl get nodes --no-headers 2>/dev/null | wc -l | tr -d ' ')"
check "상태 확인 /api/health" 200 "$(status "$BASE/api/health")"
check "웹 앱 /" 200 "$(status "$BASE/")"
check "다운로드 페이지 /download/" 200 "$(status "$BASE/download/")"
server() { kubectl get deployment nadri-server -o jsonpath="{.spec.template.spec.containers[0].$1}" 2>/dev/null; }
check "서버 준비 확인(readinessProbe)" /api/health "$(server readinessProbe.httpGet.path)"
# 요청마다 새로 연결해 응답한 Pod(X-Instance)을 모은다. 준비된 Pod 모두가 받아야 한다.
ready=$(kubectl get deployment nadri-server -o jsonpath='{.status.readyReplicas}' 2>/dev/null)
answered=$(for _ in $(seq 40); do "${CURL[@]}" -o /dev/null -w '%header{x-instance}\n' "$BASE/api/health"; done | sort -u | grep -c .)
check "요청을 받은 서버 Pod 수(준비된 Pod 수)" "${ready:-?}" "$answered"

hpa() { kubectl get horizontalpodautoscalers.v2.autoscaling nadri-server -o jsonpath="$1" 2>/dev/null; }
check "HPA(autoscaling/v2) 대상·최소~최대·CPU 목표" "Deployment/nadri-server 2~4 cpu 50%" \
  "$(hpa '{.spec.scaleTargetRef.kind}/{.spec.scaleTargetRef.name} {.spec.minReplicas}~{.spec.maxReplicas} {.spec.metrics[0].resource.name} {.spec.metrics[0].resource.target.averageUtilization}%')"
# HPA 의 사용률은 컨테이너 CPU 요청량 대비라 요청량이 없으면 계산하지 못한다
# 새로 뜬 Pod 은 지표가 쌓일 때까지 30초~1분 걸리므로 배포 직후에는 최대 2분 기다린다
for _ in $(seq 24); do
  cpu=$(hpa '{.status.currentMetrics[0].resource.current.averageUtilization}')
  [ -n "$cpu" ] && break
  sleep 5
done
# 배포 설정에 replicas 가 있으면 배포할 때마다 HPA 가 늘려 둔 Pod 수가 그 값으로 되돌아간다
applied=$(kubectl get deployment nadri-server -o jsonpath='{.metadata.annotations.kubectl\.kubernetes\.io/last-applied-configuration}' 2>/dev/null)
check "Pod 수는 HPA 만 정함(배포 설정에 replicas 없음)" 없음 "$(jq -r '.spec.replicas // "없음"' <<<"${applied:-{\}}")"
check "HPA 가 읽은 CPU 사용률" 숫자 "$([[ $cpu =~ ^[0-9]+$ ]] && echo 숫자 || echo "없음(${cpu})")"

exit $failed
