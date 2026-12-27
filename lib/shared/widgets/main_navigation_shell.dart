import 'business_logo.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/catalog_theme.dart';
import '../../core/services/app_startup_service.dart';
import '../../features/beranda/presentation/beranda_style.dart';
import '../../features/laporan/presentation/laporan_style.dart';

class MainNavigationShell extends ConsumerWidget {
  const MainNavigationShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final isHome = currentIndex == 0;
    final isCatalog = currentIndex == 1;
    final isTransaction = currentIndex == 2;
    final isStock = currentIndex == 3;
    final isReport = currentIndex == 4;
    final usesOutlineIcons = isHome || isReport;
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final reportStyle = LaporanStyle.of(context);
    final bar = _navigationColors(context, currentIndex);
    final header = isReport
        ? reportStyle.background
        : dark
        ? theme.scaffoldBackgroundColor
        : BerandaStyle.background;
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: Icon(isHome ? Icons.home_outlined : Icons.home),
        label: 'Beranda',
      ),
      NavigationDestination(
        icon: Icon(
          isReport
              ? Icons.inventory_2_outlined
              : usesOutlineIcons
              ? Icons.grid_view_outlined
              : Icons.inventory_2_outlined,
        ),
        selectedIcon: const Icon(Icons.inventory_2),
        label: 'Katalog',
      ),
      NavigationDestination(
        icon: Icon(
          usesOutlineIcons
              ? Icons.receipt_long_outlined
              : Icons.point_of_sale_outlined,
        ),
        selectedIcon: const Icon(Icons.point_of_sale),
        label: 'Transaksi',
      ),
      NavigationDestination(
        icon: Icon(
          isHome ? Icons.inventory_2_outlined : Icons.warehouse_outlined,
        ),
        selectedIcon: const Icon(Icons.warehouse),
        label: 'Stok',
      ),
      NavigationDestination(
        icon: Icon(
          isReport ? Icons.insert_chart_outlined : Icons.bar_chart_outlined,
        ),
        selectedIcon: Icon(
          isReport ? Icons.insert_chart_outlined : Icons.bar_chart,
        ),
        label: 'Laporan',
      ),
    ];

    final profileAsync = ref.watch(businessProfileProvider);
    final profile = profileAsync.value;
    final logoPath = profile?.logoPath;

    void selectDestination(int index) {
      navigationShell.goBranch(index, initialLocation: index == currentIndex);
    }

    final navigation = NavigationBar(
      height: isHome || isReport ? 64 : null,
      backgroundColor: bar.surface,
      indicatorColor: bar.selection,
      selectedIndex: currentIndex,
      destinations: destinations,
      onDestinationSelected: selectDestination,
    );

    return Scaffold(
      backgroundColor: isHome || isReport ? header : null,
      appBar: isCatalog || isTransaction
          ? null
          : isHome || isStock
          ? _BerandaHeader(name: profile?.businessName, logoPath: logoPath)
          : AppBar(
              automaticallyImplyLeading: false,
              toolbarHeight: 44,
              titleSpacing: 16,
              backgroundColor: header,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: Text(
                'Laporan',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: reportStyle.ink,
                ),
              ),
            ),
      body: navigationShell,
      bottomNavigationBar: isHome || isReport
          ? DecoratedBox(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: bar.divider)),
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  iconTheme: WidgetStateProperty.resolveWith(
                    (states) => IconThemeData(
                      size: 21,
                      color: states.contains(WidgetState.selected)
                          ? bar.active
                          : bar.inactive,
                    ),
                  ),
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: states.contains(WidgetState.selected)
                          ? bar.active
                          : bar.inactive,
                    ),
                  ),
                ),
                child: navigation,
              ),
            )
          : isCatalog || isTransaction || isStock
          ? CatalogNavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: selectDestination,
            )
          : navigation,
    );
  }
}

({Color surface, Color active, Color inactive, Color selection, Color divider})
_navigationColors(BuildContext context, int index) {
  if (index == 4) {
    final reportStyle = LaporanStyle.of(context);
    return (
      surface: reportStyle.surface,
      active: reportStyle.accent,
      inactive: reportStyle.secondary,
      selection: reportStyle.selection,
      divider: reportStyle.isDark ? reportStyle.divider : reportStyle.outline,
    );
  }
  if (Theme.of(context).brightness == Brightness.dark) {
    // History embeds this bar in a CatalogTheme with light surface overrides.
    final colors = AppTheme.darkScheme;
    return (
      surface: colors.surface,
      active: colors.primary,
      inactive: colors.onSurfaceVariant,
      selection: colors.secondaryContainer,
      divider: colors.outlineVariant,
    );
  }
  return switch (index) {
    0 => (
      surface: Colors.white,
      active: BerandaStyle.primary,
      inactive: BerandaStyle.muted,
      selection: BerandaStyle.tint,
      divider: BerandaStyle.line,
    ),
    _ => (
      surface: Colors.white,
      active: CatalogTheme.accent,
      inactive: CatalogTheme.secondary,
      selection: CatalogTheme.selection,
      divider: CatalogTheme.divider,
    ),
  };
}

class CatalogNavigationBar extends StatelessWidget {
  const CatalogNavigationBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  bool get _isStock => selectedIndex == 3;

  @override
  Widget build(BuildContext context) {
    final bar = _navigationColors(context, selectedIndex);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: bar.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 1),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            height: 63,
            elevation: 0,
            backgroundColor: bar.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: Colors.transparent,
            labelPadding: const EdgeInsets.symmetric(horizontal: 1),
            iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(
                size: 20,
                color: states.contains(WidgetState.selected)
                    ? bar.active
                    : bar.inactive,
              ),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontFamily: 'Geist',
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: states.contains(WidgetState.selected)
                    ? bar.active
                    : bar.inactive,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            destinations: [
              NavigationDestination(
                icon: Icon(_isStock ? Icons.home : Icons.home_outlined),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(
                  _isStock ? Icons.inventory_2 : Icons.grid_view_outlined,
                ),
                selectedIcon: const _CatalogNavigationIcon(
                  Icons.grid_view_outlined,
                ),
                label: 'Katalog',
              ),
              NavigationDestination(
                icon: Icon(
                  _isStock ? Icons.receipt_long : Icons.receipt_long_outlined,
                ),
                selectedIcon: const _CatalogNavigationIcon(
                  Icons.receipt_long_outlined,
                ),
                label: 'Transaksi',
              ),
              NavigationDestination(
                icon: Icon(
                  _isStock
                      ? Icons.warehouse_outlined
                      : Icons.inventory_2_outlined,
                ),
                selectedIcon: _isStock
                    ? const _CatalogNavigationIcon(Icons.warehouse)
                    : null,
                label: 'Stok',
              ),
              NavigationDestination(
                icon: Icon(
                  _isStock ? Icons.bar_chart : Icons.bar_chart_outlined,
                ),
                label: 'Laporan',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogNavigationIcon extends StatelessWidget {
  const _CatalogNavigationIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 25,
    decoration: BoxDecoration(
      color: _navigationColors(context, 1).selection,
      borderRadius: BorderRadius.circular(10),
    ),
    alignment: Alignment.center,
    child: Icon(icon),
  );
}

class _BerandaHeader extends StatelessWidget implements PreferredSizeWidget {
  const _BerandaHeader({required this.name, required this.logoPath});

  final String? name;
  final String? logoPath;

  @override
  Size get preferredSize => const Size.fromHeight(61);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final bar = _navigationColors(context, 0);
    final ink = dark ? theme.colorScheme.onSurface : BerandaStyle.ink;
    final logoPlaceholder = Center(
      child: Icon(Icons.storefront_outlined, size: 20, color: bar.active),
    );
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 60,
      titleSpacing: 16,
      backgroundColor: dark
          ? theme.scaffoldBackgroundColor
          : BerandaStyle.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: bar.selection,
              borderRadius: BorderRadius.circular(10),
            ),
            child: (logoPath?.isEmpty ?? true)
                ? logoPlaceholder
                : BusinessLogo(
                    path: logoPath,
                    onError: (_, _, _) => logoPlaceholder,
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name ?? 'Pujangga-POS',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Geist',
                color: ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: IconButton.outlined(
            tooltip: 'Pengaturan',
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              foregroundColor: ink,
              backgroundColor: bar.surface,
              side: BorderSide(color: bar.divider),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: bar.divider),
      ),
    );
  }
}
