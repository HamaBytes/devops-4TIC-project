#!/bin/bash
# Delete the Kind Kubernetes cluster ("devops").
# The docker-compose stacks (tools + app) are NOT affected.
export PATH="$HOME/.local/bin:$PATH"
kind delete cluster --name devops
echo "Kubernetes cluster 'devops' deleted."
echo "Recreate it anytime with: ./scripts/k8s-up.sh"
