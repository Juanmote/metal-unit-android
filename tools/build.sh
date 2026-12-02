#!/bin/bash
# Parches + firma + licencia + compilación con Unity + publicación en GitLab (Package Registry y Release).
# Lo usa la CI de CircleCI (dentro de la imagen unityci/editor). Se ejecuta desde la carpeta del repo,
# que debe estar en /work. Variables: UNITY_EMAIL, UNITY_PASSWORD, MOD_KEYSTORE_B64, MOD_KEYSTORE_PASSWORD
# (+ MOD_KEY_ALIAS), GITLAB_TOKEN (token del proyecto con permiso api), APK_VERSION, APK_VERSION_NAME, COMMIT_SHA.
set -u
GITLAB_PROJECT="${GITLAB_PROJECT:-89406492}"
API="https://gitlab.com/api/v4/projects/$GITLAB_PROJECT"
PKG="$API/packages/generic/metal-unit-android"

bash tools/parches.sh UnityProject "$PWD/logs" 2>&1 | tee logs/parches.txt
mkdir -p UnityProject/Assets/Editor build
cp tools/BuildAndroid.cs UnityProject/Assets/Editor/BuildAndroid.cs

# Firma (nunca se muestran las contraseñas)
KT=""; for k in $(find /opt/unity -type f -name keytool 2>/dev/null); do "$k" -help > /dev/null 2>&1 && { KT="$k"; break; }; done
printf "%s" "$MOD_KEYSTORE_B64" | tr -d " \r\n" | base64 -d > build/release.keystore
export ANDROID_KEYSTORE_PASS="$MOD_KEYSTORE_PASSWORD" ANDROID_KEYSTORE_PATH=/work/build/release.keystore
export ANDROID_KEY_ALIAS="${MOD_KEY_ALIAS:-$("$KT" -list -keystore build/release.keystore -storepass "$ANDROID_KEYSTORE_PASS" 2>/dev/null | grep -i PrivateKeyEntry | head -1 | cut -d, -f1)}"
export ANDROID_KEY_ALIAS="${ANDROID_KEY_ALIAS:-mod}"
echo "firmada con tu clave MOD (alias $ANDROID_KEY_ALIAS)" | tee logs/firma.txt

# Unity (activa la licencia, compila y la devuelve). Cada 5 min escribe algo para que se vea que sigue vivo.
( while sleep 300; do echo "Unity sigue trabajando... $(date +%H:%M) | disco: $(df -h / | tail -1 | awk '{print $4}') libres"; done ) &
LATIDO=$!
bash tools/unity-run.sh || true
kill $LATIDO 2>/dev/null
rm -f build/release.keystore

# Resumen (sin datos de la cuenta)
grep -E "error CS|Compilation failed|\[MU\]|\[MU-ERR\]|BuildFailedException|Error building|TypeLoadException|Shader error|Scripts have compiler errors|Caught fatal signal" logs/unity-build.log | sort | uniq -c | sort -rn | head -400 > logs/errores.txt || true
grep -oE "error CS[0-9]+" logs/unity-build.log | sort | uniq -c | sort -rn > logs/errores-tipos.txt || true
tail -c 3000000 logs/unity-build.log > logs/unity-build-tail.log || true
grep -v -i password logs/unity-activate.log | sed "s/${UNITY_EMAIL:-@@@}/<email>/g" | tail -150 > logs/licencia.txt || true
rm -f logs/unity-build.log logs/unity-activate.log
df -h / | tail -1 | tee -a logs/disco.txt
cat logs/licencia-resumen.txt 2>/dev/null | head -10
head -80 logs/errores.txt
[ -f build/MetalUnit.apk ] || { echo "No se ha generado la APK"; exit 1; }
ls -la build/MetalUnit.apk

# Publicación en GitLab
[ -n "${GITLAB_TOKEN:-}" ] || { echo "Falta GITLAB_TOKEN: la APK no se publica"; exit 1; }
F="MetalUnit-v$APK_VERSION_NAME-$APK_VERSION.apk"; V="$APK_VERSION_NAME-$APK_VERSION"; TAG="v$APK_VERSION_NAME-$APK_VERSION"
CODE=$(curl -s --retry 3 -o logs/subida.txt -w "%{http_code}" --header "PRIVATE-TOKEN: $GITLAB_TOKEN" --upload-file build/MetalUnit.apk "$PKG/$V/$F")
echo "Subida al Package Registry: HTTP $CODE"; case "$CODE" in 2*) ;; *) cat logs/subida.txt; exit 1 ;; esac
curl -s --retry 3 -o logs/release.txt -w "Release: HTTP %{http_code}\n" --header "PRIVATE-TOKEN: $GITLAB_TOKEN" --header "Content-Type: application/json" -X POST "$API/releases" \
  --data "{\"tag_name\":\"$TAG\",\"ref\":\"$COMMIT_SHA\",\"name\":\"Metal Unit Android $APK_VERSION_NAME (compilación $APK_VERSION, prueba)\",\"description\":\"APK arm64 de prueba (Unity 2021.3, CircleCI), firmada con tu clave MOD. Commit ${COMMIT_SHA:0:8}.\",\"assets\":{\"links\":[{\"name\":\"$F\",\"url\":\"$PKG/$V/$F\",\"link_type\":\"package\"}]}}"
grep -q '"tag_name"' logs/release.txt && echo "Release $TAG publicada" || cat logs/release.txt
