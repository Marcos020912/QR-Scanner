import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  final Map<String, TextEditingController> _quantityControllers =
      <String, TextEditingController>{};
  String? _selectedProviderId;
  String? _selectedCurrencyId;
  String? _errorText;

  @override
  void dispose() {
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _quantityControllerFor(String productId) {
    return _quantityControllers.putIfAbsent(
      productId,
      () => TextEditingController(),
    );
  }

  ProviderItem? _selectedProviderFrom(List<ProviderItem> providers) {
    if (providers.isEmpty) {
      return null;
    }

    for (final ProviderItem provider in providers) {
      if (provider.id == _selectedProviderId) {
        return provider;
      }
    }

    _selectedProviderId = providers.first.id;
    return providers.first;
  }

  String _productNameFor(String productId) {
    for (final ProductItem product in widget.controller.products) {
      if (product.id == productId) {
        return product.name;
      }
    }
    return 'Producto eliminado';
  }

  CurrencyItem? _selectedCurrencyFrom(List<CurrencyItem> currencies) {
    if (currencies.isEmpty) {
      _selectedCurrencyId = null;
      return null;
    }
    for (final CurrencyItem currency in currencies) {
      if (currency.id == _selectedCurrencyId) {
        return currency;
      }
    }
    final baseCurrency = widget.controller.baseCurrencyOrNull;
    final selected = currencies.contains(baseCurrency)
        ? baseCurrency!
        : currencies.first;
    _selectedCurrencyId = selected.id;
    return selected;
  }

  void _registerPurchase() {
    final provider = _selectedProviderFrom(widget.controller.providers);
    final currency = _selectedCurrencyFrom(widget.controller.currencies);
    if (currency == null) {
      setState(
        () => _errorText =
            'Primero configura al menos una moneda en Panel administrativo > Monedas.',
      );
      return;
    }
    if (provider == null) {
      setState(() => _errorText = 'Primero registra un proveedor.');
      return;
    }

    if (provider.offers.isEmpty) {
      setState(
        () => _errorText = 'Este proveedor no tiene productos asociados.',
      );
      return;
    }

    final quantities = <String, int>{};
    for (final ProviderProductOffer offer in provider.offers) {
      final rawValue = _quantityControllerFor(offer.productId).text.trim();
      if (rawValue.isEmpty) {
        continue;
      }

      final quantity = int.tryParse(rawValue);
      if (quantity == null || quantity < 0) {
        setState(
          () => _errorText =
              'Las cantidades deben ser numeros enteros positivos.',
        );
        return;
      }

      if (quantity > 0) {
        quantities[offer.productId] = quantity;
      }
    }

    if (quantities.isEmpty) {
      setState(
        () =>
            _errorText = 'Ingresa al menos una cantidad comprada mayor que 0.',
      );
      return;
    }

    final ok = widget.controller.recordPurchase(
      providerId: provider.id,
      quantitiesByProductId: quantities,
      currencyId: currency.id,
    );

    if (!ok) {
      setState(
        () => _errorText =
            'No se pudo registrar la compra. Revisa proveedor y productos.',
      );
      return;
    }

    for (final ProviderProductOffer offer in provider.offers) {
      _quantityControllerFor(offer.productId).clear();
    }
    setState(() => _errorText = null);
    _showMessage('Compra registrada como entrega pendiente.');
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
    final selectedProvider = _selectedProviderFrom(providers);
    final currencies = widget.controller.currencies;
    final selectedCurrency = _selectedCurrencyFrom(currencies);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('Realizar compra', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          'Selecciona proveedor, productos y cantidades. La compra genera una entrega pendiente.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (providers.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'No hay proveedores registrados. Crea un proveedor desde Panel administrativo > Proveedores.',
              ),
            ),
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  DropdownButtonFormField<String>(
                    key: ValueKey<String?>(selectedProvider?.id),
                    initialValue: selectedProvider?.id,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Proveedor'),
                    items: providers
                        .map(
                          (ProviderItem provider) => DropdownMenuItem<String>(
                            value: provider.id,
                            child: Text(provider.name),
                          ),
                        )
                        .toList(),
                    onChanged: (String? value) {
                      if (value == null) {
                        return;
                      }
                      setState(() {
                        _selectedProviderId = value;
                        _errorText = null;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  if (selectedCurrency == null)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Configura al menos una moneda antes de registrar compras.',
                        ),
                      ),
                    )
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>(selectedCurrency.id),
                      initialValue: selectedCurrency.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Moneda de compra',
                      ),
                      items: currencies
                          .map(
                            (CurrencyItem currency) => DropdownMenuItem<String>(
                              value: currency.id,
                              child: Text(
                                '${currency.name} (${currency.code})',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (String? value) {
                        if (value == null) {
                          return;
                        }
                        setState(() {
                          _selectedCurrencyId = value;
                          _errorText = null;
                        });
                      },
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'Productos que provee',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (selectedProvider == null ||
                      selectedProvider.offers.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Este proveedor no tiene productos configurados.',
                      ),
                    )
                  else if (selectedCurrency != null)
                    ...selectedProvider.offers.map(
                      (ProviderProductOffer offer) => _PurchaseProductRow(
                        productName: _productNameFor(offer.productId),
                        purchasePrice: widget.controller.convertBaseToCurrency(
                          amount: offer.purchasePrice,
                          currencyId: selectedCurrency.id,
                        ),
                        deliveryPrice: offer.deliveryPrice == null
                            ? null
                            : widget.controller.convertBaseToCurrency(
                                amount: offer.deliveryPrice!,
                                currencyId: selectedCurrency.id,
                              ),
                        currencyCode: selectedCurrency.code,
                        quantityController: _quantityControllerFor(
                          offer.productId,
                        ),
                      ),
                    ),
                  if (_errorText != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed:
                          selectedProvider == null || selectedCurrency == null
                          ? null
                          : _registerPurchase,
                      icon: const Icon(Icons.inventory),
                      label: const Text('Registrar compra'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        Text(
          'Compras generadas',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (widget.controller.purchases.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('Aun no hay compras generadas.'),
            ),
          )
        else
          ...widget.controller.purchases.map(
            (PurchaseRecord purchase) =>
                _PurchaseRecordCard(purchase: purchase),
          ),
      ],
    );
  }
}

class _PurchaseProductRow extends StatelessWidget {
  const _PurchaseProductRow({
    required this.productName,
    required this.purchasePrice,
    required this.currencyCode,
    required this.quantityController,
    this.deliveryPrice,
  });

  final String productName;
  final double purchasePrice;
  final String currencyCode;
  final double? deliveryPrice;
  final TextEditingController quantityController;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(productName, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Precio compra: ${purchasePrice.toStringAsFixed(2)} $currencyCode'
              '${deliveryPrice == null ? '' : ' • Entrega: ${deliveryPrice!.toStringAsFixed(2)} $currencyCode'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: quantityController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Cantidad comprada',
                helperText: 'Deja vacio o 0 si no compras este producto.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchaseRecordCard extends StatelessWidget {
  const _PurchaseRecordCard({required this.purchase});

  final PurchaseRecord purchase;

  @override
  Widget build(BuildContext context) {
    final statusLabel = switch (purchase.status) {
      DeliveryStatus.pending => 'Entrega pendiente',
      DeliveryStatus.completed => 'Entrega completada',
      DeliveryStatus.canceled => 'Entrega cancelada',
    };
    final destination = purchase.destination;
    final destinationLabel = destination == null
        ? null
        : destination == InventoryDestination.store
        ? 'Tienda'
        : 'Almacen';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              purchase.providerName,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              destinationLabel == null
                  ? statusLabel
                  : '$statusLabel • Destino: $destinationLabel',
            ),
            const SizedBox(height: 4),
            Text('Moneda de compra: ${purchase.currencyCode}'),
            const SizedBox(height: 6),
            ...purchase.lines.map((PurchaseLineItem line) {
              final unitPrice =
                  line.purchasePrice / purchase.currencyRateToBase;
              final lineTotal = line.lineTotal / purchase.currencyRateToBase;
              return Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '${line.productName} • ${line.quantity} x ${unitPrice.toStringAsFixed(2)} ${purchase.currencyCode} = ${lineTotal.toStringAsFixed(2)} ${purchase.currencyCode}',
                ),
              );
            }),
            const Divider(),
            Text(
              'Total compra: ${(purchase.total / purchase.currencyRateToBase).toStringAsFixed(2)} ${purchase.currencyCode}',
            ),
          ],
        ),
      ),
    );
  }
}
