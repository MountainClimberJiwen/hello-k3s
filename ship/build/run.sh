#!/bin/bash
# Run the shared build for a revision of this repo and print the pushed image reference.
# Usage: ship/build/run.sh [revision]   (default: main)
set -euo pipefail
CTX=${CTX:-colima-argocd}
REV=${1:-main}
k() { kubectl --context "$CTX" "$@"; }

wf=$(k -n ship-build create -o name -f - <<EOF
apiVersion: argoproj.io/v1alpha1
kind: Workflow
metadata:
  generateName: ship-build-
spec:
  workflowTemplateRef:
    name: ship-build
  arguments:
    parameters:
      - name: revision
        value: "$REV"
EOF
)
echo "== $wf (revision $REV)"
for _ in $(seq 1 180); do
  phase=$(k -n ship-build get "$wf" -o jsonpath='{.status.phase}')
  case "$phase" in
    Succeeded) break ;;
    Failed|Error)
      k -n ship-build get "$wf" -o jsonpath='{.status.message}{"\n"}'
      k -n ship-build logs -l workflows.argoproj.io/workflow="${wf#*/}" -c main --tail=40 || true
      exit 1 ;;
  esac
  sleep 5
done
[ "$phase" = Succeeded ] || { echo "timed out waiting for $wf" >&2; exit 1; }
digest=$(k -n ship-build get "$wf" -o jsonpath='{.status.nodes.*.outputs.parameters[?(@.name=="digest")].value}')
echo "localhost:5000/hello-k3s@$digest"
