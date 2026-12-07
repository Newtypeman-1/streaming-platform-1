#!/usr/bin/env bash
# 이 컴퓨터에서 빌드해 OCI VM 에 배포한다. 저장소 루트에서 실행:
#   VM=nadri deploy/oci/deploy.sh
# 준비물: Docker, dx(Dioxus CLI), gh(GitHub CLI, 데스크톱 설치 파일을 받을 때),
#         ~/.ssh/config 의 VM 접속 이름(VM), setup-vm.sh(K3s 설치) 실행과 VM 의 /opt/nadri/.env 작성
# 환경변수:
#   VM              ssh 접속 이름 (기본 nadri)
#   DESKTOP_RELEASE 다운로드 페이지에 올릴 데스크톱 클라이언트 GitHub Release 태그 (예: desktop-v0.1.0).
#                   비우면 VM 에 있던 설치 파일을 그대로 둔다
set -euo pipefail
cd "$(dirname "$0")/../.."

VM=${VM:-nadri}
DEST=/opt/nadri
TAG=$(git rev-parse --short HEAD)
SITE=target/oci-site

ssh "$VM" "test -f $DEST/.env" || { echo "$VM:$DEST/.env 가 없습니다. deploy/oci/.env.example 을 복사해 채워 주세요."; exit 1; }

# 1. 서버 이미지. VM 의 CPU 아키텍처에 맞춰 빌드한다 (A1.Flex 는 arm64, E2.1.Micro 는 amd64).
#    이 컴퓨터와 아키텍처가 다르면 에뮬레이션으로 빌드하므로 첫 빌드가 오래 걸린다.
PLATFORM="linux/$(ssh "$VM" dpkg --print-architecture)"
docker build --platform "$PLATFORM" -t "nadri-server:$TAG" .

# 2. 웹 앱 정적 파일, 다운로드 페이지, 데스크톱 설치 파일(GitHub Release 에서)
#    dx 는 빌드 결과 디렉터리에 예전 빌드의 파일(이름에 해시가 붙은 js·wasm)을 남겨 두므로 비우고 빌드한다
rm -rf target/dx/web/release/web/public
(cd web && dx bundle --platform web --release)
rm -rf "$SITE" && mkdir -p "$SITE/downloads"
cp -R target/dx/web/release/web/public "$SITE/web"
cp -R deploy/oci/download "$SITE/download"
if [ -n "${DESKTOP_RELEASE:-}" ]; then
  gh release download "$DESKTOP_RELEASE" --dir "$SITE/downloads" --pattern 'nadri-*' --pattern 'SHA256SUMS.txt'
fi

# 3. K3s 배포 디렉터리(매니페스트·설정)와 정적 파일 올리기 (설치 파일은 DESKTOP_RELEASE 를 줄 때만 바꾼다)
ssh "$VM" "mkdir -p $DEST/site/downloads"
rsync -a --delete deploy/oci/k3s/ "$VM:$DEST/k3s/"
scp -q deploy/oci/kustomization.yaml deploy/oci/Caddyfile mediamtx.yml "$VM:$DEST/"
rsync -a --delete "$SITE/web/" "$VM:$DEST/site/web/"
rsync -a --delete "$SITE/download/" "$VM:$DEST/site/download/"
if [ -n "${DESKTOP_RELEASE:-}" ]; then
  rsync -a --delete "$SITE/downloads/" "$VM:$DEST/site/downloads/"
fi

# 4. 서버 이미지를 K3s 의 containerd 에 넣고 적용 (이미지·설정이 바뀐 Deployment 만 새 Pod 으로 교체된다)
docker save "nadri-server:$TAG" | gzip | ssh "$VM" 'gunzip | sudo k3s ctr images import -' >/dev/null
ssh "$VM" bash -s -- "$DEST" "$TAG" < deploy/oci/apply.sh

# 5. 이 VM 의 공인 IP 로 상태 확인 (DNS 를 옮기기 전에도 이 VM 을 확인한다)
domain=$(ssh "$VM" "grep '^NADRI_DOMAIN=' $DEST/.env | cut -d= -f2")
ip=$(ssh "$VM" "grep '^PUBLIC_IP=' $DEST/.env | cut -d= -f2")
for _ in $(seq 30); do
  if curl -fsS --resolve "$domain:443:$ip" "https://$domain/api/health" -o /dev/null; then
    echo "배포 완료: https://$domain ($ip, 서버 $TAG)"
    exit 0
  fi
  sleep 2
done
echo "https://$domain/api/health 가 $ip 에서 응답하지 않습니다. ssh $VM 'kubectl get pods; kubectl logs deploy/caddy' 로 확인하세요."
exit 1
