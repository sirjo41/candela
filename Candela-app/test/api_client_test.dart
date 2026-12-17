import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:candela_app/core/network/api_client.dart';
import 'package:candela_app/core/storage/auth_storage.dart';
import 'package:candela_app/features/customer/providers/wallet_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('sends the saved token as a bearer authorization header', () async {
    await AuthStorage.saveToken('test-token');
    final adapter = _FakeAdapter((_) => _jsonResponse({'ok': true}));
    final apiClient = _apiClient(adapter);

    await apiClient.dio.get('/health');

    expect(
      adapter.requests.single.headers['Authorization'],
      'Bearer test-token',
    );
  });

  test('uses a session-only token when Remember Me is off', () async {
    await AuthStorage.saveToken('old-token');
    await AuthStorage.saveUserData('old-user');
    await AuthStorage.saveToken('session-token', persist: false);
    addTearDown(AuthStorage.clearSession);
    final adapter = _FakeAdapter((_) => _jsonResponse({'ok': true}));

    await _apiClient(adapter).dio.get('/customer/wallet');

    expect(adapter.requests.single.headers['Authorization'], 'Bearer session-token');
    expect(await AuthStorage.getUserData(), isNull);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('candela_bearer_token'), isNull);
  });

  test('clears the saved token when the API returns unauthorized', () async {
    await AuthStorage.saveToken('expired-token');
    final adapter = _FakeAdapter(
      (_) => _jsonResponse({'message': 'Unauthenticated'}, statusCode: 401),
    );
    final apiClient = _apiClient(adapter);

    await expectLater(
      apiClient.dio.get('/customer/profile'),
      throwsA(isA<DioException>()),
    );

    expect(await AuthStorage.getToken(), isNull);
  });

  test('loads and validates the customer wallet API response', () async {
    final adapter = _FakeAdapter(
      (_) => _jsonResponse({
        'wallet': {
          'active': [
            {'id': 12, 'coupon_id': 12, 'title': 'Lunch deal'},
          ],
          'used': [
            {'id': 8, 'coupon_id': 8, 'title': 'Used deal'},
          ],
          'expired': <Map<String, dynamic>>[],
        },
      }),
    );
    final provider = WalletProvider(
      apiClient: _apiClient(adapter),
      loadOnCreate: false,
    );
    addTearDown(provider.dispose);

    await provider.fetchWallet();

    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNull);
    expect(provider.activeCoupons.single['title'], 'Lunch deal');
    expect(provider.usedCoupons.single['title'], 'Used deal');
    expect(provider.isClaimed(12), isTrue);
  });

  test('reports malformed wallet data rather than silently accepting it',
      () async {
    final adapter = _FakeAdapter(
      (_) => _jsonResponse({
        'wallet': {
          'active': 'not-a-list',
          'used': <Map<String, dynamic>>[],
          'expired': <Map<String, dynamic>>[],
        },
      }),
    );
    final provider = WalletProvider(
      apiClient: _apiClient(adapter),
      loadOnCreate: false,
    );
    addTearDown(provider.dispose);

    await provider.fetchWallet();

    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNotNull);
  });

  test('claims a coupon once and refreshes the wallet', () async {
    final adapter = _FakeAdapter((request) {
      if (request.method == 'POST') {
        return _jsonResponse(
          {
            'success': true,
            'claimed_coupon': {
              'id': 100,
              'coupon_id': 42,
              'code': 'COFFEE',
            },
          },
          statusCode: 201,
        );
      }

      return _jsonResponse({
        'wallet': {
          'active': [
            {'id': 100, 'coupon_id': 42, 'code': 'COFFEE'},
          ],
          'used': <Map<String, dynamic>>[],
          'expired': <Map<String, dynamic>>[],
        },
      });
    });
    final provider = WalletProvider(
      apiClient: _apiClient(adapter),
      loadOnCreate: false,
    );
    addTearDown(provider.dispose);

    final succeeded = await provider.claimCoupon({'id': 42});

    expect(succeeded, isTrue);
    expect(provider.isClaimed(42), isTrue);
    expect(adapter.requests.map((request) => request.uri.path), [
      '/api/v1/customer/campaigns/42/claim',
      '/api/v1/customer/wallet',
    ]);
  });

  test('does not retry a failed claim against a duplicate endpoint', () async {
    final adapter = _FakeAdapter(
      (_) => _jsonResponse(
        {'message': 'Invalid coupon', 'error_code': 'INVALID_COUPON'},
        statusCode: 400,
      ),
    );
    final provider = WalletProvider(
      apiClient: _apiClient(adapter),
      loadOnCreate: false,
    );
    addTearDown(provider.dispose);

    final succeeded = await provider.claimCoupon({'id': 42});

    expect(succeeded, isFalse);
    expect(provider.isClaimed(42), isFalse);
    expect(provider.errorMessage, 'Invalid coupon');
    expect(adapter.requests, hasLength(1));
    expect(
      adapter.requests.single.uri.path,
      '/api/v1/customer/campaigns/42/claim',
    );
  });

  test('sends a store redemption and waits for the refreshed wallet', () async {
    var walletRequestCount = 0;
    final adapter = _FakeAdapter((request) {
      if (request.method == 'POST' &&
          request.uri.path == '/api/v1/customer/redeem-store') {
        return _jsonResponse({'success': true});
      }

      if (request.method == 'GET' &&
          request.uri.path == '/api/v1/customer/wallet') {
        walletRequestCount++;
        if (walletRequestCount == 1) {
          return _jsonResponse({
            'wallet': {
              'active': [
                {'id': 42, 'coupon_id': 42, 'title': 'Coffee'},
              ],
              'used': <Map<String, dynamic>>[],
              'expired': <Map<String, dynamic>>[],
            },
          });
        }
        return _jsonResponse({
          'wallet': {
            'active': <Map<String, dynamic>>[],
            'used': [
              {'id': 42, 'coupon_id': 42, 'title': 'Coffee'},
            ],
            'expired': <Map<String, dynamic>>[],
          },
        });
      }

      return _jsonResponse({'message': 'Unexpected request'}, statusCode: 404);
    });
    final provider = WalletProvider(
      apiClient: _apiClient(adapter),
      loadOnCreate: false,
    );
    addTearDown(provider.dispose);
    await provider.fetchWallet();

    final result = await provider.redeemCouponAtStore(
      storeQrData: 'store-qr-payload',
      couponId: 42,
    );

    final redemptionRequest = adapter.requests.singleWhere(
      (request) => request.uri.path == '/api/v1/customer/redeem-store',
    );
    final requestBody = redemptionRequest.data as Map;
    expect(redemptionRequest.method, 'POST');
    expect(requestBody, {
      'store_qr_data': 'store-qr-payload',
      'coupon_id': 42,
    });
    expect(result['success'], isTrue);
    expect(provider.activeCoupons, isEmpty);
    expect(provider.usedCoupons.single['coupon_id'], 42);
    expect(walletRequestCount, 2);
  });
}

ApiClient _apiClient(_FakeAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.test/api/v1',
      headers: {
        Headers.acceptHeader: Headers.jsonContentType,
        Headers.contentTypeHeader: Headers.jsonContentType,
      },
    ),
  )..httpClientAdapter = adapter;
  return ApiClient(client: dio);
}

ResponseBody _jsonResponse(
  Object body, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions request) respond;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}
