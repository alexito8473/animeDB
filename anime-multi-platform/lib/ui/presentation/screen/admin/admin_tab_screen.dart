import 'package:anime_multi_platform/app/admin/admin_controller.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_login_screen.dart';
import 'package:anime_multi_platform/ui/presentation/screen/admin/admin_panel_screen.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class AdminTabScreen extends StatelessWidget {
  const AdminTabScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminController>();
    return admin.isAuthenticated
        ? const AdminPanelScreen()
        : const AdminLoginScreen();
  }
}
