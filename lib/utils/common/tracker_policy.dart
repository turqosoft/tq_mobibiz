class TrackerPolicy {
  final bool mandatory;
  final int? startSec; // seconds since midnight
  final int? endSec;

  const TrackerPolicy({required this.mandatory, this.startSec, this.endSec});

  static const none = TrackerPolicy(mandatory: false);

  /// Window applies only when executive_tracker_on is checked AND both times exist.
  bool get hasWindow => mandatory && startSec != null && endSec != null;

  bool isWithinWindow([DateTime? now]) {
    if (!hasWindow) return true; // no window -> no restriction
    final n = now ?? DateTime.now();
    final cur = n.hour * 3600 + n.minute * 60 + n.second;
    if (startSec! <= endSec!) {
      return cur >= startSec! && cur <= endSec!;
    }
    // overnight window, e.g. 22:00 -> 06:00
    return cur >= startSec! || cur <= endSec!;
  }

  String get startLabel => _fmt(startSec);
  String get endLabel => _fmt(endSec);

  static String _fmt(int? s) {
    if (s == null) return '--';
    final h24 = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final suffix = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  /// Parses "HH:MM:SS" (also tolerates "HH:MM:SS.ffffff" or "HH:MM")
  static int? _parseTime(dynamic v) {
    if (v == null) return null;
    final parts = v.toString().split('.').first.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final s = parts.length > 2 ? int.tryParse(parts[2]) ?? 0 : 0;
    if (h == null || m == null) return null;
    return h * 3600 + m * 60 + s;
  }

  factory TrackerPolicy.fromErp(Map<String, dynamic> data) {
    final on = data['executive_tracker_on'];
    final mandatory = on == 1 || on == true || on == '1';
    if (!mandatory) return TrackerPolicy.none; // ignore times when unchecked
    return TrackerPolicy(
      mandatory: true,
      startSec: _parseTime(data['tracker_start_time']),
      endSec: _parseTime(data['tracker_end_time']),
    );
  }

  Map<String, dynamic> toJson() =>
      {'mandatory': mandatory, 'start': startSec, 'end': endSec};

  factory TrackerPolicy.fromJson(Map<String, dynamic> j) => TrackerPolicy(
    mandatory: j['mandatory'] == true,
    startSec: j['start'] as int?,
    endSec: j['end'] as int?,
  );
}