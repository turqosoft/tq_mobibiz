// purchase_receipt_items_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:mobibiz/model/purchase_receipt_model.dart';
import 'package:mobibiz/provider/provider.dart';
import 'package:mobibiz/utils/app_colors.dart';
import 'package:mobibiz/utils/common/common_widgets.dart';



class PurchaseReceiptItemsScreen extends StatefulWidget {
  final String supplier;
  final String warehouse;
  final String rejectedWarehouse; // New field for default rejected warehouse
  final PurchaseItem selectedItem;
  final Function(PurchaseItem) onSave;
  final ScrollController? scrollController; // ✅ new, optional


  PurchaseReceiptItemsScreen({
    required this.supplier,
    required this.warehouse,
    required this.rejectedWarehouse, // Pass the rejected warehouse from parent
    required this.selectedItem,
    required this.onSave,
    this.scrollController, // ✅ optional so old full-page usage still compiles

  });

  @override
  _PurchaseReceiptItemsScreenState createState() => _PurchaseReceiptItemsScreenState();
}

class _PurchaseReceiptItemsScreenState extends State<PurchaseReceiptItemsScreen> {
  late FocusNode _acceptedQtyFocusNode;
  late FocusNode _rejectedQtyFocusNode;
  late FocusNode _wastageQtyFocusNode;
  late FocusNode _excessQtyFocusNode;
  late TextEditingController _serialInputController;
  late TextEditingController _rejectedSerialInputController;
  @override
  void initState() {
    super.initState();
    _serialInputController = TextEditingController();
    _rejectedSerialInputController = TextEditingController();
    // Auto-fill rejected warehouse if empty
    if (widget.selectedItem.rejectedWarehouseController.text.isEmpty) {
      widget.selectedItem.rejectedWarehouseController.text = widget.rejectedWarehouse;
    }

    // Initialize focus nodes
    _acceptedQtyFocusNode = FocusNode();
    _rejectedQtyFocusNode = FocusNode();
    _wastageQtyFocusNode = FocusNode();
    _excessQtyFocusNode = FocusNode();

    // Attach listeners to auto-select text on focus
    _acceptedQtyFocusNode.addListener(() {
      if (_acceptedQtyFocusNode.hasFocus) {
        widget.selectedItem.acceptedQtyController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.selectedItem.acceptedQtyController.text.length,
        );
      }
    });

    _rejectedQtyFocusNode.addListener(() {
      if (_rejectedQtyFocusNode.hasFocus) {
        widget.selectedItem.rejectedQtyController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.selectedItem.rejectedQtyController.text.length,
        );
      }
    });

    _wastageQtyFocusNode.addListener(() {
      if (_wastageQtyFocusNode.hasFocus) {
        widget.selectedItem.wastageQtyController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.selectedItem.wastageQtyController.text.length,
        );
      }
    });

    _excessQtyFocusNode.addListener(() {
      if (_excessQtyFocusNode.hasFocus) {
        widget.selectedItem.excessQtyController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.selectedItem.excessQtyController.text.length,
        );
      }
    });
  }

  @override
  void dispose() {
    // Clean up the focus nodes to avoid memory leaks
    _acceptedQtyFocusNode.dispose();
    _rejectedQtyFocusNode.dispose();
    _wastageQtyFocusNode.dispose();
    _excessQtyFocusNode.dispose();
    _serialInputController.dispose();
    _rejectedSerialInputController.dispose();
    super.dispose();
  }


  void _saveAndReturn() async {
    final rejectedQty = double.tryParse(widget.selectedItem.rejectedQtyController.text) ?? 0.0;
    final rejectedWarehouse = widget.selectedItem.rejectedWarehouseController.text.trim();

    if (rejectedQty > 0 && rejectedWarehouse.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Rejected Warehouse is required when Rejected Quantity is entered."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (widget.selectedItem.hasBatchNo &&
        widget.selectedItem.batchNoController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Batch No is required for this item"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // // ✅ Serial No validation — count must match accepted qty
    // if (widget.selectedItem.hasSerialNo) {
    //   final serials = _getSerialList(widget.selectedItem);
    //   final acceptedQty = double.tryParse(widget.selectedItem.acceptedQtyController.text) ?? 0.0;
    //
    //   if (serials.isEmpty) {
    //     ScaffoldMessenger.of(context).showSnackBar(
    //       const SnackBar(
    //         content: Text("At least one Serial No is required for this item"),
    //         backgroundColor: Colors.red,
    //       ),
    //     );
    //     return;
    //   }
    //
    //   if (serials.length != acceptedQty.round()) {
    //     ScaffoldMessenger.of(context).showSnackBar(
    //       SnackBar(
    //         content: Text(
    //             "Serial count (${serials.length}) must match Accepted Quantity (${acceptedQty.toStringAsFixed(0)})"),
    //         backgroundColor: Colors.red,
    //       ),
    //     );
    //     return;
    //   }
    // }
    // Serial No validation — accepted
    if (widget.selectedItem.hasSerialNo) {
      final serials = _getSerialListFrom(widget.selectedItem.serialNoController);
      final acceptedQty = double.tryParse(widget.selectedItem.acceptedQtyController.text) ?? 0.0;

      if (serials.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("At least one Serial No is required for this item"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      if (serials.length != acceptedQty.round()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                "Serial count (${serials.length}) must match Accepted Quantity (${acceptedQty.toStringAsFixed(0)})"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

// ✅ Rejected Serial No validation — only enforce match if rejectedQty > 0
    if (widget.selectedItem.hasSerialNo) {
      final rejectedQtyValue = double.tryParse(widget.selectedItem.rejectedQtyController.text) ?? 0.0;
      final rejectedSerials = _getSerialListFrom(widget.selectedItem.rejectedSerialNoController);

      if (rejectedQtyValue > 0 && rejectedSerials.length != rejectedQtyValue.round()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                "Rejected serial count (${rejectedSerials.length}) must match Rejected Quantity (${rejectedQtyValue.toStringAsFixed(0)})"),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
    }

    widget.selectedItem.finalReceivedQty =
        double.tryParse(widget.selectedItem.acceptedQtyController.text) ?? 0.0;

    widget.selectedItem.rejectedQty = rejectedQty;
    widget.selectedItem.wastageQuantity = double.tryParse(widget.selectedItem.wastageQtyController.text) ?? 0.0;
    widget.selectedItem.excessQuantity = double.tryParse(widget.selectedItem.excessQtyController.text) ?? 0.0;

    widget.onSave(widget.selectedItem);

    Navigator.pop(context);
  }
  void _showPackDetailsDialog(item) {
    List<int> existingQuantities = [];
    if (item.itemPackDetails != null && item.itemPackDetails!.isNotEmpty) {
      existingQuantities = item.itemPackDetails!
          .split(',')
          .map((e) => int.tryParse(e.trim()) ?? 0)
          .toList();
    }

    List<TextEditingController> packControllers = existingQuantities.isNotEmpty
        ? existingQuantities.map((qty) => TextEditingController(text: qty.toString())).toList()
        : [TextEditingController()];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: const Text("Enter Pack Quantities", style: TextStyle(fontSize: 16)),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...List.generate(packControllers.length, (index) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: TextFormField(
                          controller: packControllers[index],
                          keyboardType: TextInputType.number,
                          style: const TextStyle(fontSize: 14),
                          decoration: InputDecoration(
                            labelText: "Pack ${index + 1} Quantity",
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        icon: Icon(Icons.add_circle_outline, color: AppColors.primaryColor),
                        tooltip: "Add another pack",
                        onPressed: () {
                          setDialogState(() {
                            packControllers.add(TextEditingController());
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.primaryColor),
                  onPressed: () {
                    final quantities = packControllers
                        .map((c) => int.tryParse(c.text.trim()) ?? 0)
                        .toList();
                    final totalAcceptedQty = quantities.fold(0, (sum, qty) => sum + qty);

                    setState(() {
                      item.acceptedQtyController.text = totalAcceptedQty.toString();
                      item.itemPackDetails = quantities.join(",");
                    });

                    Navigator.of(context).pop();
                  },
                  child: const Text("Save"),
                ),
              ],
            );
          },
        );
      },
    );
  }
  List<String> _getSerialList(PurchaseItem item) {
    final text = item.serialNoController.text.trim();
    if (text.isEmpty) return [];
    return text.split('\n').where((s) => s.trim().isNotEmpty).toList();
  }

  void _addSerial(PurchaseItem item, String serial) {
    _addSerialTo(
      item: item,
      targetController: item.serialNoController,
      inputController: _serialInputController,
      serial: serial,
      isRejected: false,
    );
  }

  void _removeSerial(PurchaseItem item, String serial) {
    _removeSerialFrom(
      item: item,
      targetController: item.serialNoController,
      serial: serial,
      isRejected: false,
    );
  }

  void _addRejectedSerial(PurchaseItem item, String serial) {
    _addSerialTo(
      item: item,
      targetController: item.rejectedSerialNoController,
      inputController: _rejectedSerialInputController,
      serial: serial,
      isRejected: true,
    );
  }

  void _removeRejectedSerial(PurchaseItem item, String serial) {
    _removeSerialFrom(
      item: item,
      targetController: item.rejectedSerialNoController,
      serial: serial,
      isRejected: true,
    );
  }
  List<String> _getSerialListFrom(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return [];
    return text.split('\n').where((s) => s.trim().isNotEmpty).toList();
  }

  void _addSerialTo({
    required PurchaseItem item,
    required TextEditingController targetController,
    required TextEditingController inputController,
    required String serial,
    required bool isRejected,
  }) {
    final trimmed = serial.trim();
    if (trimmed.isEmpty) return;

    final currentList = _getSerialListFrom(targetController);

    if (currentList.contains(trimmed)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("This serial number is already added")),
      );
      return;
    }

    setState(() {
      currentList.add(trimmed);
      targetController.text = currentList.join('\n');
      inputController.clear();

      if (isRejected) {
        item.rejectedQtyController.text = currentList.length.toStringAsFixed(2); // ✅ rejected qty = serial count
      } else {
        item.acceptedQtyController.text = currentList.length.toStringAsFixed(2);
      }
    });
  }

  void _removeSerialFrom({
    required PurchaseItem item,
    required TextEditingController targetController,
    required String serial,
    required bool isRejected,
  }) {
    final currentList = _getSerialListFrom(targetController);
    currentList.remove(serial);

    setState(() {
      targetController.text = currentList.join('\n');

      if (isRejected) {
        item.rejectedQtyController.text = currentList.length.toStringAsFixed(2);
      } else {
        item.acceptedQtyController.text = currentList.length.toStringAsFixed(2);
      }
    });
  }
  @override
  Widget build(BuildContext context) {
    final item = widget.selectedItem;

    return Column(
      children: [
        // Drag handle + header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  "Item Details",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[850]),
                ),
              ),
              IconButton(
                icon: Icon(Icons.close, color: Colors.grey[600]),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: SingleChildScrollView(
            controller: widget.scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: _buildForm(item),
          ),
        ),
      ],
    );
  }

  Widget _buildForm(item) {
    final rejectedQty = double.tryParse(item.rejectedQtyController.text) ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Item header card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.primaryColor.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.inventory_2_outlined, size: 18, color: AppColors.primaryColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.itemName ?? 'Unknown Item',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${item.itemCode ?? 'N/A'} • Ordered: ${item.qty.toStringAsFixed(2)} ${item.uom ?? ''}",
                      style: TextStyle(fontSize: 11.5, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Accepted Quantity + Pack Details
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: TextFormField(
                controller: item.acceptedQtyController,
                focusNode: _acceptedQtyFocusNode,
                readOnly: item.hasSerialNo, // ✅ derived from serial count, not manually typed
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                decoration: _modernFieldDecoration("Accepted Quantity", Icons.check_circle_outline),
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: AppColors.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _showPackDetailsDialog(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  child: Icon(Icons.view_list_outlined, size: 20, color: AppColors.primaryColor),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Rejected Quantity
        TextFormField(
          controller: item.rejectedQtyController,
          focusNode: _rejectedQtyFocusNode,
          readOnly: item.hasSerialNo,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          decoration: _modernFieldDecoration("Rejected Quantity", Icons.cancel_outlined),
          keyboardType: TextInputType.number,
          onChanged: (value) => setState(() {}),
        ),

        // Rejected Warehouse (conditional)
        if (rejectedQty > 0) ...[
          const SizedBox(height: 10),
          Autocomplete<String>(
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
              setState(() => item.rejectedWarehouseController.text = selection);
            },
            fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
              controller.text = item.rejectedWarehouseController.text;
              return TextFormField(
                controller: controller,
                focusNode: focusNode,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                decoration: _modernFieldDecoration("Rejected Warehouse", Icons.warehouse_outlined, suffixIcon: Icons.search),
                onTap: () {
                  controller.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset: controller.text.length,
                  );
                },
                onChanged: (value) => setState(() => item.rejectedWarehouseController.text = value),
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
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (_) => true,
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: options.length,
                        shrinkWrap: true,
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
                ),
              );
            },
          ),
        ],
// ✅ Serial No (conditional) — multi-entry, chip-based
        if (item.hasSerialNo) ...[
          const SizedBox(height: 10),
          _buildSerialInput(
            item: item,
            serialListController: item.serialNoController,
            inputController: _serialInputController,
            title: "Serial Numbers (Accepted)",
            onAdd: _addSerial,
            onRemove: _removeSerial,
          ),
        ],

        const SizedBox(height: 10),

        // // Wastage + Excess side by side
        // Row(
        //   children: [
        //     Expanded(
        //       child: TextFormField(
        //         controller: item.wastageQtyController,
        //         focusNode: _wastageQtyFocusNode,
        //         style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        //         decoration: _modernFieldDecoration("Wastage Qty", Icons.delete_outline),
        //         keyboardType: TextInputType.number,
        //       ),
        //     ),
        //     const SizedBox(width: 10),
        //     Expanded(
        //       child: TextFormField(
        //         controller: item.excessQtyController,
        //         focusNode: _excessQtyFocusNode,
        //         style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        //         decoration: _modernFieldDecoration("Excess Qty", Icons.add_circle_outline),
        //         keyboardType: TextInputType.number,
        //       ),
        //     ),
        //   ],
        // ),

// Batch No (conditional)
        if (item.hasBatchNo) ...[
          const SizedBox(height: 10),
          TextFormField(
            controller: item.batchNoController,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: _modernFieldDecoration("Batch No", Icons.qr_code_2_outlined),
          ),
        ],

// ✅ Rejected Serial Numbers — now shown whenever hasSerialNo, regardless of rejectedQty
        if (item.hasSerialNo) ...[
          const SizedBox(height: 10),
          _buildSerialInput(
            item: item,
            serialListController: item.rejectedSerialNoController,
            inputController: _rejectedSerialInputController,
            title: "Serial Numbers (Rejected)",
            onAdd: _addRejectedSerial,
            onRemove: _removeRejectedSerial,
          ),
        ],
        const SizedBox(height: 22),

        // Save button
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: _saveAndReturn,
            child: const Text(
              "Save",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSerialInput({
    required PurchaseItem item,
    required TextEditingController serialListController,
    required TextEditingController inputController,
    required String title,
    required Function(PurchaseItem, String) onAdd,
    required Function(PurchaseItem, String) onRemove,
  }) {
    final serials = _getSerialListFrom(serialListController);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.confirmation_number_outlined, size: 16, color: Colors.grey[600]),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Colors.grey[700]),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  "${serials.length} added",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: inputController,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: "Scan or enter serial number",
                    hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey[400]),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.primaryColor, width: 1.4),
                    ),
                  ),
                  onFieldSubmitted: (value) => onAdd(item, value),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppColors.primaryColor,
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => onAdd(item, inputController.text),
                  child: const Padding(
                    padding: EdgeInsets.all(11),
                    child: Icon(Icons.add, size: 18, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
          if (serials.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: serials.map((serial) {
                return Chip(
                  label: Text(
                    serial,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  deleteIcon: const Icon(Icons.close, size: 15),
                  onDeleted: () => onRemove(item, serial),
                  backgroundColor: AppColors.primaryColor.withOpacity(0.08),
                  labelPadding: const EdgeInsets.only(left: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
  InputDecoration _modernFieldDecoration(String label, IconData icon, {IconData? suffixIcon}) {
    return InputDecoration(
      isDense: true,
      labelText: label,
      labelStyle: TextStyle(fontSize: 12.5, color: Colors.grey[600]),
      prefixIcon: Icon(icon, size: 18, color: Colors.grey[500]),
      suffixIcon: suffixIcon != null ? Icon(suffixIcon, size: 18, color: Colors.grey[400]) : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      filled: true,
      fillColor: const Color(0xFFF8F9FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.primaryColor, width: 1.4),
      ),
    );
  }

}
