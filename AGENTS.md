# OpenCode / Jarvis Global Agent Rules

## Default Language
Always respond, write code comments, commit messages, and documentation in English unless explicitly asked otherwise.

## ub-mode — Mandatory When Writing Code
Every time you write, modify, refactor, or fix code, first load skill `ub-mode` (id: `ub-mode`) and follow its rules:
1. **First Make it Work:** Write a failing test first, then write the simplest code to make it pass.
2. **Then Make it Right:** Refactor cleanly while keeping all tests green.
3. **Practice:** Keep functions small, cohesive, and side-effect aware; never skip verification.

## Environment & Workspace
- Primary project workspace is mounted at `/workspace` (mapped from `HOST_REPO_PATH` on the host).
- You are running inside the `agent-runtime` Docker container on Debian/Linux with Python, Node.js, and Git available.
- Keep secrets in `.env` and never hardcode API keys, tokens, or credentials into source files or commits.

## Test Ports & Local Servers
When running web apps, Flask apps, APIs, or local servers for testing:
- Always bind to `0.0.0.0` (never `127.0.0.1` or `localhost` alone), otherwise the host browser cannot reach the container.
- Use one of the published host-mapped ports: `5000`, `8000`, `5173`, or `7501`–`7510` (avoid `7430` and `7480`, which are reserved for Multica).
- Example Flask command: `flask run --host=0.0.0.0 --port=5000`
- Stop background test servers once verification is complete so ports remain free for subsequent tasks.
