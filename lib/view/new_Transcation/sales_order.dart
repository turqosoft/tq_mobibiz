import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mobibiz/view/new_Transcation/variant_matrix_sheets.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/utils/common/common_widgets.dart';
import 'package:mobibiz/provider/provider.dart';
// import 'package:mobibiz/view/home/home.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:mobibiz/view/new_Transcation/get_sales_order.dart';

import '../../model/get_sales_order_response.dart';
import '../Home/home.dart';

class SalesOrderScreen extends StatefulWidget {
  final SalesOrderDetails? salesOrder;
  final String? salesOrderName;
  final Map<String, dynamic>? mappedQuotation;
  final String? initialCustomerName;
  final String? initialCustomerId;
  final VoidCallback? onSaveStart;
  final VoidCallback? onSaveEnd;

  const SalesOrderScreen({
    super.key,
    this.salesOrder,
    this.salesOrderName,
    this.mappedQuotation,
    this.initialCustomerName,
    this.initialCustomerId,
    this.onSaveStart,
    this.onSaveEnd,
  });
  @override
  SalesOrderScreenState createState() => SalesOrderScreenState();
}

// NOTE: public (no leading underscore)
class SalesOrderScreenState extends State<SalesOrderScreen> {
  // keep your existing private fields, controllers, etc.
  String? _selectedFilter;
  List<String> _filters = [];
  List<String> _customerNames = [];
  String? _selectedCustomer;
  String? _searchCustomerName;
  String? _selectedItem;
  List<String> _selectedItems = [];
  String? _currency;
  bool _isEditMode = false;
  final FocusNode _customerSearchFocusNode = FocusNode();
  final TextEditingController _deliveryDateController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _itemSearchController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  SalesOrderProvider? _salesOrderProvider;
  bool _customerSelected = false;
  bool _itemSelected = false;
  bool _isSaving = false;
  // final LayerLink _layerLink = LayerLink();
  // OverlayEntry? _overlayEntry;
  final GlobalKey _textFieldKey = GlobalKey();
  final FocusNode _itemSearchFocusNode = FocusNode();
  String? _sourceQuotation;
  String? _createdSalesOrderName;
  bool _isDirty = false;
  bool get isDirty => _isDirty;
  bool get isEditMode => _isEditMode;
  bool _dimensionsExpanded = false;
  bool _isDiscountExpanded = false;
  String _applyDiscountOn = 'Net Total';
  final TextEditingController _discountPercentageController = TextEditingController();
  final TextEditingController _discountAmountController = TextEditingController();
// Add this controller and state variable
  final _itemSubSearchController = TextEditingController();
  bool _hasSearchResults = false;  // true after first server fetch
  final GlobalKey _searchColumnKey = GlobalKey();
  bool _isSearchingItem = false;
  bool _isItemTapInProgress = false;
  Timer? _searchDebounce;
  bool _isEditDialogShowing = false;
// In your dispose()

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    // 👇 Set customer synchronously BEFORE any async callbacks
    if (widget.initialCustomerName != null &&
        widget.initialCustomerId != null &&
        widget.salesOrder == null &&        // not in edit mode
        widget.mappedQuotation == null) {   // not from quotation
      _selectedCustomer = widget.initialCustomerId;
      _searchCustomerName = widget.initialCustomerName;
      _customerSelected = true;
      _searchController.text = widget.initialCustomerName!; // 👈 sync set
    }

    _searchController.addListener(() {
      if (mounted) setState(() {});
    });

    // Determine edit mode
    if (widget.salesOrder != null) {
      _isEditMode = true;
      _createdSalesOrderName = widget.salesOrder!.name;
    } else {
      _isEditMode = false;
      _createdSalesOrderName = null;
    }

    provider.setSelectedSalesOrderName(null);
    provider.setSelectedSalesOrderTotal(null);
    provider.clearItem();
    provider.clearWarehouse();
    provider.clearSalesOrderModel();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
      provider.fetchDiscountSettings(context);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      //   _fetchCustomerGroupList();
      if (widget.mappedQuotation != null) {
        _prefillFromMappedQuotation(widget.mappedQuotation!);
      }
      if (widget.salesOrder != null) {
        _prefillFromOrder(widget.salesOrder!);
      }

      // 👇 Fetch currency details after frame — but state is already set above
      if (widget.initialCustomerName != null &&
          widget.initialCustomerId != null &&
          widget.salesOrder == null &&
          widget.mappedQuotation == null) {
        _fetchInitialCustomerDetails(widget.initialCustomerId!);
      }

      // 🆕 Default branch to the logged-in user's branch — only for a fresh
      // sales order. Edit mode / mapped-quotation flows get branch from
      // _prefillFromOrder / _prefillFromMappedQuotation instead.
      if (widget.salesOrder == null && widget.mappedQuotation == null) {
        provider.fetchBranchForUser(context);
      }
    });

    _customerSearchFocusNode.addListener(() {
      if (!_customerSearchFocusNode.hasFocus) {
        setState(() => _customerSelected = false);
      }
    });

    _deliveryDateController.text =
        DateFormat('dd-MM-yyyy').format(DateTime.now());

    final salesOrderProvider =
    Provider.of<SalesOrderProvider>(context, listen: false);
    salesOrderProvider.loadAllowMultipleItems(context);
    // _hideOverlay();
  }
// 👇 New method — only fetches currency, doesn't touch customer name/id
  Future<void> _fetchInitialCustomerDetails(String customerId) async {
    if (!mounted) return;
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    try {
      final details = await provider.fetchCustomerDetails(context, customerId);
      if (!mounted) return;
      if (details?['message'] != null) {
        setState(() {
          _currency = details?['message']['currency'] ?? '';
        });
      }
    } catch (e) {
      debugPrint('Error fetching initial customer details: $e');
    }
  }
  // void hideSearchOverlay() {
  //   _hideOverlay();
  // }
  void _markDirty() {
    if (!_isDirty) {
      setState(() {
        _isDirty = true;
      });
    }
  }

  String? getCurrentOrderName() {
    return _createdSalesOrderName ?? widget.salesOrder?.name;
  }
  bool get canSubmit {
    return (_createdSalesOrderName != null && _createdSalesOrderName!.isNotEmpty)
        || (widget.salesOrder?.name != null && widget.salesOrder!.name!.isNotEmpty);
  }

  @override
  void didUpdateWidget(covariant SalesOrderScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.salesOrder != null &&
        widget.salesOrder != oldWidget.salesOrder) {
      _isEditMode = true;
      _createdSalesOrderName = widget.salesOrder!.name;
      _prefillFromOrder(widget.salesOrder!);
    } else if (widget.salesOrder == null) {
      // ✅ Only reset if we don't already have a locally created order
      if (_createdSalesOrderName == null) {
        _isEditMode = false;
      }
    }
  }


  void _prefillFromMappedQuotation(Map<String, dynamic> data) async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    _sourceQuotation = data['name']; // ✅ IMPORTANT

    setState(() {
      _selectedCustomer = data['customer'];
      _searchCustomerName = data['customer_name'];
      _customerSelected = true;

      // 🔥 THIS LINE FIXES YOUR ISSUE
      _searchController.text = data['customer_name'] ?? '';
    });

    // 🆕 Prefill branch from the quotation if it carries one
    final quotationBranch = data['branch'];
    if (quotationBranch != null && quotationBranch.toString().isNotEmpty) {
      provider.setBranch(quotationBranch.toString());
    }

    /// ✅ Fetch customer details
    try {
      final customerDetails =
      await provider.fetchCustomerDetails(context, data['customer']);

      if (customerDetails != null && customerDetails['message'] != null) {
        final message = customerDetails['message'];

        setState(() {
          _currency = message['currency'] ?? 'INR';
        });

        provider.setSelectedCustomerDetails(message);
      }
    } catch (e) {
      debugPrint("❌ Error fetching customer: $e");
    }

    /// ✅ Set Items
    final items = (data['items'] ?? []) as List;

    provider.setItems(
      items.map((e) {
        return Item(
          rowName: e['name'],
          name: e['item_name'] ?? '',
          itemCode: e['item_code'] ?? '',
          quantity: (e['qty'] ?? 1).toDouble(),
          rate: (e['rate'] ?? 0).toDouble(),
          priceListRate: (e['price_list_rate'] ?? 0).toDouble(),
          discountPercentage: (e['discount_percentage'] ?? 0).toDouble(),
          itemTaxTemplate: e['item_tax_template'] ?? "",
          lastPurchaseRate: 0.0, // optional
          quotationItem: e['quotation_item'],
          prevdocDocname: e['prevdoc_docname'],
          uom: e['uom'] ?? '',      // 👇 fix: Map access with ['uom'] not .uom
        );
      }).toList(),
    );
  }

  void _prefillFromOrder(SalesOrderDetails order) async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    setState(() {
      _selectedCustomer = order.customer;
      _searchCustomerName = order.customerName;
      _customerSelected = true;
      _deliveryDateController.text =
          DateFormat('dd-MM-yyyy').format(DateTime.parse(order.deliveryDate!));

      // 👇 Prefill additional discount fields
      _applyDiscountOn = (order.applyDiscountOn != null &&
          order.applyDiscountOn!.isNotEmpty)
          ? order.applyDiscountOn!
          : 'Grand Total';

      _discountPercentageController.text =
      (order.additionalDiscountPercentage ?? 0) > 0
          ? order.additionalDiscountPercentage!
          .toStringAsFixed(2)
          .replaceAll(RegExp(r'\.?0+$'), '')
          : '';

      _discountAmountController.text = (order.discountAmount ?? 0) > 0
          ? order.discountAmount!
          .toStringAsFixed(2)
          .replaceAll(RegExp(r'\.?0+$'), '')
          : '';
    });

    if (order.setWarehouse != null && order.setWarehouse!.isNotEmpty) {
      provider.setWarehousee(order.setWarehouse!);
    }

    // 🆕 Prefill branch from the existing sales order
    if (order.branch != null && order.branch!.isNotEmpty) {
      provider.setBranch(order.branch!);
    }

    try {
      final customerDetails =
      await provider.fetchCustomerDetails(context, order.customer ?? "");
      if (customerDetails != null && customerDetails['message'] != null) {
        final message = customerDetails['message'];
        setState(() => _currency = message['currency'] ?? 'INR');
        provider.setSelectedCustomerDetails(message);
      }
    } catch (e) {
      print("Error fetching customer details on prefill: $e");
    }

    provider.setItems(
      order.items!
          .map((e) => Item(
        rowName: e.rowName,
        name: e.itemName ?? '',
        itemCode: e.itemCode ?? '',
        quantity: e.qty ?? 1,
        rate: e.rate ?? 0,
        priceListRate: e.priceListRate ?? 0,
        discountPercentage: e.discountPercentage ?? 0,
        quotationItem: e.quotationItem,
        prevdocDocname: e.prevdocDocname,
        uom: e.uom ?? '',   // 👇 was missing entirely

      ))
          .toList(),
    );
  }
  /// 🔹 Method that AppBar Save button will call
  Future<void> handleSave(BuildContext context) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    widget.onSaveStart?.call(); // 👇 show parent overlay


    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    final itemList = provider.itemsList;

    if (itemList.isEmpty) {
      Fluttertoast.showToast(msg: "Please add items to the order");
      setState(() => _isSaving = false);
      widget.onSaveEnd?.call(); // 👇 hide on early return

      return;
    }

    // 👇 Read discount values once, reuse in both paths
    final double discountPercentage = provider.isDiscountEnabled
        ? (double.tryParse(_discountPercentageController.text.trim()) ?? 0.0)
        : 0.0;
    final double discountAmount = provider.isDiscountEnabled
        ? (double.tryParse(_discountAmountController.text.trim()) ?? 0.0)
        : 0.0;
    final String applyDiscountOn =
    provider.isDiscountEnabled ? _applyDiscountOn : 'Net Total';

    final formattedItems = itemList.map((item) {
      final discount = item.discountPercentage ?? 0.0;
      return {
        "item_code": item.itemCode,
        "qty": item.quantity.toDouble(),
        "price_list_rate": item.priceListRate,
        "rate": item.rate,
        if (item.itemTaxTemplate != null) "item_tax_template": item.itemTaxTemplate,
        if (item.prevdocDocname != null) "prevdoc_docname": item.prevdocDocname,
        if (item.quotationItem != null) "quotation_item": item.quotationItem,
        if (discount > 0) "discount_percentage": discount,
      };
    }).toList();

    if (_isEditMode) {
      final orderId = _createdSalesOrderName ?? widget.salesOrder?.name;

      if (orderId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Order not found. Please save again."),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isSaving = false);
        return;
      }

      final customerDetailsResponse =
      await provider.fetchCustomerDetails(context, _selectedCustomer ?? '');
      final customerDetails = customerDetailsResponse?['message'] ?? {};

      final detailedItems = provider.itemsList.map((item) {
        final discount = item.discountPercentage ?? 0.0;
        return {
          "name": item.rowName,
          "item_code": item.itemCode,
          "qty": item.quantity.toDouble(),
          "price_list_rate": item.priceListRate ?? item.rate,
          "rate": item.rate,
          if (item.itemTaxTemplate != null) "item_tax_template": item.itemTaxTemplate,
          if (item.prevdocDocname != null) "prevdoc_docname": item.prevdocDocname,
          if (item.quotationItem != null) "quotation_item": item.quotationItem,
          if (discount > 0) "discount_percentage": discount,
        };
      }).toList();

      String formattedDeliveryDate = '';
      try {
        DateTime parsedDate =
        DateFormat('dd-MM-yyyy').parse(_deliveryDateController.text);
        formattedDeliveryDate = DateFormat('yyyy-MM-dd').format(parsedDate);
      } catch (_) {
        formattedDeliveryDate = widget.salesOrder?.deliveryDate ?? '';
      }

      final result = await provider.updateSalesOrder(
        orderId,
        _selectedCustomer ?? '',
        formattedDeliveryDate,
        provider.setWarehouse,
        detailedItems,
        context,
        customerDetails: customerDetails,
        applyDiscountOn: applyDiscountOn,                         // 👇 new
        additionalDiscountPercentage: discountPercentage,         // 👇 new
        discountAmount: discountAmount,                           // 👇 new
      );

      if (result != null) {
        final updatedName = result.data?.name;
        debugPrint("✅ UPDATED SALES ORDER: $updatedName");
        provider.setSelectedSalesOrderName(updatedName);
        setState(() {
          _createdSalesOrderName = updatedName;
          _isEditMode = true;
          _isDirty = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Sales Order updated successfully!"),
            backgroundColor: Colors.green,
          ),
        );
      } else if (provider.errorMessage != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage!),
            backgroundColor: Colors.red,
          ),
        );
      }
    } else {
      String formattedDeliveryDate = '';
      try {
        DateTime parsedDate =
        DateFormat('dd-MM-yyyy').parse(_deliveryDateController.text);
        formattedDeliveryDate = DateFormat('yyyy-MM-dd').format(parsedDate);
      } catch (_) {}

      debugPrint("📤 FINAL SALES ORDER ITEMS:");
      for (var item in formattedItems) {
        debugPrint(item.toString());
      }

      await _salesOrder(
        _selectedCustomer ?? '',
        formattedDeliveryDate,
        formattedItems,
        applyDiscountOn: applyDiscountOn,                 // 👇 new
        additionalDiscountPercentage: discountPercentage, // 👇 new
        discountAmount: discountAmount,                   // 👇 new
      );
    }

    setState(() => _isSaving = false);
    widget.onSaveEnd?.call();
  }


  Future<void> _searchItemList(String item) async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    try {
      await provider.itemSearchList(item, context, false);
    } catch (e) {
      print('Error fetching item details: $e');
    }
  }


  Future<void> openVariantEntry(BuildContext context) async {
    // fetchItemDetail needs the customer for pricing
    if ((_selectedCustomer ?? '').isEmpty) {
      Fluttertoast.showToast(msg: "Select Customer first");
      return;
    }

    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

// which templates already have variants in this order (template -> qty)
    final inOrder = await provider.templateQtyInOrder();
    if (!mounted) return;

    final template = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => TemplateSearchSheet(inOrder: inOrder),
    );
    if (template == null || !mounted) return;

    // What's currently in the order: itemCode -> qty (used to pre-fill the matrix)
    final existing = {
      for (final i in provider.itemsList) i.itemCode: i.quantity,
    };

    final result = await showModalBottomSheet<VariantMatrixResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => VariantMatrixSheet(
        templateItem: template,
        existing: existing,
      ),
    );
    if (result == null || !mounted) return;

    widget.onSaveStart?.call(); // reuse parent's full-screen "Saving..." overlay
    final r = await provider.syncVariantItems(
      context: context,
      result: result,
      currency: _currency ?? '',
      customerName: _selectedCustomer ?? '',
    );
    widget.onSaveEnd?.call();
    if (!mounted) return;

    if (r.added + r.updated + r.removed > 0) {
      _markDirty();
      setState(() {});
    }

    final parts = <String>[
      if (r.added > 0) '${r.added} added',
      if (r.updated > 0) '${r.updated} updated',
      if (r.removed > 0) '${r.removed} removed',
      if (r.failed.isNotEmpty) 'Failed: ${r.failed.join(', ')}',
    ];
    Fluttertoast.showToast(
      msg: parts.isEmpty ? 'No changes' : parts.join(' · '),
    );
  }
  Future<void> _salesOrder(
      String customerName,
      String deliveryDate,
      List items, {
        String applyDiscountOn = 'Net Total',       // 👇 new
        double additionalDiscountPercentage = 0.0,    // 👇 new
        double discountAmount = 0.0,                  // 👇 new
      }) async {
    if (_selectedCustomer != null && _deliveryDateController.text.isNotEmpty) {
      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
      try {
        final customerDetailsResponse =
        await provider.fetchCustomerDetails(context, customerName);
        final customerDetails = customerDetailsResponse?['message'] ?? {};

        await provider.salesOrder(
          customerName,
          deliveryDate,
          items,
          context,
          // customerDetails: customerDetails,
          setWarehouse: provider.setWarehouse,
          applyDiscountOn: applyDiscountOn,                         // 👇 new
          additionalDiscountPercentage: additionalDiscountPercentage, // 👇 new
          discountAmount: discountAmount,                           // 👇 new
        );

        if (provider.salesOrderModel != null) {
          final createdName = provider.salesOrderModel?.data?.name;
          debugPrint("✅ CREATED SALES ORDER: $createdName");
          provider.setSelectedSalesOrderName(createdName);
          setState(() {
            _createdSalesOrderName = createdName;
            _isEditMode = true;
            _isDirty = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Sales Order created successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (provider.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(provider.errorMessage!),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        print('Error creating sales order: $e');
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please select a customer and delivery date')),
      );
    }
  }

  Future<void> _searchCustomer(String customer) async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    try {
      await provider.searchCustomer(customer, context);
    } catch (e) {
      print('Error searching customer: $e');
    }
  }

  Future<void> _selectDeliveryDate(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
    );
    if (pickedDate != null) {
      setState(() {
        _deliveryDateController.text =
            DateFormat('dd-MM-yyyy').format(pickedDate);
      });
      _markDirty();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _salesOrderProvider =
        Provider.of<SalesOrderProvider>(context, listen: false);
  }

  @override
  void dispose() {
    _itemSubSearchController.dispose();
    _searchDebounce?.cancel();
    // _hideOverlay();

    SchedulerBinding.instance.addPostFrameCallback((_) {
      _salesOrderProvider?.clearCustomerList();
      _salesOrderProvider?.clearItemList();
      _customerSearchFocusNode.dispose();
      _discountPercentageController.dispose();
      _discountAmountController.dispose();
      _salesOrderProvider?.clearItem();
      _salesOrderProvider?.setSelectedSalesOrderName(null);
      _salesOrderProvider?.clearTransactionDate(); // ✅ added line

    });
    super.dispose();
  }

  String _fmtQty(double q) =>
      q % 1 == 0 ? q.toStringAsFixed(0) : q.toString();
  void _setWarehouseAndMarkDirty(String warehouse) {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    provider.setWarehousee(warehouse);

    _markDirty(); // ✅ THIS IS THE KEY
  }
  bool isAdd = false;

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<SalesOrderProvider>(context);
    final items = provider.displayItems ?? [];
    final customerList = provider.customerSearchModel?.data ?? [];
    final formattedItemTotal = NumberFormat('#,##0.00').format(provider.totalItemAmount);

// ✅ Always compute live from the current items list
    final liveTotal = provider.itemsList.fold<double>(
      0.0,
          (sum, item) => sum + (item.rate * item.quantity),
    );
    final formattedTotal = provider.selectedSalesOrderName != null || provider.itemsList.isNotEmpty
        ? liveTotal.toStringAsFixed(2)
        : null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 10,
          right: 10,
          top: 10,
          bottom: MediaQuery.of(context).viewInsets.bottom + 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            Consumer<SalesOrderProvider>(
              builder: (_, provider, __) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Compact trigger row — now shows Branch + Warehouse summary
                    GestureDetector(
                      onTap: () => setState(() => _dimensionsExpanded = !_dimensionsExpanded),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _dimensionsExpanded
                                ? AppColors.primaryColor
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.apartment, size: 16,
                                color: _dimensionsExpanded
                                    ? AppColors.primaryColor
                                    : Colors.grey),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (provider.branch != null || provider.setWarehouse != null)
                                    ? "${provider.branch ?? 'No Branch'} • ${provider.setWarehouse ?? 'No Warehouse'}"
                                    : "Branch / Source Warehouse",
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: (provider.branch == null && provider.setWarehouse == null)
                                      ? Colors.grey
                                      : Colors.black,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              _dimensionsExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              size: 18,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Inline expandable section — Branch first, then Warehouse
                    if (_dimensionsExpanded)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.primaryColor.withOpacity(0.4)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text("Branch",
                                style: TextStyle(fontSize: 11, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Autocomplete<String>(
                              initialValue: TextEditingValue(text: provider.branch ?? ''),
                              optionsBuilder: (TextEditingValue value) async {
                                return await provider.fetchBranch(value.text);
                              },
                              onSelected: (String selection) {
                                provider.setBranch(selection);
                              },
                              fieldViewBuilder: (context, controller, focusNode, _) {
                                return TextField(
                                  controller: controller,
                                  focusNode: focusNode,
                                  style: const TextStyle(fontSize: 13),
                                  decoration: InputDecoration(
                                    hintText: 'Search branch...',
                                    hintStyle: const TextStyle(fontSize: 13),
                                    prefixIcon: const Icon(Icons.search, size: 16),
                                    suffixIcon: controller.text.isNotEmpty
                                        ? IconButton(
                                      icon: const Icon(Icons.close, size: 16),
                                      onPressed: () {
                                        controller.clear();
                                        provider.setBranch('');
                                      },
                                    )
                                        : null,
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                  ),
                                );
                              },
                              optionsViewBuilder: (context, onSelected, options) {
                                return Align(
                                  alignment: Alignment.topLeft,
                                  child: Material(
                                    elevation: 2,
                                    borderRadius: BorderRadius.circular(8),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxHeight: 180),
                                      child: ListView.separated(
                                        padding: EdgeInsets.zero,
                                        shrinkWrap: true,
                                        itemCount: options.length,
                                        separatorBuilder: (_, __) => const Divider(height: 1),
                                        itemBuilder: (context, index) {
                                          final option = options.elementAt(index);
                                          return ListTile(
                                            dense: true,
                                            leading: const Icon(Icons.apartment_outlined, size: 16),
                                            title: Text(option,
                                                style: const TextStyle(fontSize: 13)),
                                            onTap: () => onSelected(option),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 10),
                            const Text("Source Warehouse",
                                style: TextStyle(fontSize: 11, color: Colors.grey)),
                            const SizedBox(height: 4),
                            Autocomplete<String>(
                              initialValue: TextEditingValue(text: provider.setWarehouse ?? ''),
                              optionsBuilder: (TextEditingValue value) async {
                                if (value.text.isEmpty) return const Iterable<String>.empty();
                                return await provider.fetchWarehouse(value.text);
                              },
                              onSelected: (String selection) {
                                _setWarehouseAndMarkDirty(selection);
                              },
                              fieldViewBuilder: (context, controller, focusNode, _) {
                                return TextField(
                                  controller: controller,
                                  focusNode: focusNode,
                                  style: const TextStyle(fontSize: 13),
                                  decoration: InputDecoration(
                                    hintText: 'Search warehouse...',
                                    hintStyle: const TextStyle(fontSize: 13),
                                    prefixIcon: const Icon(Icons.search, size: 16),
                                    suffixIcon: controller.text.isNotEmpty
                                        ? IconButton(
                                      icon: const Icon(Icons.close, size: 16),
                                      onPressed: () {
                                        controller.clear();
                                        _setWarehouseAndMarkDirty('');
                                      },
                                    )
                                        : null,
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 10),
                                  ),
                                );
                              },
                              optionsViewBuilder: (context, onSelected, options) {
                                return Align(
                                  alignment: Alignment.topLeft,
                                  child: Material(
                                    elevation: 2,
                                    borderRadius: BorderRadius.circular(8),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(maxHeight: 180),
                                      child: ListView.separated(
                                        padding: EdgeInsets.zero,
                                        shrinkWrap: true,
                                        itemCount: options.length,
                                        separatorBuilder: (_, __) => const Divider(height: 1),
                                        itemBuilder: (context, index) {
                                          final option = options.elementAt(index);
                                          return ListTile(
                                            dense: true,
                                            leading: const Icon(Icons.warehouse_outlined, size: 16),
                                            title: Text(option,
                                                style: const TextStyle(fontSize: 13)),
                                            onTap: () => onSelected(option),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
            if (provider.selectedSalesOrderName != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      "#${provider.selectedSalesOrderName!}",
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.red),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (formattedTotal != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      "Total: ₹$formattedTotal",  // ✅ now live
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.green),
                    ),
                  ],
                ],
              ),
            ],

            const SizedBox(height: 5),

            if (provider.selectedSalesOrderName == null && provider.itemsList.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 6.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      "Total: ₹$formattedTotal",  // ✅ same live value
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 5),


// ✅ Customer Field (Compact)
            _isEditMode
                ? Row(

            children: [
                const Icon(Icons.person, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _searchCustomerName ?? '',
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.lock, size: 16, color: Colors.grey),
              ],
            )
            :Container(
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                focusNode: _customerSearchFocusNode, // ✅ attach FocusNode
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search Customer',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                        _customerSelected = false;
                        _selectedCustomer = null;
                        _searchCustomerName = null;
                      });
                      provider.clearCustomerSearch();
                    },
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                onChanged: (content) {
                  _markDirty();
                  if (content.isEmpty) {
                    setState(() {
                      _customerSelected = false;
                      _selectedCustomer = null;
                      _searchCustomerName = null;
                    });
                    provider.clearCustomerSearch();
                  } else {
                    setState(() => _customerSelected = false);
                    _searchCustomer(content);
                  }
                },
              ),
            ),

// ✅ Compact Customer List
            if (!_isEditMode &&
                !_customerSelected &&
                customerList.isNotEmpty &&
                _customerSearchFocusNode.hasFocus) // 👈 show only if focused
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                constraints: const BoxConstraints(maxHeight: 135),
                child: ListView.builder(
                  itemCount: customerList.length,
                  shrinkWrap: true,
                  itemBuilder: (context, index) {
                    final customer = customerList[index];
                    return InkWell(
                      onTap: () async {
                        setState(() {
                          _selectedCustomer = customer.name;
                          _searchCustomerName = customer.customerName;
                          _customerSelected = true;
                          _searchController.text = customer.customerName ?? '';
                        });
                        FocusScope.of(context).unfocus(); // 👈 hide keyboard & list
                        try {
                          final details = await provider.fetchCustomerDetails(
                            context,
                            // customer.customerName ?? '',
                            customer.name ?? '',   // ← change this

                          );
                          if (details?['message'] != null) {
                            setState(() {
                              _currency = details?['message']['currency'] ?? '';
                            });
                          }
                        } catch (e) {
                          print('Error fetching customer details: $e');
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 6.0, horizontal: 8),
                        child: Text(
                          customer.customerName ?? '',
                          style: const TextStyle(fontSize: 14),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    );
                  },
                ),
              ),


            if (provider.isLoading)
              const Center(child: CircularProgressIndicator()),

// ✅ Delivery Date + Transaction Date (in same row)
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
                const SizedBox(width: 6),
                const Text(
                  "Delivery:",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: GestureDetector(

                    onTap: () => _selectDeliveryDate(context),
                    child: AbsorbPointer(
                      child: TextField(
                        controller: _deliveryDateController,
                        style: const TextStyle(fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: 'Select Delivery Date',
                          border: InputBorder.none,

                        ),
                      ),
                    ),
                  ),
                ),

                // ✅ Transaction Date Display
                if (provider.selectedTransactionDate != null)
                  Text(
                    "Order: ${DateFormat('dd-MM-yyyy').format(DateTime.parse(provider.selectedTransactionDate!))}",
                    style: const TextStyle(fontSize: 13, color: Colors.grey),
                  ),
              ],
            ),


                              // ✅ Item Search (Compact)

            Column(
              children: [
                // ── Main search ──
                Container(
                  key: _textFieldKey,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    focusNode: _itemSearchFocusNode,
                    controller: _itemSearchController,
                    decoration: InputDecoration(
                      hintText: 'Search Item',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _isSearchingItem
                          ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                          : _itemSearchController.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            _itemSearchController.clear();
                            _itemSubSearchController.clear();
                            _itemSelected = false;
                            _selectedItem = null;
                            _hasSearchResults = false;
                            _isSearchingItem = false;
                          });
                          _searchDebounce?.cancel();
                          Provider.of<SalesOrderProvider>(context, listen: false)
                              .clearItemSearch();
                        },
                      )
                          : null,
                      border: InputBorder.none,
                      contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    onChanged: (query) {
                      setState(() {});

                      // ✅ Cancel previous debounce
                      _searchDebounce?.cancel();

                      if (query.trim().isEmpty) {
                        setState(() {
                          _itemSelected = false;
                          _selectedItem = null;
                          _hasSearchResults = false;
                          _isSearchingItem = false;
                        });
                        _itemSubSearchController.clear();
                        Provider.of<SalesOrderProvider>(context, listen: false)
                            .clearItemSearch();
                        return;
                      }

                      // ✅ Auto search after 500ms pause in typing
                      _searchDebounce = Timer(const Duration(milliseconds: 500), () async {
                        final trimmed = query.trim();
                        if (trimmed.isEmpty || !mounted) return;

                        // _itemSearchFocusNode.unfocus();
                        setState(() => _isSearchingItem = true);

                        await _searchItemList(trimmed);
                        if (!mounted) return;

                        final provider =
                        Provider.of<SalesOrderProvider>(context, listen: false);
                        _itemSubSearchController.clear();
                        provider.subSearchItems('');

                        setState(() {
                          _isSearchingItem = false;
                          _hasSearchResults = provider.displayItems.isNotEmpty;
                        });
                      });
                    },
                    onSubmitted: (query) async {
                      // ✅ Cancel debounce and search immediately on Enter
                      _searchDebounce?.cancel();
                      final trimmed = query.trim();
                      if (trimmed.isEmpty) return;

                      _itemSearchFocusNode.unfocus();
                      setState(() => _isSearchingItem = true);

                      await _searchItemList(trimmed);
                      if (!mounted) return;

                      final provider =
                      Provider.of<SalesOrderProvider>(context, listen: false);
                      _itemSubSearchController.clear();
                      provider.subSearchItems('');

                      setState(() {
                        _isSearchingItem = false;
                        _hasSearchResults = provider.displayItems.isNotEmpty;
                      });
                    },
                  ),
                ),

                // ── Results panel unchanged below ──
                if (_hasSearchResults) ...[
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: TextField(
                      controller: _itemSubSearchController,
                      decoration: InputDecoration(
                        hintText: 'Filter results...',
                        prefixIcon:
                        const Icon(Icons.filter_list, size: 18, color: Colors.grey),
                        suffixIcon: _itemSubSearchController.text.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _itemSubSearchController.clear();
                            setState(() {});
                            Provider.of<SalesOrderProvider>(context, listen: false)
                                .subSearchItems('');
                          },
                        )
                            : null,
                        border: InputBorder.none,
                        contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      onChanged: (query) {
                        setState(() {});
                        Provider.of<SalesOrderProvider>(context, listen: false)
                            .subSearchItems(query);
                      },
                    ),
                  ),
                  const SizedBox(height: 4),

                  // ── Results list (inline, scrollable, fixed height) ──
                  Consumer<SalesOrderProvider>(
                    builder: (context, provider, _) {
                      final items = provider.displayItems;

                      if (provider.isLoadingItem) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (items.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: const Center(
                            child: Text(
                              'No items found',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        );
                      }

                      return Container(
                        constraints: const BoxConstraints(maxHeight: 320),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            itemBuilder: (context, index) {
                              final item = items[index];
                              final actual = item.actualQty ?? 0;
                              final reserved = item.reservedQty ?? 0;
                              final available = actual - reserved;

                              return Material(
                                  color: Colors.white,
                                  child: ListTile(
                                dense: true,
                                title: Text(
                                  item.itemName ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  item.itemCode ?? '',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),

                                    trailing: Consumer<SalesOrderProvider>(
                                      builder: (context, provider, _) {
                                        if (!provider.showStockQty) return const SizedBox.shrink();

                                        final actual = item.actualQty ?? 0;
                                        final reserved = item.reservedQty ?? 0;
                                        final available = actual - reserved;

                                        return SizedBox(
                                          height: 48,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            crossAxisAlignment: CrossAxisAlignment.end,
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: Colors.blue.shade50,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: Colors.blue.shade200),
                                                ),
                                                child: Text(
                                                  'Actual: ${actual.toStringAsFixed(0)}',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.blue.shade700,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: available > 0 ? Colors.green.shade50 : Colors.red.shade50,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: available > 0 ? Colors.green.shade200 : Colors.red.shade200,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Avail: ${available.toStringAsFixed(0)}',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w600,
                                                    color: available > 0 ? Colors.green.shade700 : Colors.red.shade700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                onTap: () async {
                                  // ✅ Prevent multiple taps
                                  if (_isItemTapInProgress) return;
                                  setState(() => _isItemTapInProgress = true);

                                  try {
                                    setState(() {
                                      _itemSelected = false;
                                      _selectedItem = item.itemName;
                                    });

                                    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

                                    if (provider.allowMultipleItems == 0) {
                                      final alreadyExists = provider.itemsList
                                          .any((i) => i.itemCode == item.itemCode);
                                      if (alreadyExists) {
                                        Fluttertoast.showToast(
                                          msg: "This item is already added and duplicates are not allowed.",
                                          toastLength: Toast.LENGTH_SHORT,
                                          gravity: ToastGravity.BOTTOM,
                                        );
                                        return;
                                      }
                                    }

                                    final itemDetails = await provider.fetchItemDetail(
                                      context: context,
                                      itemCode: item.itemCode ?? '',
                                      currency: _currency ?? '',
                                      quantity: 1.0,
                                      customerName: _selectedCustomer ?? '',
                                    );

                                    if (!mounted) return;

                                    if (itemDetails != null && itemDetails['message'] != null) {
                                      final message = itemDetails['message'];
                                      _showAddItemDialog(
                                        itemName: item.itemName ?? '',
                                        itemCode: item.itemCode ?? '',
                                        rate: message['price_list_rate'] ?? 0.0,
                                        quantity: 1,
                                        priceListRate: message['price_list_rate'] ?? 0.0,
                                        discountPercentage: message['discount_percentage'] ?? 0.0,
                                        itemTaxTemplate: message['item_tax_template'] ?? '',
                                        lastPurchaseRate: message['last_purchase_rate'] ?? 0.0,
                                        uom: message['uom'] ?? '',
                                        availableQty: available,
                                      );
                                    } else {
                                      Fluttertoast.showToast(msg: "Select Customer first");
                                    }
                                  } catch (e) {
                                    Fluttertoast.showToast(msg: "Error fetching item details: $e");
                                  } finally {
                                    // ✅ Always reset the flag so next tap works
                                    if (mounted) setState(() => _isItemTapInProgress = false);
                                  }
                                },
                                  )
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
// ✅ Item search results
            const SizedBox(height: 10),

            // Expanded(
            //   child: Consumer<SalesOrderProvider>(
            SizedBox(
              height: 350,
              child: Consumer<SalesOrderProvider>(
                builder: (context, itemProvider, child) {
                  final itemList = itemProvider.itemsList;

                  if (itemProvider.isLoadingItem) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (itemList.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.inventory_2_outlined,
                              size: 64, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text(
                            'No items added yet',
                            style: TextStyle(color: Colors.grey[600], fontSize: 16),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: itemList.length,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    itemBuilder: (context, index) {
                      final item = itemList[index];

                      final double discount = item.discountPercentage ?? 0.0;
                      final double originalAmount =
                          (item.priceListRate ?? item.rate) * item.quantity;

                      final double amount =
                          item.rate * item.quantity;
                      return Card(
                        elevation: 1,
                        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey[200]!, width: 1),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            _showEditDialog(context, index, itemProvider, () {
                              setState(() {
                                _selectedItem = null;
                              });
                              _itemSearchController.clear();
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 🔢 Serial badge
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.blue[50],
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppColors.primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),

                                // 📦 Item details
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),

//                                       Container(
//                                         padding: const EdgeInsets.symmetric(
//                                             horizontal: 6, vertical: 2),
//                                         decoration: BoxDecoration(
//                                           color: Colors.grey[100],
//                                           borderRadius: BorderRadius.circular(4),
//                                         ),
//                                         child: Text(
//                                           item.itemCode,
//                                           style: TextStyle(
//                                             fontSize: 10,
//                                             color: Colors.grey[700],
//                                             fontWeight: FontWeight.w500,
//                                           ),
//                                         ),
//                                       ),
//                                       const SizedBox(height: 4),
//
//                                         // 👇 Qty × Rate with UOM badge (wraps to next line if space is tight)
// //                                       Wrap(
// //                                         crossAxisAlignment: WrapCrossAlignment.center,
// //                                         spacing: 4,
// //                                         runSpacing: 2,
// //                                         children: [
// //                                           Text(
// //                                             _fmtQty(item.quantity),
// //                                             style: TextStyle(
// //                                               fontSize: 11,
// //                                               color: Colors.grey[600],
// //                                             ),
// //                                           ),
// //                                           // 👇 UOM badge right after the qty — only show if present
// //                                           if (item.uom != null && item.uom!.isNotEmpty)
// //                                             Container(
// //                                               padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
// //                                               decoration: BoxDecoration(
// //                                                 color: Colors.blue[50],
// //                                                 borderRadius: BorderRadius.circular(4),
// //                                                 border: Border.all(color: Colors.blue[200]!),
// //                                               ),
// //                                               child: Text(
// //                                                 item.uom!,
// //                                                 style: TextStyle(
// //                                                   fontSize: 10,
// //                                                   color: Colors.blue[700],
// //                                                   fontWeight: FontWeight.w500,
// //                                                 ),
// //                                               ),
// //                                             ),
// //                                           Text(
// //                                             '× ₹${item.rate.toStringAsFixed(2)}',
// //                                             style: TextStyle(
// //                                               fontSize: 11,
// //                                               color: Colors.grey[600],
// //                                             ),
// //                                           ),
// //                                         ],
// //                                       ),
//                                       // 👇 Qty + UOM × Rate
//                                       Text(
//                                         '${_fmtQty(item.quantity)}'
//                                             '${(item.uom ?? '').isNotEmpty ? ' ${item.uom}' : ''}'
//                                             ' × ₹${item.rate.toStringAsFixed(2)}',
//                                         style: TextStyle(
//                                           fontSize: 11,
//                                           color: Colors.grey[600],
//                                         ),
//                                       ),
                                      // 👇 Item code (left) + Qty UOM × Rate (right), same line
// 👇 Item code
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.grey[100],
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item.itemCode,
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),

// 👇 Qty + UOM × Rate, left edge matches the item code text
                                      Padding(
                                        padding: const EdgeInsets.only(left: 6),
                                        child: Text(
                                          '${_fmtQty(item.quantity)}'
                                              '${(item.uom ?? '').isNotEmpty ? ' ${item.uom}' : ''}'
                                              ' × ₹${item.rate.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                      ),
                                      if (discount > 0)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 2),
                                          child: Text(
                                            'Discount: ${discount.toStringAsFixed(1)}%',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.orange[700],
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 8),

                                // 💰 Amount + delete
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (discount > 0)
                                      Text(
                                        // '₹${(item.rate * item.quantity).toStringAsFixed(2)}',
                                        '₹${originalAmount.toStringAsFixed(2)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[500],
                                          decoration: TextDecoration.lineThrough,
                                        ),
                                      ),

                                    Text(
                                      '₹${amount.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Colors.green[700],
                                      ),
                                    ),
                                    const SizedBox(height: 2),

                                    InkWell(
                                      onTap: () async {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(16),
                                            ),
                                            title: const Row(
                                              children: [
                                                Icon(Icons.warning_amber_rounded,
                                                    color: Colors.redAccent),
                                                SizedBox(width: 8),
                                                Text("Confirm Delete",
                                                    style: TextStyle(
                                                        fontWeight: FontWeight.bold)),
                                              ],
                                            ),
                                            content: Text(
                                              "Are you sure you want to delete '${item.name}'?",
                                              style: const TextStyle(fontSize: 15),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(context, false),
                                                child: const Text("Cancel",
                                                    style: TextStyle(
                                                        color: Colors.blueAccent)),
                                              ),
                                              ElevatedButton.icon(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.redAccent,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                    BorderRadius.circular(8),
                                                  ),
                                                ),
                                                onPressed: () =>
                                                    Navigator.pop(context, true),
                                                icon: const Icon(Icons.delete_forever,
                                                    size: 18),
                                                label: const Text("Delete"),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (confirm == true) {
                                          itemProvider.deleteItem(index);
                                          _markDirty();
                                          setState(() {
                                            // _isFormDirty = true;
                                          });

                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                "'${item.name}' deleted successfully.",
                                                style: const TextStyle(color: Colors.white),
                                              ),
                                              backgroundColor: Colors.redAccent,
                                              duration:
                                              const Duration(seconds: 2),
                                            ),
                                          );
                                        }
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: Colors.red[400],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
// 👇 Add inside your Column children, after the item list SizedBox
            Consumer<SalesOrderProvider>(
              builder: (context, provider, _) {
                if (!provider.isDiscountEnabled) return const SizedBox.shrink();
                return _buildAdditionalDiscountSection();
              },
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildAdditionalDiscountSection() {
    final List<String> discountOnOptions = ['Grand Total', 'Net Total'];

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          /// Header / Toggle
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () =>
                setState(() => _isDiscountExpanded = !_isDiscountExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.local_offer_outlined,
                        size: 16, color: Colors.orange[700]),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Additional Discount',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  if (!_isDiscountExpanded) _buildDiscountSummaryBadge(),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _isDiscountExpanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(Icons.keyboard_arrow_down,
                        size: 20, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),

          /// Expandable body
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: _buildDiscountFields(discountOnOptions),
            crossFadeState: _isDiscountExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 200),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountSummaryBadge() {
    final pct = _discountPercentageController.text.trim();
    final amt = _discountAmountController.text.trim();

    if (pct.isEmpty && amt.isEmpty) return const SizedBox.shrink();

    String label = '';
    if (pct.isNotEmpty && pct != '0') label = '$pct%';
    if (amt.isNotEmpty && amt != '0') {
      label = label.isEmpty ? '₹$amt' : '$label · ₹$amt';
    }
    if (label.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.orange[50],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Text(
        label,
        style: TextStyle(
            fontSize: 11,
            color: Colors.orange[800],
            fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildDiscountFields(List<String> discountOnOptions) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Divider(height: 1, color: Colors.grey[200]),
          const SizedBox(height: 10),

          /// Apply Discount On
          const Text('Apply Discount On',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey)),
          const SizedBox(height: 6),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _applyDiscountOn,
                isExpanded: true,
                isDense: true,
                style:
                const TextStyle(fontSize: 13, color: Colors.black87),
                icon: Icon(Icons.unfold_more,
                    size: 18, color: Colors.grey[500]),
                onChanged: (val) {
                  if (val != null)
                    setState(() => _applyDiscountOn = val);
                },
                items: discountOnOptions
                    .map((opt) => DropdownMenuItem(
                  value: opt,
                  child: Text(opt),
                ))
                    .toList(),
              ),
            ),
          ),

          const SizedBox(height: 10),

          /// Percentage + Amount side by side
          Row(
            children: [
              /// Discount Percentage
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Discount %',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey)),
                    const SizedBox(height: 6),
                    Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: TextField(
                        controller: _discountPercentageController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: const TextStyle(fontSize: 13),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          hintText: '0.00',
                          hintStyle:
                          TextStyle(fontSize: 13, color: Colors.grey),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          suffixText: '%',
                          suffixStyle:
                          TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 10),

              /// Discount Amount
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Discount Amount',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey)),
                    const SizedBox(height: 6),
                    Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: TextField(
                        controller: _discountAmountController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: const TextStyle(fontSize: 13),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          hintText: '0.00',
                          hintStyle:
                          TextStyle(fontSize: 13, color: Colors.grey),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 10, vertical: 10),
                          prefixText: '₹',
                          prefixStyle:
                          TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  void _showAddItemDialog({
    required String itemName,
    required String itemCode,
    required double rate,
    required double quantity,
    required double priceListRate,
    required double discountPercentage,
    required String itemTaxTemplate,
    required double lastPurchaseRate, // ✅ NEW
    String uom = '',   // 👇 new
    double availableQty = 0.0,
    VoidCallback? onCancel

  }) {
    showDialog(
      context: context,
      builder: (context) => AddItemDialog(
        itemName: itemName,
        itemCode: itemCode,
        rate: rate,
        quantity: quantity,
        priceListRate: priceListRate,
        discountPercentage: discountPercentage,
        itemTaxTemplate: itemTaxTemplate,
        lastPurchaseRate: lastPurchaseRate, // ✅ NEW
        uom: uom,           // 👇 pass it down
        availableQty: availableQty,

        onCancel: () {},
        onItemAdded: (addedRate, addedQty) {
          final double addedAmount = addedRate * addedQty;
          Provider.of<SalesOrderProvider>(context, listen: false)
              .addToTotal(addedAmount);
        },
      ),
    );
  }


  void _showEditDialog(BuildContext context, int index,
      SalesOrderProvider provider, final VoidCallback onCancel) async {
    // ✅ Prevent multiple simultaneous edit dialogs
    if (_isEditDialogShowing) return;
    _isEditDialogShowing = true;

    try {
      final item = provider.itemsList[index];

      /// 🔥 Fetch full details (IMPORTANT)
      final details = await provider.fetchItemDetail(
        context: context,
        itemCode: item.itemCode,
        currency: _currency ?? '',
        quantity: item.quantity,
        customerName: _selectedCustomer ?? '',
      );

      if (!mounted) return; // 👈 bail if widget was disposed during the await

      final message = details?["message"];

      final lastPurchaseRate =
          message?["last_purchase_rate"] ?? item.lastPurchaseRate;

      final itemTaxTemplate =
          message?["item_tax_template"] ?? item.itemTaxTemplate;

      final qtyMap = await provider.fetchItemActualQty(item.itemCode);

      if (!mounted) return; // 👈 bail again after the second await

      final actualQty = qtyMap['${item.itemCode}__actual'] ?? 0.0;
      final reservedQty = qtyMap['${item.itemCode}__reserved'] ?? 0.0;
      final availableQty = actualQty - reservedQty;

      await showDialog(
        context: context,
        builder: (context) => AddItemDialog(
          itemName: item.name,
          itemCode: item.itemCode,
          rate: item.rate,
          quantity: item.quantity,
          priceListRate: item.priceListRate ?? item.rate,
          discountPercentage: item.discountPercentage ?? 0.0,
          itemTaxTemplate: itemTaxTemplate,
          lastPurchaseRate: lastPurchaseRate,
          isEdit: true,
          editIndex: index,
          onCancel: onCancel,
          uom: item.uom ?? '',
          availableQty: availableQty,
          onItemAdded: (rate, qty) {
            _markDirty();
          },
        ),
      );
    } finally {
      // ✅ Always reset, whether dialog closed normally, cancelled, or an
      // exception/early-return happened above
      if (mounted) {
        _isEditDialogShowing = false;
      } else {
        _isEditDialogShowing = false; // reset regardless — no setState needed since we're not rebuilding UI off this flag
      }
    }
  }
}

class Data {
  final String? itemCode;
  final String? itemName;
  int qty;
  final double? rate;
  final double? priceListRate;
  final double? discountPercentage;

  Data({
    required this.itemCode,
    required this.itemName,
    required this.qty,
    required this.rate,
    this.priceListRate,
    this.discountPercentage,
  });

  Map<String, dynamic> toJson() {
    return {
      'item_code': itemCode,
      'item_name': itemName,
      'qty': qty,
      'rate': rate,
      'price_list_rate': priceListRate,
      'discount_percentage': discountPercentage,
    };
  }
}



class AddItemDialog extends StatefulWidget {
  final String itemName;
  final String itemCode;
  final VoidCallback onCancel;
  final double rate;
  final double quantity;
  final double priceListRate;
  final double discountPercentage;
  final String itemTaxTemplate;
  final Function(double rate, double quantity)? onItemAdded; // ✅ NEW
  final double lastPurchaseRate; // ✅ NEW
  final bool isEdit;
  final int? editIndex;
  final String uom;             // 👇 new
  final double availableQty;



  const AddItemDialog({
    super.key,
    required this.itemName,
    required this.itemCode,
    required this.onCancel,
    this.rate = 0.0,
    this.quantity = 1.0,
    this.priceListRate = 0.0,
    this.discountPercentage = 0.0,
    this.onItemAdded, // ✅ NEW
    required this.itemTaxTemplate,
    this.lastPurchaseRate = 0.0, // ✅ NEW
    this.isEdit = false,
    this.uom = '',              // 👇 new
    this.availableQty = 0.0,
    this.editIndex,

  });

  @override
  _AddItemDialogState createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<AddItemDialog> {
  late TextEditingController _rateController;
  late TextEditingController _quantityController;
  late TextEditingController _priceListRateController;
  late TextEditingController _discountPercentageController;
  late FocusNode _quantityFocusNode;
  double _totalAmount = 0.0;
  late TextEditingController _totalController;
  bool _isUpdatingFromTotal = false;
  late FocusNode _totalFocusNode;
  late FocusNode _rateFocusNode;
  late FocusNode _priceListRateFocusNode;
  late FocusNode _discountFocusNode;
  late TextEditingController _itemTaxTemplateController;
  double _baseRate = 0.0;
  bool _qtyExceedsAvailable = false;
  @override
  void initState() {
    super.initState();
    _rateController =
        TextEditingController(text: widget.rate.toStringAsFixed(3));
    _quantityController =
        TextEditingController(text: widget.quantity.toStringAsFixed(2));
    _priceListRateController =
        TextEditingController(text: widget.priceListRate.toStringAsFixed(3));
    _discountPercentageController = TextEditingController(
        text: widget.discountPercentage.toStringAsFixed(2));
    _totalController = TextEditingController();
    _itemTaxTemplateController =
        TextEditingController(text: widget.itemTaxTemplate);
    _quantityFocusNode = FocusNode();
    _rateFocusNode = FocusNode();
    _totalFocusNode = FocusNode();
    _priceListRateFocusNode = FocusNode();
    _discountFocusNode = FocusNode();
    _baseRate = widget.priceListRate > 0
        ? widget.priceListRate
        : widget.rate;
    _calculateTotal();

    // _applyDiscountCalculation();

    _rateController.addListener(_calculateTotal);
    _quantityController.addListener(_calculateTotal);
    _discountPercentageController.addListener(_applyDiscountCalculation);
    _priceListRateController.addListener(_applyDiscountCalculation);
    _totalController.addListener(_updateRateFromTotal);

    // Add listeners for focus auto-selection
    _quantityFocusNode.addListener(() {
      if (_quantityFocusNode.hasFocus) {
        _quantityController.selection = TextSelection(
            baseOffset: 0, extentOffset: _quantityController.text.length);
      }
    });
// Auto-select text on focus
    _priceListRateFocusNode.addListener(() {
      if (_priceListRateFocusNode.hasFocus) {
        _priceListRateController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _priceListRateController.text.length,
        );
      }
    });
    _rateFocusNode.addListener(() {
      if (_rateFocusNode.hasFocus) {
        _rateController.selection = TextSelection(
            baseOffset: 0, extentOffset: _rateController.text.length);
      }
    });

    _totalFocusNode.addListener(() {
      if (_totalFocusNode.hasFocus) {
        _totalController.selection = TextSelection(
            baseOffset: 0, extentOffset: _totalController.text.length);
      }
    });

    _priceListRateController.addListener(() {
      if (_priceListRateFocusNode.hasFocus) {
        _baseRate =
            double.tryParse(_priceListRateController.text) ?? 0.0;

        _applyDiscountCalculation();
      }
    });

    _discountFocusNode.addListener(() {
      if (_discountFocusNode.hasFocus) {
        _discountPercentageController.selection = TextSelection(baseOffset: 0,
            extentOffset: _discountPercentageController.text.length);
      }
    });
  }


  bool _isUpdatingDiscount = false;

  void _applyDiscountCalculation() {
    if (_isUpdatingDiscount) return;

    final discount =
        double.tryParse(_discountPercentageController.text) ?? 0.0;

    final discountedRate =
        _baseRate - ((_baseRate * discount) / 100);

    _isUpdatingDiscount = true;

    if (!_rateFocusNode.hasFocus) {
      _rateController.text = discountedRate.toStringAsFixed(3);
    }
    _isUpdatingDiscount = false;

    _calculateTotal();
  }

  void _calculateTotal() {
    if (_isUpdatingFromTotal) return;

    final rate = double.tryParse(_rateController.text) ?? 0;
    final quantity = double.tryParse(_quantityController.text) ?? 0;
    final total = rate * quantity;

    setState(() {
      _totalAmount = total;
      _totalController.text = total.toStringAsFixed(3);
      _qtyExceedsAvailable = quantity > widget.availableQty;  // ✅ add this

    });
  }

  void _updateRateFromTotal() {
    if (!_totalFocusNode.hasFocus) return;

    final total = double.tryParse(_totalController.text) ?? 0;
    final quantity = double.tryParse(_quantityController.text) ?? 0;

    if (quantity > 0) {
      final newRate = total / quantity;
      _isUpdatingFromTotal = true;
      _rateController.text = newRate.toStringAsFixed(3);
      _priceListRateController.text = newRate.toStringAsFixed(3);
      _isUpdatingFromTotal = false;
    }
  }


  @override
  void dispose() {
    _rateController.removeListener(_calculateTotal);
    _quantityController.removeListener(_calculateTotal);
    _totalController.removeListener(_updateRateFromTotal);
    _priceListRateController.removeListener(() {});

    _rateController.dispose();
    _quantityController.dispose();
    _priceListRateController.dispose();
    _discountPercentageController.dispose();
    _totalController.dispose();

    _quantityFocusNode.dispose();
    _rateFocusNode.dispose();
    _totalFocusNode.dispose();
    _discountFocusNode.dispose();
    _priceListRateFocusNode.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      title: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: widget.itemName,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            TextSpan(
              text: " (${widget.itemCode})",
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.normal,
                color: Colors.black54,
              ),
            ),
            if (widget.uom.isNotEmpty)
              TextSpan(
                text: " · ${widget.uom}",
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                  color: Colors.blueGrey,
                ),
              ),
          ],
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ── Read-only info row ──────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _infoChip(
                    label: 'Tax Template',
                    value: widget.itemTaxTemplate.isNotEmpty
                        ? widget.itemTaxTemplate
                        : '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _infoChip(
                    label: 'Last Purchase Rate',
                    value: '₹${widget.lastPurchaseRate.toStringAsFixed(2)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // ── Price List Rate + Discount ──────────────────────
            Row(
              children: [
                Expanded(
                  child: _compactField(
                    controller: _priceListRateController,
                    focusNode: _priceListRateFocusNode,
                    label: 'Price List Rate',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _compactField(
                    controller: _discountPercentageController,
                    focusNode: _discountFocusNode,
                    label: 'Discount %',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),


            Row(
              children: [
                Expanded(
                  child: _compactField(
                    controller: _rateController,
                    focusNode: _rateFocusNode,
                    label: 'Rate',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(                              // ✅ wrap in Column
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _compactField(
                        controller: _quantityController,
                        focusNode: _quantityFocusNode,
                        label: 'Quantity',
                      ),
                      if (_qtyExceedsAvailable)              // ✅ warning row
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  size: 13, color: Colors.orange.shade700),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Exceeds available (${widget.availableQty.toStringAsFixed(0)})',
                                  style: TextStyle(
                                      fontSize: 10, color: Colors.orange.shade700),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // ── Total (full width) ──────────────────────────────
            _compactField(
              controller: _totalController,
              focusNode: _totalFocusNode,
              label: 'Total',
              readOnly: true,
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.onCancel();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final rate = double.tryParse(_rateController.text) ?? 0.0;
            final quantity = double.tryParse(_quantityController.text) ?? 0;
            final priceListRate = double.tryParse(
                _priceListRateController.text) ?? 0.0;
            final discountPercentage = double.tryParse(
                _discountPercentageController.text) ?? 0.0;

            if (rate <= 0) {
              Fluttertoast.showToast(msg: "Please enter a valid rate");
            } else if (quantity <= 0) {
              Fluttertoast.showToast(msg: "Please enter a valid quantity");
            } else {
              final provider = Provider.of<SalesOrderProvider>(
                  context, listen: false);
              if (widget.isEdit && widget.editIndex != null) {
                provider.editItem(
                  widget.editIndex!,
                  rate,
                  quantity,
                  priceListRate,
                  discountPercentage,
                );
              } else {
                provider.addItem(
                  rate,
                  quantity,
                  widget.itemName,
                  widget.itemCode,
                  priceListRate,
                  discountPercentage,
                  widget.itemTaxTemplate,
                  widget.lastPurchaseRate,
                  uom: widget.uom,
                );
              }
              widget.onItemAdded?.call(rate, quantity);
              Navigator.of(context).pop();
            }
          },
          child: Text(widget.isEdit ? 'Save' : 'Add'),
        ),
      ],
    );
  }

// ── Helpers ────────────────────────────────────────────────────

  Widget _infoChip({required String label, required String value}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 9, color: Colors.grey[500])),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _compactField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    bool readOnly = false,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      readOnly: readOnly,
      keyboardType: TextInputType.number,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 12),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }
}

class Item {
  String? rowName;
  final double rate;
  final double quantity;
  final String name;
  final String itemCode;
  final double? priceListRate;
  final double? discountPercentage;
  final String itemTaxTemplate;
  final double lastPurchaseRate;
  final String? quotationItem;
  final String? prevdocDocname;
  final String? uom;


  Item(
      {required this.rate, this.rowName,
      required this.quantity,
      required this.name,
      required this.itemCode,
      this.priceListRate,
      this.discountPercentage,
      this.itemTaxTemplate = "",
        this.quotationItem,
        this.prevdocDocname,
        this.uom,
        this.lastPurchaseRate = 0.0,});
}
