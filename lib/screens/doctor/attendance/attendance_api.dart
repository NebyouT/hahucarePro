import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:nb_utils/nb_utils.dart';

import '../../../network/network_utils.dart';
import 'attendance_models.dart';

class AttendanceApiException implements Exception {
  final String code;
  final String message;

  const AttendanceApiException(this.code, this.message);

  @override
  String toString() => message;
}

/// Calls the HahuCare Staff Attendance plugin API (/api/v1/attendance/...).
/// It answers {status: "success"} (a string), which the app's shared handleResponse
/// does not accept, and it reports errors as {status: "error", code, message} with
/// HTTP 403/409/422. This class therefore parses the responses itself.
class AttendanceApi {
  static String _fallback(int status) {
    if (status == 401) return 'Your session has expired. Please log in again.';
    if (status == 403) return 'You are not allowed to do this.';
    if (status == 404) return 'Not found.';
    if (status == 422) return 'The data you entered is not valid.';
    if (status == 429) return 'Too many attempts. Please wait a minute and try again.';
    if (status >= 500) return 'Server error. Please try again later.';
    return 'Something went wrong. Please try again.';
  }

  static Map<String, dynamic> _parse(http.Response r) {
    Map<String, dynamic> body = {};
    try {
      final decoded = jsonDecode(r.body.trim());
      if (decoded is Map) body = Map<String, dynamic>.from(decoded);
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300 && body['status'] == 'success') return body;

    String message = (body['message'] ?? '').toString().trim();
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) message = first.first.toString();
    }
    if (message.isEmpty) message = _fallback(r.statusCode);
    throw AttendanceApiException((body['code'] ?? 'HTTP_${r.statusCode}').toString(), message);
  }

  static Map<String, dynamic> _data(Map<String, dynamic> body) {
    final d = body['data'];
    return d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> _send(String endPoint, {HttpMethodType method = HttpMethodType.GET, Map? request}) async {
    http.Response r;
    try {
      r = await buildHttpResponse(endPoint, method: method, request: request);
    } catch (e) {
      throw AttendanceApiException('NETWORK', e.toString());
    }
    return _parse(r);
  }

  static Future<Map<String, dynamic>> _patch(String endPoint, Map<String, dynamic> request) async {
    if (!await isNetworkAvailable()) {
      throw const AttendanceApiException('NETWORK', 'No internet connection.');
    }
    http.Response r;
    try {
      r = await http.patch(buildBaseUrl(endPoint), headers: buildHeaderTokens(endPoint: endPoint), body: jsonEncode(request));
    } catch (_) {
      throw const AttendanceApiException('NETWORK', 'Network error. Please try again.');
    }
    return _parse(r);
  }

  /// GET v1/attendance/today
  static Future<AttendanceToday> today() async {
    final body = await _send('v1/attendance/today');
    return AttendanceToday.fromJson(_data(body));
  }

  /// GET v1/attendance/my (server default range: month to date)
  static Future<AttendanceMine> mine() async {
    final body = await _send('v1/attendance/my');
    return AttendanceMine.fromJson(_data(body));
  }

  /// POST v1/attendance/punch. The 100 m rule is enforced by the server.
  static Future<String> punch({
    required String action,
    required TodaySession session,
    required double lat,
    required double lng,
    required bool isMock,
    double? accuracyM,
  }) async {
    final body = await _send(
      'v1/attendance/punch',
      method: HttpMethodType.POST,
      request: {
        'action': action,
        'clinic_id': session.clinicId,
        'session_id': session.sessionId,
        'session_type': session.sessionType,
        'lat': lat,
        'lng': lng,
        'is_mock': isMock,
        if (accuracyM != null) 'accuracy_m': accuracyM,
      },
    );
    return (body['message'] ?? '').toString();
  }

  /// POST v1/attendance/requests (employee submits attendance for admin verification)
  static Future<String> submitRequest({
    required int clinicId,
    required String sessionType,
    required int sessionId,
    required String workDate,
    required String mark,
    String? checkIn,
    String? checkOut,
    required String reason,
  }) async {
    final body = await _send(
      'v1/attendance/requests',
      method: HttpMethodType.POST,
      request: {
        'clinic_id': clinicId,
        'session_type': sessionType,
        'session_id': sessionId,
        'work_date': workDate,
        'mark': mark,
        if (checkIn != null) 'check_in': checkIn,
        if (checkOut != null) 'check_out': checkOut,
        'reason': reason,
      },
    );
    return (body['message'] ?? '').toString();
  }

  /// PATCH v1/sessions/{id}/attendance-toggle (part-time staff only; full-time is locked)
  static Future<void> toggle({required int sessionId, required String sessionType, required bool enabled}) async {
    await _patch('v1/sessions/$sessionId/attendance-toggle', {
      'attendance_enabled': enabled,
      'session_type': sessionType,
    });
  }
}