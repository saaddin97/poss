import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift; // إضافة اسم مستعار للمكتبة
import 'package:intl/intl.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';

class MovementItem {
  final String title;
  final String subtitle;
  final double amount;
  final DateTime date;
  final IconData icon;
  final Color color;
  final String type;

  MovementItem({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.date,
    required this.icon,
    required this.color,
    required this.type,
  });
}

class DailyMovementScreen extends StatefulWidget {
  const DailyMovementScreen({super.key});

  @override
  State<DailyMovementScreen> createState() => _DailyMovementScreenState();
}

class _DailyMovementScreenState extends State<DailyMovementScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final timeFormat = DateFormat('hh:mm a');

    // تحديد نطاق اليوم المختار
    final startOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 0, 0, 0);
    final endOfDay = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, 23, 59, 59);

    return Scaffold(
      appBar: AppBar(
        title: const Text("سجل الحركة اليومية الشامل", style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF2C3E50),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              );
              if (picked != null) setState(() => _selectedDate = picked);
            },
          )
        ],
      ),
      body: Column(
        children: [
          // 1. شريط التاريخ والملخص السريع
          _buildTopSummary(database, startOfDay, endOfDay, settings.currency),

          // 2. قائمة الحركات التفصيلية
          Expanded(
            child: FutureBuilder(
              future: Future.wait([
                // تصحيح الاستعلام باستخدام isBetween و drift.Constant
                (database.select(database.sales)..where((t) => t.date.isBetween(drift.Constant(startOfDay), drift.Constant(endOfDay)))).get(),
                (database.select(database.purchases)..where((t) => t.date.isBetween(drift.Constant(startOfDay), drift.Constant(endOfDay)))).get(),
                (database.select(database.transactions)..where((t) => t.date.isBetween(drift.Constant(startOfDay), drift.Constant(endOfDay)))).get(),
              ]),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData) return const Center(child: Text("حدث خطأ في جلب البيانات"));

                final sales = snapshot.data![0] as List<Sale>;
                final purchases = snapshot.data![1] as List<Purchase>;
                final transactions = snapshot.data![2] as List<Transaction>;

                List<MovementItem> allMovements = [];

                for (var s in sales) {
                  allMovements.add(MovementItem(
                    title: "فاتورة مبيعات #${s.id}",
                    subtitle: s.isCash ? "دفع نقدي" : "دفع آجل (دين)",
                    amount: s.totalAmount / 100,
                    date: s.date,
                    icon: Icons.point_of_sale,
                    color: Colors.green,
                    type: 'sale',
                  ));
                }

                for (var p in purchases) {
                  allMovements.add(MovementItem(
                    title: "فاتورة شراء #${p.id}",
                    subtitle: p.isCash ? "شراء نقدي" : "شراء آجل",
                    amount: p.totalAmount / 100,
                    date: p.date,
                    icon: Icons.shopping_cart,
                    color: Colors.orange,
                    type: 'purchase',
                  ));
                }

                for (var t in transactions) {
                  if (!t.description.contains('فاتورة')) {
                    allMovements.add(MovementItem(
                      title: t.description,
                      subtitle: t.type == 'expense' ? "مصروفات" : "إيرادات",
                      amount: t.amount / 100,
                      date: t.date,
                      icon: t.type == 'expense' ? Icons.remove_circle : Icons.add_circle,
                      color: t.type == 'expense' ? Colors.red : Colors.blue,
                      type: t.type,
                    ));
                  }
                }

                allMovements.sort((a, b) => b.date.compareTo(a.date));

                if (allMovements.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.event_busy, size: 80, color: Colors.grey.shade300),
                        const SizedBox(height: 10),
                        Text("لا توجد حركات بتاريخ ${DateFormat('yyyy/MM/dd').format(_selectedDate)}", 
                             style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: allMovements.length,
                  separatorBuilder: (c, i) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = allMovements[index];
                    final isPositive = item.type == 'sale' || item.type == 'income';

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade200),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: item.color.withOpacity(0.1),
                          child: Icon(item.icon, color: item.color, size: 20),
                        ),
                        title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        subtitle: Text("${item.subtitle} \n${timeFormat.format(item.date)}", 
                             style: const TextStyle(fontSize: 12)),
                        isThreeLine: true,
                        trailing: Text(
                          "${isPositive ? '+' : '-'} ${item.amount.toStringAsFixed(2)} ${settings.currency}",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isPositive ? Colors.green.shade700 : Colors.red.shade700,
                          ),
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
    );
  }

  Widget _buildTopSummary(AppDatabase db, DateTime start, DateTime end, String currency) {
    return FutureBuilder<Map<String, double>>(
      future: _calculateDaySummary(db, start, end),
      builder: (context, snapshot) {
        final data = snapshot.data ?? {'sales': 0, 'income': 0, 'expense': 0};
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
          decoration: const BoxDecoration(
            color: Color(0xFFF8F9FA),
            border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSummaryItem("إجمالي المبيعات", data['sales']!, Colors.green),
              _buildSummaryItem("المقبوضات", data['income']!, Colors.blue),
              _buildSummaryItem("المصروفات", data['expense']!, Colors.red),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryItem(String label, double value, Color color) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(value.toStringAsFixed(2), 
             style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
      ],
    );
  }

  Future<Map<String, double>> _calculateDaySummary(AppDatabase db, DateTime start, DateTime end) async {
    // تصحيح الاستعلامات هنا أيضاً
    final sales = await (db.select(db.sales)..where((t) => t.date.isBetween(drift.Constant(start), drift.Constant(end)))).get();
    final trans = await (db.select(db.transactions)..where((t) => t.date.isBetween(drift.Constant(start), drift.Constant(end)))).get();
    
    double totalSales = sales.fold(0, (sum, item) => sum + (item.totalAmount / 100));
    double totalIncome = 0;
    double totalExpense = 0;

    for (var t in trans) {
      if (t.type == 'income') totalIncome += t.amount / 100;
      if (t.type == 'expense') totalExpense += t.amount / 100;
    }

    return {'sales': totalSales, 'income': totalIncome, 'expense': totalExpense};
  }
}