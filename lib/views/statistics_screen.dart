import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _weeklySales = [];
  List<Map<String, dynamic>> _topProducts = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final db = Provider.of<AppDatabase>(context, listen: false);
    final sales = await db.getSalesForLast7Days();
    final products = await db.getTopSellingProducts();
    
    setState(() {
      _weeklySales = sales;
      _topProducts = products;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text("الإحصائيات والرسوم البيانية", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // --- 1. الرسم البياني للمبيعات (Bar Chart) ---
                  _buildSectionTitle("مبيعات آخر 7 أيام"),
                  _buildBarChartCard(settings.currency),
                  
                  const SizedBox(height: 30),

                  // --- 2. الأصناف الأكثر مبيعاً (Pie Chart) ---
                  _buildSectionTitle("الأصناف الأكثر طلباً"),
                  _buildPieChartCard(),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Align(
        alignment: Alignment.centerRight,
        child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
      ),
    );
  }

  Widget _buildBarChartCard(String currency) {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: _weeklySales.map((e) => e['amount'] as double).reduce((a, b) => a > b ? a : b) + 100,
          barGroups: _weeklySales.asMap().entries.map((e) {
            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: e.value['amount'],
                  color: const Color(0xFF4318FF),
                  width: 20,
                  borderRadius: BorderRadius.circular(4),
                )
              ],
            );
          }).toList(),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (val, meta) => Text(_weeklySales[val.toInt()]['day'], style: const TextStyle(fontSize: 10)),
              ),
            ),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }

  Widget _buildPieChartCard() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sections: _topProducts.asMap().entries.map((e) {
                  final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.red];
                  return PieChartSectionData(
                    value: e.value['quantity'].toDouble(),
                    title: '${e.value['quantity']}',
                    color: colors[e.key % colors.length],
                    radius: 50,
                    titleStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  );
                }).toList(),
              ),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _topProducts.asMap().entries.map((e) {
              final colors = [Colors.blue, Colors.green, Colors.orange, Colors.purple, Colors.red];
              return Row(
                children: [
                  Container(width: 12, height: 12, color: colors[e.key % colors.length]),
                  const SizedBox(width: 8),
                  Text(e.value['name'], style: const TextStyle(fontSize: 12)),
                ],
              );
            }).toList(),
          )
        ],
      ),
    );
  }
}