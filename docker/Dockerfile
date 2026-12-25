# syntax=docker/dockerfile:1
ARG DEBIAN_VERSION=trixie-slim

FROM debian:${DEBIAN_VERSION} AS fetch
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl unzip \
    && rm -rf /var/lib/apt/lists/*

ARG TARGETARCH
ARG SALAM_VERSION=""
ENV SALAM_VERSION=${SALAM_VERSION}
COPY install.sh /tmp/install.sh
RUN if [ "$TARGETARCH" = 386 ]; then as32=linux32; else as32=; fi \
    && $as32 sh /tmp/install.sh --dir /opt/salam \
    && rm -f /tmp/install.sh

FROM debian:${DEBIAN_VERSION} AS tcc
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates gcc git libc6-dev make \
    && rm -rf /var/lib/apt/lists/*
ARG TARGETARCH
COPY --from=ci build-tcc.sh tinycc-ref.txt /tmp/ci/
RUN if [ "$TARGETARCH" = 386 ]; then as32=linux32; else as32=; fi \
    && $as32 sh /tmp/ci/build-tcc.sh /opt/tcc

FROM debian:${DEBIAN_VERSION} AS runtime
# trivy:ignore:AVD-DS-0025
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates libtinfo6 libc6-dev \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 10001 salam \
    && useradd --uid 10001 --gid salam --no-create-home --shell /usr/sbin/nologin salam \
    && mkdir -p /work && chown salam:salam /work \
    && rm -f /usr/bin/apt* /usr/bin/dpkg* 2>/dev/null || true

COPY --from=fetch /opt/salam /opt/salam
COPY --from=tcc /opt/tcc /opt/tcc

ENV SALAM_STD=/opt/salam/std \
    SALAM_CACHE=/tmp \
    SALAM_PKG=/tmp/salam-pkg \
    PATH=/opt/salam:/opt/tcc/bin:$PATH

WORKDIR /work
USER salam

HEALTHCHECK --interval=5m --timeout=10s --start-period=5s --retries=3 \
    CMD ["salam", "version"]

ENTRYPOINT ["salam"]
CMD ["help"]
