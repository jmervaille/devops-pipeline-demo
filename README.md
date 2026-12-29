# devops-pipeline-demo

A complete CI/CD pipeline built to learn and demonstrate: FastAPI -> GitHub Actions -> Docker -> GHCR, then AWS (Terraform + ECS Fargate).

## Pipeline

```
push / PR -> ruff (lint) -> pytest -> docker build -> push GHCR (on main only)
```

## Roadmap
- [x] FastAPI API + tests
- [x] CI: lint, tests, image build and push
- [x] Security: Trivy (deps + image), CodeQL, Dependabot, bandit rules via ruff
- [x] AWS infrastructure with Terraform (OIDC, ECR, ECS Fargate): code written, bootstrap still to be applied
- [ ] CD: automatic deployment to AWS
- [ ] Observability

## AWS architecture

```
GitHub Actions --OIDC--> IAM role --> ECR (image) --> ECS Fargate (default VPC, public IP)
                                  \--> S3 (Terraform state, native locking)
```

- `terraform/bootstrap`: applied once by hand in AWS CloudShell. Creates the state bucket, the ECR repository, the GitHub OIDC provider and two roles.
- `terraform/infra`: applied by the `Deploy` workflow on each merge to `main`.
- Security: no AWS access key anywhere. The `plan` role is read-only and only trusts pull requests; the `deploy` role only trusts the `main` branch and has scoped permissions.
- Cost: no NAT gateway and no load balancer, a few cents per day. Set `desired_count=0` to stop compute.

## Data ingestion

```
aws s3 cp records.json s3://<project>-ingest-<account>/incoming/ -> Lambda -> DynamoDB (<project>-records)
```

- Upload a `.json` file under `incoming/`: either a JSON array of objects or JSON Lines. Every record needs a string `id`, which is the table key; re-uploading the same `id` overwrites it.
- Code: `ingest_lambda/handler.py`. Infrastructure: `terraform/infra/ingest.tf`.
- Cost: S3, DynamoDB (on-demand) and Lambda are pay-per-use, so effectively nothing when idle.
