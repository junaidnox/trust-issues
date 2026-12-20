#!/bin/bash
set -euo pipefail
export PATH="/opt/trustissues/bin:$PATH"
[[ "$HUB" =~ ^[a-z0-9][a-z0-9_-]*$ && "$IMAGE_TAG" =~ ^[0-9a-f]{12}$ ]]
mkdir -p reports
k(){ kubectl --context=ti-lab -n trustissues "$@"; }
if ! k get ns trustissues >/dev/null 2>&1; then
  k create ns trustissues
  k label ns trustissues owner=trustissues-lab
fi
test "$(k get ns trustissues -o jsonpath='{.metadata.labels.owner}')" = trustissues-lab
k apply -f k8s/volume.yaml
k apply -f k8s/access.yaml
for file in monitoring/*.*; do
  key=$(basename "$file"); key=${key%.*}
  k create configmap "$key" --from-file="$file" --dry-run=client -o yaml | k apply -f -
done
if ! k get secret dashboard-login >/dev/null 2>&1; then
  k create secret generic dashboard-login --from-literal=password="$(openssl rand -hex 18)"
fi
k delete hpa vote --ignore-not-found
sed -e "s/HUBNAME/$HUB/g" -e "s/BUILDTAG/$IMAGE_TAG/g" k8s/services.yaml | k apply -f -
k wait deployment --all --for=condition=Available --timeout=420s || { k get pods; k get events | tail -25; exit 1; }
for svc in db redis worker result vote exporter prometheus grafana; do k rollout status deployment/"$svc" --timeout=240s; done
k get pods,svc,pvc -o wide | tee reports/start.txt
k get pv trustissues-lab-data >>reports/start.txt
k port-forward service/vote 15000:80 >reports/forward.txt 2>&1 &
pf=$!
trap 'kill "$pf" 2>/dev/null || true' EXIT
curl -fsS --retry 10 --retry-connrefused --retry-delay 1 http://127.0.0.1:15000/ -o /dev/null
k port-forward service/result 15001:80 >>reports/forward.txt 2>&1 &
rp=$!
trap 'kill "$pf" "$rp" 2>/dev/null || true' EXIT
curl -fsS --retry 10 --retry-connrefused --retry-delay 1 http://127.0.0.1:15001/ -o /dev/null
kill "$pf" "$rp" || true
trap - EXIT
# Use the cluster service directly. A port-forward would pin traffic to one pod.
load(){
  local phase=$1 clients=$2 run="load-$1"
  k delete pod "$run" --ignore-not-found
  k create configmap scenario --from-file=tests/locustfile.py --dry-run=client -o yaml | k apply -f -
  cat <<YAML | k apply -f -
apiVersion: v1
kind: Pod
metadata: {name: $run}
spec:
  restartPolicy: Never
  automountServiceAccountToken: false
  containers:
  - name: load
    image: locustio/locust:2.32.4
    args: ["-f","/scenario/locustfile.py","--headless","-H","http://vote","-u","$clients","-r","2","-t","150s","--csv","/tmp/load","--only-summary"]
    command: ["/bin/sh","-c",'locust "\$@"; status=\$?; cat /tmp/load_stats.csv; exit \$status',"locust"]
    resources:
      requests: {cpu: 50m, memory: 64Mi}
      limits: {cpu: 350m, memory: 300Mi}
    volumeMounts: [{name: scenario, mountPath: /scenario}]
  volumes:
  - name: scenario
    configMap: {name: scenario}
YAML
  for i in {1..50}; do
    state=$(k get pod "$run" -o jsonpath='{.status.phase}')
    [[ $state == Succeeded || $state == Failed ]] && break
    { date -u; k get hpa; k get pods -l app=vote; k top pods -l app=vote || true; } >>"reports/$phase-scale.txt" 2>&1
    sleep 10
  done
  k logs "$run" | tee "reports/$phase.log"
  grep '^Aggregated,' "reports/$phase.log" > "reports/$phase.csv" || grep 'Aggregated,' "reports/$phase.log" > "reports/$phase.csv"
}
k scale deployment vote --replicas=1
load normal 2
load fixed 50
k apply -f k8s/hpa.yaml
load scaled 50
python3 ci/compare.py | tee reports/comparison.md
k get hpa | tee reports/hpa.txt
k patch hpa vote -p '{"spec":{"minReplicas":2}}'
k scale deployment vote --replicas=2
k rollout status deployment/vote --timeout=180s
k delete pod probe --ignore-not-found
k run probe --image=busybox:1.36 --restart=Never --command -- sh -c 'while true; do date -u; wget -T 2 -qO /dev/null http://vote/ && echo OK || echo FAILED; sleep 1; done'
k wait --for=condition=Ready pod/probe --timeout=120s
sleep 4
{
 k get pods -l app=vote
 victim=$(k get pod -l app=vote -o jsonpath='{.items[0].metadata.name}')
 start=$SECONDS
 k delete pod "$victim" --wait=false
 sleep 2
 for i in {1..90}; do
   count=$(k get pods -l app=vote --no-headers | awk '$2=="1/1" && $3=="Running"{n++} END{print n+0}')
   [[ $count -ge 2 ]] && break
   sleep 2
 done
 test "$count" -ge 2
 echo "Time to observe at least two ready replicas: $((SECONDS-start)) seconds"
 k get pods -l app=vote
 k set env deployment/vote OPTION_A="Cats v$BUILD_NUMBER"
 k rollout status deployment/vote --timeout=240s
 k rollout history deployment/vote
} | tee reports/recovery.txt
sleep 4
k logs probe > reports/availability.txt
grep -q '^OK' reports/availability.txt
k delete pod probe
k patch hpa vote -p '{"spec":{"minReplicas":1}}'
k port-forward service/prometheus 19090:9090 > reports/prom-forward.txt 2>&1 &
prom=$!
trap 'kill "$prom" 2>/dev/null || true' EXIT
curl -fsS --retry 8 --retry-connrefused --retry-delay 1 "http://127.0.0.1:19090/api/v1/query?query=lab_cpu" > reports/cpu.json
python3 -c 'import json; assert json.load(open("reports/cpu.json"))["data"]["result"],"No CPU samples"'
