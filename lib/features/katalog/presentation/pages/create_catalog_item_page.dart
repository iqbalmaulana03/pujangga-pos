import 'package:flutter/widgets.dart';

import 'catalog_item_form.dart';

export 'catalog_item_form.dart' show CreatedCatalogItemType;

class CreateCatalogItemPage extends StatelessWidget {
  const CreateCatalogItemPage({super.key});

  @override
  Widget build(BuildContext context) => const CatalogItemForm();
}
