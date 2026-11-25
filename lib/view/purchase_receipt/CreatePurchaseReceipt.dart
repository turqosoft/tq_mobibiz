// purchase_receipt_create_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobibiz/model/purchase_receipt_model.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/view/purchase_receipt/ItemDetailScreen.dart';
import 'package:provider/provider.dart';
import 'package:mobibiz/provider/provider.dart';
import 'package:mobibiz/view/purchase_receipt/PurchaseReceipt.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PurchaseReceiptCreateScreen extends StatefulWidget {
  final String? supplier;
  final String? warehouse;
  final String? rejectedWarehouse;
  final List<PurchaseItem> items;
  final String purchaseOrderName; // ✅ Add this
  final bool isReadOnly;              // ✅ new
  final String? existingReceiptName;


  PurchaseReceiptCreateScreen({
    required this.supplier,
    required this.warehouse,
    this.rejectedWarehouse,
    required this.items,
    required this.purchaseOrderName, // ✅ Add to constructor
    this.isReadOnly = false,
    this.existingReceiptName,

  });

  @override
  _PurchaseReceiptCreateScreenState createState() => _PurchaseReceiptCreateScreenState();
}

class _PurchaseReceiptCreateScreenState
    extends State<PurchaseReceiptCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _postingDateController = TextEditingController(
    text: DateFormat('dd-MM-yyyy').format(DateTime.now()),
  );
  late FocusNode _warehouseFocusNode;
  late FocusNode _rejectedWarehouseFocusNode;
  late TextEditingController _supplierController;
  late TextEditingController _warehouseController;
  late TextEditingController _rejectedWarehouseController;
  bool _setPostingTime = false;
  bool _isSaved = false; // false = not saved, true = saved
  bool _isSaving = false;
  bool _isSubmitting = false;
  // ✅ Track updated items
  final Set<String> _updatedItems = {};
  String? _currentReceiptName;


  void _markUnsaved() {
    if (_isSaved) {
      setState(() {
        _isSaved = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();

    // 1️⃣ Initialize controllers FIRST
    _supplierController = TextEditingController(text: widget.supplier);
    _warehouseController = TextEditingController(text: widget.warehouse);
    _rejectedWarehouseController = TextEditingController(text: widget.rejectedWarehouse);
    // _postingDateController = TextEditingController();
    _warehouseFocusNode = FocusNode();
    _rejectedWarehouseFocusNode = FocusNode();
    // 2️⃣ Now safely add listeners
    _supplierController.addListener(_markUnsaved);
    _warehouseController.addListener(_markUnsaved);
    _rejectedWarehouseController.addListener(_markUnsaved);
    _postingDateController.addListener(_markUnsaved);
    _currentReceiptName = widget.existingReceiptName;
    // 3️⃣ Listeners for each item’s controllers
    for (var item in widget.items) {
      item.acceptedQtyController.addListener(_markUnsaved);
      item.rejectedQtyController.addListener(_markUnsaved);
      item.wastageQtyController.addListener(_markUnsaved);
      item.excessQtyController.addListener(_markUnsaved);
    }
  }


  @override
  void dispose() {
    _supplierController.dispose();
    _warehouseController.dispose();
    _rejectedWarehouseController.dispose();
    _warehouseFocusNode.dispose();
    _rejectedWarehouseFocusNode.dispose();
    super.dispose();
  }

  void _navigateToItemScreen(PurchaseItem item) {
    FocusScope.of(context).unfocus();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return ScaffoldMessenger( // ✅ local messenger scoped to the sheet
              child: Builder(
                builder: (context) => Scaffold(
                  backgroundColor: Colors.transparent,
                  body: Container(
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
                        Expanded(
                          child: PurchaseReceiptItemsScreen(
                            supplier: widget.supplier ?? '',
                            warehouse: widget.warehouse ?? '',
                            rejectedWarehouse: _rejectedWarehouseController.text,
                            selectedItem: item,
                            scrollController: scrollController,
                            onSave: (updatedItem) {
                              setState(() {
                                int index = widget.items
                                    .indexWhere((i) => i.itemCode == updatedItem.itemCode);
                                if (index != -1) {
                                  widget.items[index] = updatedItem;
                                  _updatedItems.add(updatedItem.itemCode ?? "");
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

// ✅ Card Color Logic: Change Color for Updated Items
Color _getCardColor(PurchaseItem item) {
  if (_updatedItems.contains(item.itemCode)) {
    return const Color.fromARGB(255, 215, 252, 250); // 🟢 Light Green if updated
  }
  return Colors.white; // ⚪️ Default color if not updated
}

// ✅ Submit Purchase Receipt
//   void _submitForm(BuildContext context) async {
//     if (_isSaving || _isSubmitting) return; // ✅ prevent double-tap while busy
//
//     FocusScope.of(context).unfocus();
//
//     if (_formKey.currentState!.validate()) {
//       setState(() => _isSubmitting = true); // ✅ start loading
//
//       try {
//         final provider = Provider.of<SalesOrderProvider>(context, listen: false);
//
//         String formattedPostingDate = "";
//         if (_setPostingTime && _postingDateController.text.isNotEmpty) {
//           DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(_postingDateController.text);
//           formattedPostingDate = DateFormat('yyyy-MM-dd').format(parsedDate);
//         }
//
//         for (var item in widget.items) {
//           item.qty = double.tryParse(item.acceptedQtyController.text) ?? item.qty;
//           item.rejectedQty = double.tryParse(item.rejectedQtyController.text) ?? item.rejectedQty;
//           item.wastageQuantity = double.tryParse(item.wastageQtyController.text) ?? item.wastageQuantity;
//           item.excessQuantity = double.tryParse(item.excessQtyController.text) ?? item.excessQuantity;
//           item.rejectedWarehouseController.text =
//           item.rejectedQty > 0 ? item.rejectedWarehouseController.text : "";
//         }
//
//         final itemsToSubmit = widget.items.where((item) {
//           return (item.qty + item.rejectedQty) > 0;
//         }).toList();
//
//         if (itemsToSubmit.isEmpty) {
//           ScaffoldMessenger.of(context).showSnackBar(
//             const SnackBar(content: Text("❗ No items with quantity to submit")),
//           );
//           return;
//         }
  List<String> _getSerialListStatic(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return [];
    return text.split('\n').where((s) => s.trim().isNotEmpty).toList();
  }
  void _submitForm(BuildContext context) async {
    if (_isSaving || _isSubmitting) return;

    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = true);

      try {
        final provider = Provider.of<SalesOrderProvider>(context, listen: false);

        String formattedPostingDate = "";
        if (_setPostingTime && _postingDateController.text.isNotEmpty) {
          DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(_postingDateController.text);
          formattedPostingDate = DateFormat('yyyy-MM-dd').format(parsedDate);
        }

        for (var item in widget.items) {
          item.qty = double.tryParse(item.acceptedQtyController.text) ?? item.qty;
          item.rejectedQty = double.tryParse(item.rejectedQtyController.text) ?? item.rejectedQty;
          item.wastageQuantity = double.tryParse(item.wastageQtyController.text) ?? item.wastageQuantity;
          item.excessQuantity = double.tryParse(item.excessQtyController.text) ?? item.excessQuantity;
          item.rejectedWarehouseController.text =
          item.rejectedQty > 0 ? item.rejectedWarehouseController.text : "";
        }

        // ✅ Validate serial numbers for all serialized items before proceeding
        for (var item in widget.items) {
          if (!item.hasSerialNo) continue;

          final acceptedQty = item.qty;
          final rejectedQty = item.rejectedQty;

          final acceptedSerials = _getSerialListStatic(item.serialNoController);
          final rejectedSerials = _getSerialListStatic(item.rejectedSerialNoController);

          if (acceptedQty > 0 && acceptedSerials.length != acceptedQty.round()) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    "❗ ${item.itemName ?? item.itemCode}: Serial count (${acceptedSerials.length}) must match Accepted Quantity (${acceptedQty.toStringAsFixed(0)})"),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          if (rejectedQty > 0 && rejectedSerials.length != rejectedQty.round()) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    "❗ ${item.itemName ?? item.itemCode}: Rejected serial count (${rejectedSerials.length}) must match Rejected Quantity (${rejectedQty.toStringAsFixed(0)})"),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }
        }

        final itemsToSubmit = widget.items.where((item) {
          return (item.qty + item.rejectedQty) > 0;
        }).toList();

        if (itemsToSubmit.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("❗ No items with quantity to submit")),
          );
          return;
        }
        final receipt = PurchaseReceipt(
          supplier: _supplierController.text,
          warehouse: _warehouseController.text,
          rejectedWarehouse: _rejectedWarehouseController.text,
          items: itemsToSubmit,
          setPostingTime: _setPostingTime ? 1 : 0,
          postingDate: formattedPostingDate,
        );

        if (widget.purchaseOrderName.isNotEmpty) {
          receipt.purchaseOrder = widget.purchaseOrderName;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("❗ Purchase Order Name missing")),
          );
          return;
        }

        final result = _currentReceiptName != null
            ? await provider.updateAndSubmitPurchaseReceipt(context, _currentReceiptName!, receipt)
            : await provider.submitPurchaseReceipt(context, receipt);

        bool isSuccess = result == true || (result is Map && result["success"] == true);

        if (isSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("✅ Purchase Receipt Created")),
          );

          _formKey.currentState!.reset();
          setState(() {
            widget.items.clear();
          });

          // _clearSavedData();

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => PurchaseReceiptScreen()),
          );
        } else if (result is String) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("❗ $result"), backgroundColor: Colors.red),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("❌ Failed to create receipt. Please try again."),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isSubmitting = false); // ✅ stop loading, even on error
        }
      }
    }
  }

  void _confirmDeleteItem(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Item'),
        content: const Text('Are you sure you want to delete this item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      setState(() {
        widget.items.removeAt(index); // ✅ no more parallel list to keep in sync
      });
    }
  }


  void _saveForm(BuildContext context) async {
    if (_isSaving || _isSubmitting) return; // ✅ prevent double-tap while busy

    FocusScope.of(context).unfocus();

    if (_formKey.currentState!.validate()) {
      setState(() => _isSaving = true); // ✅ start loading

      try {
        final provider = Provider.of<SalesOrderProvider>(context, listen: false);

        String formattedPostingDate = "";
        if (_setPostingTime && _postingDateController.text.isNotEmpty) {
          DateTime parsedDate = DateFormat('dd-MM-yyyy').parse(_postingDateController.text);
          formattedPostingDate = DateFormat('yyyy-MM-dd').format(parsedDate);
        }

        for (var item in widget.items) {
          item.qty = double.tryParse(item.acceptedQtyController.text) ?? item.qty;
          item.rejectedQty = double.tryParse(item.rejectedQtyController.text) ?? item.rejectedQty;
          item.wastageQuantity = double.tryParse(item.wastageQtyController.text) ?? item.wastageQuantity;
          item.excessQuantity = double.tryParse(item.excessQtyController.text) ?? item.excessQuantity;
          item.rejectedWarehouseController.text =
          item.rejectedQty > 0 ? item.rejectedWarehouseController.text : "";
        }

        final itemsToSubmit = widget.items.where((item) {
          return (item.qty + item.rejectedQty) > 0;
        }).toList();

        if (itemsToSubmit.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("❗ No items with quantity to save")),
          );
          return;
        }

        final receipt = PurchaseReceipt(
          supplier: _supplierController.text,
          warehouse: _warehouseController.text,
          rejectedWarehouse: _rejectedWarehouseController.text,
          items: itemsToSubmit,
          setPostingTime: _setPostingTime ? 1 : 0,
          postingDate: formattedPostingDate,
        );

        if (widget.purchaseOrderName.isNotEmpty) {
          receipt.purchaseOrder = widget.purchaseOrderName;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("❗ Purchase Order Name missing")),
          );
          return;
        }

        final result = _currentReceiptName != null
            ? await provider.updatePurchaseReceiptDraft(context, _currentReceiptName!, receipt)
            : await provider.savePurchaseReceipt(context, receipt);

        if (result is Map && result["success"] == true) {
          // ✅ New receipt was created — remember its name for future save/submit
          setState(() {
            _isSaved = true;
            _currentReceiptName = result["name"];
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("💾 Saved as Draft")),
          );
          return;
        }

        if (result == true) {
          // ✅ Update path (updatePurchaseReceiptDraft) still returns plain true
          setState(() => _isSaved = true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("💾 Saved as Draft")),
          );
          return;
        }

        if (result is String) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(result), backgroundColor: Colors.red),
          );
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Failed to save. Try again."),
            backgroundColor: Colors.red,
          ),
        );
      } finally {
        if (mounted) {
          setState(() => _isSaving = false); // ✅ stop loading, even on error
        }
      }
    }
  }

  Future<void> _confirmAndSubmit(BuildContext context) async {
    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text("Confirm Submission"),
        content: const Text("Are you sure you want to submit this Purchase Receipt?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryColor),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Submit"),
          ),
        ],
      ),
    );

    if (shouldSubmit == true) {
      _submitForm(context);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: AppColors.primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.isReadOnly ? "Purchase Receipt (View)" : "Purchase Receipt",
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 18),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Tooltip(
              message: _isSaved ? "Saved" : "Not Saved",
              child: Icon(
                _isSaved ? Icons.check_circle : Icons.error_outline,
                color: _isSaved ? Colors.greenAccent : Colors.yellowAccent,
                size: 18,
              ),
            ),
          ),
          if (!widget.isReadOnly) ...[ // ✅ hide entirely when read-only
            _isSaving
                ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            )
                : IconButton(
              icon: const Icon(Icons.save),
              color: Colors.white,
              tooltip: "Save",
              onPressed: (_isSaving || _isSubmitting) ? null : () => _saveForm(context),
            ),
            _isSubmitting
                ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
            )
                : IconButton(
              icon: const Icon(Icons.send),
              color: Colors.white,
              tooltip: "Submit Purchase Receipt",
              onPressed: (_isSaving || _isSubmitting) ? null : () => _confirmAndSubmit(context),
            ),
          ],
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            // ---------- FIXED (non-scrolling) SECTION ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryColor.withOpacity(0.06),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Supplier
// Supplier
                        Row(
                          children: [
                            _iconBadge(Icons.local_shipping_outlined),
                            const SizedBox(width: 10),
                            // Text(
                            //   "Supplier: ",
                            //   style: TextStyle(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500),
                            // ),
                            Expanded(
                              child: Text(
                                _supplierController.text.isEmpty ? "N/A" : _supplierController.text,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),

// Accepted Warehouse
                        Row(
                          children: [
                            _iconBadge(Icons.warehouse_outlined),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Autocomplete<String>(
                                textEditingController: _warehouseController, // ✅ pass your controller directly
                                focusNode: _warehouseFocusNode,               // ✅ pass your focus node directly
                                optionsBuilder: (TextEditingValue textEditingValue) async {
                                  if (textEditingValue.text.isEmpty) {
                                    return const Iterable<String>.empty();
                                  }
                                  try {
                                    return await Provider.of<SalesOrderProvider>(context, listen: false)
                                        .fetchWarehouseCodes(textEditingValue.text);
                                  } catch (e) {
                                    debugPrint("❗ Error fetching warehouse list: $e");
                                    return const Iterable<String>.empty();
                                  }
                                },
                                onSelected: (String selection) {
                                  _warehouseController.text = selection; // ✅ no setState needed, controller already drives the field
                                  _warehouseFocusNode.unfocus();
                                  _markUnsaved();
                                },
                                fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                                  // ✅ no more manual text syncing here
                                  return TextFormField(
                                    readOnly: widget.isReadOnly,
                                    controller: controller,
                                    focusNode: focusNode,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                    decoration: _modernDecoration("Accepted Warehouse", suffixIcon: Icons.search),
                                    validator: (value) => value!.isEmpty ? "Enter Warehouse" : null,
                                    onTap: () {
                                      controller.selection = TextSelection(
                                        baseOffset: 0,
                                        extentOffset: controller.text.length,
                                      );
                                    },
                                  );
                                },
                                optionsViewBuilder: (context, onSelected, options) =>
                                    _optionsOverlay(options, onSelected),
                              ),
                            ),
                          ],
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),

// Rejected Warehouse
                        Row(
                          children: [
                            _iconBadge(Icons.remove_shopping_cart_outlined, color: Colors.redAccent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Autocomplete<String>(
                                textEditingController: _rejectedWarehouseController, // ✅ direct controller
                                focusNode: _rejectedWarehouseFocusNode,                // ✅ direct focus node
                                optionsBuilder: (TextEditingValue textEditingValue) async {
                                  if (textEditingValue.text.isEmpty) {
                                    return const Iterable<String>.empty();
                                  }
                                  try {
                                    return await Provider.of<SalesOrderProvider>(context, listen: false)
                                        .fetchWarehouseCodes(textEditingValue.text);
                                  } catch (e) {
                                    debugPrint("Error fetching warehouse list: $e");
                                    return const Iterable<String>.empty();
                                  }
                                },
                                onSelected: (String selection) {
                                  _rejectedWarehouseController.text = selection;
                                  _rejectedWarehouseFocusNode.unfocus();
                                  _markUnsaved();
                                },
                                fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                                  return TextFormField(
                                    readOnly: widget.isReadOnly,
                                    controller: controller,
                                    focusNode: focusNode,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                    decoration: _modernDecoration("Rejected Warehouse", suffixIcon: Icons.search),
                                  );
                                },
                                optionsViewBuilder: (context, onSelected, options) =>
                                    _optionsOverlay(options, onSelected),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),

                        // Posting Date
                        Row(
                          children: [
                            _iconBadge(Icons.calendar_today_outlined, color: Colors.orange),
                            const SizedBox(width: 8),
                            Text(
                              "Posting Date",
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey[800]),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_setPostingTime)
                                      Flexible(
                                        child: GestureDetector(
                                          onTap: () async {
                                            DateTime? pickedDate = await showDatePicker(
                                              context: context,
                                              initialDate: DateTime.now(),
                                              firstDate: DateTime(2000),
                                              lastDate: DateTime.now(),
                                            );
                                            if (pickedDate != null) {
                                              setState(() {
                                                _postingDateController.text =
                                                    DateFormat('dd-MM-yyyy').format(pickedDate);
                                              });
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryColor.withOpacity(0.08),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    _postingDateController.text.isEmpty
                                                        ? "Select"
                                                        : _postingDateController.text,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                      color: AppColors.primaryColor,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Icon(Icons.edit_calendar_outlined, size: 14, color: AppColors.primaryColor),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    // Transform.scale(
                                    //   scale: 0.75,
                                    //   child: Switch(
                                    //     value: _setPostingTime,
                                    //     activeColor: AppColors.primaryColor,
                                    //     onChanged: (value) => setState(() => _setPostingTime = value),
                                    //   ),
                                    // ),
                                    IgnorePointer(
                                      ignoring: widget.isReadOnly,
                                      child: Transform.scale(
                                        scale: 0.75,
                                        child: Switch(
                                          value: _setPostingTime,
                                          activeColor: AppColors.primaryColor,
                                          onChanged: (value) => setState(() => _setPostingTime = value),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      const Text(
                        "Items",
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          "${widget.items.length}",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            ),

            // ---------- SCROLLABLE ITEMS SECTION ----------
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
                itemCount: widget.items.length,
                itemBuilder: (context, index) {
                  final item = widget.items[index];
                  // final orderedQty = _orderedQuantities[index];
                  final orderedQty = item.orderedQty;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: _getCardColor(item),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: widget.isReadOnly ? null : () => _navigateToItemScreen(item), // ✅ disabled
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // Name + code on one line
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.itemName ?? 'Unknown Item',
                                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            item.itemCode ?? 'N/A',
                                            style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),

                                      // Quantities in one dense row
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 2,
                                        children: [
                                          _qtyInline("Ord", orderedQty, item.uom),
                                          _qtyInline("Recv", item.receivedQty ?? 0.0, item.uom),
                                          ValueListenableBuilder<TextEditingValue>(
                                            valueListenable: item.acceptedQtyController,
                                            builder: (context, value, _) {
                                              final rawQty = double.tryParse(value.text) ?? 0.0;
                                              final acceptedQty = rawQty < 0 ? 0.0 : rawQty;
                                              return _qtyInline("Acc", acceptedQty, item.uom, highlight: true);
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19),
                                onPressed: widget.isReadOnly ? null : () => _confirmDeleteItem(index), // ✅ disabled
                              ),
                            ],
                          ),
                        ),
                        if (item.hasBatchNo)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: AppColors.primaryColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        if (item.hasSerialNo)
                          Positioned(
                            top: 6,
                            right: item.hasBatchNo ? 16 : 6, // ✅ shift left if batch dot is also present
                            child: Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: Colors.orange, // different color to distinguish from batch
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _qtyInline(String label, double qty, String? uom, {bool highlight = false}) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: "$label ",
            style: TextStyle(fontSize: 10.5, color: Colors.grey[600]),
          ),
          TextSpan(
            text: "${qty.toStringAsFixed(2)}${uom != null ? ' $uom' : ''}",
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: highlight ? AppColors.primaryColor : Colors.black87,
            ),
          ),
        ],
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

  InputDecoration _modernDecoration(String label, {IconData? suffixIcon}) {
    return InputDecoration(
      isDense: true,
      labelText: label,
      labelStyle: TextStyle(fontSize: 12, color: Colors.grey[500]),
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
      suffixIcon: suffixIcon != null ? Icon(suffixIcon, size: 18, color: Colors.grey[400]) : null,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    );
  }
// // ---------- Helper widgets ----------

  Widget _optionsOverlay(Iterable<String> options, void Function(String) onSelected) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (context, index) {
              final option = options.elementAt(index);
              return ListTile(
                dense: true,
                title: Text(option, style: const TextStyle(fontSize: 14)),
                onTap: () => onSelected(option),
              );
            },
          ),
        ),
      ),
    );
  }

}
