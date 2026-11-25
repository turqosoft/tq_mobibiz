import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:mobibiz/provider/provider.dart';

import '../../../utils/app_colors.dart';
import 'ExecutiveTrackerScreen.dart';

// class ReportScreen extends StatefulWidget {
//   @override
//   State<ReportScreen> createState() => _ReportScreenState();
// }
//
// class _ReportScreenState extends State<ReportScreen> {
//   @override
//
//   void initState() {
//     super.initState();
//     Future.microtask(() {
//       context.read<SalesOrderProvider>().fetchEEMList();
//     });
//   }
class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => ReportScreenState(); // 🆕 public state class
}

class ReportScreenState extends State<ReportScreen> { // 🆕 renamed from _ReportScreenState
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      context.read<SalesOrderProvider>().fetchEEMList();
    });
  }
  void openDateFilter() => _openDateFilter(context);

  String _getDisplayStatus(Map<String, dynamic> eem) {
    final int docstatus = eem["docstatus"] ?? 0;

    if (docstatus == 0) {
      return "Draft";
    }

    if (docstatus == 2) {
      return "Cancelled";
    }

    return eem["expense_claim_status"] ?? "";
  }

  String _formatDate(String? date) {
    if (date == null || date.isEmpty) return "-";

    try {
      final parsedDate = DateTime.parse(date);
      return DateFormat('dd-MM-yyyy').format(parsedDate);
    } catch (e) {
      return date; // fallback if parsing fails
    }
  }
  final cardColors = [
    const Color.fromARGB(255, 205, 227, 225),
    const Color.fromARGB(255, 205, 213, 221),
  ];

  Color _statusColor(String status) {
    switch (status) {
      case "Not Created":
        return Colors.grey;

      case "Processing":
        return Colors.blue;

      case "Submitted":
        return Colors.indigo;

      case "Approved":
        return Colors.green;

      case "Draft":
        return Colors.orange;

      case "Paid":
        return Colors.teal;

      case "Rejected":
        return Colors.red;

      case "Cancelled":
        return Colors.brown;

      default:
        return Colors.black;
    }
  }
  Future<void> _openDateFilter(BuildContext context) async {
    final provider = context.read<SalesOrderProvider>();

    DateTime tempFrom = provider.fromDate;
    DateTime tempTo = provider.toDate;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true, // important for small screens
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Filter by Date",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                ListTile(
                  title: const Text("From Date"),
                  subtitle: Text(
                    _formatDate(DateFormat('yyyy-MM-dd').format(tempFrom)),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: tempFrom,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) tempFrom = picked;
                  },
                ),

                ListTile(
                  title: const Text("To Date"),
                  subtitle: Text(
                    _formatDate(DateFormat('yyyy-MM-dd').format(tempTo)),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: tempTo,
                      firstDate: tempFrom,
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) tempTo = picked;
                  },
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      provider.fetchEEMList(
                        from: tempFrom,
                        to: tempTo,
                      );
                      Navigator.pop(context);
                    },
                    child: const Text("Apply Filter"),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

  }
  bool _isDialogOpening = false;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // // Summary card — unchanged
        // if (!provider.isLoadingEEM && provider.eemList.isNotEmpty)
        //   Padding(
        //     padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        //     child: Container(
        //       padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        //       decoration: BoxDecoration(
        //         color: Colors.grey.shade100,
        //         borderRadius: BorderRadius.circular(12),
        //         border: Border.all(color: Colors.grey.shade300),
        //       ),
        //       child: Row(
        //         children: [
        //           Expanded(
        //             child: _SummaryItem(
        //               icon: Icons.receipt_long,
        //               label: "Reports",
        //               value: provider.eemTotalCount.toString(),
        //             ),
        //           ),
        //           VerticalDivider(width: 1, color: Colors.grey.shade300, indent: 4, endIndent: 4),
        //           Expanded(
        //             child: _SummaryItem(
        //               icon: Icons.route,
        //               label: "Distance",
        //               value: "${provider.eemTotalDistance.toStringAsFixed(1)} km",
        //             ),
        //           ),
        //           VerticalDivider(width: 1, color: Colors.grey.shade300, indent: 4, endIndent: 4),
        //           Expanded(
        //             child: _SummaryItem(
        //               icon: Icons.currency_rupee,
        //               label: "Expenses",
        //               value: "₹${provider.eemTotalExpense.toStringAsFixed(0)}",
        //             ),
        //           ),
        //         ],
        //       ),
        //     ),
        //   ),
        // Summary card
        if (!provider.isLoadingEEM && provider.eemList.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryItem(
                      icon: Icons.location_on,               // 🆕 site visits
                      label: "Site Visits",
                      value: provider.eemTotalSiteVisits.toString(),
                    ),
                  ),
                  VerticalDivider(width: 1, color: Colors.grey.shade300, indent: 4, endIndent: 4),
                  Expanded(
                    child: _SummaryItem(
                      icon: Icons.route,
                      label: "Distance",
                      value: "${provider.eemTotalDistance.toStringAsFixed(2)} km", // 🆕 2 decimals instead of 1
                    ),
                  ),
                  VerticalDivider(width: 1, color: Colors.grey.shade300, indent: 4, endIndent: 4),
                  Expanded(
                    child: _SummaryItem(
                      icon: Icons.currency_rupee,
                      label: "Expenses",
                      value: "₹${provider.eemTotalExpense.toStringAsFixed(0)}",
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Count + applied date range — unchanged from before
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Text(
              "${provider.eemTotalCount} report${provider.eemTotalCount == 1 ? '' : 's'} • "
                  "${DateFormat('dd MMM').format(provider.fromDate)} - ${DateFormat('dd MMM yyyy').format(provider.toDate)}",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
        ],
        // Content area
        Expanded(
          child: Builder(
            builder: (_) {
              if (provider.isLoadingEEM) {
                return const Center(child: CircularProgressIndicator());
              }

              // 🆕 Wrap both the empty state and the list in RefreshIndicator so
              // pull-to-refresh works even when the list is currently empty.
              if (provider.eemList.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () => context.read<SalesOrderProvider>().fetchEEMList(),
                  child: ListView(
                    // 🆕 Physics + a full-height child so the pull gesture
                    // registers even with no content to scroll.
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.6,
                        child: const Center(
                          child: Text(
                            "No Expense Reports Found",
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () => context.read<SalesOrderProvider>().fetchEEMList(), // 🆕
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(), // 🆕
                  padding: const EdgeInsets.all(12),
                  itemCount: provider.eemList.length,
                  itemBuilder: (context, index) {
                    final eem = provider.eemList[index];
                    final status = _getDisplayStatus(eem);

                    return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          if (_isDialogOpening) return; // ← block duplicate taps
                          _isDialogOpening = true;

                          try {
                            await provider.fetchEEMDetails(eem["name"]);
                            if (mounted) _showEEMDetailsDialog(context);
                          } finally {
                            _isDialogOpening = false;
                          }
                        },
                        child: Card(
                          color: cardColors[index % cardColors.length],
                          elevation: 1.5,
                          margin: const EdgeInsets.only(bottom: 8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Top row: Name + Status
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        eem["name"],
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      status,
                                      style: TextStyle(
                                        color: _statusColor(status),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 6),

                                // Employee
                                Text(
                                  eem["employee_name"],
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),

                                const SizedBox(height: 6),

                                // Date + Amount
                                Row(
                                  children: [
                                    Text(
                                      _formatDate(eem["date"]),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      "₹ ${eem["total_expense"]}",
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ));
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _siteVisitTitle(Map? site) {
    final customer = site?["customer"]?.toString().trim();
    final remarks = site?["remarks"]?.toString().trim();

    final isCustomerValid =
        customer != null &&
            customer.isNotEmpty &&
            customer.toLowerCase() != "unknown" &&
            customer.toLowerCase() != "unknown customer";

    if (isCustomerValid) {
      return customer;
    }

    if (remarks != null && remarks.isNotEmpty) {
      return remarks;
    }

    return "Site Visit";
  }

  void _showEEMDetailsDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) {
        return Consumer<SalesOrderProvider>(
          builder: (_, provider, __) {
            if (provider.isLoadingEEMDetails) {
              return const AlertDialog(
                content: SizedBox(
                  height: 80,
                  child: Center(child: CircularProgressIndicator()),
                ),
              );
            }

            final data = provider.eemDetails;
            if (data == null) {
              return const AlertDialog(
                content: Text("Failed to load details"),
              );
            }
            final int docStatus = data["docstatus"] is int
                ? data["docstatus"]
                : int.tryParse(data["docstatus"]?.toString() ?? "1") ?? 1;

            final bool canEdit = docStatus == 0;

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),

              title: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// TITLE + NAME
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          "Expense Details",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          data["name"]?.toString() ?? "-",
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  /// EDIT ICON (Draft only)
                  if (canEdit)
                    IconButton(
                      tooltip: "Edit Expense",
                      icon: const Icon(Icons.edit, size: 20),
                      onPressed: () {
                        Navigator.pop(context); // close dialog first

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ExecutiveTrackerScreen(
                              eemData: data,
                              isEditMode: true,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),

              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      /// SUMMARY CARD
                      _summaryCard(data),

                      const SizedBox(height: 12),

                      /// BASIC INFO
                      _infoTile("Date", _formatDate(data["date"])),
                      _infoTile("Start Time", data["start_time"]),
                      _infoTile("End Time", data["end_time"]),
                      _infoTile(
                        "Distance",
                        data["total_distance"] != null
                            ? "${data["total_distance"]} km"
                            : "-",
                      ),

                      const Divider(),

                      /// EXPENSE BREAKDOWN
                      ExpansionTile(
                        title: const Text(
                          "Expense Breakdown",
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        childrenPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        children: (data["employee_expense_tracking"] is List &&
                            data["employee_expense_tracking"].isNotEmpty)
                            ? (data["employee_expense_tracking"] as List)
                            .map<Widget>(
                              (e) => _compactRow(
                            e?["expense_type"] ?? "Unknown",
                            e?["amount"] != null
                                ? "₹ ${e["amount"]}"
                                : "-",
                          ),
                        )
                            .toList()
                            : [
                          const Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Text(
                              "No expense breakdown available",
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        ],
                      ),

                      /// SITE VISITS
                      ExpansionTile(
                        title: const Text(
                          "Site Visits",
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        childrenPadding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        children: (data["employee_site_tracking"] is List &&
                            data["employee_site_tracking"].isNotEmpty)
                            ? (data["employee_site_tracking"] as List).map<Widget>((s) {
                          final customer = s?["customer"]?.toString().trim();

                          final isCustomerValid =
                              customer != null &&
                                  customer.isNotEmpty &&
                                  customer.toLowerCase() != "unknown" &&
                                  customer.toLowerCase() != "unknown customer";

                          return Card(
                            elevation: 0,
                            margin: const EdgeInsets.only(bottom: 8),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  /// TITLE: Customer OR Remarks
                                  Text(
                                    _siteVisitTitle(s),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                  const SizedBox(height: 4),

                                  _compactRow(
                                    "Distance",
                                    s?["distance_travelled"] != null
                                        ? "${s["distance_travelled"]} km"
                                        : "-",
                                  ),
                                  _compactRow(
                                    "Actual",
                                    s?["actual_distance"] != null
                                        ? "${s["actual_distance"]} km"
                                        : "-",
                                  ),
                                  _compactRow(
                                    "Time",
                                    s?["checkin_time"] != null
                                        ? "${s["checkin_time"]} "
                                        : "-",
                                  ),

                                  /// Show remarks only if customer is valid
                                  if (isCustomerValid && (s?["remarks"] ?? "").isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        s["remarks"],
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        }).toList()
                            : const [
                          Padding(
                            padding: EdgeInsets.all(8.0),
                            child: Text(
                              "No site visits available",
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        ],
                      ),

                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Close"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _summaryCard(Map data) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Vehicle type badge ──────────────────────────
            if ((data["vehicle_type"] ?? "").toString().isNotEmpty) ...[
              Row(
                children: [
                  Icon(
                    _vehicleIcon(data["vehicle_type"]?.toString() ?? ""),
                    size: 14,
                    color: AppColors.primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    data["vehicle_type"]?.toString() ?? "",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, thickness: 0.6),
              const SizedBox(height: 8),
            ],

            const Text(
              "Total Expense",
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              data["total_expense"] != null
                  ? "₹ ${data["total_expense"]}"
                  : "-",
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            _compactRow(
              "Travel",
              data["total_travel_expense"] != null
                  ? "₹ ${data["total_travel_expense"]}"
                  : "-",
            ),
            _compactRow(
              "Other",
              data["total_other_expenses"] != null
                  ? "₹ ${data["total_other_expenses"]}"
                  : "-",
            ),
          ],
        ),
      ),
    );
  }

// ── Helper to pick icon based on vehicle type ─────────────────────────
  IconData _vehicleIcon(String vehicleType) {
    switch (vehicleType) {
      case "Two Wheeler":
        return Icons.two_wheeler;
      case "Four Wheeler":
        return Icons.directions_car;
      default:
        return Icons.directions_car_outlined;
    }
  }
  Widget _infoTile(String title, String? value) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(color: Colors.grey)),
      trailing: Text(value ?? "-", style: const TextStyle(fontWeight: FontWeight.w500)),
    );
  }

  Widget _compactRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

}
class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade700),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}