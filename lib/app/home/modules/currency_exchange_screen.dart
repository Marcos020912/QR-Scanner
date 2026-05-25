import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class CurrencyExchangeScreen extends StatefulWidget {
  const CurrencyExchangeScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<CurrencyExchangeScreen> createState() => _CurrencyExchangeScreenState();
}

class _CurrencyExchangeScreenState extends State<CurrencyExchangeScreen> {
  final TextEditingController _amountController = TextEditingController();
  String? _fromCurrencyId;
  String? _toCurrencyId;
  String? _errorText;
  bool _affectsCashBalance = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  CurrencyItem _currencyBySelectedId(
    String? id,
    List<CurrencyItem> currencies,
  ) {
    for (final CurrencyItem currency in currencies) {
      if (currency.id == id) {
        return currency;
      }
    }
    return currencies.first;
  }

  double? get _amount => _parseMoney(_amountController.text);

  double _convertedAmount() {
    final amount = _amount;
    final currencies = widget.controller.currencies;
    if (amount == null || currencies.length < 2) {
      return 0;
    }
    final from = _currencyBySelectedId(_fromCurrencyId, currencies);
    final to = _currencyBySelectedId(_toCurrencyId, currencies);
    return widget.controller.convertCurrency(
      amount: amount,
      fromCurrencyId: from.id,
      toCurrencyId: to.id,
    );
  }

  void _registerExchange() {
    final currencies = widget.controller.currencies;
    if (currencies.length < 2) {
      setState(() => _errorText = 'Necesitas al menos dos monedas.');
      return;
    }

    final from = _currencyBySelectedId(_fromCurrencyId, currencies);
    final to = _currencyBySelectedId(_toCurrencyId, currencies);
    final amount = _amount;
    if (from.id == to.id) {
      setState(() => _errorText = 'Selecciona monedas diferentes.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _errorText = 'El monto debe ser mayor que 0.');
      return;
    }

    final record = widget.controller.recordCurrencyExchange(
      fromCurrencyId: from.id,
      toCurrencyId: to.id,
      fromAmount: amount,
      affectsCashBalance: _affectsCashBalance,
    );
    if (record == null) {
      setState(() => _errorText = 'No se pudo registrar el cambio.');
      return;
    }

    _amountController.clear();
    setState(() => _errorText = null);
    _showMessage('Cambio registrado.');
  }

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final currencies = widget.controller.currencies;
    if (currencies.isEmpty) {
      return const Center(child: Text('No hay monedas configuradas.'));
    }

    _fromCurrencyId ??= currencies.first.id;
    _toCurrencyId ??= currencies.length > 1
        ? currencies[1].id
        : currencies.first.id;
    final from = _currencyBySelectedId(_fromCurrencyId, currencies);
    final to = _currencyBySelectedId(_toCurrencyId, currencies);
    final converted = _convertedAmount();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text(
          'Cambio de divisas',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Convierte entre monedas usando la moneda base ${widget.controller.baseCurrency.code} como puente.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  key: ValueKey<String>('from-${from.id}'),
                  initialValue: from.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Entrego'),
                  items: currencies
                      .map(
                        (CurrencyItem currency) => DropdownMenuItem<String>(
                          value: currency.id,
                          child: Text('${currency.name} (${currency.code})'),
                        ),
                      )
                      .toList(),
                  onChanged: (String? value) {
                    if (value == null) {
                      return;
                    }
                    setState(() {
                      _fromCurrencyId = value;
                      _errorText = null;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Monto'),
                  onChanged: (_) => setState(() => _errorText = null),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>('to-${to.id}'),
                  initialValue: to.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Recibo'),
                  items: currencies
                      .map(
                        (CurrencyItem currency) => DropdownMenuItem<String>(
                          value: currency.id,
                          child: Text('${currency.name} (${currency.code})'),
                        ),
                      )
                      .toList(),
                  onChanged: (String? value) {
                    if (value == null) {
                      return;
                    }
                    setState(() {
                      _toCurrencyId = value;
                      _errorText = null;
                    });
                  },
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  title: const Text('Descontar del saldo de caja'),
                  subtitle: Text(
                    _affectsCashBalance
                        ? 'Se descuenta el equivalente en ${widget.controller.baseCurrency.code} del saldo actual'
                        : 'Solo registra la transaccion (dinero personal)',
                  ),
                  value: _affectsCashBalance,
                  onChanged: (bool? value) {
                    setState(() => _affectsCashBalance = value ?? false);
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 8),
                Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Resultado: ${converted.toStringAsFixed(2)} ${to.code}',
                      style: Theme.of(context).textTheme.titleMedium,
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
                    onPressed: _registerExchange,
                    icon: const Icon(Icons.currency_exchange),
                    label: const Text('Registrar cambio'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Cambios registrados',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        if (widget.controller.currencyExchanges.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('Aun no hay cambios registrados.'),
            ),
          )
        else
          ...widget.controller.currencyExchanges.map(
            (CurrencyExchangeRecord exchange) => Card(
              child: ListTile(
                leading: Icon(
                  Icons.currency_exchange,
                  color: exchange.affectsCashBalance
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outline,
                ),
                title: Text(
                  '${exchange.fromAmount.toStringAsFixed(2)} ${exchange.fromCurrencyCode} -> ${exchange.toAmount.toStringAsFixed(2)} ${exchange.toCurrencyCode}',
                ),
                subtitle: Text(
                  exchange.affectsCashBalance
                      ? 'Afecto caja'
                      : 'Personal',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

double? _parseMoney(String rawValue) {
  final normalized = rawValue.trim().replaceAll(',', '.');
  if (normalized.isEmpty) {
    return null;
  }
  return double.tryParse(normalized);
}
