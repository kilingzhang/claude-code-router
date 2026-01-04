# Helm Chart for Claude Code Router

This Helm chart deploys Claude Code Router to Kubernetes.

## Prerequisites

- Kubernetes 1.19+
- Helm 3.x

## Installation

### Quick Install

```bash
helm install claude-code-router ./helm/claude-code-router
```

### Install with Custom Values

Create a `values.yaml` file:

```yaml
config:
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "your-api-key"
      models:
        - anthropic/claude-sonnet-4
  router:
    default: "openrouter,anthropic/claude-sonnet-4"

ingress:
  enabled: true
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix
```

Then install:

```bash
helm install claude-code-router ./helm/claude-code-router -f values.yaml
```

### Install with Command Line Overrides

```bash
helm install claude-code-router ./helm/claude-code-router \
  --set config.apiKey="your-secret-key" \
  --set ingress.enabled=true \
  --set ingress.hosts[0].host="claude-router.example.com"
```

## Configuration

See [values.yaml](./claude-code-router/values.yaml) for all configuration options.

### Key Configuration Options

| Parameter | Description | Default |
|-----------|-------------|---------|
| `replicaCount` | Number of replicas | `1` |
| `image.repository` | Image repository | `musistudio/claude-code-router` |
| `image.tag` | Image tag | Chart appVersion |
| `service.type` | Service type | `ClusterIP` |
| `service.port` | Service port | `3456` |
| `ingress.enabled` | Enable ingress | `false` |
| `persistence.enabled` | Enable persistent storage | `true` |
| `persistence.size` | Storage size | `1Gi` |
| `config.providers` | LLM providers configuration | `[]` |
| `config.router` | Routing rules | See values.yaml |

## Upgrade

```bash
helm upgrade claude-code-router ./helm/claude-code-router -f values.yaml
```

## Uninstall

```bash
helm uninstall claude-code-router
```

## Examples

### Example 1: Basic Setup with OpenRouter

```yaml
config:
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "$OPENROUTER_API_KEY"
      models:
        - anthropic/claude-sonnet-4
        - anthropic/claude-3.5-sonnet
      transformer:
        use:
          - openrouter
  
  router:
    default: "openrouter,anthropic/claude-sonnet-4"

env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: my-secret
        key: openrouter-key
```

### Example 2: Multiple Providers with Routing

```yaml
config:
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "$OPENROUTER_API_KEY"
      models:
        - anthropic/claude-sonnet-4
      transformer:
        use:
          - openrouter
    
    - name: deepseek
      api_base_url: https://api.deepseek.com/chat/completions
      api_key: "$DEEPSEEK_API_KEY"
      models:
        - deepseek-chat
        - deepseek-reasoner
      transformer:
        use:
          - deepseek
  
  router:
    default: "deepseek,deepseek-chat"
    think: "deepseek,deepseek-reasoner"
    longContext: "openrouter,anthropic/claude-sonnet-4"
```

### Example 3: With Ingress and TLS

```yaml
ingress:
  enabled: true
  className: nginx
  annotations:
    cert-manager.io/cluster-issuer: letsencrypt-prod
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
  hosts:
    - host: claude-router.example.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: claude-router-tls
      hosts:
        - claude-router.example.com
```

### Example 4: High Availability with Autoscaling

```yaml
replicaCount: 2

autoscaling:
  enabled: true
  minReplicas: 2
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70

resources:
  requests:
    memory: "512Mi"
    cpu: "200m"
  limits:
    memory: "2Gi"
    cpu: "2000m"

persistence:
  enabled: true
  size: 5Gi
  storageClass: "fast-ssd"
```

## Troubleshooting

### Check Release Status

```bash
helm status claude-code-router
```

### View Generated Manifests

```bash
helm template claude-code-router ./helm/claude-code-router -f values.yaml
```

### Debug Installation

```bash
helm install claude-code-router ./helm/claude-code-router --dry-run --debug
```

### View Logs

```bash
kubectl logs -f -l app.kubernetes.io/name=claude-code-router
```

## More Information

For detailed deployment guide, see [K8S_DEPLOYMENT.md](../../K8S_DEPLOYMENT.md).
