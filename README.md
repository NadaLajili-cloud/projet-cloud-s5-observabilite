# Projet S5 - Observabilité d'un cluster Kubernetes

Déploiement de services cloud - ISIMA IRS 3 - A.U. 2026-2027

## Objectif
Mettre en place une solution de supervision et de journalisation pour un cluster Kubernetes :
- Prometheus collecte les métriques des noeuds et des pods.
- Grafana visualise ces métriques (2 tableaux de bord).
- Loki + Promtail centralisent les logs des pods.
- Une alerte Prometheus détecte les pods qui redémarrent souvent.
- Un incident simulé (saturation mémoire) est détecté et analysé.

## Architecture

    PC Windows (VirtualBox)
    └── VM Ubuntu 22.04 "K8s-Observabilite" (2 vCPU, 6 Go RAM)
        NAT : 10.0.2.15 | Host-only : 192.168.56.103
        └── k3s (cluster 1 noeud)
            ├── namespace monitoring
            │   ├── Prometheus + Alertmanager + node-exporter + kube-state-metrics
            │   ├── Grafana
            │   └── Loki + Promtail (DaemonSet)
            └── namespace demo
                ├── nginx (2 réplicas) + Service
                └── pod stress (incident simulé)

Flux :
- node-exporter et kube-state-metrics exposent les métriques -> Prometheus les collecte.
- Promtail lit les logs des conteneurs sur le noeud -> Loki les stocke.
- Grafana interroge Prometheus (métriques) et Loki (logs).
- La règle PrometheusRule "alerte-demo" déclenche l'alerte PodRedemarreSouvent.

## Choix techniques
- k3s : distribution Kubernetes légère, adaptée à une seule VM avec peu de ressources.
- Helm : installation reproductible de kube-prometheus-stack et loki-stack.
- kube-prometheus-stack : Prometheus, Grafana, Alertmanager et règles par défaut en un seul chart.
- Loki : stockage de logs léger, intégré nativement à Grafana.

## Structure du dépôt

    docs/analyse-incident.md                  Analyse de l'incident (cause, détection, résolution)
    helm-values/kube-prometheus-stack-values.yaml
    helm-values/loki-stack-values.yaml
    manifests/alert-pod.yaml                  PrometheusRule (alerte PodRedemarreSouvent)
    manifests/demo-nginx.yaml                 Application de test nginx
    manifests/stress-oom.yaml                 Pod de simulation de saturation mémoire

## Installation

1. Préparer Ubuntu

    sudo apt update && sudo apt upgrade -y
    sudo apt install -y curl git vim
    sudo swapoff -a

2. Installer k3s

    curl -sfL https://get.k3s.io | sh -
    mkdir -p ~/.kube
    sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
    sudo chown $USER ~/.kube/config
    export KUBECONFIG=~/.kube/config
    kubectl get nodes

3. Installer Helm

    curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

4. Prometheus + Grafana

    helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
    helm repo update
    helm install monitoring prometheus-community/kube-prometheus-stack \
      -n monitoring --create-namespace -f helm-values/kube-prometheus-stack-values.yaml

5. Loki + Promtail

    helm repo add grafana https://grafana.github.io/helm-charts
    helm repo update
    helm install loki grafana/loki-stack -n monitoring -f helm-values/loki-stack-values.yaml

6. Application de test et alerte

    kubectl create namespace demo
    kubectl apply -f manifests/demo-nginx.yaml
    kubectl apply -f manifests/alert-pod.yaml

## Utilisation

Grafana (http://localhost:3000, utilisateur admin) :

    kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
    kubectl get secret monitoring-grafana -n monitoring -o jsonpath="{.data.admin-password}" | base64 -d

Prometheus (http://localhost:9090) :

    kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090

- Status > Targets : vérifier que les cibles (noeuds, pods) sont UP.
- Alerts : état de l'alerte PodRedemarreSouvent.

Loki dans Grafana :
- Source de données : http://loki:3100
- Explore > Loki, exemples : {namespace="monitoring"} ou {namespace="demo", pod="stress"}

Tableaux de bord :
- Node Exporter Full (ID 1860) : CPU, mémoire, disque et réseau du noeud.
- Kubernetes / Compute Resources / Pod : consommation CPU et mémoire par pod.

## Interprétation des indicateurs
- CPU / mémoire du noeud : une utilisation durablement proche de 100 % indique un manque de ressources.
- Mémoire d'un pod (working set) proche de sa limite : risque d'OOMKilled.
- kube_pod_container_status_restarts_total : un compteur qui augmente signale un pod instable (crash, OOM).
- Targets DOWN dans Prometheus : un composant n'est plus supervisé.
- Logs Loki : donnent la cause applicative ou système d'un redémarrage.

## Alerte configurée
PodRedemarreSouvent : increase(kube_pod_container_status_restarts_total{namespace="demo"}[5m]) > 1 pendant 1 minute, sévérité warning.

## Incident simulé

    kubectl apply -f manifests/stress-oom.yaml
    kubectl get pods -n demo -w
    kubectl describe pod stress -n demo
    kubectl delete pod stress -n demo

Le pod alloue 300M avec une limite de 100Mi : OOMKilled (code 137), puis CrashLoopBackOff.
Analyse complète : docs/analyse-incident.md

## Installation en une commande

    git clone https://github.com/NadaLajili-cloud/projet-cloud-s5-observabilite.git
    cd projet-cloud-s5-observabilite
    ./install.sh

Le script est idempotent : il installe ce qui manque (k3s, Helm, charts, manifests) et laisse le reste inchangé. Trace d'exécution : docs/install-log.txt

## Améliorations réalisées
1. Notification de l'alerte : Alertmanager envoie les alertes du projet (label projet=s5) vers un webhook interne, messages firing et resolved (docs/notification-alerte.md).
2. Alertes supplémentaires : mémoire et CPU du noeud (warning/critical) et application web indisponible, avec un deuxième scénario de panne (docs/analyse-incident-2.md).
3. Script install.sh : installation reproductible avec les values Helm versionnées.

Correction : loki.isDefault: false dans les values Loki, sinon Grafana refuse de démarrer (deux sources de données par défaut).
