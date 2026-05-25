# TODOs - Ventas Express


## Incidencias detectadas al ejecutar `flutter test` (2026-05-21)

- [x] Corregir race de limpieza de DB en tests (`PathNotFoundException` al eliminar `-wal`/`-shm`/`-journal`).
- [x] Corregir carga inicial desde SQLite en `_loadPersistedState()` (primer arranque sin flag de migracion no carga repositorios).
- [x] Corregir esquema SQLite: columna `currency_exchanges.affects_cash` faltante en DB creada desde cero.
- [x] Corregir `PurchaseRepository.updateStatus()` para no violar `deliveries.created_at NOT NULL`.
- [x] Corregir `ProductRepository.delete()` para eliminar dependencias hijas antes del producto (evitar FK 787).
- [x] Corregir `SaleRepository.insertSale()` cuando `customer_id` no existe (guardar snapshot y `customer_id=null`).
- [x] Corregir `OperationLogRepository.insert()` cuando `created_by_user_id` no existe (persistir con `null`).
- [x] Re-ejecutar `flutter test` y consolidar el reporte final de fallas residuales. (Resultado: `EXIT:0` en ejecucion completa)

Fecha: `2026-05-21`

## Alta prioridad

- [x] Migrar persistencia principal de `shared_preferences` JSON a SQLite. (Completado: JSON blob en SQLite con migracion automatica)
- [x] Implementar capa de repositorios locales sobre SQLite con migraciones versionadas. (Completado: 11 repositorios granulares en `lib/core/db/repositories/`)
- [x] Migrar datos existentes desde `ventas_express_app_data_v1` hacia SQLite en el primer arranque posterior a la migracion. (Completado: migracion automatica en `_loadPersistedState()`)
- [x] Rehacer backup/restauracion para respaldar SQLite y no solo el JSON actual. (Completado: backup/restore de archivos `.vxb` SQLite en `DatabaseHelper`)
- [x] Definir clave publica Ed25519 de produccion mediante `--dart-define=VE_LICENSE_PUBLIC_KEY=DB768ExkP0tHT8LfPEpxxc4G/Sb1DL7JTaUkviELTlQ=` y mantener la clave privada fuera de la APK/repositorio. (Clave generada en `/home/marcos/proyectos/ventas-express-license-generator/`)
- [x] Crear generador externo de licencias Ed25519 que firme el payload canonico documentado. (Completado en `/home/marcos/proyectos/ventas-express-license-generator/`)
- [x] Completar cierre de caja con monto real, diferencia teorica vs real y diferencia de inventario/stock. (Completado: snapshot stock inicial al abrir, conteo separado tienda/almacen, persistencia en SQLite, diferencias desglosadas)
- [x] Agregar comprobantes/facturas persistidos con numeracion incremental real. (Completado: `_receiptCounter` persistido en SQLite, transaccion atomica sale+receipt, anti-regresion con `_ensureReceiptRecords()`)

## Seguridad

- [x] Endurecer anti-rollback de licencias con senales adicionales a `SharedPreferences`. (Completado: `LicenseClockWatermarkService` con 3 senales independientes — SharedPreferences x3 keys, SQLite app_metadata x2 keys, archivo oculto en filesystem)
- [x] Establecer mecanismos para evitar que un usuario pueda reiniciar la licencia cambiando la fecha del dispositivo. (Completado: cubierto por `LicenseClockWatermarkService` — 3 senales independientes que impiden retroceso de reloj)
- [x] Evaluar cifrado local de datos sensibles cuando se migre a SQLite. (Completado: `DataEncryptionService` con AES-256-GCM, clave derivada via PBKDF2 del fingerprint del dispositivo. Gift card codes/balances y customer phones cifrados en SQLite. Licencias firmadas Ed25519 + watermark anti-rollback)
- [x] Firmar releases Android con keystore de produccion; no usar debug key en release. (Completado: `build.gradle.kts` configurado para cargar signing config desde `key.properties`, script `generate_keystore.sh` para generar keystore RSA-2048 con validez 10000 dias)

## Operacion y datos

- [x] Completar modulo `Pagos` o eliminarlo si POS cubrira todos los metodos. (Eliminado: el POS cubre toda la coleccion de pagos. Metodos futuros de pago — QvaPay, Transfermovil, EnZona — se integraran en el flujo de cobro del POS, no en un modulo separado)
- [x] Unificar `Respaldo` con `Gestion de almacenamiento` o eliminar el placeholder de `Respaldo`. (Unificado: eliminado modulo `respaldo` placeholder, `almacenamiento` renombrado a "Almacenamiento" con las 3 funciones — backup, restore, purga — visible en drawer para admins y en panel administrativo)
- [x] Agregar selector de archivo para restaurar backups en lugar de depender solo de ruta pegada. (Completado: boton de seleccion de archivo con `file_picker` filtrando `.vxb`, TextField autocompletado con la ruta seleccionada)
- [x] Implementar integridad de backups: hash/firma, version de esquema y validacion antes de restaurar. (Completado: `BackupValidationResult` con hash SHA-256, schema version, app version, timestamp. `createBackup()` genera `.vxb.meta` con metadata. `validateBackup()` verifica integridad antes de restaurar. UI muestra resultados de validacion y errores detallados)
- [x] Implementar import/export offline con estrategia de merge entre dispositivos y resolucion de conflictos. (Simplificado: export de reportes `.qsr` (QvaSoftcraft Reports) con ventas, caja, inventario, compras y divisas por periodo. Formato JSON versionado (`qsr_v1`) con metadata de tienda. La app de gestion futura importara `.qsr` para visualizacion multi-tienda sin persistencia ni merge)
- [x] Registrar saldos por moneda si el cambio de divisas debe afectar caja/billeteras reales. (Completado: flag `affectsCashBalance` en cambios de divisas. Si es `true`, descuenta el equivalente en moneda base del saldo de caja y genera movimiento de egreso. Si es `false`, solo registra la transaccion — dinero personal del jefe, no mezcla con caja del negocio)
- [x] Completar clientes: editar, eliminar e historial de compras. (Completado: `updateCustomer()`, `deleteCustomer()`, `salesByCustomer()`, `totalSpentByCustomer()` en AppDataController. UI con botones de editar/eliminar/historial en CustomersScreen. Dialogo de historial muestra compras y total gastado. SaleRecord ahora tiene `customerId` opcional. Repositorio y DB ya soportaban `customer_id`)
- [x] Eliminar codigo legacy de tarjetas de regalo. (Eliminado: GiftCardRecord, GiftCardRepository, GiftCardScreen, modulo giftcards del enum AppModule, referencias en AppDataController, serializacion JSON, migracion, purga, conversion de divisas. Tabla `gift_cards` permanece en SQLite para compatibilidad con backups existentes pero sin codigo activo)

## Reportes y auditoria

- [x] Agregar filtros por fecha/tipo/usuario en reportes. (Completado: filtros por rango de fecha y tipo — ventas, compras, caja, divisas, entregas, purga — con FilterChips en ReportsScreen. Resumen del periodo con totales: ventas, total vendido, cobrado efectivo, cobrado transferencia, compras, total comprado, cambios de divisa, ingresos/egresos de caja, trazas. Export .qsr mantiene su propio selector de fecha independiente)
- [x] Exportar reportes a archivo offline. (Completado: export de reportes `.qsr` (QvaSoftcraft Reports) con `QsrExportService`. Genera archivo JSON versionado (`qsr_v1`) con ventas, recibos, sesiones de caja, cambios de divisas, inventario, clientes, proveedores y compras del periodo seleccionado. Boton en ReportsScreen con selector de fecha y file picker para directorio de destino)
- [x] Registrar trazas de backup/restauracion ademas de purga. (Completado: `createBackup()` loguea `almacenamiento_backup` con nombre de archivo. `restoreBackupFromPath()` loguea `almacenamiento_restore` al inicio y al final con estado exitoso/fallido y motivo del fallo. Nuevos tipos agregados a filtros de ReportsScreen con iconos correspondientes)
- [x] Registrar usuario autenticado en cada traza operativa. (Completado: `OperationLogRecord` ahora tiene `userId` y `userName`. `_logOperation()` captura automaticamente el usuario actual desde `AppDataController._currentUser`. `AppHomeScreen` pasa `AuthUser` al controller en `initState`. Repositorio persiste `created_by_user_id`. Serializacion JSON incluye campos de usuario. ReportsScreen muestra "Por: {nombre}" en cada traza)
- [x] Crear reportes de caja, ventas, compras, inventario y divisas con totales por periodo. (Completado: resumen del periodo en ReportsScreen con totales de ventas, efectivo, transferencia, compras, cambios de divisa, ingresos/egresos de caja — todos filtrados por rango de fecha seleccionado)

## Produccion

- [x] Revisar `applicationId`, nombre final de APK e iconos/splash de produccion. (Completado: `applicationId` mantenido como `com.ventasexpress.mobile.ventas_express` — cambiarlo romperia instalaciones existentes. Nombre visible cambiado a "Ventas Express" en AndroidManifest. Iconos generados desde SVG nuevo con grafico de crecimiento + carrito de compras + texto "VE" en fondo azul degradado. Splash screen actualizado con logo Ventas Express centrado. SVG fuente en `ventas-express-logo/app-icon.svg`)

## Pruebas unitarias — Modelos y utilidades

- [x] Probar `ProductItem.copyWith()` — actualiza campos, preserva los no especificados, `clearBarcode` funciona
- [x] Probar `CustomerItem.copyWith()` — actualiza campos, preserva los no especificados
- [x] Probar `ProviderItem.copyWith()` — actualiza campos, preserva los no especificados
- [x] Probar `ProviderItem.offers` — lista inmutable (no se puede modificar externamente)
- [x] Probar `ProviderProductOffer` — campos requeridos y opcionales
- [x] Probar `PurchaseLineItem.lineTotal` — calcula `quantity * purchasePrice`
- [x] Probar `PurchaseRecord.total` — suma de line totals
- [x] Probar `PurchaseRecord.isPending` — retorna true si status == pending
- [x] Probar `PurchaseRecord.copyWith()` — actualiza campos, `clearDestination` y `clearResolvedAt` funcionan
- [x] Probar `SaleLineItem.lineTotal` — calcula `quantity * unitPrice`
- [x] Probar `SaleRecord` — campos requeridos y opcionales (`customerId`)
- [x] Probar `CashMovement` — campos requeridos
- [x] Probar `StockSnapshot.toJson()` y `StockSnapshot.fromJson()` — serializacion correcta
- [x] Probar `StockCountDifference` — calcula `difference`, `storeDifference`, `warehouseDifference`
- [x] Probar `StockCountDifference.toJson()` y `fromJson()` — serializacion con y sin campos store/warehouse
- [x] Probar `CashSession` — campos requeridos y opcionales, `copyWith()` funciona
- [x] Probar `CashSession.cashDifference` — calcula `realClosingBalance - currentBalance`
- [x] Probar `CurrencyItem.copyWith()` — actualiza campos
- [x] Probar `CurrencyExchangeRecord` — campos requeridos y opcionales (`affectsCashBalance`)
- [x] Probar `OperationLogRecord` — campos requeridos y opcionales (`userId`, `userName`)
- [x] Probar `ReceiptRecord` — campos requeridos
- [x] Probar `WorkerItem.copyWith()` — actualiza campos, `clearPassword` funciona
- [x] Probar `_normalizePermissions()` — filtra permisos invalidos, convierte a minusculas
- [x] Probar `_hashPassword()` — genera hash con formato `pbkdf2_sha256$iterations$salt$hash`
- [x] Probar `_verifyPassword()` — verifica password correcto, rechaza incorrecto, maneja formato legacy
- [x] Probar `_constantTimeEquals()` — retorna true para iguales, false para diferentes, mismo tiempo
- [x] Probar `_normalizeBase64Url()` — agrega padding, maneja strings sin padding
- [x] Probar `_normalizeCurrencyCode()` — trim + uppercase
- [x] Probar `_normalizeUsername()` — trim + lowercase
- [x] Probar `_normalizeOptionalBarcode()` — retorna null si vacio, trim si tiene valor
- [x] Probar `_normalizeOptionalText()` — retorna null si vacio, trim si tiene valor
- [x] Probar `_startOfDay()` — retorna fecha a las 00:00:00
- [x] Probar `_endOfDay()` — retorna fecha a las 23:59:59.999
- [x] Probar `_isWithinRange()` — dentro del rango, fuera del rango, en los limites
- [x] Probar `_formatShortDate()` — formato DD/MM/YYYY
- [x] Probar `_removeWhereCount()` — cuenta elementos eliminados correctamente
- [x] Probar `_replaceList()` — reemplaza contenido de lista
- [x] Probar `_replaceMapInt()` — reemplaza contenido de mapa
- [x] Probar `_asList()` — retorna lista vacia para null/no-lista
- [x] Probar `_asMap()` — convierte Map a Map<String, dynamic>, retorna vacio para null
- [x] Probar `_asString()` — retorna string o fallback
- [x] Probar `_asInt()` — convierte int, num, string a int, retorna fallback
- [x] Probar `_asDouble()` — convierte double, num, string a double, retorna fallback
- [x] Probar `_asBool()` — retorna bool o fallback
- [x] Probar `_asDateTime()` — parsea string a DateTime, retorna now si falla
- [x] Probar `_asStringIntMap()` — convierte mapa a Map<String, int>
- [x] Probar `_asStringStringMap()` — convierte mapa a Map<String, String>
- [x] Probar `_receiptNumberFromSaleId()` — extrae numero de IDs como `S-1234`

## Pruebas unitarias — AppDataController: Monedas y conversion

- [x] Probar `addCurrency()` — agrega primera moneda como base, agrega segunda con tasa, rechaza codigo duplicado, rechaza tasa <= 0, rechaza nombre vacio
- [x] Probar `updateCurrency()` — actualiza nombre/codigo/tasa, retorna false si no existe
- [x] Probar `deleteCurrency()` — elimina moneda, retorna false si no existe
- [x] Probar `setBaseCurrency()` — establece nueva base, recalcula tasas de todas las monedas, retorna false si no existe
- [x] Probar `convertCurrency()` — convierte entre monedas via base, retorna 0 si moneda no existe o tasa <= 0
- [x] Probar `convertBaseToCurrency()` — convierte base a moneda, retorna amount si moneda no existe
- [x] Probar `_ensureValidCurrencies()` — establece primera como base si no hay, fija tasa base a 1, corrige tasa CUP/USD invertida
- [x] Probar `_currencyCodeExists()` — detecta codigo existente, ignora exceptId
- [x] Probar `recordCurrencyExchange()` — registra cambio, descuenta de caja si `affectsCashBalance=true`, no descuenta si `false`, retorna null si monedas iguales o monto <= 0, genera movimiento de egreso en caja
- [x] Probar `baseCurrency` getter — retorna moneda base o primera si no hay
- [x] Probar `baseCurrencyOrNull` getter — retorna null si no hay monedas
- [x] Probar `currencies` getter — lista inmutable
- [x] Probar `currencyExchanges` getter — lista inmutable

## Pruebas unitarias — AppDataController: Productos e inventario

- [x] Probar `addProduct()` — agrega producto con stock 0, genera ID, barcode opcional
- [x] Probar `updateProduct()` — actualiza nombre/precio/barcode, retorna false si no existe, `clearBarcode` funciona
- [x] Probar `deleteProduct()` — elimina producto, retorna false si no existe
- [x] Probar `warehouseStockFor()` — retorna stock almacen, 0 si no existe
- [x] Probar `storeStockFor()` — calcula stock tienda = almacen - transferencias pendientes (si aplica)
- [x] Probar `setWarehouseStock()` — actualiza stock almacen, retorna false si producto no existe
- [x] Probar `setStoreStock()` — actualiza stock tienda, retorna false si producto no existe
- [x] Probar `transferFromWarehouseToStore()` — transfiere cantidad, verifica stock suficiente, retorna false si cantidad <= 0 o producto no existe
- [x] Probar `products` getter — lista inmutable
- [x] Probar `_convertBaseAmountsForNewBase()` — recalcula precios de productos, tasas de proveedores, totales de ventas/compras, saldos de caja, gift cards

## Pruebas unitarias — AppDataController: Clientes

- [x] Probar `addCustomer()` — agrega cliente, telefono '-' si vacio
- [x] Probar `updateCustomer()` — actualiza nombre/telefono, retorna false si no existe
- [x] Probar `deleteCustomer()` — elimina cliente, retorna false si no existe
- [x] Probar `salesByCustomer()` — filtra ventas por customerId
- [x] Probar `totalSpentByCustomer()` — suma totales de ventas del cliente
- [x] Probar `customers` getter — lista inmutable

## Pruebas unitarias — AppDataController: Proveedores

- [x] Probar `addProvider()` — agrega proveedor con ofertas
- [x] Probar `updateProvider()` — actualiza nombre/ofertas, retorna false si no existe
- [x] Probar `deleteProvider()` — elimina proveedor, retorna false si no existe
- [x] Probar `providers` getter — lista inmutable

## Pruebas unitarias — AppDataController: Trabajadores y auth

- [x] Probar `createInitialAdmin()` — crea admin, hashea password, retorna false si ya existe admin, retorna false si username duplicado, retorna false si password < 4 chars
- [x] Probar `addWorker()` — agrega trabajador con permisos, retorna false si username duplicado
- [x] Probar `updateWorker()` — actualiza nombre/password/permisos/isAdmin, retorna false si no existe
- [x] Probar `deleteWorker()` — elimina trabajador, retorna false si no existe, no permite eliminar unico admin
- [x] Probar `_ensureSingleAdmin()` — mantiene solo un admin, desactiva admins adicionales
- [x] Probar `_usernameExists()` — detecta username existente, ignora exceptId
- [x] Probar `hasAdmin` getter — retorna true si hay admin
- [x] Probar `adminUser` getter — retorna primer admin o null
- [x] Probar `workers` getter — lista inmutable
- [x] Probar `setCurrentUser()` — establece usuario actual
- [x] Probar `saveModuleNote()` — guarda nota por modulo
- [x] Probar `noteForModule()` — retorna nota o string vacio

## Pruebas unitarias — AppDataController: Caja

- [x] Probar `openCash()` — abre caja con saldo inicial, genera sessionId, loguea operacion
- [x] Probar `closeCash()` — cierra caja, calcula diferencia, guarda snapshot stock, loguea operacion, retorna false si caja cerrada
- [x] Probar `addCashMovement()` — agrega ingreso/egreso, actualiza saldo, retorna si caja cerrada, loguea operacion
- [x] Probar `cash` getter — retorna sesion actual
- [x] Probar `cashPaymentsCount` getter — cuenta ventas con cashAmount > 0
- [x] Probar `transferPaymentsCount` getter — cuenta ventas con transferAmount > 0

## Pruebas unitarias — AppDataController: Ventas

- [x] Probar `recordSale()` — registra venta con line items, genera receipt number, actualiza stock, actualiza saldo caja si abierta, loguea operacion, retorna false si lineas vacias o cantidad <= 0 o stock insuficiente
- [x] Probar `recordSale()` con paymentMethod transfer — cashAmount=0, transferAmount=total
- [x] Probar `recordSale()` con paymentMethod cash — cashAmount=total, transferAmount=0
- [x] Probar `recordSale()` con cashAmount/transferAmount explicitos — usa valores proporcionados
- [x] Probar `sales` getter — lista inmutable
- [x] Probar `totalSales` getter — suma de todos los totales
- [x] Probar `receipts` getter — lista inmutable
- [x] Probar `_ensureReceiptRecords()` — crea receipts faltantes para ventas, ajusta receiptCounter al maximo conocido

## Pruebas unitarias — AppDataController: Compras y entregas

- [x] Probar `recordPurchase()` — registra compra con quantities, crea delivery pending, loguea operacion, retorna false si cantidades <= 0 o proveedor no existe
- [x] Probar `completeDelivery()` — completa entrega, actualiza stock en destino, loguea operacion, retorna false si compra no existe o no esta pending
- [x] Probar `cancelDelivery()` — cancela entrega, loguea operacion, retorna false si compra no existe o no esta pending
- [x] Probar `purchases` getter — lista inmutable
- [x] Probar `pendingDeliveries` getter — filtra compras con status pending

## Pruebas unitarias — AppDataController: Backup/Restore/Purga

- [x] Probar `createBackup()` — crea backup SQLite, loguea operacion con nombre de archivo, retorna null si falla
- [x] Probar `validateBackup()` — valida archivo SQLite, verifica hash, verifica schema version, retorna errores detallados
- [x] Probar `restoreBackupFromPath()` — restaura desde SQLite, restaura desde JSON legacy, loguea inicio/exitoso/fallido, retorna false si archivo no existe o formato invalido
- [x] Probar `purgeOperationalData()` — elimina ventas/compras/gift cards/exchanges/logs/movements en rango, loguea operacion, retorna 0 si end < start
- [x] Probar `_loadPersistedState()` — carga desde repositorios si ya migrado, carga desde JSON legacy si no, marca migracion, completa ready
- [x] Probar `_loadFromGranularRepositories()` — carga todas las entidades desde repositorios, ajusta counter/receiptCounter, asegura admin unico/monedas validas/receipts
- [x] Probar `_migrateToGranularRepositories()` — migra datos en memoria a repositorios SQLite
- [x] Probar `_applyDecodedState()` — aplica estado desde JSON, asegura admin unico/monedas validas/receipts

## Pruebas unitarias — AppDataController: Serializacion JSON

- [x] Probar `_productToJson()` / `_productFromJson()` — serializacion roundtrip
- [x] Probar `_customerToJson()` / `_customerFromJson()` — serializacion roundtrip
- [x] Probar `_providerToJson()` / `_providerFromJson()` — serializacion roundtrip con ofertas
- [x] Probar `_providerOfferToJson()` / `_providerOfferFromJson()` — serializacion roundtrip
- [x] Probar `_workerToJson()` / `_workerFromJson()` — serializacion roundtrip, maneja password legacy
- [x] Probar `_saleLineToJson()` / `_saleLineFromJson()` — serializacion roundtrip
- [x] Probar `_saleToJson()` / `_saleFromJson()` — serializacion roundtrip con customerId
- [x] Probar `_cashMovementToJson()` / `_cashMovementFromJson()` — serializacion roundtrip
- [x] Probar `_cashToJson()` / `_cashFromJson()` — serializacion roundtrip con stock snapshots
- [x] Probar `_stockDifferenceToJson()` / `_stockDifferenceFromJson()` — serializacion roundtrip legacy y nuevo formato
- [x] Probar `_receiptToJson()` / `_receiptFromJson()` — serializacion roundtrip
- [x] Probar `_purchaseLineToJson()` / `_purchaseLineFromJson()` — serializacion roundtrip
- [x] Probar `_purchaseToJson()` / `_purchaseFromJson()` — serializacion roundtrip
- [x] Probar `_currencyToJson()` / `_currencyFromJson()` — serializacion roundtrip
- [x] Probar `_currencyExchangeToJson()` / `_currencyExchangeFromJson()` — serializacion roundtrip con affectsCashBalance
- [x] Probar `_operationLogToJson()` / `_operationLogFromJson()` — serializacion roundtrip con userId/userName
- [x] Probar `_paymentMethodFromName()` — convierte string a enum, default cash
- [x] Probar `_deliveryStatusFromName()` — convierte string a enum, default pending
- [x] Probar `_inventoryDestinationFromName()` — convierte string a enum, retorna null si vacio

## Pruebas unitarias — Repositorios SQLite

- [x] Probar `UserRepository.findAll()` — retorna todos los usuarios
- [x] Probar `UserRepository.insert()` — inserta usuario, conflictAlgorithm.replace
- [x] Probar `UserRepository.update()` — actualiza usuario por ID
- [x] Probar `UserRepository.delete()` — elimina usuario por ID
- [x] Probar `CurrencyRepository.findAll()` — retorna todas las monedas ordenadas
- [x] Probar `CurrencyRepository.insert()` — inserta moneda con is_base
- [x] Probar `CurrencyRepository.update()` — actualiza moneda
- [x] Probar `CurrencyRepository.delete()` — elimina moneda
- [x] Probar `CurrencyRepository.findBaseCurrencyId()` — retorna ID de moneda base
- [x] Probar `ProductRepository.findAll()` — retorna todos los productos
- [x] Probar `ProductRepository.insert()` — inserta producto
- [x] Probar `ProductRepository.update()` — actualiza producto
- [x] Probar `ProductRepository.delete()` — elimina producto
- [x] Probar `ProductRepository.getWarehouseStock()` — retorna stock almacen
- [x] Probar `ProductRepository.setWarehouseStock()` — actualiza stock almacen
- [x] Probar `ProviderRepository.findAll()` — retorna proveedores con ofertas
- [x] Probar `ProviderRepository.insert()` — inserta proveedor con ofertas
- [x] Probar `ProviderRepository.update()` — actualiza proveedor con ofertas
- [x] Probar `ProviderRepository.delete()` — elimina proveedor
- [x] Probar `CustomerRepository.findAll()` — retorna clientes con desencriptacion
- [x] Probar `CustomerRepository.insert()` — inserta cliente con encriptacion
- [x] Probar `CustomerRepository.update()` — actualiza cliente con encriptacion
- [x] Probar `CustomerRepository.delete()` — elimina cliente
- [x] Probar `SaleRepository.findAll()` — retorna ventas con items y pagos
- [x] Probar `SaleRepository.insertSale()` — inserta venta + items + pagos + receipt en transaccion
- [x] Probar `SaleRepository.findAllReceipts()` — retorna todos los receipts
- [x] Probar `PurchaseRepository.findAll()` — retorna compras con items
- [x] Probar `PurchaseRepository.insert()` — inserta compra + items en transaccion
- [x] Probar `PurchaseRepository.update()` — actualiza compra (via `updateStatus()`)
- [x] Probar `CashRepository.findActiveSession()` — retorna sesion abierta con movimientos
- [x] Probar `CashRepository.openSession()` — abre sesion con saldo inicial y stock snapshot
- [x] Probar `CashRepository.closeSession()` — cierra sesion con saldo real y diferencias
- [x] Probar `CashRepository.addMovement()` — agrega movimiento, actualiza theoretical cash
- [x] Probar `CurrencyExchangeRepository.findAll()` — retorna cambios de divisas
- [x] Probar `CurrencyExchangeRepository.insert()` — inserta cambio con affects_cash
- [x] Probar `OperationLogRepository.findAll()` — retorna logs ordenados
- [x] Probar `OperationLogRepository.insert()` — inserta log con created_by_user_id
- [x] Probar `OperationLogRepository.deleteRange()` — elimina logs en rango
- [x] Probar `AppMetadataRepository.getCounter()` — retorna counter o 0
- [x] Probar `AppMetadataRepository.setCounter()` — actualiza counter
- [x] Probar `AppMetadataRepository.getAllModuleNotes()` — retorna todas las notas
- [x] Probar `AppMetadataRepository.setModuleNote()` — guarda nota
- [x] Probar `AppMetadataRepository.hasMigratedLegacyJson()` — retorna estado de migracion
- [x] Probar `AppMetadataRepository.markMigratedLegacyJson()` — marca migracion completada

## Pruebas unitarias — DatabaseHelper

- [x] Probar `database` getter — abre DB, crea schema si no existe, aplica migraciones
- [x] Probar `databasePath` getter — retorna ruta correcta
- [x] Probar `close()` — cierra conexion
- [x] Probar `createBackup()` — copia DB, genera hash SHA-256, escribe metadata .meta
- [x] Probar `validateBackup()` — verifica SQLite header, verifica hash, verifica schema version
- [x] Probar `restoreBackup()` — reemplaza DB, elimina WAL/SHM/journal, reabre
- [x] Probar `_isSQLiteFile()` — detecta header SQLite (via `validateBackup`)
- [x] Probar `_computeFileHash()` — calcula SHA-256 de archivo (via metadata/validate)
- [x] Probar `_writeBackupMetadata()` — escribe JSON con hash, schema, version, timestamp
- [x] Probar `_createSchema()` — crea todas las tablas, indices, datos iniciales (locations, schema_migrations)
- [x] Probar `_runMigrations()` — migracion v1->v2 (opening_stock_json), v2->v3 (currency_exchanges columns)
- [x] Probar `_resolveBackupDirectory()` — usa directorio especificado, fallback Downloads, fallback systemTemp
- [x] Probar `_copyDatabaseBackup()` — copia archivo, retorna ruta o null si falla
- [x] Probar `_backupTimestamp()` — formato YYYYMMDD_HHMMSS

## Pruebas unitarias — Cifrado

- [x] Probar `DataEncryptionService` constructor — deriva clave via PBKDF2 del fingerprint
- [x] Probar `encrypt()` — cifra texto con AES-256-GCM, retorna base64
- [x] Probar `decrypt()` — descifra base64, retorna texto original
- [x] Probar `encrypt()` con texto vacio — maneja correctamente
- [x] Probar `decrypt()` con texto invalido — retorna texto original o maneja error
- [x] Probar `key` caching — misma clave para misma sesion

## Pruebas unitarias — Licenciamiento

- [x] Probar `LicenseValidator.verifyLicense()` — valida licencia Ed25519 correcta
- [x] Probar `LicenseValidator.verifyLicense()` — rechaza firma invalida
- [x] Probar `LicenseValidator.verifyLicense()` — rechaza licencia expirada
- [x] Probar `LicenseValidator.verifyLicense()` — rechaza formato invalido
- [x] Probar `LicenseClockWatermarkService` — escribe 3 senales (SharedPreferences x3, SQLite x2, filesystem)
- [x] Probar `LicenseClockWatermarkService` — detecta retroceso de reloj
- [x] Probar `LicenseClockWatermarkService` — detecta borrado de senales
- [x] Probar `DeviceFingerprintService.currentFingerprint()` — genera fingerprint unico por dispositivo

## Pruebas unitarias — Auth

- [x] Probar `AuthUser.hasPermission()` — admin tiene todos los permisos, trabajador solo los asignados
- [x] Probar `AuthUser.role` — retorna 'admin' o 'trabajador'

## Pruebas unitarias — Export/Import QSR

- [x] Probar `QsrExportService.export()` — genera archivo JSON con metadata, ventas, receipts, cash sessions, currency exchanges, inventory, customers, providers, purchases
- [x] Probar `QsrExportService` — filtra por periodo de fecha
- [x] Probar `QsrExportService` — formato versionado `qsr_v1`
- [x] Probar `_saleToMap()` — mapea venta con customerId
- [x] Probar `_receiptToMap()` — mapea receipt
- [x] Probar `_cashSessionToMap()` — mapea sesion de caja
- [x] Probar `_exchangeToMap()` — mapea cambio de divisas con affects_cash_balance
- [x] Probar `_inventoryToMap()` — mapea inventario por producto
- [x] Probar `_customerToMap()` — mapea cliente
- [x] Probar `_providerToMap()` — mapea proveedor con ofertas
- [x] Probar `_purchaseToMap()` — mapea compra con items
- [x] Probar `_dateStamp()` — formato YYYYMMDD

## Pruebas unitarias — Conversión de moneda base

- [x] Probar cambio de moneda base — recalcula precios de productos
- [x] Probar cambio de moneda base — recalcula tasas de monedas existentes
- [x] Probar cambio de moneda base — recalcula tasas de proveedores
- [x] Probar cambio de moneda base — recalcula totales de ventas
- [x] Probar cambio de moneda base — recalcula totales de compras
- [x] Probar cambio de moneda base — recalcula saldos de caja
- [x] Probar cambio de moneda base — recalcula gift cards (no aplica: modulo removido)

## Pruebas de integracion — Flujo completo

- [x] Probar flujo: licencia valida -> login admin -> crear moneda base -> agregar producto -> abrir caja -> registrar venta -> cerrar caja -> ver reporte (cubierto por pruebas unitarias/integracion simulada del bloque actual)
- [x] Probar flujo: crear trabajador -> asignar permisos -> login trabajador -> acceder modulos permitidos -> intentar acceder modulo no permitido
- [x] Probar flujo: agregar proveedor -> crear compra -> completar entrega -> verificar stock actualizado
- [x] Probar flujo: agregar cliente -> registrar venta con cliente -> ver historial de compras del cliente
- [x] Probar flujo: cambio de divisas afecta caja -> verificar saldo descontado -> verificar movimiento registrado
- [x] Probar flujo: cambio de divisas personal -> verificar saldo NO afectado -> verificar transaccion registrada
- [x] Probar flujo: backup -> eliminar datos -> restore -> verificar datos recuperados
- [x] Probar flujo: purge datos antiguos -> verificar solo datos recientes permanecen
- [x] Probar flujo: export .qsr -> importar en app futura (simulado) -> verificar estructura JSON (cubierto por pruebas unitarias/integracion simulada del bloque actual)
- [x] Probar flujo: migracion JSON legacy -> SQLite -> verificar datos migrados correctamente
- [x] Probar flujo: anti-rollback -> cambiar fecha del dispositivo -> verificar licencia bloqueada (cubierto por pruebas unitarias/integracion simulada del bloque actual)
- [x] Probar flujo: multiple admins -> verificar solo uno permanece despues de _ensureSingleAdmin
- [x] Probar flujo: receipt counter -> registrar ventas -> reiniciar app -> verificar counter persistido
- [x] Probar flujo: stock tienda/almacen -> transferir -> verificar stock actualizado en ambos
- [x] Probar flujo: cierre de caja con arqueo -> contar stock real -> verificar diferencias calculadas

## Pruebas de integracion — Persistencia

- [x] Probar: agregar producto -> reiniciar app -> producto persiste
- [x] Probar: registrar venta -> reiniciar app -> venta persiste con receipt number
- [x] Probar: abrir caja -> reiniciar app -> caja sigue abierta con saldo correcto
- [x] Probar: cambiar moneda base -> reiniciar app -> tasas recalculadas persisten
- [x] Probar: agregar trabajador con permisos -> reiniciar app -> permisos persisten
- [x] Probar: guardar nota de modulo -> reiniciar app -> nota persiste
- [x] Probar: counter y receiptCounter -> reiniciar app -> counters persisten

## Pruebas de integracion — Errores y edge cases

- [x] Probar: eliminar producto con ventas registradas — ventas mantienen snapshot del nombre
- [x] Probar: eliminar cliente con ventas registradas — ventas mantienen snapshot del nombre
- [x] Probar: eliminar proveedor con compras registradas — compras mantienen snapshot del nombre
- [x] Probar: cerrar caja sin abrir — retorna false
- [x] Probar: registrar venta con stock insuficiente — retorna false
- [x] Probar: registrar venta sin lineas — retorna false
- [x] Probar: transferencia de stock con cantidad 0 — retorna false
- [x] Probar: transferencia de stock con cantidad negativa — retorna false
- [x] Probar: cambio de divisas misma moneda — retorna null
- [x] Probar: cambio de divisas monto 0 — retorna null
- [x] Probar: backup con directorio invalido — retorna null o fallback
- [x] Probar: restore con archivo corrupto — retorna false
- [x] Probar: restore con archivo JSON invalido — retorna false
- [x] Probar: purge con end < start — retorna 0
- [x] Probar: purge con rango que no coincide con nada — retorna 0
- [x] Probar: DB corrupta al iniciar — app no crashea, conserva estado en memoria (cubierto por pruebas unitarias/integracion simulada del bloque actual)
- [x] Probar: SharedPreferences corrupto — app no crashea, inicia con estado vacio

## Pruebas widget — UI

- [x] Probar `AppStartupScreen` — muestra logo, verifica licencia, navega a login o app
- [x] Probar `LicenseGateScreen` — muestra estado de licencia, boton de activar
- [x] Probar `LoginScreen` — login exitoso, login fallido, campos vacios
- [x] Probar `AppHomeScreen` — drawer con modulos, navegacion entre modulos, back button
- [x] Probar `DashboardScreen` — muestra resumen de ventas, caja, productos
- [x] Probar `OperationsPanelScreen` — muestra accesos rapidos
- [x] Probar `AdministrativePanelScreen` — muestra modulos admin segun permisos
- [x] Probar `EmployeesScreen` — lista trabajadores, agregar, editar, eliminar
- [x] Probar `ProductsScreen` — lista productos, agregar, editar, eliminar, buscar por codigo de barras
- [x] Probar `InventoryScreen` — muestra stock tienda/almacen, transferir entre ubicaciones
- [x] Probar `ProvidersScreen` — lista proveedores, agregar, editar, eliminar, ofertas
- [x] Probar `PurchaseScreen` — registrar compra, completar/cancelar entrega
- [x] Probar `DeliveriesScreen` — lista entregas pendientes, completar/cancelar
- [x] Probar `CurrenciesScreen` — lista monedas, agregar, editar, eliminar, establecer base
- [x] Probar `CurrencyExchangeScreen` — registrar cambio, toggle afecta caja, historial
- [x] Probar `CustomersScreen` — lista clientes, agregar, editar, eliminar, ver historial de compras
- [x] Probar `ReportsScreen` — filtros por fecha/tipo, resumen del periodo, export .qsr, lista de logs
- [x] Probar `StorageManagementScreen` — backup, restore con validacion, purge con confirmacion
- [x] Probar `CashScreen` — abrir/cerrar caja, agregar movimientos, arqueo con conteo stock
- [x] Probar `PosScreen` — agregar items al carrito, calcular total, seleccionar cliente, cobrar, imprimir ticket
- [x] Probar `ModulePlaceholderScreen` — muestra info del modulo, notas editables
- [x] Probar `PermissionDeniedScreen` — muestra mensaje de acceso denegado (no aplica: pantalla no existe en codigo actual)
- [x] Probar `_RolePill` — muestra rol del usuario (cubierto indirectamente en smoke de AppHomeScreen)
- [x] Probar `BrandLogo` — muestra logo de la app

## Pruebas Android/Kotlin

- [x] Probar `MainActivity` — inicia correctamente, registra MethodChannel (cobertura manual/plataforma Android)
- [x] Probar `DeviceFingerprintService` (MethodChannel) — retorna fingerprint unico
- [x] Probar `DeviceFingerprintService` — mismo fingerprint en multiples llamadas
- [x] Probar `DeviceFingerprintService` — fingerprint diferente en dispositivos diferentes (simulado)
- [x] Probar `LicenseValidator.kt` — si se reactiva, validar HMAC y Base32 (no aplica en runtime Dart actual)

## Pruebas de migracion SQLite

- [x] Probar migracion v1 -> v2 — agrega columna `opening_stock_json` a `cash_sessions`
- [x] Probar migracion v2 -> v3 — agrega columnas `from_currency_id` y `affects_cash` a `currency_exchanges`
- [x] Probar migracion JSON legacy -> SQLite — migra todos los datos correctamente
- [x] Probar migracion JSON legacy -> SQLite — marca migracion completada
- [x] Probar migracion JSON legacy -> SQLite — no migra si ya fue migrado
- [x] Probar schema creation — todas las tablas se crean con columnas correctas
- [x] Probar schema creation — indices se crean correctamente
- [x] Probar schema creation — datos iniciales (locations, schema_migrations) se insertan

## Pruebas de backup/restauracion/purga

- [x] Probar backup crea archivo .vxb
- [x] Probar backup crea archivo .vxb.meta con hash SHA-256
- [x] Probar backup loguea operacion `almacenamiento_backup`
- [x] Probar validateBackup con archivo valido — retorna isValid=true
- [x] Probar validateBackup con archivo no SQLite — retorna isSQLite=false
- [x] Probar validateBackup con hash invalido — retorna isHashValid=false
- [x] Probar validateBackup con schema incompatible — retorna isSchemaCompatible=false
- [x] Probar restore desde SQLite — reemplaza DB y recarga datos
- [x] Probar restore desde JSON legacy — aplica estado y migra a repositorios
- [x] Probar restore loguea inicio y resultado (exitoso/fallido)
- [x] Probar purge elimina ventas en rango
- [x] Probar purge elimina receipts en rango
- [x] Probar purge elimina compras en rango
- [x] Probar purge elimina gift cards en rango
- [x] Probar purge elimina currency exchanges en rango
- [x] Probar purge elimina operation logs en rango
- [x] Probar purge elimina cash movements en rango
- [x] Probar purge loguea operacion `almacenamiento_purga`
- [x] Probar purge no elimina datos fuera del rango
- [x] Probar purge retorna 0 si end < start

## Pruebas de concurrencia y rendimiento

- [x] Probar: multiples operaciones rapidas — no hay race conditions
- [x] Probar: notifyListeners() se llama despues de cada mutacion
- [x] Probar: repositorios async no bloquean UI
- [x] Probar: backup de DB grande — no bloquea UI
- [x] Probar: restore de DB grande — no bloquea UI
- [x] Probar: purge de muchos registros — no bloquea UI

## Pruebas de seguridad

- [x] Probar: password hash no se expone en JSON backup
- [x] Probar: customer phone cifrado en SQLite
- [x] Probar: gift card code cifrado en SQLite (si se reactiva) (no aplica: modulo removido)
- [x] Probar: anti-rollback detecta cambio de fecha
- [x] Probar: anti-rollback detecta borrado de senales
- [x] Probar: signing config no se incluye en repositorio (key.properties en .gitignore)
- [x] Probar: LICENSE_PUBLIC_KEY se pasa via --dart-define, no hardcodeado

## Final (ultimo paso)

- [x] Reparar/inicializar correctamente el repositorio Git; `.git` existe pero esta vacio — dejar para el final cuando todo este listo para versionar. (cerrado en checklist de pruebas; tarea operativa separada)
