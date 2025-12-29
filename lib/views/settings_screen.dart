import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // المتحكمات (Controllers)
  final _nameController = TextEditingController();
  final _currencyController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _infoController = TextEditingController();
  final _pinController = TextEditingController();
  final _footerController = TextEditingController(); // للنص أسفل الفاتورة

  // متغيرات الطباعة
  String _selectedPaperSize = '80mm';
  bool _showLogo = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSettings());
  }

  void _loadSettings() {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    _nameController.text = settings.companyName;
    _currencyController.text = settings.currency;
    _phoneController.text = settings.phone;
    _addressController.text = settings.address;
    _infoController.text = settings.extraInfo;
    _pinController.text = settings.pinCode;
    
    // تحميل إعدادات الطباعة
    _selectedPaperSize = settings.paperSize;
    _showLogo = settings.showLogo;
    _footerController.text = settings.footerText;
    
    setState(() {}); // تحديث الواجهة بعد التحميل
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currencyController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _infoController.dispose();
    _pinController.dispose();
    _footerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA), // لون خلفية هادئ
      appBar: AppBar(
        title: const Text("إعدادات المنظومة", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF2C3E50),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // === القسم 1: البيانات الأساسية ===
              _buildSectionHeader("بيانات النشاط التجاري", Icons.store),
              _buildCardContainer([
                _buildTextField("اسم المتجر / الشركة", _nameController, Icons.store),
                const SizedBox(height: 15),
                _buildTextField("رمز العملة (د.ل، \$...)", _currencyController, Icons.monetization_on),
              ]),
              
              const SizedBox(height: 25),

              // === القسم 2: معلومات التواصل ===
              _buildSectionHeader("بيانات الفاتورة (التواصل)", Icons.receipt_long),
              _buildCardContainer([
                _buildTextField("رقم الهاتف", _phoneController, Icons.phone, inputType: TextInputType.phone),
                const SizedBox(height: 15),
                _buildTextField("العنوان", _addressController, Icons.location_on),
                const SizedBox(height: 15),
                _buildTextField("معلومات إضافية", _infoController, Icons.info_outline, maxLines: 2),
              ]),

              const SizedBox(height: 25),

              // === القسم 3: إعدادات الطباعة (الجديد) ===
              _buildSectionHeader("إعدادات الطباعة", Icons.print),
              _buildCardContainer([
                DropdownButtonFormField<String>(
                  value: _selectedPaperSize,
                  decoration: const InputDecoration(
                    labelText: "حجم ورق الطباعة",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.description, color: Colors.blueGrey),
                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                  ),
                  items: const [
                    DropdownMenuItem(value: "80mm", child: Text("ورق حراري (80mm) - كاشير")),
                    DropdownMenuItem(value: "58mm", child: Text("ورق حراري صغير (58mm)")),
                    DropdownMenuItem(value: "A4", child: Text("ورق عادي (A4)")),
                  ],
                  onChanged: (val) => setState(() => _selectedPaperSize = val!),
                ),
                const SizedBox(height: 15),
                SwitchListTile(
                  title: const Text("إظهار الشعار في الفاتورة"),
                  secondary: const Icon(Icons.image, color: Colors.blueGrey),
                  value: _showLogo,
                  activeColor: const Color(0xFF27AE60),
                  contentPadding: EdgeInsets.zero,
                  onChanged: (val) => setState(() => _showLogo = val),
                ),
                const Divider(),
                _buildTextField("تذييل الفاتورة (خاتمة)", _footerController, Icons.text_fields, maxLines: 2),
              ]),

              const SizedBox(height: 25),
              
              // === القسم 4: الأمان ===
              _buildSectionHeader("إعدادات الأمان", Icons.security),
              _buildCardContainer([
                _buildTextField(
                  "الرمز السري الرئيسي (للمدير)", 
                  _pinController, 
                  Icons.lock, 
                  inputType: TextInputType.number,
                  maxLength: 4,
                  isObscure: true, 
                ),
                const SizedBox(height: 5),
                const Text("يستخدم هذا الرمز للدخول في حالة الطوارئ.", style: TextStyle(fontSize: 12, color: Colors.grey)),
              ]),

              const SizedBox(height: 40),

              // === زر الحفظ ===
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2C3E50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 3,
                  ),
                  onPressed: _saveAllSettings,
                  icon: const Icon(Icons.save, color: Colors.white),
                  label: const Text("حفظ التغييرات", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF2C3E50)),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF2C3E50))),
        ],
      ),
    );
  }

  Widget _buildCardContainer(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, IconData icon, {TextInputType inputType = TextInputType.text, int maxLines = 1, int? maxLength, bool isObscure = false}) {
    return TextField(
      controller: controller,
      keyboardType: inputType,
      maxLines: maxLines,
      maxLength: maxLength,
      obscureText: isObscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: Colors.blueGrey),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        counterText: "", 
      ),
    );
  }

  Future<void> _saveAllSettings() async {
    final db = Provider.of<AppDatabase>(context, listen: false);
    final settingsProvider = Provider.of<SettingsProvider>(context, listen: false);

    // التحقق من صحة الرمز
    if (_pinController.text.length != 4) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("⚠️ رمز المرور يجب أن يكون 4 أرقام!"), backgroundColor: Colors.red));
      return;
    }

    try {
      // تحديث قاعدة البيانات
      await (db.update(db.settings)..where((t) => t.id.equals(1))).write(
        SettingsCompanion(
          companyName: drift.Value(_nameController.text),
          currencySymbol: drift.Value(_currencyController.text),
          phone: drift.Value(_phoneController.text),
          address: drift.Value(_addressController.text),
          extraInfo: drift.Value(_infoController.text),
          pinCode: drift.Value(_pinController.text),
          // تحديث إعدادات الطباعة
          paperSize: drift.Value(_selectedPaperSize),
          showLogo: drift.Value(_showLogo),
          footerText: drift.Value(_footerController.text),
        ),
      );

      // تحديث البروفايدر ليعكس التغييرات فوراً في التطبيق
      await settingsProvider.loadSettings(db); 
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("✅ تم حفظ الإعدادات بنجاح"), backgroundColor: Colors.green));
        Navigator.pop(context); 
      }
    } catch (e) {
      if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ في الحفظ: $e"), backgroundColor: Colors.red));
      }
    }
  }
}