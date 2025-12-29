import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../services/database.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9),
      appBar: AppBar(
        title: const Text("النسخ الاحتياطي والاستعادة", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF2C3E50),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: _isLoading 
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 20),
                  Text("جارٍ معالجة البيانات...", style: TextStyle(fontSize: 16)),
                ],
              )
            : Padding(
              padding: const EdgeInsets.all(20.0),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 20, spreadRadius: 5)],
                      ),
                      child: const Icon(Icons.cloud_sync, size: 80, color: Color(0xFF2C3E50)),
                    ),
                    const SizedBox(height: 40),
                    
                    // زر إنشاء نسخة احتياطية
                    _buildBackupButton(
                      context, 
                      title: "تصدير نسخة احتياطية", 
                      subtitle: "حفظ نسخة كاملة من البيانات ومشاركتها", 
                      icon: Icons.upload_file, 
                      color: const Color(0xFF27AE60), 
                      onTap: _createBackup,
                    ),
                    
                    const SizedBox(height: 20),

                    // زر استعادة نسخة
                    _buildBackupButton(
                      context, 
                      title: "استعادة نسخة سابقة", 
                      subtitle: "تنبيه: سيتم مسح البيانات الحالية!", 
                      icon: Icons.settings_backup_restore, 
                      color: const Color(0xFFC0392B), 
                      onTap: () => _restoreBackup(context),
                    ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  Widget _buildBackupButton(BuildContext context, {required String title, required String subtitle, required IconData icon, required Color color, required VoidCallback onTap}) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2C3E50))),
                    const SizedBox(height: 5),
                    Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }

  // --- 1. دالة إنشاء النسخة الاحتياطية (محسنة) ---
  Future<void> _createBackup() async {
    setState(() => _isLoading = true);
    try {
      final dbFolder = await getApplicationDocumentsDirectory();
      
      // نجمع كل الملفات المتعلقة بقاعدة البيانات (.sqlite, .sqlite-wal, .sqlite-shm)
      // لضمان نسخة كاملة وسليمة
      List<XFile> filesToShare = [];
      
      final dbPath = p.join(dbFolder.path, 'pos_system.sqlite');
      if (await File(dbPath).exists()) filesToShare.add(XFile(dbPath));

      final walPath = p.join(dbFolder.path, 'pos_system.sqlite-wal');
      if (await File(walPath).exists()) filesToShare.add(XFile(walPath));

      final shmPath = p.join(dbFolder.path, 'pos_system.sqlite-shm');
      if (await File(shmPath).exists()) filesToShare.add(XFile(shmPath));

      if (filesToShare.isNotEmpty) {
        await Share.shareXFiles(
          filesToShare,
          text: 'Backup_${DateTime.now().toString().split(' ')[0]}',
        );
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("لم يتم العثور على قاعدة بيانات!")));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
    }
    setState(() => _isLoading = false);
  }

  // --- 2. دالة استعادة النسخة الاحتياطية ---
  Future<void> _restoreBackup(BuildContext context) async {
    // 1. تحذير المستخدم
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("⚠️ تحذير هام"),
        content: const Text("استعادة نسخة قديمة ستقوم بحذف جميع البيانات الحالية بشكل نهائي.\n\nهل تريد المتابعة؟"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true), 
            child: const Text("نعم، استبدل البيانات"),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      // 2. اختيار الملف
      FilePickerResult? result = await FilePicker.platform.pickFiles();

      if (result != null) {
        setState(() => _isLoading = true);
        
        File sourceFile = File(result.files.single.path!);
        
        // التأكد من أن الملف صالح (اختياري)
        // if (!sourceFile.path.endsWith('.sqlite')) { ... }

        final dbFolder = await getApplicationDocumentsDirectory();
        final dbPath = p.join(dbFolder.path, 'pos_system.sqlite');
        
        // 3. إغلاق الاتصال الحالي (محاولة)
        try {
          await Provider.of<AppDatabase>(context, listen: false).close();
        } catch (_) {}

        // 4. حذف الملفات القديمة (بما فيها الملفات المؤقتة wal/shm لتجنب الفساد)
        final dbFile = File(dbPath);
        final walFile = File("$dbPath-wal");
        final shmFile = File("$dbPath-shm");

        if (await dbFile.exists()) await dbFile.delete();
        if (await walFile.exists()) await walFile.delete();
        if (await shmFile.exists()) await shmFile.delete();

        // 5. نسخ الملف الجديد
        await sourceFile.copy(dbPath);

        setState(() => _isLoading = false);

        // 6. طلب إعادة التشغيل الإجباري
        if (mounted) {
          await showDialog(
            barrierDismissible: false,
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text("✅ تمت الاستعادة"),
              content: const Text("تم استعادة قاعدة البيانات بنجاح.\nيجب إعادة تشغيل التطبيق الآن لتعمل البيانات الجديدة."),
              actions: [
                ElevatedButton(
                  onPressed: () => exit(0), // إغلاق التطبيق
                  child: const Text("إغلاق التطبيق"),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل الاستعادة: $e")));
      }
    }
  }
}