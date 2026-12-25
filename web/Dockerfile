# =============================================================================
# Multi-stage Dockerfile for Bun Web Service
# Supports: development (hot reload) and production builds
# =============================================================================

# -----------------------------------------------------------------------------
# Stage: base - Common base image with Bun
# -----------------------------------------------------------------------------
FROM oven/bun:1.5.0-alpine AS base

WORKDIR /app

# -----------------------------------------------------------------------------
# Stage: development - For hot reload during development
# -----------------------------------------------------------------------------
FROM base AS development

ENV NODE_ENV=development

# compose mounts the source, package.json and bun.lock over this
COPY package.json bun.lock ./
RUN bun install --frozen-lockfile

EXPOSE 3000

# Installs again on start, because package.json may have changed since the build
CMD ["sh", "-c", "bun install --frozen-lockfile && exec bun run --hot src/index.ts"]

# -----------------------------------------------------------------------------
# Stage: build - Build application for production
# -----------------------------------------------------------------------------
FROM base AS build

COPY package.json bun.lock ./
RUN bun install --frozen-lockfile

COPY tsconfig.json biome.json ./
COPY src src

# Type check and build
RUN bun run typecheck
RUN bun build src/index.ts --outdir ./dist --target bun --minify

# -----------------------------------------------------------------------------
# Stage: production - Minimal runtime image
# -----------------------------------------------------------------------------
FROM oven/bun:1.5.0-alpine AS production

WORKDIR /app

# bun user already exists in oven/bun image, just use it
# Dependencies are bundled into dist, so no node_modules is needed
COPY --from=build /app/dist ./dist
COPY package.json ./

USER bun

ENV NODE_ENV=production

EXPOSE 3000

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --start-interval=1s --retries=3 \
    CMD wget -qO- "http://127.0.0.1:${PORT:-3000}/health" || exit 1

CMD ["bun", "run", "dist/index.js"]
