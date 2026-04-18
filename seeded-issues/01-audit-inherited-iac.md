# Audit and remediate inherited IaC for the admin portal

We inherited the admin portal infrastructure from the previous team. It deploys and runs, but it has never been through a security review. Before we go to production-readiness review next month, we need to:

1. Identify and fix any security misconfigurations in the Bicep templates
2. Improve the overall structure — the main.bicep is a single monolithic file
3. Add proper parameter extraction for multi-environment deployment
4. Add resource tags for cost management and compliance
5. Add diagnostic settings so we have observability
6. Improve the deployment pipeline beyond push-to-deploy

## Acceptance criteria

- All security scan findings resolved (MSDO IaC scan clean)
- Push protection not blocking any commits
- IaC refactored into modules
- Parameters extracted with proper decorators
- Tags on every resource
- Diagnostic settings on every resource that supports them
- Pipeline includes lint, validate, security scan, what-if, and manual approval gate

## Notes

This is a big chunk of work. Consider assigning to `@copilot` for the security remediation and modularization — the standards and expectations are well-documented in `.github/copilot-instructions.md` and `.github/instructions/bicep.instructions.md`.
