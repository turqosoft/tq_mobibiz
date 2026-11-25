import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:mobibiz/model/purchase_receipt_model.dart';
import 'package:mobibiz/provider/provider.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/utils/common/common_widgets.dart';
import 'package:mobibiz/view/purchase_receipt/CreatePurchaseReceipt.dart';

import '../Home/home.dart';


class PurchaseReceiptScreen extends StatefulWidget {
  @override
  _PurchaseReceiptScreenState createState() => _PurchaseReceiptScreenState();
}

class _PurchaseReceiptScreenState extends State<PurchaseReceiptScreen> {

  bool _isNavigating = false; // ✅ guard flag
  final TextEditingController _supplierSearchController = TextEditingController();
  late FocusNode _supplierFocusNode;
  bool _isFilterExpanded = false;
  // @override
  // void initState() {
  //   super.initState();
  //   Future.microtask(() {
  //     Provider.of<SalesOrderProvider>(context, listen: false)
  //         .fetchPurchaseReceipts(context);
  //   });
  // }
  @override
  void initState() {
    super.initState();
    _supplierFocusNode = FocusNode();
    Future.microtask(() {
      Provider.of<SalesOrderProvider>(context, listen: false)
          .fetchPurchaseReceipts(context);
    });
  }
  @override
  void dispose() {
    _supplierSearchController.dispose();
    _supplierFocusNode.dispose();
    super.dispose();
  }

  Color getStatusColor(String status) {
    switch (status) {
      case "Draft":
        return Colors.orange;
      case "To Receive":
        return Colors.blue;
      case "To Receive and Bill":
        return Colors.purple;
      default:
        return const Color.fromARGB(255, 245, 70, 70);
    }
  }

  Future<void> _refreshData() async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    await provider.fetchPurchaseReceipts(
      context,
      fromDate: provider.poFromDate ,
      toDate: provider.poToDate,
      supplier: provider.supplierFilter,
    );
  }

  Future<void> _openReceiptForEdit(BuildContext context, String receiptName, String status) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
      final fullDetails = await provider.fetchPurchaseReceiptFullDetails(receiptName);

      if (!mounted) return;
      Navigator.pop(context); // dismiss loading dialog

      if (fullDetails == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to load Purchase Receipt details")),
        );
        return;
      }

      final items = (fullDetails['items'] as List<dynamic>?)
          ?.map((item) => PurchaseItem.fromJson(item))
          .toList() ??
          [];

      if (items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("This Purchase Receipt has no items")),
        );
        return;
      }

      // ✅ Re-fetch item details to restore has_batch_no / has_serial_no flags
      // (batch_no / serial_no values are already parsed into controllers via fromJson)
      for (var item in items) {
        try {
          if (item.itemCode == null || item.itemCode!.isEmpty) {
            debugPrint("⚠ Skipping item with null itemCode");
            continue;
          }

          final itemDetails = await provider.apiService?.fetchItemDetails(item.itemCode!);

          if (itemDetails != null) {
            item.hasBatchNo = itemDetails['has_batch_no'] == 1;
            item.hasSerialNo = itemDetails['has_serial_no'] == 1;
            debugPrint(
                "♻ Restored flags for ${item.itemCode}: hasBatchNo=${item.hasBatchNo}, hasSerialNo=${item.hasSerialNo}");
          }
        } catch (e) {
          debugPrint("❗ Error restoring batch/serial flags for ${item.itemCode}: $e");
        }
      }

      final linkedPoName = items.first.purchaseOrder ?? '';
      final isDraft = status == "Draft";

      for (var item in items) {
        item.acceptedQtyController.text = item.qty.toStringAsFixed(2);
      }

      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PurchaseReceiptCreateScreen(
            supplier: fullDetails['supplier'] ?? '',
            warehouse: fullDetails['set_warehouse'] ?? '',
            rejectedWarehouse: fullDetails['rejected_warehouse'] ?? '',
            purchaseOrderName: linkedPoName,
            items: items,
            isReadOnly: !isDraft,
            existingReceiptName: isDraft ? receiptName : null,
          ),
        ),
      );
    } catch (e) {
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      debugPrint("Error opening receipt for edit: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Something went wrong. Please try again.")),
        );
      }
    }
  }
  void _showLinkedReceiptsSheet(BuildContext context, String purchaseOrderName, String supplier) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.55,
          minChildSize: 0.3,
          maxChildSize: 0.85,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Purchase Receipts for $purchaseOrderName",
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Supplier: $supplier",
                                style: TextStyle(fontSize: 12.5, color: Colors.grey[600]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: FutureBuilder<List<Map<String, dynamic>>?>(
                      future: Provider.of<SalesOrderProvider>(context, listen: false)
                          .fetchLinkedPurchaseReceipts(purchaseOrderName),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        if (snapshot.hasError || snapshot.data == null) {
                          return const Center(
                            child: Text("Failed to load Purchase Receipts"),
                          );
                        }

                        final receipts = snapshot.data!;

                        if (receipts.isEmpty) {
                          return const Center(
                            child: Text("No Purchase Receipts created"),
                          );
                        }

                        return ListView.builder(
                          controller: scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          itemCount: receipts.length,
                          itemBuilder: (context, index) {
                            final pr = receipts[index];

                            final name = pr['name'] ?? 'Unknown';
                            final status = pr['status'] ?? 'Unknown';
                            final grandTotal = pr['grand_total'] != null
                                ? (pr['grand_total'] as num).toStringAsFixed(2)
                                : '0.00';

                            String postingDate = 'Unknown';
                            if (pr['posting_date'] != null) {
                              try {
                                final date = DateTime.parse(pr['posting_date']);
                                postingDate = DateFormat('dd-MM-yyyy').format(date);
                              } catch (e) {
                                postingDate = pr['posting_date'].toString();
                              }
                            }

                            final statusColor = getStatusColor(status);

                            return GestureDetector(
                              onTap: () => _openReceiptForEdit(context, name, status),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8F9FA),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(Icons.description_outlined, color: AppColors.primaryColor, size: 18),
                                            const SizedBox(width: 6),
                                            Text(
                                              name,
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                            ),
                                          ],
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: statusColor.withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            status,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: statusColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Text(
                                          "Posted: $postingDate",
                                          style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                        ),
                                        const Spacer(),
                                        Text(
                                          "₹$grandTotal",
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
Widget _buildPurchaseReceiptCard(
    BuildContext context, Map<String, dynamic> receipt, int index) {
  final cardColors = [
    const Color.fromARGB(255, 205, 227, 225),
    const Color.fromARGB(255, 205, 213, 221),
  ];
  final cardColor = cardColors[index % cardColors.length];

  String postingDate = 'Unknown';
  if (receipt['schedule_date'] != null) {
    try {
      final date = DateTime.parse(receipt['schedule_date']);
      postingDate = DateFormat('dd-MM-yyyy').format(date);
    } catch (e) {
      postingDate = 'Invalid Date';
    }
  }

  final status = receipt['status'] ?? 'Unknown';
  final statusColor = getStatusColor(status);

      return GestureDetector( // ✅ no more FutureBuilder<bool> wrapper needed
        onTap: () async {
          if (_isNavigating) return;

          String purchaseOrderName = receipt['name'] ?? '';
          if (purchaseOrderName.isEmpty) return;

          setState(() => _isNavigating = true);

          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => const Center(
              child: CircularProgressIndicator(),
            ),
          );

          try {
            final provider = Provider.of<SalesOrderProvider>(context, listen: false);
            final orderDetails = await provider.fetchPurchaseOrderDetails(purchaseOrderName);

            if (!mounted) return;

            Navigator.pop(context);

            if (orderDetails != null) {
              final allItems = (orderDetails['items'] as List<dynamic>?)
                  ?.map((item) => PurchaseItem.fromJson(item))
                  .toList() ??
                  [];

              final pendingItems = allItems.where((item) => item.defaultAcceptedQty > 0).toList();

              if (pendingItems.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("All items in this order are already fully received")),
                );
                return;
              }

              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => PurchaseReceiptCreateScreen(
                    supplier: orderDetails['supplier'] ?? '',
                    warehouse: orderDetails['set_warehouse'] ?? '',
                    rejectedWarehouse: orderDetails['rejected_warehouse'] ?? '',
                    purchaseOrderName: purchaseOrderName,
                    items: pendingItems,
                  ),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Failed to fetch order details")),
              );
            }
          } catch (e) {
            if (mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
            }
            debugPrint("Error fetching order details: $e");
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Something went wrong. Please try again.")),
              );
            }
          } finally {
            if (mounted) {
              setState(() => _isNavigating = false);
            }
          }
        },
        child: Card(
          margin: const EdgeInsets.all(8.0),
          color: cardColor,
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        receipt['name'] ?? 'Unnamed Purchase Receipt',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.receipt_long_outlined, size: 20),
                      tooltip: "View Purchase Receipts",
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: () => _showLinkedReceiptsSheet(
                        context,
                        receipt['name'] ?? '',
                        receipt['supplier'] ?? 'N/A',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4.0),
                Text("Supplier: ${receipt['supplier'] ?? 'N/A'}"),
                Text(
                  "Status: $status",
                  style:
                  TextStyle(color: statusColor, fontWeight: FontWeight.bold),
                ),
                Text("Required By: $postingDate"),
                const SizedBox(height: 8.0),
              ],
            ),
          ),
        ),
  );
}
  Widget _buildFilterSection() {
    final provider = Provider.of<SalesOrderProvider>(context);
    final hasActiveFilter = provider.supplierFilter != null && provider.supplierFilter!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            // Header — always visible, tappable to expand/collapse
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _isFilterExpanded = !_isFilterExpanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    _iconBadge(Icons.filter_list),
                    const SizedBox(width: 10),
                    Text(
                      "Filters",
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Colors.grey[800]),
                    ),
                    if (hasActiveFilter) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    const Spacer(),
                    AnimatedRotation(
                      turns: _isFilterExpanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.keyboard_arrow_down, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ),

            // Collapsible body
            AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity, height: 0),
              secondChild: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Date range row
                    Row(
                      children: [
                        _iconBadge(Icons.date_range_outlined),
                        const SizedBox(width: 10),
                        Expanded(child: _buildDateChip(isFrom: true)),
                        const SizedBox(width: 8),
                        Icon(Icons.arrow_forward, size: 14, color: Colors.grey[400]),
                        const SizedBox(width: 8),
                        Expanded(child: _buildDateChip(isFrom: false)),
                      ],
                    ),

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1),
                    ),

                    // Supplier row
                    Row(
                      children: [
                        _iconBadge(Icons.storefront_outlined, color: Colors.orange),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Autocomplete<String>(
                            textEditingController: _supplierSearchController, // ✅ pass your controller directly
                            focusNode: _supplierFocusNode,                      // ✅ pass your focus node directly
                            optionsBuilder: (TextEditingValue textEditingValue) async {
                              if (textEditingValue.text.isEmpty) {
                                return const Iterable<String>.empty();
                              }
                              try {
                                return await Provider.of<SalesOrderProvider>(context, listen: false)
                                    .fetchSupplierList(textEditingValue.text);
                              } catch (e) {
                                debugPrint("❗ Error fetching supplier list: $e");
                                return const Iterable<String>.empty();
                              }
                            },
                            onSelected: (String selection) {
                              _supplierSearchController.text = selection;
                              _supplierFocusNode.unfocus();
                              final provider = Provider.of<SalesOrderProvider>(context, listen: false);
                              provider.fetchPurchaseReceipts(
                                context,
                                fromDate: provider.poFromDate,
                                toDate: provider.poToDate,
                                supplier: selection,
                              );
                            },
                            fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                              // ✅ no manual controller/focusNode swapping needed —
                              // controller and focusNode here ARE _supplierSearchController / _supplierFocusNode now
                              return TextFormField(
                                controller: controller,
                                focusNode: focusNode,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  isDense: true,
                                  hintText: "Filter by supplier",
                                  hintStyle: TextStyle(fontSize: 13, color: Colors.grey[400]),
                                  suffixIcon: controller.text.isNotEmpty
                                      ? IconButton(
                                    icon: const Icon(Icons.clear, size: 16),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    onPressed: () {
                                      controller.clear();
                                      focusNode.unfocus();
                                      final provider = Provider.of<SalesOrderProvider>(context, listen: false);
                                      provider.fetchPurchaseReceipts(
                                        context,
                                        fromDate: provider.poFromDate,
                                        toDate: provider.poToDate,
                                        supplier: null,
                                      );
                                    },
                                  )
                                      : null,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                              );
                            },
                            optionsViewBuilder: (context, onSelected, options) {
                              return Align(
                                alignment: Alignment.topLeft,
                                child: Material(
                                  elevation: 4,
                                  borderRadius: BorderRadius.circular(10),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(maxHeight: 200, minWidth: double.infinity),
                                    child: ListView.builder(
                                      padding: EdgeInsets.zero,
                                      shrinkWrap: true,
                                      itemCount: options.length,
                                      itemBuilder: (context, index) {
                                        final option = options.elementAt(index);
                                        return ListTile(
                                          dense: true,
                                          title: Text(option, style: const TextStyle(fontSize: 13)),
                                          onTap: () => onSelected(option),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              crossFadeState: _isFilterExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 200),
              sizeCurve: Curves.easeInOut,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip({required bool isFrom}) {
    final provider = Provider.of<SalesOrderProvider>(context);
    final formatter = DateFormat('dd MMM yy');
    final date = isFrom ? provider.poFromDate : provider.poToDate;

    return GestureDetector(
      onTap: () => _pickDate(isFrom: isFrom),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FA),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatter.format(date),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _iconBadge(IconData icon, {Color? color}) {
    final badgeColor = color ?? AppColors.primaryColor;
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: badgeColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 15, color: badgeColor),
    );
  }
  Future<void> _pickDate({required bool isFrom}) async {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);
    final initial = isFrom ? provider.poFromDate : provider.poToDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      final newFrom = isFrom ? picked : provider.poFromDate;
      final newTo = isFrom ? provider.poToDate : picked;

      await provider.fetchPurchaseReceipts(
        context,
        fromDate: newFrom,
        toDate: newTo,
        supplier: provider.supplierFilter,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: "Purchase Orders",
        automaticallyImplyLeading: true,
        backgroundColor: AppColors.primaryColor,
        onBackTap: () {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => HomeScreen()),
                (route) => false, // ✅ clears the entire back-stack
          );
        },
        isAction: false,
      ),
      body: Column(
        children: [
          _buildFilterSection(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshData,
              child: Consumer<SalesOrderProvider>(
                builder: (context, provider, child) {
                  if (provider.isLoading) {
                    return Center(child: CircularProgressIndicator());
                  }

                  final filteredReceipts = provider.purchaseReceipts.where((receipt) {
                    final status = receipt['status'] ?? '';
                    return status == "To Bill" || status == "To Receive" || status == "To Receive and Bill";
                  }).toList();

                  if (filteredReceipts.isEmpty) {
                    return Center(child: Text('No relevant Purchase Orders available'));
                  }

                  return ListView.builder(
                    itemCount: filteredReceipts.length,
                    itemBuilder: (context, index) {
                      final receipt = filteredReceipts[index];
                      return _buildPurchaseReceiptCard(context, receipt, index);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
