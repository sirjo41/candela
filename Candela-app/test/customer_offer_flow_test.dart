import 'dart:async';

import 'package:candela_app/core/localization/app_localizations.dart';
import 'package:candela_app/core/network/api_client.dart';
import 'package:candela_app/features/customer/models/campaign_model.dart';
import 'package:candela_app/features/customer/models/offer_model.dart';
import 'package:candela_app/features/customer/presentation/customer_scan_merchant_screen.dart';
import 'package:candela_app/features/customer/presentation/widgets/hero_promo_banner.dart';
import 'package:candela_app/features/customer/presentation/widgets/offer_detail_bottom_sheet.dart';
import 'package:candela_app/features/customer/providers/customer_feed_provider.dart';
import 'package:candela_app/features/customer/providers/wallet_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('refresh replaces edited offers and drops cancelled offers', () async {
    var rows = [
      _offerJson(3, title: 'Original title'),
      _offerJson(5, title: 'Cancelled later', category: 'beauty'),
    ];
    final feed = CustomerFeedProvider(
      apiClient: _api((request, handler) => handler.resolve(
            Response(
                requestOptions: request, statusCode: 200, data: {'data': rows}),
          )),
      loadOnCreate: false,
    );
    addTearDown(feed.dispose);

    await feed.fetchFeedData();
    expect(feed.filteredOffers.map((offer) => offer.id), ['3', '5']);
    feed.selectCategory('Restaurants');
    expect(feed.filteredOffers.single.title, 'Original title');

    rows = [_offerJson(3, title: 'Edited title')];
    await feed.fetchFeedData();
    feed.selectCategory(CustomerFeedProvider.allCategories);
    expect(feed.filteredOffers.single.title, 'Edited title');
    expect(feed.activeOffer('5'), isNull);
  });

  test('coalesces duplicate taps and matches the booked coupon to the offer',
      () async {
    final requested = <String>[];
    final release = Completer<void>();
    final wallet = WalletProvider(
      apiClient: _api((request, handler) async {
        requested.add(request.path);
        if (request.method == 'POST') {
          await release.future;
          handler.resolve(Response(
            requestOptions: request,
            statusCode: 201,
            data: {
              'success': true,
              'claimed_coupon': {'id': 10, 'coupon_id': 80, 'offer_id': 3},
            },
          ));
        } else {
          handler.resolve(Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'wallet': {
                'active': [
                  // The first entry's claimed row ID happens to equal the offer ID.
                  {'id': 3, 'coupon_id': 70, 'title': 'Same title'},
                  {
                    'id': 10,
                    'coupon_id': 80,
                    'offer_id': 3,
                    'title': 'Same title'
                  },
                ],
              },
            },
          ));
        }
      }),
    );
    addTearDown(wallet.dispose);

    final offer = OfferModel.fromJson(_offerJson(3, title: 'Same title'));
    final first = wallet.claimOffer(offer);
    final second = wallet.claimOffer(offer);
    expect(first, same(second));
    release.complete();

    expect(await first, isTrue);
    expect(requested, ['/customer/offers/3/claim', '/customer/wallet']);
    expect(wallet.activeCouponForOffer(offer)?['coupon_id'], 80);
  });

  test('returns a usable redemption error for a non-JSON gateway response',
      () async {
    final wallet = WalletProvider(
      apiClient: _api((request, handler) => handler.reject(
            DioException.badResponse(
              statusCode: 502,
              requestOptions: request,
              response: Response(
                requestOptions: request,
                statusCode: 502,
                data: 'Bad Gateway',
              ),
            ),
          )),
    );
    addTearDown(wallet.dispose);
    final result = await wallet.redeemCouponAtStore(
      storeQrData: 'signed-store-code',
      couponId: 80,
    );
    expect(result['success'], isFalse);
    expect(result['message'], isA<String>());
  });

  testWidgets('details, terms and store information open independently',
      (tester) async {
    var rows = [_offerJson(3, title: 'Lunch deal')];
    final feed = CustomerFeedProvider(
      apiClient: _api((request, handler) => handler.resolve(
            Response(
                requestOptions: request, statusCode: 200, data: {'data': rows}),
          )),
      loadOnCreate: false,
    );
    addTearDown(feed.dispose);
    await tester.runAsync(feed.fetchFeedData);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: feed,
        child: _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => OfferDetailBottomSheet.show(
                context,
                offer: feed.offers.single,
                onClaim: () {},
                onShowQr: () {},
              ),
              child: const Text('Open offer'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open offer'));
    await tester.pumpAndSettle();
    expect(find.text('Offer description'), findsOneWidget);

    await tester.tap(find.text('Terms'));
    await tester.pumpAndSettle();
    expect(find.text('One coupon per customer'), findsOneWidget);
    expect(find.text('Offer description'), findsNothing);

    await tester.tap(find.text('Store'));
    await tester.pumpAndSettle();
    expect(find.text('11 Market Street'), findsOneWidget);
    expect(find.text('One coupon per customer'), findsNothing);

    rows = [];
    await tester.runAsync(feed.fetchFeedData);
    await tester.pumpAndSettle();
    final action = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Offer unavailable'),
    );
    expect(action.onPressed, isNull);
  });

  testWidgets('Explore rotates to campaigns and preserves the coupon shortcut',
      (tester) async {
    var usedCoupon = false;
    final campaign =
        CampaignModel.fromJson(_offerJson(3, title: 'Weekend promo'));
    await tester.pumpWidget(
      _app(
        HeroPromoBanner(
          campaigns: [campaign],
          onQrPassTap: () => usedCoupon = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use your coupon'));
    expect(usedCoupon, isTrue);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Weekend promo'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Use your coupon'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Explore uses active offers when no campaigns are available',
      (tester) async {
    final offer = OfferModel.fromJson(_offerJson(3, title: 'Today’s deal'));
    OfferModel? opened;
    await tester.pumpWidget(
      _app(
        HeroPromoBanner(
          featuredOffers: [offer],
          onOfferTap: (item) => opened = item,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today’s deal'));
    expect(opened, same(offer));
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('empty scanner wallet has no spinner and can be dismissed',
      (tester) async {
    final originalScanner = MobileScannerPlatform.instance;
    MobileScannerPlatform.instance = _ManualScannerPlatform();
    addTearDown(() => MobileScannerPlatform.instance = originalScanner);

    final wallet = WalletProvider();
    addTearDown(wallet.dispose);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: wallet,
        child: _app(const CustomerScanMerchantScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      '{"type":"store","store_id":5,"store_name":"Test Store"}',
    );

    for (var attempt = 0; attempt < 2; attempt++) {
      await tester.tap(find.text('تحقق'));
      await tester.pumpAndSettle();
      expect(find.text('لا يوجد كوبونات نشطة'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('حسناً'));
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _app(Widget content) => MaterialApp(
      localizationsDelegates: const [AppLocalizationsDelegate()],
      home: Scaffold(body: content),
    );

ApiClient _api(
  void Function(RequestOptions, RequestInterceptorHandler) respond,
) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'));
  dio.interceptors.add(InterceptorsWrapper(onRequest: respond));
  return ApiClient(client: dio);
}

Map<String, dynamic> _offerJson(
  int id, {
  required String title,
  String category = 'restaurants',
}) =>
    {
      'id': id,
      'coupon_id': id == 3 ? 80 : 81,
      'store_name': 'Test Cafe',
      'branch_location': 'Downtown',
      'store_address': '11 Market Street',
      'title': title,
      'description': 'Offer description',
      'terms': 'One coupon per customer',
      'category': category,
      'discount_rate': 10,
      'valid_until': '2099-12-31T23:59:00Z',
      'is_active': true,
    };

class _ManualScannerPlatform extends MobileScannerPlatform {
  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Future<Never> start(Object options) async {
    throw const MobileScannerException(
      errorCode: MobileScannerErrorCode.unsupported,
    );
  }

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {}
}
