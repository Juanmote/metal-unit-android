#!/bin/bash
# Compilación local rápida en Docker (VM Linux) manteniendo caché Library/ y Gradle.
# Variables requeridas en entorno: UNITY_EMAIL, UNITY_PASSWORD, MOD_KEYSTORE_B64, MOD_KEYSTORE_PASSWORD
# Opcionales: APK_VERSION (default 1), APK_VERSION_NAME (default 0.2.0), WORK_DIR (default /tmp/metalunit_work)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WORK_DIR="${WORK_DIR:-/tmp/metalunit_work}"
PROJ_DIR="$WORK_DIR/UnityProject"
BUILD_DIR="$WORK_DIR/build"
LOGS_DIR="$WORK_DIR/logs"
APK_VERSION="${APK_VERSION:-1}"
APK_VERSION_NAME="${APK_VERSION_NAME:-0.2.0}"
UNITY_IMAGE="${UNITY_IMAGE:-unityci/editor:ubuntu-2021.3.45f1-android-3}"

mkdir -p "$BUILD_DIR" "$LOGS_DIR" "$PROJ_DIR/Assets/Editor" /tmp/gradle_cache/init.d

# 1. Aplicar parches idempotentes y copiar BuildAndroid.cs
bash "$REPO_DIR/tools/parches.sh" "$PROJ_DIR" "$LOGS_DIR"
cp "$REPO_DIR/tools/BuildAndroid.cs" "$PROJ_DIR/Assets/Editor/BuildAndroid.cs"

# 1b. Si METALUNIT_GENERIC=1, instalar escena Boot + AndroidManifest + actividades Java del launcher; si no, limpiarlas
METALUNIT_GENERIC="${METALUNIT_GENERIC:-0}"
mkdir -p "$PROJ_DIR/Assets/Plugins/Android" "$PROJ_DIR/Assets/Scripts/PortAndroid"
if [ "$METALUNIT_GENERIC" = "1" ]; then
  cp "$REPO_DIR/tools/generica/MetalUnitBoot.cs" "$PROJ_DIR/Assets/Scripts/PortAndroid/MetalUnitBoot.cs"
  cp "$REPO_DIR/tools/generica/AndroidManifest.xml" "$PROJ_DIR/Assets/Plugins/Android/AndroidManifest.xml"
  cp "$REPO_DIR/tools/generica/MetalUnitSetupActivity.java" "$PROJ_DIR/Assets/Plugins/Android/MetalUnitSetupActivity.java"
  cp "$REPO_DIR/tools/generica/MetalUnitObbBuilder.java" "$PROJ_DIR/Assets/Plugins/Android/MetalUnitObbBuilder.java"
  cp "$REPO_DIR/tools/generica/MetalUnitBundle.java" "$PROJ_DIR/Assets/Plugins/Android/MetalUnitBundle.java"
  echo "[MU-LAUNCHER] Archivos del launcher genérico instalados en UnityProject"
else
  rm -f "$PROJ_DIR/Assets/Scripts/PortAndroid/MetalUnitBoot.cs" \
        "$PROJ_DIR/Assets/Plugins/Android/MetalUnitSetupActivity.java" \
        "$PROJ_DIR/Assets/Plugins/Android/MetalUnitObbBuilder.java" \
        "$PROJ_DIR/Assets/Plugins/Android/MetalUnitBundle.java"
  cp "$REPO_DIR/tools/AndroidManifest-full.xml" "$PROJ_DIR/Assets/Plugins/Android/AndroidManifest.xml"
fi

# 2. Preparar keystore temporal dentro de $BUILD_DIR (se borra dentro del contenedor al terminar)
KS_HOST="$BUILD_DIR/release.keystore"
printf "%s" "$MOD_KEYSTORE_B64" | tr -d " \r\n" | base64 -d > "$KS_HOST"
chmod 600 "$KS_HOST"

# 3. Compilar en Docker con caché persistente de Library y Gradle
rm -f "$BUILD_DIR/MetalUnit.apk" "$BUILD_DIR/MetalUnit.main.obb"
docker run --rm \
  -v "$WORK_DIR:/work" \
  -v "$REPO_DIR/tools:/tools:ro" \
  -v "/tmp/gradle_cache:/root/.gradle" \
  -w /work \
  -e UNITY_EMAIL="$UNITY_EMAIL" \
  -e UNITY_PASSWORD="$UNITY_PASSWORD" \
  -e ANDROID_KEYSTORE_PATH="/work/build/release.keystore" \
  -e ANDROID_KEYSTORE_PASS="$MOD_KEYSTORE_PASSWORD" \
  -e ANDROID_KEY_ALIAS="mod" \
  -e APK_VERSION="$APK_VERSION" \
  -e APK_VERSION_NAME="$APK_VERSION_NAME" \
  -e METALUNIT_GENERIC="$METALUNIT_GENERIC" \
  "$UNITY_IMAGE" \
  bash -c '
    cleanup_ks() { rm -f /work/build/release.keystore; }
    trap cleanup_ks EXIT
    export PATH="/opt/unity/Editor/Data/PlaybackEngines/AndroidPlayer/OpenJDK/bin:$PATH"
    bash /tools/unity-run.sh
  '

ls -lh "$BUILD_DIR"/MetalUnit*
