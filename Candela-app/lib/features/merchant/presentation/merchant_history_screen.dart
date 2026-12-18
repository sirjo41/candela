import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/utils/currency_formatter.dart';
import '../providers/merchant_provider.dart';

class MerchantHistoryScreen extends StatefulWidget {
  const MerchantHistoryScreen({super.key});

  @override
  State<MerchantHistoryScreen> createState() => _MerchantHistoryScreenState();
}

class _MerchantHistoryScreenState extends State<MerchantHistoryScreen> {
  final _search = TextEditingController();
  String _query = '';

  Future<void> _load() async {
    final merchant = context.read<MerchantProvider>();
    await Future.wait(
        [merchant.fetchRedemptionHistory(), merchant.fetchDashboardMetrics()]);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final provider = context.watch<MerchantProvider>();
    final summary = provider.historySummary;
    final all = provider.redemptionHistory.whereType<Map>().toList();
    final filtered = all.where((row) {
      const fields = [
        'customer_name',
        'customer_phone',
        'coupon_title',
        'coupon_code',
        'branch_name'
      ];
      return fields
          .any((key) => '${row[key] ?? ''}'.toLowerCase().contains(_query));
    }).toList();
    final totalFees = double.tryParse('${summary['total_charged_fees']}') ??
        all.fold<double>(
            0,
            (sum, row) =>
                sum + (double.tryParse('${row['charged_fee']}') ?? 0));
    String money(double value) =>
        CurrencyFormatter.format(value, isArabic: loc.isArabic);

    return RefreshIndicator(
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (context, bounds) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 840),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(loc.tr('redemption_ledger_title'),
                            style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 12),
                        Card(
                          color: colors.primaryContainer,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Wrap(
                              spacing: 24,
                              runSpacing: 8,
                              children: [
                                _metric(
                                    loc.tr('total_redemptions'),
                                    '${summary['total_redemptions'] ?? all.length}',
                                    colors.onPrimaryContainer),
                                _metric(
                                    loc.tr('today_redemptions'),
                                    '${summary['today_redemptions'] ?? 0}',
                                    colors.onPrimaryContainer),
                                _metric(
                                    loc.tr('total_fees_charged'),
                                    money(totalFees),
                                    colors.onPrimaryContainer),
                                _metric(
                                    loc.tr('wallet_balance'),
                                    money(provider.walletBalance),
                                    colors.onPrimaryContainer),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _search,
                          onChanged: (value) => setState(
                              () => _query = value.trim().toLowerCase()),
                          decoration: InputDecoration(
                            hintText: loc.isArabic
                                ? 'ابحث عن عميل أو كوبون أو فرع'
                                : 'Search a customer, coupon, or branch',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: loc.isArabic
                                        ? 'مسح البحث'
                                        : 'Clear search',
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                    icon: const Icon(Icons.close),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (provider.isLoadingHistory && all.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else if (filtered.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        loc.isArabic
                            ? 'لا توجد عمليات استرداد مطابقة.'
                            : 'No matching redemptions.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverList.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final row = filtered[index];
                        final customer = row['customer_name'] ??
                            (loc.isArabic ? 'عميل' : 'Customer');
                        final fields = [
                          row['customer_phone'],
                          row['branch_name'],
                          row['coupon_code']
                        ]
                            .whereType<String>()
                            .where((value) => value.isNotEmpty);
                        final date =
                            row['redeemed_at_formatted'] ?? row['redeemed_at'];
                        final fee = double.tryParse('${row['charged_fee']}');
                        final points = row['points_awarded'];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                    '${row['coupon_title'] ?? (loc.isArabic ? 'كوبون' : 'Coupon')}',
                                    style: theme.textTheme.titleMedium),
                                Text('$customer',
                                    style: TextStyle(
                                        color: colors.onSurfaceVariant)),
                                if (fields.isNotEmpty)
                                  Text(fields.join(' · '),
                                      style: theme.textTheme.bodySmall),
                                const SizedBox(height: 7),
                                Wrap(
                                  spacing: 12,
                                  runSpacing: 5,
                                  children: [
                                    if (date != null)
                                      Text('$date',
                                          style: theme.textTheme.labelSmall),
                                    if (fee != null)
                                      Text(money(fee),
                                          style: theme.textTheme.labelSmall),
                                    if (points != null)
                                      Text(
                                          '$points ${loc.isArabic ? 'نقطة' : 'points'}',
                                          style: theme.textTheme.labelSmall),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _metric(String name, String value, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.bold, fontSize: 17)),
          Text(name, style: TextStyle(color: color, fontSize: 11)),
        ],
      );
}
