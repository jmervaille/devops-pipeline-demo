# CLAUDE.md

Rules for AI agents working in this repository. They apply to every change, and especially to anything that can reach a deployment.

## Project

FastAPI app (`app/`), tested with pytest (`tests/`), packaged with a `Dockerfile`, and deployed to AWS ECS Fargate by Terraform (`terraform/`).

- **CI** (`ci.yml`): ruff, pytest, Docker build, Trivy.
- **Deploy** (`deploy.yml`): runs after CI succeeds on `main`. It builds and pushes the image to ECR, then runs `terraform apply -auto-approve` in `terraform/infra`.
- **Terraform plan** (`terraform.yml`): runs on PRs that touch `terraform/`.
- `terraform/bootstrap` is applied once by hand in AWS CloudShell. It holds the state bucket, ECR, the GitHub OIDC provider and the IAM roles.

**Merging to `main` deploys to AWS automatically.** Treat every merge as a production deploy.

## What agents may do

- Work on a feature branch and open a pull request. A human reviews and merges.
- Never push to `main`, merge a PR, or force-push.
- Never run `terraform apply` or `terraform destroy`, and never run AWS commands that create, change or delete resources. Deploys happen only through the `Deploy` workflow after a human merge.
- Do not re-run, cancel or bypass the `Deploy` workflow.
- **Human review before merge.** Every PR needs Jordan's review before it is merged. Agents must not merge on their own, even when CI is green, and must say in the PR that it is waiting for that review.
- **Dependabot PRs:** agents may review and approve them. Approval is not merging. Check that CI is green and read the changelog for breaking changes, and ask for human review if the update is a major version bump or touches the Dockerfile base image or Terraform providers.

## Protected areas (explicit human approval required)

Do not change these unless the user has explicitly asked for that specific change in the current task. Flag the change clearly in the PR description.

- `terraform/bootstrap/`
- IAM roles, policies and trust policies, including the GitHub OIDC subject conditions. Never widen permissions or loosen the `plan` (PRs, read-only) and `deploy` (`main` only) role trust.
- `.github/workflows/`
- Security scanning config: Trivy, CodeQL, Dependabot, and the ruff bandit rules in `pyproject.toml`. Never disable, skip, or weaken them to get a build passing. Fix the finding instead.
- `.mcp.json` (MCP server config). Do not touch it unless asked to.

## Hard rules

- **No secrets or account IDs in files.** No AWS keys, tokens, or account IDs. Authentication is OIDC only. The account ID comes from `vars.AWS_ACCOUNT_ID`.
- **Cost guardrail.** The setup costs a few cents per day. Do not add a NAT gateway, load balancer, or any other recurring-cost resource without approval. Mention any cost impact in the PR.
- **Fixed region.** Everything stays in `eu-west-1`. Do not add regions.

## Before opening a PR

Run these and make sure they pass:

```
ruff check .
ruff format --check .
pytest
```

New behavior needs a test. If `terraform/` changed, CI also runs `terraform fmt -check -recursive terraform` and `terraform validate`. Format Terraform with `terraform fmt` if it is available.

## Git conventions

- Language: English for code, comments, commits and PRs.
- Branch names: `type(scope)/snake_case`, e.g. `feat(infra)/add_terraform_bootstrap`, `fix(app)/handle_empty_payload`. Agent-tooling work may use `agents/<name>`.
- Commits: Conventional Commits, `type(scope): imperative summary` (under 72 chars). The body explains why.
- One logical change per PR. Keep PRs small.
- Every PR must have a body with a description, never an empty one. Write it so that anyone, including someone without context on the task, can understand the aim of the PR. It covers:
  - **Goal:** what problem this solves or what it adds, and why.
  - **Changes:** what was changed, in plain language.
  - **Testing:** how it was verified.
  - **Impact:** whether it touches a protected area or affects what gets deployed or what it costs.
- README and other docs are written in English.
