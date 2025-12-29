import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../services/database.dart';
import '../providers/settings_provider.dart';

class SalesAnalysisScreen extends StatefulWidget {
  const SalesAnalysisScreen({super.key});

  @override
  State<SalesAnalysisScreen> createState() => _SalesAnalysisScreenState();
}

class _SalesAnalysisScreenState extends State<SalesAnalysisScreen> {
  // === الفلاتر ===
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  Customer? _selectedCustomer;
  int _paymentMethod = 0; // 0: الكل، 1: نقدي، 2: آجل

  // === البيانات ===
  List<AdvancedSalesReportItem> _reportData = [];
  bool _isLoading = false;

  // === الإجماليات للشريط السفلي ===
  double _totalSales = 0;
  double _totalCost = 0;
  double _totalProfit = 0;

  @override
  void initState() {
    super.initState();
    // ضبط التاريخ الافتراضي: من بداية الشهر الحالي إلى اليوم
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    
    // جلب البيانات فوراً
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchData());
  }

  @override
  Widget build(BuildContext context) {
    final database = Provider.of<AppDatabase>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final dateFormat = DateFormat('yyyy-MM-dd');

    return Scaffold(
      appBar: AppBar(
        title: const Text("تحليل المبيعات والأرباح", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF2C3E50), // لون داكن احترافي
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: Column(
        children: [
          // ==============================
          // 1. قسم الفلاتر (مثل الفيديو)
          // ==============================
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 5, offset: const Offset(0, 3))],
            ),
            child: Column(
              children: [
                // الصف الأول: التواريخ
                Row(
                  children: [
                    Expanded(child: _buildDateFilter("من تاريخ", _startDate, (d) => setState(() => _startDate = d))),
                    const SizedBox(width: 10),
                    Expanded(child: _buildDateFilter("إلى تاريخ", _endDate, (d) {
                      setState(() => _endDate = DateTime(d.year, d.month, d.day, 23, 59, 59));
                    })),
                  ],
                ),
                const SizedBox(height: 10),
                
                // الصف الثاني: العميل وطريقة الدفع وزر البحث
                Row(
                  children: [
                    // العميل
                    Expanded(
                      flex: 2,
                      child: StreamBuilder<List<Customer>>(
                        stream: database.select(database.customers).watch(),
                        builder: (context, snapshot) {
                          return DropdownButtonFormField<Customer>(
                            decoration: const InputDecoration(
                              labelText: "العميل",
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                              prefixIcon: Icon(Icons.person, size: 20),
                            ),
                            value: _selectedCustomer,
                            items: [
                              const DropdownMenuItem(value: null, child: Text("الجميع")),
                              ...?snapshot.data?.map((c) => DropdownMenuItem(value: c, child: Text(c.name))),
                            ],
                            onChanged: (val) => setState(() => _selectedCustomer = val),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    
                    // طريقة الدفع
                    Expanded(
                      flex: 1,
                      child: DropdownButtonFormField<int>(
                        decoration: const InputDecoration(
                          labelText: "الدفع",
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                        ),
                        value: _paymentMethod,
                        items: const [
                          DropdownMenuItem(value: 0, child: Text("الكل")),
                          DropdownMenuItem(value: 1, child: Text("نقدي")),
                          DropdownMenuItem(value: 2, child: Text("آجل")),
                        ],
                        onChanged: (val) => setState(() => _paymentMethod = val!),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // زر البحث
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2980B9),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                      ),
                      onPressed: _fetchData,
                      child: const Icon(Icons.search),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ==============================
          // 2. جدول البيانات التفصيلي
          // ==============================
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : _reportData.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.bar_chart, size: 80, color: Colors.grey.shade300),
                        const Text("لا توجد بيانات للعرض", style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        headingRowColor: MaterialStateProperty.all(Colors.blueGrey.shade50),
                        columnSpacing: 20,
                        border: TableBorder.all(color: Colors.grey.shade200),
                        columns: const [
                          DataColumn(label: Text("رقم", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("التاريخ", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("العميل", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("الصنف", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("كمية", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("سعر البيع", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("التكلفة", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey))),
                          DataColumn(label: Text("الإجمالي", style: TextStyle(fontWeight: FontWeight.bold))),
                          DataColumn(label: Text("الربح", style: TextStyle(fontWeight: FontWeight.bold))),
                        ],
                        rows: _reportData.map((item) {
                          return DataRow(
                            color: MaterialStateProperty.resolveWith<Color?>((Set<MaterialState> states) {
                              // تلوين خفيف للصفوف لسهولة القراءة
                              if (_reportData.indexOf(item).isEven) return Colors.grey.shade50;
                              return null; 
                            }),
                            cells: [
                              DataCell(Text("#${item.invoiceId}")),
                              DataCell(Text(dateFormat.format(item.date))),
                              DataCell(Text(item.customerName)),
                              DataCell(Text(item.productName, style: const TextStyle(fontWeight: FontWeight.w600))),
                              DataCell(Text(item.quantity.toString())),
                              DataCell(Text(item.price.toStringAsFixed(2))),
                              DataCell(Text(item.cost.toStringAsFixed(2), style: const TextStyle(color: Colors.grey))),
                              DataCell(Text(item.total.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold))),
                              DataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: item.profit >= 0 ? Colors.green.shade100 : Colors.red.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    item.profit.toStringAsFixed(2),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: item.profit >= 0 ? Colors.green.shade800 : Colors.red.shade800,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
          ),

          // ==============================
          // 3. الشريط السفلي (الملخص المالي)
          // ==============================
          Container(
            padding: const EdgeInsets.all(15),
            decoration: const BoxDecoration(
              color: Color(0xFF2C3E50),
              boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildFooterItem("المبيعات", _totalSales, Colors.white, settings.currency),
                _buildFooterItem("التكلفة", _totalCost, Colors.grey.shade400, settings.currency),
                // فاصل عمودي
                Container(width: 1, height: 40, color: Colors.white24),
                _buildFooterItem("صافي الربح", _totalProfit, _totalProfit >= 0 ? const Color(0xFF2ECC71) : Colors.redAccent, settings.currency, isLarge: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- دوال بناء الواجهة ---

  Widget _buildDateFilter(String label, DateTime currentDate, Function(DateTime) onSelect) {
    final dateFormat = DateFormat('yyyy-MM-dd');
    return InkWell(
      onTap: () async {
        final date = await showDatePicker(
          context: context, 
          initialDate: currentDate, 
          firstDate: DateTime(2020), 
          lastDate: DateTime(2030),
          builder: (context, child) {
            return Theme(
              data: ThemeData.light().copyWith(
                primaryColor: const Color(0xFF2980B9),
                colorScheme: const ColorScheme.light(primary: Color(0xFF2980B9)),
              ),
              child: child!,
            );
          },
        );
        if (date != null) onSelect(date);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          suffixIcon: const Icon(Icons.calendar_today, size: 18, color: Colors.blueGrey),
        ),
        child: Text(dateFormat.format(currentDate), style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildFooterItem(String label, double value, Color color, String currency, {bool isLarge = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label, style: TextStyle(color: Colors.white70, fontSize: isLarge ? 14 : 12)),
        const SizedBox(height: 2),
        Text(
          "${value.toStringAsFixed(2)} $currency",
          style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: isLarge ? 20 : 16),
        ),
      ],
    );
  }

  // --- المنطق البرمجي ---

  Future<void> _fetchData() async {
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    
    // تحويل طريقة الدفع لـ bool (null للكل)
    bool? isCash;
    if (_paymentMethod == 1) isCash = true;
    if (_paymentMethod == 2) isCash = false;

    // استدعاء الدالة المتقدمة من قاعدة البيانات
    final data = await db.getAdvancedSalesReport(
      start: _startDate,
      end: _endDate,
      customerId: _selectedCustomer?.id,
      isCash: isCash,
    );

    // حساب الإجماليات
    double sales = 0;
    double cost = 0;
    double profit = 0;

    for (var item in data) {
      sales += item.total;
      cost += (item.cost * item.quantity);
      profit += item.profit;
    }

    setState(() {
      _reportData = data;
      _totalSales = sales;
      _totalCost = cost;
      _totalProfit = profit;
      _isLoading = false;
    });
  }
}