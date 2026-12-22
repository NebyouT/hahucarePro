int _i(dynamic v) => v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);
String _s(dynamic v) => v == null ? '' : (v is String ? v : v.toString());
String? _sn(dynamic v) {
  final s = _s(v);
  return s.isEmpty ? null : s;
}

bool _b(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';
double? _d(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
List<Map<String, dynamic>> _list(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];

/// English-only strings: there is no existing locale key for these
/// (adding one means editing every language file).
class AttendanceStrings {
  static const title = 'My Attendance';
  static const todaySection = 'Today';
  static const historySection = 'History';
  static const noSessionToday = 'You have no scheduled session today.';
  static const noHistory = 'No attendance records yet.';
  static const actualTime = 'Actual work time';
  static const lostTime = 'Lost time';
  static const efficiency = 'Efficiency';
  static const checkIn = 'Check-In';
  static const checkOut = 'Check-Out';
  static const sendRequest = 'Send request';
  static const attendanceOn = 'Attendance on';
  static const attendanceOff = 'Attendance is switched off for this session.';
  static const locationNotSet = 'This clinic has no saved location, so your check-in will wait for your clinic admin to verify it.';
  static const waitingVerification = 'Waiting for your clinic admin to verify.';
  static const rejectedPrefix = 'Rejected: ';
  static const requestTitle = 'Submit attendance for verification';
  static const requestInfo = 'Your clinic admin approves or rejects it. It counts only after approval.';
  static const typeWorked = 'I worked';
  static const typeLeave = 'Leave';
  static const fieldIn = 'In';
  static const fieldOut = 'Out (optional)';
  static const fieldReason = 'Reason';
  static const reasonHint = 'e.g. Forgot to check in / home visit / phone GPS off';
  static const submit = 'Send to my clinic admin';
  static const pickTime = 'Select time';
  static const needCheckIn = 'Select the check-in time.';
  static const needReason = 'Enter a reason (at least 3 characters).';
  static const gpsOff = 'Turn on location services (GPS) and try again.';
  static const permissionDenied = 'Location permission is required to check in or out.';
  static const permissionForever = 'Location permission is permanently denied. Enable it in the app settings.';
  static const locationTimeout = 'Could not get your location. Move to an open area and try again.';
}

class TodaySession {
  final int clinicId;
  final String clinicName;
  final int sessionId;
  final String sessionType;
  final String employmentType;
  final bool attendanceEnabled;
  final String scheduledStart;
  final String scheduledEnd;
  final String status;
  final String? checkInAt;
  final String? checkOutAt;
  final bool canCheckIn;
  final bool canCheckOut;
  final bool locationSet;
  final bool canRequest;
  final String? verification;
  final String? rejectedReason;

  const TodaySession({
    required this.clinicId,
    required this.clinicName,
    required this.sessionId,
    required this.sessionType,
    required this.employmentType,
    required this.attendanceEnabled,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.status,
    required this.checkInAt,
    required this.checkOutAt,
    required this.canCheckIn,
    required this.canCheckOut,
    required this.locationSet,
    required this.canRequest,
    required this.verification,
    required this.rejectedReason,
  });

  factory TodaySession.fromJson(Map<String, dynamic> j) => TodaySession(
        clinicId: _i(j['clinic_id']),
        clinicName: _s(j['clinic_name']),
        sessionId: _i(j['session_id']),
        sessionType: _s(j['session_type']),
        employmentType: _s(j['employment_type']),
        attendanceEnabled: _b(j['attendance_enabled']),
        scheduledStart: _s(j['scheduled_start']),
        scheduledEnd: _s(j['scheduled_end']),
        status: _s(j['status']),
        checkInAt: _sn(j['check_in_at']),
        checkOutAt: _sn(j['check_out_at']),
        canCheckIn: _b(j['can_check_in']),
        canCheckOut: _b(j['can_check_out']),
        locationSet: _b(j['location_set']),
        canRequest: _b(j['can_request']),
        verification: _sn(j['verification']),
        rejectedReason: _sn(j['rejected_reason']),
      );
}

class AttendanceToday {
  final List<TodaySession> sessions;

  const AttendanceToday({required this.sessions});

  factory AttendanceToday.fromJson(Map<String, dynamic> j) =>
      AttendanceToday(sessions: _list(j['sessions']).map(TodaySession.fromJson).toList());
}

class AttendanceRow {
  final int clinicId;
  final String clinic;
  final String sessionType;
  final int sessionId;
  final String date;
  final String scheduled;
  final String? checkIn;
  final String? checkOut;
  final int actual;
  final int lost;
  final int lateMinutes;
  final String status;
  final String? verification;
  final String? note;
  final String? reason;

  const AttendanceRow({
    required this.clinicId,
    required this.clinic,
    required this.sessionType,
    required this.sessionId,
    required this.date,
    required this.scheduled,
    required this.checkIn,
    required this.checkOut,
    required this.actual,
    required this.lost,
    required this.lateMinutes,
    required this.status,
    required this.verification,
    required this.note,
    required this.reason,
  });

  factory AttendanceRow.fromJson(Map<String, dynamic> j) => AttendanceRow(
        clinicId: _i(j['clinic_id']),
        clinic: _s(j['clinic']),
        sessionType: _s(j['session_type']),
        sessionId: _i(j['session_id']),
        date: _s(j['date']),
        scheduled: _s(j['scheduled']),
        checkIn: _sn(j['check_in']),
        checkOut: _sn(j['check_out']),
        actual: _i(j['actual']),
        lost: _i(j['lost']),
        lateMinutes: _i(j['late_minutes']),
        status: _s(j['status']),
        verification: _sn(j['verification']),
        note: _sn(j['note']),
        reason: _sn(j['reason']),
      );
}

class AttendanceTotals {
  final int actualMinutes;
  final int lostMinutes;
  final double? efficiency;

  const AttendanceTotals({required this.actualMinutes, required this.lostMinutes, required this.efficiency});

  factory AttendanceTotals.fromJson(Map<String, dynamic> j) => AttendanceTotals(
        actualMinutes: _i(j['actual_minutes']),
        lostMinutes: _i(j['lost_minutes']),
        efficiency: _d(j['efficiency']),
      );
}

class AttendanceMine {
  final String from;
  final String to;
  final List<AttendanceRow> rows;
  final AttendanceTotals totals;

  const AttendanceMine({required this.from, required this.to, required this.rows, required this.totals});

  factory AttendanceMine.fromJson(Map<String, dynamic> j) {
    final t = j['totals'];
    return AttendanceMine(
      from: _s(j['from']),
      to: _s(j['to']),
      rows: _list(j['rows']).map(AttendanceRow.fromJson).toList(),
      totals: AttendanceTotals.fromJson(t is Map ? Map<String, dynamic>.from(t) : <String, dynamic>{}),
    );
  }
}