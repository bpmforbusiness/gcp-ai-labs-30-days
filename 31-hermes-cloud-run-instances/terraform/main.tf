terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 8.8.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  image        = "docker.io/nousresearch/hermes-agent:${var.hermes_image_tag}"
  bucket_name  = "hermes-state-${var.project_id}"
  use_telegram = var.telegram_bot_token != "" && var.telegram_user_id != ""
}

# ---------------------------------------------------------------------------
# 1. Enable the APIs this lab uses
# ---------------------------------------------------------------------------
resource "google_project_service" "services" {
  for_each = toset([
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "storage.googleapis.com",
    "generativelanguage.googleapis.com",
    "compute.googleapis.com",
  ])

  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

# ---------------------------------------------------------------------------
# 2. Dedicated service account — no default compute SA, least privilege
# ---------------------------------------------------------------------------
resource "google_service_account" "hermes_sa" {
  account_id   = "hermes-sa"
  display_name = "Hermes Agent Service Account"
  depends_on   = [google_project_service.services]
}

# ---------------------------------------------------------------------------
# 3. Secret Manager: dashboard session token (generated, never in git)
# ---------------------------------------------------------------------------
resource "random_password" "dashboard_token" {
  length  = 48
  special = false
}

resource "google_secret_manager_secret" "dashboard_token" {
  secret_id = "hermes-dashboard-token"

  replication {
    auto {}
  }

  depends_on = [google_project_service.services]
}

resource "google_secret_manager_secret_version" "dashboard_token" {
  secret      = google_secret_manager_secret.dashboard_token.id
  secret_data = random_password.dashboard_token.result
}

resource "google_secret_manager_secret_iam_member" "sa_dashboard_token" {
  secret_id = google_secret_manager_secret.dashboard_token.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.hermes_sa.email}"
}

# ---------------------------------------------------------------------------
# 4. Secret Manager: the model provider API key
#    Hermes reads provider keys from the environment (GEMINI_API_KEY,
#    ANTHROPIC_API_KEY, DEEPSEEK_API_KEY, OPENROUTER_API_KEY ... choose with
#    var.model_api_key_env to match var.model_provider).
# ---------------------------------------------------------------------------
resource "google_secret_manager_secret" "model_api_key" {
  secret_id = "hermes-model-api-key"

  replication {
    auto {}
  }

  depends_on = [google_project_service.services]
}

resource "google_secret_manager_secret_version" "model_api_key" {
  secret      = google_secret_manager_secret.model_api_key.id
  secret_data = var.model_api_key
}

resource "google_secret_manager_secret_iam_member" "sa_model_api_key" {
  secret_id = google_secret_manager_secret.model_api_key.id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.hermes_sa.email}"
}

# ---------------------------------------------------------------------------
# 5. (Optional) Secret Manager: Telegram bot token
# ---------------------------------------------------------------------------
resource "google_secret_manager_secret" "telegram_bot_token" {
  count     = local.use_telegram ? 1 : 0
  secret_id = "hermes-telegram-bot-token"

  replication {
    auto {}
  }

  depends_on = [google_project_service.services]
}

resource "google_secret_manager_secret_version" "telegram_bot_token" {
  count       = local.use_telegram ? 1 : 0
  secret      = google_secret_manager_secret.telegram_bot_token[0].id
  secret_data = var.telegram_bot_token
}

resource "google_secret_manager_secret_iam_member" "sa_telegram_bot_token" {
  count     = local.use_telegram ? 1 : 0
  secret_id = google_secret_manager_secret.telegram_bot_token[0].id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.hermes_sa.email}"
}

# ---------------------------------------------------------------------------
# 6. State bucket — mounted into the instance, this IS Hermes' HERMES_HOME
# ---------------------------------------------------------------------------
resource "google_storage_bucket" "hermes_state" {
  name                        = local.bucket_name
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = true

  depends_on = [google_project_service.services]
}

resource "google_storage_bucket_iam_member" "sa_storage" {
  bucket = google_storage_bucket.hermes_state.name
  role   = "roles/storage.objectUser"
  member = "serviceAccount:${google_service_account.hermes_sa.email}"
}

# ---------------------------------------------------------------------------
# 7. Seed config.yaml at the BUCKET ROOT
#    The bucket is mounted at /opt/data, which is the image's HERMES_HOME, so
#    an object named config.yaml lands exactly at /opt/data/config.yaml.
#    Hermes merges this partial config over its built-in defaults, so only the
#    keys you care about need to be present.
# ---------------------------------------------------------------------------
resource "google_storage_bucket_object" "hermes_config" {
  name    = "config.yaml"
  bucket  = google_storage_bucket.hermes_state.name
  content = <<-YAML
    # Managed by Terraform. Hermes merges this over its built-in defaults.
    model:
      default: ${var.model}
      provider: ${var.model_provider}
      base_url: ${var.model_base_url}

    agent:
      max_iterations: 60

    compression:
      enabled: true
  YAML
}

# ---------------------------------------------------------------------------
# 8. The Cloud Run Instance
#    Hermes does not need public ingress: its gateway binds loopback, and the
#    Telegram channel is outbound long-polling. Ingress stays NONE; operations
#    go through `gcloud beta run instances ssh`.
# ---------------------------------------------------------------------------
resource "google_cloud_run_v2_instance" "hermes" {
  name     = "hermes-instance"
  location = var.region
  # Nothing needs to reach this container from the internet: the Hermes
  # gateway binds 127.0.0.1 inside the container, and the Telegram channel is
  # outbound long-polling. INTERNAL_ONLY keeps it off the public internet while
  # leaving the Cloud Run Instances control plane (SSH, logs) working.
  # There is no INGRESS_TRAFFIC_NONE for this resource — valid values are
  # ALL, INTERNAL_ONLY and INTERNAL_LOAD_BALANCER.
  ingress              = "INGRESS_TRAFFIC_INTERNAL_ONLY"
  invoker_iam_disabled = true
  restart_policy       = "ON_FAILURE"
  service_account      = google_service_account.hermes_sa.email

  containers {
    image = local.image

    # The image ENTRYPOINT is /init (s6-overlay) + main-wrapper.sh, which routes
    # a non-executable first arg to the `hermes` CLI. So these args become
    # `hermes gateway run`, and s6 supervises the gateway with crash restart.
    args = ["gateway", "run"]

    ports {
      container_port = 9119
    }

    resources {
      limits = {
        cpu    = "2"
        memory = "4Gi"
      }
    }

    env {
      name  = "HERMES_DASHBOARD"
      value = "1"
    }

    env {
      name = "HERMES_DASHBOARD_SESSION_TOKEN"
      value_source {
        secret_key_ref {
          secret  = google_secret_manager_secret.dashboard_token.secret_id
          version = "latest"
        }
      }
    }

    env {
      name = var.model_api_key_env
      value_source {
        secret_key_ref {
          secret  = google_secret_manager_secret.model_api_key.secret_id
          version = "latest"
        }
      }
    }

    dynamic "env" {
      for_each = local.use_telegram ? [1] : []
      content {
        name = "TELEGRAM_BOT_TOKEN"
        value_source {
          secret_key_ref {
            secret  = google_secret_manager_secret.telegram_bot_token[0].secret_id
            version = "latest"
          }
        }
      }
    }

    dynamic "env" {
      for_each = local.use_telegram ? [1] : []
      content {
        name  = "TELEGRAM_ALLOWED_USERS"
        value = var.telegram_user_id
      }
    }

    volume_mounts {
      name       = "hermes-state"
      mount_path = "/opt/data"
    }
  }

  volumes {
    name = "hermes-state"
    gcs {
      bucket        = google_storage_bucket.hermes_state.name
      read_only     = false
      mount_options = ["uid=10000", "gid=10000", "file-mode=0700", "dir-mode=0700"]
    }
  }

  depends_on = [
    google_project_service.services,
    google_storage_bucket_object.hermes_config,
    google_secret_manager_secret_version.dashboard_token,
    google_secret_manager_secret_version.model_api_key,
    google_secret_manager_secret_iam_member.sa_dashboard_token,
    google_secret_manager_secret_iam_member.sa_model_api_key,
    google_storage_bucket_iam_member.sa_storage,
  ]
}
