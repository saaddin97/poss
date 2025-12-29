import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection; // <--- تم الإصلاح هنا
import '../services/database.dart';
import '../providers/settings_provider.dart';
import '../services/pdf_service.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // === متغيرات التحكم بالفترة والفلاتر ===
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();
  List<int> _selectedProductIds = [];

  // === متغيرات التقرير المالي العام ===
  double _totalSales = 0;
  double _totalCostOfGoodsSold = 0; 
  double _totalExpenses = 0;
  double _netProfit = 0;
  List<ProductReportItem> _productsSummary = [];
  bool _isLoadingGeneral = true;

  // === متغيرات كشف حساب العميل ===
  Customer? _selectedCustomer;
  List<CustomerStatementItem> _customerStatement = [];
  bool _isLoadingCustomer = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);

    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    
    _generateGeneralReport();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final db = Provider.of<AppDatabase>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("مركز التقارير"),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFF4318FF),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF4318FF),
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: "التحليل المالي"),
            Tab(text: "كشف العميل"),
            Tab(text: "حركة الأصناف"),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: "طباعة التقرير الحالي",
            onPressed: () => _handleMainPrint(settings, db),
          ),
          IconButton(
            icon: const Icon(Icons.date_range_outlined),
            tooltip: "تغيير الفترة",
            onPressed: _selectDateRange,
          ),
        ],
      ),
      
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildGeneralReportTab(settings),
            _buildCustomerStatementTab(settings),
            _buildMultiProductAnalysisTab(settings),
          ],
        ),
      ),
    );
  }

  // === التبويب الأول: التحليل المالي ===
  Widget _buildGeneralReportTab(SettingsProvider settings) {
    if (_isLoadingGeneral) return const Center(child: CircularProgressIndicator());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDateHeader(),
          const SizedBox(height: 20),
          
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.4,
            mainAxisSpacing: 15,
            crossAxisSpacing: 15,
            children: [
              _buildStatCard("إجمالي المبيعات", _totalSales, Colors.blue, settings.currency, Icons.point_of_sale),
              _buildStatCard("المصروفات", _totalExpenses, Colors.orange, settings.currency, Icons.money_off),
              _buildStatCard("تكلفة المبيعات", _totalCostOfGoodsSold, Colors.purple, settings.currency, Icons.shopping_bag),
              _buildStatCard("هامش الربح", (_totalSales - _totalCostOfGoodsSold), Colors.teal, settings.currency, Icons.trending_up),
            ],
          ),
          
          const SizedBox(height: 30),
          
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _netProfit >= 0 
                    ? [const Color(0xFF4318FF), const Color(0xFF6648FF)] 
                    : [const Color(0xFFE53935), const Color(0xFFFF5252)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: (_netProfit >= 0 ? const Color(0xFF4318FF) : Colors.red).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8)),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("صافي الربح النهائي", style: TextStyle(color: Colors.white70, fontSize: 16)),
                    const SizedBox(height: 8),
                    Text(
                      "${_netProfit.toStringAsFixed(2)} ${settings.currency}",
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(15)),
                  child: const Icon(Icons.account_balance_wallet, color: Colors.white, size: 30),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // === التبويب الثاني: كشف حساب العميل ===
  Widget _buildCustomerStatementTab(SettingsProvider settings) {
    final db = Provider.of<AppDatabase>(context);
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
            ),
            child: StreamBuilder<List<Customer>>(
              stream: db.select(db.customers).watch(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const LinearProgressIndicator();
                return DropdownButtonFormField<Customer>(
                  decoration: const InputDecoration(
                    labelText: "اختر العميل لعرض الكشف",
                    border: InputBorder.none,
                    icon: Icon(Icons.person_search, color: Color(0xFF4318FF)),
                  ),
                  value: _selectedCustomer,
                  isExpanded: true,
                  items: snapshot.data!.map((c) => DropdownMenuItem(value: c, child: Text(c.name))).toList(),
                  onChanged: (val) {
                    setState(() => _selectedCustomer = val);
                    _fetchCustomerStatement();
                  },
                );
              },
            ),
          ),
          
          const SizedBox(height: 20),
          
          Expanded(
            child: _isLoadingCustomer 
                ? const Center(child: CircularProgressIndicator())
                : _selectedCustomer == null 
                  ? Center(child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.folder_open, size: 60, color: Colors.grey.shade300),
                        const SizedBox(height: 10),
                        Text("يرجى اختيار عميل", style: TextStyle(color: Colors.grey.shade500)),
                      ],
                    ))
                  : ListView.builder(
                        itemCount: _customerStatement.length,
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (context, index) {
                          final item = _customerStatement[index];
                          final isCredit = item.credit > 0;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 5)],
                              border: Border(right: BorderSide(color: isCredit ? Colors.green : Colors.red, width: 4)),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              title: Text(item.description, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              subtitle: Text(DateFormat('yyyy/MM/dd - HH:mm').format(item.date), style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    isCredit ? "+${item.credit}" : "-${item.debit}",
                                    style: TextStyle(color: isCredit ? Colors.green : Colors.red, fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                  Text("رصيد: ${item.balance.toStringAsFixed(2)}", style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  // === التبويب الثالث: تحليل الأصناف ===
  Widget _buildMultiProductAnalysisTab(SettingsProvider settings) {
    final db = Provider.of<AppDatabase>(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.filter_alt, color: Colors.white),
              label: Text(_selectedProductIds.isEmpty ? "تصفية حسب أصناف معينة" : "تم اختيار ${_selectedProductIds.length} صنف"),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2B3674),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => _showMultiProductSelectDialog(db),
            ),
          ),
        ),
        
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _productsSummary.length,
            separatorBuilder: (c, i) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = _productsSummary[index];
              final profit = (item.avgSellPrice - item.costPrice) * item.soldQty;
              
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 5)],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: const Color(0xFFF4F7FE), borderRadius: BorderRadius.circular(10)),
                      child: const Icon(Icons.inventory_2, color: Color(0xFF4318FF)),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF2B3674))),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              _buildMiniTag("بيع: ${item.soldQty}", Colors.blue),
                              const SizedBox(width: 8),
                              _buildMiniTag("ربح: ${profit.toStringAsFixed(1)}", profit >= 0 ? Colors.green : Colors.red),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Text(
                      "${item.totalRevenue.toStringAsFixed(2)} ${settings.currency}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- دوال التصميم المساعدة ---

  Widget _buildDateHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.date_range, color: Color(0xFF4318FF)),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("تقرير الفترة", style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                  Text(
                    "${DateFormat('yyyy/MM/dd').format(_startDate)} - ${DateFormat('yyyy/MM/dd').format(_endDate)}",
                    style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2B3674)),
                  ),
                ],
              ),
            ],
          ),
          TextButton(
            onPressed: _selectDateRange,
            child: const Text("تغيير"),
          )
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, double amount, Color color, String currency, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Flexible(child: Text(title, style: TextStyle(color: Colors.grey.shade600, fontSize: 12))),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            "${amount.toStringAsFixed(2)} $currency",
            style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
    );
  }

  // --- المنطق البرمجي (Logic) ---

  Future<void> _selectDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(primary: Color(0xFF4318FF), onPrimary: Colors.white),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = DateTime(picked.end.year, picked.end.month, picked.end.day, 23, 59, 59);
      });
      _generateGeneralReport();
      _fetchCustomerStatement(); 
    }
  }

  void _handleMainPrint(SettingsProvider settings, AppDatabase db) {
    if (_tabController.index == 0) {
      _printProfitLossReport(settings);
    } else if (_tabController.index == 1) {
      if (_selectedCustomer != null) {
        _printCustomerStatement(settings);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("يرجى اختيار عميل أولاً")));
      }
    } else {
      _printProductsReport(settings);
    }
  }

  Future<void> _printProfitLossReport(SettingsProvider settings) async {
    List<List<String>> rows = [
      [_totalSales.toStringAsFixed(2), "إجمالي المبيعات"],
      [_totalCostOfGoodsSold.toStringAsFixed(2), "تكلفة البضاعة المباعة"],
      [_totalExpenses.toStringAsFixed(2), "إجمالي المصروفات"],
      [_netProfit.toStringAsFixed(2), "صافي الربح النهائي"],
    ];
    await PdfService.generateTablePdf(
      title: "تقرير الأرباح والخسائر للفترة",
      headers: ["المبلغ", "البند المالي"],
      rows: rows,
      companyName: settings.companyName,
    );
  }

  Future<void> _printCustomerStatement(SettingsProvider settings) async {
    List<List<String>> rows = _customerStatement.map((item) => [
      item.balance.toStringAsFixed(2),
      item.credit.toStringAsFixed(2),
      item.debit.toStringAsFixed(2),
      item.description,
      DateFormat('yyyy/MM/dd').format(item.date),
    ]).toList();
    await PdfService.generateTablePdf(
      title: "كشف حساب: ${_selectedCustomer!.name}",
      headers: ["الرصيد", "دائن", "مدين", "البيان", "التاريخ"],
      rows: rows,
      companyName: settings.companyName,
    );
  }

  Future<void> _printProductsReport(SettingsProvider settings) async {
    List<List<String>> rows = _productsSummary.map((item) => [
      ((item.avgSellPrice - item.costPrice) * item.soldQty).toStringAsFixed(2),
      item.soldQty.toString(),
      item.avgSellPrice.toStringAsFixed(2),
      item.productName,
    ]).toList();
    await PdfService.generateTablePdf(
      title: "تقرير تحليل الأصناف والأرباح",
      headers: ["ربح الصنف", "الكمية المباعة", "متوسط السعر", "اسم الصنف"],
      rows: rows,
      companyName: settings.companyName,
    );
  }

  Future<void> _generateGeneralReport() async {
    setState(() => _isLoadingGeneral = true);
    final db = Provider.of<AppDatabase>(context, listen: false);

    final salesData = await db.getAdvancedSalesReport(
      start: _startDate, 
      end: _endDate,
      productIds: _selectedProductIds.isEmpty ? null : _selectedProductIds,
    );
    
    final treasury = await db.getTreasurySummary(_startDate, _endDate);

    double sales = 0;
    double cogs = 0;
    List<ProductReportItem> reportItems = [];

    for (var s in salesData) {
      sales += s.total;
      cogs += (s.cost * s.quantity);

      final existingIdx = reportItems.indexWhere((i) => i.productName == s.productName);
      if (existingIdx != -1) {
        reportItems[existingIdx].soldQty += s.quantity;
        reportItems[existingIdx].totalRevenue += s.total;
      } else {
        reportItems.add(ProductReportItem(
          productName: s.productName,
          soldQty: s.quantity,
          remainingStock: 0,
          costPrice: s.cost,
          avgSellPrice: s.price,
          totalRevenue: s.total,
        ));
      }
    }

    setState(() {
      _totalSales = sales;
      _totalCostOfGoodsSold = cogs;
      _totalExpenses = treasury['total_expense'] ?? 0;
      _netProfit = _totalSales - (_totalCostOfGoodsSold + _totalExpenses);
      _productsSummary = reportItems;
      _isLoadingGeneral = false;
    });
  }

  Future<void> _fetchCustomerStatement() async {
    if (_selectedCustomer == null) return;
    setState(() => _isLoadingCustomer = true);
    final db = Provider.of<AppDatabase>(context, listen: false);
    final data = await db.getCustomerStatement(_selectedCustomer!.id, _startDate, _endDate);
    setState(() {
      _customerStatement = data;
      _isLoadingCustomer = false;
    });
  }

  void _showMultiProductSelectDialog(AppDatabase db) async {
    final allProducts = await db.select(db.products).get();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("فلترة الأصناف"),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: allProducts.length,
            itemBuilder: (context, index) {
              final p = allProducts[index];
              return CheckboxListTile(
                title: Text(p.name),
                value: _selectedProductIds.contains(p.id),
                activeColor: const Color(0xFF4318FF),
                onChanged: (bool? checked) {
                  setState(() {
                    if (checked == true) _selectedProductIds.add(p.id);
                    else _selectedProductIds.remove(p.id);
                  });
                  Navigator.pop(ctx);
                  _showMultiProductSelectDialog(db);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () {
            Navigator.pop(ctx);
            _generateGeneralReport();
          }, child: const Text("تطبيق")),
        ],
      ),
    );
  }
}

class ProductReportItem {
  final String productName;
  int soldQty;
  final int remainingStock;
  final double costPrice;
  double avgSellPrice;
  double totalRevenue;

  ProductReportItem({
    required this.productName,
    required this.soldQty,
    required this.remainingStock,
    required this.costPrice,
    required this.avgSellPrice,
    required this.totalRevenue,
  });
}