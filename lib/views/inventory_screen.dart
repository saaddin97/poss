import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:barcode_widget/barcode_widget.dart'; 
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("سجل البضائع والمخزون"),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: "بحث بالباركود",
            onPressed: () {
              // ميزة المسح السريع
            },
          ),
        ],
      ),
      
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4318FF),
        onPressed: () => _showProductDialog(context, database, null),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text("إضافة صنف", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // === شريط البحث ===
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: "بحث باسم المنتج أو الباركود...",
                    prefixIcon: Icon(Icons.search, color: Color(0xFF2B3674)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 15),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // === قائمة المنتجات ===
              Expanded(
                child: StreamBuilder<List<Product>>(
                  stream: database.select(database.products).watch(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                    
                    var products = snapshot.data!;
                    
                    if (_searchQuery.isNotEmpty) {
                      products = products.where((p) => 
                        p.name.toLowerCase().contains(_searchQuery.toLowerCase()) || 
                        p.barcode.contains(_searchQuery)
                      ).toList();
                    }

                    if (products.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            const Text("لا توجد منتجات مطابقة", style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 80),
                      itemCount: products.length,
                      itemBuilder: (context, index) {
                        final product = products[index];
                        return _buildProductCard(context, database, settings, product);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, AppDatabase db, SettingsProvider settings, Product product) {
    // التنبيه إذا كانت الكمية أقل من أو تساوي حد الطلب
    final isLowStock = product.stock <= product.minQuantity;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(15),
        onTap: () => _showProductOptions(context, db, settings, product),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isLowStock ? const Color(0xFFFFF5F5) : const Color(0xFFF4F7FE),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isLowStock ? Icons.warning_amber_rounded : Icons.inventory_2, 
            color: isLowStock ? Colors.red : const Color(0xFF4318FF),
            size: 28,
          ),
        ),
        title: Text(
          product.name,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF2B3674)),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 5),
            Text("باركود: ${product.barcode}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 8),
            Row(
              children: [
                _buildInfoTag("${(product.price / 100).toStringAsFixed(2)} ${settings.currency}", Colors.green, Icons.sell),
                const SizedBox(width: 8),
                _buildInfoTag("${product.stock} قطعة", isLowStock ? Colors.red : const Color(0xFF2B3674), Icons.layers),
              ],
            ),
          ],
        ),
        trailing: const Icon(Icons.more_vert, color: Colors.grey),
      ),
    );
  }

  Widget _buildInfoTag(String text, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  void _showProductOptions(BuildContext context, AppDatabase db, SettingsProvider settings, Product product) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text(product.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.edit, color: Colors.blue),
              title: const Text("تعديل البيانات"),
              onTap: () { Navigator.pop(ctx); _showProductDialog(context, db, product); },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner, color: Colors.teal),
              title: const Text("طباعة ملصق الباركود"),
              onTap: () { Navigator.pop(ctx); _printProductBarcode(product, settings); },
            ),
            ListTile(
              leading: const Icon(Icons.qr_code, color: Colors.black),
              title: const Text("عرض الباركود على الشاشة"),
              onTap: () { Navigator.pop(ctx); _showBarcodeDialog(context, product); },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text("حذف المنتج", style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                _confirmDelete(context, db, product);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _printProductBarcode(Product product, SettingsProvider settings) async {
    await PdfService.generateBarcodeLabel(
      productName: product.name,
      price: (product.price / 100).toStringAsFixed(2),
      barcode: product.barcode,
      companyName: settings.companyName,
      currency: settings.currency,
    );
  }

  void _showProductDialog(BuildContext context, AppDatabase db, Product? product) {
    final nameCtrl = TextEditingController(text: product?.name);
    final barcodeCtrl = TextEditingController(text: product?.barcode);
    final priceCtrl = TextEditingController(text: product != null ? (product.price / 100).toString() : "");
    final costCtrl = TextEditingController(text: product != null ? (product.cost / 100).toString() : ""); 
    final stockCtrl = TextEditingController(text: product?.stock.toString() ?? "0");
    // حقل حد الطلب الجديد
    final minQtyCtrl = TextEditingController(text: product?.minQuantity.toString() ?? "5");

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(product == null ? "إضافة منتج جديد" : "تعديل المنتج"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "اسم المنتج *")),
              const SizedBox(height: 10),
              TextField(
                controller: barcodeCtrl, 
                decoration: InputDecoration(
                  labelText: "الباركود", 
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.refresh),
                    onPressed: () => barcodeCtrl.text = DateTime.now().millisecondsSinceEpoch.toString().substring(6),
                  )
                )
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "سعر البيع"))),
                  const SizedBox(width: 10),
                  Expanded(child: TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "التكلفة"))),
                ],
              ),
              const SizedBox(height: 10),
              TextField(controller: stockCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: "الكمية الحالية")),
              const SizedBox(height: 10),
              // حقل إدخال حد الطلب
              TextField(
                controller: minQtyCtrl, 
                keyboardType: TextInputType.number, 
                decoration: const InputDecoration(
                  labelText: "حد الطلب (التنبيه عند النقص)",
                  prefixIcon: Icon(Icons.notification_important_outlined),
                )
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.isNotEmpty && priceCtrl.text.isNotEmpty) {
                final price = (double.tryParse(priceCtrl.text) ?? 0) * 100;
                final cost = (double.tryParse(costCtrl.text) ?? 0) * 100; 
                final stock = int.tryParse(stockCtrl.text) ?? 0;
                final minQty = int.tryParse(minQtyCtrl.text) ?? 5;
                final barcode = barcodeCtrl.text.isEmpty ? DateTime.now().millisecondsSinceEpoch.toString().substring(6) : barcodeCtrl.text;

                final companion = ProductsCompanion(
                  name: drift.Value(nameCtrl.text),
                  barcode: drift.Value(barcode),
                  price: drift.Value(price.toInt()),
                  cost: drift.Value(cost.toInt()), 
                  stock: drift.Value(stock),
                  minQuantity: drift.Value(minQty), // حفظ القيمة الجديدة
                );

                if (product == null) {
                  await db.into(db.products).insert(companion);
                } else {
                  await (db.update(db.products)..where((t) => t.id.equals(product.id))).write(companion);
                }
                Navigator.pop(ctx);
              }
            },
            child: const Text("حفظ"),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context, AppDatabase db, Product product) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("تأكيد الحذف"),
        content: Text("هل أنت متأكد من حذف ${product.name}؟"),
        actions: [
          TextButton(onPressed: ()=>Navigator.pop(c), child: const Text("إلغاء")),
          TextButton(onPressed: () async {
            await (db.delete(db.products)..where((t) => t.id.equals(product.id))).go();
            Navigator.pop(c);
          }, child: const Text("حذف", style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }

  void _showBarcodeDialog(BuildContext context, Product product) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            BarcodeWidget(barcode: Barcode.code128(), data: product.barcode, width: 200, height: 80, drawText: false),
            const SizedBox(height: 20),
            Text(product.barcode, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 2)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إغلاق"))],
      ),
    );
  }
}