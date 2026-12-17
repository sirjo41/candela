import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/network/api_client.dart';
import '../models/offer_model.dart';
import '../models/campaign_model.dart';

/// State management provider for Customer Feed, Category Filters, Campaigns, and Timers
/// Queries the Laravel Backend Database strictly with zero mock fallbacks.
class CustomerFeedProvider extends ChangeNotifier {
  final ApiClient _apiClient;
  bool _disposed = false;

  String _selectedCategory = allCategories;
  static const allCategories = 'الكل';
  List<OfferModel> _offers = [];
  List<CampaignModel> _campaigns = [];
  List<dynamic> _stores = [];
  List<dynamic> _activeCoupons = [];
  List<dynamic> _usedCoupons = [];
  List<dynamic> _expiredCoupons = [];
  bool _isLoading = false;
  bool _isLoadingCampaigns = false;
  bool _isLoadingStores = false;
  bool _isLoadingWallet = false;
  String? _errorMessage;
  Timer? _countdownTimer;

  static const List<String> categories = [
    allCategories,
    'المطاعم',
    'الملابس',
    'الإلكترونيات',
    'الجمال',
    'الرياضة',
    'أطفال',
    'سفر',
    'الترفيه',
    'الصحة',
    'سيارات',
  ];

  List<String> get availableCategories => {
        ...categories,
        for (final offer in offers)
          if (offer.category.trim().isNotEmpty)
            normalizeCategory(offer.category),
        _selectedCategory,
      }.toList();

  String get selectedCategory => _selectedCategory;
  List<OfferModel> get offers => _offers
      .where((offer) => offer.isActive && offer.remainingTime > Duration.zero)
      .toList();
  OfferModel? activeOffer(String id) {
    for (final offer in _offers) {
      if (offer.id == id &&
          offer.isActive &&
          offer.remainingTime > Duration.zero) {
        return offer;
      }
    }
    return null;
  }

  List<CampaignModel> get campaigns => _campaigns;
  List<dynamic> get stores => _stores;
  List<dynamic> get activeCoupons => _activeCoupons;
  List<dynamic> get usedCoupons => _usedCoupons;
  List<dynamic> get expiredCoupons => _expiredCoupons;
  bool get isLoading => _isLoading;
  bool get isLoadingCampaigns => _isLoadingCampaigns;
  bool get isLoadingStores => _isLoadingStores;
  bool get isLoadingWallet => _isLoadingWallet;
  String? get errorMessage => _errorMessage;

  static const _aliases = <String, Set<String>>{
    'المطاعم': {
      'مطاعم',
      'مطعم',
      'restaurant',
      'restaurants',
      'cafe',
      'cafes',
      'كافيهات',
      'مقاهي',
      'food & drinks',
    },
    'الملابس': {'ملابس', 'shopping', 'fashion', 'clothing'},
    'الإلكترونيات': {'إلكترونيات', 'الكترونيات', 'electronics', 'tech'},
    'الجمال': {'جمال', 'beauty', 'wellness'},
    'الرياضة': {'رياضة', 'sport', 'sports', 'fitness'},
    'أطفال': {'الأطفال', 'kids', 'children'},
    'سفر': {'السفر', 'travel', 'hotels', 'hotel', 'فنادق'},
    'الترفيه': {'ترفيه', 'entertainment', 'activities', 'cinema'},
    'الصحة': {'صحة', 'health', 'healthcare', 'medical'},
    'سيارات': {'السيارات', 'cars', 'automotive'},
  };

  static String normalizeCategory(String category) {
    final label = category.trim().toLowerCase();
    for (final entry in _aliases.entries) {
      if (entry.key == label || entry.value.contains(label)) return entry.key;
    }
    return label;
  }

  bool _matchesSelectedCategory(String category) =>
      _selectedCategory == allCategories ||
      normalizeCategory(category) == _selectedCategory;

  List<OfferModel> get filteredOffers => offers
      .where((offer) => _matchesSelectedCategory(offer.category))
      .toList();

  List<CampaignModel> get filteredCampaigns => campaigns
      .where((campaign) => _matchesSelectedCategory(campaign.category))
      .toList();

  CustomerFeedProvider({ApiClient? apiClient, bool loadOnCreate = true})
      : _apiClient = apiClient ?? ApiClient() {
    if (loadOnCreate) {
      _startTicker();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void _startTicker() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
    });
  }

  void selectCategory(String category) {
    category = category == 'All' ? allCategories : normalizeCategory(category);
    if (_selectedCategory != category) {
      _selectedCategory = category;
      notifyListeners();
    }
  }

  Future<void>? _feedRequest;
  Future<void>? _campaignRequest;

  Future<void> fetchFeedData() =>
      _feedRequest ??= _fetchFeedData().whenComplete(() => _feedRequest = null);

  Future<void> _fetchFeedData() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final res = await _apiClient.dio.get('/offers');
      final data = res.data;
      final rawData = data is Map ? data['data'] : data;
      if (res.statusCode != 200 || rawData is! List) {
        throw const FormatException('Invalid offers response');
      }
      _offers = rawData.map((e) => OfferModel.fromJson(e)).toList();
    } catch (_) {
      _errorMessage = 'Could not load promotional offers.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> fetchCampaigns() => _campaignRequest ??=
      _fetchCampaigns().whenComplete(() => _campaignRequest = null);

  Future<void> _fetchCampaigns() async {
    _isLoadingCampaigns = true;
    notifyListeners();
    try {
      final res = await _apiClient.dio.get('/customer/campaigns');
      final data = res.data;
      final rawData = data is Map ? data['data'] : data;
      if (res.statusCode == 200 && rawData is List) {
        _campaigns = rawData.map((e) => CampaignModel.fromJson(e)).toList();
      }
    } catch (_) {
      // Keep the last available campaign list during connection failures.
    } finally {
      _isLoadingCampaigns = false;
      notifyListeners();
    }
  }

  Future<void> fetchStores() async {
    _isLoadingStores = true;
    notifyListeners();

    try {
      final res = await _apiClient.dio.get('/customer/stores');
      if (res.statusCode == 200 && res.data != null) {
        final List rawStores = res.data is List ? res.data : (res.data['data'] ?? []);
        _stores = rawStores;
      }
    } catch (_) {}

    _isLoadingStores = false;
    notifyListeners();
  }

  Future<void> fetchWallet() async {
    _isLoadingWallet = true;
    notifyListeners();

    try {
      final res = await _apiClient.dio.get('/customer/wallet');
      if (res.statusCode == 200 && res.data != null && res.data['wallet'] != null) {
        final walletData = res.data['wallet'];
        _activeCoupons = walletData['active'] ?? [];
        _usedCoupons = walletData['used'] ?? [];
        _expiredCoupons = walletData['expired'] ?? [];
      }
    } catch (_) {}

    _isLoadingWallet = false;
    notifyListeners();
  }

  Future<bool> claimCoupon(int id) async {
    try {
      final res = await _apiClient.dio.post('/customer/coupons/$id/claim');
      if (res.statusCode == 200 || res.statusCode == 201) {
        await fetchWallet();
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<bool> claimCampaign(dynamic campaignId) async {
    try {
      final res = await _apiClient.dio.post('/customer/campaigns/$campaignId/claim');
      if (res.statusCode == 200 || res.statusCode == 201) {
        markCampaignClaimed(campaignId.toString());
        await fetchWallet();
        return true;
      }
    } catch (_) {}
    return false;
  }

  void syncClaimedStatus({
    required Set<String> couponIds,
    required Set<String> offerIds,
  }) {
    bool changed = false;
    for (var i = 0; i < _offers.length; i++) {
      final offer = _offers[i];
      final claimed = offer.isClaimed ||
          offerIds.contains(offer.id) ||
          couponIds.contains(offer.couponId);
      if (offer.isClaimed != claimed) {
        _offers[i] = offer.copyWith(isClaimed: claimed);
        changed = true;
      }
    }
    for (var i = 0; i < _campaigns.length; i++) {
      final campaign = _campaigns[i];
      final claimed = campaign.isClaimed || couponIds.contains(campaign.couponId);
      if (campaign.isClaimed != claimed) {
        _campaigns[i] = campaign.copyWith(isClaimed: claimed);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void markCampaignClaimed(String campaignId) {
    final index = _campaigns.indexWhere((c) => c.id == campaignId);
    if (index != -1) {
      _campaigns[index] = _campaigns[index].copyWith(isClaimed: true);
      notifyListeners();
    }
  }
}
