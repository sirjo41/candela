import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/utils/currency_formatter.dart';
import '../providers/merchant_provider.dart';

class MerchantSubscriptionScreen extends StatefulWidget {
  const MerchantSubscriptionScreen({super.key});

  @override
  State<MerchantSubscriptionScreen> createState() =>
      _MerchantSubscriptionScreenState();
}

class _MerchantSubscriptionScreenState extends State<MerchantSubscriptionScreen> {
  late Future<Map<String, dynamic>> _contacts;

  @override
  void initState() {
    super.initState();
    _contacts = context.read<MerchantProvider>().fetchFundingContacts();
  }

  Future<void> _openContact(Uri destination) async {
    try {
      if (await launchUrl(destination, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // The device may have no handler for this contact method.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تعذر فتح وسيلة الاتصال على هذا الجهاز.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final merchant = context.watch<MerchantProvider>();
    final balance = CurrencyFormatter.format(merchant.walletBalance, isArabic: true);
    final fee = CurrencyFormatter.format(merchant.offerCreationFee, isArabic: true);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الاشتراك وشحن المحفظة')),
        body: RefreshIndicator(
          onRefresh: merchant.fetchDashboardMetrics,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.account_balance_wallet_outlined),
                  title: const Text('الرصيد المتاح'),
                  subtitle: Text('رسوم إطلاق عرض: $fee'),
                  trailing: Text(balance, style: Theme.of(context).textTheme.titleMedium),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                merchant.canPublishOffer == false
                    ? 'اشحن المحفظة قبل إطلاق عرض جديد.'
                    : 'تواصل مع فريق كانديلا لإدارة اشتراك المتجر أو شحن المحفظة.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              FutureBuilder<Map<String, dynamic>>(
                future: _contacts,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final data = snapshot.data ?? const {};
                  final whatsapp = (data['whatsapp'] as String?)?.replaceAll(RegExp(r'\D'), '');
                  final phone = (data['phone'] as String?)?.trim();
                  final email = (data['email'] as String?)?.trim();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (whatsapp?.isNotEmpty == true)
                        OutlinedButton.icon(
                          onPressed: () => _openContact(Uri.https('wa.me', '/$whatsapp')),
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('تواصل عبر واتساب'),
                        ),
                      if (phone?.isNotEmpty == true)
                        OutlinedButton.icon(
                          onPressed: () => _openContact(Uri(scheme: 'tel', path: phone)),
                          icon: const Icon(Icons.phone_outlined),
                          label: Text('اتصل بالدعم: $phone'),
                        ),
                      if (email?.isNotEmpty == true)
                        OutlinedButton.icon(
                          onPressed: () => _openContact(Uri(scheme: 'mailto', path: email)),
                          icon: const Icon(Icons.mail_outline),
                          label: Text(email!),
                        ),
                      if (snapshot.hasError)
                        TextButton(
                          onPressed: () => setState(() => _contacts = merchant.fetchFundingContacts()),
                          child: const Text('تعذر تحميل بيانات الدعم. أعد المحاولة'),
                        )
                      else if (whatsapp?.isNotEmpty != true &&
                          phone?.isNotEmpty != true &&
                          email?.isNotEmpty != true)
                        const Text('طرق التواصل للشحن غير متاحة حالياً. تواصل مع مسؤول المتجر.'),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: () async {
                  final refreshed = await merchant.fetchDashboardMetrics();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(refreshed ? 'تم تحديث الرصيد.' : 'تعذر تحديث الرصيد. حاول مرة أخرى.'),
                  ));
                },
                icon: const Icon(Icons.refresh),
                label: const Text('تحديث الرصيد'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
