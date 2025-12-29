import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

// كلاس محلي لإدارة سلة الشراء (مؤقت للعرض فقط داخل الشاشة)
class PurchaseCartItem {
  final Product product;
  int quantity;
  double costPrice; // سعر الشراء الحالي (قد يختلف عن المسجل في البطاقة)

  PurchaseCartItem({
    required this.product, 
    required this.quantity, 
    required this.costPrice
  });

  double get total => costPrice * quantity;
}

class PurchaseScreen extends StatefulWidget {
  const PurchaseScreen({super.key});

  @override
  State<PurchaseScreen> createState() => _PurchaseScreenState();
}

class _PurchaseScreenState extends State<PurchaseScreen> {
  // المتغيرات
  Supplier? _selectedSupplier;
  final _quantityController = TextEditingController();
  final _costController = TextEditingController();
  String _searchQuery = "";
  
  final List<PurchaseCartItem> _cart = [];
  bool _isCash = false; // الافتراضي آجل في المشتريات

  // دالة حساب الإجمالي
  double get _totalInvoice => _cart.fold(0, (sum, item) => sum + item.total);

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        
        // === 1. الشريط العلوي ===
        appBar: AppBar(
          title: const Text("فاتورة شراء جديدة", style: TextStyle(fontWeight: FontWeight.bold)),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF2B3674),
          elevation: 1,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: "رجوع للرئيسية",
            onPressed: () => Navigator.pop(context),
          ),
        ),

        body: Row(
          children: [
            // === القسم 2: اختيار المنتجات (الجانب الأيمن) ===
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // شريط البحث عن منتج
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
                      ),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: "بحث عن منتج في المخزن لإضافته...",
                          prefixIcon: Icon(Icons.search, color: Color(0xFF2B3674)),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 15),
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                    ),
                    const SizedBox(height: 15),

                    // عرض المنتجات في شكل شبكة
                    Expanded(
                      child: StreamBuilder<List<Product>>(
                        stream: db.select(db.products).watch(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                          
                          var products = snapshot.data!;
                          if (_searchQuery.isNotEmpty) {
                            products = products.where((p) => 
                              p.name.toLowerCase().contains(_searchQuery.toLowerCase()) || 
                              p.barcode.contains(_searchQuery)
                            ).toList();
                          }

                          if (products.isEmpty) return Center(child: Text("لا توجد منتجات", style: TextStyle(color: Colors.grey[500])));

                          return GridView.builder(
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3, 
                              childAspectRatio: 1.1,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                            itemCount: products.length,
                            itemBuilder: (context, index) {
                              final product = products[index];
                              return InkWell(
                                onTap: () => _showAddToCartDialog(product),
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.03), blurRadius: 5)],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: Colors.blue.shade50, shape: BoxShape.circle),
                                        child: const Icon(Icons.add_shopping_cart, color: Colors.blue, size: 24),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(product.name, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF2B3674))),
                                      Text("الحالي: ${product.stock}", style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // === القسم 3: تفاصيل الفاتورة وسلة الشراء (الجانب الأيسر) ===
            Container(
              width: 380,
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(-2, 0))],
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("بيانات التوريد", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
                  const SizedBox(height: 20),

                  // اختيار المورد من القائمة
                  StreamBuilder<List<Supplier>>(
                    stream: db.select(db.suppliers).watch(),
                    builder: (context, snapshot) {
                      return DropdownButtonFormField<Supplier>(
                        decoration: const InputDecoration(
                          labelText: "اختر المورد", 
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.local_shipping, color: Color(0xFF2B3674)),
                        ),
                        value: _selectedSupplier,
                        isExpanded: true,
                        items: snapshot.data?.map((s) => DropdownMenuItem(value: s, child: Text(s.name))).toList(),
                        onChanged: (val) => setState(() => _selectedSupplier = val),
                      );
                    },
                  ),
                  const SizedBox(height: 15),

                  // خيار الدفع كاش أو آجل
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _isCash ? Colors.green.shade50 : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _isCash ? Colors.green.shade200 : Colors.orange.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("طريقة الدفع:", style: TextStyle(fontWeight: FontWeight.bold)),
                        Row(
                          children: [
                            Text(_isCash ? "كاش (خزينة)" : "آجل (ديون)", 
                              style: TextStyle(fontWeight: FontWeight.bold, color: _isCash ? Colors.green : Colors.deepOrange)),
                            Switch(
                              value: _isCash, 
                              activeColor: Colors.green,
                              inactiveThumbColor: Colors.deepOrange,
                              onChanged: (val) => setState(() => _isCash = val)
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  const Divider(height: 30, thickness: 1.5),

                  // قائمة الأصناف المضافة للشراء
                  Expanded(
                    child: _cart.isEmpty 
                      ? Center(child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.shopping_bag_outlined, size: 50, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            Text("السلة فارغة", style: TextStyle(color: Colors.grey.shade400)),
                          ],
                        ))
                      : ListView.separated(
                          itemCount: _cart.length,
                          separatorBuilder: (c, i) => const Divider(),
                          itemBuilder: (context, index) {
                            final item = _cart[index];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item.product.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              subtitle: Text("${item.quantity} × ${item.costPrice} ${settings.currency}"),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(item.total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 20),
                                    onPressed: () => setState(() => _cart.removeAt(index)),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                  ),

                  const Divider(thickness: 1.5),
                  
                  // ملخص الإجمالي وزر الحفظ
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("إجمالي الفاتورة", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(
                        "${_totalInvoice.toStringAsFixed(2)} ${settings.currency}",
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF2B3674)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B3674),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _cart.isEmpty ? null : () => _saveInvoice(db),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text("تأكيد وحفظ الشراء", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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

  // --- حوار إضافة صنف للسلة مع السعر والكمية ---
  void _showAddToCartDialog(Product product) {
    _quantityController.clear();
    // تعبئة السعر الافتراضي من سعر التكلفة المسجل للمنتج
    _costController.text = (product.cost / 100).toString();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("إضافة: ${product.name}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _costController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: "سعر شراء القطعة الواحد", border: OutlineInputBorder(), prefixIcon: Icon(Icons.monetization_on_outlined)),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: _quantityController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(labelText: "الكمية المشتراة", border: OutlineInputBorder(), prefixIcon: Icon(Icons.add_box_outlined)),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2B3674), foregroundColor: Colors.white),
            onPressed: () {
              final qty = int.tryParse(_quantityController.text) ?? 0;
              final cost = double.tryParse(_costController.text) ?? 0.0;

              if (qty > 0 && cost > 0) {
                setState(() {
                  _cart.add(PurchaseCartItem(product: product, quantity: qty, costPrice: cost));
                });
                Navigator.pop(ctx);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("يرجى إدخال قيم صحيحة")));
              }
            },
            child: const Text("إضافة للسلة"),
          ),
        ],
      ),
    );
  }

  // --- منطق حفظ الفاتورة وتحديث قاعدة البيانات ---
  Future<void> _saveInvoice(AppDatabase db) async {
    // التحقق من المورد في حالة الآجل
    if (!_isCash && _selectedSupplier == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("⚠️ يجب تحديد المورد للفواتير الآجلة"), backgroundColor: Colors.orange));
      return;
    }

    showDialog(context: context, barrierDismissible: false, builder: (c) => const Center(child: CircularProgressIndicator()));

    try {
      // تحويل عناصر السلة إلى تنسيق الإدخال لقاعدة البيانات
      List<PurchaseItemInput> dbItems = _cart.map((c) => PurchaseItemInput(
        productId: c.product.id,
        quantity: c.quantity,
        cost: (c.costPrice * 100).toInt(),
      )).toList();

      // استدعاء دالة الحفظ المركزية (التي تقوم بتحديث المخزون، سجل المورد، والخزينة)
      await db.savePurchase(
        supplierId: _selectedSupplier?.id,
        totalAmount: (_totalInvoice * 100).toInt(),
        isCash: _isCash,
        items: dbItems,
      );

      if (mounted) {
        Navigator.pop(context); // إغلاق مؤشر التحميل
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم ترحيل المشتريات وتحديث المخزن بنجاح"), backgroundColor: Colors.green));
        
        // تصفير الواجهة
        setState(() {
          _cart.clear();
          _selectedSupplier = null;
          _isCash = false;
        });
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ فشل الحفظ: $e"), backgroundColor: Colors.red));
      }
    }
  }
}