#!/bin/bash
set -euo pipefail
net="ti-test-$BUILD_NUMBER"
mkdir -p reports
cleanup(){
 for n in chrome vote result worker db redis; do docker rm -fv "$net-$n" >/dev/null 2>&1 || true; done
 docker network rm "$net" >/dev/null 2>&1 || true
}
docker network create "$net"
trap cleanup EXIT
start(){ local name=$1; shift; docker run --rm -d --network "$net" --name "$net-$name" --network-alias "$name" "$@"; }
start db -e POSTGRES_PASSWORD=postgres postgres:15-alpine
start redis redis:alpine
for i in {1..45}; do docker exec "$net-db" pg_isready -U postgres && break; sleep 1; done
for n in worker vote result; do start "$n" "trustissues-$n:$IMAGE_TAG"; done
runpy(){ docker run --rm --network "$net" -v "$PWD:/src" -w /src -u "$(id -u):$(id -g)" -e HOME=/tmp python:3.11-slim sh -ec "pip install -q --user pytest $2 && python -m pytest -p no:cacheprovider tests/test_$1.py --junitxml=reports/$1.xml"; }
runpy worker "redis 'psycopg[binary]'"
start chrome --shm-size=1g selenium/standalone-chrome:latest
runpy ui selenium
