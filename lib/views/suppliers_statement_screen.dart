import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class SuppliersStatementScreen extends StatefulWidget {
  const SuppliersStatementScreen({super.key});

  @override
  State<SuppliersStatementScreen> createState() => _SuppliersStatementScreenState();
}

class _SuppliersStatementScreenState extends State<SuppliersStatementScreen> {
  Supplier? _selectedSupplier;
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("كشف حساب مورد", style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.blueGrey.shade800,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // زر الطباعة يظهر هنا عند اختيار مورد
          if (_selectedSupplier != null)
            IconButton(
              icon: const Icon(Icons.print),
              tooltip: 'طباعة الكشف',
              onPressed: () => _printStatement(db, settings),
            ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterSection(db),
          const Divider(),
          Expanded(child: _buildStatementTable(db, settings)),
        ],
      ),
      // إضافة زر عائم كخيار إضافي للطباعة لسهولة الوصول
      floatingActionButton: _selectedSupplier == null 
          ? null 
          : FloatingActionButton(
              onPressed: () => _printStatement(db, settings),
              backgroundColor: Colors.blueGrey.shade800,
              child: const Icon(Icons.print, color: Colors.white),
            ),
    );
  }

  Widget _buildFilterSection(AppDatabase db) {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: Column(
        children: [
          StreamBuilder<List<Supplier>>(
            stream: db.select(db.suppliers).watch(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const LinearProgressIndicator();
              
              final List<Supplier> suppliers = snapshot.data!;

              return DropdownButtonFormField<Supplier>(
                decoration: const InputDecoration(
                  labelText: "اختر المورد",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.business),
                ),
                value: _selectedSupplier,
                items: suppliers.map((s) => DropdownMenuItem(
                  value: s, 
                  child: Text(s.name)
                )).toList(),
                onChanged: (val) {
                  setState(() {
                    _selectedSupplier = val;
                  });
                },
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text("من: ${DateFormat('yyyy/MM/dd').format(_startDate)}"),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) setState(() => _startDate = date);
                },
              ),
              const Icon(Icons.arrow_forward, color: Colors.grey),
              TextButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text("إلى: ${DateFormat('yyyy/MM/dd').format(_endDate)}"),
                onPressed: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _endDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2030),
                  );
                  if (date != null) setState(() => _endDate = date);
                },
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildStatementTable(AppDatabase db, SettingsProvider settings) {
    if (_selectedSupplier == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.person_search, size: 80, color: Colors.grey.shade300),
            const Text("يرجى اختيار مورد لعرض كشف الحساب", 
                style: TextStyle(color: Colors.grey, fontSize: 16)),
          ],
        ),
      );
    }

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: db.getSupplierStatement(_selectedSupplier!.id, _startDate, _endDate),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        
        final data = snapshot.data ?? [];

        if (data.isEmpty) {
          return const Center(child: Text("لا توجد حركات مسجلة لهذا المورد في هذه الفترة"));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: data.length,
          itemBuilder: (context, index) {
            final item = data[index];
            final double debit = (item['debit'] ?? 0.0) as double;
            final double credit = (item['credit'] ?? 0.0) as double;
            final double balance = (item['balance'] ?? 0.0) as double;
            final bool isPayment = debit > 0;

            return Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: ListTile(
                title: Text(item['description'].toString(), 
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text(DateFormat('yyyy/MM/dd - hh:mm a').format(item['date'] as DateTime)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "${balance.toStringAsFixed(2)} ${settings.currency}",
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                    ),
                    Text(
                      isPayment ? "سداد (-${debit.toStringAsFixed(2)})" : "فاتورة (+${credit.toStringAsFixed(2)})",
                      style: TextStyle(
                        color: isPayment ? Colors.green : Colors.red,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _printStatement(AppDatabase db, SettingsProvider settings) async {
    // إظهار رسالة انتظار للمستخدم
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("جاري تحضير ملف الطباعة..."), duration: Duration(seconds: 1)),
    );

    final data = await db.getSupplierStatement(_selectedSupplier!.id, _startDate, _endDate);
    
    // الحل النهائي لمشكلة التحويل: نؤكد للمترجم أننا ننشئ قائمة من النصوص
    List<List<String>> rows = data.map((item) {
      final double bal = (item['balance'] ?? 0.0) as double;
      final double cre = (item['credit'] ?? 0.0) as double;
      final double deb = (item['debit'] ?? 0.0) as double;
      
      return <String>[
        bal.toStringAsFixed(2),
        cre.toStringAsFixed(2),
        deb.toStringAsFixed(2),
        item['description'].toString(),
        DateFormat('yyyy/MM/dd').format(item['date'] as DateTime),
      ];
    }).toList();

    await PdfService.generateTablePdf(
      title: "كشف حساب المورد: ${_selectedSupplier!.name}",
      headers: ["الرصيد", "دائن (+)", "مدين (-)", "البيان", "التاريخ"],
      rows: rows,
      companyName: settings.companyName,
    );
  }
}