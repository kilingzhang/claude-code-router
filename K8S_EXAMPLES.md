# Claude Code Router Kubernetes Deployment Examples

This document provides practical examples for different deployment scenarios.

## Table of Contents

1. [Local Development with Minikube](#local-development-with-minikube)
2. [Production Deployment on GKE](#production-deployment-on-gke)
3. [Production Deployment on EKS](#production-deployment-on-eks)
4. [Production Deployment on AKS](#production-deployment-on-aks)
5. [Self-hosted Kubernetes](#self-hosted-kubernetes)

## Local Development with Minikube

### Setup Minikube

```bash
# Start minikube
minikube start

# Enable ingress addon
minikube addons enable ingress
```

### Deploy with kubectl

```bash
# Deploy using the quick script
cd claude-code-router
./k8s/deploy.sh

# Or manually
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/persistentvolumeclaim.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml

# Port forward to access
kubectl port-forward -n claude-code-router svc/claude-code-router 3456:3456
```

### Test the deployment

```bash
# Set environment variables
export ANTHROPIC_BASE_URL=http://localhost:3456
export ANTHROPIC_AUTH_TOKEN=test

# Test with Claude Code
claude code "write a hello world in python"
```

### Cleanup

```bash
./k8s/cleanup.sh
# or
minikube delete
```

## Production Deployment on GKE

### Prerequisites

```bash
# Install gcloud CLI
# https://cloud.google.com/sdk/docs/install

# Authenticate
gcloud auth login

# Set project
gcloud config set project YOUR_PROJECT_ID
```

### Create GKE Cluster

```bash
# Create cluster
gcloud container clusters create claude-router-cluster \
  --zone us-central1-a \
  --num-nodes 2 \
  --machine-type n1-standard-2 \
  --disk-size 50

# Get credentials
gcloud container clusters get-credentials claude-router-cluster --zone us-central1-a
```

### Create Secrets

```bash
# Create secret for API keys
kubectl create secret generic claude-code-router-secrets \
  --from-literal=openrouter-api-key='sk-or-xxx' \
  --from-literal=deepseek-api-key='sk-xxx' \
  --from-literal=gemini-api-key='sk-xxx' \
  -n claude-code-router
```

### Deploy with Helm

```bash
# Create values file
cat > values-gke.yaml <<EOF
replicaCount: 2

resources:
  requests:
    memory: "512Mi"
    cpu: "250m"
  limits:
    memory: "2Gi"
    cpu: "1000m"

persistence:
  enabled: true
  size: 10Gi
  storageClass: "standard-rwo"

ingress:
  enabled: true
  className: "gce"
  annotations:
    kubernetes.io/ingress.class: "gce"
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: claude-router-tls
      hosts:
        - claude-router.yourdomain.com

config:
  apiKey: "your-secure-key"
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "\$OPENROUTER_API_KEY"
      models:
        - anthropic/claude-sonnet-4
      transformer:
        use:
          - openrouter
  router:
    default: "openrouter,anthropic/claude-sonnet-4"

env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: claude-code-router-secrets
        key: openrouter-api-key

autoscaling:
  enabled: true
  minReplicas: 2
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70
EOF

# Install cert-manager (for TLS)
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Create ClusterIssuer
cat <<EOF | kubectl apply -f -
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: letsencrypt-prod
spec:
  acme:
    server: https://acme-v02.api.letsencrypt.org/directory
    email: your-email@example.com
    privateKeySecretRef:
      name: letsencrypt-prod
    solvers:
    - http01:
        ingress:
          class: gce
EOF

# Install with Helm
helm install claude-code-router ./helm/claude-code-router -f values-gke.yaml
```

### Monitor

```bash
# Watch deployment
kubectl get pods -n default -w

# Check ingress
kubectl get ingress

# View logs
kubectl logs -f -l app.kubernetes.io/name=claude-code-router
```

## Production Deployment on EKS

### Prerequisites

```bash
# Install AWS CLI and eksctl
# https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
# https://eksctl.io/introduction/#installation

# Configure AWS
aws configure
```

### Create EKS Cluster

```bash
# Create cluster
eksctl create cluster \
  --name claude-router-cluster \
  --region us-east-1 \
  --nodegroup-name standard-workers \
  --node-type t3.medium \
  --nodes 2 \
  --nodes-min 2 \
  --nodes-max 4 \
  --managed

# Update kubeconfig
aws eks update-kubeconfig --name claude-router-cluster --region us-east-1
```

### Install AWS Load Balancer Controller

```bash
# Install AWS Load Balancer Controller
kubectl apply -k "github.com/aws/eks-charts/stable/aws-load-balancer-controller//crds?ref=master"

helm repo add eks https://aws.github.io/eks-charts
helm repo update

helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=claude-router-cluster
```

### Deploy with Helm

```bash
# Create values file
cat > values-eks.yaml <<EOF
replicaCount: 2

persistence:
  enabled: true
  size: 10Gi
  storageClass: "gp2"

ingress:
  enabled: true
  className: "alb"
  annotations:
    kubernetes.io/ingress.class: "alb"
    alb.ingress.kubernetes.io/scheme: internet-facing
    alb.ingress.kubernetes.io/target-type: ip
    alb.ingress.kubernetes.io/certificate-arn: arn:aws:acm:REGION:ACCOUNT:certificate/CERT_ID
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix

config:
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "\$OPENROUTER_API_KEY"
      models:
        - anthropic/claude-sonnet-4
  router:
    default: "openrouter,anthropic/claude-sonnet-4"

env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: claude-code-router-secrets
        key: openrouter-api-key
EOF

# Create secrets
kubectl create secret generic claude-code-router-secrets \
  --from-literal=openrouter-api-key='sk-or-xxx'

# Install
helm install claude-code-router ./helm/claude-code-router -f values-eks.yaml
```

## Production Deployment on AKS

### Prerequisites

```bash
# Install Azure CLI
# https://docs.microsoft.com/en-us/cli/azure/install-azure-cli

# Login
az login
```

### Create AKS Cluster

```bash
# Create resource group
az group create --name claude-router-rg --location eastus

# Create AKS cluster
az aks create \
  --resource-group claude-router-rg \
  --name claude-router-cluster \
  --node-count 2 \
  --node-vm-size Standard_D2s_v3 \
  --enable-managed-identity \
  --generate-ssh-keys

# Get credentials
az aks get-credentials --resource-group claude-router-rg --name claude-router-cluster
```

### Deploy with Helm

```bash
# Create values file
cat > values-aks.yaml <<EOF
replicaCount: 2

persistence:
  enabled: true
  size: 10Gi
  storageClass: "managed-premium"

ingress:
  enabled: true
  className: "nginx"
  annotations:
    cert-manager.io/cluster-issuer: "letsencrypt-prod"
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix
  tls:
    - secretName: claude-router-tls
      hosts:
        - claude-router.yourdomain.com

config:
  providers:
    - name: openrouter
      api_base_url: https://openrouter.ai/api/v1/chat/completions
      api_key: "\$OPENROUTER_API_KEY"
      models:
        - anthropic/claude-sonnet-4
  router:
    default: "openrouter,anthropic/claude-sonnet-4"
EOF

# Install NGINX Ingress Controller
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm install nginx-ingress ingress-nginx/ingress-nginx

# Install cert-manager
kubectl apply -f https://github.com/cert-manager/cert-manager/releases/download/v1.13.0/cert-manager.yaml

# Install Claude Code Router
helm install claude-code-router ./helm/claude-code-router -f values-aks.yaml
```

## Self-hosted Kubernetes

### Prerequisites

- A running Kubernetes cluster (k3s, kubeadm, etc.)
- kubectl configured
- Storage provisioner installed

### Deploy with kubectl

```bash
# Create namespace
kubectl create namespace claude-code-router

# Create secret
kubectl create secret generic claude-code-router-secret \
  --from-literal=OPENROUTER_API_KEY='sk-or-xxx' \
  --from-literal=DEEPSEEK_API_KEY='sk-xxx' \
  -n claude-code-router

# Edit configmap with your configuration
kubectl apply -f k8s/configmap.yaml

# Deploy
kubectl apply -f k8s/persistentvolumeclaim.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml

# For external access, use NodePort
kubectl patch svc claude-code-router -n claude-code-router -p '{"spec": {"type": "NodePort"}}'

# Get the NodePort
kubectl get svc -n claude-code-router
```

### Access via NodePort

```bash
# Get node IP and port
NODE_IP=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[0].address}')
NODE_PORT=$(kubectl get svc claude-code-router -n claude-code-router -o jsonpath='{.spec.ports[0].nodePort}')

echo "Access at: http://$NODE_IP:$NODE_PORT"

# Configure Claude Code
export ANTHROPIC_BASE_URL=http://$NODE_IP:$NODE_PORT
export ANTHROPIC_AUTH_TOKEN=your-api-key
```

## Common Post-Deployment Tasks

### Update Configuration

```bash
# Edit ConfigMap
kubectl edit configmap claude-code-router-config -n claude-code-router

# Restart deployment to pick up changes
kubectl rollout restart deployment claude-code-router -n claude-code-router
```

### Scale Deployment

```bash
# Manual scaling
kubectl scale deployment claude-code-router --replicas=3 -n claude-code-router

# Or with Helm
helm upgrade claude-code-router ./helm/claude-code-router --set replicaCount=3
```

### View Logs

```bash
# Real-time logs
kubectl logs -f -n claude-code-router -l app=claude-code-router

# Logs from all pods
kubectl logs -n claude-code-router --all-containers=true -l app=claude-code-router
```

### Backup Configuration

```bash
# Export current configuration
kubectl get configmap claude-code-router-config -n claude-code-router -o yaml > backup-config.yaml
kubectl get secret claude-code-router-secret -n claude-code-router -o yaml > backup-secret.yaml
```

### Monitoring

```bash
# Watch pod status
kubectl get pods -n claude-code-router -w

# Check resource usage
kubectl top pods -n claude-code-router

# Check events
kubectl get events -n claude-code-router --sort-by='.lastTimestamp'
```

## Troubleshooting

### Pod Not Starting

```bash
# Describe pod
kubectl describe pod -n claude-code-router <pod-name>

# Check logs
kubectl logs -n claude-code-router <pod-name>
```

### PVC Not Binding

```bash
# Check PVC status
kubectl get pvc -n claude-code-router

# Describe PVC
kubectl describe pvc -n claude-code-router claude-code-router-data

# Check available storage classes
kubectl get storageclass
```

### Ingress Not Working

```bash
# Check ingress status
kubectl get ingress -n claude-code-router

# Describe ingress
kubectl describe ingress -n claude-code-router

# Check ingress controller logs
kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller
```

## Security Best Practices

1. **Use Secrets for API Keys**: Never put API keys in ConfigMaps
2. **Enable RBAC**: Restrict access to resources
3. **Network Policies**: Limit pod-to-pod communication
4. **TLS/HTTPS**: Always use encrypted connections
5. **Regular Updates**: Keep images and dependencies updated
6. **Resource Limits**: Set appropriate CPU and memory limits
7. **Pod Security Standards**: Enable pod security admission

## Cost Optimization

1. **Right-size resources**: Monitor and adjust CPU/memory requests
2. **Use spot/preemptible instances**: For non-critical workloads
3. **Auto-scaling**: Scale down during low usage
4. **Storage optimization**: Use appropriate storage classes
5. **Multi-region**: Deploy close to users to reduce data transfer costs

## Further Reading

- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Helm Documentation](https://helm.sh/docs/)
- [K8S_DEPLOYMENT.md](../K8S_DEPLOYMENT.md)
