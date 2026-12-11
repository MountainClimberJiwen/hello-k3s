#!/bin/bash
# Bootstrap the local Ship test platform on the colima-argocd K3s cluster. Idempotent.
#
# kubectl only installs platform pieces here: local registry, namespaces, Argo Workflows,
# Argo CD Image Updater, the build template and the Argo CD project/ApplicationSet.
# After this, every service change goes through Git (this repo's ship/apps) and Argo CD.
set -euo pipefail
CTX=${CTX:-colima-argocd}
DIR=$(cd "$(dirname "$0")" && pwd)
CACHE=${CACHE:-$HOME/.cache/ship-bootstrap}
k() { kubectl --context "$CTX" "$@"; }

WF_VERSION=v4.1.7
WF_URL=https://github.com/argoproj/argo-workflows/releases/download/$WF_VERSION/install.yaml
WF_SHA256=7e08f04f9362464b4e8dede4097e80c24016b95134f14cf4e227a2f24570a8c5
IU_VERSION=v1.5.1
IU_URL=https://raw.githubusercontent.com/argoproj-labs/argocd-image-updater/$IU_VERSION/config/install.yaml
IU_SHA256=95a227049bd5e1e4968675294fdcf51ec42e97d309a76dc2e81bfc24b0e95708

# GitHub throttles long single connections here: fetch in parallel byte ranges, then verify.
fetch() {
  local url=$1 sum=$2 out=$3 parts=12
  if [ -f "$out" ] && echo "$sum  $out" | shasum -a 256 -c - >/dev/null 2>&1; then return; fi
  mkdir -p "$(dirname "$out")"
  local final size
  final=$(curl -fsSLI -o /dev/null -w '%{url_effective}' --max-time 60 "$url")
  size=$(curl -fsSLI --max-time 60 "$url" | awk 'tolower($1)=="content-length:"{n=$2} END{print n+0}' | tr -d '\r')
  if [ "$size" -lt 1048576 ]; then
    curl -fsSL --retry 5 --max-time 300 -o "$out.tmp" "$final"
  else
    local chunk=$(( (size + parts - 1) / parts )) i
    for i in $(seq 0 $((parts - 1))); do
      ( s=$((i * chunk)); e=$((s + chunk - 1)); [ $e -ge "$size" ] && e=$((size - 1))
        for _ in 1 2 3 4 5; do
          curl -fsS --max-time 240 -r "$s-$e" -o "$out.part$i" "$final" &&
            [ "$(wc -c < "$out.part$i")" -eq $((e - s + 1)) ] && exit 0
        done; exit 1 ) &
    done
    wait
    for i in $(seq 0 $((parts - 1))); do command cat "$out.part$i"; done > "$out.tmp"
    rm -f "$out".part*
  fi
  echo "$sum  $out.tmp" | shasum -a 256 -c - >/dev/null || { echo "checksum mismatch: $url" >&2; exit 1; }
  mv "$out.tmp" "$out"
}

echo "== platform: local registry and namespaces"
k apply -f "$DIR/platform/registry.yaml" -f "$DIR/platform/namespaces.yaml" >/dev/null
k -n registry rollout status deploy/registry --timeout=180s

echo "== Argo Workflows $WF_VERSION"
fetch "$WF_URL" "$WF_SHA256" "$CACHE/argo-workflows-$WF_VERSION.yaml"
k create namespace argo --dry-run=client -o yaml | k apply -f - >/dev/null
k apply --server-side --force-conflicts -n argo -f "$CACHE/argo-workflows-$WF_VERSION.yaml" >/dev/null
k -n argo rollout status deploy/workflow-controller --timeout=300s
k apply -f "$DIR/build/workflow-template.yaml" >/dev/null

echo "== Argo CD Image Updater $IU_VERSION"
fetch "$IU_URL" "$IU_SHA256" "$CACHE/argocd-image-updater-$IU_VERSION.yaml"
k apply --server-side --force-conflicts -n argocd -f "$CACHE/argocd-image-updater-$IU_VERSION.yaml" >/dev/null
k apply --server-side --force-conflicts --field-manager=ship-bootstrap -f "$DIR/platform/image-updater-config.yaml" >/dev/null
k -n argocd rollout restart deploy/argocd-image-updater-controller >/dev/null
k -n argocd rollout status deploy/argocd-image-updater-controller --timeout=180s

echo "== Argo CD: ship project and ApplicationSet"
k apply -f "$DIR/argocd/project.yaml" -f "$DIR/argocd/applicationset.yaml" >/dev/null

if k -n ship-bot get secret ship-bot-github >/dev/null 2>&1; then
  k apply -f "$DIR/argocd/image-updater.yaml" >/dev/null
  echo "== Image Updater rule demo-dev-hello applied"
else
  echo "== skipped Image Updater rule: create Secret ship-bot/ship-bot-github first (see ship/README.md)"
fi
