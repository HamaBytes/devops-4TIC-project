#!/bin/bash
# Create the Kind Kubernetes cluster (if needed), load the app images,
# deploy MySQL + backend from k8s/, and verify everything is Ready.
#
# Host ports published by Kind (see k8s/kind-config.yaml):
#   backend -> http://localhost:18081   (8081 stays for docker-compose.app.yml)
#   mysql   -> localhost:13307
set -e
export PATH="$HOME/.local/bin:$PATH"
cd "$(dirname "$0")/.."

if ! kind get clusters 2>/dev/null | grep -qx devops; then
    kind create cluster --name devops --config k8s/kind-config.yaml --wait 300s
fi

# Backend image is built locally -> load it into the Kind node.
kind load docker-image devops-backend:1.0 --name devops

# MySQL: "kind load" fails on the multi-arch mysql:8.4 image
# (ctr import: content digest not found), so pull it inside the
# cluster instead. Retry once: the pull can die on a flaky DNS lookup.
docker exec devops-control-plane ctr --namespace=k8s.io images pull docker.io/library/mysql:8.4 \
  || docker exec devops-control-plane ctr --namespace=k8s.io images pull docker.io/library/mysql:8.4

kubectl apply -f k8s/mysql.yaml -f k8s/backend.yaml

kubectl wait --for=condition=ready pod -l app=mysql --timeout=300s
kubectl wait --for=condition=ready pod -l app=backend --timeout=600s

kubectl get pods -o wide
kubectl get svc
echo "Backend health:"
curl -s http://localhost:18081/actuator/health || true
echo
