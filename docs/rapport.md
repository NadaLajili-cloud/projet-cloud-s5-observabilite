# Rapport court – Projet S5 : Observabilité d'un cluster Kubernetes

Étudiante : Nada Lajili – IRS 3 – ISIMA – A.U. 2026-2027
Dépôt : https://github.com/NadaLajili-cloud/projet-cloud-s5-observabilite

## 1. Objectif
Mettre en place la supervision (métriques), la journalisation (logs) et l'alerte d'un cluster Kubernetes, puis analyser un incident simulé de saturation mémoire.

## 2. Environnement
- PC Windows + VirtualBox
- VM Ubuntu 22.04 "K8s-Observabilite" : 2 vCPU, 6 Go RAM, 40 Go disque
- Réseau : NAT (10.0.2.15) + Host-only (192.168.56.103)

## 3. Choix techniques

| Composant | Choix | Justification |
|---|---|---|
| Kubernetes | k3s | Distribution légère, installée en une commande, adaptée à une seule VM aux ressources limitées. |
| Installation | Helm | Déploiement reproductible ; les values sont versionnées dans le dépôt Git. |
| Métriques | kube-prometheus-stack | Regroupe Prometheus, Grafana, Alertmanager, node-exporter, kube-state-metrics et des règles par défaut. Rétention réduite à 2 jours pour économiser le disque. |
| Logs | Loki + Promtail (loki-stack) | Plus léger qu'ELK, intégré nativement à Grafana. Grafana du chart désactivé pour réutiliser celui de kube-prometheus-stack. |
| Alerte | PrometheusRule | Alerte PodRedemarreSouvent sur kube_pod_container_status_restarts_total, avec le label release: monitoring pour être détectée par l'opérateur Prometheus. |
| Application de test | nginx (2 réplicas) | Application simple servant de référence face au pod en panne. |
| Incident | Pod polinux/stress | Allocation de 300M avec une limite de 100Mi pour provoquer un OOMKilled reproductible. |

## 4. Résultats
- Cluster k3s fonctionnel, tous les pods Running.
- Prometheus collecte les métriques des noeuds et des pods (Status > Targets).
- Deux tableaux de bord Grafana : Node Exporter Full (ID 1860) et Kubernetes / Compute Resources / Pod.
- Logs centralisés dans Loki et consultables dans Grafana Explore.
- Alerte PodRedemarreSouvent passée en Firing pendant l'incident, puis revenue à Inactive.
- Incident analysé : docs/analyse-incident.md.

## 5. Difficultés rencontrées et solutions

| Difficulté | Solution |
|---|---|
| Ressources limitées du PC : la VM avait 4 vCPU au départ. | Passage à 2 vCPU et ajustement de la RAM, désactivation du swap pour Kubernetes. |
| Nombreux redémarrages de pods système (traefik, grafana, operator...) liés à la mémoire limitée et aux redémarrages de la VM. | Surveillance avec kubectl get pods -A ; les pods reviennent Running automatiquement grâce à Kubernetes. |
| Loki : la version de l'image par défaut posait problème (release réinstallée, revision 2). | Mise à jour avec helm upgrade en fixant loki.image.tag=2.9.10. |
| Manifests appliqués directement depuis le terminal, sans fichiers sauvegardés. | Export depuis le cluster avec kubectl get ... -o yaml, puis nettoyage du manifest de l'alerte. |
| Copier-coller impossible entre Windows et la VM (Guest Additions non installées). | Utilisation d'un navigateur dans la VM ou saisie manuelle. |
| GitHub refuse le mot de passe pour git push. | Création d'un Personal Access Token (scope repo), supprimé après le push. |

## 6. Conclusion
La chaîne d'observabilité Prometheus + Grafana + Loki permet de détecter un incident (alerte), d'en voir l'impact (métriques) et d'en trouver la cause (logs, kubectl describe). L'incident OOMKilled a été détecté, expliqué et résolu sans impact sur l'application web.

Améliorations possibles : envoi des alertes par e-mail ou Slack via Alertmanager, stockage persistant pour Prometheus et Loki, cluster multi-noeuds.
