# Ventas Express

## Estado del proyecto
- Fase: desarrollo activo de APK Flutter Android offline.
- Version documental: `v0.76-docs`.
- Fecha de actualizacion: `2026-05-22`.
- Validacion tecnica actual: `flutter test` ejecutado en suite completa con resultado `EXIT:0`.

## Documentos obligatorios del proyecto
- [`README.md`](./README.md): estado general, reglas documentales y avance.
- [`arquitectura.md`](./arquitectura.md): arquitectura, requisitos vigentes y funcionalidades por modulo.
- [`tree.md`](./tree.md): estructura de carpetas/archivos de codigo fuente en bloque `ultree`.

## Regla obligatoria de mantenimiento documental
Estos tres archivos (`README.md`, `arquitectura.md`, `tree.md`) siempre deben estar actualizados.

Reglas vigentes:
1. Cada cambio tecnico o funcional debe reflejarse en estos tres archivos en el mismo ciclo.
2. Ningun cambio se considera completo si la documentacion queda desfasada.
3. Ante cambios estructurales o funcionales, se actualiza tambien `tree.md` y `arquitectura.md`.
4. En `tree.md`, cada ruta del arbol debe llevar comentario de su proposito.
5. En `tree.md`, los arboles deben escribirse en bloque `ultree` y no en bloque `text`.

## Alcance del sistema
- APK Android con Flutter.
- Operacion 100% offline.
- Sin backend.
- Sin tienda online.
- Solo operaciones de tiendas fisicas.
- Intercambio de informacion entre dispositivos por exportacion/importacion de archivo offline.

## Cambios recientes (`v0.76-docs`)
- Actualizado el header principal de la app: ahora muestra el icono de la marca con el texto `Ventas Express` en la barra superior (`AppBar`).
- Blindaje de SQLite: agregado health check de esquema en apertura (`_ensureSchemaHealth`) para detectar tablas críticas faltantes y autorreparar ejecutando `_createSchema`.
- Agregado logging explícito en `AppDataController._loadPersistedState` para mostrar en `adb logcat` el error real de carga/persistencia SQLite (incluye stack trace).
- Corregida apertura de SQLite en Android (ROMs donde falla `PRAGMA journal_mode = WAL` con `execute`): ahora se usa `rawQuery` con fallback seguro en `DatabaseHelper`.
- Corregida compatibilidad de checkpoint WAL para backups (`PRAGMA wal_checkpoint(FULL)`) usando `rawQuery` con fallback en `DatabaseHelper` y `SQLiteAppStateRepository`.
- Resultado esperado del fix: ya no debe fallar la apertura de DB con el error `Queries can be performed using SQLiteDatabase query or rawQuery methods only.` ni quedarse sin crear tablas.
- Deshabilitado backup/restauración automática Android en `AndroidManifest.xml` (`allowBackup=false`, `fullBackupContent=false`) para evitar rehidratación inesperada de datos (ej. admin previo) tras reinstalar.
- Verificado que no hay mock ni seed de admin en runtime; el setup solo aparece si `hasAdmin` es falso.
- Corregido flujo de creación inicial de admin para persistir en SQLite de forma confirmada (`createInitialAdminPersisted`) y evitar que vuelva a pedir crear admin al reiniciar/cerrar sesión.
- Agregado cambio de tema (claro/oscuro) en el Drawer, encima de `Cerrar sesión`, con persistencia local del modo.
- Mejorado tema oscuro con paleta apta para el logo y fondos oscuros consistentes en app bar/drawer/cards.
- Agregado nombre `Ventas Express` debajo del logo en pantallas de acceso (login y licencia) usando `BrandLogo(showAppName: true)`.
- Endurecida carga de clientes para compatibilidad legacy: si falla descifrado del teléfono, se mantiene valor legacy en vez de romper carga completa.
- Agregado `scripts/build_and_install_apk.sh` para automatizar compilacion release e instalacion por ADB del package `com.ventasexpress.mobile.ventas_express`.
- Reemplazado el icono launcher Android (`mipmap-*/ic_launcher.png`) usando `ventas-express-logo/ventas-express-logo-light1.png`.
- Reemplazado el logo del splash Android (`drawable*/splash_logo.png`) usando `ventas-express-logo-light1.png`.
- Actualizado `BrandLogo` para usar `ventas-express-logo/ventas-express-logo-light1.png` en toda la interfaz.
- Eliminado `scripts/build_release_apk.sh` por solicitud del usuario.
- Creado `release_build_incident_report_2026-05-22.txt` con el informe técnico del error de build y del 403 en `flutter pub get`.
- Agregado `release_build_incident_report_2026-05-22.txt` al `.gitignore`.
- Creada carpeta raiz `scripts/` para centralizar automatizaciones del proyecto.
- Movido y ajustado `test/scripts/run_test_flow.sh` a `scripts/run_test_flow.sh`.
- Eliminada carpeta legacy `test/scripts/`.
- Corregida la carga inicial desde SQLite en `_loadPersistedState()` para primer arranque sin flag de migracion.
- Endurecida la limpieza de sidecars SQLite en pruebas (`-wal`, `-shm`, `-journal`) para evitar `PathNotFoundException`.
- Esquema SQLite elevado a version `4` y columna `currency_exchanges.affects_cash` asegurada en creacion y migracion.
- Corregidos repositorios con errores de integridad/restricciones:
  - `PurchaseRepository.updateStatus()` ya conserva `deliveries.created_at`.
  - `ProductRepository.delete()` elimina dependencias hijas antes del producto.
  - `SaleRepository.insertSale()` normaliza `customer_id` inexistente a `null`.
  - `OperationLogRepository.insert()` normaliza `created_by_user_id` inexistente a `null`.
- Ajustado `AppDataController`:
  - `addCustomer`/`updateCustomer` normalizan telefono vacio a `-`.
  - Ventas y recibos nuevos se insertan al inicio de la lista en memoria.
- Suite completa de pruebas re-ejecutada con resultado exitoso (`EXIT:0`).
- Retirado el modulo solicitado de navegacion, permisos, codigo fuente, requisitos y documentacion vigente.
- Implementada verificacion real de licencias `Ed25519` con clave publica.
- Agregada huella local del dispositivo Android mediante `MethodChannel` para validar `device_binding`.
- La pantalla de activacion muestra la huella del dispositivo y permite copiarla.
- La firma legacy HMAC queda solo como compatibilidad temporal para licencias antiguas.
- Las contraseñas locales de usuarios/trabajadores se guardan como hash `PBKDF2-HMAC-SHA256` con salt aleatorio.
- El formulario de editar trabajador ya no muestra ni precarga la contraseña existente; permite dejarla vacia para conservarla.
- Creado [`TODOs list.md`](./TODOs%20list.md) con pendientes restantes.
- Creado [`database_schema.md`](./database_schema.md) con propuesta de esquema SQLite.
- Añadidas pruebas indirectas para funciones privadas de normalizacion/seguridad (`_constantTimeEquals`, `_normalizeBase64Url`, `_normalizeCurrencyCode`, `_normalizeUsername`, `_normalizeOptionalBarcode`).
- El item de prueba `GiftCardRecord` fue removido del TODO al no existir ya ese modelo en el codigo activo.
- Añadidas pruebas de utilidades internas de restauracion/purga para `_removeWhereCount`, `_replaceList`, `_replaceMapInt`, `_asList` y `_asMap`.
- Cerrado el bloque de pruebas de modelos/utilidades al completar los 8 items finales (`_as*` y `_receiptNumberFromSaleId`).
- Bloque `Modelos y utilidades` completado: 48 pruebas implementadas en `test/models_and_utils_block1_test.dart` (9 lotes; item `GiftCardRecord` retirado del plan).
- Agregado `scripts/run_test_flow.sh` para automatizar ejecucion de pruebas con resumen en consola (`--all`, `--block-models`, o flujo por archivos).
- Iniciado el siguiente bloque de pruebas con el primer lote (5 casos) en `test/app_data_controller_currency_block1_test.dart` para `AppDataController: Monedas y conversion`.
- Marcadas como completadas en `TODOs list.md` las 5 pruebas: `addCurrency`, `updateCurrency`, `deleteCurrency`, `setBaseCurrency` y `convertCurrency`.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo en el flujo automatizado.
- Ejecutado el siguiente lote de 5 pruebas del mismo bloque en `test/app_data_controller_currency_block1_test.dart`: `convertBaseToCurrency`, `_ensureValidCurrencies`, `_currencyCodeExists`, `recordCurrencyExchange` y `baseCurrency getter`.
- `TODOs list.md` actualizado con esas 5 pruebas como completadas.
- Ejecutado el siguiente lote de 5 pruebas:
  - 3 pruebas para cerrar el bloque de `Monedas y conversion`: `baseCurrencyOrNull`, `currencies getter`, `currencyExchanges getter`.
  - 2 pruebas iniciales del bloque `Productos e inventario`: `addProduct`, `updateProduct`.
- Creado `test/app_data_controller_products_inventory_block1_test.dart` para el nuevo bloque.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo en el flujo automatizado.
- Ejecutadas las primeras 5 pruebas completas del bloque `Productos e inventario` en `test/app_data_controller_products_inventory_block1_test.dart`:
  - `addProduct`
  - `updateProduct`
  - `deleteProduct`
  - `warehouseStockFor`
  - `storeStockFor`
- Actualizado `TODOs list.md` marcando esas 5 pruebas como completadas.
- Ejecutados dos lotes seguidos (10 items):
  - Completadas las 5 pruebas restantes del bloque `Productos e inventario`: `setWarehouseStock`, `setStoreStock`, `transferFromWarehouseToStore`, `products getter`, `_convertBaseAmountsForNewBase`.
  - Implementadas las primeras 5 pruebas del bloque `Clientes`: `addCustomer`, `updateCustomer`, `deleteCustomer`, `salesByCustomer`, `totalSpentByCustomer`.
- Creado `test/app_data_controller_customers_block1_test.dart` para el bloque de clientes.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo de pruebas.
- Ejecutados los siguientes 2 lotes (10 items):
  - Se completó el bloque `Clientes` con `customers getter` (lista inmutable).
  - Se completó el bloque `Proveedores` con 4 pruebas: `addProvider`, `updateProvider`, `deleteProvider`, `providers getter`.
  - Se implementaron 5 pruebas iniciales del bloque `Trabajadores y auth`: `createInitialAdmin`, `addWorker`, `updateWorker`, `deleteWorker`, `_ensureSingleAdmin`.
- Creados `test/app_data_controller_providers_block1_test.dart` y `test/app_data_controller_workers_auth_block1_test.dart`.
- Actualizado `scripts/run_test_flow.sh` para incluir ambos nuevos archivos.
- Ejecutado el siguiente lote de 5 items en `test/app_data_controller_workers_auth_block1_test.dart`:
  - `_usernameExists`
  - `hasAdmin` getter
  - `adminUser` getter
  - `workers` getter
  - `setCurrentUser`
- `TODOs list.md` actualizado marcando esos 5 items como completados.
- Ejecutado el siguiente lote de 5 items:
  - Completadas 2 pruebas restantes del bloque `Trabajadores y auth`: `saveModuleNote`, `noteForModule`.
  - Iniciado bloque `Caja` con 3 pruebas: `openCash`, `closeCash`, `addCashMovement`.
- Creado `test/app_data_controller_cash_block1_test.dart`.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo de pruebas.
- Ejecutado el siguiente bloque/lote de 5 items:
  - Completado el bloque `Caja` con: `cash getter`, `cashPaymentsCount`, `transferPaymentsCount`.
  - Iniciado bloque `Ventas` con: `recordSale` (caso general + validaciones) y `recordSale` con `paymentMethod transfer`.
- Creado `test/app_data_controller_sales_block1_test.dart`.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo de ventas.
- Ejecutado el siguiente lote de 5 items en bloque `Ventas`:
  - `recordSale` con `paymentMethod cash`
  - `recordSale` con `cashAmount/transferAmount` explícitos
  - `sales` getter (inmutable)
  - `totalSales` getter
  - `receipts` getter (inmutable)
- `TODOs list.md` actualizado con esos 5 items completados.
- Ejecutado el siguiente lote de 5 items:
  - Completado bloque `Ventas` con `_ensureReceiptRecords`.
  - Iniciado bloque `Compras y entregas` con 4 pruebas: `recordPurchase`, `completeDelivery`, `cancelDelivery`, `purchases getter`.
- Creado `test/app_data_controller_purchases_deliveries_block1_test.dart`.
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo de compras/entregas.
- Completado el bloque de `Compras y entregas` al agregar la prueba de `pendingDeliveries` (5/5).
- Iniciado el bloque `Backup/Restore/Purga` con el primer lote de 5 pruebas en `test/app_data_controller_backup_restore_purge_block1_test.dart`.
- Actualizado `TODOs list.md` marcando como completados `createBackup`, `validateBackup`, `restoreBackupFromPath`, `purgeOperationalData` y `_loadPersistedState`.
- Completado el bloque `Backup/Restore/Purga` con 3 pruebas adicionales: `_loadFromGranularRepositories`, `_migrateToGranularRepositories` y `_applyDecodedState`.
- `TODOs list.md` actualizado dejando el bloque `Backup/Restore/Purga` completamente en estado `[x]`.
- Iniciado el bloque `Serializacion JSON` con el primer lote de 5 pruebas en `test/app_data_controller_json_serialization_block1_test.dart` (`product`, `customer`, `provider`, `providerOffer`, `worker`).
- Actualizado `scripts/run_test_flow.sh` para incluir el archivo del bloque de serializacion.
- Implementado el segundo lote de 5 pruebas del bloque `Serializacion JSON` en `test/app_data_controller_json_serialization_block1_test.dart`: `saleLine`, `sale`, `cashMovement`, `cash` y `stockDifference`.
- Implementado el tercer lote de 5 pruebas del bloque `Serializacion JSON` en `test/app_data_controller_json_serialization_block1_test.dart`: `receipt`, `purchaseLine`, `purchase`, `currency` y `currencyExchange`.
- Cerrado el bloque `Serializacion JSON` al implementar los 4 items restantes: `operationLog`, `paymentMethodFromName`, `deliveryStatusFromName` e `inventoryDestinationFromName` (19/19).
- Bloque `Repositorios SQLite` completado en `test/repositories_sqlite_block1_test.dart`.
- Bloque `DatabaseHelper` completado en `test/database_helper_block1_test.dart` (schema, backup/restore/validate y migraciones).
- Añadidas pruebas de `DataEncryptionService`, `AuthUser`, `QsrExportService`, `DeviceFingerprintService` y `LicenseClockWatermarkService` en nuevos archivos dedicados.
- Añadidas pruebas de flujos/persistencia/edge en `test/app_data_controller_flows_persistence_edge_test.dart`.
- `TODOs list.md` actualizado sin items pendientes de pruebas (`[ ]`).
- Actualizado `scripts/run_test_flow.sh` para incluir el nuevo archivo de backup/restore/purga.

## Licenciamiento actual
- Flujo: verificacion de licencia activa -> creacion inicial de super admin si no existe -> login obligatorio -> home.
- Activacion por texto pegado en pantalla.
- Formatos soportados:
  - JSON/base64 `Ed25519` real.
  - Formato legacy HMAC segmentado para compatibilidad temporal.
- Para licencias `Ed25519`, la APK valida con clave publica configurada al compilar:

```bash
flutter build apk --dart-define=VE_LICENSE_PUBLIC_KEY=<clave-publica-base64>
```

- La clave privada debe vivir fuera de la APK y fuera del repositorio.
- Payload canonico firmado para `Ed25519`: JSON compacto con `license_id`, `business_id`, `device_binding`, `plan`, `features`, `issued_at`, `valid_until` y `nonce`.
- Si `device_binding` es `unbound`, `any` o `*`, no se amarra a dispositivo. Si contiene la huella `android-sha256:...`, debe coincidir con la huella local mostrada por la app.

## Seguridad de usuarios
- Existe un unico super admin.
- Si no hay super admin, antes del login se solicita crearlo.
- El super admin no se puede eliminar y no se le pueden limitar permisos.
- Los trabajadores tienen permisos administrativos y operativos por pantalla.
- Las contraseñas nuevas se almacenan hasheadas con `PBKDF2-HMAC-SHA256`.
- `WorkerItem.copyWith` ahora soporta `clearPassword` para pruebas/modelado controlado de limpieza de hash.
- Los registros legacy con contraseña en texto plano se migran en memoria a hash al cargarse.

## Pantallas funcionales implementadas
- Inicio con metricas condicionales por estado de caja.
- Panel de operaciones.
- Caja.
- Realizar venta/POS.
- Realizar compra.
- Entregas.
- Cambio de divisas.
- Gestion de almacenamiento.
- Panel administrativo.
- Empleados.
- Productos.
- Inventario.
- Proveedores.
- Monedas.
- Clientes.
- Reportes.
- Licenciamiento.

## Navegacion vigente
```ultree
Barra lateral                                                    # Navegacion principal filtrada por permisos
├── Inicio                                                       # Dashboard operativo
├── Panel de operaciones                                         # Funciones operativas
│   ├── Abrir/Cerrar caja                                        # Requiere permiso de caja o super admin
│   ├── Realizar venta                                           # Requiere caja abierta
│   ├── Realizar compra                                          # Genera entrega pendiente
│   ├── Cambio de divisas                                        # Registra conversiones entre monedas
│   ├── Gestion de almacenamiento                                # Solo super admin
│   └── Entregas pendientes                                      # Aceptar/cancelar compras pendientes
├── Panel administrativo                                         # Mantenimiento filtrado por permisos
│   ├── Empleados                                                # Usuarios, passwords y permisos
│   ├── Productos                                                # Catalogo y codigos de barra
│   ├── Inventario                                               # Almacen, tienda y transferencias
│   ├── Proveedores                                              # Productos provistos y costos
│   ├── Monedas                                                  # Moneda base y tasas
│   └── Reportes                                                 # Resumen y trazas
├── Licencia                                                     # Solo super admin
├── Respaldo                                                     # Placeholder legacy de respaldo
└── Cerrar sesion                                                # Accion fija al final del drawer
```

## Persistencia actual
- Estado operativo persistido en SQLite local mediante repositorios.
- Licencia activa persistida localmente para no pedirla en cada inicio.
- `shared_preferences` se usa solo para compatibilidad/migraciones puntuales de datos legacy.
- El esquema de referencia esta en [`database_schema.md`](./database_schema.md).
- El avance y pendientes de pruebas estan en [`TODOs list.md`](./TODOs%20list.md).

## Control documental
- Fecha de creacion inicial: `2026-05-13`.
- Ultima actualizacion: `2026-05-21`.
- Version actual: `v0.65-docs`.
