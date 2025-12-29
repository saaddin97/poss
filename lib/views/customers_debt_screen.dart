import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart'; // استدعاء خدمة الطباعة

class CustomersDebtScreen extends StatefulWidget {
  const CustomersDebtScreen({super.key});

  @override
  State<CustomersDebtScreen> createState() => _CustomersDebtScreenState();
}

class _CustomersDebtScreenState extends State<CustomersDebtScreen> {
  final DateTime _startDate = DateTime.now().subtract(const Duration(days: 365));
  final DateTime _endDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("تقرير الديون وكشوفات الحساب", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFFC0392B),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // زر طباعة تقرير إجمالي الديون لكل العملاء
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: "طباعة إجمالي الديون",
            onPressed: () => _printGeneralDebtReport(db, settings),
          ),
        ],
      ),
      body: StreamBuilder<List<Customer>>(
        stream: db.select(db.customers).watch(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final customersWithDebt = snapshot.data!.where((c) => c.balance != 0).toList();

          if (customersWithDebt.isEmpty) {
            return const Center(child: Text("لا توجد ديون حالية على العملاء"));
          }

          return Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.red.shade50,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("إجمالي الديون المستحقة:", style: TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                      "${_calculateTotalDebt(customersWithDebt).toStringAsFixed(2)} ${settings.currency}",
                      style: const TextStyle(fontSize: 18, color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: customersWithDebt.length,
                  itemBuilder: (context, index) {
                    final customer = customersWithDebt[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: const CircleAvatar(backgroundColor: Colors.red, child: Icon(Icons.person, color: Colors.white)),
                        title: Text(customer.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("اضغط لعرض وتصدير كشف الحساب"),
                        trailing: Text(
                          "${(customer.balance / 100).toStringAsFixed(2)} ${settings.currency}",
                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                        ),
                        onTap: () => _showStatementDialog(context, customer, db, settings),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _calculateTotalDebt(List<Customer> list) {
    return list.fold(0, (sum, item) => sum + (item.balance / 100));
  }

  // دالة طباعة تقرير الديون الإجمالي
  Future<void> _printGeneralDebtReport(AppDatabase db, SettingsProvider settings) async {
    final customers = await db.select(db.customers).get();
    final debtors = customers.where((c) => c.balance != 0).toList();

    List<List<String>> rows = debtors.map((c) => [
      (c.balance / 100).toStringAsFixed(2),
      c.phone ?? "-",
      c.name,
    ]).toList();

    await PdfService.generateTablePdf(
      title: "تقرير إجمالي ديون العملاء",
      headers: ["الرصيد", "الهاتف", "اسم العميل"],
      rows: rows,
      companyName: settings.companyName,
    );
  }

  void _showStatementDialog(BuildContext context, Customer customer, AppDatabase db, SettingsProvider settings) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("كشف حساب: ${customer.name}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<List<CustomerStatementItem>>(
                future: db.getCustomerStatement(customer.id, _startDate, _endDate),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final items = snapshot.data!;
                  
                  return ListView.builder(
                    controller: scrollController,
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ListTile(
                        title: Text(item.description),
                        subtitle: Text(DateFormat('yyyy/MM/dd').format(item.date)),
                        trailing: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text("الرصيد: ${item.balance.toStringAsFixed(2)}", style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text(item.debit > 0 ? "+${item.debit} (دين)" : "-${item.credit} (سداد)", 
                                 style: TextStyle(fontSize: 11, color: item.debit > 0 ? Colors.red : Colors.green)),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: ElevatedButton.icon(
                onPressed: () => _printCustomerStatement(customer, db, settings),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text("تصدير كشف حساب PDF للعميل"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo, 
                  foregroundColor: Colors.white, 
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  // دالة طباعة كشف حساب عميل واحد
  Future<void> _printCustomerStatement(Customer customer, AppDatabase db, SettingsProvider settings) async {
    final items = await db.getCustomerStatement(customer.id, _startDate, _endDate);
    
    List<List<String>> rows = items.map((item) => [
      item.balance.toStringAsFixed(2),
      item.credit > 0 ? item.credit.toStringAsFixed(2) : "0.00",
      item.debit > 0 ? item.debit.toStringAsFixed(2) : "0.00",
      item.description,
      DateFormat('yyyy/MM/dd').format(item.date),
    ]).toList();

    await PdfService.generateTablePdf(
      title: "كشف حساب: ${customer.name}",
      headers: ["الرصيد", "سداد (-)", "دين (+)", "البيان", "التاريخ"],
      rows: rows,
      companyName: settings.companyName,
    );
  }
}