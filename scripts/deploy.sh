#!/usr/bin/env bash
# Deploy full observability stack - Author: Vignesh V
set -euo pipefail

NAMESPACE="${NAMESPACE:-monitoring}"
CLUSTER_NAME="${1:-}"
AWS_REGION="${2:-ap-south-1}"

require_command() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "ERROR: Required command '$1' not found"
    exit 1
  }
}

require_command aws
require_command kubectl
require_command helm

if [[ -z "$CLUSTER_NAME" ]]; then
  echo "Usage: $0 <eks-cluster-name> [aws-region]"
  echo "Example: $0 gitops-eks-prod ap-south-1"
  exit 1
fi

echo "==> Updating kubeconfig for $CLUSTER_NAME in $AWS_REGION"
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$AWS_REGION"

echo "==> Creating monitoring namespace"
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

echo "==> Adding Helm repos"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update

echo "==> Deploying kube-prometheus-stack"
helm upgrade --install kube-prometheus prometheus-community/kube-prometheus-stack \
  --namespace "$NAMESPACE" \
  --create-namespace \
  --values prometheus/prometheus-values.yaml \
  --wait --timeout 15m \
  --atomic

echo "==> Deploying Loki"
helm upgrade --install loki grafana/loki-stack \
  --namespace "$NAMESPACE" \
  --values loki/loki-values.yaml \
  --wait --timeout 10m \
  --atomic

echo "==> Applying alert rules and routing"
kubectl apply -f alertmanager/alert-rules.yaml
kubectl apply -f alertmanager/alertmanager-config.yaml

echo "==> Waiting for monitoring workloads"
kubectl rollout status deploy/kube-prometheus-stack-grafana -n "$NAMESPACE" --timeout=10m || true
kubectl rollout status statefulset/loki -n "$NAMESPACE" --timeout=10m || true

echo "==> Deployment complete"
echo "    kubectl port-forward svc/kube-prometheus-grafana 3000:80 -n $NAMESPACE"
echo "    http://localhost:3000  (admin / changeme123)"
