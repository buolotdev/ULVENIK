#!/bin/sh
set -eu

if [ "${RUN_MIGRATIONS:-false}" = "true" ]; then
  echo "[ulvenik] Running Prisma database migrations..."
  npx prisma migrate deploy
fi

ROLE="${PROCESS_ROLE:-api}"

case "$ROLE" in
  api)
    echo "[ulvenik] Starting HTTP API server..."
    exec node dist/main
    ;;
  worker)
    echo "[ulvenik] Starting BullMQ background workers..."
    exec node dist/worker
    ;;
  migrate)
    echo "[ulvenik] One-off migration job requested..."
    npx prisma migrate deploy
    ;;
  *)
    echo "[ulvenik] ERROR: Unknown PROCESS_ROLE '$ROLE' (expected api, worker, or migrate)" >&2
    exit 1
    ;;
esac
