# 04-agent-tf: BAM 3, AI agent identities (-tf) in Terraform

## Status: **BAM 3 (-tf) COMPLETE** (2026-12-29)
Cycle 1: applied (12 added, pool suffix `c08b`), proven in run #4 (5/5 green), then **destroyed (12 destroyed)**, with the -cli jobs
still green. Cycle 2: re-applied (12 added, pool `seir-github-tf-3567`), proven in **run #6 (5/5 green)**.
Live now: the cycle-2 -tf objects. Pool `seir-github-tf-c08b` is soft-deleted (reserved until about 2027-01-28).
Post-apply: `terraform plan` = No changes. The -tf app has 0 secrets/certs, the -tf SA has 0 keys, and the group membership is confirmed.
The -cli FIC subject, provider condition and SA policy are unchanged.
**Workflow run #4: all 5 jobs green** (azure-proof cli/tf, gcp-proof cli/tf, separation-test).

## Result: run #4 of agent-azure-proof (2026-12-29)
- azure-proof (tf) and gcp-proof (tf): keyless login, read allowed, write denied with 403. The same steps as -cli, and -cli stays green.
- separation-test (in the -cli environment):
  - Azure: control "-cli identity -> token issued". The -tf identity was refused with **error invalid_client, AADSTS700213** → PASS.
  - GCP: control "-cli provider -> STS token issued". The -tf provider was refused with **unauthorized_client, rejected by
    attribute condition: yes** → PASS.
  - So a token from environment `seir-ai-agent` can't use either -tf identity. The trusts are independent, as designed.
- Evidence names fixed 2026-12-29: `04_bam3-tf-azure-oidc-login.png.png` → `04_bam3-tf-azure-oidc-login.png`, and
  `04_bam3-tf-gcp-oidc-login.png.png` → `04_bam3-tf-gcp-wif-login.png` (agreed name).

## Repeatability (step 7, 2026-12-29)
### Destroy (cycle 1)
- `terraform plan -destroy -out tfplan-destroy`: **0 add / 0 change / 12 destroy**, all -tf, 0 matches for `-cli`.
- `terraform apply tfplan-destroy`: **Apply complete! Resources: 0 added, 0 changed, 12 destroyed.** State is now empty.
- Read-only after destroy:
  - The -tf app, group and SA are gone. Pool `seir-github-tf-c08b` is **DELETED** (soft-deleted for 30 days, ID reserved).
  - -cli is unchanged: FIC subject, group membership, Reader role, provider `github-oidc-cli` ACTIVE, SA compute.viewer.
  - The STS API is still enabled.
### -cli still works (run with seir-ai-agent-tf REJECTED)
- In the review dialog only `seir-ai-agent` is approved, so azure-proof (cli) and gcp-proof (cli) must be green.
  The tf matrix jobs are rejected and don't run.
- **separation-test goes red in this run, and that's expected.** It runs in the -cli environment, and its controls pass, but the -tf
  identities it targets no longer exist. Azure answers "application not found" instead of AADSTS700213, and GCP
  rejects the deleted provider instead of applying the attribute condition. The step only passes on those exact codes,
  so it fails. That's still a refusal, just for a different reason (no identity at all, rather than trust mismatch).
  It goes green again after the re-apply, once the 2 -tf secrets in `seir-ai-agent` are updated.
- Run done: cli jobs green, tf rejected, separation-test red as expected (04_bam3-cli-still-works.png).
### Re-apply (cycle 2)
- `terraform plan -out tfplan`: **12 add / 0 change / 0 destroy**, 0 `-cli`, 0 key/password, 0 authoritative IAM.
- `terraform apply tfplan`: **Apply complete! Resources: 12 added.** New pool **`seir-github-tf-3567`** (cycle 1 was
  `c08b`, still DELETED and reserved). Fresh `random_id` = new pool ID, with no manual rename and no 409.
- Post-apply: `terraform plan` = No changes. The app has 0 secrets/certs, the SA has 0 keys, and the -cli FIC is unchanged.
- Changed values: a new Azure client ID (new app) and a new provider name (new pool). The SA email, tenant and subscription are unchanged.
  4 secrets updated: AZURE_CLIENT_ID + GCP_WIF_PROVIDER in seir-ai-agent-tf, AZURE_CLIENT_ID_TF + GCP_WIF_PROVIDER_TF in seir-ai-agent.
### Run #6 (after the re-apply)
- **All 5 jobs green**: azure-proof cli/tf, gcp-proof cli/tf, separation-test (04_bam3-reapply-all-jobs-green.png).
- So the cycle-2 identities work with only the 4 secret updates and no code change, and the separation test passes again.
- **Repeatability proven:** plan → apply → prove → destroy (-cli unaffected) → re-apply → prove, with no manual cleanup.
Design and decisions: see PLAN.md (separate environment `seir-ai-agent-tf`, expected plan **12** to add).

## What is built (Terraform, own local state)
- Azure (6): app `seir-ai-agent-reader-tf` + SP (no password/cert), federated credential
  (subject `repo:ernestobengmensah@263978645/seir-ai-agent-oidc@1512941478:environment:seir-ai-agent-tf`),
  group `SEIR_AI_Agents_ReadOnly-tf` + SP membership, Reader on SEIR-ARC-RG to the group (RG is a data source).
- GCP (6): random_id (pool suffix), SA `ai-agent-reader-tf` (no keys), `google_project_iam_member` compute.viewer,
  pool `seir-github-tf-<hex>` + provider `github-oidc-tf` (condition pinned to repo ID, owner ID and environment
  seir-ai-agent-tf), `google_service_account_iam_member` workloadIdentityUser for the repo-ID principalSet.
- Not managed: sts.googleapis.com (shared with -cli), SEIR-ARC-RG, anything -cli.
- Guards in variables.tf: suffix can't be "cli", and the environment can't be "seir-ai-agent".

## Workflow (2026-12-29): `agent-azure-proof.yml` (kept in 03-bam2-agents/github/.github/workflows/)
- `azure-proof` and `gcp-proof` each run a matrix: cli -> environment `seir-ai-agent`, tf -> `seir-ai-agent-tf`.
  The steps are identical, and the secret names match in both environments. That's 4 proof jobs.
- `separation-test` runs in the **-cli** environment with 2 extra secrets there (`AZURE_CLIENT_ID_TF`, `GCP_WIF_PROVIDER_TF`):
  - Azure: a raw Entra token exchange of a GitHub OIDC token. Control: the -cli client ID must get a token. Test: the -tf client
    ID must fail with **AADSTS700213** (the subject says environment seir-ai-agent; -tf trusts only seir-ai-agent-tf).
  - GCP: a raw STS exchange. Control: the -cli provider must issue a token. Test: the -tf provider must fail with
    **unauthorized_client / rejected by attribute condition**.
  - The controls prove that the rejection isn't a broken request. Only error codes are printed, never raw responses.
- After a -tf destroy/re-apply, 4 secrets change: AZURE_CLIENT_ID + GCP_WIF_PROVIDER in seir-ai-agent-tf, and
  AZURE_CLIENT_ID_TF + GCP_WIF_PROVIDER_TF in seir-ai-agent.

## How to verify
- `terraform plan` = 12 to add / 0 change / 0 destroy on the first run. Afterwards: "No changes".
- Read-only: the app/SP have 0 secrets/certs, the SA has 0 user-managed keys, the FIC subject and provider condition are as above,
  and the -cli objects are unchanged.
- Workflow matrix: azure-proof (tf) and gcp-proof (tf) do login / read allowed / write 403. The separation test (a -cli
  environment job using the -tf identity) must be rejected.

## Evidence (evidence/raw -> evidence/redacted)
| File | Proves | Status |
|---|---|---|
| 04_bam3-tf-plan.png | Plan: 12 to add, 0 to change, 0 to destroy | **have** |
| 04_bam3-tf-apply.png | Apply complete! Resources: 12 added, outputs `<sensitive>` | **have** |
| 04_bam3-tf-azure-oidc-login.png | azure-proof (tf) OIDC login | **have** |
| 04_bam3-tf-azure-read-allowed.png | azure-proof (tf) read allowed | **have** |
| 04_bam3-tf-azure-write-denied-403.png | azure-proof (tf) 403 AuthorizationFailed | **have** |
| 04_bam3-tf-gcp-wif-login.png | gcp-proof (tf) WIF login | **have** |
| 04_bam3-tf-gcp-read-allowed.png | gcp-proof (tf) read allowed | **have** |
| 04_bam3-tf-gcp-write-denied-403.png | gcp-proof (tf) 403 | **have** |
| 04_bam3-separation-test-rejected.png | AADSTS700213 + unauthorized_client (attribute condition), both PASS, with controls | **have** |
| 04_bam3-run-all-jobs-green.png | Run #4: all 5 jobs green | **have** |
| 04_bam3-tf-destroy.png | Destroy: 12 destroyed, -tf only | **have** |
| 04_bam3-cli-still-works.png | cli jobs green after the -tf destroy (tf rejected, separation-test red as expected) | **have** |
| 04_bam3-tf-reapply.png | Re-apply: 12 added, new pool `seir-github-tf-3567` | **have** (raw only: shows subscription/project IDs, the SA email and object IDs. Not for redacted; use the run screenshot below) |
| 04_bam3-reapply-all-jobs-green.png | Run #6 after the re-apply: all 5 jobs green | **have**, redacted copy done |
