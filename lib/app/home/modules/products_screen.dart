import 'package:flutter/material.dart';

import '../../../shared/widgets/barcode_scanner_screen.dart';
import '../app_data_controller.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  Future<void> _openCreateDialog() async {
    final result = await showDialog<_ProductFormResult>(
      context: context,
      builder: (_) => const _ProductFormDialog(title: 'Nuevo producto'),
    );
    if (!mounted || result == null) {
      return;
    }

    widget.controller.addProduct(
      name: result.name,
      price: result.price,
      barcode: result.barcode,
    );
    _showMessage('Producto creado.');
  }

  Future<void> _openEditDialog(ProductItem product) async {
    final result = await showDialog<_ProductFormResult>(
      context: context,
      builder: (_) =>
          _ProductFormDialog(title: 'Editar producto', product: product),
    );
    if (!mounted || result == null) {
      return;
    }

    widget.controller.updateProduct(
      productId: product.id,
      name: result.name,
      price: result.price,
      barcode: result.barcode,
    );
    _showMessage('Producto actualizado.');
  }

  Future<void> _confirmDeleteProduct(ProductItem product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text(
          'Seguro que deseas eliminar "${product.name}"?\n\nEsta accion no se puede deshacer.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final ok = widget.controller.deleteProduct(product.id);
    _showMessage(ok ? 'Producto eliminado.' : 'No se pudo eliminar.');
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.controller.products;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateDialog,
        tooltip: 'Nuevo producto',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Catalogo', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Toca una tarjeta para editar nombre y precio. El stock se gestiona en Inventario.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Aun no hay productos registrados.'),
              ),
            ),
          ...products.map(
            (ProductItem product) => Card(
              child: ListTile(
                onTap: () => _openEditDialog(product),
                title: Text(product.name),
                subtitle: Text(
                  product.barcode == null || product.barcode!.isEmpty
                      ? 'Cod. barras: sin definir • Stock en Inventario'
                      : 'Cod. barras: ${product.barcode} • Stock en Inventario',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('\$${product.price.toStringAsFixed(2)}'),
                    IconButton(
                      tooltip: 'Eliminar producto',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _confirmDeleteProduct(product),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({required this.title, this.product});

  final String title;
  final ProductItem? product;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  String? _barcode;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product?.name ?? '');
    _priceController = TextEditingController(
      text: widget.product?.price.toStringAsFixed(2) ?? '',
    );
    _barcode = widget.product?.barcode;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final scanned = await scanBarcodeText(context);
    if (!mounted || scanned == null || scanned.trim().isEmpty) {
      return;
    }
    setState(() {
      _barcode = scanned.trim();
      _errorText = null;
    });
  }

  void _clearBarcode() {
    setState(() {
      _barcode = null;
      _errorText = null;
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    final price = double.tryParse(_priceController.text.trim());
    final barcode = _barcode?.trim() ?? '';

    if (name.isEmpty) {
      setState(() => _errorText = 'El nombre es obligatorio.');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _errorText = 'El precio debe ser mayor que 0.');
      return;
    }

    Navigator.of(context).pop(
      _ProductFormResult(
        name: name,
        price: price,
        barcode: barcode.isEmpty ? null : barcode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Precio'),
            ),
            const SizedBox(height: 10),
            _BarcodeValueField(
              barcode: _barcode,
              onScan: _scanBarcode,
              onClear: _barcode == null || _barcode!.isEmpty
                  ? null
                  : _clearBarcode,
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
        FilledButton(
          onPressed: _submit,
          child: Text(widget.product == null ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _BarcodeValueField extends StatelessWidget {
  const _BarcodeValueField({
    required this.barcode,
    required this.onScan,
    required this.onClear,
  });

  final String? barcode;
  final VoidCallback onScan;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final value = barcode?.trim();
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Código de barras',
        helperText:
            'No se edita manualmente: usa el scanner o limpia el valor.',
        border: OutlineInputBorder(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SelectableText(
            value == null || value.isEmpty ? 'Sin código escaneado' : value,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: onScan,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Escanear'),
              ),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.clear),
                label: const Text('Eliminar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProductFormResult {
  const _ProductFormResult({
    required this.name,
    required this.price,
    required this.barcode,
  });

  final String name;
  final double price;
  final String? barcode;
}
