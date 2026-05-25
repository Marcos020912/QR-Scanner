import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app_data_controller.dart';
import '../../../core/export_import/qsr_export_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime _filterStart = DateTime.now().subtract(const Duration(days: 30));
  DateTime _filterEnd = DateTime.now();
  String _filterType = 'todos';

  DateTime _exportStart = DateTime.now().subtract(const Duration(days: 30));
  DateTime _exportEnd = DateTime.now();
  bool _isExporting = false;

  final List<_LogTypeOption> _logTypes = <_LogTypeOption>[
    _LogTypeOption(value: 'todos', label: 'Todos', icon: Icons.filter_list),
    _LogTypeOption(value: 'venta', label: 'Ventas', icon: Icons.shopping_cart_outlined),
    _LogTypeOption(value: 'compra', label: 'Compras', icon: Icons.shopping_bag_outlined),
    _LogTypeOption(value: 'caja_apertura', label: 'Apertura caja', icon: Icons.lock_open),
    _LogTypeOption(value: 'caja_cierre', label: 'Cierre caja', icon: Icons.lock_outline),
    _LogTypeOption(value: 'caja_ingreso', label: 'Ingreso caja', icon: Icons.add_circle_outline),
    _LogTypeOption(value: 'caja_egreso', label: 'Egreso caja', icon: Icons.remove_circle_outline),
    _LogTypeOption(value: 'divisas', label: 'Divisas', icon: Icons.currency_exchange),
    _LogTypeOption(value: 'entrega_confirmada', label: 'Entregas', icon: Icons.inventory_2_outlined),
    _LogTypeOption(value: 'entrega_cancelada', label: 'Cancelaciones', icon: Icons.cancel_outlined),
    _LogTypeOption(value: 'almacenamiento_purga', label: 'Purga', icon: Icons.delete_outline),
    _LogTypeOption(value: 'almacenamiento_backup', label: 'Backup', icon: Icons.backup_outlined),
    _LogTypeOption(value: 'almacenamiento_restore', label: 'Restauracion', icon: Icons.restore),
  ];

  List<SaleRecord> get _filteredSales {
    return widget.controller.sales
        .where((s) => !_isBefore(s.createdAt, _filterStart) && !_isAfter(s.createdAt, _filterEnd))
        .toList(growable: false);
  }

  List<PurchaseRecord> get _filteredPurchases {
    return widget.controller.purchases
        .where((p) => !_isBefore(p.createdAt, _filterStart) && !_isAfter(p.createdAt, _filterEnd))
        .toList(growable: false);
  }

  List<CurrencyExchangeRecord> get _filteredExchanges {
    return widget.controller.currencyExchanges
        .where((e) => !_isBefore(e.createdAt, _filterStart) && !_isAfter(e.createdAt, _filterEnd))
        .toList(growable: false);
  }

  List<OperationLogRecord> get _filteredLogs {
    var logs = widget.controller.operationLogs
        .where((l) => !_isBefore(l.createdAt, _filterStart) && !_isAfter(l.createdAt, _filterEnd))
        .toList(growable: false);
    if (_filterType != 'todos') {
      logs = logs.where((l) => l.type == _filterType).toList(growable: false);
    }
    return logs;
  }

  bool _isBefore(DateTime date, DateTime boundary) {
    return date.year < boundary.year ||
        (date.year == boundary.year && date.month < boundary.month) ||
        (date.year == boundary.year && date.month == boundary.month && date.day < boundary.day);
  }

  bool _isAfter(DateTime date, DateTime boundary) {
    return date.year > boundary.year ||
        (date.year == boundary.year && date.month > boundary.month) ||
        (date.year == boundary.year && date.month == boundary.month && date.day > boundary.day);
  }

  double get _totalSalesAmount {
    return _filteredSales.fold<double>(0, (double sum, s) => sum + s.total);
  }

  double get _totalCashSales {
    return _filteredSales.fold<double>(0, (double sum, s) => sum + s.cashAmount);
  }

  double get _totalTransferSales {
    return _filteredSales.fold<double>(0, (double sum, s) => sum + s.transferAmount);
  }

  double get _totalPurchasesAmount {
    return _filteredPurchases.fold<double>(
      0,
      (double sum, p) => sum + p.lines.fold<double>(0, (double s, l) => s + l.lineTotal),
    );
  }

  double get _totalCashMovementsIncome {
    final movements = widget.controller.cash.movements
        .where((m) => m.isIncome && !_isBefore(m.createdAt, _filterStart) && !_isAfter(m.createdAt, _filterEnd))
        .toList(growable: false);
    return movements.fold<double>(0, (double sum, m) => sum + m.amount);
  }

  double get _totalCashMovementsExpense {
    final movements = widget.controller.cash.movements
        .where((m) => !m.isIncome && !_isBefore(m.createdAt, _filterStart) && !_isAfter(m.createdAt, _filterEnd))
        .toList(growable: false);
    return movements.fold<double>(0, (double sum, m) => sum + m.amount);
  }

  Future<void> _pickFilterStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterStart,
      firstDate: DateTime(2020),
      lastDate: _filterEnd,
    );
    if (mounted && picked != null) {
      setState(() => _filterStart = picked);
    }
  }

  Future<void> _pickFilterEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterEnd,
      firstDate: _filterStart,
      lastDate: DateTime.now(),
    );
    if (mounted && picked != null) {
      setState(() => _filterEnd = picked);
    }
  }

  Future<void> _pickExportStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _exportStart,
      firstDate: DateTime(2020),
      lastDate: _exportEnd,
    );
    if (mounted && picked != null) {
      setState(() => _exportStart = picked);
    }
  }

  Future<void> _pickExportEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _exportEnd,
      firstDate: _exportStart,
      lastDate: DateTime.now(),
    );
    if (mounted && picked != null) {
      setState(() => _exportEnd = picked);
    }
  }

  Future<void> _exportReports() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (!mounted || result == null) {
      return;
    }

    setState(() => _isExporting = true);

    try {
      final exporter = QsrExportService(
        controller: widget.controller,
        storeName: 'Tienda',
      );
      final path = await exporter.export(
        startDate: _exportStart,
        endDate: _exportEnd,
        directoryPath: result,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Reportes exportados: $path'),
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al exportar: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sales = _filteredSales;
    final purchases = _filteredPurchases;
    final exchanges = _filteredExchanges;
    final logs = _filteredLogs;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Reportes operativos',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Filtrar por periodo y tipo de operacion.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            OutlinedButton.icon(
              onPressed: _pickFilterStart,
              icon: const Icon(Icons.date_range),
              label: Text('Desde: ${_formatDate(_filterStart)}'),
            ),
            OutlinedButton.icon(
              onPressed: _pickFilterEnd,
              icon: const Icon(Icons.date_range),
              label: Text('Hasta: ${_formatDate(_filterEnd)}'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _logTypes.map((option) {
            final isSelected = _filterType == option.value;
            return FilterChip(
              label: Text(option.label),
              selected: isSelected,
              avatar: Icon(option.icon, size: 16),
              onSelected: (_) {
                setState(() => _filterType = option.value);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Text(
          'Resumen del periodo',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _SummaryChip(label: 'Ventas', value: '${sales.length}'),
            _SummaryChip(
              label: 'Total vendido',
              value: _totalSalesAmount.toStringAsFixed(2),
            ),
            _SummaryChip(
              label: 'Cobrado efectivo',
              value: _totalCashSales.toStringAsFixed(2),
            ),
            _SummaryChip(
              label: 'Cobrado transferencia',
              value: _totalTransferSales.toStringAsFixed(2),
            ),
            _SummaryChip(label: 'Compras', value: '${purchases.length}'),
            _SummaryChip(
              label: 'Total comprado',
              value: _totalPurchasesAmount.toStringAsFixed(2),
            ),
            _SummaryChip(label: 'Cambios divisa', value: '${exchanges.length}'),
            _SummaryChip(
              label: 'Ingresos caja',
              value: _totalCashMovementsIncome.toStringAsFixed(2),
            ),
            _SummaryChip(
              label: 'Egresos caja',
              value: _totalCashMovementsExpense.toStringAsFixed(2),
            ),
            _SummaryChip(label: 'Trazas', value: '${logs.length}'),
          ],
        ),
        const SizedBox(height: 18),
        _ExportCard(
          startDate: _exportStart,
          endDate: _exportEnd,
          isExporting: _isExporting,
          onPickStart: _pickExportStart,
          onPickEnd: _pickExportEnd,
          onExport: _exportReports,
        ),
        const SizedBox(height: 18),
        Text(
          'Registro de operaciones',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('No hay operaciones en el periodo seleccionado.'),
            ),
          )
        else
          ...logs.map((OperationLogRecord log) => _OperationLogCard(log: log)),
      ],
    );
  }
}

class _LogTypeOption {
  const _LogTypeOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;
}

class _ExportCard extends StatelessWidget {
  const _ExportCard({
    required this.startDate,
    required this.endDate,
    required this.isExporting,
    required this.onPickStart,
    required this.onPickEnd,
    required this.onExport,
  });

  final DateTime startDate;
  final DateTime endDate;
  final bool isExporting;
  final VoidCallback onPickStart;
  final VoidCallback onPickEnd;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Exportar reportes',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Genera un archivo .qsr con ventas, caja, inventario y divisas del periodo seleccionado.',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onPickStart,
                  icon: const Icon(Icons.date_range),
                  label: Text('Desde: ${_formatDate(startDate)}'),
                ),
                OutlinedButton.icon(
                  onPressed: onPickEnd,
                  icon: const Icon(Icons.date_range),
                  label: Text('Hasta: ${_formatDate(endDate)}'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isExporting ? null : onExport,
                icon: isExporting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.file_download_outlined),
                label: Text(isExporting ? 'Exportando...' : 'Exportar reportes (.qsr)'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(value, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _OperationLogCard extends StatelessWidget {
  const _OperationLogCard({required this.log});

  final OperationLogRecord log;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(_iconFor(log.type), size: 20)),
        title: Text(log.title),
        subtitle: Text(
          '${_formatDate(log.createdAt)}\n${log.details}'
          '${log.userName != null ? '\nPor: ${log.userName}' : ''}',
        ),
        isThreeLine: true,
        trailing: Text(
          log.type.replaceAll('_', ' '),
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ),
    );
  }
}

IconData _iconFor(String type) {
  return switch (type) {
    'venta' => Icons.shopping_cart_outlined,
    'compra' => Icons.shopping_bag_outlined,
    'caja_apertura' => Icons.lock_open,
    'caja_cierre' => Icons.lock_outline,
    'caja_ingreso' => Icons.add_circle_outline,
    'caja_egreso' => Icons.remove_circle_outline,
    'entrega_confirmada' => Icons.inventory_2_outlined,
    'entrega_cancelada' => Icons.cancel_outlined,
    'divisas' => Icons.currency_exchange,
    'almacenamiento_purga' => Icons.delete_outline,
    'almacenamiento_backup' => Icons.backup_outlined,
    'almacenamiento_restore' => Icons.restore,
    _ => Icons.receipt_long_outlined,
  };
}

String _formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year}';
}
