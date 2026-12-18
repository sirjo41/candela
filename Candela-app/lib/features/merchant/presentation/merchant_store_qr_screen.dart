import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/utils/currency_formatter.dart';
import '../providers/merchant_provider.dart';

class MerchantStoreQrScreen extends StatefulWidget {
  const MerchantStoreQrScreen({super.key});

  @override
  State<MerchantStoreQrScreen> createState() => _MerchantStoreQrScreenState();
}

class _MerchantStoreQrScreenState extends State<MerchantStoreQrScreen> {
  Timer? _poll;
  Timer? _hideNotice;
  int? _lastCount;
  bool _newRedemption = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refresh());
    });
    _poll = Timer.periodic(const Duration(seconds: 15), (_) => _checkHistory());
  }

  Future<void> _refresh() async {
    final merchant = context.read<MerchantProvider>();
    await Future.wait([merchant.fetchStoreQrData(), _checkHistory()]);
  }

  Future<void> _checkHistory() async {
    if (!mounted || _checking) return;
    _checking = true;
    final merchant = context.read<MerchantProvider>();
    try {
      await merchant.fetchRedemptionHistory();
      if (!mounted) return;
      final count =
          int.tryParse('${merchant.historySummary['total_redemptions']}');
      if (count == null) return;
      if (_lastCount != null && count > _lastCount!) {
        setState(() => _newRedemption = true);
        unawaited(HapticFeedback.mediumImpact());
        _hideNotice?.cancel();
        _hideNotice = Timer(const Duration(seconds: 5), () {
          if (mounted) setState(() => _newRedemption = false);
        });
      }
      _lastCount = count;
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _hideNotice?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final merchant = context.watch<MerchantProvider>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final qr = merchant.storeQrData;
    final payload = (qr['qr_data'] as String?) ?? '';
    final name = (qr['store_name'] as String?) ?? merchant.storeName;
    final balance =
        double.tryParse('${qr['wallet_balance']}') ?? merchant.walletBalance;
    final fee = double.tryParse('${qr['redemption_fee']}') ??
        merchant.redemptionFeeRate;
    final today = merchant.historySummary['today_redemptions'] ?? 0;
    final total = merchant.historySummary['total_redemptions'] ??
        merchant.totalRedemptions;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text('رمز QR المتجر',
                              style: theme.textTheme.headlineSmall)),
                      IconButton(
                        tooltip: 'تحديث رمز المتجر',
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_newRedemption) ...[
                    Semantics(
                      liveRegion: true,
                      child: Card(
                        color: colors.primaryContainer,
                        child: const ListTile(
                          leading: Icon(Icons.check_circle_outline),
                          title: Text('تم استرداد كوبون جديد'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          if (name.isNotEmpty)
                            Text(name, style: theme.textTheme.titleLarge),
                          const SizedBox(height: 8),
                          if (merchant.isLoadingStoreQr)
                            const Padding(
                              padding: EdgeInsets.all(48),
                              child: CircularProgressIndicator(),
                            )
                          else if (payload.isEmpty)
                            OutlinedButton.icon(
                              onPressed: merchant.fetchStoreQrData,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('إعادة تحميل الرمز'),
                            )
                          else
                            Semantics(
                              label: 'رمز المتجر للعميل',
                              image: true,
                              child: QrImageView(
                                data: payload,
                                size: 212,
                                backgroundColor: Colors.white,
                              ),
                            ),
                          const SizedBox(height: 8),
                          const Text(
                            'اعرض الرمز عند الدفع ليختار العميل كوبونه ويؤكد الاسترداد.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading:
                              const Icon(Icons.account_balance_wallet_outlined),
                          title: const Text('رصيد المحفظة'),
                          trailing: Text(CurrencyFormatter.format(balance,
                              isArabic: true)),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.receipt_long_outlined),
                          title: const Text('رسوم الاسترداد'),
                          trailing: Text(
                              CurrencyFormatter.format(fee, isArabic: true)),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(Icons.today_outlined),
                          title: const Text('الاستردادات اليوم / الإجمالي'),
                          trailing: Text('$today / $total'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
