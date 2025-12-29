import 'package:flutter/material.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';

class SettingsProvider with ChangeNotifier {
  // === 1. إعدادات الشركة (Company Settings) ===
  
  // الحالة المبدئية: يجب تهيئة جميع الحقول بما في ذلك الجديدة لتجنب الأخطاء
  Setting _settings = const Setting(
    id: 1, 
    companyName: "جار التحميل...", 
    currencySymbol: "", 
    phone: "", 
    address: "", 
    extraInfo: "",
    pinCode: "0000",
    // === إعدادات الطباعة الجديدة ===
    paperSize: "80mm",
    showLogo: true,
    footerText: "شكراً لزيارتكم"
  );
  
  // الوصول للكائن الكامل
  Setting get settings => _settings;

  // دوال وصول سريعة (Getters) - بيانات الشركة
  String get companyName => _settings.companyName;
  String get currency => _settings.currencySymbol;
  String get phone => _settings.phone ?? "";     
  String get address => _settings.address ?? ""; 
  String get extraInfo => _settings.extraInfo ?? "";
  String get pinCode => _settings.pinCode;

  // دوال وصول سريعة (Getters) - إعدادات الطباعة
  String get paperSize => _settings.paperSize;
  bool get showLogo => _settings.showLogo;
  String get footerText => _settings.footerText;

  // === 2. إدارة المستخدم والصلاحيات (User & Permissions) ===
  
  User? _currentUser;

  User? get currentUser => _currentUser;

  // هل المستخدم الحالي مدير؟ (يملك كل الصلاحيات)
  bool get isAdmin => _currentUser?.role == 'admin';
  
  // هل المستخدم كاشير؟
  bool get isCashier => _currentUser?.role == 'cashier';
  
  // هل المستخدم أمين مخزن؟
  bool get isInventory => _currentUser?.role == 'inventory';

  // === 3. دوال العمليات (Functions) ===

  // دالة تسجيل دخول المستخدم وحفظه في الذاكرة
  void setCurrentUser(User user) {
    _currentUser = user;
    notifyListeners(); // تحديث الواجهات لإظهار/إخفاء الأزرار
  }

  // دالة تسجيل الخروج
  void logout() {
    _currentUser = null;
    notifyListeners();
  }

  // دالة تحميل الإعدادات من قاعدة البيانات
  Future<void> loadSettings(AppDatabase db) async {
    try {
      final data = await db.select(db.settings).getSingleOrNull();
      
      if (data != null) {
        _settings = data;
        notifyListeners();
      } else {
        // إذا لم توجد إعدادات (أول مرة)، نقوم بإنشاء إعدادات افتراضية
        await db.into(db.settings).insert(const SettingsCompanion(
          id: drift.Value(1),
          companyName: drift.Value("منظومة الغرياني"),
          currencySymbol: drift.Value("د.إ"),
          pinCode: drift.Value("0000"),
          paperSize: drift.Value("80mm"),
          showLogo: drift.Value(true),
          footerText: drift.Value("شكراً لزيارتكم"),
        ));
        
        // إعادة التحميل بعد الإنشاء
        _settings = await db.select(db.settings).getSingle();
        notifyListeners();
      }
    } catch (e) {
      debugPrint("Error loading settings: $e");
    }
  }

  // دالة تحديث الإعدادات
  Future<void> updateSettings(AppDatabase db, SettingsCompanion newSettings) async {
    // تحديث الصف الذي يحمل id = 1
    await (db.update(db.settings)..where((t) => t.id.equals(1))).write(newSettings);
    // إعادة تحميل البيانات لتحديث الواجهات
    await loadSettings(db);
  }
  
  // دالة للتحقق من صحة الرمز السري الرئيسي (للطوارئ أو المدير العام)
  bool checkPin(String inputPin) {
    return inputPin == _settings.pinCode;
  }
}