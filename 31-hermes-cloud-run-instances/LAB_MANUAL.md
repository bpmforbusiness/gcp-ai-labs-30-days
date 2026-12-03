# Day 31 · LAB MANUAL — Hermes Agent on Cloud Run Instances

A hands-on lab. You will deploy a persistent Hermes Agent to a Cloud Run Instance,
give it durable state on Cloud Storage, wire it to Telegram so you can talk to it
from your phone, and reach its dashboard only through an authenticated SSH session.

**Based on:** Google's *Deploy OpenClaw on Cloud Run Instances* codelab.
**Difference in one sentence:** Hermes binds its gateway to loopback and talks to
Telegram by *outbound* long-polling, so this lab needs **no public ingress at all** —
the opposite security posture from a lab that exposes a web UI.

---

## 1. Introduction

### What you'll do

- Declare the whole stack in Terraform: APIs, a dedicated service account, four
  Secret Manager secrets, a state bucket, and a `google_cloud_run_v2_instance`.
- Run `docker.io/nousresearch/hermes-agent`, pinned to a release tag.
- Mount a Cloud Storage bucket at `/opt/data` — the container's `HERMES_HOME` — so
  sessions, memory, skills and the SQLite databases survive restarts.
- Inject the model API key and dashboard token from Secret Manager as environment
  variables. No secrets in git, none in your shell history.
- Wire the Telegram channel with an allowlist so only your user ID can talk to the bot.
- Operate it over `gcloud beta run instances ssh`.

### What you'll learn

- How a long-running, stateful agent differs from a request/response Cloud Run service.
- Why `HERMES_HOME` on a FUSE-mounted bucket is the whole persistence story.
- How Hermes's loopback-first gateway lets you skip public ingress entirely.
- How to debug a supervised container from its logs and from inside the instance.

### Prerequisites

- A Google Cloud project with billing enabled.
- `gcloud` CLI (Cloud Shell has it), Terraform ≥ 1.5.
- An API key for a model provider. This lab defaults to Gemini; every other provider
  works by changing two variables.
- Optional: a Telegram account, if you want the messaging channel.

---

## 2. Setup

### 2.1 Project and region

```bash
export PROJECT_ID=<YOUR_PROJECT_ID>
export REGION=us-central1

gcloud config set project $PROJECT_ID
gcloud auth application-default login   # Cloud Shell: already done for you
```

### 2.2 Tooling

```bash
gcloud components install beta --quiet
gcloud components update

terraform version      # must be >= 1.5.0
docker --version       # not needed: we pull the published image
```

### 2.3 Open the lab folder

```bash
git clone https://github.com/bpmforbusiness/gcp-ai-labs-30-days
cd gcp-ai-labs-30-days/31-hermes-cloud-run-instances/terraform
```

---

## 3. (Optional) Telegram

Skip this section if you only want the SSH-accessible agent.

1. In Telegram, message **@BotFather** → `/newbot` → pick a name and username.
   Copy the **HTTP API token** (`123456789:ABCdef...`).
2. Message **@userinfobot** → `/start`. Copy your numeric **user ID** (`8035936176`).

Both values go into `terraform.tfvars`. If you set only one of them, the lab
deliberately treats Telegram as disabled — a token with no allowlist would answer
nobody, which is a confusing failure to debug.

---

## 4. Understand the infrastructure

### 4.1 The critical path: `HERMES_HOME`

Hermes keeps everything under one directory:

```
/opt/data/            ← HERMES_HOME inside the container
├── config.yaml       ← settings; merged over built-in defaults
├── .env              ← optional extra secrets
├── sessions.db       ← conversation history
├── state.db          ← accounting, usage
└── skills/           ← SKILL.md packages
```

The image declares `/opt/data` as the writable state directory. We mount the GCS
bucket **at that exact path**, so the bucket root *is* `HERMES_HOME`. That is why
`config.yaml` is uploaded as an object named `config.yaml` — it lands at
`/opt/data/config.yaml` with no copy step and no init container.

### 4.2 Why ingress is `INTERNAL_ONLY`

The Hermes gateway binds `127.0.0.1:9119` by default. Telegram uses long-polling —
the container dials *out*. Nothing needs to reach it, so:

- `ingress = "INGRESS_TRAFFIC_INTERNAL_ONLY"` keeps it off the public internet.
- The dashboard is enabled but only reachable from inside the instance.
- Your access path is `gcloud beta run instances ssh`, which is authenticated by IAM.

`INGRESS_TRAFFIC_NONE` does not exist for this resource — the provider rejects it.
Valid values are `ALL`, `INTERNAL_ONLY` and `INTERNAL_LOAD_BALANCER`.

### 4.3 Secrets

| Secret | Purpose |
|---|---|
| `hermes-dashboard-token` | generated 48-char token the dashboard accepts |
| `hermes-model-api-key` | your provider key, injected as `GEMINI_API_KEY` |
| `hermes-telegram-bot-token` | optional, only created when both Telegram vars are set |

The instance's service account gets `secretmanager.secretAccessor` on each one,
scoped per secret — not project-wide.

### 4.4 Files

```
31-hermes-cloud-run-instances/
├── README.md                     ← concept + takeaways
├── LAB_MANUAL.md                 ← you are here
└── terraform/
    ├── main.tf
    ├── variables.tf
    ├── outputs.tf
    └── terraform.tfvars.example
```

---

## 5. Deploy

### 5.1 Configure

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
project_id = "my-project"
region     = "us-central1"

hermes_image_tag = "v0.23.4"

model             = "gemini-3.8-flash"
model_provider    = "gemini"
model_api_key_env = "GEMINI_API_KEY"
model_api_key     = "..."

# telegram_bot_token = "123456789:ABCdef..."
# telegram_user_id   = "8035936176"
```

> **On the model ID:** `gemini-3.8-flash` is the first entry in Hermes's curated
> Gemini list and the silent default when nothing is configured. If you switch
> provider, change **all three** of `model_provider`, `model_api_key_env`, and
> `model` together — e.g. `deepseek` / `DEEPSEEK_API_KEY` / a DeepSeek model id.

### 5.2 Apply

```bash
terraform init
terraform validate      # should print: Success! The configuration is valid.
terraform plan
terraform apply
```

Expect roughly 2–4 minutes. The Cloud Run Instance is the slow part.

### 5.3 Read the outputs

```bash
export INSTANCE=$(terraform output -raw instance_name)
export BUCKET=$(terraform output -raw storage_bucket)
export DASH_TOKEN=$(terraform output -raw dashboard_session_token)

echo "instance: $INSTANCE"
echo "bucket:   gs://$BUCKET"
echo "token:    $DASH_TOKEN"
```

---

## 6. Verify it is alive

### 6.1 Logs first

```bash
gcloud beta run instances logs read $INSTANCE --region $REGION --limit 50
```

What to look for:

- `Gateway PID <n>` — the gateway process started and wrote its pidfile.
- `Gateway already running (PID <n>)` — s6 restarted it; the previous process
  existed. Harmless after a crash-loop, suspicious if it repeats forever.
- Python tracebacks mentioning `config` — your `config.yaml` is malformed; see 6.4.

### 6.2 SSH in

```bash
gcloud beta run instances ssh $INSTANCE --region=$REGION
```

Then, inside the instance:

```bash
hermes status
```

You want to see the model, provider and a running gateway, in this shape:

```
  Model:        gemini-3.8-flash
  Provider:     Gemini
  Gateway:      ✓ running
  Platforms:    Telegram
```

If the gateway is not running:

```bash
hermes gateway status
hermes gateway run --replace      # foreground, for debugging
```

### 6.3 Prove persistence

This is the step that separates a Cloud Run Instance from a Cloud Run service.

```bash
# inside the instance
echo "written at $(date -u)" > /opt/data/persistence-proof.txt
cat /opt/data/persistence-proof.txt
exit

# from your laptop — the object is in the bucket
gcloud storage cat gs://$BUCKET/persistence-proof.txt
```

If that object exists, state survives instance restarts, image upgrades and
`terraform apply`.

### 6.4 The dashboard

The dashboard is on `127.0.0.1:9119` *inside* the container. Two ways to see it:

```bash
# inside the instance
curl -s -H "Authorization: Bearer $DASH_TOKEN" http://127.0.0.1:9119/ | head
```

`HERMES_DASHBOARD=1` turns it on; `HERMES_DASHBOARD_SESSION_TOKEN` is what makes it
accept a request at all. Since ingress is internal-only, there is no URL to open in
a browser — that is intentional, not a missing step.

### 6.5 Talk to it

If Telegram is configured, message your bot from your own account:

```
hello
```

Anything from a user ID not in `TELEGRAM_ALLOWED_USERS` is ignored. To check the
bot is polling at all, watch the logs while you send the message:

```bash
gcloud beta run instances logs read $INSTANCE --region $REGION --limit 20
```

### 6.6 Ask it to do real work

The point of a persistent instance is work that outlives a request:

```
Watch https://github.com/NousResearch/hermes-agent for new releases.
Every 6 hours, write a digest of what changed to /opt/data/digests/releases.md
and message me a two-line summary when there is a new tag.
```

Because `/opt/data` is the bucket, `digests/releases.md` shows up in
`gs://$BUCKET/digests/releases.md` — you can read it from anywhere, with no SSH.

---

## 7. Extend with skills

Skills live in `HERMES_HOME/skills/<name>/SKILL.md`. Upload one straight to the bucket:

```bash
mkdir -p skill-summarize-logs
cat > skill-summarize-logs/SKILL.md <<'EOF'
---
name: summarize-logs
description: Summarize Cloud Run error logs into actionable bullets.
---

# Log summarizer

When asked to analyse logs:
1. Group similar tracebacks by frequency.
2. Identify the root cause: memory limit, timeout, or permission error.
3. Propose one concrete fix per cause.
EOF

gcloud storage cp --recursive skill-summarize-logs gs://$BUCKET/skills/
```

No restart needed if the gateway rescans skills between turns; otherwise
`hermes gateway restart` from SSH.

---

## 8. Cleanup

```bash
cd terraform
terraform destroy
```

This removes the instance, bucket (with `force_destroy`), secrets and IAM bindings.
It does **not** delete the APIs enabled in step 1 — that is deliberate, since other
things in the project may depend on them.

---

## 9. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Instance `restart_policy` restarts forever | malformed `config.yaml` | check logs for a YAML error; fix the bucket object and re-apply |
| `hermes status` says gateway stopped | gateway exited on a bad provider key | verify the secret is readable: `gcloud secrets versions access latest --secret=hermes-model-api-key` |
| Bot never answers | `TELEGRAM_ALLOWED_USERS` missing or wrong | set `telegram_user_id`; both Telegram vars are required |
| Dashboard returns 401 | token not set in the container | confirm `HERMES_DASHBOARD_SESSION_TOKEN` env exists on the instance |
| `Permission denied` writing to `/opt/data` | mount uid mismatch | mount options must be `uid=10000,gid=10000` — the image's `hermes` user |
| `terraform apply` fails on the instance | image tag does not exist | `docker manifest inspect docker.io/nousresearch/hermes-agent:v0.23.4` |

---

## 10. Cost

Rough order of magnitude at `us-central1` list prices for one month of continuous
running with 2 vCPU / 4 GiB: **on the order of $70–100/month**, dominated by vCPU
time, plus a few cents for the bucket and negligible secret storage.

Two levers if that is too much:

- Drop to `cpu = "1"`, `memory = "2Gi"` — fine for a single Telegram user.
- Scale to zero by hand: `gcloud beta run instances stop` when you are not using it.

---

## What is verified, and what is not

Written and checked from a machine with no GCP credentials, so be precise about
what was actually proven:

**Verified on this machine**

- `terraform validate` passes on `main.tf`, `variables.tf`, `outputs.tf`
  (Terraform v1.17.3, provider `hashicorp/google` ≥ 8.8.0). Two real bugs were
  caught this way: a variable named `provider` (reserved) and
  `INGRESS_TRAFFIC_NONE` (not a valid value).
- The generated `config.yaml` loads through Hermes's own `load_config()` with no
  errors, and merges over defaults as described.
- `gemini-3.8-flash` is present in Hermes v0.23.4's curated Gemini catalog;
  `gemini-3-flash` is not — which is why the default was changed.
- Image name, state path `/opt/data`, port `9119`, the `gateway run` arg routing,
  `HERMES_DASHBOARD`, `HERMES_DASHBOARD_SESSION_TOKEN`, and the provider env var
  names are all read from the installed v0.23.4 source and Dockerfile.

**Not verified — test these on your first run**

- An actual `terraform apply` against a real project. Resource-level details such as
  whether `INTERNAL_ONLY` interferes with `gcloud beta run instances ssh` are
  unconfirmed; if SSH cannot connect, switch `ingress` to `INGRESS_TRAFFIC_ALL`.
  The risk is bounded: the gateway listens on loopback, so ingress alone does not
  expose the dashboard.
- GCS FUSE behaviour for the SQLite files under `/opt/data`. SQLite over FUSE can be
  slow or unreliable under concurrent writes. If you see `database is locked`, move
  `sessions.db` and `state.db` to a local path and keep only config and skills on
  the bucket.
- The exact model ID for your chosen provider — verify with `hermes model` on first
  SSH before trusting the default.
