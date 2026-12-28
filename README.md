# devops-pipeline-demo

Pipeline CI/CD complète construite pour apprendre et démontrer : FastAPI -> GitHub Actions -> Docker -> GHCR, puis AWS (Terraform + ECS Fargate).

## Pipeline

```
push / PR -> ruff (lint) -> pytest -> docker build -> push GHCR (sur main uniquement)
```

## Feuille de route
- [x] API FastAPI + tests
- [x] CI : lint, tests, build et push de l'image
- [x] Sécurité : Trivy (deps + image), CodeQL, Dependabot, règles bandit via ruff
- [ ] Infra AWS avec Terraform (OIDC, ECR, ECS Fargate)
- [ ] CD : déploiement automatique sur AWS
- [ ] Observabilité
