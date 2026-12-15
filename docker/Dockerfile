# ── Stage 1: Fetch video-rtc.js ──────────────────────────────────────────────
FROM alpine:3.21 AS go2rtc-fetch
ARG GO2RTC_VERSION=1.9.15
RUN apk add --no-cache curl ca-certificates && \
    curl -fsSL \
      "https://github.com/AlexxIT/go2rtc/raw/v${GO2RTC_VERSION}/www/video-rtc.js" \
      -o /video-rtc.js

# ── Stage 2: Build patched go2rtc ────────────────────────────────────────────
# Fork-only change: go2rtc is built from the v1.9.15 source with the
# PR #2399 patch (docker/pr2399.diff), the KVS PeerConnection close fix
# (docker/go2rtc-kinesis-close.patch), and newer Pion WebRTC/DTLS
# packages. PR #2399 adds WYZEDB3 (Wyze Video Doorbell v1) DTLS handshake /
# frame / resolution fixes. The Kinesis patch closes the PeerConnection when
# a KVS dial fails. The Pion upgrades fix the Wyze KVS WebRTC DTLS
# handshake (no video on the OG garage cameras with the older stack).
FROM golang:1.26.4-alpine AS go2rtc-build
RUN apk add --no-cache git ca-certificates
ARG GO2RTC_VERSION=1.9.15
ARG TARGETARCH
WORKDIR /src
COPY docker/pr2399.diff /tmp/pr2399.diff
COPY docker/go2rtc-kinesis-close.patch /tmp/go2rtc-kinesis-close.patch
RUN git -c advice.detachedHead=false clone --quiet --depth 1 \
        --branch "v${GO2RTC_VERSION}" https://github.com/AlexxIT/go2rtc.git . && \
    git apply /tmp/pr2399.diff && \
    git apply /tmp/go2rtc-kinesis-close.patch && \
    go get github.com/pion/dtls/v3@v3.1.16 \
           github.com/pion/ice/v4@v4.4.10 \
           github.com/pion/webrtc/v4@v4.2.29 && \
    ARCH="${TARGETARCH:-$(uname -m)}" && \
    case "$ARCH" in \
      x86_64) ARCH=amd64 ;; \
      aarch64) ARCH=arm64 ;; \
      armv7l|armv6l) ARCH=arm ;; \
    esac && \
    CGO_ENABLED=0 GOOS=linux GOARCH="$ARCH" \
    go build -buildvcs=false -ldflags="-s -w" -trimpath -o /go2rtc .

# ── Stage 3: Build Go binaries ───────────────────────────────────────────────
FROM golang:1.26.4-alpine AS builder
RUN apk add --no-cache git ca-certificates
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
# Replace placeholder video-rtc.js with real one before embedding
COPY --from=go2rtc-fetch /video-rtc.js ./internal/webui/static/video-rtc.js
ARG VERSION=dev
RUN CGO_ENABLED=0 GOOS=linux \
    go build -ldflags="-s -w -X main.Version=${VERSION}" \
    -o /wyze-bridge ./cmd/wyze-bridge

# gwell-proxy — sidecar for OG Gwell cameras (GW_GC1/GC2) that speak
# Wyze's Gwell/IoTVideo P2P protocol on the LAN. Doorbell-lineage GW_*
# models (GW_BE1 Doorbell Pro, GW_DBD Doorbell Duo) use WebRTC instead,
# handled by go2rtc's native `#format=wyze` source type — no sidecar
# there, just a shim handler in internal/webui/shim_kvs.go that feeds
# go2rtc the Wyze KVS signaling URL + ICE servers.
RUN CGO_ENABLED=0 GOOS=linux \
    go build -ldflags="-s -w" \
    -o /gwell-proxy ./cmd/gwell-proxy

# ── Stage 4: Runtime ─────────────────────────────────────────────────────────
FROM alpine:3.21
# ffmpeg is used by two things in this image:
#   1. go2rtc's /api/frame.jpeg snapshot endpoint (JPEG frame extraction)
#   2. the optional gwell-proxy sidecar, which spawns an ffmpeg subprocess
#      per GW_* camera to RTSP-PUSH H.264 into go2rtc's RTSP server.
# Alpine's ffmpeg package adds ~40 MB, bringing the total image to ~60–65 MB
# (still well under the 200+ MB Python bridge). If you have no GW_* cameras
# AND don't need JPEG snapshots, you could omit ffmpeg and everything else
# (RTSP/HLS/WebRTC playback) keeps working.
RUN apk add --no-cache ca-certificates tzdata ffmpeg && \
    mkdir -p /config /media/snapshots /media/recordings

COPY --from=builder       /wyze-bridge   /usr/local/bin/wyze-bridge
COPY --from=builder       /gwell-proxy   /usr/local/bin/gwell-proxy
COPY --from=go2rtc-build  /go2rtc        /usr/local/bin/go2rtc

EXPOSE 5080
EXPOSE 1984
EXPOSE 8554
EXPOSE 8888
EXPOSE 8889
EXPOSE 8189/udp

VOLUME ["/config", "/media"]

ENTRYPOINT ["/usr/local/bin/wyze-bridge"]
