import 'package:flutter/material.dart';
import 'profit_loss_screen.dart'; // استيراد شاشة الأرباح والخسائر

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("التقارير المالية والإدارية"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: GridView.count(
          crossAxisCount: 3, // عدد الأعمدة (3 تقارير في الصف)
          crossAxisSpacing: 20,
          mainAxisSpacing: 20,
          childAspectRatio: 1.5, // نسبة العرض للطول للكارت
          children: [
            // 1. زر تقرير الأرباح والخسائر
            _buildReportCard(
              context,
              title: "الأرباح والخسائر",
              icon: Icons.monetization_on,
              color: Colors.green,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ProfitLossScreen()),
                );
              },
            ),

            // 2. زر تقرير المبيعات (يمكنك برمجته لاحقاً)
            _buildReportCard(
              context,
              title: "تحليل المبيعات",
              icon: Icons.bar_chart,
              color: Colors.blue,
              onTap: () {
                // الانتقال لشاشة تحليل المبيعات
              },
            ),

            // 3. زر كشف حساب مورد (يمكنك برمجته لاحقاً)
            _buildReportCard(
              context,
              title: "ديون الموردين",
              icon: Icons.people_alt,
              color: Colors.orange,
              onTap: () {
                // الانتقال لشاشة الموردين
              },
            ),
          ],
        ),
      ),
    );
  }

  // تصميم كارت التقرير
  Widget _buildReportCard(BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          boxShadow: [
            BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 10, spreadRadius: 2),
          ],
          border: Border.all(color: color.withOpacity(0.2), width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: color.withOpacity(0.1),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(height: 15),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}