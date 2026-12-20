#!/bin/bash
set -eu
cd /var/tmp
k(){ sudo -H -u jenkins /opt/trustissues/bin/kubectl --context ti-lab -n trustissues "$@"; }
k get pods,hpa,pvc
echo 'Grafana admin password (keep private)'
k get secret dashboard-login -o jsonpath='{.data.password}' | base64 -d
echo
k port-forward svc/grafana 3000:3000
