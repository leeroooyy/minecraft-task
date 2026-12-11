#!/bin/bash
set -euo pipefail

WORK=/tmp/minecraft-build
MANIFEST_URL="https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"
mkdir -p "$WORK"

curl -fsSL --retry 5 "$MANIFEST_URL" -o "$WORK/manifest.json"
MC_VERSION="$(jq -r '.latest.release' "$WORK/manifest.json")"
VERSION_URL="$(jq -r --arg v "$MC_VERSION" '.versions[] | select(.id == $v) | .url' "$WORK/manifest.json")"
curl -fsSL --retry 5 "$VERSION_URL" -o "$WORK/version.json"

JAVA_MAJOR="$(jq -r '.javaVersion.majorVersion' "$WORK/version.json")"
echo "Minecraft $MC_VERSION requires Java $JAVA_MAJOR"

ADOPTIUM_URL="https://api.adoptium.net/v3/assets/latest/${JAVA_MAJOR}/hotspot?architecture=x64&image_type=jdk&os=linux&vendor=eclipse"
curl -fsSL --retry 5 "$ADOPTIUM_URL" -o "$WORK/jdk.json"
JDK_RELEASE="$(jq -r '.[0].release_name' "$WORK/jdk.json")"
JDK_LINK="$(jq -r '.[0].binary.package.link' "$WORK/jdk.json")"
JDK_SHA256="$(jq -r '.[0].binary.package.checksum' "$WORK/jdk.json")"
if [ -z "$JDK_LINK" ] || [ "$JDK_LINK" = "null" ]; then
  echo "Temurin JDK $JAVA_MAJOR for Linux x64 not found"
  exit 1
fi
echo "Temurin release: $JDK_RELEASE"

curl -fsSL --retry 5 "$JDK_LINK" -o "$WORK/jdk.tar.gz"
echo "$JDK_SHA256  $WORK/jdk.tar.gz" | sha256sum -c -

JAVA_DIR="/opt/java/temurin-${JAVA_MAJOR}"
rm -rf "$JAVA_DIR"
mkdir -p "$JAVA_DIR"
tar -xzf "$WORK/jdk.tar.gz" -C "$JAVA_DIR" --strip-components=1
ln -sfn "$JAVA_DIR" /opt/java/current
ln -sf /opt/java/current/bin/java /usr/local/bin/java

cat > /etc/profile.d/java.sh <<'PROFILE'
export JAVA_HOME=/opt/java/current
export PATH="$JAVA_HOME/bin:$PATH"
PROFILE

/opt/java/current/bin/java -version

cat > "$WORK/build.env" <<ENV
MC_VERSION=$MC_VERSION
JAVA_MAJOR=$JAVA_MAJOR
JDK_RELEASE=$JDK_RELEASE
ENV
