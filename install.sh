#!/usr/bin/env bash
# Installation complète du projet S5 : k3s + Prometheus/Grafana + Loki + alertes + app demo
set -euo pipefail
cd "$(dirname "$0")"

echo "[1/6] k3s"
if ! command -v k3s >/dev/null 2>&1; then
  curl -sfL https://get.k3s.io | sh -
fi
mkdir -p "$HOME/.kube"
sudo cp /etc/rancher/k3s/k3s.yaml "$HOME/.kube/config"
sudo chown "$USER" "$HOME/.kube/config"
export KUBECONFIG="$HOME/.kube/config"
kubectl wait --for=condition=Ready node --all --timeout=180s

echo "[2/6] Helm"
if ! command -v helm >/dev/null 2>&1; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

echo "[3/6] Dépôts Helm"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
helm repo update

echo "[4/6] Prometheus + Grafana + Alertmanager"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  -n monitoring --create-namespace --version 94.5.0 \
  -f helm-values/kube-prometheus-stack-values.yaml \
  -f helm-values/alertmanager-values.yaml \
  --wait --timeout 10m

echo "[5/6] Loki + Promtail"
helm upgrade --install loki grafana/loki-stack \
  -n monitoring --version 2.10.3 \
  -f helm-values/loki-stack-values.yaml \
  --wait --timeout 10m

echo "[6/6] Alertes, webhook et application demo"
kubectl create namespace demo --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f manifests/alert-pod.yaml
kubectl apply -f manifests/alertes-supplementaires.yaml
kubectl apply -f manifests/webhook-receiver.yaml
kubectl apply -f manifests/demo-nginx.yaml

echo "Installation terminée."
echo "Grafana : kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80"
echo "Étape manuelle : ajouter la source Loki dans Grafana (http://loki.monitoring.svc.cluster.local:3100)"
