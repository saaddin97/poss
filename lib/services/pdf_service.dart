import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:arabic_reshaper/arabic_reshaper.dart';
import 'package:intl/intl.dart';

class PdfService {
  
  /// دالة معالجة النصوص العربية
  static String _fixArabic(String? text) {
    if (text == null || text.isEmpty) return "";

    try {
      final reshaper = ArabicReshaper(); 
      return reshaper.reshape(text);
    } catch (e) {
      return text;
    }
  }

  /// 1. طباعة ملصق باركود صنف واحد (Label 50x25mm)
  static Future<void> generateBarcodeLabel({
    required String productName,
    required String price,
    required String barcode,
    required String companyName,
    required String currency,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    const labelFormat = PdfPageFormat(50 * PdfPageFormat.mm, 25 * PdfPageFormat.mm, marginAll: 2 * PdfPageFormat.mm);

    pdf.addPage(
      pw.Page(
        pageFormat: labelFormat,
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        textDirection: pw.TextDirection.rtl,
        build: (context) {
          return pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(_fixArabic(companyName), style: const pw.TextStyle(fontSize: 6)),
              pw.SizedBox(height: 1),
              pw.Text(_fixArabic(productName), 
                style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold), 
                textAlign: pw.TextAlign.center,
                maxLines: 1,
              ),
              pw.SizedBox(height: 2),
              pw.Container(
                height: 25,
                child: pw.BarcodeWidget(
                  barcode: pw.Barcode.code128(),
                  data: barcode,
                  drawText: true,
                  // ملاحظة: تم إزالة fontSize من هنا لأنه غير موجود في هذا المستوى
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text("${_fixArabic(currency)} $price", style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save(), name: 'Label_$productName.pdf');
  }

  /// 2. طباعة تقارير الجداول (A4)
  static Future<void> generateTablePdf({
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
    required String companyName,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        textDirection: pw.TextDirection.rtl, 
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(_fixArabic(companyName), style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.Text(_fixArabic(title), style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700)),
                  ],
                ),
                pw.Text(DateFormat('yyyy-MM-dd').format(DateTime.now()), style: const pw.TextStyle(fontSize: 12)),
              ],
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Table.fromTextArray(
            headers: headers.map((h) => _fixArabic(h)).toList(),
            data: rows.map((row) => row.map((cell) => _fixArabic(cell)).toList()).toList(),
            border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.centerRight, 
            headerAlignment: pw.Alignment.centerRight,
          ),
        ],
        footer: (context) => pw.Padding(
          padding: const pw.EdgeInsets.only(top: 10),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(_fixArabic("تم الاستخراج بواسطة منظومة الغرياني"), style: const pw.TextStyle(fontSize: 10)),
              pw.Text("Page ${context.pageNumber} of ${context.pagesCount}", style: const pw.TextStyle(fontSize: 10)),
            ],
          ),
        ),
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save(), name: 'Report.pdf');
  }

  /// 3. طباعة الفاتورة الحرارية (80mm)
  static Future<void> generatePOSReceipt({
    required String invoiceId,
    required List<Map<String, dynamic>> items,
    required double total,
    required double tax,
    required double discount,
    required double finalAmount,
    required String customerName,
    required String companyName,
    required String footerText,
    required bool showLogo,
    required String paperSize,
  }) async {
    final pdf = pw.Document();
    final font = await PdfGoogleFonts.cairoRegular();
    final boldFont = await PdfGoogleFonts.cairoBold();

    final PdfPageFormat pageFormat = paperSize == 'A4' 
        ? PdfPageFormat.a4 
        : const PdfPageFormat(80 * PdfPageFormat.mm, double.infinity, marginAll: 5 * PdfPageFormat.mm);

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        theme: pw.ThemeData.withFont(base: font, bold: boldFont),
        textDirection: pw.TextDirection.rtl,
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Text(_fixArabic(companyName), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center),
              pw.Text(_fixArabic("فاتورة مبيعات"), style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 5),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
              
              _buildReceiptRow(invoiceId, "رقم الفاتورة"),
              _buildReceiptRow(DateFormat('yyyy/MM/dd HH:mm').format(DateTime.now()), "التاريخ"),
              _buildReceiptRow(_fixArabic(customerName), "العميل"),
              
              pw.SizedBox(height: 5),
              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),

              pw.Row(
                children: [
                  pw.Expanded(flex: 2, child: pw.Text(_fixArabic("الصنف"), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                  pw.Expanded(flex: 1, child: pw.Text(_fixArabic("العدد"), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center)),
                  pw.Expanded(flex: 1, child: pw.Text(_fixArabic("الإجمالي"), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.left)),
                ],
              ),
              pw.SizedBox(height: 3),
              
              ...items.map((item) {
                final lineTotal = (item['price'] * item['quantity']).toStringAsFixed(2);
                return pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    children: [
                      pw.Expanded(flex: 2, child: pw.Text(_fixArabic(item['name']), style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.right)),
                      pw.Expanded(flex: 1, child: pw.Text(item['quantity'].toString(), style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.center)),
                      pw.Expanded(flex: 1, child: pw.Text(lineTotal, style: const pw.TextStyle(fontSize: 9), textAlign: pw.TextAlign.left)),
                    ],
                  ),
                );
              }).toList(),

              pw.Divider(thickness: 0.5, borderStyle: pw.BorderStyle.dashed),
              
              _buildReceiptRow(total.toStringAsFixed(2), "المجموع"),
              if (discount > 0) _buildReceiptRow("-${discount.toStringAsFixed(2)}", "الخصم"),
              
              pw.SizedBox(height: 5),
              pw.Container(
                padding: const pw.EdgeInsets.all(5),
                decoration: pw.BoxDecoration(border: pw.Border.all(width: 0.5), borderRadius: pw.BorderRadius.circular(5)),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(_fixArabic("الصافي النهائي"), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    pw.Text(finalAmount.toStringAsFixed(2), style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
              
              pw.SizedBox(height: 10),
              pw.Text(_fixArabic(footerText), style: const pw.TextStyle(fontSize: 10), textAlign: pw.TextAlign.center),
              
              pw.SizedBox(height: 5),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: invoiceId,
                width: 100, height: 40,
                drawText: false,
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save(), name: 'Invoice_$invoiceId.pdf');
  }

  static pw.Widget _buildReceiptRow(String value, String label) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(_fixArabic(label), style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(value, style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
    );
  }
}