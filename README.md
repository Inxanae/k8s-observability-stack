# Full-Stack Observability Platform — Prometheus, Grafana & Loki on Kubernetes

**Author:** Vignesh V | vignesh.vellaidurai@gmail.com
**Duration:** Jan 2026 – Feb 2026
**Stack:** Prometheus · Grafana · Loki · Alertmanager · Kubernetes · Helm · AWS CloudWatch · Node Exporter

---

## What This Project Does

Deploys a production-grade observability stack on Kubernetes. Collects metrics from 20+ microservices, centralises logs from all pods with Loki, and delivers correlated dashboards in Grafana — so you can trace any incident from alert → metric → log in a single pane.

**Key outcomes:**
- 45% reduction in Mean Time to Resolution (MTTR)
- 10+ Grafana dashboards (cluster health, app performance, AWS costs)
- Critical alerts routed to Slack and PagerDuty with runbook links

---

## Project Structure

```
k8s-observability-stack/
├── prometheus/
│   └── prometheus-values.yaml     # kube-prometheus-stack Helm values
│                                  # (scrape configs, SLI/SLO recording rules)
├── alertmanager/
│   ├── alertmanager-config.yaml   # Routing: warning→Slack, critical→PagerDuty
│   └── alert-rules.yaml           # PrometheusRules (latency, error rate, pods)
├── loki/
│   └── loki-values.yaml           # Loki + Promtail config (S3 backend)
├── grafana/
│   └── dashboards/
│       └── cluster-health.json    # Cluster overview dashboard
└── scripts/
    └── deploy.sh                  # One-command full stack deploy
```

---

## Prerequisites

| Tool      | Version  |
|-----------|----------|
| AWS CLI   | >= 2.x   |
| kubectl   | >= 1.29  |
| Helm      | >= 3.12  |

EKS cluster must be running (see gitops-argocd-eks project).

---

## How to Run

### Option A — One Command Deploy

```bash
chmod +x scripts/deploy.sh
./scripts/deploy.sh gitops-eks-prod ap-south-1
```

You can also export an AWS profile before running the script:

```bash
export AWS_PROFILE=prod
./scripts/deploy.sh gitops-eks-prod ap-south-1
```

This will:
1. Configure kubectl for your EKS cluster
2. Install kube-prometheus-stack (Prometheus + Grafana + Alertmanager)
3. Install Loki + Promtail for log aggregation
4. Apply all alert rules and routing config

### Option B — Manual Step-by-Step

```bash
# 1. Create namespace
kubectl create namespace monitoring

# 2. Add Helm repos
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# 3. Deploy kube-prometheus-stack
helm upgrade --install kube-prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --values prometheus/prometheus-values.yaml \
  --wait --timeout 10m

# 4. Deploy Loki
helm upgrade --install loki grafana/loki-stack \
  --namespace monitoring \
  --values loki/loki-values.yaml

# 5. Apply alerts
kubectl apply -f alertmanager/alert-rules.yaml
kubectl apply -f alertmanager/alertmanager-config.yaml
```

### Access Grafana

```bash
kubectl port-forward svc/kube-prometheus-grafana 3000:80 -n monitoring
```
Open http://localhost:3000
- Username: `admin`
- Password: `changeme123` (change in prometheus-values.yaml)

### Import Dashboard

```bash
# Import cluster-health dashboard via Grafana API
curl -X POST http://admin:changeme123@localhost:3000/api/dashboards/import \
  -H "Content-Type: application/json" \
  -d @grafana/dashboards/cluster-health.json
```

### Secrets Required (for Alertmanager)

```bash
# PagerDuty routing key
kubectl create secret generic pagerduty-secret \
  --from-literal=routing-key=<your-pagerduty-key> \
  -n monitoring

# Slack webhook
kubectl create secret generic slack-secret \
  --from-literal=webhook-url=<your-slack-webhook> \
  -n monitoring
```

---

## Cleanup

```bash
helm uninstall kube-prometheus -n monitoring
helm uninstall loki -n monitoring
kubectl delete namespace monitoring
```
