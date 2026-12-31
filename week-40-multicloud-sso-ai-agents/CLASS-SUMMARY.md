# Entra ID multi-cloud SSO + AI agent identities

**Entra ID multi-cloud SSO + AI agent identities: homework and BAM 1-3 complete.**

| Item | Status | What proves it |
|---|---|---|
| Homework | ✅ | A new Entra user signs in by RDP to the Windows server **in GCP** (via Azure Arc), with MFA enforced by Conditional Access |
| BAM 1 | ✅ | Users, group, P2 licence, VM login role and CA policies are all Terraform. Access goes only through the group, and verify.ps1 passes 18/18 |
| BAM 2 | ✅ | Keyless AI agent identities (az/gcloud) in Azure and GCP: GitHub OIDC login, reads allowed, writes denied with **403** |
| BAM 3 | ✅ | The same identities in Terraform (`-tf`), side by side. All 5 proof jobs green, separation test rejected, destroy → re-apply green again |

## Homework: Entra user + MFA on a GCP server
![RDP session on the GCP server: whoami = azuread\amosw](evidence/redacted/02-verify_02_rdp-whoami-azuread-amosw.png)
*RDP with an Entra web account to the GCP Windows server: `whoami` = `azuread\amosw`.*

![MFA prompt during RDP sign-in](evidence/redacted/02-verify_04_rdp-mfa-prompt.png)
*Conditional Access forces Microsoft Authenticator approval during the RDP sign-in.*

![Both Conditional Access policies On](evidence/redacted/02-verify_08_ca-policies-enforced.png)
*Both SEIR Conditional Access policies are **On** (the group policy and the admin-roles policy).*

## BAM 1: everything in Terraform, access through one group
![terraform state list in 01-user-mfa](evidence/redacted/01-user-mfa_03_state-list.png)
*Terraform owns the user (a `users` map), the group and its membership, the group-based P2 licence and the VM login role for the group.*

![Terraform apply enforcing the CA policy](evidence/redacted/01b_03_apply-enforce-policy1.png)
*The CA policy is managed in Terraform: report-only → enabled in one reviewed apply (1 changed).*

![verify.ps1 all checks passed](evidence/redacted/02-verify_01_verify-ps1-all-passed.png)
*`verify.ps1` (read-only): user, group membership, group licence, group role on the Arc machine, CA, Arc and network all PASS.*

## BAM 2: keyless, read-only AI agent identities (az / gcloud)
![Azure OIDC login with no secret](evidence/redacted/03_bam2-azure-oidc-login.png)
*GitHub Actions logs in to Azure through a federated credential: no secret, and the subject is pinned to the repo's numeric IDs.*

![Azure write denied 403](evidence/redacted/03_bam2-azure-write-denied-403.png)
*Azure: creating a resource is refused with **403 AuthorizationFailed** (Reader only).*

![GCP write denied 403](evidence/redacted/03_bam2-gcp-write-denied-403.png)
*GCP: creating a (disabled, harmless) firewall rule is refused with **HTTP 403** (compute.viewer only).*

## BAM 3: the same identities in Terraform, side by side
![terraform plan 12 to add](evidence/redacted/04_bam3-tf-plan.png) ![terraform apply 12 added](evidence/redacted/04_bam3-tf-apply.png)
*Reviewed plan → apply: 12 resources, all outputs sensitive, no keys or passwords.*

![Run with all 5 jobs green](evidence/redacted/04_bam3-run-all-jobs-green.png)
*One run proves all four identities (Azure/GCP × cli/tf) plus the separation test.*

![Separation test rejected](evidence/redacted/04_bam3-separation-test-rejected.png)
*The -cli environment can't use the -tf identities: Azure **AADSTS700213**, GCP **rejected by attribute condition**, each with a passing control.*

![Re-apply run all green](evidence/redacted/04_bam3-reapply-all-jobs-green.png)
*After `terraform destroy` → re-apply (new pool ID), every job is green again: repeatable.*

> **Talking points (about 60 s)**
> - **One group is the single source of access.** Membership of `SEIR_MultiCloud_Users` gives the licence, the VM login role
>   and MFA. Nobody gets a direct assignment.
> - **MFA is enforced by Conditional Access, written in Terraform.** It went report-only first, with break-glass and admins excluded,
>   then was switched on after checking the sign-in logs.
> - **AI agents are keyless and read-only.** GitHub OIDC / workload identity federation, no secrets or keys anywhere,
>   trust pinned to the **numeric repo and owner IDs** plus a protected environment (main only, required reviewer).
>   Every agent ships with a test proving that writes fail with 403.
> - **Separation test.** The CLI-built and Terraform-built identities trust different environments, and a job in one
>   environment is provably rejected by the other's identity.
> - **Repeatable.** `terraform destroy` touched only the -tf objects (the -cli jobs stayed green), and a re-apply with a fresh
>   pool ID brought everything back green.
