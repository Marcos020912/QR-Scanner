import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class CashScreen extends StatefulWidget {
  const CashScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  final _openingController = TextEditingController();
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _openingController.dispose();
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  void _openCash() {
    final opening = double.tryParse(_openingController.text.trim());
    if (opening == null || opening < 0) {
      _showMessage('Monto de apertura invalido.');
      return;
    }

    widget.controller.openCash(openingBalance: opening);
    setState(() {});
  }

  Future<void> _closeCash() async {
    final result = await showDialog<_CloseCashResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CloseCashDialog(controller: widget.controller),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.closeCash(
      realClosingBalance: result.realCashBalance,
      realStoreStockByProductId: result.realStoreStockByProductId,
      realWarehouseStockByProductId: result.realWarehouseStockByProductId,
    );
    setState(() {});
    _showMessage(ok ? 'Caja cerrada con arqueo.' : 'No se pudo cerrar caja.');
  }

  void _addMovement(bool isIncome) {
    final amount = double.tryParse(_amountController.text.trim());
    final reason = _reasonController.text.trim();
    if (amount == null || amount <= 0 || reason.isEmpty) {
      _showMessage('Monto y motivo son obligatorios.');
      return;
    }

    widget.controller.addCashMovement(
      amount: amount,
      reason: reason,
      isIncome: isIncome,
    );
    _amountController.clear();
    _reasonController.clear();
    setState(() {});
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final cash = widget.controller.cash;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('Estado de caja: ${cash.isOpen ? 'Abierta' : 'Cerrada'}'),
        const SizedBox(height: 6),
        Text('Saldo teorico actual: ${cash.currentBalance.toStringAsFixed(2)}'),
        if (!cash.isOpen && cash.realClosingBalance != null) ...<Widget>[
          const SizedBox(height: 8),
          _LastClosureCard(cash: cash),
        ],
        const SizedBox(height: 12),
        if (!cash.isOpen) ...<Widget>[
          TextField(
            controller: _openingController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Monto de apertura'),
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: _openCash, child: const Text('Abrir caja')),
        ] else ...<Widget>[
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Monto'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _reasonController,
            decoration: const InputDecoration(labelText: 'Motivo'),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _addMovement(true),
                  child: const Text('Ingreso'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _addMovement(false),
                  child: const Text('Egreso'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.tonal(
            onPressed: _closeCash,
            child: const Text('Cerrar caja con arqueo'),
          ),
        ],
        const SizedBox(height: 18),
        Text('Movimientos', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (cash.movements.isEmpty)
          const Text('Sin movimientos.')
        else
          ...cash.movements.reversed.map(
            (m) => Card(
              child: ListTile(
                title: Text(
                  '${m.isIncome ? '+' : '-'}${m.amount.toStringAsFixed(2)}',
                ),
                subtitle: Text('${m.reason} | ${m.createdAt}'),
              ),
            ),
          ),
      ],
    );
  }
}

class _LastClosureCard extends StatelessWidget {
  const _LastClosureCard({required this.cash});

  final CashSession cash;

  @override
  Widget build(BuildContext context) {
    final stockDifferences = cash.stockDifferences
        .where((StockCountDifference item) => item.difference != 0)
        .toList(growable: false);
    final storeDiffs = cash.stockDifferences
        .where((StockCountDifference item) => item.storeDifference != 0)
        .toList(growable: false);
    final warehouseDiffs = cash.stockDifferences
        .where((StockCountDifference item) => item.warehouseDifference != 0)
        .toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Ultimo cierre',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text('Real caja: ${cash.realClosingBalance!.toStringAsFixed(2)}'),
            Text(
              'Diferencia caja: ${(cash.cashDifference ?? 0).toStringAsFixed(2)}',
            ),
            if (storeDiffs.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text('Diferencias tienda: ${storeDiffs.length}'),
            ],
            if (warehouseDiffs.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text('Diferencias almacen: ${warehouseDiffs.length}'),
            ],
            if (stockDifferences.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              ...stockDifferences.map((d) => Text(
                '  ${d.productName}: tienda ${d.storeDifference > 0 ? '+' : ''}${d.storeDifference}, almacen ${d.warehouseDifference > 0 ? '+' : ''}${d.warehouseDifference}',
              )),
            ],
          ],
        ),
      ),
    );
  }
}

class _CloseCashDialog extends StatefulWidget {
  const _CloseCashDialog({required this.controller});

  final AppDataController controller;

  @override
  State<_CloseCashDialog> createState() => _CloseCashDialogState();
}

class _CloseCashDialogState extends State<_CloseCashDialog> {
  late final TextEditingController _cashController;
  late final Map<String, TextEditingController> _storeStockControllers;
  late final Map<String, TextEditingController> _warehouseStockControllers;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _cashController = TextEditingController(
      text: widget.controller.cash.currentBalance.toStringAsFixed(2),
    );
    _storeStockControllers = <String, TextEditingController>{
      for (final ProductItem product in widget.controller.products)
        product.id: TextEditingController(
          text: widget.controller.storeStockFor(product.id).toString(),
        ),
    };
    _warehouseStockControllers = <String, TextEditingController>{
      for (final ProductItem product in widget.controller.products)
        product.id: TextEditingController(
          text: widget.controller.warehouseStockFor(product.id).toString(),
        ),
    };
  }

  @override
  void dispose() {
    _cashController.dispose();
    for (final controller in _storeStockControllers.values) {
      controller.dispose();
    }
    for (final controller in _warehouseStockControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final realCash = double.tryParse(
      _cashController.text.trim().replaceAll(',', '.'),
    );
    if (realCash == null || realCash < 0) {
      setState(() => _errorText = 'El monto real de caja no es valido.');
      return;
    }

    final storeStock = <String, int>{};
    final warehouseStock = <String, int>{};
    for (final ProductItem product in widget.controller.products) {
      final storeRaw = _storeStockControllers[product.id]!.text.trim();
      final storeValue = int.tryParse(storeRaw);
      if (storeValue == null || storeValue < 0) {
        setState(
          () => _errorText = 'Stock tienda invalido para ${product.name}.',
        );
        return;
      }
      storeStock[product.id] = storeValue;

      final warehouseRaw = _warehouseStockControllers[product.id]!.text.trim();
      final warehouseValue = int.tryParse(warehouseRaw);
      if (warehouseValue == null || warehouseValue < 0) {
        setState(
          () => _errorText = 'Stock almacen invalido para ${product.name}.',
        );
        return;
      }
      warehouseStock[product.id] = warehouseValue;
    }

    Navigator.of(context).pop(
      _CloseCashResult(
        realCashBalance: realCash,
        realStoreStockByProductId: storeStock,
        realWarehouseStockByProductId: warehouseStock,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.controller.products;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 560,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Cerrar caja con arqueo',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                children: <Widget>[
                  Text(
                    'Caja teorica: ${widget.controller.cash.currentBalance.toStringAsFixed(2)}',
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _cashController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Monto real contado en caja',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Conteo real de inventario',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (products.isEmpty)
                    const Text('No hay productos registrados.')
                  else
                    ...products.map((ProductItem product) {
                      final storeTheoretical =
                          widget.controller.storeStockFor(product.id);
                      final warehouseTheoretical =
                          widget.controller.warehouseStockFor(product.id);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              product.name,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: TextField(
                                    controller: _storeStockControllers[product.id],
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Tienda',
                                      helperText: 'Teorico: $storeTheoretical',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _warehouseStockControllers[product.id],
                                    keyboardType: TextInputType.number,
                                    decoration: InputDecoration(
                                      labelText: 'Almacen',
                                      helperText: 'Teorico: $warehouseTheoretical',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  if (_errorText != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _submit,
                    child: const Text('Confirmar cierre'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CloseCashResult {
  const _CloseCashResult({
    required this.realCashBalance,
    required this.realStoreStockByProductId,
    required this.realWarehouseStockByProductId,
  });

  final double realCashBalance;
  final Map<String, int> realStoreStockByProductId;
  final Map<String, int> realWarehouseStockByProductId;
}
