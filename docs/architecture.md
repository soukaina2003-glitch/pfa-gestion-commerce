# Architecture

```mermaid
flowchart LR
  Dev -->|push| Git --> Jenkins
  Jenkins --> Sonar[SonarQube]
  Jenkins --> Sec[Gitleaks / Trivy]
  Jenkins -->|images| GHCR
  Jenkins -->|kubectl| K3s
  Terraform -->|VNet, VM| Azure
  Ansible -->|installe| K3s
  subgraph K3s
    Traefik -->|TLS| dev & recette & prod
    Prometheus --> Grafana
    Prometheus --> Alertmanager --> Slack
    Alloy --> Loki --> Grafana
  end
  GHCR --> K3s
```
