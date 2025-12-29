import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart' as intl;
import '../views/reports_screen.dart'; // لاستيراد ProductReportItem
import '../services/database.dart'; // لاستيراد ProductHistoryItem

class ReportService {
  
  // دالة مساعدة لتحميل الخطوط وإعداد الثيم العربي
  static Future<pw.ThemeData> _getArabicTheme() async {
    final fontData = await rootBundle.load("assets/fonts/Cairo-Regular.ttf");
    final fontBoldData = await rootBundle.load("assets/fonts/Cairo-Bold.ttf");
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(fontData),
      bold: pw.Font.ttf(fontBoldData),
    );
  }

  // --- 1. تقرير الأرباح والخسائر (المالي) ---
  static Future<void> printProfitLossReport({
    required DateTime startDate,
    required DateTime endDate,
    required double totalSales,
    required double totalExpenses,
    required double totalCOGS,
    required double netProfit,
    required String companyName,
    required String currency,
  }) async {
    final theme = await _getArabicTheme();
    final doc = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _buildHeader(companyName, "تقرير الأرباح والخسائر", startDate, endDate, dateFormat),
              pw.SizedBox(height: 30),

              // جدول البيانات المالية
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(15),
                decoration: pw.BoxDecoration(border: pw.Border.all(), borderRadius: pw.BorderRadius.circular(10)),
                child: pw.Column(
                  children: [
                    _buildFinancialRow("إجمالي المبيعات (الإيرادات)", totalSales, currency, isPositive: true),
                    pw.Divider(),
                    _buildFinancialRow("تكلفة البضاعة المباعة", totalCOGS, currency, isNegative: true),
                    _buildFinancialRow("المصروفات التشغيلية", totalExpenses, currency, isNegative: true),
                    pw.Divider(thickness: 2),
                    _buildFinancialRow("صافي الربح / الخسارة", netProfit, currency, isBold: true, isPositive: netProfit >= 0),
                  ],
                ),
              ),
              
              pw.Spacer(),
              _buildFooter(),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Profit_Loss_${dateFormat.format(startDate)}',
    );
  }

  // --- 2. تقرير حركة الأصناف والمخزون (مجمع) ---
  static Future<void> printInventoryReport({
    required DateTime startDate,
    required DateTime endDate,
    required List<ProductReportItem> products,
    required String companyName,
  }) async {
    final theme = await _getArabicTheme();
    final doc = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        header: (context) => _buildHeader(companyName, "تقرير حركة الأصناف والمخزون", startDate, endDate, dateFormat),
        footer: (context) => _buildFooter(),
        build: (pw.Context context) {
          return [
            pw.SizedBox(height: 20),
            pw.Table.fromTextArray(
              headers: ["اسم الصنف", "مباع", "مخزون", "متوسط بيع", "الربح"],
              data: products.map((item) {
                final profit = (item.avgSellPrice - item.costPrice) * item.soldQty;
                return [
                  item.productName,
                  item.soldQty.toString(),
                  item.remainingStock.toString(),
                  item.avgSellPrice.toStringAsFixed(2),
                  profit.toStringAsFixed(2),
                ];
              }).toList(),
              border: pw.TableBorder.all(color: PdfColors.grey400),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey),
              cellAlignment: pw.Alignment.center,
              headerAlignment: pw.Alignment.center,
              columnWidths: {
                0: const pw.FlexColumnWidth(3),
                1: const pw.FlexColumnWidth(1),
                2: const pw.FlexColumnWidth(1),
                3: const pw.FlexColumnWidth(1.5),
                4: const pw.FlexColumnWidth(1.5),
              }
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Inventory_Report_${dateFormat.format(startDate)}',
    );
  }

  // --- 3. تقرير شامل (الاثنان معاً) ---
  static Future<void> printFullReport({
    required DateTime startDate,
    required DateTime endDate,
    required double totalSales,
    required double totalExpenses,
    required double totalCOGS,
    required double netProfit,
    required List<ProductReportItem> products,
    required String companyName,
    required String currency,
  }) async {
    final theme = await _getArabicTheme();
    final doc = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        header: (context) => _buildHeader(companyName, "التقرير المالي والمخزني الشامل", startDate, endDate, dateFormat),
        footer: (context) => _buildFooter(),
        build: (pw.Context context) {
          return [
            pw.SizedBox(height: 20),
            pw.Text("1. الملخص المالي", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
            pw.SizedBox(height: 10),
            
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _buildSummaryBox("المبيعات", totalSales, currency, PdfColors.blue),
                _buildSummaryBox("المصروفات", totalExpenses, currency, PdfColors.orange),
                _buildSummaryBox("التكلفة", totalCOGS, currency, PdfColors.grey),
                _buildSummaryBox("الصافي", netProfit, currency, netProfit >= 0 ? PdfColors.green : PdfColors.red),
              ],
            ),
            
            pw.SizedBox(height: 30),
            pw.Text("2. تفاصيل الأصناف", style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, decoration: pw.TextDecoration.underline)),
            pw.SizedBox(height: 10),

            pw.Table.fromTextArray(
              headers: ["الصنف", "مباع", "مخزون", "شراء", "بيع", "الربح"],
              data: products.map((item) {
                final profit = (item.avgSellPrice - item.costPrice) * item.soldQty;
                return [
                  item.productName,
                  item.soldQty.toString(),
                  item.remainingStock.toString(),
                  item.costPrice.toStringAsFixed(2),
                  item.avgSellPrice.toStringAsFixed(2),
                  profit.toStringAsFixed(2),
                ];
              }).toList(),
              border: pw.TableBorder.all(color: PdfColors.grey300),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo),
              cellAlignment: pw.Alignment.center,
              headerAlignment: pw.Alignment.center,
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Full_Report_${dateFormat.format(startDate)}',
    );
  }

  // --- 4. تقرير تفصيلي لصنف واحد (بطاقة صنف) - جديد! ---
  static Future<void> printProductCardReport({
    required DateTime startDate,
    required DateTime endDate,
    required String productName,
    required List<ProductHistoryItem> history,
    required String companyName,
  }) async {
    final theme = await _getArabicTheme();
    final doc = pw.Document();
    final dateFormat = intl.DateFormat('yyyy/MM/dd HH:mm');

    // حساب الإجماليات
    int totalSold = 0;
    int totalBought = 0;
    for(var item in history) {
      if(item.type == 'sell') totalSold += item.quantity;
      if(item.type == 'buy') totalBought += item.quantity;
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        header: (context) => _buildHeader(companyName, "بطاقة حركة صنف: $productName", startDate, endDate, intl.DateFormat('yyyy/MM/dd')),
        footer: (context) => _buildFooter(),
        build: (pw.Context context) {
          return [
            pw.SizedBox(height: 10),
            // ملخص سريع
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Text("إجمالي المشتريات (وارد): $totalBought", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.blue)),
                pw.Text("إجمالي المبيعات (صادر): $totalSold", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.green)),
              ],
            ),
            pw.SizedBox(height: 20),

            // الجدول
            pw.Table.fromTextArray(
              headers: ["التاريخ", "نوع الحركة", "رقم الفاتورة", "الكمية", "السعر"],
              data: history.map((item) {
                String typeText = "";
                if(item.type == 'sell') { typeText = "مبيعات (صادر)"; }
                else if(item.type == 'buy') { typeText = "مشتريات (وارد)"; }
                
                return [
                  dateFormat.format(item.date),
                  typeText,
                  item.invoiceId?.toString() ?? "-",
                  item.quantity.toString(),
                  item.price.toStringAsFixed(2),
                ];
              }).toList(),
              border: pw.TableBorder.all(color: PdfColors.grey300),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey),
              cellAlignment: pw.Alignment.center,
              headerAlignment: pw.Alignment.center,
            ),
          ];
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'Product_Card_$productName',
    );
  }

  // --- عناصر واجهة PDF المساعدة ---

  static pw.Widget _buildHeader(String companyName, String reportTitle, DateTime start, DateTime end, intl.DateFormat fmt) {
    return pw.Column(
      children: [
        pw.Text(companyName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 5),
        pw.Text(reportTitle, style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700)),
        pw.Text("الفترة: ${fmt.format(start)} - ${fmt.format(end)}", style: const pw.TextStyle(fontSize: 10)),
        pw.Divider(),
      ],
    );
  }

  static pw.Widget _buildFooter() {
    return pw.Column(
      children: [
        pw.Divider(),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text("تاريخ الطباعة: ${intl.DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}", style: const pw.TextStyle(fontSize: 10)),
            pw.Text("منظومة الغرياني للمحاسبة", style: const pw.TextStyle(fontSize: 10)),
          ],
        )
      ],
    );
  }

  static pw.Widget _buildFinancialRow(String label, double amount, String currency, {bool isNegative = false, bool isPositive = false, bool isBold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 12, fontWeight: isBold ? pw.FontWeight.bold : null)),
          pw.Text(
            "${isNegative ? '(' : ''}${amount.toStringAsFixed(2)}${isNegative ? ')' : ''} $currency",
            style: pw.TextStyle(
              fontSize: 12, 
              fontWeight: isBold ? pw.FontWeight.bold : null,
              color: isNegative ? PdfColors.red : (isPositive ? PdfColors.green : PdfColors.black),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildSummaryBox(String title, double amount, String currency, PdfColor color) {
    return pw.Container(
      width: 100,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color),
        borderRadius: pw.BorderRadius.circular(5),
        // تم الإصلاح: استخدام PdfColor لإنشاء لون شفاف بدلاً من withOpacity
        color: PdfColor(color.red, color.green, color.blue, 0.1),
      ),
      child: pw.Column(
        children: [
          pw.Text(title, style: pw.TextStyle(color: color, fontSize: 10)),
          pw.SizedBox(height: 4),
          pw.Text("${amount.toStringAsFixed(2)}", style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 12, color: color)),
          pw.Text(currency, style: const pw.TextStyle(fontSize: 8)),
        ],
      ),
    );
  }
}