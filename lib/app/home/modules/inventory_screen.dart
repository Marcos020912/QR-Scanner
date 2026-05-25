import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  Future<void> _editQuantity({
    required ProductItem product,
    required bool isWarehouse,
  }) async {
    final currentQuantity = isWarehouse
        ? widget.controller.warehouseStockFor(product.id)
        : widget.controller.storeStockFor(product.id);
    final locationName = isWarehouse ? 'almacen' : 'tienda';

    final result = await showDialog<int>(
      context: context,
      builder: (_) => _QuantityDialog(
        title: 'Editar cantidad en $locationName',
        initialQuantity: currentQuantity,
        actionLabel: 'Guardar',
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = isWarehouse
        ? widget.controller.setWarehouseStock(
            productId: product.id,
            quantity: result,
          )
        : widget.controller.setStoreStock(
            productId: product.id,
            quantity: result,
          );

    if (!ok) {
      _showMessage('No se pudo actualizar la cantidad.');
      return;
    }
    _showMessage(
      'Cantidad actualizada en ${isWarehouse ? 'almacen' : 'tienda'}.',
    );
  }

  Future<void> _transferToStore(ProductItem product) async {
    final available = widget.controller.warehouseStockFor(product.id);
    if (available <= 0) {
      _showMessage('No hay stock en almacen para transferir.');
      return;
    }

    final result = await showDialog<int>(
      context: context,
      builder: (_) => _QuantityDialog(
        title: 'Transferir a tienda',
        subtitle:
            'Disponible en almacen: $available\nProducto: ${product.name}',
        initialQuantity: 1,
        actionLabel: 'Transferir',
        allowZero: false,
        maxQuantity: available,
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.transferFromWarehouseToStore(
      productId: product.id,
      quantity: result,
    );
    if (!ok) {
      _showMessage('Transferencia invalida. Revisa cantidad disponible.');
      return;
    }

    _showMessage('Transferencia realizada correctamente.');
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Inventario',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const TabBar(
            tabs: <Tab>[
              Tab(text: 'Almacen'),
              Tab(text: 'Tienda'),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _InventoryList(
                  products: widget.controller.products,
                  quantityForProduct: widget.controller.warehouseStockFor,
                  onEditQuantity: (ProductItem product) {
                    _editQuantity(product: product, isWarehouse: true);
                  },
                  onTransferToStore: _transferToStore,
                  emptyLabel: 'No hay productos en catalogo.',
                ),
                _InventoryList(
                  products: widget.controller.products,
                  quantityForProduct: widget.controller.storeStockFor,
                  onEditQuantity: (ProductItem product) {
                    _editQuantity(product: product, isWarehouse: false);
                  },
                  emptyLabel: 'No hay productos en catalogo.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InventoryList extends StatelessWidget {
  const _InventoryList({
    required this.products,
    required this.quantityForProduct,
    required this.onEditQuantity,
    required this.emptyLabel,
    this.onTransferToStore,
  });

  final List<ProductItem> products;
  final int Function(String productId) quantityForProduct;
  final ValueChanged<ProductItem> onEditQuantity;
  final ValueChanged<ProductItem>? onTransferToStore;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(emptyLabel),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: products.length,
      itemBuilder: (BuildContext context, int index) {
        final product = products[index];
        final quantity = quantityForProduct(product.id);
        final barcode = product.barcode?.trim();

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  product.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  barcode == null || barcode.isEmpty
                      ? 'Codigo de barras: sin definir'
                      : 'Codigo de barras: $barcode',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Chip(
                      label: Text('Disponible: $quantity'),
                      visualDensity: VisualDensity.compact,
                    ),
                    OutlinedButton.icon(
                      onPressed: () => onEditQuantity(product),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar cantidad'),
                    ),
                    if (onTransferToStore != null)
                      FilledButton.icon(
                        onPressed: quantity <= 0
                            ? null
                            : () => onTransferToStore!(product),
                        icon: const Icon(Icons.redo),
                        label: Text(
                          quantity <= 0 ? 'Sin stock' : 'Transferir a tienda',
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({
    required this.title,
    required this.initialQuantity,
    required this.actionLabel,
    this.subtitle,
    this.allowZero = true,
    this.maxQuantity,
  });

  final String title;
  final String? subtitle;
  final int initialQuantity;
  final String actionLabel;
  final bool allowZero;
  final int? maxQuantity;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final TextEditingController _quantityController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(
      text: widget.initialQuantity.toString(),
    );
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _submit() {
    final quantity = int.tryParse(_quantityController.text.trim());
    if (quantity == null ||
        quantity < 0 ||
        (!widget.allowZero && quantity == 0) ||
        (widget.maxQuantity != null && quantity > widget.maxQuantity!)) {
      setState(() {
        if (quantity != null &&
            widget.maxQuantity != null &&
            quantity > widget.maxQuantity!) {
          _error = 'No puedes transferir mas de ${widget.maxQuantity}.';
        } else {
          _error = widget.allowZero
              ? 'Ingresa una cantidad valida (0 o mayor).'
              : 'Ingresa una cantidad valida (1 o mayor).';
        }
      });
      return;
    }
    Navigator.of(context).pop(quantity);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.subtitle != null) ...<Widget>[
            Text(widget.subtitle!),
            const SizedBox(height: 8),
          ],
          TextField(
            controller: _quantityController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Cantidad',
              helperText: widget.maxQuantity == null
                  ? null
                  : 'Maximo disponible: ${widget.maxQuantity}',
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.actionLabel)),
      ],
    );
  }
}
