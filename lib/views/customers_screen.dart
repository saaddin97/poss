import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _searchQuery = "";

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9), // خلفية هادئة
      appBar: AppBar(
        title: const Text("إدارة العملاء والديون", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF2B3674),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCustomerDialog(context, database, null),
        label: const Text("عميل جديد", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        icon: const Icon(Icons.person_add, color: Colors.white),
        backgroundColor: const Color(0xFF4318FF),
      ),

      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // === بطاقة ملخص الديون ===
              StreamBuilder<List<Customer>>(
                stream: database.select(database.customers).watch(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox();
                  final customers = snapshot.data!;
                  // حساب إجمالي الديون (الرصيد الموجب يعني دين على العميل)
                  final totalDebt = customers.fold<double>(0, (sum, c) => sum + (c.balance > 0 ? c.balance : 0));

                  return Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEE5D50), Color(0xFFFF9068)], 
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFFEE5D50).withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 8)),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("إجمالي الديون (لنا)", style: TextStyle(color: Colors.white, fontSize: 16)),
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
                          child: const Icon(Icons.money_off, color: Colors.white, size: 30),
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
                    hintText: "بحث عن عميل بالاسم أو الهاتف...",
                    prefixIcon: Icon(Icons.search, color: Color(0xFF2B3674)),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 15),
                  ),
                  onChanged: (val) => setState(() => _searchQuery = val),
                ),
              ),
              
              const SizedBox(height: 20),

              // === قائمة العملاء ===
              Expanded(
                child: StreamBuilder<List<Customer>>(
                  stream: database.select(database.customers).watch(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return Center(child: Text("خطأ: ${snapshot.error}"));
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                    var customers = snapshot.data!;
                    
                    // تصفية النتائج
                    if (_searchQuery.isNotEmpty) {
                      customers = customers.where((c) {
                        final name = c.name.toLowerCase();
                        final phone = c.phone ?? ""; 
                        final query = _searchQuery.toLowerCase();
                        return name.contains(query) || phone.contains(query);
                      }).toList();
                    }

                    if (customers.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_off_outlined, size: 60, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            Text("لا يوجد عملاء", style: TextStyle(color: Colors.grey.shade500)),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: customers.length,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.only(bottom: 80),
                      itemBuilder: (context, index) {
                        final customer = customers[index];
                        final hasDebt = customer.balance > 0;
                        final hasCredit = customer.balance < 0;
                        
                        final phoneText = (customer.phone != null && customer.phone!.isNotEmpty) 
                            ? customer.phone! 
                            : "لا يوجد هاتف";
                            
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                          ),
                          child: InkWell(
                            onTap: () => _showCustomerActionDialog(context, database, customer),
                            child: Row(
                              children: [
                                // الأفاتار
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: const Color(0xFFF4F7FE),
                                  child: Text(
                                    customer.name.isNotEmpty ? customer.name[0] : "?",
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4318FF), fontSize: 18),
                                  ),
                                ),
                                const SizedBox(width: 15),
                                
                                // البيانات
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        customer.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2B3674)),
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          const Icon(Icons.phone, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(
                                            phoneText,
                                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                // الرصيد
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      "الرصيد", 
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500)
                                    ),
                                    Text(
                                      "${(customer.balance.abs() / 100).toStringAsFixed(2)} ${settings.currency}",
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold, 
                                        fontSize: 16,
                                        color: hasDebt ? Colors.red : (hasCredit ? Colors.green : Colors.black),
                                      ),
                                    ),
                                    if (hasDebt)
                                      const Text("(عليه)", style: TextStyle(fontSize: 10, color: Colors.red)),
                                    if (hasCredit)
                                      const Text("(له)", style: TextStyle(fontSize: 10, color: Colors.green)),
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

  // === النوافذ المنبثقة (Dialogs) ===

  // نافذة الإضافة/التعديل
  void _showCustomerDialog(BuildContext context, AppDatabase db, Customer? customer) {
    final nameController = TextEditingController(text: customer?.name);
    final phoneController = TextEditingController(text: customer?.phone);
    final addressController = TextEditingController(text: customer?.address);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          customer == null ? "إضافة عميل جديد" : "تعديل بيانات العميل",
          style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B3674)),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController, 
                decoration: const InputDecoration(labelText: "اسم العميل", prefixIcon: Icon(Icons.person), border: OutlineInputBorder())
              ),
              const SizedBox(height: 15),
              TextField(
                controller: phoneController, 
                keyboardType: TextInputType.phone, 
                decoration: const InputDecoration(labelText: "رقم الهاتف", prefixIcon: Icon(Icons.phone), border: OutlineInputBorder())
              ),
              const SizedBox(height: 15),
              TextField(
                controller: addressController, 
                decoration: const InputDecoration(labelText: "العنوان", prefixIcon: Icon(Icons.location_on), border: OutlineInputBorder())
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4318FF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (nameController.text.isNotEmpty) {
                if (customer == null) {
                  await db.into(db.customers).insert(CustomersCompanion(
                    name: drift.Value(nameController.text),
                    phone: drift.Value(phoneController.text),
                    address: drift.Value(addressController.text),
                    balance: const drift.Value(0),
                  ));
                } else {
                  await (db.update(db.customers)..where((t) => t.id.equals(customer.id))).write(CustomersCompanion(
                    name: drift.Value(nameController.text),
                    phone: drift.Value(phoneController.text),
                    address: drift.Value(addressController.text),
                  ));
                }
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text("حفظ البيانات"),
          ),
        ],
      ),
    );
  }

  // قائمة الإجراءات السفلية
  void _showCustomerActionDialog(BuildContext context, AppDatabase db, Customer customer) {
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
            Text(customer.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
            const SizedBox(height: 20),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.blue.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.edit, color: Colors.blue)),
              title: const Text("تعديل البيانات"),
              onTap: () {
                Navigator.pop(ctx);
                _showCustomerDialog(context, db, customer);
              },
            ),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.payment, color: Colors.green)),
              title: const Text("تسجيل دفعة (قبض)"),
              subtitle: const Text("خصم من دين العميل"),
              onTap: () {
                Navigator.pop(ctx);
                _showPaymentDialog(context, db, customer);
              },
            ),
            
            const Divider(),
            
            ListTile(
              leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.delete, color: Colors.red)),
              title: const Text("حذف العميل"),
              onTap: () async {
                Navigator.pop(ctx);
                bool confirm = await showDialog(
                  context: context, 
                  builder: (c) => AlertDialog(
                    title: const Text("تأكيد الحذف"),
                    content: const Text("هل أنت متأكد؟ سيتم حذف العميل وسجل ديونه بالكامل."),
                    actions: [
                      TextButton(onPressed: ()=>Navigator.pop(c, false), child: const Text("إلغاء")),
                      TextButton(onPressed: ()=>Navigator.pop(c, true), child: const Text("حذف", style: TextStyle(color: Colors.red))),
                    ],
                  )
                ) ?? false;

                if(confirm) {
                  (db.delete(db.customers)..where((t) => t.id.equals(customer.id))).go();
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تم حذف العميل ${customer.name}")));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // نافذة تسجيل الدفعة
  void _showPaymentDialog(BuildContext context, AppDatabase db, Customer customer) {
    final amountController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("تسديد من ${customer.name}"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text("الدين الحالي:"),
                  Text("${(customer.balance/100).toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                ],
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: "المبلغ المدفوع", 
                prefixIcon: Icon(Icons.monetization_on_outlined),
                border: OutlineInputBorder()
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF27AE60),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
            ),
            onPressed: () async {
              final amount = double.tryParse(amountController.text) ?? 0.0;
              if (amount > 0) {
                final amountInt = (amount * 100).toInt();
                
                // تحديث الرصيد (ينقص الدين)
                final newBalance = customer.balance - amountInt;
                await (db.update(db.customers)..where((t) => t.id.equals(customer.id)))
                    .write(CustomersCompanion(balance: drift.Value(newBalance)));

                // تسجيل الدفعة في الخزينة
                await db.into(db.transactions).insert(TransactionsCompanion(
                  type: const drift.Value('income'),
                  amount: drift.Value(amountInt),
                  description: drift.Value('دفعة من العميل: ${customer.name}'),
                  date: drift.Value(DateTime.now()),
                ));

                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم تسجيل الدفعة بنجاح"), backgroundColor: Colors.green));
              }
            },
            child: const Text("تأكيد الدفع"),
          )
        ],
      ),
    );
  }
}