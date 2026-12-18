# Multi-stage production Dockerfile for ULVENIK API & Background Worker
# API container:    PROCESS_ROLE=api (default), optional RUN_MIGRATIONS=true
# Worker container: PROCESS_ROLE=worker

FROM node:24-slim AS builder
WORKDIR /app

RUN apt-get update && \
    apt-get install -y --no-install-recommends openssl ca-certificates && \
    rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json ./
COPY prisma ./prisma/
RUN npm ci

COPY tsconfig.json tsconfig.build.json nest-cli.json ./
COPY src ./src/

RUN npx prisma generate && npm run build && npm prune --omit=dev

FROM node:24-slim AS runner
WORKDIR /app

ENV NODE_ENV=production \
    PORT=3000 \
    PROCESS_ROLE=api \
    RUN_MIGRATIONS=false

RUN apt-get update && \
    apt-get install -y --no-install-recommends openssl ca-certificates ffmpeg wget sed && \
    rm -rf /var/lib/apt/lists/* && \
    groupadd -r ulvenik && \
    useradd -r -g ulvenik -m -d /home/ulvenik ulvenik

COPY --from=builder --chown=ulvenik:ulvenik /app/node_modules ./node_modules
COPY --from=builder --chown=ulvenik:ulvenik /app/dist ./dist
COPY --from=builder --chown=ulvenik:ulvenik /app/prisma ./prisma
COPY --from=builder --chown=ulvenik:ulvenik /app/package.json ./package.json
COPY --chown=ulvenik:ulvenik scripts/entrypoint.sh ./scripts/entrypoint.sh

RUN sed -i 's/\r$//' ./scripts/entrypoint.sh && chmod 0755 ./scripts/entrypoint.sh

USER ulvenik
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD sh -c 'wget -qO- "http://127.0.0.1:${PORT:-3000}/health/live" || exit 1'

ENTRYPOINT ["./scripts/entrypoint.sh"]
