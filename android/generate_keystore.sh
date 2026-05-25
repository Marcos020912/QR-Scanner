#!/bin/bash
# Genera un keystore de produccion para firmar releases de Ventas Express.
#
# Uso:
#   ./generate_keystore.sh
#
# Se te pedira:
#   - Contrasena del keystore
#   - Contrasena de la clave (puede ser la misma)
#   - Datos del certificado (nombre, organizacion, etc.)
#
# El keystore se guarda en android/app/upload-keystore.jks
# El archivo key.properties se genera en android/key.properties
#
# IMPORTANTE: Nunca compartas el keystore ni key.properties.
# Ambos estan en .gitignore.

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
KEYSTORE_PATH="$SCRIPT_DIR/app/upload-keystore.jks"
PROPS_PATH="$SCRIPT_DIR/key.properties"

if [ -f "$KEYSTORE_PATH" ]; then
    echo "ERROR: El keystore ya existe en $KEYSTORE_PATH"
    echo "Si necesitas regenerarlo, elimina el archivo existente primero."
    exit 1
fi

if [ -f "$PROPS_PATH" ]; then
    echo "ERROR: key.properties ya existe en $PROPS_PATH"
    echo "Si necesitas regenerarlo, elimina el archivo existente primero."
    exit 1
fi

echo "=== Generando keystore de produccion para Ventas Express ==="
echo ""

keytool -genkey -v \
    -keystore "$KEYSTORE_PATH" \
    -alias upload \
    -keyalg RSA \
    -keysize 2048 \
    -validity 10000 \
    -deststoretype pkcs12

echo ""
echo "=== Keystore generado exitosamente ==="
echo ""

read -sp "Ingresa la contrasena del keystore: " STORE_PASSWORD
echo ""
read -sp "Ingresa la contrasena de la clave (Enter si es la misma): " KEY_PASSWORD
echo ""

if [ -z "$KEY_PASSWORD" ]; then
    KEY_PASSWORD="$STORE_PASSWORD"
fi

cat > "$PROPS_PATH" << EOF
storePassword=$STORE_PASSWORD
keyPassword=$KEY_PASSWORD
keyAlias=upload
storeFile=app/upload-keystore.jks
EOF

chmod 600 "$PROPS_PATH"

echo ""
echo "=== key.properties generado en $PROPS_PATH ==="
echo ""
echo "Proximos pasos:"
echo "  1. Haz una copia de seguridad del keystore en un lugar seguro"
echo "  2. Ejuta: flutter build apk --release"
echo ""
echo "ADVERTENCIA: Si pierdes el keystore, NO podras actualizar la app en Play Store."
