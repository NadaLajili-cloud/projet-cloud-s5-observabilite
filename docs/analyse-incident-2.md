# Analyse de l'incident 2 : indisponibilité de l'application web

## Contexte
L'application nginx (deployment web, namespace demo, 2 réplicas) est rendue indisponible volontairement pour tester les nouvelles alertes (manifests/alertes-supplementaires.yaml).

## Cause
08:34:52 : kubectl scale deployment web -n demo --replicas=0. Plus aucun pod web : le service n'a plus de backend.

## Détection
- Prometheus : kube_deployment_status_replicas_available{namespace="demo", deployment="web"} == 0 pendant 1 minute, l'alerte ApplicationWebIndisponible passe en Firing (severity critical).
- Alertmanager : la route projet = "s5" envoie l'alerte au webhook (webhook-demo).
- Webhook : message reçu avec "alertname": "ApplicationWebIndisponible", "severity": "critical", "status": "firing".

## Résolution
08:41:03 : kubectl scale deployment web -n demo --replicas=2. Les deux pods repassent Running, l'alerte redevient Inactive et Alertmanager envoie un message "status": "resolved".

## Comparaison avec l'incident 1
| | Incident 1 | Incident 2 |
|---|---|---|
| Panne | Pod stress OOMKilled en boucle | Application web sans aucun pod |
| Alerte | PodRedemarreSouvent | ApplicationWebIndisponible |
| Sévérité | warning | critical |
| Impact | Aucun sur l'application web | Service web indisponible |

## Alertes ajoutées
- NoeudMemoireElevee (warning, > 80 %) et NoeudMemoireCritique (critical, > 90 %)
- NoeudCPUEleve (warning, > 80 %)
- ApplicationWebIndisponible (critical)

## Prévention
Garder au moins 2 réplicas, et éviter de modifier le nombre de réplicas en production sans fenêtre de maintenance.
