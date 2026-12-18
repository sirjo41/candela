import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/app_ui.dart';
import '../providers/merchant_provider.dart';
import 'qr_scanner_screen.dart';

class MerchantDashboardScreen extends StatelessWidget {
  const MerchantDashboardScreen({
    super.key,
    required this.onNavigateTab,
    required this.onLaunchOffer,
    required this.onActiveOffers,
    required this.onWallet,
  });

  final ValueChanged<int> onNavigateTab;
  final VoidCallback onLaunchOffer;
  final VoidCallback onActiveOffers;
  final VoidCallback onWallet;

  String _money(double value) =>
      CurrencyFormatter.format(value, isArabic: true);

  void _showFees(BuildContext context, MerchantProvider merchant) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('رسوم المتجر',
                  style: Theme.of(context).textTheme.titleLarge),
              ListTile(
                  title: const Text('إطلاق عرض'),
                  trailing: Text(_money(merchant.offerCreationFee))),
              ListTile(
                  title: const Text('استرداد كوبون'),
                  trailing: Text(_money(merchant.redemptionFeeRate))),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final merchant = context.watch<MerchantProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          merchant.fetchDashboardMetrics(),
          merchant.fetchMerchantOffers(),
        ]);
      },
      child: LayoutBuilder(
        builder: (context, width) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      gradient: const LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [AppColors.darkSlate, Color(0xFF3E2832)],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconButton.filledTonal(
                                tooltip: 'افتح إعدادات متجرك',
                                onPressed: () => onNavigateTab(4),
                                icon: const Icon(Icons.storefront_outlined),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  merchant.storeName.isEmpty
                                      ? 'متجري'
                                      : merchant.storeName,
                                  style: theme.textTheme.titleLarge
                                      ?.copyWith(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Text('رصيد المحفظة',
                              style: TextStyle(color: Colors.white70)),
                          Text(
                            _money(merchant.walletBalance),
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(color: Colors.white),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: onLaunchOffer,
                                icon: const Icon(Icons.add),
                                label: const Text('إطلاق عرض'),
                              ),
                              OutlinedButton.icon(
                                onPressed: onWallet,
                                icon: const Icon(
                                    Icons.account_balance_wallet_outlined),
                                label: const Text('شحن المحفظة'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _Metric(
                        icon: Icons.local_offer_outlined,
                        value: '${merchant.activeOffersCount}',
                        label: 'العروض النشطة',
                        onTap: onActiveOffers,
                      ),
                      _Metric(
                        icon: Icons.receipt_long_outlined,
                        value: '${merchant.totalRedemptions}',
                        label: 'عمليات الاسترداد',
                        onTap: () => onNavigateTab(3),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('إجراءات المتجر', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 10),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: width.maxWidth >= 700 ? 5 : 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    mainAxisExtent: 94 +
                        34 *
                            (MediaQuery.textScalerOf(context).scale(1) - 1)
                                .clamp(0, 2),
                    children: [
                      ActionTile(
                          icon: Icons.campaign_outlined,
                          label: 'إدارة العروض',
                          onTap: () => onNavigateTab(1)),
                      ActionTile(
                        icon: Icons.qr_code_scanner,
                        label: 'مسح كوبون',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const QrScannerScreen()),
                        ),
                      ),
                      ActionTile(
                          icon: Icons.qr_code_outlined,
                          label: 'رمز المتجر',
                          onTap: () => onNavigateTab(2)),
                      ActionTile(
                          icon: Icons.sell_outlined,
                          label: 'الرسوم',
                          onTap: () => _showFees(context, merchant)),
                      ActionTile(
                          icon: Icons.settings_outlined,
                          label: 'إعدادات المتجر',
                          onTap: () => onNavigateTab(4)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Divider(color: colors.outlineVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 142),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: theme.textTheme.titleMedium),
                    Text(label, style: theme.textTheme.labelMedium),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
