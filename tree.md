# Esquema de Codigo Fuente del Proyecto

## Estado
- Version documental: `v0.76-docs`
- Fecha de actualizacion: `2026-05-22`
- Estado: arbol enfocado en codigo fuente y configuracion tecnica.
- Verificacion reciente: corregida compatibilidad SQLite en Android para PRAGMA `journal_mode`/`wal_checkpoint` (uso de `rawQuery` + fallback) y agregado health check de esquema con autorreparación en apertura.

## Regla documental obligatoria
Este archivo siempre debe estar actualizado ante cambios en carpetas o archivos de codigo fuente.

Reglas vigentes:
1. Todo cambio estructural se refleja aqui en el mismo ciclo.
2. Ningun cambio de codigo se considera completo si este arbol queda desfasado.
3. Debe mantenerse sincronizado con `README.md` y `arquitectura.md`.
4. Cada ruta del arbol debe llevar un comentario indicando para que sirve.
5. No se usa bloque `text` para arboles; se usa bloque `ultree`.
6. Este arbol prioriza codigo fuente y archivos tecnicos del proyecto; no lista logs ni artefactos generados.

## Arbol de codigo fuente (`v0.76`)
```ultree
ventas_express/                                                # Raiz del proyecto
├── README.md                                                  # Estado general, reglas documentales y resumen de avance
├── arquitectura.md                                            # Arquitectura, requisitos vigentes y modulos de la APK
├── tree.md                                                    # Estructura de codigo fuente con comentarios por ruta
├── TODOs list.md                                              # Lista priorizada de pendientes restantes
├── database_schema.md                                         # Propuesta de esquema SQLite definitivo
├── .gitignore                                                 # Reglas de exclusión de archivos locales/no versionables
├── pubspec.yaml                                               # Dependencias Flutter: crypto, cryptography, sqflite, path, shared_preferences y mobile_scanner
├── pubspec.lock                                               # Resolucion exacta de dependencias
├── analysis_options.yaml                                      # Reglas de analisis Dart
├── release_build_incident_report_2026-05-22.txt              # Informe local de incidente de build release (ignorado por .gitignore)
├── scripts/                                                   # Scripts operativos y de automatizacion del proyecto
│   ├── build_and_install_apk.sh                               # Compila APK release e instala por ADB en el package de esta app
│   └── run_test_flow.sh                                       # Ejecuta flujo/suite/bloque de pruebas con resumen en consola
├── ventas-express-logo/                                       # Logos PNG usados por la interfaz
│   ├── ventas-express-logo-dark.png                           # Logo horizontal modo claro
│   ├── ventas-express-logo-dark1.png                          # Isotipo para modo claro
│   ├── ventas-express-logo-light.png                          # Logo horizontal modo oscuro
│   └── ventas-express-logo-light1.png                         # Isotipo base actual usado en launcher APK, splash y logo de interfaz
├── android/                                                   # Proyecto Android nativo
│   ├── settings.gradle.kts                                    # Registro de modulos Gradle
│   ├── build.gradle.kts                                       # Build script raiz de Android
│   ├── gradle.properties                                      # Propiedades de Gradle
│   ├── app/build.gradle.kts                                   # Build script del modulo app
│   ├── app/src/main/AndroidManifest.xml                       # Manifest principal Android (CAMERA + backup automático deshabilitado)
│   ├── app/src/debug/AndroidManifest.xml                      # Manifest debug
│   ├── app/src/profile/AndroidManifest.xml                    # Manifest profile
│   ├── app/src/main/kotlin/com/ventasexpress/mobile/ventas_express/MainActivity.kt # Entry point Android y MethodChannel para Android ID
│   └── app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java # Registro generado de plugins
├── lib/                                                       # Codigo fuente Dart de la APK
│   ├── main.dart                                              # Punto de entrada Flutter
│   ├── app/app.dart                                           # MaterialApp raiz con ThemeMode persistente (claro/oscuro)
│   ├── app/startup/app_startup_screen.dart                    # Flujo inicial licencia -> setup admin/login -> home, propagando control de tema
│   ├── app/router/app_router.dart                             # Constantes de rutas internas
│   ├── app/theme/app_theme.dart                               # Tema visual claro/oscuro con paleta adaptada al logo
│   ├── app/home/app_data_controller.dart                      # Estado local persistente (SQLite), creación admin persistida, hashing de password, operaciones y logging de fallos de carga
│   ├── app/home/app_home_screen.dart                          # Home con drawer filtrado, cambio de tema, cierre de sesión, historial y AppBar con icono+texto de marca
│   ├── app/home/app_module.dart                               # Catalogo de modulos y grupos de permisos administrativos/operativos
│   ├── app/home/modules/dashboard_screen.dart                 # Pantalla de inicio con metricas condicionales por estado de caja
│   ├── app/home/modules/operations_panel_screen.dart          # Panel operativo con caja, venta, compra, entregas, divisas y almacenamiento
│   ├── app/home/modules/administrative_panel_screen.dart      # Panel administrativo con empleados, productos, inventario, proveedores, monedas y reportes
│   ├── app/home/modules/cash_screen.dart                      # Pantalla de caja: apertura, cierre simple e ingresos/egresos
│   ├── app/home/modules/pos_screen.dart                       # POS con item modal, scanner barcode, factura modal, pago mixto y vuelto
│   ├── app/home/modules/purchase_screen.dart                  # Compras con proveedor, moneda y cantidades que generan entrega pendiente
│   ├── app/home/modules/deliveries_screen.dart                # Entregas pendientes con cancelacion/aceptacion y destino almacen/tienda
│   ├── app/home/modules/currencies_screen.dart                # Monedas con CRUD, selector de base y tasas de cambio
│   ├── app/home/modules/currency_exchange_screen.dart         # Cambio de divisas entre monedas usando moneda base como puente
│   ├── app/home/modules/storage_management_screen.dart        # Backup, restauracion por ruta y purga para super admin
│   ├── app/home/modules/products_screen.dart                  # Productos con FAB, edicion por tarjeta, eliminacion confirmada y barcode escaneado
│   ├── app/home/modules/inventory_screen.dart                 # Inventario almacen/tienda con edicion de cantidades y transferencias validadas
│   ├── app/home/modules/providers_screen.dart                 # Proveedores con productos asociados y precios de compra/entrega
│   ├── app/home/modules/customers_screen.dart                 # Alta y listado de clientes
│   ├── app/home/modules/employees_screen.dart                 # Empleados con super admin protegido, permisos agrupados y password opcional al editar
│   ├── app/home/modules/reports_screen.dart                   # Reportes con resumen y bitacora de operaciones
│   ├── app/home/modules/license_management_screen.dart        # Gestion y reapertura de pantalla de licencias
│   ├── app/home/modules/module_placeholder_screen.dart        # Base para modulos aun pendientes
│   ├── core/config/.gitkeep                                   # Placeholder de configuracion compartida
│   ├── core/db/.gitkeep                                       # Archivo de mantenimiento del directorio DB
│   ├── core/db/database_helper.dart                           # Helper SQLite: esquema v4, migraciones, backup/restore, PRAGMA WAL compatible y health check autorreparable
│   ├── core/db/sqlite_app_state_repository.dart               # Repositorio SQLite de estado agregado, migracion legacy y checkpoint WAL compatible
│   ├── core/db/repositories/repositories.dart                 # Barrel export de repositorios SQLite
│   ├── core/db/repositories/user_repository.dart              # CRUD de usuarios/trabajadores en SQLite
│   ├── core/db/repositories/currency_repository.dart          # CRUD de monedas y moneda base en SQLite
│   ├── core/db/repositories/product_repository.dart           # CRUD de productos y stock de almacen en SQLite
│   ├── core/db/repositories/provider_repository.dart          # CRUD de proveedores y ofertas en SQLite
│   ├── core/db/repositories/customer_repository.dart          # CRUD de clientes con cifrado y fallback legacy en lectura
│   ├── core/db/repositories/sale_repository.dart              # Persistencia de ventas, items, pagos y recibos
│   ├── core/db/repositories/purchase_repository.dart          # Persistencia de compras y estados de entrega
│   ├── core/db/repositories/cash_repository.dart              # Persistencia de sesiones de caja y movimientos
│   ├── core/db/repositories/currency_exchange_repository.dart # Persistencia de cambios de divisa
│   ├── core/db/repositories/operation_log_repository.dart     # Persistencia de trazas operativas
│   ├── core/db/repositories/app_metadata_repository.dart      # Contadores y metadata tecnica
│   ├── core/device/.gitkeep                                   # Placeholder de utilidades de dispositivo
│   ├── core/device/device_fingerprint_service.dart            # Huella Android local por MethodChannel y SHA-256 para licencias
│   ├── core/encryption/data_encryption_service.dart           # Cifrado AES-256-GCM para datos sensibles locales
│   ├── core/export_import/.gitkeep                            # Placeholder de intercambio offline
│   ├── core/export_import/qsr_export_service.dart             # Exportacion offline de reportes en formato .qsr
│   ├── core/printer/.gitkeep                                  # Placeholder de integracion de impresora
│   ├── core/utils/.gitkeep                                    # Placeholder de utilidades comunes
│   ├── shared/models/.gitkeep                                 # Placeholder de modelos compartidos
│   ├── shared/services/.gitkeep                               # Placeholder de servicios compartidos
│   ├── shared/widgets/.gitkeep                                # Placeholder de widgets compartidos
│   ├── shared/widgets/brand_logo.dart                         # Widget reutilizable de logo de marca
│   ├── shared/widgets/barcode_scanner_screen.dart             # Scanner de codigos de barra con camara que devuelve texto
│   ├── features/auth/.gitkeep                                 # Placeholder raiz modulo auth
│   ├── features/auth/data/services/local_auth_service.dart    # Servicio de autenticacion local contra trabajadores persistidos
│   ├── features/auth/domain/entities/auth_user.dart           # Entidad de usuario autenticado con rol y permisos
│   ├── features/auth/presentation/login_screen.dart           # Login obligatorio y creacion inicial de super admin
│   ├── features/caja/.gitkeep                                 # Placeholder modulo caja dedicado
│   ├── features/clientes/.gitkeep                             # Placeholder modulo clientes dedicado
│   ├── features/compras/.gitkeep                              # Placeholder modulo compras
│   ├── features/configuracion/.gitkeep                        # Placeholder modulo configuracion
│   ├── features/giftcards_wallet/.gitkeep                     # Placeholder modulo gift cards/wallet legacy
│   ├── features/inventario/.gitkeep                           # Placeholder modulo inventario
│   ├── features/pagos/.gitkeep                                # Placeholder modulo pagos
│   ├── features/pos_ventas/.gitkeep                           # Placeholder modulo POS dedicado
│   ├── features/productos_catalogo/.gitkeep                   # Placeholder modulo productos dedicado
│   ├── features/proveedores/.gitkeep                          # Placeholder modulo proveedores
│   ├── features/reportes/.gitkeep                             # Placeholder modulo reportes dedicado
│   ├── features/respaldo_intercambio/.gitkeep                 # Placeholder modulo respaldo/intercambio
│   ├── features/usuarios_empleados/.gitkeep                   # Placeholder modulo usuarios/empleados
│   ├── features/licenciamiento/data/models/license_token_model.dart # Modelo local de token de licencia
│   ├── features/licenciamiento/data/repositories/local_license_repository.dart # Repositorio de licencias con firma, vencimiento y binding
│   ├── features/licenciamiento/data/services/json_license_token_parser.dart # Parser de JSON/base64 VXL y legacy
│   ├── features/licenciamiento/data/services/license_clock_guard.dart # Guardia de reloj legacy/en pruebas
│   ├── features/licenciamiento/data/services/license_signature_verifier.dart # Verificador Ed25519 real y compatibilidad legacy
│   ├── features/licenciamiento/data/services/local_license_store.dart # Persistencia local de licencia activa y reloj confiable
│   ├── features/licenciamiento/domain/entities/license_token.dart # Entidad dominio de licencia
│   ├── features/licenciamiento/domain/entities/license_validation_result.dart # Resultado de validacion de licencia
│   ├── features/licenciamiento/domain/repositories/license_repository.dart # Contrato de repositorio de licencia
│   ├── features/licenciamiento/domain/services/license_token_parser.dart # Contrato de parser de licencia
│   ├── features/licenciamiento/domain/usecases/activate_pasted_license_use_case.dart # Activacion por texto pegado
│   ├── features/licenciamiento/domain/usecases/validate_active_license_use_case.dart # Validacion de licencia activa
│   ├── features/licenciamiento/domain/value_objects/license_status.dart # Estados tipados de licencia
│   ├── features/licenciamiento/presentation/license_gate_screen.dart # Pantalla de activacion con huella de dispositivo copiable
│   └── features/licenciamiento/presentation/widgets/license_state_card.dart # Tarjeta visual del estado de licencia
├── test/                                                      # Pruebas Dart/Flutter
│   ├── app_smoke_test.dart                                    # Prueba de arranque con MethodChannel de dispositivo mockeado
│   ├── currency_base_conversion_test.dart                     # Prueba de conversion de precios y tasas al cambiar moneda base
│   ├── license_parser_test.dart                               # Pruebas de parseo de licencias JSON/VXL/legacy
│   ├── license_signature_verifier_test.dart                   # Pruebas Ed25519 real y compatibilidad legacy
│   ├── local_auth_password_hash_test.dart                     # Prueba de hashing/autenticacion de contraseñas locales
│   ├── models_and_utils_block1_test.dart                      # Lotes 1 a 9 (48 pruebas) del bloque modelos/utilidades completado
│   ├── app_data_controller_currency_block1_test.dart          # Bloque completo (13 pruebas) de AppDataController: monedas y conversion
│   ├── app_data_controller_products_inventory_block1_test.dart # Bloque completo (10 pruebas) de AppDataController: productos e inventario
│   ├── app_data_controller_customers_block1_test.dart         # Bloque completo (6 pruebas) de AppDataController: clientes
│   ├── app_data_controller_providers_block1_test.dart         # Bloque completo (4 pruebas) de AppDataController: proveedores
│   ├── app_data_controller_workers_auth_block1_test.dart      # Bloque completo (12 pruebas) de AppDataController: trabajadores y auth
│   ├── app_data_controller_cash_block1_test.dart              # Bloque completo (6 pruebas) del bloque AppDataController: caja
│   ├── app_data_controller_sales_block1_test.dart             # Bloque completo (8 pruebas) del bloque AppDataController: ventas
│   ├── app_data_controller_purchases_deliveries_block1_test.dart # Bloque completo (5 pruebas) de AppDataController: compras y entregas
│   ├── app_data_controller_backup_restore_purge_block1_test.dart # Bloque completo (8 pruebas) de AppDataController: backup/restore/purga
│   ├── app_data_controller_json_serialization_block1_test.dart # Bloque completo (19 pruebas) del bloque AppDataController: serializacion JSON
│   ├── repositories_sqlite_block1_test.dart                  # Bloque de pruebas de repositorios SQLite
│   ├── database_helper_block1_test.dart                       # Pruebas de DatabaseHelper (schema, backup/restore/migraciones)
│   ├── data_encryption_auth_qsr_test.dart                     # Pruebas de cifrado local, AuthUser y exportacion QSR
│   ├── license_clock_and_device_test.dart                     # Pruebas de watermark de reloj y huella de dispositivo
│   ├── app_data_controller_flows_persistence_edge_test.dart   # Pruebas de flujos operativos, persistencia y edge cases
│   ├── non_functional_and_ui_placeholder_test.dart            # Smoke/backlog UI y no-funcionales (incluye casos manuales/plataforma)
└── integration_test/                                          # Carpeta de pruebas de integracion pendiente de casos
```

## Historial documental
- `v0.1-docs` a `v0.36-docs` (2026-05-13 a 2026-05-20): historial previo.
- `v0.37-docs` (2026-05-20): modulo solicitado retirado, licencias Ed25519 reales agregadas, contraseñas hasheadas, `TODOs list.md` y `database_schema.md` creados.
- `v0.38-docs` (2026-05-21): agregado `test/models_and_utils_block1_test.dart` con las primeras 5 pruebas del bloque de modelos/utilidades y TODO actualizado.
- `v0.39-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al segundo lote (10 pruebas acumuladas) y TODO actualizado.
- `v0.40-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al tercer lote (15 pruebas acumuladas), con cobertura de serializacion legacy/nueva en `StockCountDifference`.
- `v0.41-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al cuarto lote (20 pruebas acumuladas), cubriendo modelos de caja/divisas/logs.
- `v0.42-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al quinto lote (25 pruebas acumuladas) y ajuste de `WorkerItem.copyWith` + normalizacion de permisos en minusculas.
- `v0.43-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al sexto lote (30 pruebas acumuladas) con foco en normalizadores privados y seguridad de hash.
- `v0.44-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al septimo lote (35 pruebas acumuladas), incluyendo notas opcionales y validacion de rangos diarios en purga.
- `v0.45-docs` (2026-05-21): ampliado `test/models_and_utils_block1_test.dart` al octavo lote (40 pruebas acumuladas), removiendo GiftCardRecord del plan y cubriendo helpers de reemplazo/parsing interno.
- `v0.46-docs` (2026-05-21): completado el noveno lote con los 8 items finales de parseo/receipt y cerrado el bloque de modelos/utilidades.
- `v0.47-docs` (2026-05-21): agregado `scripts/run_test_flow.sh` para automatizar ejecucion del flujo de pruebas con salida resumida en consola.
- `v0.48-docs` (2026-05-21): agregado `test/app_data_controller_currency_block1_test.dart` con el primer lote de 5 pruebas del siguiente bloque y actualizado el script de flujo para incluirlo.
- `v0.49-docs` (2026-05-21): ampliado `test/app_data_controller_currency_block1_test.dart` con el segundo lote de 5 pruebas y actualizado el checklist del bloque de monedas en `TODOs list.md`.
- `v0.50-docs` (2026-05-21): completado el bloque de monedas con 3 pruebas adicionales y creado `test/app_data_controller_products_inventory_block1_test.dart` con 2 pruebas iniciales del siguiente bloque.
- `v0.51-docs` (2026-05-21): ampliado `test/app_data_controller_products_inventory_block1_test.dart` para completar las primeras 5 pruebas del bloque de productos/inventario y actualizado `TODOs list.md`.
- `v0.52-docs` (2026-05-21): completado el bloque de productos/inventario con 10 pruebas y agregado `test/app_data_controller_customers_block1_test.dart` con las primeras 5 pruebas del bloque de clientes.
- `v0.53-docs` (2026-05-21): completado el bloque de clientes, completado el bloque de proveedores y agregado `test/app_data_controller_workers_auth_block1_test.dart` con el primer lote de trabajadores/auth.
- `v0.54-docs` (2026-05-21): ampliado `test/app_data_controller_workers_auth_block1_test.dart` con el segundo lote de 5 pruebas y actualizado el checklist correspondiente en `TODOs list.md`.
- `v0.55-docs` (2026-05-21): completado el bloque de trabajadores/auth y agregado `test/app_data_controller_cash_block1_test.dart` con las primeras 3 pruebas del bloque de caja.
- `v0.56-docs` (2026-05-21): completado el bloque de caja y agregado `test/app_data_controller_sales_block1_test.dart` con las primeras 2 pruebas del bloque de ventas.

- `v0.58-docs` (2026-05-21): ampliado `test/app_data_controller_sales_block1_test.dart` con 5 pruebas adicionales (cash mode, montos explícitos y getters de ventas/total/recibos).

- `v0.58-docs` (2026-05-21): completado el bloque de ventas y agregado `test/app_data_controller_purchases_deliveries_block1_test.dart` con las primeras 4 pruebas del bloque de compras/entregas.

- `v0.60-docs` (2026-05-21): completado `test/app_data_controller_backup_restore_purge_block1_test.dart` con las 3 pruebas restantes del bloque (8/8) y actualizado checklist en `TODOs list.md`.

- `v0.61-docs` (2026-05-21): iniciado `test/app_data_controller_json_serialization_block1_test.dart` con el primer lote (5/19) del bloque de serializacion JSON; script y checklist actualizados.

- `v0.62-docs` (2026-05-21): ampliado `test/app_data_controller_json_serialization_block1_test.dart` con el segundo lote (10/19) del bloque de serializacion JSON y checklist actualizado.

- `v0.63-docs` (2026-05-21): ampliado `test/app_data_controller_json_serialization_block1_test.dart` con el tercer lote (15/19) del bloque de serializacion JSON y checklist actualizado.

- `v0.64-docs` (2026-05-21): completado `test/app_data_controller_json_serialization_block1_test.dart` con los 4 items finales (19/19) y cierre del bloque de serializacion JSON en checklist.

- `v0.72-docs` (2026-05-22): creada carpeta raiz `scripts/`, movido `scripts/run_test_flow.sh` desde `test/scripts/` y eliminada la carpeta legacy.

- `v0.72-docs` (2026-05-22): eliminado `scripts/build_release_apk.sh`, creado informe `release_build_incident_report_2026-05-22.txt` y agregado a `.gitignore`.

- `v0.72-docs` (2026-05-22): actualizado branding visual para usar `ventas-express-logo-light1.png` en launcher Android, splash y `BrandLogo` de la interfaz.

- `v0.72-docs` (2026-05-22): agregado `scripts/build_and_install_apk.sh` para compilar release e instalar la APK por ADB.

- `v0.72-docs` (2026-05-22): corregida persistencia de admin inicial, agregado cambio de tema claro/oscuro en Drawer y actualizado branding in-app con título bajo el logo.

- `v0.72-docs` (2026-05-22): deshabilitado backup automático Android para evitar restauración inesperada de datos persistidos tras reinstalar.
