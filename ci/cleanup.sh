#!/bin/bash
set -euo pipefail
export PATH="/opt/trustissues/bin:$PATH"
test "$(kubectl --context ti-lab get ns trustissues -o jsonpath='{.metadata.labels.owner}')" = trustissues-lab
kubectl --context ti-lab delete namespace trustissues --timeout=240s
kubectl --context ti-lab delete pv trustissues-lab-data --ignore-not-found
for svc in vote result worker; do
  docker image rm "$HUB/trustissues-$svc:$IMAGE_TAG" "trustissues-$svc:$IMAGE_TAG" || true
done
# The dedicated cluster retains hostPath bytes until the operator removes the profile.
