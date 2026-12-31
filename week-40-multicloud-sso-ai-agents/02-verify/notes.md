# 02-verify: notes

## What was verified
amosw@seir75.com -> SEIR_MultiCloud_Users -> Azure RBAC "Virtual Machine User Login" on Arc machine
seir-crosscloud-01 -> AADLoginForWindows -> RDP with an Entra web account to the Windows Server in **GCP**.

## Baseline (2026-12-19, verify.ps1, read-only)
14 PASS, 2 FAIL (expected): Arc Disconnected and GCP VM TERMINATED.

## Resume log (2026-12-19)
- VM started. New external IP 146.148.67.144 (internal 10.0.20.2).
- seir-allow-rdp source: <previous-operator-ip>/32 -> <home-ip>/32 (tcp:3389, tag seir-rdp). Never 0.0.0.0/0.
- hosts file: new copy staged in the scratchpad (one-line diff 34.9.159.155 -> 146.148.67.144). The operator copied it.
- 20:25:38Z Arc Connected. After the hosts fix, **verify.ps1: ALL CHECKS PASSED** (18/18), see 02-verify_01.

## amosw first sign-in (steps A-E, done 2026-12-19, policy 1 in report-only)
- A/B: one-time password from `terraform output -json initial_passwords`, changed at first sign-in.
  (Sign-in log: 50126 invalid credentials x2, then 50055 password expired (forced change), then success.)
- C: Microsoft Authenticator registered at aka.ms/mysecurityinfo (My Signins 21:10:59Z = multiFactorAuthentication).
- D: RDP with "Use a web account to sign in" -> `whoami` = **azuread\amosw** on seir-crosscloud-01.
  Sign-in log app = "Microsoft Remote Desktop Client" -> resource "Microsoft Remote Desktop".
  21:14:28Z first attempt logged error code 50206 (cause not investigated), then 21:14:37Z success.
- E: Portal sign-in log, policy "SEIR - Require MFA - SEIR_MultiCloud_Users", Policy state Report-only.
  Operator reported both **Report-only: User action required** and **Report-only: Success** across amosw's sign-ins.
  The screenshot (02-verify_03) shows **Report-only: Success** for user Amos W, resource Microsoft Graph
  (the My Sign-ins session right after Authenticator registration = MFA already done).
  Graph `auditLogs/signIns` via az CLI returns `appliedConditionalAccessPolicies` empty (caller lacks
  Policy.Read.All), so the portal is the source for this step.
- Break-glass: <break-glass-admin> confirmed unused (no sign-ins in the last month).
  Password reset and stored offline.

## Enforce + T1 (2026-12-19)
- 01b enforce applied by the operator at 21:45:42Z: policy 1 state report-only -> **enabled** (0 add / 1 change / 0 destroy).
  Read-only check: both SEIR policies `enabled`. seir-terraform-ca has 0 secrets / 0 certs after cleanup.
- **T1 passed** (operator): RDP as amosw prompted for Microsoft Authenticator. whoami = azuread\amosw.
  Sign-in log Conditional Access tab: "SEIR - Require MFA - SEIR_MultiCloud_Users" = **Success**.

## Incident: RDP 0x904 / extended 0x7 (opened 2026-12-19, resolved 2026-12-24)
- Symptom: RDP failed with 0x904 / ext 0x7 **before** any sign-in window, right after the operator
  revoked amosw's sessions. TCP 3389, hosts file and group membership were all fine. Clearing cached
  web accounts and plain RDP did not help.
- Fix: a **full reboot** (VM stopped since 2026-12-19, started 2026-12-24) cleared the stuck session left
  by the session revoke. No config was changed on the VM, in Entra or in Terraform.
- Resume steps 2026-12-24: new external IP 35.253.204.238. hosts file updated (staged copy, operator copied it).
  seir-allow-rdp unchanged at <home-ip>/32. The first IP check showed <vpn-ip> (operator's VPN),
  VPN turned off, so no firewall change. Arc Connected 21:57:25Z. **verify.ps1 18/18 PASS**.
- 01 `terraform plan`: **No changes** (amosw `access = true` restored after the T2 prep).
- RDP as amosw: Authenticator prompt, `whoami` = azuread\amosw (T1 re-confirmed, screenshot 02-verify_04).
- VM stopped again at 22:30:43Z.

## T2 / T3: causality (membership toggled via Terraform)
- `access = false/true` on amosw in 01's `var.users` removes or re-adds **only** the group membership.
  The user, group, licence and role stay, so state never drifts.

## How to verify
`.\02-verify\verify.ps1` (read-only, exit code = number of failed checks).

## Evidence (evidence/raw -> evidence/redacted)
Have = file is in evidence/raw/. A redacted copy goes in evidence/redacted/ under the same name.

| File | Proves | Status |
|---|---|---|
| 02-verify_01_verify-ps1-all-passed.png | verify.ps1 18/18 PASS (policy 1 still report-only) | **have**, raw is now **blurred** (user email, VM public IP, home IP), original replaced. Redacted copy done |
| 02-verify_02_rdp-whoami-azuread-amosw.png.png | RDP web-account session, whoami = azuread\amosw | **have** (double .png in raw). Redacted copy done as `02-verify_02_rdp-whoami-azuread-amosw.png`, no blur needed |
| 02-verify_03_signin-log-report-only.png | Policy 1 Report-only: Success, user Amos W, resource Microsoft Graph | **have** |
| 02-verify_04_rdp-mfa-prompt.png | T1: Authenticator prompt during RDP web sign-in (enforced) | **have** (2026-12-24). Raw is now **blurred** (number-match code + user email), original replaced. Redacted copy done |
| 02-verify_05_signin-log-ca-success-mfa.png | T1: RDP sign-in, Conditional Access tab: policy 1 Success | **missing**: passed, not captured |
| 02-verify_06_out-of-group-rdp-denied.png | T2: RDP denied after membership removed | missing |
| 02-verify_07_back-in-group-rdp-ok.png | T3: re-added -> RDP OK (whoami or verify.ps1 PASS) | missing |

**Use terminal output instead:** T2/T3 terraform plans (1 destroy / 1 add, membership only), verify.ps1
"User is group member" FAIL during T2, resume steps (gcloud start, firewall update), VM stopped at the end.
