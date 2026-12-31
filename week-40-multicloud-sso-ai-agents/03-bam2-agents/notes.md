# 03-bam2-agents: AI agent identities (-cli), built with az/gcloud

## Status: **BAM 2 (-cli) COMPLETE** (2026-12-27). Azure half proven 2026-12-26, GCP half proven 2026-12-27
(workflow run #2: azure-proof + gcp-proof both green). Next: BAM 3 (-tf) in 04-agent-tf.

## What was built (Azure half, 2026-12-26, az CLI as the Owner)
- App registration **seir-ai-agent-reader-cli** (single tenant, AzureADMyOrg) + its service principal.
  **0 secrets, 0 certificates**: keyless.
- Federated credential `github-seir-ai-agent-oidc-env-seir-ai-agent`:
  - issuer `https://token.actions.githubusercontent.com`, audience `api://AzureADTokenExchange`
  - subject `repo:ernestobengmensah@263978645/seir-ai-agent-oidc@1512941478:environment:seir-ai-agent`
    (ID-based, see "Subject fix" below. The first version was name-only.)
  - The branch is enforced by the environment: `seir-ai-agent` allows **main only** and has the operator as
    **required reviewer**. A job that uses an environment gets the environment, not the branch, in its token subject,
    so the subject + environment rules together mean: this repo, main, approved run.
- Security group **SEIR_AI_Agents_ReadOnly-cli**, with the service principal as its only member.
- Azure RBAC: **Reader** on resource group SEIR-ARC-RG, granted to the **group** (no direct role on the SP).
  Nothing at subscription scope.
- Nothing existing was changed. Object IDs are in Entra and not repeated here.

## Subject fix (2026-12-26): first run failed with AADSTS700213
- Error: **AADSTS700213, no matching federated identity record**. The credential expected the name-only subject
  `repo:ernestobengmensah/seir-ai-agent-oidc:environment:seir-ai-agent`, but GitHub presented the ID-based form
  `repo:ernestobengmensah@263978645/seir-ai-agent-oidc@1512941478:environment:seir-ai-agent`
  (owner `@`owner-ID / repo `@`repo-ID). Entra matches the subject **exactly**, so the token was refused. That failure
  is itself proof that a token from a different subject can't sign in.
- Fix: `az ad app federated-credential update` set the subject to the ID-based form. Issuer and audience are unchanged,
  and there's still exactly 1 federated credential.
- **Why the ID-based subject is better:** names can be reused, IDs can't.
  - If the repo or account is **renamed**, or deleted and **recreated** under the same name (by you or, after a
    username is freed, by someone else), a name-only subject would trust the new repo. The numeric IDs
    263978645 (owner) and 1512941478 (repo) belong to this exact account and repo forever, so a look-alike gets refused.
  - If the repo is ever recreated on purpose, the trust breaks loudly (AADSTS700213) instead of silently carrying over.
    Update the subject then, with the new repo ID.

## For the GCP half (next session)
- In the Workload Identity provider, pin the trust to the **IDs**, not only names. Map
  `attribute.repository_id = assertion.repository_id`, `attribute.repository_owner_id = assertion.repository_owner_id`
  and `attribute.environment = assertion.environment`, and use an attribute condition like
  `assertion.repository_owner_id == '263978645' && assertion.repository_id == '1512941478' && assertion.environment == 'seir-ai-agent'`
  (add `assertion.ref == 'refs/heads/main'` if you like).
- Grant `roles/iam.workloadIdentityUser` on the service account only to the principalSet for `attribute.repository_id/1512941478`,
  not to a repo-name attribute.

## GitHub side (operator)
- Public personal repo `seir-ai-agent-oidc`. Environment `seir-ai-agent`: main only + required reviewer.
- Environment **secrets** (masked in the public logs): AZURE_CLIENT_ID, AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID.
  These are identifiers, not credentials, but they're kept out of the public logs.
- Workflow: copy `github/.github/workflows/agent-azure-proof.yml` from this folder into the repo (main).
  Run it with workflow_dispatch and approve the environment.

## How to verify
1. Read-only checks (az): the app and SP have 0 password/key credentials. There's exactly 1 federated credential,
   with the subject above. `az ad group member check` = true. The group has Reader on SEIR-ARC-RG only, and the SP has no direct roles.
2. Workflow run (test proving that denied actions fail):
   - Step 1: OIDC login succeeds without any stored Azure secret.
   - Step 2: allowed read. `az group list` shows only SEIR-ARC-RG (least privilege), and the resources plus the Arc status are listed.
   - Step 3: denied write. PUT of a **new** NSG in SEIR-ARC-RG returns **HTTP 403 AuthorizationFailed**. The step
     fails the job if it gets anything else. A new NSG was chosen because the GCP VM can't be "started" through Arc,
     and a create never touches an existing resource. If it ever returned 201, delete `seir-agent-deny-test` and check the roles.
   - The raw error body (it contains object IDs) is not printed. Only the HTTP status and error code are shown.

## Evidence (evidence/raw -> evidence/redacted)
| File | Proves | Status |
|---|---|---|
| 03_bam2-azure-oidc-login.png | Step 1/1b: "Azure CLI login succeeds by using OIDC", subject claim = ID-based subject, job_workflow_ref on refs/heads/main, userType servicePrincipal | **have** |
| 03_bam2-azure-read-allowed.png | Step 2: only SEIR-ARC-RG visible, 2 resources listed, Arc status Disconnected (VM off) | **have** |
| 03_bam2-azure-write-denied-403.png | Step 3: "HTTP status: 403 error code: AuthorizationFailed", PASS line | **have** |

## Result (2026-12-26, second run, after the subject fix)
- Job **azure-proof succeeded in 17 s**, all steps green. OIDC login works keyless, the read is allowed, and the write is denied with 403.
- Screenshots reviewed: no IDs appear in plain text. The secrets show as `***`. The owner/repo IDs in the subject claim are
  public GitHub identifiers, not credentials.
- Follow-ups (small, not done):
  - The run had **step debug logging on** (`##[debug]` lines, including the short-lived ID-token request URL).
    In a public repo, turn it off (delete the ACTIONS_STEP_DEBUG / ACTIONS_RUNNER_DEBUG secret or variable, or don't re-run with debug).
  - The debug log shows AZURE_TENANT_ID evaluating to `' ***'` (a **leading space**). It worked, but re-save that
    secret without the whitespace.

## GCP half: built 2026-12-27 (gcloud as project Owner, project class7-5-sovereignman)
- Enabled `sts.googleapis.com` (needed for the token exchange). iam and iamcredentials were already on.
- Service account **ai-agent-reader-cli** with **roles/compute.viewer** at project level, its only role.
  **0 user-managed keys.** The org policy `iam.disableServiceAccountKeyCreation` is enforced anyway.
- Workload identity pool **seir-github-cli** (global) + OIDC provider **github-oidc-cli**:
  - issuer `https://token.actions.githubusercontent.com`, default audience
  - mapping: `google.subject=assertion.sub`, `attribute.repository_id`, `attribute.repository_owner_id`, `attribute.environment`
  - condition: `assertion.repository_id == '1512941478' && assertion.repository_owner_id == '263978645' && assertion.environment == 'seir-ai-agent'`
- SA IAM policy: exactly 1 binding, **roles/iam.workloadIdentityUser** to
  `principalSet://iam.googleapis.com/projects/<number>/locations/global/workloadIdentityPools/seir-github-cli/attribute.repository_id/1512941478`.
- The Google-managed pool `agents.global.proj-<number>.system.id.goog` and all existing SAs were left alone.
- Read-only checks passed: 0 keys, SA policy = that one binding, project role = compute.viewer only, provider ACTIVE
  with the condition and mapping above.
- **Two layers of pinning:** the provider refuses any token that isn't from this repo ID, owner ID and environment.
  Inside the pool, only the repo-ID principalSet may impersonate the SA.

## GCP workflow job (`gcp-proof`, same file as the Azure job)
- Environment secrets: **GCP_WIF_PROVIDER** (full provider resource name), **GCP_SA_EMAIL**.
- Step 0 masks the project ID and project number derived from those secrets before anything runs.
- Step 1: `google-github-actions/auth@v2` (WIF, no key) + `setup-gcloud@v2`. Step 1b checks that the access token's email
  (from tokeninfo) equals the SA, without printing it, and shows the credential type `external_account`.
- Step 2: allowed read, `gcloud compute instances list` (name, zone, status).
- Step 3: denied write, POST of a **new** firewall rule `seir-agent-deny-test`. It's built to be harmless even if allowed:
  **disabled**, DENY, source 192.0.2.0/24 (TEST-NET-1), default network (not the VM's myvpn-1). It passes only on
  **HTTP 403** (PERMISSION_DENIED / forbidden). SA key creation isn't used as the test, because the org policy would block it whatever IAM says.

## GCP evidence (evidence/raw -> evidence/redacted)
| File | Proves | Status |
|---|---|---|
| 03_bam2-gcp-wif-login.png | Steps 1/1b: auth@v2 created a credentials file, credential type `external_account`, "Access token belongs to the agent service account: yes" | **have** |
| 03_bam2-gcp-read-allowed.png | Step 2: instances list = seir-crosscloud-01, us-central1-a, TERMINATED | **have** |
| 03_bam2-gcp-write-denied-403.png | Step 3: "HTTP status: 403 status: n/a reason: forbidden", PASS line | **have** |

## GCP result (2026-12-27, run #2 of agent-azure-proof; run #3 was a duplicate, cancelled)
- **gcp-proof succeeded in 28 s** (azure-proof also green in the same run). Keyless WIF login works, the read is allowed,
  and the write is denied with **HTTP 403**.
- The Compute API's 403 body had `reason: forbidden` and no `status` field, so the step passed through the
  `forbidden` branch of its check. The HTTP code was exactly 403 either way.
- Confirmed read-only afterwards: the firewall rule `seir-agent-deny-test` **does not exist**, and the SA still has **0 user-managed keys**.
- Screenshots reviewed: no project ID, project number or emails visible, and no debug lines (step debug is off).
- Warnings, harmless, for later housekeeping:
  - **Node.js 20 deprecation** annotations on `azure/login@v2` and the `google-github-actions/*@v2` actions.
    Move to versions that run on Node 24 (and pin by commit SHA) when available.
  - auth@v2: "create_credentials_file is true, but the workspace is empty". Expected, because there's no checkout; gcloud
    uses that file in later steps. Leave it as is, or add a checkout step.

## Still to do
- Nothing left in BAM 2. Next: BAM 3, the same identities in Terraform with suffix -tf, side by side with -cli.
  Plan written 2026-12-27 in `04-agent-tf/PLAN.md` (separate environment `seir-ai-agent-tf`); build on 2026-12-28.
