import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../provider/provider.dart';
import '../../utils/app_colors.dart';

/// ───────── Sheet 1: template search ─────────
class TemplateSearchSheet extends StatefulWidget {
  final Map<String, double> inOrder; // template -> qty in order
  const TemplateSearchSheet({super.key, this.inOrder = const {}});
  @override
  State<TemplateSearchSheet> createState() => _TemplateSearchSheetState();
}

class _TemplateSearchSheetState extends State<TemplateSearchSheet> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    final res = await Provider.of<SalesOrderProvider>(context, listen: false)
        .searchTemplateItems(q);
    if (!mounted) return;

    final sorted = List<Map<String, dynamic>>.from(res)
      ..sort((a, b) {
        final ai = widget.inOrder.containsKey(a['name']) ? 0 : 1;
        final bi = widget.inOrder.containsKey(b['name']) ? 0 : 1;
        return ai.compareTo(bi); // Dart's sort isn't guaranteed stable, so see note below
      });

    setState(() {
      _results = sorted;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.6,
        child: Column(
          children: [
            const SizedBox(height: 12),
            const Text('Select Template Item',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search template (e.g. T-SHIRT)',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (q) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 400), () => _search(q));
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _results.isEmpty
                  ? const Center(child: Text('No templates found'))
                  : ListView.separated(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).padding.bottom),
                itemCount: _results.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                // itemBuilder: (_, i) {
                //   final t = _results[i];
                //   return ListTile(
                //     title: Text(t['item_name'] ?? t['name']),
                //     subtitle: Text(t['name']),
                //     onTap: () => Navigator.pop(context, t['name'] as String),
                //   );
                // },
                itemBuilder: (_, i) {
                  final t = _results[i];
                  final qty = widget.inOrder[t['name']];
                  final selected = qty != null;
                  final qtyText = selected
                      ? (qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString())
                      : '';

                  return ListTile(
                    tileColor: selected ? Colors.blue.shade50 : null,
                    leading: Icon(
                      selected ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: selected ? Colors.green.shade600 : Colors.grey.shade400,
                      size: 22,
                    ),
                    title: Text(
                      t['item_name'] ?? t['name'],
                      style: TextStyle(
                          fontWeight: selected ? FontWeight.w600 : FontWeight.normal),
                    ),
                    subtitle: Text(t['name']),
                    trailing: selected
                        ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text('$qtyText pcs',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue.shade800)),
                    )
                        : null,
                    onTap: () => Navigator.pop(context, t['name'] as String),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ───────── Sheet 2: matrix ─────────
class VariantMatrixSheet extends StatefulWidget {
  final String templateItem;
  final Map<String, double> existing; // itemCode -> qty already in the order
  const VariantMatrixSheet({
    super.key,
    required this.templateItem,
    this.existing = const {},
  });
  @override
  State<VariantMatrixSheet> createState() => _VariantMatrixSheetState();
}

class _VariantMatrixSheetState extends State<VariantMatrixSheet> {
  bool _loading = true;
  String? _error;
  final ScrollController _hCtrl = ScrollController();
  bool _canScrollLeft = false;
  bool _canScrollRight = false;
  List<String> _attributes = [];
  Map<String, List<String>> _values = {};
  Map<String, String> _variantsMap = {};
  static const double _headH = 40;
  static const double _rowH = 48;
  static const double _labelW = 64;
  static const double _cellW = 76;
  static const double _totalW = 68;
  List<List<String>> _rows = []; // each row = values of all attrs except last
  List<String> _cols = [];       // values of last attr
  Set<String> _allCodes = {};
  bool _hadExisting = false;

  String _fmtInput(double q) => q % 1 == 0 ? q.toStringAsFixed(0) : q.toString();
  final Map<String, TextEditingController> _ctrls = {}; // key -> controller
  final Map<String, double> _qty = {};                  // key -> qty

  @override
  void initState() {
    super.initState();
    _hCtrl.addListener(_updateScrollHints);
    _load();
  }

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      _hCtrl.dispose();
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final data = await Provider.of<SalesOrderProvider>(context, listen: false)
        .fetchMatrixData(widget.templateItem);
    if (!mounted) return;
    if (data == null) {
      setState(() {
        _loading = false;
        _error = 'Failed to load variants';
      });
      return;
    }

    _attributes = List<String>.from(data['attributes'] ?? []);
    _values = (data['unique_values'] as Map? ?? {}).map(
            (k, v) => MapEntry(k.toString(), List<String>.from(v)));
    _variantsMap = (data['variants_map'] as Map? ?? {})
        .map((k, v) => MapEntry(k.toString(), v.toString()));
    _allCodes = _variantsMap.values.toSet();
    _variantsMap.forEach((key, code) {
      final q = widget.existing[code];
      if (q != null && q > 0) {
        _qty[key] = q;
        _ctrls[key] = TextEditingController(text: _fmtInput(q));
        _hadExisting = true;
      }
    });
    if (_attributes.isNotEmpty) {
      _cols = _values[_attributes.last] ?? [];
      // cartesian product of all attributes except the last
      List<List<String>> rows = [[]];
      for (final attr in _attributes.sublist(0, _attributes.length - 1)) {
        rows = [
          for (final r in rows)
            for (final v in _values[attr] ?? <String>[]) [...r, v]
        ];
      }
      _rows = rows;
    }
    setState(() => _loading = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollHints());
  }

  String _key(List<String> row, String col) => [...row, col].join('|');

  double get _total => _qty.values.fold(0, (a, b) => a + b);
  double _rowTotal(List<String> r) =>
      _cols.fold(0, (s, c) => s + (_qty[_key(r, c)] ?? 0));
  double _colTotal(String c) =>
      _rows.fold(0, (s, r) => s + (_qty[_key(r, c)] ?? 0));

  String _fmt(double v) => v == 0 ? '—' : v.toStringAsFixed(v % 1 == 0 ? 0 : 2);

  Widget _cell(List<String> row, String col) {
    final key = _key(row, col);
    if (!_variantsMap.containsKey(key)) {
      // this combination doesn't exist as a variant
      return Container(
          width: 64, height: 36, alignment: Alignment.center,
          child: Text('n/a', style: TextStyle(color: Colors.grey[400], fontSize: 11)));
    }
    final ctrl = _ctrls.putIfAbsent(key, () => TextEditingController());
    return SizedBox(
      width: 64,
      height: 36,
      child: TextField(
        controller: ctrl,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: '—',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
        ),
        onChanged: (v) {
          final q = double.tryParse(v) ?? 0;
          setState(() {
            if (q > 0) {
              _qty[key] = q;
            } else {
              _qty.remove(key);
            }
          });
        },
      ),
    );
  }
  void _updateScrollHints() {
    if (!mounted || !_hCtrl.hasClients) return;
    final p = _hCtrl.position;
    final left = p.pixels > 4;
    final right = p.pixels < p.maxScrollExtent - 4;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _nudge(double delta) {
    if (!_hCtrl.hasClients) return;
    final target = (_hCtrl.offset + delta)
        .clamp(0.0, _hCtrl.position.maxScrollExtent);
    _hCtrl.animateTo(target,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  }
  // Map<String, double> _buildResult() => {
  //   for (final e in _qty.entries) _variantsMap[e.key]!: e.value,
  // };
  VariantMatrixResult _buildResult() => VariantMatrixResult(
    quantities: {
      for (final e in _qty.entries) _variantsMap[e.key]!: e.value,
    },
    allCodes: _allCodes,
  );
  Widget _box({
    required double width,
    required double height,
    required Widget child,
    Color? bg,
    Alignment alignment = Alignment.center,
    bool borderLeft = false,
    bool borderRight = false,
  }) {
    return Container(
      width: width,
      height: height,
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300),
          left: borderLeft ? BorderSide(color: Colors.grey.shade300) : BorderSide.none,
          right: borderRight ? BorderSide(color: Colors.grey.shade300) : BorderSide.none,
        ),
      ),
      child: child,
    );
  }

  String get _cornerLabel => _attributes.length > 1
      ? '${_attributes.sublist(0, _attributes.length - 1).join(' / ')} \\ ${_attributes.last}'
      : _attributes.last;

// ── Pinned left column ──
  Widget _buildLabelColumn() {
    return Column(
      children: [
        _box(
          width: _labelW,
          height: _headH,
          bg: Colors.grey.shade100,
          alignment: Alignment.centerLeft,
          child: Text(_cornerLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        for (final r in _rows)
          _box(
            width: _labelW,
            height: _rowH,
            alignment: Alignment.centerLeft,
            child: Text(r.isEmpty ? _attributes.last : r.join(' / '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        _box(
          width: _labelW,
          height: _rowH,
          bg: Colors.grey.shade50,
          alignment: Alignment.centerLeft,
          child: const Text('Total',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        ),
      ],
    );
  }

// ── Scrollable middle block ──
  Widget _buildValueColumns() {
    return Column(
      children: [
        // header
        Row(children: [
          for (final c in _cols)
            _box(
              width: _cellW,
              height: _headH,
              bg: Colors.grey.shade100,
              child: Text(c,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          _box(
            width: _totalW,
            height: _headH,
            bg: Colors.grey.shade100,
            child: const Text('Total',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ]),

        // data rows
        for (final r in _rows)
          Row(children: [
            for (final c in _cols)
              _box(width: _cellW, height: _rowH, child: _cell(r, c)),
            _box(
              width: _totalW,
              height: _rowH,
              child: Text(_fmt(_rowTotal(r))),
            ),
          ]),

        // footer
        Row(children: [
          for (final c in _cols)
            _box(
              width: _cellW,
              height: _rowH,
              bg: Colors.grey.shade50,
              child: Text(_fmt(_colTotal(c)),
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          _box(
            width: _totalW,
            height: _rowH,
            bg: Colors.grey.shade50,
            child: Text(_fmt(_total),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.blue)),
          ),
        ]),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(child: Text(_error!))
            : Column(
          children: [
            ListTile(
              // title: Text(widget.templateItem,
              //     style: const TextStyle(fontWeight: FontWeight.bold)),
              title: Row(
                children: [
                  Flexible(
                    child: Text(widget.templateItem,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  if (_hadExisting) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Text('Active in Order',
                          style: TextStyle(fontSize: 10, color: Colors.green.shade700,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ],
              ),
              subtitle: Text('Attributes: ${_attributes.join(' × ')}'),
              trailing: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabelColumn(),

                      // Middle: only this part scrolls horizontally
                      Expanded(
                        child: NotificationListener<ScrollMetricsNotification>(
                          onNotification: (_) {
                            WidgetsBinding.instance
                                .addPostFrameCallback((_) => _updateScrollHints());
                            return false;
                          },
                          child: Stack(
                            children: [
                              Scrollbar(
                                controller: _hCtrl,
                                thumbVisibility: true,
                                child: SingleChildScrollView(
                                  controller: _hCtrl,
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.only(bottom: 8), // room for scrollbar
                                  child: _buildValueColumns(),
                                ),
                              ),
                              if (_canScrollLeft) _edgeHint(left: true),
                              if (_canScrollRight) _edgeHint(left: false),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // const Divider(height: 1),
            // Padding(
            //   padding: const EdgeInsets.all(12),
            //   child: Row(
            //     children: [
            //       Text('Total Qty: ${_fmt(_total)} pcs',
            //           style: const TextStyle(fontWeight: FontWeight.bold)),
            //       const Spacer(),
            //       TextButton(
            //           onPressed: () => Navigator.pop(context),
            //           child: const Text('Cancel')),
            //       const SizedBox(width: 8),
            //       ElevatedButton(
            //         style: ElevatedButton.styleFrom(
            //             backgroundColor: AppColors.primaryColor,
            //             foregroundColor: Colors.white),
            //         onPressed: _qty.isEmpty
            //             ? null
            //             : () => Navigator.pop(context, _buildResult()),
            //         child: const Text('Save'),
            //       ),
            //     ],
            //   ),
            // ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Text('Total Qty: ${_fmt(_total)} pcs',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    const Spacer(),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    // ElevatedButton(
                    //   style: ElevatedButton.styleFrom(
                    //       backgroundColor: AppColors.primaryColor,
                    //       foregroundColor: Colors.white),
                    //   onPressed: _qty.isEmpty
                    //       ? null
                    //       : () => Navigator.pop(context, _buildResult()),
                    //   child: const Text('Save'),
                    // ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryColor,
                          foregroundColor: Colors.white),
                      onPressed: (_qty.isEmpty && !_hadExisting)
                          ? null
                          : () => Navigator.pop(context, _buildResult()),
                      child: Text(_hadExisting ? 'Update' : 'Save'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _edgeHint({required bool left}) {
    return Positioned(
      top: 0,
      bottom: 0,
      left: left ? 0 : null,
      right: left ? null : 0,
      child: GestureDetector(
        onTap: () => _nudge(left ? -200 : 200),
        child: Container(
          width: 36,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: left ? Alignment.centerLeft : Alignment.centerRight,
              end: left ? Alignment.centerRight : Alignment.centerLeft,
              colors: [
                Colors.white.withOpacity(0.95),
                Colors.white.withOpacity(0.0),
              ],
            ),
          ),
          alignment: left ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: AppColors.primaryColor.withOpacity(0.85),
              shape: BoxShape.circle,
            ),
            child: Icon(
              left ? Icons.chevron_left : Icons.chevron_right,
              size: 20,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
class VariantMatrixResult {
  final Map<String, double> quantities; // variantCode -> qty (only qty > 0)
  final Set<String> allCodes;           // every variant code of this template
  VariantMatrixResult({required this.quantities, required this.allCodes});
}