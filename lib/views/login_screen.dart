import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../services/database.dart'; // لاستخدام دوال الدخول
import 'dashboard_screen.dart'; 

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _pinController = TextEditingController();
  bool _isObscure = true;
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final db = Provider.of<AppDatabase>(context);

    return Scaffold(
      backgroundColor: const Color(0xFF2C3E50), // خلفية كحلية احترافية
      body: Center(
        child: SingleChildScrollView(
          child: Container(
            width: 400,
            padding: const EdgeInsets.all(40),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // الشعار
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F7FE),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: const Icon(Icons.storefront_rounded, size: 60, color: Color(0xFF2C3E50)),
                ),
                const SizedBox(height: 20),
                
                Text(
                  settingsProvider.companyName,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF2C3E50)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 5),
                const Text(
                  "تسجيل الدخول للنظام",
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                const SizedBox(height: 40),

                // حقل الرمز
                TextField(
                  controller: _pinController,
                  obscureText: _isObscure,
                  keyboardType: TextInputType.number,
                  maxLength: 6, // السماح برموز أطول (حتى 6 أرقام)
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    hintText: "••••",
                    hintStyle: const TextStyle(letterSpacing: 8, color: Colors.grey),
                    counterText: "",
                    filled: true,
                    fillColor: const Color(0xFFF4F7FE),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    suffixIcon: IconButton(
                      icon: Icon(_isObscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: Colors.grey),
                      onPressed: () => setState(() => _isObscure = !_isObscure),
                    ),
                  ),
                  onSubmitted: (_) => _attemptLogin(db, settingsProvider),
                ),
                
                const SizedBox(height: 30),

                // زر الدخول
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF27AE60),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                    ),
                    onPressed: _isLoading ? null : () => _attemptLogin(db, settingsProvider),
                    child: _isLoading 
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text("دخول", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ),
                ),
                
                const SizedBox(height: 20),
                const Text("الرمز الافتراضي للمدير: 0000", style: TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _attemptLogin(AppDatabase db, SettingsProvider settings) async {
    final pin = _pinController.text;
    if (pin.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      // 1. محاولة تسجيل الدخول عبر قاعدة البيانات (للموظفين)
      final user = await db.loginUser(pin);

      if (user != null) {
        // تم العثور على المستخدم
        if (mounted) {
          // [تحديث هام]: حفظ المستخدم وصلاحياته في الإعدادات
          settings.setCurrentUser(user);
          
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const DashboardScreen()),
          );
        }
      } else {
        // 2. محاولة الدخول بالرمز الرئيسي (Master PIN) من الإعدادات كاحتياط (للمدير)
        if (settings.checkPin(pin)) {
          if (mounted) {
            // تسجيل دخول كمدير عام (بدون مستخدم محدد، الصلاحية الافتراضية admin)
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const DashboardScreen()),
            );
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("⛔ رمز الدخول غير صحيح!"),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
              ),
            );
            _pinController.clear();
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("خطأ: $e")));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}