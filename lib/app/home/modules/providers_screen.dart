import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class ProvidersScreen extends StatefulWidget {
  const ProvidersScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<ProvidersScreen> createState() => _ProvidersScreenState();
}

class _ProvidersScreenState extends State<ProvidersScreen> {
  Future<void> _openCreateDialog() async {
    final products = widget.controller.products;
    if (products.isEmpty) {
      _showMessage('Primero agrega productos para crear proveedores.');
      return;
    }

    final result = await showDialog<_ProviderFormResult>(
      context: context,
      builder: (_) =>
          _ProviderFormDialog(title: 'Nuevo proveedor', products: products),
    );
    if (!mounted || result == null) {
      return;
    }

    widget.controller.addProvider(name: result.name, offers: result.offers);
    _showMessage('Proveedor creado.');
  }

  Future<void> _openEditDialog(ProviderItem provider) async {
    final products = widget.controller.products;
    if (products.isEmpty) {
      _showMessage('No hay productos disponibles para editar proveedores.');
      return;
    }

    final result = await showDialog<_ProviderFormResult>(
      context: context,
      builder: (_) => _ProviderFormDialog(
        title: 'Editar proveedor',
        products: products,
        provider: provider,
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.updateProvider(
      providerId: provider.id,
      name: result.name,
      offers: result.offers,
    );
    _showMessage(ok ? 'Proveedor actualizado.' : 'No se pudo actualizar.');
  }

  Future<void> _confirmDeleteProvider(ProviderItem provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Eliminar proveedor'),
        content: Text(
          'Seguro que deseas eliminar "${provider.name}"? Esta accion no se puede deshacer.',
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

    final ok = widget.controller.deleteProvider(provider.id);
    _showMessage(ok ? 'Proveedor eliminado.' : 'No se pudo eliminar.');
  }

  String _productNameFor(String productId) {
    for (final ProductItem product in widget.controller.products) {
      if (product.id == productId) {
        return product.name;
      }
    }
    return 'Producto eliminado';
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final providers = widget.controller.providers;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateDialog,
        tooltip: 'Nuevo proveedor',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Proveedores', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Toca una tarjeta para editar nombre, productos y precios.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (providers.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('Aun no hay proveedores registrados.'),
              ),
            ),
          ...providers.map(
            (ProviderItem provider) => Card(
              child: ListTile(
                onTap: () => _openEditDialog(provider),
                title: Text(provider.name),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: provider.offers.isEmpty
                      ? const Text('Sin productos asociados.')
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: provider.offers
                              .map(
                                (ProviderProductOffer offer) => Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text(
                                    '${_productNameFor(offer.productId)} • Compra: ${offer.purchasePrice.toStringAsFixed(2)}'
                                    '${offer.deliveryPrice == null ? '' : ' • Entrega: ${offer.deliveryPrice!.toStringAsFixed(2)}'}',
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
                trailing: IconButton(
                  tooltip: 'Eliminar proveedor',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _confirmDeleteProvider(provider),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderFormDialog extends StatefulWidget {
  const _ProviderFormDialog({
    required this.title,
    required this.products,
    this.provider,
  });

  final String title;
  final List<ProductItem> products;
  final ProviderItem? provider;

  @override
  State<_ProviderFormDialog> createState() => _ProviderFormDialogState();
}

class _ProviderFormDialogState extends State<_ProviderFormDialog> {
  late final TextEditingController _nameController;
  final Set<String> _selectedProductIds = <String>{};
  final Map<String, TextEditingController> _purchasePriceControllers =
      <String, TextEditingController>{};
  final Map<String, TextEditingController> _deliveryPriceControllers =
      <String, TextEditingController>{};
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final provider = widget.provider;
    _nameController = TextEditingController(text: provider?.name ?? '');

    for (final ProductItem product in widget.products) {
      final existingOffer = _offerFor(product.id);
      if (existingOffer != null) {
        _selectedProductIds.add(product.id);
      }
      _purchasePriceControllers[product.id] = TextEditingController(
        text: existingOffer?.purchasePrice.toStringAsFixed(2) ?? '',
      );
      _deliveryPriceControllers[product.id] = TextEditingController(
        text: existingOffer?.deliveryPrice?.toStringAsFixed(2) ?? '',
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final controller in _purchasePriceControllers.values) {
      controller.dispose();
    }
    for (final controller in _deliveryPriceControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  ProviderProductOffer? _offerFor(String productId) {
    final offers = widget.provider?.offers ?? <ProviderProductOffer>[];
    for (final ProviderProductOffer offer in offers) {
      if (offer.productId == productId) {
        return offer;
      }
    }
    return null;
  }

  void _toggleProduct(String productId, bool? selected) {
    setState(() {
      if (selected ?? false) {
        _selectedProductIds.add(productId);
      } else {
        _selectedProductIds.remove(productId);
      }
    });
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'El nombre es obligatorio.');
      return;
    }
    if (_selectedProductIds.isEmpty) {
      setState(() => _errorText = 'Selecciona al menos un producto.');
      return;
    }

    final offers = <ProviderProductOffer>[];
    for (final String productId in _selectedProductIds) {
      final purchaseText = _purchasePriceControllers[productId]!.text.trim();
      final deliveryText = _deliveryPriceControllers[productId]!.text.trim();
      final purchasePrice = double.tryParse(purchaseText);
      final deliveryPrice = deliveryText.isEmpty
          ? null
          : double.tryParse(deliveryText);

      if (purchasePrice == null || purchasePrice <= 0) {
        setState(
          () => _errorText =
              'Cada producto seleccionado necesita precio de compra mayor que 0.',
        );
        return;
      }
      if (deliveryText.isNotEmpty &&
          (deliveryPrice == null || deliveryPrice < 0)) {
        setState(
          () => _errorText =
              'El precio de entrega debe ser un numero valido o dejarse vacio.',
        );
        return;
      }

      offers.add(
        ProviderProductOffer(
          productId: productId,
          purchasePrice: purchasePrice,
          deliveryPrice: deliveryPrice,
        ),
      );
    }

    offers.sort(
      (ProviderProductOffer a, ProviderProductOffer b) =>
          a.productId.compareTo(b.productId),
    );

    Navigator.of(context).pop(_ProviderFormResult(name: name, offers: offers));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            const SizedBox(height: 12),
            Text(
              'Productos que provee',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: Scrollbar(
                child: ListView(
                  shrinkWrap: true,
                  children: widget.products
                      .map(
                        (ProductItem product) => _ProductOfferTile(
                          product: product,
                          selected: _selectedProductIds.contains(product.id),
                          purchaseController:
                              _purchasePriceControllers[product.id]!,
                          deliveryController:
                              _deliveryPriceControllers[product.id]!,
                          onChanged: (bool? value) {
                            _toggleProduct(product.id, value);
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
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
          child: Text(widget.provider == null ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _ProductOfferTile extends StatelessWidget {
  const _ProductOfferTile({
    required this.product,
    required this.selected,
    required this.purchaseController,
    required this.deliveryController,
    required this.onChanged,
  });

  final ProductItem product;
  final bool selected;
  final TextEditingController purchaseController;
  final TextEditingController deliveryController;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          children: <Widget>[
            CheckboxListTile(
              dense: true,
              value: selected,
              onChanged: onChanged,
              title: Text(product.name),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (selected)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: <Widget>[
                    TextField(
                      controller: purchaseController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Precio de compra',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: deliveryController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Precio de entrega (opcional)',
                      ),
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

class _ProviderFormResult {
  const _ProviderFormResult({required this.name, required this.offers});

  final String name;
  final List<ProviderProductOffer> offers;
}
