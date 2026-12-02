#!/bin/bash
# Rip del juego: une game/*.7z.*, reconstruye el proyecto Unity con AssetRipper y lo deja en ./UnityProject.
# Lo usan la CI de GitLab y la de CircleCI. Se ejecuta desde la carpeta del repo. Informes en ./logs.
set -e
ASSETRIPPER_URL="${ASSETRIPPER_URL:-https://github.com/AssetRipper/AssetRipper/releases/download/2.0.0/AssetRipper_linux_x64.tar.xz}"
export DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
R="$PWD"
mkdir -p logs
for n in UNITY_EMAIL UNITY_PASSWORD MOD_KEYSTORE_B64 MOD_KEYSTORE_PASSWORD MOD_KEY_ALIAS GITLAB_TOKEN; do
  v="${!n:-}"; if [ -n "$v" ]; then echo "variable $n: sí (${#v} caracteres)"; else echo "variable $n: NO"; fi
done | tee logs/variables.txt
df -h / | tail -1 | tee logs/disco.txt
{ free -g | head -2; nproc; } > logs/memoria.txt 2>&1 || true; cat logs/memoria.txt
apt-get update -qq > /dev/null && apt-get install -y -qq p7zip-full xz-utils curl ca-certificates > /dev/null
P1=$(ls game/*.7z.001 | head -1); echo "Juego ${P1%.001}.*"
cat $(ls "${P1%.001}".[0-9][0-9][0-9] | sort) > /tmp/mu.7z && 7z x -y -o/tmp/juego /tmp/mu.7z > /dev/null && rm /tmp/mu.7z
rm -rf game
DATA=$(find /tmp/juego -type d -name MetalUnit_Data | head -1); echo "$DATA"
[ -n "$DATA" ] || { echo "No se encuentra MetalUnit_Data dentro del 7z" | tee logs/errores.txt; exit 1; }
GAME_DIR=$(dirname "$DATA"); rm -rf "$GAME_DIR/MonoBleedingEdge"
mkdir -p /tmp/ar && curl -sSL "$ASSETRIPPER_URL" | tar -xJ -C /tmp/ar && chmod +x /tmp/ar/AssetRipper.GUI.Free
(cd /tmp/ar && ./AssetRipper.GUI.Free --port 8888 --headless > "$R/logs/assetripper-stdout.log" 2>&1 &)
for i in $(seq 1 60); do curl -s -o /dev/null http://127.0.0.1:8888/ && break; sleep 2; done
curl -s -o /dev/null http://127.0.0.1:8888/ || { tail -50 logs/assetripper-stdout.log; exit 1; }
curl -sS -X POST --data-urlencode "Path=$GAME_DIR" http://127.0.0.1:8888/LoadFolder -o /dev/null -w 'carga %{http_code}\n' --max-time 3600 | tee logs/rip.txt
curl -sS -X POST --data-urlencode "Path=$R/out" http://127.0.0.1:8888/Export/UnityProject -o /dev/null -w 'exportación %{http_code}\n' --max-time 3600 | tee -a logs/rip.txt
pkill -f AssetRipper.GUI.Free || true
rm -rf /tmp/juego /tmp/ar
mv out/ExportedProject UnityProject && rm -rf out
cat UnityProject/ProjectSettings/ProjectVersion.txt | tee logs/version.txt
du -sh UnityProject | tee logs/size.txt
df -h / | tail -1 | tee -a logs/disco.txt
