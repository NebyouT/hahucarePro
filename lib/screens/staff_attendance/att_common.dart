import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/api/core_apis.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/clinic/model/clinics_res_model.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// Shared helpers for the Staff Attendance screens.
/// The attendance API answers with "status": "success" (a string), so it is parsed here.
Map<String, dynamic> _decode(String text) {
  try {
    final decoded = jsonDecode(text.trim());
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
  } catch (_) {}
  return {};
}

Map<String, dynamic> _check(int code, Map<String, dynamic> body) {
  final okHttp = code >= 200 && code < 300;
  final okBody = body['status'] == 'success' || body['status'] == true;
  if (!okHttp || !okBody) {
    final msg = body['message'];
    throw (msg is String && msg.isNotEmpty) ? msg : 'Something went wrong';
  }
  return body;
}

Future<Map<String, dynamic>> attCall(
  String endpoint, {
  HttpMethodType method = HttpMethodType.GET,
  Map? request,
}) async {
  final res = await buildHttpResponse(endpoint, method: method, request: request);
  return _check(res.statusCode, _decode(res.body));
}

/// PATCH helper (the app's shared network helper has no PATCH).
Future<Map<String, dynamic>> attPatch(String endpoint, Map request) async {
  final res = await http.patch(buildBaseUrl(endpoint), headers: buildHeaderTokens(), body: jsonEncode(request));
  return _check(res.statusCode, _decode(res.body));
}

String attT(dynamic v) => v == null ? '' : '$v';

int attN(dynamic v) => v is int ? v : (int.tryParse('$v') ?? 0);

String attTwo(int v) => v.toString().padLeft(2, '0');

String attYmd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${attTwo(d.month)}-${attTwo(d.day)}';

String attHhmm(TimeOfDay t) => '${attTwo(t.hour)}:${attTwo(t.minute)}';

String attDur(dynamic minutes) {
  final m = attN(minutes);
  return '${m ~/ 60}h ${attTwo(m % 60)}m';
}

List<Map<String, dynamic>> attMaps(dynamic v) {
  final list = v is List ? v : [];
  return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}

Color attStatusColor(String status) {
  switch (status) {
    case 'COMPLETED':
    case 'CHECKED_IN':
      return Colors.green;
    case 'ABSENT':
    case 'MISSED_CHECKOUT':
      return Colors.red;
    case 'EXCUSED':
    case 'OFF':
      return Colors.blueGrey;
    default:
      return Colors.orange;
  }
}

Widget attBadge(String text, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
    child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
  );
}

Widget attTotal(BuildContext context, String label, String value, {Color? color}) {
  return Container(
    width: 104,
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
    decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
    child: Column(
      children: [
        Text(value, style: boldTextStyle(size: 16, color: color)),
        2.height,
        Text(label, style: secondaryTextStyle(size: 11), textAlign: TextAlign.center),
      ],
    ),
  );
}

/// Clinics of the logged-in admin (falls back to the clinics found in the staff list).
Future<List<Map<String, dynamic>>> attLoadClinics() async {
  try {
    final list = <ClinicData>[];
    await CoreServiceApis.getClinicList(clinicList: list, perPage: 100);
    final out = list.map((c) => <String, dynamic>{'id': c.id, 'name': c.name}).toList();
    if (out.isNotEmpty) return out;
  } catch (_) {}
  try {
    final body = await attCall('v1/attendance/staff');
    final data = body['data'];
    final staff = (data is Map && data['staff'] is List) ? data['staff'] as List : [];
    final seen = <int>{};
    final out = <Map<String, dynamic>>[];
    for (final s in staff) {
      if (s is Map) {
        final id = attN(s['clinic_id']);
        if (id > 0 && seen.add(id)) out.add({'id': id, 'name': attT(s['clinic'])});
      }
    }
    return out;
  } catch (_) {}
  return [];
}

Future<String?> attAskText(BuildContext context, String title, String hint, {required bool requiredText, String confirm = 'Confirm'}) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        maxLines: 3,
        maxLength: 255,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            final t = controller.text.trim();
            if (requiredText && t.isEmpty) return;
            Navigator.pop(ctx, t);
          },
          child: Text(confirm),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

// ------------------------------------------------------------ period buttons

class AttRange {
  final DateTime from;
  final DateTime to;
  const AttRange(this.from, this.to);
}

AttRange attRangeFor(String key) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (key) {
    case 'today':
      return AttRange(today, today);
    case 'week':
      return AttRange(today.subtract(Duration(days: today.weekday - 1)), today);
    case 'last':
      return AttRange(DateTime(now.year, now.month - 1, 1), DateTime(now.year, now.month, 0));
    default:
      return AttRange(DateTime(now.year, now.month, 1), today);
  }
}

class AttPeriodBar extends StatefulWidget {
  final String initial;
  final ValueChanged<AttRange> onChanged;

  const AttPeriodBar({super.key, this.initial = 'month', required this.onChanged});

  @override
  State<AttPeriodBar> createState() => _AttPeriodBarState();
}

class _AttPeriodBarState extends State<AttPeriodBar> {
  static const _labels = <String, String>{
    'today': 'Today',
    'week': 'This week',
    'month': 'This month',
    'last': 'Last month',
    'custom': 'Custom',
  };

  late String _key;
  late AttRange _range;

  @override
  void initState() {
    super.initState();
    _key = widget.initial;
    _range = attRangeFor(_key);
  }

  Future<void> _select(String key) async {
    if (key == 'custom') {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(now.year, now.month, now.day),
        initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
      );
      if (picked == null) return;
      setState(() {
        _key = key;
        _range = AttRange(picked.start, picked.end);
      });
    } else {
      if (_key == key) return;
      setState(() {
        _key = key;
        _range = attRangeFor(key);
      });
    }
    widget.onChanged(_range);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _labels.entries.map((e) {
              final selected = _key == e.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value, style: TextStyle(fontSize: 13, color: selected ? Colors.white : appColorPrimary)),
                  selected: selected,
                  selectedColor: appColorPrimary,
                  backgroundColor: context.cardColor,
                  showCheckmark: false,
                  onSelected: (_) => _select(e.key),
                ),
              );
            }).toList(),
          ),
        ),
        4.height,
        Text('${attYmd(_range.from)}  to  ${attYmd(_range.to)}', style: secondaryTextStyle(size: 12)),
      ],
    );
  }
}

class AttClinicDropdown extends StatelessWidget {
  final List<Map<String, dynamic>> clinics;
  final int value;
  final bool allowAll;
  final ValueChanged<int> onChanged;

  const AttClinicDropdown({super.key, required this.clinics, required this.value, required this.onChanged, this.allowAll = true});

  @override
  Widget build(BuildContext context) {
    if (clinics.length < 2) return const SizedBox.shrink();
    return DropdownButton<int>(
      isExpanded: true,
      value: value,
      items: [
        if (allowAll) const DropdownMenuItem<int>(value: 0, child: Text('All clinics')),
        ...clinics.map((c) => DropdownMenuItem<int>(value: attN(c['id']), child: Text(attT(c['name']), overflow: TextOverflow.ellipsis))),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

// ----------------------------------------------------------------- day card

/// One attendance day. For the clinic admin it also shows Approve / Reject
/// (pending), Set check-out (missed check-out) and Excuse (absent / missed).
class AttDayCard extends StatefulWidget {
  final Map<String, dynamic> row;
  final bool showName;
  final bool showActions;
  final VoidCallback? onChanged;
  final VoidCallback? onOpen;

  const AttDayCard({super.key, required this.row, this.showName = false, this.showActions = true, this.onChanged, this.onOpen});

  @override
  State<AttDayCard> createState() => _AttDayCardState();
}

class _AttDayCardState extends State<AttDayCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job, String okMessage) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
      toast(okMessage);
      widget.onChanged?.call();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve() {
    return _run(() async {
      await attCall('v1/attendance/requests/${attN(widget.row['log_id'])}/verify', method: HttpMethodType.POST, request: {'decision': 'approve'});
    }, 'Approved');
  }

  Future<void> _reject() async {
    final reason = await attAskText(context, 'Reject request', 'Reason (required)', requiredText: true, confirm: 'Reject');
    if (reason == null || reason.isEmpty) return;
    await _run(() async {
      await attCall('v1/attendance/requests/${attN(widget.row['log_id'])}/verify', method: HttpMethodType.POST, request: {'decision': 'reject', 'reject_reason': reason});
    }, 'Rejected');
  }

  Future<void> _excuse() async {
    final note = await attAskText(context, 'Excuse this shift', 'Note (optional)', requiredText: false);
    if (note == null) return;
    final r = widget.row;
    await _run(() async {
      if (r['log_id'] != null) {
        final body = <String, dynamic>{'action': 'excuse'};
        if (note.isNotEmpty) body['note'] = note;
        await attPatch('v1/attendance/${attN(r['log_id'])}/excuse', body);
      } else {
        final body = <String, dynamic>{
          'action': 'excuse',
          'user_id': attN(r['user_id']),
          'clinic_id': attN(r['clinic_id']),
          'session_type': attT(r['session_type']),
          'session_id': attN(r['session_id']),
          'work_date': attT(r['date']),
        };
        if (note.isNotEmpty) body['note'] = note;
        await attCall('v1/attendance/excuse', method: HttpMethodType.POST, request: body);
      }
    }, 'Shift excused');
  }

  Future<void> _setCheckout() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked == null) return;
    await _run(() async {
      await attPatch('v1/attendance/${attN(widget.row['log_id'])}/excuse', {'action': 'set_checkout', 'check_out_time': attHhmm(picked)});
    }, 'Check-out saved');
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final status = attT(r['status']);
    final late = attN(r['late_minutes']);
    final pending = attT(r['verification']) == 'pending';
    final hasLog = r['log_id'] != null;
    final canVerify = pending && hasLog;
    final canFix = status == 'MISSED_CHECKOUT' && hasLog;
    final canExcuse = status == 'ABSENT' || status == 'MISSED_CHECKOUT';
    final showBar = widget.showActions && (canVerify || canFix || canExcuse);
    final title = widget.showName ? '${attT(r['date'])}  ·  ${attT(r['name'])}' : attT(r['date']);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: widget.onOpen,
            child: Row(
              children: [
                Expanded(child: Text(title, style: boldTextStyle(size: 13, color: widget.onOpen != null ? appColorPrimary : null))),
                if (pending) ...[attBadge('Pending', Colors.orange), 6.width],
                attBadge(status.replaceAll('_', ' '), attStatusColor(status)),
              ],
            ),
          ),
          4.height,
          Text('${attT(r['clinic'])}  ·  ${attT(r['scheduled'])}', style: secondaryTextStyle(size: 12)),
          if (widget.showName && attT(r['role']).isNotEmpty) Text(attT(r['role']).replaceAll('_', ' '), style: secondaryTextStyle(size: 11)).paddingTop(2),
          4.height,
          Text(
            'In ${attT(r['check_in']).isEmpty ? '--:--' : attT(r['check_in'])}   Out ${attT(r['check_out']).isEmpty ? '--:--' : attT(r['check_out'])}${late > 0 ? '   Late $late min' : ''}',
            style: primaryTextStyle(size: 12),
          ),
          if (r['actual'] != null || r['lost'] != null) Text('Worked ${attDur(r['actual'])}   Lost ${attDur(r['lost'])}', style: secondaryTextStyle(size: 11)).paddingTop(2),
          if (attT(r['note']).isNotEmpty) Text(attT(r['note']), style: secondaryTextStyle(size: 11)).paddingTop(4),
          if (showBar)
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 4,
                children: [
                  if (canVerify) TextButton(onPressed: _busy ? null : _approve, child: const Text('Approve')),
                  if (canVerify) TextButton(onPressed: _busy ? null : _reject, child: const Text('Reject')),
                  if (canFix) TextButton(onPressed: _busy ? null : _setCheckout, child: const Text('Set check-out')),
                  if (canExcuse) TextButton(onPressed: _busy ? null : _excuse, child: const Text('Excuse')),
                ],
              ),
            ),
        ],
      ),
    );
  }
}