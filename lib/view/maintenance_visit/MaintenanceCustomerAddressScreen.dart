import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../provider/provider.dart';
import '../../utils/common/common_widgets.dart';
import 'CreateMaintenanceVisitScreen.dart';
// import your CommonAppBar, SalesOrderProvider

class MaintenanceCustomerAddressScreen extends StatefulWidget {
  final String taskName;

  const MaintenanceCustomerAddressScreen({
    super.key,
    required this.taskName,
  });

  @override
  State<MaintenanceCustomerAddressScreen> createState() =>
      _MaintenanceCustomerAddressScreenState();
}

class _MaintenanceCustomerAddressScreenState
    extends State<MaintenanceCustomerAddressScreen> {
  final _addressController = TextEditingController();
  final _contactController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Clear any stale data left over from a previously viewed task
      // before starting the fetch for this screen's task.
      final provider = context.read<SalesOrderProvider>();
      provider.clearMaintenanceScheduleTaskAddressDetails();

      await provider.fetchMaintenanceScheduleTaskAddressDetails(widget.taskName);

      if (!mounted) return;
      final details = provider.maintenanceScheduleTaskAddressDetails;
      if (details != null) {
        _addressController.text =
            details['customer_current_address']?.toString() ?? '';
        _contactController.text = details['contact']?.toString() ?? '';
      }
    });
  }

  @override
  void dispose() {
    _addressController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();

    final provider = context.read<SalesOrderProvider>();
    final success = await provider.updateMaintenanceScheduleTaskAddressDetails(
      taskName: widget.taskName,
      customerCurrentAddress: _addressController.text.trim(),
      contact: _contactController.text.trim(),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(success
            ? "Address updated successfully"
            : "Failed to update address"),
        backgroundColor: success ? Colors.green : Colors.red,
      ),
    );

  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();
    final details = provider.maintenanceScheduleTaskAddressDetails;

    final isFullyCompleted = details?['completion_status'] == 'Fully Completed';

    return Scaffold(
      appBar: CommonAppBar(
        title: "Customer Address",
        actions: provider.isLoadingMaintenanceScheduleTaskAddress || isFullyCompleted
            ? null
            : IconButton(
          icon: const Icon(Icons.build_circle_outlined, color: Colors.white),
          tooltip: "Create Maintenance Visit",
          onPressed: () async {
            final result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CreateMaintenanceVisitScreen(
                  taskName: widget.taskName,
                ),
              ),
            );

            if (result == true && mounted) {
              Navigator.pop(context, true);
            }
          },
        ),
      ),
      body: provider.isLoadingMaintenanceScheduleTaskAddress
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewPadding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              details?['customer']?.toString() ?? widget.taskName,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.taskName,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 20),

            // New read-only fields
            _readOnlyField("Billing Address",
                details?['customer_billing_address']?.toString() ?? ''),
            _readOnlyField("Email", details?['email']?.toString() ?? ''),

            const Text("Current Address",
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextField(
              controller: _addressController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: "Enter customer address",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text("Contact", style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextField(
              controller: _contactController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: "Enter contact number",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: provider.isUpdatingMaintenanceScheduleTaskAddress
                    ? null
                    : _handleSave,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: provider.isUpdatingMaintenanceScheduleTaskAddress
                    ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
                    : const Text("Save"),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _readOnlyField(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              value.isEmpty ? '--' : value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}