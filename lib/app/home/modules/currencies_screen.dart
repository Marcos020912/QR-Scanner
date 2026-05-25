import 'package:flutter/material.dart';

import '../app_data_controller.dart';

class CurrenciesScreen extends StatefulWidget {
  const CurrenciesScreen({required this.controller, super.key});

  final AppDataController controller;

  @override
  State<CurrenciesScreen> createState() => _CurrenciesScreenState();
}

class _CurrenciesScreenState extends State<CurrenciesScreen> {
  Future<void> _openCreateDialog() async {
    final result = await showDialog<_CurrencyFormResult>(
      context: context,
      builder: (_) => _CurrencyFormDialog(
        title: 'Nueva moneda',
        baseCurrencyCode: widget.controller.baseCurrency.code,
        isBase: widget.controller.currencies.isEmpty,
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.addCurrency(
      name: result.name,
      code: result.code,
      rateToBase: result.rateToBase,
    );
    _showMessage(ok ? 'Moneda creada.' : 'No se pudo crear la moneda.');
  }

  Future<void> _openEditDialog(CurrencyItem currency) async {
    final result = await showDialog<_CurrencyFormResult>(
      context: context,
      builder: (_) => _CurrencyFormDialog(
        title: 'Editar moneda',
        currency: currency,
        isBase: currency.id == widget.controller.baseCurrency.id,
        baseCurrencyCode: widget.controller.baseCurrency.code,
      ),
    );
    if (!mounted || result == null) {
      return;
    }

    final ok = widget.controller.updateCurrency(
      currencyId: currency.id,
      name: result.name,
      code: result.code,
      rateToBase: result.rateToBase,
    );
    _showMessage(ok ? 'Moneda actualizada.' : 'No se pudo actualizar.');
  }

  Future<void> _confirmDelete(CurrencyItem currency) async {
    if (currency.id == widget.controller.baseCurrency.id) {
      _showMessage('No puedes eliminar la moneda base.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Eliminar moneda'),
        content: Text(
          'Seguro que deseas eliminar ${currency.name} (${currency.code})?',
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

    final ok = widget.controller.deleteCurrency(currency.id);
    _showMessage(ok ? 'Moneda eliminada.' : 'No se pudo eliminar.');
  }

  Future<void> _setAsBase(CurrencyItem currency) async {
    if (currency.id == widget.controller.baseCurrency.id) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Cambiar moneda base'),
        content: Text(
          'La moneda base pasara a ser ${currency.code}. Si un producto vale 1 ${widget.controller.baseCurrency.code}, ahora valdra ${(1 / currency.rateToBase).toStringAsFixed(4)} ${currency.code}. Las tasas se recalcularan contra la nueva base.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cambiar base'),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) {
      return;
    }

    final ok = widget.controller.setBaseCurrency(currency.id);
    _showMessage(ok ? 'Moneda base actualizada.' : 'No se pudo cambiar.');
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
    final baseCurrency = widget.controller.baseCurrency;
    final hasCurrencies = currencies.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreateDialog,
        tooltip: 'Nueva moneda',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Monedas', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            hasCurrencies
                ? 'La moneda base es ${baseCurrency.code}. Las ventas se hacen en moneda base; las compras pueden hacerse en cualquier moneda.'
                : 'Aun no hay monedas. Crea la primera moneda; automaticamente sera la moneda base.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Moneda base',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Selecciona aqui la moneda principal del negocio. Al cambiarla se convertirán precios y tasas.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  if (!hasCurrencies)
                    const Text(
                      'Pulsa + para crear la primera moneda. Su tasa se guardara como 1 porque sera la base inicial.',
                    )
                  else
                    DropdownButtonFormField<String>(
                      key: ValueKey<String>('base-${baseCurrency.id}'),
                      initialValue: baseCurrency.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Moneda base actual',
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
                        if (value == null || value == baseCurrency.id) {
                          return;
                        }
                        final selected = currencies.firstWhere(
                          (CurrencyItem currency) => currency.id == value,
                        );
                        _setAsBase(selected);
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (currencies.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text('No hay monedas registradas.'),
              ),
            ),
          ...currencies.map((CurrencyItem currency) {
            final isBase = currency.id == baseCurrency.id;
            return Card(
              child: InkWell(
                onTap: () => _openEditDialog(currency),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${currency.name} (${currency.code})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (isBase)
                            const Chip(
                              label: Text('Base'),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isBase
                            ? 'Cambio a moneda base: 1'
                            : '1 ${currency.code} = ${currency.rateToBase.toStringAsFixed(6)} ${baseCurrency.code}',
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: isBase
                                ? null
                                : () => _setAsBase(currency),
                            icon: const Icon(Icons.flag_outlined),
                            label: const Text('Definir base'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openEditDialog(currency),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Editar'),
                          ),
                          OutlinedButton.icon(
                            onPressed: isBase
                                ? null
                                : () => _confirmDelete(currency),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Eliminar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CurrencyFormDialog extends StatefulWidget {
  const _CurrencyFormDialog({
    required this.title,
    required this.baseCurrencyCode,
    this.currency,
    this.isBase = false,
  });

  final String title;
  final String baseCurrencyCode;
  final CurrencyItem? currency;
  final bool isBase;

  @override
  State<_CurrencyFormDialog> createState() => _CurrencyFormDialogState();
}

class _CurrencyFormDialogState extends State<_CurrencyFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _rateController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final currency = widget.currency;
    _nameController = TextEditingController(text: currency?.name ?? '');
    _codeController = TextEditingController(text: currency?.code ?? '');
    _rateController = TextEditingController(
      text: widget.isBase ? '1' : currency?.rateToBase.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    final rate = widget.isBase ? 1.0 : _parseMoney(_rateController.text);

    if (name.isEmpty) {
      setState(() => _errorText = 'El nombre es obligatorio.');
      return;
    }
    if (code.isEmpty) {
      setState(() => _errorText = 'Las siglas son obligatorias.');
      return;
    }
    if (rate == null || rate <= 0) {
      setState(() => _errorText = 'El cambio debe ser mayor que 0.');
      return;
    }

    Navigator.of(
      context,
    ).pop(_CurrencyFormResult(name: name, code: code, rateToBase: rate));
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
              controller: _codeController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Siglas'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _rateController,
              enabled: !widget.isBase,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Cambio a moneda base',
                helperText:
                    'Indica cuanto vale 1 unidad de esta moneda en moneda base.',
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                widget.isBase
                    ? 'La moneda base siempre vale 1.'
                    : 'Ejemplo: si base ${widget.baseCurrencyCode} y 1 USD = 500 CUP, entonces al editar CUP contra USD se escribe 0.002.',
                style: Theme.of(context).textTheme.bodySmall,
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
          child: Text(widget.currency == null ? 'Crear' : 'Guardar'),
        ),
      ],
    );
  }
}

class _CurrencyFormResult {
  const _CurrencyFormResult({
    required this.name,
    required this.code,
    required this.rateToBase,
  });

  final String name;
  final String code;
  final double rateToBase;
}

double? _parseMoney(String rawValue) {
  final normalized = rawValue.trim().replaceAll(',', '.');
  if (normalized.isEmpty) {
    return null;
  }
  return double.tryParse(normalized);
}
