import 'package:flutter/material.dart';
import '../../../data/models/kpi_summary_model.dart';
import '../../../data/models/sales_chart_data_model.dart';
import '../../../data/models/salesman_duty_model.dart';
import '../../../data/models/recent_order_model.dart';
import '../../../data/models/low_stock_model.dart';
import '../../../data/repositories/dashboard_repository.dart';

class DashboardViewModel extends ChangeNotifier {
  final DashboardRepository _repository;
  final String? companyId;

  DashboardViewModel({DashboardRepository? repository, this.companyId})
    : _repository = repository ?? DashboardRepository() {
    loadDashboardData();
  }

  bool _isLoading = false;
  String? _error;
  SalesChartPeriod _selectedPeriod = SalesChartPeriod.sevenDays;

  List<KpiSummaryModel> _kpiSummaries = [];
  List<SalesBarChartData> _salesChartData = [];
  List<SalesmanDutyModel> _salesmenOnDuty = [];
  List<RecentOrderModel> _recentOrders = [];
  List<LowStockModel> _lowStockAlerts = [];
  String _searchQuery = '';

  // Getters
  bool get isLoading => _isLoading;
  String? get error => _error;
  SalesChartPeriod get selectedPeriod => _selectedPeriod;

  List<KpiSummaryModel> get kpiSummaries => _kpiSummaries;
  List<SalesBarChartData> get salesChartData => _salesChartData;
  List<SalesmanDutyModel> get salesmenOnDuty {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _salesmenOnDuty;
    return _salesmenOnDuty
        .where((s) =>
            s.name.toLowerCase().contains(q) ||
            s.location.toLowerCase().contains(q))
        .toList();
  }

  List<RecentOrderModel> get recentOrders {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _recentOrders;
    return _recentOrders
        .where((o) =>
            o.invoiceNo.toLowerCase().contains(q) ||
            o.retailerName.toLowerCase().contains(q) ||
            o.salesmanName.toLowerCase().contains(q))
        .toList();
  }

  List<LowStockModel> get lowStockAlerts {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return _lowStockAlerts;
    return _lowStockAlerts
        .where((p) =>
            p.productName.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q))
        .toList();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  int get onlineSalesmenCount =>
      _salesmenOnDuty.where((s) => s.isOnline).length;
  int get totalSalesmenCount => _salesmenOnDuty.length;

  Future<void> loadDashboardData() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.fetchKpiSummaries(),
        _repository.fetchSalesChartData(_selectedPeriod),
        _repository.fetchSalesmenOnDuty(companyId: companyId),
        _repository.fetchRecentOrders(),
        _repository.fetchLowStockAlerts(),
      ]);

      _kpiSummaries = results[0] as List<KpiSummaryModel>;
      _salesChartData = results[1] as List<SalesBarChartData>;
      _salesmenOnDuty = results[2] as List<SalesmanDutyModel>;
      _recentOrders = results[3] as List<RecentOrderModel>;
      _lowStockAlerts = results[4] as List<LowStockModel>;
    } catch (e) {
      _error = 'Could not load dashboard analytics.';
      debugPrint('Error loading dashboard data: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void changeChartPeriod(SalesChartPeriod period) {
    if (_selectedPeriod == period) return;
    _selectedPeriod = period;
    notifyListeners();
    // Re-fetch chart data for selected period
    _repository
        .fetchSalesChartData(period)
        .then((data) {
          _salesChartData = data;
          _error = null;
          notifyListeners();
        })
        .catchError((Object error) {
          _error = 'Could not load the selected sales trend.';
          notifyListeners();
        });
  }
}
