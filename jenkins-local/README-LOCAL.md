# Jenkins local EcomFlow (Stage View sur localhost)

## Démarrage

```powershell
cd jenkins-local
.\start.ps1
```

Le script démarre SonarQube et Jenkins, génère les secrets dans `.env` (ignoré par Git),
crée le token Sonar et le webhook, puis Jenkins se configure seul (`casc.yaml`) :
JDK17, Maven-3.9, NodeJS-24, SonarScanner, installation `SonarQube`, credentials
(`sonar-token`, `staging-db-password`, `staging-jwt-secret`) et 3 jobs.

> Jenkins clone le dépôt Git local (branche `master`) : **commitez** vos modifications
> (`git add -A && git commit -m "ci"`) avant de lancer un build.

## Jobs

| Job | Rôle |
|---|---|
| `ecomflow-backend` | `Jenkinsfile` (Spring Boot) |
| `ecomflow-frontend` | `ecommerce-frontend/Jenkinsfile` (React/Vite) |
| `ecomflow-all` | backend puis frontend (le frontend rejoint le réseau staging du backend) |

La vue **Stage View** (plugin `pipeline-stage-view`) s'affiche sur la page de chaque job :
http://localhost:8090/job/ecomflow-backend/ et http://localhost:8090/job/ecomflow-frontend/

## Stages

**Backend** : CHECKOUT → BUILD → QUALITY → SECURITY → DEPLOY
**Frontend** : CHECKOUT → BUILD → QUALITY → SECURITY → DEPLOY

Après déploiement : backend http://localhost:8081/actuator/health, frontend http://localhost:8082/

## Remarques

- Dependency-Check télécharge la base NVD : le 1er run est long sans clé API NVD
  (créez un credential « Secret text » et passez son ID dans `NVD_API_KEY_CREDENTIALS_ID`).
- Arrêt : `docker compose down` (garde les données) ou `docker compose down -v` (remet tout à zéro).
