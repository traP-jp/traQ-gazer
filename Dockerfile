# Client build
FROM node:26.13.1-alpine@sha256:6bd9ab43c0ec0190ca7b2d193906cb8b7edf6e7f4afa43ddeccd6452710bffb5 AS client-build

WORKDIR /app

RUN npm install -g corepack@0.35.0 \
    && corepack enable

RUN --mount=type=bind,source=client/package.json,target=/app/package.json,readonly \
    --mount=type=bind,source=client/pnpm-lock.yaml,target=/app/pnpm-lock.yaml,readonly \
    --mount=type=bind,source=client/pnpm-workspace.yaml,target=/app/pnpm-workspace.yaml,readonly \
    --mount=type=cache,id=traq-gazer-pnpm-store,target=/pnpm/store,sharing=locked \
    pnpm fetch --frozen-lockfile --store-dir=/pnpm/store

RUN --mount=type=bind,source=client,target=/app,rw \
    --mount=type=cache,id=traq-gazer-pnpm-store,target=/pnpm/store,sharing=locked \
    mkdir -p /out \
    && pnpm install --frozen-lockfile --prefer-offline --store-dir=/pnpm/store \
    && pnpm build --outDir /out/dist --emptyOutDir


# Server build
FROM golang:1.27.5-alpine@sha256:8a75a689dd0c842764e6df05ff6d8a06fd2c2824f3668352f747bef28e6b39fa AS server-build

WORKDIR /app

RUN --mount=type=bind,source=server/go.mod,target=/app/go.mod,readonly \
    --mount=type=bind,source=server/go.sum,target=/app/go.sum,readonly \
    --mount=type=cache,target=/go/pkg/mod \
    go mod download

RUN --mount=type=bind,source=server,target=/app,readonly \
    --mount=type=cache,target=/go/pkg/mod \
    --mount=type=cache,target=/root/.cache/go-build \
    mkdir -p /out \
    && go build -mod=readonly -buildvcs=false -o /out/app .


# Production app image
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf AS app

WORKDIR /

COPY --from=client-build /out/dist dist
COPY --from=server-build /out/app app

EXPOSE 8080

ENTRYPOINT ["./app"]
