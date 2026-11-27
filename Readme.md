# MOOD Stack

## Self-Hosted Multica + OpenCode Runtime

Welcome to the MOOD Stack (**Multica** + **OpenCode** + **OpenRouter** + **Docker**), our self-hosted AI engineering workspace. This repository packages **Multica** (our AI project management and task orchestration platform) together with **OpenCode** (our autonomous coding agent CLI) inside a reproducible Docker Compose stack.

Instead of running coding agents locally on individual laptops with fragmented API keys and environments, this setup provides a shared, self-hosted control plane where you can assign issues to AI agents, track execution in real time, and let them read, edit, and commit code directly against a mounted repository workspace using OpenRouter models.

---

## Architecture Overview

| Service | Purpose |
| :--- | :--- |
| **`postgres`** | PostgreSQL 17 with `pgvector` storing workspaces, issues, agent states, and run history. |
| **`multica-backend`** | The Multica API server and task orchestration engine (`http://localhost:7480`). |
| **`multica-web`** | The Multica web dashboard for managing boards, issues, and agent assignments (`http://localhost:7430`). |
| **`agent-runtime`** | Custom runtime container bundling the `multica` daemon and `opencode` CLI, wired to OpenRouter and your mounted codebase at `/workspace`. |

---

## Prerequisites

* **Docker** and **Docker Compose** (v2+)
* **GNU Make**
* An **OpenRouter API Key** ([openrouter.ai](https://openrouter.ai/))

---

## Quick Start

Run the interactive installer to configure `.env`, build the stack, pair the **Multica** daemon, and configure **OpenCode**:

```bash
make install
```

Once the installer finishes, the following Docker Compose services will be running in the background:

| Service | Host Port / Access | Role |
| :--- | :--- | :--- |
| **`multica-web`** | **`http://localhost:7430`** | Web dashboard for boards, issues, team setup, and live agent execution logs. |
| **`multica-backend`** | **`http://localhost:7480`** | Core Multica REST API and task orchestration engine (also exposes `/health`). |
| **`postgres`** | **`localhost:5432`** *(internal network)* | PostgreSQL 17 with `pgvector` storing workspaces, issues, agent states, and run history. |
| **`agent-runtime`** | *No exposed ports (background daemon)* | Runs the `multica` daemon and `opencode` CLI, wired to OpenRouter and your mounted host repo at `/workspace`. |

> **Linux / WSL2 Permission Note:** The `agent-runtime` container runs as non-root user `agent` (UID `1000`). Ensure your `HOST_REPO_PATH` directory is owned by or writable by UID `1000` so OpenCode can modify files and create Git commits.

---

Or you can follow the step by step installation process.

## Manual Setup (Step-by-Step)

If you prefer to configure and start the stack manually instead of using `make install`:

### 1. Configure Environment Variables

Copy the example environment file and fill in your values:

```bash
cp .env.example .env
```

### 2. Configure Environment Variables

Open .env and update the required variables:

```env
# Generate with: openssl rand -hex 32
JWT_SECRET=replace_with_64_char_hex_string

# Database password
POSTGRES_PASSWORD=multica_secret_pass

# OpenRouter API key used by OpenCode
OPENROUTER_API_KEY=sk-or-v1-your-openrouter-key-here
OPENROUTER_MODEL=openrouter/openrouter/free

# Path on your host machine to the repository the agent will work on
HOST_REPO_PATH=./workspace
```

> **Linux / WSL2 Permission Note:** The `agent-runtime` container runs as non-root user `agent` (UID `1000`). Ensure your `HOST_REPO_PATH` directory is owned by or writable by UID `1000` so OpenCode can modify files and create Git commits.

---

### 3. Build and Start the Stack

```bash
make build
```

This builds the `agent-runtime` image (installing `opencode-ai` and the `multica` CLI) and starts all services in detached mode.

---

### 4. Log In to the Multica Web UI

1. Open **[http://localhost:7430](http://localhost:7430)** in your browser and enter your email address to create an account.
2. Because this local setup does not require an external SMTP server, retrieve your 6-digit verification code from the backend container logs:
   ```bash
   make multica-token
   ```
3. Enter the code in the browser and create your team workspace.

---

### 5. Authenticate the Agent Runtime

Connect the `agent-runtime` container to your Multica workspace so the daemon can poll for assigned tasks:

1. In the Multica UI, navigate to **Settings → API Token** and generate a new Personal Access Token.
2. Update `<YOUR_TOKEN>` in the `Makefile` (or run the command directly with your token) and authenticate:
   ```bash
   make multica-login
   ```
3. Verify that the Multica daemon is running and has detected `opencode`:
   ```bash
   make verify-opencode
   ```

---

### 6. Set the Default OpenRouter Model

Configure OpenCode inside the runtime container to use your preferred OpenRouter model (defaults to `openrouter/openrouter/free`):

```bash
make default-model
```

To use a different model, edit `~/.config/opencode/opencode.json` inside the container (persisted in the `opencode_config` Docker volume) using any valid OpenRouter model ID prefixed with `openrouter/`.

---

### 7. Install **ub-mode** *(Optional)*

Install Uncle Bob's `ub-mode` skill:

```bash
make install-ub-mode
```

---

## Creating Your First AI Agent

1. In the Multica UI, go to **Team → New Agent**.
2. Select the runtime registered by `agent-runtime` and choose **`opencode`** as the agent provider.
3. Configure your project's working directory path to `/workspace`.
4. Create an issue on the board, assign it to your agent, and monitor its execution logs and code changes in real time.

---

## Makefile Reference

| Command | Description |
| :--- | :--- |
| `make install` | Interactive end-to-end setup: configures `.env`, builds containers, assists with login/token pairing, and sets the OpenCode model. |
| `make build` | Builds the runtime container and starts all Docker Compose services in detached mode. |
| `make multica-token` | Prints the 6-digit email verification code from `multica-backend` logs. |
| `make multica-login` | Authenticates the `agent-runtime` daemon with your Personal Access Token and restarts it. |
| `make multica-interactive-login` | Authenticates the `agent-runtime` daemon with your Personal Access Token from terminal and restarts it. |
| `make verify-opencode` | Checks the Multica daemon status and confirms `opencode` is detected in `PATH`. |
| `make default-model` | Writes the default OpenRouter model configuration to `~/.config/opencode/opencode.json`. |
| `make set-model` | Prompts for an OpenRouter model ID, updates `.env`, and applies it to OpenCode. |
| `make set-openrouter-key` | Prompts for a new OpenRouter API key, updates `.env`, and recreates `agent-runtime`. |
| `make install-ub-mode` | Installs Uncle Bob's `ub-mode` skill into `agent-runtime` and enables automatic loading via `AGENTS.md`. |

---

## FAQ: Why This Stack?

### Why build MOOD Stack around open technologies?
We love open source and wanted an AI engineering workflow we genuinely own—transparent, self-hostable, inspectable, and free from proprietary black boxes or single-vendor lock-in. Every layer of this stack favors open-source tools and open standards so startups and developers can audit how agents execute, customize their workflows, and run everything on their own infrastructure.

### Why did we choose **Multica** for task orchestration?
Multica is open-source and self-hostable, giving us a shared issue board, task lifecycle tracking, execution logs, and skill management without handing our codebase or workflows over to a closed cloud platform. Running coding agents in ad-hoc terminal tabs doesn't scale across a team; Multica gives us structured orchestration while keeping full control of our data.

### Why did we pair Multica with **OpenCode** instead of a proprietary coding CLI?
We wanted an open-source coding harness rather than a closed CLI tied to a single model vendor. **OpenCode** is open-source, runs cleanly in headless/CLI mode inside containers, and connects natively to OpenAI-compatible APIs and OpenRouter—allowing us to inspect, customize, and swap models freely.

### Why use **OpenRouter** alongside open-source tools?
OpenRouter gives OpenCode a single, open-compatible API endpoint across dozens of open-weight and frontier models—including free-tier routing (`openrouter/openrouter/free`) for zero-cost iteration and stronger models when a task requires deeper reasoning. Instead of locking the stack into one provider's SDK or per-seat subscription, developers can switch models with a single `.env` change.

### Why put everything behind **Docker** and `docker-compose`?
Reproducibility and portability matter just as much as openness. Defining PostgreSQL (`pgvector`), the Multica backend/web services, and the `agent-runtime` container in Docker Compose ensures any developer can clone the repo, mount their workspace into `/workspace`, and run the exact same environment locally or on any self-hosted server.

### Why bundle `multica` and `opencode` together inside `agent-runtime`?
The Multica daemon executes tasks by spawning the agent CLI process locally against the workspace. Keeping `multica` and `opencode` in the same container—with `/workspace` mounted in—eliminates cross-container process and filesystem friction while keeping our code and runtime environment cleanly isolated.

### Why include PostgreSQL with `pgvector`?
PostgreSQL with `pgvector` is battle-tested open-source infrastructure. Multica relies on it as its core data store for workspaces, issues, agent runs, and semantic search over issues and reusable skills—keeping the entire data layer open, fast, and self-contained.


### Why include Uncle Bob's **`ub-mode`** skill?
Autonomous coding agents often rush to patch symptoms, skip tests, or over-engineer changes. Adding `ub-mode` gives OpenCode an explicit, MIT-licensed engineering discipline—strict red-green-refactor TDD cycles, minimal root-cause fixes, and clean refactoring—before marking a Multica issue complete.

---

## Licensing & Usage Disclaimer

MOOD Stack is a Docker Compose orchestration template that brings together open-source, source-available, and external API services. While this repository's configuration files (`docker-compose.yml`, `Dockerfile`, `Makefile`, and documentation) are provided as an open template, **each underlying component is governed by its own license and terms of use**:

| Component | License / Terms | Key Permissions & Limitations |
| :--- | :--- | :--- |
| **Multica** (`multica-backend`, `multica-web`) | **Multica License** *(Source-Available: Apache 2.0 + Additional Conditions)* | **Allowed:** Free to self-host and run for internal personal, startup, or company use (unlimited internal seats/agents).<br>**Restricted:** You may **not** offer Multica as a hosted/managed SaaS to external third parties, embed it into a third-party commercial product without a commercial license, or remove/alter Multica UI branding and copyright notices. Enterprise directories (`ee/`) are excluded. |
| **Multica CLI** (`multica`) | **MIT License** *(Open Source)* | Permissive open-source license; subject to Multica License attribution rules when connecting to or building headless integrations on top of the Multica server. |
| **OpenCode** (`opencode-ai`) | **MIT License** *(Open Source)* | Free to use, modify, and self-host for personal or commercial workflows. |
| **PostgreSQL & `pgvector`** | **PostgreSQL License** *(Open Source)* | Permissive open-source license with no commercial hosting restrictions. |
| **OpenRouter** | **External Cloud API** *(Proprietary Service)* | Usage is governed by OpenRouter's Terms of Service and the individual model licenses/policies of whichever upstream model routes your request (including `openrouter/openrouter/free`). |
| **`ub-mode`** (`unclebob/ub-mode`) | **MIT License** *(Open Source)* | Free to use, modify, and distribute for personal or commercial workflows. |

> **Disclaimer:** This summary is provided for developer convenience and does not constitute legal advice. Always review the upstream `LICENSE` files in each component's repository—especially the [Multica License](https://github.com/multica-ai/multica/blob/main/LICENSE)—before deploying MOOD Stack in production or offering services to third parties.
