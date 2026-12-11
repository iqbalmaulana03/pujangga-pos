import 'business_logo.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../app/theme/catalog_theme.dart';
import '../../core/services/app_startup_service.dart';
import '../../features/beranda/presentation/beranda_style.dart';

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
    final usesOutlineIcons = isHome;
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        selectedIcon: Icon(isHome ? Icons.home_outlined : Icons.home),
        label: 'Beranda',
      ),
      NavigationDestination(
        icon: Icon(
          usesOutlineIcons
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
          usesOutlineIcons
              ? Icons.inventory_2_outlined
              : Icons.warehouse_outlined,
        ),
        selectedIcon: const Icon(Icons.warehouse),
        label: 'Stok',
      ),
      const NavigationDestination(
        icon: Icon(Icons.bar_chart_outlined),
        selectedIcon: Icon(Icons.bar_chart),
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
      height: isHome ? 64 : null,
      backgroundColor: isHome ? Colors.white : null,
      indicatorColor: isHome ? BerandaStyle.tint : null,
      selectedIndex: currentIndex,
      destinations: destinations,
      onDestinationSelected: selectDestination,
    );

    return Scaffold(
      backgroundColor: isHome ? BerandaStyle.background : null,
      appBar: isCatalog || isTransaction
          ? null
          : isHome
          ? _BerandaHeader(name: profile?.businessName, logoPath: logoPath)
          : AppBar(
              toolbarHeight: isStock ? 56 : 48,
              backgroundColor: isStock ? Colors.white : const Color(0xFFF8FAF8),
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: isStock ? true : null,
              titleSpacing: 16,
              leadingWidth: 48,
              leading: IconButton(
                icon: Icon(
                  Icons.menu,
                  color: isStock ? CatalogTheme.ink : const Color(0xFF0D5C56),
                ),
                tooltip: isStock ? 'Pengaturan' : null,
                onPressed: () {
                  context.push(AppRoutes.settings);
                },
              ),
              title: Text(
                'Pujangga-POS',
                style: TextStyle(
                  fontFamily: isStock ? 'Geist' : 'Inter',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isStock ? CatalogTheme.ink : const Color(0xFF0D5C56),
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: Tooltip(
                    message: 'Pengaturan',
                    child: GestureDetector(
                      onTap: () => context.push(AppRoutes.settings),
                      child: Container(
                        width: isStock ? 40 : 32,
                        height: isStock ? 40 : 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isStock ? CatalogTheme.iconBackground : null,
                          border: isStock
                              ? null
                              : Border.all(color: const Color(0xFFBEC9C6)),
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
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: isStock
                      ? CatalogTheme.divider
                      : const Color(0xFFBEC9C6),
                ),
              ),
            ),
      body: navigationShell,
      bottomNavigationBar: isHome
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: BerandaStyle.line)),
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  iconTheme: WidgetStateProperty.resolveWith(
                    (states) => IconThemeData(
                      size: 21,
                      color: states.contains(WidgetState.selected)
                          ? BerandaStyle.primary
                          : BerandaStyle.muted,
                    ),
                  ),
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: states.contains(WidgetState.selected)
                          ? BerandaStyle.primary
                          : BerandaStyle.muted,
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
              icon: Icon(_isStock ? Icons.bar_chart : Icons.bar_chart_outlined),
              label: 'Laporan',
            ),
          ],
        ),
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

class _BerandaHeader extends StatelessWidget implements PreferredSizeWidget {
  const _BerandaHeader({required this.name, required this.logoPath});

  final String? name;
  final String? logoPath;

  @override
  Size get preferredSize => const Size.fromHeight(61);

  static const _logoPlaceholder = Center(
    child: Icon(
      Icons.storefront_outlined,
      size: 20,
      color: BerandaStyle.primary,
    ),
  );

  @override
  Widget build(BuildContext context) => AppBar(
    automaticallyImplyLeading: false,
    toolbarHeight: 60,
    titleSpacing: 16,
    backgroundColor: BerandaStyle.background,
    elevation: 0,
    scrolledUnderElevation: 0,
    title: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: BerandaStyle.tint,
            borderRadius: BorderRadius.circular(10),
          ),
          child: (logoPath?.isEmpty ?? true)
              ? _logoPlaceholder
              : BusinessLogo(
                  path: logoPath,
                  onError: (_, _, _) => _logoPlaceholder,
                ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name ?? 'Pujangga-POS',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              color: BerandaStyle.ink,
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
            foregroundColor: BerandaStyle.ink,
            backgroundColor: Colors.white,
            side: const BorderSide(color: BerandaStyle.line),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => context.push(AppRoutes.settings),
        ),
      ),
    ],
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(height: 1, color: BerandaStyle.line),
    ),
  );
}
