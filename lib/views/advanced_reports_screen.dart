import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class AdvancedReportsScreen extends StatefulWidget {
  const AdvancedReportsScreen({super.key});

  @override
  State<AdvancedReportsScreen> createState() => _AdvancedReportsScreenState();
}

class _AdvancedReportsScreenState extends State<AdvancedReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  // الفلاتر
  DateTime _startDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _endDate = DateTime.now();
  Customer? _selectedCustomer;
  
  // حالة التحميل
  bool _isLoading = false;

  // البيانات
  List<AdvancedSalesReportItem> _salesData = [];
  List<CustomerStatementItem> _ledgerData = [];
  List<StockReportItem> _stockData = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); 
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        _refreshCurrentTab();
      }
    });
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshCurrentTab();
    });
  }

  void _refreshCurrentTab() {
    switch (_tabController.index) {
      case 0: _loadSalesAnalysis(); break;
      case 1: _loadCustomerLedger(); break;
      case 2: _loadStockReport(); break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final db = Provider.of<AppDatabase>(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text("التقارير والإحصائيات", style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2B3674),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF4318FF),
          unselectedLabelColor: Colors.grey[600],
          indicatorColor: const Color(0xFF4318FF),
          indicatorWeight: 3,
          tabs: const [
            Tab(text: "تحليل المبيعات", icon: Icon(Icons.analytics_outlined)),
            Tab(text: "كشف الحساب", icon: Icon(Icons.account_balance_wallet_outlined)),
            Tab(text: "حالة المخزن", icon: Icon(Icons.inventory_2_outlined)),
          ],
        ),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            _buildFilterHeader(db),
            Expanded(
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildSalesAnalysisTable(settings),
                      _buildLedgerTable(settings),
                      _buildStockTable(settings),
                    ],
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterHeader(AppDatabase db) {
    return Container(
      padding: const EdgeInsets.all(16),
      color: Colors.white,
      child: Column(
        children: [
          if (_tabController.index <= 1)
            Row(
              children: [
                Expanded(child: _buildDateButton("من تاريخ:", _startDate, (date) => setState(() => _startDate = date))),
                const SizedBox(width: 12),
                Expanded(child: _buildDateButton("إلى تاريخ:", _endDate, (date) => setState(() => _endDate = date))),
              ],
            ),
          
          if (_tabController.index == 1) ...[
            const SizedBox(height: 12),
            StreamBuilder<List<Customer>>(
              stream: db.select(db.customers).watch(),
              builder: (context, snapshot) {
                return DropdownButtonFormField<Customer>(
                  decoration: InputDecoration(
                    labelText: "اختر العميل",
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: const Color(0xFFF4F7FE),
                  ),
                  value: _selectedCustomer,
                  items: snapshot.data?.map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
                  onChanged: (val) => setState(() => _selectedCustomer = val),
                );
              },
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4318FF),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _refreshCurrentTab,
                  icon: const Icon(Icons.search),
                  label: const Text("توليد التقرير", style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 1,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => _printCurrentReport(Provider.of<SettingsProvider>(context, listen: false)),
                  icon: const Icon(Icons.print),
                  label: const Text("طباعة"),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDateButton(String label, DateTime currentDate, Function(DateTime) onSelect) {
    return InkWell(
      onTap: () async {
        final date = await showDatePicker(
          context: context, initialDate: currentDate, 
          firstDate: DateTime(2022), lastDate: DateTime(2030)
        );
        if (date != null) onSelect(date);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
          color: const Color(0xFFF4F7FE),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            Text(DateFormat('yyyy/MM/dd').format(currentDate), style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  // --- جدول المبيعات ---
  Widget _buildSalesAnalysisTable(SettingsProvider settings) {
    if (_salesData.isEmpty) return _buildEmptyState("لا توجد بيانات مبيعات");
    // تنبيه: هنا إجمالي المبالغ يأتي من الداتا بيز مقسماً على 100 أصلاً في بعض الدوال، 
    // لكننا سنعتمد العرض المباشر (Direct Value) لضمان عدم القسمة مرتين.
    double totalValue = _salesData.fold(0, (sum, item) => sum + item.total);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryCard("إجمالي مبيعات الفترة", totalValue, settings.currency, Colors.blue),
        const SizedBox(height: 16),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: DataTable(
            columns: const [
              DataColumn(label: Text("الصنف")),
              DataColumn(label: Text("الكمية")),
              DataColumn(label: Text("الإجمالي")),
            ],
            rows: _salesData.map((e) => DataRow(cells: [
              DataCell(Text(e.productName)),
              DataCell(Text(e.quantity.toString())),
              // تم إزالة القسمة على 100 لأن الدالة في database.dart تقوم بالقسمة فعلياً
              DataCell(Text("${e.total.toStringAsFixed(2)} ${settings.currency}")),
            ])).toList(),
          ),
        ),
      ],
    );
  }

  // --- جدول كشف الحساب ---
  Widget _buildLedgerTable(SettingsProvider settings) {
    if (_selectedCustomer == null) return _buildEmptyState("الرجاء اختيار عميل");
    if (_ledgerData.isEmpty) return _buildEmptyState("لا توجد حركات مسجلة");

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryCard("رصيد العميل الحالي", _ledgerData.last.balance, settings.currency, Colors.orange),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Card(
            child: DataTable(
              columns: const [
                DataColumn(label: Text("التاريخ")),
                DataColumn(label: Text("البيان")),
                DataColumn(label: Text("مدين")),
                DataColumn(label: Text("دائن")),
              ],
              rows: _ledgerData.map((e) => DataRow(cells: [
                DataCell(Text(DateFormat('MM/dd').format(e.date))),
                DataCell(Text(e.description)),
                DataCell(Text(e.debit > 0 ? e.debit.toStringAsFixed(2) : "-", style: const TextStyle(color: Colors.red))),
                DataCell(Text(e.credit > 0 ? e.credit.toStringAsFixed(2) : "-", style: const TextStyle(color: Colors.green))),
              ])).toList(),
            ),
          ),
        ),
      ],
    );
  }

  // --- جدول المخزن ---
  Widget _buildStockTable(SettingsProvider settings) {
    if (_stockData.isEmpty) return _buildEmptyState("المخزن فارغ");
    double totalStockValue = _stockData.fold(0, (sum, item) => sum + item.totalValue);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildSummaryCard("القيمة التقديرية للمخزن", totalStockValue, settings.currency, Colors.purple),
        const SizedBox(height: 16),
        Card(
          child: DataTable(
            columns: const [
              DataColumn(label: Text("الصنف")),
              DataColumn(label: Text("الكمية")),
              DataColumn(label: Text("التكلفة")),
            ],
            rows: _stockData.map((e) => DataRow(cells: [
              DataCell(Text(e.name)),
              DataCell(Text(e.quantity.toString(), style: TextStyle(color: e.quantity < 5 ? Colors.red : Colors.black, fontWeight: FontWeight.bold))),
              DataCell(Text(e.costPrice.toStringAsFixed(2))),
            ])).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(String msg) {
    return Center(child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.folder_open_outlined, size: 60, color: Colors.grey[300]),
        const SizedBox(height: 10),
        Text(msg, style: TextStyle(color: Colors.grey[400])),
      ],
    ));
  }

  Widget _buildSummaryCard(String title, double val, String curr, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border(right: BorderSide(color: color, width: 6)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
          Text("${val.toStringAsFixed(2)} $curr", style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
        ],
      ),
    );
  }

  // === دوال جلب البيانات ===
  Future<void> _loadSalesAnalysis() async {
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    _salesData = await db.getAdvancedSalesReport(start: _startDate, end: _endDate);
    setState(() => _isLoading = false);
  }

  Future<void> _loadCustomerLedger() async {
    if (_selectedCustomer == null) return;
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    _ledgerData = await db.getCustomerStatement(_selectedCustomer!.id, _startDate, _endDate);
    setState(() => _isLoading = false);
  }

  Future<void> _loadStockReport() async {
    setState(() => _isLoading = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    _stockData = await db.getStockReport();
    setState(() => _isLoading = false);
  }

  // === منطق الطباعة (محدث لمنع أخطاء Casting) ===
  Future<void> _printCurrentReport(SettingsProvider settings) async {
    if (_tabController.index == 0) {
      List<List<String>> rows = _salesData.map<List<String>>((d) => [
        d.total.toStringAsFixed(2), 
        d.quantity.toString(), 
        d.productName
      ]).toList();
      await PdfService.generateTablePdf(title: "تقرير مبيعات الفترة", headers: ["الإجمالي", "الكمية", "الصنف"], rows: rows, companyName: settings.companyName);
    } else if (_tabController.index == 1 && _selectedCustomer != null) {
      List<List<String>> rows = _ledgerData.map<List<String>>((d) => [
        d.balance.toStringAsFixed(2), 
        d.credit.toStringAsFixed(2), 
        d.debit.toStringAsFixed(2), 
        d.description
      ]).toList();
      await PdfService.generateTablePdf(title: "كشف حساب: ${_selectedCustomer!.name}", headers: ["الرصيد", "دائن", "مدين", "البيان"], rows: rows, companyName: settings.companyName);
    } else if (_tabController.index == 2) {
      List<List<String>> rows = _stockData.map<List<String>>((d) => [
        d.totalValue.toStringAsFixed(2), 
        d.quantity.toString(), 
        d.costPrice.toStringAsFixed(2), 
        d.name
      ]).toList();
      await PdfService.generateTablePdf(title: "تقرير جرد المخزون", headers: ["القيمة", "الكمية", "التكلفة", "الصنف"], rows: rows, companyName: settings.companyName);
    }
  }
}