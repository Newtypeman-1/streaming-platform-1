#!/usr/bin/env bash
# VM 의 K3s 에 이 컴퓨터의 kubectl 로 접속하게 한다. SSH 터널(127.0.0.1:16443 → VM 의 6443)을 열고
# target/oci-vm/kubeconfig 를 만든다. K3s API 포트는 VM 밖으로 열지 않는다.
#   VM=nadri deploy/oci/kubeconfig.sh
#   export KUBECONFIG=$PWD/target/oci-vm/kubeconfig
set -euo pipefail
cd "$(dirname "$0")/../.."

VM=${VM:-nadri} PORT=${PORT:-16443} DIR=target/oci-vm
mkdir -p "$DIR"
nc -z 127.0.0.1 "$PORT" 2>/dev/null || ssh -fN -o ExitOnForwardFailure=yes -L "$PORT:127.0.0.1:6443" "$VM"
ssh "$VM" cat /etc/rancher/k3s/k3s.yaml | sed "s#https://127.0.0.1:6443#https://127.0.0.1:$PORT#" > "$DIR/kubeconfig"
echo "export KUBECONFIG=$PWD/$DIR/kubeconfig"
