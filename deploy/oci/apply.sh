#!/usr/bin/env bash
# 배포 디렉터리(kustomization.yaml, k3s/, Caddyfile, .env)를 K3s 에 적용하고 모든 Deployment 가 준비될 때까지 기다린다.
# kubectl 은 KUBECONFIG 가 가리키는 클러스터에 적용한다.
#   deploy/oci/apply.sh <배포 디렉터리> <서버 이미지 태그>
set -euo pipefail

DIR=${1:?배포 디렉터리} TAG=${2:?서버 이미지 태그}
cd "$DIR"
sed -i.bak "s/newTag: .*/newTag: $TAG/" kustomization.yaml && rm kustomization.yaml.bak
kubectl apply -k .
for deployment in $(kubectl get deployments -o name); do
  kubectl rollout status "$deployment" --timeout=300s
done
kubectl get pods
