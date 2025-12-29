import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:drift/drift.dart' as drift;
import '../services/database.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> {
  @override
  Widget build(BuildContext context) {
    final db = Provider.of<AppDatabase>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("إدارة الموظفين والصلاحيات"),
        backgroundColor: Colors.indigo,
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.indigo,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => _showUserDialog(context, db, null),
      ),
      body: StreamBuilder<List<User>>(
        stream: db.select(db.users).watch(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          
          final users = snapshot.data!;
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (c, i) => const Divider(),
            itemBuilder: (context, index) {
              final user = users[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: _getRoleColor(user.role),
                  child: Icon(_getRoleIcon(user.role), color: Colors.white),
                ),
                title: Text(user.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text("الرتبة: ${_getRoleName(user.role)} | رمز الدخول: ${user.pin}"),
                trailing: user.role == 'admin' ? null : IconButton( // لا يمكن حذف المدير
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () => _deleteUser(db, user),
                ),
                onTap: () => _showUserDialog(context, db, user),
              );
            },
          );
        },
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role) {
      case 'admin': return Colors.red;
      case 'cashier': return Colors.green;
      case 'inventory': return Colors.orange;
      default: return Colors.grey;
    }
  }

  IconData _getRoleIcon(String role) {
    switch (role) {
      case 'admin': return Icons.admin_panel_settings;
      case 'cashier': return Icons.point_of_sale;
      case 'inventory': return Icons.inventory;
      default: return Icons.person;
    }
  }

  String _getRoleName(String role) {
    switch (role) {
      case 'admin': return 'مدير كامل الصلاحيات';
      case 'cashier': return 'كاشير (مبيعات فقط)';
      case 'inventory': return 'أمين مخزن (مشتريات وجرد)';
      default: return role;
    }
  }

  void _showUserDialog(BuildContext context, AppDatabase db, User? user) {
    final nameCtrl = TextEditingController(text: user?.name);
    final pinCtrl = TextEditingController(text: user?.pin);
    String role = user?.role ?? 'cashier';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(user == null ? "موظف جديد" : "تعديل بيانات"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "اسم الموظف", prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl, 
                keyboardType: TextInputType.number, 
                decoration: const InputDecoration(labelText: "رمز الدخول (PIN)", prefixIcon: Icon(Icons.lock))
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: role,
                decoration: const InputDecoration(labelText: "الصلاحية", border: OutlineInputBorder()),
                items: const [
                  DropdownMenuItem(value: 'admin', child: Text("مدير النظام")),
                  DropdownMenuItem(value: 'cashier', child: Text("كاشير (نقطة بيع)")),
                  DropdownMenuItem(value: 'inventory', child: Text("أمين مخزن")),
                ],
                onChanged: (val) => setState(() => role = val!),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.isNotEmpty && pinCtrl.text.isNotEmpty) {
                  try {
                    if (user == null) {
                      await db.into(db.users).insert(UsersCompanion(
                        name: drift.Value(nameCtrl.text),
                        pin: drift.Value(pinCtrl.text),
                        role: drift.Value(role),
                      ));
                    } else {
                      await (db.update(db.users)..where((t) => t.id.equals(user.id))).write(UsersCompanion(
                        name: drift.Value(nameCtrl.text),
                        pin: drift.Value(pinCtrl.text),
                        role: drift.Value(role),
                      ));
                    }
                    Navigator.pop(ctx);
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("خطأ: قد يكون رمز PIN مستخدماً بالفعل")));
                  }
                }
              },
              child: const Text("حفظ"),
            ),
          ],
        ),
      ),
    );
  }

  void _deleteUser(AppDatabase db, User user) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text("تأكيد الحذف"),
        content: Text("هل تريد حذف الموظف ${user.name}؟"),
        actions: [
          TextButton(onPressed: ()=>Navigator.pop(c), child: const Text("لا")),
          TextButton(onPressed: () {
            (db.delete(db.users)..where((t) => t.id.equals(user.id))).go();
            Navigator.pop(c);
          }, child: const Text("نعم", style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }
}