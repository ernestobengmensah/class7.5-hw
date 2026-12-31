# STS API (sts.googleapis.com) is deliberately NOT managed here: it's shared with -cli, so destroy must never disable it.

data "google_project" "this" {
  project_id = var.gcp_project_id
}

# Workload identity pools are soft-deleted for 30 days, so their IDs can't be reused straight away.
# The suffix lives in this state: destroy removes it, and re-apply gets a new pool ID automatically.
resource "random_id" "pool" {
  byte_length = 2
}

# No google_service_account_key anywhere: keyless (the org policy blocks keys too).
resource "google_service_account" "agent" {
  account_id   = "ai-agent-reader-${var.suffix}"
  display_name = "SEIR AI agent reader (-${var.suffix})"
  description  = "BAM3 -${var.suffix}: read-only AI agent, keyless via GitHub WIF. roles/compute.viewer only."
}

# Add-one-member form (_iam_member): never _iam_binding/_iam_policy, which would replace existing members.
resource "google_project_iam_member" "compute_viewer" {
  project = var.gcp_project_id
  role    = "roles/compute.viewer"
  member  = "serviceAccount:${google_service_account.agent.email}"
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "seir-github-${var.suffix}-${random_id.pool.hex}"
  display_name              = "SEIR GitHub Actions (-${var.suffix})"
  description               = "BAM3 -${var.suffix}: GitHub Actions OIDC for ${var.github_repo}"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc-${var.suffix}"
  display_name                       = "GitHub OIDC (-${var.suffix})"

  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository_id"       = "assertion.repository_id"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
    "attribute.environment"         = "assertion.environment"
  }

  # Pinned to IDs, not names, plus the -tf environment.
  attribute_condition = "assertion.repository_id == '${var.github_repo_id}' && assertion.repository_owner_id == '${var.github_owner_id}' && assertion.environment == '${var.github_environment}'"

  oidc {
    issuer_uri = local.gh_issuer
  }
}

# Only this repo ID (inside this pool) may impersonate the SA. Add-one-member form again.
resource "google_service_account_iam_member" "wif_user" {
  service_account_id = google_service_account.agent.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.repository_id/${var.github_repo_id}"
}
