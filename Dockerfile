# MCP Apps Generative UI Showcase — Docker packaging of the awesome-llm-apps demo
# Upstream (Apache-2.0): https://github.com/Shubhamsaboo/awesome-llm-apps
#   generative_ui_agents/mcp-apps-generative-ui-showcase
#
# Combined node-only image: Next.js frontend (:3000) + MCP server (:3001, internal).
# The entrypoint starts the MCP server in the background and serves the frontend in
# the foreground; the frontend reaches the MCP server via MCP_SERVER_URL.

# ── Stage 1: Build Next.js frontend ───────────────────────────────────────────
FROM node:20-slim AS frontend

WORKDIR /app

# Upstream root builds with `npm install --legacy-peer-deps` (no lockfile, no
# postinstall) — CopilotKit v2 peer ranges require --legacy-peer-deps.
COPY package.json ./
RUN npm install --legacy-peer-deps

COPY src/ ./src/
COPY public/ ./public/
COPY next.config.ts tsconfig.json postcss.config.mjs ./

RUN npm run build

# ── Stage 2: Build MCP server (TypeScript + Vite single-file apps) ─────────────
FROM node:20-slim AS mcpbuild

WORKDIR /app/mcp-server

COPY mcp-server/package.json mcp-server/package-lock.json ./
RUN npm ci

# Server source + app HTML/CSS/JS bundled by vite into apps/dist/
COPY mcp-server/ ./
RUN npm run build

# ── Stage 3: Production runner (node-only) ─────────────────────────────────────
FROM node:20-slim AS runner

# Release/image version, injected by CI (surfaced as OCI label + env)
ARG APP_VERSION=dev

# tini for clean PID 1 signal handling
RUN apt-get update && \
    apt-get install -y --no-install-recommends tini && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Next.js production artifacts from stage 1
COPY --from=frontend /app/.next ./.next
COPY --from=frontend /app/node_modules ./node_modules
COPY --from=frontend /app/package.json ./
COPY --from=frontend /app/public ./public
COPY --from=frontend /app/next.config.ts ./

# MCP server: compiled server (dist/), built app HTML (apps/dist/) and prod deps
COPY --from=mcpbuild /app/mcp-server/dist ./mcp-server/dist
COPY --from=mcpbuild /app/mcp-server/apps/dist ./mcp-server/apps/dist
COPY --from=mcpbuild /app/mcp-server/node_modules ./mcp-server/node_modules
COPY --from=mcpbuild /app/mcp-server/package.json ./mcp-server/package.json

COPY entrypoint.sh ./
RUN chmod +x entrypoint.sh

ENV NODE_ENV=production \
    MCP_SERVER_URL=http://localhost:3001/mcp \
    APP_VERSION=${APP_VERSION}

EXPOSE 3000

LABEL org.opencontainers.image.title="MCP Apps Generative UI Showcase (Docker)" \
      org.opencontainers.image.description="Dockerized MCP Apps generative-UI showcase (Next.js + CopilotKit/AG-UI + MCP server) from awesome-llm-apps. Requires OPENAI_API_KEY." \
      org.opencontainers.image.source="https://github.com/marcelofmatos/mcp-apps-generative-ui-showcase" \
      org.opencontainers.image.vendor="marcelofmatos" \
      org.opencontainers.image.licenses="Apache-2.0"

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["./entrypoint.sh"]
