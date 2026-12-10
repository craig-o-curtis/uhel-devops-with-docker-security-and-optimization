# Stage 1: install dependencies with pnpm (thrown away after the build)
FROM ghcr.io/pnpm/pnpm:12 AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --prod --frozen-lockfile

# Stage 2: what actually ships, with no package manager at all
FROM node:26-alpine
ENV NODE_ENV=production
WORKDIR /usr/src/app
# npm comes with the base image; the app doesn't need it (it had 22 High CVEs)
RUN rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
COPY --from=deps /app/node_modules ./node_modules
COPY package.json index.js ./

USER node
EXPOSE 8080
CMD ["node", "index.js"]
