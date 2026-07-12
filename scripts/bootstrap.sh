#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== MLOps Platform Bootstrap ==="
echo ""

# --- Phase 1: Cluster ---
if ! kind get clusters 2>/dev/null | grep -q "mlops-local"; then
  echo "[Phase 1] Creating kind cluster..."
  kind create cluster --config "$ROOT_DIR/cluster/kind-config.yaml"
else
  echo "[Phase 1] Cluster 'mlops-local' already exists ✓"
fi

kubectl config use-context kind-mlops-local
echo ""

# --- Phase 1: Ingress ---
if ! helm list -n ingress-nginx 2>/dev/null | grep -q "ingress-nginx"; then
  echo "[Phase 1] Installing ingress-nginx..."
  helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx --force-update >/dev/null 2>&1
  helm install ingress-nginx ingress-nginx/ingress-nginx \
    --namespace ingress-nginx --create-namespace \
    -f "$ROOT_DIR/cluster/ingress-values.yaml"
  echo "Waiting for ingress controller..."
  kubectl wait --namespace ingress-nginx \
    --for=condition=ready pod \
    --selector=app.kubernetes.io/component=controller \
    --timeout=120s
else
  echo "[Phase 1] ingress-nginx already installed ✓"
fi
echo ""

# --- Phase 2: ArgoCD ---
if ! helm list -n argocd 2>/dev/null | grep -q "argocd"; then
  echo "[Phase 2] Installing ArgoCD..."
  helm repo add argo https://argoproj.github.io/argo-helm --force-update >/dev/null 2>&1
  helm install argocd argo/argo-cd \
    --namespace argocd --create-namespace \
    -f "$ROOT_DIR/cluster/argocd-values.yaml"
  echo "Waiting for ArgoCD server..."
  kubectl wait --namespace argocd \
    --for=condition=ready pod \
    --selector=app.kubernetes.io/name=argocd-server \
    --timeout=180s
else
  echo "[Phase 2] ArgoCD already installed ✓"
fi
echo ""

# --- Phase 3: Apply ArgoCD Applications (sealed-secrets + minio) ---
echo "[Phase 3] Applying ArgoCD Applications..."
kubectl apply -f "$ROOT_DIR/k8s/argocd/apps/platform/sealed-secrets.yaml"
kubectl apply -f "$ROOT_DIR/k8s/argocd/apps/mlops/minio.yaml"
echo ""

# --- Apply shared secrets to relevant namespaces ---
echo "[Phase 3] Applying shared MinIO credentials..."
kubectl create namespace minio --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace mlflow --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace argo --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f "$ROOT_DIR/k8s/base/secrets/minio-credentials.yaml" -n mlflow
kubectl apply -f "$ROOT_DIR/k8s/base/secrets/minio-credentials.yaml" -n argo
echo ""

# --- Print status ---
echo "=== Bootstrap Complete ==="
echo ""
echo "ArgoCD Applications:"
kubectl get applications -n argocd 2>/dev/null || echo "  (none yet - takes a moment to appear)"
echo ""
echo "ArgoCD UI:  http://argocd.local"
echo "  username: admin"
echo "  password: $(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' 2>/dev/null | base64 -d || echo 'run: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d')"
echo ""
echo "MinIO Console: http://minio-console.local (after sync)"
echo "  username: minioadmin"
echo "  password: minioadmin"
echo ""
echo "Add to /etc/hosts:"
echo "  127.0.0.1 argocd.local grafana.local minio.local minio-console.local"
echo ""
