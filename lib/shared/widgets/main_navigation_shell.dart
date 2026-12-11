import 'business_logo.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../app/theme/catalog_theme.dart';
import '../../core/services/app_startup_service.dart';

class MainNavigationShell extends ConsumerWidget {
  const MainNavigationShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final isCatalog = currentIndex == 1;
    final destinations = isCatalog
        ? _catalogDestinations
        : const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2),
              label: 'Katalog',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale),
              label: 'Transaksi',
            ),
            NavigationDestination(
              icon: Icon(Icons.warehouse_outlined),
              selectedIcon: Icon(Icons.warehouse),
              label: 'Stok',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart),
              label: 'Laporan',
            ),
          ];

    final profileAsync = ref.watch(businessProfileProvider);
    final logoPath = profileAsync.asData?.value?.logoPath;

    final navigationBar = NavigationBar(
      selectedIndex: currentIndex,
      destinations: destinations,
      onDestinationSelected: (index) => navigationShell.goBranch(
        index,
        initialLocation: index == currentIndex,
      ),
    );

    return Scaffold(
      appBar: isCatalog
          ? null
          : AppBar(
              toolbarHeight: 48,
              backgroundColor: const Color(0xFFF8FAF8),
              elevation: 0,
              scrolledUnderElevation: 0,
              titleSpacing: 16,
              leadingWidth: 48,
              leading: IconButton(
                icon: const Icon(Icons.menu, color: Color(0xFF0D5C56)),
                onPressed: () {
                  context.push(AppRoutes.settings);
                },
              ),
              title: const Text(
                'Pujangga-POS',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0D5C56),
                ),
              ),
              actions: [
                if (currentIndex == 0 || currentIndex == 2)
                  IconButton(
                    icon: const Icon(
                      Icons.receipt_long_outlined,
                      color: Color(0xFF0D5C56),
                    ),
                    tooltip: 'Riwayat Transaksi',
                    onPressed: () => context.push(AppRoutes.history),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Tooltip(
                    message: 'Pengaturan',
                    child: GestureDetector(
                      onTap: () => context.push(AppRoutes.settings),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFBEC9C6)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: BusinessLogo(path: logoPath, iconSize: 18),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFBEC9C6),
                ),
              ),
            ),
      body: navigationShell,
      bottomNavigationBar: isCatalog
          ? _CatalogNavigationStyle(child: navigationBar)
          : navigationBar,
    );
  }

  static const _catalogDestinations = [
    NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Beranda'),
    NavigationDestination(
      icon: _CatalogNavigationIcon(Icons.grid_view_outlined),
      label: 'Katalog',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_long_outlined),
      label: 'Transaksi',
    ),
    NavigationDestination(
      icon: Icon(Icons.inventory_2_outlined),
      label: 'Stok',
    ),
    NavigationDestination(
      icon: Icon(Icons.bar_chart_outlined),
      label: 'Laporan',
    ),
  ];
}

class _CatalogNavigationStyle extends StatelessWidget {
  const _CatalogNavigationStyle({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      border: Border(top: BorderSide(color: CatalogTheme.divider)),
    ),
    child: Padding(
      padding: const EdgeInsets.only(top: 1),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 63,
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Colors.transparent,
          labelPadding: const EdgeInsets.symmetric(horizontal: 1),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              size: 20,
              color: states.contains(WidgetState.selected)
                  ? CatalogTheme.accent
                  : CatalogTheme.secondary,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontFamily: 'Geist',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: states.contains(WidgetState.selected)
                  ? CatalogTheme.accent
                  : CatalogTheme.secondary,
            ),
          ),
        ),
        child: child,
      ),
    ),
  );
}

class _CatalogNavigationIcon extends StatelessWidget {
  const _CatalogNavigationIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 25,
    decoration: BoxDecoration(
      color: CatalogTheme.selection,
      borderRadius: BorderRadius.circular(10),
    ),
    alignment: Alignment.center,
    child: Icon(icon),
  );
}
