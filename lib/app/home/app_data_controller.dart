import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/domain/entities/auth_user.dart';
import '../../core/db/database_helper.dart';
import '../../core/db/repositories/repositories.dart';
import '../../core/encryption/data_encryption_service.dart';
import '../../core/device/device_fingerprint_service.dart';

enum PaymentMethod { cash, transfer }

enum InventoryDestination { warehouse, store }

enum DeliveryStatus { pending, completed, canceled }

const String _appDataStorageKey = 'ventas_express_app_data_v1';
const String _backupFormat = 'ventas_express_backup';

class ProductItem {
  ProductItem({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.barcode,
  });

  final String id;
  final String name;
  final double price;
  final int stock;
  final String? barcode;

  ProductItem copyWith({
    String? id,
    String? name,
    double? price,
    int? stock,
    String? barcode,
    bool clearBarcode = false,
  }) {
    return ProductItem(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      barcode: clearBarcode ? null : barcode ?? this.barcode,
    );
  }
}

class CustomerItem {
  CustomerItem({required this.id, required this.name, required this.phone});

  final String id;
  final String name;
  final String phone;

  CustomerItem copyWith({String? id, String? name, String? phone}) {
    return CustomerItem(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
    );
  }
}

class ProviderProductOffer {
  ProviderProductOffer({
    required this.productId,
    required this.purchasePrice,
    this.deliveryPrice,
  });

  final String productId;
  final double purchasePrice;
  final double? deliveryPrice;
}

class ProviderItem {
  ProviderItem({
    required this.id,
    required this.name,
    required List<ProviderProductOffer> offers,
  }) : offers = List<ProviderProductOffer>.unmodifiable(offers);

  final String id;
  final String name;
  final List<ProviderProductOffer> offers;

  ProviderItem copyWith({
    String? id,
    String? name,
    List<ProviderProductOffer>? offers,
  }) {
    return ProviderItem(
      id: id ?? this.id,
      name: name ?? this.name,
      offers: offers ?? this.offers,
    );
  }
}

class WorkerItem {
  WorkerItem({
    required this.id,
    required this.username,
    required this.name,
    required this.passwordHash,
    required List<String> permissions,
    this.isAdmin = false,
  }) : permissions = isAdmin
           ? List<String>.unmodifiable(<String>[])
           : _normalizePermissions(permissions);

  final String id;
  final String username;
  final String name;
  final String passwordHash;
  final List<String> permissions;
  final bool isAdmin;

  WorkerItem copyWith({
    String? id,
    String? username,
    String? name,
    String? passwordHash,
    bool clearPassword = false,
    List<String>? permissions,
    bool? isAdmin,
  }) {
    final resolvedIsAdmin = isAdmin ?? this.isAdmin;
    return WorkerItem(
      id: id ?? this.id,
      username: username ?? this.username,
      name: name ?? this.name,
      passwordHash: clearPassword ? '' : passwordHash ?? this.passwordHash,
      permissions: resolvedIsAdmin
          ? <String>[]
          : permissions ?? this.permissions,
      isAdmin: resolvedIsAdmin,
    );
  }
}

List<String> _normalizePermissions(List<String> permissions) {
  final normalized =
      permissions
          .map((String permission) => permission.trim().toLowerCase())
          .where((String permission) => permission.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
  return List<String>.unmodifiable(normalized);
}

class SaleLineItem {
  SaleLineItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unitPrice,
  });

  final String productId;
  final String productName;
  final int quantity;
  final double unitPrice;

  double get lineTotal => unitPrice * quantity;
}

class SaleRecord {
  SaleRecord({
    required this.id,
    required this.receiptNumber,
    required this.customerName,
    this.customerId,
    required this.total,
    required this.paymentMethod,
    required this.cashAmount,
    required this.transferAmount,
    required this.lines,
    required this.createdAt,
  });

  final String id;
  final int receiptNumber;
  final String customerName;
  final String? customerId;
  final double total;
  final PaymentMethod paymentMethod;
  final double cashAmount;
  final double transferAmount;
  final List<SaleLineItem> lines;
  final DateTime createdAt;
}

class CashMovement {
  CashMovement({
    required this.id,
    required this.amount,
    required this.reason,
    required this.isIncome,
    required this.createdAt,
  });

  final String id;
  final double amount;
  final String reason;
  final bool isIncome;
  final DateTime createdAt;
}

class StockSnapshot {
  StockSnapshot({
    required this.productId,
    required this.productName,
    required this.storeStock,
    required this.warehouseStock,
  });

  final String productId;
  final String productName;
  final int storeStock;
  final int warehouseStock;

  int get total => storeStock + warehouseStock;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'productId': productId,
      'productName': productName,
      'storeStock': storeStock,
      'warehouseStock': warehouseStock,
    };
  }

  static StockSnapshot fromJson(Map<String, dynamic> json) {
    return StockSnapshot(
      productId: json['productId'] as String,
      productName: json['productName'] as String,
      storeStock: json['storeStock'] as int,
      warehouseStock: json['warehouseStock'] as int,
    );
  }
}

class StockCountDifference {
  StockCountDifference({
    required this.productId,
    required this.productName,
    required this.storeTheoretical,
    required this.warehouseTheoretical,
    required this.storeReal,
    required this.warehouseReal,
  });

  final String productId;
  final String productName;
  final int storeTheoretical;
  final int warehouseTheoretical;
  final int storeReal;
  final int warehouseReal;

  int get theoreticalQuantity => storeTheoretical + warehouseTheoretical;
  int get realQuantity => storeReal + warehouseReal;
  int get difference => realQuantity - theoreticalQuantity;
  int get storeDifference => storeReal - storeTheoretical;
  int get warehouseDifference => warehouseReal - warehouseTheoretical;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'productId': productId,
      'productName': productName,
      'storeTheoretical': storeTheoretical,
      'warehouseTheoretical': warehouseTheoretical,
      'storeReal': storeReal,
      'warehouseReal': warehouseReal,
    };
  }

  static StockCountDifference fromJson(Map<String, dynamic> json) {
    int asInt(Object? value) {
      if (value is int) {
        return value;
      }
      if (value is num) {
        return value.toInt();
      }
      if (value is String) {
        return int.tryParse(value) ?? 0;
      }
      return 0;
    }

    final productId = (json['productId'] ?? '').toString();
    final productName = (json['productName'] ?? '').toString();

    if (json.containsKey('storeTheoretical')) {
      return StockCountDifference(
        productId: productId,
        productName: productName,
        storeTheoretical: asInt(json['storeTheoretical']),
        warehouseTheoretical: asInt(json['warehouseTheoretical']),
        storeReal: asInt(json['storeReal']),
        warehouseReal: asInt(json['warehouseReal']),
      );
    }

    return StockCountDifference(
      productId: productId,
      productName: productName,
      storeTheoretical: asInt(json['theoreticalQuantity']),
      warehouseTheoretical: 0,
      storeReal: asInt(json['realQuantity']),
      warehouseReal: 0,
    );
  }
}

class CashSession {
  CashSession({
    required this.isOpen,
    required this.openingBalance,
    required this.currentBalance,
    required this.movements,
    this.sessionId,
    this.openedAt,
    this.closedAt,
    this.realClosingBalance,
    this.cashDifference,
    List<StockCountDifference> stockDifferences =
        const <StockCountDifference>[],
    List<StockSnapshot> openingStockSnapshots = const <StockSnapshot>[],
  }) : stockDifferences = List<StockCountDifference>.unmodifiable(
         stockDifferences,
       ),
       openingStockSnapshots = List<StockSnapshot>.unmodifiable(
         openingStockSnapshots,
       );

  final bool isOpen;
  final double openingBalance;
  final double currentBalance;
  final String? sessionId;
  final List<CashMovement> movements;
  final DateTime? openedAt;
  final DateTime? closedAt;
  final double? realClosingBalance;
  final double? cashDifference;
  final List<StockCountDifference> stockDifferences;
  final List<StockSnapshot> openingStockSnapshots;

  CashSession copyWith({
    bool? isOpen,
    double? openingBalance,
    double? currentBalance,
    String? sessionId,
    List<CashMovement>? movements,
    DateTime? openedAt,
    DateTime? closedAt,
    double? realClosingBalance,
    double? cashDifference,
    List<StockCountDifference>? stockDifferences,
    List<StockSnapshot>? openingStockSnapshots,
  }) {
    return CashSession(
      isOpen: isOpen ?? this.isOpen,
      openingBalance: openingBalance ?? this.openingBalance,
      currentBalance: currentBalance ?? this.currentBalance,
      sessionId: sessionId ?? this.sessionId,
      movements: movements ?? this.movements,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt ?? this.closedAt,
      realClosingBalance: realClosingBalance ?? this.realClosingBalance,
      cashDifference: cashDifference ?? this.cashDifference,
      stockDifferences: stockDifferences ?? this.stockDifferences,
      openingStockSnapshots:
          openingStockSnapshots ?? this.openingStockSnapshots,
    );
  }
}

class ReceiptRecord {
  ReceiptRecord({
    required this.id,
    required this.saleId,
    required this.receiptNumber,
    required this.customerName,
    required this.total,
    required this.createdAt,
  });

  final String id;
  final String saleId;
  final int receiptNumber;
  final String customerName;
  final double total;
  final DateTime createdAt;
}

class PurchaseLineItem {
  PurchaseLineItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.purchasePrice,
  });

  final String productId;
  final String productName;
  final int quantity;
  final double purchasePrice;

  double get lineTotal => quantity * purchasePrice;
}

class PurchaseRecord {
  PurchaseRecord({
    required this.id,
    required this.providerId,
    required this.providerName,
    required this.currencyId,
    required this.currencyCode,
    required this.currencyRateToBase,
    required this.lines,
    required this.createdAt,
    required this.status,
    this.destination,
    this.resolvedAt,
  });

  final String id;
  final String providerId;
  final String providerName;
  final String currencyId;
  final String currencyCode;
  final double currencyRateToBase;
  final List<PurchaseLineItem> lines;
  final DateTime createdAt;
  final DeliveryStatus status;
  final InventoryDestination? destination;
  final DateTime? resolvedAt;

  double get total => lines.fold<double>(
    0,
    (double sum, PurchaseLineItem line) => sum + line.lineTotal,
  );

  bool get isPending => status == DeliveryStatus.pending;

  PurchaseRecord copyWith({
    String? id,
    String? providerId,
    String? providerName,
    String? currencyId,
    String? currencyCode,
    double? currencyRateToBase,
    List<PurchaseLineItem>? lines,
    DateTime? createdAt,
    DeliveryStatus? status,
    InventoryDestination? destination,
    bool clearDestination = false,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
  }) {
    return PurchaseRecord(
      id: id ?? this.id,
      providerId: providerId ?? this.providerId,
      providerName: providerName ?? this.providerName,
      currencyId: currencyId ?? this.currencyId,
      currencyCode: currencyCode ?? this.currencyCode,
      currencyRateToBase: currencyRateToBase ?? this.currencyRateToBase,
      lines: lines ?? this.lines,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      destination: clearDestination ? null : destination ?? this.destination,
      resolvedAt: clearResolvedAt ? null : resolvedAt ?? this.resolvedAt,
    );
  }
}

class CurrencyItem {
  CurrencyItem({
    required this.id,
    required this.name,
    required this.code,
    required this.rateToBase,
  });

  final String id;
  final String name;
  final String code;
  final double rateToBase;

  CurrencyItem copyWith({
    String? id,
    String? name,
    String? code,
    double? rateToBase,
  }) {
    return CurrencyItem(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      rateToBase: rateToBase ?? this.rateToBase,
    );
  }
}

class CurrencyExchangeRecord {
  CurrencyExchangeRecord({
    required this.id,
    required this.fromCurrencyId,
    required this.fromCurrencyCode,
    required this.toCurrencyCode,
    required this.fromAmount,
    required this.toAmount,
    required this.createdAt,
    this.affectsCashBalance = false,
  });

  final String id;
  final String fromCurrencyId;
  final String fromCurrencyCode;
  final String toCurrencyCode;
  final double fromAmount;
  final double toAmount;
  final DateTime createdAt;
  final bool affectsCashBalance;
}

class OperationLogRecord {
  OperationLogRecord({
    required this.id,
    required this.type,
    required this.title,
    required this.details,
    required this.createdAt,
    this.userId,
    this.userName,
  });

  final String id;
  final String type;
  final String title;
  final String details;
  final DateTime createdAt;
  final String? userId;
  final String? userName;
}

class AppDataController extends ChangeNotifier {
  int _counter = 1000;
  int _receiptCounter = 0;
  final Completer<void> _readyCompleter = Completer<void>();
  final DatabaseHelper _dbHelper;
  final UserRepository _userRepository;
  final CurrencyRepository _currencyRepository;
  final ProductRepository _productRepository;
  final ProviderRepository _providerRepository;
  final CustomerRepository _customerRepository;
  final SaleRepository _saleRepository;
  final PurchaseRepository _purchaseRepository;
  final CashRepository _cashRepository;
  final CurrencyExchangeRepository _currencyExchangeRepository;
  final OperationLogRepository _operationLogRepository;
  final AppMetadataRepository _metadataRepository;

  final List<ProductItem> _products = <ProductItem>[];
  final Map<String, int> _warehouseStockByProductId = <String, int>{};

  final List<CustomerItem> _customers = <CustomerItem>[];

  final List<ProviderItem> _providers = <ProviderItem>[];

  final List<WorkerItem> _workers = <WorkerItem>[];

  final List<SaleRecord> _sales = <SaleRecord>[];
  final List<ReceiptRecord> _receipts = <ReceiptRecord>[];
  final List<PurchaseRecord> _purchases = <PurchaseRecord>[];
  final List<CurrencyItem> _currencies = <CurrencyItem>[];
  final List<CurrencyExchangeRecord> _currencyExchanges =
      <CurrencyExchangeRecord>[];
  final List<OperationLogRecord> _operationLogs = <OperationLogRecord>[];
  String _baseCurrencyId = '';

  CashSession _cash = CashSession(
    isOpen: false,
    openingBalance: 0,
    currentBalance: 0,
    movements: <CashMovement>[],
  );

  final Map<String, String> _moduleNotes = <String, String>{};

  AuthUser? _currentUser;

  void setCurrentUser(AuthUser user) {
    _currentUser = user;
  }

  AppDataController({
    DatabaseHelper? dbHelper,
    DataEncryptionService? encryption,
  }) : _dbHelper = dbHelper ?? DatabaseHelper(),
       _userRepository = UserRepository(dbHelper: dbHelper),
       _currencyRepository = CurrencyRepository(dbHelper: dbHelper),
       _productRepository = ProductRepository(dbHelper: dbHelper),
       _providerRepository = ProviderRepository(dbHelper: dbHelper),
       _customerRepository = CustomerRepository(
         dbHelper: dbHelper,
         encryption: encryption ?? _createDefaultEncryption(),
       ),
       _saleRepository = SaleRepository(dbHelper: dbHelper),
       _purchaseRepository = PurchaseRepository(dbHelper: dbHelper),
       _cashRepository = CashRepository(dbHelper: dbHelper),
       _currencyExchangeRepository = CurrencyExchangeRepository(
         dbHelper: dbHelper,
       ),
       _operationLogRepository = OperationLogRepository(dbHelper: dbHelper),
       _metadataRepository = AppMetadataRepository(dbHelper: dbHelper) {
    _fireAndForget(_loadPersistedState());
  }

  static DataEncryptionService? _createDefaultEncryption() {
    try {
      return DataEncryptionService(
        fingerprintProvider: () =>
            DeviceFingerprintService().currentFingerprint(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> get ready => _readyCompleter.future;

  @override
  void notifyListeners() {
    super.notifyListeners();
  }

  List<ProductItem> get products => List<ProductItem>.unmodifiable(_products);
  List<CustomerItem> get customers =>
      List<CustomerItem>.unmodifiable(_customers);
  List<ProviderItem> get providers =>
      List<ProviderItem>.unmodifiable(_providers);
  List<WorkerItem> get workers => List<WorkerItem>.unmodifiable(_workers);
  List<SaleRecord> get sales => List<SaleRecord>.unmodifiable(_sales);
  List<ReceiptRecord> get receipts =>
      List<ReceiptRecord>.unmodifiable(_receipts);
  List<PurchaseRecord> get purchases =>
      List<PurchaseRecord>.unmodifiable(_purchases);
  List<PurchaseRecord> get pendingDeliveries =>
      List<PurchaseRecord>.unmodifiable(
        _purchases.where((PurchaseRecord purchase) => purchase.isPending),
      );
  List<CurrencyItem> get currencies =>
      List<CurrencyItem>.unmodifiable(_currencies);
  List<CurrencyExchangeRecord> get currencyExchanges =>
      List<CurrencyExchangeRecord>.unmodifiable(_currencyExchanges);
  List<OperationLogRecord> get operationLogs =>
      List<OperationLogRecord>.unmodifiable(_operationLogs);
  CashSession get cash => _cash;
  CurrencyItem? get baseCurrencyOrNull {
    for (final CurrencyItem currency in _currencies) {
      if (currency.id == _baseCurrencyId) {
        return currency;
      }
    }
    return _currencies.isEmpty ? null : _currencies.first;
  }

  CurrencyItem get baseCurrency =>
      baseCurrencyOrNull ??
      CurrencyItem(id: '', name: 'Sin moneda base', code: '---', rateToBase: 1);

  bool get hasAdmin => _workers.any((WorkerItem worker) => worker.isAdmin);
  WorkerItem? get adminUser {
    for (final WorkerItem worker in _workers) {
      if (worker.isAdmin) {
        return worker;
      }
    }
    return null;
  }

  double get totalSales =>
      _sales.fold(0, (double sum, SaleRecord s) => sum + s.total);
  int get cashPaymentsCount =>
      _sales.where((SaleRecord s) => s.cashAmount > 0).length;
  int get transferPaymentsCount =>
      _sales.where((SaleRecord s) => s.transferAmount > 0).length;

  int nextId() {
    _counter += 1;
    _fireAndForget(_metadataRepository.setCounter('counter', _counter));
    return _counter;
  }

  int _nextReceiptNumber() {
    _receiptCounter += 1;
    _fireAndForget(
      _metadataRepository.setCounter('receiptCounter', _receiptCounter),
    );
    return _receiptCounter;
  }

  @override
  void dispose() {
    _fireAndForget(_dbHelper.close());
    super.dispose();
  }

  CurrencyItem? currencyById(String currencyId) {
    for (final CurrencyItem currency in _currencies) {
      if (currency.id == currencyId) {
        return currency;
      }
    }
    return null;
  }

  double convertCurrency({
    required double amount,
    required String fromCurrencyId,
    required String toCurrencyId,
  }) {
    final from = currencyById(fromCurrencyId);
    final to = currencyById(toCurrencyId);
    if (from == null ||
        to == null ||
        from.rateToBase <= 0 ||
        to.rateToBase <= 0) {
      return 0;
    }
    return amount * from.rateToBase / to.rateToBase;
  }

  double convertBaseToCurrency({
    required double amount,
    required String currencyId,
  }) {
    final currency = currencyById(currencyId);
    if (currency == null || currency.rateToBase <= 0) {
      return amount;
    }
    return amount / currency.rateToBase;
  }

  bool addCurrency({
    required String name,
    required String code,
    required double rateToBase,
  }) {
    final normalizedName = name.trim();
    final normalizedCode = _normalizeCurrencyCode(code);
    if (normalizedName.isEmpty ||
        normalizedCode.isEmpty ||
        rateToBase <= 0 ||
        _currencyCodeExists(normalizedCode)) {
      return false;
    }

    final isFirstCurrency = _currencies.isEmpty;
    final currency = CurrencyItem(
      id: 'CUR-${nextId()}',
      name: normalizedName,
      code: normalizedCode,
      rateToBase: isFirstCurrency ? 1 : rateToBase,
    );
    _currencies.add(currency);
    if (isFirstCurrency) {
      _baseCurrencyId = currency.id;
    }
    _fireAndForget(
      _currencyRepository.insert(currency, isBase: isFirstCurrency),
    );
    notifyListeners();
    return true;
  }

  bool createInitialAdmin({
    required String username,
    required String name,
    required String password,
  }) {
    final worker = _buildInitialAdminWorker(
      username: username,
      name: name,
      password: password,
    );
    if (worker == null) {
      return false;
    }
    _workers.add(worker);
    _fireAndForget(_userRepository.insert(worker));
    notifyListeners();
    return true;
  }

  Future<bool> createInitialAdminPersisted({
    required String username,
    required String name,
    required String password,
  }) async {
    final worker = _buildInitialAdminWorker(
      username: username,
      name: name,
      password: password,
    );
    if (worker == null) {
      return false;
    }

    _workers.add(worker);
    try {
      await _userRepository.insert(worker);
      notifyListeners();
      return true;
    } catch (_) {
      _workers.removeWhere((WorkerItem item) => item.id == worker.id);
      notifyListeners();
      return false;
    }
  }

  WorkerItem? _buildInitialAdminWorker({
    required String username,
    required String name,
    required String password,
  }) {
    if (hasAdmin) {
      return null;
    }
    final normalizedUsername = _normalizeUsername(username);
    final normalizedName = name.trim();
    if (normalizedUsername.isEmpty ||
        normalizedName.isEmpty ||
        password.trim().length < 4 ||
        _usernameExists(normalizedUsername)) {
      return null;
    }
    return WorkerItem(
      id: 'W-${nextId()}',
      username: normalizedUsername,
      name: normalizedName,
      passwordHash: _hashPassword(password.trim()),
      permissions: <String>[],
      isAdmin: true,
    );
  }

  WorkerItem? authenticateUser({
    required String username,
    required String password,
  }) {
    final normalizedUsername = _normalizeUsername(username);
    final normalizedPassword = password.trim();
    for (final WorkerItem worker in _workers) {
      if (worker.username == normalizedUsername &&
          _verifyPassword(normalizedPassword, worker.passwordHash)) {
        return worker;
      }
    }
    return null;
  }

  bool _usernameExists(String username, {String? exceptId}) {
    final normalizedUsername = _normalizeUsername(username);
    return _workers.any(
      (WorkerItem worker) =>
          worker.username == normalizedUsername && worker.id != exceptId,
    );
  }

  void saveModuleNote({required String moduleId, required String note}) {
    final normalizedNote = _normalizeOptionalText(note) ?? '';
    _moduleNotes[moduleId] = normalizedNote;
    _fireAndForget(_metadataRepository.setModuleNote(moduleId, normalizedNote));
    notifyListeners();
  }

  void _logOperation({
    required String type,
    required String title,
    required String details,
  }) {
    final log = OperationLogRecord(
      id: 'LOG-${nextId()}',
      type: type,
      title: title,
      details: details,
      createdAt: DateTime.now(),
      userId: _currentUser?.userId,
      userName: _currentUser?.displayName,
    );
    _operationLogs.insert(0, log);
    _fireAndForget(_operationLogRepository.insert(log));
  }

  bool updateCurrency({
    required String currencyId,
    required String name,
    required String code,
    required double rateToBase,
  }) {
    final index = _currencies.indexWhere(
      (CurrencyItem currency) => currency.id == currencyId,
    );
    final normalizedName = name.trim();
    final normalizedCode = _normalizeCurrencyCode(code);
    if (index == -1 ||
        normalizedName.isEmpty ||
        normalizedCode.isEmpty ||
        rateToBase <= 0 ||
        _currencyCodeExists(normalizedCode, exceptId: currencyId)) {
      return false;
    }

    final isBase = currencyId == _baseCurrencyId;
    _currencies[index] = _currencies[index].copyWith(
      name: normalizedName,
      code: normalizedCode,
      rateToBase: isBase ? 1 : rateToBase,
    );
    _fireAndForget(
      _currencyRepository.update(_currencies[index], isBase: isBase),
    );
    notifyListeners();
    return true;
  }

  bool deleteCurrency(String currencyId) {
    if (currencyId == _baseCurrencyId || _currencies.length <= 1) {
      return false;
    }
    final index = _currencies.indexWhere(
      (CurrencyItem currency) => currency.id == currencyId,
    );
    if (index == -1) {
      return false;
    }
    _currencies.removeAt(index);
    _fireAndForget(_currencyRepository.delete(currencyId));
    notifyListeners();
    return true;
  }

  bool setBaseCurrency(String currencyId) {
    if (currencyId == _baseCurrencyId) {
      return true;
    }
    final newBase = currencyById(currencyId);
    if (newBase == null || newBase.rateToBase <= 0) {
      return false;
    }

    final oldRateOfNewBase = newBase.rateToBase;
    _convertBaseAmountsForNewBase(oldRateOfNewBase);
    for (var index = 0; index < _currencies.length; index += 1) {
      final currency = _currencies[index];
      _currencies[index] = currency.copyWith(
        rateToBase: currency.id == currencyId
            ? 1
            : currency.rateToBase / oldRateOfNewBase,
      );
    }
    _baseCurrencyId = currencyId;
    _fireAndForget(_currencyRepository.setBaseCurrency(currencyId));
    for (final currency in _currencies) {
      _fireAndForget(
        _currencyRepository.update(currency, isBase: currency.id == currencyId),
      );
    }
    notifyListeners();
    return true;
  }

  CurrencyExchangeRecord? recordCurrencyExchange({
    required String fromCurrencyId,
    required String toCurrencyId,
    required double fromAmount,
    bool affectsCashBalance = false,
  }) {
    if (fromCurrencyId == toCurrencyId || fromAmount <= 0) {
      return null;
    }
    final from = currencyById(fromCurrencyId);
    final to = currencyById(toCurrencyId);
    if (from == null || to == null) {
      return null;
    }

    final toAmount = convertCurrency(
      amount: fromAmount,
      fromCurrencyId: fromCurrencyId,
      toCurrencyId: toCurrencyId,
    );
    if (toAmount <= 0) {
      return null;
    }

    final record = CurrencyExchangeRecord(
      id: 'FX-${nextId()}',
      fromCurrencyId: fromCurrencyId,
      fromCurrencyCode: from.code,
      toCurrencyCode: to.code,
      fromAmount: fromAmount,
      toAmount: toAmount,
      createdAt: DateTime.now(),
      affectsCashBalance: affectsCashBalance,
    );
    _currencyExchanges.insert(0, record);
    _fireAndForget(_currencyExchangeRepository.insert(record));

    if (affectsCashBalance && _cash.isOpen) {
      final baseAmount = fromAmount * from.rateToBase;
      final movement = CashMovement(
        id: 'M-${nextId()}',
        amount: baseAmount,
        reason:
            'Cambio de divisas: ${fromAmount.toStringAsFixed(2)} ${from.code} -> ${toAmount.toStringAsFixed(2)} ${to.code}',
        isIncome: false,
        createdAt: DateTime.now(),
      );

      final updated = <CashMovement>[..._cash.movements, movement];
      _cash = _cash.copyWith(
        currentBalance: _cash.currentBalance - baseAmount,
        movements: updated,
      );

      final sessionId = _cash.sessionId;
      if (sessionId != null) {
        _fireAndForget(
          _cashRepository.addMovement(
            sessionId: sessionId,
            movementId: movement.id,
            amount: baseAmount,
            reason: movement.reason,
            isIncome: false,
          ),
        );
      }
    }

    _logOperation(
      type: 'divisas',
      title: 'Cambio de divisas',
      details:
          '${fromAmount.toStringAsFixed(2)} ${from.code} -> ${toAmount.toStringAsFixed(2)} ${to.code}${affectsCashBalance ? ' (afecta caja)' : ' (personal)'}',
    );
    notifyListeners();
    return record;
  }

  void addProduct({
    required String name,
    required double price,
    String? barcode,
  }) {
    final productId = 'P-${nextId()}';
    final product = ProductItem(
      id: productId,
      name: name,
      price: price,
      stock: 0,
      barcode: _normalizeOptionalBarcode(barcode),
    );
    _products.add(product);
    _warehouseStockByProductId[productId] = 0;
    _fireAndForget(_productRepository.insert(product));
    notifyListeners();
  }

  bool updateProduct({
    required String productId,
    required String name,
    required double price,
    String? barcode,
  }) {
    final index = _products.indexWhere((ProductItem p) => p.id == productId);
    if (index == -1) {
      return false;
    }
    final normalizedBarcode = _normalizeOptionalBarcode(barcode);
    _products[index] = _products[index].copyWith(
      name: name,
      price: price,
      barcode: normalizedBarcode,
      clearBarcode: normalizedBarcode == null,
    );
    _fireAndForget(_productRepository.update(_products[index]));
    notifyListeners();
    return true;
  }

  bool deleteProduct(String productId) {
    final index = _products.indexWhere((ProductItem p) => p.id == productId);
    if (index == -1) {
      return false;
    }
    _products.removeAt(index);
    _warehouseStockByProductId.remove(productId);
    for (var index = 0; index < _providers.length; index += 1) {
      final provider = _providers[index];
      _providers[index] = provider.copyWith(
        offers: provider.offers
            .where((ProviderProductOffer offer) => offer.productId != productId)
            .toList(),
      );
    }
    _fireAndForget(_productRepository.delete(productId));
    notifyListeners();
    return true;
  }

  int warehouseStockFor(String productId) {
    return _warehouseStockByProductId[productId] ?? 0;
  }

  int storeStockFor(String productId) {
    final index = _products.indexWhere((ProductItem p) => p.id == productId);
    if (index == -1) {
      return 0;
    }
    return _products[index].stock;
  }

  bool setWarehouseStock({required String productId, required int quantity}) {
    if (quantity < 0) {
      return false;
    }
    final exists = _products.any((ProductItem p) => p.id == productId);
    if (!exists) {
      return false;
    }
    _warehouseStockByProductId[productId] = quantity;
    _fireAndForget(_productRepository.setWarehouseStock(productId, quantity));
    notifyListeners();
    return true;
  }

  bool setStoreStock({required String productId, required int quantity}) {
    if (quantity < 0) {
      return false;
    }
    final index = _products.indexWhere((ProductItem p) => p.id == productId);
    if (index == -1) {
      return false;
    }
    _products[index] = _products[index].copyWith(stock: quantity);
    _fireAndForget(_productRepository.setStoreStock(productId, quantity));
    notifyListeners();
    return true;
  }

  bool transferFromWarehouseToStore({
    required String productId,
    required int quantity,
  }) {
    if (quantity <= 0) {
      return false;
    }
    final productIndex = _products.indexWhere(
      (ProductItem p) => p.id == productId,
    );
    if (productIndex == -1) {
      return false;
    }
    final warehouseStock = _warehouseStockByProductId[productId] ?? 0;
    if (warehouseStock < quantity) {
      return false;
    }
    final product = _products[productIndex];
    _warehouseStockByProductId[productId] = warehouseStock - quantity;
    _products[productIndex] = product.copyWith(stock: product.stock + quantity);
    _fireAndForget(
      _productRepository.setWarehouseStock(
        productId,
        warehouseStock - quantity,
      ),
    );
    _fireAndForget(
      _productRepository.setStoreStock(productId, product.stock + quantity),
    );
    notifyListeners();
    return true;
  }

  void addCustomer({required String name, required String phone}) {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      return;
    }
    final normalizedPhone = _normalizeOptionalText(phone) ?? '-';
    final customer = CustomerItem(
      id: 'C-${nextId()}',
      name: normalizedName,
      phone: normalizedPhone,
    );
    _customers.add(customer);
    _fireAndForget(_customerRepository.insert(customer));
    notifyListeners();
  }

  bool updateCustomer({
    required String customerId,
    required String name,
    required String phone,
  }) {
    final index = _customers.indexWhere((CustomerItem c) => c.id == customerId);
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      return false;
    }
    if (index == -1) {
      return false;
    }
    _customers[index] = _customers[index].copyWith(
      name: normalizedName,
      phone: _normalizeOptionalText(phone) ?? '-',
    );
    _fireAndForget(_customerRepository.update(_customers[index]));
    notifyListeners();
    return true;
  }

  bool deleteCustomer(String customerId) {
    final index = _customers.indexWhere((CustomerItem c) => c.id == customerId);
    if (index == -1) {
      return false;
    }
    _customers.removeAt(index);
    _fireAndForget(_customerRepository.delete(customerId));
    notifyListeners();
    return true;
  }

  List<SaleRecord> salesByCustomer(String customerId) {
    return _sales
        .where((SaleRecord s) => s.customerId == customerId)
        .toList(growable: false);
  }

  double totalSpentByCustomer(String customerId) {
    return salesByCustomer(
      customerId,
    ).fold<double>(0, (double sum, SaleRecord s) => sum + s.total);
  }

  void addProvider({
    required String name,
    required List<ProviderProductOffer> offers,
  }) {
    final provider = ProviderItem(
      id: 'PR-${nextId()}',
      name: name,
      offers: offers,
    );
    _providers.add(provider);
    _fireAndForget(_providerRepository.insert(provider));
    notifyListeners();
  }

  bool updateProvider({
    required String providerId,
    required String name,
    required List<ProviderProductOffer> offers,
  }) {
    final index = _providers.indexWhere(
      (ProviderItem provider) => provider.id == providerId,
    );
    if (index == -1) {
      return false;
    }
    _providers[index] = _providers[index].copyWith(name: name, offers: offers);
    _fireAndForget(_providerRepository.update(_providers[index]));
    notifyListeners();
    return true;
  }

  bool deleteProvider(String providerId) {
    final index = _providers.indexWhere(
      (ProviderItem provider) => provider.id == providerId,
    );
    if (index == -1) {
      return false;
    }
    _providers.removeAt(index);
    _fireAndForget(_providerRepository.delete(providerId));
    notifyListeners();
    return true;
  }

  bool addWorker({
    required String username,
    required String name,
    required String password,
    required List<String> permissions,
  }) {
    final normalizedUsername = _normalizeUsername(username);
    if (normalizedUsername.isEmpty ||
        _usernameExists(normalizedUsername) ||
        name.trim().isEmpty ||
        password.trim().length < 4) {
      return false;
    }
    final worker = WorkerItem(
      id: 'W-${nextId()}',
      username: normalizedUsername,
      name: name.trim(),
      passwordHash: _hashPassword(password.trim()),
      permissions: permissions,
    );
    _workers.add(worker);
    _fireAndForget(_userRepository.insert(worker));
    notifyListeners();
    return true;
  }

  bool updateWorker({
    required String workerId,
    required String username,
    required String name,
    required String password,
    required List<String> permissions,
  }) {
    final index = _workers.indexWhere((WorkerItem w) => w.id == workerId);
    final normalizedUsername = _normalizeUsername(username);
    final normalizedPassword = password.trim();
    if (index == -1 ||
        normalizedUsername.isEmpty ||
        _usernameExists(normalizedUsername, exceptId: workerId) ||
        name.trim().isEmpty ||
        (normalizedPassword.isNotEmpty && normalizedPassword.length < 4)) {
      return false;
    }
    final worker = _workers[index];
    _workers[index] = _workers[index].copyWith(
      username: normalizedUsername,
      name: name.trim(),
      passwordHash: normalizedPassword.isEmpty
          ? worker.passwordHash
          : _hashPassword(normalizedPassword),
      permissions: worker.isAdmin ? worker.permissions : permissions,
    );
    _fireAndForget(_userRepository.update(_workers[index]));
    notifyListeners();
    return true;
  }

  bool deleteWorker(String workerId) {
    final index = _workers.indexWhere((WorkerItem w) => w.id == workerId);
    if (index == -1) {
      return false;
    }
    if (_workers[index].isAdmin) {
      return false;
    }
    _workers.removeAt(index);
    _fireAndForget(_userRepository.delete(workerId));
    notifyListeners();
    return true;
  }

  void openCash({required double openingBalance}) {
    final sessionId = 'CS-${nextId()}';
    final snapshots = <StockSnapshot>[];
    for (final product in _products) {
      snapshots.add(
        StockSnapshot(
          productId: product.id,
          productName: product.name,
          storeStock: storeStockFor(product.id),
          warehouseStock: warehouseStockFor(product.id),
        ),
      );
    }
    _cash = CashSession(
      isOpen: true,
      openingBalance: openingBalance,
      currentBalance: openingBalance,
      movements: <CashMovement>[],
      sessionId: sessionId,
      openedAt: DateTime.now(),
      openingStockSnapshots: snapshots,
    );
    final openingStockJson = jsonEncode(
      snapshots.map((StockSnapshot s) => s.toJson()).toList(),
    );
    _fireAndForget(
      _cashRepository.openSession(
        sessionId: sessionId,
        openingBalance: openingBalance,
        openingStockJson: openingStockJson,
      ),
    );
    _logOperation(
      type: 'caja_apertura',
      title: 'Apertura de caja',
      details: 'Monto inicial: ${openingBalance.toStringAsFixed(2)}',
    );
    notifyListeners();
  }

  bool closeCash({
    required double realClosingBalance,
    required Map<String, int> realStoreStockByProductId,
    required Map<String, int> realWarehouseStockByProductId,
  }) {
    if (!_cash.isOpen || realClosingBalance < 0) {
      return false;
    }

    final differences = <StockCountDifference>[];
    for (final product in _products) {
      final storeTheoretical = storeStockFor(product.id);
      final warehouseTheoretical = warehouseStockFor(product.id);
      final storeReal =
          realStoreStockByProductId[product.id] ?? storeTheoretical;
      final warehouseReal =
          realWarehouseStockByProductId[product.id] ?? warehouseTheoretical;
      if (storeReal < 0 || warehouseReal < 0) {
        return false;
      }
      differences.add(
        StockCountDifference(
          productId: product.id,
          productName: product.name,
          storeTheoretical: storeTheoretical,
          warehouseTheoretical: warehouseTheoretical,
          storeReal: storeReal,
          warehouseReal: warehouseReal,
        ),
      );
    }

    final theoreticalCash = _cash.currentBalance;
    final cashDifference = realClosingBalance - theoreticalCash;
    _cash = _cash.copyWith(
      isOpen: false,
      closedAt: DateTime.now(),
      realClosingBalance: realClosingBalance,
      cashDifference: cashDifference,
      stockDifferences: differences,
    );

    final stockDiffCount = differences
        .where((StockCountDifference difference) => difference.difference != 0)
        .length;

    final stockDifferenceJson = jsonEncode(
      differences.map((StockCountDifference d) => d.toJson()).toList(),
    );

    final sessionId = _cash.sessionId;
    if (sessionId != null) {
      _fireAndForget(
        _cashRepository.closeSession(
          sessionId: sessionId,
          realClosingBalance: realClosingBalance,
          cashDifference: cashDifference,
          stockDifferenceJson: stockDifferenceJson,
        ),
      );
    }

    _logOperation(
      type: 'caja_cierre',
      title: 'Cierre de caja',
      details:
          'Saldo teorico: ${theoreticalCash.toStringAsFixed(2)} • Real: ${realClosingBalance.toStringAsFixed(2)} • Diferencia: ${cashDifference.toStringAsFixed(2)} • Diferencias stock: $stockDiffCount',
    );
    notifyListeners();
    return true;
  }

  void addCashMovement({
    required double amount,
    required String reason,
    required bool isIncome,
  }) {
    if (!_cash.isOpen) {
      return;
    }

    final movement = CashMovement(
      id: 'M-${nextId()}',
      amount: amount,
      reason: reason,
      isIncome: isIncome,
      createdAt: DateTime.now(),
    );

    final updated = <CashMovement>[..._cash.movements, movement];
    final delta = isIncome ? amount : -amount;
    _cash = _cash.copyWith(
      currentBalance: _cash.currentBalance + delta,
      movements: updated,
    );

    final sessionId = _cash.sessionId;
    if (sessionId != null) {
      _fireAndForget(
        _cashRepository.addMovement(
          sessionId: sessionId,
          movementId: movement.id,
          amount: amount,
          reason: reason,
          isIncome: isIncome,
        ),
      );
    }

    _logOperation(
      type: isIncome ? 'caja_ingreso' : 'caja_egreso',
      title: isIncome ? 'Ingreso de caja' : 'Egreso de caja',
      details: '${reason.trim()} • ${amount.toStringAsFixed(2)}',
    );
    notifyListeners();
  }

  bool recordSale({
    required String customerName,
    String? customerId,
    required List<SaleLineItem> lines,
    PaymentMethod paymentMethod = PaymentMethod.cash,
    double? cashAmount,
    double? transferAmount,
  }) {
    if (lines.isEmpty) {
      return false;
    }

    final requiredStockByProductId = <String, int>{};
    for (final SaleLineItem line in lines) {
      if (line.quantity <= 0) {
        return false;
      }
      requiredStockByProductId.update(
        line.productId,
        (int current) => current + line.quantity,
        ifAbsent: () => line.quantity,
      );
    }

    for (final entry in requiredStockByProductId.entries) {
      final productIndex = _products.indexWhere(
        (ProductItem p) => p.id == entry.key,
      );
      if (productIndex == -1) {
        return false;
      }
      final product = _products[productIndex];
      if (product.stock < entry.value) {
        return false;
      }
    }

    for (final entry in requiredStockByProductId.entries) {
      final productIndex = _products.indexWhere(
        (ProductItem p) => p.id == entry.key,
      );
      final product = _products[productIndex];
      _products[productIndex] = product.copyWith(
        stock: product.stock - entry.value,
      );
      _fireAndForget(_productRepository.update(_products[productIndex]));
    }

    final total = lines.fold<double>(
      0,
      (double sum, SaleLineItem line) => sum + line.lineTotal,
    );

    final resolvedTransferAmount =
        transferAmount ?? (paymentMethod == PaymentMethod.transfer ? total : 0);
    final resolvedCashAmount =
        cashAmount ?? (paymentMethod == PaymentMethod.cash ? total : 0);

    if (resolvedCashAmount < 0 ||
        resolvedTransferAmount < 0 ||
        resolvedCashAmount + resolvedTransferAmount < total) {
      return false;
    }

    final receiptNumber = _nextReceiptNumber();
    final saleId = 'S-${nextId()}';
    final createdAt = DateTime.now();

    final sale = SaleRecord(
      id: saleId,
      receiptNumber: receiptNumber,
      customerName: customerName,
      customerId: customerId,
      total: total,
      paymentMethod: paymentMethod,
      cashAmount: resolvedCashAmount,
      transferAmount: resolvedTransferAmount,
      lines: lines,
      createdAt: createdAt,
    );
    _sales.insert(0, sale);
    _receipts.insert(
      0,
      ReceiptRecord(
        id: 'R-$receiptNumber',
        saleId: saleId,
        receiptNumber: receiptNumber,
        customerName: customerName,
        total: total,
        createdAt: createdAt,
      ),
    );

    if (_cash.isOpen) {
      _cash = _cash.copyWith(
        currentBalance: _cash.currentBalance + resolvedCashAmount,
      );
    }

    _fireAndForget(_saleRepository.insertSale(sale));
    _logOperation(
      type: 'venta',
      title: 'Venta registrada',
      details:
          'Comprobante #$receiptNumber • $customerName • Total: ${total.toStringAsFixed(2)} • Items: ${lines.length}',
    );
    notifyListeners();
    return true;
  }

  bool recordPurchase({
    required String providerId,
    required Map<String, int> quantitiesByProductId,
    required String currencyId,
  }) {
    final providerIndex = _providers.indexWhere(
      (ProviderItem provider) => provider.id == providerId,
    );
    final currency = currencyById(currencyId);
    if (providerIndex == -1 ||
        currency == null ||
        quantitiesByProductId.isEmpty) {
      return false;
    }

    final provider = _providers[providerIndex];
    final lines = <PurchaseLineItem>[];

    for (final entry in quantitiesByProductId.entries) {
      final quantity = entry.value;
      if (quantity <= 0) {
        return false;
      }

      final offer = _offerForProvider(provider: provider, productId: entry.key);
      if (offer == null) {
        return false;
      }

      final productIndex = _products.indexWhere(
        (ProductItem product) => product.id == entry.key,
      );
      if (productIndex == -1) {
        return false;
      }

      final product = _products[productIndex];
      lines.add(
        PurchaseLineItem(
          productId: product.id,
          productName: product.name,
          quantity: quantity,
          purchasePrice: offer.purchasePrice,
        ),
      );
    }

    final purchase = PurchaseRecord(
      id: 'PC-${nextId()}',
      providerId: provider.id,
      providerName: provider.name,
      currencyId: currency.id,
      currencyCode: currency.code,
      currencyRateToBase: currency.rateToBase,
      lines: List<PurchaseLineItem>.unmodifiable(lines),
      createdAt: DateTime.now(),
      status: DeliveryStatus.pending,
    );
    _purchases.insert(0, purchase);

    _fireAndForget(_purchaseRepository.insert(purchase));
    _logOperation(
      type: 'compra',
      title: 'Compra registrada',
      details:
          '${provider.name} • Entrega pendiente • Total: ${lines.fold<double>(0, (double sum, PurchaseLineItem line) => sum + line.lineTotal).toStringAsFixed(2)} ${baseCurrency.code}',
    );
    notifyListeners();
    return true;
  }

  bool completeDelivery({
    required String purchaseId,
    required InventoryDestination destination,
  }) {
    final purchaseIndex = _purchases.indexWhere(
      (PurchaseRecord purchase) => purchase.id == purchaseId,
    );
    if (purchaseIndex == -1 || !_purchases[purchaseIndex].isPending) {
      return false;
    }

    final purchase = _purchases[purchaseIndex];
    for (final PurchaseLineItem line in purchase.lines) {
      final productIndex = _products.indexWhere(
        (ProductItem product) => product.id == line.productId,
      );
      if (productIndex == -1) {
        return false;
      }
    }

    for (final PurchaseLineItem line in purchase.lines) {
      if (destination == InventoryDestination.warehouse) {
        _warehouseStockByProductId[line.productId] =
            (_warehouseStockByProductId[line.productId] ?? 0) + line.quantity;
        _fireAndForget(
          _productRepository.setWarehouseStock(
            line.productId,
            _warehouseStockByProductId[line.productId]!,
          ),
        );
      } else {
        final productIndex = _products.indexWhere(
          (ProductItem product) => product.id == line.productId,
        );
        final product = _products[productIndex];
        _products[productIndex] = product.copyWith(
          stock: product.stock + line.quantity,
        );
        _fireAndForget(
          _productRepository.setStoreStock(
            line.productId,
            product.stock + line.quantity,
          ),
        );
      }
    }

    _purchases[purchaseIndex] = purchase.copyWith(
      status: DeliveryStatus.completed,
      destination: destination,
      resolvedAt: DateTime.now(),
    );
    _fireAndForget(
      _purchaseRepository.updateStatus(
        purchaseId: purchaseId,
        status: DeliveryStatus.completed,
        destination: destination,
        resolvedAt: DateTime.now(),
      ),
    );
    _logOperation(
      type: 'entrega_confirmada',
      title: 'Entrega confirmada',
      details:
          '${purchase.providerName} • Destino: ${destination == InventoryDestination.warehouse ? 'Almacen' : 'Tienda'} • Compra: ${purchase.id}',
    );
    notifyListeners();
    return true;
  }

  bool cancelDelivery(String purchaseId) {
    final purchaseIndex = _purchases.indexWhere(
      (PurchaseRecord purchase) => purchase.id == purchaseId,
    );
    if (purchaseIndex == -1 || !_purchases[purchaseIndex].isPending) {
      return false;
    }

    _purchases[purchaseIndex] = _purchases[purchaseIndex].copyWith(
      status: DeliveryStatus.canceled,
      resolvedAt: DateTime.now(),
    );
    _fireAndForget(
      _purchaseRepository.updateStatus(
        purchaseId: purchaseId,
        status: DeliveryStatus.canceled,
        resolvedAt: DateTime.now(),
      ),
    );
    _logOperation(
      type: 'entrega_cancelada',
      title: 'Entrega cancelada',
      details:
          '${_purchases[purchaseIndex].providerName} • Compra: ${_purchases[purchaseIndex].id}',
    );
    notifyListeners();
    return true;
  }

  void _convertBaseAmountsForNewBase(double newBaseRateInOldBase) {
    if (newBaseRateInOldBase <= 0) {
      return;
    }

    double convert(double value) => value / newBaseRateInOldBase;

    for (var index = 0; index < _products.length; index += 1) {
      final product = _products[index];
      _products[index] = product.copyWith(price: convert(product.price));
    }

    for (
      var providerIndex = 0;
      providerIndex < _providers.length;
      providerIndex += 1
    ) {
      final provider = _providers[providerIndex];
      _providers[providerIndex] = provider.copyWith(
        offers: provider.offers
            .map(
              (ProviderProductOffer offer) => ProviderProductOffer(
                productId: offer.productId,
                purchasePrice: convert(offer.purchasePrice),
                deliveryPrice: offer.deliveryPrice == null
                    ? null
                    : convert(offer.deliveryPrice!),
              ),
            )
            .toList(),
      );
    }

    for (var saleIndex = 0; saleIndex < _sales.length; saleIndex += 1) {
      final sale = _sales[saleIndex];
      _sales[saleIndex] = SaleRecord(
        id: sale.id,
        receiptNumber: sale.receiptNumber,
        customerName: sale.customerName,
        customerId: sale.customerId,
        total: convert(sale.total),
        paymentMethod: sale.paymentMethod,
        cashAmount: convert(sale.cashAmount),
        transferAmount: convert(sale.transferAmount),
        lines: sale.lines
            .map(
              (SaleLineItem line) => SaleLineItem(
                productId: line.productId,
                productName: line.productName,
                quantity: line.quantity,
                unitPrice: convert(line.unitPrice),
              ),
            )
            .toList(),
        createdAt: sale.createdAt,
      );
    }

    for (
      var purchaseIndex = 0;
      purchaseIndex < _purchases.length;
      purchaseIndex += 1
    ) {
      final purchase = _purchases[purchaseIndex];
      _purchases[purchaseIndex] = purchase.copyWith(
        currencyRateToBase: purchase.currencyRateToBase / newBaseRateInOldBase,
        lines: purchase.lines
            .map(
              (PurchaseLineItem line) => PurchaseLineItem(
                productId: line.productId,
                productName: line.productName,
                quantity: line.quantity,
                purchasePrice: convert(line.purchasePrice),
              ),
            )
            .toList(),
      );
    }

    _cash = _cash.copyWith(
      openingBalance: convert(_cash.openingBalance),
      currentBalance: convert(_cash.currentBalance),
      movements: _cash.movements
          .map(
            (CashMovement movement) => CashMovement(
              id: movement.id,
              amount: convert(movement.amount),
              reason: movement.reason,
              isIncome: movement.isIncome,
              createdAt: movement.createdAt,
            ),
          )
          .toList(),
    );
  }

  String noteForModule(String moduleId) {
    return _moduleNotes[moduleId] ?? '';
  }

  Future<String?> createBackup({String? directoryPath}) async {
    await ready;
    final path = await _dbHelper.createBackup(directoryPath: directoryPath);
    if (path != null) {
      final fileName = File(path).uri.pathSegments.last;
      _logOperation(
        type: 'almacenamiento_backup',
        title: 'Backup creado',
        details: 'Archivo: $fileName',
      );
    }
    return path;
  }

  Future<BackupValidationResult> validateBackup(String path) async {
    await ready;
    return _dbHelper.validateBackup(path);
  }

  Future<bool> restoreBackupFromPath(String path) async {
    final normalizedPath = path.trim();
    if (normalizedPath.isEmpty) {
      return false;
    }

    final fileName = File(normalizedPath).uri.pathSegments.last;
    _logOperation(
      type: 'almacenamiento_restore',
      title: 'Restauracion iniciada',
      details: 'Archivo: $fileName',
    );

    final validation = await _dbHelper.validateBackup(normalizedPath);
    if (validation.isSQLite) {
      final ok = await _dbHelper.restoreBackup(normalizedPath);
      if (!ok) {
        _logOperation(
          type: 'almacenamiento_restore',
          title: 'Restauracion fallida',
          details:
              'Archivo: $fileName • No se pudo restaurar la base de datos.',
        );
        return false;
      }
      await _loadFromGranularRepositories();
      _logOperation(
        type: 'almacenamiento_restore',
        title: 'Restauracion exitosa',
        details: 'Archivo: $fileName • Datos restaurados correctamente.',
      );
      notifyListeners();
      return true;
    }

    try {
      final raw = await File(normalizedPath).readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        _logOperation(
          type: 'almacenamiento_restore',
          title: 'Restauracion fallida',
          details: 'Archivo: $fileName • Formato JSON invalido.',
        );
        return false;
      }
      final root = _asMap(decoded);
      final data = root['format'] == _backupFormat ? root['data'] : root;
      final state = _asMap(data);
      if (state.isEmpty) {
        _logOperation(
          type: 'almacenamiento_restore',
          title: 'Restauracion fallida',
          details: 'Archivo: $fileName • Estado vacio en el backup.',
        );
        return false;
      }

      _applyDecodedState(state);
      await _migrateToGranularRepositories();
      _logOperation(
        type: 'almacenamiento_restore',
        title: 'Restauracion exitosa',
        details: 'Archivo: $fileName • Datos restaurados desde JSON.',
      );
      notifyListeners();
      return true;
    } catch (e) {
      _logOperation(
        type: 'almacenamiento_restore',
        title: 'Restauracion fallida',
        details: 'Archivo: $fileName • Error: $e',
      );
      return false;
    }
  }

  int purgeOperationalData({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = _startOfDay(startDate);
    final end = _endOfDay(endDate);
    if (end.isBefore(start)) {
      return 0;
    }

    var removed = 0;
    removed += _removeWhereCount<SaleRecord>(
      _sales,
      (SaleRecord sale) => _isWithinRange(sale.createdAt, start, end),
    );
    removed += _removeWhereCount<ReceiptRecord>(
      _receipts,
      (ReceiptRecord receipt) => _isWithinRange(receipt.createdAt, start, end),
    );
    removed += _removeWhereCount<PurchaseRecord>(
      _purchases,
      (PurchaseRecord purchase) =>
          _isWithinRange(purchase.createdAt, start, end) ||
          (purchase.resolvedAt != null &&
              _isWithinRange(purchase.resolvedAt!, start, end)),
    );
    removed += _removeWhereCount<CurrencyExchangeRecord>(
      _currencyExchanges,
      (CurrencyExchangeRecord exchange) =>
          _isWithinRange(exchange.createdAt, start, end),
    );
    removed += _removeWhereCount<OperationLogRecord>(
      _operationLogs,
      (OperationLogRecord log) => _isWithinRange(log.createdAt, start, end),
    );

    final remainingMovements = _cash.movements
        .where(
          (CashMovement movement) =>
              !_isWithinRange(movement.createdAt, start, end),
        )
        .toList(growable: false);
    removed += _cash.movements.length - remainingMovements.length;
    _cash = _cash.copyWith(movements: remainingMovements);

    _logOperation(
      type: 'almacenamiento_purga',
      title: 'Purga de datos operativos',
      details:
          'Rango ${_formatShortDate(start)} - ${_formatShortDate(end)} • Registros eliminados: $removed',
    );
    notifyListeners();
    return removed;
  }

  bool _currencyCodeExists(String code, {String? exceptId}) {
    return _currencies.any(
      (CurrencyItem currency) =>
          currency.code == code && currency.id != exceptId,
    );
  }

  Future<void> _loadPersistedState() async {
    try {
      final alreadyMigrated = await _metadataRepository.hasMigratedLegacyJson();
      if (alreadyMigrated) {
        await _loadFromGranularRepositories();
      } else {
        var migratedFromLegacy = false;
        final prefs = await SharedPreferences.getInstance();
        final rawState = prefs.getString(_appDataStorageKey);
        if (rawState != null && rawState.trim().isNotEmpty) {
          final decoded = jsonDecode(rawState);
          if (decoded is Map<String, dynamic>) {
            _applyDecodedState(decoded);
            await _migrateToGranularRepositories();
            migratedFromLegacy = true;
          }
        }
        await _metadataRepository.markMigratedLegacyJson();
        if (!migratedFromLegacy) {
          await _loadFromGranularRepositories();
        }
      }
    } catch (error, stackTrace) {
      debugPrint('AppDataController._loadPersistedState error: $error');
      debugPrint('$stackTrace');
      // Si el estado local esta corrupto se conserva el estado actual en memoria.
    } finally {
      if (!_readyCompleter.isCompleted) {
        _readyCompleter.complete();
      }
      super.notifyListeners();
    }
  }

  Future<void> _loadFromGranularRepositories() async {
    _counter = await _metadataRepository.getCounter('counter');
    if (_counter < 1000) _counter = 1000;
    _receiptCounter = await _metadataRepository.getCounter('receiptCounter');

    _replaceList(_products, await _productRepository.findAll());
    for (final product in _products) {
      _warehouseStockByProductId[product.id] = await _productRepository
          .getWarehouseStock(product.id);
    }
    _replaceList(_customers, await _customerRepository.findAll());
    _replaceList(_providers, await _providerRepository.findAll());
    _replaceList(_workers, await _userRepository.findAll());
    _replaceList(_sales, await _saleRepository.findAll());
    _replaceList(_receipts, await _saleRepository.findAllReceipts());
    _replaceList(_purchases, await _purchaseRepository.findAll());
    _replaceList(_currencies, await _currencyRepository.findAll());
    _replaceList(
      _currencyExchanges,
      await _currencyExchangeRepository.findAll(),
    );
    _replaceList(_operationLogs, await _operationLogRepository.findAll());

    _baseCurrencyId =
        await _currencyRepository.findBaseCurrencyId() ?? _baseCurrencyId;
    _cash = await _cashRepository.findActiveSession() ?? _cash;
    _moduleNotes
      ..clear()
      ..addAll(await _metadataRepository.getAllModuleNotes());

    _ensureSingleAdmin();
    _ensureValidCurrencies();
    _ensureReceiptRecords();
  }

  Future<void> _migrateToGranularRepositories() async {
    for (final worker in _workers) {
      await _userRepository.insert(worker);
    }
    for (final currency in _currencies) {
      await _currencyRepository.insert(
        currency,
        isBase: currency.id == _baseCurrencyId,
      );
    }
    for (final product in _products) {
      await _productRepository.insert(product);
      await _productRepository.setWarehouseStock(
        product.id,
        _warehouseStockByProductId[product.id] ?? 0,
      );
    }
    for (final provider in _providers) {
      await _providerRepository.insert(provider);
    }
    for (final customer in _customers) {
      await _customerRepository.insert(customer);
    }
    for (final sale in _sales) {
      await _saleRepository.insertSale(sale);
    }
    for (final purchase in _purchases) {
      await _purchaseRepository.insert(purchase);
    }
    for (final exchange in _currencyExchanges) {
      await _currencyExchangeRepository.insert(exchange);
    }
    for (final log in _operationLogs) {
      await _operationLogRepository.insert(log);
    }
    await _metadataRepository.setCounter('counter', _counter);
    await _metadataRepository.setCounter('receiptCounter', _receiptCounter);
    for (final entry in _moduleNotes.entries) {
      await _metadataRepository.setModuleNote(entry.key, entry.value);
    }
  }

  Map<String, Object?> _toJson() {
    return <String, Object?>{
      'counter': _counter,
      'receiptCounter': _receiptCounter,
      'products': _products.map(_productToJson).toList(),
      'warehouseStockByProductId': _warehouseStockByProductId,
      'customers': _customers.map(_customerToJson).toList(),
      'providers': _providers.map(_providerToJson).toList(),
      'workers': _workers.map(_workerToJson).toList(),
      'sales': _sales.map(_saleToJson).toList(),
      'receipts': _receipts.map(_receiptToJson).toList(),
      'purchases': _purchases.map(_purchaseToJson).toList(),
      'currencies': _currencies.map(_currencyToJson).toList(),
      'currencyExchanges': _currencyExchanges
          .map(_currencyExchangeToJson)
          .toList(),
      'operationLogs': _operationLogs.map(_operationLogToJson).toList(),
      'baseCurrencyId': _baseCurrencyId,
      'cash': _cashToJson(_cash),
      'moduleNotes': _moduleNotes,
    };
  }

  void _applyDecodedState(Map<String, dynamic> decoded) {
    _counter = _asInt(decoded['counter'], fallback: _counter);
    if (_counter < 1000) {
      _counter = 1000;
    }
    _receiptCounter = _asInt(
      decoded['receiptCounter'],
      fallback: _receiptCounter,
    );

    _replaceList(_products, _asList(decoded['products']).map(_productFromJson));
    _replaceMapInt(
      _warehouseStockByProductId,
      _asStringIntMap(decoded['warehouseStockByProductId']),
    );
    _replaceList(
      _customers,
      _asList(decoded['customers']).map(_customerFromJson),
    );
    _replaceList(
      _providers,
      _asList(decoded['providers']).map(_providerFromJson),
    );
    _replaceList(_workers, _asList(decoded['workers']).map(_workerFromJson));
    _replaceList(_sales, _asList(decoded['sales']).map(_saleFromJson));
    _replaceList(_receipts, _asList(decoded['receipts']).map(_receiptFromJson));
    _replaceList(
      _purchases,
      _asList(decoded['purchases']).map(_purchaseFromJson),
    );
    _replaceList(
      _currencies,
      _asList(decoded['currencies']).map(_currencyFromJson),
    );
    _replaceList(
      _currencyExchanges,
      _asList(decoded['currencyExchanges']).map(_currencyExchangeFromJson),
    );
    _replaceList(
      _operationLogs,
      _asList(decoded['operationLogs']).map(_operationLogFromJson),
    );

    _moduleNotes
      ..clear()
      ..addAll(_asStringStringMap(decoded['moduleNotes']));

    _cash = _cashFromJson(_asMap(decoded['cash']));
    _baseCurrencyId = _asString(
      decoded['baseCurrencyId'],
      fallback: _baseCurrencyId,
    );
    _ensureSingleAdmin();
    _ensureValidCurrencies();
    _ensureReceiptRecords();
  }

  void _ensureReceiptRecords() {
    final receiptSaleIds = _receipts
        .map((ReceiptRecord receipt) => receipt.saleId)
        .toSet();
    for (final sale in _sales) {
      if (!receiptSaleIds.contains(sale.id)) {
        _receipts.add(
          ReceiptRecord(
            id: 'R-${sale.receiptNumber}',
            saleId: sale.id,
            receiptNumber: sale.receiptNumber,
            customerName: sale.customerName,
            total: sale.total,
            createdAt: sale.createdAt,
          ),
        );
      }
    }

    final maxSaleReceipt = _sales.fold<int>(
      0,
      (int current, SaleRecord sale) =>
          sale.receiptNumber > current ? sale.receiptNumber : current,
    );
    final maxReceipt = _receipts.fold<int>(
      0,
      (int current, ReceiptRecord receipt) =>
          receipt.receiptNumber > current ? receipt.receiptNumber : current,
    );
    final maxKnown = maxSaleReceipt > maxReceipt ? maxSaleReceipt : maxReceipt;
    if (_receiptCounter < maxKnown) {
      _receiptCounter = maxKnown;
    }
  }

  void _ensureSingleAdmin() {
    var adminFound = false;
    for (var index = 0; index < _workers.length; index += 1) {
      final worker = _workers[index];
      if (!worker.isAdmin) {
        continue;
      }
      if (!adminFound) {
        adminFound = true;
        continue;
      }
      _workers[index] = worker.copyWith(
        isAdmin: false,
        permissions: <String>[],
      );
    }
  }

  void _ensureValidCurrencies() {
    if (_currencies.isEmpty) {
      _baseCurrencyId = '';
      return;
    }
    final baseIndex = _currencies.indexWhere(
      (CurrencyItem currency) => currency.id == _baseCurrencyId,
    );
    if (baseIndex == -1) {
      _baseCurrencyId = _currencies.first.id;
    }
    final resolvedBaseIndex = _currencies.indexWhere(
      (CurrencyItem currency) => currency.id == _baseCurrencyId,
    );
    _currencies[resolvedBaseIndex] = _currencies[resolvedBaseIndex].copyWith(
      rateToBase: 1,
    );
    final baseCode = _currencies[resolvedBaseIndex].code;
    if (baseCode == 'USD') {
      for (var index = 0; index < _currencies.length; index += 1) {
        final currency = _currencies[index];
        if (currency.code == 'CUP' && currency.rateToBase > 10) {
          _currencies[index] = currency.copyWith(
            rateToBase: 1 / currency.rateToBase,
          );
        }
      }
    }
  }
}

void _fireAndForget(Future<void> future) {
  future.catchError((Object _, StackTrace __) {});
}

int _removeWhereCount<T>(List<T> values, bool Function(T value) test) {
  final before = values.length;
  values.removeWhere(test);
  return before - values.length;
}

DateTime _startOfDay(DateTime value) {
  return DateTime(value.year, value.month, value.day);
}

DateTime _endOfDay(DateTime value) {
  return DateTime(value.year, value.month, value.day, 23, 59, 59, 999, 999);
}

bool _isWithinRange(DateTime value, DateTime start, DateTime end) {
  return !value.isBefore(start) && !value.isAfter(end);
}

String _formatShortDate(DateTime value) {
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(value.day)}/${two(value.month)}/${value.year}';
}

const int _passwordHashIterations = 120000;
const int _passwordSaltLength = 16;
const int _passwordKeyLength = 32;
final Random _passwordRandom = Random.secure();

String _hashPassword(String password) {
  final salt = Uint8List.fromList(
    List<int>.generate(
      _passwordSaltLength,
      (_) => _passwordRandom.nextInt(256),
    ),
  );
  final hash = _pbkdf2HmacSha256(
    password: password,
    salt: salt,
    iterations: _passwordHashIterations,
    keyLength: _passwordKeyLength,
  );
  return 'pbkdf2_sha256\$$_passwordHashIterations\$${base64UrlEncode(salt)}\$${base64UrlEncode(hash)}';
}

bool _verifyPassword(String password, String storedHash) {
  final parts = storedHash.split(r'$');
  if (parts.length != 4 || parts.first != 'pbkdf2_sha256') {
    return storedHash == password;
  }

  final iterations = int.tryParse(parts[1]);
  if (iterations == null || iterations <= 0) {
    return false;
  }

  try {
    final salt = base64Url.decode(_normalizeBase64Url(parts[2]));
    final expected = base64Url.decode(_normalizeBase64Url(parts[3]));
    final actual = _pbkdf2HmacSha256(
      password: password,
      salt: salt,
      iterations: iterations,
      keyLength: expected.length,
    );
    return _constantTimeEquals(actual, expected);
  } catch (_) {
    return false;
  }
}

Uint8List _pbkdf2HmacSha256({
  required String password,
  required List<int> salt,
  required int iterations,
  required int keyLength,
}) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final output = <int>[];
  var blockIndex = 1;

  while (output.length < keyLength) {
    var previous = hmac.convert(<int>[
      ...salt,
      (blockIndex >> 24) & 0xff,
      (blockIndex >> 16) & 0xff,
      (blockIndex >> 8) & 0xff,
      blockIndex & 0xff,
    ]).bytes;
    final block = List<int>.from(previous);

    for (var index = 1; index < iterations; index += 1) {
      previous = hmac.convert(previous).bytes;
      for (var byteIndex = 0; byteIndex < block.length; byteIndex += 1) {
        block[byteIndex] ^= previous[byteIndex];
      }
    }

    output.addAll(block);
    blockIndex += 1;
  }

  return Uint8List.fromList(output.take(keyLength).toList(growable: false));
}

bool _constantTimeEquals(List<int> left, List<int> right) {
  if (left.length != right.length) {
    return false;
  }
  var diff = 0;
  for (var index = 0; index < left.length; index += 1) {
    diff |= left[index] ^ right[index];
  }
  return diff == 0;
}

String _normalizeBase64Url(String value) {
  var normalized = value.trim();
  final remainder = normalized.length % 4;
  if (remainder != 0) {
    normalized = normalized.padRight(normalized.length + 4 - remainder, '=');
  }
  return normalized;
}

String? _normalizeOptionalBarcode(String? barcode) {
  final normalized = barcode?.trim();
  if (normalized == null || normalized.isEmpty) {
    return null;
  }
  return normalized;
}

ProviderProductOffer? _offerForProvider({
  required ProviderItem provider,
  required String productId,
}) {
  for (final ProviderProductOffer offer in provider.offers) {
    if (offer.productId == productId) {
      return offer;
    }
  }
  return null;
}

String? _normalizeOptionalText(String? value) {
  final normalized = value?.trim();
  if (normalized == null || normalized.isEmpty) {
    return null;
  }
  return normalized;
}

String _normalizeCurrencyCode(String code) {
  return code.trim().toUpperCase();
}

String _normalizeUsername(String username) {
  return username.trim().toLowerCase();
}

void _replaceList<T>(List<T> target, Iterable<T> values) {
  target
    ..clear()
    ..addAll(values);
}

void _replaceMapInt(Map<String, int> target, Map<String, int> values) {
  target
    ..clear()
    ..addAll(values);
}

List<dynamic> _asList(Object? value) {
  return value is List ? value : <dynamic>[];
}

Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return <String, dynamic>{};
}

String _asString(Object? value, {String fallback = ''}) {
  return value is String ? value : fallback;
}

int _asInt(Object? value, {int fallback = 0}) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _asDouble(Object? value, {double fallback = 0}) {
  if (value is double) {
    return value;
  }
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

bool _asBool(Object? value, {bool fallback = false}) {
  return value is bool ? value : fallback;
}

DateTime _asDateTime(Object? value) {
  return DateTime.tryParse(value?.toString() ?? '') ?? DateTime.now();
}

Map<String, int> _asStringIntMap(Object? value) {
  return _asMap(
    value,
  ).map((String key, dynamic value) => MapEntry(key, _asInt(value)));
}

Map<String, String> _asStringStringMap(Object? value) {
  return _asMap(
    value,
  ).map((String key, dynamic value) => MapEntry(key, value?.toString() ?? ''));
}

Map<String, Object?> _productToJson(ProductItem product) => <String, Object?>{
  'id': product.id,
  'name': product.name,
  'price': product.price,
  'stock': product.stock,
  'barcode': product.barcode,
};

ProductItem _productFromJson(Object? value) {
  final json = _asMap(value);
  return ProductItem(
    id: _asString(json['id']),
    name: _asString(json['name']),
    price: _asDouble(json['price']),
    stock: _asInt(json['stock']),
    barcode: json['barcode'] as String?,
  );
}

Map<String, Object?> _customerToJson(CustomerItem customer) =>
    <String, Object?>{
      'id': customer.id,
      'name': customer.name,
      'phone': customer.phone,
    };

CustomerItem _customerFromJson(Object? value) {
  final json = _asMap(value);
  return CustomerItem(
    id: _asString(json['id']),
    name: _asString(json['name']),
    phone: _asString(json['phone']),
  );
}

Map<String, Object?> _providerOfferToJson(ProviderProductOffer offer) =>
    <String, Object?>{
      'productId': offer.productId,
      'purchasePrice': offer.purchasePrice,
      'deliveryPrice': offer.deliveryPrice,
    };

ProviderProductOffer _providerOfferFromJson(Object? value) {
  final json = _asMap(value);
  final deliveryRaw = json['deliveryPrice'];
  return ProviderProductOffer(
    productId: _asString(json['productId']),
    purchasePrice: _asDouble(json['purchasePrice']),
    deliveryPrice: deliveryRaw == null ? null : _asDouble(deliveryRaw),
  );
}

Map<String, Object?> _providerToJson(ProviderItem provider) =>
    <String, Object?>{
      'id': provider.id,
      'name': provider.name,
      'offers': provider.offers.map(_providerOfferToJson).toList(),
    };

ProviderItem _providerFromJson(Object? value) {
  final json = _asMap(value);
  return ProviderItem(
    id: _asString(json['id']),
    name: _asString(json['name']),
    offers: _asList(json['offers']).map(_providerOfferFromJson).toList(),
  );
}

Map<String, Object?> _workerToJson(WorkerItem worker) => <String, Object?>{
  'id': worker.id,
  'username': worker.username,
  'name': worker.name,
  'passwordHash': worker.passwordHash,
  'permissions': worker.permissions,
  'isAdmin': worker.isAdmin,
};

WorkerItem _workerFromJson(Object? value) {
  final json = _asMap(value);
  final name = _asString(json['name']);
  final username = _normalizeUsername(
    _asString(json['username'], fallback: name.replaceAll(' ', '')),
  );
  final storedHash = _asString(json['passwordHash']);
  final legacyPassword = _asString(json['password']);
  return WorkerItem(
    id: _asString(json['id']),
    username: username,
    name: name,
    passwordHash: storedHash.isNotEmpty
        ? storedHash
        : _hashPassword(legacyPassword),
    permissions: _asList(
      json['permissions'],
    ).map((dynamic value) => value.toString()).toList(),
    isAdmin: _asBool(json['isAdmin']),
  );
}

Map<String, Object?> _saleLineToJson(SaleLineItem line) => <String, Object?>{
  'productId': line.productId,
  'productName': line.productName,
  'quantity': line.quantity,
  'unitPrice': line.unitPrice,
};

SaleLineItem _saleLineFromJson(Object? value) {
  final json = _asMap(value);
  return SaleLineItem(
    productId: _asString(json['productId']),
    productName: _asString(json['productName']),
    quantity: _asInt(json['quantity']),
    unitPrice: _asDouble(json['unitPrice']),
  );
}

Map<String, Object?> _saleToJson(SaleRecord sale) => <String, Object?>{
  'id': sale.id,
  'receiptNumber': sale.receiptNumber,
  'customerName': sale.customerName,
  'customerId': sale.customerId,
  'total': sale.total,
  'paymentMethod': sale.paymentMethod.name,
  'cashAmount': sale.cashAmount,
  'transferAmount': sale.transferAmount,
  'lines': sale.lines.map(_saleLineToJson).toList(),
  'createdAt': sale.createdAt.toIso8601String(),
};

SaleRecord _saleFromJson(Object? value) {
  final json = _asMap(value);
  final id = _asString(json['id']);
  return SaleRecord(
    id: id,
    receiptNumber: _asInt(
      json['receiptNumber'],
      fallback: _receiptNumberFromSaleId(id),
    ),
    customerName: _asString(json['customerName']),
    customerId: json['customerId'] as String?,
    total: _asDouble(json['total']),
    paymentMethod: _paymentMethodFromName(json['paymentMethod']),
    cashAmount: _asDouble(json['cashAmount']),
    transferAmount: _asDouble(json['transferAmount']),
    lines: _asList(json['lines']).map(_saleLineFromJson).toList(),
    createdAt: _asDateTime(json['createdAt']),
  );
}

int _receiptNumberFromSaleId(String saleId) {
  final number = int.tryParse(saleId.replaceAll(RegExp(r'[^0-9]'), ''));
  return number ?? 0;
}

PaymentMethod _paymentMethodFromName(Object? value) {
  final name = value?.toString();
  return PaymentMethod.values.firstWhere(
    (PaymentMethod method) => method.name == name,
    orElse: () => PaymentMethod.cash,
  );
}

Map<String, Object?> _cashMovementToJson(CashMovement movement) =>
    <String, Object?>{
      'id': movement.id,
      'amount': movement.amount,
      'reason': movement.reason,
      'isIncome': movement.isIncome,
      'createdAt': movement.createdAt.toIso8601String(),
    };

CashMovement _cashMovementFromJson(Object? value) {
  final json = _asMap(value);
  return CashMovement(
    id: _asString(json['id']),
    amount: _asDouble(json['amount']),
    reason: _asString(json['reason']),
    isIncome: _asBool(json['isIncome']),
    createdAt: _asDateTime(json['createdAt']),
  );
}

Map<String, Object?> _cashToJson(CashSession cash) => <String, Object?>{
  'isOpen': cash.isOpen,
  'openingBalance': cash.openingBalance,
  'currentBalance': cash.currentBalance,
  'sessionId': cash.sessionId,
  'movements': cash.movements.map(_cashMovementToJson).toList(),
  'openedAt': cash.openedAt?.toIso8601String(),
  'closedAt': cash.closedAt?.toIso8601String(),
  'realClosingBalance': cash.realClosingBalance,
  'cashDifference': cash.cashDifference,
  'stockDifferences': cash.stockDifferences
      .map(_stockDifferenceToJson)
      .toList(),
  'openingStockSnapshots': cash.openingStockSnapshots
      .map((StockSnapshot s) => s.toJson())
      .toList(),
};

CashSession _cashFromJson(Object? value) {
  final json = _asMap(value);
  final openingStockJson = json['openingStockSnapshots'];
  List<StockSnapshot> openingStockSnapshots = const [];
  if (openingStockJson != null) {
    try {
      openingStockSnapshots = _asList(
        openingStockJson,
      ).map((e) => StockSnapshot.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {}
  }
  return CashSession(
    isOpen: _asBool(json['isOpen']),
    openingBalance: _asDouble(json['openingBalance']),
    currentBalance: _asDouble(json['currentBalance']),
    sessionId: json['sessionId'] as String?,
    movements: _asList(json['movements']).map(_cashMovementFromJson).toList(),
    openedAt: json['openedAt'] == null ? null : _asDateTime(json['openedAt']),
    closedAt: json['closedAt'] == null ? null : _asDateTime(json['closedAt']),
    realClosingBalance: json['realClosingBalance'] == null
        ? null
        : _asDouble(json['realClosingBalance']),
    cashDifference: json['cashDifference'] == null
        ? null
        : _asDouble(json['cashDifference']),
    stockDifferences: _asList(
      json['stockDifferences'],
    ).map(_stockDifferenceFromJson).toList(),
    openingStockSnapshots: openingStockSnapshots,
  );
}

Map<String, Object?> _stockDifferenceToJson(StockCountDifference difference) =>
    <String, Object?>{
      'productId': difference.productId,
      'productName': difference.productName,
      'storeTheoretical': difference.storeTheoretical,
      'warehouseTheoretical': difference.warehouseTheoretical,
      'storeReal': difference.storeReal,
      'warehouseReal': difference.warehouseReal,
    };

StockCountDifference _stockDifferenceFromJson(Object? value) {
  final json = _asMap(value);
  if (json.containsKey('storeTheoretical')) {
    return StockCountDifference(
      productId: _asString(json['productId']),
      productName: _asString(json['productName']),
      storeTheoretical: _asInt(json['storeTheoretical']),
      warehouseTheoretical: _asInt(json['warehouseTheoretical']),
      storeReal: _asInt(json['storeReal']),
      warehouseReal: _asInt(json['warehouseReal']),
    );
  }
  return StockCountDifference(
    productId: _asString(json['productId']),
    productName: _asString(json['productName']),
    storeTheoretical: _asInt(json['theoreticalQuantity']),
    warehouseTheoretical: 0,
    storeReal: _asInt(json['realQuantity']),
    warehouseReal: 0,
  );
}

Map<String, Object?> _receiptToJson(ReceiptRecord receipt) => <String, Object?>{
  'id': receipt.id,
  'saleId': receipt.saleId,
  'receiptNumber': receipt.receiptNumber,
  'customerName': receipt.customerName,
  'total': receipt.total,
  'createdAt': receipt.createdAt.toIso8601String(),
};

ReceiptRecord _receiptFromJson(Object? value) {
  final json = _asMap(value);
  return ReceiptRecord(
    id: _asString(json['id']),
    saleId: _asString(json['saleId']),
    receiptNumber: _asInt(json['receiptNumber']),
    customerName: _asString(json['customerName']),
    total: _asDouble(json['total']),
    createdAt: _asDateTime(json['createdAt']),
  );
}

Map<String, Object?> _purchaseLineToJson(PurchaseLineItem line) =>
    <String, Object?>{
      'productId': line.productId,
      'productName': line.productName,
      'quantity': line.quantity,
      'purchasePrice': line.purchasePrice,
    };

PurchaseLineItem _purchaseLineFromJson(Object? value) {
  final json = _asMap(value);
  return PurchaseLineItem(
    productId: _asString(json['productId']),
    productName: _asString(json['productName']),
    quantity: _asInt(json['quantity']),
    purchasePrice: _asDouble(json['purchasePrice']),
  );
}

Map<String, Object?> _purchaseToJson(PurchaseRecord purchase) =>
    <String, Object?>{
      'id': purchase.id,
      'providerId': purchase.providerId,
      'providerName': purchase.providerName,
      'currencyId': purchase.currencyId,
      'currencyCode': purchase.currencyCode,
      'currencyRateToBase': purchase.currencyRateToBase,
      'lines': purchase.lines.map(_purchaseLineToJson).toList(),
      'createdAt': purchase.createdAt.toIso8601String(),
      'status': purchase.status.name,
      'destination': purchase.destination?.name,
      'resolvedAt': purchase.resolvedAt?.toIso8601String(),
    };

PurchaseRecord _purchaseFromJson(Object? value) {
  final json = _asMap(value);
  return PurchaseRecord(
    id: _asString(json['id']),
    providerId: _asString(json['providerId']),
    providerName: _asString(json['providerName']),
    currencyId: _asString(json['currencyId'], fallback: 'CUR-USD'),
    currencyCode: _asString(json['currencyCode'], fallback: 'USD'),
    currencyRateToBase: _asDouble(json['currencyRateToBase'], fallback: 1),
    lines: _asList(json['lines']).map(_purchaseLineFromJson).toList(),
    createdAt: _asDateTime(json['createdAt']),
    status: _deliveryStatusFromName(json['status']),
    destination: _inventoryDestinationFromName(json['destination']),
    resolvedAt: json['resolvedAt'] == null
        ? null
        : _asDateTime(json['resolvedAt']),
  );
}

DeliveryStatus _deliveryStatusFromName(Object? value) {
  final name = value?.toString();
  return DeliveryStatus.values.firstWhere(
    (DeliveryStatus status) => status.name == name,
    orElse: () => DeliveryStatus.pending,
  );
}

InventoryDestination? _inventoryDestinationFromName(Object? value) {
  final name = value?.toString();
  if (name == null || name.isEmpty) {
    return null;
  }
  return InventoryDestination.values.firstWhere(
    (InventoryDestination destination) => destination.name == name,
    orElse: () => InventoryDestination.warehouse,
  );
}

Map<String, Object?> _currencyToJson(CurrencyItem currency) =>
    <String, Object?>{
      'id': currency.id,
      'name': currency.name,
      'code': currency.code,
      'rateToBase': currency.rateToBase,
    };

CurrencyItem _currencyFromJson(Object? value) {
  final json = _asMap(value);
  return CurrencyItem(
    id: _asString(json['id']),
    name: _asString(json['name']),
    code: _normalizeCurrencyCode(_asString(json['code'])),
    rateToBase: _asDouble(json['rateToBase'], fallback: 1),
  );
}

Map<String, Object?> _currencyExchangeToJson(CurrencyExchangeRecord exchange) =>
    <String, Object?>{
      'id': exchange.id,
      'fromCurrencyId': exchange.fromCurrencyId,
      'fromCurrencyCode': exchange.fromCurrencyCode,
      'toCurrencyCode': exchange.toCurrencyCode,
      'fromAmount': exchange.fromAmount,
      'toAmount': exchange.toAmount,
      'createdAt': exchange.createdAt.toIso8601String(),
      'affectsCashBalance': exchange.affectsCashBalance,
    };

CurrencyExchangeRecord _currencyExchangeFromJson(Object? value) {
  final json = _asMap(value);
  return CurrencyExchangeRecord(
    id: _asString(json['id']),
    fromCurrencyId: _asString(
      json['fromCurrencyId'],
      fallback: _asString(json['fromCurrencyCode']),
    ),
    fromCurrencyCode: _asString(json['fromCurrencyCode']),
    toCurrencyCode: _asString(json['toCurrencyCode']),
    fromAmount: _asDouble(json['fromAmount']),
    toAmount: _asDouble(json['toAmount']),
    createdAt: _asDateTime(json['createdAt']),
    affectsCashBalance: _asBool(json['affectsCashBalance']),
  );
}

Map<String, Object?> _operationLogToJson(OperationLogRecord log) =>
    <String, Object?>{
      'id': log.id,
      'type': log.type,
      'title': log.title,
      'details': log.details,
      'userId': log.userId,
      'userName': log.userName,
      'createdAt': log.createdAt.toIso8601String(),
    };

OperationLogRecord _operationLogFromJson(Object? value) {
  final json = _asMap(value);
  return OperationLogRecord(
    id: _asString(json['id']),
    type: _asString(json['type']),
    title: _asString(json['title']),
    details: _asString(json['details']),
    createdAt: _asDateTime(json['createdAt']),
    userId: json['userId'] as String?,
    userName: json['userName'] as String?,
  );
}
