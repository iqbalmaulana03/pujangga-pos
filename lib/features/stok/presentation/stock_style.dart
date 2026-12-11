import 'package:flutter/material.dart';

import '../../../app/theme/catalog_theme.dart';
import '../../../core/utils/quantity_formatter.dart';
import '../domain/entities/stock_item.dart';

class StockStyle {
  StockStyle._();

  static const background = CatalogTheme.background;
  static const ink = CatalogTheme.ink;
  static const secondary = CatalogTheme.secondary;
  static const primary = CatalogTheme.accent;
  static const selection = CatalogTheme.selection;
  static const line = CatalogTheme.divider;
  static const radius = BorderRadius.all(Radius.circular(12));
  static const numbers = [FontFeature.tabularFigures()];
  static const secondaryText = TextStyle(
    color: secondary,
    fontFamily: 'Geist',
    fontSize: 12,
  );
  static const title = TextStyle(
    color: ink,
    fontFamily: 'Geist',
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static final panel = BoxDecoration(
    color: Colors.white,
    border: Border.all(color: line),
    borderRadius: radius,
  );
}

enum StockLevel {
  available(
    'Tersedia',
    CatalogTheme.availableBackground,
    CatalogTheme.availableText,
  ),
  low('Stok Menipis', Color(0xFFFFF1D7), Color(0xFF844406)),
  empty('Stok Habis', Color(0xFFFDE9E8), Color(0xFF962A36));

  const StockLevel(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;

  static StockLevel of(StockItem item) {
    if (item.currentStock <= 0) return empty;
    return item.isLowStock ? low : available;
  }
}

class StockBadge extends StatelessWidget {
  const StockBadge({
    required this.label,
    required this.background,
    required this.foreground,
    super.key,
  });

  StockBadge.level(StockLevel level, {Key? key})
    : this(
        key: key,
        label: level.label,
        background: level.background,
        foreground: level.foreground,
      );

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          fontFamily: 'Geist',
        ),
      ),
    ),
  );
}

String stockUnitLabel(String? unitLabel) {
  final unit = unitLabel?.trim();
  return unit == null || unit.isEmpty ? 'pcs' : unit;
}

String stockQuantityWithUnit(double quantity, String? unitLabel) =>
    '${QuantityFormatter.format(quantity)} ${stockUnitLabel(unitLabel)}';

String stockItemMetadata(StockItem item) {
  final sku = item.sku?.trim();
  return sku == null || sku.isEmpty ? item.category : '${item.category} • $sku';
}
