# 01b-ca-policy: notes

Separate root module and state. Signs in **only** as `seir-terraform-ca` (privileged
automation identity, see 01-user-mfa/notes.md) using ARM_* env vars. `use_cli = false`.
The group ID comes from 01's outputs (`terraform_remote_state`, local file).

## What it builds
1. **SEIR - Require MFA - SEIR_MultiCloud_Users**: all apps, all client types, grant = MFA.
   Includes only the group. Excludes all 5 Global Admins (by object ID).
   Starts **report-only** (`enforce_mfa = false`). Flip to true only after the sign-in logs are checked.
2. **SEIR - Require MFA - Admin roles** (optional, `create_admin_mfa_policy = false`):
   14 privileged roles (IDs checked against directoryRoleTemplates). It replaces what security defaults
   gives admins. It isn't created until approved.

## Decision 2026-12-19: security defaults was ON
- The first plan stopped at the precondition (security defaults ON). Nothing was created.
- Approved sequence: the operator turns security defaults off in the portal, then immediately applies
  01b with policy 2 **enforced** (`create_admin_mfa_policy = true`, `enforce_admin_mfa = true`).
  Policy 1 stays report-only.
- Break-glass: <break-glass-admin> is excluded from policy 2 only.
  It should stay unused day to day, with a long password stored offline.

## Applied and verified (2026-12-19, read-only checks as the Owner)
- Plan matched expectations (2 to add, 0 change, 0 destroy). Applied by the operator.
- **Policy 1** "SEIR - Require MFA - SEIR_MultiCloud_Users" (id 13ff634d-2c75-4dd2-b53e-70a34f7e1d51):
  state `enabledForReportingButNotEnforced`, includeGroups = [6114cd61-...] only, includeUsers empty,
  excludeUsers = the 5 Global Admins, apps All, clientAppTypes all, grant MFA (OR).
- **Policy 2** "SEIR - Require MFA - Admin roles" (id 0055662c-cf6f-480c-8434-8e1477e1bf81):
  state `enabled`, includeRoles = the 14 admin roles, excludeUsers = [<break-glass-object-id>] (<break-glass-admin>) only,
  apps All, clientAppTypes all, grant MFA (OR).
- **Security defaults OFF.** The CLI token can't read the policy itself (no Policy.Read.All), so this comes from the
  audit log: "Update security defaults" by <owner-admin> at 19:56:55Z, isEnabled true -> false.
  Both CA policies were created by app seir-terraform-ca at 19:58:41Z, so admins were unprotected for **1 min 46 s**.
  (An Identity Protection "Add policy: Default Policy" failure in the same second is an internal duplicate
  insert by Microsoft. Harmless.)
- **seir-terraform-ca credentials:** application passwordCredentials 0, keyCredentials 0,
  federatedIdentityCredentials 0. Service principal passwordCredentials 0, keyCredentials 0.
- Operator test: <owner-admin> sign-in to Entra prompted for MFA, so policy 2 is enforced.

## Security defaults guard
The plan reads `policies/identitySecurityDefaultsEnforcementPolicy` (read-only). If it is ON,
a precondition stops the plan with a clear error. Nothing gets turned off automatically.

## How to verify
- `terraform output`: security_defaults_enabled = false, policy state = enabledForReportingButNotEnforced
- Entra > Conditional Access > Policies: policy present, Report-only, assignments as above
- After amosw signs in: Sign-in logs > amosw > Report-only tab = "Report-only: Failure/Success"
  (would require MFA). After enforcing: Conditional Access tab = Success, MFA satisfied.

## Evidence (evidence/raw -> evidence/redacted)
Have = file is in evidence/raw/. A redacted copy goes in evidence/redacted/ under the same name.

| File | Proves | Status |
|---|---|---|
| 01b_01_ca-policies-list.png | Both SEIR CA policies exist | **have** |
| 02-veryify_06.png | Before enforce: Admin roles On, homework policy Report-only | **have** (typo name, 01b content) |
| 02_veryify_07.png | Enforce apply: 0 added, 1 changed, 0 destroyed (policy 1 only) | **have** (typo name, 01b content; unblurred original) |
| 01b_03_apply-enforce-policy1.png | Blurred copy of 02_veryify_07 (2026-12-29): output IDs covered | **have**, blurred (output IDs covered, policy-ID lines removed). Redacted copy done |
| 01b_03_apply-enforce-policy1.png.png | Outputs: both policies enabled, security_defaults_enabled = false | **have** (double .png) |
| 02-verify_08_ca-policies-enforced.png | After enforce: both policies On, homework policy modified 21:45Z | **have**, blurred (admin email + directory name). Renamed from 02-veryify_08.png, original replaced. Redacted copy done |

**Use terminal output / Activity log instead (can't be re-shot or text is clearer):** plan stopped by the
security-defaults precondition (terminal), security defaults true -> false (audit log entry 19:56:55Z,
recorded above), plan/apply 2 to add and the enforce plan 1 to change (terminal), secret deleted (`az ad app credential list`),
admin MFA prompt for <owner-admin> (sign-in log).
