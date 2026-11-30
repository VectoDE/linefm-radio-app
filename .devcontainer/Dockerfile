# Development environment for LINEFM Radio (web, Linux desktop, tests, analysis).
# Android, Windows, macOS and iOS builds do not run in this container
# (see docs/DEVELOPMENT.md).
#
# The base image is pinned by digest (Ubuntu 24.04, dev container base from
# Microsoft). Dependabot updates tag and digest (.github/dependabot.yml).
FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04@sha256:d94c97dd9cacf183d0a6fd12a8e87b526e9e928307674ae9c94139139c0c6eae

# Flutter version and checksum of the official Linux archive. The source of
# truth for the version is .fvmrc; a test (test/tool/flutter_version_test.dart)
# compares both with the CI. The checksum is listed in
# https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json
ARG FLUTTER_VERSION=3.50.0
ARG FLUTTER_SHA256=6ea2d806fd57269ae783e6788e2a81fc26eaad782f1e0d0ff38623bb765ff9f5

# System packages as in .github/actions/linux-deps (Linux desktop build and
# native-asset hooks), plus the tools Flutter itself requires.
RUN apt-get update -q \
    && apt-get install -y -q --no-install-recommends \
        ca-certificates curl git unzip xz-utils zip \
        clang cmake ninja-build pkg-config libgtk-3-dev libx11-dev libxi-dev \
        libmpv-dev libayatana-appindicator3-dev libkeybinder-3.0-dev \
        libcurl4-openssl-dev libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL -o /tmp/flutter.tar.xz \
        "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    && echo "${FLUTTER_SHA256}  /tmp/flutter.tar.xz" | sha256sum -c - \
    && tar -xJf /tmp/flutter.tar.xz -C /opt \
    && rm /tmp/flutter.tar.xz \
    && chown -R vscode:vscode /opt/flutter \
    && git config --system --add safe.directory /opt/flutter

ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}"

# No service in the container (pure development environment, VS Code starts the
# processes itself). A health check would have nothing to check; HEALTHCHECK NONE
# states that explicitly (Trivy DS-0026).
HEALTHCHECK NONE

USER vscode
