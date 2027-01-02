# Week 42: Santa's Nice List (Entra ID to GCP)

**Status:** complete (2027-01-01)

**Brief:** create a cloud resource, add it to Entra ID and give an Entra user access to it.
The resource and the user are named after a holiday, and the user must have MFA.

**Result:** Father Christmas signs in to Google Cloud with his Entra account and MFA, and reads a
Christmas card in a private bucket. Another Entra user, who isn't on the Nice List, is refused.
There is no Google account for him, no client secret and no key.

## What I built
Terraform, 16 resources, with its own local state.

| Where | What |
|---|---|
| Entra | App registration and enterprise app **Santas Sleigh to GCP**: ID token sign-in, assignment required |
| Entra | Admin consent for `openid profile email` only |
| Entra | Group **SEIR_Nice_List**, the only group assigned to the app |
| Entra | User **father.christmas@seir75.com**, in SEIR_Nice_List and in the existing SEIR_MultiCloud_Users |
| GCP | Workforce identity pool `north-pole-workforce` with OIDC provider `entra-sleigh` |
| GCP | Private bucket `santas-nice-list-<suffix>` holding `christmas-card.txt` |
| GCP | Two read-only roles for the Nice List group, on this bucket only |

## How it works
```text
father.christmas@seir75.com
  -> Entra sign-in: password + MFA (Conditional Access)
  -> Santas Sleigh to GCP: is the user in an assigned group?   no -> AADSTS50105
  -> ID token carrying the SEIR_Nice_List group ID
  -> GCP workforce pool: does the token carry that group?      no -> rejected
  -> Bucket IAM: that group may read                           -> christmas-card.txt
```

| Christmas version | Technical version |
|---|---|
| The Nice List | Entra group SEIR_Nice_List |
| The sleigh, which only carries people on the list | Enterprise app with assignment required |
| The North Pole gate, which checks the list again | Workforce pool provider and its attribute condition |
| The present | The bucket and the card |
| Looking at your present without changing it | `storage.objectViewer` and `storage.legacyBucketReader` |

- **No client secret:** the provider uses the ID token flow, so there is nothing to leak or rotate.
- **Small token:** the app only sends groups assigned to it, not every group the user is in.
- **Least privilege:** he has no project-level role. The direct bucket link works without one.

## Where MFA comes from
MFA comes from **Conditional Access, not security defaults**. Security defaults were turned off in week 40.

The week 40 policy "SEIR - Require MFA - SEIR_MultiCloud_Users" requires MFA for every app. Father Christmas
is covered because he is a member of that group, which also gives him the Entra ID P2 licence. This homework adds
him as a member and changes nothing else about the group or the policy.

The Entra sign-in log shows it working: his first correct password was stopped with error 50072 (must enrol in MFA)
and Conditional Access = failure. After he registered, sign-in succeeded with Conditional Access = success.

## Issues hit and fixed
| Issue | Fix |
|---|---|
| The first password from Terraform kept being refused (error 50126) | Reset it as admin in Entra (Users > Father Christmas > Reset password) and signed in with the temporary password |
| The sign-in link broke when copied from the terminal, which added line breaks and spaces | Use the link as one unbroken line |
| Users can't consent for themselves when an app requires assignment | Granted admin consent for the three sign-in scopes in Terraform, before testing |
| The Google provider was first pinned to `~> 6.0`, but week 40 uses `~> 8.0` | Moved to `~> 8.0` before the apply; the plan was still 16/0/0 |
| Google's docs don't say whether a direct bucket link works without a project role | Tested with bucket-only access first; it works, so no extra role was added |

## Known trade-offs
- **Extra VM access:** SEIR_MultiCloud_Users also grants "Virtual Machine User Login" on the week 40 server
  `seir-crosscloud-01`, so Father Christmas gets that too. I accepted this for the homework.
  **Future fix:** include SEIR_Nice_List in the Conditional Access policy and give it its own P2 licence, then remove him
  from SEIR_MultiCloud_Users.
- **P2 trial ends 2027-01-19:** Conditional Access and group assignment to the app depend on it.
- **Pool name:** after a destroy, `north-pole-workforce` stays reserved for about 30 days. Set another `pool_id` to rebuild sooner.

## Proof
| Proof | Shows |
|---|---|
| [42_01](proofs/42_01_tf-plan.png) | Plan: 16 to add, 0 to change, 0 to destroy |
| [42_02](proofs/42_02_tf-apply.png) | Apply complete, 16 added, password hidden |
| [42_03](proofs/42_03_app-in-entra.png) | The app in Entra with assignment required |
| [42_04](proofs/42_04_group-assigned.png) | SEIR_Nice_List is the only assignment |
| [42_05](proofs/42_05_mfa-setup.png) | Father Christmas setting up Microsoft Authenticator at first sign-in |
| [42_05b](proofs/42_05b_gcp-console-welcome-father-christmas.png) | Signed in to the Google Cloud console as father.christmas@seir75.com |
| [42_06](proofs/42_06_father-christmas-reads-card.png) | The bucket and card, opened through `north-pole-workforce` |
| [42_06b](proofs/42_06b_card-contents.png) | The card: "You're on the Nice List!" |
| [42_07](proofs/42_07_amosw-blocked.png) | amosw refused with AADSTS50105 |

## Run it
Needs `az login`, `gcloud auth application-default login`, and the Workforce Pool Admin role on the GCP organization.

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars   # then fill in your IDs
terraform init
terraform plan -out tfplan
terraform apply tfplan
terraform output -raw father_christmas_first_password | Set-Clipboard
```

The state file holds the first password, so it is git-ignored and stays local.

## How I used AI
- **Me:** ran the Terraform plan and apply, did the browser tests and MFA setup, took the screenshots and blurred them.
- **Claude Code:** planned the design, wrote the Terraform and README drafts, and checked my work.
