import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../model/customer_list_model.dart';
import '../../../provider/provider.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/common/common_widgets.dart';
import 'CheckinScreen.dart';
import 'ReportScreen.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';

class ExecutiveTrackerScreen extends StatefulWidget {
  // const ExpenseTrackerScreen({super.key});
  final Map<String, dynamic>? eemData;
  final bool isEditMode;

  const ExecutiveTrackerScreen({
    super.key,
    this.eemData,
    this.isEditMode = false,
  });
  @override
  State<ExecutiveTrackerScreen> createState() => _ExecutiveTrackerScreenState();
}

class _ExecutiveTrackerScreenState extends State<ExecutiveTrackerScreen> {
  final GlobalKey<ReportScreenState> _reportScreenKey = GlobalKey<ReportScreenState>();

  int _currentIndex = 2;

  // List<Map<String, TextEditingController>> expenseRows = [];
  List<Map<String, dynamic>> expenseRows = [];

  String? eemName;
  DateTime? eemDate;
  bool _isEEMPopupOpen = false;
  bool _canSave = false;    // Show Save button
  bool _canSubmit = false; // Show Submit button

  DateTime? startTime;
  double? startLat;
  double? startLong;

  DateTime? endTime;
  double? endLat;
  double? endLong;
  Timer? _midnightTimer;
  // --- Bottom navigation screens ---
  final List<Widget> pages = [];
  String? _vehicleType;
  List<TextEditingController> distanceControllers = [];
  double? _actualEndDistance;
  String? _endNarration;
  double? _startOdometer;
  double? _endOdometer;
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider =
      Provider.of<SalesOrderProvider>(context, listen: false);

      if (widget.isEditMode && widget.eemData != null) {
        // Edit mode — restore from passed EEM data directly
        // Site visits are restored inside _restoreFromEEM
        _restoreFromEEM(provider, widget.eemData!);
      } else {
        provider.clearEEMState();

        // Normal mode — fetch today's site visits
        provider.fetchTodaySiteVisits();
        provider.restoreTrackingState(context);
        _addExpenseRow();

        final savedExpenses = await provider.restoreUnsubmittedEEM();

        if (savedExpenses != null) {
          final eem = await provider.apiService
              ?.fetchLatestUnsubmittedEEM(provider.eemEmployee!);

          if (eem != null) {
            setState(() {
              final startRaw =
                  eem["start_odometerkm"]?.toString() ?? "";
              final startParsed = startRaw.isNotEmpty
                  ? double.tryParse(startRaw)
                  : null;
              _startOdometer = (startParsed != null && startParsed > 0)
                  ? startParsed
                  : null;
              _vehicleType = eem["vehicle_type"]?.toString();

              final endRaw =
                  eem["end_odometerkm"]?.toString() ?? "";
              final actualEnd =
                  eem["actual_end_distance"]?.toString() ?? "";
              _actualEndDistance =
              actualEnd.isNotEmpty ? double.tryParse(actualEnd) : null;

              _endNarration = eem["end_narration"]?.toString().isEmpty == true
                  ? null
                  : eem["end_narration"]?.toString();
              final endParsed =
              endRaw.isNotEmpty ? double.tryParse(endRaw) : null;
              _endOdometer =
              (endParsed != null && endParsed > 0) ? endParsed : null;
            });
          }

          if (savedExpenses.isNotEmpty) {
            setState(() {
              expenseRows.clear();
              for (final e in savedExpenses) {
                expenseRows.add({
                  "name": e["name"],
                  "type": TextEditingController(
                      text: e["expense_type"] ?? ""),
                  "amount": TextEditingController(
                      text: e["amount"]?.toString() ?? ""),
                  "description": TextEditingController(
                      text: e["description"] ?? ""),
                  "attachment": e["attachment"],
                  "attachmentFile": null,
                });
              }
              expenseRows.add({
                "name": null,
                "type": TextEditingController(),
                "amount": TextEditingController(),
                "description": TextEditingController(),
                "attachment": null,
                "attachmentFile": null,
              });
            });
          }
        }
      }
    });
    // ── Show unsubmitted EEMs popup once per day ────────
    _showUnsubmittedEEMsPopupIfNeeded();
    pages.addAll([
      // _wrapSwipe(ReportScreen(), 0),
      _wrapSwipe(ReportScreen(key: _reportScreenKey), 0),
      _wrapSwipe(CheckinScreen(), 1),
      const SizedBox(),
    ]);

    _addExpenseRow();
    _scheduleMidnightReset();

  }
  @override
  void dispose() {
    super.dispose();
  }

  void _restoreFromEEM(
      SalesOrderProvider provider,
      Map<String, dynamic> eem,
      ) {
    /// Store EEM meta
    eemName = eem["name"]?.toString();
    eemDate = DateTime.tryParse(eem["date"] ?? "");

    /// Restore times
    startTime = DateTime.tryParse(eem["start_time"] ?? "");
    endTime = DateTime.tryParse(eem["end_time"] ?? "");

    /// ── Restore odometer ─────────────────────────────────
    final startRaw = eem["start_odometerkm"]?.toString() ?? "";
    final actualEnd =
        eem["actual_end_distance"]?.toString() ?? "";
    _actualEndDistance =
    actualEnd.isNotEmpty ? double.tryParse(actualEnd) : null;

    _endNarration = eem["end_narration"]?.toString().isEmpty == true
        ? null
        : eem["end_narration"]?.toString();
    final startParsed =
    startRaw.isNotEmpty ? double.tryParse(startRaw) : null;
    _startOdometer =
    (startParsed != null && startParsed > 0) ? startParsed : null;

    final endRaw = eem["end_odometerkm"]?.toString() ?? "";
    final endParsed =
    endRaw.isNotEmpty ? double.tryParse(endRaw) : null;
    _endOdometer =
    (endParsed != null && endParsed > 0) ? endParsed : null;
    _vehicleType = eem["vehicle_type"]?.toString();
    /// ── Restore provider EEM state so site visits load correctly ──
    provider.eemDocName = eem["name"];
    provider.eemCreated = true;
    provider.eemEmployee = eem["employee"];
    provider.eemEmployeeName = eem["employee_name"];
    provider.eemDate = eem["date"];

    /// ── Restore site visits from EEM child table ──────────
    final siteRows = eem["employee_site_tracking"];
    if (siteRows is List) {
      provider.setTodaySiteVisitsFromEEM(
        siteRows
            .map((r) => {
          ...Map<String, dynamic>.from(r),
          "_eem_name": eem["name"],
        })
            .toList(),
      );
    }

    /// Restore expenses
    expenseRows.clear();
    for (final e in (eem["employee_expense_tracking"] ?? [])) {
      expenseRows.add({
        "name": e["name"],
        "type": TextEditingController(text: e["expense_type"] ?? ""),
        "amount": TextEditingController(
          text: e["amount"]?.toString() ?? "",
        ),
        "description": TextEditingController(
            text: e["description"] ?? ""),
        "attachment": e["attachment"],
        "attachmentFile": null,
      });
    }

    if (expenseRows.isEmpty) {
      _addExpenseRow();
    }

    setState(() {
      _canSave = true;
      _canSubmit = eem["docstatus"] == 0;
    });
  }
  void _scheduleMidnightReset() {
    // Calculate duration until next midnight
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 0);
    final durationUntilMidnight = midnight.difference(now);

    debugPrint("Midnight reset scheduled in: $durationUntilMidnight");

    _midnightTimer = Timer(durationUntilMidnight, () {
      if (!mounted) return;
      _resetForNewDay();
    });
  }

  void _resetForNewDay() {
    final provider = Provider.of<SalesOrderProvider>(context, listen: false);

    // ── Reset provider state ──────────────────────────────
    provider.clearTrackingData();
    provider.clearEEMState();

    // ── Reset local UI state ──────────────────────────────
    setState(() {
      expenseRows.clear();
      _addExpenseRow();

      eemName = null;
      eemDate = null;
      startTime = null;
      endTime = null;
      startLat = null;
      startLong = null;
      endLat = null;
      endLong = null;
      _startOdometer = null;
      _vehicleType = null;
      _endOdometer = null;
      _canSave = false;
      _canSubmit = false;
      _currentIndex = 2;
      _activeTab = 0;
    });

    // ── Re-fetch fresh data for the new day ───────────────
    provider.fetchTodaySiteVisits();

    // ── Schedule next midnight reset ──────────────────────
    _scheduleMidnightReset();

    debugPrint("Screen reset for new day: ${DateTime.now()}");
  }
  void _addExpenseRow() {
    setState(() {
      expenseRows.add({
        "name": null, // ERPNext row name
        "type": TextEditingController(),
        "amount": TextEditingController(),
        "description": TextEditingController(),
        "attachment": null,
        "attachmentFile": null,
      });
    });
  }

  void _removeExpenseRow(int index) {
    setState(() {
      expenseRows.removeAt(index);
    });
  }

  // ── Start odometer dialog (unchanged return type) ─────────────────────
  Future<double?> _showStartOdometerDialog({
    required String hint,
    double? initialValue,
  }) async {
    final controller = TextEditingController(
      text: initialValue?.toString() ?? "",
    );

    return await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.speed, color: AppColors.primaryColor),
            const SizedBox(width: 8),
            const Text("Start Odometer",
                style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType:
          const TextInputType.numberWithOptions(decimal: true),
          onTap: () {
            controller.selection = TextSelection(
              baseOffset: 0,
              extentOffset: controller.text.length,
            );
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400),
            prefixIcon: Icon(Icons.speed,
                color: Colors.grey.shade500, size: 18),
            suffixText: "km",
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10)),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primaryColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 13),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text("Cancel",
                style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 10),
            ),
            onPressed: () {
              final value = double.tryParse(controller.text.trim());
              if (value == null) {
                Fluttertoast.showToast(
                    msg: "Please enter a valid odometer reading.");
                return;
              }
              Navigator.pop(ctx, value);
            },
            child: const Text("Confirm",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
//   Future<void> _showUnsubmittedEEMsPopupIfNeeded() async {
//     final prefs = await SharedPreferences.getInstance();
//     final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
//     final lastShown = prefs.getString('unsubmitted_eem_popup_date');
//
//     if (lastShown == today) return;
//
//     final provider =
//     Provider.of<SalesOrderProvider>(context, listen: false);
//     final unsubmitted = await provider.fetchUnsubmittedEEMs();
//
//     if (unsubmitted.isEmpty) return;
//     if (!mounted) return;
//
//     await prefs.setString('unsubmitted_eem_popup_date', today);
//
//     // ── Mutable list for StatefulBuilder ─────────────────
//     final List<Map<String, dynamic>> pendingList =
//     List.from(unsubmitted);
//     final Set<String> submittingSet = {};
//
//     await showDialog(
//       context: context,
//       barrierDismissible: true,
//       builder: (ctx) => StatefulBuilder(
//         builder: (ctx, setDialogState) {
//           return AlertDialog(
//             shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(16)),
//             title: Row(
//               children: [
//                 Icon(Icons.warning_amber_rounded,
//                     color: Colors.orange.shade600, size: 22),
//                 const SizedBox(width: 8),
//                 Expanded(
//                   child: Text(
//                     "Pending Submissions (${pendingList.length})",
//                     style: const TextStyle(
//                         fontSize: 16, fontWeight: FontWeight.bold),
//                   ),
//                 ),
//               ],
//             ),
//             content: SizedBox(
//               width: double.maxFinite,
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     "Submit your pending expense reports.",
//                     style: TextStyle(
//                         fontSize: 13, color: Colors.grey.shade700),
//                   ),
//                   const SizedBox(height: 12),
//
//                   if (pendingList.isEmpty)
//                     Center(
//                       child: Column(
//                         children: [
//                           Icon(Icons.check_circle_outline,
//                               size: 40, color: Colors.green.shade400),
//                           const SizedBox(height: 8),
//                           const Text(
//                             "All reports submitted!",
//                             style: TextStyle(
//                                 fontSize: 13, color: Colors.grey),
//                           ),
//                         ],
//                       ),
//                     )
//                   else
//                     ConstrainedBox(
//                       constraints: BoxConstraints(
//                         maxHeight:
//                         MediaQuery.of(context).size.height * 0.4,
//                       ),
//                       child: ListView.separated(
//                         shrinkWrap: true,
//                         itemCount: pendingList.length,
//                         separatorBuilder: (_, __) =>
//                             Divider(height: 1, color: Colors.grey.shade200),
//                         itemBuilder: (_, i) {
//                           final eem = pendingList[i];
//                           final eemName =
//                               eem["name"]?.toString() ?? "";
//                           final date =
//                               eem["date"]?.toString() ?? "";
//                           final vehicleType =
//                               eem["vehicle_type"]?.toString() ?? "";
//                           final totalExpense =
//                               eem["total_expense"]?.toString() ?? "0";
//                           final isSubmitting =
//                           submittingSet.contains(eemName);
//
//                           String displayDate = date;
//                           try {
//                             displayDate = DateFormat('dd MMM yyyy')
//                                 .format(DateTime.parse(date));
//                           } catch (_) {}
//
//                           return Padding(
//                             padding: const EdgeInsets.symmetric(
//                                 vertical: 8),
//                             child: Row(
//                               children: [
//                                 // ── Vehicle icon ──────────
//                                 Container(
//                                   width: 36,
//                                   height: 36,
//                                   decoration: BoxDecoration(
//                                     color: Colors.orange.shade50,
//                                     shape: BoxShape.circle,
//                                     border: Border.all(
//                                         color: Colors.orange.shade200),
//                                   ),
//                                   child: Icon(
//                                     vehicleType == "Two Wheeler"
//                                         ? Icons.two_wheeler
//                                         : vehicleType == "Four Wheeler"
//                                         ? Icons.directions_car
//                                         : Icons
//                                         .receipt_long_outlined,
//                                     size: 18,
//                                     color: Colors.orange.shade600,
//                                   ),
//                                 ),
//                                 const SizedBox(width: 10),
//
//                                 // ── EEM info ──────────────
//                                 Expanded(
//                                   child: Column(
//                                     crossAxisAlignment:
//                                     CrossAxisAlignment.start,
//                                     children: [
//                                       Text(
//                                         eemName,
//                                         style: const TextStyle(
//                                           fontSize: 12,
//                                           fontWeight: FontWeight.w600,
//                                           color: Colors.black87,
//                                         ),
//                                         overflow: TextOverflow.ellipsis,
//                                       ),
//                                       const SizedBox(height: 2),
//                                       Row(
//                                         children: [
//                                           Expanded(
//                                             child: Text(
//                                               displayDate,
//                                               style: TextStyle(
//                                                 fontSize: 11,
//                                                 color: Colors.grey.shade600,
//                                               ),
//                                               overflow: TextOverflow.ellipsis,
//                                             ),
//                                           ),
//                                           const SizedBox(width: 6),
//                                           Text(
//                                             "₹$totalExpense",
//                                             style: const TextStyle(
//                                               fontSize: 11,
//                                               fontWeight: FontWeight.w600,
//                                               color: Colors.black87,
//                                             ),
//                                           ),
//                                         ],
//                                       ),
//                                     ],
//                                   ),
//                                 ),
//
//                                 const SizedBox(width: 8),
//
//                                 // ── Submit button ─────────
//                                   ElevatedButton(
//                                     style: ElevatedButton.styleFrom(
//                                       backgroundColor:
//                                       AppColors.primaryColor,
//                                       minimumSize: const Size(0, 34),
//
//                                       padding: const EdgeInsets.symmetric(
//                                           horizontal: 8, vertical: 6),
//                                       shape: RoundedRectangleBorder(
//                                           borderRadius:
//                                           BorderRadius.circular(8)),
//                                       elevation: 0,
//                                     ),
//                                     onPressed: isSubmitting
//                                         ? null
//                                         : () async {
//                                       // ── Confirm ───────────────────────────────
//                                       final confirm = await showDialog<bool>(
//                                         context: ctx,
//                                         builder: (confirmCtx) => AlertDialog(
//                                           shape: RoundedRectangleBorder(
//                                               borderRadius: BorderRadius.circular(14)),
//                                           title: const Text("Submit Report?"),
//                                           content: Text(
//                                             "Submit $eemName ($displayDate)?",
//                                             style: const TextStyle(fontSize: 13),
//                                           ),
//                                           actions: [
//                                             TextButton(
//                                               onPressed: () =>
//                                                   Navigator.pop(confirmCtx, false),
//                                               child: const Text("Cancel",
//                                                   style: TextStyle(color: Colors.grey)),
//                                             ),
//                                             ElevatedButton(
//                                               style: ElevatedButton.styleFrom(
//                                                 backgroundColor: AppColors.primaryColor,
//                                                 shape: RoundedRectangleBorder(
//                                                     borderRadius:
//                                                     BorderRadius.circular(8)),
//                                               ),
//                                               onPressed: () =>
//                                                   Navigator.pop(confirmCtx, true),
//                                               child: const Text("Proceed",
//                                                   style: TextStyle(color: Colors.white)),
//                                             ),
//                                           ],
//                                         ),
//                                       );
//
//                                       if (confirm != true) return;
// // ── Fetch EEM details to pre-fill end dialog ──
//                                       setDialogState(() => submittingSet.add(eemName));
//
//                                       final eemDetails =
//                                       await provider.apiService?.fetchEEMDetails(eemName);
//
//                                       setDialogState(() => submittingSet.remove(eemName));
//
//                                       // ── Extract existing end values ────────────────
//                                       double? existingEndOdometer;
//                                       double? existingActualEndDistance;
//                                       String? existingEndNarration;
//
//                                       if (eemDetails != null) {
//                                         final endOdomRaw =
//                                             eemDetails["end_odometerkm"]?.toString() ?? "";
//                                         existingEndOdometer = endOdomRaw.isNotEmpty &&
//                                             endOdomRaw != "0" &&
//                                             endOdomRaw != "0.0"
//                                             ? double.tryParse(endOdomRaw)
//                                             : null;
//
//                                         final actualEndRaw =
//                                             eemDetails["actual_end_distance"]?.toString() ?? "";
//                                         existingActualEndDistance =
//                                         actualEndRaw.isNotEmpty && actualEndRaw != "0"
//                                             ? double.tryParse(actualEndRaw)
//                                             : null;
//
//                                         final narration =
//                                             eemDetails["end_narration"]?.toString() ?? "";
//                                         existingEndNarration =
//                                         narration.isNotEmpty ? narration : null;
//                                       }
//                                       // ── Show end odometer dialog ───────────────
//                                       // final endResult = await _showEndOdometerDialog();
//                                       final endResult = await _showEndOdometerDialog(
//                                         initialValue: existingEndOdometer,
//                                         initialActualEndDistance: existingActualEndDistance,
//                                         initialEndNarration: existingEndNarration,
//                                         requireOdometer: false,
//                                       );
//                                       if (endResult == null) return;
//
//                                       // ── Validate end > start (if start known) ──
//                                       final startOdometerRaw =
//                                           eem["start_odometerkm"]?.toString() ?? "";
//                                       final startOdometer =
//                                       double.tryParse(startOdometerRaw);
//                                       // if (startOdometer != null &&
//                                       //     endResult.odometer! <= startOdometer) {
//                                       if (endResult.odometer != null &&
//                                           startOdometer != null &&
//                                           endResult.odometer! <= startOdometer) {
//                                         Fluttertoast.showToast(
//                                           msg:
//                                           "End must be greater than start odometer.",
//                                           backgroundColor: Colors.red.shade600,
//                                           textColor: Colors.white,
//                                         );
//                                         return;
//                                       }
//
//                                       setDialogState(() {
//                                         submittingSet.add(eemName);
//                                       });
//
//                                       // ── Update EEM end details first ───────────
//                                       // No location fetch for past EEMs
//                                       final today =
//                                       DateFormat('yyyy-MM-dd').format(DateTime.now());
//                                       final isToday = date == today;
//
//                                       double? endLat;
//                                       double? endLong;
//
//                                       if (isToday) {
//                                         final pos = await _getCurrentPosition();
//                                         if (pos != null) {
//                                           endLat = pos.latitude;
//                                           endLong = pos.longitude;
//                                         }
//                                       }
//
//                                       // ── Set provider eemDocName temporarily ───
//                                       final previousEemDocName = provider.eemDocName;
//                                       provider.eemDocName = eemName;
//
//                                       final endUpdated = await provider.updateEEMEnd(
//                                         endOdometer: endResult.odometer,
//                                         endLat: endLat,
//                                         endLong: endLong,
//                                         actualEndDistance: endResult.actualEndDistance,
//                                         endNarration: endResult.endNarration,
//                                       );
//
//                                       if (!endUpdated) {
//                                         provider.eemDocName = previousEemDocName;
//                                         setDialogState(() {
//                                           submittingSet.remove(eemName);
//                                         });
//                                         Fluttertoast.showToast(
//                                           msg: "Failed to save end details.",
//                                           backgroundColor: Colors.red.shade600,
//                                           textColor: Colors.white,
//                                         );
//                                         return;
//                                       }
//
//                                       // ── Submit EEM ─────────────────────────────
//                                       final ok = await provider.submitEEMByName(eemName);
//
//                                       // ── Restore previous eemDocName ────────────
//                                       provider.eemDocName = previousEemDocName;
//
//                                       if (ok) {
//                                         setDialogState(() {
//                                           pendingList.removeWhere(
//                                                   (e) => e["name"] == eemName);
//                                           submittingSet.remove(eemName);
//                                         });
//                                         Fluttertoast.showToast(
//                                           msg: "$eemName submitted successfully!",
//                                           backgroundColor: Colors.green.shade600,
//                                           textColor: Colors.white,
//                                         );
//                                       } else {
//                                         setDialogState(() {
//                                           submittingSet.remove(eemName);
//                                         });
//                                         Fluttertoast.showToast(
//                                           msg: "Failed to submit $eemName.",
//                                           backgroundColor: Colors.red.shade600,
//                                           textColor: Colors.white,
//                                         );
//                                       }
//                                     },
//                                     child: isSubmitting
//                                         ? const SizedBox(
//                                       width: 14,
//                                       height: 14,
//                                       child: CircularProgressIndicator(
//                                           strokeWidth: 2,
//                                           color: Colors.white),
//                                     )
//                                         : const Text(
//                                       "Submit",
//                                       style: TextStyle(
//                                           color: Colors.white,
//                                           fontSize: 12,
//                                           fontWeight:
//                                           FontWeight.w600),
//                                     ),
//                                   ),
//
//                               ],
//                             ),
//                           );
//                         },
//                       ),
//                     ),
//                 ],
//               ),
//             ),
//             actions: [
//               TextButton(
//                 onPressed: () => Navigator.pop(ctx),
//                 child: const Text("Dismiss",
//                     style: TextStyle(color: Colors.grey)),
//               ),
//             ],
//           );
//         },
//       ),
//     );
//   }

  Future<void> _showUnsubmittedEEMsPopupIfNeeded({bool force = false}) async {
    if (_isEEMPopupOpen) return;

    final prefs = await SharedPreferences.getInstance();
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final lastShown = prefs.getString('unsubmitted_eem_popup_date');

    // 🆕 Skip the "once per day" gate when manually triggered
    if (!force && lastShown == today) return;

    final provider =
    Provider.of<SalesOrderProvider>(context, listen: false);
_isEEMPopupOpen = true; // 🆕 set before the async fetch, so a fast double-tap can't slip through
try {
    final unsubmitted = await provider.fetchUnsubmittedEEMs();

    // 🆕 When manually triggered, still show the dialog even if empty,
    // so tapping the icon always gives feedback instead of doing nothing.
    if (unsubmitted.isEmpty && !force) return;
    if (!mounted) return;

    await prefs.setString('unsubmitted_eem_popup_date', today);

    // ── Mutable list for StatefulBuilder ─────────────────
    final List<Map<String, dynamic>> pendingList =
    List.from(unsubmitted);
    final Set<String> submittingSet = {};

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Icon(Icons.warning_amber_rounded,
                    color: Colors.orange.shade600, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "Pending Submissions (${pendingList.length})",
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Submit your pending expense reports.",
                    style: TextStyle(
                        fontSize: 13, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),

                  if (pendingList.isEmpty)
                    Center(
                      child: Column(
                        children: [
                          Icon(Icons.check_circle_outline,
                              size: 40, color: Colors.green.shade400),
                          const SizedBox(height: 8),
                          const Text(
                            "All reports submitted!",
                            style: TextStyle(
                                fontSize: 13, color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                        MediaQuery.of(context).size.height * 0.4,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: pendingList.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: Colors.grey.shade200),
                        // itemBuilder: (_, i) {
                        //   final eem = pendingList[i];
                        //   final eemName =
                        //       eem["name"]?.toString() ?? "";
                        //   final date =
                        //       eem["date"]?.toString() ?? "";
                        //   final vehicleType =
                        //       eem["vehicle_type"]?.toString() ?? "";
                        //   final totalExpense =
                        //       eem["total_expense"]?.toString() ?? "0";
                        //   final isSubmitting =
                        //   submittingSet.contains(eemName);
                        //
                        //   String displayDate = date;
                        //   try {
                        //     displayDate = DateFormat('dd MMM yyyy')
                        //         .format(DateTime.parse(date));
                        //   } catch (_) {}
                        //
                        //   return Padding(
                        //     padding: const EdgeInsets.symmetric(
                        //         vertical: 8),
                        //     child: Row(
                        //       children: [
                        //         // ── Vehicle icon ──────────
                        //         Container(
                        //           width: 36,
                        //           height: 36,
                        //           decoration: BoxDecoration(
                        //             color: Colors.orange.shade50,
                        //             shape: BoxShape.circle,
                        //             border: Border.all(
                        //                 color: Colors.orange.shade200),
                        //           ),
                        //           child: Icon(
                        //             vehicleType == "Two Wheeler"
                        //                 ? Icons.two_wheeler
                        //                 : vehicleType == "Four Wheeler"
                        //                 ? Icons.directions_car
                        //                 : Icons
                        //                 .receipt_long_outlined,
                        //             size: 18,
                        //             color: Colors.orange.shade600,
                        //           ),
                        //         ),
                        //         const SizedBox(width: 10),
                        //
                        //         // ── EEM info ──────────────
                        //         Expanded(
                        //           child: Column(
                        //             crossAxisAlignment:
                        //             CrossAxisAlignment.start,
                        //             children: [
                        //               Text(
                        //                 eemName,
                        //                 style: const TextStyle(
                        //                   fontSize: 12,
                        //                   fontWeight: FontWeight.w600,
                        //                   color: Colors.black87,
                        //                 ),
                        //                 overflow: TextOverflow.ellipsis,
                        //               ),
                        //               const SizedBox(height: 2),
                        //               Row(
                        //                 children: [
                        //                   Expanded(
                        //                     child: Text(
                        //                       displayDate,
                        //                       style: TextStyle(
                        //                         fontSize: 11,
                        //                         color: Colors.grey.shade600,
                        //                       ),
                        //                       overflow: TextOverflow.ellipsis,
                        //                     ),
                        //                   ),
                        //                   const SizedBox(width: 6),
                        //                   Text(
                        //                     "₹$totalExpense",
                        //                     style: const TextStyle(
                        //                       fontSize: 11,
                        //                       fontWeight: FontWeight.w600,
                        //                       color: Colors.black87,
                        //                     ),
                        //                   ),
                        //                 ],
                        //               ),
                        //             ],
                        //           ),
                        //         ),
                        //
                        //         const SizedBox(width: 8),
                        //
                        //         // ── Submit button ─────────
                        //         ElevatedButton(
                        //           style: ElevatedButton.styleFrom(
                        //             backgroundColor:
                        //             AppColors.primaryColor,
                        //             minimumSize: const Size(0, 34),
                        //
                        //             padding: const EdgeInsets.symmetric(
                        //                 horizontal: 8, vertical: 6),
                        //             shape: RoundedRectangleBorder(
                        //                 borderRadius:
                        //                 BorderRadius.circular(8)),
                        //             elevation: 0,
                        //           ),
                        //           onPressed: isSubmitting
                        //               ? null
                        //               : () async {
                        itemBuilder: (_, i) {
                          final eem = pendingList[i];
                          final eemName = eem["name"]?.toString() ?? "";
                          final date = eem["date"]?.toString() ?? "";
                          final vehicleType = eem["vehicle_type"]?.toString() ?? "";
                          final totalExpense = eem["total_expense"]?.toString() ?? "0";
                          final isSubmitting = submittingSet.contains(eemName);

                          String displayDate = date;
                          try {
                            displayDate = DateFormat('dd MMM yyyy').format(DateTime.parse(date));
                          } catch (_) {}

                          return InkWell(
                            // 🆕 Tap anywhere on the row (except the Submit button) to edit
                              onTap: isSubmitting
                                  ? null
                                  : () async {
                                final fullEemData =
                                await provider.apiService?.fetchEEMDetails(eemName);

                                if (fullEemData == null) {
                                  Fluttertoast.showToast(
                                    msg: "Failed to load $eemName details.",
                                    backgroundColor: Colors.red.shade600,
                                    textColor: Colors.white,
                                  );
                                  return;
                                }

                                if (!mounted) return;
                                Navigator.pop(context); // close dialog first

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ExecutiveTrackerScreen(
                                      eemData: fullEemData,
                                      isEditMode: true,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: [
                                    // ── Vehicle icon ──────────
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade50,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: Colors.orange.shade200),
                                      ),
                                      child: Icon(
                                        vehicleType == "Two Wheeler"
                                            ? Icons.two_wheeler
                                            : vehicleType == "Four Wheeler"
                                            ? Icons.directions_car
                                            : Icons.receipt_long_outlined,
                                        size: 18,
                                        color: Colors.orange.shade600,
                                      ),
                                    ),
                                    const SizedBox(width: 10),

                                    // ── EEM info ──────────────
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            eemName,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.black87,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  displayDate,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                "₹$totalExpense",
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.black87,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),

                                    const SizedBox(width: 8),

                                    // ── Submit button ─────────
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.primaryColor,
                                        minimumSize: const Size(0, 34),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                        elevation: 0,
                                      ),
                                      onPressed: isSubmitting
                                          ? null
                                          : () async {
                                    // ── Confirm ───────────────────────────────
                                    final confirm = await showDialog<bool>(
                                      context: ctx,
                                      builder: (confirmCtx) => AlertDialog(
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(14)),
                                        title: const Text("Submit Report?"),
                                        content: Text(
                                          "Submit $eemName ($displayDate)?",
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(confirmCtx, false),
                                            child: const Text("Cancel",
                                                style: TextStyle(color: Colors.grey)),
                                          ),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.primaryColor,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                  BorderRadius.circular(8)),
                                            ),
                                            onPressed: () =>
                                                Navigator.pop(confirmCtx, true),
                                            child: const Text("Proceed",
                                                style: TextStyle(color: Colors.white)),
                                          ),
                                        ],
                                      ),
                                    );

                                    if (confirm != true) return;
// ── Fetch EEM details to pre-fill end dialog ──
                                    setDialogState(() => submittingSet.add(eemName));

                                    final eemDetails =
                                    await provider.apiService?.fetchEEMDetails(eemName);

                                    setDialogState(() => submittingSet.remove(eemName));

                                    // ── Extract existing end values ────────────────
                                    double? existingEndOdometer;
                                    double? existingActualEndDistance;
                                    String? existingEndNarration;

                                    if (eemDetails != null) {
                                      final endOdomRaw =
                                          eemDetails["end_odometerkm"]?.toString() ?? "";
                                      existingEndOdometer = endOdomRaw.isNotEmpty &&
                                          endOdomRaw != "0" &&
                                          endOdomRaw != "0.0"
                                          ? double.tryParse(endOdomRaw)
                                          : null;

                                      final actualEndRaw =
                                          eemDetails["actual_end_distance"]?.toString() ?? "";
                                      existingActualEndDistance =
                                      actualEndRaw.isNotEmpty && actualEndRaw != "0"
                                          ? double.tryParse(actualEndRaw)
                                          : null;

                                      final narration =
                                          eemDetails["end_narration"]?.toString() ?? "";
                                      existingEndNarration =
                                      narration.isNotEmpty ? narration : null;
                                    }
                                    // ── Show end odometer dialog ───────────────
                                    final endResult = await _showEndOdometerDialog(
                                      initialValue: existingEndOdometer,
                                      initialActualEndDistance: existingActualEndDistance,
                                      initialEndNarration: existingEndNarration,
                                      requireOdometer: false,
                                    );
                                    if (endResult == null) return;

                                    // ── Validate end > start (if start known) ──
                                    final startOdometerRaw =
                                        eem["start_odometerkm"]?.toString() ?? "";
                                    final startOdometer =
                                    double.tryParse(startOdometerRaw);
                                    if (endResult.odometer != null &&
                                        startOdometer != null &&
                                        endResult.odometer! <= startOdometer) {
                                      Fluttertoast.showToast(
                                        msg:
                                        "End must be greater than start odometer.",
                                        backgroundColor: Colors.red.shade600,
                                        textColor: Colors.white,
                                      );
                                      return;
                                    }

                                    setDialogState(() {
                                      submittingSet.add(eemName);
                                    });

                                    // ── Update EEM end details first ───────────
                                    final today =
                                    DateFormat('yyyy-MM-dd').format(DateTime.now());
                                    final isToday = date == today;

                                    double? endLat;
                                    double? endLong;

                                    if (isToday) {
                                      final pos = await _getCurrentPosition();
                                      if (pos != null) {
                                        endLat = pos.latitude;
                                        endLong = pos.longitude;
                                      }
                                    }

                                    // ── Set provider eemDocName temporarily ───
                                    final previousEemDocName = provider.eemDocName;
                                    provider.eemDocName = eemName;

                                    final endUpdated = await provider.updateEEMEnd(
                                      endOdometer: endResult.odometer,
                                      endLat: endLat,
                                      endLong: endLong,
                                      actualEndDistance: endResult.actualEndDistance,
                                      endNarration: endResult.endNarration,
                                    );

                                    if (!endUpdated) {
                                      provider.eemDocName = previousEemDocName;
                                      setDialogState(() {
                                        submittingSet.remove(eemName);
                                      });
                                      Fluttertoast.showToast(
                                        msg: "Failed to save end details.",
                                        backgroundColor: Colors.red.shade600,
                                        textColor: Colors.white,
                                      );
                                      return;
                                    }

                                    // ── Submit EEM ─────────────────────────────
                                    final ok = await provider.submitEEMByName(eemName);

                                    // ── Restore previous eemDocName ────────────
                                    provider.eemDocName = previousEemDocName;

                                    if (ok) {
                                      setDialogState(() {
                                        pendingList.removeWhere(
                                                (e) => e["name"] == eemName);
                                        submittingSet.remove(eemName);
                                      });
                                      Fluttertoast.showToast(
                                        msg: "$eemName submitted successfully!",
                                        backgroundColor: Colors.green.shade600,
                                        textColor: Colors.white,
                                      );
                                    } else {
                                      setDialogState(() {
                                        submittingSet.remove(eemName);
                                      });
                                      Fluttertoast.showToast(
                                        msg: "Failed to submit $eemName.",
                                        backgroundColor: Colors.red.shade600,
                                        textColor: Colors.white,
                                      );
                                    }
                                      },
                                      child: isSubmitting
                                          ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                          : const Text(
                                        "Submit",
                                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("Dismiss",
                    style: TextStyle(color: Colors.grey)),
              ),
            ],
          );
        },
      ),
    );
    } finally {
      // 🆕 Always release the guard, whether the dialog was shown, skipped, or an error occurred
      if (mounted) {
        setState(() => _isEEMPopupOpen = false);
      } else {
        _isEEMPopupOpen = false;
      }
    }
  }
// ── End odometer dialog (with extra fields) ───────────────────────────
  Future<_EndOdometerResult?> _showEndOdometerDialog({
    double? initialValue,
    double? initialActualEndDistance,  // ← add
    String? initialEndNarration,
    bool requireOdometer = true,
  }) async {
    final odometerController = TextEditingController(
      text: initialValue?.toString() ?? "",
    );
    final actualEndDistanceController = TextEditingController(
      text: initialActualEndDistance?.toString() ?? "",  // ← pre-fill
    );
    final endNarrationController = TextEditingController(
      text: initialEndNarration ?? "",                   // ← pre-fill
    );

    return await showDialog<_EndOdometerResult>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.outlined_flag, color: Colors.orange.shade600),
            const SizedBox(width: 8),
            const Text("End Odometer",
                style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // if (requireOdometer) ...[
                Text(
                  "Odometer Reading *",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: odometerController,
                  autofocus: true,
                  keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
                  onTap: () {
                    odometerController.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: odometerController.text.length,
                    );
                  },
                  decoration: InputDecoration(
                    hintText: "e.g. 12800",
                    hintStyle: TextStyle(color: Colors.grey.shade400),
                    prefixIcon: Icon(
                      Icons.speed,
                      color: Colors.grey.shade500,
                      size: 18,
                    ),
                    suffixText: "km",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide:
                      BorderSide(color: AppColors.primaryColor),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 14),

              // ── Actual end distance ───────────────────────
              Text("Actual End Distance (optional)",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700)),
              const SizedBox(height: 6),
              TextField(
                controller: actualEndDistanceController,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                onTap: () {
                  actualEndDistanceController.selection = TextSelection(
                    baseOffset: 0,
                    extentOffset:
                    actualEndDistanceController.text.length,
                  );
                },
                decoration: InputDecoration(
                  hintText: "e.g. 45.5",
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  prefixIcon: Icon(Icons.straighten_outlined,
                      color: Colors.grey.shade500, size: 18),
                  suffixText: "km",
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                    BorderSide(color: AppColors.primaryColor),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 13),
                  isDense: true,
                ),
              ),

              const SizedBox(height: 14),

              // ── End narration ─────────────────────────────
              Text("End Narration (optional)",
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700)),
              const SizedBox(height: 6),
              TextField(
                controller: endNarrationController,
                maxLines: 3,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  hintText: "Add end remarks...",
                  hintStyle: TextStyle(color: Colors.grey.shade400),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: Icon(Icons.notes_rounded,
                        color: Colors.grey.shade500, size: 18),
                  ),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide:
                    BorderSide(color: AppColors.primaryColor),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 13),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text("Cancel",
                style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 10),
            ),
            onPressed: () async {
              double? value;

              if (requireOdometer) {
                value = double.tryParse(
                  odometerController.text.trim(),
                );

                if (value == null) {
                  Fluttertoast.showToast(
                    msg: "Please enter a valid odometer reading.",
                  );
                  return;
                }
              }
              // ── Dismiss keyboard before closing dialog ──────
              FocusScope.of(ctx).unfocus();
              await Future.delayed(const Duration(milliseconds: 200));
              Navigator.pop(
                ctx,
                _EndOdometerResult(
                  odometer: value,
                  actualEndDistance: double.tryParse(
                      actualEndDistanceController.text.trim()),
                  endNarration:
                  endNarrationController.text.trim().isEmpty
                      ? null
                      : endNarrationController.text.trim(),
                ),
              );
            },
            child: const Text("Confirm",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
  Future<bool> _showConfirmDialog({
    required BuildContext context,
    required String title,
    required String message,
    String confirmText = "Yes",
    String cancelText = "No",
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(cancelText),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmText),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  Future<Position?> _getCurrentPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        debugPrint("Location permission denied");
        return null;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      debugPrint("Location permission permanently denied");
      return null;
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }


  List<Map<String, dynamic>> _collectExpenses() {
    List<Map<String, dynamic>> list = [];

    for (var row in expenseRows) {
      final type = row["type"]!.text.trim();
      final amountString = row["amount"]!.text.trim();
      final description =
          row["description"]?.text.trim() ?? "";

      if (type.isEmpty || amountString.isEmpty) continue;

      final amount = double.tryParse(amountString) ?? 0.0;

      list.add({
        "expense_type": type,
        "amount": amount,
        "description": description,
        "attachment": row["attachment"],
      });
    }

    return list;
  }
  // ✅ Method to clear all expense data
  // void _resetExpenseData() {
  //   // Dispose all existing controllers
  //   for (var row in expenseRows) {
  //     row['expense']?.dispose();
  //     row['amount']?.dispose();
  //     row['remarks']?.dispose();
  //   }
  //
  //   for (var controller in distanceControllers) {
  //     controller.dispose();
  //   }
  //
  //   // Clear all state
  //   setState(() {
  //     expenseRows.clear();
  //     distanceControllers.clear();
  //     eemName = null;
  //     eemDate = null;
  //     _canSave = false;
  //     _canSubmit = false;
  //     startTime = null;
  //     startLat = null;
  //     startLong = null;
  //     endTime = null;
  //     endLat = null;
  //     endLong = null;
  //   });
  //
  //   // Add fresh row
  //   _addExpenseRow();
  // }
  String _formatCustomerAddress(String? address) {
    if (address == null || address.trim().isEmpty) {
      return "";
    }

    String formatted = address;

    // Convert HTML <br>, <br/>, <br /> into line breaks
    formatted = formatted.replaceAll(
      RegExp(r'<br\s*/?>', caseSensitive: false),
      '\n',
    );

    // Remove any remaining HTML tags
    formatted = formatted.replaceAll(
      RegExp(r'<[^>]*>'),
      '',
    );

    // Convert escaped/newline characters
    formatted = formatted.replaceAll(r'\n', '\n');

    // Remove extra spaces around each line
    final lines = formatted
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    return lines.join('\n');
  }
  Future<void> _showCreateSiteVisitDialog({
    Map<String, dynamic>? existingVisit,
  }) async {
    // ── Determine edit vs create mode ──────────────────
    final bool isEditMode = existingVisit != null;
    final String? docName = existingVisit?["name"];

    // ── Pre-fill controllers ────────────────────────────
    final customerController = TextEditingController(
      text: isEditMode ? (existingVisit["customer"] ?? "") : "",
    );
    final siteController = TextEditingController(
      text: isEditMode ? (existingVisit["site"] ?? "") : "",
    );
// ── Distance fields ───────────────────────────────
// actual_distance controller
    final actualDistanceController = TextEditingController(
      text: isEditMode
          ? (existingVisit["actual_distance"]?.toString() ?? "")
          : "",
    );
    final addressController = TextEditingController(
      text: isEditMode ? (existingVisit["address"] ?? "") : "",
    );
    final contactNumberController = TextEditingController(
      text: isEditMode ? (existingVisit["contact_number"] ?? "") : "",
    );
    final categoryController = TextEditingController(
      text: isEditMode ? (existingVisit["category"] ?? "") : "",
    );
    bool _isAdditionalExpanded = false;
    // Strip HTML tags from remarks for display
    String rawRemarks = isEditMode
        ? (existingVisit["remarks"] ?? "")
        : "";
    rawRemarks = rawRemarks
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .trim();
    if (rawRemarks.isEmpty) rawRemarks = "";

    final remarksController = TextEditingController(text: rawRemarks);

// Parse existing date & time if editing
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();

    if (isEditMode) {
      final timeString = (existingVisit["checkin_time"] ?? "").toString().trim();
      debugPrint("checkin_time from visit: $timeString");

      if (timeString.isNotEmpty) {
        try {
          // Format is "HH:mm:s.microseconds" — split by : and .
          final parts = timeString.split(':');
          if (parts.length >= 2) {
            final hour = int.parse(parts[0]);
            final minute = int.parse(parts[1]);
            final secondParts = parts[2].split('.');
            final second = int.tryParse(secondParts[0]) ?? 0;

            selectedTime = TimeOfDay(hour: hour, minute: minute);
            // Keep selectedDate as today since only time is stored
            selectedDate = DateTime.now();
          }
        } catch (e) {
          debugPrint("checkin_time parse error: $e");
        }
      }
    }
    Position? fetchedPosition;
    bool isFetchingLocation = !isEditMode; // skip auto-fetch in edit mode
    String locationStatus = isEditMode
        ? (existingVisit["latitude"] != null
        ? "📍 ${existingVisit["latitude"]}, ${existingVisit["longitude"]}"
        : "⚠️ No location saved")
        : "Fetching your location...";
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setStateSheet) {
            // Auto-fetch location only in create mode
            if (isFetchingLocation && fetchedPosition == null && !isEditMode) {
              _getCurrentPosition().then((pos) {
                setStateSheet(() {
                  fetchedPosition = pos;
                  isFetchingLocation = false;
                  locationStatus = pos != null
                      ? "📍 ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}"
                      : "⚠️ Could not fetch location";
                });
              });
            }

            final displayDate = DateFormat('dd MMM yyyy').format(selectedDate);
            final apiDate = DateFormat('yyyy-MM-dd').format(selectedDate);
            final apiTime =
                "${selectedTime.hour.toString().padLeft(2, '0')}:${selectedTime.minute.toString().padLeft(2, '0')}:00";
            final displayTime = selectedTime.format(context);

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom +
                    MediaQuery.of(context).padding.bottom,
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.88,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [

                    // ── Drag handle ───────────────────────────────────
                    Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 2),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),

                    // ── Header ────────────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              isEditMode
                                  ? Icons.edit_location_alt
                                  : Icons.add_location_alt,
                              color: AppColors.primaryColor,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEditMode
                                      ? "Edit Site Visit"
                                      : "Create Site Visit",
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                                Text(
                                  isEditMode
                                      ? docName ?? ""
                                      : "Fill in the details below",
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                          // ── Date chip ─────────────────────────────
                          GestureDetector(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedDate,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                                builder: (ctx, child) => Theme(
                                  data: Theme.of(ctx).copyWith(
                                    colorScheme: ColorScheme.light(
                                        primary: AppColors.primaryColor),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (picked != null) {
                                setStateSheet(() => selectedDate = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color:
                                AppColors.primaryColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.edit_calendar_outlined,
                                      size: 13,
                                      color: AppColors.primaryColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    displayDate,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: Divider(height: 1, thickness: 0.8),
                    ),

                    Flexible(
                      child: SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(16, isEditMode ? 10 : 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [

                            // ── Location card ─────────────────────────────
                            if (isEditMode) ...[
                                  () {
                                final double? lat = double.tryParse(
                                    existingVisit["latitude"]?.toString() ?? "");
                                final double? lng = double.tryParse(
                                    existingVisit["longitude"]?.toString() ?? "");

                                if (lat == null || lng == null || (lat == 0 && lng == 0)) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: Colors.grey.shade300),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.location_off,
                                            size: 14, color: Colors.grey.shade400),
                                        const SizedBox(width: 8),
                                        Text("No location saved",
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade500)),
                                      ],
                                    ),
                                  );
                                }

                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Stack(
                                    children: [
                                      SizedBox(
                                        height: 100,
                                        child: FlutterMap(
                                          options: MapOptions(
                                            initialCenter: LatLng(lat, lng),
                                            initialZoom: 15,
                                            interactionOptions: const InteractionOptions(
                                              flags: InteractiveFlag.pinchZoom |
                                              InteractiveFlag.scrollWheelZoom |
                                              InteractiveFlag.doubleTapZoom,
                                            ),
                                          ),
                                          children: [
                                            TileLayer(
                                              urlTemplate:
                                              "https://tile.openstreetmap.org/{z}/{x}/{y}.png",
                                              userAgentPackageName:
                                              'com.turqosoft.mobibiz',
                                            ),
                                            MarkerLayer(markers: [
                                              Marker(
                                                point: LatLng(lat, lng),
                                                width: 30,
                                                height: 30,
                                                child: Icon(Icons.location_pin,
                                                    color: AppColors.primaryColor,
                                                    size: 30),
                                              ),
                                            ]),
                                          ],
                                        ),
                                      ),
                                      Positioned(
                                        top: 6,
                                        right: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.55),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.lock_outline,
                                                  size: 10, color: Colors.white),
                                              SizedBox(width: 3),
                                              Text("Locked",
                                                  style: TextStyle(
                                                      fontSize: 9, color: Colors.white)),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 6,
                                        left: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.55),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            "${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}",
                                            style: const TextStyle(
                                                fontSize: 9, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }(),
                              const SizedBox(height: 10),

                              // ── Customer + Site in one row (edit only) ──
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end, // ← align to bottom
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildCompactLabel("Customer"),
                                        const SizedBox(height: 4),
                                        // _CustomerSearchField(
                                        //   initialValue: existingVisit["customer"] ?? "",
                                        //   onSelected: (name) {
                                        //     customerController.text = name;
                                        //   },
                                        // ),
                                        _CustomerSearchField(
                                          initialValue: existingVisit["customer"] ?? "",
                                          onSelected: (name) {
                                            customerController.text = name;
                                          },
                                          onCustomerSelected: (customer) {
                                            if (customer == null) {
                                              addressController.clear();
                                              categoryController.clear();
                                              contactNumberController.clear();
                                              return;
                                            }
                                            addressController.text =
                                                _formatCustomerAddress(customer.primaryAddress);
                                            // addressController.text = customer.primaryAddress ?? "";
                                            categoryController.text = customer.customerGroup ?? "";
                                            contactNumberController.text = customer.mobileNo ?? "";
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildCompactLabel("Site"),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: siteController,
                                          hint: "Site name",
                                          icon: Icons.map_outlined,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),

                              // ── Remarks ──────────────────────────────────
                              _buildCompactLabel("Remarks (Optional)"),
                              const SizedBox(height: 4),
                              _buildInputField(
                                controller: remarksController,
                                hint: "Add a note...",
                                icon: Icons.notes_rounded,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 10),

                              // ── Actual Distance + Distance Travelled in one row ──
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildCompactLabel("Actual Dist."),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: actualDistanceController,
                                          hint: "0.0",
                                          icon: Icons.straighten_outlined,
                                          keyboardType:
                                          const TextInputType.numberWithOptions(
                                              decimal: true),
                                          suffixText: "km",
                                          selectAllOnFocus: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildCompactLabel("Dist. Travelled"),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 13),
                                          decoration: BoxDecoration(
                                            color: Colors.grey.shade100,
                                            border:
                                            Border.all(color: Colors.grey.shade300),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.route,
                                                  size: 16, color: Colors.grey.shade500),
                                              const SizedBox(width: 6),
                                              Text(
                                                "${existingVisit["distance_travelled"] ?? "0"} km",
                                                style: TextStyle(
                                                    fontSize: 13,
                                                    color: Colors.grey.shade700),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // ── Additional Fields (expandable) ───────────────
                              const SizedBox(height: 10),
                              StatefulBuilder(
                                builder: (ctx, setExpanded) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // ── Expandable header ───────────────────
                                      GestureDetector(
                                        onTap: () {
                                          setExpanded(
                                                  () => _isAdditionalExpanded = !_isAdditionalExpanded);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryColor.withOpacity(0.05),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                                color: AppColors.primaryColor.withOpacity(0.2)),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.expand_more_rounded,
                                                  size: 18,
                                                  color: AppColors.primaryColor),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Additional Details",
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primaryColor,
                                                ),
                                              ),
                                              const Spacer(),
                                              Icon(
                                                _isAdditionalExpanded
                                                    ? Icons.keyboard_arrow_up
                                                    : Icons.keyboard_arrow_down,
                                                size: 18,
                                                color: AppColors.primaryColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // ── Expanded fields ─────────────────────
                                      if (_isAdditionalExpanded) ...[
                                        const SizedBox(height: 10),

                                        // Address
                                        _buildCompactLabel("Address"),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: addressController,
                                          hint: "Enter address",
                                          icon: Icons.location_city_outlined,
                                          maxLines: 2,
                                        ),
                                        const SizedBox(height: 10),

                                        // Contact Number
                                        _buildInputField(
                                          controller: contactNumberController,
                                          hint: "Enter contact number",
                                          icon: Icons.phone_outlined,
                                          keyboardType: TextInputType.phone,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.digitsOnly,
                                            LengthLimitingTextInputFormatter(10),
                                          ],
                                        ),
                                        const SizedBox(height: 10),

                                        // Category
                                        _buildCompactLabel("Category"),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: categoryController,
                                          hint: "Enter category",
                                          icon: Icons.category_outlined,
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 10),

                              // ── Time picker ───────────────────────────────
                              _buildCompactLabel("Time"),
                              const SizedBox(height: 4),
                              GestureDetector(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: selectedTime,
                                    builder: (ctx, child) => Theme(
                                      data: Theme.of(ctx).copyWith(
                                        colorScheme: ColorScheme.light(
                                            primary: AppColors.primaryColor),
                                      ),
                                      child: child!,
                                    ),
                                  );
                                  if (picked != null) {
                                    setStateSheet(() => selectedTime = picked);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(10),
                                    color: Colors.grey.shade50,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.access_time,
                                          size: 16, color: Colors.grey.shade600),
                                      const SizedBox(width: 8),
                                      Text(displayTime,
                                          style: TextStyle(
                                              fontSize: 13, color: Colors.grey.shade800)),
                                      const Spacer(),
                                      Icon(Icons.edit_outlined,
                                          size: 14, color: Colors.grey.shade400),
                                    ],
                                  ),
                                ),
                              ),

                            ] else ...[
                              // ── CREATE MODE — original layout unchanged ──
                              Container(
                                width: double.infinity,
                                padding:
                                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: fetchedPosition != null
                                      ? Colors.green.shade50
                                      : isFetchingLocation
                                      ? Colors.blue.shade50
                                      : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: fetchedPosition != null
                                        ? Colors.green.shade200
                                        : isFetchingLocation
                                        ? Colors.blue.shade200
                                        : Colors.red.shade200,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (isFetchingLocation)
                                      SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation<Color>(
                                              Colors.blue.shade600),
                                        ),
                                      )
                                    else
                                      Icon(
                                        fetchedPosition != null
                                            ? Icons.my_location
                                            : Icons.location_off,
                                        size: 16,
                                        color: fetchedPosition != null
                                            ? Colors.green.shade700
                                            : Colors.red.shade700,
                                      ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        locationStatus,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: fetchedPosition != null
                                              ? Colors.green.shade800
                                              : isFetchingLocation
                                              ? Colors.blue.shade800
                                              : Colors.red.shade800,
                                        ),
                                      ),
                                    ),
                                    if (!isFetchingLocation && fetchedPosition == null)
                                      GestureDetector(
                                        onTap: () {
                                          setStateSheet(() {
                                            isFetchingLocation = true;
                                            locationStatus = "Fetching your location...";
                                            fetchedPosition = null;
                                          });
                                        },
                                        child: Icon(Icons.refresh,
                                            size: 18, color: Colors.red.shade700),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              _buildCompactLabel("Customer "),
                              const SizedBox(height: 5),
                              // _CustomerSearchField(
                              //   initialValue: "",
                              //   onSelected: (name) {
                              //     customerController.text = name;
                              //   },
                              // ),
                              _CustomerSearchField(
                                initialValue: "",
                                onSelected: (name) {
                                  customerController.text = name;
                                },
                                onCustomerSelected: (customer) {
                                  if (customer == null) {
                                    addressController.clear();
                                    categoryController.clear();
                                    contactNumberController.clear();
                                    return;
                                  }
                                  addressController.text =
                                      _formatCustomerAddress(customer.primaryAddress);
                                  // addressController.text = customer.primaryAddress ?? "";
                                  categoryController.text = customer.customerGroup ?? "";
                                  contactNumberController.text = customer.mobileNo ?? "";
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildCompactLabel("Site "),
                              const SizedBox(height: 5),
                              _buildInputField(
                                controller: siteController,
                                hint: "Enter site name",
                                icon: Icons.map_outlined,
                              ),
                              const SizedBox(height: 12),
                              _buildCompactLabel("Remarks (Optional)"),
                              const SizedBox(height: 5),
                              _buildInputField(
                                controller: remarksController,
                                hint: "Add a note...",
                                icon: Icons.notes_rounded,
                                maxLines: 2,
                              ),
                              const SizedBox(height: 12),
                              _buildCompactLabel("Actual Distance (optional)"),
                              const SizedBox(height: 5),
                              _buildInputField(
                                controller: actualDistanceController,
                                hint: "Enter actual distance",
                                icon: Icons.straighten_outlined,
                                keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                                suffixText: "km",
                                selectAllOnFocus: true,
                              ),
                              // ── Additional Fields (expandable) ───────────────
                              const SizedBox(height: 10),
                              StatefulBuilder(
                                builder: (ctx, setExpanded) {
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // ── Expandable header ───────────────────
                                      GestureDetector(
                                        onTap: () {
                                          setExpanded(
                                                  () => _isAdditionalExpanded = !_isAdditionalExpanded);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryColor.withOpacity(0.05),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                                color: AppColors.primaryColor.withOpacity(0.2)),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(Icons.expand_more_rounded,
                                                  size: 18,
                                                  color: AppColors.primaryColor),
                                              const SizedBox(width: 8),
                                              Text(
                                                "Additional Details",
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.primaryColor,
                                                ),
                                              ),
                                              const Spacer(),
                                              Icon(
                                                _isAdditionalExpanded
                                                    ? Icons.keyboard_arrow_up
                                                    : Icons.keyboard_arrow_down,
                                                size: 18,
                                                color: AppColors.primaryColor,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // ── Expanded fields ─────────────────────
                                      if (_isAdditionalExpanded) ...[
                                        const SizedBox(height: 10),

                                        // Address
                                        _buildCompactLabel("Address"),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: addressController,
                                          hint: "Enter address",
                                          icon: Icons.location_city_outlined,
                                          maxLines: 2,
                                        ),
                                        const SizedBox(height: 10),

                                        // Contact Number
                                        _buildInputField(
                                          controller: contactNumberController,
                                          hint: "Enter contact number",
                                          icon: Icons.phone_outlined,
                                          keyboardType: TextInputType.phone,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.digitsOnly,
                                            LengthLimitingTextInputFormatter(10),
                                          ],
                                        ),
                                        const SizedBox(height: 10),

                                        // Category
                                        _buildCompactLabel("Category"),
                                        const SizedBox(height: 4),
                                        _buildInputField(
                                          controller: categoryController,
                                          hint: "Enter category",
                                          icon: Icons.category_outlined,
                                        ),
                                      ],
                                    ],
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              _buildCompactLabel("Time"),
                              const SizedBox(height: 5),
                              GestureDetector(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: selectedTime,
                                    builder: (ctx, child) => Theme(
                                      data: Theme.of(ctx).copyWith(
                                        colorScheme: ColorScheme.light(
                                            primary: AppColors.primaryColor),
                                      ),
                                      child: child!,
                                    ),
                                  );
                                  if (picked != null) {
                                    setStateSheet(() => selectedTime = picked);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 13),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(10),
                                    color: Colors.grey.shade50,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(Icons.access_time,
                                          size: 18, color: Colors.grey.shade600),
                                      const SizedBox(width: 10),
                                      Text(displayTime,
                                          style: TextStyle(
                                              fontSize: 13, color: Colors.grey.shade800)),
                                      const Spacer(),
                                      Icon(Icons.edit_outlined,
                                          size: 15, color: Colors.grey.shade400),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                             SizedBox(height: isEditMode ? 14 : 20),

                            // ── Action buttons (shared) ───────────────────
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => Navigator.of(sheetContext).pop(),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10)),
                                      side: BorderSide(color: Colors.grey.shade300),
                                    ),
                                    child: const Text("Cancel",
                                        style: TextStyle(
                                            color: Colors.grey,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: StatefulBuilder(
                                    builder: (btnCtx, setBtnState) {
                                      return ElevatedButton(
                                        onPressed: isSubmitting
                                            ? null
                                            : () async {
                                          // final customerEmpty =
                                          //     customerController.text.trim().isEmpty;
                                          // final siteEmpty =
                                          //     siteController.text.trim().isEmpty;
                                          //
                                          // if (customerEmpty && siteEmpty) {
                                          //   Fluttertoast.showToast(
                                          //     msg:
                                          //     "Please enter at least a Customer or Site.",
                                          //     toastLength: Toast.LENGTH_LONG,
                                          //     backgroundColor: Colors.red.shade600,
                                          //     textColor: Colors.white,
                                          //   );
                                          //   return;
                                          // }
                                          final customerEmpty =
                                              customerController.text.trim().isEmpty;

                                          final siteEmpty =
                                              siteController.text.trim().isEmpty;

                                          if (customerEmpty && siteEmpty) {
                                            Fluttertoast.showToast(
                                              msg: "Please enter at least a Customer or Site.",
                                              toastLength: Toast.LENGTH_LONG,
                                              backgroundColor: Colors.red.shade600,
                                              textColor: Colors.white,
                                            );
                                            return;
                                          }

// ── Phone number validation ─────────────────────
                                          final phone = contactNumberController.text.trim();

                                          if (phone.isNotEmpty) {
                                            final phoneRegex = RegExp(r'^[6-9]\d{9}$');

                                            if (!phoneRegex.hasMatch(phone)) {
                                              Fluttertoast.showToast(
                                                msg: "Please enter a valid 10-digit mobile number.",
                                                toastLength: Toast.LENGTH_LONG,
                                                backgroundColor: Colors.red.shade600,
                                                textColor: Colors.white,
                                              );
                                              return;
                                            }
                                          }

                                          if (!isEditMode && fetchedPosition == null) {
                                            Fluttertoast.showToast(
                                                msg: "Location unavailable. Tap retry.");
                                            return;
                                          }

                                          setBtnState(() => isSubmitting = true);

                                          Position? finalPos;
                                          if (isEditMode && fetchedPosition == null) {
                                            finalPos = null;
                                          } else {
                                            finalPos = await _getCurrentPosition() ??
                                                fetchedPosition;
                                          }

                                          final double finalLat = isEditMode
                                              ? (double.tryParse(
                                              existingVisit?["latitude"]
                                                  ?.toString() ??
                                                  "0") ??
                                              0.0)
                                              : (finalPos?.latitude ?? 0.0);

                                          final double finalLng = isEditMode
                                              ? (double.tryParse(
                                              existingVisit?["longitude"]
                                                  ?.toString() ??
                                                  "0") ??
                                              0.0)
                                              : (finalPos?.longitude ?? 0.0);

                                          final provider =
                                          Provider.of<SalesOrderProvider>(
                                              context,
                                              listen: false);

                                          // ── Use String? error pattern ─────────
                                          String? error;

                                          if (isEditMode) {
                                            error = await provider.updateSiteVisit(
                                              docName: docName!,
                                              customer: customerController.text.trim(),
                                              site: siteController.text.trim(),
                                              latitude: finalLat,
                                              longitude: finalLng,
                                              remarks: remarksController.text.trim().isEmpty
                                                  ? "" : remarksController.text.trim(),
                                              time: "$apiDate $apiTime",
                                              actualDistance: double.tryParse(
                                                  actualDistanceController.text.trim()),
                                              address: addressController.text.trim().isEmpty
                                                  ? null : addressController.text.trim(),        // ← add
                                              contactNumber: contactNumberController.text.trim().isEmpty
                                                  ? null : contactNumberController.text.trim(),  // ← add
                                              category: categoryController.text.trim().isEmpty
                                                  ? null : categoryController.text.trim(),       // ← add
                                            );
                                          } else {
                                            error = await provider.createSiteVisit(
                                              context: context,
                                              customer: customerController.text.trim(),
                                              site: siteController.text.trim(),
                                              latitude: finalLat,
                                              longitude: finalLng,
                                              remarks: remarksController.text.trim().isEmpty
                                                  ? "" : remarksController.text.trim(),
                                              time: "$apiDate $apiTime",
                                              actualDistance: double.tryParse(
                                                  actualDistanceController.text.trim()),
                                              address: addressController.text.trim().isEmpty
                                                  ? null : addressController.text.trim(),        // ← add
                                              contactNumber: contactNumberController.text.trim().isEmpty
                                                  ? null : contactNumberController.text.trim(),  // ← add
                                              category: categoryController.text.trim().isEmpty
                                                  ? null : categoryController.text.trim(),       // ← add
                                            );
                                          }
                                          setBtnState(() => isSubmitting = false);

                                          if (error == null) {
                                            // ── Success ───────────────────────────
                                            Navigator.of(sheetContext).pop();
                                            Fluttertoast.showToast(
                                              msg: isEditMode
                                                  ? "Site Visit updated successfully!"
                                                  : "Site Visit created successfully!",
                                              backgroundColor: Colors.green.shade600,
                                              textColor: Colors.white,
                                            );
                                          } else {
                                            // ── Show actual error in dialog ────────
                                            showDialog(
                                              context: context,
                                              builder: (ctx) => AlertDialog(
                                                shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                    BorderRadius.circular(14)),
                                                title: Row(
                                                  children: [
                                                    Icon(Icons.error_outline,
                                                        color: Colors.red.shade600),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      isEditMode
                                                          ? "Update Failed"
                                                          : "Create Failed",
                                                      style: const TextStyle(
                                                          fontSize: 15,
                                                          fontWeight: FontWeight.bold),
                                                    ),
                                                  ],
                                                ),
                                                content: Text(
                                                  error ?? "An unexpected error occurred.",
                                                  style: const TextStyle(fontSize: 13),
                                                ),
                                                actions: [
                                                  ElevatedButton(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                      AppColors.primaryColor,
                                                      shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                          BorderRadius.circular(8)),
                                                    ),
                                                    onPressed: () => Navigator.pop(ctx),
                                                    child: const Text("OK",
                                                        style: TextStyle(
                                                            color: Colors.white)),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.primaryColor,
                                          padding: const EdgeInsets.symmetric(vertical: 11),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(10)),
                                          elevation: 0,
                                        ),
                                        child: isSubmitting
                                            ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2, color: Colors.white))
                                            : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              isEditMode
                                                  ? Icons.save_outlined
                                                  : Icons.check_rounded,
                                              color: Colors.white,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              isEditMode ? "Update" : "Submit",
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
  Widget _buildCompactLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: Colors.black54,
        letterSpacing: 0.2,
      ),
    );
  }

  // Widget _buildInputField({
  //   required TextEditingController controller,
  //   required String hint,
  //   required IconData icon,
  //   TextInputType keyboardType = TextInputType.text,
  //   int maxLines = 1,
  //   String? suffixText,
  //   bool selectAllOnFocus = false,
  // }) {
  //   return Container(
  //     decoration: BoxDecoration(
  //       color: Colors.grey[50],
  //       borderRadius: BorderRadius.circular(10),
  //       border: Border.all(color: Colors.grey.shade200),
  //     ),
  //     child: TextField(
  //       controller: controller,
  //       keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
  //       maxLines: null,
  //       minLines: maxLines,
  //       textInputAction: maxLines > 1
  //           ? TextInputAction.newline
  //           : TextInputAction.done,
  //       style: const TextStyle(fontSize: 13),
  //       // ── Use onTap instead of FocusNode to select all ──
  //       onTap: selectAllOnFocus
  //           ? () {
  //         controller.selection = TextSelection(
  //           baseOffset: 0,
  //           extentOffset: controller.text.length,
  //         );
  //       }
  //           : null,
  //       decoration: InputDecoration(
  //         hintText: hint,
  //         hintStyle: TextStyle(color: Colors.grey[400], fontSize: 13),
  //         prefixIcon: Padding(
  //           padding: EdgeInsets.only(
  //               bottom: maxLines > 1 ? (maxLines - 1) * 20 : 0),
  //           child: Icon(icon, size: 18, color: Colors.grey[500]),
  //         ),
  //         suffixText: suffixText,
  //         suffixStyle: TextStyle(
  //           fontSize: 13,
  //           color: Colors.grey.shade500,
  //           fontWeight: FontWeight.w500,
  //         ),
  //         border: InputBorder.none,
  //         contentPadding:
  //         const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
  //       ),
  //     ),
  //   );
  // }
  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? suffixText,
    bool selectAllOnFocus = false,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: TextField(
        controller: controller,
        keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
        inputFormatters: inputFormatters,
        maxLines: null,
        minLines: maxLines,
        textInputAction: maxLines > 1
            ? TextInputAction.newline
            : TextInputAction.done,
        style: const TextStyle(fontSize: 13),

        // ── Use onTap instead of FocusNode to select all ──
        onTap: selectAllOnFocus
            ? () {
          controller.selection = TextSelection(
            baseOffset: 0,
            extentOffset: controller.text.length,
          );
        }
            : null,

        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: Colors.grey[400],
            fontSize: 13,
          ),
          prefixIcon: Padding(
            padding: EdgeInsets.only(
              bottom: maxLines > 1 ? (maxLines - 1) * 20 : 0,
            ),
            child: Icon(
              icon,
              size: 18,
              color: Colors.grey[500],
            ),
          ),
          suffixText: suffixText,
          suffixStyle: TextStyle(
            fontSize: 13,
            color: Colors.grey.shade500,
            fontWeight: FontWeight.w500,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 12,
            horizontal: 4,
          ),
        ),
      ),
    );
  }
  Future<String?> _showVehicleTypeDialog() async {
    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.directions_car_outlined,
                color: AppColors.primaryColor),
            const SizedBox(width: 8),
            const Text(
              "Select Vehicle Type",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _vehicleTypeOption(
              ctx,
              icon: Icons.two_wheeler,
              label: "Two Wheeler",
              value: "Two Wheeler",
            ),
            const SizedBox(height: 8),
            _vehicleTypeOption(
              ctx,
              icon: Icons.directions_car,
              label: "Four Wheeler",
              value: "Four Wheeler",
            ),
            const SizedBox(height: 8),
            _vehicleTypeOption(
              ctx,
              icon: Icons.more_horiz,
              label: "Other",
              value: "Other",
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text("Cancel",
                style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );
  }

  Widget _vehicleTypeOption(
      BuildContext ctx, {
        required IconData icon,
        required String label,
        required String value,
      }) {
    return InkWell(
      onTap: () => Navigator.pop(ctx, value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primaryColor),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w500),
            ),
            const Spacer(),
            Icon(Icons.chevron_right,
                size: 18, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();

    return Scaffold(
      // appBar: CommonAppBar(
      //   title: "Visit Log",
      //   automaticallyImplyLeading: true,
      //   backgroundColor: AppColors.primaryColor,
      //   actions: Consumer<SalesOrderProvider>(
      //     builder: (context, provider, _) {
      //       return Row(
      //         mainAxisSize: MainAxisSize.min,
      //         children: [
      //           // ── Only show save/submit when on Visit Log tab ──
      //           if (_currentIndex == 2) ...[
      //
      //             // 🆕 Re-open pending EEM submissions popup
      //             IconButton(
      //               tooltip: "Pending Submissions",
      //               onPressed: () => _showUnsubmittedEEMsPopupIfNeeded(force: true),
      //               icon: const Icon(Icons.notifications_active_outlined,
      //                   color: Colors.white),
      //             ),
      //           // ── Save icon ───────────────────────────────────
      //           IconButton(
      //             tooltip: provider.eemCreated ? "Update Expenses" : "Save Expenses",
      //             onPressed: provider.isEEMSaveLoading || provider.isEEMSubmitLoading
      //                 ? null
      //                 : () async {
      appBar: CommonAppBar(
        // 🆕 Title changes based on active tab
        title: switch (_currentIndex) {
          0 => "Visits Report",
          1 => "Checkin Log",
          _ => "Visit Log", // index 2
        },
        automaticallyImplyLeading: true,
        backgroundColor: AppColors.primaryColor,
        actions: _currentIndex == 0
        // 🆕 Reports tab → show the date filter icon
            ? IconButton(
          icon: const Icon(Icons.date_range, color: Colors.white),
          onPressed: () => _reportScreenKey.currentState?.openDateFilter(),
        )
        // Existing Visit Log actions (Consumer with save/submit/notification icons)
            : Consumer<SalesOrderProvider>(
          builder: (context, provider, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_currentIndex == 2) ...[
                  IconButton(
                    tooltip: "Pending Submissions",
                    onPressed: () => _showUnsubmittedEEMsPopupIfNeeded(force: true),
                    icon: const Icon(Icons.notifications_active_outlined,
                        color: Colors.white),
                  ),
                  IconButton(
                    tooltip: provider.eemCreated ? "Update Expenses" : "Save Expenses",
                    onPressed: provider.isEEMSaveLoading || provider.isEEMSubmitLoading
                        ? null
                        : () async {
                    // ── Start odometer validation ─────────────────
                    if (_startOdometer == null) {
                      Fluttertoast.showToast(
                        msg: "Please enter start odometer reading before saving.",
                        toastLength: Toast.LENGTH_LONG,
                        backgroundColor: Colors.red.shade600,
                        textColor: Colors.white,
                      );
                      return;
                    }

                    // ── Proceed with save ─────────────────────────
                    final expenses = _collectExpenses();

                    if (!provider.eemCreated) {
                      final pos = await _getCurrentPosition();
                      final ok = await provider.saveEEMExpenses(
                        expenses,
                        startOdometer: _startOdometer,
                        endOdometer: _endOdometer,
                        startLat: pos?.latitude,
                        startLong: pos?.longitude,
                      );

                      if (ok) {
                        final eem = await provider.apiService
                            ?.fetchLatestUnsubmittedEEM(provider.eemEmployee!);
                        if (eem != null) {
                          final savedRows = List<Map<String, dynamic>>.from(
                              eem["employee_expense_tracking"] ?? []);
                          setState(() {
                            for (int i = 0;
                            i < savedRows.length && i < expenseRows.length;
                            i++) {
                              expenseRows[i]["name"] = savedRows[i]["name"];
                            }
                          });
                        }
                      }

                      Fluttertoast.showToast(
                        msg: ok
                            ? "Expenses saved successfully!"
                            : "Failed to save expenses.",
                      );
                    } else {
                      final ok = await provider.saveEEMExpenses(
                        expenses,
                        startOdometer: _startOdometer,
                        endOdometer: _endOdometer,
                      );

                      if (ok) {
                        final eem = await provider.apiService
                            ?.fetchLatestUnsubmittedEEM(provider.eemEmployee!);
                        if (eem != null) {
                          final savedRows = List<Map<String, dynamic>>.from(
                              eem["employee_expense_tracking"] ?? []);
                          setState(() {
                            for (int i = 0;
                            i < savedRows.length && i < expenseRows.length;
                            i++) {
                              expenseRows[i]["name"] = savedRows[i]["name"];
                            }
                          });
                        }
                      }

                      Fluttertoast.showToast(
                        msg: ok
                            ? "Expenses saved successfully!"
                            : "Failed to save expenses.",
                      );
                    }
                  },
                  icon: provider.isEEMSaveLoading
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor:
                      AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : Icon(
                    provider.eemCreated
                        ? Icons.save_rounded
                        : Icons.save_outlined,
                    color: Colors.white,
                  ),
                ),

                // ── Submit icon — only after save ───────────────
                if (provider.eemCreated)
                  IconButton(
                    tooltip: "Submit Expenses",
                    onPressed: provider.isEEMSubmitLoading || provider.isEEMSaveLoading
                        ? null
                        : () async {
                      // ── End odometer validation ───────────────────
                      if (_endOdometer == null) {
                        Fluttertoast.showToast(
                          msg: "Please enter end odometer reading before submitting.",
                          toastLength: Toast.LENGTH_LONG,
                          backgroundColor: Colors.red.shade600,
                          textColor: Colors.white,
                        );
                        return;
                      }

                      // ── Start odometer sanity check ───────────────
                      if (_startOdometer != null &&
                          _endOdometer! <= _startOdometer!) {
                        Fluttertoast.showToast(
                          msg: "End odometer must be greater than start odometer.",
                          toastLength: Toast.LENGTH_LONG,
                          backgroundColor: Colors.red.shade600,
                          textColor: Colors.white,
                        );
                        return;
                      }

                      // ── Confirm dialog ────────────────────────────
                      final confirm = await _showConfirmDialog(
                        context: context,
                        title: "Submit Expenses",
                        message:
                        "Once submitted, this cannot be edited.\n\nDo you want to continue?",
                        confirmText: "Submit",
                        cancelText: "Cancel",
                      );
                      if (!confirm) return;

                      final expenses = _collectExpenses();
                      final ok = await provider.submitEEMExpenses(
                        expenses,
                        startOdometer: _startOdometer,
                        endOdometer: _endOdometer,
                      );

                      if (ok) {
                        setState(() {
                          expenseRows.clear();
                          _addExpenseRow();
                          _startOdometer = null;
                          _endOdometer = null;
                          _canSubmit = false;
                          eemName = null;
                          eemDate = null;
                          _activeTab = 0;
                          _vehicleType = null;
                        });
                        Fluttertoast.showToast(
                            msg: "Expenses submitted successfully!");
                      } else {
                        Fluttertoast.showToast(msg: "Failed to submit expenses.");
                      }
                    },
                    icon: provider.isEEMSubmitLoading
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor:
                        AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                        : const Icon(
                      Icons.check_circle_outline_rounded,
                      color: Colors.white,
                    ),
                  ),
            ],
              ],
            );
          },
        ),
      ),

      // --- MAIN BODY ---
      body: (_currentIndex == 0 || _currentIndex == 1)
          ? pages[_currentIndex]
          : GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          double velocity = details.primaryVelocity ?? 0;
          // Visit Log → Swipe Right → Report
          if (velocity > 0) setState(() => _currentIndex = 0);
          // Visit Log → Swipe Left → Checkin Log
          if (velocity < 0) setState(() => _currentIndex = 1);
        },
        child: _buildExpenseTrackerMainUI(),
      ),

      // ---- BOTTOM NAVIGATION ----
      bottomNavigationBar: SafeArea(
        child: Container(
          height: 70,
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _bottomNavItem(Icons.receipt_long, "Visits Report", 0),
              _bottomNavItem(Icons.location_on_outlined, "Visit Log", 2),
              _bottomNavItem(Icons.person, "Checkin Log", 1),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd-MM-yyyy').format(date);
  }

  Widget _buildExpenseTrackerMainUI() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── Odometer Section ──────────────────────────────────────────
          Consumer<SalesOrderProvider>(
            builder: (context, provider, _) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row(
                    //   children: [
                    //     Icon(Icons.speed, size: 16, color: AppColors.primaryColor),
                    //     const SizedBox(width: 6),
                    //     const Text(
                    //       "Odometer Readings",
                    //       style: TextStyle(
                    //         fontSize: 13,
                    //         fontWeight: FontWeight.w600,
                    //         color: Colors.black87,
                    //       ),
                    //     ),
                    //   ],
                    // ),
                    Row(
                      children: [
                        Icon(Icons.speed, size: 16, color: AppColors.primaryColor),
                        const SizedBox(width: 6),
                        const Text(
                          "Odometer Readings",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),

                        const Spacer(),

                        if (_vehicleType != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppColors.primaryColor.withOpacity(0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _vehicleType == "Two Wheeler"
                                      ? Icons.two_wheeler
                                      : _vehicleType == "Four Wheeler"
                                      ? Icons.directions_car
                                      : Icons.more_horiz,
                                  size: 14,
                                  color: AppColors.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _vehicleType!,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        if (_startOdometer != null) ...[
                          Expanded(
                            child: GestureDetector(
                              onTap: () async {
                                final value = await _showStartOdometerDialog(
                                  // title: "Edit Start Odometer",
                                  hint: "e.g. 12500",
                                  initialValue: _startOdometer,
                                );
                                if (value != null) {
                                  setState(() => _startOdometer = value);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.green.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.trip_origin,
                                        size: 14, color: Colors.green.shade600),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text("Start",
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.green.shade600,
                                                  fontWeight: FontWeight.w500)),
                                          Text(
                                              "${_startOdometer!.toStringAsFixed(0)} km",
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.green.shade800,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.edit_outlined,
                                        size: 13, color: Colors.green.shade400),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.arrow_forward,
                              size: 16, color: Colors.grey.shade400),
                          const SizedBox(width: 10),
                        ],
                        // if (_endOdometer != null)
                        //   Expanded(
                        //     child: GestureDetector(
                        //       onTap: () async {
                        //         final value = await _showOdometerInputDialog(
                        //           title: "Edit End Odometer",
                        //           hint: "e.g. 12800",
                        //           initialValue: _endOdometer,
                        //         );
                        //         if (value != null) {
                        //           if (_startOdometer != null &&
                        //               value <= _startOdometer!) {
                        //             Fluttertoast.showToast(
                        //               msg: "End must be greater than start odometer.",
                        //               backgroundColor: Colors.red.shade600,
                        //               textColor: Colors.white,
                        //             );
                        //             return;
                        //           }
                        //           setState(() => _endOdometer = value);
                        //         }
                        //       },
                        //       child: Container(
                        //         padding: const EdgeInsets.symmetric(
                        //             horizontal: 12, vertical: 10),
                        //         decoration: BoxDecoration(
                        //           color: Colors.orange.shade50,
                        //           borderRadius: BorderRadius.circular(8),
                        //           border: Border.all(color: Colors.orange.shade200),
                        //         ),
                        //         child: Row(
                        //           children: [
                        //             Icon(Icons.outlined_flag,
                        //                 size: 14, color: Colors.orange.shade600),
                        //             const SizedBox(width: 6),
                        //             Expanded(
                        //               child: Column(
                        //                 crossAxisAlignment: CrossAxisAlignment.start,
                        //                 children: [
                        //                   Text("Finish",
                        //                       style: TextStyle(
                        //                           fontSize: 10,
                        //                           color: Colors.orange.shade600,
                        //                           fontWeight: FontWeight.w500)),
                        //                   Text(
                        //                       "${_endOdometer!.toStringAsFixed(0)} km",
                        //                       style: TextStyle(
                        //                           fontSize: 13,
                        //                           color: Colors.orange.shade800,
                        //                           fontWeight: FontWeight.w600)),
                        //                 ],
                        //               ),
                        //             ),
                        //             Icon(Icons.edit_outlined,
                        //                 size: 13, color: Colors.orange.shade400),
                        //           ],
                        //         ),
                        //       ),
                        //     ),
                        //   ),
                        if (_endOdometer != null)
                          Expanded(
                            child: GestureDetector(
                              // onTap: () async {
                              //   final result = await _showEndOdometerDialog(
                              //     initialValue: _endOdometer,
                              //     initialActualEndDistance: _actualEndDistance,  // ← pass
                              //     initialEndNarration: _endNarration,
                              //   );
                              //   if (result != null) {
                              //     if (_startOdometer != null &&
                              //         result.odometer <= _startOdometer!) {
                              //       Fluttertoast.showToast(
                              //         msg: "End must be greater than start odometer.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //       return;
                              //     }
                              //
                              //     showDialog(
                              //       context: context,
                              //       barrierDismissible: false,
                              //       builder: (_) =>
                              //       const Center(child: CircularProgressIndicator()),
                              //     );
                              //
                              //     final pos = await _getCurrentPosition();
                              //
                              //     if (mounted)
                              //       Navigator.of(context, rootNavigator: true).pop();
                              //
                              //     if (pos == null) {
                              //       Fluttertoast.showToast(
                              //         msg: "Could not fetch location. Please try again.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //       return;
                              //     }
                              //
                              //     final provider =
                              //     Provider.of<SalesOrderProvider>(context, listen: false);
                              //
                              //     final ok = await provider.updateEEMEnd(
                              //       endOdometer: result.odometer,
                              //       endLat: pos.latitude,
                              //       endLong: pos.longitude,
                              //       actualEndDistance: result.actualEndDistance,
                              //       endNarration: result.endNarration,
                              //     );
                              //
                              //     if (ok) {
                              //       setState(() {
                              //         _endOdometer = result.odometer;
                              //         _actualEndDistance = result.actualEndDistance;  // ← update
                              //         _endNarration = result.endNarration;            // ← update
                              //       });                              Fluttertoast.showToast(
                              //         msg: "End updated successfully!",
                              //         backgroundColor: Colors.green.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //     } else {
                              //       Fluttertoast.showToast(
                              //         msg: "Failed to update end. Please try again.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //     }
                              //   }
                              // },
                              onTap: () async {
                                final result = await _showEndOdometerDialog(
                                  initialValue: _endOdometer,
                                  initialActualEndDistance: _actualEndDistance,
                                  initialEndNarration: _endNarration,
                                );
                                if (result != null) {
                                  if (_startOdometer != null &&
                                      result.odometer! <= _startOdometer!) {
                                    Fluttertoast.showToast(
                                      msg: "End must be greater than start odometer.",
                                      backgroundColor: Colors.red.shade600,
                                      textColor: Colors.white,
                                    );
                                    return;
                                  }

                                  // ── Check if EEM is today's ─────────────────────
                                  final provider =
                                  Provider.of<SalesOrderProvider>(context, listen: false);
                                  final eemDateStr = provider.eemDate ?? "";
                                  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
                                  final isToday = eemDateStr == today;

                                  double? endLat;
                                  double? endLong;

                                  if (isToday) {
                                    showDialog(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (_) =>
                                      const Center(child: CircularProgressIndicator()),
                                    );

                                    final pos = await _getCurrentPosition();

                                    if (mounted)
                                      Navigator.of(context, rootNavigator: true).pop();

                                    if (pos == null) {
                                      Fluttertoast.showToast(
                                        msg: "Could not fetch location. Please try again.",
                                        backgroundColor: Colors.red.shade600,
                                        textColor: Colors.white,
                                      );
                                      return;
                                    }

                                    endLat = pos.latitude;
                                    endLong = pos.longitude;
                                  }

                                  final ok = await provider.updateEEMEnd(
                                    endOdometer: result.odometer,
                                    endLat: endLat ?? 0,
                                    endLong: endLong ?? 0,
                                    actualEndDistance: result.actualEndDistance,
                                    endNarration: result.endNarration,
                                  );

                                  if (ok) {
                                    setState(() {
                                      _endOdometer = result.odometer;
                                      _actualEndDistance = result.actualEndDistance;
                                      _endNarration = result.endNarration;
                                    });
                                    Fluttertoast.showToast(
                                      msg: "End updated successfully!",
                                      backgroundColor: Colors.green.shade600,
                                      textColor: Colors.white,
                                    );
                                  } else {
                                    Fluttertoast.showToast(
                                      msg: "Failed to update end. Please try again.",
                                      backgroundColor: Colors.red.shade600,
                                      textColor: Colors.white,
                                    );
                                  }
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.orange.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.orange.shade200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.outlined_flag,
                                        size: 14, color: Colors.orange.shade600),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text("Finish",
                                              style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.orange.shade600,
                                                  fontWeight: FontWeight.w500)),
                                          Text(
                                              "${_endOdometer!.toStringAsFixed(0)} km",
                                              style: TextStyle(
                                                  fontSize: 13,
                                                  color: Colors.orange.shade800,
                                                  fontWeight: FontWeight.w600)),
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.edit_outlined,
                                        size: 13, color: Colors.orange.shade400),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        if (_endOdometer == null)
                          Expanded(
                            child: ElevatedButton.icon(
                              // onPressed:
                              // (provider.isEEMSaveLoading || provider.isEEMEndLoading)
                              //     ? null
                              //     : () async {
                              //   final isStart = _startOdometer == null;
                              //
                              //   showDialog(
                              //     context: context,
                              //     barrierDismissible: false,
                              //     builder: (_) => const Center(
                              //         child: CircularProgressIndicator()),
                              //   );
                              //
                              //   bool canProceed;
                              //   if (isStart) {
                              //     canProceed = await provider.canCreateSiteVisit();
                              //   } else {
                              //     canProceed = await provider.canStopTracking();
                              //   }
                              //
                              //   if (mounted)
                              //     Navigator.of(context, rootNavigator: true).pop();
                              //
                              //   if (!canProceed) {
                              //     Fluttertoast.showToast(
                              //       msg: isStart
                              //           ? "Please check in today before starting."
                              //           : "Please check out before ending.",
                              //       toastLength: Toast.LENGTH_LONG,
                              //       backgroundColor: Colors.red.shade600,
                              //       textColor: Colors.white,
                              //     );
                              //     return;
                              //   }
                              //
                              //   if (isStart) {
                              //     // ── Step 0: Check if location services are enabled ──
                              //     bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
                              //     if (!serviceEnabled) {
                              //       final shouldOpenSettings = await showDialog<bool>(
                              //         context: context,
                              //         barrierDismissible: false,
                              //         builder: (ctx) => AlertDialog(
                              //           shape: RoundedRectangleBorder(
                              //               borderRadius: BorderRadius.circular(16)),
                              //           title: Row(
                              //             children: [
                              //               Icon(Icons.location_off, color: Colors.red.shade600),
                              //               const SizedBox(width: 8),
                              //               const Text("Location Disabled",
                              //                   style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              //             ],
                              //           ),
                              //           content: const Text(
                              //             "Please turn on your device's location services to start tracking.",
                              //           ),
                              //           actions: [
                              //             TextButton(
                              //               onPressed: () => Navigator.pop(ctx, false),
                              //               child: const Text("Cancel",
                              //                   style: TextStyle(color: Colors.grey)),
                              //             ),
                              //             ElevatedButton(
                              //               style: ElevatedButton.styleFrom(
                              //                 backgroundColor: AppColors.primaryColor,
                              //                 shape: RoundedRectangleBorder(
                              //                     borderRadius: BorderRadius.circular(10)),
                              //               ),
                              //               onPressed: () => Navigator.pop(ctx, true),
                              //               child: const Text("Open Settings",
                              //                   style: TextStyle(color: Colors.white)),
                              //             ),
                              //           ],
                              //         ),
                              //       );
                              //
                              //       if (shouldOpenSettings == true) {
                              //         await Geolocator.openLocationSettings();
                              //       }
                              //       return; // stop here regardless — user must retry after enabling
                              //     }
                              //     // // ── Step 1: Ask vehicle type first ────────
                              //     // final vehicleType = await _showVehicleTypeDialog();
                              //     // if (vehicleType == null) return; // cancelled
                              //     final vehicleType = await _showVehicleTypeDialog();
                              //     if (vehicleType == null) return;
                              //
                              //     setState(() {
                              //       _vehicleType = vehicleType;
                              //     });
                              //
                              //     // ── Step 2: Ask start odometer ────────────
                              //     final value = await _showOdometerInputDialog(
                              //       title: "Start Odometer",
                              //       hint: "e.g. 12500",
                              //     );
                              //
                              //     if (value == null) return;
                              //
                              //     setState(() => _startOdometer = value);
                              //
                              //     final pos = await _getCurrentPosition();
                              //     final expenses = _collectExpenses();
                              //     final startTimeStr =
                              //     DateFormat('yyyy-MM-dd HH:mm:ss')
                              //         .format(DateTime.now());
                              //
                              //     final ok = await provider.saveEEMExpenses(
                              //       expenses,
                              //       startOdometer: value,
                              //       startTime: startTimeStr,
                              //       startLat: pos?.latitude,
                              //       startLong: pos?.longitude,
                              //       vehicleType: vehicleType,  // ← added
                              //     );
                              //
                              //     Fluttertoast.showToast(
                              //       msg: ok
                              //           ? "Started successfully!"
                              //           : "Failed to start. Please try again.",
                              //       backgroundColor: ok
                              //           ? Colors.green.shade600
                              //           : Colors.red.shade600,
                              //       textColor: Colors.white,
                              //     );
                              //
                              //     if (!ok) {
                              //       setState(() {
                              //         _startOdometer = null;
                              //         _vehicleType = null;
                              //       });
                              //     }
                              //   } else {
                              //     // ── End flow ───────────────────────────────
                              //     final value = await _showOdometerInputDialog(
                              //       title: "End Odometer",
                              //       hint: "e.g. 12800",
                              //       initialValue: _startOdometer,
                              //     );
                              //
                              //     if (value == null) return;
                              //
                              //     if (_startOdometer != null &&
                              //         value <= _startOdometer!) {
                              //       Fluttertoast.showToast(
                              //         msg:
                              //         "End must be greater than start odometer.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //       return;
                              //     }
                              //
                              //     showDialog(
                              //       context: context,
                              //       barrierDismissible: false,
                              //       builder: (_) => const Center(
                              //           child: CircularProgressIndicator()),
                              //     );
                              //
                              //     final pos = await _getCurrentPosition();
                              //
                              //     if (mounted)
                              //       Navigator.of(context, rootNavigator: true)
                              //           .pop();
                              //
                              //     if (pos == null) {
                              //       Fluttertoast.showToast(
                              //         msg:
                              //         "Could not fetch location. Please try again.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //       return;
                              //     }
                              //
                              //     final ok = await provider.updateEEMEnd(
                              //       endOdometer: value,
                              //       endLat: pos.latitude,
                              //       endLong: pos.longitude,
                              //     );
                              //
                              //     if (ok) {
                              //       setState(() => _endOdometer = value);
                              //       Fluttertoast.showToast(
                              //         msg: "End recorded successfully!",
                              //         backgroundColor: Colors.green.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //     } else {
                              //       Fluttertoast.showToast(
                              //         msg:
                              //         "Failed to record end. Please try again.",
                              //         backgroundColor: Colors.red.shade600,
                              //         textColor: Colors.white,
                              //       );
                              //     }
                              //   }
                              // },
                              onPressed: (provider.isEEMSaveLoading || provider.isEEMEndLoading)
                                  ? null
                                  : () async {
                                final isStart = _startOdometer == null;

                                if (isStart) {
                                  // ── Check location service ────────────────
                                  bool serviceEnabled =
                                  await Geolocator.isLocationServiceEnabled();
                                  if (!serviceEnabled) {
                                    final shouldOpenSettings = await showDialog<bool>(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (ctx) => AlertDialog(
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(16)),
                                        title: Row(
                                          children: [
                                            Icon(Icons.location_off,
                                                color: Colors.red.shade600),
                                            const SizedBox(width: 8),
                                            const Text("Location Disabled",
                                                style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                        content: const Text(
                                          "Please turn on your device's location services to start tracking.",
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx, false),
                                            child: const Text("Cancel",
                                                style: TextStyle(color: Colors.grey)),
                                          ),
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.primaryColor,
                                              shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10)),
                                            ),
                                            onPressed: () => Navigator.pop(ctx, true),
                                            child: const Text("Open Settings",
                                                style: TextStyle(color: Colors.white)),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (shouldOpenSettings == true) {
                                      await Geolocator.openLocationSettings();
                                    }
                                    return;
                                  }

                                  // ── Vehicle type ──────────────────────────
                                  final vehicleType = await _showVehicleTypeDialog();
                                  if (vehicleType == null) return;

                                  // ── Start odometer ────────────────────────
                                  final value = await _showStartOdometerDialog(
                                    // title: "Start Odometer",
                                    hint: "e.g. 12500",
                                  );
                                  if (value == null) return;

                                  setState(() => _startOdometer = value);

                                  final pos = await _getCurrentPosition();
                                  final expenses = _collectExpenses();
                                  final startTimeStr = DateFormat('yyyy-MM-dd HH:mm:ss')
                                      .format(DateTime.now());

                                  final ok = await provider.saveEEMExpenses(
                                    expenses,
                                    startOdometer: value,
                                    startTime: startTimeStr,
                                    startLat: pos?.latitude,
                                    startLong: pos?.longitude,
                                    vehicleType: vehicleType,
                                  );

                                  Fluttertoast.showToast(
                                    msg: ok
                                        ? "Started successfully!"
                                        : "Failed to start. Please try again.",
                                    backgroundColor:
                                    ok ? Colors.green.shade600 : Colors.red.shade600,
                                    textColor: Colors.white,
                                  );

                                  if (!ok) setState(() => _startOdometer = null);
                                } else {
                                //   // ── End odometer ──────────────────────────
                                //   final value = await _showEndOdometerDialog(
                                //     // title: "End Odometer",
                                //     // hint: "e.g. 12800",
                                //     initialValue: _startOdometer,
                                //   );
                                //   if (value == null) return;
                                //
                                //   if (_startOdometer != null && value <= _startOdometer!) {
                                //     Fluttertoast.showToast(
                                //       msg: "End must be greater than start odometer.",
                                //       backgroundColor: Colors.red.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //     return;
                                //   }
                                //
                                //   showDialog(
                                //     context: context,
                                //     barrierDismissible: false,
                                //     builder: (_) =>
                                //     const Center(child: CircularProgressIndicator()),
                                //   );
                                //
                                //   final pos = await _getCurrentPosition();
                                //
                                //   if (mounted)
                                //     Navigator.of(context, rootNavigator: true).pop();
                                //
                                //   if (pos == null) {
                                //     Fluttertoast.showToast(
                                //       msg: "Could not fetch location. Please try again.",
                                //       backgroundColor: Colors.red.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //     return;
                                //   }
                                //
                                //   final ok = await provider.updateEEMEnd(
                                //     endOdometer: value,
                                //     endLat: pos.latitude,
                                //     endLong: pos.longitude,
                                //   );
                                //
                                //   if (ok) {
                                //     setState(() => _endOdometer = value);
                                //     Fluttertoast.showToast(
                                //       msg: "End recorded successfully!",
                                //       backgroundColor: Colors.green.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //   } else {
                                //     Fluttertoast.showToast(
                                //       msg: "Failed to record end. Please try again.",
                                //       backgroundColor: Colors.red.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //   }
                                // }
                                  // ── End odometer ──────────────────────────────
                                  final result = await _showEndOdometerDialog(
                                    initialValue: _startOdometer,
                                  );
                                  if (result == null) return;

                                  if (_startOdometer != null &&
                                      result.odometer! <= _startOdometer!) {
                                    Fluttertoast.showToast(
                                      msg: "End must be greater than start odometer.",
                                      backgroundColor: Colors.red.shade600,
                                      textColor: Colors.white,
                                    );
                                    return;
                                  }
                                //
                                //   showDialog(
                                //     context: context,
                                //     barrierDismissible: false,
                                //     builder: (_) =>
                                //     const Center(child: CircularProgressIndicator()),
                                //   );
                                //
                                //   final pos = await _getCurrentPosition();
                                //
                                //   if (mounted)
                                //     Navigator.of(context, rootNavigator: true).pop();
                                //
                                //   if (pos == null) {
                                //     Fluttertoast.showToast(
                                //       msg: "Could not fetch location. Please try again.",
                                //       backgroundColor: Colors.red.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //     return;
                                //   }
                                //
                                //   final ok = await provider.updateEEMEnd(
                                //     endOdometer: result.odometer,
                                //     endLat: pos.latitude,
                                //     endLong: pos.longitude,
                                //     actualEndDistance: result.actualEndDistance,  // ← new
                                //     endNarration: result.endNarration,            // ← new
                                //   );
                                //
                                //   if (ok) {
                                //     setState(() {
                                //       _endOdometer = result.odometer;
                                //       _actualEndDistance = result.actualEndDistance;  // ← store
                                //       _endNarration = result.endNarration;            // ← store
                                //     });                                    Fluttertoast.showToast(
                                //       msg: "End recorded successfully!",
                                //       backgroundColor: Colors.green.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //   } else {
                                //     Fluttertoast.showToast(
                                //       msg: "Failed to record end. Please try again.",
                                //       backgroundColor: Colors.red.shade600,
                                //       textColor: Colors.white,
                                //     );
                                //   }
                                // }
                                  // ── Check if EEM is today's ───────────────────────
                                  final eemDateStr = provider.eemDate ?? "";
                                  final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
                                  final isToday = eemDateStr == today;

                                  double? endLat;
                                  double? endLong;

                                  if (isToday) {
                                    showDialog(
                                      context: context,
                                      barrierDismissible: false,
                                      builder: (_) =>
                                      const Center(child: CircularProgressIndicator()),
                                    );

                                    final pos = await _getCurrentPosition();

                                    if (mounted)
                                      Navigator.of(context, rootNavigator: true).pop();

                                    if (pos == null) {
                                      Fluttertoast.showToast(
                                        msg: "Could not fetch location. Please try again.",
                                        backgroundColor: Colors.red.shade600,
                                        textColor: Colors.white,
                                      );
                                      return;
                                    }

                                    endLat = pos.latitude;
                                    endLong = pos.longitude;
                                  }

                                  final ok = await provider.updateEEMEnd(
                                    endOdometer: result.odometer,
                                    endLat: endLat ?? 0,
                                    endLong: endLong ?? 0,
                                    actualEndDistance: result.actualEndDistance,
                                    endNarration: result.endNarration,
                                  );

                                  if (ok) {
                                    setState(() {
                                      _endOdometer = result.odometer;
                                      _actualEndDistance = result.actualEndDistance;
                                      _endNarration = result.endNarration;
                                    });
                                    Fluttertoast.showToast(
                                      msg: "End recorded successfully!",
                                      backgroundColor: Colors.green.shade600,
                                      textColor: Colors.white,
                                    );
                                  } else {
                                    Fluttertoast.showToast(
                                      msg: "Failed to record end. Please try again.",
                                      backgroundColor: Colors.red.shade600,
                                      textColor: Colors.white,
                                    );
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _startOdometer == null
                                    ? AppColors.primaryColor
                                    : Colors.orange.shade600,
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                                elevation: 0,
                              ),
                              icon: (provider.isEEMSaveLoading || provider.isEEMEndLoading)
                                  ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                                  : Icon(
                                _startOdometer == null
                                    ? Icons.trip_origin
                                    : Icons.outlined_flag,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: Text(
                                _startOdometer == null ? "Start" : "End",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (_startOdometer != null && _endOdometer != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(Icons.route, size: 13, color: Colors.green.shade600),
                          const SizedBox(width: 4),
                          Text(
                            "Total: ${(_endOdometer! - _startOdometer!).toStringAsFixed(1)} km",
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.green.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 12),

// ── Tab Row ───────────────────────────────────────────────────
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // ── Row 1: Tabs + EEM badge ───────────────────────
              Row(
                children: [

                  // Site Visits tab
                  GestureDetector(
                    onTap: () => setState(() => _activeTab = 0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: _activeTab == 0
                            ? AppColors.primaryColor
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _activeTab == 0
                              ? AppColors.primaryColor
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined,
                              size: 14,
                              color: _activeTab == 0
                                  ? Colors.white
                                  : Colors.grey.shade600),
                          const SizedBox(width: 5),
                          Text(
                            "Site Visits",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _activeTab == 0
                                  ? Colors.white
                                  : Colors.grey.shade700,
                            ),
                          ),
                          Consumer<SalesOrderProvider>(
                            builder: (context, provider, _) {
                              final count = provider.todaySiteVisits.length;
                              if (count == 0) return const SizedBox.shrink();
                              return Container(
                                margin: const EdgeInsets.only(left: 5),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: _activeTab == 0
                                      ? Colors.white.withOpacity(0.3)
                                      : AppColors.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  "$count",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _activeTab == 0
                                        ? Colors.white
                                        : AppColors.primaryColor,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  // Expenses tab
                  GestureDetector(
                    onTap: () => setState(() => _activeTab = 1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: _activeTab == 1
                            ? AppColors.primaryColor
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _activeTab == 1
                              ? AppColors.primaryColor
                              : Colors.grey.shade300,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 14,
                              color: _activeTab == 1
                                  ? Colors.white
                                  : Colors.grey.shade600),
                          const SizedBox(width: 5),
                          Text(
                            "Expenses",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: _activeTab == 1
                                  ? Colors.white
                                  : Colors.grey.shade700,
                            ),
                          ),
                          Builder(builder: (context) {
                            final count = expenseRows
                                .where((e) =>
                            (e["type"]?.text ?? "").isNotEmpty &&
                                (e["amount"]?.text ?? "").isNotEmpty)
                                .length;
                            if (count == 0) return const SizedBox.shrink();
                            return Container(
                              margin: const EdgeInsets.only(left: 5),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: _activeTab == 1
                                    ? Colors.white.withOpacity(0.3)
                                    : AppColors.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                "$count",
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: _activeTab == 1
                                      ? Colors.white
                                      : AppColors.primaryColor,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),

                  const Spacer(),

                  // ── EEM name badge (left of spacer end) ──────────
                  Consumer<SalesOrderProvider>(
                    builder: (context, provider, _) {
                      if (provider.isEEMRestoring) {
                        return const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2));
                      }

                      if (widget.isEditMode && eemDate != null) {
                        return Text(
                          _formatDate(eemDate!),
                          style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                              fontWeight: FontWeight.w500),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                ],
              ),

              // ── Row 2: Site visit actions (only on Site Visits tab) ──
              const SizedBox(height: 6),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [

                  // Add Site Visit only for Site Visits tab
                  if (_activeTab == 0) ...[
                    IconButton(
                      icon: Icon(
                        Icons.add_location_alt,
                        size: 20,
                        color: AppColors.primaryColor,
                      ),
                      tooltip: "Create Site Visit",
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      // onPressed: () async {
                      //   final provider =
                      //   Provider.of<SalesOrderProvider>(
                      //     context,
                      //     listen: false,
                      //   );
                      //
                      //   showDialog(
                      //     context: context,
                      //     barrierDismissible: false,
                      //     builder: (_) =>
                      //     const Center(
                      //       child: CircularProgressIndicator(),
                      //     ),
                      //   );
                      //
                      //   final canCreate =
                      //   await provider.canCreateSiteVisit();
                      //
                      //   if (mounted) {
                      //     Navigator.of(
                      //       context,
                      //       rootNavigator: true,
                      //     ).pop();
                      //   }
                      //
                      //   if (!canCreate) {
                      //     Fluttertoast.showToast(
                      //       msg:
                      //       "Please check in today before creating a site visit.",
                      //       toastLength: Toast.LENGTH_LONG,
                      //       backgroundColor: Colors.red,
                      //       textColor: Colors.white,
                      //     );
                      //     return;
                      //   }
                      //
                      //   _showCreateSiteVisitDialog();
                      // },
                      onPressed: () async {
                        final provider =
                        Provider.of<SalesOrderProvider>(context, listen: false);

                        // ── Must have started odometer (EEM created) ──────
                        if (!provider.eemCreated || provider.eemDocName == null) {
                          Fluttertoast.showToast(
                            msg: "Please start the odometer before creating a site visit.",
                            toastLength: Toast.LENGTH_LONG,
                            backgroundColor: Colors.red.shade600,
                            textColor: Colors.white,
                          );
                          return;
                        }

                        // ── Must not have ended odometer ──────────────────
                        if (_endOdometer != null) {
                          Fluttertoast.showToast(
                            msg: "Site visits cannot be created after ending the odometer.",
                            toastLength: Toast.LENGTH_LONG,
                            backgroundColor: Colors.red.shade600,
                            textColor: Colors.white,
                          );
                          return;
                        }

                        _showCreateSiteVisitDialog();
                      },
                    ),

                    const SizedBox(width: 12),
                  ],

                  // Refresh available in BOTH tabs
                  Consumer<SalesOrderProvider>(
                    builder: (context, provider, _) =>
                    provider.isSiteVisitsLoading
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                        : IconButton(
                      icon: Icon(
                        Icons.refresh,
                        size: 20,
                        color: AppColors.primaryColor,
                      ),
                      tooltip: _activeTab == 0
                          ? "Refresh Site Visits"
                          : "Refresh Expenses",
                      onPressed: () async {
                        if (_activeTab == 0) {
                          await provider.fetchTodaySiteVisits();
                        } else {
                          // Refresh expenses data here
                          // await _refreshExpenses();
                        }
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                ],
              ),
              if (widget.isEditMode && eemName != null) ...[
                const SizedBox(height: 4),
                Text(
                  eemName!,
                  style: const TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                      fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),

          const SizedBox(height: 8),

          // ── Tab Content ───────────────────────────────────────────────
          Expanded(
            child: _activeTab == 0
                ? _buildSiteVisitsTab()
                : _buildExpensesTab(),
          ),
        ],
      ),
    );
  }

// ── Site Visits Tab ───────────────────────────────────────────────────────────
  Widget _buildSiteVisitsTab() {
    return Consumer<SalesOrderProvider>(
      builder: (context, provider, _) {
        if (provider.isSiteVisitsLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (provider.todaySiteVisits.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.location_off_outlined,
                    size: 40, color: Colors.grey.shade300),
                const SizedBox(height: 8),
                const Text(
                  "No site visits today",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: provider.todaySiteVisits.length,
          itemBuilder: (context, index) =>
              _todaySiteVisitCard(provider.todaySiteVisits[index]),
        );
      },
    );
  }

// ── Expenses Tab ──────────────────────────────────────────────────────────────
  Widget _buildExpensesTab() {
    return Column(
      children: [
        Expanded(
          child: expenseRows.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.receipt_outlined,
                    size: 40, color: Colors.grey.shade300),
                const SizedBox(height: 8),
                const Text(
                  "No expenses added",
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          )
              : ListView.builder(
            itemCount: expenseRows.length,
            itemBuilder: (context, index) => _expenseRow(index),
          ),
        ),

        const SizedBox(height: 4),

        // ── Add + Save + Submit row ───────────────────────
        Consumer<SalesOrderProvider>(
          builder: (context, provider, _) {
            return Row(
              children: [
                IconButton(
                  icon: Icon(Icons.add_circle,
                      color: AppColors.primaryColor, size: 28),
                  onPressed: _addExpenseRow,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _todaySiteVisitCard(Map<String, dynamic> visit) {
    final customer = visit["customer"]?.toString().trim() ?? "";
    final site = visit["site"]?.toString().trim() ??
        visit["site_lat"]?.toString() ??
        "";
    final eemName = visit["_eem_name"] ??
        Provider.of<SalesOrderProvider>(context, listen: false).eemDocName ??
        "";

    // ── Actual distance + distance travelled ─────────────
    final actualDistance = visit["actual_distance"]?.toString().trim() ?? "";
    final distanceTravelled =
        visit["distance_travelled"]?.toString().trim() ?? "";

    // ── Parse checkin_time ────────────────────────────────
    String displayTime = "";
    try {
      final rawTime = visit["checkin_time"]?.toString().trim() ?? "";
      if (rawTime.isNotEmpty) {
        final parts = rawTime.split(':');
        if (parts.length >= 2) {
          final hour = int.parse(parts[0]);
          final minute = int.parse(parts[1]);
          final tod = TimeOfDay(hour: hour, minute: minute);
          final now = DateTime.now();
          final dt = DateTime(
              now.year, now.month, now.day, tod.hour, tod.minute);
          displayTime = DateFormat('hh:mm a').format(dt);
        }
      }
    } catch (_) {}

    // ── Coordinates ───────────────────────────────────────
    final double? lat =
    double.tryParse(visit["site_lat"]?.toString() ?? "");
    final double? lng =
    double.tryParse(visit["site_long"]?.toString() ?? "");

    return InkWell(
      onTap: () => _showCreateSiteVisitDialog(existingVisit: {
        ...visit,
        "latitude": lat,
        "longitude": lng,
        "name": visit["name"],
        "checkin_time": visit["checkin_time"],
      }),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding:
        const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Icon ───────────────────────────────────────
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.location_on,
                  color: AppColors.primaryColor, size: 18),
            ),
            const SizedBox(width: 12),

            // ── Customer + Site + Time + Distance ──────────
// ── Customer + Site + Time + Distance ──────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Primary text
                  Text(
                    customer.isNotEmpty ? customer : site,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(height: 4),

                  // ── Single compact info row ───────────────
                  Row(
                    children: [
                      // Site
                      if (customer.isNotEmpty && site.isNotEmpty) ...[
                        Icon(Icons.map_outlined,
                            size: 11, color: Colors.grey.shade500),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            site,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                        if (displayTime.isNotEmpty ||
                            (actualDistance.isNotEmpty &&
                                actualDistance != "0" &&
                                actualDistance != "0.0"))
                          Padding(
                            padding:
                            const EdgeInsets.symmetric(horizontal: 4),
                            child: Text("·",
                                style: TextStyle(
                                    color: Colors.grey.shade400,
                                    fontSize: 11)),
                          ),
                      ],

                      // Checkin time
                      if (displayTime.isNotEmpty) ...[
                        Icon(Icons.access_time,
                            size: 11, color: Colors.grey.shade500),
                        const SizedBox(width: 3),
                        Text(
                          displayTime,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (actualDistance.isNotEmpty &&
                            actualDistance != "0" &&
                            actualDistance != "0.0")
                          Padding(
                            padding:
                            const EdgeInsets.symmetric(horizontal: 4),
                            child: Text("·",
                                style: TextStyle(
                                    color: Colors.grey.shade400,
                                    fontSize: 11)),
                          ),
                      ],

                      // Actual distance
                      if (actualDistance.isNotEmpty &&
                          actualDistance != "0" &&
                          actualDistance != "0.0") ...[
                        Icon(Icons.straighten_outlined,
                            size: 11, color: Colors.grey.shade500),
                        const SizedBox(width: 3),
                        Text(
                          "$actualDistance km",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            // // ── Delete icon ────────────────────────────────
            // GestureDetector(
            //   onTap: () async {
            //     final rowName = visit["name"];
            //     if (rowName == null) return;
            //
            //     final confirm = await showDialog<bool>(
            //       context: context,
            //       builder: (ctx) => AlertDialog(
            //         shape: RoundedRectangleBorder(
            //             borderRadius: BorderRadius.circular(14)),
            //         title: const Text("Delete Site Visit"),
            //         content: Text(
            //           "Are you sure you want to delete this site visit"
            //               "${customer.isNotEmpty ? ' for $customer' : ''}?",
            //         ),
            //         actions: [
            //           TextButton(
            //             onPressed: () => Navigator.pop(ctx, false),
            //             child: const Text("Cancel"),
            //           ),
            //           ElevatedButton(
            //             style: ElevatedButton.styleFrom(
            //               backgroundColor: Colors.red,
            //               shape: RoundedRectangleBorder(
            //                   borderRadius: BorderRadius.circular(8)),
            //             ),
            //             onPressed: () => Navigator.pop(ctx, true),
            //             child: const Text("Delete",
            //                 style: TextStyle(color: Colors.white)),
            //           ),
            //         ],
            //       ),
            //     );
            //
            //     if (confirm != true) return;
            //
            //     final provider = Provider.of<SalesOrderProvider>(
            //         context,
            //         listen: false);
            //     final success =
            //     await provider.deleteSiteVisit(rowName);
            //     Fluttertoast.showToast(
            //       msg: success
            //           ? "Site Visit deleted successfully!"
            //           : "Failed to delete Site Visit.",
            //     );
            //   },
            //   child: Container(
            //     padding: const EdgeInsets.all(6),
            //     decoration: BoxDecoration(
            //       color: Colors.red.shade50,
            //       borderRadius: BorderRadius.circular(8),
            //     ),
            //     child: Icon(
            //       Icons.delete_outline_rounded,
            //       size: 18,
            //       color: Colors.red.shade400,
            //     ),
            //   ),
            // ),
          ],
        ),
      ),
    );
  }
  // --- CUSTOMER CARD ---

  String formatCheckInDateTime(String? rawDate) {
    if (rawDate == null || rawDate.isEmpty) return "";

    try {
      final parsed = DateTime.parse(rawDate);

      // dd-MM-yyyy HH:mm (24-hour format)
      return DateFormat('dd-MM-yyyy HH:mm').format(parsed);
    } catch (e) {
      return rawDate;
    }
  }


  Future<void> _handleFileAttachment(
      int index,
      SalesOrderProvider provider,
      ) async {
    try {
      final rowName = expenseRows[index]["name"];

      // ⛔ Must have ERP child row name
      if (rowName == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Save expense before attaching file"),
          ),
        );
        return;
      }

      // 1️⃣ Choose source
      final source = await showModalBottomSheet<String>(
        context: context,
        builder: (_) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Gallery (Image)'),
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: const Text('Camera'),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.picture_as_pdf),
                title: const Text('PDF Document'),
                onTap: () => Navigator.pop(context, 'pdf'),
              ),
            ],
          ),
        ),
      );

      if (source == null) return;
      // 2️⃣ Pick file

      File? file;

      if (source == 'camera') {
        file = await provider.pickFile(fromCamera: true);
      } else if (source == 'gallery') {
        file = await provider.pickFile(fromCamera: false);
      } else if (source == 'pdf') {
        file = await provider.pickDocument(); // 🔴 PDF support
      }

      if (file == null) return;

      setState(() {
        expenseRows[index]["attachmentFile"] = file;
      });

      // 3️⃣ Upload file (CORRECT)
      final fileUrl = await provider.uploadExpenseFile(
        file,
        expenseRowName: rowName,
      );

      if (fileUrl != null) {
        setState(() {
          expenseRows[index]["attachment"] = fileUrl;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File uploaded successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // Upload failed
        setState(() {
          expenseRows[index]["attachmentFile"] = null;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File upload failed'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error handling file attachment: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }


// Helper method to get attachment name
  String _getAttachmentName(int index) {
    if (expenseRows[index]["attachmentFile"] != null) {
      final file = expenseRows[index]["attachmentFile"] as File;
      return file.path.split('/').last;
    } else if (expenseRows[index]["attachment"] != null) {
      final url = expenseRows[index]["attachment"] as String;
      return url.split('/').last;
    }
    return '';
  }

  Future<void> _showAmountDialog(int index, String expenseType) async {
    final amountController = TextEditingController(
      text: expenseRows[index]["amount"]?.text ?? "",
    );

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.receipt_outlined, color: AppColors.primaryColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                expenseType,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: TextField(
          controller: amountController,
          autofocus: true,
          keyboardType:
          const TextInputType.numberWithOptions(decimal: true),
          onTap: () {
            amountController.selection = TextSelection(
              baseOffset: 0,
              extentOffset: amountController.text.length,
            );
          },
          decoration: InputDecoration(
            hintText: "0.00",
            hintStyle: TextStyle(color: Colors.grey.shade400),
            prefixText: "₹ ",
            prefixStyle: TextStyle(
                color: AppColors.primaryColor,
                fontWeight: FontWeight.w600),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.primaryColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 13),
            isDense: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text("Cancel",
                style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(
                  horizontal: 20, vertical: 10),
            ),
            onPressed: () {
              final val = amountController.text.trim();
              if (val.isEmpty || double.tryParse(val) == null) {
                Fluttertoast.showToast(
                    msg: "Please enter a valid amount.");
                return;
              }
              Navigator.pop(ctx, val);
            },
            child: const Text("Confirm",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() {
        expenseRows[index]["amount"]?.text = result;
      });
    }
  }


  Widget _expenseRow(int index) {
    final provider =
    Provider.of<SalesOrderProvider>(context, listen: false);

    final amount = expenseRows[index]["amount"]?.text ?? "";

    final hasAmount =
        amount.isNotEmpty && double.tryParse(amount) != null;

    final hasAttachment =
        expenseRows[index]["attachment"] != null ||
            expenseRows[index]["attachmentFile"] != null;

    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 3,
      ),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [

          // HEADER
          Row(
            children: [

              Expanded(
                child: FutureBuilder<List<String>>(
                  future: provider.fetchExpenseTypes(""),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const SizedBox(
                        height: 28,
                        child: Center(
                          child: SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                            ),
                          ),
                        ),
                      );
                    }

                    return DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: expenseRows[index]["type"]
                            .text
                            .isNotEmpty
                            ? expenseRows[index]["type"].text
                            : null,
                        hint: const Text(
                          "Expense Type",
                          style: TextStyle(fontSize: 12),
                        ),
                        items: snapshot.data!
                            .map(
                              (e) => DropdownMenuItem(
                            value: e,
                            child: Text(
                              e,
                              overflow:
                              TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                            .toList(),
                        onChanged: (value) async {
                          setState(() {
                            expenseRows[index]["type"]
                                .text = value ?? "";
                          });

                          if (value != null) {
                            await _showAmountDialog(
                              index,
                              value,
                            );
                          }
                        },
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(width: 6),

              GestureDetector(
                onTap: () {
                  final type =
                      expenseRows[index]["type"]?.text ??
                          "";

                  if (type.isEmpty) {
                    Fluttertoast.showToast(
                      msg:
                      "Please select an expense type first",
                    );
                    return;
                  }

                  _showAmountDialog(index, type);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryColor
                        .withOpacity(.08),
                    borderRadius:
                    BorderRadius.circular(6),
                  ),
                  child: Text(
                    hasAmount
                        ? "₹$amount"
                        : "₹0",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryColor,
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 4),

              InkWell(
                onTap: provider.isUploadingFile
                    ? null
                    : () async {
                  await _handleFileAttachment(
                    index,
                    provider,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    hasAttachment
                        ? Icons.attach_file
                        : Icons.attach_file_outlined,
                    size: 18,
                    color: hasAttachment
                        ? AppColors.primaryColor
                        : Colors.grey,
                  ),
                ),
              ),

              InkWell(
                onTap: () {
                  if (expenseRows.length > 1) {
                    _removeExpenseRow(index);
                  }
                },
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(
                    Icons.close,
                    size: 18,
                    color: Colors.red,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          // DESCRIPTION
          TextFormField(
            controller:
            expenseRows[index]["description"],
            maxLines: 1,
            style: const TextStyle(
              fontSize: 12,
            ),
            decoration: InputDecoration(
              hintText: "Description",
              isDense: true,
              contentPadding:
              const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 8,
              ),
              border: OutlineInputBorder(
                borderRadius:
                BorderRadius.circular(8),
              ),
            ),
          ),

          // ATTACHMENT NAME
          if (hasAttachment)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.description_outlined,
                    size: 12,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),

                  Expanded(
                    child: Text(
                      _getAttachmentName(index),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.grey,
                      ),
                    ),
                  ),

                  InkWell(
                    onTap: () {
                      setState(() {
                        expenseRows[index]["attachment"] = null;
                        expenseRows[index]["attachmentFile"] = null;
                      });
                    },
                    child: const Icon(
                      Icons.cancel,
                      size: 14,
                      color: Colors.red,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
  Widget _bottomNavItem(IconData icon, String label, int index) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() => _currentIndex = index);
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: isSelected ? AppColors.primaryColor : Colors.grey),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: isSelected ? AppColors.primaryColor : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _wrapSwipe(Widget screen, int index) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        double velocity = details.primaryVelocity ?? 0;

        if (index == 0) {
          // Report → Swipe Left → Visit Log
          if (velocity < 0) setState(() => _currentIndex = 2);
        }

        if (index == 1) {
          // Checkin Log → Swipe Right → Visit Log
          if (velocity > 0) setState(() => _currentIndex = 2);
        }
      },
      child: Container(
        width: double.infinity,
        height: double.infinity,
        child: screen,
      ),
    );
  }
}

// class _CustomerSearchField extends StatefulWidget {
//   final ValueChanged<String> onSelected;
//   final String initialValue;
//   const _CustomerSearchField({
//     required this.onSelected,
//     this.initialValue = "",
//   });
class _CustomerSearchField extends StatefulWidget {
  final ValueChanged<String> onSelected;
  final ValueChanged<Data?>? onCustomerSelected;
  final String initialValue;

  const _CustomerSearchField({
    required this.onSelected,
    this.onCustomerSelected,
    this.initialValue = "",
  });
  @override
  State<_CustomerSearchField> createState() => _CustomerSearchFieldState();
}

class _CustomerSearchFieldState extends State<_CustomerSearchField> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<Data> _results = [];
  List<Data> _nearbyCustomers = [];
  bool _isSearching = false;
  bool _showDropdown = false;
  String? _selectedCustomer;
  Timer? _debounce;

  // Filter mode
  bool _isNearbyMode = false;
  bool _isFetchingNearby = false;
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    if (widget.initialValue.isNotEmpty) {
      _searchController.text = widget.initialValue;
      _selectedCustomer = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  // ── Nearby filter ─────────────────────────────────────────────────────
  List<Data> _filterNearbyCustomers(
      List<Data> allCustomers,
      double userLat,
      double userLon, {
        double radiusInMeters = 150,
      }) {
    return allCustomers.where((c) {
      final lat = double.tryParse(c.latitude ?? '');
      final lon = double.tryParse(c.longitude ?? '');
      if (lat == null || lon == null) return false;
      final distance =
      Geolocator.distanceBetween(userLat, userLon, lat, lon);
      return distance <= radiusInMeters;
    }).toList();
  }

  Future<void> _loadNearbyCustomers() async {
    setState(() {
      _isFetchingNearby = true;
      _showDropdown = false;
      _results = [];
    });

    try {
      // Get user location
      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
      } catch (_) {}

      if (pos == null) {
        Fluttertoast.showToast(
          msg: "Could not fetch your location for nearby search.",
          backgroundColor: Colors.red.shade600,
          textColor: Colors.white,
        );
        setState(() {
          _isNearbyMode = false;
          _isFetchingNearby = false;
        });
        return;
      }

      _userPosition = pos;

      // Fetch all customers then filter
      final provider =
      Provider.of<SalesOrderProvider>(context, listen: false);
      await provider.fetchCustomers(context);
      final allCustomers = provider.customerr;

      final nearby = _filterNearbyCustomers(
        allCustomers,
        pos.latitude,
        pos.longitude,
      );

      setState(() {
        _nearbyCustomers = nearby;
        _results = nearby;
        _showDropdown = true;
        _isFetchingNearby = false;
      });
    } catch (e) {
      debugPrint('_loadNearbyCustomers Error: $e');
      setState(() {
        _isFetchingNearby = false;
        _isNearbyMode = false;
      });
    }
  }

  // ── Search ────────────────────────────────────────────────────────────
  void _onSearchChanged(String query) {
    _debounce?.cancel();

    if (query.trim().isEmpty) {
      setState(() {
        // In nearby mode show nearby list, else hide
        _results = _isNearbyMode ? _nearbyCustomers : [];
        _showDropdown = _isNearbyMode && _nearbyCustomers.isNotEmpty;
      });
      return;
    }

    if (_isNearbyMode) {
      // Filter already-loaded nearby list locally
      final filtered = _nearbyCustomers
          .where((c) =>
      (c.name ?? "")
          .toLowerCase()
          .contains(query.trim().toLowerCase()) ||
          (c.customerName ?? "")
              .toLowerCase()
              .contains(query.trim().toLowerCase()))
          .toList();
      setState(() {
        _results = filtered;
        _showDropdown = true;
      });
      return;
    }

    // All mode — API search with debounce
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _isSearching = true);

      final provider =
      Provider.of<SalesOrderProvider>(context, listen: false);
      final result = await provider.searchCustomer(query.trim(), context);

      if (mounted) {
        setState(() {
          _results = result?.data ?? [];
          _isSearching = false;
          _showDropdown = true;
        });
      }
    });
  }

  // void _selectCustomer(Data customer) {
  //   final name = customer.name ?? "";
  //   setState(() {
  //     _selectedCustomer = name;
  //     _searchController.text = name;
  //     _showDropdown = false;
  //     _results = [];
  //   });
  //   _focusNode.unfocus();
  //   widget.onSelected(name);
  // }
  void _selectCustomer(Data customer) {
    final name = customer.name ?? "";

    setState(() {
      _selectedCustomer = name;
      _searchController.text = name;
      _showDropdown = false;
      _results = [];
    });

    _focusNode.unfocus();

    // Existing callback
    widget.onSelected(name);

    // New callback with complete customer details
    widget.onCustomerSelected?.call(customer);
  }
  // void _clearSelection() {
  //   setState(() {
  //     _selectedCustomer = null;
  //     _searchController.clear();
  //     _showDropdown = _isNearbyMode && _nearbyCustomers.isNotEmpty;
  //     _results = _isNearbyMode ? _nearbyCustomers : [];
  //   });
  //   widget.onSelected("");
  // }
  void _clearSelection() {
    setState(() {
      _selectedCustomer = null;
      _searchController.clear();
      _showDropdown =
          _isNearbyMode && _nearbyCustomers.isNotEmpty;
      _results =
      _isNearbyMode ? _nearbyCustomers : [];
    });

    widget.onSelected("");

    // Clear customer details in parent
    widget.onCustomerSelected?.call(null);
  }

  // ── Toggle nearby / all ───────────────────────────────────────────────
  Future<void> _toggleMode(bool nearbyMode) async {
    if (_selectedCustomer != null) return; // don't toggle if selected

    setState(() => _isNearbyMode = nearbyMode);

    if (nearbyMode) {
      await _loadNearbyCustomers();
    } else {
      // Switch back to all — re-run current query or clear
      final query = _searchController.text.trim();
      setState(() {
        _nearbyCustomers = [];
        _results = [];
        _showDropdown = false;
      });
      if (query.isNotEmpty) _onSearchChanged(query);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        // ── Nearby / All toggle ───────────────────────────
        if (_selectedCustomer == null)
          Row(
            children: [
              _ModeChip(
                label: "All",
                icon: Icons.people_outline,
                selected: !_isNearbyMode,
                onTap: () => _toggleMode(false),
              ),
              const SizedBox(width: 8),
              _ModeChip(
                label: "Nearby",
                icon: Icons.near_me,
                selected: _isNearbyMode,
                onTap: () => _toggleMode(true),
                isLoading: _isFetchingNearby,
              ),
            ],
          ),

        if (_selectedCustomer == null) const SizedBox(height: 8),

        // ── Search Input ──────────────────────────────────
        Container(
          decoration: BoxDecoration(
            color: _selectedCustomer != null
                ? AppColors.primaryColor.withOpacity(0.05)
                : Colors.grey.shade50,
            border: Border.all(
              color: _selectedCustomer != null
                  ? AppColors.primaryColor.withOpacity(0.4)
                  : Colors.grey.shade300,
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Icon(
                  _selectedCustomer != null
                      ? Icons.business
                      : Icons.search_rounded,
                  size: 18,
                  color: _selectedCustomer != null
                      ? AppColors.primaryColor
                      : Colors.grey.shade500,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _focusNode,
                  readOnly: _selectedCustomer != null,
                  onChanged: _onSearchChanged,
                  style: TextStyle(
                    fontSize: 13,
                    color: _selectedCustomer != null
                        ? AppColors.primaryColor
                        : Colors.black87,
                    fontWeight: _selectedCustomer != null
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                  decoration: InputDecoration(
                    hintText: _isNearbyMode
                        ? "Filter nearby customers..."
                        : "Search customer...",
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 13,
                    ),
                  ),
                ),
              ),
              // Loading / Clear
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _isSearching
                    ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primaryColor),
                  ),
                )
                    : _selectedCustomer != null
                    ? GestureDetector(
                  onTap: _clearSelection,
                  child: Icon(
                    Icons.cancel_rounded,
                    size: 18,
                    color: Colors.grey.shade400,
                  ),
                )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),

        // ── Nearby empty state ────────────────────────────
        if (_isNearbyMode &&
            !_isFetchingNearby &&
            _nearbyCustomers.isEmpty &&
            _selectedCustomer == null)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding:
            const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.location_searching,
                    size: 16, color: Colors.orange.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "No customers found within 150m of your location.",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // ── Dropdown Results ──────────────────────────────
        if (_showDropdown && _results.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 6),
              shrinkWrap: true,
              itemCount: _results.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                thickness: 0.6,
                indent: 14,
                endIndent: 14,
                color: Colors.grey.shade100,
              ),
              itemBuilder: (_, i) {
                final c = _results[i];

                // Calculate distance if in nearby mode
                String? distanceLabel;
                if (_isNearbyMode && _userPosition != null) {
                  final lat = double.tryParse(c.latitude ?? '');
                  final lon = double.tryParse(c.longitude ?? '');
                  if (lat != null && lon != null) {
                    final dist = Geolocator.distanceBetween(
                      _userPosition!.latitude,
                      _userPosition!.longitude,
                      lat,
                      lon,
                    );
                    distanceLabel = dist >= 1000
                        ? "${(dist / 1000).toStringAsFixed(1)} km"
                        : "${dist.toStringAsFixed(0)} m";
                  }
                }

                return InkWell(
                  onTap: () => _selectCustomer(c),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color:
                            AppColors.primaryColor.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              (c.name ?? "?")[0].toUpperCase(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.name ?? "",
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              if ((c.customerName ?? "").isNotEmpty &&
                                  c.customerName != c.name)
                                Text(
                                  c.customerName ?? "",
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        // Distance badge in nearby mode
                        if (distanceLabel != null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border:
                              Border.all(color: Colors.green.shade200),
                            ),
                            child: Text(
                              distanceLabel,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Icon(Icons.chevron_right,
                            size: 16, color: Colors.grey.shade400),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

        // ── No results (All mode) ─────────────────────────
        if (_showDropdown && _results.isEmpty && !_isSearching && !_isNearbyMode)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Center(
              child: Text(
                "No customers found",
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade500,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ── Mode Chip ─────────────────────────────────────────────────────────────────
class _ModeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool isLoading;

  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding:
        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryColor
              : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? AppColors.primaryColor
                : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLoading)
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    selected ? Colors.white : AppColors.primaryColor,
                  ),
                ),
              )
            else
              Icon(
                icon,
                size: 14,
                color: selected ? Colors.white : Colors.grey.shade600,
              ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EndOdometerResult {
  final double? odometer;
  final double? actualEndDistance;
  final String? endNarration;

  _EndOdometerResult({
    this.odometer,
    this.actualEndDistance,
    this.endNarration,
  });
}