# Copilot Instructions — Admin Portal Infrastructure

This repository defines the Azure infrastructure for the admin portal. All infrastructure changes — whether authored by a human or by an AI coding agent — must follow these standards.

## What this repo does

Deploys and manages the admin portal's Azure infrastructure: App Service, Azure SQL Database, Key Vault, VNet, NSGs, and supporting resources. The primary IaC language is Bicep. A Terraform parallel exists for teams transitioning from Terraform.

## Standards

**Language:** Bicep is the primary IaC language. All new infrastructure must be written in Bicep first. Terraform files are maintained as a secondary lens for cross-team compatibility.

**Modules:** Use Bicep modules for each logical resource group (networking, database, keyvault, webapp, monitoring). Never add resources to a monolithic file — if a monolithic file exists, refactoring it into modules is a valid and welcome contribution.

**Azure Verified Modules (AVM):** Prefer AVM modules from the Bicep public registry when available. Check https://azure.github.io/Azure-Verified-Modules/ before writing a custom resource definition.

**Parameters:** Never hardcode environment-specific values (location, SKU, names, connection strings). Use parameters with `@description` decorators, `@allowed` constraints where appropriate, and `@secure()` for any sensitive values.

**Naming:** Follow the pattern `[resourceType]-[workload]-[environment]-[region]-[instance]`. Example: `app-adminportal-prod-eastus-001`.

**Tags:** Every resource must include tags: `Environment`, `Owner`, `CostCenter`, `Project`, `ManagedBy`. Use a shared `tags` parameter object.

**Secrets:** Never hardcode secrets, connection strings, passwords, or keys in Bicep files or parameter files. Use Key Vault references for App Service settings. Use managed identity where possible instead of connection strings.

**Network security:** Default-deny on NSGs. Every allow rule must have a comment explaining why it exists and who approved it. Never use `*` as a source address prefix on inbound rules unless it's a public-facing load balancer rule.

**Diagnostics:** Every resource that supports diagnostic settings must have them configured. Logs go to a Log Analytics workspace. This is non-negotiable for production workloads.

## Testing

All infrastructure changes must pass:
- `az bicep build` (syntax validation)
- `az deployment group what-if` (change preview)
- Microsoft Security DevOps IaC scan (security misconfiguration check)

No deployment should proceed without a successful `what-if` and a clean security scan.

## Dependencies

Do not add new Azure resource providers without documenting them in the README and flagging in the PR description.

## Things to never do

- Never commit secrets, connection strings, passwords, or keys to any file in this repo
- Never set NSG rules with `sourceAddressPrefix: '*'` on management ports (22, 3389)
- Never disable Key Vault soft-delete or purge protection
- Never set SQL Server firewall to `0.0.0.0 - 255.255.255.255`
- Never deploy directly to production without a `what-if` preview
- Never skip the security scan workflow

## When in doubt

Leave a comment on the PR describing the uncertainty. A PR with a question is better than a PR that silently made the wrong call.
