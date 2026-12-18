import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/merchant_offer_item.dart';
import '../providers/merchant_provider.dart';
import 'widgets/offer_image_field.dart';

class ManageOffersScreen extends StatefulWidget {
  const ManageOffersScreen({
    super.key,
    required this.onCreateNewOffer,
    this.activeOffersRequest = 0,
  });

  final VoidCallback onCreateNewOffer;
  final int activeOffersRequest;

  @override
  State<ManageOffersScreen> createState() => _ManageOffersScreenState();
}

class _ManageOffersScreenState extends State<ManageOffersScreen>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 3, vsync: this);

  @override
  void didUpdateWidget(covariant ManageOffersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeOffersRequest != oldWidget.activeOffersRequest) {
      _tabs.index = 1;
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete(MerchantOfferItem offer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف العرض'),
        content:
            Text('هل تريد حذف «${offer.title}»؟ سيتوقف استخدام كوبون العرض.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف العرض'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final merchant = context.read<MerchantProvider>();
    final success = await merchant.deleteOffer(offer.id);
    if (mounted)
      _notice(success
          ? 'تم حذف العرض.'
          : merchant.errorMessage ?? 'تعذر حذف العرض.');
  }

  Future<void> _edit(MerchantOfferItem offer) async {
    final title = TextEditingController(text: offer.title);
    final description = TextEditingController(text: offer.description);
    final terms = TextEditingController(text: offer.terms);
    final badge = TextEditingController(text: offer.discountBadge);
    final key = GlobalKey<FormState>();
    var category = offer.category;
    final categories = {
      'المطاعم',
      'الملابس',
      'الإلكترونيات',
      'الجمال',
      'الرياضة',
      'أطفال',
      'سفر',
      'الترفيه',
      'الصحة',
      'سيارات'
    };
    if (category.isEmpty) category = categories.first;
    categories.add(category);
    XFile? image;
    bool saving = false;
    String? error;
    final merchant = context.read<MerchantProvider>();

    final route = ModalBottomSheetRoute<void>(
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (page) => StatefulBuilder(
        builder: (context, setModalState) {
          final theme = Theme.of(context);
          return Padding(
            padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Form(
                    key: key,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('تعديل العرض', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 12),
                        OfferImageField(
                            existingUrl: offer.imageUrl,
                            enabled: !saving,
                            onChanged: (value) => image = value),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: title,
                          decoration:
                              const InputDecoration(labelText: 'عنوان العرض'),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                                  ? 'أدخل عنوان العرض.'
                                  : null,
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration:
                              const InputDecoration(labelText: 'التصنيف'),
                          items: categories
                              .map((item) => DropdownMenuItem(
                                  value: item, child: Text(item)))
                              .toList(),
                          onChanged: saving
                              ? null
                              : (value) => setModalState(
                                  () => category = value ?? category),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                            controller: badge,
                            decoration:
                                const InputDecoration(labelText: 'شارة الخصم')),
                        const SizedBox(height: 10),
                        TextFormField(
                            controller: description,
                            maxLines: 3,
                            decoration: const InputDecoration(
                                labelText: 'تفاصيل العرض')),
                        const SizedBox(height: 10),
                        TextFormField(
                            controller: terms,
                            maxLines: 2,
                            decoration:
                                const InputDecoration(labelText: 'الشروط')),
                        const SizedBox(height: 12),
                        if (error != null) ...[
                          Text(error!,
                              style: TextStyle(color: theme.colorScheme.error)),
                          const SizedBox(height: 8),
                        ],
                        FilledButton(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (!(key.currentState?.validate() ?? false))
                                    return;
                                  setModalState(() {
                                    saving = true;
                                    error = null;
                                  });
                                  final success = await merchant.updateOffer(
                                    offer.id,
                                    {
                                      'title': title.text.trim(),
                                      'category': category,
                                      'discount_badge':
                                          badge.text.trim().isEmpty
                                              ? 'عرض خاص'
                                              : badge.text.trim(),
                                      'description': description.text.trim(),
                                      'terms': terms.text.trim(),
                                    },
                                    image: image,
                                  );
                                  if (!page.mounted) return;
                                  if (success) {
                                    Navigator.pop(page);
                                    if (mounted)
                                      _notice('تم حفظ تعديلات العرض.');
                                  } else {
                                    setModalState(() {
                                      saving = false;
                                      error = merchant.errorMessage ??
                                          'تعذر حفظ التعديلات.';
                                    });
                                  }
                                },
                          child: Text(saving ? 'جارٍ الحفظ' : 'حفظ التعديلات'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    await Navigator.of(context).push(route);
    await route.completed;
    title.dispose();
    description.dispose();
    terms.dispose();
    badge.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final merchant = context.watch<MerchantProvider>();
    final offers = merchant.merchantOffers;
    final active = offers.where((offer) => offer.status == 'active').toList();
    final claims = offers.fold(0, (count, offer) => count + offer.claimedCount);
    final redemptions =
        offers.fold(0, (count, offer) => count + offer.redemptionsCount);
    final other = offers.where((offer) => offer.status != 'active').toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة العروض'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'جميع العروض'),
            Tab(text: 'النشطة'),
            Tab(text: 'المتوقفة'),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text('العروض: ${offers.length}'),
                    Text('المحجوزة: $claims'),
                    Text('المستخدمة: $redemptions'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _offerList(offers, merchant),
                    _offerList(active, merchant),
                    _offerList(other, merchant),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: widget.onCreateNewOffer,
        icon: const Icon(Icons.add),
        label: const Text('إطلاق عرض'),
      ),
    );
  }

  Widget _offerList(List<MerchantOfferItem> offers, MerchantProvider merchant) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: merchant.fetchMerchantOffers,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 88),
        itemCount: offers.isEmpty ? 1 : offers.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (offers.isEmpty) {
            return const Card(
              child: ListTile(
                leading: Icon(Icons.campaign_outlined),
                title: Text('لا توجد عروض في هذا التبويب.'),
              ),
            );
          }
          final offer = offers[index];
          final active = offer.status == 'active';
          final busy = merchant.isUpdatingOffer(offer.id);
          final status =
              active ? 'نشط' : (offer.status == 'expired' ? 'منتهي' : 'متوقف');
          final image = offer.imageUrl;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox.square(
                          dimension: 54,
                          child: image == null || image.isEmpty
                              ? ColoredBox(
                                  color: colors.primaryContainer,
                                  child: Icon(Icons.local_offer_outlined,
                                      color: colors.primary),
                                )
                              : Image.network(image,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.local_offer_outlined)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(offer.title,
                                style: theme.textTheme.titleMedium),
                            Text(offer.category,
                                style:
                                    TextStyle(color: colors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      Chip(
                          label: Text(status),
                          backgroundColor:
                              active ? colors.primaryContainer : null),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 18,
                    runSpacing: 6,
                    children: [
                      Text(offer.discountBadge,
                          style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.w700)),
                      Text('المحجوزة: ${offer.claimedCount}'),
                      Text('المستخدمة: ${offer.redemptionsCount}'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(),
                  Wrap(
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        label: active ? 'إيقاف العرض' : 'تفعيل العرض',
                        child: Switch(
                          value: active,
                          onChanged: busy || offer.status == 'expired'
                              ? null
                              : (_) async {
                                  final success =
                                      await merchant.toggleOfferStatus(offer);
                                  if (mounted && !success)
                                    _notice(merchant.errorMessage ??
                                        'تعذر تغيير حالة العرض.');
                                },
                        ),
                      ),
                      TextButton.icon(
                        onPressed: busy ? null : () => _edit(offer),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('تعديل'),
                      ),
                      IconButton(
                        tooltip: 'حذف العرض',
                        onPressed: busy ? null : () => _delete(offer),
                        icon: Icon(Icons.delete_outline, color: colors.error),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
