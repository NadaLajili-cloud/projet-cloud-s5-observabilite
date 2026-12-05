# Amélioration 1 : notification de l'alerte (Alertmanager -> webhook)

## Objectif
Compléter la chaîne de supervision : panne -> détection (Prometheus) -> alerte -> notification reçue.

## Mise en place
- Récepteur : pod webhook-receiver (image mendhak/http-https-echo) dans le namespace monitoring, qui affiche dans ses logs chaque requête reçue (manifests/webhook-receiver.yaml).
- Alertmanager : route dédiée pour l'alerte PodRedemarreSouvent vers le receiver webhook-demo, avec send_resolved: true (helm-values/alertmanager-values.yaml).
- Application : helm upgrade monitoring prometheus-community/kube-prometheus-stack -n monitoring --version 94.5.0 -f helm-values/kube-prometheus-stack-values.yaml -f helm-values/alertmanager-values.yaml
- Le sidecar config-reloader recharge la configuration sans redémarrer Alertmanager ("Completed loading of configuration file").

## Test
1. kubectl apply -f manifests/stress-oom.yaml : le pod stress redémarre en boucle (OOMKilled).
2. Après environ 3 minutes, l'alerte passe en Firing et Alertmanager envoie un POST au webhook.
3. kubectl logs -n monitoring deploy/webhook-receiver : message reçu avec "receiver": "webhook-demo", "status": "firing", pod stress, namespace demo, severity warning, summary "Pod stress redémarre souvent".
4. kubectl delete pod stress -n demo : après environ 5 minutes, un second message arrive avec "status": "resolved".

## Vérification rapide
kubectl logs -n monitoring deploy/webhook-receiver | grep -E '"(receiver|status)": "'

## Pour aller plus loin
Remplacer l'URL du webhook par un e-mail (email_configs) ou Slack (slack_configs) sans changer la route.
