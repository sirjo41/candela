import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../providers/merchant_provider.dart';
import 'widgets/quick_action_card.dart';
import 'qr_scanner_screen.dart';

/// Merchant Dashboard Screen matching screenshot reference IMG-20260725-WA0001.jpg
/// Displays store status, summary cards, and mobile-responsive 6-tile quick actions grid in RTL mode.
class MerchantDashboardScreen extends StatelessWidget {
  final Function(int) onNavigateTab;
  final VoidCallback onLaunchOffer;
  final VoidCallback onActiveOffers;
  final VoidCallback onWallet;

  const MerchantDashboardScreen({
    super.key,
    required this.onNavigateTab,
    required this.onLaunchOffer,
    required this.onActiveOffers,
    required this.onWallet,
  });

  void _showPricingPlansModal(BuildContext context) {
    final merchant = Provider.of<MerchantProvider>(context, listen: false);
    final createFee = merchant.creationFeeRate;
    final redeemFee = merchant.redemptionFeeRate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: AppColors.darkSlate,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'رسوم المتجر',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                _buildFeeRow(
                  'إطلاق عرض',
                  createFee > 0
                      ? CurrencyFormatter.format(createFee, isArabic: true)
                      : 'حسب الحساب',
                ),
                const SizedBox(height: 10),
                _buildFeeRow(
                  'استرداد كوبون',
                  redeemFee > 0
                      ? CurrencyFormatter.format(redeemFee, isArabic: true)
                      : 'حسب الحساب',
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryAmber,
                    foregroundColor: AppColors.darkSlate,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إغلاق',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFeeRow(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.darkBackground,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600)),
          Text(value,
              style: const TextStyle(
                  color: AppColors.primaryAmber, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Consumer<MerchantProvider>(
          builder: (context, merchant, _) {
            return RefreshIndicator(
              onRefresh: () async {
                await merchant.fetchDashboardMetrics();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(isMobile ? 14 : 20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 800),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Merchant Profile Header ("متجري")
                        Container(
                          padding: EdgeInsets.all(isMobile ? 14 : 20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.darkSlate,
                                AppColors.darkBackground
                              ],
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.darkBackground
                                    .withValues(alpha: 0.3),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'افتح إعدادات متجرك',
                                onPressed: () => onNavigateTab(4),
                                icon: const CircleAvatar(
                                  radius: 26,
                                  backgroundColor: AppColors.primaryAmber,
                                  child: Icon(
                                    Icons.storefront_rounded,
                                    color: AppColors.darkBackground,
                                    size: 28,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            merchant.storeName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        // Active Status Indicator Pill (النشط)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.successGreenLight,
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              CircleAvatar(
                                                radius: 3,
                                                backgroundColor:
                                                    AppColors.successGreen,
                                              ),
                                              SizedBox(width: 4),
                                              Text(
                                                'النشط',
                                                style: TextStyle(
                                                  color: AppColors.successGreen,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'لوحة المتجر',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. Summary Metrics Cards Row (Mobile Responsive)
                        Row(
                          children: [
                            // Card 1: Active Offers Count (Tapping navigates to Manage Offers tab 1)
                            Expanded(
                              child: _buildMetricCard(
                                title: 'العروض النشطة',
                                value: '${merchant.activeOffersCount}',
                                icon: Icons.local_offer_rounded,
                                color: AppColors.primaryAmber,
                                isDark: isDark,
                                onTap: onActiveOffers,
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Card 2: Launch New Offer Quick Action Card (replaces Total Redemptions)
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: onLaunchOffer,
                                  borderRadius: BorderRadius.circular(16),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 12),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.darkSlateCard
                                          : AppColors.primaryAmber
                                              .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color:
                                            AppColors.primaryAmber.withValues(
                                          alpha: isDark ? 0.55 : 1,
                                        ),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Icon(
                                          Icons.add_circle_rounded,
                                          color: AppColors.primaryAmber,
                                          size: 20,
                                        ),
                                        const SizedBox(height: 6),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            'إطلاق عرض',
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w900,
                                              color: isDark
                                                  ? AppColors.primaryAmber
                                                  : AppColors.copperOrangeDark,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'إطلاق عرض جديد',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: isDark
                                                ? AppColors.darkTextSecondary
                                                : AppColors.darkSlate,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Card 3: Wallet Balance in D.L (Tapping navigates to Wallet / History tab 3)
                            Expanded(
                              child: _buildMetricCard(
                                title: 'رصيد المحفظة',
                                value: CurrencyFormatter.format(
                                    merchant.walletBalance,
                                    isArabic: true),
                                icon: Icons.account_balance_wallet_rounded,
                                color: isDark
                                    ? AppColors.darkAmberAccent
                                    : AppColors.primaryAmberDark,
                                isDark: isDark,
                                onTap: onWallet,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 3. Quick Actions Menu Header
                        Text(
                          'إجراءات سريعة',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.darkSlate,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // 6-Card Grid Layout (Mobile Responsive 2 vs 3 columns)
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: isMobile ? 2 : 3,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: isMobile ? 1.15 : 1.05,
                          children: [
                            // 1. My Store (متجري) -> Navigates to Settings & Store Profile (Tab index 4)
                            QuickActionCard(
                              title: 'متجري',
                              subtitle: 'الحساب والإعدادات',
                              icon: Icons.storefront_rounded,
                              onTap: () => onNavigateTab(4),
                            ),
                            QuickActionCard(
                              title: 'إدارة العروض',
                              subtitle: 'تعديل العروض',
                              icon: Icons.campaign_rounded,
                              onTap: () => onNavigateTab(1),
                            ),
                            QuickActionCard(
                              title: 'مسح كوبون',
                              subtitle: 'تحقق من كوبون العميل',
                              icon: Icons.qr_code_scanner_rounded,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                      builder: (_) => const QrScannerScreen()),
                                );
                              },
                            ),
                            QuickActionCard(
                              title: 'الرسوم',
                              subtitle: 'رسوم الإطلاق والاسترداد',
                              icon: Icons.sell_rounded,
                              onTap: () => _showPricingPlansModal(context),
                            ),
                            QuickActionCard(
                              title: 'رمز المتجر',
                              subtitle: 'اعرضه للعملاء',
                              icon: Icons.qr_code_rounded,
                              onTap: () => onNavigateTab(2),
                            ),
                            QuickActionCard(
                              title: 'المحفظة',
                              subtitle: 'الاشتراك وشحن الرصيد',
                              icon: Icons.account_balance_wallet_rounded,
                              onTap: onWallet,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    Widget card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSlateCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkSlateBorder : AppColors.borderGrey,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: isDark ? AppColors.darkTextPrimary : AppColors.darkSlate,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              fontSize: 10.5,
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: card,
        ),
      );
    }
    return card;
  }
}
