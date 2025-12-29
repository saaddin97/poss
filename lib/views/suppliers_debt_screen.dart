import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';
import 'suppliers_statement_screen.dart';

class SuppliersDebtScreen extends StatelessWidget {
  const SuppliersDebtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("إجمالي ديون الموردين", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF2C3E50),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<List<Supplier>>(
        stream: db.select(db.suppliers).watch(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          // تصفية الموردين الذين لديهم رصيد دائن (لنا أو علينا)
          final suppliersWithBalance = snapshot.data!.where((s) => s.balance != 0).toList();

          if (suppliersWithBalance.isEmpty) {
            return const Center(child: Text("لا توجد ديون مستحقة للموردين حالياً"));
          }

          double totalDebt = suppliersWithBalance.fold(0, (sum, item) => sum + (item.balance / 100));

          return Column(
            children: [
              // ملخص علوي
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                color: Colors.orange.shade100,
                child: Column(
                  children: [
                    const Text("إجمالي المبالغ المطلوبة للموردين", style: TextStyle(fontSize: 14)),
                    const SizedBox(height: 5),
                    Text(
                      "${totalDebt.toStringAsFixed(2)} ${settings.currency}",
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.red),
                    ),
                  ],
                ),
              ),
              
              Expanded(
                child: ListView.builder(
                  itemCount: suppliersWithBalance.length,
                  itemBuilder: (context, index) {
                    final supplier = suppliersWithBalance[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blueGrey.shade100,
                          child: const Icon(Icons.local_shipping, color: Colors.blueGrey),
                        ),
                        title: Text(supplier.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text("الهاتف: ${supplier.phone ?? 'غير مسجل'}"),
                        trailing: Text(
                          "${(supplier.balance / 100).toStringAsFixed(2)} ${settings.currency}",
                          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        onTap: () {
                          // الانتقال المباشر لكشف حساب هذا المورد
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => const SuppliersStatementScreen()),
                          );
                        },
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
}