# Installation

Prérequis : compte AWS (`aws configure`), Terraform >= 1.10, Ansible, Docker, une clé `~/.ssh/id_ed25519`, un webhook Slack, un token GitHub (`write:packages`).

**Coût** : une VM t3.xlarge est payante. Exécuter `make down` après chaque séance.

## Infrastructure
```sh
export TF_STATE_BUCKET=ecomflow-state-<unique> ADMIN_CIDR=<votre_ip>/32 SLACK_WEBHOOK_URL=<url>
make bootstrap   # une seule fois
make up          # crée tout ; make rebuild détruit puis recrée
```
## Jenkins
Dans `jenkins-local/.env`, ajouter `REGISTRY_USER` (minuscules) et `REGISTRY_TOKEN`, puis `docker compose up -d --build`.
Lancer `ecomflow-backend` puis `ecomflow-frontend` une première fois. Rendre les deux paquets GHCR publics (sinon le cluster ne peut pas les télécharger).

## Accès
- `https://dev.<IP>.nip.io`, `recette.`, `prod.` (certificat auto-signé)
- Grafana : `KUBECONFIG=./kubeconfig kubectl -n monitoring port-forward svc/monitoring-grafana 3000:80`
- Mot de passe : secret `monitoring-grafana`, clé `admin-password`

## Rollback
`sh ci/rollback.sh backend prod`

## Tests des alertes
- BackendIndisponible : `kubectl -n dev delete hpa backend && kubectl -n dev scale deploy/backend --replicas=0`
- TauxErreursEleve / LatenceElevee / MemoireElevee : générer de la charge (`hey`, `k6`) ou abaisser temporairement le seuil.

## Protection de branche (GitHub)
Settings > Branches : protéger `main`, imposer une pull request.
