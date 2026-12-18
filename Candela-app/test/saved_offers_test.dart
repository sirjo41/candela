import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:candela_app/core/network/api_client.dart';
import 'package:candela_app/features/customer/models/offer_model.dart';
import 'package:candela_app/features/customer/models/store_directory.dart';
import 'package:candela_app/features/customer/providers/saved_offers_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SavedOffersApi implements HttpClientAdapter {
  final Set<int> ids = {};
  Completer<ResponseBody>? pendingRead;
  bool rejectWrite = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') {
      final pending = pendingRead;
      if (pending != null) {
        pendingRead = null;
        return pending.future;
      }
      return getResult(ids);
    }
    if (rejectWrite) return ResponseBody.fromString('', 500);
    final id = int.parse(options.path.split('/').last);
    if (options.method == 'PUT') {
      ids.add(id);
    } else {
      ids.remove(id);
    }
    return ResponseBody.fromString('', 204);
  }

  ResponseBody getResult(Iterable<int> result) => ResponseBody.fromString(
        jsonEncode({'offer_ids': result.toList()}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType]
        },
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _SavedOffersApi api;
  late SavedOffersProvider saved;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = _SavedOffersApi();
    final dio = Dio(BaseOptions(baseUrl: 'https://candela.example'));
    dio.httpClientAdapter = api;
    saved = SavedOffersProvider(client: ApiClient(client: dio));
    addTearDown(saved.dispose);
  });

  test('saving and removing an offer use confirmed server state', () async {
    await saved.selectCustomer('10');
    api.rejectWrite = true;
    expect(await saved.toggle('5'), isFalse);
    expect(saved.isSaved('5'), isFalse);
    api.rejectWrite = false;
    expect(await saved.toggle('5'), isTrue);
    expect(saved.isSaved('5'), isTrue);
    await saved.refresh();
    expect(saved.isSaved('5'), isTrue);
    expect(await saved.toggle('5'), isTrue);
    expect(saved.isSaved('5'), isFalse);
  });

  test('a stale response cannot populate another customer’s saved offers',
      () async {
    final pending = Completer<ResponseBody>();
    api.pendingRead = pending;
    final old = saved.selectCustomer('1');
    await Future<void>.delayed(Duration.zero);
    await saved.selectCustomer('2');
    pending.complete(api.getResult([17]));
    await old;
    expect(saved.isSaved('17'), isFalse);
  });

  test('nearby sorting selects the closest branch and keeps unlocated stores',
      () {
    final stores = [
      {'id': 1, 'name': 'Unknown'},
      {'id': 2, 'latitude': 26, 'longitude': 31},
      {
        'id': 3,
        'latitude': 27,
        'longitude': 31,
        'branches': [
          {'latitude': '25.001', 'longitude': '31', 'address': 'Nearby branch'},
        ],
      },
    ];
    final ranked = rankStoresByDistance(
      stores,
      (latitude: 25, longitude: 31),
    );
    expect(ranked.map((store) => store['id']), [3, 2, 1]);
    expect(ranked.first['address'], 'Nearby branch');
    expect(ranked.last['distance_km'], isNull);
  });

  test('offer labels never invent discounts or compare currency as percent',
      () {
    expect(OfferModel.formatDiscountBadge(null), isEmpty);
    expect(
        OfferModel.formatDiscountBadge(null,
            discountType: 'fixed_amount', discountValue: 20),
        '20 د.ل');
    final offer = OfferModel.fromJson({
      'id': 1,
      'discount_badge': '20 د.ل',
      'original_price': 100,
      'final_price': 80,
    });
    expect(offer.percentageSavings, 20);
    final rateOnly = OfferModel.fromJson({
      'id': 3,
      'discount_badge': 'Special offer',
      'discount_type': 'percentage',
      'discount_rate': '18',
    });
    expect(rateOnly.percentageSavings, 18);
    expect(
        OfferModel.fromJson({'id': 2, 'discount_badge': '20 د.ل'})
            .percentageSavings,
        0);
  });
}
