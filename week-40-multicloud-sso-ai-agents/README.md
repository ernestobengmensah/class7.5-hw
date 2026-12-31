# Homework: Entra ID multi-cloud SSO + AI agent identities

A new Entra ID user signs in with MFA (enforced by Conditional Access) to a
Windows server running in **GCP**, using the Azure Arc path from the SEIR-1
Cross-Cloud IAM lab. Then read-only, keyless identities are built for AI agents
in Azure and GCP.

## Licence
Entra ID P2 **trial**, started 2026-12-19, **expires 2027-01-19**.
Conditional Access, group-based licensing and group assignment to enterprise
apps depend on it.

## Access model
```text
amosw@seir75.com (+ more users through var.users)
   -> SEIR_MultiCloud_Users (Entra security group, single source of access)
        -> Azure RBAC "Virtual Machine User Login" on Arc machine seir-crosscloud-01
             -> AADLoginForWindows -> Windows Server 2025 in GCP
   CA policy: members of SEIR_MultiCloud_Users must use MFA (report-only first)
```

## Parts
| Folder | What | Status |
|---|---|---|
| 00-discovery | Assignment text, read-only findings | done |
| 01-user-mfa | Terraform: users map, group, P2 group licence, VM login role, seir-terraform-ca app | applied |
| 01b-ca-policy | Terraform (as seir-terraform-ca): CA MFA policy, report-only first | applied, both policies **enforced** |
| 02-verify | Verification script + RDP/MFA evidence | **done**: verify.ps1 18/18, T1 MFA passed (T2/T3 optional, not done) |
| 03-bam2-agents | BAM 2: agent identities with az/gcloud (suffix -cli), GitHub OIDC, keyless | **done 2026-12-27**: Azure + GCP workflow run passed (OIDC/WIF login, read allowed, write 403) |
| 04-agent-tf | BAM 3: same identities in Terraform (suffix -tf) | **done 2026-12-29**: 12 resources, run #4 5/5 green (incl. separation test), destroy → -cli unaffected → re-apply, run #6 5/5 green |
| 05-aws-extension | Later: AWS access for the same group + AWS agent role | design only |
| 06-test-users | Future homework: 5 test users with MFA, deploy/destroy x5, Terraform only | future (not started) |
| 07-agent-id-extra | Optional: Entra Agent ID blueprint version | optional, after 01-04 |

BAM 1 (users as a Terraform map variable, all access through the group) counts as done via 01/01b.
Class-facing proof of completion: [CLASS-SUMMARY.md](CLASS-SUMMARY.md). Next: the detailed write-up.

Each part has its own Terraform state (local, gitignored) and a `notes.md`.

## Privileged automation identity: seir-terraform-ca
The Azure CLI token can't manage Conditional Access, so 01 creates the app registration
`seir-terraform-ca`. It has Graph application permissions Policy.ReadWrite.ConditionalAccess,
Policy.Read.All, Application.Read.All and Group.Read.All. **This is a privileged
identity:** its credential can change CA tenant-wide. It never has a stored credential. The
operator creates a 1-day secret in their own shell for one 01b apply and deletes it
straight after. **It moves to a GitHub Actions OIDC federated credential (no secret) once
the personal repo exists.**

## Rules
See [CLAUDE.md](CLAUDE.md). The short version: change only things in this folder,
grant access through groups, no secrets in git, and never touch the existing lab objects.

## Later: AWS extension
After the Entra-to-AWS lab (`../week-38-aws-cross-cloud-lab`) is finished:
- The **same group** `SEIR_MultiCloud_Users` is assigned to the existing
  "AWS IAM Identity Center" enterprise app and put in SCIM scope. No new user or
  group is created, so removing someone from the group removes GCP and AWS access together.
- `05-aws-extension` is a **separate root module with its own state**. It reads
  `group_object_id` from `01-user-mfa` outputs and does not change 01.
- The AI agent gets an AWS IAM role that trusts the same GitHub Actions OIDC issuer
  (`token.actions.githubusercontent.com`) and subject as the Azure/GCP agent identities.
- Group assignment and SCIM need Entra P1/P2: **do this before 2027-01-19**.
