import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart'; // <--- 1. استدعاء الإعدادات

class StockAdjustmentScreen extends StatefulWidget {
  const StockAdjustmentScreen({super.key});

  @override
  State<StockAdjustmentScreen> createState() => _StockAdjustmentScreenState();
}

class _StockAdjustmentScreenState extends State<StockAdjustmentScreen> {
  Product? _selectedProduct;
  final _currentStockController = TextEditingController();
  final _newStockController = TextEditingController();
  final _reasonController = TextEditingController();
  
  int _difference = 0; // الفرق بين القديم والجديد

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context); // <--- 2. الاستماع للعملة

    return Scaffold(
      appBar: AppBar(
        title: const Text("تسوية المخزون (تعديل الكميات)", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.blueGrey,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. اختيار المنتج
              const Text("اختر المنتج المراد تعديله:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              StreamBuilder<List<Product>>(
                stream: database.select(database.products).watch(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  
                  // التأكد من أن المنتج المختار لا يزال موجوداً
                  if (_selectedProduct != null && !snapshot.data!.any((p) => p.id == _selectedProduct!.id)) {
                    _selectedProduct = null;
                  }

                  return DropdownButtonFormField<Product>(
                    isExpanded: true,
                    decoration: const InputDecoration(border: OutlineInputBorder(), prefixIcon: Icon(Icons.inventory)),
                    hint: const Text("ابحث عن المنتج..."),
                    value: _selectedProduct,
                    items: snapshot.data!.map((p) {
                      return DropdownMenuItem(value: p, child: Text(p.name));
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedProduct = val;
                        if (val != null) {
                          _currentStockController.text = val.stock.toString();
                          _calculateDifference();
                        }
                      });
                    },
                  );
                },
              ),

              const SizedBox(height: 20),

              // 2. عرض الكميات
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _currentStockController,
                      enabled: false, // لا يمكن تعديله يدوياً
                      decoration: const InputDecoration(labelText: "الكمية الحالية (في النظام)", border: OutlineInputBorder(), filled: true),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: TextField(
                      controller: _newStockController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: "الكمية الفعلية (الجديدة)", border: OutlineInputBorder()),
                      onChanged: (val) => _calculateDifference(),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // 3. عرض الفرق والتأثير المالي
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: _difference < 0 ? Colors.red.shade50 : (_difference > 0 ? Colors.green.shade50 : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Icon(
                      _difference < 0 ? Icons.trending_down : (_difference > 0 ? Icons.trending_up : Icons.remove),
                      color: _difference < 0 ? Colors.red : (_difference > 0 ? Colors.green : Colors.grey),
                      size: 40,
                    ),
                    const SizedBox(width: 15),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "الفرق: $_difference قطع",
                          style: TextStyle(
                            fontSize: 18, 
                            fontWeight: FontWeight.bold,
                            color: _difference < 0 ? Colors.red : (_difference > 0 ? Colors.green : Colors.black),
                          ),
                        ),
                        if (_selectedProduct != null && _difference != 0)
                          Text(
                            // <--- استخدام العملة هنا
                            _difference < 0 
                                ? "سيتم تسجيل خسارة بقيمة: ${((_difference.abs() * _selectedProduct!.cost) / 100).toStringAsFixed(2)} ${settings.currency}"
                                : "سيتم تسجيل زيادة مخزنية بقيمة: ${((_difference * _selectedProduct!.cost) / 100).toStringAsFixed(2)} ${settings.currency}",
                            style: const TextStyle(fontSize: 12),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 4. سبب التعديل
              TextField(
                controller: _reasonController,
                decoration: const InputDecoration(
                  labelText: "سبب التعديل (ملاحظات)",
                  hintText: "مثال: بضاعة تالفة، خطأ في العد، هدية...",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.note),
                ),
              ),

              const SizedBox(height: 30),

              // 5. زر الحفظ
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueGrey,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _selectedProduct == null || _newStockController.text.isEmpty ? null : () => _saveAdjustment(database),
                  icon: const Icon(Icons.save_as),
                  label: const Text("حفظ التسوية وتحديث المخزون", style: TextStyle(fontSize: 18)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _calculateDifference() {
    setState(() {
      int current = int.tryParse(_currentStockController.text) ?? 0;
      int newStock = int.tryParse(_newStockController.text) ?? current;
      _difference = newStock - current;
    });
  }

  Future<void> _saveAdjustment(AppDatabase db) async {
    if (_difference == 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("الكمية لم تتغير!")));
      return;
    }

    final newStock = int.parse(_newStockController.text);
    final valueDiff = (_difference.abs() * _selectedProduct!.cost).toInt(); // القيمة المالية للفرق

    // 1. تحديث المخزون
    await (db.update(db.products)..where((t) => t.id.equals(_selectedProduct!.id)))
        .write(ProductsCompanion(stock: drift.Value(newStock)));

    // 2. تسجيل الأثر المالي في الخزينة
    if (_difference < 0) {
      await db.into(db.transactions).insert(TransactionsCompanion(
        type: const drift.Value('expense'),
        amount: drift.Value(valueDiff),
        description: drift.Value('تسوية مخزون (نقص): ${_selectedProduct!.name} - ${_reasonController.text}'),
        date: drift.Value(DateTime.now()),
      ));
    } else {
      await db.into(db.transactions).insert(TransactionsCompanion(
        type: const drift.Value('income'),
        amount: drift.Value(valueDiff),
        description: drift.Value('تسوية مخزون (زيادة): ${_selectedProduct!.name} - ${_reasonController.text}'),
        date: drift.Value(DateTime.now()),
      ));
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم تعديل المخزون وتسوية القيمة المالية")));
      Navigator.pop(context);
    }
  }
}