import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection; 
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class ProfitLossScreen extends StatefulWidget {
  const ProfitLossScreen({super.key});

  @override
  State<ProfitLossScreen> createState() => _ProfitLossScreenState();
}

class _ProfitLossScreenState extends State<ProfitLossScreen> {
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime.now();

  double _sales = 0.0;
  double _cost = 0.0;
  double _expenses = 0.0;
  double _netProfit = 0.0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);

    try {
      final salesData = await db.getSalesSumInRange(_startDate, _endDate);
      final expensesData = await db.getExpensesSumInRange(_startDate, _endDate);
      final costData = await db.getCostSumInRange(_startDate, _endDate);

      setState(() {
        _sales = salesData;
        _expenses = expensesData;
        _cost = costData;
        _netProfit = _sales - (_cost + _expenses);
      });
    } catch (e) {
      debugPrint("Error fetching data: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _printPdf(SettingsProvider settings) async {
    try {
      List<List<String>> dataRows = [
        [_sales.toStringAsFixed(2), "إجمالي المبيعات"],
        [_cost.toStringAsFixed(2), "تكلفة البضاعة"],
        [_expenses.toStringAsFixed(2), "المصروفات"],
        ["---", "---"],
        [_netProfit.toStringAsFixed(2), "صافي الربح"],
      ];

      await PdfService.generateTablePdf(
        title: "تقرير الأرباح والخسائر",
        headers: ["المبلغ", "البيان"],
        rows: dataRows,
        companyName: settings.companyName,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ في الطباعة: $e")));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text("تقرير الأرباح والخسائر"),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            onPressed: () => _printPdf(settings),
          )
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            // فلتر التاريخ بتصميم حديث
            Container(
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
              ),
              child: _buildDateFilter(),
            ),
            
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: [
                          _buildCard("إجمالي المبيعات (+)", _sales, const Color(0xFF4318FF), Icons.point_of_sale, settings.currency),
                          _buildCard("تكلفة البضاعة (-)", _cost, Colors.orange, Icons.inventory_2_outlined, settings.currency),
                          _buildCard("المصروفات (-)", _expenses, Colors.purple, Icons.money_off_outlined, settings.currency),
                          
                          const SizedBox(height: 30),
                          
                          _buildNetProfitCard(_netProfit, settings.currency),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateFilter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(Icons.date_range, color: Color(0xFF4318FF)),
            const SizedBox(width: 10),
            Text(
              "${DateFormat('yyyy/MM/dd').format(_startDate)}  -  ${DateFormat('yyyy/MM/dd').format(_endDate)}",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2B3674)),
            ),
          ],
        ),
        TextButton(
          onPressed: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
              initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
            );
            if (picked != null) {
              setState(() {
                _startDate = picked.start;
                _endDate = picked.end;
              });
              _fetchData();
            }
          },
          child: const Text("تغيير"),
        ),
      ],
    );
  }

  Widget _buildCard(String title, double amount, Color color, IconData icon, String currency) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: Colors.grey[600], fontSize: 14)),
                const SizedBox(height: 5),
                Text(
                  "${amount.toStringAsFixed(2)} $currency",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetProfitCard(double amount, String currency) {
    bool isProfit = amount >= 0;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isProfit 
              ? [const Color(0xFF4318FF), const Color(0xFF6648FF)] 
              : [const Color(0xFFE53935), const Color(0xFFFF5252)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (isProfit ? const Color(0xFF4318FF) : const Color(0xFFE53935)).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "صافي الربح النهائي",
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 8),
              Text(
                "${amount.toStringAsFixed(2)} $currency",
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isProfit ? Icons.trending_up : Icons.trending_down,
              color: Colors.white,
              size: 35,
            ),
          ),
        ],
      ),
    );
  }
}