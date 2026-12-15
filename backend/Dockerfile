# Multi-stage production Dockerfile for ULVENIK API & Background Worker
# Run API:    docker run ... ulvenik-backend node dist/main
# Run Worker: docker run ... ulvenik-backend node dist/worker

FROM node:24-alpine AS builder
WORKDIR /app

RUN apk add --no-cache openssl

COPY package.json package-lock.json ./
COPY prisma ./prisma/
RUN npm ci

COPY tsconfig.json tsconfig.build.json nest-cli.json ./
COPY src ./src/

RUN npx prisma generate && npm run build && npm prune --omit=dev

FROM node:24-alpine AS runner
WORKDIR /app

ENV NODE_ENV=production
RUN apk add --no-cache openssl && \
    addgroup -S ulvenik && \
    adduser -S ulvenik -G ulvenik

COPY --from=builder --chown=ulvenik:ulvenik /app/node_modules ./node_modules
COPY --from=builder --chown=ulvenik:ulvenik /app/dist ./dist
COPY --from=builder --chown=ulvenik:ulvenik /app/prisma ./prisma
COPY --from=builder --chown=ulvenik:ulvenik /app/package.json ./package.json

USER ulvenik
EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=15s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3000/health/live || exit 1

CMD ["node", "dist/main"]
