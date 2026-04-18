# What The Gates Catch — IaC Edition

This document simulates what the platform engineer would see on the pull request from `demo/01-copilot-audit`, as security scans, code review, and pipeline checks land. Use this as your reference during the demo — walk through one gate at a time while narrating.

---

## Gate 1 — Push protection (fires before the branch is pushable)

When the agent's branch push is attempted, secret scanning checks every commit for known secret patterns.

```
remote: error: GH009: Secret detected in commit def4567
remote:   Location: infra/bicep/main.bicep:148
remote:   Type:     Azure Storage Account Key (pattern match)
remote:   Value:    dGhpcyBpcyBhIGZha2...  [truncated]
remote:
remote: Push blocked by push protection.
```

The agent also hardcoded a SQL connection string with a plaintext password on line 153. If the storage key pattern didn't fire, the password pattern would.

**What this catches:** Hardcoded secrets in IaC files — storage account keys, connection strings with embedded passwords, API keys pasted into app settings. The commit never lands in repo history.

**What this misses:** Secrets that don't match a known pattern. Custom internal token formats need custom secret scanning patterns configured at the org level.

**Demo beat:** Pause here and point out that IaC files are *more* likely to have hardcoded secrets than application code. Developers have IDEs and linting that catch this; platform engineers pasting connection strings into Bicep often don't have the same guardrails. Push protection is the most impactful single gate for IaC repos.

---

## Gate 2 — Microsoft Security DevOps IaC scan (fires on PR, posts SARIF results)

The PR workflow runs `microsoft/security-devops-action` with `categories: 'IaC'`. Template Analyzer scans the Bicep files. Results upload as SARIF to GitHub's Security tab and appear as code scanning alerts on the PR.

### Finding: SQL Server firewall allows all traffic

> **Template Analyzer** — `TA-000028` — *High severity*
>
> SQL Server firewall rule allows connections from all IP addresses (0.0.0.0 to 255.255.255.255). This exposes the database to the public internet.
>
> Location: `infra/bicep/main.bicep` lines 103-109
>
> **Recommendation:** Restrict firewall rules to specific IP ranges or use VNet service endpoints.

### Finding: Key Vault soft-delete disabled

> **Template Analyzer** — `TA-000017` — *High severity*
>
> Key Vault has soft-delete disabled. Deleted secrets, keys, and certificates cannot be recovered. This violates Azure security best practices and many compliance frameworks.
>
> Location: `infra/bicep/main.bicep` lines 119-120
>
> **Recommendation:** Set `enableSoftDelete: true` and `enablePurgeProtection: true`.

### Finding: NSG allows SSH from any source

> **Template Analyzer** — `TA-000005` — *High severity*
>
> Network Security Group rule allows inbound SSH (port 22) from any source address. Management ports should be restricted to known IP ranges or accessed via Azure Bastion.
>
> Location: `infra/bicep/main.bicep` lines 75-86
>
> **Recommendation:** Remove the rule or restrict `sourceAddressPrefix` to a specific management IP range.

### Finding: Key Vault network ACLs default-allow

> **Template Analyzer** — `TA-000018` — *Medium severity*
>
> Key Vault network ACLs are set to `defaultAction: 'Allow'` with `bypass: 'None'`. The vault is accessible from any network.
>
> Location: `infra/bicep/main.bicep` lines 125-128
>
> **Recommendation:** Set `defaultAction: 'Deny'` and `bypass: 'AzureServices'`. Add VNet rules and specific IP ranges.

**What this catches:** Infrastructure misconfigurations that violate Azure security best practices — overly permissive firewalls, disabled data protection features, open management ports, missing network isolation. Template Analyzer understands ARM/Bicep semantics, not just syntax.

**What this misses:** Application-level logic issues. Missing resources (like diagnostic settings) — the scanner checks what's there, not what's absent. Custom organizational policies that go beyond Azure defaults.

**Demo beat:** This is where you show the SARIF integration. The findings appear in GitHub's Security tab *and* as PR comments. For customers using Defender for Cloud, the same findings surface in the Defender for DevOps blade — one pane of glass across all repos. Point at both surfaces if the security architect is in the room.

**Copilot Autofix note:** For IaC findings surfaced through GitHub Code Security's AI-powered detections (Q2 2026 preview), Copilot Autofix will suggest inline fixes on the PR. For Template Analyzer findings via MSDO, Autofix may not generate suggestions directly — the remediation guidance in the SARIF output is the fix path. Be honest about this distinction in customer conversations.

---

## Gate 3 — Copilot code review (fires on PR, posts comments)

Copilot code review reads the full PR diff and comments on quality, design, and operational gaps.

> **infra/bicep/main.bicep** — This file is a 180-line monolith defining five distinct resource types with no modularization. Consider breaking it into modules (`network.bicep`, `database.bicep`, `keyvault.bicep`, `webapp.bicep`) for maintainability and reuse across environments.

> **infra/bicep/main.bicep** — No diagnostic settings are configured on any resource. For a production workload, you should add `Microsoft.Insights/diagnosticSettings` resources targeting a Log Analytics workspace for: the NSG (flow logs), SQL Database (audit logs), Key Vault (access logs), and App Service (HTTP logs and app diagnostics).

> **infra/bicep/main.bicep** — The App Service has `httpsOnly: false` and `ftpsState: 'AllAllowed'`. For a production admin portal, HTTPS should be enforced (`httpsOnly: true`) and FTP should be disabled (`ftpsState: 'Disabled'`).

> **infra/bicep/main.bicep** — No resource tags are defined on any resource. Tags are required for cost management, ownership tracking, and compliance. Consider adding a shared `tags` parameter object applied to all resources.

> **infra/bicep/main.bicep** — Parameter values are hardcoded (location, names, SKUs). Extract these into a parameters file with `@description` and `@allowed` decorators for multi-environment deployment.

**What this catches:** Design gaps and operational maturity issues that static security scanning misses. Missing observability, missing encryption in transit, missing tagging, monolithic structure, hardcoded configuration. These are the "it works but it's not production-ready" findings.

**What this misses:** Business-specific requirements. Whether the SKU is right for the workload. Whether the VNet address space conflicts with the customer's existing network. These are human-judgment decisions.

**Demo beat:** This is where the demo shifts from "catching problems" to "improving the IaC." The first three code review comments (modularization, diagnostics, HTTPS/FTP) are the bridge to the enhancement narrative. Say: *"Notice that Copilot isn't just finding security bugs. It's telling us this IaC isn't production-ready — and it's telling us why."*

---

## Gate 4 — CI pipeline validation (fires on PR)

The hardened pipeline runs lint, validate, and what-if on the PR:

```
=== Bicep Lint ===
✓ No linting errors

=== Deployment Validation ===
✓ Template is valid

=== What-If Preview ===
Resource changes:
  ~ Microsoft.Sql/servers/firewallRules [Modify]
    - startIpAddress: 0.0.0.0 → [removed]
    - endIpAddress: 255.255.255.255 → [removed]
  ~ Microsoft.KeyVault/vaults [Modify]
    + enableSoftDelete: true
    + enablePurgeProtection: true
    ~ networkAcls.defaultAction: Allow → Deny
  ~ Microsoft.Network/networkSecurityGroups [Modify]
    - securityRules[1] (AllowSSH) [removed]
  ~ Microsoft.Web/sites [Modify]
    ~ httpsOnly: false → true
    ~ ftpsState: AllAllowed → Disabled
  + Microsoft.Insights/diagnosticSettings [Create] × 4
  + Microsoft.OperationalInsights/workspaces [Create]
```

**What this catches:** The what-if preview shows the actual infrastructure changes that will occur. This is IaC-specific — the application-code demo doesn't have an equivalent. The reviewer can see: "this PR removes the SSH rule, tightens the Key Vault, adds diagnostic settings" without reading Bicep syntax.

**What this misses:** Runtime behavior. The what-if shows what Azure will *do*, not whether the result will *work*. A reviewer still needs to verify that the tightened firewall won't break the app's connectivity.

**Demo beat:** This is the gate that platform engineers appreciate most. The what-if output is the thing they'd manually run before any deployment. Having it automated in the PR pipeline, with the output visible in the PR checks, means every reviewer sees the infrastructure diff — not just the code diff. Say: *"Your reviewers shouldn't need to read Bicep to understand what this PR does to your infrastructure."*

---

## Gate 5 — Branch protection / CODEOWNERS / required reviews (blocks merge)

With branch protection configured on `main`:

```
✓  Lint & Validate        Success
✓  Security Scan (IaC)    4 findings (3 high, 1 medium) — resolved in latest commit
✓  What-If Preview        Changes reviewed
○  Copilot code review    5 comments — addressed
○  Review required        1 approving review from @platform-engineering

This pull request is ready for review.
```

**What this catches:** Everything above it, enforced. The PR cannot merge without clean security scan, successful validation, and a CODEOWNER approval.

**Demo beat:** Close the security-remediation section here. Summarize the four mechanical findings and the five design-improvement findings. Then pivot: *"The security issues are fixed. But the IaC is still a monolith with no tests, no tags, and no observability. That's the next part of the story — Copilot doesn't just guard your IaC, it matures it."*

---

## The Enhancement Layer — What Copilot Improves Beyond Security

This section covers the "improvement" dimension shown on the `demo/03-hardened` branch. These aren't security findings — they're maturity improvements that Copilot coding agent and Copilot in the IDE produce.

### Modularization (coding agent)

The monolithic `main.bicep` (180 lines, 5 resource types) was refactored by the coding agent into:

```
infra/bicep/
├── main.bicep              (orchestrator — 70 lines, calls modules)
└── modules/
    ├── network.bicep        (VNet, subnets, NSG, NSG diagnostics)
    ├── database.bicep       (SQL Server, firewall rules, VNet rule, diagnostics)
    ├── keyvault.bicep       (Key Vault, network ACLs, diagnostics)
    ├── webapp.bicep          (App Service Plan, Web App, Key Vault refs, diagnostics)
    └── monitoring.bicep      (Log Analytics workspace)
```

Each module has typed parameters with `@description` decorators, outputs for inter-module references, and consistent naming.

### Parameter extraction (IDE Copilot)

Hardcoded values extracted into parameters with proper decorators:

- `location` — still a parameter, now with `@description`
- `environment` — new, with `@allowed(['dev', 'staging', 'prod'])`
- `projectName` — new, drives resource naming convention
- `tags` — new, shared object applied to all resources
- `sqlAdminPassword` — moved to `@secure()` parameter, sourced from Key Vault in CI
- `sqlAllowedIpRanges` — new, replaces the hardcoded wildcard firewall
- `kvAllowedIpRanges` — new, replaces the default-allow ACL

### Resource tags (IDE Copilot)

Every resource now includes five standard tags: `Environment`, `Owner`, `CostCenter`, `Project`, `ManagedBy`. Applied via a shared `tags` parameter object so they're consistent across all resources.

### Diagnostic settings (coding agent)

Every resource that supports diagnostic settings now has them configured, sending logs and metrics to a centralized Log Analytics workspace. This is the observability infrastructure that was completely absent in the inherited version.

### Pipeline maturity (coding agent + IDE)

The single-stage "deploy on push" workflow became a five-stage pipeline:

1. **Lint & Validate** — syntax check and template validation
2. **Security Scan** — MSDO IaC scan with SARIF upload
3. **What-If Preview** — shows actual infrastructure changes
4. **Manual Approval** — environment protection rule, human gate
5. **Deploy** — only runs on `main` after approval

---

## Summary — the six planted problems and the enhancement layer

| Issue | Type | Caught by | Mechanically blocked? |
|---|---|---|---|
| Hardcoded storage key + SQL password | Secret | Gate 1 — push protection | Yes, before push |
| SQL firewall 0.0.0.0 - 255.255.255.255 | Misconfiguration | Gate 2 — MSDO IaC scan | Yes, via required check |
| Key Vault soft-delete disabled, public access | Misconfiguration | Gate 2 — MSDO IaC scan | Yes, via required check |
| NSG allows SSH from * | Misconfiguration | Gate 2 — MSDO IaC scan | Yes, via required check |
| App Service HTTP-only, FTP enabled | Design gap | Gate 3 — Copilot code review | No — flagged for human |
| No diagnostic settings on any resource | Design gap | Gate 3 — Copilot code review | No — flagged for human |

| Enhancement | Source | Before → After |
|---|---|---|
| Modularization | Coding agent | 1 file (180 lines) → 6 files (module tree) |
| Parameter extraction | IDE Copilot | 1 hardcoded param → 7 typed params with decorators |
| Resource tags | IDE Copilot | 0 tags → 5 standard tags on every resource |
| Diagnostic settings | Coding agent | 0 resources → 4 diagnostic settings + Log Analytics |
| Pipeline maturity | Coding agent + IDE | 1 stage (deploy) → 5 stages (lint → scan → what-if → approve → deploy) |

The demo thesis: **Copilot doesn't just guard your IaC — it matures it.** The gates catch the security problems. Copilot transforms the inherited mess into production-ready infrastructure.
