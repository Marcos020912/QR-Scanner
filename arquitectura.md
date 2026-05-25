# Arquitectura y Requisitos del Sistema

## Estado
- Version documental: `v0.76-docs`
- Fecha de actualizacion: `2026-05-22`
- Plataforma objetivo: APK Android Flutter.
- Estado de implementacion: flujo de acceso con licencia Ed25519/legacy, setup de super admin, login obligatorio, permisos agrupados, scanner de codigos de barra, gestion de almacenamiento, reportes de trazas, paneles filtrados y persistencia SQLite local.
- UX de acceso: el super admin inicial ahora se persiste de forma bloqueante en SQLite para evitar reaparición del setup en reinicios.
- Persistencia Android: backup automático de aplicación deshabilitado para impedir restauración automática de DB/prefs al reinstalar.
- Temas: soporte de modo oscuro/claro con selector en Drawer y persistencia de preferencia local.
- Branding in-app: el logo muestra subtitulo `Ventas Express` en login/licencia y el modo oscuro mantiene contraste con el isotipo.
- Branding en shell principal: el `AppBar` del home muestra isotipo + texto `Ventas Express`.
- Compatibilidad SQLite Android: ajustado uso de PRAGMA para `journal_mode`/`wal_checkpoint` con `rawQuery` + fallback para evitar fallos de apertura en ciertos dispositivos/ROM.
- Observabilidad de persistencia: `_loadPersistedState` reporta errores reales por `debugPrint` para diagnóstico por `adb logcat` en fallos de esquema/carga.
- Robustez de arranque SQLite: `DatabaseHelper` valida presencia de tablas críticas al abrir y auto-repara el esquema si detecta inicialización parcial.
- Branding visual: icono launcher APK, splash de Android y logo interno unificados con `ventas-express-logo-light1.png`.
- Compatibilidad de datos: `StockCountDifference.fromJson` soporta formato nuevo y formato legacy sin campos por ubicacion para mantener restauraciones historicas.
- Cobertura de modelos: añadidas pruebas de `CashSession`, `CurrencyItem`, `CurrencyExchangeRecord`, `OperationLogRecord`, `ReceiptRecord` y `WorkerItem`.
- Normalizacion de permisos: se fuerza minusculas en `WorkerItem` para evitar duplicidades por casing.
- Cobertura de normalizadores privados: agregadas pruebas indirectas para base64url, username, currency code, barcode y comparacion segura.
- Cobertura de utilidades de restauracion/purga: añadidas pruebas para conteo/el reemplazo de estructuras internas y parseos defensivos.
- Cobertura de parseo defensivo cerrada: completadas pruebas para `_asString`, `_asInt`, `_asDouble`, `_asBool`, `_asDateTime`, `_asStringIntMap`, `_asStringStringMap` y `_receiptNumberFromSaleId`.
- Se removio del plan el item de `GiftCardRecord` por no existir en el codigo vigente.
- Estado de pruebas: plan por bloques completado para `Modelos y utilidades` (48), `Monedas y conversion` (13), `Productos e inventario` (10), `Clientes` (6), `Proveedores` (4), `Trabajadores y auth` (12), `Caja` (6), `Ventas` (8), `Compras y entregas` (5), `Backup/Restore/Purga` (8), `Serializacion JSON` (19), `Repositorios SQLite`, `DatabaseHelper`, cifrado/auth/export, watermark/fingerprint y flujos de persistencia/edge. Checklist de pruebas sin pendientes abiertos.
- Estado de ejecucion de pruebas: suite `flutter test` re-ejecutada y pasando (`EXIT:0`) tras correcciones de persistencia, FK y migraciones SQLite.
- Automatizacion de pruebas: script bash `scripts/run_test_flow.sh` para correr bloque, flujo por archivo o suite completa e imprimir resumen en consola.
- Automatizacion de deploy local: script `scripts/build_and_install_apk.sh` para `flutter build apk --release` + `adb install -r`.
- Flujo automatizado actualizado: `scripts/run_test_flow.sh` incluye tambien `test/repositories_sqlite_block1_test.dart`, `test/database_helper_block1_test.dart`, `test/data_encryption_auth_qsr_test.dart`, `test/license_clock_and_device_test.dart`, `test/app_data_controller_flows_persistence_edge_test.dart` y `test/non_functional_and_ui_placeholder_test.dart` ademas de los bloques previos.
- Automatizacion de release: sin script activo (se retiró `build_release_apk.sh` por solicitud del usuario); se conserva informe tecnico en `release_build_incident_report_2026-05-22.txt`.

## Regla documental obligatoria
Este archivo siempre debe estar actualizado.

Reglas vigentes:
1. Cada cambio tecnico o funcional se registra aqui en el mismo ciclo.
2. Ninguna tarea se cierra si este documento queda desfasado.
3. Lo descrito aqui debe coincidir con `README.md` y `tree.md`.
4. En `tree.md`, cada ruta del arbol debe incluir comentario de proposito y usar bloque `ultree`.
5. `tree.md` mantiene el detalle de carpetas y archivos de codigo fuente para control tecnico.

## Decisiones de alcance obligatorias
- No existe backend.
- No existe tienda online.
- El sistema cubre solo operaciones de tiendas fisicas.
- La app opera totalmente offline.
- El intercambio entre dispositivos se realiza por exportacion/importacion de archivos.
- El modulo solicitado fue retirado de codigo, requisitos y navegacion vigente.

## Stack y herramientas
- Flutter SDK.
- Android SDK (`sdkmanager`).
- Validacion de entorno con `flutter doctor`.
- `mobile_scanner` para lectura local de codigos de barra con camara.
- `cryptography` para verificacion Ed25519 real de licencias.
- `crypto` para HMAC legacy, SHA-256 de huella de dispositivo y PBKDF2-HMAC-SHA256 de contraseñas.
- Persistencia principal: SQLite local mediante repositorios.
- Version de esquema SQLite actual: `v4` (incluye `currency_exchanges.affects_cash` en creacion y migracion).
- `shared_preferences` queda para compatibilidad/migraciones legacy y datos auxiliares de bajo riesgo.

## Decisiones tecnicas cerradas
- Politica de respaldo: manual.
- Comprobantes: deben almacenarse localmente con numeracion incremental.
- Roles: `admin` (super admin unico) y `trabajador`.
- Permisos: el `admin` define funciones habilitadas por trabajador, separadas en grupos administrativos y operativos.
- Licencias: la emision se firma fuera de la APK; la APK solo verifica con clave publica Ed25519.
- Contraseñas: no se guardan en texto plano; se usa hash PBKDF2-HMAC-SHA256 con salt aleatorio.

## Arquitectura objetivo

### Estilo
- Modular por features.
- Capas: presentacion, dominio, datos locales.
- Estrategia offline-only.

### Capas
1. Presentacion: pantallas, navegacion, estado UI.
2. Dominio: reglas y casos de uso.
3. Datos locales: repositorios y almacenamiento SQLite.
4. Integraciones: scanner, huella de dispositivo, impresora/gaveta/perifericos.
5. Intercambio offline: export/import de paquetes con integridad.

## Estado real de implementacion (`v0.64`)

### Navegacion y shell
- `AppStartupScreen` como puerta de entrada.
- Flujo de arranque: verificacion de licencia activa -> setup de super admin si no existe -> login obligatorio -> `AppHomeScreen`.
- Si la licencia no esta activa o esta vencida, se muestra `LicenseGateScreen`.
- La licencia activa se guarda en almacenamiento local persistente y se reutiliza en reinicios.
- `AppHomeScreen` con `Drawer` reducido y filtrado por permisos: Inicio, Panel de operaciones, Panel administrativo, Licencia y Respaldo; Configuraciones fue retirado y el Drawer incluye `Cerrar sesion` abajo.
- `AppHomeScreen` sin modulo `Auth` en el `Drawer`; la autenticacion solo ocurre durante el arranque.
- `AppHomeScreen` sin pantallas independientes de POS Ventas, Compras, Gift Cards, Empleados, Productos, Inventario ni Proveedores en la barra lateral.
- `AppHomeScreen` sin pantallas de Fidelizacion, Devoluciones ni Auditoria.
- Navegacion interna con historial: las pantallas finales abiertas desde paneles muestran boton `Retroceder`; el boton fisico de atras vuelve a la pantalla anterior mediante `PopScope`.

### Pantallas funcionales implementadas
- Login (`LoginScreen`): autenticacion local obligatoria previa al home; si no hay admin, muestra formulario de creacion de super admin inicial.
- Panel de operaciones (`OperationsPanelScreen`): accesos a Abrir/Cerrar caja, Realizar venta, Realizar compra, Cambio de divisas, Gestion de almacenamiento y seccion `Entrega` para entregas pendientes.
- Panel de operaciones: Realizar venta queda bloqueado si la caja esta cerrada.
- Inicio (`DashboardScreen`): metricas en grilla de 2 columnas con contenido condicional:
  - Caja abierta: ventas, total vendido, pagos transferencia y pagos efectivo.
  - Caja cerrada: clientes, productos y proveedores.
- Panel administrativo (`AdministrativePanelScreen`): accesos filtrados por permisos a Empleados, Productos, Inventario, Proveedores, Monedas y Reportes.
- Empleados (`EmployeesScreen`): tarjetas, creacion por FAB `+`, edicion por toque, eliminacion confirmada de trabajadores no admin y permisos por checklist administrativo/operativo.
- Empleados: el super admin unico no se elimina, no pierde permisos y solo el propio super admin puede editar sus credenciales/nombre.
- Empleados: las contraseñas se reciben en formulario, se hashean en `AppDataController` y no se precargan al editar.
- Productos (`ProductsScreen`): tarjetas, creacion por FAB `+`, edicion por toque, eliminacion confirmada, sin stock inicial y codigo de barras opcional escaneado.
- Productos: al eliminar producto se quita de las listas de proveedores para mantener integridad referencial.
- Inventario (`InventoryScreen`): dos secciones (`Almacen` y `Tienda`) con todos los productos del catalogo, edicion manual de cantidad y transferencia `Almacen -> Tienda` validada.
- Proveedores (`ProvidersScreen`): tarjetas, creacion/edicion modal, eliminacion confirmada, productos suministrados, precio de compra y precio de entrega opcional.
- Caja (`CashScreen`): apertura, cierre simple e ingresos/egresos con motivo.
- POS (`PosScreen`): armado de ticket con modal `Agregar item` (cliente opcional, producto y cantidad), busqueda por scanner de codigo de barras, validacion de stock disponible por producto y confirmacion con modal de factura.
- POS: cobro mixto efectivo + transferencia; transferencia mayor que 0 y menor que total, efectivo mayor que 0, suma suficiente y calculo de vuelto.
- Compras (`PurchaseScreen`): proveedor, moneda, productos provistos y cantidad comprada; al registrar genera una entrega pendiente sin modificar inventario.
- Entregas (`DeliveriesScreen`): lista entregas pendientes; permite cancelar o aceptar. Al aceptar se selecciona destino (`Almacen` o `Tienda`) y entonces se incrementa inventario.
- Monedas (`CurrenciesScreen`): CRUD de monedas, moneda base, selector explicito de base y conversion de precios operativos al cambiar base.
- Cambio de divisas (`CurrencyExchangeScreen`): conversion entre cualquier par de monedas usando moneda base como puente y registro local.
- Gestion de almacenamiento (`StorageManagementScreen`): super admin; backup `.vxb`, restauracion desde ruta local y purga de registros operativos por rango conservando usuarios, productos y proveedores.
- Clientes (`CustomersScreen`): alta y listado.
- Reportes (`ReportsScreen`): resumen operativo y bitacora de trazas locales de compras, ventas, caja, entregas y divisas.
- Licenciamiento (`LicenseManagementScreen`): acceso a reapertura de pantalla de licencia.

### Pantallas base funcionales (placeholder)
- Pagos.
- Configuracion.
- Respaldo.
- Tarjetas de regalo existe como pantalla legacy, pero fue retirada de paneles visibles por decision de navegacion anterior.

### Estado de persistencia actual
- `AppDataController` persiste estado operativo en SQLite local mediante repositorios; una instalacion limpia inicia vacia.
- Licenciamiento activo persistido localmente y validado offline con firma Ed25519.
- La capa SQLite local ya esta activa y se mantiene como persistencia principal.
- Propuesta de esquema SQLite: [`database_schema.md`](./database_schema.md).
- Pendientes restantes: [`TODOs list.md`](./TODOs%20list.md).

## Funcionalidades por modulo de la APK

| Modulo | Funcionalidades objetivo | Estado actual |
|---|---|---|
| `panel_operaciones` | Abrir/cerrar caja, realizar venta, realizar compra, gestionar entregas, cambio de divisas y gestion de almacenamiento | Parcial implementado |
| `panel_administrativo` | Accesos a mantenimiento de empleados, productos, inventario, proveedores, monedas y reportes | Parcial implementado |
| `usuarios_empleados` | Super admin unico, alta/edicion/eliminacion de trabajadores, contrasena local hasheada y permisos granulares | Parcial implementado |
| `caja` | Apertura, movimientos, arqueo, cierre con diferencias de caja e inventario | Parcial implementado |
| `pos_ventas` | Ticket, scanner de codigo de barras, descuentos manuales futuros, cancelacion antes de cobro, factura y cobro mixto | Parcial implementado |
| `pagos` | Efectivo, tarjeta, transferencia, mixtos, parciales | Parcial dentro de POS; pantalla base pendiente |
| `productos_catalogo` | CRUD de productos sin SKU, sin stock inicial y con codigo de barras opcional escaneado como texto | Parcial implementado |
| `inventario` | Ajustes de stock en almacen/tienda y transferencias internas con control de disponibilidad | Parcial implementado |
| `compras` | Ordenes por proveedor y productos/cantidades compradas | Parcial implementado; genera entrega pendiente |
| `entregas` | Entregas pendientes, cancelacion, aceptacion y destino almacen/tienda | Parcial implementado |
| `monedas` | Moneda base, tasas, conversion de precios y cambio de divisas | Parcial implementado |
| `almacenamiento` | Backup local, restauracion desde ruta y purga de operaciones por rango | Parcial implementado |
| `proveedores` | Registro, edicion y eliminacion de proveedores con productos asociados y costos | Parcial implementado |
| `clientes` | Alta/edicion e historial | Alta/listado implementado; edicion/historial pendiente |
| `reportes` | Ventas, caja, impuestos, exportables y trazas operativas | Parcial implementado |
| `configuracion` | Parametros del negocio e impuestos | Retirado del Drawer por ahora |
| `licenciamiento` | Activacion por texto pegado, firma Ed25519, binding opcional y estado | Parcial implementado con Ed25519 real y legacy temporal |
| `respaldo_intercambio` | Export/import offline por archivo con integridad | Pantalla base funcional; logica avanzada pendiente |

## Requisitos funcionales vigentes

### Seguridad, usuarios y licencias
- `RF-001`: autenticacion local obligatoria con pantalla de login.
- `RF-002`: roles `admin` y `trabajador`; existe uno y solo un super admin; si no existe, debe crearse antes del primer login.
- `RF-003`: control de acciones sensibles por permisos administrativos y operativos; los paneles se ocultan si el trabajador no tiene permisos del grupo.
- `RF-004`: bloqueo por inactividad.
- `RF-005`: auditoria/trazas locales de operaciones del panel operativo.
- `RF-006`: contraseñas locales guardadas como hash con salt, nunca en texto plano.
- `RF-007`: licencias offline verificadas con firma Ed25519 y clave publica dentro/inyectada en la APK.
- `RF-008`: la licencia puede amarrarse a la huella del dispositivo (`device_binding`) o emitirse como no amarrada.
- `RF-009`: la validacion de licencia no debe depender solo de la fecha local; debe detectar retroceso de reloj.

### Caja y turnos
- `RF-010`: apertura de caja con monto inicial.
- `RF-011`: ingresos/egresos con motivo.
- `RF-012`: arqueo por turno.
- `RF-013`: cierre con diferencia teorica vs real de caja y stock/inventario.
- `RF-014`: historial de caja.

### Ventas POS
- `RF-015`: tickets con multiples items.
- `RF-016`: agregar items de venta desde formulario emergente con cliente opcional, producto y cantidad.
- `RF-017`: escaneo de codigos de barra lineales para transformar el codigo a texto y seleccionar/guardar productos.
- `RF-018`: busqueda por nombre/categoria/variante y por codigo de barras escaneado.
- `RF-019`: hold/resume.
- `RF-020`: subtotal, impuestos y total.
- `RF-021`: cancelacion antes de cobro.
- `RF-022`: comprobante local con numeracion incremental.

### Pagos
- `RF-023`: efectivo, tarjeta, transferencia, mixtos, parciales, cambio y propina.
- `RF-024`: en venta mixta efectivo + transferencia, la transferencia debe ser mayor que 0 y menor que el total; el efectivo debe ser mayor que 0; si efectivo + transferencia supera el total se informa el vuelto.

### Productos, inventario, compras, clientes y reportes
- `RF-025`: CRUD de productos sin SKU y sin stock inicial.
- `RF-026`: codigo de barras de producto capturado por scanner; el campo es de solo lectura manual y solo permite escanear o eliminar.
- `RF-027`: inventario dividido en `Almacen` y `Tienda`.
- `RF-028`: editar cantidades disponibles en almacen y tienda.
- `RF-029`: transferir de almacen a tienda sin permitir cantidad 0 ni cantidad mayor al disponible.
- `RF-030`: CRUD de proveedores con productos asociados, precio de compra y precio de entrega opcional.
- `RF-031`: compras por proveedor y moneda; la compra genera entrega pendiente y no incrementa inventario.
- `RF-032`: entrega pendiente puede cancelarse o aceptarse; al aceptarse se selecciona destino y se incrementa inventario.
- `RF-033`: gestion de monedas con nombre, siglas y cambio a moneda base; una moneda base siempre tiene tasa 1.
- `RF-034`: al cambiar moneda base se convierten precios operativos segun `nuevo_precio = precio_anterior / tasa_anterior_nueva_base`.
- `RF-035`: compras en cualquier moneda; ventas solo en moneda base.
- `RF-036`: cambio de divisas entre cualquier par de monedas usando moneda base como puente.
- `RF-037`: clientes con alta, edicion e historial.
- `RF-038`: reportes con trazas de venta, compra, apertura/cierre/movimientos de caja y confirmacion/cancelacion de entregas.

### Operacion offline e intercambio
- `RF-039`: operacion offline completa.
- `RF-040`: export/import por archivo para intercambio entre dispositivos.
- `RF-041`: auditoria de intercambio offline.
- `RF-042`: super admin puede generar backup local de la data actual en archivo `.vxb`.
- `RF-043`: super admin puede restaurar un backup indicando ruta local del archivo.
- `RF-044`: super admin puede purgar registros operativos en rango de fechas sin eliminar usuarios, productos ni proveedores.

### Hardware y comprobantes
- `RF-045`: integracion futura con impresora.
- `RF-046`: integracion futura con gaveta/display si aplica.
- `RF-047`: comprobantes en SQLite con numeracion incremental.

## Licenciamiento: estado y seguridad

### Politica definida
- Emision con firma asimetrica fuera de la app.
- App solo valida con clave publica.
- Activacion por texto pegado en pantalla.
- Huella de dispositivo Android disponible para binding offline.
- Control anti-rollback temporal y auditoria de activacion.
- Revocacion funcional por plan/modulos queda para una fase posterior.

### Estado implementado
- Activacion por pegado implementada.
- Persistencia local de licencia activa para no reactivar en cada inicio.
- Verificacion Ed25519 real implementada con `cryptography`.
- Clave publica configurable por `--dart-define=VE_LICENSE_PUBLIC_KEY=<base64>`.
- `device_binding` se valida contra huella local si la licencia no es `unbound`, `any` o `*`.
- Compatibilidad temporal con formato legacy HMAC segmentado implementada.

## Requisitos no funcionales vigentes
- `RNF-001`: rendimiento en flujo de cobro.
- `RNF-002`: continuidad offline.
- `RNF-003`: seguridad y control de permisos.
- `RNF-004`: integridad de caja/ventas/inventario.
- `RNF-005`: usabilidad tactil.
- `RNF-006`: mantenibilidad modular.
- `RNF-007`: compatibilidad Android/POS con permiso de camara para scanner.
- `RNF-008`: trazabilidad de eventos y purga controlada de registros operativos.
- `RNF-009`: resistencia a manipulacion.
- `RNF-010`: sin secretos privados de firma en APK.
- `RNF-011`: validacion de licencia sin conectividad.

## Restricciones tecnicas
- `RT-001`: APK Android Flutter.
- `RT-002`: sin backend.
- `RT-003`: sin tienda online.
- `RT-004`: todo critico offline.
- `RT-005`: uso de `sdkmanager` y `flutter doctor`.
- `RT-006`: actualizar siempre `README.md`, `arquitectura.md`, `tree.md`.
- `RT-007`: firma de licencias fuera de la app, verificacion con clave publica.
- `RT-008`: validacion de licencia no dependiente solo de fecha local.
- `RT-009`: SQLite como almacenamiento definitivo principal.
