# ---- stage 1: build React + Vite static SPA ----
FROM node:22-alpine AS web-build
WORKDIR /app
COPY src/web/package.json src/web/package-lock.json ./
RUN npm ci --ignore-scripts
COPY src/web/ ./
RUN npm run build

# ---- stage 2: Caddy 2 reverse proxy + static SPA ----
FROM caddy:2-alpine
COPY infra/caddy/Caddyfile /etc/caddy/Caddyfile
COPY --from=web-build /app/dist /srv
EXPOSE 80 443 443/udp
