# IaC Secure Loop — Demo

A working reference implementation showing how **GitHub Copilot, Copilot coding agent, Copilot CLI, and GitHub Advanced Security** apply to Infrastructure as Code across the full SDLC — from inherited mess to production-ready.

## The scenario

Your team inherited Azure infrastructure defined in a monolithic Bicep file. It deploys. It runs. It has never been through a security review. There are no modules, no tests, no tags, no diagnostic settings, and the deployment pipeline is push-to-deploy with no gates.

This demo walks through what happens when you point Copilot and GHAS at that inherited IaC:

| Problem | Type | Caught by |
|---|---|---|
| Hardcoded storage key + SQL password in app settings | Secret | Push protection |
| SQL firewall allowing all traffic (0.0.0.0 - 255.255.255.255) | Misconfiguration | MSDO IaC scan (Template Analyzer) |
| Key Vault with soft-delete disabled, public network access | Misconfiguration | MSDO IaC scan |
| NSG allowing SSH from any source | Misconfiguration | MSDO IaC scan |
| App Service HTTP-only, FTP enabled | Design gap | Copilot code review (flagged for human) |
| No diagnostic settings on any resource | Design gap | Copilot code review (flagged for human) |

But catching problems is only half the story. Copilot also **improves** the IaC:

| Enhancement | Source | Before → After |
|---|---|---|
| Modularization | Coding agent | 1 monolithic file → 6-file module tree |
| Parameter extraction | Copilot in IDE | 1 hardcoded param → 7 typed params with decorators |
| Resource tags | Copilot in IDE | 0 tags → 5 standard tags on every resource |
| Diagnostic settings | Coding agent | 0 → Log Analytics + diagnostic settings on all resources |
| Pipeline maturity | Coding agent + IDE | 1-stage deploy → 5-stage gated pipeline |

**Demo thesis:** Copilot doesn't just guard your IaC — it matures it.

## Branch map

| Branch | What it shows |
|---|---|
| `main` | The inherited mess. Monolithic Bicep, six misconfigurations, basic pipeline. |
| `demo/01-copilot-audit` | Copilot coding agent's remediation + improvement PR. |
| `demo/02-gates-catch` | Gate-by-gate walkthrough (`GATES-CATCH.md`) — what each gate catches and misses. |
| `demo/03-hardened` | Production-ready end state. Modular, parameterized, tagged, observable, gated pipeline. |
| `demo/04-cli-workflow` | Copilot CLI for IaC — `gh copilot explain`, `gh copilot suggest`, terminal Bicep authoring. |
| `demo/05-terraform-lens` | Same infrastructure in Terraform with the same misconfigurations — shows gates are language-agnostic. |

## What's in the repo

```
infra/
  bicep/                    Bicep files (primary IaC language)
  terraform/                Terraform files (secondary lens, same Azure resources)
.github/
  workflows/                CI/CD pipeline (inherited mess on main, hardened on demo/03)
  copilot-instructions.md   Repo-level Copilot governance
  instructions/
    bicep.instructions.md   Path-specific Copilot instructions for Bicep files
scripts/
  reset.sh                  Restore demo to clean state (<60 seconds)
seeded-issues/              Issue templates driving the demo narrative
docs/                       Architecture docs and decision records
SCENARIOS.md                Customer question → branch lookup
```

## Getting started

```bash
# Clone the repo
git clone <repo-url> && cd iac-secure-loop-demo

# View the inherited mess
cat infra/bicep/main.bicep

# Switch to the hardened end state to compare
git checkout demo/03-hardened
ls infra/bicep/modules/
```

## Reproducing on your own org

Fork this repo into your GitHub org, then:

1. Enable GitHub Advanced Security (push protection, secret scanning)
2. Add the MSDO GitHub Action workflow (already present on `demo/03-hardened`)
3. Enable Copilot code review on the repo
4. Configure branch protection on `main` (require PR, require status checks, require CODEOWNER review)
5. Push `demo/01-copilot-audit` as a PR against `main` and watch the gates fire

## IaC languages covered

**Bicep** is the primary language. All demo branches use Bicep as the main IaC surface. The `.github/instructions/bicep.instructions.md` file provides path-specific Copilot instructions for Bicep authoring.

**Terraform** is the secondary lens on `demo/05-terraform-lens`. The same Azure resources, the same misconfigurations, the same scanning — different language. This branch exists for customers who use Terraform and want to see that the gates work regardless of IaC tool.

## What this demo does not cover

- ARM templates (legacy — customers should migrate to Bicep)
- Multi-cloud IaC (AWS, GCP)
- Custom CodeQL queries for IaC
- Defender for Cloud DevOps connector setup (covered in companion materials)
- Drift detection and reconciliation (a valid follow-up engagement topic)

## License

MIT. Fork freely.
