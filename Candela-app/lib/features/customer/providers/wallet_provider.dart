import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../models/offer_model.dart';

/// State management provider for Customer Wallet Coupons & Passes.
/// Operates strictly against the Laravel Backend Database with zero mock fallbacks.
class WalletProvider extends ChangeNotifier {
  final ApiClient _apiClient;

  List<dynamic> _activeCoupons = [];
  List<dynamic> _usedCoupons = [];
  List<dynamic> _expiredCoupons = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<dynamic> get activeCoupons => _activeCoupons;
  List<dynamic> get usedCoupons => _usedCoupons;
  List<dynamic> get expiredCoupons => _expiredCoupons;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  WalletProvider({ApiClient? apiClient, bool loadOnCreate = false})
      : _apiClient = apiClient ?? ApiClient() {
    if (loadOnCreate) fetchWallet();
  }

  String? _customerId;

  Future<void> loadCustomer(String? customerId) async {
    if (_customerId != customerId) {
      _customerId = customerId;
      _walletRequestVersion++;
      _isLoading = false;
      _errorMessage = null;
      _activeCoupons = [];
      _usedCoupons = [];
      _expiredCoupons = [];
      notifyListeners();
      if (customerId != null) await _loadFromLocalCache(customerId);
    }
    if (customerId != null && _customerId == customerId) await fetchWallet();
  }

  String _cacheKey(String customerId) =>
      'cached_customer_wallet_coupons_$customerId';

  Future<void> _loadFromLocalCache(String customerId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_customerId != customerId) return;
      final cachedJson = prefs.getString(_cacheKey(customerId));
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final Map<String, dynamic> data = jsonDecode(cachedJson);
        _activeCoupons = List.from(data['active'] ?? []);
        _usedCoupons = List.from(data['used'] ?? []);
        _expiredCoupons = List.from(data['expired'] ?? []);

        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _saveToLocalCache() async {
    final customerId = _customerId;
    if (customerId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final String jsonStr = jsonEncode({
        'active': _activeCoupons,
        'used': _usedCoupons,
        'expired': _expiredCoupons,
      });
      if (_customerId == customerId) {
        await prefs.setString(_cacheKey(customerId), jsonStr);
      }
    } catch (_) {}
  }

  bool isClaimed(dynamic campaignIdOrCode) {
    if (campaignIdOrCode == null) return false;
    final strId = campaignIdOrCode.toString();
    return [..._activeCoupons, ..._usedCoupons].any(
      (coupon) => coupon['id']?.toString() == strId ||
          coupon['code']?.toString() == strId ||
          coupon['coupon_id']?.toString() == strId,
    );
  }

  int _walletRequestVersion = 0;

  Future<void> fetchWallet() async {
    final version = ++_walletRequestVersion;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final res = await _apiClient.dio.get('/customer/wallet');
      final responseData = res.data;
      if (res.statusCode != 200 ||
          responseData is! Map ||
          responseData['wallet'] is! Map) {
        throw const FormatException('Invalid wallet response');
      }

      final walletData = responseData['wallet'] as Map;
      final active = walletData['active'];
      final used = walletData['used'];
      final expired = walletData['expired'];
      if ((active != null && active is! List) ||
          (used != null && used is! List) ||
          (expired != null && expired is! List)) {
        throw const FormatException('Invalid wallet coupon lists');
      }

      if (version != _walletRequestVersion) return;

      _activeCoupons = List.from(active ?? const []);
      _usedCoupons = List.from(used ?? const []);
      _expiredCoupons = List.from(expired ?? const []);

      await _saveToLocalCache();
      if (version != _walletRequestVersion) return;
      _isLoading = false;
      notifyListeners();
      return;
    } catch (e) {
      if (version != _walletRequestVersion) return;
      _errorMessage = 'Could not load wallet from server.';
    }

    _isLoading = false;
    notifyListeners();
  }

  final Map<String, Future<bool>> _pendingClaims = {};

  Future<bool> claimOffer(OfferModel offer) => _claim(
        path: '/customer/offers/${offer.id}/claim',
        id: offer.id,
        offer: offer,
      );

  Future<bool> claimCoupon(dynamic item) {
    final id = (item['id'] ?? item['coupon_id'])?.toString();
    return _claim(path: '/customer/campaigns/$id/claim', id: id);
  }

  Future<bool> _claim({
    required String path,
    required String? id,
    OfferModel? offer,
  }) {
    if (id == null || id.isEmpty) {
      _errorMessage = 'معرّف العرض غير صالح.';
      notifyListeners();
      return Future.value(false);
    }
    final requestKey = '$_customerId:$path';
    return _pendingClaims.putIfAbsent(
      requestKey,
      () => _submitClaim(path, offer: offer).whenComplete(() {
        _pendingClaims.remove(requestKey);
      }),
    );
  }

  static const _claimError = 'فشل حجز الكوبون. حاول مرة أخرى.';

  Future<bool> _submitClaim(String path, {OfferModel? offer}) async {
    final customerId = _customerId;
    try {
      final response = await _apiClient.dio.post(path);
      if (customerId != _customerId) return false;
      final data = response.data;
      if ((response.statusCode != 200 && response.statusCode != 201) ||
          data is! Map ||
          data['success'] != true) {
        _errorMessage = data is Map
            ? data['message']?.toString() ?? _claimError
            : _claimError;
        notifyListeners();
        return false;
      }

      final claimed = data['claimed_coupon'];
      if (offer != null && claimed is Map && claimed['coupon_id'] != null) {
        final status = claimed['status']?.toString();
        final coupon = <String, dynamic>{
          'title': offer.title,
          'store': offer.storeName,
          'store_id': offer.storeId,
          'store_logo_url': offer.storeLogoUrl,
          'discount': offer.discountBadge,
          'valid_until': offer.validUntil.toIso8601String(),
          ...Map<String, dynamic>.from(claimed),
          'offer_id': offer.id,
        };
        final destination = switch (status) {
          'used' || 'redeemed' => _usedCoupons,
          'expired' => _expiredCoupons,
          _ => _activeCoupons,
        };
        if (!destination.any(
          (item) =>
              item['coupon_id']?.toString() == claimed['coupon_id'].toString(),
        )) {
          destination.insert(0, coupon);
        }
      }

      await fetchWallet();
      return true;
    } on DioException catch (error) {
      if (customerId != _customerId) return false;
      final data = error.response?.data;
      _errorMessage = data is Map
          ? data['message']?.toString() ?? _claimError
          : _claimError;
      notifyListeners();
      return false;
    } catch (_) {
      if (customerId != _customerId) return false;
      _errorMessage = _claimError;
      notifyListeners();
      return false;
    }
  }

  Map<String, dynamic>? activeCouponForOffer(OfferModel offer) {
    for (final coupon in _activeCoupons) {
      if (coupon['offer_id']?.toString() == offer.id ||
          (offer.couponId != null &&
              coupon['coupon_id']?.toString() == offer.couponId)) {
        return Map<String, dynamic>.from(coupon);
      }
    }
    return null;
  }

  /// Redeem a coupon by scanning the Merchant Store QR Code.
  /// Calls POST /customer/redeem-store and moves coupon from active → used.
  Future<Map<String, dynamic>> redeemCouponAtStore({
    required String storeQrData,
    required int couponId,
  }) async {
    try {
      final res = await _apiClient.dio.post('/customer/redeem-store', data: {
        'store_qr_data': storeQrData,
        'coupon_id': couponId,
      });

      final data = res.data;
      if (res.statusCode == 200 && data is Map && data['success'] == true) {
        // Move coupon from active → used in local state
        final idx = _activeCoupons.indexWhere(
          (item) => (item['coupon_id'] ?? item['id'])?.toString() == couponId.toString(),
        );
        if (idx != -1) {
          final redeemed = Map<String, dynamic>.from(_activeCoupons[idx]);
          redeemed['status'] = 'used';
          redeemed['redeemed_at'] = DateTime.now().toIso8601String();
          _activeCoupons.removeAt(idx);
          _usedCoupons.insert(0, redeemed);
          await _saveToLocalCache();
          notifyListeners();
        }
        // Full sync
        await fetchWallet();
        return {'success': true, 'data': Map<String, dynamic>.from(data)};
      }
    } on DioException catch (error) {
      final response = error.response?.data;
      final data = response is Map ? response : const {};
      return {
        'success': false,
        'message': data['message']?.toString() ?? 'فشل الاسترداد. حاول مرة أخرى.',
        'error_code': data['error_code']?.toString() ?? 'UNKNOWN',
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'حدث خطأ. حاول مرة أخرى.',
        'error_code': 'SERVER_ERROR',
      };
    }
    return {
      'success': false,
      'message': 'فشل الاسترداد.',
      'error_code': 'UNKNOWN'
    };
  }
}
