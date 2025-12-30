#!/bin/bash

# Quick deployment script for Claude Code Router on Kubernetes
# This script demonstrates a simple deployment without Helm

set -e

NAMESPACE="claude-code-router"

echo "🚀 Deploying Claude Code Router to Kubernetes..."

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    echo "❌ kubectl not found. Please install kubectl first."
    exit 1
fi

# Create namespace
echo "📦 Creating namespace..."
kubectl apply -f k8s/namespace.yaml

# Create ConfigMap
echo "⚙️  Creating ConfigMap..."
kubectl apply -f k8s/configmap.yaml

# Check if secret exists
if [ -f "k8s/secret.yaml" ]; then
    echo "🔐 Creating Secret..."
    kubectl apply -f k8s/secret.yaml
else
    echo "⚠️  Warning: k8s/secret.yaml not found."
    echo "   Please copy k8s/secret.yaml.example to k8s/secret.yaml and configure your API keys."
    echo "   You can continue without it, but the router won't have API access."
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Create PVC
echo "💾 Creating Persistent Volume Claim..."
kubectl apply -f k8s/persistentvolumeclaim.yaml

# Wait for PVC to be bound
echo "⏳ Waiting for PVC to be bound..."
kubectl wait --for=condition=Bound pvc/claude-code-router-data -n $NAMESPACE --timeout=60s || {
    echo "⚠️  PVC not bound yet, continuing anyway..."
}

# Create Deployment
echo "🔧 Creating Deployment..."
kubectl apply -f k8s/deployment.yaml

# Create Service
echo "🌐 Creating Service..."
kubectl apply -f k8s/service.yaml

# Wait for deployment to be ready
echo "⏳ Waiting for deployment to be ready..."
kubectl wait --for=condition=available --timeout=120s deployment/claude-code-router -n $NAMESPACE || {
    echo "⚠️  Deployment is taking longer than expected..."
    echo "   Check status with: kubectl get pods -n $NAMESPACE"
}

echo ""
echo "✅ Deployment complete!"
echo ""
echo "📊 Status:"
kubectl get all -n $NAMESPACE

echo ""
echo "📝 Next steps:"
echo "1. Check pod status: kubectl get pods -n $NAMESPACE"
echo "2. View logs: kubectl logs -n $NAMESPACE -l app=claude-code-router"
echo "3. Port forward to access locally:"
echo "   kubectl port-forward -n $NAMESPACE svc/claude-code-router 3456:3456"
echo "4. Then access at: http://localhost:3456"
echo ""
echo "5. To configure Claude Code client:"
echo "   export ANTHROPIC_BASE_URL=http://localhost:3456"
echo "   export ANTHROPIC_AUTH_TOKEN=any-value"
echo ""
echo "For ingress setup, see K8S_DEPLOYMENT.md"
