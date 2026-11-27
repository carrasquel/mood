-include .env
OPENROUTER_MODEL ?= openrouter/openrouter/free

install:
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
		echo "POSTGRES_PASSWORD=$$PG_PASS" >> .env; \
		echo "Generated POSTGRES_PASSWORD."; \
	fi
	@stty -echo 2>/dev/null || true; \
	printf "1/3 Paste OpenRouter API key: "; \
	read -r API_KEY; \
	RC=$$?; \
	stty echo 2>/dev/null || true; \
	echo ""; \
	if [ $$RC -ne 0 ] || [ -z "$$API_KEY" ]; then echo "API key cannot be empty."; exit 1; fi && \
	if grep -q '^OPENROUTER_API_KEY=' .env; then \
		sed -i.bak "s|^OPENROUTER_API_KEY=.*|OPENROUTER_API_KEY=$$API_KEY|" .env && rm -f .env.bak; \
	else \
		echo "OPENROUTER_API_KEY=$$API_KEY" >> .env; \
	fi
	@read -r -p "2/3 Enter OpenRouter model [openrouter/openrouter/free]: " MODEL && \
	MODEL=$${MODEL:-openrouter/openrouter/free} && \
	if grep -q '^OPENROUTER_MODEL=' .env; then \
		sed -i.bak "s|^OPENROUTER_MODEL=.*|OPENROUTER_MODEL=$$MODEL|" .env && rm -f .env.bak; \
	else \
		echo "OPENROUTER_MODEL=$$MODEL" >> .env; \
	fi
	@read -r -p "3/3 Enter host repository path to mount [./workspace]: " REPO_PATH && \
	REPO_PATH=$${REPO_PATH:-./workspace} && \
	mkdir -p "$$REPO_PATH" && \
	if grep -q '^HOST_REPO_PATH=' .env; then \
		sed -i.bak "s|^HOST_REPO_PATH=.*|HOST_REPO_PATH=$$REPO_PATH|" .env && rm -f .env.bak; \
	else \
		echo "HOST_REPO_PATH=$$REPO_PATH" >> .env; \
	fi
	@echo "\n--- Building and starting Docker services ---"
	@$(MAKE) build
	@echo "\n--- Multica Account & Token Setup ---"
	@echo "1. Open http://localhost:$${MULTICA_WEB_PORT:-7430} in your browser and enter your email."
	@read -r -p "2. Press Enter here once you have requested the login code..." _
	@$(MAKE) multica-token
	@echo "3. Enter that code in the browser, create your workspace, and generate a Personal Access Token (Settings -> API Token)."
	@$(MAKE) multica-login
	@echo "\n--- Configuring OpenCode Model ---"
	@$(MAKE) default-model
	@$(MAKE) verify-opencode
	@echo "\n=== MOOD Stack installation complete! ==="

build:
	docker compose up -d --build

multica-token:
	docker compose logs multica-backend | grep "Verification code"

multica-login:
	docker compose exec agent-runtime multica login --server-url http://multica-backend:8080 --token <YOUR_TOKEN>
	docker compose restart agent-runtime

multica-interactive-login:
	@read -r -p "Paste Multica token: " TOKEN && \
	docker compose exec -T agent-runtime multica login --server-url http://multica-backend:8080 --token "$$TOKEN" && \
	docker compose restart agent-runtime

verify-opencode:
	docker compose exec agent-runtime multica daemon status

default-model:
	docker compose exec -T -e OPENROUTER_MODEL="$(OPENROUTER_MODEL)" agent-runtime sh -c 'cat <<EOF > ~/.config/opencode/opencode.json
	{
	  "\$schema": "https://opencode.ai/config.json",
	  "model": "$$OPENROUTER_MODEL"
	}
	EOF'

set-model:
	@read -r -p "Enter OpenRouter model (e.g. openrouter/openrouter/free or openrouter/anthropic/claude-sonnet-4): " MODEL && \
	if [ -z "$$MODEL" ]; then echo "Model cannot be empty."; exit 1; fi && \
	if [ -f .env ]; then \
		if grep -q '^OPENROUTER_MODEL=' .env; then \
			sed -i.bak "s|^OPENROUTER_MODEL=.*|OPENROUTER_MODEL=$$MODEL|" .env && rm -f .env.bak; \
		else \
			echo "OPENROUTER_MODEL=$$MODEL" >> .env; \
		fi; \
	fi && \
	docker compose exec -T -e OPENROUTER_MODEL="$$MODEL" agent-runtime sh -c 'cat <<EOF > ~/.config/opencode/opencode.json
	{
	  "\$schema": "https://opencode.ai/config.json",
	  "model": "$$OPENROUTER_MODEL"
	}
	EOF' && \
	echo "Updated OpenCode model to $$MODEL"

set-openrouter-key:
	@read -r -s -p "Paste OpenRouter API key: " API_KEY && echo "" && \
	if [ -z "$$API_KEY" ]; then echo "API key cannot be empty."; exit 1; fi && \
	if [ -f .env ]; then \
		if grep -q '^OPENROUTER_API_KEY=' .env; then \
			sed -i.bak "s|^OPENROUTER_API_KEY=.*|OPENROUTER_API_KEY=$$API_KEY|" .env && rm -f .env.bak; \
		else \
			echo "OPENROUTER_API_KEY=$$API_KEY" >> .env; \
		fi; \
	else \
		echo "OPENROUTER_API_KEY=$$API_KEY" > .env; \
	fi && \
	docker compose up -d --no-deps --force-recreate agent-runtime && \
	echo "Updated OPENROUTER_API_KEY and recreated agent-runtime."

install-ub-mode:
	@docker compose exec -T agent-runtime sh -c '\
		mkdir -p ~/.config/opencode/skills/ub-mode && \
		curl -fsSL https://raw.githubusercontent.com/unclebob/ub-mode/master/SKILL.md \
			-o ~/.config/opencode/skills/ub-mode/SKILL.md && \
		touch ~/.config/opencode/AGENTS.md && \
		if ! grep -q "ub-mode" ~/.config/opencode/AGENTS.md; then \
			printf "\n## ub-mode — mandatory when writing code\nEvery time you write, modify, refactor, or fix code, first load skill ub-mode (id: ub-mode) and follow its rules: First Make it Work -> Then Make it Right -> Practice.\n" >> ~/.config/opencode/AGENTS.md; \
		fi'
	@echo "Installed ub-mode skill and AGENTS.md rule in agent-runtime."

logs:
	@docker compose logs -f

down:
	@docker compose down
