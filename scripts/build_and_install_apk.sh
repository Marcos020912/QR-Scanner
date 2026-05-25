#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PACKAGE_ID="com.ventasexpress.mobile.ventas_express"
APK_PATH="$ROOT_DIR/build/app/outputs/flutter-apk/app-release.apk"

cd "$ROOT_DIR"

require_cmd() {
  local cmd="$1"
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "[ERROR] No se encontro el comando requerido: $cmd"
    exit 127
  fi
}

echo "=============================================="
echo "Ventas Express - Build + Install APK (release)"
echo "Proyecto: $ROOT_DIR"
echo "Package objetivo: $PACKAGE_ID"
echo "=============================================="

require_cmd flutter
require_cmd adb

if [[ ! -f "$ROOT_DIR/android/key.properties" ]]; then
  echo "[ERROR] Falta android/key.properties para firmar release."
  echo "Crea ese archivo antes de ejecutar este script."
  exit 1
fi

echo "[RUN] flutter pub get"
flutter pub get

echo "[RUN] flutter build apk --release"
flutter build apk --release

if [[ ! -f "$APK_PATH" ]]; then
  echo "[ERROR] No se encontro el APK en la ruta esperada:"
  echo "        $APK_PATH"
  exit 1
fi

if ! adb get-state >/dev/null 2>&1; then
  echo "[ERROR] No hay dispositivo ADB disponible."
  echo "Conecta/inicia un dispositivo y vuelve a ejecutar."
  exit 1
fi

echo "[RUN] adb install -r \"$APK_PATH\""
if adb install -r "$APK_PATH"; then
  echo "[OK] APK instalado correctamente."
  exit 0
fi

echo "[WARN] Fallo la instalacion directa."
echo "Si fue por conflicto de firma, ejecuta manualmente:"
echo "  adb uninstall $PACKAGE_ID"
echo "  adb install -r \"$APK_PATH\""
echo "Esto solo afecta al package $PACKAGE_ID."
exit 1
