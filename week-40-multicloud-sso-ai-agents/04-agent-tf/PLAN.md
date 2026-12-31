# 04-agent-tf: BAM 3 plan (written 2026-12-27, read-only; nothing built)

Goal: the same 4 keyless, read-only agent identities as BAM 2 (-cli), but in Terraform with suffix **-tf**,
side by side, with the same proof (login / read allowed / write 403) in both clouds.

## Read-only facts this plan relies on (checked 2026-12-27 22:14)
- Terraform 1.16.2 (winget, signed) is on PATH in all shells.
- az CLI: <owner-admin> (Owner on the subscription, Global Admin in Entra).
- Google ADC exists and works: `authorized_user` = <gcp-owner> (project Owner),
  quota project class7-5-sovereignman.
- `sts.googleapis.com` is enabled (by the -cli work). Pools: `seir-github-cli` (ACTIVE) + the Google-managed
  `agents.global.…system.id.goog`. No deleted pools.
- No -tf objects exist yet. Org policy `iam.disableServiceAccountKeyCreation` is enforced.
- 01's providers: azuread ~> 3.0, azurerm ~> 4.0, both via Azure CLI. `.gitignore` already covers state, plans and `*.tfvars` variants.

## 1. Decision: separate GitHub environment `seir-ai-agent-tf`: AGREE
Reasons for:
- **Independent trust.** The Azure subject and the GCP condition include the environment, so a -cli token can't
  use any -tf identity and the other way round. Destroying -tf removes only -tf trust.
- **Same secret names, different values.** Each environment holds its own `AZURE_CLIENT_ID`, `GCP_WIF_PROVIDER`, ….
  The workflow can then run one matrix over both environments with identical steps, and no secret renaming.
- **Destroy/re-apply only means updating the -tf secrets.** The -cli secrets are never touched.
- It proves the isolation: a job in `seir-ai-agent` can't impersonate the -tf service account. Optional test below.
Costs (small): one more environment to create, 5 more secrets, and one more approval per run.
The "Review deployments" dialog approves both environments at once.
Setup: Settings → Environments → `seir-ai-agent-tf`, deployment branches = selected, **main** only, required reviewer =
you, no step-debug logging.

## 2. Root module `04-agent-tf` (own local state, never reads or imports -cli or 01 state)
Files: `versions.tf`, `variables.tf`, `terraform.tfvars` (IDs only, no secrets), `azure.tf`, `gcp.tf`, `outputs.tf`, `notes.md`.
Commit `.terraform.lock.hcl`. State stays local and gitignored.

Providers: `azuread ~> 3.0`, `azurerm ~> 4.0` (same as 01), `google` at the current major (check the registry at init time
and pin `~> <major>.0`), `random ~> 3.6`.

Variables: tenant_id, subscription_id, arc_rg_name = "SEIR-ARC-RG", gcp_project_id = "class7-5-sovereignman",
github_owner = "ernestobengmensah", github_owner_id = "263978645", github_repo = "seir-ai-agent-oidc",
github_repo_id = "1512941478", github_environment = "seir-ai-agent-tf", suffix = "tf".
local `gh_subject = "repo:${owner}@${owner_id}/${repo}@${repo_id}:environment:${environment}"`.

### Azure (azure.tf): 6 resources + 2 data sources
| Resource | Settings |
|---|---|
| `data.azuread_client_config.current` | caller, used as owner of app and group |
| `azuread_application.agent` | display_name `seir-ai-agent-reader-tf`, sign_in_audience AzureADMyOrg, owners = caller. **No password/cert resources** |
| `azuread_service_principal.agent` | client_id = app.client_id, owners = caller |
| `azuread_application_federated_identity_credential.github` | issuer `https://token.actions.githubusercontent.com`, audiences `["api://AzureADTokenExchange"]`, subject = `local.gh_subject` |
| `azuread_group.agents_ro` | `SEIR_AI_Agents_ReadOnly-tf`, security_enabled, owners = caller |
| `azuread_group_member.agent` | group ← SP object_id (access goes through the group) |
| `data.azurerm_resource_group.arc` | SEIR-ARC-RG read as a **data source**, never managed |
| `azurerm_role_assignment.reader` | scope = data RG id, role Reader, principal = group, **principal_type = "Group"** (avoids the replication race) |

### GCP (gcp.tf): 5 resources + 1 random + 1 data source
| Resource | Settings |
|---|---|
| `data.google_project.this` | project number for the principalSet |
| `random_id.pool` | byte_length 2, gives `seir-github-tf-<4 hex>` (see gotchas) |
| `google_service_account.agent` | account_id `ai-agent-reader-tf`. **No `google_service_account_key`** |
| `google_project_iam_member.compute_viewer` | roles/compute.viewer. Use **`_iam_member`, never `_iam_binding`/`_iam_policy`** (those are authoritative and would wipe other members) |
| `google_iam_workload_identity_pool.github` | pool_id `seir-github-tf-${random_id.pool.hex}`, display "SEIR GitHub Actions (-tf)" |
| `google_iam_workload_identity_pool_provider.github` | provider_id `github-oidc-tf`. Issuer as above. Mapping google.subject=assertion.sub + attribute.repository_id / repository_owner_id / environment. Condition `assertion.repository_id == '1512941478' && assertion.repository_owner_id == '263978645' && assertion.environment == 'seir-ai-agent-tf'` |
| `google_service_account_iam_member.wif_user` | roles/iam.workloadIdentityUser on the SA only, member `principalSet://iam.googleapis.com/${pool.name}/attribute.repository_id/1512941478`. `_iam_member` again |

Expected first plan: **12 to add, 0 to change, 0 to destroy** (6 Azure + 6 GCP, the GCP 6 includes random_id; corrected 2026-12-29 from a miscounted 13). Any change or destroy = stop.

### Outputs (outputs.tf): all `sensitive = true`
`azure_client_id`, `azure_tenant_id`, `azure_subscription_id`, `gcp_wif_provider` (the provider's full `name`),
`gcp_sa_email`. Read one with `terraform output -raw <name>` and paste it into the secret, never into notes or a screenshot.
Note: that's **5** secrets for `seir-ai-agent-tf`, not 4. The tenant and subscription values match -cli, but the
environment needs its own copy.

## 3. Authentication (how Terraform signs in)
- **azuread + azurerm:** Azure CLI, as in 01. `az login` as <owner-admin> (Owner + Global Admin: it can create apps,
  groups and RBAC). Check with `az account show` before init. No service principal secrets.
- **google:** the provider uses **ADC**, not gcloud's own login. ADC is already set up as <gcp-owner>
  with quota project class7-5-sovereignman. Check with `gcloud auth application-default print-access-token` (don't
  print the token). **Only if that fails:** `gcloud auth application-default login`, then
  `gcloud auth application-default set-quota-project class7-5-sovereignman`.
  Provider block: `project = var.gcp_project_id`, nothing else.
- seir-terraform-ca isn't used here: it only has CA Graph permissions and no credentials.

## 4. Gotchas handled in the design
- **STS API:** Terraform does **not** manage `sts.googleapis.com`, because it's shared and -cli enabled it. There's no
  `google_project_service` resource, so destroy can't switch it off. The pre-flight checks it's enabled. (If it ever has to be managed:
  `disable_on_destroy = false`, `disable_dependent_services = false`.)
- **WIF soft delete (30 days):** a destroyed pool keeps its ID reserved, and re-creating the same ID fails with 409.
  `random_id.pool` lives in the same state, so destroy removes it and re-apply makes a new suffix: every cycle gets a
  fresh pool ID with no manual step. The provider ID `github-oidc-tf` sits inside the new pool, so it never clashes.
  Effect: after a re-apply, **GCP_WIF_PROVIDER changes**. Update that secret (and AZURE_CLIENT_ID, see below).
  Alternative if you'd rather have readable IDs: `var.wif_cycle` ("1", "2", …), bumped by hand before each re-apply.
- **Azure soft delete:** deleted apps and groups sit in Deleted items for 30 days, but display names aren't unique, so
  re-apply works. A new app means a **new AZURE_CLIENT_ID**: update the secret after a re-apply.
- **SA re-create:** the same account_id can be reused straight after deletion. It's a new SA with a new unique ID, and
  Terraform re-creates its bindings. SA_EMAIL stays the same.
- **Propagation:** Entra group/RBAC and GCP IAM can take a few minutes. If the first run fails with 401/403 on the
  *read* step, wait 5 minutes and re-run before debugging. If the role assignment fails with PrincipalNotFound right
  after the group is created, re-run apply (principal_type = Group usually prevents it).
- **-cli stays untouched:** different names everywhere (-tf suffix, `seir-github-tf-*` pool), separate state, no data
  sources or imports pointing at -cli objects. Plan review: no resource address or name may contain `-cli`.
  After apply, check read-only that the -cli federated credential, pool `seir-github-cli` and SA `ai-agent-reader-cli`
  are unchanged, and the -cli matrix jobs stay green.
- **Authoritative IAM:** only `_iam_member` resources (see the tables), so existing project and SA bindings survive apply and destroy.
- **SEIR-ARC-RG** is a data source only. Destroy removes just the -tf role assignment.

## 5. Workflow: one matrix over cli/tf (same file, `agent-azure-proof.yml`)
Both existing jobs get a matrix, so one run gives **4 jobs**: azure-proof (cli/tf) and gcp-proof (cli/tf). The steps stay the same.
```yaml
  azure-proof:
    name: azure-proof (${{ matrix.variant }})
    strategy:
      fail-fast: false
      matrix:
        include:
          - { variant: cli, env: seir-ai-agent }
          - { variant: tf,  env: seir-ai-agent-tf }
    environment: ${{ matrix.env }}
    # ...steps unchanged (secrets have the same names in both environments)
  gcp-proof:
    name: gcp-proof (${{ matrix.variant }})
    # same strategy/environment block
```
- The -cli secrets need no change. The -tf environment gets the 5 secrets from the outputs.
- Optionally rename the file to `agent-proof.yml` later. It's kept as is for now, so run history and screenshots stay consistent.
- **Optional isolation test:** a job in `seir-ai-agent` (the -cli environment) tries to log in to GCP with the -tf provider
  and SA (passed as extra secrets `GCP_WIF_PROVIDER_TF`/`GCP_SA_EMAIL_TF`) and must fail, because the provider condition rejects
  environment `seir-ai-agent`. Nice proof of the separate-environment decision, but not required.

## 6. Proof and evidence (evidence/raw → evidence/redacted)
| File | Proves |
|---|---|
| 04_bam3-tf-plan.png | `Plan: 12 to add, 0 to change, 0 to destroy`, all names -tf |
| 04_bam3-tf-apply.png | `Apply complete! Resources: 12 added`, outputs shown as `<sensitive>` |
| 04_bam3-azure-oidc-login.png | azure-proof (tf): OIDC login, subject …`:environment:seir-ai-agent-tf`, servicePrincipal |
| 04_bam3-azure-read-allowed.png | azure-proof (tf): only SEIR-ARC-RG visible, resources listed |
| 04_bam3-azure-write-denied-403.png | azure-proof (tf): 403 AuthorizationFailed, PASS |
| 04_bam3-gcp-wif-login.png | gcp-proof (tf): external_account, token = -tf SA |
| 04_bam3-gcp-read-allowed.png | gcp-proof (tf): instances list |
| 04_bam3-gcp-write-denied-403.png | gcp-proof (tf): HTTP 403 forbidden, PASS |
| 04_bam3-run-four-jobs-green.png | Run summary: all 4 matrix jobs green, -cli and -tf side by side |
| *(optional)* 04_bam3-tf-destroy.png | `Destroy complete! Resources: 12 destroyed`, -cli still green afterwards |
| *(optional)* 04_bam3-tf-reapply.png | Re-apply: 12 added, new pool suffix, run green again after updating 2 secrets |
Terminal output instead of screenshots: the read-only post-apply checks (0 secrets/certs, 0 SA keys, the FIC subject, the
provider condition, `_iam_member` bindings) and the "-cli unchanged" check.

## 7. Tomorrow: estimate and first steps
**Estimate: about 1 h 45 min** without destroy/re-apply (writing code 20, init/validate/plan + review 15, apply + checks 15,
GitHub environment/secrets/workflow 15, run + screenshots 15, propagation buffer 10, notes 15).
**+30 min** for the optional destroy → re-apply cycle.

**First three steps:**
1. **Pre-flight, read-only (5 min):** `az account show` (<owner-admin>, Owner). `gcloud auth application-default
   print-access-token` works (else log in to ADC, see section 3). STS enabled. Names free: no app/group `*-tf`, no SA `ai-agent-reader-tf`, no pool `seir-github-tf-*`.
2. **You:** create environment `seir-ai-agent-tf` (main only, you as reviewer). **Me, after your OK:** write the
   04-agent-tf files, then `terraform init`, `terraform fmt -check`, `terraform validate`.
3. `terraform plan -out tfplan`. Review it together: **12 add / 0 change / 0 destroy**, no `-cli` anywhere, no key or password
   resources. Screenshot 04_bam3-tf-plan.png. Apply only after your OK.
