import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/common/widgets/app_search_field.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../catalog/controller/catalog_cotroller.dart';
import '../../catalog/model/catalog_model.dart';

/// Bottom sheet listing catalog products of one [category] with photos and
/// a search box. Pops with the chosen [CatalogModel].
class ProductPickerSheet extends ConsumerStatefulWidget {
  const ProductPickerSheet({super.key, required this.category, this.currentId});

  final ProductCategory category;

  /// The product being replaced, marked in the list.
  final String? currentId;

  static Future<CatalogModel?> show(
    BuildContext context, {
    required ProductCategory category,
    String? currentId,
  }) {
    return showModalBottomSheet<CatalogModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundWarm,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: ProductPickerSheet(category: category, currentId: currentId),
      ),
    );
  }

  @override
  ConsumerState<ProductPickerSheet> createState() => _ProductPickerSheetState();
}

class _ProductPickerSheetState extends ConsumerState<ProductPickerSheet> {
  String _query = '';

  bool _matches(CatalogModel p) {
    if (p.category != widget.category) return false;
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return p.name.toLowerCase().contains(q) ||
        p.sku.toLowerCase().contains(q) ||
        p.finish.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final catalogs = ref.watch(catalogProvider.select((s) => s.catalogs)) ?? [];
    final isLoading = ref.watch(catalogProvider.select((s) => s.isLoading));
    final hasMore = ref.watch(catalogProvider.select((s) => s.hasMore));
    final isLoadingMore = ref.watch(
      catalogProvider.select((s) => s.isLoadingMore),
    );

    // Pull in the remaining pages so search covers the whole catalog.
    if (catalogs.isNotEmpty && hasMore && !isLoading && !isLoadingMore) {
      Future.microtask(() {
        if (mounted) ref.read(catalogProvider.notifier).loadMore();
      });
    }

    final items = catalogs.where(_matches).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Replace with a ${widget.category.label.toLowerCase()} cabinet',
            style: AppTextStyles.listTitle,
          ),
          const SizedBox(height: 12),
          AppSearchField(
            hint: 'Search products, SKU or finish...',
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: isLoading && catalogs.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? Center(
                    child: Text(
                      isLoadingMore
                          ? 'Searching the rest of the catalog...'
                          : 'No matching products',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _PickerRow(
                      product: items[i],
                      isCurrent: items[i].id == widget.currentId,
                      onTap: () => Navigator.of(context).pop(items[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.product,
    required this.isCurrent,
    required this.onTap,
  });

  final CatalogModel product;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = product.imageUrl;
    final placeholder = Container(
      width: 64,
      height: 64,
      color: AppColors.surfaceImage,
      child: const Icon(Icons.image_outlined, color: AppColors.textMuted),
    );
    return Material(
      color: isCurrent
          ? AppColors.surfaceOptionSelected
          : AppColors.surfaceOption,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isCurrent ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: url == null
                    ? placeholder
                    : Image.network(
                        url,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        cacheWidth: 192,
                        errorBuilder: (context, error, stack) => placeholder,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: AppTextStyles.inputLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${product.sku} · ${product.finish}',
                      style: AppTextStyles.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      isCurrent ? 'Current cabinet' : product.dimensions,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '\$${product.price.toStringAsFixed(0)}',
                style: AppTextStyles.inputLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
