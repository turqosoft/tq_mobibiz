import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobibiz/provider/provider.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/utils/sharedpreference.dart';
import 'package:mobibiz/view/attendance/attendance.dart';
import 'package:mobibiz/view/current_stock/current_stock_list.dart';
import 'package:mobibiz/view/customers/customers_list_screen.dart';
import 'package:mobibiz/view/home/widgets/drawer.dart';
import 'package:provider/provider.dart';
import 'package:mobibiz/view/items/item_list_screen.dart';
import 'package:mobibiz/view/material_demand/MaterialDemandScreen.dart';
import 'package:mobibiz/view/new_Transcation/get_sales_order.dart';
import 'package:mobibiz/view/new_Transcation/payment_recipt_list.dart';
import 'package:lottie/lottie.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobibiz/view/material_request/material_request.dart';
import 'package:mobibiz/view/pick_list/PickList.dart';
import 'package:mobibiz/view/purchase_receipt/PurchaseReceipt.dart';
import 'package:mobibiz/view/purchase_request/PurchaseRequestScreen.dart';
import 'package:mobibiz/view/sales_invoice.dart/SalesInvoice.dart';
import 'package:mobibiz/view/sales_return/SalesReturn.dart';
import 'package:mobibiz/view/stock_updates/StockReconciliationScreen.dart';
import 'package:mobibiz/view/supplier_pricing/SupplierPricing.dart';
import 'package:mobibiz/model/customer_list_model.dart' as customer;
import 'package:shared_preferences/shared_preferences.dart';
import '../../model/geofence_model.dart';
import '../../model/home_tile_response.dart';
import '../Appointments/appointments_screen.dart';
import '../PickItems/pickScreen.dart';
import '../ToDo/todos_screen.dart';
import '../estimatePreparation/estimate_tab_screen.dart';
import '../maintenance_visit/MaintenanceScheduleTaskListScreen.dart';
import '../member_registration/memberRegistrationScreen.dart';
import '../pos_invoice/PosInvoice.dart';
import '../pos_invoice/PosOpeningEntry.dart';
import '../projects/project_list_screen.dart';
import '../sales_manager/SalesManagerScreen.dart';
import '../sales_quotation/SalesQuotation.dart';
import '../task/task_screen.dart';
import 'anti_spoof_service.dart';
import 'face_capture_screen.dart';


class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SharedPrefService _sharedPrefService = SharedPrefService();
  bool isLoading = false;
  List<GridItem> gridItems = [];
  Timer? _pollingTimer;
  String? _lastPickListName;
  bool _isInitialLoad = true;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _isDialogShowing = false; // ✅ Single declaration here
  /// Selected footer group
  String? _selectedGroup;
  static const int _maxFooterTabs = 4;
  Map<String, Map<String, dynamic>> _usage = {};
  String _usageKey = 'menu_usage';
  static const int _frequentCount = 4;
  static const double _minScore = 1.5; // ignore one-off taps
  @override
  void initState() {
    super.initState();
    // _startPolling();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _homeDetails();
      _loadUsage();
      await _loadUserInfo();
      _printStoredLoginDetails();
      _employeeDetails();

      final provider = Provider.of<SalesOrderProvider>(context, listen: false);

      await provider.checkIfUserIsEmployee(context);

      // 🔹 Initial load completed
      _isInitialLoad = false;
    });
  }
  /// menu_id -> ERPNext doctype, used by the global search.
  /// Only menu items the user has access to are searched.
  /// Edit/extend this to match your menu ids.
  static const Map<String, String> _menuToDoctype = {
    'Sales Order': 'Sales Order',
    'Sales Invoice': 'Sales Invoice',
    'Sales Quotation': 'Quotation',
    'Pick List': 'Pick List',
    'Customers': 'Customer',
    'Products': 'Item',
    'Purchase Receipt': 'Purchase Receipt',
    'Material Request': 'Material Request',
    'Projects': 'Project',
    'Tasks': 'Task',
    'Receipts': 'Payment Entry',
  };
  double _decayed(Map<String, dynamic> e) {
    final last = DateTime.fromMillisecondsSinceEpoch(e['l'] as int);
    final days = DateTime.now().difference(last).inHours / 24;
    return (e['s'] as num).toDouble() * pow(0.9, days);
  }

  Future<void> _loadUsage() async {
    // one key per user, so a shared phone keeps separate habits
    final email = await _sharedPrefService.getEmailId();
    _usageKey = 'menu_usage_${email ?? ''}';

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_usageKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _usage = decoded.map(
              (k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)),
        );
      });
    } catch (_) {
      // corrupted data - start fresh
    }
  }

  Future<void> _recordUsage(String? menu) async {
    if (menu == null) return;
    final e = _usage[menu];
    final score = (e == null ? 0.0 : _decayed(e)) + 1;
    _usage[menu] = {'s': score, 'l': DateTime.now().millisecondsSinceEpoch};
    if (mounted) setState(() {});

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_usageKey, jsonEncode(_usage));
  }
  // ---------- grouping helpers ----------
  List<String> get _groups {
    final groups = gridItems.map((i) => i.group).toSet().toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (groups.remove('Others')) groups.add('Others');
    return groups;
  }
  List<GridItem> get _frequentItems {
    final ranked = gridItems.where((i) {
      final e = _usage[i.title];
      return e != null && _decayed(e) >= _minScore;
    }).toList()
      ..sort((a, b) =>
          _decayed(_usage[b.title]!).compareTo(_decayed(_usage[a.title]!)));
    return ranked.take(_frequentCount).toList();
  }
// gridItems is already sorted, so the filtered list stays sorted
  List<GridItem> get _visibleItems =>
      gridItems.where((i) => i.group == _selectedGroup).toList();

  static IconData _iconForGroup(String group) {
    final g = group.toLowerCase();
    if (g.contains('sales') || g.contains('selling')) return Icons.point_of_sale;
    if (g.contains('stock') || g.contains('inventory')) return Icons.inventory_2_outlined;
    if (g.contains('purchase') || g.contains('buying')) return Icons.shopping_cart_outlined;
    if (g.contains('account')) return Icons.account_balance_wallet_outlined;
    if (g.contains('hr') || g.contains('employee')) return Icons.badge_outlined;
    if (g.contains('crm') || g.contains('customer')) return Icons.people_outline;
    if (g.contains('project') || g.contains('task')) return Icons.task_alt;
    if (g.contains('report')) return Icons.bar_chart;
    return Icons.folder_open;
  }
  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }
  String _fullName = '';
  String _company = '';

  Future<void> _loadUserInfo() async {
    final fullName = await _sharedPrefService.getFullName();
    final company = await _sharedPrefService.getCompany();

    setState(() {
      _fullName = fullName ?? '';
      _company = company ?? '';
    });
  }


  Future<void> _printStoredLoginDetails() async {
    await _sharedPrefService.printLoginDetails();
  }


  Future<void> _homeDetails() async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    setState(() => isLoading = true);

    try {
      final homeData = await provider.homeDetails(context);
      if (homeData != null && homeData.message != null) {
        final items = homeData.message!.map((msg) {
          final group = (msg.tqMenuGroup ?? '').trim();
          return GridItem(
            icon: _getIconForMenu(msg.tqMenuItem),
            title: msg.tqMenuItem ?? 'Unknown',
            group: group.isEmpty ? 'Others' : group,
            // navigateTo: (context) => _navigateToScreen(msg.tqMenuItem, context),
            // navigateTo: (_) {
            //   if (!mounted) return;
            //   _navigateToScreen(msg.tqMenuItem, this.context);
            // },
            navigateTo: (_) {
              if (!mounted) return;
              _recordUsage(msg.tqMenuItem);
              _navigateToScreen(msg.tqMenuItem, this.context);
            },
          );
        }).toList();

        // sort menu items alphabetically
        items.sort(
                (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

        // DEBUG: should print {Stock, ESS, Sales, Purchase, Support}
        debugPrint('HOME GROUPS: ${items.map((i) => i.group).toSet()}');

        if (!mounted) return;
        setState(() {
          gridItems = items;
          if (_selectedGroup == null || !_groups.contains(_selectedGroup)) {
            _selectedGroup = _groups.isNotEmpty ? _groups.first : null;
          }
        });
      }
    } catch (e) {
      print('Error fetching home tiles: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _employeeDetails() async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    String? emailId = await _sharedPrefService.getEmailId();
    try {
      await provider.employeeDetails(emailId!, context);
    } catch (e) {
      print('Error fetching employee details: $e');
    }
  }

  // ---------- global search ----------
  // void _openSearch() {
  //   final provider = Provider.of<SalesOrderProvider>(context, listen: false);
  //
  //   // Doctypes the user can reach through their menu
  //   final doctypes = gridItems
  //       .map((i) => _menuToDoctype[i.title])
  //       .whereType<String>()
  //       .toSet()
  //       .toList();
  //
  //   showSearch(
  //     context: context,
  //     delegate: GlobalSearchDelegate(
  //       menuItems: gridItems,
  //       searchDocuments: (q) => provider.globalSearch(context, q, doctypes),
  //       onOpenDocument: _openSearchResult,
  //     ),
  //   );
  // }
  void _openSearch() {
    showSearch(
      context: context,
      delegate: GlobalSearchDelegate(menuItems: gridItems),
    );
  }
  /// Opens the module (list screen) that the result belongs to.
  /// Deep-linking straight to the document needs the detail screen
  /// constructors - add them per doctype here when ready.
  void _openSearchResult(SearchResult r) {
    final menuId = _menuToDoctype.entries
        .firstWhere((e) => e.value == r.doctype,
        orElse: () => const MapEntry('', ''))
        .key;
    if (menuId.isEmpty || !mounted) return;
    _navigateToScreen(menuId, context);
  }

  // // ---------- UI ----------
  // Widget _buildSearchBar() {
  //   return Padding(
  //     padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
  //     child: GestureDetector(
  //       onTap: _openSearch,
  //       child: Container(
  //         height: 42,
  //         padding: const EdgeInsets.symmetric(horizontal: 12),
  //         decoration: BoxDecoration(
  //           color: Colors.white,
  //           borderRadius: BorderRadius.circular(24),
  //         ),
  //         child: const Row(
  //           children: [
  //             Icon(Icons.search, color: Colors.black54, size: 20),
  //             SizedBox(width: 8),
  //             Expanded(
  //               child: Text(
  //                 'Search invoices, pick lists, customers...',
  //                 overflow: TextOverflow.ellipsis,
  //                 style: TextStyle(color: Colors.black54, fontSize: 13),
  //               ),
  //             ),
  //           ],
  //         ),
  //       ),
  //     ),
  //   );
  // }
  /// Footer with one tab per menu group; scrolls if there are many groups.
  Widget _buildFooter() {
    final groups = _groups;
    if (groups.isEmpty) return const SizedBox.shrink();

    final hasOverflow = groups.length > _maxFooterTabs;
    final visible =
    hasOverflow ? groups.take(_maxFooterTabs - 1).toList() : groups;
    final overflow =
    hasOverflow ? groups.skip(_maxFooterTabs - 1).toList() : <String>[];
    final moreSelected = overflow.contains(_selectedGroup);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 72,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            // color: const Color(0xFF262626),
            color: AppColors.primaryColor,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: Colors.white12),
            boxShadow: const [
              BoxShadow(
                  color: Colors.black38, blurRadius: 16, offset: Offset(0, 4)),
            ],
          ),
          child: Row(
            children: [
              for (final g in visible)
                Expanded(
                  child: _FooterTab(
                    icon: _iconForGroup(g),
                    label: g,
                    selected: g == _selectedGroup,
                    onTap: () => setState(() => _selectedGroup = g),
                  ),
                ),
              if (hasOverflow)
                Expanded(
                  child: _FooterTab(
                    // when a group from the overflow list is active,
                    // the More tab shows that group's icon and name
                    icon: moreSelected
                        ? _iconForGroup(_selectedGroup!)
                        : Icons.more_horiz,
                    label: moreSelected ? _selectedGroup! : 'More',
                    selected: moreSelected,
                    onTap: () => _showMoreGroups(overflow),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  void _showMoreGroups(List<String> groups) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.black26,
      transitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (ctx, _, __) {
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            // above the floating footer, aligned with the More tab
            padding: EdgeInsets.only(
                right: 16, bottom: 72 + 12 + 8 + bottomInset),
            child: Material(
              color: const Color(0xCBFFFFFF),
              elevation: 12,
              borderRadius: BorderRadius.circular(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 190, maxWidth: 240),
                child: IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      for (final g in groups)
                        InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            setState(() => _selectedGroup = g);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Row(
                              children: [
                                Icon(_iconForGroup(g),
                                    size: 20,
                                    color: g == _selectedGroup
                                        ? Colors.black
                                        : Colors.black87),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    g,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: g == _selectedGroup
                                          ? Colors.black
                                          : Colors.black87,
                                      fontWeight: g == _selectedGroup
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (g == _selectedGroup) ...[
                                  const SizedBox(width: 12),
                                  const Icon(Icons.check,
                                      size: 18, color: Colors.black),
                                ],
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    );
  }
  Widget _buildGroupHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Text(
        _selectedGroup ?? '',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildGrid(bool isEmployee) {
    final items = _visibleItems;
    if (items.isEmpty) {
      return const Center(child: Text('No items in this group'));
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.2,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        final disabled = item.title == 'Checkin' && !isEmployee;
        return GestureDetector(
          onTap: disabled ? null : () => item.navigateTo?.call(context),
          child: Opacity(
            opacity: disabled ? 0.5 : 1,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(item.icon,
                      size: 26, color: disabled ? Colors.grey : Colors.black),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      item.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: disabled ? Colors.grey : Colors.black),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
  void _showNotificationDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Notifications',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: _buildNotificationContent(),
          ),
          actions: [
            TextButton(
              onPressed: () {
                // Optional: mark all as read
                Navigator.pop(context);
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  IconData _getIconForMenu(String? menuItem) {
    switch (menuItem) {
      case 'Checkin': return Icons.person;
      case 'Attendance': return Icons.calendar_month;
      case 'Sales Order': return Icons.add_box_rounded;
      case 'Receipts': return Icons.inventory;
      case 'Supplier Pricing': return Icons.price_change_outlined;
      case 'Sales Return': return Icons.assignment_return_outlined;
      case 'Products': return Icons.library_books;
      case 'Purchase Request': return Icons.find_in_page;
      case 'Pick List': return Icons.whatshot_sharp;
      case 'Customers': return Icons.group;
      case 'Stock': return Icons.card_travel;
      case 'Stock Updates': return Icons.system_update_alt_outlined;
      case 'Material Request': return Icons.request_quote;
      case 'Material Demand': return Icons.accessibility_new;
      case 'Purchase Receipt': return Icons.receipt_sharp;
      case 'Sales Invoice': return Icons.receipt_long_sharp;
      case 'POS Invoice': return Icons.computer_rounded;
      case 'Sales Quotation': return Icons.quora;
      case 'Member Registration': return Icons.new_label_outlined;
      case 'Sales Manager': return Icons.person_sharp;
      case 'ToDos': return Icons.format_list_numbered;
      case 'Tasks': return Icons.task;
      case 'Projects': return Icons.work;
      case 'Estimate': return Icons.co_present_outlined;
      case 'Maintenance Visit': return Icons.workspace_premium;
      case 'Patient Appointment': return Icons.local_hospital_sharp;
      case 'Pick': return Icons.takeout_dining;
      case 'Order Punching': return Icons.takeout_dining;


      default: return Icons.help_outline;
    }
  }

  void _navigateToScreen(String? menuItem, BuildContext context) async {
    if (menuItem == null) return;

    switch (menuItem) {
      case 'Checkin':
      // 🛑 Block if dialog is already open or loading
        if (_isDialogShowing) return;

        final provider = Provider.of<SalesOrderProvider>(context, listen: false);

        if (!provider.isEmployee) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Only employees can use the Checkin module.")),
          );
          return;
        }

        // 🛑 Block if already fetching (concurrent taps during API call)
        if (provider.isInitializing) return;

        // ✅ Lock immediately before async gap
        setState(() => _isDialogShowing = true);

        try {
          await provider.initializeCheckinStatus();
        } catch (e) {
          setState(() => _isDialogShowing = false);
          return;
        }

        if (!context.mounted) {
          setState(() => _isDialogShowing = false);
          return;
        }

        _showPopupDialog(context);
        break;
      case 'Attendance': Navigator.push(context, MaterialPageRoute(builder: (_) => AttendanceCalendar())); break;
      case 'Sales Order': Navigator.push(context, MaterialPageRoute(builder: (_) => SalesOrderPage())); break;
      // case 'Receipts': Navigator.push(context, MaterialPageRoute(builder: (_) => PaymentReciptScreen())); break;
      case 'Supplier Pricing': Navigator.push(context, MaterialPageRoute(builder: (_) => SupplierPricingScreen())); break;
      case 'Sales Return': Navigator.push(context, MaterialPageRoute(builder: (_) => SalesReturnScreen())); break;
      case 'Products': Navigator.push(context, MaterialPageRoute(builder: (_) => ItemListScreen())); break;
      case 'Purchase Request': Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseRequestListScreen())); break;
      case 'Pick List': Navigator.push(context, MaterialPageRoute(builder: (_) => PickListPage())); break;
      // case 'Order Punching':
      //   Navigator.push(context, MaterialPageRoute(
      //     builder: (_) => SalesOrderPunchingScreen(
      //       executiveName: _fullName,
      //       onSubmit: (payload) async {
      //         // call your provider / API here
      //       },
      //     ),
      //   ));
      //   break;
      case 'Customers':
      // ✅ Show loading indicator
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Loading customers...'),
                  ],
                ),
              ),
            ),
          ),
        );

        try {
          // ✅ Preload customer data
          final provider = Provider.of<SalesOrderProvider>(context, listen: false);
          await provider.customerList(context);

          // ✅ Close loading dialog
          if (context.mounted) {
            Navigator.pop(context);
          }

          // ✅ Navigate to customer screen
          if (context.mounted) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => CustomersListScreen()),
            );
          }
        } catch (e) {
          // ✅ Close loading dialog on error
          if (context.mounted) {
            Navigator.pop(context);
          }

          // ✅ Show error message
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to load customers: ${e.toString()}'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
        break;

      case 'Stock': Navigator.push(context, MaterialPageRoute(builder: (_) => CurrentStockList())); break;
      case 'Stock Updates': Navigator.push(context, MaterialPageRoute(builder: (_) => StockReconciliationScreen())); break;
      case 'Material Request': Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialRequest())); break;
      case 'Material Demand': Navigator.push(context, MaterialPageRoute(builder: (_) => MaterialDemandScreen())); break;
      // case 'Work Order': Navigator.push(context, MaterialPageRoute(builder: (_) => WorkOrderListScreen())); break;
      // case 'Job Card': Navigator.push(context, MaterialPageRoute(builder: (_) => JobCardListScreen())); break;
      case 'Purchase Receipt': Navigator.push(context, MaterialPageRoute(builder: (_) => PurchaseReceiptScreen())); break;
      case 'Sales Invoice': Navigator.push(context, MaterialPageRoute(builder: (_) => SalesInvoicePage())); break;
      case 'Sales Quotation': Navigator.push(context, MaterialPageRoute(builder: (_) => SalesQuotationPage())); break;
      case 'Member Registration': Navigator.push(context, MaterialPageRoute(builder: (_) => MemberRegistrationScreen())); break;
      case 'Sales Manager': Navigator.push(context, MaterialPageRoute(builder: (_) => SalesManagerScreen())); break;
      case 'ToDos': Navigator.push(context, MaterialPageRoute(builder: (_) => ToDosScreen())); break;
      case 'Tasks': Navigator.push(context, MaterialPageRoute(builder: (_) => TaskScreen())); break;
      case 'Projects': Navigator.push(context, MaterialPageRoute(builder: (_) => ProjectListScreen())); break;
      case 'Maintenance Visit': Navigator.push(context, MaterialPageRoute(builder: (_) => MaintenanceScheduleTaskListScreen())); break;
      case 'Estimate': Navigator.push(context, MaterialPageRoute(builder: (_) => EstimateTabScreen())); break;
      case 'Patient Appointment': Navigator.push(context, MaterialPageRoute(builder: (_) => AppointmentsScreen())); break;
      case 'Pick': Navigator.push(context, MaterialPageRoute(builder: (_) => PickItemsPage())); break;
      case 'POS Invoice':
        final provider = Provider.of<SalesOrderProvider>(context, listen: false);

        final userEmail = await provider.getLoggedInUserIdentifier();
        if (userEmail == null) {
          debugPrint("User email not found");
          return;
        }

        final hasOpeningEntry = await provider.checkOpeningEntry(userEmail);

        if (hasOpeningEntry) {
          Navigator.push(
            context,
            MaterialPageRoute(
              // builder: (_) => PosInvoiceScreen(userEmail: userEmail),
              builder: (_) => PosInvoicePage(userEmail: userEmail),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PosOpeningScreen(userEmail: userEmail),
            ),
          );
        }
        break;

    }
  }
  void _showPopupDialog(BuildContext context) {
    final String formattedDateTime =
    DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now());

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Consumer<SalesOrderProvider>(
          builder: (context, provider, child) {
            return CustomDialog(
              onCheckIn: () async {
                Future.microtask(() async {
                  final scaffoldMessenger = ScaffoldMessenger.of(context);
                  if (provider.errorMessage != null) {
                    scaffoldMessenger.showSnackBar(
                      SnackBar(content: Text(provider.errorMessage!)),
                    );
                  } else {
                    final message = provider.isCheckedIn
                        ? 'Check-out successful!'
                        : 'Check-in successful!';
                    _showMessagePopup(context, message);
                  }
                });
              },
              isCheckedIn: provider.isCheckedIn,
              formattedDateTime: formattedDateTime,
            );
          },
        );
      },
    ).whenComplete(() {
      // ✅ Reset lock when dialog is dismissed
      if (mounted) {
        setState(() => _isDialogShowing = false);
      }
    });
  }

  void _showMessagePopup(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 100,
              ),
              const SizedBox(height: 20),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryColor,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              child: const Text(
                'Close',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        );
      },
    );
  }

  // Widget _buildPrompt() {
  //   return const Padding(
  //     padding: EdgeInsets.fromLTRB(16, 6, 16, 10),
  //     child: Text(
  //       "What do you want to do today?",
  //       style: TextStyle(
  //         fontSize: 15,
  //         fontWeight: FontWeight.w600,
  //       ),
  //     ),
  //   );
  // }

  // @override
  // Widget build(BuildContext context) {
  //   final provider = context.watch<SalesOrderProvider>();
  //   final isEmployee = provider.isEmployee;
  //
  //   return Scaffold(
  //       key: _scaffoldKey,
  //       backgroundColor: const Color.fromARGB(255, 206, 251, 246),
  //       appBar: AppBar(
  //         automaticallyImplyLeading: false, // ❗ remove hamburger
  //         backgroundColor: AppColors.primaryColor,
  //         elevation: 0,
  //         toolbarHeight: 120, // 🔑 makes it look like image
  //         title: Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //             // Top row (App name + icons)
  //             Row(
  //               mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //               children: [
  //                 const Text(
  //                   'MobiBizz',
  //                   style: TextStyle(
  //                     fontSize: 18,
  //                     color: Colors.white,
  //                     fontWeight: FontWeight.bold,
  //                   ),
  //                 ),
  //                 Row(
  //                   children: [
  //                     IconButton(
  //                       icon: const Icon(Icons.notifications_none, color: Colors.white),
  //                       onPressed: () => _showNotificationDialog(context),
  //                     ),
  //                     GestureDetector(
  //                       onTap: () {
  //                         _scaffoldKey.currentState?.openDrawer(); // ✅ OPEN DRAWER
  //                       },
  //                       child: const CircleAvatar(
  //                         radius: 16,
  //                         backgroundColor: Colors.white,
  //                         child: Icon(Icons.person, size: 18, color: Colors.black),
  //                       ),
  //                     ),
  //                   ],
  //                 ),
  //               ],
  //             ),
  //
  //             const SizedBox(height: 12),
  //
  //             // Greeting
  //             Text(
  //               'HELLO, ${_fullName.toUpperCase()}!',
  //               style: const TextStyle(
  //                 fontSize: 14,
  //                 color: Colors.white,
  //                 fontWeight: FontWeight.w600,
  //               ),
  //             ),
  //
  //             if (_company.isNotEmpty)
  //               Text(
  //                 _company,
  //                 style: const TextStyle(
  //                   fontSize: 12,
  //                   color: Colors.white,
  //                 ),
  //               ),
  //           ],
  //         ),
  //       ),
  //
  //       drawer: DrawerWidget(),
  //       body: isLoading
  //           ? const Center(child: CircularProgressIndicator())
  //           : Column(
  //           crossAxisAlignment: CrossAxisAlignment.start,
  //           children: [
  //       _buildPrompt(),
  //       Expanded(
  //             child: GridView.builder(
  //               padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
  //               itemCount: gridItems.length,
  //               gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
  //                 crossAxisCount: 3,
  //                 crossAxisSpacing: 10,
  //                 mainAxisSpacing: 10,
  //                 childAspectRatio: 1.2,
  //               ),
  //               itemBuilder: (context, index) {
  //                 final item = gridItems[index];
  //                 final isCheckin = item.title == 'Checkin';
  //                 final disabled = isCheckin && !isEmployee;
  //
  //                 return GestureDetector(
  //                   onTap: disabled ? null : () => item.navigateTo?.call(context),
  //                   child: Opacity(
  //                     opacity: disabled ? 0.5 : 1,
  //                     child: Container(
  //                       decoration: BoxDecoration(
  //                         color: Colors.white,
  //                         borderRadius: BorderRadius.circular(12),
  //                       ),
  //                       child: Column(
  //                         mainAxisAlignment: MainAxisAlignment.center,
  //                         children: [
  //                           Icon(
  //                             item.icon,
  //                             size: 26,
  //                             color: disabled ? Colors.grey : Colors.black,
  //                           ),
  //                           const SizedBox(height: 6),
  //                           Text(
  //                             item.title,
  //                             textAlign: TextAlign.center,
  //                             style: TextStyle(
  //                               fontSize: 12,
  //                               color: disabled ? Colors.grey : Colors.black,
  //                             ),
  //                           ),
  //                         ],
  //                       ),
  //                     ),
  //                   ),
  //                 );
  //               },
  //             ),
  //           ),
  //   ]));
  // }
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();
    final isEmployee = provider.isEmployee;

    return Scaffold(
      key: _scaffoldKey,
      extendBody: true,
      backgroundColor: const Color.fromARGB(255, 206, 251, 246),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: AppColors.primaryColor,
        elevation: 0,
        toolbarHeight: 96,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('MobiBizz',
                    style: TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.bold)),
                // Row(
                //   children: [
                //     IconButton(
                //       icon: const Icon(Icons.notifications_none,
                //           color: Colors.white),
                //       onPressed: () => _showNotificationDialog(context),
                //     ),
                //     GestureDetector(
                //       onTap: () => _scaffoldKey.currentState?.openDrawer(),
                //       child: const CircleAvatar(
                //         radius: 16,
                //         backgroundColor: Colors.white,
                //         child: Icon(Icons.person, size: 18, color: Colors.black),
                //       ),
                //     ),
                //   ],
                // ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.search, color: Colors.white),
                      tooltip: 'Search menu',
                      onPressed: _openSearch,
                    ),
                    IconButton(
                      icon: const Icon(Icons.notifications_none, color: Colors.white),
                      onPressed: () => _showNotificationDialog(context),
                    ),
                    GestureDetector(
                      onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      child: const CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.person, size: 18, color: Colors.black),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('HELLO, ${_fullName.toUpperCase()}!',
                style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    fontWeight: FontWeight.w600)),
            if (_company.isNotEmpty)
              Text(_company,
                  style: const TextStyle(fontSize: 12, color: Colors.white)),
          ],
        ),
        // bottom: PreferredSize(
        //   preferredSize: const Size.fromHeight(54),
        //   child: _buildSearchBar(),
        // ),

      ),
      drawer: DrawerWidget(),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFrequentRow(isEmployee),
          _buildGroupHeader(),
          Expanded(child: _buildGrid(isEmployee)),
        ],
      ),
      bottomNavigationBar: isLoading ? null : _buildFooter(),
    );
  }
  Widget _buildNotificationContent() {
    return const Center(
      child: Text(
        'No notifications available',
        style: TextStyle(color: Colors.black54),
      ),
    );
  }
  Widget _buildFrequentRow(bool isEmployee) {
    final items = _frequentItems
        .where((i) => i.title != 'Checkin' || isEmployee)
        .toList();
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Text('Frequently used',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LayoutBuilder(builder: (context, c) {
            const gap = 10.0;
            final w = (c.maxWidth - gap * (_frequentCount - 1)) / _frequentCount;
            return Row(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: gap),
                  GestureDetector(
                    onTap: () => items[i].navigateTo?.call(context),
                    child: Container(
                      width: w,
                      height: 62,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(items[i].icon, size: 20, color: Colors.black),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              items[i].title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
      ],
    );
  }

}
/// ---------------------------------------------------------------
/// Global search: menu items (local, instant) + documents (server)
/// ---------------------------------------------------------------

class GlobalSearchDelegate extends SearchDelegate<void> {
  final List<GridItem> menuItems;

  GlobalSearchDelegate({required this.menuItems})
      : super(searchFieldLabel: 'Search menu...');

  @override
  List<Widget>? buildActions(BuildContext context) => [
    if (query.isNotEmpty)
      IconButton(icon: const Icon(Icons.clear), onPressed: () => query = ''),
  ];

  @override
  Widget? buildLeading(BuildContext context) => IconButton(
    icon: const Icon(Icons.arrow_back),
    onPressed: () => close(context, null),
  );

  @override
  Widget buildSuggestions(BuildContext context) => _body(context);

  @override
  Widget buildResults(BuildContext context) => _body(context);

  Widget _body(BuildContext context) {
    final q = query.trim().toLowerCase();

    // Empty query: show every menu item, sorted A-Z
    final matches = (q.isEmpty
        ? List<GridItem>.from(menuItems)
        : menuItems
        .where((m) =>
    m.title.toLowerCase().contains(q) ||
        m.group.toLowerCase().contains(q))
        .toList())
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    if (matches.isEmpty) {
      return const Center(child: Text('No menu items found'));
    }

    return ListView.builder(
      itemCount: matches.length,
      itemBuilder: (context, i) {
        final m = matches[i];
        return ListTile(
          leading: Icon(m.icon),
          title: Text(m.title),
          subtitle: Text(m.group),
          onTap: () {
            close(context, null);
            m.navigateTo?.call(context);
          },
        );
      },
    );
  }
}
class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    child: Text(text.toUpperCase(),
        style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Colors.black54)),
  );
}

/// Debounced server search - avoids a request on every keystroke.
class _DocumentResults extends StatefulWidget {
  final String query;
  final Future<List<SearchResult>> Function(String) searchDocuments;
  final void Function(SearchResult) onTap;
  const _DocumentResults({
    required this.query,
    required this.searchDocuments,
    required this.onTap,
  });

  @override
  State<_DocumentResults> createState() => _DocumentResultsState();
}

class _DocumentResultsState extends State<_DocumentResults> {
  Timer? _debounce;
  Future<List<SearchResult>>? _future;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  @override
  void didUpdateWidget(covariant _DocumentResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) _schedule();
  }

  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() => _future = widget.searchDocuments(widget.query));
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const loader = Padding(
      padding: EdgeInsets.all(24),
      child: Center(child: CircularProgressIndicator()),
    );
    if (_future == null) return loader;

    return FutureBuilder<List<SearchResult>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return loader;
        if (snap.hasError) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Could not search documents'),
          );
        }
        final results = snap.data ?? [];
        if (results.isEmpty) return const SizedBox.shrink();

        final byType = <String, List<SearchResult>>{};
        for (final r in results) {
          byType.putIfAbsent(r.doctype, () => []).add(r);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final e in byType.entries) ...[
              _SectionHeader(e.key),
              for (final r in e.value)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.description_outlined),
                  title: Text(r.name),
                  subtitle: (r.description == null || r.description!.isEmpty)
                      ? null
                      : Text(r.description!,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => widget.onTap(r),
                ),
            ],
          ],
        );
      },
    );
  }
}
// =====================================================================
// 1) GridItem  (replace your existing class)
// =====================================================================
class GridItem {
  final IconData icon;
  final String title;
  final String group; // parent_group from the API
  final void Function(BuildContext)? navigateTo;

  GridItem({
    required this.icon,
    required this.title,
    this.group = 'Others',
    this.navigateTo,
  });
}

class CustomDialog extends StatefulWidget {
  final Function onCheckIn;
  final bool isCheckedIn;
  final String formattedDateTime;

  const CustomDialog({
    Key? key,
    required this.onCheckIn,
    required this.isCheckedIn,
    required this.formattedDateTime,
  }) : super(key: key);

  @override
  State<CustomDialog> createState() => _CustomDialogState();
}

class _CustomDialogState extends State<CustomDialog> {
  double latitude = 0.0;
  double longitude = 0.0;
  static const platform = MethodChannel('com.example/location');
  String _currentLocation = 'Fetching location...';
  String city = '';
  String state = '';
  String area = '';
  Map<String, String>? _cachedPlace;
  double? _lastLatitude;
  double? _lastLongitude;
  bool _isLoading = false; // <-- Loading state
  String _loadingText = "";
  bool _isFetchingData = true; // 👈 new flag
  customer.Data? _selectedCustomer;
  List<customer.Data> _nearbyCustomers = [];
  static const double _spoofThreshold = 0.7; // same value as the first app

  EmployeeGeofencing? _geofencing;
  bool _geofenceLoadFailed = false;
  bool _securityLoaded = false;
  bool _faceRequired = true;
  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
    _initData();

    Future.microtask(() async {
      final provider = Provider.of<SalesOrderProvider>(context, listen: false);

      // await provider.fetchCustomers(context);
      await provider.initializeCheckinStatus();


      // ✅ Auto-fill last remarks if available
      if (provider.isCheckedIn && provider.lastRemarks != null) {
        _remarkController.text = provider.lastRemarks!;
      }

      setState(() => _isFetchingData = false);
    });
  }


  Future<void> _initData() async {
    setState(() {
      _isFetchingData = true;
      _loadingText = "Fetching location...";
    });

    await _getCurrentLocation();
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    await provider.fetchCustomers(context);

    setState(() {
      _isFetchingData = false;
      _loadingText = "";
    });
  }

  // void _showCheckinError(String message) {
  //   if (!mounted) return;
  //   ScaffoldMessenger.of(context).showSnackBar(
  //     SnackBar(content: Text(message), backgroundColor: Colors.red),
  //   );
  // }
  String? _dialogError;

  void _showCheckinError(String message) {
    if (!mounted) return;
    setState(() => _dialogError = message);
  }
  Future<void> _deleteFile(String? path) async {
    if (path == null) return;
    try {
      await File(path).delete();
    } catch (_) {}
  }

  double _distanceMeters(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLon = rad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) *
            math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  /// null = inside an allowed fence, otherwise the message to show
  String? _geofenceError(EmployeeGeofencing g) {
    double? bestOverrun;
    String bestName = '';
    for (final f in g.enabledGeofences) {
      final d = _distanceMeters(latitude, longitude, f.latitude, f.longitude);
      if (d <= f.radiusMeters) return null;
      final over = d - f.radiusMeters;
      if (bestOverrun == null || over < bestOverrun) {
        bestOverrun = over;
        bestName = f.employeeGroup;
      }
    }
    return 'You are outside the allowed area (about ${bestOverrun!.round()} m away from $bestName). Move closer and try again.';
  }
  Future<void> _ensureSecurityConfigLoaded() async {
    if (_securityLoaded) return;
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    // If the HR Settings switch can't be read, keep face verification ON
    try {
      _faceRequired = await provider.isFaceRecognitionEnabled();
    } catch (e) {
      _faceRequired = true;
    }

    try {
      _geofencing = await Provider.of<SalesOrderProvider>(context, listen: false)
          .fetchEmployeeGeofencing();
      _geofenceLoadFailed = false;
      _securityLoaded = true;
    } catch (e) {
      debugPrint('Geofence load error: $e');
      _geofenceLoadFailed = true; // fail closed
    } catch (e) {
      debugPrint('Geofence load error: $e');
      _geofenceLoadFailed = true; // fail closed
    }
  }
  Future<_PreCheck> _preChecks() async {
    setState(() {
      _isLoading = true;
      _loadingText = 'Checking...';
    });

    try {
      await _ensureSecurityConfigLoaded();
      if (!mounted) return const _PreCheck(false);

      if (_geofenceLoadFailed) {
        _showCheckinError('Could not verify your allowed area. Check your connection and try again.');
        return const _PreCheck(false);
      }

// 1. Geofence
      final g = _geofencing;
      if (g != null && g.isRestricted) {
        if (latitude == 0.0 && longitude == 0.0) {
          _showCheckinError('Location not available yet. Please wait and try again.');
          return const _PreCheck(false);
        }
        final error = _geofenceError(g);
        if (error != null) {
          _showCheckinError(error);
          return const _PreCheck(false);
        }
      }

      // 2. Face
      if (!_faceRequired) return const _PreCheck(true);
      final selfiePath = await _captureAndVerifyFace();
      if (selfiePath == null) return const _PreCheck(false);
      return _PreCheck(true, selfiePath);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadingText = '';
        });
      }
    }
  }

  /// Returns the selfie path if the face passed anti-spoofing and matched.
  Future<String?> _captureAndVerifyFace() async {
    final selfiePath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const FaceCaptureScreen(),
      ),
    );

    if (selfiePath == null) return null; // cancelled or failed
    if (!mounted) {
      await _deleteFile(selfiePath);
      return null;
    }

    setState(() => _loadingText = 'Verifying face...');

    bool matched = false;
    try {
      double? realScore;
      try {
        realScore = await AntiSpoofService.instance.realScore(selfiePath);
      } catch (e) {
        debugPrint('Anti-spoof error: $e');
        _showCheckinError('Face check is unavailable. Please try again.');
        return null; // fail closed
      }
      debugPrint('Anti-spoof real score: $realScore');

      if (realScore == null) {
        _showCheckinError('Could not detect a single clear face. Please try again.');
        return null;
      }
      if (realScore < _spoofThreshold) {
        _showCheckinError('Live face not detected. Use your own face in good light, without a screen or photo.');
        return null;
      }

      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
      final result = await provider.verifyEmployeeFace(selfiePath);
      if (result['matched'] == true) {
        matched = true;
        return selfiePath; // kept for the attachment upload
      }

      final status = result['status']?.toString() ?? '';
      _showCheckinError(status == 'No Profile'
          ? 'No face profile enrolled. Please contact your administrator.'
          : (result['message']?.toString() ?? 'Face verification failed'));
      return null;
    } catch (e) {
      debugPrint('Face verify error: $e');
      _showCheckinError('Could not verify face. Check your connection and try again.');
      return null;
    } finally {
      if (!matched) await _deleteFile(selfiePath);
    }
  }
  Future<void> _getCurrentLocation() async {
    try {
      // Check permissions first
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() => _currentLocation = "Location permissions denied");
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() => _currentLocation = "Location permissions permanently denied");
        return;
      }

      // ✅ Get last known position first (instant)
      Position? lastPosition = await Geolocator.getLastKnownPosition();
      if (lastPosition != null &&
          lastPosition.latitude != 0.0 &&
          lastPosition.longitude != 0.0) {
        latitude = lastPosition.latitude;
        longitude = lastPosition.longitude;
        setState(() {
          _currentLocation = 'Lat: $latitude, Lon: $longitude';
        });

        // Fetch place name in background
        _fetchPlaceNameInBackground(latitude, longitude);
      }

      // ✅ Get current position with timeout
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium, // Changed from high to medium for speed
        timeLimit: const Duration(seconds: 5), // Add timeout
      );

      // Update if we got better coordinates
      if (position.latitude != 0.0 && position.longitude != 0.0) {
        latitude = position.latitude;
        longitude = position.longitude;

        setState(() {
          _currentLocation = 'Lat: $latitude, Lon: $longitude';
        });

        // Only fetch place name if moved significantly
        if (_shouldFetchPlaceName(latitude, longitude)) {
          await _fetchPlaceNameInBackground(latitude, longitude);
        }
      }
    } catch (e) {
      debugPrint("Error fetching location: $e");
      setState(() => _currentLocation = "Error fetching location");
    }
  }
  Future<void> _fetchPlaceNameInBackground(double lat, double lon) async {
    try {
      final place = await _getPlaceName(lat, lon).timeout(
        const Duration(seconds: 5),
        onTimeout: () => {
          'city': city.isEmpty ? 'Unknown' : city,
          'state': state.isEmpty ? 'Unknown' : state,
          'area': area.isEmpty ? 'Unknown' : area,
        },
      );

      _cachedPlace = place;
      _lastLatitude = lat;
      _lastLongitude = lon;

      if (mounted) {
        setState(() {
          city = place['city'] ?? '';
          state = place['state'] ?? '';
          area = place['area'] ?? '';
        });
      }
    } catch (e) {
      debugPrint("Error fetching place name: $e");
    }
  }
  bool _shouldFetchPlaceName(double lat, double lon) {
    if (_cachedPlace == null || _lastLatitude == null || _lastLongitude == null) {
      return true;
    }

    final distance = Geolocator.distanceBetween(
      _lastLatitude!,
      _lastLongitude!,
      lat,
      lon,
    );

    return distance > 50; // Only fetch if moved more than 50 meters
  }

  Future<Map<String, String>> _getPlaceName(
      double latitude, double longitude) async {
    final url =
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$latitude&lon=$longitude';

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'MyFlutterApp/1.0 (your_email@example.com)',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data['address'] ?? {};

        return {
          'city': address['city'] ??
              address['town'] ??
              address['village'] ??
              'Unknown city',
          'state': address['state'] ?? 'Unknown state',
          'area': address['neighbourhood'] ??
              address['suburb'] ??
              address['city_district'] ??
              'Unknown area',
        };
      } else {
        print('Error: ${response.statusCode} - ${response.body}');
        return {
          'city': 'Failed to fetch city',
          'state': 'Failed to fetch state',
          'area': 'Failed to fetch area',
        };
      }
    } catch (e) {
      print('Exception while fetching place name: $e');
      return {
        'city': 'Failed to fetch city',
        'state': 'Failed to fetch state',
        'area': 'Failed to fetch area',
      };
    }
  }


  final TextEditingController _remarkController = TextEditingController();
  @override
  void dispose() {
    _remarkController.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    final lastDateTime = provider.lastCheckinDateTime;

    final displayTime = lastDateTime != null
        ? DateFormat('hh:mm a').format(lastDateTime)
        : "N/A";

    final displayDate = lastDateTime != null
        ? DateFormat('dd/MM/yyyy').format(lastDateTime)
        : "N/A";
    return Consumer<SalesOrderProvider>(
      builder: (context, provider, child) {
        final isCheckedIn = provider.isCheckedIn; // ✅ always read latest status
        return AlertDialog(

          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Text(
                  'Check In / Out',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                    color: Color.fromARGB(255, 3, 28, 48),
                  ),
                ),
              ),
              InkWell(
                onTap: _isLoading ? null : () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(20),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 22, color: Colors.grey),
                ),
              ),
            ],
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 0), // ✅ less right padding so icon sits closer to edge
          // ✅ Make content scrollable and keyboard-safe
          content: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: SizedBox(
                        height: 150,
                        width: 150,
                        child: Lottie.asset('assets/images/checkin.json'),
                      ),
                    ),
                    if (_dialogError != null)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.withOpacity(0.3)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _dialogError!,
                                style: const TextStyle(color: Colors.red, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (provider.errorMessage != null)
                      Text(
                        "Error: ${provider.errorMessage!}",
                        style: const TextStyle(color: Colors.red),
                      )
                    else
                      const SizedBox(height: 12),
                    const Text(
                      "Remarks:",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _remarkController,
                      decoration: const InputDecoration(
                        hintText: "Enter a note or remark",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                        contentPadding:
                        EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                      ),
                      maxLines: 1,
                    ),

                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Text(
                          "Status: ",
                          style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        Text(
                          isCheckedIn ? "Checked In" : "Checked Out",
                          style: const TextStyle(fontSize: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        const Text("Time: ",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        Text(displayTime, style: const TextStyle(fontSize: 18)),
                      ],
                    ),

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        const Text("Date: ",
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                        Flexible(
                          child: Text(
                            displayDate,
                            style: const TextStyle(fontSize: 18),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // if (city.isNotEmpty)
                    //   Row(
                    //     children: [
                    //       const Text("City: ",
                    //           style: TextStyle(
                    //               fontWeight: FontWeight.bold, fontSize: 18)),
                    //       Flexible(
                    //           child: Text(city,
                    //               style: const TextStyle(fontSize: 18))),
                    //     ],
                    //   ),
                    // if (state.isNotEmpty)
                    //   Row(
                    //     children: [
                    //       const Text("State: ",
                    //           style: TextStyle(
                    //               fontWeight: FontWeight.bold, fontSize: 18)),
                    //       Flexible(
                    //           child: Text(state,
                    //               style: const TextStyle(fontSize: 18))),
                    //     ],
                    //   ),
                    // if (area.isNotEmpty)
                    //   Row(
                    //     children: [
                    //       const Text("Area: ",
                    //           style: TextStyle(
                    //               fontWeight: FontWeight.bold, fontSize: 18)),
                    //       Flexible(
                    //           child: Text(area,
                    //               style: const TextStyle(fontSize: 18))),
                    //     ],
                    //   ),
                  ],
                ),
                if (_isLoading)
                  Positioned.fill(
                    child: Container(
                      color: Colors.transparent,
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                  ),
              ],
            ),
          ),

          actions: [
            GestureDetector(
              onTap: _isLoading
                  ? null
                  : () async {
                await _handleCheckInOut(context, provider, isCheckedIn);
              },
              child: Center(
                child: Container(
                  decoration: BoxDecoration(
                    color: (_isFetchingData || _isLoading)
                        ? Colors.grey
                        // : (isCheckedIn ? Colors.red : Colors.green),
                              : Theme.of(context).primaryColor,

        borderRadius: BorderRadius.circular(6),
                  ),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                  child: Text(
                    _isFetchingData
                        ? "Fetching data..."
                        : _isLoading
                        ? _loadingText
                        : (isCheckedIn ? "Check Out" : "Check In"),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }


  // Future<void> _handleCheckInOut(
  //     BuildContext context,
  //     SalesOrderProvider provider,
  //     bool isCheckedIn,
  //     ) async {
  //   setState(() {
  //     _isLoading = true;
  //     _loadingText = isCheckedIn ? "Checking out..." : "Checking in...";
  //   });
  //
  //   // ✅ Don't re-fetch location if we already have it
  //   if (latitude == 0.0 || longitude == 0.0) {
  //     await _getCurrentLocation();
  //   }
  //
  //   if (latitude == 0.0 || longitude == 0.0) {
  //     _showSnack('Unable to get location. Please try again.');
  //     _stopLoading();
  //     return;
  //   }
  //
  //   // ✅ Use cached place name if available, or use "Unknown" temporarily
  //   final checkInCity = city.isEmpty ? 'Fetching...' : city;
  //   final checkInState = state.isEmpty ? 'Fetching...' : state;
  //   final checkInArea = area.isEmpty ? 'Fetching...' : area;
  //
  //   await provider.checkinOrCheckout(
  //     widget.formattedDateTime,
  //     longitude.toString(),
  //     latitude.toString(),
  //     checkInCity,
  //     checkInState,
  //     checkInArea,
  //     _selectedCustomer?.name ?? "",
  //     _remarkController.text.trim(),
  //     context,
  //   );
  //
  //   _stopLoading();
  //
  //   if (mounted) {
  //     Navigator.of(context).pop();
  //     await widget.onCheckIn();
  //   }
  // }
  Future<void> _handleCheckInOut(
      BuildContext context,
      SalesOrderProvider provider,
      bool isCheckedIn,
      ) async {
    setState(() {
      _isLoading = true;
      _loadingText = isCheckedIn ? "Checking out..." : "Checking in...";
    });

    // ✅ Don't re-fetch location if we already have it
    if (latitude == 0.0 || longitude == 0.0) {
      await _getCurrentLocation();
    }

    if (latitude == 0.0 || longitude == 0.0) {
      _showCheckinError('Unable to get location. Please try again.'); // 👈 was _showSnack
      _stopLoading();
      return;
    }

    // 👇 NEW: geofence + face checks (they need the location fetched above)
    final pre = await _preChecks();
    if (!pre.ok) return; // _preChecks already showed the reason and reset the loading state
    if (!mounted) {
      await _deleteFile(pre.selfiePath);
      return;
    }

    setState(() {
      _dialogError = null; // 👈 clear the previous error on every attempt
      _isLoading = true;
      _loadingText = isCheckedIn ? "Checking out..." : "Checking in...";
    });



    // ✅ Use cached place name if available, or use "Unknown" temporarily
    final checkInCity = city.isEmpty ? 'Fetching...' : city;
    final checkInState = state.isEmpty ? 'Fetching...' : state;
    final checkInArea = area.isEmpty ? 'Fetching...' : area;

    try {
      await provider.checkinOrCheckout(
        widget.formattedDateTime,
        longitude.toString(),
        latitude.toString(),
        checkInCity,
        checkInState,
        checkInArea,
        _selectedCustomer?.name ?? "",
        _remarkController.text.trim(),
        context,
        selfiePath: pre.selfiePath, // 👈 NEW
      );
    } finally {
      await _deleteFile(pre.selfiePath); // 👈 NEW: always remove the local selfie
    }

    // 👇 NEW: the provider stores errors instead of throwing, so stay on the
    // dialog and show the reason if the server rejected the check-in
    if (provider.errorMessage != null) {
      _stopLoading();
      return;
    }

    _stopLoading();

    if (mounted) {
      Navigator.of(context).pop();
      await widget.onCheckIn();
    }
  }
  void _stopLoading() {
    setState(() {
      _isLoading = false;
      _loadingText = "";
    });
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
// class _MoreGroupsPanel extends StatelessWidget {
//   final List<String> groups;
//   final String? selected;
//   final IconData Function(String) iconFor;
//   final int Function(String) countFor;
//   final void Function(String) onSelect;
//
//   const _MoreGroupsPanel({
//     required this.groups,
//     required this.selected,
//     required this.iconFor,
//     required this.countFor,
//     required this.onSelect,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       width: double.infinity,
//       padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
//       decoration: BoxDecoration(
//         color: const Color(0xFF262626),
//         borderRadius: BorderRadius.circular(28),
//         border: Border.all(color: Colors.white12),
//         boxShadow: const [
//           BoxShadow(
//               color: Colors.black45, blurRadius: 24, offset: Offset(0, 8)),
//         ],
//       ),
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Padding(
//             padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
//             child: Text(
//               'MORE',
//               style: TextStyle(
//                 color: Colors.white54,
//                 fontSize: 12,
//                 letterSpacing: 1.2,
//                 fontWeight: FontWeight.w700,
//               ),
//             ),
//           ),
//           LayoutBuilder(
//             builder: (context, constraints) {
//               const spacing = 10.0;
//               final cardW = (constraints.maxWidth - spacing) / 2;
//               return Wrap(
//                 spacing: spacing,
//                 runSpacing: spacing,
//                 children: [
//                   for (final g in groups)
//                     SizedBox(
//                       width: cardW,
//                       child: _GroupCard(
//                         icon: iconFor(g),
//                         name: g,
//                         count: countFor(g),
//                         selected: g == selected,
//                         onTap: () => onSelect(g),
//                       ),
//                     ),
//                 ],
//               );
//             },
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _GroupCard extends StatelessWidget {
//   final IconData icon;
//   final String name;
//   final int count;
//   final bool selected;
//   final VoidCallback onTap;
//
//   const _GroupCard({
//     required this.icon,
//     required this.name,
//     required this.count,
//     required this.selected,
//     required this.onTap,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: selected ? Colors.white12 : Colors.white10,
//       borderRadius: BorderRadius.circular(18),
//       child: InkWell(
//         borderRadius: BorderRadius.circular(18),
//         onTap: onTap,
//         child: Container(
//           padding: const EdgeInsets.all(12),
//           decoration: BoxDecoration(
//             borderRadius: BorderRadius.circular(18),
//             border: Border.all(
//               color: selected ? Colors.white38 : Colors.transparent,
//             ),
//           ),
//           child: Row(
//             children: [
//               Container(
//                 width: 38,
//                 height: 38,
//                 decoration: const BoxDecoration(
//                   color: Colors.white12,
//                   shape: BoxShape.circle,
//                 ),
//                 child: Icon(icon, color: Colors.white, size: 20),
//               ),
//               const SizedBox(width: 10),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       name,
//                       maxLines: 1,
//                       overflow: TextOverflow.ellipsis,
//                       style: const TextStyle(
//                         color: Colors.white,
//                         fontSize: 14,
//                         fontWeight: FontWeight.w600,
//                       ),
//                     ),
//                     const SizedBox(height: 2),
//                     Text(
//                       count == 1 ? '1 item' : '$count items',
//                       style: const TextStyle(
//                           color: Colors.white54, fontSize: 11),
//                     ),
//                   ],
//                 ),
//               ),
//               if (selected)
//                 const Icon(Icons.check_circle, color: Colors.white, size: 18),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }
class _FooterTab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FooterTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : Colors.white;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? Colors.black12 : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreCheck {
  final bool ok;
  final String? selfiePath;
  const _PreCheck(this.ok, [this.selfiePath]);
}