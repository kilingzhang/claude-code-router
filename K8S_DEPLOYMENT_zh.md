# Kubernetes 部署指南 - Claude Code Router

本指南提供将 Claude Code Router 部署到 Kubernetes (k8s) 的详细说明。

## 目录

- [前置条件](#前置条件)
- [快速开始](#快速开始)
- [部署方法](#部署方法)
  - [方法 1：使用 Kubectl 和清单文件](#方法-1使用-kubectl-和清单文件)
  - [方法 2：使用 Helm Chart](#方法-2使用-helm-chart)
- [配置说明](#配置说明)
- [高级场景](#高级场景)
- [监控和故障排查](#监控和故障排查)

## 前置条件

- 运行中的 Kubernetes 集群 (v1.19+)
- 已配置的 `kubectl` 命令行工具
- (可选) Helm 3.x 用于基于 Helm 的部署
- 您要使用的 LLM 提供商的 API 密钥

## 快速开始

使用提供的 Helm chart 快速部署 Claude Code Router：

```bash
# 克隆仓库
git clone https://github.com/musistudio/claude-code-router.git
cd claude-code-router

# 使用 Helm 安装
helm install claude-code-router ./helm/claude-code-router \
  --set config.router.default="openrouter,anthropic/claude-3.5-sonnet" \
  --set config.providers[0].name="openrouter" \
  --set config.providers[0].api_base_url="https://openrouter.ai/api/v1/chat/completions" \
  --set config.providers[0].api_key="YOUR_OPENROUTER_API_KEY"
```

## 部署方法

### 方法 1：使用 Kubectl 和清单文件

此方法使用位于 `k8s/` 目录中的原始 Kubernetes 清单文件。

#### 步骤 1：创建命名空间

```bash
kubectl apply -f k8s/namespace.yaml
```

#### 步骤 2：配置设置

1. **编辑 ConfigMap** (`k8s/configmap.yaml`)：
   - 配置您的提供商和模型
   - 设置路由规则
   - 调整日志级别和其他设置

2. **创建 Secrets**（复制并编辑示例）：
   ```bash
   cp k8s/secret.yaml.example k8s/secret.yaml
   # 使用您的实际 API 密钥编辑 secret.yaml
   kubectl apply -f k8s/secret.yaml
   ```

   **重要提示**: 切勿将包含真实 API 密钥的 `secret.yaml` 提交到版本控制！

#### 步骤 3：创建存储

```bash
kubectl apply -f k8s/persistentvolumeclaim.yaml
```

#### 步骤 4：部署应用

```bash
# 应用配置
kubectl apply -f k8s/configmap.yaml

# 部署应用
kubectl apply -f k8s/deployment.yaml

# 创建服务
kubectl apply -f k8s/service.yaml
```

#### 步骤 5：（可选）设置 Ingress

如果要对外暴露服务：

```bash
# 复制并编辑 ingress 示例
cp k8s/ingress.yaml.example k8s/ingress.yaml
# 使用您的域名编辑 ingress.yaml
kubectl apply -f k8s/ingress.yaml
```

#### 步骤 6：验证部署

```bash
# 检查 pods 是否运行
kubectl get pods -n claude-code-router

# 检查服务
kubectl get svc -n claude-code-router

# 查看日志
kubectl logs -n claude-code-router -l app=claude-code-router
```

### 方法 2：使用 Helm Chart

Helm 提供更灵活和可管理的应用部署方式。

#### 步骤 1：查看并自定义配置

编辑 `helm/claude-code-router/values.yaml` 或创建自定义配置文件：

```yaml
# custom-values.yaml
config:
  apiKey: "your-secure-api-key"  # 可选：用于路由器身份验证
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
  
  router:
    default: "deepseek,deepseek-chat"
    background: "deepseek,deepseek-chat"
    think: "deepseek,deepseek-reasoner"
    longContext: "openrouter,anthropic/claude-sonnet-4"

ingress:
  enabled: true
  className: nginx
  hosts:
    - host: claude-router.yourdomain.com
      paths:
        - path: /
          pathType: Prefix

persistence:
  enabled: true
  size: 2Gi
```

#### 步骤 2：使用 Helm 安装

```bash
# 使用自定义配置安装
helm install claude-code-router ./helm/claude-code-router -f custom-values.yaml

# 或使用命令行参数安装
helm install claude-code-router ./helm/claude-code-router \
  --set config.apiKey="your-secure-key" \
  --set ingress.enabled=true
```

#### 步骤 3：验证安装

```bash
# 检查发布状态
helm status claude-code-router

# 列出所有发布
helm list

# 获取应用 URL
kubectl get ingress -n default
```

#### 步骤 4：升级配置

需要更新配置时：

```bash
# 使用新配置升级
helm upgrade claude-code-router ./helm/claude-code-router -f custom-values.yaml
```

#### 步骤 5：卸载

```bash
helm uninstall claude-code-router
```

## 配置说明

### 环境变量

您可以在配置中使用 `$VAR_NAME` 或 `${VAR_NAME}` 语法使用环境变量：

```yaml
config:
  providers:
    - name: openrouter
      api_key: "$OPENROUTER_API_KEY"
```

然后在部署中设置环境变量：

```yaml
env:
  - name: OPENROUTER_API_KEY
    valueFrom:
      secretKeyRef:
        name: claude-code-router-secret
        key: OPENROUTER_API_KEY
```

### 使用 Secrets 管理 API 密钥

**选项 1：Helm 配置**（用于开发/测试）：
```yaml
secrets:
  create: true
  apiKeys:
    openrouter: "sk-or-xxx"
    deepseek: "sk-xxx"
```

**选项 2：外部 secret**（推荐用于生产环境）：
```bash
# 手动创建 secret
kubectl create secret generic claude-code-router-secret \
  --from-literal=OPENROUTER_API_KEY='sk-or-xxx' \
  --from-literal=DEEPSEEK_API_KEY='sk-xxx' \
  -n claude-code-router

# 在 values.yaml 中引用
secrets:
  existingSecret: "claude-code-router-secret"
```

### 持久化存储

日志存储在持久卷中。配置存储类和大小：

```yaml
persistence:
  enabled: true
  size: 5Gi
  storageClass: "fast-ssd"  # 使用您集群的存储类
```

## 高级场景

### 1. 高可用性设置

对于生产环境，可以启用水平 Pod 自动扩展：

```yaml
autoscaling:
  enabled: true
  minReplicas: 2
  maxReplicas: 10
  targetCPUUtilizationPercentage: 70
```

### 2. 使用带 TLS 的 Ingress

#### 使用 cert-manager（Let's Encrypt）：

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

### 3. 端口转发测试

用于本地测试而不暴露服务：

```bash
kubectl port-forward -n claude-code-router svc/claude-code-router 3456:3456
```

然后访问：`http://localhost:3456`

## 监控和故障排查

### 查看日志

```bash
# 实时日志
kubectl logs -f -n claude-code-router -l app=claude-code-router

# 特定 pod 的日志
kubectl logs -n claude-code-router <pod-name>
```

### 检查 Pod 状态

```bash
# 列出 pods
kubectl get pods -n claude-code-router

# 详细信息
kubectl describe pod -n claude-code-router <pod-name>
```

### 检查配置

```bash
# 查看当前配置
kubectl get configmap -n claude-code-router claude-code-router-config -o yaml

# 编辑配置
kubectl edit configmap -n claude-code-router claude-code-router-config

# 编辑后重启 pods
kubectl rollout restart deployment -n claude-code-router claude-code-router
```

### 常见问题

1. **Pod 无法启动**：检查日志和事件
   ```bash
   kubectl describe pod -n claude-code-router <pod-name>
   kubectl logs -n claude-code-router <pod-name>
   ```

2. **配置错误**：验证您的 config.json
   ```bash
   kubectl get configmap -n claude-code-router claude-code-router-config -o jsonpath='{.data.config\.json}' | jq .
   ```

3. **PVC 未绑定**：检查存储类可用性
   ```bash
   kubectl get pvc -n claude-code-router
   kubectl describe pvc -n claude-code-router claude-code-router-data
   ```

## 客户端配置

部署后，配置您的 Claude Code 客户端使用路由器：

```bash
# 使用端口转发
export ANTHROPIC_BASE_URL=http://localhost:3456
export ANTHROPIC_AUTH_TOKEN="any-value-if-no-apikey-set"

# 使用 ingress
export ANTHROPIC_BASE_URL=https://claude-router.yourdomain.com
export ANTHROPIC_AUTH_TOKEN="your-router-api-key"  # 如果设置了 APIKEY

# 运行 Claude Code
claude code "编写一个 hello world 程序"
```

## 安全最佳实践

1. **始终使用 secrets 存储 API 密钥** - 切勿在 ConfigMaps 中硬编码
2. **启用 APIKEY 认证** - 保护您的路由器免受未授权访问
3. **使用 TLS/HTTPS** - 使用适当的证书加密流量
4. **实施网络策略** - 限制 pod 间通信
5. **使用 RBAC** - 限制对 Kubernetes 资源的访问
6. **定期更新** - 保持容器镜像更新
7. **监控日志** - 监视可疑活动

## 生产环境检查清单

- [ ] API 密钥存储在 Kubernetes Secrets 中
- [ ] 启用路由器 APIKEY 认证
- [ ] 配置有效证书的 TLS/HTTPS
- [ ] 适当设置资源限制
- [ ] 配置持久化存储
- [ ] 健康检查（存活/就绪）正常工作
- [ ] 启用监控和日志记录
- [ ] 配置备份策略
- [ ] 配置高可用性（如需要）
- [ ] 实施网络策略
- [ ] 计划定期更新

## 支持

更多信息：
- [项目 README](../README.md)
- [GitHub Issues](https://github.com/musistudio/claude-code-router/issues)
- [文档](https://github.com/musistudio/claude-code-router)
