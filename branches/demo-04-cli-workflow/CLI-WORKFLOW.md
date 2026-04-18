# Copilot CLI for IaC — Reference Workflow

This branch documents the Copilot CLI interactions for IaC work. These are
the prompts and expected outputs for the demo's CLI beat. You don't demo
from this branch directly — you run these commands live in your terminal.

---

## Scenario 1: Explain a failed deployment

After a `what-if` or deployment fails, use `gh copilot explain` to understand the error.

**Prompt:**
```bash
gh copilot explain "The template deployment 'adminportal' failed with error:
InvalidTemplateDeployment - The template deployment is not valid: The value
for parameter 'sqlAdminPassword' must be a secure string."
```

**Expected output (paraphrased):**
> This error means you declared a parameter as `@secure()` in Bicep but the
> value being passed isn't being treated as secure by the deployment engine.
> This usually happens when: (1) the parameter file has the value in plaintext
> instead of referencing a Key Vault, or (2) the parameter isn't marked
> `@secure()` in the Bicep file. Check your parameters file and ensure
> sensitive values use Key Vault references.

**Demo beat:** This is the "Copilot as your pair debugger in the terminal" moment. Quick, specific, saves a trip to Stack Overflow.

---

## Scenario 2: Suggest az cli commands for inspection

When you need to inspect deployed state to understand what the inherited
IaC actually built, use `gh copilot suggest`.

**Prompt:**
```bash
gh copilot suggest "show me the firewall rules on my Azure SQL server
named sql-adminportal-prod in resource group rg-adminportal-prod"
```

**Expected output:**
```bash
az sql server firewall-rule list \
  --server sql-adminportal-prod \
  --resource-group rg-adminportal-prod \
  --output table
```

**Follow-up prompt:**
```bash
gh copilot suggest "check if Key Vault kv-adminportal-prod has soft
delete enabled"
```

**Expected output:**
```bash
az keyvault show \
  --name kv-adminportal-prod \
  --query '{softDelete: properties.enableSoftDelete, purgeProtection: properties.enablePurgeProtection}' \
  --output table
```

**Demo beat:** This shows Copilot CLI as a translator between "what I want to know" and "the az cli command I'd have to look up." Platform engineers who live in the terminal appreciate this more than IDE features.

---

## Scenario 3: Terminal-based Bicep authoring

Open a Bicep file in your terminal editor (VS Code terminal, or even vim
with Copilot plugin) and use Copilot Chat to generate IaC inline.

**Prompt in Copilot Chat (VS Code terminal):**
```
Add a diagnostic settings resource for the NSG that sends all logs
to the Log Analytics workspace. Follow the pattern in
.github/instructions/bicep.instructions.md.
```

**Expected output (generated in-editor):**
```bicep
resource nsgDiag 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: '${nsgName}-diag'
  scope: nsg
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { categoryGroup: 'allLogs', enabled: true }
    ]
  }
}
```

**Demo beat:** This is the "Copilot reads the path-specific instructions" moment. The generated code follows the exact pattern from `bicep.instructions.md` — the description decorator, the scope reference, the categoryGroup approach. Standards-as-prompt in action.

---

## Scenario 4: Explain what a Bicep resource does

For customers new to Bicep, Copilot CLI can explain resources in plain language.

**Prompt:**
```bash
gh copilot explain "what does this Bicep resource do:
resource sqlVnetRule 'Microsoft.Sql/servers/virtualNetworkRules@2023-08-01-preview' = {
  parent: sqlServer
  name: 'AllowDataSubnet'
  properties: {
    virtualNetworkSubnetId: vnet.properties.subnets[1].id
    ignoreMissingVnetServiceEndpoint: false
  }
}"
```

**Expected output (paraphrased):**
> This creates a Virtual Network rule on your SQL Server that allows
> connections from a specific subnet in your VNet. The
> `ignoreMissingVnetServiceEndpoint: false` setting means the rule
> will fail to create if the subnet doesn't have a Microsoft.Sql
> service endpoint configured — this is a safety check that prevents
> you from creating a rule that wouldn't actually work.

**Demo beat:** Use this when a non-Bicep-fluent person in the room asks "what does that do?" during the demo. Instead of explaining yourself, run the command live. It's both an answer and a demo of the tool.

---

## Tips for live CLI demos

- Pre-type commands in a text file so you can paste rather than type live
- Use `--help` on `gh copilot` to show the available subcommands if someone asks
- If the suggestion is wrong or slightly off, say so — "notice it got the API version
  slightly different from what I'd use, but the structure is right — I'd edit that"
- Keep CLI beats to 60-90 seconds each. Don't linger.
