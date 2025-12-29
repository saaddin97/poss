import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import 'package:intl/intl.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';

class PaymentVoucherScreen extends StatefulWidget {
  const PaymentVoucherScreen({super.key});

  @override
  State<PaymentVoucherScreen> createState() => _PaymentVoucherScreenState();
}

class _PaymentVoucherScreenState extends State<PaymentVoucherScreen> {
  final _formKey = GlobalKey<FormState>();
  Customer? _selectedCustomer;
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _voucherDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("سند قبض (تحصيل ديون)", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.teal.shade700,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. اختيار العميل
              const Text("اختر العميل المستلم منه المبلغ:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              StreamBuilder<List<Customer>>(
                stream: db.select(db.customers).watch(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  // نختار فقط العملاء الذين عليهم ديون (اختياري)
                  final customers = snapshot.data!;
                  return DropdownButtonFormField<Customer>(
                    decoration: const InputDecoration(border: OutlineInputBorder(), prefixIcon: Icon(Icons.person)),
                    hint: const Text("ابحث عن اسم العميل"),
                    value: _selectedCustomer,
                    isExpanded: true,
                    items: customers.map((c) => DropdownMenuItem(
                      value: c, 
                      child: Text("${c.name} (الدين الحالي: ${(c.balance/100).toStringAsFixed(2)})")
                    )).toList(),
                    onChanged: (val) => setState(() => _selectedCustomer = val),
                    validator: (val) => val == null ? "يرجى اختيار عميل" : null,
                  );
                },
              ),
              const SizedBox(height: 20),

              // 2. المبلغ
              const Text("المبلغ المحصل:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green),
                decoration: InputDecoration(
                  hintText: "0.00",
                  suffixText: settings.currency,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.money, color: Colors.green),
                ),
                validator: (val) => (val == null || double.tryParse(val) == null) ? "ادخل مبلغاً صحيحاً" : null,
              ),
              const SizedBox(height: 20),

              // 3. ملاحظات وتاريخ
              const Text("ملاحظات السند:", style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteController,
                decoration: const InputDecoration(
                  hintText: "مثال: دفعة من الحساب، سداد فاتورة رقم...",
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
                  onPressed: () => _saveVoucher(db),
                  icon: const Icon(Icons.save_alt),
                  label: const Text("حفظ السند وتحديث الحساب", style: TextStyle(fontSize: 18)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal.shade700,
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

  Future<void> _saveVoucher(AppDatabase db) async {
    if (!_formKey.currentState!.validate()) return;

    final amountDouble = double.parse(_amountController.text);
    final amountInt = (amountDouble * 100).toInt();

    // إظهار مؤشر تحميل
    showDialog(context: context, barrierDismissible: false, builder: (c) => const Center(child: CircularProgressIndicator()));

    try {
      // 1. تسجيل الحركة في جدول التراكم المالي (Transactions) لزيادة الكاش
      await db.into(db.transactions).insert(TransactionsCompanion(
        type: const drift.Value('income'),
        amount: drift.Value(amountInt),
        description: drift.Value("سند قبض من العميل: ${_selectedCustomer!.name} - ${_noteController.text}"),
        customerId: drift.Value(_selectedCustomer!.id), // ربط الحركة بالعميل لكشف الحساب
        date: drift.Value(DateTime.now()),
      ));

      // 2. تحديث رصيد العميل (خصم المبلغ من دينه)
      final newBalance = _selectedCustomer!.balance - amountInt;
      await (db.update(db.customers)..where((t) => t.id.equals(_selectedCustomer!.id)))
          .write(CustomersCompanion(balance: drift.Value(newBalance)));

      if (mounted) {
        Navigator.pop(context); // إغلاق التحميل
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("تم حفظ السند وتحديث مديونية العميل بنجاح"), backgroundColor: Colors.green)
        );
        Navigator.pop(context); // العودة للشاشة السابقة
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
      }
    }
  }
}