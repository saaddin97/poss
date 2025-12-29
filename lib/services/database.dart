import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';

part 'database.g.dart';

// --- الجداول (Tables) ---

class Products extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get barcode => text().unique()();
  IntColumn get price => integer()();
  IntColumn get cost => integer()();
  IntColumn get stock => integer().withDefault(const Constant(0))();
  IntColumn get minQuantity => integer().withDefault(const Constant(5))(); 
}

class Customers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  IntColumn get balance => integer().withDefault(const Constant(0))();
}

class Sales extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();
  IntColumn get totalAmount => integer()();
  BoolColumn get isCash => boolean().withDefault(const Constant(true))();
  TextColumn get clientNote => text().nullable()();
}

class SaleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get saleId => integer().references(Sales, #id)();
  TextColumn get productName => text()();
  IntColumn get productId => integer().nullable().references(Products, #id)();
  IntColumn get quantity => integer()();
  IntColumn get price => integer()();
  IntColumn get cost => integer().withDefault(const Constant(0))();
  IntColumn get total => integer()();
}

class Transactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text()(); 
  IntColumn get amount => integer()();
  TextColumn get description => text()();
  IntColumn get customerId => integer().nullable().references(Customers, #id)();
  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();
}

class Suppliers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().nullable()();
  IntColumn get balance => integer().withDefault(const Constant(0))();
}

class Purchases extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get supplierId => integer().nullable().references(Suppliers, #id)();
  DateTimeColumn get date => dateTime().withDefault(currentDateAndTime)();
  IntColumn get totalAmount => integer()();
  BoolColumn get isCash => boolean().withDefault(const Constant(true))();
}

class PurchaseItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get purchaseId => integer().references(Purchases, #id)();
  IntColumn get productId => integer().references(Products, #id)();
  IntColumn get quantity => integer()();
  IntColumn get cost => integer()();
  IntColumn get total => integer()();
}

class Settings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get companyName => text().withDefault(const Constant("منظومة الغرياني"))();
  TextColumn get currencySymbol => text().withDefault(const Constant("د.إ"))();
  TextColumn get phone => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get extraInfo => text().nullable()();
  TextColumn get pinCode => text().withDefault(const Constant("0000"))();
  TextColumn get paperSize => text().withDefault(const Constant("80mm"))();
  BoolColumn get showLogo => boolean().withDefault(const Constant(true))();
  TextColumn get footerText => text().withDefault(const Constant("شكراً لزيارتكم"))();
}

class Users extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get pin => text().unique()();
  TextColumn get role => text()(); 
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

// --- كلاسات مساعدة للبيانات (DTOs) ---

class PurchaseItemInput {
  final int productId;
  final int quantity;
  final int cost;
  int get total => quantity * cost;
  PurchaseItemInput({required this.productId, required this.quantity, required this.cost});
}

class ProductHistoryItem {
  final DateTime date;
  final String type;
  final int quantity;
  final double price;
  final int? invoiceId;
  ProductHistoryItem({required this.date, required this.type, required this.quantity, required this.price, this.invoiceId});
}

class AdvancedSalesReportItem {
  final DateTime date;
  final int invoiceId;
  final String customerName;
  final String productName;
  final int quantity;
  final double price;
  final double cost;
  final double total;
  final bool isCash;
  double get profit => (price - cost) * quantity;
  AdvancedSalesReportItem({
    required this.date, required this.invoiceId, required this.customerName,
    required this.productName, required this.quantity, required this.price,
    required this.cost, required this.total, required this.isCash,
  });
}

class CustomerStatementItem {
  final DateTime date;
  final String description;
  final double debit;
  final double credit;
  final double balance;
  CustomerStatementItem({required this.date, required this.description, required this.debit, required this.credit, required this.balance});
}

class StockReportItem {
  final String name;
  final String barcode;
  final int quantity;
  final double costPrice;
  final double sellPrice;
  final double totalValue;
  StockReportItem({required this.name, required this.barcode, required this.quantity, required this.costPrice, required this.sellPrice, required this.totalValue});
}

@DriftDatabase(tables: [
  Products, Customers, Sales, SaleItems, Transactions, 
  Suppliers, Purchases, PurchaseItems, Settings, Users
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 14; 

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await into(settings).insert(const SettingsCompanion(
          id: Value(1), companyName: Value("منظومة الغرياني"),
          currencySymbol: Value("د.إ"), pinCode: Value("0000"),
          paperSize: Value("80mm"),
          showLogo: Value(true),
          footerText: Value("شكراً لزيارتكم"),
        ));
        await into(users).insert(const UsersCompanion(
          name: Value("المدير العام"),
          pin: Value("0000"),
          role: Value("admin"),
        ));
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (from < 10) {
          try { await m.addColumn(customers, customers.address); } catch (_) {}
          try { await m.addColumn(sales, sales.clientNote); } catch (_) {}
          try { await m.addColumn(saleItems, saleItems.cost); } catch (_) {}
          try { await m.addColumn(saleItems, saleItems.productId); } catch (_) {}
        }
        if (from < 11) {
          try { await m.addColumn(transactions, transactions.customerId); } catch (_) {}
        }
        if (from < 12) {
          await m.createTable(users);
          await into(users).insert(const UsersCompanion(
            name: Value("المدير العام"),
            pin: Value("0000"),
            role: Value("admin"),
          ));
        }
        if (from < 13) {
          try { await m.addColumn(settings, settings.paperSize); } catch (_) {}
          try { await m.addColumn(settings, settings.showLogo); } catch (_) {}
          try { await m.addColumn(settings, settings.footerText); } catch (_) {}
        }
        if (from < 14) {
          try { await m.addColumn(products, products.minQuantity); } catch (_) {}
        }
      },
    );
  }

  // --- دالة المرتجع المطورة (إصلاح الأثر المالي والمخزني) ---
  
  Future<void> processFullSalesReturn({
    required int saleId,
    required int productId,
    required int quantity,
    required int pricePerUnit,
    required bool isCash,
    int? customerId,
  }) async {
    await transaction(() async {
      final totalRefund = quantity * pricePerUnit;

      // 1. إعادة البضاعة للمخزن
      final product = await (select(products)..where((t) => t.id.equals(productId))).getSingle();
      await (update(products)..where((t) => t.id.equals(productId))).write(
        ProductsCompanion(stock: Value(product.stock + quantity)),
      );

      // 2. المعالجة المالية
      if (isCash) {
        await into(transactions).insert(TransactionsCompanion.insert(
          type: 'expense',
          amount: totalRefund,
          description: 'مرتجع مبيعات نقدي لفاتورة رقم #$saleId',
          date: Value(DateTime.now()),
        ));
      } else if (customerId != null) {
        final customer = await (select(customers)..where((t) => t.id.equals(customerId))).getSingle();
        await (update(customers)..where((t) => t.id.equals(customerId))).write(
          CustomersCompanion(balance: Value(customer.balance - totalRefund)),
        );
      }
    });
  }

  Future<void> processFullPurchaseReturn({
    required int purchaseId,
    required int productId,
    required int quantity,
    required int costPerUnit,
    required bool isCash,
    int? supplierId,
  }) async {
    await transaction(() async {
      final totalRefund = quantity * costPerUnit;

      // 1. إنقاص البضاعة من المخزن
      final product = await (select(products)..where((t) => t.id.equals(productId))).getSingle();
      await (update(products)..where((t) => t.id.equals(productId))).write(
        ProductsCompanion(stock: Value(product.stock - quantity)),
      );

      // 2. المعالجة المالية
      if (isCash) {
        await into(transactions).insert(TransactionsCompanion.insert(
          type: 'income',
          amount: totalRefund,
          description: 'استرداد نقدي لمرتجع مشتريات فاتورة #$purchaseId',
          date: Value(DateTime.now()),
        ));
      } else if (supplierId != null) {
        final supplier = await (select(suppliers)..where((t) => t.id.equals(supplierId))).getSingle();
        await (update(suppliers)..where((t) => t.id.equals(supplierId))).write(
          SuppliersCompanion(balance: Value(supplier.balance - totalRefund)),
        );
      }
    });
  }

  // --- دوال الرسوم البيانية ---

  Future<List<Map<String, dynamic>>> getSalesForLast7Days() async {
    final now = DateTime.now();
    List<Map<String, dynamic>> data = [];

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final start = DateTime(date.year, date.month, date.day);
      final end = DateTime(date.year, date.month, date.day, 23, 59, 59);

      final sales = await getSalesSumInRange(start, end);
      data.add({
        'day': DateFormat('E', 'ar').format(date), 
        'amount': sales,
      });
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> getTopSellingProducts() async {
    final query = select(saleItems).join([
      innerJoin(products, products.id.equalsExp(saleItems.productId)),
    ]);
    
    final rows = await query.get();
    Map<String, int> counts = {};

    for (var row in rows) {
      final name = row.readTable(products).name;
      final qty = row.readTable(saleItems).quantity;
      counts[name] = (counts[name] ?? 0) + qty;
    }

    var sortedKeys = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    
    return sortedKeys.take(5).map((name) => {
      'name': name,
      'quantity': counts[name],
    }).toList();
  }

  // --- دوال العمليات الأساسية ---

  Future<User?> loginUser(String pin) async {
    return (select(users)..where((t) => t.pin.equals(pin) & t.isActive.equals(true))).getSingleOrNull();
  }

  Future<void> savePurchase({
    required int? supplierId,
    required int totalAmount,
    required bool isCash,
    required List<PurchaseItemInput> items,
  }) async {
    await transaction(() async {
      final purchaseId = await into(purchases).insert(PurchasesCompanion(
        supplierId: Value(supplierId),
        totalAmount: Value(totalAmount),
        isCash: Value(isCash),
        date: Value(DateTime.now()),
      ));

      for (var item in items) {
        await into(purchaseItems).insert(PurchaseItemsCompanion(
          purchaseId: Value(purchaseId),
          productId: Value(item.productId),
          quantity: Value(item.quantity),
          cost: Value(item.cost),
          total: Value(item.total),
        ));

        final product = await (select(products)..where((t) => t.id.equals(item.productId))).getSingle();
        await (update(products)..where((t) => t.id.equals(item.productId))).write(
          ProductsCompanion(
            stock: Value(product.stock + item.quantity),
            cost: Value(item.cost),
          ),
        );
      }

      if (!isCash && supplierId != null) {
        final supplier = await (select(suppliers)..where((t) => t.id.equals(supplierId))).getSingle();
        await (update(suppliers)..where((t) => t.id.equals(supplierId))).write(
          SuppliersCompanion(balance: Value(supplier.balance + totalAmount)),
        );
      } else if (isCash) {
        await into(transactions).insert(TransactionsCompanion(
          type: const Value('expense'),
          amount: Value(totalAmount),
          description: Value("فاتورة شراء نقدي رقم #$purchaseId"),
          date: Value(DateTime.now()),
        ));
      }
    });
  }

  Future<double> getSalesSumInRange(DateTime start, DateTime end) async {
    final query = select(sales)..where((tbl) => tbl.date.isBetween(Constant(start), Constant(end)));
    final result = await query.get();
    int totalCents = result.fold(0, (sum, item) => sum + item.totalAmount);
    return totalCents / 100.0;
  }

  Future<double> getExpensesSumInRange(DateTime start, DateTime end) async {
    final query = select(transactions)
      ..where((tbl) => tbl.date.isBetween(Constant(start), Constant(end)) & tbl.type.equals('expense'));
    final result = await query.get();
    int totalCents = result.fold(0, (sum, item) => sum + item.amount);
    return totalCents / 100.0;
  }

  Future<double> getCostSumInRange(DateTime start, DateTime end) async {
    final query = select(saleItems).join([
      innerJoin(sales, sales.id.equalsExp(saleItems.saleId))
    ]);
    query.where(sales.date.isBetween(Constant(start), Constant(end)));
    final rows = await query.get();
    double totalCost = 0.0;
    for (var row in rows) {
      final item = row.readTable(saleItems);
      totalCost += (item.cost * item.quantity);
    }
    return totalCost / 100.0;
  }

  Future<List<Map<String, dynamic>>> getSupplierStatement(int supplierId, DateTime start, DateTime end) async {
    List<Map<String, dynamic>> statement = [];
    final purchaseDocs = await (select(purchases)
      ..where((t) => t.supplierId.equals(supplierId) & t.isCash.equals(false) & t.date.isBetween(Constant(start), Constant(end)))
      ..orderBy([(t) => OrderingTerm.asc(purchases.date)])).get();

    for (var p in purchaseDocs) {
      statement.add({
        'date': p.date,
        'description': "فاتورة شراء رقم #${p.id}",
        'credit': p.totalAmount / 100.0,
        'debit': 0.0,
      });
    }

    final payments = await (select(transactions)
      ..where((t) => t.description.contains("سند صرف للمورد") & t.date.isBetween(Constant(start), Constant(end)))).get();

    for (var pay in payments) {
      statement.add({
        'date': pay.date,
        'description': pay.description,
        'credit': 0.0,
        'debit': pay.amount / 100.0,
      });
    }

    statement.sort((a, b) => (a['date'] as DateTime).compareTo(b['date'] as DateTime));
    double runningBalance = 0;
    for (var i = 0; i < statement.length; i++) {
      runningBalance += (statement[i]['credit'] - statement[i]['debit']);
      statement[i]['balance'] = runningBalance;
    }
    return statement;
  }

  Future<List<AdvancedSalesReportItem>> getAdvancedSalesReport({
    required DateTime start,
    required DateTime end,
    int? customerId,
    bool? isCash,
    List<int>? productIds,
  }) async {
    final query = select(saleItems).join([
      innerJoin(sales, sales.id.equalsExp(saleItems.saleId)),
      leftOuterJoin(customers, customers.id.equalsExp(sales.customerId)),
    ]);

    query.where(sales.date.isBetween(Constant(start), Constant(end)));
    if (customerId != null) query.where(sales.customerId.equals(customerId));
    if (isCash != null) query.where(sales.isCash.equals(isCash));
    if (productIds != null && productIds.isNotEmpty) {
      query.where(saleItems.productId.isIn(productIds));
    }

    query.orderBy([OrderingTerm.desc(sales.date)]);
    final result = await query.get();

    return result.map((row) {
      final sItem = row.readTable(saleItems);
      final s = row.readTable(sales);
      final c = row.readTableOrNull(customers);

      return AdvancedSalesReportItem(
        date: s.date, invoiceId: s.id, customerName: c?.name ?? "عميل عام",
        productName: sItem.productName, quantity: sItem.quantity,
        price: sItem.price / 100.0, cost: sItem.cost / 100.0,
        total: sItem.total / 100.0, isCash: s.isCash,
      );
    }).toList();
  }

  Future<List<CustomerStatementItem>> getCustomerStatement(int customerId, DateTime start, DateTime end) async {
    List<CustomerStatementItem> statement = [];
    double runningBalance = 0;

    final unpaidSales = await (select(sales)
      ..where((t) => t.customerId.equals(customerId) & 
                      t.isCash.equals(false) & 
                      t.date.isBetween(Constant(start), Constant(end)))
      ..orderBy([(t) => OrderingTerm.asc(sales.date)])).get();

    for (var s in unpaidSales) {
      statement.add(CustomerStatementItem(
        date: s.date, description: "فاتورة مبيعات # ${s.id}",
        debit: s.totalAmount / 100.0, credit: 0, balance: 0,
      ));
    }

    final payments = await (select(transactions)
      ..where((t) => t.customerId.equals(customerId) & 
                      t.date.isBetween(Constant(start), Constant(end)))
      ..orderBy([(t) => OrderingTerm.asc(transactions.date)])).get();

    for (var p in payments) {
      if (p.type == 'income') {
        statement.add(CustomerStatementItem(
          date: p.date, description: p.description,
          debit: 0, credit: p.amount / 100.0, balance: 0,
        ));
      }
    }

    statement.sort((a, b) => a.date.compareTo(b.date));
    for (int i = 0; i < statement.length; i++) {
      runningBalance += (statement[i].debit - statement[i].credit);
      statement[i] = CustomerStatementItem(
        date: statement[i].date, description: statement[i].description,
        debit: statement[i].debit, credit: statement[i].credit, balance: runningBalance,
      );
    }
    return statement;
  }

  Future<Map<String, double>> getTreasurySummary(DateTime start, DateTime end) async {
    final trans = await (select(transactions)
      ..where((t) => t.date.isBetween(Constant(start), Constant(end)))).get();
    
    double income = 0;
    double expense = 0;
    for (var t in trans) {
      if (t.type == 'income') income += t.amount / 100.0;
      else expense += t.amount / 100.0;
    }
    return {'total_income': income, 'total_expense': expense, 'net': income - expense};
  }

  Future<List<ProductHistoryItem>> getProductHistory(int productId, DateTime start, DateTime end) async {
    List<ProductHistoryItem> history = [];

    final salesQuery = select(saleItems).join([
      innerJoin(sales, sales.id.equalsExp(saleItems.saleId))
    ])
      ..where(saleItems.productId.equals(productId) & 
              sales.date.isBetween(Constant(start), Constant(end)));

    final salesResult = await salesQuery.get();
    for (var row in salesResult) {
      final sItem = row.readTable(saleItems);
      final s = row.readTable(sales);
      history.add(ProductHistoryItem(
        date: s.date, type: 'sell', quantity: sItem.quantity,
        price: sItem.price / 100.0, invoiceId: s.id,
      ));
    }

    final purchaseQuery = select(purchaseItems).join([
      innerJoin(purchases, purchases.id.equalsExp(purchaseItems.purchaseId))
    ])
      ..where(purchaseItems.productId.equals(productId) & 
              purchases.date.isBetween(Constant(start), Constant(end)));

    final purchaseResult = await purchaseQuery.get();
    for (var row in purchaseResult) {
      final pItem = row.readTable(purchaseItems);
      final p = row.readTable(purchases);
      history.add(ProductHistoryItem(
        date: p.date, type: 'buy', quantity: pItem.quantity,
        price: pItem.cost / 100.0, invoiceId: p.id,
      ));
    }

    history.sort((a, b) => a.date.compareTo(b.date));
    return history;
  }
  
  Future<List<StockReportItem>> getStockReport() async {
    final allProducts = await select(products).get();
    return allProducts.map((p) {
      return StockReportItem(
        name: p.name, barcode: p.barcode, quantity: p.stock,
        costPrice: p.cost / 100.0, sellPrice: p.price / 100.0,
        totalValue: (p.cost * p.stock) / 100.0,
      );
    }).toList();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'pos_system.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}