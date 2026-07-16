#!/bin/bash
set -e

echo "========================================="
echo "[entrypoint] Starting: MCP Apps Generative UI Showcase"
echo "[entrypoint] Time: $(date -u)"
echo "========================================="

# Check critical env vars (front holds the key; passed to CopilotKit runtime)
if [ -z "$OPENAI_API_KEY" ]; then
  echo "[entrypoint] WARNING: OPENAI_API_KEY is not set! Chat will fail."
else
  echo "[entrypoint] OPENAI_API_KEY: set (${#OPENAI_API_KEY} chars)"
fi

# Start MCP server (Node/Express) on port 3001 (internal)
echo "[entrypoint] Starting MCP server on port 3001..."
cd /app/mcp-server
PORT=3001 npm start 2>&1 | sed 's/^/[mcp-server] /' &
MCP_PID=$!
cd /app

sleep 2

if kill -0 $MCP_PID 2>/dev/null; then
  echo "[entrypoint] MCP server started (PID: $MCP_PID)"
else
  echo "[entrypoint] ERROR: MCP server failed to start!"
fi

# Start Next.js frontend on port 3000 (exposed)
echo "[entrypoint] Starting Next.js on port ${PORT:-3000}..."
PORT=${PORT:-3000} npm start 2>&1 | sed 's/^/[nextjs] /' &
NEXTJS_PID=$!

echo "[entrypoint] Both processes running. Waiting..."

wait -n $MCP_PID $NEXTJS_PID
EXIT_CODE=$?
echo "[entrypoint] A process exited with code $EXIT_CODE"
kill $MCP_PID $NEXTJS_PID 2>/dev/null || true
exit $EXIT_CODE
