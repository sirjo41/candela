import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';

/// State management provider for Customer Wallet Coupons & Passes.
/// Operates strictly against the Laravel Backend Database with zero mock fallbacks.
class WalletProvider extends ChangeNotifier {
  final ApiClient _apiClient;

  List<dynamic> _activeCoupons = [];
  List<dynamic> _usedCoupons = [];
  List<dynamic> _expiredCoupons = [];
  final Set<String> _claimedIds = {};
  bool _isLoading = false;
  String? _errorMessage;

  List<dynamic> get activeCoupons => _activeCoupons;
  List<dynamic> get usedCoupons => _usedCoupons;
  List<dynamic> get expiredCoupons => _expiredCoupons;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  WalletProvider({ApiClient? apiClient, bool loadOnCreate = true})
      : _apiClient = apiClient ?? ApiClient() {
    if (loadOnCreate) {
      _loadFromLocalCache();
      fetchWallet();
    }
  }

  Future<void> _loadFromLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? cachedJson =
          prefs.getString('cached_customer_wallet_coupons');
      if (cachedJson != null && cachedJson.isNotEmpty) {
        final Map<String, dynamic> data = jsonDecode(cachedJson);
        _activeCoupons = List.from(data['active'] ?? []);
        _usedCoupons = List.from(data['used'] ?? []);
        _expiredCoupons = List.from(data['expired'] ?? []);

        _claimedIds.clear();
        for (var c in _activeCoupons) {
          if (c['id'] != null) _claimedIds.add(c['id'].toString());
          if (c['coupon_id'] != null) {
            _claimedIds.add(c['coupon_id'].toString());
          }
          if (c['code'] != null) _claimedIds.add(c['code'].toString());
        }
        for (var c in _usedCoupons) {
          if (c['id'] != null) _claimedIds.add(c['id'].toString());
          if (c['coupon_id'] != null) {
            _claimedIds.add(c['coupon_id'].toString());
          }
          if (c['code'] != null) _claimedIds.add(c['code'].toString());
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _saveToLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String jsonStr = jsonEncode({
        'active': _activeCoupons,
        'used': _usedCoupons,
        'expired': _expiredCoupons,
      });
      await prefs.setString('cached_customer_wallet_coupons', jsonStr);
    } catch (_) {}
  }

  bool isClaimed(dynamic campaignIdOrCode) {
    if (campaignIdOrCode == null) return false;
    final strId = campaignIdOrCode.toString();
    return _claimedIds.contains(strId) ||
        _activeCoupons.any((c) =>
            c['id']?.toString() == strId ||
            c['code']?.toString() == strId ||
            c['coupon_id']?.toString() == strId);
  }

  Future<void> fetchWallet() async {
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

      _activeCoupons = List.from(active ?? const []);
      _usedCoupons = List.from(used ?? const []);
      _expiredCoupons = List.from(expired ?? const []);

      _claimedIds.clear();
      for (var c in _activeCoupons) {
        if (c['id'] != null) _claimedIds.add(c['id'].toString());
        if (c['coupon_id'] != null) _claimedIds.add(c['coupon_id'].toString());
        if (c['code'] != null) _claimedIds.add(c['code'].toString());
      }
      for (var c in _usedCoupons) {
        if (c['id'] != null) _claimedIds.add(c['id'].toString());
        if (c['coupon_id'] != null) _claimedIds.add(c['coupon_id'].toString());
        if (c['code'] != null) _claimedIds.add(c['code'].toString());
      }

      await _saveToLocalCache();
      _isLoading = false;
      notifyListeners();
      return;
    } catch (e) {
      _errorMessage = 'Could not load wallet from server.';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> claimCoupon(dynamic item) async {
    final campaignId = item['id'] ?? item['coupon_id'];
    if (campaignId == null) {
      _errorMessage = 'معرّف العرض غير صالح.';
      notifyListeners();
      return false;
    }

    if (isClaimed(campaignId)) {
      _errorMessage =
          'لقد قمت بحجز هذا الكوبون مسبقاً (مسموح بحجز واحد فقط لكل عميل).';
      notifyListeners();
      return false;
    }

    try {
      final response =
          await _apiClient.dio.post('/customer/campaigns/$campaignId/claim');
      if ((response.statusCode != 200 && response.statusCode != 201) ||
          response.data is! Map ||
          response.data['success'] != true) {
        final responseData = response.data;
        _errorMessage = responseData is Map
            ? responseData['message']?.toString() ??
                'فشل حجز الكوبون. حاول مرة أخرى.'
            : 'فشل حجز الكوبون. حاول مرة أخرى.';
        notifyListeners();
        return false;
      }

      final dynamic claimedData = response.data['claimed_coupon'];
      if (claimedData is Map) {
        if (claimedData['id'] != null) {
          _claimedIds.add(claimedData['id'].toString());
        }
        if (claimedData['coupon_id'] != null) {
          _claimedIds.add(claimedData['coupon_id'].toString());
        }
        if (claimedData['code'] != null) {
          _claimedIds.add(claimedData['code'].toString());
        }
      }
      _claimedIds.add(campaignId.toString());
      await fetchWallet();
      return true;
    } on DioException catch (e) {
      final responseData = e.response?.data;
      if (responseData is Map &&
          responseData['error_code'] == 'ALREADY_CLAIMED') {
        _claimedIds.add(campaignId.toString());
        _errorMessage = responseData['message']?.toString() ??
            'لقد قمت بحجز هذا الكوبون مسبقاً (مسموح بحجز واحد فقط لكل عميل).';
      }
      _errorMessage = responseData is Map
          ? responseData['message']?.toString() ??
              'فشل حجز الكوبون. حاول مرة أخرى.'
          : 'فشل حجز الكوبون. حاول مرة أخرى.';
      notifyListeners();
      return false;
    }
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

      if (res.statusCode == 200 &&
          res.data != null &&
          res.data['success'] == true) {
        // Move coupon from active → used in local state
        final idx = _activeCoupons.indexWhere(
          (c) =>
              c['coupon_id']?.toString() == couponId.toString() ||
              c['id']?.toString() == couponId.toString(),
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
        return {'success': true, 'data': res.data};
      }
    } on DioException catch (e) {
      final msg =
          e.response?.data?['message'] ?? 'فشل الاسترداد. حاول مرة أخرى.';
      final code = e.response?.data?['error_code'] ?? 'UNKNOWN';
      return {'success': false, 'message': msg, 'error_code': code};
    } catch (e) {
      return {
        'success': false,
        'message': 'خطأ غير متوقع: ${e.toString()}',
        'error_code': 'SERVER_ERROR'
      };
    }
    return {
      'success': false,
      'message': 'فشل الاسترداد.',
      'error_code': 'UNKNOWN'
    };
  }
}
