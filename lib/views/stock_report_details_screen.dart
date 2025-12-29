import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class StockReportDetailsScreen extends StatefulWidget {
  const StockReportDetailsScreen({super.key});

  @override
  State<StockReportDetailsScreen> createState() => _StockReportDetailsScreenState();
}

class _StockReportDetailsScreenState extends State<StockReportDetailsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _detailedStockData = [];

  @override
  void initState() {
    super.initState();
    _loadDetailedStockData();
  }

  // دالة جلب ومعالجة البيانات التفصيلية للمخزن
  Future<void> _loadDetailedStockData() async {
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    
    // جلب المنتجات
    final products = await db.select(db.products).get();
    
    List<Map<String, dynamic>> tempList = [];

    for (var p in products) {
      // حساب الكمية المباعة لهذا المنتج من جدول saleItems
      final sales = await (db.select(db.saleItems)..where((t) => t.productId.equals(p.id))).get();
      int soldQty = 0;
      for (var s in sales) {
        soldQty += s.quantity;
      }

      // تصحيح: القسمة على 100.0 لضمان تحويل القروش/السنتات إلى دنانير بشكل صحيح
      double cost = p.cost / 100.0;
      double price = p.price / 100.0;
      double profitPerUnit = price - cost;
      int initialQty = p.stock + soldQty; // الكمية الابتدائية = الحالية + المباعة

      tempList.add({
        'name': p.name,
        'cost': cost,
        'price': price,
        'initialQty': initialQty,
        'soldQty': soldQty,
        'currentStock': p.stock,
        'totalValue': p.stock * cost, // إجمالي قيمة الموجود حالياً بسعر التكلفة
        'profitPerUnit': profitPerUnit,
        'expectedTotalProfit': p.stock * profitPerUnit,
      });
    }

    setState(() {
      _detailedStockData = tempList;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text("تقرير المخزن التفصيلي", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.print),
            onPressed: () => _printStockReport(settings),
          )
        ],
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildSummaryHeader(settings),
                Expanded(child: _buildDetailedTable(settings)),
              ],
            ),
      ),
    );
  }

  // ترويسة الملخص
  Widget _buildSummaryHeader(SettingsProvider settings) {
    double totalStockValue = _detailedStockData.fold(0.0, (sum, item) => sum + item['totalValue']);
    double totalExpectedProfit = _detailedStockData.fold(0.0, (sum, item) => sum + item['expectedTotalProfit']);

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          _buildStatBox("إجمالي قيمة المخزن", totalStockValue, settings.currency, Colors.blue),
          const SizedBox(width: 15),
          _buildStatBox("الأرباح المتوقعة", totalExpectedProfit, settings.currency, Colors.green),
        ],
      ),
    );
  }

  Widget _buildStatBox(String title, double value, String curr, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border(right: BorderSide(color: color, width: 5)),
          boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 14, color: Colors.grey)),
            const SizedBox(height: 5),
            Text("${value.toStringAsFixed(2)} $curr", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  // الجدول التفصيلي
  Widget _buildDetailedTable(SettingsProvider settings) {
    return Card(
      margin: const EdgeInsets.all(16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F4F9)),
          columns: const [
            DataColumn(label: Text("الصنف")),
            DataColumn(label: Text("سعر الشراء")),
            DataColumn(label: Text("سعر البيع")),
            DataColumn(label: Text("الكمية البداية")),
            DataColumn(label: Text("المباعة")),
            DataColumn(label: Text("الحالية")),
            DataColumn(label: Text("إجمالي القيمة")),
            DataColumn(label: Text("ربح القطعة")),
          ],
          rows: _detailedStockData.map((item) {
            return DataRow(cells: [
              DataCell(Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(Text(item['cost'].toStringAsFixed(2))),
              DataCell(Text(item['price'].toStringAsFixed(2))),
              DataCell(Text(item['initialQty'].toString())),
              DataCell(Text(item['soldQty'].toString(), style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))),
              DataCell(Text(item['currentStock'].toString(), style: TextStyle(color: item['currentStock'] <= 5 ? Colors.red : Colors.green, fontWeight: FontWeight.bold))),
              DataCell(Text(item['totalValue'].toStringAsFixed(2))),
              DataCell(Text(item['profitPerUnit'].toStringAsFixed(2), style: const TextStyle(color: Colors.teal))),
            ]);
          }).toList(),
        ),
      ),
    );
  }

  // منطق الطباعة للتقرير التفصيلي
  Future<void> _printStockReport(SettingsProvider settings) async {
    List<String> headers = ["الصنف", "شراء", "بيع", "بداية", "مباع", "حالي", "إجمالي", "الربح/ق"];
    
    List<List<String>> rows = _detailedStockData.map<List<String>>((item) => [
      item['name'].toString(),
      item['cost'].toStringAsFixed(2),
      item['price'].toStringAsFixed(2),
      item['initialQty'].toString(),
      item['soldQty'].toString(),
      item['currentStock'].toString(),
      item['totalValue'].toStringAsFixed(2),
      item['profitPerUnit'].toStringAsFixed(2),
    ]).toList();

    await PdfService.generateTablePdf(
      title: "تقرير جرد المخزن التفصيلي",
      headers: headers,
      rows: rows,
      companyName: settings.companyName
    );
  }
}