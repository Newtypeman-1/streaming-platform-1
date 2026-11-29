#!/usr/bin/env bash
# OCI VM 대신 이 컴퓨터의 Docker 컨테이너 하나에 단일 노드 K3s 를 띄우고 서비스를 배포한다. VM 과 같은 K3s 버전·설정을 쓴다.
# 저장소 루트에서:
#   deploy/oci/local.sh           # 띄우기·다시 배포하기 (클러스터가 떠 있으면 그대로 쓴다)
#   deploy/oci/local.sh down      # 지우기
# 서비스는 https://nadri.localhost:8443 (Caddy 내부 인증서), kubectl 은 target/oci-local/kubeconfig 로 접속한다:
#   export KUBECONFIG=$PWD/target/oci-local/kubeconfig CA_FILE=$PWD/target/oci-local/caddy-root.crt
#   deploy/oci/verify.sh https://nadri.localhost:8443
set -euo pipefail
cd "$(dirname "$0")/../.."

NAME=nadri-k3s
K3S_IMAGE=rancher/k3s:v1.37.2-k3s1
DIR=target/oci-local
export KUBECONFIG=$PWD/$DIR/kubeconfig

if [ "${1:-}" = down ]; then
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  rm -rf "$DIR"
  exit 0
fi

# 웹 앱(이미 빌드한 결과가 없으면 빌드)과 다운로드 페이지. VM 처럼 /opt/nadri/site 로 붙인다.
WEB=target/dx/web/release/web/public
[ -f "$WEB/index.html" ] || (cd web && dx bundle --platform web --release)
mkdir -p "$DIR/site"
rsync -a --delete "$WEB/" "$DIR/site/web/"
rsync -a --delete deploy/oci/download/ "$DIR/site/download/"

if [ -z "$(docker ps -q -f "name=^$NAME$")" ]; then
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  docker run -d --name "$NAME" --privileged --tmpfs /run --tmpfs /var/run \
    -p 127.0.0.1:6443:6443 -p 127.0.0.1:8443:443 -p 127.0.0.1:8189:8189/udp -p 127.0.0.1:8189:8189/tcp \
    -v "$PWD/deploy/oci/k3s-config.yaml:/etc/rancher/k3s/config.yaml:ro" \
    -v "$PWD/$DIR/site:/opt/nadri/site:ro" \
    "$K3S_IMAGE" server >/dev/null
fi

# kubeconfig 가 생길 때까지 기다린 뒤 가져온다(127.0.0.1:6443 으로 접속)
until docker exec "$NAME" test -f /etc/rancher/k3s/k3s.yaml 2>/dev/null; do sleep 2; done
docker exec "$NAME" cat /etc/rancher/k3s/k3s.yaml > "$DIR/kubeconfig"
until kubectl get nodes 2>/dev/null | grep -q ' Ready'; do sleep 2; done

# 서버 이미지를 빌드해 K3s 의 containerd 에 넣는다. 태그는 이미지 ID 라 이미지가 바뀔 때만 새로 배포된다.
docker build -q -t nadri-server:local . >/dev/null
TAG=$(docker image inspect -f '{{.Id}}' nadri-server:local | cut -c8-19)
docker tag nadri-server:local "nadri-server:$TAG"
docker save "nadri-server:$TAG" | docker exec -i "$NAME" ctr images import - >/dev/null

# 배포 디렉터리. PUBLIC_IP 는 영상(8189)을 받을 주소로, 이 컴퓨터에서는 127.0.0.1 이다. .env 는 이 연습 클러스터 전용 값으로 한 번만 만든다(실제 비밀 값이 아니다).
APP=$DIR/app
mkdir -p "$APP"
rm -rf "$APP/k3s"
cp -R deploy/oci/k3s deploy/oci/kustomization.yaml deploy/oci/Caddyfile mediamtx.yml "$APP/"
if [ ! -f "$APP/.env" ]; then
  printf '%s\n' NADRI_DOMAIN=nadri.localhost PUBLIC_IP=127.0.0.1 \
    POSTGRES_DB=nadri POSTGRES_USER=nadri "POSTGRES_PASSWORD=$(openssl rand -hex 16)" > "$APP/.env"
fi
deploy/oci/apply.sh "$APP" "$TAG"

# Caddy 가 nadri.localhost 인증서를 서명한 내부 루트 인증서. 점검 스크립트에 CA_FILE 로 넘긴다.
ROOT=/var/lib/nadri/caddy/caddy/pki/authorities/local/root.crt
until docker exec "$NAME" test -f "$ROOT" 2>/dev/null; do sleep 2; done
docker exec "$NAME" cat "$ROOT" > "$DIR/caddy-root.crt"
echo "https://nadri.localhost:8443 (CA_FILE=$DIR/caddy-root.crt)"
