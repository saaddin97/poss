import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

class SupplierPaymentScreen extends StatefulWidget {
  const SupplierPaymentScreen({super.key});

  @override
  State<SupplierPaymentScreen> createState() => _SupplierPaymentScreenState();
}

class _SupplierPaymentScreenState extends State<SupplierPaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  Supplier? _selectedSupplier;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("سند صرف (سداد مورد)", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.orange.shade800,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. اختيار المورد
              const Text("اختر المورد المراد سداد دينه:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              StreamBuilder<List<Supplier>>(
                stream: db.select(db.suppliers).watch(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final suppliers = snapshot.data!;
                  return DropdownButtonFormField<Supplier>(
                    decoration: const InputDecoration(border: OutlineInputBorder(), prefixIcon: Icon(Icons.local_shipping)),
                    hint: const Text("ابحث عن اسم المورد"),
                    value: _selectedSupplier,
                    isExpanded: true,
                    items: suppliers.map((s) => DropdownMenuItem(
                      value: s, 
                      child: Text("${s.name} (المطلوب له: ${(s.balance/100).toStringAsFixed(2)})")
                    )).toList(),
                    onChanged: (val) => setState(() => _selectedSupplier = val),
                    validator: (val) => val == null ? "يرجى اختيار مورد" : null,
                  );
                },
              ),
              const SizedBox(height: 20),

              // 2. المبلغ
              const Text("المبلغ المدفوع:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.red),
                decoration: InputDecoration(
                  hintText: "0.00",
                  suffixText: settings.currency,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.outbox, color: Colors.red),
                ),
                validator: (val) => (val == null || double.tryParse(val) == null) ? "ادخل مبلغاً صحيحاً" : null,
              ),
              const SizedBox(height: 20),

              // 3. ملاحظات
              const Text("بيان الصرف:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  hintText: "مثال: دفعة من حساب توريد بضاعة...",
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              // 4. زر الحفظ
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: () => _savePayment(db),
                  icon: const Icon(Icons.check_circle),
                  label: const Text("حفظ السند وخصم من الخزينة", style: TextStyle(fontSize: 18)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade800,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _savePayment(AppDatabase db) async {
    if (!_formKey.currentState!.validate()) return;

    final amountDouble = double.parse(_amountController.text);
    final amountInt = (amountDouble * 100).toInt();

    showDialog(context: context, barrierDismissible: false, builder: (c) => const Center(child: CircularProgressIndicator()));

    try {
      // 1. تسجيل حركة مصروف (Expense) في الخزينة
      await db.into(db.transactions).insert(TransactionsCompanion(
        type: const drift.Value('expense'),
        amount: drift.Value(amountInt),
        description: drift.Value("سند صرف للمورد: ${_selectedSupplier!.name} - ${_noteController.text}"),
        date: drift.Value(DateTime.now()),
      ));

      // 2. تحديث رصيد المورد (ينقص الدين الذي علينا له)
      final newBalance = _selectedSupplier!.balance - amountInt;
      await (db.update(db.suppliers)..where((t) => t.id.equals(_selectedSupplier!.id)))
          .write(SuppliersCompanion(balance: drift.Value(newBalance)));

      if (mounted) {
        Navigator.pop(context); // إغلاق التحميل
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم تسجيل الصرف وتحديث حساب المورد"), backgroundColor: Colors.orange)
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
      }
    }
  }
}