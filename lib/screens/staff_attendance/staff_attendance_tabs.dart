import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/staff_attendance/att_common.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

// ------------------------------------------------------------ Take attendance
// Laravel API: GET/POST v1/attendance/roll-call

class RollCallTab extends StatefulWidget {
  const RollCallTab({super.key});

  @override
  State<RollCallTab> createState() => _RollCallTabState();
}

class _RollCallTabState extends State<RollCallTab> {
  bool _loadingClinics = true;
  bool _loading = false;
  bool _saving = false;
  String _error = '';
  List<Map<String, dynamic>> _clinics = [];
  int _clinicId = 0;
  late DateTime _date;
  List<Map<String, dynamic>> _rows = [];
  int _notScheduled = 0;
  final Map<int, Map<String, String>> _edits = {};

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _date = _today;
    _init();
  }

  Future<void> _init() async {
    final clinics = await attLoadClinics();
    if (!mounted) return;
    setState(() {
      _clinics = clinics;
      _clinicId = clinics.isNotEmpty ? attN(clinics.first['id']) : 0;
      _loadingClinics = false;
    });
    if (_clinicId > 0) await _loadRows();
  }

  Future<void> _loadRows() async {
    if (_clinicId == 0) return;
    setState(() {
      _loading = true;
      _error = '';
      _edits.clear();
    });
    try {
      final body = await attCall('v1/attendance/roll-call?clinic_id=$_clinicId&date=${attYmd(_date)}');
      final data = body['data'];
      if (!mounted) return;
      setState(() {
        _rows = attMaps(data is Map ? data['rows'] : null);
        _notScheduled = (data is Map && data['not_scheduled'] is List) ? (data['not_scheduled'] as List).length : 0;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rows = [];
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goto(DateTime d) {
    final min = _today.subtract(const Duration(days: 92));
    var day = DateTime(d.year, d.month, d.day);
    if (day.isAfter(_today)) day = _today;
    if (day.isBefore(min)) day = min;
    if (_edits.isNotEmpty) toast('Unsaved changes were discarded.');
    setState(() => _date = day);
    _loadRows();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _today.subtract(const Duration(days: 92)),
      lastDate: _today,
    );
    if (picked != null) _goto(picked);
  }

  Map<String, String> _presentEdit(Map<String, dynamic> row, {String note = ''}) {
    final inTime = attT(row['check_in']).isNotEmpty ? attT(row['check_in']) : attT(row['scheduled_start']);
    var out = attT(row['check_out']);
    if (out.isEmpty) {
      final now = DateTime.now();
      final end = attT(row['scheduled_end']);
      final p = end.split(':');
      final eh = p.length == 2 ? (int.tryParse(p[0]) ?? 24) : 24;
      final em = p.length == 2 ? (int.tryParse(p[1]) ?? 60) : 60;
      final endPassed = _date.isBefore(_today) || (_date == _today && (now.hour > eh || (now.hour == eh && now.minute >= em)));
      if (endPassed && p.length == 2) out = end;
    }
    return {'mark': 'present', 'check_in': inTime, 'check_out': out, 'note': note};
  }

  void _setMark(int index, String mark) {
    final row = _rows[index];
    final note = _edits[index]?['note'] ?? '';
    setState(() {
      _edits[index] = mark == 'present' ? _presentEdit(row, note: note) : {'mark': mark, 'note': note};
    });
  }

  void _markUnmarkedPresent() {
    var count = 0;
    setState(() {
      for (var i = 0; i < _rows.length; i++) {
        if (_rows[i]['log_id'] == null && !_edits.containsKey(i)) {
          _edits[i] = _presentEdit(_rows[i]);
          count++;
        }
      }
    });
    toast(count == 0 ? 'Everyone already has a record.' : '$count employee(s) marked present.');
  }

  Future<void> _pickTime(int index, String field) async {
    final current = _edits[index]?[field] ?? '';
    var initial = TimeOfDay.now();
    final parts = current.split(':');
    if (parts.length == 2) initial = TimeOfDay(hour: int.tryParse(parts[0]) ?? 8, minute: int.tryParse(parts[1]) ?? 0);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked != null) setState(() => _edits[index] = {...?_edits[index], field: attHhmm(picked)});
  }

  Future<void> _save() async {
    if (_edits.isEmpty || _saving || _clinicId == 0) return;
    final entries = <Map<String, dynamic>>[];
    _edits.forEach((index, edit) {
      final row = _rows[index];
      final entry = <String, dynamic>{
        'user_id': attN(row['user_id']),
        'session_type': attT(row['session_type']),
        'session_id': attN(row['session_id']),
        'mark': edit['mark'],
      };
      if (edit['mark'] == 'present') {
        entry['check_in'] = edit['check_in'];
        if ((edit['check_out'] ?? '').isNotEmpty) entry['check_out'] = edit['check_out'];
      }
      if ((edit['note'] ?? '').trim().isNotEmpty) entry['note'] = edit['note']!.trim();
      entries.add(entry);
    });

    setState(() => _saving = true);
    try {
      final body = await attCall(
        'v1/attendance/roll-call',
        method: HttpMethodType.POST,
        request: {'clinic_id': _clinicId, 'date': attYmd(_date), 'entries': entries},
      );
      toast(attT(body['message']).isEmpty ? 'Saved' : attT(body['message']));
      final data = body['data'];
      final errors = (data is Map && data['errors'] is List) ? data['errors'] as List : [];
      if (errors.isNotEmpty && mounted) {
        final lines = errors.whereType<Map>().map((e) {
          final match = _rows.where((r) => attN(r['user_id']) == attN(e['user_id']));
          final name = match.isNotEmpty ? attT(match.first['name']) : 'User ${attT(e['user_id'])}';
          return '$name: ${attT(e['message'])}';
        }).join('\n');
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Some entries were not saved'),
            content: Text(lines),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
      await _loadRows();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _rowCard(int index) {
    final r = _rows[index];
    final edit = _edits[index];
    final mark = edit?['mark'] ?? attT(r['mark']);
    final hasLog = r['log_id'] != null;
    final verification = attT(r['verification']);
    final marks = <String, String>{'present': 'Present', 'absent': 'Absent', 'leave': 'Leave'};
    if (hasLog) marks['clear'] = 'Clear';
    final inText = edit?['check_in'] ?? (attT(r['check_in']).isEmpty ? '--:--' : attT(r['check_in']));
    final outRaw = edit?['check_out'] ?? attT(r['check_out']);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(attT(r['name']), style: boldTextStyle(size: 15))),
              if (edit != null) attBadge('Changed', Colors.blue) else if (verification == 'pending') attBadge('Pending', Colors.orange),
            ],
          ),
          4.height,
          Text('${attT(r['role']).replaceAll('_', ' ')}  ·  ${attT(r['scheduled_start'])}–${attT(r['scheduled_end'])}', style: secondaryTextStyle(size: 12)),
          if (hasLog && edit == null) Text('Recorded: ${attT(r['mark']).isEmpty ? '-' : attT(r['mark']).capitalizeFirstLetter()}', style: secondaryTextStyle(size: 11)).paddingTop(2),
          10.height,
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: marks.entries.map((m) {
              final selected = mark == m.key;
              return ChoiceChip(
                label: Text(m.value, style: TextStyle(fontSize: 12, color: selected ? Colors.white : appColorPrimary)),
                selected: selected,
                selectedColor: appColorPrimary,
                backgroundColor: context.scaffoldBackgroundColor,
                showCheckmark: false,
                onSelected: (_) => _setMark(index, m.key),
              );
            }).toList(),
          ),
          if (mark == 'present') ...[
            8.height,
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: edit == null ? () => _setMark(index, 'present') : () => _pickTime(index, 'check_in'), child: Text('In: $inText'))),
                10.width,
                Expanded(child: OutlinedButton(onPressed: edit == null ? () => _setMark(index, 'present') : () => _pickTime(index, 'check_out'), child: Text('Out: ${outRaw.isEmpty ? '--:--' : outRaw}'))),
              ],
            ),
          ],
          if (edit != null) ...[
            10.height,
            TextFormField(
              key: ValueKey('note_${index}_${attYmd(_date)}'),
              initialValue: edit['note'] ?? '',
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Note (optional)', counterText: '', isDense: true, border: OutlineInputBorder()),
              onChanged: (v) => edit['note'] = v,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingClinics) return const Center(child: CircularProgressIndicator());
    if (_clinics.isEmpty) {
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('No clinics with scheduled employees were found.', style: secondaryTextStyle(), textAlign: TextAlign.center)));
    }
    final isToday = _date == _today;
    final isYesterday = _date == _today.subtract(const Duration(days: 1));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_clinics.length > 1)
                AttClinicDropdown(
                  clinics: _clinics,
                  value: _clinicId,
                  allowAll: false,
                  onChanged: (v) {
                    setState(() => _clinicId = v);
                    _loadRows();
                  },
                )
              else
                Text(attT(_clinics.first['name']), style: boldTextStyle(size: 14)),
              Row(
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _goto(_date.subtract(const Duration(days: 1)))),
                  OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_today, size: 16), label: Text(attYmd(_date))),
                  IconButton(icon: const Icon(Icons.chevron_right), onPressed: isToday ? null : () => _goto(_date.add(const Duration(days: 1)))),
                  const Spacer(),
                  ChoiceChip(
                    label: Text('Today', style: TextStyle(fontSize: 12, color: isToday ? Colors.white : appColorPrimary)),
                    selected: isToday,
                    selectedColor: appColorPrimary,
                    showCheckmark: false,
                    onSelected: (_) => _goto(_today),
                  ),
                  6.width,
                  ChoiceChip(
                    label: Text('Yesterday', style: TextStyle(fontSize: 12, color: isYesterday ? Colors.white : appColorPrimary)),
                    selected: isYesterday,
                    selectedColor: appColorPrimary,
                    showCheckmark: false,
                    onSelected: (_) => _goto(_today.subtract(const Duration(days: 1))),
                  ),
                ],
              ),
              if (_rows.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _markUnmarkedPresent,
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Unmarked → present'),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadRows,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_error.isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)))
                      else if (_rows.isEmpty)
                        Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text('Nobody is scheduled on this day.', style: secondaryTextStyle())))
                      else ...[
                        for (var i = 0; i < _rows.length; i++) _rowCard(i),
                        if (_notScheduled > 0) Text('$_notScheduled employee(s) are not scheduled on this day.', style: secondaryTextStyle(size: 12)),
                      ],
                    ],
                  ),
                ),
        ),
        if (_edits.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving...' : 'Save ${_edits.length} change(s)'),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ----------------------------------------------------------------- Report
// Laravel API: GET v1/attendance/report

class AttendanceReportTab extends StatefulWidget {
  const AttendanceReportTab({super.key});

  @override
  State<AttendanceReportTab> createState() => _AttendanceReportTabState();
}

class _AttendanceReportTabState extends State<AttendanceReportTab> {
  late AttRange _range;
  int _clinicId = 0;
  String _search = '';
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _clinics = [];
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _range = attRangeFor('month');
    _init();
  }

  Future<void> _init() async {
    final clinics = await attLoadClinics();
    if (!mounted) return;
    setState(() => _clinics = clinics);
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      var url = 'v1/attendance/report?from=${attYmd(_range.from)}&to=${attYmd(_range.to)}';
      if (_clinicId > 0) url += '&clinic_id=$_clinicId';
      final body = await attCall(url);
      final data = body['data'];
      final map = data is Map ? data : {};
      final list = attMaps(map['rows']).where((r) => r['status'] != null).toList();
      list.sort((a, b) => attT(b['date']).compareTo(attT(a['date'])));
      if (!mounted) return;
      setState(() {
        _totals = map['totals'] is Map ? Map<String, dynamic>.from(map['totals'] as Map) : {};
        _rows = list;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _rows;
    return _rows.where((r) => '${attT(r['name'])} ${attT(r['role'])} ${attT(r['clinic'])}'.toLowerCase().contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
    final pending = attN(_totals['pending']);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AttPeriodBar(
                onChanged: (r) {
                  _range = r;
                  _load();
                },
              ),
              AttClinicDropdown(
                clinics: _clinics,
                value: _clinicId,
                onChanged: (v) {
                  setState(() => _clinicId = v);
                  _load();
                },
              ),
              8.height,
              TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: const InputDecoration(hintText: 'Search name, role, clinic...', prefixIcon: Icon(Icons.search), isDense: true, border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_error.isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)))
                      else ...[
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            attTotal(context, 'Staff tracked', attT(_totals['staff'])),
                            attTotal(context, 'Present', attT(_totals['present']), color: Colors.green),
                            attTotal(context, 'Absent', attT(_totals['absent']), color: Colors.red),
                            attTotal(context, 'Late', attT(_totals['late']), color: Colors.orange),
                            attTotal(context, 'Missed check-out', attT(_totals['missed_checkout']), color: Colors.red),
                            attTotal(context, 'Excused', attT(_totals['excused'])),
                            attTotal(context, 'Worked', attDur(_totals['actual_minutes'])),
                            attTotal(context, 'Lost', attDur(_totals['lost_minutes']), color: Colors.red),
                            attTotal(context, 'Efficiency', _totals['efficiency'] == null ? '-' : '${_totals['efficiency']}%'),
                          ],
                        ),
                        if (pending > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                            child: Text('$pending record(s) are waiting for your verification. Approve them below or in the Requests tab.', style: TextStyle(color: Colors.orange.shade900, fontSize: 12)),
                          ),
                        16.height,
                        if (list.isEmpty)
                          Center(child: Text('No attendance records in this period.', style: secondaryTextStyle()))
                        else
                          ...list.map((r) => AttDayCard(
                                row: r,
                                showName: true,
                                onChanged: _load,
                                onOpen: attN(r['user_id']) > 0
                                    ? () => Navigator.of(context).push(
                                          MaterialPageRoute(builder: (_) => EmployeeAttendanceScreen(userId: attN(r['user_id']), clinicId: attN(r['clinic_id']), name: attT(r['name']))),
                                        )
                                    : null,
                              )),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------- Employee day by day
// Laravel API: GET v1/attendance/staff/{user}?clinic_id=&from=&to=

class EmployeeAttendanceScreen extends StatefulWidget {
  final int userId;
  final int clinicId;
  final String name;

  const EmployeeAttendanceScreen({
    super.key,
    required this.userId,
    required this.clinicId,
    required this.name,
  });

  @override
  State<EmployeeAttendanceScreen> createState() => _EmployeeAttendanceScreenState();
}

class _EmployeeAttendanceScreenState extends State<EmployeeAttendanceScreen> {
  late AttRange _range;
  bool _loading = true;
  String _error = '';
  Map<String, dynamic> _employee = {};
  Map<String, dynamic> _totals = {};
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    _range = attRangeFor('month');
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final body = await attCall('v1/attendance/staff/${widget.userId}?clinic_id=${widget.clinicId}&from=${attYmd(_range.from)}&to=${attYmd(_range.to)}');
      final data = body['data'];
      final map = data is Map ? data : {};
      final list = attMaps(map['rows']).where((r) => r['status'] != null).toList();
      list.sort((a, b) => attT(b['date']).compareTo(attT(a['date'])));
      if (!mounted) return;
      setState(() {
        _employee = map['employee'] is Map ? Map<String, dynamic>.from(map['employee'] as Map) : {};
        _totals = map['totals'] is Map ? Map<String, dynamic>.from(map['totals'] as Map) : {};
        _rows = list;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = '${attT(_employee['mobile'])}   ${attT(_employee['email'])}'.trim();
    return AppScaffoldNew(
      appBartitleText: widget.name.isEmpty ? 'Employee' : widget.name,
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AttPeriodBar(
                onChanged: (r) {
                  _range = r;
                  _load();
                },
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_error.isNotEmpty)
                          Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)))
                        else ...[
                          if (contact.isNotEmpty) Text(contact, style: secondaryTextStyle(size: 12)).paddingBottom(10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              attTotal(context, 'Present', attT(_totals['present']), color: Colors.green),
                              attTotal(context, 'Absent', attT(_totals['absent']), color: Colors.red),
                              attTotal(context, 'Late', attT(_totals['late']), color: Colors.orange),
                              attTotal(context, 'Missed check-out', attT(_totals['missed_checkout']), color: Colors.red),
                              attTotal(context, 'Worked', attDur(_totals['actual_minutes'])),
                              attTotal(context, 'Lost', attDur(_totals['lost_minutes']), color: Colors.red),
                              attTotal(context, 'Efficiency', _totals['efficiency'] == null ? '-' : '${_totals['efficiency']}%'),
                            ],
                          ),
                          16.height,
                          if (_rows.isEmpty)
                            Center(child: Text('No attendance records in this period.', style: secondaryTextStyle()))
                          else
                            ..._rows.map((r) => AttDayCard(row: r, onChanged: _load)),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}