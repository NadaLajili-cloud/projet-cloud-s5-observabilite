# Analyse de l'incident : saturation mémoire du pod stress

## Contexte
Cluster k3s (1 noeud) supervisé par Prometheus, Grafana et Loki. Un pod "stress" a été déployé dans le namespace demo avec une limite mémoire de 100Mi alors qu'il tente d'allouer 300M.

## Cause
Le conteneur dépasse sa limite mémoire (100Mi). Le noyau le tue (OOMKilled, code de sortie 137) et Kubernetes le redémarre en boucle (CrashLoopBackOff).

## Détection
- Prometheus : l'alerte PodRedemarreSouvent passe en Firing (pod "stress").
- Grafana : la métrique kube_pod_container_status_restarts_total du pod stress monte jusqu'à 6, tandis que les pods web restent à 0.
- kubectl describe : Reason OOMKilled, Exit Code 137, Restart Count 5, limite 100Mi.
- Loki : logs du pod stress visibles avec la requête {namespace="demo", pod="stress"}.

## Résolution
Suppression du pod fautif : kubectl delete pod stress -n demo. Les pods web n'ont pas été impactés. L'alerte repasse à Inactive.

## Prévention
Dimensionner les limites mémoire selon la consommation réelle, et surveiller les redémarrages avec l'alerte PodRedemarreSouvent.
