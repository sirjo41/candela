import 'package:flutter/material.dart';

/// Bilingual localization manager providing Arabic & English strings.
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('ar'));
  }

  bool get isArabic => locale.languageCode == 'ar';
  TextDirection get textDirection =>
      isArabic ? TextDirection.rtl : TextDirection.ltr;

  static final Map<String, Map<String, String>> _localizedValues = {
    'ar': {
      // Navigation
      'nav_explore': 'استكشف',
      'nav_stores': 'قريب منك',
      'nav_qr': 'كود الاستخدام',
      'nav_wallet': 'المحفظة',
      'nav_profile': 'القائمة',
      'merchant_dashboard': 'الرئيسية',
      'merchant_offers': 'إدارة العروض',
      'merchant_scanner': 'مسح الكود',
      'merchant_ledger': 'سجل الاسترداد',
      'merchant_settings': 'الإعدادات',

      // Home & Search
      'search_placeholder': 'ابحث عن عرض أو متجر...',
      'exclusive_promos': 'الحملات',
      'featured_stores': 'المتاجر',
      'top_offers': 'العروض',
      'see_all': 'عرض الكل',
      'claim_coupon': 'احجز الكوبون',
      'add_to_wallet': 'إضافة إلى المحفظة',
      'coupon_claimed': 'تمت الإضافة للمحفظة بنجاح!',
      'active_campaign': 'حملة نشطة',
      'expires_in': 'ينتهي خلال',
      'days': 'أيام',
      'no_active_campaigns': 'لا توجد حملات نشطة حالياً',
      'no_active_offers': 'لا توجد عروض نشطة حالياً',

      // Near You / Stores
      'stores_title': 'المتاجر القريبة',
      'open_hours': 'ساعات العمل',
      'km_away': 'كم بالقرب منك',
      'view_offers': 'عروض المتجر',
      'no_stores_found': 'لا توجد متاجر مطابقة لبحثك',

      // QR Pass & Bottom Sheet
      'qr_pass_title': 'رمز الاستخدام',
      'qr_pass_subtitle': 'أظهر هذا الرمز عند الدفع في المتجر.',
      'qr_anti_fraud_badge': 'يتجدد الرمز تلقائياً',
      'qr_refreshing_in': 'يتجدد خلال',
      'seconds': 'ثانية',
      'qr_refresh_now': 'تحديث الرمز',
      'no_active_coupon_selected': 'لا يوجد كوبون محدد',
      'select_coupon_from_wallet': 'اختر كوبوناً من محفظتك.',

      // Wallet
      'wallet_title': 'محفظة الكوبونات',
      'tab_active': 'النشطة',
      'tab_used': 'المستعملة',
      'tab_expired': 'المنتهية',
      'show_qr_code': 'استخدم',
      'redeemed_at': 'تم الاسترداد في:',
      'expires_at': 'تاريخ الانتهاء:',
      'no_coupons_in_tab': 'لا توجد كوبونات في هذا القسم',

      // Profile & Rewards
      'profile_title': 'الحساب',
      'loyalty_center': 'النقاط',
      'current_points': 'رصيد النقاط',
      'candela_points': 'نقطة',
      'tier_gold': 'ذهبي',
      'tier_silver': 'فضي',
      'earn_shopping': 'تسوق من المتاجر',
      'earn_coupons': 'استخدم الكوبونات',
      'earn_invite': 'دعوة الأصدقاء',
      'redeem_points': 'استبدال النقاط',
      'edit_profile': 'تعديل الحساب',
      'change_password': 'تغيير كلمة المرور',
      'customer_support': 'الدعم',
      'dark_mode': 'الوضع الداكن',
      'language': 'اللغة',
      'switch_to_merchant': 'حساب التاجر',
      'logout': 'تسجيل الخروج',

      // Edit Profile & Password
      'full_name': 'الاسم الكامل',
      'email': 'البريد الإلكتروني',
      'phone': 'رقم الهاتف',
      'current_password': 'كلمة المرور الحالية',
      'new_password': 'كلمة المرور الجديدة',
      'confirm_password': 'تأكيد كلمة المرور الجديدة',
      'save_changes': 'حفظ التغييرات',
      'cancel': 'إلغاء',
      'password_changed_success': 'تم تغيير كلمة المرور بنجاح!',
      'profile_updated_success': 'تم تحديث البيانات بنجاح!',

      // Merchant
      'merchant_portal': 'لوحة التاجر',
      'total_redemptions': 'عمليات الاسترداد',
      'total_fees_charged': 'الرسوم',
      'today_redemptions': 'اليوم',
      'wallet_balance': 'رصيد المحفظة',
      'charge_wallet': 'شحن المحفظة',
      'redemption_ledger_title': 'سجل الاسترداد',
      'customer': 'العميل',
      'branch': 'الفرع',
      'points_awarded': 'النقاط الممنوحة',
      'fee_charged': 'الرسوم المقتطعة',
      'filter_branch': 'تصفية حسب الفرع',
      'all_branches': 'جميع الفروع',
      'scan_qr_title': 'مسح الكوبون',
      'scan_instructions': 'وجّه الكاميرا نحو رمز العميل.',
      'enter_code_manually': 'أو أدخل الكود يدوياً',
      'verify_button': 'تحقق',
      'verification_success': 'تم الاسترداد',
      'verification_failed': 'فشل التحقق',
    },
    'en': {
      // Navigation
      'nav_explore': 'Explore',
      'nav_stores': 'Near You',
      'nav_qr': 'QR Pass',
      'nav_wallet': 'Wallet',
      'nav_profile': 'Profile',
      'merchant_dashboard': 'Dashboard',
      'merchant_offers': 'Manage Offers',
      'merchant_scanner': 'Scan QR',
      'merchant_ledger': 'Ledger',
      'merchant_settings': 'Settings',

      // Home & Search
      'search_placeholder': 'Search offers or stores...',
      'exclusive_promos': 'Campaigns',
      'featured_stores': 'Stores',
      'top_offers': 'Offers',
      'see_all': 'See All',
      'claim_coupon': 'Claim Coupon',
      'add_to_wallet': 'Add to Wallet',
      'coupon_claimed': 'Successfully added to wallet!',
      'active_campaign': 'Active Campaign',
      'expires_in': 'Expires in',
      'days': 'days',
      'no_active_campaigns': 'No active campaigns right now',
      'no_active_offers': 'No active offers right now',

      // Near You / Stores
      'stores_title': 'Nearby stores',
      'open_hours': 'Operating Hours',
      'km_away': 'km away',
      'view_offers': 'Store Offers',
      'no_stores_found': 'No stores match your search',

      // QR Pass & Bottom Sheet
      'qr_pass_title': 'Coupon code',
      'qr_pass_subtitle': 'Show this code at checkout.',
      'qr_anti_fraud_badge': 'Code refreshes automatically',
      'qr_refreshing_in': 'Refreshes in',
      'seconds': 's',
      'qr_refresh_now': 'Refresh',
      'no_active_coupon_selected': 'No coupon selected',
      'select_coupon_from_wallet': 'Pick a coupon from your wallet.',

      // Wallet
      'wallet_title': 'Coupon Wallet',
      'tab_active': 'Active',
      'tab_used': 'Used',
      'tab_expired': 'Expired',
      'show_qr_code': 'Use',
      'redeemed_at': 'Redeemed on:',
      'expires_at': 'Expires on:',
      'no_coupons_in_tab': 'No coupons in this category',

      // Profile & Rewards
      'profile_title': 'Account',
      'loyalty_center': 'Points',
      'current_points': 'Points balance',
      'candela_points': 'points',
      'tier_gold': 'Gold',
      'tier_silver': 'Silver',
      'earn_shopping': 'Shop at stores',
      'earn_coupons': 'Use coupons',
      'earn_invite': 'Invite friends',
      'redeem_points': 'Redeem points',
      'edit_profile': 'Edit profile',
      'change_password': 'Change password',
      'customer_support': 'Support',
      'dark_mode': 'Dark mode',
      'language': 'Language',
      'switch_to_merchant': 'Merchant account',
      'logout': 'Log out',

      // Edit Profile & Password
      'full_name': 'Full Name',
      'email': 'Email Address',
      'phone': 'Phone Number',
      'current_password': 'Current Password',
      'new_password': 'New Password',
      'confirm_password': 'Confirm New Password',
      'save_changes': 'Save Changes',
      'cancel': 'Cancel',
      'password_changed_success': 'Password changed successfully!',
      'profile_updated_success': 'Profile updated successfully!',

      // Merchant
      'merchant_portal': 'Merchant',
      'total_redemptions': 'Redemptions',
      'total_fees_charged': 'Fees',
      'today_redemptions': 'Today',
      'wallet_balance': 'Wallet',
      'charge_wallet': 'Top up',
      'redemption_ledger_title': 'Redemption history',
      'customer': 'Customer',
      'branch': 'Branch',
      'points_awarded': 'Points Awarded',
      'fee_charged': 'Fee Deducted',
      'filter_branch': 'Filter by Branch',
      'all_branches': 'All Branches',
      'scan_qr_title': 'Scan coupon',
      'scan_instructions': 'Point the camera at the customer code.',
      'enter_code_manually': 'Or enter the code',
      'verify_button': 'Verify',
      'verification_success': 'Redeemed',
      'verification_failed': 'Verification failed',
    }
  };

  String tr(String key) {
    return _localizedValues[locale.languageCode]?[key] ??
        _localizedValues['ar']?[key] ??
        key;
  }
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['ar', 'en'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    return AppLocalizations(locale);
  }

  @override
  bool shouldReload(AppLocalizationsDelegate old) => false;
}
