#!/bin/bash
# Se ejecuta dentro del contenedor unityci/editor (mismo sistema que el port de Akane).
# Activa una licencia Unity Personal con la cuenta, compila y devuelve la licencia al final.
# Unity 2018 no trae el cliente de licencias nuevo: entonces se activa a través del editor.
LC=/opt/unity/Editor/Data/Resources/Licensing/Client/Unity.Licensing.Client
mkdir -p /work/logs
A=/work/logs/unity-activate.log

if [ -x "$LC" ] && "$LC" --help 2>&1 | grep -q -- '--include-personal'; then
  echo "Activando con el cliente de licencias" | tee $A
  "$LC" --activate-all --include-personal --username "$UNITY_EMAIL" --password "$UNITY_PASSWORD" >> $A 2>&1
  return_license() {
    unity-editor -batchmode -nographics -quit -returnlicense -username "$UNITY_EMAIL" -password "$UNITY_PASSWORD" \
      -projectPath /work/UnityProject -logFile /work/logs/unity-return.log > /dev/null 2>&1 || true
    grep -iE "return|seat|licen" /work/logs/unity-return.log | tail -15 >> $A; rm -f /work/logs/unity-return.log
  }
else
  echo "Activando a través del editor (Unity sin cliente de licencias nuevo)" | tee $A
  unity-editor -batchmode -nographics -quit -username "$UNITY_EMAIL" -password "$UNITY_PASSWORD" -logFile - >> $A 2>&1
  echo "código de salida de la activación: $?" | tee -a $A
  return_license() { unity-editor -batchmode -nographics -quit -returnlicense -username "$UNITY_EMAIL" -password "$UNITY_PASSWORD" -logFile - >> $A 2>&1 || true; }
fi
trap return_license EXIT

# Resumen de la licencia, sin datos de la cuenta
grep -iE "licen|serial|entitlement|activat|token|error" $A | grep -vi password | sed "s/${UNITY_EMAIL:-@@@}/<email>/g" | head -40 | tee /work/logs/licencia-resumen.txt
ls -la /root/.local/share/unity3d/Unity/ 2>/dev/null | tee -a /work/logs/licencia-resumen.txt
ls -la /root/.local/share/unity3d/Unity/licenses/ 2>/dev/null | tee -a /work/logs/licencia-resumen.txt

unity-editor -batchmode -nographics -projectPath /work/UnityProject -buildTarget Android \
  -accept-apiupdate -executeMethod BuildAndroid.Build -logFile /work/logs/unity-build.log
echo "código de salida de Unity: $?" | tee /work/logs/unity-salida.txt
