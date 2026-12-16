# ---- stage 1: build React + Vite static SPA ----
FROM public.ecr.aws/docker/library/node:22-alpine AS web-build
WORKDIR /app
COPY src/web/package.json src/web/package-lock.json ./
RUN npm ci --ignore-scripts
COPY src/web/ ./
RUN npm run build

# ---- stage 2: Caddy 2 reverse proxy + static SPA ----
FROM public.ecr.aws/docker/library/caddy:2-alpine
RUN addgroup -S -g 10001 caddy \
    && adduser -S -D -H -u 10001 -G caddy caddy \
    && mkdir -p /data/caddy /config/caddy /srv \
    && chown -R caddy:caddy /data /config /srv \
    && setcap cap_net_bind_service=+ep /usr/bin/caddy
COPY --chown=caddy:caddy infra/caddy/Caddyfile /etc/caddy/Caddyfile
COPY --from=web-build --chown=caddy:caddy /app/dist /srv
USER caddy
EXPOSE 80 443 443/udp
