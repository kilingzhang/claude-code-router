# Kubernetes Deployment Guide for Claude Code Router

This guide provides instructions for deploying Claude Code Router to Kubernetes (k8s).

## Table of Contents

- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Deployment Methods](#deployment-methods)
  - [Method 1: Using Kubectl with Manifest Files](#method-1-using-kubectl-with-manifest-files)
  - [Method 2: Using Helm Chart](#method-2-using-helm-chart)
- [Configuration](#configuration)
- [Advanced Scenarios](#advanced-scenarios)
- [Monitoring and Troubleshooting](#monitoring-and-troubleshooting)

## Prerequisites

- A running Kubernetes cluster (v1.19+)
- `kubectl` command-line tool configured to communicate with your cluster
- (Optional) Helm 3.x for Helm-based deployment
- API keys for the LLM providers you want to use

## Quick Start

The fastest way to deploy Claude Code Router to Kubernetes is using the provided Helm chart:

```bash
# Clone the repository
git clone https://github.com/musistudio/claude-code-router.git
cd claude-code-router

# Install using Helm
helm install claude-code-router ./helm/claude-code-router \
  --set config.router.default="openrouter,anthropic/claude-3.5-sonnet" \
  --set config.providers[0].name="openrouter" \
  --set config.providers[0].api_base_url="https://openrouter.ai/api/v1/chat/completions" \
  --set config.providers[0].api_key="YOUR_OPENROUTER_API_KEY"
```

## Deployment Methods

### Method 1: Using Kubectl with Manifest Files

This method uses raw Kubernetes manifest files located in the `k8s/` directory.

#### Step 1: Create the Namespace

```bash
kubectl apply -f k8s/namespace.yaml
```

#### Step 2: Configure Your Settings

1. **Edit the ConfigMap** (`k8s/configmap.yaml`):
   - Configure your providers and models
   - Set routing rules
   - Adjust log levels and other settings

2. **Create Secrets** (copy and edit the example):
   ```bash
   cp k8s/secret.yaml.example k8s/secret.yaml
   # Edit secret.yaml with your actual API keys
   kubectl apply -f k8s/secret.yaml
   ```

   **Important**: Never commit `secret.yaml` with real API keys to version control!

#### Step 3: Create Storage

```bash
kubectl apply -f k8s/persistentvolumeclaim.yaml
```

#### Step 4: Deploy the Application

```bash
# Apply the configuration
kubectl apply -f k8s/configmap.yaml

# Deploy the application
kubectl apply -f k8s/deployment.yaml

# Create the service
kubectl apply -f k8s/service.yaml
```

#### Step 5: (Optional) Setup Ingress

If you want to expose the service externally:

```bash
# Copy and edit the ingress example
cp k8s/ingress.yaml.example k8s/ingress.yaml
# Edit ingress.yaml with your domain name
kubectl apply -f k8s/ingress.yaml
```

#### Step 6: Verify Deployment

```bash
# Check if pods are running
kubectl get pods -n claude-code-router

# Check service
kubectl get svc -n claude-code-router

# View logs
kubectl logs -n claude-code-router -l app=claude-code-router
```

### Method 2: Using Helm Chart

Helm provides a more flexible and manageable way to deploy applications.

#### Step 1: Review and Customize Values

Edit `helm/claude-code-router/values.yaml` or create a custom values file:

```yaml
# custom-values.yaml
config:
  apiKey: "your-secure-api-key"  # Optional: for router authentication
  logLevel: "info"
  
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "sk-or-v1-xxx"
      models:
        - anthropic/claude-sonnet-4
        - anthropic/claude-3.5-sonnet
      transformer:
        use:
          - openrouter
    
    - name: deepseek
      api_base_url: https://api.deepseek.com/chat/completions
      api_key: "sk-xxx"
      models:
        - deepseek-chat
        - deepseek-reasoner
      transformer:
        use:
          - deepseek
        deepseek-chat:
          use:
            - tooluse
  
  router:
    default: "deepseek,deepseek-chat"
    background: "deepseek,deepseek-chat"
    think: "deepseek,deepseek-reasoner"
    longContext: "openrouter,anthropic/claude-sonnet-4"
    webSearch: "openrouter,anthropic/claude-3.5-sonnet"

ingress:
  enabled: true
  className: nginx
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: claude-code-router-tls
      hosts:
        - claude-router.yourdomain.com

persistence:
  enabled: true
  size: 2Gi

resources:
  requests:
    memory: "512Mi"
    cpu: "200m"
  limits:
    memory: "2Gi"
    cpu: "2000m"
```

#### Step 2: Install with Helm

```bash
# Install with custom values
helm install claude-code-router ./helm/claude-code-router -f custom-values.yaml

# Or install with inline values
helm install claude-code-router ./helm/claude-code-router \
  --set config.apiKey="your-secure-key" \
  --set ingress.enabled=true \
  --set ingress.hosts[0].host="claude-router.example.com"
```

#### Step 3: Verify Installation

```bash
# Check release status
helm status claude-code-router

# List all releases
helm list

# Get the application URL
kubectl get ingress -n default
```

#### Step 4: Upgrade Configuration

When you need to update configuration:

```bash
# Upgrade with new values
helm upgrade claude-code-router ./helm/claude-code-router -f custom-values.yaml

# Or edit values interactively
helm upgrade claude-code-router ./helm/claude-code-router --reuse-values --set config.logLevel="debug"
```

#### Step 5: Uninstall

```bash
helm uninstall claude-code-router
```

## Configuration

### Environment Variables

You can use environment variables in your configuration with the `$VAR_NAME` or `${VAR_NAME}` syntax:

```yaml
config:
  providers:
    - name: openrouter
      api_key: "$OPENROUTER_API_KEY"
```

Then set the environment variable in the deployment:

```yaml
env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: claude-code-router-secret
        key: OPENROUTER_API_KEY
```

### Using Secrets for API Keys

**Option 1: Helm values** (for development/testing):
```yaml
secrets:
  create: true
  apiKeys:
    openrouter: "sk-or-xxx"
    deepseek: "sk-xxx"
```

**Option 2: External secret** (recommended for production):
```bash
# Create secret manually
kubectl create secret generic claude-code-router-secret \
  --from-literal=OPENROUTER_API_KEY='sk-or-xxx' \
  --from-literal=DEEPSEEK_API_KEY='sk-xxx' \
  -n claude-code-router

# Reference in values.yaml
secrets:
  existingSecret: "claude-code-router-secret"

env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: claude-code-router-secret
        key: OPENROUTER_API_KEY
```

### Persistent Storage

Logs are stored in a persistent volume. Configure storage class and size:

```yaml
persistence:
  enabled: true
  size: 5Gi
  storageClass: "fast-ssd"  # Use your cluster's storage class
```

## Advanced Scenarios

### 1. High Availability Setup

For production environments, you can enable horizontal pod autoscaling:

```yaml
autoscaling:
  enabled: true
  minReplicas: 2
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70
```

### 2. Using Ingress with TLS

#### With cert-manager (Let's Encrypt):

```yaml
ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: claude-code-router-tls
      hosts:
        - claude-router.yourdomain.com
```

#### With Basic Authentication:

```bash
# Create htpasswd file
htpasswd -c auth username

# Create secret
kubectl create secret generic claude-code-router-basic-auth \
  --from-file=auth \
  -n claude-code-router
```

```yaml
ingress:
  annotations:
    nginx.ingress.kubernetes.io/auth-type: basic
    nginx.ingress.kubernetes.io/auth-secret: claude-code-router-basic-auth
    nginx.ingress.kubernetes.io/auth-realm: 'Authentication Required'
```

### 3. Using NodePort for External Access

If you don't have an Ingress controller:

```yaml
service:
  type: NodePort
  port: 3456
```

Then access via: `http://<node-ip>:<node-port>`

### 4. Using LoadBalancer

For cloud providers that support LoadBalancer:

```yaml
service:
  type: LoadBalancer
  port: 3456
```

### 5. Port Forwarding for Testing

For local testing without exposing the service:

```bash
kubectl port-forward -n claude-code-router svc/claude-code-router 3456:3456
```

Then access at: `http://localhost:3456`

## Monitoring and Troubleshooting

### View Logs

```bash
# Real-time logs
kubectl logs -f -n claude-code-router -l app=claude-code-router

# Logs from specific pod
kubectl logs -n claude-code-router <pod-name>

# Previous container logs (if pod restarted)
kubectl logs -n claude-code-router <pod-name> --previous
```

### Check Pod Status

```bash
# List pods
kubectl get pods -n claude-code-router

# Describe pod for detailed info
kubectl describe pod -n claude-code-router <pod-name>

# Get pod events
kubectl get events -n claude-code-router --sort-by='.lastTimestamp'
```

### Access Pod Shell

```bash
kubectl exec -it -n claude-code-router <pod-name> -- /bin/sh
```

### Check Configuration

```bash
# View current config
kubectl get configmap -n claude-code-router claude-code-router-config -o yaml

# Edit config
kubectl edit configmap -n claude-code-router claude-code-router-config

# After editing, restart pods
kubectl rollout restart deployment -n claude-code-router claude-code-router
```

### Health Checks

```bash
# Check if service is responding
kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- \
  curl http://claude-code-router.claude-code-router.svc.cluster.local:3456/api/config
```

### Common Issues

1. **Pod not starting**: Check logs and events
   ```bash
   kubectl describe pod -n claude-code-router <pod-name>
   kubectl logs -n claude-code-router <pod-name>
   ```

2. **Configuration errors**: Validate your config.json
   ```bash
   kubectl get configmap -n claude-code-router claude-code-router-config -o jsonpath='{.data.config\.json}' | jq .
   ```

3. **PVC not bound**: Check storage class availability
   ```bash
   kubectl get pvc -n claude-code-router
   kubectl describe pvc -n claude-code-router claude-code-router-data
   ```

4. **Ingress not working**: Check ingress controller and DNS
   ```bash
   kubectl get ingress -n claude-code-router
   kubectl describe ingress -n claude-code-router
   ```

## Client Configuration

Once deployed, configure your Claude Code client to use the router:

```bash
# Using port-forward
export ANTHROPIC_BASE_URL=http://localhost:3456
export ANTHROPIC_AUTH_TOKEN="any-value-if-no-apikey-set"

# Using ingress
export ANTHROPIC_BASE_URL=https://claude-router.yourdomain.com
export ANTHROPIC_AUTH_TOKEN="your-router-api-key"  # if APIKEY is set

# Run Claude Code
claude code "Write a hello world program"
```

## Security Best Practices

1. **Always use secrets for API keys** - Never hardcode in ConfigMaps
2. **Enable APIKEY authentication** - Protect your router from unauthorized access
3. **Use TLS/HTTPS** - Encrypt traffic with proper certificates
4. **Implement network policies** - Restrict pod-to-pod communication
5. **Use RBAC** - Limit access to Kubernetes resources
6. **Regular updates** - Keep the container image updated
7. **Monitor logs** - Watch for suspicious activities

## Production Checklist

- [ ] API keys stored in Kubernetes Secrets
- [ ] APIKEY enabled for router authentication
- [ ] TLS/HTTPS configured with valid certificates
- [ ] Resource limits set appropriately
- [ ] Persistent storage configured
- [ ] Health checks (liveness/readiness) working
- [ ] Monitoring and logging enabled
- [ ] Backup strategy for configuration
- [ ] High availability configured (if needed)
- [ ] Network policies implemented
- [ ] Regular update schedule planned

## Support

For more information:
- [Project README](../README.md)
- [GitHub Issues](https://github.com/musistudio/claude-code-router/issues)
- [Documentation](https://github.com/musistudio/claude-code-router)
