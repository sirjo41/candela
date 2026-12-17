import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';

class SavedOffersProvider extends ChangeNotifier {
  SavedOffersProvider({ApiClient? client}) : _client = client ?? ApiClient();

  final ApiClient _client;
  final Set<String> _ids = {};
  final Set<String> _updating = {};
  String? _customerId;
  int _revision = 0;
  bool _disposed = false;
  bool _loading = false;
  bool _loaded = false;
  bool _failed = false;

  bool get isEnabled => _customerId != null;
  bool get isLoading => _loading;
  bool get hasError => _failed;
  bool isSaved(String id) => _ids.contains(id);
  bool canToggle(String id) => _loaded && !_updating.contains(id);

  Future<void> selectCustomer(String? customerId) async {
    if (_customerId != customerId) {
      _customerId = customerId;
      _revision++;
      _ids.clear();
      _updating.clear();
      _loading = false;
      _loaded = false;
      _failed = false;
      notifyListeners();
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (!isEnabled || _loading || _updating.isNotEmpty) return;
    final revision = _revision;
    _loading = true;
    _failed = false;
    notifyListeners();
    try {
      final response = await _client.dio.get('/customer/saved-offers');
      final ids = response.data['offer_ids'] as List;
      if (_disposed || revision != _revision) return;
      final parsedIds = ids
          .map((id) => int.tryParse('$id'))
          .whereType<int>()
          .where((id) => id > 0)
          .map((id) => id.toString());
      _ids
        ..clear()
        ..addAll(parsedIds);
      _loaded = true;
    } catch (_) {
      if (!_disposed && revision == _revision) _failed = true;
    } finally {
      if (!_disposed && revision == _revision) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> toggle(String id) async {
    if (!isEnabled || _loading || !canToggle(id)) return false;
    final revision = _revision;
    final wasSaved = isSaved(id);
    _updating.add(id);
    notifyListeners();
    try {
      final path = '/customer/saved-offers/$id';
      if (wasSaved) {
        await _client.dio.delete(path);
      } else {
        await _client.dio.put(path);
      }
      if (_disposed || revision != _revision) return false;
      if (wasSaved) {
        _ids.remove(id);
      } else {
        _ids.add(id);
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (!_disposed && revision == _revision) {
        _updating.remove(id);
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
