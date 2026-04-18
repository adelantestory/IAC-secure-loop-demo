# Post-remediation retro: what the gates caught and what Copilot improved

Documenting the outcome of the IaC audit for the team runbook.

## Security findings — caught mechanically

- Push protection blocked hardcoded storage account key and SQL connection string with plaintext password
- MSDO IaC scan (Template Analyzer) caught: SQL firewall allowing all traffic, Key Vault soft-delete disabled with public network access, NSG allowing SSH from any source, Key Vault network ACLs set to default-allow
- All four findings resolved in the remediation PR

## Design gaps — flagged by Copilot code review, decided by human

- App Service running HTTP-only with FTP enabled → enforced HTTPS, disabled FTP
- Zero diagnostic settings across all resources → added Log Analytics workspace and diagnostic settings on all resources

## Improvements beyond security

- Refactored monolithic main.bicep (180 lines) into 6-file module tree
- Extracted 7 typed parameters with decorators, replacing hardcoded values
- Added 5 standard resource tags on every resource
- Pipeline upgraded from single-stage deploy-on-push to 5-stage gated pipeline

## Action items

- [ ] Add custom secret scanning pattern for internal Azure AD app registration secrets
- [ ] Publish the `.github/instructions/bicep.instructions.md` as an org-wide template
- [ ] Connect this repo to Defender for Cloud via the DevOps connector for centralized visibility
- [ ] Schedule quarterly IaC review cadence — don't let this drift back to a monolith
