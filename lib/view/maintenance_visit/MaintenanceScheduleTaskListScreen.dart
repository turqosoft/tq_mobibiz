import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../provider/provider.dart';
import '../../utils/common/common_widgets.dart';
import 'MaintenanceCustomerAddressScreen.dart';
// import your CommonAppBar, SalesOrderProvider, and the visit-creation screen

class MaintenanceScheduleTaskListScreen extends StatefulWidget {
  const MaintenanceScheduleTaskListScreen({super.key});

  @override
  State<MaintenanceScheduleTaskListScreen> createState() =>
      _MaintenanceScheduleTaskListScreenState();
}

class _MaintenanceScheduleTaskListScreenState
    extends State<MaintenanceScheduleTaskListScreen> {
  final List<Color> cardColors = [
    const Color.fromARGB(255, 205, 227, 225),
    const Color.fromARGB(255, 205, 213, 221),
  ];

  String _searchQuery = '';
  String? _selectedCompletionStatus;
  DateTime? _fromDate;
  DateTime? _toDate;
  final List<String> completionStatuses = [
    'Fully Completed',
    'Partially Completed',
    'Pending',
  ];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SalesOrderProvider>().fetchMaintenanceScheduleTaskList();
    });
  }
  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<SalesOrderProvider>().loadMoreMaintenanceScheduleTasks();
    }
  }
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
  // List<Map<String, dynamic>> _filteredList(List<Map<String, dynamic>> list) {
  //   return list.where((item) {
  //     final matchesSearch = _searchQuery.isEmpty ||
  //         (item['name'] ?? '')
  //             .toString()
  //             .toLowerCase()
  //             .contains(_searchQuery.toLowerCase()) ||
  //         (item['customer'] ?? '')
  //             .toString()
  //             .toLowerCase()
  //             .contains(_searchQuery.toLowerCase()) ||
  //         (item['item_code'] ?? '')
  //             .toString()
  //             .toLowerCase()
  //             .contains(_searchQuery.toLowerCase());
  //
  //     final matchesCompletion = _selectedCompletionStatus == null ||
  //         item['completion_status'] == _selectedCompletionStatus;
  //
  //     return matchesSearch && matchesCompletion;
  //   }).toList();
  // }
  List<Map<String, dynamic>> _filteredList(List<Map<String, dynamic>> list) {
    final filtered = list.where((item) {
      final matchesSearch = _searchQuery.isEmpty ||
          (item['name'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          (item['customer'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchQuery.toLowerCase()) ||
          (item['item_code'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());

      final matchesCompletion = _selectedCompletionStatus == null ||
          item['completion_status'] == _selectedCompletionStatus;

      final matchesDateRange = _matchesDateRange(item['scheduled_date']);

      return matchesSearch && matchesCompletion && matchesDateRange;
    }).toList();

    // Sort descending by name
    filtered.sort((a, b) =>
        (b['name'] ?? '').toString().compareTo((a['name'] ?? '').toString()));

    return filtered;
  }

  bool _matchesDateRange(String? scheduledDateStr) {
    if (_fromDate == null && _toDate == null) return true;
    if (scheduledDateStr == null || scheduledDateStr.isEmpty) return false;

    DateTime scheduledDate;
    try {
      scheduledDate = DateTime.parse(scheduledDateStr);
    } catch (_) {
      return false;
    }

    final dateOnly =
    DateTime(scheduledDate.year, scheduledDate.month, scheduledDate.day);

    if (_fromDate != null && dateOnly.isBefore(_fromDate!)) return false;
    if (_toDate != null && dateOnly.isAfter(_toDate!)) return false;

    return true;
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

  Color _completionStatusColor(String? status) {
    switch (status) {
      case 'Fully Completed':
        return Colors.green;
      case 'Partially Completed':
        return Colors.orange;
      case 'Pending':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
  Future<void> _pickFromDate(BuildContext context, StateSetter setModalState) async {
    final now = DateTime.now();
    final initial = _fromDate ?? now;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      // From date can't be after the selected To date (if any)
      lastDate: _toDate ?? DateTime(now.year + 5),
    );

    if (picked != null) {
      setModalState(() => _fromDate = DateTime(picked.year, picked.month, picked.day));
      setState(() => _fromDate = DateTime(picked.year, picked.month, picked.day));
    }
  }

  Future<void> _pickToDate(BuildContext context, StateSetter setModalState) async {
    final now = DateTime.now();
    final maxToDate = DateTime(now.year, now.month, now.day).add(const Duration(days: 7));

    // To date can't be before the selected From date (if any)
    final firstSelectable = _fromDate ?? DateTime(2020);

    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? now,
      firstDate: firstSelectable,
      lastDate: maxToDate,
    );

    if (picked != null) {
      setModalState(() => _toDate = DateTime(picked.year, picked.month, picked.day));
      setState(() => _toDate = DateTime(picked.year, picked.month, picked.day));
    }
  }
  void _showFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // allows sheet to respect keyboard/safe area properly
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
                // add bottom safe-area / nav-bar inset on top of your normal padding
                bottom: 16 + MediaQuery.of(context).viewPadding.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Filter",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text("Completion Status"),
                  Wrap(
                    spacing: 8,
                    children: completionStatuses.map((s) {
                      final selected = _selectedCompletionStatus == s;
                      return FilterChip(
                        label: Text(s),
                        selected: selected,
                        onSelected: (val) {
                          setModalState(() {
                            _selectedCompletionStatus = val ? s : null;
                          });
                          setState(() {
                            _selectedCompletionStatus = val ? s : null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text("Scheduled Date Range"),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickFromDate(context, setModalState),
                          child: Text(
                            _fromDate == null
                                ? "From Date"
                                : DateFormat('dd MMM yyyy').format(_fromDate!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _pickToDate(context, setModalState),
                          child: Text(
                            _toDate == null
                                ? "To Date"
                                : DateFormat('dd MMM yyyy').format(_toDate!),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      "To date can be up to 1 week from today",
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _selectedCompletionStatus = null;
                          _fromDate = null;
                          _toDate = null;
                        });
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey[300],
                          foregroundColor: Colors.black),
                      child: const Text("Clear Filters"),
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

  Widget _buildCard(Map<String, dynamic> item, int index) {
    final color = cardColors[index % cardColors.length];
    return GestureDetector(
      onTap: () async {
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MaintenanceCustomerAddressScreen(
              taskName: item['name'] ?? '',
            ),
          ),
        );

        if (result == true && mounted) {
          context.read<SalesOrderProvider>().fetchMaintenanceScheduleTaskList();
        }
      },
      child: Card(
        color: color,
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        elevation: 1.5,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name'] ?? '--',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            size: 13, color: Colors.black54),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            item['customer'] ?? '--',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black87),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 13, color: Colors.black54),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            item['item_code'] ?? '--',
                            style: const TextStyle(
                                fontSize: 12, color: Colors.black87),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined,
                            size: 13, color: Colors.black54),
                        const SizedBox(width: 3),
                        Text(
                          _formatDate(item['scheduled_date']),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black87),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item['maintenance_schedule'] ?? '--',
                      style: const TextStyle(
                          fontSize: 10, color: Colors.black45),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _completionStatusColor(item['completion_status']),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  item['completion_status'] ?? '--',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SalesOrderProvider>();
    final filtered = _filteredList(provider.maintenanceScheduleTaskList);

    return Scaffold(
      appBar: CommonAppBar(
        title: "Maintenance Schedule",
        actions: IconButton(
          icon: const Icon(Icons.filter_list, color: Colors.white),
          onPressed: () => _showFilterSheet(context),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: TextField(
              decoration: InputDecoration(
                hintText: "Search by name, customer or item...",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[200],
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
          // if (_selectedCompletionStatus != null)
          //   Padding(
          //     padding: const EdgeInsets.symmetric(horizontal: 12),
          //     child: Row(
          //       children: [
          //         Chip(
          //           label: Text(_selectedCompletionStatus!),
          //           deleteIcon: const Icon(Icons.close, size: 16),
          //           onDeleted: () =>
          //               setState(() => _selectedCompletionStatus = null),
          //         ),
          //       ],
          //     ),
          //   ),
          if (_selectedCompletionStatus != null || _fromDate != null || _toDate != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (_selectedCompletionStatus != null)
                    Chip(
                      label: Text(_selectedCompletionStatus!),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () => setState(() => _selectedCompletionStatus = null),
                    ),
                  if (_fromDate != null)
                    Chip(
                      label: Text("From: ${DateFormat('dd MMM').format(_fromDate!)}"),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () => setState(() => _fromDate = null),
                    ),
                  if (_toDate != null)
                    Chip(
                      label: Text("To: ${DateFormat('dd MMM').format(_toDate!)}"),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () => setState(() => _toDate = null),
                    ),
                ],
              ),
            ),
          Expanded(
            child: provider.isLoadingMaintenanceScheduleTasks
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? const Center(
                child: Text("No Maintenance Tasks Found"))
            : RefreshIndicator(
              onRefresh: () => provider.fetchMaintenanceScheduleTaskList(),
              child: ListView.builder(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount:
                filtered.length + (provider.isLoadingMoreMaintenanceScheduleTasks ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= filtered.length) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    );
                  }
                  return _buildCard(filtered[index], index);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}