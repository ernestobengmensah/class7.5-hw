Start each session by reading RESUME.md (local only, not in git).

# Homework: Entra ID multi-cloud SSO + AI agent identities

## Context
- Entra tenant already federated to GCP (Entra-to-GCP lab, ../week-35-entra-to-gcp-vm).
- Test user Chewbacca already signs in to the GCP Windows server with MFA.
- Entra-to-AWS lab is in progress (../week-38-aws-cross-cloud-lab, Gate 5).

## Rules
- Work only inside this folder. Don't edit files in the sibling lab folders.
- Start any new part read-only; show a plan before changing anything.
- Never delete, destroy or modify existing users, groups, policies, federation or
  SSO config, or anything from the labs. Never touch AWS resources unless I ask.
- Grant access through Entra groups, not direct user assignment.
- Enforce MFA with Conditional Access (in Terraform), not per-user MFA.
- AI agent identities: read-only, least privilege, keyless (workload identity
  federation) where possible. Every part ships with a test proving denied actions fail.
- No secrets in code or git. Sensitive Terraform outputs only.
- Each part ends with a short notes.md: what was built, how to verify, evidence list.

## Licence
- Entra ID P2 is a 30-day TRIAL (AAD_PREMIUM_P2, 100 seats), started 2026-12-19,
  expires 2027-01-19. Conditional Access and group assignment to enterprise apps
  stop working after that. Finish 01-04 and the AWS group/SCIM step before then.

## Access path (confirmed, not an SSO app)
- GCP VM seir-crosscloud-01 -> Azure Arc -> AADLoginForWindows.
- Login authorization = Azure RBAC "Virtual Machine User Login" on the Arc machine,
  granted to the Entra group SEIR_MultiCloud_Users (cloud-neutral name).

## Later: AWS extension (phase 05, nothing built yet)
- After the Entra-to-AWS lab is finished, the SAME user(s) and group get AWS access.
- Group membership in SEIR_MultiCloud_Users stays the single source of access:
  AWS = assign that group to the "AWS IAM Identity Center" enterprise app + SCIM scope.
- 05-aws-extension is its own Terraform root module with its own state. It reads
  group_object_id from 01-user-mfa outputs (terraform_remote_state); it never edits 01.
- AI agent in AWS: an IAM role trusting the same GitHub Actions OIDC issuer and
  subject as the Azure/GCP agent identities (personal repo, main branch, environment).
- Group assignment + SCIM need P1/P2, so this must happen before 2027-01-19.

## Folder and repos
- This folder is `class7.5-hw/week-40-multicloud-sso-ai-agents` (GitHub: `ernestobengmensah/class7.5-hw`, public).
- Sibling labs: `../week-35-entra-to-gcp-vm` (Entra to GCP) and `../week-38-aws-cross-cloud-lab` (Entra to AWS).
  Until their PRs are merged, each one is only on its own branch.
- The agent OIDC repo `seir-ai-agent-oidc` is a separate GitHub repo and is unchanged.
- Branches: one per homework, cut from `main` and merged back by PR.
- Run Terraform only with this folder's branch checked out (or `main` after the merge). On other branches the `.tf`
  files are missing but the ignored state files stay, so a plan there would propose destroying everything.
