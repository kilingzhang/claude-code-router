#!/bin/bash

# Cleanup script for Claude Code Router Kubernetes deployment

set -e

NAMESPACE="claude-code-router"

echo "🗑️  Removing Claude Code Router from Kubernetes..."

# Delete in reverse order
echo "Deleting Service..."
kubectl delete -f k8s/service.yaml --ignore-not-found=true

echo "Deleting Deployment..."
kubectl delete -f k8s/deployment.yaml --ignore-not-found=true

echo "Deleting PVC (this will delete logs)..."
read -p "Delete persistent data? (y/N) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    kubectl delete -f k8s/persistentvolumeclaim.yaml --ignore-not-found=true
fi

echo "Deleting ConfigMap..."
kubectl delete -f k8s/configmap.yaml --ignore-not-found=true

if [ -f "k8s/secret.yaml" ]; then
    echo "Deleting Secret..."
    kubectl delete -f k8s/secret.yaml --ignore-not-found=true
fi

echo "Deleting Namespace..."
read -p "Delete namespace? (y/N) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    kubectl delete -f k8s/namespace.yaml --ignore-not-found=true
fi

echo ""
echo "✅ Cleanup complete!"
