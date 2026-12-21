# TrustIssues lab evidence | 21 December 2026

## What ran

Jenkins #10 deployed revision 6bf447e on Minikube. Seven pods initially failed the non-root identity check. Explicit numeric identities resolved startup. Eight long-running pods became ready. The PostgreSQL claim bound to a 1 GiB volume. The earlier Compose persistence experiment only covers container recreation on the same host.

| Locust scenario | Requests | Failures | Requests/s | p95 ms |
| --- | ---: | ---: | ---: | ---: |
| Normal | 1,469 | 0 | 9.86 | 4 |
| Fixed replicas | 33,426 | 0 | 224.10 | 9 |
| Autoscaling | 33,625 | 0 | 225.45 | 8 |

Both heavy trials ramped to 50 users at two users per second for 150 seconds. Throughput rose 0.6% and p95 fell 1 ms. A single pair of trials cannot establish a repeatable gain. CPU target was 60%. Ready Vote replicas rose from one to three and returned to one. Four running pods briefly overlapped during rollout. Three were ready.

The recovery script observed at least two ready replicas five seconds after deleting a Vote pod. A rolling environment change completed. All 16 one-second HTTP samples passed. These samples cannot exclude interruptions between checks. Prometheus returned lab_cpu data after an initial forwarding error.

## Evidence index for the report

Keep screenshots with account details in the private submission. The numbers below are suggested figure IDs. A log is evidence even when its screenshot has yet to be captured.

| Stage | Available evidence | Capture or retain |
| --- | --- | --- |
| Checkout and trigger | Jenkins #11 passed on redelivery of fd8d303 | Build cause and revision together. Pair with GitHub push delivery. |
| Build and tests | #4 image builds, #5 tests and [UI states](build-5/) | Stage view, test totals, failed Selenium case and skipped publish stage |
| Docker Hub | Push log for 9eab23c1a659 | Three repositories and matching tags or console digests |
| Minikube | #10 deployment log and HPA watch | Ready pods, Services, bound PV/PVC and CPU target |
| Monitoring | Grafana CPU, memory, running and ready replicas, readiness and restarts | Keep both dashboard images. Pair with cpu.json and comparison.md |
| Recovery and update | #10 recovery.txt and availability.txt | Before/after pod names, elapsed time, rollout completion and probe results |
| Cleanup | [Script](../ci/cleanup.sh) only | After demo, capture delay, removal logs and inventory of remaining resources |

## Reproduction notes

Use Jenkins build artifacts under reports/ for run-specific evidence. The three images use the Docker Hub namespace aflatoon985 and names trustissues-vote, trustissues-worker and trustissues-result. Use the tag for the actual revision being deployed.

The EC2 relay runs as a transient service named ti-forward. It survives SSH logout but requires reactivation after reboot. Keep its channel and webhook secret private. An empty HUB runs CI only. Cleanup requires both DEPLOY and CLEAN. Deleting the lab namespace removes live monitoring history. The retained host directory and old image tags may remain.
