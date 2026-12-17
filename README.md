# CAF Landing Zone Starter Kit

A small, auditable **subscription baseline**, not a replacement for a complete
[Azure Landing Zone (ALZ)](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/).
Use it to establish basic cost visibility, diagnostic logging and audit-only
governance in a subscription that does not already receive these capabilities
from its platform team.

**Existing consumers: read [Migration](#migration-from-the-2023-starter) before
deploying this revision.** Several defaults intentionally change security and
access behavior. A successful Bicep build is not proof of Azure compliance.

## What this baseline does

| Area | Behavior |
| --- | --- |
| Cost | One subscription budget: actual cost at 80% and 100%, forecast at 100%; optional daily anomaly notification. Budgets notify, they do not stop spending. |
| Monitoring | Export all eight Activity Log categories to a new or existing Log Analytics workspace. |
| Alerts | Service Health events, unavailable/degraded Resource Health events, failed ARM deployments. The legacy successful-deployment alert is disabled unless opted in. |
| Governance | Custom initiative containing audit-only built-in policies, without automatic remediation or Deny effects. |
| Optional Key Vault | Standard SKU, RBAC, soft delete, purge protection, audit logs, restricted network access. |
| Optional Storage | Blob service, HTTPS, TLS 1.2, no public blobs or Shared Key authorization, seven-day blob/container soft delete, Blob logs. |
| Delivery | Pinned Azure Verified Modules (AVM), local regression checks, credential-free PR validation and separately triggered Azure OIDC what-if. |

The budget and Activity Log alert rules cover the **whole subscription**, not just
the starter's resource groups. A test prefix does not isolate cost measurements
or alert signals. Creating a workspace alone does not collect logs: Activity Log
export must be enabled, or an existing platform-owned export must supply them.

This does **not** create management groups, platform subscriptions, a network
hub, subscription vending, tenant-wide Conditional Access, PIM, Defender plans,
Sentinel, VM agents, Data Collection Rules, backups or a full Azure Monitor
Baseline Alerts deployment. The legacy `network` resource group is retained for
compatibility; it contains no network infrastructure.

## Prerequisites

- Azure CLI **2.53.0 or later** for `.bicepparam` support; use a maintained current
  CLI release. Deployment stacks require Azure CLI **2.61.0 or later**; use a
  current release for the validation commands below.
- Standalone **Bicep CLI 0.42.1**, the pinned local/CI reference version.
  `az bicep` maintains a separate binary: align both when using CLI deployment.
- **PowerShell 7** for the regression script and examples below.
- Access to `mcr.microsoft.com` for initial AVM restore.
- A selected Azure subscription, working notification recipients, and appropriate
  billing/Cost Management permissions for budget and anomaly alert creation.
- Deployment rights at subscription and target resource-group scopes.
  Policy definitions/assignments require policy permissions; role assignments
  require `Microsoft.Authorization/roleAssignments/write`. Contributor alone
  does not grant those permissions. For centralized workspaces, subnets and DNS
  zones, also arrange the necessary access in the owning scope.

The starter targets Azure public cloud. Do not assume compatibility with
sovereign clouds; in particular, Cost Management anomaly alerts are not available
in Azure Government. Verify region/SKU availability and applicable organization
policies before deployment.

## Configure and preview

Work from the repository root. Start with **one** parameter-file format.
The checked-in examples contain non-deliverable `example.com` recipients;
replace them before an Azure preview or deployment.

```powershell
# No Azure login required for these checks.
bicep --version
.\tests\Test-Baseline.ps1

# Copy once; do not overwrite your existing local configuration.
Copy-Item .\azskmain.parameters.json .\local.parameters.json
# Edit local.parameters.json: real recipients, budget amount and configuration.
# local*.* files are ignored by Git. Never put secrets in parameter files.

az login
az account list --output table
az account set --subscription '<subscription-id>'
az account show --output table
az bicep install --version v0.42.1

$location = 'westeurope'
az deployment sub what-if --name azsk-preview --location $location --template-file .\azskmain.bicep --parameters '@local.parameters.json'
```

Inspect the what-if, especially access model changes, network restrictions,
diagnostic settings and policy updates. After review and explicit approval:

```powershell
az deployment sub create --name azsk-baseline --location $location --template-file .\azskmain.bicep --parameters '@local.parameters.json' --confirm-with-what-if
```

Alternatively, edit/copy `azskmain.bicepparam`, retaining its `using` reference
relative to the copied file, and preview with:

```powershell
az deployment sub what-if --name azsk-preview --location $location --parameters .\azskmain.bicepparam
```

The deployment metadata region (`--location`) and resource region
(`azskLocation`) are separate settings.

### Key parameters

| Parameter | Default / guidance |
| --- | --- |
| `azskprefix` | Template retains legacy `aszk`; both examples use `azsk`. Keep your existing valid value on upgrade. Use 2-7 lowercase alphanumeric characters so the generated Key Vault name stays within 24 characters. |
| `azskRgShared`, `azskRgManagement` | Authoritative RG names for both creation and module scopes. They may refer to the same RG. Existing RGs must have a compatible location. |
| `resourceGroups` | Additional legacy suffixes; `shared` and `management` use the authoritative names instead. Names are deduplicated. |
| `aszkBudgetName` | Legacy spelling intentionally retained. |
| `azskBudgetStartDate` | Defaults to the first of the current month. Set and retain an explicit valid period start after first deployment. |
| `azskBudgetEndDate` | Defaults to ten years after start. Both budget dates accept `YYYY-MM-DD`; ensure the selected period/time grain is valid in Cost Management. |
| `azskBudgetFirstThreshold`, `azskBudgetSecondThreshold`, `azskBudgetForecastThreshold` | 80, 100, 100 percent; integer range 1-1000. |
| `azskEnableAnomalyAlert` | `true`; disable if unsupported or centrally owned. |
| `azskAnomalyAlertStartDate`, `azskAnomalyAlertEndDate` | ISO UTC timestamps; defaults are deployment time and one year later. Renew before expiration. Date defaults are reevaluated on deployment, not by a background renewal job. |
| `azskExistingWorkspaceResourceId` | Empty creates a workspace; otherwise use the full ID of an existing workspace. Its settings and access are not changed. |
| `azskLogRetentionInDays` | 30 for a newly managed workspace; 30-730 days. Select based on retention obligations and cost, not a universal compliance value. |
| `azskEnableActivityLogExport`, `azskEnableActivityLogAlerts`, `azskEnablePolicyAssignment` | `true`; disable duplicates when centrally managed. See migration caveats below. |
| `azskEnableDeploymentSuccessAlert` | `false`; explicitly disables the legacy success rule when the alert module runs. |
| `azskEnableKeyVault`, `azskEnableStorageAccount` | Both `false`. Neither is needed for the budget or Activity Log export. |
| `azskStorageSku` | `Standard_LRS` to retain the legacy choice; select ZRS/geo-redundancy based on recovery requirements and regional availability. |
| `azskStorageRequireInfrastructureEncryption` | `false` for compatibility with existing starter accounts. Set `true` only when creating a new account or retaining an already enabled setting; this creation-time property cannot be changed afterwards. Service-level encryption remains enabled in either case. |
| `azskEnableTelemetry` | `false`; controls AVM usage telemetry, not diagnostic logging. |

### Optional Key Vault / Storage access

**Opting in creates a restricted resource, not automatically usable public data
access.** RBAC and network connectivity are independent requirements.

For private connectivity, supply `azskKeyVaultPrivateEndpoints` and/or
`azskStoragePrivateEndpoints`, each containing objects with:

```bicep
{
  subnetResourceId: '<full-existing-subnet-resource-id>'
  privateDnsZoneResourceIds: ['<full-existing-private-dns-zone-resource-id>']
}
```

Use the corresponding zones (`privatelink.vaultcore.azure.net` or
`privatelink.blob.core.windows.net`). The baseline creates private endpoints and
their DNS zone groups, **not** the VNet, subnet, DNS zones or VNet links. Arrange
DNS resolution, routing and zone links with the connectivity team first. Storage
private endpoints in this starter cover **Blob only**.

For a deliberate restricted-public alternative, populate
`azskKeyVaultAllowedIpAddresses` / `azskStorageAllowedIpAddresses` with approved
public IPv4 addresses/CIDRs. This enables the public endpoint with an explicit
allowlist, not unrestricted public access. Azure IP-rule restrictions apply;
in particular, Storage IP rules are not a substitute for private connectivity
from Azure workloads in the same region.

Configure `azskKeyVaultRoleAssignments` / `azskStorageRoleAssignments` using:

```bicep
{
  principalId: '<object-id-of-an-existing-group-or-managed-identity>'
  principalType: 'Group' // User, Group or ServicePrincipal
  roleDefinitionIdOrName: 'Key Vault Secrets User'
}
```

Use an appropriate Blob data role for Storage. No user is automatically given
data-plane access. PIM eligibility and tenant identity policy are managed outside
this starter. See `tests/options.bicepparam` for a **non-deployable test fixture**
showing the typed options together.

## Governance policies

The policy catalogue lives in
`module/policy-ids-libary/azskpolicydefinitions.json`. Existing catalogue path
and initiative resource name are retained to avoid resource churn.

The initiative audits security contacts, subscription owner count, NSGs,
Network Watcher, Update Manager assessments, Key Vault RBAC, Storage Shared Key,
TLS and HTTPS. It **does not enforce MFA**, enable Update Manager assessments,
configure security contacts or automatically fix findings.

Deprecated MFA and VMSS update policies were removed. The current update
assessment policy is not a one-for-one replacement for the deprecated VMSS
control. Review coverage for actual VM/VMSS workloads separately. Defender-backed
recommendations depend on service assessment data; an assignment alone does not
guarantee meaningful results.

Compare this small baseline with the
[Microsoft cloud security benchmark](https://learn.microsoft.com/security/benchmark/azure/overview)
and current [ALZ policy guidance](https://aka.ms/alz/policies).
Do not duplicate inherited initiatives or automatically enable chargeable
Defender plans. This is intentionally not an MCSB compliance certification.

## Migration from the 2023 starter

1. **Inventory first.** Record existing prefix, RGs, resource names, initiative
   assignments/exemptions, role assignments, diagnostic settings, integrations
   and costs. Preserve the actual values, not necessarily today's examples.
   Keep the existing budget name and explicit valid period; a different name
   creates another subscription-wide budget rather than migrating the old one.
   Inventory inherited policy and diagnostic ownership before enabling duplicates.
2. **Stage data-plane changes.** If the existing Key Vault or Storage is used,
   keep its deployment flag enabled when hardening it. Inventory Key Vault access
   policies and migrate required users/identities to RBAC before switching access
   models. Migrate Storage keys/account SAS to Entra authorization or suitable
   user-delegation SAS; do not disable Shared Key until clients support it.
   The former Key Vault VM/deployment integration switches are now off; assess
   those dependencies before applying this version. Storage infrastructure
   encryption is a creation-time choice, not an in-place hardening switch.
   The wrapper explicitly overrides the AVM default so legacy accounts are not
   accidentally updated with this immutable property. For an account already
   created with infrastructure encryption, retain the enabled setting.
3. **Prove connectivity before restriction.** Provision and test private access
   and DNS, or an approved IP allowlist. Applying the new private default to an
   existing public resource without a reachable private endpoint can interrupt
   consumers. Treat enabling purge protection as an irreversible decision.
4. **Align platform ownership.** Reuse the central workspace where appropriate.
   Disable starter policy/export/alert creation if centrally provided. Keep
   existing workspace access methods in mind: a workspace managed by this starter
   now disables local/shared-key authentication. Check agents/integrations before
   that change; connect legacy agents to the appropriate platform migration.
5. **Review policy and alert changes.** Retained built-in policies keep their
   reference IDs; removed references can affect exemptions and historical reports.
   Audit-only policies do not remediate resources. The old success alert is
   disabled only if `azskEnableActivityLogAlerts` remains enabled for that update.
6. **Understand incremental lifecycle.** A module switched off or a resource
   removed from the template is **not deleted or disabled** by a normal
   incremental deployment. This includes old policies, diagnostic settings,
   storage, anomaly alerts and RGs. Retire/reconfigure old resources explicitly
   after impact review. Do not assume a `false` flag undoes a previous deployment.
   Switching from a starter-managed workspace to an existing central workspace
   also leaves the old workspace and its retained data in place. Plan its
   retention, integrations and eventual retirement separately.
7. **Preview, pilot, then roll out.** Use a representative non-production
   subscription, confirm RBAC/network paths, inspect exported logs and exercise
   alert notifications before production. An Azure what-if is required but cannot
   prove every service-specific runtime behavior.

No automatic move to a new naming convention, replacement workspace, management
group hierarchy or chargeable security plan is performed.

There is no automatic rollback. Reapplying the old template cannot undo purge
protection or change Storage infrastructure encryption, and it can reintroduce
insecure access settings. Capture the old configuration, stage client/RBAC/network
migrations, and agree a resource-specific recovery procedure before production.

### Deployment stacks

Stacks track ownership and require an explicit unmanage action. They are **not a
sandbox or a rollback mechanism**. Before adopting existing resources into a
stack, review their ownership and any other deployment process that manages them.
For an existing subscription, start with **detach**, not broad deletion.

For an initial low-impact pilot, copy the JSON example to an ignored
`local.test.parameters.json`, choose an unused prefix (for example `azsktst`),
distinct budget/anomaly names, actual recipients and a valid budget period.
Set these parameter values to `false`:

- `azskEnablePolicyAssignment`
- `azskEnableAnomalyAlert`
- `azskEnableActivityLogExport`
- `azskEnableKeyVault`
- `azskEnableStorageAccount`
- `azskEnableTelemetry`

Keep `azskEnableDeploymentSuccessAlert` false. The three operational alert rules
are still enabled by default and monitor the entire subscription; disable
`azskEnableActivityLogAlerts` too if the platform already owns those signals.
This pilot creates three RGs, a workspace, an Action Group, a budget and four
alert rules (three enabled, one disabled): ten managed resources, excluding the
stack itself. If alerts are disabled, the pilot instead manages six resources.
It does not exercise the disabled features.

Check existing RGs, stacks, budgets, workspaces, diagnostic settings and inherited
policies before proceeding. After editing the local copy, validate and review
the complete preview; a fresh pilot should create only the intended resources:

```powershell
$subscriptionId = '<approved-subscription-id>'
$location = 'westeurope' # Also set azskLocation in the local parameter file.
$stackName = 'AzureStarterKit-Test'
az deployment sub validate --subscription $subscriptionId --location $location --template-file .\azskmain.bicep --parameters '@local.test.parameters.json'
az deployment sub what-if --subscription $subscriptionId --location $location --template-file .\azskmain.bicep --parameters '@local.test.parameters.json'
az stack sub validate --subscription $subscriptionId --name $stackName --location $location --template-file .\azskmain.bicep --parameters '@local.test.parameters.json' --deny-settings-mode none --action-on-unmanage detachAll

# Only after successful validation and explicit approval of the preview:
az stack sub create --subscription $subscriptionId --name $stackName --location $location --template-file .\azskmain.bicep --parameters '@local.test.parameters.json' --deny-settings-mode none --action-on-unmanage detachAll
```

`detachAll` leaves removed resources running and potentially billable. `deleteAll`
can delete managed resource groups and their contents, including resources
created by other teams inside those RGs. Do not change stack ownership or deletion
behavior without a reviewed migration. See
[deployment stacks](https://learn.microsoft.com/azure/azure-resource-manager/bicep/deployment-stacks).

Unlike normal incremental deployment, a stack can detach resources when their
modules are disabled on a subsequent update. Detaching does **not** disable alert
rules, stop logging, remove permissions or stop billing. Never assume deleting
the stack with detach semantics cleans up the pilot.

### Post-deployment acceptance

Read back the stack and the resources themselves; deployment success alone is
not end-to-end operational acceptance:

```powershell
az stack sub show --subscription $subscriptionId --name $stackName --output json
az resource list --subscription $subscriptionId --resource-group rg-azsktst-shared --output table
az monitor log-analytics workspace show --subscription $subscriptionId --resource-group rg-azsktst-management --workspace-name la-azsktst-management --output json
```

Use your configured RG/workspace names if different. Confirm the managed IDs
match the approved preview, all resource states are successful, no resources
failed, deny mode is `none`, and unmanage actions remain `detach`. Check:

- Workspace: `PerGB2018`, intended retention, local authentication disabled.
- Action Group: approved recipients, enabled, common alert schema enabled.
- Alerts: intended subscription scope and Action Group; three operational rules
  enabled and the legacy success rule disabled, unless deliberately configured otherwise.
- Budget: correct period, billing-currency amount, recipients, Actual thresholds
  at 80/100 and Forecasted at 100, or your reviewed custom thresholds.

Older `az consumption budget show` output can omit `thresholdType`. To distinguish
Actual from Forecasted, read the current budget API explicitly:

```powershell
$budgetName = 'AzureStarterKitBudget-Test'
az rest --method get --subscription $subscriptionId --url "https://management.azure.com/subscriptions/$subscriptionId/providers/Microsoft.Consumption/budgets/${budgetName}?api-version=2024-08-01"
```

Agree and test actual notification delivery separately; configured receivers do
not prove receipt. When enabled, verify Activity Logs arrive in `AzureActivity`.
Optional Key Vault/Storage also require real data-plane RBAC, private DNS/network
and diagnostic-flow tests. The restricted pilot above does not validate those
paths, policy assessment results or anomaly delivery.

## Local validation and CI

```powershell
.\tests\Test-Baseline.ps1
```

The script compiles the baseline, both parameter examples and the options
fixture, and checks compiled template wiring: authoritative RG names, workspace
reuse, opt-outs, security settings, diagnostic destinations, budget notifications,
alert signals and policy parameter forwarding. It uses no Azure credentials and
does not deploy. ARM expressions are inspected, not executed by Azure.

GitHub Actions runs those checks for PRs and pushes to `main`. The separately
dispatched **Preview baseline in Azure** workflow uses federated OIDC, never a
client secret, and runs **what-if only**. Configure a protected GitHub Environment
with required reviewers and variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`,
`AZURE_SUBSCRIPTION_ID`, `AZURE_LOCATION`. Its federated credential must be scoped
to that repository/environment. Restrict its Azure permissions and inspect which
branch/ref you are approving. Supply a reviewed JSON parameter file with actual
recipients. The workflow does not provision its own identity or RBAC.

Action revisions and AVM versions are pinned. Dependabot covers Actions; review
AVM updates separately using the module changelogs. Key Vault deliberately uses
AVM **0.14.0**, whose resource types can be validated by the pinned Bicep CLI;
upgrade module and toolchain together rather than suppressing missing-type
warnings. The budget remains a small native Bicep resource because the AVM budget
interface exposes one threshold type per budget, while this starter needs actual
and forecast notifications in **one** budget. Policy resources and the anomaly
schedule remain native Bicep where no matching AVM was found.

AVM defaults still need migration review. In particular, the Storage module's
infrastructure-encryption default is explicitly overridden for legacy accounts.
Enabling double encryption is a requirement-specific decision for a new account,
not a blanket update to existing accounts. See
[Storage infrastructure encryption](https://learn.microsoft.com/azure/storage/common/infrastructure-encryption-enable).

## Cost, operations and next steps

Log ingestion/retention, optional Storage, private endpoints, and some monitoring
features can incur charges. Estimate with the
[Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/)
and review actual usage after rollout. Select retention according to your
organization's needs. Set an operational reminder for anomaly-alert renewal.
Cost anomaly delivery also depends on the creator identity retaining suitable
permissions; a timestamp alone is not a guarantee of delivery.

For a complete platform, use the
[ALZ IaC Accelerator with AVM](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/implementation-options).
Bicep remains supported; a Terraform migration is not required.
[ALZ-Bicep Classic](https://github.com/Azure/ALZ-Bicep#readme) is scheduled for
archival on **16 February 2027**; do not choose it as a new long-term foundation.
Scale monitoring with
[Azure Monitor Baseline Alerts](https://azure.github.io/azure-monitor-baseline-alerts/welcome/),
not by treating the three starter alerts as complete monitoring.

### Further reading

- [ALZ design areas](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-areas) and [brownfield considerations](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/brownfield-considerations): evolve existing environments without duplicating platform ownership.
- [Azure Verified Modules](https://azure.github.io/Azure-Verified-Modules/): module interfaces, versions and maintenance guidance.
- [Secure Key Vault](https://learn.microsoft.com/azure/key-vault/general/secure-key-vault) and [prevent Storage Shared Key authorization](https://learn.microsoft.com/azure/storage/common/shared-key-authorization-prevent): prepare data-plane migrations before hardening.
- [Microsoft Entra Conditional Access](https://learn.microsoft.com/entra/identity/conditional-access/overview): tenant-level identity controls that deprecated subscription MFA policies cannot replace.
- [Create and manage budgets](https://learn.microsoft.com/azure/cost-management-billing/costs/tutorial-acm-create-budgets) and [analyze unexpected charges](https://learn.microsoft.com/azure/cost-management-billing/understand/analyze-unexpected-charges): understand notification behavior and operational follow-up.

## Contributing

This project welcomes contributions and suggestions. Most contributions require
agreement to a Contributor License Agreement (CLA). See
<https://cla.microsoft.com/>. When you submit a pull request, a CLA bot determines
whether you need to provide one.

This project has adopted the
[Microsoft Open Source Code of Conduct](https://opensource.microsoft.com/codeofconduct/).
See the [FAQ](https://opensource.microsoft.com/codeofconduct/faq/) or contact
<opencode@microsoft.com> with additional questions.
