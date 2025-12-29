import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      appBar: AppBar(
        title: const Text("إدارة الموردين والذمم", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF2B3674),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showSupplierDialog(context, database, null),
        label: const Text("مورد جديد", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.local_shipping, color: Colors.white),
        backgroundColor: const Color(0xFF4318FF),
      ),

      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // === بطاقة ملخص الديون (المستحقة علينا) ===
              StreamBuilder<List<Supplier>>(
                stream: database.select(database.suppliers).watch(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox();
                  final suppliers = snapshot.data!;
                  // حساب إجمالي الديون (المبالغ التي علينا للموردين)
                  final totalDebt = suppliers.fold<double>(0, (sum, s) => sum + s.balance);

                  return Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3F51B5), Color(0xFF5C6BC0)], // ألوان زرقاء للموردين
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF3F51B5).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 8)),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("مستحقات الموردين (علينا)", style: TextStyle(color: Colors.white, fontSize: 16)),
                            const SizedBox(height: 8),
                            Text(
                              "${(totalDebt / 100).toStringAsFixed(2)} ${settings.currency}",
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 28, color: Colors.white),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle),
                          child: const Icon(Icons.account_balance, color: Colors.white, size: 30),
                        ),
                      ],
                    ),
                  );
                },
              ),
              
              const SizedBox(height: 25),

              // === شريط البحث ===
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
                ),
                child: TextField(
                  decoration: const InputDecoration(
                    hintText: "بحث عن مورد...",
                    prefixIcon: Icon(Icons.search, color: Color(0xFF2B3674)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 15),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
              
              const SizedBox(height: 20),

              // === قائمة الموردين ===
              Expanded(
                child: StreamBuilder<List<Supplier>>(
                  stream: database.select(database.suppliers).watch(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return Center(child: Text("خطأ: ${snapshot.error}"));
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                    var suppliers = snapshot.data!;
                    
                    if (_searchQuery.isNotEmpty) {
                      suppliers = suppliers.where((s) {
                        final name = s.name.toLowerCase();
                        final phone = s.phone ?? "";
                        final query = _searchQuery.toLowerCase();
                        return name.contains(query) || phone.contains(query);
                      }).toList();
                    }

                    if (suppliers.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_outlined, size: 60, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            Text("لا يوجد موردين", style: TextStyle(color: Colors.grey.shade500)),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: suppliers.length,
                      separatorBuilder: (c, i) => const SizedBox(height: 10),
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 80),
                      itemBuilder: (context, index) {
                        final supplier = suppliers[index];
                        final balance = supplier.balance;
                        final hasBalance = balance > 0;
                        
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: InkWell(
                            onTap: () => _showSupplierActionDialog(context, database, supplier),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: const Color(0xFFF4F7FE),
                                  child: Text(
                                    supplier.name.isNotEmpty ? supplier.name[0] : "?",
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4318FF), fontSize: 18),
                                  ),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(supplier.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2B3674))),
                                      const SizedBox(height: 4),
                                      if (supplier.phone != null)
                                        Row(
                                          children: [
                                            const Icon(Icons.phone, size: 14, color: Colors.grey),
                                            const SizedBox(width: 4),
                                            Text(supplier.phone!, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text("مستحق له", style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                                    Text(
                                      "${(balance / 100).toStringAsFixed(2)} ${settings.currency}",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold, 
                                        fontSize: 16,
                                        color: hasBalance ? Colors.red : Colors.green, // أحمر يعني علينا دين
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                const Icon(Icons.more_vert, color: Colors.grey),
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
    );
  }

  // === النوافذ المنبثقة ===

  void _showSupplierDialog(BuildContext context, AppDatabase db, Supplier? supplier) {
    final nameController = TextEditingController(text: supplier?.name);
    final phoneController = TextEditingController(text: supplier?.phone);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(supplier == null ? "إضافة مورد جديد" : "تعديل بيانات المورد", style: const TextStyle(color: Color(0xFF2B3674), fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: "اسم المورد", prefixIcon: Icon(Icons.business), border: OutlineInputBorder())),
            const SizedBox(height: 15),
            TextField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: "رقم الهاتف", prefixIcon: Icon(Icons.phone), border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4318FF), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                if (supplier == null) {
                  await db.into(db.suppliers).insert(SuppliersCompanion(
                    name: drift.Value(nameController.text),
                    phone: drift.Value(phoneController.text),
                    balance: const drift.Value(0),
                  ));
                } else {
                  await (db.update(db.suppliers)..where((t) => t.id.equals(supplier.id))).write(SuppliersCompanion(
                    name: drift.Value(nameController.text),
                    phone: drift.Value(phoneController.text),
                  ));
                }
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text("حفظ"),
          ),
        ],
      ),
    );
  }

  void _showSupplierActionDialog(BuildContext context, AppDatabase db, Supplier supplier) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            Text(supplier.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
            const SizedBox(height: 20),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.edit, color: Colors.blue)),
              title: const Text("تعديل البيانات"),
              onTap: () {
                Navigator.pop(ctx);
                _showSupplierDialog(context, db, supplier);
              },
            ),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.payment, color: Colors.orange)),
              title: const Text("صرف دفعة للمورد"),
              subtitle: const Text("سداد جزء من المستحقات"),
              onTap: () {
                Navigator.pop(ctx);
                _showPaymentDialog(context, db, supplier);
              },
            ),
            
            const Divider(),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.delete, color: Colors.red)),
              title: const Text("حذف المورد"),
              onTap: () async {
                Navigator.pop(ctx);
                bool confirm = await showDialog(
                  context: context, 
                  builder: (c) => AlertDialog(
                    title: const Text("تأكيد الحذف"),
                    content: const Text("هل أنت متأكد؟ سيتم حذف المورد."),
                    actions: [
                      TextButton(onPressed: ()=>Navigator.pop(c, false), child: const Text("لا")),
                      TextButton(onPressed: ()=>Navigator.pop(c, true), child: const Text("نعم", style: TextStyle(color: Colors.red))),
                    ],
                  )
                ) ?? false;

                if(confirm) {
                  (db.delete(db.suppliers)..where((t) => t.id.equals(supplier.id))).go();
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم حذف المورد")));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showPaymentDialog(BuildContext context, AppDatabase db, Supplier supplier) {
    final amountController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("سداد لـ: ${supplier.name}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("المستحق الحالي:"),
                  Text("${(supplier.balance/100).toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                ],
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: "المبلغ المدفوع", prefixIcon: Icon(Icons.monetization_on_outlined), border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF27AE60), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () async {
              final amount = double.tryParse(amountController.text) ?? 0.0;
              if (amount > 0) {
                final amountInt = (amount * 100).toInt();
                
                // 1. تحديث رصيد المورد (ينقص لأننا سددنا)
                final newBalance = supplier.balance - amountInt;
                await (db.update(db.suppliers)..where((t) => t.id.equals(supplier.id)))
                    .write(SuppliersCompanion(balance: drift.Value(newBalance)));

                // 2. تسجيل العملية في الخزينة كمصروف
                await db.into(db.transactions).insert(TransactionsCompanion(
                  type: const drift.Value('expense'), // صرف
                  amount: drift.Value(amountInt),
                  description: drift.Value('سند صرف للمورد: ${supplier.name}'),
                  date: drift.Value(DateTime.now()),
                ));

                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("تم تسجيل السند بنجاح"), backgroundColor: Colors.green));
              }
            },
            child: const Text("تأكيد الصرف"),
          )
        ],
      ),
    );
  }
}