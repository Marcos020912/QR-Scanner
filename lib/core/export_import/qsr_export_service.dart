import 'dart:convert';
import 'dart:io';

import '../../app/home/app_data_controller.dart';

const String _qsrFormatVersion = 'qsr_v1';
const String _qsrExtension = 'qsr';

class QsrExportService {
  QsrExportService({
    required AppDataController controller,
    String? storeName,
  }) : _controller = controller,
       _storeName = storeName ?? 'Tienda';

  final AppDataController _controller;
  final String _storeName;

  Future<String> export({
    required DateTime startDate,
    required DateTime endDate,
    String? directoryPath,
  }) async {
    final start = _startOfDay(startDate);
    final end = _endOfDay(endDate);

    final sales = _controller.sales
        .where((s) => _isInRange(s.createdAt, start, end))
        .toList();

    final cashSessions = _controller.cash.isOpen
        ? <CashSession>[]
        : (_controller.cash.closedAt != null &&
                _isInRange(_controller.cash.closedAt!, start, end))
            ? [_controller.cash]
            : <CashSession>[];

    final receipts = _controller.receipts
        .where((r) => _isInRange(r.createdAt, start, end))
        .toList();

    final currencyExchanges = _controller.currencyExchanges
        .where((e) => _isInRange(e.createdAt, start, end))
        .toList();

    final inventory = _controller.products
        .map(
          (p) => <String, dynamic>{
            'product_id': p.id,
            'product_name': p.name,
            'store_stock': _controller.storeStockFor(p.id),
            'warehouse_stock': _controller.warehouseStockFor(p.id),
            'price': p.price,
          },
        )
        .toList();

    final customers = _controller.customers
        .map(
          (c) => <String, dynamic>{
            'customer_id': c.id,
            'customer_name': c.name,
            'phone': c.phone,
          },
        )
        .toList();

    final providers = _controller.providers
        .map(
          (p) => <String, dynamic>{
            'provider_id': p.id,
            'provider_name': p.name,
            'offers': p.offers
                .map(
                  (o) => <String, dynamic>{
                    'product_id': o.productId,
                    'purchase_price': o.purchasePrice,
                    'delivery_price': o.deliveryPrice,
                  },
                )
                .toList(),
          },
        )
        .toList();

    final purchases = _controller.purchases
        .where((p) => _isInRange(p.createdAt, start, end))
        .toList();

    final package = <String, dynamic>{
      'format': _qsrFormatVersion,
      'store_name': _storeName,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'period_start': start.toUtc().toIso8601String(),
      'period_end': end.toUtc().toIso8601String(),
      'app_version': '0.1.0',
      'summary': <String, dynamic>{
        'total_sales': sales.length,
        'total_sales_amount': sales.fold<double>(
          0,
          (sum, s) => sum + s.total,
        ),
        'total_receipts': receipts.length,
        'total_cash_sessions': cashSessions.length,
        'total_currency_exchanges': currencyExchanges.length,
        'total_products': _controller.products.length,
        'total_customers': _controller.customers.length,
        'total_providers': _controller.providers.length,
        'total_purchases': purchases.length,
      },
      'sales': sales.map(_saleToMap).toList(),
      'receipts': receipts.map(_receiptToMap).toList(),
      'cash_sessions': cashSessions.map(_cashSessionToMap).toList(),
      'currency_exchanges': currencyExchanges.map(_exchangeToMap).toList(),
      'inventory': inventory,
      'customers': customers,
      'providers': providers,
      'purchases': purchases.map(_purchaseToMap).toList(),
    };

    final json = const JsonEncoder.withIndent('  ').convert(package);
    final fileName =
        'ventas_express_${_storeName.replaceAll(' ', '_').toLowerCase()}'
        '_${_dateStamp(start)}_${_dateStamp(end)}.$_qsrExtension';

    String outputPath;
    if (directoryPath != null && directoryPath.isNotEmpty) {
      outputPath = '$directoryPath/$fileName';
    } else {
      final downloads = Directory('/storage/emulated/0/Download');
      if (await downloads.exists()) {
        outputPath = '${downloads.path}/$fileName';
      } else {
        outputPath = '${Directory.systemTemp.path}/$fileName';
      }
    }

    final file = File(outputPath);
    await file.writeAsString(json);
    return outputPath;
  }

  Map<String, dynamic> _saleToMap(SaleRecord sale) => <String, dynamic>{
    'sale_id': sale.id,
    'receipt_number': sale.receiptNumber,
    'customer_id': sale.customerId,
    'customer_name': sale.customerName,
    'total': sale.total,
    'payment_method': sale.paymentMethod.name,
    'cash_amount': sale.cashAmount,
    'transfer_amount': sale.transferAmount,
    'created_at': sale.createdAt.toUtc().toIso8601String(),
    'lines': sale.lines
        .map(
          (l) => <String, dynamic>{
            'product_id': l.productId,
            'product_name': l.productName,
            'quantity': l.quantity,
            'unit_price': l.unitPrice,
            'line_total': l.lineTotal,
          },
        )
        .toList(),
  };

  Map<String, dynamic> _receiptToMap(ReceiptRecord receipt) =>
      <String, dynamic>{
        'receipt_id': receipt.id,
        'sale_id': receipt.saleId,
        'receipt_number': receipt.receiptNumber,
        'customer_name': receipt.customerName,
        'total': receipt.total,
        'created_at': receipt.createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _cashSessionToMap(CashSession session) =>
      <String, dynamic>{
        'session_id': session.sessionId ?? '',
        'opened_at': session.openedAt?.toUtc().toIso8601String(),
        'closed_at': session.closedAt?.toUtc().toIso8601String(),
        'opening_balance': session.openingBalance,
        'current_balance': session.currentBalance,
        'real_closing_balance': session.realClosingBalance,
        'cash_difference': session.cashDifference,
        'movements': session.movements
            .map(
              (m) => <String, dynamic>{
                'movement_id': m.id,
                'amount': m.amount,
                'reason': m.reason,
                'is_income': m.isIncome,
                'created_at': m.createdAt.toUtc().toIso8601String(),
              },
            )
            .toList(),
        'stock_differences': session.stockDifferences
            .map(
              (d) => <String, dynamic>{
                'product_id': d.productId,
                'product_name': d.productName,
                'store_theoretical': d.storeTheoretical,
                'warehouse_theoretical': d.warehouseTheoretical,
                'store_real': d.storeReal,
                'warehouse_real': d.warehouseReal,
              },
            )
            .toList(),
      };

  Map<String, dynamic> _exchangeToMap(CurrencyExchangeRecord exchange) =>
      <String, dynamic>{
        'exchange_id': exchange.id,
        'from_currency_id': exchange.fromCurrencyId,
        'from_currency': exchange.fromCurrencyCode,
        'to_currency': exchange.toCurrencyCode,
        'from_amount': exchange.fromAmount,
        'to_amount': exchange.toAmount,
        'affects_cash_balance': exchange.affectsCashBalance,
        'created_at': exchange.createdAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> _purchaseToMap(PurchaseRecord purchase) =>
      <String, dynamic>{
        'purchase_id': purchase.id,
        'provider_id': purchase.providerId,
        'provider_name': purchase.providerName,
        'total': purchase.total,
        'currency_id': purchase.currencyId,
        'currency_rate': purchase.currencyRateToBase,
        'status': purchase.status.name,
        'created_at': purchase.createdAt.toUtc().toIso8601String(),
        'items': purchase.lines
            .map(
              (i) => <String, dynamic>{
                'product_id': i.productId,
                'product_name': i.productName,
                'quantity': i.quantity,
                'purchase_price': i.purchasePrice,
                'line_total': i.lineTotal,
              },
            )
            .toList(),
      };

  bool _isInRange(DateTime date, DateTime start, DateTime end) =>
      !date.isBefore(start) && !date.isAfter(end);

  DateTime _startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _endOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day, 23, 59, 59);

  String _dateStamp(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${date.year}${two(date.month)}${two(date.day)}';
  }
}
