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
# DNS 를 옮기기 전 새 VM 을 점검할 때는 RESOLVE=<도메인>:443:<새 VM IP> 로 그 VM 에 보낸다(curl --resolve)
CURL=(curl -s ${CA_FILE:+--cacert "$CA_FILE"} ${RESOLVE:+--resolve "$RESOLVE"})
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
# 배포 설정에 replicas 가 있으면 배포할 때마다 HPA 가 늘려 둔 Pod 수가 그 값으로 되돌아간다
applied=$(kubectl get deployment nadri-server -o jsonpath='{.metadata.annotations.kubectl\.kubernetes\.io/last-applied-configuration}' 2>/dev/null)
check "Pod 수는 HPA 만 정함(배포 설정에 replicas 없음)" 없음 "$(jq -r '.spec.replicas // "없음"' <<<"${applied:-{\}}")"
# HPA 의 사용률은 컨테이너 CPU 요청량 대비라 요청량이 없으면 계산하지 못한다
# 새로 뜬 Pod 은 지표가 쌓일 때까지 30초~1분 걸리므로 배포 직후에는 최대 2분 기다린다
for _ in $(seq 24); do
  cpu=$(hpa '{.status.currentMetrics[0].resource.current.averageUtilization}')
  [ -n "$cpu" ] && break
  sleep 5
done
check "HPA 가 읽은 CPU 사용률" 숫자 "$([[ $cpu =~ ^[0-9]+$ ]] && echo 숫자 || echo "없음(${cpu})")"

# 최대 Pod 수 산정: 노드 할당 가능량(K3s·OS 몫을 뺀 것)에서 서버 외 Pod 의 요청량을 빼고 남은 만큼만 서버 Pod 을 늘릴 수 있다
node=$(kubectl get nodes -o json 2>/dev/null)
check "K3s·OS 몫을 뺀 할당 가능 CPU(capacity > allocatable)" 뺌 \
  "$(jq -r '.items[0].status | if (.capacity.cpu | tonumber * 1000) > (.allocatable.cpu | if endswith("m") then rtrimstr("m") | tonumber else tonumber * 1000 end) then "뺌" else "안 뺌" end' <<<"$node" 2>/dev/null)"
fit=$(kubectl get pods -A -o json 2>/dev/null | jq -r --argjson node "${node:-null}" --argjson max "$(hpa '{.spec.maxReplicas}' || echo 0)" '
  def cpu: if . == null then 0 elif endswith("m") then rtrimstr("m") | tonumber else tonumber * 1000 end;
  def mem: if . == null then 0
    elif endswith("Ki") then rtrimstr("Ki") | tonumber / 1024 elif endswith("Mi") then rtrimstr("Mi") | tonumber
    elif endswith("Gi") then rtrimstr("Gi") | tonumber * 1024 else tonumber / 1048576 end;
  [.items[] | select(.status.phase == "Running" or .status.phase == "Pending")] as $pods
  | ($pods | map(select(.metadata.labels.app != "nadri-server") | .spec.containers[].resources.requests) ) as $others
  | ($pods | map(select(.metadata.labels.app == "nadri-server"))[0].spec.containers[0].resources.requests) as $server
  | ($node.items[0].status.allocatable) as $a
  | (($a.cpu | cpu) - ($others | map(.cpu | cpu) | add) - $max * ($server.cpu | cpu)) as $cpu_left
  | (($a.memory | mem) - ($others | map(.memory | mem) | add) - $max * ($server.memory | mem)) as $mem_left
  | if $cpu_left >= 0 and $mem_left >= 0 then "들어감"
    else "넘침(CPU \($cpu_left)m, 메모리 \($mem_left | floor)Mi 남음)" end' 2>/dev/null)
check "최대 수($(hpa '{.spec.maxReplicas}')개)까지 늘어도 노드 할당 가능량 안에 들어감" 들어감 "${fit:-계산 못 함}"

exit $failed
