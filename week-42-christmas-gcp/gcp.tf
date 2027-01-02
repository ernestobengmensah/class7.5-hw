############################################
# The present: a private bucket with one card
############################################

resource "random_id" "suffix" {
  byte_length = 3
}

resource "google_storage_bucket" "nice_list" {
  name                        = "santas-nice-list-${random_id.suffix.hex}"
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true # homework bucket: let destroy remove the card too
}

resource "google_storage_bucket_object" "card" {
  name         = "christmas-card.txt"
  bucket       = google_storage_bucket.nice_list.name
  content      = "You're on the Nice List!"
  content_type = "text/plain"
}

############################################
# The door: Entra sign-in to Google Cloud
############################################

resource "google_iam_workforce_pool" "north_pole" {
  workforce_pool_id = var.pool_id
  parent            = "organizations/${var.organization_id}"
  location          = "global"
  display_name      = "North Pole Workforce"
  description       = "Week 42 homework: Entra users on the Nice List"
  session_duration  = "3600s"
}

resource "google_iam_workforce_pool_provider" "entra" {
  workforce_pool_id = google_iam_workforce_pool.north_pole.workforce_pool_id
  location          = google_iam_workforce_pool.north_pole.location
  provider_id       = var.provider_id
  display_name      = "Entra Sleigh"

  attribute_mapping = {
    "google.subject"      = "assertion.oid"
    "google.groups"       = "assertion.groups"
    "google.display_name" = "assertion.preferred_username"
  }

  # Second check after Entra's own app assignment.
  attribute_condition = "'${azuread_group.nice_list.object_id}' in assertion.groups"

  oidc {
    issuer_uri = "https://login.microsoftonline.com/${var.tenant_id}/v2.0"
    client_id  = azuread_application.sleigh.client_id

    # ID token flow: no client secret anywhere.
    web_sso_config {
      response_type             = "ID_TOKEN"
      assertion_claims_behavior = "ONLY_ID_TOKEN_CLAIMS"
    }
  }
}

############################################
# Access: Nice List group, this bucket only
############################################

locals {
  nice_list_principal = "principalSet://iam.googleapis.com/${google_iam_workforce_pool.north_pole.name}/group/${azuread_group.nice_list.object_id}"
}

resource "google_storage_bucket_iam_member" "read_objects" {
  bucket = google_storage_bucket.nice_list.name
  role   = "roles/storage.objectViewer"
  member = local.nice_list_principal
}

# Adds storage.buckets.get, which the console uses for the bucket details page.
resource "google_storage_bucket_iam_member" "read_bucket" {
  bucket = google_storage_bucket.nice_list.name
  role   = "roles/storage.legacyBucketReader"
  member = local.nice_list_principal
}
