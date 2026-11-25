// import 'package:flutter/material.dart';
// import 'package:intl/intl.dart';
// import 'package:provider/provider.dart';
//
// import '../../provider/provider.dart';
// import '../../utils/common/common_widgets.dart';
// // import your CommonAppBar, SalesOrderProvider
//
// class CreateMaintenanceVisitScreen extends StatefulWidget {
//   final String taskName;
//
//   const CreateMaintenanceVisitScreen({
//     super.key,
//     required this.taskName,
//   });
//
//   @override
//   State<CreateMaintenanceVisitScreen> createState() =>
//       _CreateMaintenanceVisitScreenState();
// }
//
// class _PurposeRowControllers {
//   final workDoneController = TextEditingController();
//   final serialNoController = TextEditingController();
//   Map<String, dynamic>? selectedServicePerson;
//
//   void dispose() {
//     workDoneController.dispose();
//     serialNoController.dispose();
//   }
// }
//
// class _CreateMaintenanceVisitScreenState
//     extends State<CreateMaintenanceVisitScreen> {
//   String? _completionStatus;
//   List<Map<String, dynamic>> _purposes = [];
//   final List<_PurposeRowControllers> _rowControllers = [];
//   final _customerFeedbackController = TextEditingController();
//
//   final List<String> completionStatusOptions = [
//     'Partially Completed',
//     'Fully Completed',
//   ];
//
//   @override
//   void initState() {
//     super.initState();
//     WidgetsBinding.instance.addPostFrameCallback((_) async {
//       final provider = context.read<SalesOrderProvider>();
//       provider.clearMappedMaintenanceVisit();
//
//       await provider.fetchMappedMaintenanceVisit(widget.taskName);
//
//       if (!mounted) return;
//       final data = provider.mappedMaintenanceVisit;
//       if (data != null) {
//         setState(() {
//           final fetchedStatus = data['completion_status']?.toString();
//           _completionStatus = completionStatusOptions.contains(fetchedStatus)
//               ? fetchedStatus
//               : null;
//
//           _customerFeedbackController.text =
//               data['customer_feedback']?.toString() ?? '';
//
//           _purposes = List<Map<String, dynamic>>.from(data['purposes'] ?? []);
//           for (var p in _purposes) {
//             final row = _PurposeRowControllers();
//             row.serialNoController.text = p['serial_no']?.toString() ?? '';
//             if (p['service_person'] != null) {
//               row.selectedServicePerson = {
//                 'value': p['service_person'],
//                 'description': p['service_person'],
//               };
//             }
//             _rowControllers.add(row);
//           }
//         });
//       }
//     });
//   }
//
//   @override
//   void dispose() {
//     for (final row in _rowControllers) {
//       row.dispose();
//     }
//     _customerFeedbackController.dispose();
//     super.dispose();
//   }
//
//   String _formatDate(String? dateStr) {
//     if (dateStr == null || dateStr.isEmpty) return '--';
//     try {
//       final date = DateTime.parse(dateStr);
//       return DateFormat('dd MMM yyyy').format(date);
//     } catch (_) {
//       return dateStr;
//     }
//   }
//
//   Future<void> _pickServicePerson(int index) async {
//     final provider = context.read<SalesOrderProvider>();
//     final controller = TextEditingController();
//     List<Map<String, dynamic>> results = [];
//
//     await showModalBottomSheet(
//       context: context,
//       isScrollControlled: true,
//       shape: const RoundedRectangleBorder(
//         borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
//       ),
//       builder: (_) {
//         return StatefulBuilder(
//           builder: (context, setModalState) {
//             return Padding(
//               padding: EdgeInsets.only(
//                 left: 16,
//                 right: 16,
//                 top: 16,
//                 bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
//               ),
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   const Text("Select Service Person",
//                       style: TextStyle(
//                           fontSize: 16, fontWeight: FontWeight.bold)),
//                   const SizedBox(height: 12),
//                   TextField(
//                     controller: controller,
//                     autofocus: true,
//                     decoration: InputDecoration(
//                       hintText: "Search service person...",
//                       prefixIcon: const Icon(Icons.search),
//                       border: OutlineInputBorder(
//                         borderRadius: BorderRadius.circular(10),
//                       ),
//                     ),
//                     onChanged: (val) async {
//                       final res = await provider.searchServicePerson(val);
//                       setModalState(() => results = res);
//                     },
//                   ),
//                   const SizedBox(height: 12),
//                   ConstrainedBox(
//                     constraints: const BoxConstraints(maxHeight: 300),
//                     child: results.isEmpty
//                         ? const Padding(
//                       padding: EdgeInsets.symmetric(vertical: 20),
//                       child: Text("Type to search"),
//                     )
//                         : ListView.builder(
//                       shrinkWrap: true,
//                       itemCount: results.length,
//                       itemBuilder: (context, i) {
//                         final item = results[i];
//                         return ListTile(
//                           title: Text(item['value']?.toString() ?? ''),
//                           subtitle: item['description'] != null
//                               ? Text(item['description'].toString())
//                               : null,
//                           onTap: () {
//                             setState(() {
//                               _rowControllers[index]
//                                   .selectedServicePerson = item;
//                             });
//                             Navigator.pop(context);
//                           },
//                         );
//                       },
//                     ),
//                   ),
//                 ],
//               ),
//             );
//           },
//         );
//       },
//     );
//   }
//
//   Future<void> _handleSubmit() async {
//     final provider = context.read<SalesOrderProvider>();
//     final data = provider.mappedMaintenanceVisit;
//     if (data == null) return;
//
//     // Completion Status - mandatory
//     if (_completionStatus == null) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text("Please select completion status")),
//       );
//       return;
//     }
//
//     // Service Person and Work Done - mandatory for every purpose row
//     for (int i = 0; i < _rowControllers.length; i++) {
//       final row = _rowControllers[i];
//       final itemLabel = _purposes[i]['item_code']?.toString() ?? 'Item ${i + 1}';
//
//       if (row.selectedServicePerson == null) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text("Please select service person for $itemLabel")),
//         );
//         return;
//       }
//
//       if (row.workDoneController.text.trim().isEmpty) {
//         ScaffoldMessenger.of(context).showSnackBar(
//           SnackBar(content: Text("Please enter work done for $itemLabel")),
//         );
//         return;
//       }
//     }
//
//     final purposesPayload = <Map<String, dynamic>>[];
//     for (int i = 0; i < _purposes.length; i++) {
//       final original = _purposes[i];
//       final row = _rowControllers[i];
//       purposesPayload.add({
//         'item_code': original['item_code'],
//         'item_name': original['item_name'],
//         'prevdoc_doctype': original['prevdoc_doctype'],
//         'prevdoc_docname': original['prevdoc_docname'],
//         'maintenance_schedule_detail': original['maintenance_schedule_detail'],
//         'service_engineer': original['service_engineer'],
//         'service_person': row.selectedServicePerson?['value'],
//         'serial_no': row.serialNoController.text.trim(),
//         'work_done': row.workDoneController.text.trim(),
//       });
//     }
//
//     final payload = {
//       'doctype': 'Maintenance Visit',
//       'customer': data['customer'],
//       'mntc_date': data['mntc_date'],
//       'maintenance_schedule': data['maintenance_schedule'],
//       'maintenance_schedule_detail': data['maintenance_schedule_detail'],
//       'maintenance_schedule_task': data['maintenance_schedule_task'],
//       'completion_status': _completionStatus,
//       'maintenance_type': data['maintenance_type'],
//       'company': data['company'],
//       'customer_address': data['customer_address'],
//       'status': data['status'] ?? 'Draft',
//       'customer_feedback': _customerFeedbackController.text.trim(),
//       'purposes': purposesPayload,
//     };
//
//     final result = await provider.createMaintenanceVisit(payload);
//
//     if (!mounted) return;
//
//     if (result != null) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text("Maintenance Visit created successfully"),
//           backgroundColor: Colors.green,
//         ),
//       );
//       Navigator.pop(context, true);
//     } else {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text("Failed to create Maintenance Visit"),
//           backgroundColor: Colors.red,
//         ),
//       );
//     }
//   }
//
//   Widget _readOnlyField(String label, String value) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 14),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(label,
//               style: const TextStyle(
//                   fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//           const SizedBox(height: 4),
//           Text(value.isEmpty ? '--' : value,
//               style: const TextStyle(fontSize: 14)),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildPurposeCard(int index) {
//     final purpose = _purposes[index];
//     final row = _rowControllers[index];
//
//     return Card(
//       margin: const EdgeInsets.symmetric(vertical: 6),
//       shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
//       child: Padding(
//         padding: const EdgeInsets.all(12),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             _readOnlyField("Item Code", purpose['item_code']?.toString() ?? ''),
//             _readOnlyField("Item Name", purpose['item_name']?.toString() ?? ''),
//             _readOnlyField(
//                 "Service Engineer", purpose['service_engineer']?.toString() ?? ''),
//
//             // Service Person - selectable
//             const Text("Service Person",
//                 style: TextStyle(
//                     fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//             const SizedBox(height: 4),
//             InkWell(
//               onTap: () => _pickServicePerson(index),
//               child: Container(
//                 padding:
//                 const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
//                 decoration: BoxDecoration(
//                   border: Border.all(color: Colors.grey.shade400),
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 child: Row(
//                   children: [
//                     Expanded(
//                       child: Text(
//                         row.selectedServicePerson?['value']?.toString() ??
//                             "Select service person",
//                         style: TextStyle(
//                           color: row.selectedServicePerson == null
//                               ? Colors.grey
//                               : Colors.black,
//                         ),
//                       ),
//                     ),
//                     const Icon(Icons.arrow_drop_down),
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 14),
//
//             // Serial No
//             const Text("Serial No",
//                 style: TextStyle(
//                     fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//             const SizedBox(height: 4),
//             TextField(
//               controller: row.serialNoController,
//               decoration: InputDecoration(
//                 hintText: "Enter serial number",
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 contentPadding:
//                 const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//               ),
//             ),
//             const SizedBox(height: 14),
//
//             // Work Done
//             const Text("Work Done",
//                 style: TextStyle(
//                     fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//             const SizedBox(height: 4),
//             TextField(
//               controller: row.workDoneController,
//               maxLines: 3,
//               decoration: InputDecoration(
//                 hintText: "Describe work done",
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 contentPadding:
//                 const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final provider = context.watch<SalesOrderProvider>();
//     final data = provider.mappedMaintenanceVisit;
//
//     return Scaffold(
//       appBar: CommonAppBar(
//         title: "Create Maintenance Visit",
//         actions: provider.isCreatingMaintenanceVisit
//             ? const Padding(
//           padding: EdgeInsets.all(14),
//           child: SizedBox(
//             height: 18,
//             width: 18,
//             child: CircularProgressIndicator(
//               color: Colors.white,
//               strokeWidth: 2,
//             ),
//           ),
//         )
//             : IconButton(
//           icon: const Icon(Icons.check_circle_outline, color: Colors.white),
//           tooltip: "Submit Maintenance Visit",
//           onPressed: data == null ? null : _handleSubmit,
//         ),
//       ),
//       body: provider.isLoadingMappedMaintenanceVisit || data == null
//           ? const Center(child: CircularProgressIndicator())
//           : SingleChildScrollView(
//         padding: const EdgeInsets.all(16),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             _readOnlyField("Maintenance Date", _formatDate(data['mntc_date'])),
//             _readOnlyField("Customer", data['customer']?.toString() ?? ''),
//             _readOnlyField(
//                 "Maintenance Schedule", data['maintenance_schedule']?.toString() ?? ''),
//             _readOnlyField("Maintenance Schedule Task",
//                 data['maintenance_schedule_task']?.toString() ?? ''),
//             _readOnlyField(
//                 "Maintenance Type", data['maintenance_type']?.toString() ?? ''),
//             _readOnlyField("Status", data['status']?.toString() ?? ''),
//             _readOnlyField("Company", data['company']?.toString() ?? ''),
//
//             const Text("Completion Status",
//                 style: TextStyle(
//                     fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//             const SizedBox(height: 4),
//             DropdownButtonFormField<String>(
//               value: _completionStatus,
//               decoration: InputDecoration(
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 contentPadding:
//                 const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//               ),
//               items: completionStatusOptions
//                   .map((s) => DropdownMenuItem(value: s, child: Text(s)))
//                   .toList(),
//               onChanged: (val) => setState(() => _completionStatus = val),
//             ),
//             const SizedBox(height: 20),
//
//             const Text("Purposes",
//                 style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
//             const SizedBox(height: 6),
//             ...List.generate(_purposes.length, (i) => _buildPurposeCard(i)),
//
//             const SizedBox(height: 20),
//             const Text("Customer Feedback",
//                 style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.black54)),
//             const SizedBox(height: 4),
//             TextField(
//               controller: _customerFeedbackController,
//               maxLines: 2,
//               decoration: InputDecoration(
//                 hintText: "Enter customer feedback",
//                 border: OutlineInputBorder(
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
//               ),
//             ),
//             const SizedBox(height: 24),
//           ],
//         ),
//       ),
//     );
//   }
// }
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../provider/provider.dart';
import '../../utils/common/common_widgets.dart';
// import your CommonAppBar, SalesOrderProvider

class CreateMaintenanceVisitScreen extends StatefulWidget {
  final String taskName;

  const CreateMaintenanceVisitScreen({
    super.key,
    required this.taskName,
  });

  @override
  State<CreateMaintenanceVisitScreen> createState() =>
      _CreateMaintenanceVisitScreenState();
}

class _PurposeRowControllers {
  final workDoneController = TextEditingController();
  final serialNoController = TextEditingController();
  Map<String, dynamic>? selectedServicePerson;

  void dispose() {
    workDoneController.dispose();
    serialNoController.dispose();
  }
}

class _CreateMaintenanceVisitScreenState
    extends State<CreateMaintenanceVisitScreen> {
  String? _completionStatus;
  List<Map<String, dynamic>> _purposes = [];
  final List<_PurposeRowControllers> _rowControllers = [];
  final _customerFeedbackController = TextEditingController();
  String? _lastEnteredConfirmationCode;
  Map<String, dynamic>? _insertedVisit; // set after Save succeeds
  bool _requiresConfirmation = false;    // result of the setting check
  bool _isSubmitting = false;
  final List<String> completionStatusOptions = [
    'Partially Completed',
    'Fully Completed',
  ];
  bool isVerifying = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = context.read<SalesOrderProvider>();
      provider.clearMappedMaintenanceVisit();

      await provider.fetchMappedMaintenanceVisit(widget.taskName);

      if (!mounted) return;
      final data = provider.mappedMaintenanceVisit;
      if (data != null) {
        setState(() {
          final fetchedStatus = data['completion_status']?.toString();
          _completionStatus = completionStatusOptions.contains(fetchedStatus)
              ? fetchedStatus
              : null;

          _customerFeedbackController.text =
              data['customer_feedback']?.toString() ?? '';

          _purposes = List<Map<String, dynamic>>.from(data['purposes'] ?? []);
          for (var p in _purposes) {
            final row = _PurposeRowControllers();
            row.serialNoController.text = p['serial_no']?.toString() ?? '';
            if (p['service_person'] != null) {
              row.selectedServicePerson = {
                'value': p['service_person'],
                'description': p['service_person'],
              };
            }
            _rowControllers.add(row);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    for (final row in _rowControllers) {
      row.dispose();
    }
    _customerFeedbackController.dispose();
    super.dispose();
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '--';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('dd MMM yyyy').format(date);
    } catch (_) {
      return dateStr;
    }
  }

  Future<void> _pickServicePerson(int index) async {
    final provider = context.read<SalesOrderProvider>();
    final controller = TextEditingController();
    List<Map<String, dynamic>> results = [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: 16 +
                    MediaQuery.of(context).viewInsets.bottom +
                    MediaQuery.of(context).viewPadding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Select Service Person",
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: "Search service person...",
                      prefixIcon: const Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onChanged: (val) async {
                      final res = await provider.searchServicePerson(val);
                      setModalState(() => results = res);
                    },
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: results.isEmpty
                        ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text("Type to search",
                          style: TextStyle(color: Colors.grey)),
                    )
                        : ListView.builder(
                      shrinkWrap: true,
                      itemCount: results.length,
                      itemBuilder: (context, i) {
                        final item = results[i];
                        return ListTile(
                          dense: true,
                          title: Text(item['value']?.toString() ?? ''),
                          subtitle: item['description'] != null
                              ? Text(item['description'].toString())
                              : null,
                          onTap: () {
                            setState(() {
                              _rowControllers[index]
                                  .selectedServicePerson = item;
                            });
                            Navigator.pop(context);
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

  // Future<void> _handleSubmit() async {
  //   final provider = context.read<SalesOrderProvider>();
  //   final data = provider.mappedMaintenanceVisit;
  //   if (data == null) return;
  //
  //   if (_completionStatus == null) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(content: Text("Please select completion status")),
  //     );
  //     return;
  //   }
  //
  //   for (int i = 0; i < _rowControllers.length; i++) {
  //     final row = _rowControllers[i];
  //     final itemLabel = _purposes[i]['item_code']?.toString() ?? 'Item ${i + 1}';
  //
  //     if (row.selectedServicePerson == null) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text("Please select service person for $itemLabel")),
  //       );
  //       return;
  //     }
  //
  //     if (row.workDoneController.text.trim().isEmpty) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text("Please enter work done for $itemLabel")),
  //       );
  //       return;
  //     }
  //   }
  //
  //   final purposesPayload = <Map<String, dynamic>>[];
  //   for (int i = 0; i < _purposes.length; i++) {
  //     final original = _purposes[i];
  //     final row = _rowControllers[i];
  //     purposesPayload.add({
  //       'item_code': original['item_code'],
  //       'item_name': original['item_name'],
  //       'prevdoc_doctype': original['prevdoc_doctype'],
  //       'prevdoc_docname': original['prevdoc_docname'],
  //       'maintenance_schedule_detail': original['maintenance_schedule_detail'],
  //       'service_engineer': original['service_engineer'],
  //       'service_person': row.selectedServicePerson?['value'],
  //       'serial_no': row.serialNoController.text.trim(),
  //       'work_done': row.workDoneController.text.trim(),
  //     });
  //   }
  //
  //   final payload = {
  //     'doctype': 'Maintenance Visit',
  //     'customer': data['customer'],
  //     'mntc_date': data['mntc_date'],
  //     'maintenance_schedule': data['maintenance_schedule'],
  //     'maintenance_schedule_detail': data['maintenance_schedule_detail'],
  //     'maintenance_schedule_task': data['maintenance_schedule_task'],
  //     'completion_status': _completionStatus,
  //     'maintenance_type': data['maintenance_type'],
  //     'company': data['company'],
  //     'customer_address': data['customer_address'],
  //     'status': data['status'] ?? 'Draft',
  //     'customer_feedback': _customerFeedbackController.text.trim(),
  //     'purposes': purposesPayload,
  //   };
  //
  //   // Check CRM Support Settings before deciding draft vs submit
  //   final requiresCustomerConfirmation =
  //   await provider.isCustomerConfirmationForVisitEnabled();
  //
  //   final result = await provider.createMaintenanceVisit(
  //     payload,
  //     submitAfterInsert: !requiresCustomerConfirmation,
  //   );
  //
  //   if (!mounted) return;
  //
  //   if (result != null) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(requiresCustomerConfirmation
  //             ? "Maintenance Visit saved as draft — pending customer confirmation"
  //             : "Maintenance Visit created successfully"),
  //         backgroundColor: Colors.green,
  //       ),
  //     );
  //     Navigator.pop(context, true);
  //   } else {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       const SnackBar(
  //         content: Text("Failed to create Maintenance Visit"),
  //         backgroundColor: Colors.red,
  //       ),
  //     );
  //   }
  // }
  Future<void> _handleSave() async {
    final provider = context.read<SalesOrderProvider>();
    final data = provider.mappedMaintenanceVisit;
    if (data == null) return;

    if (_completionStatus == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select completion status")),
      );
      return;
    }

    for (int i = 0; i < _rowControllers.length; i++) {
      final row = _rowControllers[i];
      final itemLabel = _purposes[i]['item_code']?.toString() ?? 'Item ${i + 1}';

      if (row.selectedServicePerson == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Please select service person for $itemLabel")),
        );
        return;
      }

      if (row.workDoneController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Please enter work done for $itemLabel")),
        );
        return;
      }
    }

    final purposesPayload = <Map<String, dynamic>>[];
    for (int i = 0; i < _purposes.length; i++) {
      final original = _purposes[i];
      final row = _rowControllers[i];
      purposesPayload.add({
        'item_code': original['item_code'],
        'item_name': original['item_name'],
        'prevdoc_doctype': original['prevdoc_doctype'],
        'prevdoc_docname': original['prevdoc_docname'],
        'maintenance_schedule_detail': original['maintenance_schedule_detail'],
        'service_engineer': original['service_engineer'],
        'service_person': row.selectedServicePerson?['value'],
        'serial_no': row.serialNoController.text.trim(),
        'work_done': row.workDoneController.text.trim(),
      });
    }

    final payload = {
      'doctype': 'CRM Maintenance Visit',
      'customer': data['customer'],
      'mntc_date': data['mntc_date'],
      'maintenance_schedule': data['maintenance_schedule'],
      'maintenance_schedule_detail': data['maintenance_schedule_detail'],
      'maintenance_schedule_task': data['maintenance_schedule_task'],
      'completion_status': _completionStatus,
      'maintenance_type': data['maintenance_type'],
      'company': data['company'],
      'customer_address': data['customer_address'],
      'status': data['status'] ?? 'Draft',
      'customer_feedback': _customerFeedbackController.text.trim(),
      'purposes': purposesPayload,
    };

    final inserted = await provider.createMaintenanceVisit(payload);

    if (!mounted) return;

    if (inserted == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to create Maintenance Visit"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final requiresConfirmation =
    await provider.isCustomerConfirmationForVisitEnabled();

    if (!mounted) return;

    if (!requiresConfirmation) {
      // No confirmation needed — submit right away
      final result = await provider.submitMaintenanceVisit(inserted);
      if (!mounted) return;

      final success = result['success'] == true;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? "Maintenance Visit created successfully"
              : (result['error']?.toString() ??
              "Visit saved as draft but submit failed")),
          backgroundColor: success ? Colors.green : Colors.orange,
        ),
      );
      Navigator.pop(context, true);
      return;
    }

    // Confirmation required — keep the draft, show the Generate Code button
    setState(() {
      _insertedVisit = inserted;
      _requiresConfirmation = true;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            "Visit saved as draft. Generate a code for customer confirmation."),
        backgroundColor: Colors.blue,
      ),
    );
  }
  Future<void> _handleGenerateCode() async {
    if (_insertedVisit == null) return;

    final provider = context.read<SalesOrderProvider>();
    final docName = _insertedVisit!['name'];

    final codeResult = await provider.generateCustomerConfirmationCode(docName);

    if (!mounted) return;

    if (codeResult == null || codeResult['code'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Could not generate confirmation code"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // The generate-code call modified the doc server-side (set
    // customer_confirmation_code), which changed its `modified` timestamp.
    // Refresh our local copy so submit doesn't fail with a stale-timestamp error.
    final refreshed = await provider.fetchMaintenanceVisitByNames(docName);
    if (refreshed != null) {
      _insertedVisit = refreshed;
    }

    if (!mounted) return;

    final confirmed = await _showConfirmationCodeDialog(docName);

    if (!mounted) return;

    if (confirmed) {
      setState(() => _isSubmitting = true);

      final result = await provider.submitMaintenanceVisit(
        _insertedVisit!,
        confirmationCode: _lastEnteredConfirmationCode,
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (result['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Maintenance Visit confirmed and submitted"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['error']?.toString() ??
                "Confirmation failed. Please try generating a new code."),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }


  static const int _codeValiditySeconds = 5 * 60; // 5 minutes

  Future<bool> _showConfirmationCodeDialog(String docName) async {
    final codeController = TextEditingController();
    String? errorText;
    bool isRegenerating = false;
    int remainingSeconds = _codeValiditySeconds;
    Timer? countdownTimer;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Start the countdown once, on first build
            countdownTimer ??= Timer.periodic(const Duration(seconds: 1), (timer) {
              if (remainingSeconds <= 0) {
                timer.cancel();
                return;
              }
              remainingSeconds--;
              setDialogState(() {});
            });

            final isExpired = remainingSeconds <= 0;
            final minutes = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
            final seconds = (remainingSeconds % 60).toString().padLeft(2, '0');

            return AlertDialog(
              title: const Text("Customer Confirmation"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Ask the customer for the 4-digit confirmation code and enter it below to submit this visit.",
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),

                    // Countdown indicator
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isExpired ? Colors.red.shade50 : Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isExpired ? Icons.timer_off_outlined : Icons.timer_outlined,
                            size: 16,
                            color: isExpired ? Colors.red : Colors.blue.shade700,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isExpired
                                ? "Code expired"
                                : "Expires in $minutes:$seconds",
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: isExpired ? Colors.red : Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: codeController,
                      autofocus: true,
                      enabled: !isExpired,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 22, letterSpacing: 8, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        counterText: "",
                        hintText: "----",
                        errorText: isExpired
                            ? "Code has expired, tap Resend Code"
                            : errorText,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: isRegenerating
                            ? null
                            : () async {
                          setDialogState(() {
                            isRegenerating = true;
                            errorText = null;
                          });

                          final provider = context.read<SalesOrderProvider>();
                          final newCodeResult = await provider
                              .generateCustomerConfirmationCode(docName);

                          if (newCodeResult != null &&
                              newCodeResult['code'] != null) {
                            final refreshed = await provider
                                .fetchMaintenanceVisitByNames(docName);
                            if (refreshed != null) {
                              _insertedVisit = refreshed;
                            }
                          }

                          setDialogState(() {
                            isRegenerating = false;
                            if (newCodeResult != null &&
                                newCodeResult['code'] != null) {
                              codeController.clear();
                              errorText = null;
                              remainingSeconds = _codeValiditySeconds; // reset timer
                            } else {
                              errorText = "Could not resend code, try again";
                            }
                          });

                          if (newCodeResult != null &&
                              newCodeResult['code'] != null &&
                              dialogContext.mounted) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text("New code sent to customer"),
                              ),
                            );
                          }
                        },
                        icon: isRegenerating
                            ? const SizedBox(
                          height: 14,
                          width: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                            : const Icon(Icons.refresh, size: 16),
                        label: Text(isRegenerating ? "Sending..." : "Resend Code"),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    countdownTimer?.cancel();
                    Navigator.pop(dialogContext, false);
                  },
                  child: const Text("Cancel"),
                ),
                // ElevatedButton(
                //   onPressed: (isRegenerating || isExpired)
                //       ? null
                //       : () {
                //     final entered = codeController.text.trim();
                //     if (entered.length != 4) {
                //       setDialogState(() => errorText = "Enter a 4-digit code");
                //       return;
                //     }
                //     _lastEnteredConfirmationCode = entered;
                //     countdownTimer?.cancel();
                //     Navigator.pop(dialogContext, true);
                //   },
                //   child: const Text("Confirm & Submit"),
                // ),
                ElevatedButton(
                  onPressed: (isRegenerating || isExpired || isVerifying)
                      ? null
                      : () async {
                    final entered = codeController.text.trim();
                    if (entered.length != 4) {
                      setDialogState(() => errorText = "Enter a 4-digit code");
                      return;
                    }

                    setDialogState(() {
                      isVerifying = true;
                      errorText = null;
                    });

                    final provider = context.read<SalesOrderProvider>();
                    final verifiedDoc = await provider.verifyConfirmationCode(
                      docName: docName,
                      enteredCode: entered,
                    );

                    if (verifiedDoc == null) {
                      setDialogState(() {
                        isVerifying = false;
                        errorText = "Incorrect code, please try again";
                      });
                      return; // dialog stays open, nothing is submitted
                    }

                    _insertedVisit = verifiedDoc;
                    _lastEnteredConfirmationCode = entered;
                    countdownTimer?.cancel();
                    if (dialogContext.mounted) Navigator.pop(dialogContext, true);
                  },
                  child: isVerifying
                      ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Text("Confirm & Submit"),
                ),
              ],
            );
          },
        );
      },
    );

    countdownTimer?.cancel(); // safety net in case dialog was dismissed some other way
    return result ?? false;
  }
  Color _statusColor(String? status) {
    switch (status) {
      case 'Fully Completed':
        return Colors.green;
      case 'Partially Completed':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildPurposeCard(int index) {
    final purpose = _purposes[index];
    final row = _rowControllers[index];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Item header
// Item header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Icons.inventory_2_outlined,
                      size: 16, color: Colors.blue.shade700),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        purpose['item_name']?.toString() ?? '--',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13.5),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        purpose['item_code']?.toString() ?? '--',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 38),
              child: Text(
                purpose['service_engineer']?.toString() ?? '--',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),

            // Service person + serial no side by side
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel("Service Person *"),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _pickServicePerson(index),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 11),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  row.selectedServicePerson?['value']
                                      ?.toString() ??
                                      "Select",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: row.selectedServicePerson == null
                                        ? Colors.grey.shade500
                                        : Colors.black87,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(Icons.arrow_drop_down,
                                  color: Colors.grey.shade600),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel("Serial No"),
                      TextField(
                        controller: row.serialNoController,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            _sectionLabel("Work Done *"),
            TextField(
              controller: row.workDoneController,
              maxLines: 2,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: "Describe the work carried out",
                isDense: true,
                contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();
    final data = provider.mappedMaintenanceVisit;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: CommonAppBar(
        title: "Create Maintenance Visit",
        actions: _buildAppBarAction(),
      ),
      body: provider.isLoadingMappedMaintenanceVisit || data == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 14,
          right: 14,
          top: 14,
          bottom: 14 + MediaQuery.of(context).viewPadding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top summary card: customer + date + status
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.storefront_outlined,
                          size: 16, color: Colors.grey.shade700),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          data['customer']?.toString() ?? '--',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.build_outlined,
                          size: 13, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        data['maintenance_type']?.toString() ?? '--',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade700),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.apartment_outlined,
                          size: 13, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          data['company']?.toString() ?? '--',
                          style: TextStyle(
                              fontSize: 12, color: Colors.grey.shade700),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // Date + Completion Status in a single row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel("Maintenance Date"),
                            Row(
                              children: [
                                Icon(Icons.calendar_today_outlined,
                                    size: 14, color: Colors.grey.shade700),
                                const SizedBox(width: 5),
                                Text(
                                  _formatDate(data['mntc_date']),
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _sectionLabel("Completion Status *"),
                            DropdownButtonFormField<String>(
                              value: _completionStatus,
                              isDense: true,
                              isExpanded: true, // <-- key fix: lets the field shrink text/constrain width instead of overflowing
                              icon: const Icon(Icons.arrow_drop_down, size: 18),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _statusColor(_completionStatus),
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding:
                                const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              items: completionStatusOptions
                                  .map((s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  s,
                                  style: const TextStyle(fontSize: 12.5),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                                  .toList(),
                              onChanged: (val) => setState(() => _completionStatus = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Expandable: Schedule + Task identifiers
            Theme(
              data: Theme.of(context).copyWith(
                dividerColor: Colors.transparent,
              ),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                  childrenPadding:
                  const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  title: Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 15, color: Colors.grey.shade600),
                      const SizedBox(width: 6),
                      Text(
                        "Schedule Reference",
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                  children: [
                    _compactInfoRow("Maintenance Schedule",
                        data['maintenance_schedule']?.toString() ?? '--'),
                    const SizedBox(height: 8),
                    _compactInfoRow("Schedule Task",
                        data['maintenance_schedule_task']?.toString() ?? '--'),
                    const SizedBox(height: 8),
                    _compactInfoRow(
                        "Status", data['status']?.toString() ?? '--'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Icon(Icons.checklist_rtl,
                    size: 16, color: Colors.grey.shade700),
                const SizedBox(width: 6),
                Text(
                  "Purposes",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...List.generate(_purposes.length, (i) => _buildPurposeCard(i)),

            // const SizedBox(height: 4),
            // Container(
            //   padding: const EdgeInsets.all(14),
            //   decoration: BoxDecoration(
            //     color: Colors.white,
            //     borderRadius: BorderRadius.circular(12),
            //     border: Border.all(color: Colors.grey.shade200),
            //   ),
            //   child: Column(
            //     crossAxisAlignment: CrossAxisAlignment.start,
            //     children: [
            //       _sectionLabel("Customer Feedback"),
            //       TextField(
            //         controller: _customerFeedbackController,
            //         maxLines: 2,
            //         style: const TextStyle(fontSize: 13),
            //         decoration: InputDecoration(
            //           hintText: "Enter customer feedback",
            //           isDense: true,
            //           contentPadding: const EdgeInsets.symmetric(
            //               horizontal: 10, vertical: 10),
            //           border: OutlineInputBorder(
            //             borderRadius: BorderRadius.circular(8),
            //           ),
            //         ),
            //       ),
            //     ],
            //   ),
            // ),
          ],
        ),
      ),
    );
  }
  Widget? _buildAppBarAction() {
    final provider = context.watch<SalesOrderProvider>();

    // Case 1: not yet saved — show Save icon
    if (_insertedVisit == null) {
      return provider.isCreatingMaintenanceVisit
          ? const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          height: 18,
          width: 18,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
        ),
      )
          : IconButton(
        icon: const Icon(Icons.save_outlined, color: Colors.white),
        tooltip: "Save",
        onPressed: provider.mappedMaintenanceVisit == null ? null : _handleSave,
      );
    }

    // Case 2: saved, confirmation required — show Generate Code icon
    if (_requiresConfirmation) {
      final busy = provider.isGeneratingConfirmationCode || _isSubmitting;
      return busy
          ? const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          height: 18,
          width: 18,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
        ),
      )
          : IconButton(
        icon: const Icon(Icons.verified_user_outlined, color: Colors.white),
        tooltip: "Generate Confirmation Code",
        onPressed: _handleGenerateCode,
      );
    }

    // Case 3: saved, no confirmation needed — nothing left to do (already submitted in _handleSave)
    return null;
  }
  Widget _compactInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}