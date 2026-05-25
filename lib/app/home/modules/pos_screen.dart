import 'package:flutter/material.dart';

import '../../../shared/widgets/barcode_scanner_screen.dart';
import '../app_data_controller.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  String? _customerName;
  final List<SaleLineItem> _lines = <SaleLineItem>[];

  Future<void> _openAddItemDialog() async {
    final availableProducts = widget.controller.products
        .where((ProductItem product) => _availableStockFor(product.id) > 0)
        .toList();

    if (availableProducts.isEmpty) {
      _showMessage('No hay productos con stock disponible en tienda.');
      return;
    }

    final result = await showDialog<_SaleItemFormResult>(
      context: context,
      builder: (_) => _AddSaleItemDialog(
        products: availableProducts,
        availableStockFor: _availableStockFor,
        initialCustomerName: _customerName ?? '',
      ),
    );

    if (!mounted || result == null) {
      return;
    }

    _customerName = result.customerName.trim().isEmpty
        ? null
        : result.customerName.trim();
    _lines.add(
      SaleLineItem(
        productId: result.product.id,
        productName: result.product.name,
        quantity: result.quantity,
        unitPrice: result.product.price,
      ),
    );
    setState(() {});
  }

  Future<void> _confirmSale() async {
    final total = _invoiceTotal;
    final customer = _resolvedCustomerName;

    final payment = await showDialog<_PaymentFormResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ConfirmSaleDialog(
        customerName: customer,
        lines: _lines,
        total: total,
      ),
    );

    if (!mounted || payment == null) {
      return;
    }

    final ok = widget.controller.recordSale(
      customerName: customer,
      lines: List<SaleLineItem>.from(_lines),
      cashAmount: total - payment.transferAmount,
      transferAmount: payment.transferAmount,
    );

    if (!ok) {
      _showMessage('No se pudo registrar la venta.');
      return;
    }

    _lines.clear();
    _customerName = null;
    setState(() {});
    _showMessage('Venta registrada correctamente.');
  }

  int _availableStockFor(String productId) {
    final product = widget.controller.products.firstWhere(
      (ProductItem p) => p.id == productId,
    );
    final reserved = _lines
        .where((SaleLineItem line) => line.productId == productId)
        .fold<int>(0, (int sum, SaleLineItem line) => sum + line.quantity);
    return product.stock - reserved;
  }

  double get _invoiceTotal => _lines.fold<double>(
    0,
    (double sum, SaleLineItem line) => sum + line.lineTotal,
  );

  String get _resolvedCustomerName {
    final customer = _customerName?.trim();
    if (customer == null || customer.isEmpty) {
      return 'Cliente General';
    }
    return customer;
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.cash.isOpen) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Nueva venta', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'La caja esta cerrada. Debes abrir la caja desde el Panel de operaciones antes de realizar ventas.',
              ),
            ),
          ),
        ],
      );
    }

    final hasAvailableProducts = widget.controller.products.any(
      (ProductItem product) => _availableStockFor(product.id) > 0,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('Nueva venta', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: Text(_resolvedCustomerName),
            subtitle: const Text('Cliente de la factura'),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: hasAvailableProducts ? _openAddItemDialog : null,
            icon: const Icon(Icons.add_shopping_cart),
            label: const Text('Agregar item'),
          ),
        ),
        const SizedBox(height: 18),
        Text('Items del ticket', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (_lines.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('No hay items agregados.'),
            ),
          )
        else
          ..._lines.asMap().entries.map(
            (entry) => Card(
              child: ListTile(
                title: Text(entry.value.productName),
                subtitle: Text(
                  'Cant: ${entry.value.quantity} x ${entry.value.unitPrice.toStringAsFixed(2)}',
                ),
                trailing: IconButton(
                  tooltip: 'Eliminar item',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    _lines.removeAt(entry.key);
                    setState(() {});
                  },
                ),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          'Total: ${_invoiceTotal.toStringAsFixed(2)}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _lines.isEmpty ? null : _confirmSale,
          child: const Text('Confirmar venta'),
        ),
      ],
    );
  }
}

class _AddSaleItemDialog extends StatefulWidget {
  const _AddSaleItemDialog({
    required this.products,
    required this.availableStockFor,
    required this.initialCustomerName,
  });

  final List<ProductItem> products;
  final int Function(String productId) availableStockFor;
  final String initialCustomerName;

  @override
  State<_AddSaleItemDialog> createState() => _AddSaleItemDialogState();
}

class _AddSaleItemDialogState extends State<_AddSaleItemDialog> {
  late final TextEditingController _customerController;
  late final TextEditingController _quantityController;
  late ProductItem _selectedProduct;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _customerController = TextEditingController(
      text: widget.initialCustomerName,
    );
    _quantityController = TextEditingController(text: '1');
    _selectedProduct = widget.products.first;
  }

  @override
  void dispose() {
    _customerController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _scanProductBarcode() async {
    final scanned = await scanBarcodeText(context);
    if (!mounted || scanned == null || scanned.trim().isEmpty) {
      return;
    }

    final normalized = scanned.trim();
    ProductItem? found;
    for (final ProductItem product in widget.products) {
      if ((product.barcode ?? '').trim() == normalized) {
        found = product;
        break;
      }
    }

    if (found == null) {
      setState(
        () => _errorText = 'No hay producto con codigo de barras $normalized.',
      );
      return;
    }

    final available = widget.availableStockFor(found.id);
    if (available <= 0) {
      setState(
        () =>
            _errorText = '${found!.name} no tiene stock disponible en tienda.',
      );
      return;
    }

    setState(() {
      _selectedProduct = found!;
      _errorText = null;
    });
  }

  void _submit() {
    final quantity = int.tryParse(_quantityController.text.trim());
    final available = widget.availableStockFor(_selectedProduct.id);

    if (quantity == null || quantity <= 0) {
      setState(() => _errorText = 'La cantidad debe ser mayor que 0.');
      return;
    }

    if (quantity > available) {
      setState(
        () => _errorText = 'Solo hay $available unidad(es) disponibles.',
      );
      return;
    }

    Navigator.of(context).pop(
      _SaleItemFormResult(
        customerName: _customerController.text,
        product: _selectedProduct,
        quantity: quantity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final available = widget.availableStockFor(_selectedProduct.id);

    return AlertDialog(
      title: const Text('Agregar item'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _customerController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Cliente (opcional)',
              ),
            ),
            const SizedBox(height: 10),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Producto'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<ProductItem>(
                  isExpanded: true,
                  value: _selectedProduct,
                  items: widget.products
                      .map(
                        (ProductItem product) => DropdownMenuItem<ProductItem>(
                          value: product,
                          child: Text(
                            '${product.name} (disp. ${widget.availableStockFor(product.id)})',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (ProductItem? value) {
                    if (value == null) {
                      return;
                    }
                    setState(() {
                      _selectedProduct = value;
                      _errorText = null;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _scanProductBarcode,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Buscar producto por código de barras'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _quantityController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Cantidad',
                helperText: 'Disponible: $available',
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Agregar')),
      ],
    );
  }
}

class _ConfirmSaleDialog extends StatefulWidget {
  const _ConfirmSaleDialog({
    required this.customerName,
    required this.lines,
    required this.total,
  });

  final String customerName;
  final List<SaleLineItem> lines;
  final double total;

  @override
  State<_ConfirmSaleDialog> createState() => _ConfirmSaleDialogState();
}

class _ConfirmSaleDialogState extends State<_ConfirmSaleDialog> {
  final TextEditingController _cashController = TextEditingController();
  final TextEditingController _transferController = TextEditingController();
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _cashController.addListener(_refreshAmounts);
    _transferController.addListener(_refreshAmounts);
  }

  @override
  void dispose() {
    _cashController
      ..removeListener(_refreshAmounts)
      ..dispose();
    _transferController
      ..removeListener(_refreshAmounts)
      ..dispose();
    super.dispose();
  }

  double? get _cashAmount => _parseMoney(_cashController.text);
  double? get _transferAmount => _parseMoney(_transferController.text);

  double get _totalPaid => (_cashAmount ?? 0) + (_transferAmount ?? 0);
  double get _change => _totalPaid - widget.total;

  void _refreshAmounts() {
    setState(() {
      _errorText = null;
    });
  }

  void _submit() {
    final cashAmount = _cashAmount;
    final transferAmount = _transferAmount;

    if (transferAmount == null ||
        transferAmount <= 0 ||
        transferAmount >= widget.total) {
      setState(
        () => _errorText =
            'La transferencia debe ser mayor que 0 y menor que el total.',
      );
      return;
    }

    if (cashAmount == null || cashAmount <= 0) {
      setState(() => _errorText = 'El efectivo debe ser mayor que 0.');
      return;
    }

    if (cashAmount + transferAmount < widget.total) {
      setState(
        () => _errorText =
            'La suma de efectivo y transferencia no cubre el total.',
      );
      return;
    }

    Navigator.of(context).pop(
      _PaymentFormResult(
        cashReceived: cashAmount,
        transferAmount: transferAmount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirmar venta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Cliente: ${widget.customerName}'),
            const SizedBox(height: 8),
            Text('Factura', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            ...widget.lines.map(
              (SaleLineItem line) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${line.productName} • ${line.quantity} x ${line.unitPrice.toStringAsFixed(2)} = ${line.lineTotal.toStringAsFixed(2)}',
                ),
              ),
            ),
            const Divider(),
            Text(
              'Total: ${widget.total.toStringAsFixed(2)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cashController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Cantidad en efectivo',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _transferController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Cantidad en transferencia',
              ),
            ),
            if (_change > 0) ...<Widget>[
              const SizedBox(height: 10),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Vuelto a entregar: ${_change.toStringAsFixed(2)}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ),
            ],
            if (_errorText != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Confirmar')),
      ],
    );
  }
}

class _SaleItemFormResult {
  const _SaleItemFormResult({
    required this.customerName,
    required this.product,
    required this.quantity,
  });

  final String customerName;
  final ProductItem product;
  final int quantity;
}

class _PaymentFormResult {
  const _PaymentFormResult({
    required this.cashReceived,
    required this.transferAmount,
  });

  final double cashReceived;
  final double transferAmount;
}

double? _parseMoney(String rawValue) {
  final normalized = rawValue.trim().replaceAll(',', '.');
  if (normalized.isEmpty) {
    return null;
  }
  return double.tryParse(normalized);
}
