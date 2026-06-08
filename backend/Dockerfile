# ---- Stage 1: deps ----
FROM node:20-alpine AS deps
WORKDIR /app
RUN apk add --no-cache openssl libc6-compat
COPY package*.json ./
COPY prisma ./prisma
RUN npm ci --omit=dev && npx prisma generate

# ---- Stage 2: runner ----
FROM node:20-alpine AS runner
WORKDIR /app

# non-root user
RUN addgroup -g 1001 -S nodejs && \
    adduser -S qodah -u 1001 -G nodejs

# install runtime tools (curl for healthcheck, openssl for prisma)
RUN apk add --no-cache curl tini openssl libc6-compat

ENV NODE_ENV=production
ENV PORT=4000

COPY --from=deps /app/node_modules ./node_modules
COPY --from=deps /app/prisma ./prisma
COPY package*.json ./
COPY src ./src

# uploads + give ownership to non-root
RUN mkdir -p uploads && chown -R qodah:nodejs /app

USER qodah

EXPOSE 4000

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD curl -fsS http://localhost:4000/health || exit 1

# tini handles PID 1 / signals; migrate then start
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["sh", "-c", "npx prisma migrate deploy && node src/app.js"]
