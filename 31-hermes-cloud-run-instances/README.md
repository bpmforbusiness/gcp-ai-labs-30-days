# Day 31: Run Hermes Agent on Cloud Run Instances with Terraform

**Series:** 30 Labs, 30 Days · Extended · **Topic:** GCP AI · **Product:** Cloud Run Instances, Terraform, Secret Manager, Cloud Storage FUSE
**Based on:** [Deploy OpenClaw on Cloud Run Instances with Terraform](https://codelabs.developers.google.com/codelabs/cloud-run/deploy-openclaw-cloud-run-instances)
**Date:** 2026-12-03 · **Status:** 🚧 Draft (Terraform validates; `terraform apply` not yet run)

> 📘 **FOLLOW ALONG: [`LAB_MANUAL.md`](LAB_MANUAL.md)** — the complete step-by-step manual. Every command is copy-paste ready.

## 🧠 The AI Concept: AN AGENT THAT OUTLIVES THE REQUEST

Every lab so far deployed something that answers a request and then forgets. Cloud Run services are built for exactly that — scale to zero, no memory, no state.

An **agent** is the opposite. It has a conversation history, a growing memory, skills it loaded yesterday, cron jobs it scheduled for tonight. Kill the process and you don't lose a cache — you lose the agent.

**Cloud Run Instances** is the GCP answer: a long-running, VM-backed instance with native SSH, backed by whatever storage you mount. This lab pairs it with **Cloud Storage FUSE** so the agent's entire home directory is a bucket. Restart the instance, upgrade the image, run `terraform apply` — the agent wakes up with its memory intact.

The interesting twist: **the agent needs no public ingress at all.** Hermes binds its gateway to `127.0.0.1` and talks to Telegram by *outbound* long-polling. Most "deploy an agent" tutorials expose a web UI on `0.0.0.0:8080`; this one closes the door and still works.

## 🛠️ What you build

- **Terraform-only infrastructure** — APIs, dedicated service account, three Secret Manager secrets, state bucket, `google_cloud_run_v2_instance`
- **`docker.io/nousresearch/hermes-agent`** pinned to `v0.23.4`, not `:main`
- **`HERMES_HOME` on a GCS bucket** — mounted at `/opt/data`, so the bucket root *is* the agent's home
- **Loopback-only gateway** — `INGRESS_TRAFFIC_INTERNAL_ONLY`, access via `gcloud beta run instances ssh`
- **Telegram with an allowlist** — the container dials out; your user ID is the only one it answers
- **A persistence proof** — write a file inside the instance, read it back with `gcloud storage cat` from your laptop

## 🧩 Series arc

- **Day 2:** deployed an MCP server on Cloud Run (stateless, request/response)
- **Day 11:** secured an MCP server on GCP (Workload Identity, no keys)
- **Day 31 (today):** *the stateful counterpart* — the same serverless surface, but the agent now has a memory that survives it

## 🔑 Key takeaways

- **`HERMES_HOME` is the whole persistence story.** Mount the bucket at the exact path the image calls writable and everything — sessions, memory, skills, SQLite — persists for free. No init container, no copy step.
- **Not every agent needs a public URL.** Outbound long-polling + loopback binding means the attack surface is IAM, not a web form.
- **Pin the image tag.** `:main` in a Terraform file is a time bomb; the lab you validated in December will not be the lab in March.
- **`terraform validate` earns its keep.** It caught two bugs in my own HCL before a single API call — a reserved variable name and an ingress enum that doesn't exist.
- **Manufactured model IDs are a trap.** I invented `gemini-3-flash` from memory; Hermes's real curated default is `gemini-3.8-flash`. Check the catalog, don't recall it.

## ⚠️ Gotchas / Failures (all found before deploying)

| What broke | Why | Fix |
|---|---|---|
| `variable "provider"` | Reserved name in Terraform — special meaning in module blocks | Renamed to `model_provider` |
| `INGRESS_TRAFFIC_NONE` | Doesn't exist for `google_cloud_run_v2_instance` | Valid: `ALL`, `INTERNAL_ONLY`, `INTERNAL_LOAD_BALANCER` |
| `gemini-3-flash` | Not in Hermes v0.23.4's curated Gemini list | Use `gemini-3.8-flash`, the catalog's silent default |
| Output using a sensitive var | `local.use_telegram` derives from a `sensitive` variable, so the boolean inherits it | Wrap in `nonsensitive()` |
| SQLite over GCS FUSE *(unverified)* | FUSE has weak locking semantics | If you see `database is locked`, move the `.db` files local and keep config + skills on the bucket |

## 💰 Cost & Free Tier

2 vCPU / 4 GiB running continuously in `us-central1` is **on the order of $70–100/month** at list price — vCPU time dominates, the bucket and secrets are cents. Not measured: this lab was written without running `terraform apply`.

Levers: drop to 1 vCPU / 2 GiB for a single Telegram user, or `gcloud beta run instances stop` between sessions.

## 🚀 Beyond the Lab

- **CI/CD the image pin** — Renovate or Dependabot bumping `hermes_image_tag`, so upgrades are a PR and a `terraform apply`
- **Secret rotation** — the dashboard token is `random_password`; rotate by `terraform taint` on the version resource
- **Watch the bucket, not the logs** — because state is an object store, you can audit agent output with `gcloud storage ls -l gs://$BUCKET/` instead of log scraping
- **Multi-profile** — Hermes serves several profiles from one gateway; a second profile is a second config dir in the same bucket

## 🎬 Video

Publication link to be added when the tutorial is recorded and uploaded.

---

*Built by [Abdul Qaadir](https://linktr.ee/bpmforbusiness) — 30 Labs, 30 Days on Google Cloud.*
