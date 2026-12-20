import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/staff_attendance/att_common.dart';
import 'package:kivicare_clinic_admin/utils/app_common.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// My Attendance (staff accounts): today's sessions, send an attendance request to
/// the clinic admin, my requests, and my history.
/// Laravel API: v1/attendance/today, v1/attendance/my, v1/attendance/requests
class MyAttendanceScreen extends StatefulWidget {
  const MyAttendanceScreen({super.key});

  @override
  State<MyAttendanceScreen> createState() => _MyAttendanceScreenState();
}

class _MyAttendanceScreenState extends State<MyAttendanceScreen> {
  late AttRange _range;
  bool _loading = true;
  bool _sending = false;
  String _todayError = '';
  String _historyError = '';
  List<Map<String, dynamic>> _sessions = [];
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _requests = [];

  @override
  void initState() {
    super.initState();
    _range = attRangeFor('month');
    _load();
  }

  int _myId() {
    try {
      final dynamic u = loginUserData.value;
      return attN(u.id);
    } catch (_) {
      return 0;
    }
  }

  /// "09:05" from "2026-12-17T09:05:00+03:00"
  String _clock(dynamic iso) {
    final s = attT(iso);
    return s.length >= 16 ? s.substring(11, 16) : '--:--';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    var sessions = <Map<String, dynamic>>[];
    var totals = <String, dynamic>{};
    var rows = <Map<String, dynamic>>[];
    var requests = <Map<String, dynamic>>[];
    var todayError = '';
    var historyError = '';

    try {
      final body = await attCall('v1/attendance/today');
      final data = body['data'];
      sessions = attMaps(data is Map ? data['sessions'] : null);
    } catch (e) {
      todayError = e.toString();
    }

    try {
      final body = await attCall('v1/attendance/my?from=${attYmd(_range.from)}&to=${attYmd(_range.to)}');
      final data = body['data'];
      if (data is Map) {
        totals = data['totals'] is Map ? Map<String, dynamic>.from(data['totals'] as Map) : {};
        rows = attMaps(data['rows']).where((r) => r['status'] != null).toList();
        rows.sort((a, b) => attT(b['date']).compareTo(attT(a['date'])));
      }
    } catch (e) {
      historyError = e.toString();
    }

    // For staff the server returns their own requests; for an admin it returns the queue
    // of other people, so only rows with my own user id are kept.
    try {
      final me = _myId();
      if (me > 0) {
        final body = await attCall('v1/attendance/requests?status=all');
        requests = attMaps(body['data']).where((r) => attN(r['user_id']) == me).toList();
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _totals = totals;
      _rows = rows;
      _requests = requests;
      _todayError = todayError;
      _historyError = historyError;
      _loading = false;
    });
  }

  Future<void> _openRequest(Map<String, dynamic> s) async {
    if (_sending) return;
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RequestSheet(session: s),
    );
    if (result == null) return;

    final now = DateTime.now();
    final request = <String, dynamic>{
      'clinic_id': attN(s['clinic_id']),
      'session_type': attT(s['session_type']),
      'session_id': attN(s['session_id']),
      'work_date': attYmd(DateTime(now.year, now.month, now.day)),
      'mark': result['mark'],
      'reason': result['reason'],
    };
    if (result['mark'] == 'present') {
      request['check_in'] = result['check_in'];
      if ((result['check_out'] ?? '').isNotEmpty) request['check_out'] = result['check_out'];
    }

    setState(() => _sending = true);
    try {
      final body = await attCall('v1/attendance/requests', method: HttpMethodType.POST, request: request);
      toast(attT(body['message']).isEmpty ? 'Sent' : attT(body['message']));
      await _load();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _sessionCard(Map<String, dynamic> s) {
    final status = attT(s['status']);
    final verification = attT(s['verification']);
    final canRequest = s['can_request'] == true;
    final rejected = attT(s['rejected_reason']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(attT(s['clinic_name']), style: boldTextStyle(size: 15))),
              if (verification == 'pending') ...[attBadge('Pending', Colors.orange), 6.width],
              attBadge(status.replaceAll('_', ' '), attStatusColor(status)),
            ],
          ),
          4.height,
          Text('${attT(s['scheduled_start'])}–${attT(s['scheduled_end'])}', style: secondaryTextStyle(size: 12)),
          6.height,
          Text('In ${_clock(s['check_in_at'])}   Out ${_clock(s['check_out_at'])}', style: primaryTextStyle(size: 13)),
          if (rejected.isNotEmpty) Text('Rejected: $rejected', style: const TextStyle(color: Colors.red, fontSize: 12)).paddingTop(6),
          if (canRequest) ...[
            10.height,
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                onPressed: _sending ? null : () => _openRequest(s),
                child: Text(verification == 'pending' ? 'Update request' : 'Send to my clinic admin'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _requestCard(Map<String, dynamic> r) {
    final v = attT(r['verification']);
    final label = v == 'pending' ? 'Waiting' : (v == 'verified' ? 'Approved' : 'Rejected');
    final color = v == 'pending' ? Colors.orange : (v == 'verified' ? Colors.green : Colors.red);
    final leave = attT(r['mark']).toLowerCase() == 'leave';
    final times = leave ? 'Leave' : '${attT(r['check_in']).isEmpty ? '--:--' : attT(r['check_in'])}  →  ${attT(r['check_out']).isEmpty ? '...' : attT(r['check_out'])}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(attT(r['work_date']), style: boldTextStyle(size: 13))),
              attBadge(label, color),
            ],
          ),
          4.height,
          Text('${attT(r['clinic'])}  ·  $times', style: secondaryTextStyle(size: 12)),
          if (attT(r['reason']).isNotEmpty) Text(attT(r['reason']), style: primaryTextStyle(size: 12)).paddingTop(4),
          if (v == 'rejected' && attT(r['reject_reason']).isNotEmpty) Text('Rejected: ${attT(r['reject_reason'])}', style: const TextStyle(color: Colors.red, fontSize: 12)).paddingTop(4),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: 'My Attendance',
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text('Today', style: boldTextStyle(size: 16)),
                  10.height,
                  if (_todayError.isNotEmpty)
                    Text(_todayError, style: secondaryTextStyle())
                  else if (_sessions.isEmpty)
                    Text('No session on this day.', style: secondaryTextStyle())
                  else
                    ..._sessions.map(_sessionCard),
                  if (_requests.isNotEmpty) ...[
                    20.height,
                    Text('My requests', style: boldTextStyle(size: 16)),
                    10.height,
                    ..._requests.take(30).map(_requestCard),
                  ],
                  20.height,
                  Text('My attendance', style: boldTextStyle(size: 16)),
                  10.height,
                  AttPeriodBar(
                    onChanged: (r) {
                      _range = r;
                      _load();
                    },
                  ),
                  12.height,
                  if (_historyError.isNotEmpty)
                    Text(_historyError, style: secondaryTextStyle())
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        attTotal(context, 'Present', attT(_totals['present']), color: Colors.green),
                        attTotal(context, 'Absent', attT(_totals['absent']), color: Colors.red),
                        attTotal(context, 'Late', attT(_totals['late']), color: Colors.orange),
                        attTotal(context, 'Worked', attDur(_totals['actual_minutes'])),
                        attTotal(context, 'Lost', attDur(_totals['lost_minutes']), color: Colors.red),
                        attTotal(context, 'Efficiency', _totals['efficiency'] == null ? '-' : '${_totals['efficiency']}%'),
                      ],
                    ),
                    14.height,
                    if (_rows.isEmpty)
                      Text('No shifts in this period.', style: secondaryTextStyle())
                    else
                      ..._rows.map((r) => AttDayCard(row: r, showActions: false)),
                  ],
                ],
              ),
            ),
    );
  }
}

class _RequestSheet extends StatefulWidget {
  final Map<String, dynamic> session;

  const _RequestSheet({required this.session});

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  String _mark = 'present';
  late String _in;
  String _out = '';
  final TextEditingController _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _in = attT(widget.session['scheduled_start']);
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isIn) async {
    final current = isIn ? _in : _out;
    var initial = TimeOfDay.now();
    final p = current.split(':');
    if (p.length == 2) initial = TimeOfDay(hour: int.tryParse(p[0]) ?? 8, minute: int.tryParse(p[1]) ?? 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) setState(() => isIn ? _in = attHhmm(picked) : _out = attHhmm(picked));
  }

  void _send() {
    final reason = _reason.text.trim();
    if (reason.length < 3) {
      toast('Please write a short reason.');
      return;
    }
    if (_mark == 'present' && _in.isEmpty) {
      toast('Choose the check-in time.');
      return;
    }
    Navigator.of(context).pop(<String, String>{'mark': _mark, 'check_in': _in, 'check_out': _out, 'reason': reason});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(color: context.cardColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(16))),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Send to my clinic admin', style: boldTextStyle(size: 18)),
              4.height,
              Text('${attT(widget.session['clinic_name'])}  ·  ${attT(widget.session['scheduled_start'])}–${attT(widget.session['scheduled_end'])}', style: secondaryTextStyle(size: 12)),
              14.height,
              Wrap(
                spacing: 8,
                children: [
                  for (final m in const {'present': 'I worked', 'leave': 'Leave'}.entries)
                    ChoiceChip(
                      label: Text(m.value, style: TextStyle(fontSize: 13, color: _mark == m.key ? Colors.white : appColorPrimary)),
                      selected: _mark == m.key,
                      selectedColor: appColorPrimary,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _mark = m.key),
                    ),
                ],
              ),
              if (_mark == 'present') ...[
                12.height,
                Row(
                  children: [
                    Expanded(child: OutlinedButton(onPressed: () => _pick(true), child: Text('In: ${_in.isEmpty ? '--:--' : _in}'))),
                    10.width,
                    Expanded(child: OutlinedButton(onPressed: () => _pick(false), child: Text('Out: ${_out.isEmpty ? '--:--' : _out}'))),
                  ],
                ),
              ],
              12.height,
              TextField(
                controller: _reason,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(labelText: 'Reason (required)', hintText: 'e.g. Forgot to check in / home visit', border: OutlineInputBorder()),
              ),
              8.height,
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))),
                  12.width,
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                      onPressed: _send,
                      child: const Text('Send'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}