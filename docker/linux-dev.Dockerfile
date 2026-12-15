# Linux development/CI image for Jellybris (Etapa 5 — E5-T1).
# Build:
#   docker build -f docker/linux-dev.Dockerfile -t jellybris-linux-dev:3.50.3 .
# Run flutter doctor:
#   docker run --rm jellybris-linux-dev:3.50.3 flutter doctor -v
# Run commands against the repo (use a disposable copy of .dart_tool on Linux):
#   docker run --rm -v "${PWD}:/workspace" -w /workspace jellybris-linux-dev:3.50.3 bash -lc "flutter pub get && flutter build linux --release"
FROM ubuntu:24.04

ARG FLUTTER_VERSION=3.50.3
ENV DEBIAN_FRONTEND=noninteractive
ENV FLUTTER_ROOT=/opt/flutter
ENV JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
ENV PATH="/opt/flutter/bin:/opt/flutter/bin/cache/dart-sdk/bin:${PATH}"

# Base toolchain for Flutter Linux desktop + dependencies needed by the
# planned Jellybris plugins (secure storage, WebView/Epub.js, audio, pdfrx).
RUN apt-get update && apt-get install -y --no-install-recommends \
    bash \
    ca-certificates \
    7zip \
    clang \
    cmake \
    curl \
    file \
    libcurl4-openssl-dev \
    g++ \
    git \
    libasound2-dev \
    libgstreamer-plugins-base1.0-dev \
    libgstreamer1.0-dev \
    libgtk-3-dev \
    libjsoncpp-dev \
    liblzma-dev \
    libsecret-1-dev \
    libwebkit2gtk-4.1-dev \
    ninja-build \
    openjdk-21-jdk-headless \
    pkg-config \
    unzip \
    xz-utils \
    zip \
  && rm -rf /var/lib/apt/lists/*

# Flutter itself lives in /opt (owned by root). The safe.directory entry avoids
# "dubious ownership" errors when the SDK is used from CI containers.
RUN git config --global --add safe.directory '*' \
 && curl -fsSL -o /tmp/flutter.tar.xz \
      "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
 && tar -xJf /tmp/flutter.tar.xz -C /opt \
 && rm /tmp/flutter.tar.xz \
 && flutter config --no-analytics \
 && flutter config --enable-linux-desktop \
 && flutter precache --linux \
 && flutter doctor -v

WORKDIR /workspace
CMD ["bash"]
