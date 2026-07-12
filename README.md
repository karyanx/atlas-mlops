# MLOps Platform (Local K8s Playground)

Production-mirrored MLOps platform running on a local kind cluster.

## Architecture

```
kind cluster (mlops-local)
├── Control Plane (1 node)
└── Worker Nodes (2 nodes)
    ├── Platform Layer
    │   ├── ArgoCD              → GitOps delivery
    │   ├── Ingress NGINX       → Route *.local traffic
    │   ├── Sealed Secrets      → Encrypt secrets for git
    │   └── Prometheus + Grafana → Observability (Phase 6)
    ├── MLOps Layer
    │   ├── MinIO               → S3-compatible storage
    │   ├── MLflow              → Experiment tracking (Phase 4)
    │   ├── Argo Workflows      → Pipeline orchestration (Phase 4)
    │   └── Seldon/KServe       → Model serving (Phase 5)
    └── Application Layer       → Your ML workloads (Phase 7)
```

## Prerequisites

- Docker Desktop or OrbStack
- kind, kubectl, helm, kustomize, kubeseal (all via `brew install`)

## Quick Start

```bash
# 1. Create cluster + install ingress + ArgoCD
./scripts/bootstrap.sh

# 2. Add to /etc/hosts (requires sudo)
sudo bash -c 'echo "127.0.0.1 argocd.local grafana.local minio.local minio-console.local mlflow.local argo.local" >> /etc/hosts'

# 3. Access UIs
# ArgoCD:        http://argocd.local
# MinIO Console: http://minio-console.local
# Grafana:       http://grafana.local (after Phase 6)
# MLflow:        http://mlflow.local (after Phase 4)
```

## ArgoCD Credentials

```bash
# Username: admin
# Password:
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
```

## Project Structure

```
.
├── cluster/                    # Kind config + Helm values for bootstrapping
├── k8s/
│   ├── argocd/
│   │   ├── self/              # ArgoCD self-management + root app-of-apps
│   │   └── apps/
│   │       ├── platform/      # Infra: ingress, sealed-secrets, monitoring
│   │       └── mlops/         # MLOps: minio, mlflow, argo-workflows, serving
│   ├── apps/                  # Raw K8s manifests (jobs, configs)
│   ├── base/                  # Shared resources (secrets, configmaps)
│   └── platform/              # Kustomize overlays (base/local)
└── scripts/                   # Bootstrap and helper scripts
```

## Teardown

```bash
kind delete cluster --name mlops-local
```
