# checkov:skip=CKV_DOCKER_2:The container only holds a sleeping process for a user shell; there is no service to probe.
# trivy:ignore:AVD-DS-0026
FROM debian:trixie-slim AS salam
ARG SALAM_VERSION=0.7.6
# SHA-256 of salam-${SALAM_VERSION}-linux-x86_64.tar.gz on the GitHub
# release (the release asset's published digest). Update it together with
# SALAM_VERSION; the build fails closed if the download does not match.
ARG SALAM_SHA256=6cf3bdeb934115e3ae11823870832c1ffeaa10efe03187d88f54ed1b342ba591
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o /tmp/salam.tar.gz "https://github.com/SalamLang/Salam/releases/download/v${SALAM_VERSION}/salam-${SALAM_VERSION}-linux-x86_64.tar.gz" \
 && echo "${SALAM_SHA256}  /tmp/salam.tar.gz" | sha256sum -c - \
 && tar -xz -C /opt -f /tmp/salam.tar.gz \
 && rm -f /tmp/salam.tar.gz

FROM debian:trixie-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git openssh-client build-essential pkg-config jq ripgrep python3 python3-pip python3-venv nodejs npm unzip zip less procps file chromium fonts-vazirmatn fonts-noto-core fonts-noto-color-emoji \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 1000 --create-home --home-dir /home/sandbox --shell /bin/bash sandbox
COPY --from=salam /opt/salam-linux-x86_64 /opt/salam
COPY browser.mjs /opt/salam-browser/browser.mjs
ENV PATH=/opt/salam:/work/.home/.local/bin:$PATH SALAM_STD=/opt/salam/std
USER 1000:1000
WORKDIR /work
