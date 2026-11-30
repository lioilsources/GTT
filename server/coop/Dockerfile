# Spolu server (docs/coop.md). Pure Go, no cgo: SQLite is modernc.org/sqlite.
FROM golang:1.26-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /out/coop ./cmd/coop
# Empty /data owned by nonroot: a new named volume copies this ownership, otherwise it is
# root-owned and SQLite cannot create coop.db ("unable to open database file").
RUN mkdir -p /out/data

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /out/coop /coop
COPY --from=build --chown=65532:65532 /out/data /data
VOLUME /data
ENV COOP_DB=/data/coop.db COOP_ADDR=:8080 COOP_METRICS_ADDR=127.0.0.1:9090
EXPOSE 8080
USER nonroot
ENTRYPOINT ["/coop"]
