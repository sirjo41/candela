import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/wallet_provider.dart';
import '../providers/customer_feed_provider.dart';
import '../providers/saved_offers_provider.dart';
import '../models/store_directory.dart';
import 'widgets/category_filter_pills.dart';
import 'widgets/hero_promo_banner.dart';
import 'widgets/offer_card.dart';
import 'widgets/offer_detail_bottom_sheet.dart';
import 'widgets/custom_bottom_nav_bar.dart';
import 'widgets/edit_profile_dialog.dart';
import 'widgets/change_password_dialog.dart';
import 'widgets/qr_coupon_bottom_sheet.dart';
import 'customer_scan_merchant_screen.dart';
import '../../notifications/providers/notification_provider.dart';
import '../models/campaign_model.dart';
import '../models/offer_model.dart';

/// Comprehensive Customer Main Navigation Scaffold
/// Features 5-tab responsive navigation:
/// 0: 🏠 Home / استكشف (Explore)
/// 1: 🏪 Stores / قريب منك (Near You)
/// 2: 🎟️ Center Dynamic QR Pass Floating Action Button
/// 3: 👛 Wallet / العروض (Active, Used, Expired)
/// 4: 👤 Profile / القائمة (Personal details, Loyalty Tier, Support, Settings)
class CustomerMainNavigation extends StatefulWidget {
  const CustomerMainNavigation({super.key});

  @override
  State<CustomerMainNavigation> createState() => _CustomerMainNavigationState();
}

class _CustomerMainNavigationState extends State<CustomerMainNavigation>
    with WidgetsBindingObserver {
  final ApiClient _apiClient = ApiClient();
  int _currentIndex = 0;
  int _walletSubTab = 0; // 0: Active, 1: Used, 2: Expired
  String _exploreSort =
      'latest'; // latest, highest_discount, lowest_price, ending_soon
  bool _isGridView = false;
  Timer? _exploreRefreshTimer;
  final Set<String> _claimingOfferIds = {};

  // Support Contacts loaded dynamically from backend API /support
  Map<String, String?> _supportContacts = {};
  bool _loadingSupport = false;

  // Search controllers for real-time responsive filtering
  final TextEditingController _exploreSearchController =
      TextEditingController();
  final TextEditingController _storesSearchController = TextEditingController();
  String _exploreSearchQuery = '';
  String _storesSearchQuery = '';
  StoreCoordinates? _storeLocation;
  bool _findingLocation = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final feed = context.read<CustomerFeedProvider>();
      feed.selectCategory(CustomerFeedProvider.allCategories);
      unawaited(feed.fetchStores());
      unawaited(_fetchSupportContacts());
      _startExploreRefresh();
      final auth = context.read<AuthProvider>();
      unawaited(context.read<SavedOffersProvider>().selectCustomer(
            auth.isMerchantAccount ? null : auth.user?.id.toString(),
          ));
      await Future.wait([
        context.read<WalletProvider>().loadCustomer(
              auth.isMerchantAccount ? null : auth.user?.id.toString(),
            ),
        _refreshExplore(),
      ]);
      if (mounted) _syncClaimedOffers();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _exploreRefreshTimer?.cancel();
    if (state == AppLifecycleState.resumed) {
      _startExploreRefresh();
      if (_currentIndex == 0) unawaited(_refreshExplore());
    }
  }

  void _startExploreRefresh() {
    _exploreRefreshTimer?.cancel();
    _exploreRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_currentIndex == 0) unawaited(_refreshExplore());
    });
  }

  Future<void> _refreshExplore() async {
    final feed = context.read<CustomerFeedProvider>();
    await Future.wait([feed.fetchFeedData(), feed.fetchCampaigns()]);
    if (mounted) _syncClaimedOffers();
  }

  void _syncClaimedOffers() {
    final wallet = context.read<WalletProvider>();
    final claims = [
      ...wallet.activeCoupons,
      ...wallet.usedCoupons,
      ...wallet.expiredCoupons,
    ].whereType<Map>();
    context.read<CustomerFeedProvider>().syncClaimedStatus(
          couponIds: claims
              .map((item) => item['coupon_id']?.toString())
              .whereType<String>()
              .toSet(),
          offerIds: claims
              .map((item) => item['offer_id']?.toString())
              .whereType<String>()
              .toSet(),
        );
  }

  Future<void> _fetchSupportContacts() async {
    _loadingSupport = true;
    try {
      final res = await _apiClient.dio.get('/support');
      if (res.statusCode == 200 && res.data != null) {
        if (mounted) {
          setState(() {
            _supportContacts = {
              'whatsapp': res.data['whatsapp']?.toString(),
              'phone': res.data['phone']?.toString(),
              'email': res.data['email']?.toString(),
            };
          });
        }
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loadingSupport = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _exploreRefreshTimer?.cancel();
    _exploreSearchController.dispose();
    _storesSearchController.dispose();
    super.dispose();
  }

  bool _showCustomerPreviewNotice() {
    if (!context.read<AuthProvider>().isMerchantAccount) return false;
    final loc = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(loc.isArabic
            ? 'أنت في وضع المعاينة. سجّل الدخول بحساب عميل لحجز الكوبونات واستخدامها.'
            : 'You’re in preview mode. Sign in as a customer to claim and use coupons.'),
      ),
    );
    return true;
  }

  Future<void> _claimOffer(OfferModel offer) async {
    if (_claimingOfferIds.contains(offer.id) || _showCustomerPreviewNotice()) {
      return;
    }
    setState(() => _claimingOfferIds.add(offer.id));
    final walletProvider = context.read<WalletProvider>();
    final loc = AppLocalizations.of(context);
    final success = await walletProvider.claimOffer(offer);
    if (!mounted) return;
    setState(() => _claimingOfferIds.remove(offer.id));
    _syncClaimedOffers();
    if (!success) unawaited(_refreshExplore());

    if (context.mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.successGreen,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            action: SnackBarAction(
              label: loc.isArabic ? 'عرض QR' : 'Show QR',
              textColor: Colors.white,
              onPressed: () => _openQrForOffer(offer),
            ),
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    loc.isArabic
                        ? 'تم إضافة عرض ${offer.storeName} إلى بطاقات محفظتك بنجاح!'
                        : 'Offer from ${offer.storeName} added to wallet successfully!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.copperOrange,
            behavior: SnackBarBehavior.floating,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Text(walletProvider.errorMessage ??
                (loc.isArabic
                    ? 'العرض موجود بالفعل في محفظتك.'
                    : 'Offer is already in your wallet.')),
          ),
        );
      }
    }
  }

  Future<void> _openQrForOffer(OfferModel offer) async {
    if (_showCustomerPreviewNotice()) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final walletProvider = Provider.of<WalletProvider>(context, listen: false);
    final userId = auth.user?.id;
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يجب تسجيل الدخول لعرض بطاقات المحفظة.')),
      );
      return;
    }

    var coupon = walletProvider.activeCouponForOffer(offer);
    if (coupon == null) {
      await walletProvider.fetchWallet();
      coupon = walletProvider.activeCouponForOffer(offer);
    }

    if (!mounted) return;
    if (coupon == null) {
      final loc = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            loc.isArabic
                ? 'هذا الكوبون غير متاح في الكوبونات النشطة.'
                : 'This coupon is unavailable in your active coupons.',
          ),
        ),
      );
      return;
    }
    QrCouponBottomSheet.show(
      context,
      activeCoupons: walletProvider.activeCoupons,
      userId: userId.toString(),
      initialCoupon: coupon,
    );
  }

  void _openQrModalSheet({dynamic initialCoupon}) {
    if (_showCustomerPreviewNotice()) return;
    // Show choice: scan merchant QR or view wallet passes
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
            ),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(Icons.qr_code_scanner_rounded,
                      color: AppColors.primaryAmber, size: 22),
                  SizedBox(width: 10),
                  Text(
                    'رمز QR',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Option 1: Scan Merchant QR
              _qrOption(
                ctx: ctx,
                icon: Icons.storefront_rounded,
                title: 'مسح رمز QR المتجر',
                subtitle: 'امسح رمز المتجر لاسترداد كوبونك والحصول على الخصم',
                color: AppColors.primaryAmber,
                onTap: () {
                  Navigator.pop(ctx);
                  unawaited(_openCustomerScanner());
                },
              ),
              const SizedBox(height: 12),
              // Option 2: Show wallet QR pass
              _qrOption(
                ctx: ctx,
                icon: Icons.confirmation_number_rounded,
                title: 'عرض بطاقات المحفظة (QR الكوبون)',
                subtitle: 'اعرض QR الكوبون للتاجر لمسحه واسترداد الخصم',
                color: AppColors.copperOrange,
                onTap: () async {
                  Navigator.pop(ctx);
                  final auth =
                      Provider.of<AuthProvider>(context, listen: false);
                  final walletProvider =
                      Provider.of<WalletProvider>(context, listen: false);
                  final userId = auth.user?.id;
                  if (userId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('يجب تسجيل الدخول لعرض بطاقات المحفظة.'),
                      ),
                    );
                    return;
                  }
                  if (walletProvider.activeCoupons.isEmpty) {
                    await walletProvider.fetchWallet();
                  }
                  if (!mounted) return;
                  if (walletProvider.activeCoupons.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                            'لا توجد كوبونات نشطة في محفظتك. احجز عرضاً أولاً من الصفحة الرئيسية.'),
                      ),
                    );
                    return;
                  }
                  QrCouponBottomSheet.show(
                    context,
                    activeCoupons: walletProvider.activeCoupons,
                    userId: userId.toString(),
                    initialCoupon: initialCoupon,
                  );
                },
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء',
                    style: TextStyle(color: AppColors.darkTextSecondary)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCustomerScanner() async {
    final wallet = context.read<WalletProvider>();
    await wallet.fetchWallet();
    if (!mounted) return;
    if (wallet.activeCoupons.isEmpty) {
      final loc = AppLocalizations.of(context);
      final fetchFailed = wallet.errorMessage != null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fetchFailed
                ? (loc.isArabic
                    ? 'تعذّر تحميل كوبونات المحفظة. حاول مرة أخرى.'
                    : 'Could not load wallet coupons. Try again.')
                : (loc.isArabic
                    ? 'لا توجد كوبونات نشطة. احجز عرضاً من صفحة استكشف.'
                    : 'You have no active coupons. Claim a deal in Explore.'),
          ),
        ),
      );
      if (!fetchFailed && _currentIndex != 0) {
        setState(() => _currentIndex = 0);
        unawaited(_refreshExplore());
      }
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerScanMerchantScreen(
          onExploreOffers: () {
            setState(() => _currentIndex = 0);
            unawaited(_refreshExplore());
          },
        ),
      ),
    );
  }

  Widget _qrOption({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppColors.darkTextSecondary, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: color, size: 16),
          ],
        ),
      ),
    );
  }

  void _showCustomerSupportSheet(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final whatsapp = _supportContacts['whatsapp'];
    final phone = _supportContacts['phone'];
    final email = _supportContacts['email'];

    final hasWhatsapp = whatsapp != null && whatsapp.trim().isNotEmpty;
    final hasPhone = phone != null && phone.trim().isNotEmpty;
    final hasEmail = email != null && email.trim().isNotEmpty;
    final hasAny = hasWhatsapp || hasPhone || hasEmail;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Directionality(
          textDirection: loc.textDirection,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSlateCard : Colors.white,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border:
                  isDark ? Border.all(color: AppColors.darkSlateBorder) : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white30 : Colors.black26,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.darkAmberAccent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.support_agent_rounded,
                          color: AppColors.darkSlateSurface, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            loc.tr('customer_support'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color:
                                  isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            loc.isArabic
                                ? 'فريق خدمة عملاء كانديلا متاح على مدار الساعة'
                                : 'Candela support team is available 24/7',
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.darkTextSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (hasWhatsapp) ...[
                  _buildSupportOption(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: loc.isArabic
                        ? 'محادثة مباشرة عبر واتساب'
                        : 'Direct WhatsApp Chat',
                    subtitle: whatsapp,
                    color: AppColors.successGreen,
                    onTap: () async {
                      Navigator.pop(ctx);
                      final cleanWa =
                          whatsapp.replaceAll(RegExp(r'[^0-9+]'), '');
                      final uri = Uri.parse('https://wa.me/$cleanWa');
                      try {
                        await launchUrl(uri,
                            mode: LaunchMode.externalApplication);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(loc.isArabic
                                  ? 'تعذر فتح تطبيق واتساب ($whatsapp)'
                                  : 'Could not launch WhatsApp ($whatsapp)'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                if (hasPhone) ...[
                  _buildSupportOption(
                    icon: Icons.phone_in_talk_rounded,
                    title: loc.isArabic
                        ? 'الاتصال المباشر بالرقم المجاني'
                        : 'Phone Call Support',
                    subtitle: phone,
                    color: AppColors.darkAmberAccent,
                    onTap: () async {
                      Navigator.pop(ctx);
                      final cleanPhone =
                          phone.replaceAll(RegExp(r'[^0-9+]'), '');
                      final uri = Uri.parse('tel:$cleanPhone');
                      try {
                        await launchUrl(uri);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(loc.isArabic
                                  ? 'تعذر إجراء الاتصال ($phone)'
                                  : 'Could not make phone call ($phone)'),
                            ),
                          );
                        }
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                if (hasEmail) ...[
                  _buildSupportOption(
                    icon: Icons.mail_outline_rounded,
                    title: loc.isArabic
                        ? 'الدعم الفني عبر البريد الإلكتروني'
                        : 'Email Support Desk',
                    subtitle: email,
                    color: AppColors.royalNavy,
                    onTap: () async {
                      Navigator.pop(ctx);
                      await Clipboard.setData(ClipboardData(text: email));
                      final uri = Uri.parse('mailto:$email');
                      try {
                        await launchUrl(uri);
                      } catch (_) {}
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.royalNavy,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            content: Text(loc.isArabic
                                ? 'تم نسخ بريد الدعم: $email'
                                : 'Copied support email: $email'),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                if (!hasAny)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _loadingSupport
                          ? (loc.isArabic
                              ? 'جاري تحميل قنوات الدعم...'
                              : 'Loading support channels...')
                          : (loc.isArabic
                              ? 'قنوات الدعم الفني قيد التحديث حالياً.'
                              : 'Support channels are currently being updated.'),
                      style: const TextStyle(
                          color: AppColors.darkTextSecondary, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 10),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark
                        ? AppColors.darkSlateSurface
                        : Colors.grey.shade200,
                    foregroundColor:
                        isDark ? Colors.white : AppColors.textPrimary,
                    minimumSize: const Size.fromHeight(46),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(loc.tr('cancel'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCustomerNotifications(BuildContext context) {
    final provider = Provider.of<NotificationProvider>(context, listen: false);
    provider.markAllAsRead();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final loc = AppLocalizations.of(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<NotificationProvider>(
          builder: (context, notifProvider, _) {
            final items = notifProvider.notifications;
            return Directionality(
              textDirection: loc.textDirection,
              child: Container(
                height: MediaQuery.of(context).size.height * 0.75,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSlateCard : Colors.white,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: isDark
                      ? Border.all(color: AppColors.darkSlateBorder)
                      : null,
                ),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white30 : Colors.black26,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.notifications_active_rounded,
                                color: AppColors.darkAmberAccent),
                            const SizedBox(width: 8),
                            Text(
                              loc.isArabic
                                  ? 'إشعارات وتنبيهات كانديلا'
                                  : 'Candela Notifications',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.darkAmberAccent
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${items.length} ${loc.isArabic ? 'إشعار' : 'notifications'}',
                            style: const TextStyle(
                              color: AppColors.darkAmberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Expanded(
                      child: items.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.notifications_off_outlined,
                                    size: 52,
                                    color: isDark
                                        ? Colors.white24
                                        : Colors.black26,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    loc.isArabic
                                        ? 'لا توجد إشعارات حالياً'
                                        : 'No notifications available',
                                    style: const TextStyle(
                                      color: AppColors.darkTextSecondary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final notif = items[index];
                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkSlateSurface
                                        : AppColors.surfaceLight,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isDark
                                          ? AppColors.darkSlateBorder
                                          : AppColors.borderGrey,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.darkAmberAccent
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: const Icon(
                                          Icons.campaign_rounded,
                                          color: AppColors.darkAmberAccent,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              notif.title,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: isDark
                                                    ? Colors.white
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              notif.message,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color:
                                                    AppColors.darkTextSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSupportOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSlateSurface : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: isDark ? AppColors.darkSlateBorder : AppColors.borderGrey),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.darkTextSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded,
                size: 14, color: isDark ? Colors.white38 : Colors.black38),
          ],
        ),
      ),
    );
  }

  Future<void> _sortStoresNearMe() async {
    if (_findingLocation) return;
    final loc = AppLocalizations.of(context);
    setState(() => _findingLocation = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError('Location not available');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() => _storeLocation = (
            latitude: position.latitude,
            longitude: position.longitude,
          ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(loc.isArabic
            ? 'الموقع غير متاح. تقدر تبحث باسم المتجر أو المنطقة.'
            : 'Location unavailable. You can search by store name or area.'),
      ));
    } finally {
      if (mounted) setState(() => _findingLocation = false);
    }
  }

  Widget _buildMapsButton(Map store, AppLocalizations loc) {
    final target = storeCoordinates(store);
    final address = (store['address'] ?? '').toString().trim();
    final name = (store['store_name'] ?? store['name'] ?? '').toString().trim();
    final destination = target == null
        ? [name, address].where((part) => part.isNotEmpty).join(', ')
        : '${target.latitude},${target.longitude}';
    return IconButton(
      tooltip: loc.isArabic ? 'الاتجاهات' : 'Directions',
      icon: const Icon(Icons.directions_outlined),
      onPressed: destination.isEmpty
          ? null
          : () async {
              final uri = Uri.https('www.google.com', '/maps/dir/', {
                'api': '1',
                'destination': destination,
              });
              try {
                if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
                  return;
                }
              } catch (_) {
                // Fall through to the same message used when there is no handler.
              }
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(loc.isArabic
                    ? 'تعذر فتح الاتجاهات.'
                    : 'Could not open directions.'),
              ));
            },
    );
  }

  void _showSavedOffers() {
    final loc = AppLocalizations.of(context);
    final saved = context.read<SavedOffersProvider>();
    unawaited(saved.refresh());
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(
          title: Text(loc.isArabic ? 'العروض المفضلة' : 'Saved offers'),
        ),
        body: Consumer2<CustomerFeedProvider, SavedOffersProvider>(
          builder: (context, feed, saved, _) {
            final offers = feed.offers.where((offer) => saved.isSaved(offer.id));
            return RefreshIndicator(
              onRefresh: () async {
                await Future.wait([saved.refresh(), _refreshExplore()]);
              },
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 740),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (saved.isLoading && offers.isEmpty)
                        const Center(child: CircularProgressIndicator())
                      else if (offers.isEmpty)
                        ListTile(
                          leading: const Icon(Icons.favorite_border),
                          title: Text(saved.hasError
                              ? (loc.isArabic ? 'تعذر تحميل المفضلة' : 'Could not load saved offers')
                              : (loc.isArabic ? 'ما فيش عروض محفوظة' : 'No saved offers yet')),
                          subtitle: Text(saved.hasError
                              ? (loc.isArabic ? 'اسحب للتحديث.' : 'Pull to refresh.')
                              : (loc.isArabic ? 'اضغط على القلب في أي عرض لحفظه هنا.' : 'Tap the heart on an offer to save it here.')),
                        ),
                      for (final offer in offers)
                        OfferCard(
                          key: ValueKey(offer.id),
                          offer: offer,
                          onClaim: () => _claimOffer(offer),
                          onShowQr: () => _openQrForOffer(offer),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: loc.textDirection,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Column(
            children: [
              // Merchant Preview Banner if merchant user
              if (auth.isMerchantAccount)
                Material(
                  color: AppColors.copperOrange,
                  child: InkWell(
                    onTap: () => auth.switchRole('merchant'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.storefront_rounded,
                              color: Colors.white, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              loc.isArabic
                                  ? 'أنت الآن في وضع معاينة العميل. اضغط هنا للعودة إلى لوحة تحكم التاجر.'
                                  : 'Previewing Customer Mode. Tap to switch back to Merchant Portal.',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios_rounded,
                              color: Colors.white, size: 14),
                        ],
                      ),
                    ),
                  ),
                ),

              // Main App Bar
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSlateSurface : Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark
                          ? AppColors.darkSlateBorder
                          : AppColors.borderGrey,
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Brand Logo
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.primaryAmber,
                                AppColors.primaryAmberDark
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primaryAmber
                                    .withValues(alpha: 0.24),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.local_fire_department_rounded,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'CANDELA',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                            color:
                                isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),

                    // Actions: Notifications & Avatar
                    Row(
                      children: [
                        if (!auth.isMerchantAccount)
                          IconButton(
                            tooltip: loc.isArabic ? 'العروض المفضلة' : 'Saved offers',
                            icon: const Icon(Icons.favorite_border),
                            onPressed: _showSavedOffers,
                          ),
                        Consumer<NotificationProvider>(
                          builder: (context, notifProvider, _) {
                            final unread = notifProvider.unreadCount;
                            return Stack(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    unread > 0
                                        ? Icons.notifications_active_rounded
                                        : Icons.notifications_none_rounded,
                                    color: unread > 0
                                        ? AppColors.darkAmberAccent
                                        : (isDark
                                            ? Colors.white70
                                            : AppColors.textSecondary),
                                  ),
                                  onPressed: () {
                                    notifProvider.fetchNotifications();
                                    _showCustomerNotifications(context);
                                  },
                                ),
                                if (unread > 0)
                                  Positioned(
                                    top: 8,
                                    right: 8,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                          color: AppColors.errorRed,
                                          shape: BoxShape.circle),
                                      constraints: const BoxConstraints(
                                          minWidth: 16, minHeight: 16),
                                      child: Text(
                                        '$unread',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        InkWell(
                          onTap: () => setState(() => _currentIndex = 4),
                          borderRadius: BorderRadius.circular(20),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: AppColors.darkAmberAccent,
                            child: Text(
                              user?.name.isNotEmpty == true
                                  ? user!.name[0].toUpperCase()
                                  : 'C',
                              style: const TextStyle(
                                color: AppColors.darkSlateSurface,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 5-Tab Content Body
              Expanded(
                child: IndexedStack(
                  index: _currentIndex,
                  children: [
                    // Tab 0: Home / Explore (استكشف)
                    _buildExploreTab(),

                    // Tab 1: Stores / Near You (قريب منك)
                    _buildNearYouStoresTab(),

                    // Tab 2: Sized box dummy for center QR FAB
                    const SizedBox.shrink(),

                    // Tab 3: Wallet / المحفظة
                    _buildWalletTab(),

                    // Tab 4: Profile / القائمة
                    _buildProfileTab(user, auth),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: CustomBottomNavBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            if (index == 2) {
              _openQrModalSheet();
            } else {
              setState(() {
                _currentIndex = index;
              });
              if (index == 0) unawaited(_refreshExplore());
              if (index == 3 && !context.read<AuthProvider>().isMerchantAccount) {
                unawaited(context.read<WalletProvider>().fetchWallet());
              }
            }
          },
          onQrTap: () => _openQrModalSheet(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 0: HOME / EXPLORE (استكشف - Waffarha-style Storefront)
  // ---------------------------------------------------------------------------
  String _searchText(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'[أإآ]'), 'ا')
      .replaceAll(RegExp(r'[ـً-ْ]'), '')
      .replaceAll('ى', 'ي');

  void _showCampaigns() {
    final loc = AppLocalizations.of(context);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(loc.tr('exclusive_promos'))),
        body: Consumer<CustomerFeedProvider>(
          builder: (_, feed, __) => GridView.extent(
            maxCrossAxisExtent: 380,
            mainAxisExtent: 152,
            padding: const EdgeInsets.all(16),
            children: feed.filteredCampaigns.map(_buildCampaignCard).toList(),
          ),
        ),
      ),
    ));
  }

  Widget _buildExploreTab() {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<CustomerFeedProvider>(
      builder: (context, feedProvider, _) {
        final search = _searchText(_exploreSearchQuery);
        final searching = search.isNotEmpty;
        final offers = feedProvider.filteredOffers.where((offer) {
          if (!searching) return true;
          final keywords = _searchText([
            offer.title,
            offer.storeName,
            offer.category,
            CustomerFeedProvider.normalizeCategory(offer.category),
            offer.description,
            offer.branchLocation,
          ].join(' '));
          return search.split(RegExp(r'\s+')).every(keywords.contains);
        }).toList();

        switch (_exploreSort) {
          case 'highest_discount':
            offers.sort((a, b) => b.percentageSavings.compareTo(a.percentageSavings));
            break;
          case 'lowest_price':
            offers.sort((a, b) {
              final pa = a.hasPrice ? a.finalPrice : double.infinity;
              final pb = b.hasPrice ? b.finalPrice : double.infinity;
              return pa.compareTo(pb);
            });
            break;
          case 'ending_soon':
            offers.sort((a, b) => a.validUntil.compareTo(b.validUntil));
        }

        final spotlightDeals = ([...feedProvider.filteredOffers]
              ..sort((a, b) => b.percentageSavings.compareTo(a.percentageSavings)))
            .take(5)
            .toList();
        final campaigns = feedProvider.filteredCampaigns.where((campaign) {
          if (!searching) return true;
          final keywords = _searchText([
            campaign.title,
            campaign.storeName,
            campaign.category,
          ].join(' '));
          return search.split(RegExp(r'\s+')).every(keywords.contains);
        }).toList();

        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([_refreshExplore(), feedProvider.fetchStores()]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Search and category controls
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.darkSlateCard : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkSlateBorder
                                : AppColors.borderGrey,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            const Icon(Icons.search_rounded,
                                color: AppColors.darkAmberAccent, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _exploreSearchController,
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                  fontSize: 13.5,
                                ),
                                decoration: InputDecoration(
                                  hintText: loc.isArabic
                                      ? 'ابحث عن مطاعم، كافيهات، عروض وخصومات...'
                                      : loc.tr('search_placeholder'),
                                  hintStyle: TextStyle(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textMuted,
                                    fontSize: 13,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                onChanged: (val) {
                                  setState(() {
                                    _exploreSearchQuery = val.trim();
                                  });
                                },
                              ),
                            ),
                            if (_exploreSearchQuery.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _exploreSearchController.clear();
                                  setState(() {
                                    _exploreSearchQuery = '';
                                  });
                                },
                              ),
                          ],
                        ),
                      ),
                    ),

                    // Categories
                    CategoryFilterPills(
                      categories: feedProvider.availableCategories,
                      selectedCategory: feedProvider.selectedCategory,
                      onCategorySelected: (cat) =>
                          feedProvider.selectCategory(cat),
                    ),
                    const SizedBox(height: 10),

                    // 3. Hero Promo Banner
                    if (!searching) HeroPromoBanner(
                      onQrPassTap: () => _openQrModalSheet(),
                      onCampaignTap: (campaign) =>
                          _showCampaignCouponsModal(context, campaign),
                      campaigns: campaigns.take(5).toList(),
                      featuredOffers: spotlightDeals,
                      onOfferTap: (offer) => OfferDetailBottomSheet.show(
                        context,
                        offer: offer,
                        onClaim: () => _claimOffer(offer),
                        onShowQr: () => _openQrForOffer(offer),
                      ),
                      autoplay: _currentIndex == 0,
                    ),
                    const SizedBox(height: 16),

                    // 4. Hot Deals Spotlight Carousel (عروض اليوم الساخنة)
                    if (spotlightDeals.isNotEmpty && !searching) ...[
                      _buildSectionHeader(
                        loc.isArabic
                            ? 'عروض مميزة'
                            : 'Featured offers',
                      ),
                      SizedBox(
                        height: 256,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: spotlightDeals.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 12),
                          itemBuilder: (ctx, idx) {
                            final deal = spotlightDeals[idx];
                            return SizedBox(
                              width: 245,
                              child: OfferCard(
                                offer: deal,
                                isClaiming: _claimingOfferIds.contains(deal.id),
                                compact: true,
                                onClaim: () => _claimOffer(deal),
                                onShowQr: () => _openQrForOffer(deal),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 5. Active Campaigns Carousel (if any)
                    if (campaigns.isNotEmpty) ...[
                      _buildSectionHeader(
                        loc.tr('exclusive_promos'),
                        onSeeAll: searching ? null : _showCampaigns,
                      ),
                      SizedBox(
                        height: 140,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: campaigns.length,
                          itemBuilder: (ctx, idx) {
                            final campaign = campaigns[idx];
                            return _buildCampaignCard(campaign);
                          },
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Results and display controls
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            searching
                                ? (loc.isArabic
                                    ? 'نتائج البحث (${offers.length})'
                                    : 'Search results (${offers.length})')
                                : (loc.isArabic
                                    ? 'العروض (${offers.length})'
                                    : 'Offers (${offers.length})'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color:
                                  isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          IconButton(
                            tooltip: _isGridView
                                ? (loc.isArabic ? 'عرض قائمة' : 'List View')
                                : (loc.isArabic ? 'عرض شبكة' : 'Grid View'),
                            onPressed: () =>
                                setState(() => _isGridView = !_isGridView),
                            icon: Icon(
                              _isGridView
                                  ? Icons.view_agenda_rounded
                                  : Icons.grid_view_rounded,
                              color: AppColors.darkAmberAccent,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Sort Filter Pills
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          _buildSortChip('latest',
                              loc.isArabic ? 'الأحدث' : 'Latest', isDark),
                          const SizedBox(width: 8),
                          _buildSortChip(
                              'highest_discount',
                              loc.isArabic ? 'أعلى خصم' : 'Top Discount',
                              isDark),
                          const SizedBox(width: 8),
                          _buildSortChip(
                              'lowest_price',
                              loc.isArabic ? 'الأقل سعراً' : 'Lowest Price',
                              isDark),
                          const SizedBox(width: 8),
                          _buildSortChip(
                              'ending_soon',
                              loc.isArabic ? 'تنتهي قريباً' : 'Ending Soon',
                              isDark),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 7. Offers List or Responsive 2-Column Grid
                    feedProvider.isLoading && feedProvider.offers.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator(
                                  color: AppColors.darkAmberAccent),
                            ),
                          )
                        : offers.isEmpty
                            ? Center(
                                child: Container(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    feedProvider.errorMessage != null
                                        ? (loc.isArabic
                                            ? 'تعذّر تحميل العروض. اسحب للتحديث.'
                                            : 'Could not load offers. Pull to refresh.')
                                        : loc.tr('no_active_offers'),
                                    style: const TextStyle(
                                        color: AppColors.darkTextSecondary,
                                        fontSize: 13),
                                  ),
                                ),
                              )
                            : Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                child: LayoutBuilder(
                                  builder: (ctx, constraints) {
                                    final useGrid = _isGridView ||
                                        constraints.maxWidth >= 620;
                                    if (useGrid) {
                                      return GridView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount:
                                              constraints.maxWidth >= 820
                                                  ? 3
                                                  : 2,
                                          crossAxisSpacing: 14,
                                          mainAxisSpacing: 14,
                                          mainAxisExtent: 262 +
                                              75 * (MediaQuery.textScalerOf(ctx).scale(1) - 1).clamp(0, 2),
                                        ),
                                        itemCount: offers.length,
                                        itemBuilder: (context, index) {
                                          final offer = offers[index];
                                          return OfferCard(
                                            offer: offer,
                                            isClaiming:
                                                _claimingOfferIds.contains(
                                              offer.id,
                                            ),
                                            compact: true,
                                            onClaim: () => _claimOffer(offer),
                                            onShowQr: () =>
                                                _openQrForOffer(offer),
                                          );
                                        },
                                      );
                                    }
                                    return ListView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: offers.length,
                                      itemBuilder: (context, index) {
                                        final offer = offers[index];
                                        return OfferCard(
                                          offer: offer,
                                          isClaiming:
                                              _claimingOfferIds.contains(
                                            offer.id,
                                          ),
                                          onClaim: () => _claimOffer(offer),
                                          onShowQr: () =>
                                              _openQrForOffer(offer),
                                        );
                                      },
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
      },
    );
  }

  Widget _buildSortChip(String value, String label, bool isDark) {
    final isSelected = _exploreSort == value;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected
              ? AppColors.darkSlate
              : (isDark ? Colors.white70 : AppColors.textSecondary),
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.primaryAmber,
      backgroundColor: isDark ? AppColors.darkSlateCard : Colors.white,
      side: BorderSide(
        color: isSelected
            ? AppColors.primaryAmberDark
            : (isDark ? AppColors.darkSlateBorder : AppColors.borderGrey),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      showCheckmark: false,
      onSelected: (_) => setState(() => _exploreSort = value),
    );
  }

  Widget _buildCampaignCard(CampaignModel campaign) {
    return GestureDetector(
      onTap: () => _showCampaignCouponsModal(context, campaign),
      child: Container(
        width: 280,
        margin: const EdgeInsets.only(left: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(campaign.imageColor), AppColors.darkSlateSurface],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.local_fire_department_rounded,
                          color: AppColors.darkAmberAccent, size: 14),
                      SizedBox(width: 4),
                      Text('حملة نشطة',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                Text(
                  campaign.discountBadge,
                  style: const TextStyle(
                      color: AppColors.darkAmberAccent,
                      fontWeight: FontWeight.w900,
                      fontSize: 12),
                ),
              ],
            ),
            Text(
              campaign.title,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    campaign.storeName,
                    style: const TextStyle(color: Colors.white70, fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'احجز الآن',
                    style: TextStyle(
                        color: AppColors.darkSlateSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: STORES / NEAR YOU (قريب منك)
  // ---------------------------------------------------------------------------
  Widget _buildNearYouStoresTab() {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<CustomerFeedProvider>(
      builder: (context, feedProvider, _) {
        final search = _searchText(_storesSearchQuery);
        final matches = feedProvider.stores.whereType<Map>().where((store) {
          final name = (store['store_name'] ?? store['name'] ?? '').toString();
          final address = (store['address'] ?? '').toString();
          final branches = store['branches'];
          return _searchText(name).contains(search) ||
              _searchText(address).contains(search) ||
              (branches is List && branches.whereType<Map>().any((branch) =>
                  _searchText((branch['address'] ?? '').toString()).contains(search)));
        }).toList();
        final location = _storeLocation;
        final stores = location == null
            ? matches
            : rankStoresByDistance(matches, location);

        return RefreshIndicator(
          onRefresh: () async {
            await feedProvider.fetchStores();
            await feedProvider.fetchFeedData();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.darkAmberAccent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.storefront_rounded,
                                  color: AppColors.darkSlateSurface, size: 22),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              loc.tr('stores_title'),
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSlateCard
                                : AppColors.primaryAmberLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${stores.length} ${loc.isArabic ? 'متاجر' : 'stores'}',
                            style: const TextStyle(
                              color: AppColors.darkAmberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Search Stores Bar
                    Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSlateCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: isDark
                                ? AppColors.darkSlateBorder
                                : AppColors.borderGrey),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on_rounded,
                              color: AppColors.darkAmberAccent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: _storesSearchController,
                              style: TextStyle(
                                  color: isDark
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                  fontSize: 13),
                              decoration: InputDecoration(
                                hintText: loc.isArabic
                                    ? 'ابحث عن متجر بالاسم أو المنطقة...'
                                    : 'Search stores by name or location...',
                                hintStyle: TextStyle(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.textMuted,
                                    fontSize: 13),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                              onChanged: (val) {
                                setState(() {
                                  _storesSearchQuery = val.trim();
                                });
                              },
                            ),
                          ),
                          if (_storesSearchQuery.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _storesSearchController.clear();
                                setState(() {
                                  _storesSearchQuery = '';
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _findingLocation ? null : _sortStoresNearMe,
                          icon: const Icon(Icons.my_location),
                          label: Text(_findingLocation
                              ? (loc.isArabic ? 'نحدد موقعك…' : 'Finding your location…')
                              : (loc.isArabic ? 'رتّب حسب الأقرب' : 'Sort by nearest')),
                        ),
                        if (location != null)
                          TextButton(
                            onPressed: () => setState(() => _storeLocation = null),
                            child: Text(loc.isArabic ? 'عرض كل المتاجر' : 'Default order'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Stores Directory List
                    if (feedProvider.isLoadingStores)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: CircularProgressIndicator(
                              color: AppColors.darkAmberAccent),
                        ),
                      )
                    else if (stores.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.darkSlateCard : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: isDark
                                  ? AppColors.darkSlateBorder
                                  : AppColors.borderGrey),
                        ),
                        child: Center(
                          child: Text(
                            loc.tr('no_stores_found'),
                            style: const TextStyle(
                                color: AppColors.darkTextSecondary,
                                fontSize: 14),
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: stores.length,
                        itemBuilder: (context, index) {
                          final store = stores[index];
                          final name =
                              store['store_name'] ?? store['name'] ?? '';
                          final address = (store['address'] ?? '').toString();
                          final kilometers = store['distance_km'] as num?;
                          final distance = location != null && kilometers != null
                              ? '${kilometers.toStringAsFixed(1)} ${loc.isArabic ? 'كم' : 'km'}'
                              : null;
                          final openHours = store['open_hours']?.toString();
                          final rating = store['rating'];

                          final hasDistance =
                              distance != null && distance.isNotEmpty;
                          final hasOpenHours =
                              openHours != null && openHours.isNotEmpty;
                          final storeId = store['id']?.toString();
                          final storeOffersCount = feedProvider.offers
                              .where((offer) => storeId != null && offer.storeId == storeId)
                              .length;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSlateCard
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                  color: isDark
                                      ? AppColors.darkSlateBorder
                                      : AppColors.borderGrey),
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
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: isDark
                                          ? AppColors.darkSlateSurface
                                          : AppColors.primaryAmberLight,
                                      child: Text(
                                        name.isNotEmpty
                                            ? name[0].toUpperCase()
                                            : 'S',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 18,
                                          color: AppColors.darkAmberAccent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name.isNotEmpty
                                                ? name
                                                : (loc.isArabic
                                                    ? 'متجر كانديلا'
                                                    : 'Candela Store'),
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: isDark
                                                  ? Colors.white
                                                  : AppColors.textPrimary,
                                            ),
                                          ),
                                          if (address.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                const Icon(
                                                    Icons.location_on_rounded,
                                                    size: 14,
                                                    color: AppColors
                                                        .darkAmberAccent),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    address,
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: AppColors
                                                            .darkTextSecondary),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (rating != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppColors.darkAmberAccent
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.star_rounded,
                                                color:
                                                    AppColors.darkAmberAccent,
                                                size: 14),
                                            const SizedBox(width: 3),
                                            Text(
                                              '$rating',
                                              style: const TextStyle(
                                                color:
                                                    AppColors.darkAmberAccent,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                const Divider(
                                    height: 1, color: AppColors.borderGrey),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          if (hasDistance) ...[
                                            const Icon(Icons.near_me_rounded,
                                                size: 14,
                                                color: AppColors.successGreen),
                                            const SizedBox(width: 4),
                                            Text(
                                              distance,
                                              style: const TextStyle(
                                                color: AppColors.successGreen,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                          ],
                                          if (hasOpenHours) ...[
                                            const Icon(
                                                Icons.access_time_rounded,
                                                size: 14,
                                                color: AppColors
                                                    .darkTextSecondary),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                openHours,
                                                style: const TextStyle(
                                                    color: AppColors
                                                        .darkTextSecondary,
                                                    fontSize: 11.5),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    // Open in Google Maps button
                                    _buildMapsButton(store, loc),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            AppColors.darkAmberAccent,
                                        foregroundColor:
                                            AppColors.darkSlateSurface,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10)),
                                      ),
                                      onPressed: () => _showStoreCouponsModal(
                                          context, store),
                                      icon: const Icon(
                                          Icons.local_offer_rounded,
                                          size: 14),
                                      label: Text(
                                        storeOffersCount > 0
                                            ? '${loc.tr('view_offers')} ($storeOffersCount)'
                                            : loc.tr('view_offers'),
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11.5),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: WALLET (العروض) - ACTIVE, USED, EXPIRED
  // ---------------------------------------------------------------------------
  Widget _buildWalletTab() {
    final loc = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<WalletProvider>(
      builder: (context, walletProvider, _) {
        List<dynamic> currentList = [];
        if (_walletSubTab == 0) {
          currentList = walletProvider.activeCoupons;
        } else if (_walletSubTab == 1) {
          currentList = walletProvider.usedCoupons;
        } else {
          currentList = walletProvider.expiredCoupons;
        }

        return RefreshIndicator(
          onRefresh: () async {
            await walletProvider.fetchWallet();
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.darkAmberAccent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                  Icons.confirmation_number_rounded,
                                  color: AppColors.darkSlateSurface,
                                  size: 22),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              loc.tr('wallet_title'),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.darkAmberAccent
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${currentList.length} ${loc.isArabic ? 'كوبون' : 'coupons'}',
                            style: const TextStyle(
                              color: AppColors.darkAmberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Sub-Tab Switcher Pills
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSlateCard : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: isDark
                                ? AppColors.darkSlateBorder
                                : AppColors.borderGrey),
                      ),
                      child: Row(
                        children: [
                          _buildWalletSubTabPill(0,
                              '${loc.tr('tab_active')} (${walletProvider.activeCoupons.length})'),
                          _buildWalletSubTabPill(1,
                              '${loc.tr('tab_used')} (${walletProvider.usedCoupons.length})'),
                          _buildWalletSubTabPill(2,
                              '${loc.tr('tab_expired')} (${walletProvider.expiredCoupons.length})'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Coupons List
                    if (walletProvider.isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(40),
                          child: CircularProgressIndicator(
                              color: AppColors.darkAmberAccent),
                        ),
                      )
                    else if (currentList.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(36),
                        decoration: BoxDecoration(
                          color:
                              isDark ? AppColors.darkSlateCard : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: isDark
                                  ? AppColors.darkSlateBorder
                                  : AppColors.borderGrey),
                        ),
                        child: Center(
                          child: Column(
                            children: [
                              const Icon(Icons.confirmation_number_outlined,
                                  color: AppColors.darkTextSecondary, size: 48),
                              const SizedBox(height: 10),
                              Text(
                                loc.tr('no_coupons_in_tab'),
                                style: const TextStyle(
                                    color: AppColors.darkTextSecondary,
                                    fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: currentList.length,
                        itemBuilder: (context, index) {
                          final coupon = currentList[index];
                          final isActive = _walletSubTab == 0;
                          final isUsed = _walletSubTab == 1;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSlateCard
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isActive
                                    ? AppColors.darkAmberAccent
                                        .withValues(alpha: 0.5)
                                    : (isDark
                                        ? AppColors.darkSlateBorder
                                        : AppColors.borderGrey),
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
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        (coupon['store_name'] ??
                                                coupon['store'] ??
                                                '')
                                            .toString(),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: isDark
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: isActive
                                            ? AppColors.successGreen
                                                .withValues(alpha: 0.15)
                                            : (isUsed
                                                ? Colors.grey
                                                    .withValues(alpha: 0.2)
                                                : AppColors.errorRed
                                                    .withValues(alpha: 0.15)),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        isActive
                                            ? loc.tr('tab_active')
                                            : (isUsed
                                                ? loc.tr('tab_used')
                                                : loc.tr('tab_expired')),
                                        style: TextStyle(
                                          color: isActive
                                              ? AppColors.successGreen
                                              : (isUsed
                                                  ? Colors.grey
                                                  : AppColors.errorRed),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  (coupon['title'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? Colors.white70
                                        : AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    if (coupon['expires'] != null ||
                                        coupon['expires_at'] != null)
                                      Text(
                                        '${loc.tr('expires_at')} ${coupon['expires'] ?? coupon['expires_at']}',
                                        style: const TextStyle(
                                            color: AppColors.darkTextSecondary,
                                            fontSize: 11.5),
                                      )
                                    else
                                      const SizedBox.shrink(),
                                    if (coupon['code'] != null)
                                      Text(
                                        coupon['code'].toString(),
                                        style: const TextStyle(
                                          color: AppColors.darkAmberAccent,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 13,
                                        ),
                                      ),
                                  ],
                                ),
                                if (isActive) ...[
                                  const SizedBox(height: 14),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          AppColors.darkAmberAccent,
                                      foregroundColor:
                                          AppColors.darkSlateSurface,
                                      minimumSize: const Size.fromHeight(42),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                    icon: const Icon(Icons.qr_code_2_rounded,
                                        size: 18),
                                    label: Text(
                                      loc.tr('show_qr_code'),
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    onPressed: () => _openQrModalSheet(
                                        initialCoupon: coupon),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWalletSubTabPill(int tabIndex, String label) {
    final isSelected = _walletSubTab == tabIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _walletSubTab = tabIndex),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.darkAmberAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: isSelected
                  ? AppColors.darkSlateSurface
                  : (isDark ? Colors.white70 : AppColors.textPrimary),
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: PROFILE & SETTINGS (القائمة)
  // ---------------------------------------------------------------------------
  Widget _buildProfileTab(dynamic user, AuthProvider auth) {
    final loc = AppLocalizations.of(context);
    final theme = Provider.of<ThemeProvider>(context);
    final localeProvider = Provider.of<LocaleProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Details Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSlateCard : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                      color: isDark
                          ? AppColors.darkSlateBorder
                          : AppColors.borderGrey),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppColors.darkAmberAccent,
                      child: Text(
                        user?.name.isNotEmpty == true
                            ? user!.name[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkSlateSurface),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ??
                                (loc.isArabic
                                    ? 'عميل كانديلا'
                                    : 'Candela Customer'),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color:
                                  isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user?.email ?? user?.phone ?? '',
                            style: const TextStyle(
                                color: AppColors.darkTextSecondary,
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Profile & Security Actions
              _buildSectionHeader(loc.isArabic
                  ? 'إعدادات الحساب والأمان'
                  : 'Account & Security Settings'),
              _buildSettingsTile(
                icon: Icons.edit_note_rounded,
                title: loc.tr('edit_profile'),
                onTap: () => EditProfileDialog.show(context),
              ),
              _buildSettingsTile(
                icon: Icons.lock_outline_rounded,
                title: loc.tr('change_password'),
                onTap: () => ChangePasswordDialog.show(context),
              ),

              const SizedBox(height: 16),
              // App Preferences
              _buildSectionHeader(
                  loc.isArabic ? 'تفضيلات التطبيق' : 'App Preferences'),
              // Dark Mode Toggle
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSlateCard : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: isDark
                          ? AppColors.darkSlateBorder
                          : AppColors.borderGrey),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.dark_mode_rounded,
                            color: AppColors.darkAmberAccent, size: 20),
                        const SizedBox(width: 12),
                        Text(
                          loc.tr('dark_mode'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    Switch(
                      value: theme.isDarkMode,
                      activeThumbColor: AppColors.darkAmberAccent,
                      onChanged: (val) => theme.toggleTheme(),
                    ),
                  ],
                ),
              ),

              // Language Switcher
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSlateCard : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: isDark
                          ? AppColors.darkSlateBorder
                          : AppColors.borderGrey),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.translate_rounded,
                            color: AppColors.darkAmberAccent, size: 20),
                        const SizedBox(width: 12),
                        Text(
                          loc.tr('language'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color:
                                isDark ? Colors.white : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => localeProvider.toggleLocale(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color:
                              AppColors.darkAmberAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.darkAmberAccent),
                        ),
                        child: Text(
                          localeProvider.isArabic ? 'English' : 'العربية',
                          style: const TextStyle(
                              color: AppColors.darkAmberAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Customer Support Ghost Button
              _buildSettingsTile(
                icon: Icons.support_agent_rounded,
                title: loc.tr('customer_support'),
                color: AppColors.successGreen,
                onTap: () => _showCustomerSupportSheet(context),
              ),

              // Switch to Merchant Portal (if eligible)
              if (auth.isMerchantAccount) ...[
                const SizedBox(height: 8),
                _buildSettingsTile(
                  icon: Icons.storefront_rounded,
                  title: loc.tr('switch_to_merchant'),
                  color: AppColors.darkAmberAccent,
                  onTap: () => auth.switchRole('merchant'),
                ),
              ],

              const SizedBox(height: 16),
              // Logout Button
              _buildSettingsTile(
                icon: Icons.logout_rounded,
                title: loc.tr('logout'),
                color: AppColors.errorRed,
                onTap: () => auth.logout(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    Color? color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final itemColor = color ?? (isDark ? Colors.white : AppColors.textPrimary);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSlateCard : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isDark ? AppColors.darkSlateBorder : AppColors.borderGrey),
      ),
      child: ListTile(
        leading:
            Icon(icon, color: color ?? AppColors.darkAmberAccent, size: 22),
        title: Text(
          title,
          style: TextStyle(
            color: itemColor,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        trailing: Icon(Icons.arrow_forward_ios_rounded,
            size: 14, color: isDark ? Colors.white38 : Colors.black38),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _buildSectionHeader(String title, {VoidCallback? onSeeAll}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final loc = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          if (onSeeAll != null)
            InkWell(
              onTap: onSeeAll,
              child: Text(
                loc.tr('see_all'),
                style: const TextStyle(
                  color: AppColors.darkAmberAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showCampaignCouponsModal(BuildContext context, CampaignModel campaign) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<CustomerFeedProvider>(
          builder: (context, feedProvider, _) {
            final offers = feedProvider.offers
                .where(
                  (o) =>
                      o.campaignId == campaign.id ||
                      (o.couponId != null && o.couponId == campaign.couponId),
                )
                .toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: const BoxDecoration(
                color: AppColors.darkSlateSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.white30,
                          borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    campaign.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    campaign.storeName,
                    style: const TextStyle(
                        color: AppColors.darkAmberAccent,
                        fontSize: 13,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: offers.isEmpty
                        ? const Center(
                            child: Text('لا توجد عروض مخصصة لهذه الحملة حالياً',
                                style: TextStyle(color: Colors.white60)),
                          )
                        : ListView.builder(
                            itemCount: offers.length,
                            itemBuilder: (context, idx) {
                              final offer = offers[idx];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: OfferCard(
                                  offer: offer,
                                  isClaiming: _claimingOfferIds.contains(
                                    offer.id,
                                  ),
                                  onClaim: () {
                                    _claimOffer(offer);
                                    Navigator.pop(ctx);
                                  },
                                  onShowQr: () {
                                    Navigator.pop(ctx);
                                    _openQrForOffer(offer);
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showStoreCouponsModal(BuildContext context, dynamic store) {
    final loc = AppLocalizations.of(context);
    final storeName = (store['store_name'] ?? store['name'] ?? '').toString();
    final address = (store['address'] ?? '').toString();
    final storeId = store['id']?.toString() ?? store['store_id']?.toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer<CustomerFeedProvider>(
          builder: (context, feedProvider, _) {
            final storeOffers = feedProvider.offers
                .where(
                  (o) => storeId != null && o.storeId != null
                      ? o.storeId == storeId
                      : storeName.isNotEmpty &&
                          o.storeName.toLowerCase() == storeName.toLowerCase(),
                )
                .toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: const BoxDecoration(
                color: AppColors.darkSlateSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                          color: Colors.white30,
                          borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: const BoxDecoration(
                          color: AppColors.darkAmberAccent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.storefront_rounded,
                            color: AppColors.darkSlateSurface, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              storeName.isNotEmpty
                                  ? storeName
                                  : (loc.isArabic
                                      ? 'متجر كانديلا'
                                      : 'Candela Store'),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            if (address.isNotEmpty)
                              Text(
                                address,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    loc.isArabic ? 'عروض المتجر' : 'Store offers',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: storeOffers.isEmpty
                        ? Center(
                            child: Text(
                                loc.isArabic ? 'لا توجد عروض لهذا المتجر حالياً.' : 'This store has no current offers.',
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 13)),
                          )
                        : ListView.builder(
                            itemCount: storeOffers.length,
                            itemBuilder: (context, index) {
                              final offer = storeOffers[index];
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: OfferCard(
                                  offer: offer,
                                  isClaiming: _claimingOfferIds.contains(
                                    offer.id,
                                  ),
                                  onClaim: () {
                                    _claimOffer(offer);
                                    Navigator.pop(ctx);
                                  },
                                  onShowQr: () {
                                    Navigator.pop(ctx);
                                    _openQrForOffer(offer);
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
