import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/utils/responsive_layout.dart';
import '../../../core/utils/web_platform.dart';
import '../../../core/widgets/app_sidebar.dart';
import '../../../core/widgets/app_topbar.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/widgets/tracking_map_view.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/company_subscription_repository.dart';
import '../../../data/repositories/orders_repository.dart';
import '../../../features/auth/viewmodels/auth_viewmodel.dart';
import '../../../routing/app_router.dart';
import '../viewmodels/orders_viewmodel.dart';

class OrderDetailsView extends StatelessWidget {
  final OrderModel order;

  const OrderDetailsView({
    super.key,
    required this.order,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => OrdersViewModel(),
      child: _OrderDetailsViewContent(order: order),
    );
  }
}

class _OrderDetailsViewContent extends StatefulWidget {
  final OrderModel order;

  const _OrderDetailsViewContent({required this.order});

  @override
  State<_OrderDetailsViewContent> createState() => _OrderDetailsViewContentState();
}

class _OrderDetailsViewContentState extends State<_OrderDetailsViewContent> {
  late OrderModel _currentOrder;
  final MapController _mapController = MapController();
  String _companyName = '';
  String _companyAddress = 'Dhaka, Bangladesh';
  String _companyPhone = '';
  String _itemSearchQuery = '';

  @override
  void initState() {
    super.initState();
    _currentOrder = widget.order.copyWith(
      retailerName: widget.order.retailerName.toUpperCase(),
    );
    _refreshOrder();
    _loadCompanyInfo();
  }

  Future<void> _loadCompanyInfo() async {
    try {
      final user = context.read<AuthViewModel>().currentUser;
      if (user != null &&
          user.dealershipName.isNotEmpty &&
          user.dealershipName != 'Dhaka Dealership Ltd.') {
        setState(() {
          _companyName = user.dealershipName;
        });
      }
      final companies = await CompanySubscriptionRepository().getCompanies(
        companyId: user?.companyId,
      );
      if (companies.isNotEmpty && mounted) {
        final comp = companies.first;
        setState(() {
          if (comp.name.isNotEmpty) _companyName = comp.name;
          if (comp.address.isNotEmpty) _companyAddress = comp.address;
          if (comp.phone.isNotEmpty) _companyPhone = comp.phone;
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshOrder() async {
    try {
      final repo = OrdersRepository();
      final fresh = await repo.getOrderById(widget.order.id);
      if (fresh != null && mounted) {
        setState(() {
          _currentOrder = fresh.copyWith(
            retailerName: fresh.retailerName.toUpperCase(),
            salesmanPhone: fresh.salesmanPhone.isNotEmpty
                ? fresh.salesmanPhone
                : _currentOrder.salesmanPhone,
          );
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  // 4.3 Dedicated Retail Store Printable Invoice System
  void _printInvoice() {
    try {
      final order = _currentOrder;
      final authUser = context.read<AuthViewModel>().currentUser;
      final companyName = _companyName.isNotEmpty
          ? _companyName
          : ((authUser?.dealershipName.isNotEmpty == true &&
                    authUser!.dealershipName != 'Dhaka Dealership Ltd.')
                ? authUser.dealershipName
                : 'Sales-Man Demo Company');
      final storeNameUpper = order.retailerName.toUpperCase();
      final salesmanPhone = order.salesmanPhone.trim().isNotEmpty
          ? order.salesmanPhone.trim()
          : '01711111112';
      final subtotal = order.totalAmount;
      final vatAmount = subtotal * 0.15;
      final grandTotal = subtotal + vatAmount;

      final itemsHtml = order.items.asMap().entries.map((entry) {
        final index = entry.key + 1;
        final item = entry.value;
        return '''
        <tr>
          <td style="text-align: center; font-weight: bold;">$index</td>
          <td>
            <strong>${item.productName}</strong>
            <div style="font-size: 11px; color: #64748B;">${item.sku}</div>
          </td>
          <td style="text-align: right;">${item.qty}</td>
          <td style="text-align: right;"><span class="taka">৳</span> ${item.unitPrice.toStringAsFixed(0)}</td>
          <td style="text-align: right;"><strong><span class="taka">৳</span> ${item.subtotal.toStringAsFixed(0)}</strong></td>
        </tr>
      ''';
      }).join('');

      final invoiceHtml = '''
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8">
          <title>Invoice - ${order.invoiceNo}</title>
          <style>
            body { font-family: 'Inter', system-ui, sans-serif; color: #0F172A; padding: 24px; margin: 0; background: #fff; }
            .invoice-box { max-width: 750px; margin: auto; padding: 28px; border: 1px solid #E2E8F0; border-radius: 8px; }
            .header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 2px solid #2563EB; padding-bottom: 16px; }
            .brand { font-size: 22px; font-weight: bold; color: #2563EB; }
            .details-grid { display: flex; justify-content: space-between; margin: 20px 0; font-size: 12.5px; }
            .table { width: 100%; border-collapse: collapse; margin-top: 16px; }
            .table th { background: #F8FAFC; text-align: left; padding: 10px; font-size: 11px; text-transform: uppercase; color: #64748B; border-bottom: 1px solid #E2E8F0; }
            .table td { padding: 10px; border-bottom: 1px solid #E2E8F0; font-size: 12.5px; }
            .taka { font-size: 1.25em; font-weight: 800; font-family: 'Segoe UI Symbol', 'Noto Sans Bengali', Arial, sans-serif; }
            .totals { margin-top: 16px; text-align: right; }
            .totals table { margin-left: auto; width: 300px; font-size: 13px; }
            .totals td { padding: 5px 0; }
            .footer { margin-top: 32px; text-align: center; font-size: 11.5px; color: #64748B; border-top: 1px solid #E2E8F0; padding-top: 16px; }
            @media print {
              body { padding: 0; }
              .invoice-box { border: none; padding: 0; }
            }
          </style>
        </head>
        <body>
          <div class="invoice-box">
            <div class="header">
              <div>
                <div class="brand">$companyName</div>
                <div style="font-size: 12px; color: #64748B; margin-top: 2px;">$_companyAddress${_companyPhone.isNotEmpty ? ' · $_companyPhone' : ''}</div>
              </div>
              <div style="text-align: right;">
                <h2 style="margin: 0; color: #0F172A; font-size: 18px;">RETAIL INVOICE</h2>
                <div style="font-size: 13px; font-weight: bold; color: #2563EB; margin-top: 3px;">${order.invoiceNo}</div>
                <div style="font-size: 11.5px; color: #64748B;">Date: ${order.date}, ${order.time}</div>
              </div>
            </div>

            <div class="details-grid">
              <div>
                <div style="color: #64748B; font-size: 11px; font-weight: bold; text-transform: uppercase;">Billed To (Retailer)</div>
                <div style="font-size: 13.5px; font-weight: bold; margin-top: 3px;">$storeNameUpper</div>
                <div style="color: #64748B;">Owner: ${order.retailerOwner}</div>
                <div style="color: #64748B;">Phone: ${order.retailerPhone}</div>
                <div style="color: #64748B;">Address: ${order.retailerAddress}</div>
              </div>
              <div style="text-align: right;">
                <div style="color: #64748B; font-size: 11px; font-weight: bold; text-transform: uppercase;">Sales & Delivery</div>
                <div style="font-size: 13px; font-weight: bold; margin-top: 3px;">Salesman: ${order.salesmanName}</div>
                <div style="color: #64748B;">Salesman Phone: $salesmanPhone</div>
                <div style="color: #64748B;">Payment Method: Cash</div>
                <div style="color: #64748B;">Payment Status: <strong>${order.paymentStatus}</strong></div>
                <div style="color: #64748B;">Shipment: <strong>${order.shipmentStatus}</strong></div>
              </div>
            </div>

            <table class="table">
              <thead>
                <tr>
                  <th style="width: 44px; text-align: center;">SL</th>
                  <th>Product Item</th>
                  <th style="text-align: right;">Qty</th>
                  <th style="text-align: right;">Unit Price</th>
                  <th style="text-align: right;">Subtotal</th>
                </tr>
              </thead>
              <tbody>
                $itemsHtml
              </tbody>
            </table>

            <div class="totals">
              <table>
                <tr>
                  <td>Subtotal:</td>
                  <td style="text-align: right;"><strong><span class="taka">৳</span> ${subtotal.toStringAsFixed(0)}</strong></td>
                </tr>
                <tr>
                  <td>VAT (15%):</td>
                  <td style="text-align: right;"><strong><span class="taka">৳</span> ${vatAmount.toStringAsFixed(0)}</strong></td>
                </tr>
                <tr>
                  <td>Amount Paid (Cash):</td>
                  <td style="text-align: right;"><strong><span class="taka">৳</span> ${order.paidAmount.toStringAsFixed(0)}</strong></td>
                </tr>
                <tr style="border-top: 1.5px solid #0F172A;">
                  <td><strong style="font-size: 15px;">Grand Total:</strong></td>
                  <td style="text-align: right; color: #2563EB;"><strong style="font-size: 16px;"><span class="taka">৳</span> ${grandTotal.toStringAsFixed(0)}</strong></td>
                </tr>
              </table>
            </div>

            <div class="footer">
              <p style="font-weight: 600; color: #0F172A; margin-bottom: 6px;">If you have any question about this invoice Please contact to $salesmanPhone</p>
              <p style="margin: 4px 0;">Thank you for doing business with $companyName.</p>
              <p style="font-size: 10px; color: #94A3B8; margin-top: 4px;">Computer-generated retail invoice · Sales-Man System</p>
            </div>
          </div>
          <script>
            window.onload = function() {
              window.print();
            };
          </script>
        </body>
        </html>
      ''';

      WebPlatform.printHtmlDocument(invoiceHtml);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<OrdersViewModel>();
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final isMobile = ResponsiveLayout.isMobile(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: Drawer(
        child: AppSidebar(activeRoute: AppRouter.orders),
      ),
      body: Row(
        children: [
          if (isDesktop)
            const AppSidebar(activeRoute: AppRouter.orders),
          Expanded(
            child: Column(
              children: [
                AppTopbar(
                  title: 'Order ${_currentOrder.invoiceNo}',
                  subtitle: 'Orders / Order details',
                  onSearchChanged: (q) => setState(() => _itemSearchQuery = q),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isMobile ? 16 : 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Top Navigation & Actions Bar
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                                  onPressed: () {
                                    if (Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                    } else {
                                      Navigator.of(context).pushReplacementNamed(AppRouter.orders);
                                    }
                                  },
                                ),
                                StatusBadge(status: 'Payment ${_currentOrder.paymentStatus}'),
                                StatusBadge(status: 'Shipment ${_currentOrder.shipmentStatus}'),
                              ],
                            ),

                            // 4.3 Print Invoice Button & Actions
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor: AppColors.surface,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    side: const BorderSide(color: AppColors.cardBorder),
                                  ),
                                  icon: const Icon(Icons.print_rounded, size: 18, color: AppColors.textPrimary),
                                  label: const Text('Print Invoice', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold)),
                                  onPressed: _printInvoice,
                                ),

                                // Mark as Failed Button
                                if (_currentOrder.paymentStatus != 'Failed' && _currentOrder.shipmentStatus != 'Failed')
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: AppColors.surface,
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      side: const BorderSide(color: AppColors.danger),
                                    ),
                                    icon: const Icon(Icons.cancel_outlined, size: 18, color: AppColors.danger),
                                    label: const Text('Mark as Failed', style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.bold)),
                                    onPressed: () async {
                                      await viewModel.updateOrderStatus(
                                        _currentOrder.id,
                                        paymentStatus: 'Failed',
                                        shipmentStatus: 'Failed',
                                      );
                                      setState(() {
                                        _currentOrder = _currentOrder.copyWith(
                                          paymentStatus: 'Failed',
                                          shipmentStatus: 'Failed',
                                        );
                                      });
                                    },
                                  ),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // 4.1 Compact Order Date & Delivery Timeline Bar
                        _buildCompactTimelineCard(),

                        const SizedBox(height: 20),

                        // Main 2-Column Content
                        if (isDesktop)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Left: Items & Payments
                              Expanded(
                                flex: 7,
                                child: Column(
                                  children: [
                                    _buildOrderItemsCard(),
                                    const SizedBox(height: 20),
                                    _buildCashPaymentCard(viewModel),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 20),
                              // Right: Retailer Location Map, Retailer Info, Salesman
                              Expanded(
                                flex: 5,
                                child: Column(
                                  children: [
                                    // Retailer Location Map & Info Card
                                    _buildRetailerCardWithMap(),
                                    const SizedBox(height: 20),
                                    _buildSalesmanCard(),
                                    const SizedBox(height: 20),
                                    _buildShipmentControlCard(viewModel),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else
                          Column(
                            children: [
                              _buildOrderItemsCard(),
                              const SizedBox(height: 20),
                              _buildCashPaymentCard(viewModel),
                              const SizedBox(height: 20),
                              _buildRetailerCardWithMap(),
                              const SizedBox(height: 20),
                              _buildSalesmanCard(),
                              const SizedBox(height: 20),
                              _buildShipmentControlCard(viewModel),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 4.1 Compact Order Date and Delivery Timeline
  Widget _buildCompactTimelineCard() {
    final isDelivered = _currentOrder.shipmentStatus == 'Delivered';
    final isFailed = _currentOrder.shipmentStatus == 'Failed';
    final isMobile = ResponsiveLayout.isMobile(context);

    final dateInfo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.primary),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ordered: ${_currentOrder.date}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            Text(isDelivered ? 'Shipped: ${_currentOrder.date}' : 'Status: ${_currentOrder.shipmentStatus}',
                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
          ],
        ),
      ],
    );

    final stepsRow = Row(
      children: [
        _compactTimelineStep('Placed', isCompleted: true),
        _compactTimelineLine(isCompleted: !isFailed),
        _compactTimelineStep('Pending', isCompleted: !isFailed),
        _compactTimelineLine(isCompleted: isDelivered),
        _compactTimelineStep(isFailed ? 'Failed' : 'Delivered', isCompleted: isDelivered, isFailed: isFailed),
      ],
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dateInfo,
                const Divider(height: 20, color: AppColors.cardBorder),
                stepsRow,
              ],
            )
          : Row(
              children: [
                dateInfo,
                const SizedBox(width: 24),
                const SizedBox(height: 24, child: VerticalDivider(width: 1, color: AppColors.cardBorder)),
                const SizedBox(width: 24),
                Expanded(child: stepsRow),
              ],
            ),
    );
  }

  Widget _compactTimelineStep(String title, {required bool isCompleted, bool isFailed = false}) {
    final color = isFailed ? AppColors.danger : (isCompleted ? AppColors.primary : AppColors.cardBorder);
    final icon = isFailed ? Icons.cancel : (isCompleted ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 4),
        Text(title, style: TextStyle(fontSize: 11.5, fontWeight: isCompleted || isFailed ? FontWeight.bold : FontWeight.normal, color: isCompleted || isFailed ? AppColors.textPrimary : AppColors.textMuted)),
      ],
    );
  }

  Widget _compactTimelineLine({required bool isCompleted}) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: isCompleted ? AppColors.primary : AppColors.cardBorder,
      ),
    );
  }

  String _computeInitials(String rawName, String fallback) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return fallback;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length > 1 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return trimmed.substring(0, trimmed.length.clamp(1, 2)).toUpperCase();
  }

  // Retailer Location Map & Info
  Widget _buildRetailerCardWithMap() {
    final retailerLoc = (_currentOrder.latitude != null && _currentOrder.longitude != null)
        ? LatLng(_currentOrder.latitude!, _currentOrder.longitude!)
        : const LatLng(23.8103, 90.4125);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Retailer Map at top
          SizedBox(
            height: 160,
            child: TrackingMapView(
              controller: _mapController,
              initialCenter: retailerLoc,
              markers: [
                TrackingMapMarker(
                  id: 'retailer-pin',
                  point: retailerLoc,
                  label: _currentOrder.retailerName,
                  initials: _computeInitials(_currentOrder.retailerOwner, 'RT'),
                  color: AppColors.primary,
                  isSelected: true,
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Retailer Info', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(6)),
                      child: const Text('GPS Mapped', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(_currentOrder.retailerName.toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text('Owner: ${_currentOrder.retailerOwner}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text('Phone: ${_currentOrder.retailerPhone}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text('Address: ${_currentOrder.retailerAddress}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItemsCard() {
    final subtotal = _currentOrder.totalAmount;
    final vatAmount = subtotal * 0.15;
    final grandTotal = subtotal + vatAmount;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Order items (${_currentOrder.items.length})',
            style: AppTypography.h3Bold.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 24,
              headingRowColor: WidgetStateProperty.all(AppColors.background),
              columns: const [
                DataColumn(label: Text('SL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
                DataColumn(label: Text('PRODUCT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
                DataColumn(numeric: true, label: Text('QTY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
                DataColumn(numeric: true, label: Text('UNIT PRICE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
                DataColumn(numeric: true, label: Text('SUBTOTAL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary))),
              ],
              rows: _currentOrder.items
                  .asMap()
                  .entries
                  .where((entry) {
                    final q = _itemSearchQuery.trim().toLowerCase();
                    if (q.isEmpty) return true;
                    return entry.value.productName.toLowerCase().contains(q) ||
                        entry.value.sku.toLowerCase().contains(q);
                  })
                  .map((entry) {
                final sl = entry.key + 1;
                final item = entry.value;
                return DataRow(
                  cells: [
                    DataCell(Text('$sl', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
                    DataCell(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(item.sku, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        ],
                      ),
                    ),
                    DataCell(Text('${item.qty}', style: const TextStyle(fontSize: 13))),
                    DataCell(Text('৳ ${item.unitPrice.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                    DataCell(Text('৳ ${item.subtotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
                  ],
                );
              }).toList(),
            ),
          ),
          const Divider(height: 20, color: AppColors.cardBorder),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Subtotal', style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
              Text('৳ ${subtotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('VAT (15%)', style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary)),
              Text('৳ ${vatAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text('Grand Total (incl. 15% VAT)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
              const SizedBox(width: 8),
              Text('৳ ${grandTotal.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19, color: AppColors.primary)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCashPaymentCard(OrdersViewModel viewModel) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Cash Collection Record', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              StatusBadge(status: _currentOrder.paymentStatus),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Payment method: Cash',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Amount Paid:', style: TextStyle(fontSize: 13)),
              Text('৳ ${_currentOrder.paidAmount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Payment Due:', style: TextStyle(fontSize: 13)),
              Text('৳ ${_currentOrder.dueAmount.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: _currentOrder.dueAmount > 0 ? AppColors.danger : AppColors.success)),
            ],
          ),
          if (_currentOrder.dueAmount > 0 && _currentOrder.paymentStatus != 'Failed') ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: AppColors.surface),
                icon: const Icon(Icons.attach_money, size: 18),
                label: const Text('Record Full Cash Payment'),
                onPressed: () async {
                  await viewModel.updateOrderStatus(
                    _currentOrder.id,
                    paymentStatus: 'Paid',
                    paidAmount: _currentOrder.totalAmount,
                  );
                  setState(() {
                    _currentOrder = _currentOrder.copyWith(
                      paymentStatus: 'Paid',
                      paidAmount: _currentOrder.totalAmount,
                    );
                  });
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSalesmanCard() {
    final initials = _computeInitials(_currentOrder.salesmanName, 'SR');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primary,
            child: Text(initials, style: const TextStyle(color: AppColors.surface, fontWeight: FontWeight.bold, fontSize: 12)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_currentOrder.salesmanName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                Text(_currentOrder.salesmanPhone, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShipmentControlCard(OrdersViewModel viewModel) {
    final isPaid = _currentOrder.paymentStatus == 'Paid';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Shipment Status', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
          const SizedBox(height: 10),
          Row(
            children: [
              const Text('Current Status: ', style: TextStyle(fontSize: 12.5)),
              StatusBadge(status: _currentOrder.shipmentStatus),
            ],
          ),
          const SizedBox(height: 14),
          if (!isPaid && _currentOrder.shipmentStatus != 'Delivered' && _currentOrder.shipmentStatus != 'Failed') ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Payment is pending. Record full cash payment before marking order as delivered.',
                      style: TextStyle(fontSize: 11.5, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_currentOrder.shipmentStatus != 'Delivered' && _currentOrder.shipmentStatus != 'Failed') ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isPaid ? AppColors.primary : AppColors.textMuted,
                  foregroundColor: AppColors.surface,
                ),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Mark as Delivered'),
                onPressed: isPaid
                    ? () async {
                        await viewModel.updateOrderStatus(
                          _currentOrder.id,
                          shipmentStatus: 'Delivered',
                        );
                        setState(() {
                          _currentOrder = _currentOrder.copyWith(shipmentStatus: 'Delivered');
                        });
                      }
                    : () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Payment must be recorded as Paid before order delivery can be completed.'),
                            backgroundColor: AppColors.warning,
                          ),
                        );
                      },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
