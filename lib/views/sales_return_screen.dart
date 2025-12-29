import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart'; 

class SalesReturnScreen extends StatefulWidget {
  const SalesReturnScreen({super.key});

  @override
  State<SalesReturnScreen> createState() => _SalesReturnScreenState();
}

class _SalesReturnScreenState extends State<SalesReturnScreen> {
  final _searchController = TextEditingController();
  List<SaleItem>? _invoiceItems;
  Sale? _selectedSale;
  bool _isLoading = false;

  // دالة البحث عن فاتورة
  Future<void> _searchInvoice(AppDatabase db) async {
    final id = int.tryParse(_searchController.text);
    if (id == null) return;

    setState(() => _isLoading = true);

    final sale = await (db.select(db.sales)..where((t) => t.id.equals(id))).getSingleOrNull();
    
    if (sale != null) {
      final items = await (db.select(db.saleItems)..where((t) => t.saleId.equals(id))).get();
      setState(() {
        _selectedSale = sale;
        _invoiceItems = items;
      });
    } else {
      setState(() {
        _selectedSale = null;
        _invoiceItems = null;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("❌ لم يتم العثور على فاتورة بهذا الرقم"), backgroundColor: Colors.red)
        );
      }
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      appBar: AppBar(
        title: const Text("مرتجع مبيعات احترافي", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF8E44AD),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // حقل البحث
              _buildSearchCard(database),
              const SizedBox(height: 20),

              // عرض محتويات الفاتورة
              if (_isLoading)
                const Center(child: CircularProgressIndicator())
              else if (_selectedSale != null)
                Expanded(child: _buildInvoiceDetails(database, settings))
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
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: "أدخل رقم الفاتورة للبحث عنها...",
                  border: InputBorder.none,
                ),
                keyboardType: TextInputType.number,
                onSubmitted: (_) => _searchInvoice(db),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.search, color: Color(0xFF8E44AD)),
              onPressed: () => _searchInvoice(db),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInvoiceDetails(AppDatabase db, SettingsProvider settings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("أصناف الفاتورة #${_selectedSale!.id}:", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.builder(
            itemCount: _invoiceItems?.length ?? 0,
            itemBuilder: (context, index) {
              final item = _invoiceItems![index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("الكمية المباعة: ${item.quantity} | السعر: ${(item.price / 100).toStringAsFixed(2)}"),
                  trailing: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                    onPressed: () => _showReturnDialog(db, item),
                    child: const Text("إرجاع"),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  void _showReturnDialog(AppDatabase db, SaleItem item) {
    final qtyCtrl = TextEditingController(text: "1");
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text("إرجاع: ${item.productName}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("أدخل الكمية المراد إرجاعها للمخزن:"),
            const SizedBox(height: 10),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), labelText: "الكمية"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () async {
              final int? qtyToReturn = int.tryParse(qtyCtrl.text);
              if (qtyToReturn == null || qtyToReturn <= 0 || qtyToReturn > item.quantity) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("⚠️ كمية غير صالحة!"), backgroundColor: Colors.orange)
                );
                return;
              }

              // إغلاق النافذة والبدء في المعالجة
              Navigator.pop(ctx);
              setState(() => _isLoading = true);

              try {
                // استدعاء الدالة الجديدة التي تصلح الأثر المالي والمخزني معاً
                await db.processFullSalesReturn(
                  saleId: item.saleId,
                  productId: item.productId!,
                  quantity: qtyToReturn,
                  pricePerUnit: item.price,
                  isCash: _selectedSale!.isCash,
                  customerId: _selectedSale!.customerId,
                );

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("✅ تمت عملية المرتجع وتحديث الخزينة/الرصيد بنجاح"), backgroundColor: Colors.green)
                  );
                  // إعادة البحث لتحديث الأرقام المعروضة
                  _searchInvoice(db);
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("❌ خطأ: $e"), backgroundColor: Colors.red)
                  );
                }
              }
              setState(() => _isLoading = false);
            },
            child: const Text("تأكيد المرتجع المالي"),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Expanded(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.receipt_long_outlined, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 10),
            const Text("يرجى البحث عن فاتورة للبدء في المرتجع", style: TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}