#!/bin/bash
set -euo pipefail
# Run as the Ubuntu operator. Install isolated lab tools for the Jenkins account.
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
cd "$d"
for tool in minikube kubectl; do
  if [[ $tool == minikube ]]; then
    url=https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
  else
    ver=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
    url=https://dl.k8s.io/release/$ver/bin/linux/amd64/kubectl
  fi
  curl --retry 3 -fsSL "$url" -o "$tool"
  hash=$(curl -fsSL "$url.sha256" | awk '{print $1}')
  echo "$hash  $tool" | sha256sum -c -
  sudo install -D -m 755 "$tool" "/opt/trustissues/bin/$tool"
done
cd /var/tmp
sudo -u jenkins -H env PATH="/opt/trustissues/bin:$PATH" minikube start -p ti-lab --driver=docker --cpus=2 --memory=3584 --addons=metrics-server
sudo -u jenkins -H /opt/trustissues/bin/kubectl --context ti-lab get nodes
