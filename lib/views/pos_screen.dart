import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

// كلاس مساعد لعنصر السلة
class CartItem {
  final Product product;
  int quantity;
  CartItem({required this.product, this.quantity = 1});
  double get total => (product.price / 100.0) * quantity;
}

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  // متغيرات الحالة
  List<CartItem> cart = [];
  String searchQuery = "";
  Customer? _selectedCustomer;
  bool _isCash = true;
  final _invoiceNoteController = TextEditingController();
  final _barcodeController = TextEditingController();
  final FocusNode _barcodeFocusNode = FocusNode();

  @override
  void dispose() {
    _invoiceNoteController.dispose();
    _barcodeController.dispose();
    _barcodeFocusNode.dispose();
    super.dispose();
  }

  // دالة حساب الإجمالي
  double _calculateTotal() => cart.fold(0, (sum, item) => sum + item.total);

  // دالة المسح السريع بالباركود
  void _handleBarcodeSubmit(String code, AppDatabase db) async {
    if (code.isEmpty) return;

    // البحث عن المنتج في قاعدة البيانات بواسطة الباركود
    final product = await (db.select(db.products)..where((t) => t.barcode.equals(code))).getSingleOrNull();

    if (product != null) {
      if (product.stock > 0) {
        _addToCart(product);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("⚠️ هذا المنتج نفذ من المخزن"), backgroundColor: Colors.red),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("❌ لم يتم العثور على منتج بهذا الباركود"), backgroundColor: Colors.orange),
      );
    }

    // تنظيف الحقل وإعادة التركيز عليه للمسح القادم
    _barcodeController.clear();
    _barcodeFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("نقطة البيع (POS)", style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF2B3674),
          elevation: 1,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        
        body: Row(
          children: [
            // === الجانب الأيمن: الفاتورة والعميل ===
            Container(
              width: 400,
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text("تفاصيل الفاتورة", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
                  const SizedBox(height: 15),

                  // حقل المسح السريع بالباركود
                  TextField(
                    controller: _barcodeController,
                    focusNode: _barcodeFocusNode,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: "امسح الباركود هنا للإضافة السريعة...",
                      prefixIcon: const Icon(Icons.qr_code_scanner, color: Color(0xFF4318FF)),
                      filled: true,
                      fillColor: Colors.blue.shade50,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (val) => _handleBarcodeSubmit(val, database),
                  ),
                  const SizedBox(height: 15),

                  _buildCustomerSelector(database),
                  const SizedBox(height: 10),
                  _buildPaymentMethodSwitch(),
                  const Divider(height: 30),

                  // قائمة السلة
                  Expanded(
                    child: cart.isEmpty
                        ? Center(child: Text("الفاتورة فارغة", style: TextStyle(color: Colors.grey.shade400)))
                        : ListView.separated(
                            itemCount: cart.length,
                            separatorBuilder: (c, i) => const Divider(height: 1),
                            itemBuilder: (context, index) => _buildCartItem(index, settings.currency),
                          ),
                  ),

                  const Divider(thickness: 1.5),

                  _buildTotalSection(settings.currency),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 55,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF27AE60),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.print, color: Colors.white),
                      label: const Text("حفظ وطباعة الفاتورة", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                      onPressed: cart.isEmpty ? null : () => _processCheckout(database, settings),
                    ),
                  ),
                ],
              ),
            ),

            // === الجانب الأيسر: البحث اليدوي وشبكة المنتجات ===
            Expanded(
              child: Container(
                color: const Color(0xFFF4F7FE),
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: "بحث يدوي عن منتج بالاسم...",
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                      onChanged: (val) => setState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 16),

                    Expanded(
                      child: StreamBuilder<List<Product>>(
                        stream: database.select(database.products).watch(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                          
                          var products = snapshot.data!;
                          if (searchQuery.isNotEmpty) {
                            products = products.where((p) => 
                              p.name.toLowerCase().contains(searchQuery.toLowerCase()) || 
                              p.barcode.contains(searchQuery)
                            ).toList();
                          }

                          return GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 4,
                              childAspectRatio: 0.85,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                            itemCount: products.length,
                            itemBuilder: (context, index) => _buildProductCard(products[index], settings.currency),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // === مكونات الواجهة ===

  Widget _buildCustomerSelector(AppDatabase db) {
    return StreamBuilder<List<Customer>>(
      stream: db.select(db.customers).watch(),
      builder: (context, snapshot) {
        final customers = snapshot.data ?? [];
        return Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<Customer>(
                decoration: const InputDecoration(labelText: "العميل", border: OutlineInputBorder()),
                value: _selectedCustomer,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: null, child: Text("عميل نقدي (عام)")),
                  ...customers.map((c) => DropdownMenuItem(value: c, child: Text(c.name))),
                ],
                onChanged: (val) => setState(() => _selectedCustomer = val),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.person_add, color: Color(0xFF4318FF)),
              onPressed: () => _showQuickAddCustomerDialog(context, db),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPaymentMethodSwitch() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _isCash ? Colors.green.shade50 : Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _isCash ? Colors.green.shade200 : Colors.red.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("طريقة الدفع:"),
          Row(
            children: [
              Text(_isCash ? "كاش" : "آجل", style: TextStyle(fontWeight: FontWeight.bold, color: _isCash ? Colors.green : Colors.red)),
              Switch(
                value: _isCash,
                activeColor: Colors.green,
                onChanged: (val) => setState(() => _isCash = val),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCartItem(int index, String currency) {
    final item = cart[index];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(item.product.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      subtitle: Text("${item.quantity} × ${(item.product.price / 100.0).toStringAsFixed(2)}"),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(item.total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 20),
            onPressed: () => setState(() => cart.removeAt(index)),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalSection(String currency) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFF2B3674), borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("الإجمالي", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          Text(
            "${_calculateTotal().toStringAsFixed(2)} $currency",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(Product product, String currency) {
    final bool outOfStock = product.stock <= 0;
    return InkWell(
      onTap: outOfStock ? null : () => _addToCart(product),
      child: Card(
        color: outOfStock ? Colors.grey.shade100 : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, color: outOfStock ? Colors.grey : const Color(0xFF4318FF)),
            const SizedBox(height: 8),
            Text(product.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            Text("${(product.price / 100.0).toStringAsFixed(2)} $currency", style: const TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
            Text("المخزن: ${product.stock}", style: TextStyle(color: outOfStock ? Colors.red : Colors.grey, fontSize: 10)),
          ],
        ),
      ),
    );
  }

  // === المنطق ===

  void _addToCart(Product p) {
    setState(() {
      final idx = cart.indexWhere((i) => i.product.id == p.id);
      if (idx != -1) {
        if (cart[idx].quantity < p.stock) {
          cart[idx].quantity++;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الكمية المطلوبة تتجاوز المخزون")));
        }
      } else {
        cart.add(CartItem(product: p));
      }
    });
    _barcodeFocusNode.requestFocus(); // الحفاظ على التركيز للماسح
  }

  void _showQuickAddCustomerDialog(BuildContext context, AppDatabase db) {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("إضافة عميل سريع"),
        content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "الاسم")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty) {
                await db.into(db.customers).insert(CustomersCompanion.insert(name: nameCtrl.text, balance: const drift.Value(0)));
                if (mounted) Navigator.pop(ctx);
              }
            },
            child: const Text("حفظ"),
          )
        ],
      ),
    );
  }

  Future<void> _processCheckout(AppDatabase db, SettingsProvider settings) async {
    if (!_isCash && _selectedCustomer == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("يجب اختيار عميل للبيع الآجل"), backgroundColor: Colors.orange));
      return;
    }

    showDialog(context: context, barrierDismissible: false, builder: (c) => const Center(child: CircularProgressIndicator()));

    try {
      final totalAmount = _calculateTotal();
      final totalInt = (totalAmount * 100).toInt();

      final saleId = await db.into(db.sales).insert(SalesCompanion.insert(
        totalAmount: totalInt,
        customerId: drift.Value(_selectedCustomer?.id),
        isCash: drift.Value(_isCash),
        clientNote: drift.Value(_invoiceNoteController.text),
      ));

      List<Map<String, dynamic>> printItems = [];

      for (var item in cart) {
        await (db.update(db.products)..where((t) => t.id.equals(item.product.id)))
            .write(ProductsCompanion(stock: drift.Value(item.product.stock - item.quantity)));

        await db.into(db.saleItems).insert(SaleItemsCompanion.insert(
          saleId: saleId,
          productName: item.product.name,
          productId: drift.Value(item.product.id),
          quantity: item.quantity,
          price: item.product.price,
          cost: drift.Value(item.product.cost),
          total: (item.total * 100).toInt(),
        ));

        printItems.add({
          'name': item.product.name,
          'quantity': item.quantity,
          'price': (item.product.price / 100.0),
        });
      }

      if (_isCash) {
        await db.into(db.transactions).insert(TransactionsCompanion.insert(
          type: 'income',
          amount: totalInt,
          description: 'مبيعات فاتورة #$saleId',
          date: drift.Value(DateTime.now()),
        ));
      } else if (_selectedCustomer != null) {
        final newBalance = _selectedCustomer!.balance + totalInt;
        await (db.update(db.customers)..where((t) => t.id.equals(_selectedCustomer!.id)))
            .write(CustomersCompanion(balance: drift.Value(newBalance)));
      }

      if (mounted) Navigator.pop(context);

      await PdfService.generatePOSReceipt(
        invoiceId: saleId.toString(),
        items: printItems,
        total: totalAmount,
        tax: 0.0,
        discount: 0.0,
        finalAmount: totalAmount,
        customerName: _selectedCustomer?.name ?? "عميل نقدي",
        companyName: settings.companyName,
        footerText: settings.footerText, 
        paperSize: settings.paperSize,
        showLogo: settings.showLogo,
      );

      setState(() {
        cart.clear();
        _selectedCustomer = null;
        _invoiceNoteController.clear();
      });
      
      _barcodeFocusNode.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم الحفظ والطباعة"), backgroundColor: Colors.green));

    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ خطأ: $e"), backgroundColor: Colors.red));
    }
  }
}