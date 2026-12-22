import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.child,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final Widget child;

  static const _destinations = [
    (icon: Icons.home_outlined, selectedIcon: Icons.home, label: 'Inicio'),
    (
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
      label: 'Catálogo',
    ),
    (icon: Icons.person_outline, selectedIcon: Icons.person, label: 'Cuenta'),
    (
      icon: Icons.admin_panel_settings_outlined,
      selectedIcon: Icons.admin_panel_settings,
      label: 'Administración',
    ),
    (
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      label: 'Ajustes',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final useRail = width >= 900;

    if (!useRail) {
      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          backgroundColor: context.palette.surface,
          indicatorColor: context.palette.accentSoft,
          destinations: [
            for (final destination in _destinations)
              NavigationDestination(
                icon: Icon(destination.icon),
                selectedIcon: Icon(destination.selectedIcon),
                label: destination.label,
              ),
          ],
        ),
      );
    }

    final extended = width >= 1220;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            extended: extended,
            minExtendedWidth: 210,
            backgroundColor: context.palette.surface,
            indicatorColor: context.palette.accentSoft,
            labelType: extended ? null : NavigationRailLabelType.all,
            leading: Padding(
              padding: EdgeInsets.fromLTRB(0, 12, 0, extended ? 20 : 8),
              child: extended
                  ? const _Wordmark()
                  : Icon(
                      Icons.play_circle_fill,
                      color: context.palette.accent,
                      size: 34,
                    ),
            ),
            destinations: [
              for (final destination in _destinations)
                NavigationRailDestination(
                  icon: Icon(destination.icon),
                  selectedIcon: Icon(destination.selectedIcon),
                  label: Text(destination.label),
                ),
            ],
          ),
          VerticalDivider(width: 1, color: context.palette.border),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'ANIME',
            style: TextStyle(
              color: context.palette.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
          TextSpan(
            text: 'DB',
            style: TextStyle(
              color: context.palette.accent,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}
