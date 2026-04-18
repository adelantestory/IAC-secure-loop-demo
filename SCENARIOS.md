# Scenarios — Customer Question → Branch Map

| Customer question | Switch to | What to point at |
|---|---|---|
| "What does inherited IaC typically look like?" | `main` | `infra/bicep/main.bicep`. Walk the monolith naturally — don't pre-load for what's wrong. |
| "What stops someone from committing secrets in IaC?" | `demo/02-gates-catch` § Gate 1 | Push protection blocking the storage account key. Emphasize: IaC files are where secrets hide most. |
| "How does security scanning work for Bicep?" | `demo/02-gates-catch` § Gate 2 | MSDO Template Analyzer findings. Show both the PR comments and the Security tab SARIF view. |
| "Does this work with Terraform too?" | `demo/05-terraform-lens` | Same misconfigurations, same scanning, different language. The gates are language-agnostic. |
| "How does Copilot know our IaC standards?" | `main` § `.github/instructions/bicep.instructions.md` | Path-specific instructions. Explain: standards-as-prompt, applied per file type. |
| "Can Copilot actually refactor a monolith into modules?" | `demo/01-copilot-audit` + `demo/03-hardened` | Show the agent's PR diff, then the clean module tree on the hardened branch. |
| "What does the pipeline look like before and after?" | `main` § `.github/workflows/deploy.yml` vs `demo/03-hardened` § `.github/workflows/infra-pipeline.yml` | Side by side: 1-stage push-to-deploy vs 5-stage gated pipeline. |
| "How do we get visibility into what agents are doing to our IaC?" | `demo/02-gates-catch` § Gate 2 | SARIF in Security tab + mention Defender for Cloud DevOps connector for centralized view. |
| "Can Copilot add tags and diagnostic settings?" | `demo/03-hardened` § modules | Show any module file — every resource has tags and a diagnostic settings resource. |
| "What does Copilot look like in the terminal for IaC work?" | `demo/04-cli-workflow` | `gh copilot explain`, `gh copilot suggest` for az cli, terminal Bicep authoring. |
| "What about what-if — can we preview changes?" | `demo/02-gates-catch` § Gate 4 | The what-if output showing the infrastructure diff in human-readable form. |
| "How do we configure this for our own repos?" | Practitioner walkthrough (private kit) | Send the relevant sections after the meeting. |

## When you get caught off-guard

Default to `demo/02-gates-catch/GATES-CATCH.md` and find the closest gate. The gate-by-gate document handles most adjacent questions.

If the question is about a specific Azure resource type not in the demo (AKS, Container Apps, etc.), say: "The gates work the same way regardless of resource type — MSDO Template Analyzer covers all ARM/Bicep resources. I can show you with this App Service + SQL pattern and it applies directly to your stack."
