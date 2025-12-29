import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection; 
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class TreasuryScreen extends StatelessWidget {
  const TreasuryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final currencyFormat = NumberFormat("#,##0.00", "en_US");

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FD),
        appBar: AppBar(
          title: const Text("الخزينة والمصروفات", style: TextStyle(fontWeight: FontWeight.bold)),
          centerTitle: true,
          elevation: 0,
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF2B3674),
          actions: [
            IconButton(
              icon: const Icon(Icons.print_outlined),
              tooltip: "طباعة تقرير الخزينة",
              onPressed: () => _printTreasuryReport(context, database, settings),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              // === بطاقة الرصيد الكبيرة ===
              StreamBuilder<List<Transaction>>(
                stream: database.select(database.transactions).watch(),
                builder: (context, snapshot) {
                  double balance = 0;
                  if (snapshot.hasData) {
                    for (var t in snapshot.data!) {
                      if (t.type == 'income') {
                        balance += t.amount;
                      } else {
                        balance -= t.amount;
                      }
                    }
                  }
                  balance = balance / 100;

                  return Container(
                    padding: const EdgeInsets.all(24),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2B3674), Color(0xFF4318FF)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF4318FF).withOpacity(0.3),
                          blurRadius: 15,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Text(
                          "الرصيد الحالي في الخزينة",
                          style: TextStyle(color: Colors.white70, fontSize: 16),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          "${currencyFormat.format(balance)} ${settings.currency}",
                          style: TextStyle(
                            color: balance >= 0 ? Colors.white : const Color(0xFFFF8A80),
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 25),

              // === أزرار العمليات السريعة ===
              Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      context: context,
                      title: "تسجيل مصروف",
                      icon: Icons.remove_circle_outline,
                      color: Colors.red,
                      onTap: () => _showAddDialog(context, database, 'expense', settings.currency),
                    ),
                  ),
                  const SizedBox(width: 15),
                  Expanded(
                    child: _buildActionButton(
                      context: context,
                      title: "تسجيل إيراد",
                      icon: Icons.add_circle_outline,
                      color: Colors.green,
                      onTap: () => _showAddDialog(context, database, 'income', settings.currency),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),
              
              // === عنوان القائمة ===
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  "سجل الحركات الأخيرة",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2B3674)),
                ),
              ),
              const SizedBox(height: 15),

              // === قائمة الحركات ===
              Expanded(
                child: StreamBuilder<List<Transaction>>(
                  stream: (database.select(database.transactions)
                        ..orderBy([(t) => drift.OrderingTerm(expression: t.date, mode: drift.OrderingMode.desc)]))
                      .watch(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                    final list = snapshot.data!;

                    if (list.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.history_toggle_off, size: 60, color: Colors.grey.shade300),
                            const SizedBox(height: 10),
                            Text("لا توجد حركات مسجلة", style: TextStyle(color: Colors.grey.shade500)),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      itemCount: list.length,
                      physics: const BouncingScrollPhysics(),
                      itemBuilder: (context, index) {
                        final item = list[index];
                        final isExpense = item.type == 'expense';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isExpense ? Colors.red.withOpacity(0.1) : Colors.green.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isExpense ? Icons.arrow_upward : Icons.arrow_downward,
                                  color: isExpense ? Colors.red : Colors.green,
                                ),
                              ),
                              const SizedBox(width: 15),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.description, 
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF2B3674)),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      DateFormat('yyyy/MM/dd  hh:mm a').format(item.date),
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                "${isExpense ? '-' : '+'} ${(item.amount / 100).toStringAsFixed(2)}",
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isExpense ? Colors.red : Colors.green,
                                ),
                              ),
                            ],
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

  Widget _buildActionButton({required BuildContext context, required String title, required IconData icon, required Color color, required VoidCallback onTap}) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withOpacity(0.05),
        foregroundColor: color,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: BorderSide(color: color.withOpacity(0.2)),
        ),
      ),
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  Future<void> _printTreasuryReport(BuildContext context, AppDatabase db, SettingsProvider settings) async {
    final transactions = await (db.select(db.transactions)
          ..orderBy([(t) => drift.OrderingTerm(expression: t.date, mode: drift.OrderingMode.desc)]))
        .get();

    if (transactions.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("لا توجد بيانات لطباعتها")));
      }
      return;
    }

    List<List<String>> rows = transactions.map((t) {
      final isExpense = t.type == 'expense';
      return [
        (t.amount / 100).toStringAsFixed(2),
        isExpense ? "مصروف (-)" : "إيراد (+)",
        t.description,
        DateFormat('yyyy/MM/dd HH:mm').format(t.date),
      ];
    }).toList();

    await PdfService.generateTablePdf(
      title: "تقرير حركات الخزينة والمصروفات",
      headers: ["المبلغ", "النوع", "البيان / الوصف", "التاريخ"],
      rows: rows,
      companyName: settings.companyName,
    );
  }

  void _showAddDialog(BuildContext context, AppDatabase db, String type, String currency) {
    final amountController = TextEditingController();
    final descController = TextEditingController();
    final isExpense = type == 'expense';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isExpense ? "تسجيل مصروف جديد" : "تسجيل إيراد جديد", style: const TextStyle(fontWeight: FontWeight.bold)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: "المبلغ", 
                suffixText: currency,
                prefixIcon: const Icon(Icons.monetization_on_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: descController,
              decoration: InputDecoration(
                labelText: "البيان / الوصف",
                prefixIcon: const Icon(Icons.description_outlined),
                hintText: isExpense ? "مثال: إيجار المحل" : "مثال: مبيعات خارجية",
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isExpense ? Colors.red : Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              if (amountController.text.isEmpty || descController.text.isEmpty) return;

              final amount = double.tryParse(amountController.text) ?? 0.0;
              final amountInt = (amount * 100).toInt();

              await db.into(db.transactions).insert(TransactionsCompanion(
                    type: drift.Value(type),
                    amount: drift.Value(amountInt),
                    description: drift.Value(descController.text),
                    date: drift.Value(DateTime.now()),
                  ));

              if (context.mounted) Navigator.pop(context);
            },
            child: const Text("حفظ الحركة"),
          ),
        ],
      ),
    );
  }
}