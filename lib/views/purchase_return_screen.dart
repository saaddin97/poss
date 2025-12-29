import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

class PurchaseReturnScreen extends StatefulWidget {
  const PurchaseReturnScreen({super.key});

  @override
  State<PurchaseReturnScreen> createState() => _PurchaseReturnScreenState();
}

class _PurchaseReturnScreenState extends State<PurchaseReturnScreen> {
  final _searchController = TextEditingController();
  List<PurchaseItem>? _invoiceItems;
  Purchase? _selectedPurchase;
  bool _isLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // دالة البحث عن فاتورة شراء
  Future<void> _searchInvoice(AppDatabase db) async {
    final id = int.tryParse(_searchController.text);
    if (id == null) return;

    setState(() => _isLoading = true);

    final purchase = await (db.select(db.purchases)..where((t) => t.id.equals(id))).getSingleOrNull();
    
    if (purchase != null) {
      final items = await (db.select(db.purchaseItems)..where((t) => t.purchaseId.equals(id))).get();
      setState(() {
        _selectedPurchase = purchase;
        _invoiceItems = items;
      });
    } else {
      setState(() {
        _selectedPurchase = null;
        _invoiceItems = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("❌ لم يتم العثور على فاتورة شراء بهذا الرقم"), backgroundColor: Colors.red)
        );
      }
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text("مرتجع مشتريات مطور", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF16A085),
        iconTheme: const IconThemeData(color: Colors.white),
        centerTitle: true,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // كرت البحث
              _buildSearchCard(database),
              const SizedBox(height: 20),

              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_selectedPurchase != null)
                Expanded(child: _buildInvoiceItemsList(database))
              else
                _buildEmptyState(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchCard(AppDatabase db) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(hintText: "رقم فاتورة الشراء...", border: InputBorder.none),
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _searchInvoice(db),
              ),
            ),
            IconButton(icon: const Icon(Icons.search, color: Color(0xFF16A085)), onPressed: () => _searchInvoice(db)),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceItemsList(AppDatabase db) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("أصناف الفاتورة #${_selectedPurchase!.id}:", style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            itemCount: _invoiceItems?.length ?? 0,
            itemBuilder: (context, index) {
              final item = _invoiceItems![index];
              return FutureBuilder<Product>(
                future: (db.select(db.products)..where((t) => t.id.equals(item.productId))).getSingle(),
                builder: (context, snapshot) {
                  final productName = snapshot.data?.name ?? "جاري التحميل...";
                  return Card(
                    child: ListTile(
                      title: Text(productName),
                      subtitle: Text("الكمية: ${item.quantity} | التكلفة: ${(item.cost / 100).toStringAsFixed(2)}"),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                        onPressed: () => _showReturnDialog(db, item, productName),
                        child: const Text("إرجاع للمورد"),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  void _showReturnDialog(AppDatabase db, PurchaseItem item, String productName) {
    final qtyCtrl = TextEditingController(text: "1");
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("إرجاع: $productName"),
        content: TextField(
          controller: qtyCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: "الكمية المراد إرجاعها"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () async {
              final int? qty = int.tryParse(qtyCtrl.text);
              if (qty == null || qty <= 0 || qty > item.quantity) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("⚠️ كمية غير صالحة")));
                return;
              }

              Navigator.pop(ctx);
              setState(() => _isLoading = true);

              try {
                // استخدام الدالة المحاسبية الموحدة
                await db.processFullPurchaseReturn(
                  purchaseId: item.purchaseId,
                  productId: item.productId,
                  quantity: qty,
                  costPerUnit: item.cost,
                  isCash: _selectedPurchase!.isCash,
                  supplierId: _selectedPurchase!.supplierId,
                );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم المرتجع وتحديث الحسابات بنجاح"), backgroundColor: Colors.green));
                  _searchInvoice(db);
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("❌ خطأ: $e"), backgroundColor: Colors.red));
              }
              setState(() => _isLoading = false);
            },
            child: const Text("تأكيد"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Expanded(child: Center(child: Text("ابحث عن فاتورة شراء للبدء")));
  }
}