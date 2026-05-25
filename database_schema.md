# Propuesta de esquema de base de datos SQLite

Fecha: `2026-05-20`

Objetivo: reemplazar la persistencia JSON actual por SQLite, manteniendo operacion 100% offline y soporte para backup/restauracion manual.

## Convenciones

- Motor objetivo: SQLite local en el dispositivo.
- Todas las fechas en UTC ISO-8601 (`TEXT`) o epoch milliseconds (`INTEGER`). Se recomienda ISO-8601 para legibilidad en backups.
- Montos monetarios: usar `INTEGER` en centavos/unidades menores cuando se estabilice la precision por moneda. Como transicion desde el modelo actual se puede usar `REAL`, pero la version final deberia evitar `REAL` para dinero.
- Borrado: preferir `is_deleted INTEGER DEFAULT 0` en maestros si hay referencias historicas.
- Trazabilidad: toda operacion del panel operativo debe generar registro en `operation_logs`.

## Tablas de sistema

```sql
CREATE TABLE schema_migrations (
  version INTEGER PRIMARY KEY,
  applied_at TEXT NOT NULL
);

CREATE TABLE app_metadata (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
```

## Licencias

```sql
CREATE TABLE licenses (
  id TEXT PRIMARY KEY,
  business_id TEXT NOT NULL,
  device_binding TEXT NOT NULL,
  plan TEXT NOT NULL,
  enabled_modules_json TEXT NOT NULL,
  issued_at TEXT NOT NULL,
  valid_until TEXT NOT NULL,
  nonce TEXT NOT NULL,
  signature TEXT NOT NULL,
  algorithm TEXT NOT NULL,
  signed_payload TEXT,
  activated_at TEXT NOT NULL,
  last_validated_at TEXT,
  status TEXT NOT NULL
);
```

## Usuarios y permisos

```sql
CREATE TABLE users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  is_admin INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE user_permissions (
  user_id TEXT NOT NULL,
  permission_key TEXT NOT NULL,
  PRIMARY KEY (user_id, permission_key),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX idx_single_admin
ON users(is_admin)
WHERE is_admin = 1;
```

## Monedas y caja por moneda

```sql
CREATE TABLE currencies (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  code TEXT NOT NULL UNIQUE,
  rate_to_base REAL NOT NULL,
  is_base INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE UNIQUE INDEX idx_single_base_currency
ON currencies(is_base)
WHERE is_base = 1;

CREATE TABLE currency_exchanges (
  id TEXT PRIMARY KEY,
  from_currency_id TEXT NOT NULL,
  to_currency_id TEXT NOT NULL,
  from_amount_minor INTEGER NOT NULL,
  to_amount_minor INTEGER NOT NULL,
  rate_snapshot REAL NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (from_currency_id) REFERENCES currencies(id),
  FOREIGN KEY (to_currency_id) REFERENCES currencies(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);
```

## Productos e inventario

```sql
CREATE TABLE products (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  sale_price_minor INTEGER NOT NULL,
  barcode TEXT UNIQUE,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE inventory_locations (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL
);

INSERT INTO inventory_locations (id, code, name) VALUES
('warehouse', 'WAREHOUSE', 'Almacen'),
('store', 'STORE', 'Tienda');

CREATE TABLE inventory_balances (
  product_id TEXT NOT NULL,
  location_id TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (product_id, location_id),
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (location_id) REFERENCES inventory_locations(id)
);

CREATE TABLE inventory_movements (
  id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL,
  from_location_id TEXT,
  to_location_id TEXT,
  quantity INTEGER NOT NULL,
  reason TEXT NOT NULL,
  reference_type TEXT,
  reference_id TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (product_id) REFERENCES products(id),
  FOREIGN KEY (from_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (to_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);
```

## Proveedores y compras

```sql
CREATE TABLE providers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE provider_product_offers (
  provider_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  purchase_price_minor INTEGER NOT NULL,
  delivery_price_minor INTEGER,
  PRIMARY KEY (provider_id, product_id),
  FOREIGN KEY (provider_id) REFERENCES providers(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
);

CREATE TABLE purchases (
  id TEXT PRIMARY KEY,
  provider_id TEXT NOT NULL,
  currency_id TEXT NOT NULL,
  currency_rate_to_base REAL NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL,
  resolved_at TEXT,
  created_by_user_id TEXT,
  FOREIGN KEY (provider_id) REFERENCES providers(id),
  FOREIGN KEY (currency_id) REFERENCES currencies(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);

CREATE TABLE purchase_items (
  id TEXT PRIMARY KEY,
  purchase_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price_minor INTEGER NOT NULL,
  FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
);

CREATE TABLE deliveries (
  id TEXT PRIMARY KEY,
  purchase_id TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'pending',
  destination_location_id TEXT,
  created_at TEXT NOT NULL,
  resolved_at TEXT,
  resolved_by_user_id TEXT,
  FOREIGN KEY (purchase_id) REFERENCES purchases(id) ON DELETE CASCADE,
  FOREIGN KEY (destination_location_id) REFERENCES inventory_locations(id),
  FOREIGN KEY (resolved_by_user_id) REFERENCES users(id)
);
```

## Clientes, ventas, pagos y comprobantes

```sql
CREATE TABLE customers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  phone TEXT,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE cash_sessions (
  id TEXT PRIMARY KEY,
  opened_at TEXT NOT NULL,
  closed_at TEXT,
  opening_balance_minor INTEGER NOT NULL,
  theoretical_cash_minor INTEGER NOT NULL,
  real_cash_minor INTEGER,
  cash_difference_minor INTEGER,
  theoretical_stock_json TEXT,
  real_stock_json TEXT,
  stock_difference_json TEXT,
  opened_by_user_id TEXT,
  closed_by_user_id TEXT,
  status TEXT NOT NULL,
  FOREIGN KEY (opened_by_user_id) REFERENCES users(id),
  FOREIGN KEY (closed_by_user_id) REFERENCES users(id)
);

CREATE TABLE cash_movements (
  id TEXT PRIMARY KEY,
  cash_session_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL,
  direction TEXT NOT NULL,
  reason TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);

CREATE TABLE sales (
  id TEXT PRIMARY KEY,
  receipt_number INTEGER NOT NULL UNIQUE,
  cash_session_id TEXT NOT NULL,
  customer_id TEXT,
  customer_name_snapshot TEXT NOT NULL,
  total_minor INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id),
  FOREIGN KEY (customer_id) REFERENCES customers(id),
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);

CREATE TABLE sale_items (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL,
  product_id TEXT NOT NULL,
  product_name_snapshot TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price_minor INTEGER NOT NULL,
  line_total_minor INTEGER NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE,
  FOREIGN KEY (product_id) REFERENCES products(id)
);

CREATE TABLE sale_payments (
  id TEXT PRIMARY KEY,
  sale_id TEXT NOT NULL,
  method TEXT NOT NULL,
  currency_id TEXT NOT NULL,
  amount_minor INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE,
  FOREIGN KEY (currency_id) REFERENCES currencies(id)
);
```

## Auditoria, backups e intercambio offline

```sql
CREATE TABLE operation_logs (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL,
  title TEXT NOT NULL,
  details TEXT NOT NULL,
  reference_type TEXT,
  reference_id TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);

CREATE TABLE backup_events (
  id TEXT PRIMARY KEY,
  action TEXT NOT NULL,
  file_name TEXT,
  file_hash TEXT,
  status TEXT NOT NULL,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);

CREATE TABLE offline_exchange_events (
  id TEXT PRIMARY KEY,
  action TEXT NOT NULL,
  package_id TEXT NOT NULL,
  package_hash TEXT NOT NULL,
  status TEXT NOT NULL,
  summary TEXT,
  created_at TEXT NOT NULL,
  created_by_user_id TEXT,
  FOREIGN KEY (created_by_user_id) REFERENCES users(id)
);
```

## Indices recomendados

```sql
CREATE INDEX idx_products_name ON products(name);
CREATE INDEX idx_products_barcode ON products(barcode);
CREATE INDEX idx_sales_created_at ON sales(created_at);
CREATE INDEX idx_purchases_created_at ON purchases(created_at);
CREATE INDEX idx_deliveries_status ON deliveries(status);
CREATE INDEX idx_operation_logs_created_at ON operation_logs(created_at);
CREATE INDEX idx_operation_logs_type ON operation_logs(type);
CREATE INDEX idx_inventory_movements_product ON inventory_movements(product_id, created_at);
```

## Notas de migracion

1. Crear SQLite vacio con migracion `1`.
2. Leer JSON actual de `shared_preferences` si existe.
3. Insertar maestros: usuarios, productos, proveedores, monedas y clientes.
4. Insertar saldos iniciales de inventario en `inventory_balances`.
5. Insertar operaciones historicas disponibles: ventas, compras, entregas, caja, divisas y logs.
6. Marcar migracion completada en `app_metadata`.
7. Conservar backup previo del JSON antes de borrar o ignorar la clave antigua.
