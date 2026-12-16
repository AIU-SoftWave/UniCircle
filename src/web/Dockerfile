# ---- build ----
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build

# ---- output (static assets only; consumed by the Caddy service in #53) ----
FROM scratch AS dist
COPY --from=build /app/dist /dist
