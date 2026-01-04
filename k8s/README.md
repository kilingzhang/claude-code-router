# Kubernetes Deployment Files

This directory contains Kubernetes manifest files for deploying Claude Code Router.

## Files

- `namespace.yaml` - Creates the claude-code-router namespace
- `configmap.yaml` - Configuration file for the router
- `secret.yaml.example` - Example secret template (copy to secret.yaml)
- `persistentvolumeclaim.yaml` - Storage for logs
- `deployment.yaml` - Main application deployment
- `service.yaml` - ClusterIP service
- `ingress.yaml.example` - Example ingress configuration
- `deploy.sh` - Quick deployment script
- `cleanup.sh` - Cleanup script

## Quick Start

### Option 1: Using the deployment script

```bash
# Make scripts executable
chmod +x k8s/deploy.sh k8s/cleanup.sh

# Deploy
./k8s/deploy.sh
```

### Option 2: Manual deployment

```bash
# Create all resources
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/persistentvolumeclaim.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
```

### Configure secrets (required)

```bash
# Copy and edit the secret template
cp k8s/secret.yaml.example k8s/secret.yaml
# Edit secret.yaml with your API keys
kubectl apply -f k8s/secret.yaml
```

## Access the Service

### Port Forward (for testing)

```bash
kubectl port-forward -n claude-code-router svc/claude-code-router 3456:3456
```

Then access at: http://localhost:3456

### Using Ingress (for production)

```bash
# Copy and configure ingress
cp k8s/ingress.yaml.example k8s/ingress.yaml
# Edit with your domain
kubectl apply -f k8s/ingress.yaml
```

## Configuration

Edit `configmap.yaml` to configure:
- Providers and their API endpoints
- Model routing rules
- Log levels
- Timeouts

After editing the ConfigMap, restart the deployment:

```bash
kubectl rollout restart deployment -n claude-code-router claude-code-router
```

## Monitoring

View logs:
```bash
kubectl logs -f -n claude-code-router -l app=claude-code-router
```

Check status:
```bash
kubectl get all -n claude-code-router
```

## Cleanup

```bash
./k8s/cleanup.sh
```

Or manually:
```bash
kubectl delete namespace claude-code-router
```

## More Information

See [K8S_DEPLOYMENT.md](../K8S_DEPLOYMENT.md) for detailed documentation.
