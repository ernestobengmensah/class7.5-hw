# 00: read-only discovery (2026-12-19)

All checks were read-only (az CLI / Graph GET / gcloud list).

## Tenant and licence
- Tenant <tenant-id> ("Default Directory"), subscription "Azure subscription 1".
- `directory/subscriptions`: AAD_PREMIUM_P2, isTrial=true, 100 seats, created 2026-12-19, next lifecycle **2027-01-19**.
- Global Admins (all excluded from the CA policy): <excluded-admins>.
- Existing Conditional Access policies: none.
- Azure CLI Graph token scopes: no Policy.Read.All / Policy.ReadWrite.ConditionalAccess,
  so security defaults can't be read and Terraform can't create CA policies with CLI auth.

## Access path to the GCP server (confirmed from ../week-35-entra-to-gcp-vm)
- GCP VM seir-crosscloud-01 (class7-5-sovereignman, us-central1-a), currently TERMINATED.
- Arc machine /subscriptions/<subscription-id>/resourceGroups/SEIR-ARC-RG/providers/Microsoft.HybridCompute/machines/seir-crosscloud-01 (eastus), Disconnected while the VM is off.
- Authorization = Azure RBAC "Virtual Machine User Login" on the Arc machine. Gate 7 removed
  SEIR_ARC_Users' assignment, so the machine has no role assignments today (intended).

## Existing objects left untouched
- Users chewbacca, balerica-appadmin and others. Group SEIR_ARC_Users. Enterprise app "AWS IAM Identity Center".
- Entra Agent ID: 3 blueprints + 3 agent identities from Foundry project SEIR-AI-proj-seir (2026-09).
- GCP: service accounts terraform-service, firstlesson-sa, storage-admin, compute default;
  WIF pool agents.global.proj-701852983401.system.id.goog (system-managed).

## Evidence
No screenshots for 00. **Use the terminal output / Activity log instead:** the read-only queries above
(licence + expiry from `directory/subscriptions`, Global Admin list, Arc machine with no role assignments).
The "before" state can't be re-shot now: see the Arc machine Activity log for when roles were added.
