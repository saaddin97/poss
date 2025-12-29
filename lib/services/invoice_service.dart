import 'package:flutter/services.dart' show rootBundle; // لاستيراد الملفات المحلية
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart' as intl; 
import 'database.dart'; 

class InvoiceService {
  
  static Future<void> printInvoice({
    required Sale sale,
    required List<SaleItem> items,
    required String companyName,
    required String currency, 
    required String phone,
    required String address,
    required String note,
    String? customerName,
  }) async {
    
    // 1. تحميل الخطوط من ملفات التطبيق (Offline)
    final fontData = await rootBundle.load("assets/fonts/Cairo-Regular.ttf");
    final fontBoldData = await rootBundle.load("assets/fonts/Cairo-Bold.ttf");
    
    final font = pw.Font.ttf(fontData);
    final fontBold = pw.Font.ttf(fontBoldData);

    // 2. إنشاء مستند PDF
    final doc = pw.Document();

    final dateFormat = intl.DateFormat('yyyy-MM-dd HH:mm');
    final numberFormat = intl.NumberFormat("#,##0.00", "en_US");

    // 3. تصميم الصفحة
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80, 
        margin: const pw.EdgeInsets.all(10), 
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
        ),
        textDirection: pw.TextDirection.rtl, 
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              // === رأس الفاتورة ===
              pw.Text(companyName, style: pw.TextStyle(font: fontBold, fontSize: 18)),
              if (phone.isNotEmpty) pw.Text("هاتف: $phone", style: const pw.TextStyle(fontSize: 10)),
              if (address.isNotEmpty) pw.Text(address, style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 10),
              
              pw.Divider(thickness: 1),
              
              // === بيانات الفاتورة ===
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("رقم: #${sale.id}", style: const pw.TextStyle(fontSize: 10)),
                  pw.Text(dateFormat.format(sale.date), style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              if (customerName != null)
                pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text("العميل: $customerName", style: pw.TextStyle(font: fontBold, fontSize: 10)),
                ),
              pw.Text(sale.isCash ? "دفع نقدي" : "دفع آجل (دين)", style: const pw.TextStyle(fontSize: 10)),
              
              pw.SizedBox(height: 10),
              // --- التصحيح هنا: استخدام borderStyle بدلاً من style ---
              pw.Divider(borderStyle: pw.BorderStyle.dashed),
              
              // === جدول المنتجات ===
              pw.Row(
                children: [
                  pw.Expanded(flex: 2, child: pw.Text("الصنف", style: pw.TextStyle(font: fontBold, fontSize: 10), textAlign: pw.TextAlign.right)),
                  pw.Expanded(child: pw.Text("كمية", style: pw.TextStyle(font: fontBold, fontSize: 10), textAlign: pw.TextAlign.center)),
                  pw.Expanded(child: pw.Text("سعر", style: pw.TextStyle(font: fontBold, fontSize: 10), textAlign: pw.TextAlign.center)),
                  pw.Expanded(child: pw.Text("إجمالي", style: pw.TextStyle(font: fontBold, fontSize: 10), textAlign: pw.TextAlign.left)),
                ],
              ),
              pw.SizedBox(height: 5),
              
              ...items.map((item) {
                return pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 2),
                  child: pw.Row(
                    children: [
                      pw.Expanded(flex: 2, child: pw.Text(item.productName, style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.right)),
                      pw.Expanded(child: pw.Text("${item.quantity}", style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center)),
                      pw.Expanded(child: pw.Text(numberFormat.format(item.price / 100), style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center)),
                      pw.Expanded(child: pw.Text(numberFormat.format(item.total / 100), style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.left)),
                    ],
                  ),
                );
              }).toList(),

              pw.SizedBox(height: 10),
              pw.Divider(),

              // === الإجمالي ===
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text("الإجمالي النهائي", style: pw.TextStyle(font: fontBold, fontSize: 14)),
                  pw.Text(
                    "${numberFormat.format(sale.totalAmount / 100)} $currency",
                    style: pw.TextStyle(font: fontBold, fontSize: 16),
                  ),
                ],
              ),

              pw.SizedBox(height: 15),

              // === التذييل ===
              if (note.isNotEmpty)
                pw.Text("ملاحظات: $note", style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center),
              
              pw.SizedBox(height: 5),
              pw.Text("شكراً لتعاملكم معنا", style: const pw.TextStyle(fontSize: 12)),
              
              pw.Container(
                height: 40,
                width: 100,
                child: pw.BarcodeWidget(
                  data: "INV-${sale.id}",
                  barcode: pw.Barcode.code128(),
                  drawText: false,
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'فاتورة #${sale.id}',
    );
  }
}