#!/usr/bin/env bash
set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

TEST_FILES=(
  "test/models_and_utils_block1_test.dart"
  "test/app_data_controller_currency_block1_test.dart"
  "test/app_data_controller_products_inventory_block1_test.dart"
  "test/app_data_controller_customers_block1_test.dart"
  "test/app_data_controller_providers_block1_test.dart"
  "test/app_data_controller_workers_auth_block1_test.dart"
  "test/app_data_controller_cash_block1_test.dart"
  "test/app_data_controller_sales_block1_test.dart"
  "test/app_data_controller_purchases_deliveries_block1_test.dart"
  "test/app_data_controller_backup_restore_purge_block1_test.dart"
  "test/app_data_controller_json_serialization_block1_test.dart"
  "test/non_functional_and_ui_placeholder_test.dart"
  "test/app_data_controller_flows_persistence_edge_test.dart"
  "test/license_clock_and_device_test.dart"
  "test/data_encryption_auth_qsr_test.dart"
  "test/database_helper_block1_test.dart"
  "test/repositories_sqlite_block1_test.dart"
  "test/local_auth_password_hash_test.dart"
  "test/currency_base_conversion_test.dart"
  "test/license_parser_test.dart"
  "test/license_signature_verifier_test.dart"
  "test/app_smoke_test.dart"
)

MODE="flow"
if [[ "${1:-}" == "--all" ]]; then
  MODE="all"
elif [[ "${1:-}" == "--block-models" ]]; then
  MODE="block"
fi

if ! command -v flutter >/dev/null 2>&1; then
  echo "[ERROR] flutter no esta disponible en PATH"
  exit 127
fi

START_TS="$(date '+%Y-%m-%d %H:%M:%S')"
echo "=============================================="
echo "Ventas Express - Ejecucion automatizada de tests"
echo "Inicio: $START_TS"
echo "Modo: $MODE"
echo "Proyecto: $ROOT_DIR"
echo "=============================================="

if [[ "$MODE" == "all" ]]; then
  echo "\n[RUN] flutter test"
  if flutter test; then
    END_TS="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "\n[OK] Suite completa exitosa"
    echo "Fin: $END_TS"
    exit 0
  else
    END_TS="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "\n[FAIL] Suite completa con errores"
    echo "Fin: $END_TS"
    exit 1
  fi
fi

if [[ "$MODE" == "block" ]]; then
  echo "\n[RUN] flutter test test/models_and_utils_block1_test.dart"
  if flutter test test/models_and_utils_block1_test.dart; then
    END_TS="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "\n[OK] Bloque modelos/utilidades exitoso"
    echo "Fin: $END_TS"
    exit 0
  else
    END_TS="$(date '+%Y-%m-%d %H:%M:%S')"
    echo "\n[FAIL] Bloque modelos/utilidades con errores"
    echo "Fin: $END_TS"
    exit 1
  fi
fi

PASSED=0
FAILED=0

for test_file in "${TEST_FILES[@]}"; do
  echo "\n----------------------------------------------"
  echo "[RUN] flutter test $test_file"
  echo "----------------------------------------------"

  if flutter test "$test_file"; then
    echo "[OK] $test_file"
    PASSED=$((PASSED + 1))
  else
    echo "[FAIL] $test_file"
    FAILED=$((FAILED + 1))
  fi
done

END_TS="$(date '+%Y-%m-%d %H:%M:%S')"
echo "\n=============================================="
echo "Resumen flujo de pruebas"
echo "Inicio: $START_TS"
echo "Fin: $END_TS"
echo "Archivos OK: $PASSED"
echo "Archivos FAIL: $FAILED"
echo "=============================================="

if [[ "$FAILED" -gt 0 ]]; then
  exit 1
fi

exit 0
