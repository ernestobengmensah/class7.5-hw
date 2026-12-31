# 01-user-mfa: notes

## What was built (Terraform, applied 2026-12-19 as the Owner via Azure CLI)
- User **amosw@seir75.com** (object 6063f65f-8f40-4786-977d-fb67bd640490), Member, usage location GB,
  random 20-char initial password, must change at first sign-in.
- Group **SEIR_MultiCloud_Users** (object 6114cd61-d67b-4f46-90d8-6a68b894e5b1), security, cloud-neutral.
  amosw is a member. Users come from `var.users`, so adding a user = one map entry.
- **Group-based licensing:** AAD_PREMIUM_P2 on the group (msgraph `assignLicense`).
  amosw: licenseAssignmentStates = Active, assignedByGroup = the group, no error.
  `terraform destroy` does NOT remove the group licence (action resource): remove it by hand if ever needed.
- **Virtual Machine User Login** for the group on Arc machine seir-crosscloud-01 (additive, approved).
  Role assignment 32717fc3-aadf-8c5d-3616-03ea523f1e06. No direct user assignment.
- **seir-terraform-ca** app registration (client a06a4856-56b0-41ff-ac3d-809f7ae9c046): see below.

## seir-terraform-ca: privileged automation identity
- Why: the Azure CLI token can't carry `Policy.ReadWrite.ConditionalAccess`, so Terraform can't
  manage CA with CLI auth. 01b-ca-policy signs in as this app instead.
- Graph application permissions (admin-consented in Terraform): Policy.ReadWrite.ConditionalAccess,
  Policy.Read.All, Application.Read.All, Group.Read.All. Nothing else.
- **Privileged:** whoever holds its credential can change Conditional Access tenant-wide.
- No credential lives in Terraform or git. The operator creates a **1-day** client secret
  in their own shell for one apply and deletes it right after.
- **Planned move:** GitHub Actions OIDC federated credential (no secret) once the personal repo exists.

## How to verify
```powershell
terraform -chdir=01-user-mfa output
az ad group member list --group SEIR_MultiCloud_Users --query "[].userPrincipalName"
az role assignment list --scope <arc_machine_id> --query "[].{who:principalName,role:roleDefinitionName,type:principalType}"
az rest --method GET --url "https://graph.microsoft.com/v1.0/users/amosw@seir75.com?`$select=usageLocation,licenseAssignmentStates"
```
BAM 1 proof: uncomment `hanw` in terraform.tfvars → `terraform plan` must show only
1 password + 1 user + 1 membership to add, 0 change, 0 destroy.

## Evidence (evidence/raw -> evidence/redacted)
Have = file is in evidence/raw/. A redacted copy goes in evidence/redacted/ under the same name.

| File | Proves | Status |
|---|---|---|
| 01-user-mfa_01_user-and-group-membership.png | amosw (Member, GB) is in SEIR_MultiCloud_Users (with Licenses blade, P2 via group, if it fits) | missing |
| 01-user-mfa_02_arc-vm-user-login-role.png | Arc machine IAM: group = Virtual Machine User Login, no direct user entry | missing |
| 01-user-mfa_03_state-list.png | `terraform state list` in 01: user (users map), group + membership, group licence, VM User Login role, CA automation app. BAM 1 proof | **have** (2026-12-29); redacted copy: no IDs, no blur needed |

**Use terminal output instead of screenshots:** terraform apply/output (6 + 6 added), BAM 1 second-user plan,
seir-terraform-ca permissions and empty credential list (`az ad app credential list`).
