import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart' hide TextDirection; 
import 'package:drift/drift.dart' as drift; 
import '../services/database.dart'; 
import '../providers/settings_provider.dart'; 
import '../services/pdf_service.dart';

// === استيراد الشاشات ===
import 'inventory_screen.dart';
import 'pos_screen.dart';
import 'advanced_reports_screen.dart'; 
import 'treasury_screen.dart';
import 'suppliers_screen.dart';
import 'purchase_screen.dart';
import 'customers_screen.dart';
import 'settings_screen.dart';
import 'backup_screen.dart'; 
import 'login_screen.dart'; 
import 'users_screen.dart';
import 'sales_return_screen.dart'; 
import 'statistics_screen.dart'; 

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  double _todaySales = 0.0;
  double _todayProfit = 0.0;
  int _invoicesCount = 0;
  bool _isLoading = true; 

  @override
  void initState() {
    super.initState();
    _loadDailyStats();
  }

  Future<void> _loadDailyStats() async {
    final db = Provider.of<AppDatabase>(context, listen: false);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);

    try {
      final sales = await db.getSalesSumInRange(start, end);
      final cost = await db.getCostSumInRange(start, end);
      
      if (mounted) {
        setState(() {
          _todaySales = sales;
          _todayProfit = sales - cost;
          _invoicesCount = 0; 
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<int> _getLowStockCount() async {
    final db = Provider.of<AppDatabase>(context, listen: false);
    final allProducts = await db.select(db.products).get();
    return allProducts.where((p) => p.stock <= p.minQuantity).length;
  }

  // --- نظام الحماية والصلاحيات ---
  bool _hasPermission(String role, List<String> allowedRoles) {
    return allowedRoles.contains(role);
  }

  void _safeNav(BuildContext context, Widget page, String userRole, List<String> allowedRoles) {
    if (_hasPermission(userRole, allowedRoles)) {
      Navigator.push(context, MaterialPageRoute(builder: (context) => page));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("⛔ عذراً، لا تملك صلاحية الدخول لهذه الشاشة"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final db = Provider.of<AppDatabase>(context);
    final user = settings.currentUser; 
    final role = user?.role ?? 'admin'; 

    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            _buildSidebar(context, settings, role),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(settings.companyName),
                  Expanded(
                    child: _isLoading 
                      ? const Center(child: CircularProgressIndicator()) 
                      : SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("نظرة عامة", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
                            Text("ملخص نشاط اليوم: ${DateFormat('yyyy/MM/dd').format(DateTime.now())}", style: TextStyle(color: Colors.grey[600])),
                            const SizedBox(height: 30),

                            if (role == 'admin')
                              Row(
                                children: [
                                  Expanded(child: _buildStatCard("المبيعات اليومية", _todaySales, settings.currency, Icons.bar_chart, const Color(0xFF4318FF))),
                                  const SizedBox(width: 20),
                                  Expanded(child: _buildStatCard("صافي الأرباح", _todayProfit, settings.currency, Icons.monetization_on, const Color(0xFF01B574))),
                                  const SizedBox(width: 20),
                                  Expanded(child: _buildStatCard("الفواتير", _invoicesCount.toDouble(), "#", Icons.receipt_long, const Color(0xFFFFB547))),
                                ],
                              ),

                            const SizedBox(height: 40),
                            const Text("الوصول السريع", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
                            const SizedBox(height: 20),
                            
                            GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 4 : 3, 
                              crossAxisSpacing: 20,
                              mainAxisSpacing: 20,
                              childAspectRatio: 1.3,
                              children: [
                                _buildActionCard("نقطة البيع", "إصدار فواتير بيع", Icons.point_of_sale, Colors.blue, 
                                  () => _safeNav(context, const PosScreen(), role, ['admin', 'cashier'])),
                                
                                _buildActionCard("مرتجع مبيعات", "استرداد فاتورة", Icons.assignment_return, Colors.deepOrange, 
                                  () => _safeNav(context, const SalesReturnScreen(), role, ['admin', 'cashier'])),

                                _buildActionCard("المخزن", "إدارة المنتجات", Icons.inventory_2, Colors.purple, 
                                  () => _safeNav(context, const InventoryScreen(), role, ['admin', 'inventory'])),
                                
                                _buildActionCard("المشتريات", "فاتورة توريد", Icons.shopping_cart, Colors.orange, 
                                  () => _safeNav(context, const PurchaseScreen(), role, ['admin', 'inventory'])),
                                
                                _buildActionCard("العملاء", "الدليل والديون", Icons.people, Colors.teal, 
                                  () => _safeNav(context, const CustomersScreen(), role, ['admin', 'cashier'])),
                                
                                _buildActionCard("التقارير", "إحصائيات مالية", Icons.analytics, Colors.redAccent, 
                                  () => _safeNav(context, const AdvancedReportsScreen(), role, ['admin'])),

                                _buildActionCard("التحليلات", "رسوم بيانية", Icons.pie_chart, Colors.indigo, 
                                  () => _safeNav(context, const StatisticsScreen(), role, ['admin'])),

                                _buildActionCard("إغلاق اليوم", "الجرد الفعلي", Icons.lock_clock, Colors.blueGrey, 
                                  () => role == 'admin' ? _showShiftReport(context, db, settings) : null),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- ميزة إغلاق الوردية مع جرد الصندوق الفعلي ---
  void _showShiftReport(BuildContext context, AppDatabase db, SettingsProvider settings) async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59);
    final actualCashController = TextEditingController();

    final sales = await db.getSalesSumInRange(start, end);
    final transactions = await (db.select(db.transactions)
      ..where((t) => t.date.isBetween(drift.Constant(start), drift.Constant(end)))).get();

    double cashIn = 0;
    double cashOut = 0;
    for (var t in transactions) {
      if (t.type == 'income') cashIn += (t.amount / 100);
      else cashOut += (t.amount / 100);
    }
    double netCashExpected = cashIn - cashOut;

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("إغلاق اليوم والجرد الفعلي"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReportRow("الرصيد الدفتري (المفترض):", "${netCashExpected.toStringAsFixed(2)} ${settings.currency}"),
            const SizedBox(height: 20),
            TextField(
              controller: actualCashController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: "المبلغ الموجود فعلياً بالدرج",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments_outlined),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          ElevatedButton(
            onPressed: () {
              double actual = double.tryParse(actualCashController.text) ?? 0.0;
              double diff = actual - netCashExpected;
              Navigator.pop(ctx);
              _showFinalShiftResult(context, netCashExpected, actual, diff, settings, now, sales, cashIn, cashOut);
            },
            child: const Text("تأكيد ومطابقة"),
          ),
        ],
      ),
    );
  }

  void _showFinalShiftResult(BuildContext context, double expected, double actual, double diff, SettingsProvider settings, DateTime date, double sales, double income, double expense) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(diff == 0 ? "✅ الجرد مطابق" : "⚠️ تنبيه: فرق في الجرد"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildReportRow("المبلغ المفترض:", expected.toStringAsFixed(2)),
            _buildReportRow("المبلغ الفعلي:", actual.toStringAsFixed(2)),
            const Divider(),
            _buildReportRow(diff >= 0 ? "الزيادة:" : "العجز:", diff.abs().toStringAsFixed(2), 
              isBold: true, color: diff >= 0 ? Colors.green : Colors.red),
          ],
        ),
        actions: [
          ElevatedButton.icon(
            onPressed: () async {
              await PdfService.generateTablePdf(
                title: "تقرير إغلاق يومي شامل - ${DateFormat('yyyy/MM/dd').format(date)}",
                headers: ["البيان", "القيمة"],
                rows: [
                  ["إجمالي المبيعات", sales.toStringAsFixed(2)],
                  ["إجمالي المقبوضات", income.toStringAsFixed(2)],
                  ["إجمالي المصاريف", expense.toStringAsFixed(2)],
                  ["الرصيد الدفتري", expected.toStringAsFixed(2)],
                  ["الرصيد الفعلي", actual.toStringAsFixed(2)],
                  ["الفارق (عجز/زيادة)", diff.toStringAsFixed(2)],
                ],
                companyName: settings.companyName,
              );
            },
            icon: const Icon(Icons.print),
            label: const Text("طباعة التقرير النهائي"),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إغلاق")),
        ],
      ),
    );
  }

  // --- مكونات واجهة Sidebar ---
  Widget _buildSidebar(BuildContext context, SettingsProvider settings, String role) {
    return Container(
      width: 260,
      color: Colors.white,
      child: Column(
        children: [
          const SizedBox(height: 40),
          const Icon(Icons.storefront_rounded, size: 50, color: Color(0xFF4318FF)),
          const SizedBox(height: 10),
          Text(settings.currentUser?.name ?? "المدير العام", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(role == 'admin' ? 'مدير النظام' : role == 'cashier' ? 'كاشير' : 'أمين مخزن', style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 30),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildMenuItem(context, "الرئيسية", Icons.dashboard, true, () {}),
                _buildMenuItem(context, "نقطة البيع", Icons.point_of_sale, false, 
                  () => _safeNav(context, const PosScreen(), role, ['admin', 'cashier'])),
                _buildMenuItem(context, "المخزن", Icons.inventory_2, false, 
                  () => _safeNav(context, const InventoryScreen(), role, ['admin', 'inventory'])),
                _buildMenuItem(context, "الخزينة", Icons.account_balance_wallet, false, 
                  () => _safeNav(context, const TreasuryScreen(), role, ['admin'])),
                _buildMenuItem(context, "الموظفين", Icons.people_alt, false, 
                  () => _safeNav(context, const UsersScreen(), role, ['admin'])), 
                _buildMenuItem(context, "الإعدادات", Icons.settings, false, 
                  () => _safeNav(context, const SettingsScreen(), role, ['admin'])),
              ],
            ),
          ),
          _buildLogoutButton(context, settings),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, SettingsProvider settings) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: InkWell(
        onTap: () {
          settings.logout(); 
          Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (c) => const LoginScreen()), (r) => false);
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(12)),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout, color: Colors.red),
              SizedBox(width: 10),
              Text("تسجيل خروج", style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem(BuildContext context, String title, IconData icon, bool isActive, VoidCallback onTap) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: isActive ? const Color(0xFF4318FF) : Colors.grey),
      title: Text(title, style: TextStyle(color: isActive ? const Color(0xFF2B3674) : Colors.grey, fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 5),
    );
  }

  Widget _buildTopBar(String companyName) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Row(
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text("مرحباً بك 👋", style: TextStyle(fontSize: 14, color: Colors.grey)),
              Text(companyName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2B3674))),
            ],
          ),
          const Spacer(),
          IconButton(onPressed: _loadDailyStats, icon: const Icon(Icons.refresh, color: Color(0xFF4318FF))),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, double value, String unit, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 15)]),
      child: Row(
        children: [
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(50)), child: Icon(icon, color: color, size: 28)),
          const SizedBox(width: 15),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.grey, fontSize: 14)),
            Text("${value.toStringAsFixed(2)} $unit", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ]),
        ],
      ),
    );
  }

  Widget _buildActionCard(String title, String subtitle, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 15)]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: color, size: 24)),
              const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
            ]),
            const Spacer(),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildReportRow(String label, String value, {bool isBold = false, Color color = Colors.black}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: color)),
        ],
      ),
    );
  }
}