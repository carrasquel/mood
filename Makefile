-include .env
OPENROUTER_MODEL ?= openrouter/openrouter/free

.PHONY: install build multica-token multica-login multica-interactive-login \
        verify-opencode default-model set-model set-openrouter-key \
        install-ub-mode sync-agents create-jarvis install-graphify \
				graphify-workspace logs down

install:
	@stty echo 2>/dev/null || true
	@echo "=== MOOD Stack Interactive Setup ==="
	@if [ ! -f .env ]; then \
		if [ -f .env.example ]; then cp .env.example .env; else touch .env; fi; \
		echo "Created .env file."; \
	fi
	@if ! grep -q '^JWT_SECRET=.\+' .env || grep -q '^JWT_SECRET=replace_with' .env; then \
		SECRET=$$(openssl rand -hex 32 2>/dev/null || head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n'); \
		if grep -q '^JWT_SECRET=' .env; then \
			sed -i.bak "s|^JWT_SECRET=.*|JWT_SECRET=$$SECRET|" .env && rm -f .env.bak; \
		else \
			echo "JWT_SECRET=$$SECRET" >> .env; \
		fi; \
		echo "Generated secure JWT_SECRET."; \
	fi
	@if ! grep -q '^POSTGRES_PASSWORD=.\+' .env; then \
		PG_PASS=$$(openssl rand -hex 16 2>/dev/null || head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n'); \
		if grep -q '^POSTGRES_PASSWORD=' .env; then \
			sed -i.bak "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$$PG_PASS|" .env && rm -f .env.bak; \
		else \
			echo "POSTGRES_PASSWORD=$$PG_PASS" >> .env; \
		fi; \
		echo "Generated POSTGRES_PASSWORD."; \
	fi
	@printf "1/3 Paste OpenRouter API key: "; \
	read -r API_KEY </dev/tty; \
	if [ -z "$$API_KEY" ]; then echo "API key cannot be empty."; exit 1; fi; \
	if grep -q '^OPENROUTER_API_KEY=' .env; then \
		sed -i.bak "s|^OPENROUTER_API_KEY=.*|OPENROUTER_API_KEY=$$API_KEY|" .env && rm -f .env.bak; \
	else \
		echo "OPENROUTER_API_KEY=$$API_KEY" >> .env; \
	fi
	@printf "2/3 Enter OpenRouter model [openrouter/openrouter/free]: "; \
	read -r MODEL </dev/tty; \
	MODEL=$${MODEL:-openrouter/openrouter/free}; \
	if grep -q '^OPENROUTER_MODEL=' .env; then \
		sed -i.bak "s|^OPENROUTER_MODEL=.*|OPENROUTER_MODEL=$$MODEL|" .env && rm -f .env.bak; \
	else \
		echo "OPENROUTER_MODEL=$$MODEL" >> .env; \
	fi
	@printf "3/3 Enter host repository path to mount [./workspace]: "; \
	read -r REPO_PATH </dev/tty; \
	REPO_PATH=$${REPO_PATH:-./workspace}; \
	mkdir -p "$$REPO_PATH"; \
	if grep -q '^HOST_REPO_PATH=' .env; then \
		sed -i.bak "s|^HOST_REPO_PATH=.*|HOST_REPO_PATH=$$REPO_PATH|" .env && rm -f .env.bak; \
	else \
		echo "HOST_REPO_PATH=$$REPO_PATH" >> .env; \
	fi
	@printf "\n--- Building and starting Docker services ---\n"
	@$(MAKE) build
	@printf "\n--- Multica Account & Token Setup ---\n"
	@URL="http://localhost:$${MULTICA_WEB_PORT:-7430}/login"; \
	echo "1. Open $$URL in your browser and enter your email."; \
	if command -v wslview >/dev/null 2>&1; then \
		wslview "$$URL" >/dev/null 2>&1 || true; \
	elif command -v xdg-open >/dev/null 2>&1; then \
		xdg-open "$$URL" >/dev/null 2>&1 || true; \
	elif command -v open >/dev/null 2>&1; then \
		open "$$URL" >/dev/null 2>&1 || true; \
	elif command -v cmd.exe >/dev/null 2>&1; then \
		cmd.exe /c start "" "$$URL" >/dev/null 2>&1 || true; \
	fi
	@printf "2. Press Enter here once you have requested the login code..."; \
	read -r _ </dev/tty
	@$(MAKE) multica-token
	@echo "3. Enter that code in the browser, create your workspace, and generate a Personal Access Token (Settings -> API Token)."
	@$(MAKE) multica-interactive-login
	@printf "\n--- Configuring OpenCode Model & ub-mode Skill ---\n"
	@$(MAKE) default-model
	@$(MAKE) install-ub-mode
	@$(MAKE) create-jarvis
	@$(MAKE) verify-opencode
	@printf "\n=== MOOD Stack installation complete! ===\n"

build:
	docker compose up -d --build

multica-token:
	@docker compose logs multica-backend | GREP_COLORS='mt=01;32' grep --color=always -E "Verification code.*|[0-9]{6}$$"

multica-login:
	docker compose exec agent-runtime multica login --server-url http://multica-backend:8080 --token <YOUR_TOKEN>
	docker compose restart agent-runtime

multica-interactive-login:
	@printf "Paste Multica token: "; \
	read -r TOKEN </dev/tty; \
	if [ -z "$$TOKEN" ]; then echo "Token cannot be empty."; exit 1; fi; \
	docker compose exec -T agent-runtime multica login --server-url http://multica-backend:8080 --token "$$TOKEN" && \
	docker compose restart agent-runtime

verify-opencode:
	docker compose exec agent-runtime multica daemon status

default-model:
	docker compose exec -T -e OPENROUTER_MODEL="$(OPENROUTER_MODEL)" agent-runtime sh -c \
		'mkdir -p ~/.config/opencode && printf "{\n  \"\$$schema\": \"https://opencode.ai/config.json\",\n  \"model\": \"%s\"\n}\n" "$$OPENROUTER_MODEL" > ~/.config/opencode/opencode.json'

set-model:
	@printf "Enter OpenRouter model (e.g. openrouter/openrouter/free or openrouter/anthropic/claude-sonnet-4): "; \
	read -r MODEL </dev/tty; \
	if [ -z "$$MODEL" ]; then echo "Model cannot be empty."; exit 1; fi; \
	if [ -f .env ]; then \
		if grep -q '^OPENROUTER_MODEL=' .env; then \
			sed -i.bak "s|^OPENROUTER_MODEL=.*|OPENROUTER_MODEL=$$MODEL|" .env && rm -f .env.bak; \
		else \
			echo "OPENROUTER_MODEL=$$MODEL" >> .env; \
		fi; \
	fi; \
	docker compose exec -T -e OPENROUTER_MODEL="$$MODEL" agent-runtime sh -c \
		'mkdir -p ~/.config/opencode && printf "{\n  \"\$$schema\": \"https://opencode.ai/config.json\",\n  \"model\": \"%s\"\n}\n" "$$OPENROUTER_MODEL" > ~/.config/opencode/opencode.json' && \
	echo "Updated OpenCode model to $$MODEL"

set-openrouter-key:
	@printf "Paste OpenRouter API key: "; \
	read -r API_KEY </dev/tty; \
	if [ -z "$$API_KEY" ]; then echo "API key cannot be empty."; exit 1; fi; \
	if [ -f .env ]; then \
		if grep -q '^OPENROUTER_API_KEY=' .env; then \
			sed -i.bak "s|^OPENROUTER_API_KEY=.*|OPENROUTER_API_KEY=$$API_KEY|" .env && rm -f .env.bak; \
		else \
			echo "OPENROUTER_API_KEY=$$API_KEY" >> .env; \
		fi; \
	else \
		echo "OPENROUTER_API_KEY=$$API_KEY" > .env; \
	fi; \
	docker compose up -d --no-deps --force-recreate agent-runtime && \
	echo "Updated OPENROUTER_API_KEY and recreated agent-runtime."

install-ub-mode:
	@docker compose exec -T agent-runtime sh -c '\
		mkdir -p ~/.config/opencode/skills/ub-mode && \
		curl -fsSL https://raw.githubusercontent.com/unclebob/ub-mode/master/SKILL.md \
			-o ~/.config/opencode/skills/ub-mode/SKILL.md'
	@$(MAKE) sync-agents
	@echo "Installed ub-mode skill in agent-runtime."

sync-agents:
	@if [ ! -f AGENTS.md ]; then echo "AGENTS.md not found in project root."; exit 1; fi
	@docker compose exec -T agent-runtime sh -c 'mkdir -p ~/.config/opencode && cat > ~/.config/opencode/AGENTS.md' < AGENTS.md
	@echo "Synced AGENTS.md to ~/.config/opencode/AGENTS.md in agent-runtime."

create-jarvis:
	@docker compose exec -T agent-runtime sh -c '\
		RUNTIME_ID=$$(multica runtime list 2>/dev/null | awk "/opencode/ {print \$$1; exit}"); \
		if [ -z "$$RUNTIME_ID" ]; then \
			echo "No OpenCode runtime detected yet. Check multica daemon status."; \
			exit 1; \
		fi; \
		multica agent create \
			--name "Jarvis" \
			--runtime-id "$$RUNTIME_ID" \
			--description "Default engineering agent backed by OpenCode" \
			--instructions "Follow AGENTS.md and ub-mode rules. Keep changes focused, test thoroughly, and report clearly."'

install-graphify:
	@docker compose exec -T agent-runtime sh -c '\
		if command -v uv >/dev/null 2>&1; then \
			uv tool install graphifyy; \
		elif command -v pipx >/dev/null 2>&1; then \
			pipx install graphifyy; \
		else \
			pip install --break-system-packages graphifyy; \
		fi && \
		cd /workspace && \
		graphify install --project || graphify install'
	@echo "Installed graphify CLI and project integration in /workspace."

graphify-workspace:
	@docker compose exec -T agent-runtime sh -c 'cd /workspace && graphify .'
	@echo "Generated knowledge graph in ./workspace/graphify-out."

logs:
	@docker compose logs -f

down:
	@docker compose down
