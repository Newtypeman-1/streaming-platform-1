#!/usr/bin/env bash
# 새로 만든 OCI VM(Ubuntu 24.04)을 단일 노드 K3s 로 준비한다. 다시 실행해도 된다. 저장소 루트에서:
#   VM=nadri deploy/oci/setup-vm.sh
# 방화벽 열기, 데이터·배포 디렉터리 생성, K3s 설치(설정은 deploy/oci/k3s-config.yaml).
set -euo pipefail
cd "$(dirname "$0")/../.."

VM=${VM:-nadri}
K3S_VERSION=v1.37.2+k3s1

scp -q deploy/oci/k3s-config.yaml "$VM:/tmp/k3s-config.yaml"
ssh "$VM" K3S_VERSION="$K3S_VERSION" 'bash -s' <<'REMOTE'
set -euo pipefail

# 1. OCI Ubuntu 이미지는 VCN 보안 목록과 별개로 VM 안의 iptables 가 INPUT·FORWARD 끝에서 나머지를 모두 거절(REJECT)한다.
#    거절 규칙 앞에 허용 규칙을 넣고, 재부팅 후에도 남도록 저장 파일(/etc/iptables/rules.v4)에도 넣는다.
#    - 80·443(HTTPS), 8189(WebRTC 영상)
#    - K3s Pod 대역(10.42.0.0/16): Pod 끼리, Pod 와 노드(kubelet·API 서버) 사이, hostPort 로 들어와 Pod 으로 넘어가는 요청
allow() { # 체인 조건... (iptables-save 가 쓰는 형식으로 적는다)
  local chain=$1; shift
  local line="-A $chain $* -j ACCEPT"
  sudo iptables -C "$chain" "$@" -j ACCEPT 2>/dev/null || sudo iptables -I "$chain" 1 "$@" -j ACCEPT
  sudo grep -qxF -- "$line" /etc/iptables/rules.v4 \
    || sudo sed -i "0,/^-A $chain -j REJECT/s||$line\n&|" /etc/iptables/rules.v4
}
for port in "tcp 80" "tcp 443" "udp 443" "tcp 8189" "udp 8189"; do
  set -- $port
  allow INPUT -p "$1" -m "$1" --dport "$2" -m state --state NEW
done
allow INPUT -s 10.42.0.0/16
allow FORWARD -s 10.42.0.0/16
allow FORWARD -d 10.42.0.0/16

# 2. 데이터(Pod 이 바뀌어도 남는다)와 배포 디렉터리
sudo mkdir -p /var/lib/nadri /opt/nadri/site
sudo chown "$USER" /opt/nadri /opt/nadri/site

# 3. 단일 노드 K3s
sudo install -D -m 644 /tmp/k3s-config.yaml /etc/rancher/k3s/config.yaml
if ! k3s --version 2>/dev/null | grep -qF "$K3S_VERSION"; then
  curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION="$K3S_VERSION" sh -
else
  sudo systemctl restart k3s
fi

# 4. 노드 준비와 지표 수집(Metrics Server) 확인
until kubectl get nodes 2>/dev/null | grep -q ' Ready'; do sleep 3; done
until kubectl -n kube-system get deployment metrics-server >/dev/null 2>&1; do sleep 3; done
kubectl -n kube-system rollout status deployment/metrics-server --timeout=300s
kubectl get nodes -o wide
REMOTE
echo "준비 완료. $VM:/opt/nadri/.env 를 만든 뒤 deploy/oci/deploy.sh 로 배포하세요."
