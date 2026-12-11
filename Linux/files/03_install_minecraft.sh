#!/bin/bash
set -euo pipefail

WORK=/tmp/minecraft-build
MC_DIR=/opt/minecraft
. "$WORK/build.env"

SERVER_URL="$(jq -r '.downloads.server.url'  "$WORK/version.json")"
SERVER_SHA1="$(jq -r '.downloads.server.sha1' "$WORK/version.json")"

if ! id minecraft >/dev/null 2>&1; then
  NOLOGIN="$(command -v nologin || echo /bin/false)"
  useradd --system --user-group --home-dir "$MC_DIR" --shell "$NOLOGIN" minecraft
fi
install -d -o minecraft -g minecraft -m 0750 "$MC_DIR"

curl -fsSL --retry 5 "$SERVER_URL" -o "$MC_DIR/server.jar"
echo "$SERVER_SHA1  $MC_DIR/server.jar" | sha1sum -c -

echo "eula=true" > "$MC_DIR/eula.txt"

cat > "$MC_DIR/server.properties" <<'PROPS'
server-port=25565
motd=Minecraft server built by Packer
max-players=10
online-mode=true
view-distance=8
simulation-distance=8
PROPS

cat > "$MC_DIR/VERSION" <<VER
MINECRAFT_VERSION=$MC_VERSION
JAVA_VERSION=$JDK_RELEASE
VER

cat > /usr/local/bin/minecraft-server <<'START'
#!/bin/bash
cd /opt/minecraft
exec /opt/java/current/bin/java -Xms512M -XX:MaxRAMPercentage=50.0 -jar server.jar nogui
START
chmod 0755 /usr/local/bin/minecraft-server

chown -R minecraft:minecraft "$MC_DIR"
ls -la "$MC_DIR"
