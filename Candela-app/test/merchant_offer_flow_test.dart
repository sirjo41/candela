import 'dart:convert';
import 'dart:typed_data';

import 'package:candela_app/core/network/api_client.dart';
import 'package:candela_app/features/merchant/models/merchant_offer_form.dart';
import 'package:candela_app/features/merchant/providers/merchant_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MerchantApi implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  bool rejectUpdate = false;
  bool funded = true;
  String? editedTitle;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.path;
    if (path == '/merchant/dashboard') {
      return _response({
        'wallet_balance': funded ? '75.00' : '0.00',
        'offer_creation_fee': '50.00',
        'can_publish_offer': funded,
      });
    }
    if (path == '/merchant/offers') {
      return _response({
        'data': [
          {'id': 7, 'title': editedTitle ?? 'Original title', 'status': 'active'},
        ],
      });
    }
    if (path == '/merchant/offers/7/update') {
      if (rejectUpdate) return _response({'message': 'Update rejected'}, 422);
      editedTitle = (options.data as Map)['title'] as String;
      return _response({
        'data': {'id': 7, 'title': editedTitle, 'status': 'active'},
      });
    }
    if (path == '/merchant/offers/create') {
      if (!funded) {
        return _response({'error_code': 'INSUFFICIENT_FEE_BALANCE'}, 402);
      }
      return _response({
        'data': {'id': 8, 'title': 'New offer', 'status': 'active'},
      }, 201);
    }
    throw StateError('Unexpected request: $path');
  }

  ResponseBody _response(Map<String, dynamic> data, [int status = 200]) =>
      ResponseBody.fromString(
        jsonEncode(data),
        status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
      );

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MerchantProvider merchant;
  late _MerchantApi api;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    api = _MerchantApi();
    final client = Dio(BaseOptions(baseUrl: 'https://candela.example'));
    client.httpClientAdapter = api;
    merchant = MerchantProvider(apiClient: ApiClient(client: client));
  });

  tearDown(() => merchant.dispose());

  test('keeps the last saved offer if the server rejects an edit', () async {
    await merchant.fetchMerchantOffers();
    api.rejectUpdate = true;
    expect(await merchant.updateOffer('7', {'title': 'Rejected edit'}), isFalse);
    expect(merchant.merchantOffers.single.title, 'Original title');
    expect(merchant.errorMessage, 'Update rejected');

    api.rejectUpdate = false;
    expect(await merchant.updateOffer('7', {'title': 'Saved edit'}), isTrue);
    expect(merchant.merchantOffers.single.title, 'Saved edit');
  });

  test('refreshes eligibility when a wallet runs out before publish', () async {
    expect(await merchant.fetchDashboardMetrics(), isTrue);
    expect(merchant.canPublishOffer, isTrue);
    expect(merchant.offerCreationFee, 50);

    api.funded = false;
    expect(await merchant.createOffer(MerchantOfferForm()), isFalse);
    expect(merchant.requiresWalletFunding, isTrue);
    expect(merchant.canPublishOffer, isFalse);
    expect(merchant.walletBalance, 0);
  });

  test('publishes an image as multipart with offer terms', () async {
    final image = XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'offer.png', path: 'offer.png');
    final offer = MerchantOfferForm(title: 'New offer', terms: 'In store only');
    expect(await merchant.createOffer(offer, image: image), isTrue);

    final post = api.requests.singleWhere((r) => r.path == '/merchant/offers/create');
    final data = post.data as FormData;
    expect(Map.fromEntries(data.fields)['terms'], 'In store only');
    expect(data.files.single.key, 'image');
    expect(data.files.single.value.filename, 'offer.png');
  });
}
