import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/network/api_client.dart';
import '../../../core/errors/api_exception.dart';
import '../models/merchant_offer_form.dart';
import '../models/merchant_offer_item.dart';

class VerificationResult {
  final bool isSuccess;
  final String message;
  final String errorCode;
  final Map<String, dynamic>? redemptionData;

  VerificationResult({
    required this.isSuccess,
    required this.message,
    this.errorCode = '',
    this.redemptionData,
  });
}

class MerchantProvider extends ChangeNotifier {
  final ApiClient _apiClient;

  MerchantProvider({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  bool _isLoading = false;
  String? _errorMessage;

  // Merchant Store & Wallet State
  String _storeName = '';
  double _walletBalance = 0;
  double? _offerCreationFee;
  bool? _canPublishOffer;
  bool _isLoadingDashboard = false;
  bool _requiresWalletFunding = false;
  final Set<String> _pendingOffers = {};
  double _creationFeeRate = 0;
  double _redemptionFeeRate = 0;
  int _activeOffersCount = 0;
  int _totalRedemptions = 0;
  final List<dynamic> _recentRedemptions = [];

  // List of Merchant Offers strictly from Database
  List<MerchantOfferItem> _merchantOffers = [];

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get storeName => _storeName;
  double get walletBalance => _walletBalance;
  double get offerCreationFee => _offerCreationFee ?? _creationFeeRate;
  bool? get canPublishOffer => _canPublishOffer;
  bool get requiresWalletFunding => _requiresWalletFunding;
  bool isUpdatingOffer(String offerId) => _pendingOffers.contains(offerId);
  double get creationFeeRate => _creationFeeRate;
  double get redemptionFeeRate => _redemptionFeeRate;
  int get activeOffersCount => _activeOffersCount;
  int get totalRedemptions {
    if (_totalRedemptions > 0) return _totalRedemptions;
    if (_merchantOffers.isNotEmpty) {
      final sumFromOffers = _merchantOffers.fold(0, (sum, item) => sum + item.redemptionsCount);
      if (sumFromOffers > 0) return sumFromOffers;
    }
    return _totalRedemptions;
  }

  List<dynamic> get recentRedemptions => _recentRedemptions;
  List<MerchantOfferItem> get merchantOffers => _merchantOffers;

  /// Refresh the wallet before allowing the merchant to enter the launch flow.
  Future<bool> fetchDashboardMetrics() async {
    if (_isLoadingDashboard) return _dashboardRequest!;
    _isLoadingDashboard = true;
    _dashboardRequest = _loadDashboard();
    return _dashboardRequest!;
  }

  Future<bool>? _dashboardRequest;

  Future<bool> _loadDashboard() async {
    try {
      final response = await _apiClient.dio.get('/merchant/dashboard');
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data['store'] is Map) {
          _storeName = data['store']['name'] ?? _storeName;
          _creationFeeRate = double.tryParse('${data['store']['creation_fee_rate']}') ?? _creationFeeRate;
          _redemptionFeeRate = double.tryParse('${data['store']['redemption_fee_rate']}') ?? _redemptionFeeRate;
          if (data['store']['balance'] != null) {
            _walletBalance = double.tryParse('${data['store']['balance']}') ?? _walletBalance;
          }
        }
        if (data['wallet_balance'] != null) {
          _walletBalance = double.tryParse('${data['wallet_balance']}') ?? _walletBalance;
        }
        _offerCreationFee = double.tryParse('${data['offer_creation_fee']}');
        _canPublishOffer = data['can_publish_offer'] as bool? ??
            (_walletBalance > 0 && _walletBalance >= offerCreationFee);
        _activeOffersCount = data['active_offers_count'] ?? data['active_coupons_count'] ?? _activeOffersCount;
        _totalRedemptions = ((data['total_redemptions'] ?? data['dashboard']?['total_redemptions'] ?? data['todays_redemptions'] ?? _totalRedemptions) as num).toInt();
        return true;
      }
    } catch (_) {
      return false;
    } finally {
      _isLoadingDashboard = false;
      notifyListeners();
    }
    return false;
  }

  /// Fetch Merchant Offers List strictly from Laravel MySQL DB
  Future<void> fetchMerchantOffers() async {
    final revision = _offersRevision;
    try {
      final response = await _apiClient.dio.get('/merchant/offers');
      if (revision != _offersRevision) return;
      if (response.statusCode == 200 && response.data != null) {
        final List raw = response.data is List ? response.data : (response.data['data'] ?? []);
        _merchantOffers = raw.map((e) => MerchantOfferItem.fromJson(e)).toList();
        _activeOffersCount = _merchantOffers.where((o) => o.status == 'active').length;
        notifyListeners();
      }
    } catch (_) {}
  }

  int _offersRevision = 0;

  Future<bool> toggleOfferStatus(MerchantOfferItem offer) =>
      updateOffer(offer.id, {'is_active': offer.status == 'active' ? 0 : 1});

  Future<bool> deleteOffer(String offerId) =>
      _saveOfferChange(offerId, delete: true);

  Future<bool> updateOffer(
    String offerId,
    Map<String, dynamic> payload, {
    XFile? image,
  }) =>
      _saveOfferChange(offerId, payload: payload, image: image);

  Future<bool> _saveOfferChange(
    String offerId, {
    bool delete = false,
    Map<String, dynamic>? payload,
    XFile? image,
  }) async {
    if (!_pendingOffers.add(offerId)) return false;
    _errorMessage = null;
    notifyListeners();
    try {
      final response = await _apiClient.dio.post(
        '/merchant/offers/$offerId/${delete ? 'delete' : 'update'}',
        data: delete ? null : await _withImage(payload!, image),
      );
      final data = response.data;
      final updated = data is Map ? data['data'] : null;
      _offersRevision++;
      if (delete) {
        _merchantOffers.removeWhere((offer) => offer.id == offerId);
      } else if (updated is Map<String, dynamic>) {
        final index = _merchantOffers.indexWhere((offer) => offer.id == offerId);
        if (index >= 0) _merchantOffers[index] = MerchantOfferItem.fromJson(updated);
      }
      _activeOffersCount = _merchantOffers.where((offer) => offer.status == 'active').length;
      await fetchMerchantOffers();
      return true;
    } on DioException catch (error) {
      _errorMessage = ApiException.fromDioException(error).message;
      return false;
    } catch (_) {
      _errorMessage = 'تعذر حفظ التغيير. حاول مرة أخرى.';
      return false;
    } finally {
      _pendingOffers.remove(offerId);
      notifyListeners();
    }
  }

  Future<bool> createOffer(MerchantOfferForm form, {XFile? image}) async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    _requiresWalletFunding = false;
    notifyListeners();

    try {
      final response = await _apiClient.dio.post(
        '/merchant/offers/create',
        data: await _withImage(form.toApiPayload(), image),
      );
      final data = response.data['data'];
      _offersRevision++;
      if (data is Map<String, dynamic>) {
        final created = MerchantOfferItem.fromJson(data);
        _merchantOffers.removeWhere((offer) => offer.id == created.id);
        _merchantOffers.insert(0, created);
        _activeOffersCount = _merchantOffers.where((offer) => offer.status == 'active').length;
      }
      await Future.wait([fetchMerchantOffers(), fetchDashboardMetrics()]);
      return true;
    } on DioException catch (error) {
      final failure = ApiException.fromDioException(error);
      _requiresWalletFunding = failure.isInsufficientBalance;
      _errorMessage = failure.message;
      if (_requiresWalletFunding) await fetchDashboardMetrics();
      return false;
    } catch (_) {
      _errorMessage = 'تعذر إطلاق العرض. حاول مرة أخرى.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<dynamic> _withImage(Map<String, dynamic> payload, XFile? image) async {
    if (image == null) return payload;
    return FormData.fromMap({
      ...payload,
      'image': MultipartFile.fromBytes(await image.readAsBytes(), filename: image.name),
    });
  }

  Future<Map<String, dynamic>> fetchFundingContacts() async {
    final response = await _apiClient.dio.get('/support');
    return Map<String, dynamic>.from(response.data as Map);
  }

  // Redemption History Ledger State
  List<dynamic> _redemptionHistory = [];
  Map<String, dynamic> _historySummary = {};
  bool _isLoadingHistory = false;

  List<dynamic> get redemptionHistory => _redemptionHistory;
  Map<String, dynamic> get historySummary => _historySummary;
  bool get isLoadingHistory => _isLoadingHistory;

  /// Fetch Merchant Redemption History Ledger strictly from Laravel MySQL DB
  Future<void> fetchRedemptionHistory({int? branchId}) async {
    _isLoadingHistory = true;
    notifyListeners();

    try {
      final queryParams = branchId != null ? {'branch_id': branchId} : null;
      final response = await _apiClient.dio.get('/merchant/history', queryParameters: queryParams);
      if (response.statusCode == 200 && response.data != null) {
        _redemptionHistory = List.from(response.data['data'] ?? []);
        _historySummary = Map<String, dynamic>.from(response.data['summary'] ?? {});
      }
    } catch (_) {}

    _isLoadingHistory = false;
    notifyListeners();
  }

  // Store QR State
  Map<String, dynamic> _storeQrData = {};
  bool _isLoadingStoreQr = false;

  Map<String, dynamic> get storeQrData => _storeQrData;
  bool get isLoadingStoreQr => _isLoadingStoreQr;

  /// Fetch the merchant's store QR payload from the backend
  Future<void> fetchStoreQrData() async {
    _isLoadingStoreQr = true;
    notifyListeners();
    try {
      final response = await _apiClient.dio.get('/merchant/store-qr');
      if (response.statusCode == 200 && response.data != null && response.data['success'] == true) {
        _storeQrData = Map<String, dynamic>.from(response.data);
        _storeName = response.data['store_name'] ?? _storeName;
      }
    } catch (_) {}
    _isLoadingStoreQr = false;
    notifyListeners();
  }

  /// Redeem a customer coupon through the merchant endpoint.
  Future<VerificationResult> verifyQrToken(String qrToken) async {
    final cleanToken = qrToken.trim();
    if (cleanToken.isEmpty) {
      return VerificationResult(
        isSuccess: false,
        message: 'يرجى إدخال كود الكوبون أو مسح رمز QR صالحة.',
        errorCode: 'INVALID_INPUT',
      );
    }

    try {
      final response = await _apiClient.dio.post(
        '/merchant/verify-qr',
        data: {'qr_token': cleanToken},
      );

      if (response.statusCode == 200 && response.data != null && (response.data['success'] == true || response.data['redemption'] != null)) {
        _totalRedemptions++;
        await fetchDashboardMetrics();
        await fetchRedemptionHistory();

        final resData = response.data['data'] ?? response.data['redemption'] ?? {};
        return VerificationResult(
          isSuccess: true,
          message: response.data['message'] ?? 'تم التحقق من الكوبون بنجاح!',
          redemptionData: Map<String, dynamic>.from(resData is Map ? resData : {}),
        );
      }
    } on DioException catch (e) {
      final apiEx = ApiException.fromDioException(e);
      if (apiEx.isAlreadyRedeemed) {
        return VerificationResult(
          isSuccess: false,
          message: 'تم استخدام هذا الكوبون سابقاً (كوبون مستعمل).',
          errorCode: 'ALREADY_REDEEMED',
        );
      } else if (apiEx.isInsufficientBalance) {
        return VerificationResult(
          isSuccess: false,
          message: 'رصيد محفظة التاجر غير كافٍ لخصم رسوم التحقق.',
          errorCode: 'INSUFFICIENT_FEE_BALANCE',
        );
      } else if (apiEx.isExpired) {
        return VerificationResult(
          isSuccess: false,
          message: 'هذا الكوبون منتهي الصلاحية أو انتهت صلاحية الرمز.',
          errorCode: 'EXPIRED_COUPON',
        );
      } else if (apiEx.isNotFound) {
        return VerificationResult(
          isSuccess: false,
          message: 'رمز QR غير صحيح أو غير موجود في النظام.',
          errorCode: 'RESOURCE_NOT_FOUND',
        );
      }

      return VerificationResult(
        isSuccess: false,
        message: apiEx.message,
        errorCode: apiEx.errorCode,
      );
    } catch (e) {
      return VerificationResult(
        isSuccess: false,
        message: 'تعذر الاتصال. حاول مرة أخرى.',
        errorCode: 'SERVER_ERROR',
      );
    }

    return VerificationResult(
      isSuccess: false,
      message: 'فشلت عملية التحقق من الكود.',
      errorCode: 'VERIFICATION_FAILED',
    );
  }
}
