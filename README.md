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
- [x] Infra AWS avec Terraform (OIDC, ECR, ECS Fargate) : code �crit, bootstrap � appliquer
- [ ] CD : déploiement automatique sur AWS
- [ ] Observabilité

## AWS architecture

```
GitHub Actions --OIDC--> IAM role --> ECR (image) --> ECS Fargate (default VPC, public IP)
                                  \--> S3 (Terraform state, native locking)
```

- `terraform/bootstrap`: applied once by hand in AWS CloudShell. Creates the state bucket, the ECR repository, the GitHub OIDC provider and two roles.
- `terraform/infra`: applied by the `Deploy` workflow on each merge to `main`.
- Security: no AWS access key anywhere. The `plan` role is read-only and only trusts pull requests; the `deploy` role only trusts the `main` branch and has scoped permissions.
- Cost: no NAT gateway and no load balancer, a few cents per day. Set `desired_count=0` to stop compute.
