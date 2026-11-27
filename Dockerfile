FROM node:22-bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl ca-certificates git ripgrep bash \
    && rm -rf /var/lib/apt/lists/*

# Install OpenCode CLI
RUN npm install -g opencode-ai

# Install Multica CLI
RUN curl -fsSL https://raw.githubusercontent.com/multica-ai/multica/main/scripts/install.sh | bash \
    && mv /root/.local/bin/multica /usr/local/bin/multica || true

# Create non-root user (recommended by Multica for daemon execution)
RUN useradd -m -s /bin/bash agent \
    && mkdir -p /workspace /home/agent/.multica /home/agent/.config/opencode \
    && chown -R agent:agent /workspace /home/agent

USER agent
WORKDIR /workspace
