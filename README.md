# ☁️ GCP AI Labs — 30 Labs in 30 Days

> I'm building **30 AI labs on Google Cloud in 30 days** — real walkthroughs, real failures, no gatekeeping.
> Each day: perform a Google Codelab, explain the AI concept, deploy on GCP, and publish the video.

**Series:** [▶️ Watch on YouTube](https://youtube.com/@TechWorldWithAbdul) · **Playlist:** [30 Labs, 30 Days](https://youtube.com/@TechWorldWithAbdul)

---

## 🗺️ GCP Product Map

| Product | Labs | What you'll learn |
|---|---|---|
| **Gemini CLI** | 04, 20 | AI-assisted coding, vibe-coding apps |
| **Agent Development Kit (ADK)** | 01, 06, 07, 08, 12, 18 | Build AI agents: RAG, multi-agent, A2A, orchestration |
| **Cloud Run** | 01, 02, 15, 31 | Serverless deploys: source-based, jobs, GPU, long-running instances |
| **Vertex AI** | 03, 12, 13 | Agents, RAG evaluation, fine-tuning |
| **BigQuery** | 05, 17 | MCP servers, graph analytics, agent analytics |
| **MCP (Model Context Protocol)** | 02, 05, 11 | Build & secure MCP servers on GCP |
| **AlloyDB AI** | 09, 16 | Vector embeddings, RAG at scale |
| **A2A Protocol** | 08 | Agent-to-agent communication |
| **Model fine-tuning** | 13, 14, 15 | Gemini + open-source LLMs + Cloud Run Jobs |
| **Firestore / memory** | 10 | Agent memory, vector search |

---

## 📈 Progress

| Day | Lab | GCP Product | Status | Video |
|---|---|---|---|---|
| 1 | RAG AI Barista Agent (Streamlit + ADK + Cloud Run) | ADK, Cloud Run, Gemini | ✅ | [▶️](https://youtu.be/80Y3rVjngwY) |
| 2 | Deploy a secure MCP server on Cloud Run | MCP, Cloud Run | ✅ | [▶️](https://youtu.be/yJdxsJhgMlE) |
| 3 | Build a Portfolio with Google AI Studio (vibe coding + one-click deploy) | AI Studio, Cloud Run | ✅ | [▶️](https://youtu.be/urCrj0jkgZQ) |
| 4 | Quick guide to Gemini CLI | Gemini CLI | ✅ | [▶️](https://youtu.be/aeAcWM2yOhE) |
| 5 | Build a Google Trends Analyst Agent | BigQuery MCP, ADK, Cloud Run | ✅ | [▶️](https://youtu.be/LY5Vd13seAM) |
| 6 | Building AI Agents with ADK: The Foundation | ADK | ✅ | [▶️](https://youtu.be/IgDD7pkJ-c0) |
| 7 | Build Multi-Agent Systems with ADK | ADK | ✅ | [▶️](https://youtu.be/E2cXqdRM9mM) |
| 8 | Getting Started with A2A Protocol | A2A, ADK | ✅ | [▶️](https://youtu.be/qSKm3NnFX8Q) |
| 9 | Vector Embeddings with AlloyDB AI | AlloyDB AI | ✅ | [▶️](https://youtu.be/E90byJEyVLs) |
| 10 | Visualize AI Assistant Memory (pgvector) | Cloud SQL, Gemini | ✅ | [▶️](https://youtu.be/rUUOgjoWoq0) |
| 11 | Build, Secure, and Deploy an MCP Server on GCP | FastMCP, Cloud Run, GKE, Workload Identity | ✅ | [▶️](https://youtu.be/myKbWJ5EefE) |
| 12 | Evaluate RAG Systems with Vertex AI | Vertex AI | 🚧 | |
| 13 | Fine-tune Gemini on Gemini Enterprise | Vertex AI | ⬜ | |
| 14 | Fine-tune Open Source LLMs on GKE | GKE | ⬜ | |
| 15 | Fine-tune an LLM using Cloud Run Jobs | Cloud Run Jobs | ⬜ | |
| 16 | 1M Vectors: Embeddings at Scale (AlloyDB) | AlloyDB AI | ⬜ | |
| 17 | Fraud Detection with BigQuery Graph | BigQuery Graph | ⬜ | |
| 18 | ADK 2 Orchestration: Graph Workflows | ADK 2 | ⬜ | |
| 19 | Build Long-Running Agents on GCP | ADK, Cloud Run | ⬜ | |
| 20 | Launch Apps with AI (AI Studio → Cloud Run) | AI Studio, Cloud Run | ⬜ | |
| 21-30 | *(more coming — extended series)* | | ⬜ |
| 31 | Run Hermes Agent on Cloud Run Instances (Terraform, GCS FUSE state) | Cloud Run Instances | 🚧 | | |

---

## 📂 Structure

```
gcp-ai-labs-30-days/
├── 01-rag-barista-agent/    ← one folder per lab (31-* = extended series)
│   ├── README.md            ← concept + walkthrough
│   ├── code/                ← code from the lab
│   └── screenshots/         ← proof of the working build
├── _template.md             ← copy for each new lab
└── README.md                ← you are here
```

## 🧠 How to use this repo

- **Each folder** = one lab day. README explains the AI concept + the exact GCP steps + what broke.
- **`code/`** = the working code from that lab (run it yourself).
- **`screenshots/`** = proof of deployment (URLs, dashboards, agent responses).

## 👤 About

**Abdul Qaadir** — 13+ years in enterprise architecture & automation (Pega, Camunda, Java). Now: building AI agents on Google Cloud, one lab a day.

🔗 [Linktree](https://linktr.ee/bpmforbusiness) · [LinkedIn](https://www.linkedin.com/in/talk2aq) · [YouTube](https://youtube.com/@TechWorldWithAbdul) · [BPM for Business](https://bpmforbusiness.com)


