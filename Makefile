-include .env
OPENROUTER_MODEL ?= openrouter/openrouter/free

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
