import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../data/mock/mock_orders_data.dart';
import '../../../data/mock/mock_payments_data.dart';
import '../../../data/models/route_history_point.dart';
import '../../../data/models/salesman_model.dart';
import '../../../data/repositories/salesmen_repository.dart';
import '../../../data/services/api_location_tracking_service.dart';
import '../../../data/services/location_tracking_service.dart';

class RouteHistoryViewModel extends ChangeNotifier {
  final LocationTrackingService _locationService;
  final SalesmenRepository _salesmenRepository;
  final String? companyId;

  RouteHistoryViewModel({
    LocationTrackingService? locationService,
    SalesmenRepository? salesmenRepository,
    this.companyId,
    String? initialSalesmanId,
  }) : _locationService = locationService ?? ApiLocationTrackingService(),
       _salesmenRepository = salesmenRepository ?? SalesmenRepository(),
       _selectedSalesmanId = initialSalesmanId {
    load();
  }

  List<SalesmanModel> _salesmen = const [];
  List<RouteHistoryPoint> _points = const [];
  String? _selectedSalesmanId;
  DateTime _selectedDate = DateTime.now();
  String _searchQuery = '';
  bool _isLoading = true;
  String? _errorMessage;
  int _requestId = 0;

  List<SalesmanModel> get salesmen => List.unmodifiable(_salesmen);
  List<RouteHistoryPoint> get points {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_points);
    return List.unmodifiable(
      _points.where((p) => p.placeName.toLowerCase().contains(q)),
    );
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    final q = query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final matchedSalesman = _salesmen
          .where((s) =>
              s.name.toLowerCase().contains(q) ||
              s.phone.toLowerCase().contains(q))
          .firstOrNull;
      if (matchedSalesman != null &&
          matchedSalesman.id != _selectedSalesmanId) {
        selectSalesman(matchedSalesman.id);
        return;
      }
    }
    notifyListeners();
  }
  String? get selectedSalesmanId => _selectedSalesmanId;
  DateTime get selectedDate => _selectedDate;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SalesmanModel? get selectedSalesman => _salesmen
      .where((salesman) => salesman.id == _selectedSalesmanId)
      .firstOrNull;
  bool get hasRoute => _points.isNotEmpty;

  double? get distanceKm {
    if (_points.length < 2) return null;
    const distance = Distance();
    var meters = 0.0;
    for (var index = 1; index < _points.length; index++) {
      meters += distance(
        LatLng(_points[index - 1].latitude, _points[index - 1].longitude),
        LatLng(_points[index].latitude, _points[index].longitude),
      );
    }
    return meters / 1000;
  }

  Duration? get routeDuration {
    if (_points.length < 2) return null;
    return _points.last.recordedAt.difference(_points.first.recordedAt);
  }

  // Dynamic Route History Stats for selected salesman and date
  int get totalOrdersOnDate {
    final locService = _locationService;
    if (locService is ApiLocationTrackingService &&
        (locService.lastRouteStatsFromApi || _points.isNotEmpty)) {
      return locService.lastRouteTotalOrders;
    }
    final salesman = selectedSalesman;
    if (salesman == null) return 0;
    final orders = MockOrdersData.getInitialOrders();
    return orders.where((order) {
      final nameMatches = order.salesmanName == salesman.name;
      final dateMatches = _matchDate(order.date, _selectedDate);
      return nameMatches && dateMatches;
    }).length;
  }

  double get totalCollectionOnDate {
    final locService = _locationService;
    if (locService is ApiLocationTrackingService &&
        (locService.lastRouteStatsFromApi || _points.isNotEmpty)) {
      return locService.lastRouteTotalCollection;
    }
    final salesman = selectedSalesman;
    if (salesman == null) return 0.0;
    final payments = MockPaymentsData.payments;
    return payments.where((p) {
      final nameMatches = p.salesmanName == salesman.name && p.status == 'Paid';
      final dateMatches = _matchDate(p.paidAt, _selectedDate);
      return nameMatches && dateMatches;
    }).fold<double>(0.0, (sum, p) => sum + p.amount);
  }

  bool _matchDate(String dateStr, DateTime targetDate) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final targetMonth = months[targetDate.month - 1];
    final paddedDay = targetDate.day.toString().padLeft(2, '0');
    final formatted = '$paddedDay $targetMonth ${targetDate.year}';
    final unpadded = '${targetDate.day} $targetMonth ${targetDate.year}';
    return dateStr.trim() == formatted || dateStr.trim() == unpadded;
  }

  Future<void> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      final loaded = await _salesmenRepository.getSalesmen(companyId: companyId);
      final sorted = List<SalesmanModel>.from(loaded)
        ..sort((a, b) {
          final orderCmp = b.totalOrders.compareTo(a.totalOrders);
          if (orderCmp != 0) return orderCmp;
          return b.totalCollected.compareTo(a.totalCollected);
        });
      _salesmen = sorted;
      if ((_selectedSalesmanId == null ||
              !_salesmen.any((s) => s.id == _selectedSalesmanId)) &&
          _salesmen.isNotEmpty) {
        _selectedSalesmanId = _salesmen.first.id;
      }
      await _loadRoute();
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'Route history could not be loaded.';
      notifyListeners();
    }
  }

  Future<void> selectSalesman(String? salesmanId) async {
    if (salesmanId == null ||
        !_salesmen.any((salesman) => salesman.id == salesmanId)) {
      return;
    }
    _selectedSalesmanId = salesmanId;
    await _loadRoute();
  }

  Future<void> selectDate(DateTime date) async {
    _selectedDate = DateTime(date.year, date.month, date.day);
    await _loadRoute();
  }

  Future<void> _loadRoute() async {
    final requestId = ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final id = _selectedSalesmanId;
      final points = id == null
          ? const <RouteHistoryPoint>[]
          : await _locationService.getRouteHistory(
              salesmanId: id,
              date: _selectedDate,
            );
      if (requestId != _requestId) return;
      _points = points;
      _isLoading = false;
      notifyListeners();
    } catch (_) {
      if (requestId != _requestId) return;
      _isLoading = false;
      _errorMessage = 'Route history could not be loaded.';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _locationService.dispose();
    super.dispose();
  }
}
