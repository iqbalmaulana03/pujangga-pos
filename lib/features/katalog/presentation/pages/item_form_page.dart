import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/catalog_theme.dart';
import '../controllers/katalog_controller.dart';
import 'catalog_item_form.dart';

class ItemFormPage extends ConsumerWidget {
  const ItemFormPage({super.key, required this.itemId});

  final String itemId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(catalogItemProvider(itemId))
        .when(
          skipLoadingOnReload: true,
          data: (item) => item == null
              ? _status(context, const Text('Item tidak ditemukan.'))
              : CatalogItemForm(key: ValueKey(itemId), item: item),
          loading: () => _status(context, const CircularProgressIndicator()),
          error: (error, stackTrace) => _status(
            context,
            Text(error.toString(), textAlign: TextAlign.center),
          ),
        );
  }

  Widget _status(BuildContext context, Widget content) {
    return Theme(
      data: CatalogTheme.listTheme(context),
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit Item')),
        body: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: content),
        ),
      ),
    );
  }
}
