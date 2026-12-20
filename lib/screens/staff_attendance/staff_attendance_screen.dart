import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/staff_attendance/att_common.dart';
import 'package:kivicare_clinic_admin/screens/staff_attendance/staff_attendance_tabs.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// Clinic admin: Staff Attendance (Requests, Employees, Take, Report).
/// Laravel API: /api/v1/attendance/...
class StaffAttendanceScreen extends StatelessWidget {
  const StaffAttendanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: AppScaffoldNew(
        appBartitleText: 'Staff Attendance',
        appBarVerticalSize: Get.height * 0.12,
        hasLeadingWidget: true,
        body: Column(
          children: [
            TabBar(
              isScrollable: true,
              labelColor: appColorPrimary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: appColorPrimary,
              tabs: const [
                Tab(text: 'Requests'),
                Tab(text: 'Employees'),
                Tab(text: 'Take'),
                Tab(text: 'Report'),
              ],
            ),
            const Expanded(
              child: TabBarView(
                children: [
                  _RequestsTab(),
                  _EmployeesTab(),
                  RollCallTab(),
                  AttendanceReportTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Requests

class _RequestsTab extends StatefulWidget {
  const _RequestsTab();

  @override
  State<_RequestsTab> createState() => _RequestsTabState();
}

class _RequestsTabState extends State<_RequestsTab> {
  static const _filters = <String, String>{
    'pending': 'Pending',
    'verified': 'Verified',
    'rejected': 'Rejected',
    'all': 'All',
  };

  String _filter = 'pending';
  int _clinicId = 0;
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _clinics = [];
  List<Map<String, dynamic>> _rows = [];
  final Set<int> _busy = {};

  @override
  void initState() {
    super.initState();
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
      var url = 'v1/attendance/requests?status=$_filter';
      if (_clinicId > 0) url += '&clinic_id=$_clinicId';
      final body = await attCall(url);
      if (!mounted) return;
      setState(() => _rows = attMaps(body['data']));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(Map<String, dynamic> row, String decision, {String reason = ''}) async {
    final id = attN(row['log_id']);
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      final request = <String, dynamic>{'decision': decision};
      if (decision == 'reject') request['reject_reason'] = reason;
      final body = await attCall('v1/attendance/requests/$id/verify', method: HttpMethodType.POST, request: request);
      toast(attT(body['message']).isEmpty ? 'Done' : attT(body['message']));
      await _load();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _askReject(Map<String, dynamic> row) async {
    final reason = await attAskText(context, 'Reject request', 'Reason (required)', requiredText: true, confirm: 'Reject');
    if (reason != null && reason.isNotEmpty) await _decide(row, 'reject', reason: reason);
  }

  Widget _info(String label, String value) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 92, child: Text(label, style: secondaryTextStyle(size: 12))),
          Expanded(child: Text(value, style: primaryTextStyle(size: 13))),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final verification = attT(r['verification']);
    final pending = verification == 'pending';
    final busy = _busy.contains(attN(r['log_id']));
    final color = verification == 'verified' ? Colors.green : (verification == 'rejected' ? Colors.red : Colors.orange);
    final late = attN(r['late_minutes']);
    final leave = attT(r['mark']).toLowerCase() == 'leave';
    final asked = leave ? 'Leave' : '${attT(r['check_in']).isEmpty ? '--:--' : attT(r['check_in'])}  →  ${attT(r['check_out']).isEmpty ? '...' : attT(r['check_out'])}';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(attT(r['name']).isEmpty ? 'Employee' : attT(r['name']), style: boldTextStyle(size: 15))),
              attBadge(verification.isEmpty ? '-' : verification.capitalizeFirstLetter(), color),
            ],
          ),
          6.height,
          _info('Clinic', attT(r['clinic'])),
          _info('Role', attT(r['role']).replaceAll('_', ' ')),
          _info('Day', attT(r['work_date'])),
          _info('Scheduled', attT(r['scheduled'])),
          _info('Asked for', asked),
          _info('Late', late > 0 ? '$late min' : ''),
          _info('Reason', attT(r['reason'])),
          _info('Rejected', attT(r['reject_reason'])),
          if (pending) ...[
            14.height,
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: busy ? null : () => _askReject(r), child: const Text('Reject'))),
                12.width,
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                    onPressed: busy ? null : () => _decide(r, 'approve'),
                    child: Text(busy ? 'Please wait...' : 'Approve'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: AttClinicDropdown(
            clinics: _clinics,
            value: _clinicId,
            onChanged: (v) {
              setState(() => _clinicId = v);
              _load();
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: _filters.entries.map((e) {
              final selected = _filter == e.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value, style: TextStyle(fontSize: 13, color: selected ? Colors.white : appColorPrimary)),
                  selected: selected,
                  selectedColor: appColorPrimary,
                  backgroundColor: context.cardColor,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (_filter == e.key) return;
                    setState(() => _filter = e.key);
                    _load();
                  },
                ),
              );
            }).toList(),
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
                      else if (_rows.isEmpty)
                        Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text(_filter == 'pending' ? 'Nothing waiting for verification.' : 'No requests found.', style: secondaryTextStyle())))
                      else
                        ..._rows.map(_card),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------- Employees

class _EmployeesTab extends StatefulWidget {
  const _EmployeesTab();

  @override
  State<_EmployeesTab> createState() => _EmployeesTabState();
}

class _EmployeesTabState extends State<_EmployeesTab> {
  late AttRange _range;
  int _clinicId = 0;
  String _search = '';
  bool _loading = true;
  String _error = '';
  List<Map<String, dynamic>> _clinics = [];
  List<Map<String, dynamic>> _staff = [];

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
      var url = 'v1/attendance/staff?from=${attYmd(_range.from)}&to=${attYmd(_range.to)}';
      if (_clinicId > 0) url += '&clinic_id=$_clinicId';
      final body = await attCall(url);
      final data = body['data'];
      if (!mounted) return;
      setState(() => _staff = attMaps(data is Map ? data['staff'] : null));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _visible {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _staff;
    return _staff.where((s) => '${attT(s['name'])} ${attT(s['role'])} ${attT(s['clinic'])} ${attT(s['mobile'])}'.toLowerCase().contains(q)).toList();
  }

  Widget _stat(String label, String value, {Color? color}) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: boldTextStyle(size: 14, color: color)),
          2.height,
          Text(label, style: secondaryTextStyle(size: 10), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final efficiency = r['efficiency'];
    final pending = attN(r['pending_all_time']);
    final partTime = attT(r['employment_type']) == 'PART_TIME';
    final sub = [attT(r['role']).replaceAll('_', ' '), attT(r['mobile'])].where((e) => e.isNotEmpty).join('  ·  ');
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => EmployeeAttendanceScreen(userId: attN(r['user_id']), clinicId: attN(r['clinic_id']), name: attT(r['name']))),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(attT(r['name']), style: boldTextStyle(size: 15))),
                attBadge(partTime ? 'Part-time' : 'Full-time', Colors.blueGrey),
              ],
            ),
            if (sub.isNotEmpty) Text(sub, style: secondaryTextStyle(size: 12)).paddingTop(2),
            if (attT(r['clinic']).isNotEmpty) Text(attT(r['clinic']), style: secondaryTextStyle(size: 12)).paddingTop(2),
            14.height,
            Row(
              children: [
                _stat('Present', attT(r['present']), color: Colors.green),
                _stat('Late', attT(r['late']), color: Colors.orange),
                _stat('Absent', attT(r['absent']), color: Colors.red),
                _stat('Leave', attT(r['excused'])),
                _stat('To verify', '$pending', color: pending > 0 ? Colors.orange : null),
              ],
            ),
            12.height,
            Row(
              children: [
                _stat('Worked', attDur(r['actual_minutes'])),
                _stat('Lost', attDur(r['lost_minutes']), color: attN(r['lost_minutes']) > 0 ? Colors.red : null),
                _stat('Efficiency', efficiency == null ? '-' : '$efficiency%'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _visible;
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
                      else if (list.isEmpty)
                        Padding(padding: const EdgeInsets.only(top: 40), child: Center(child: Text('No employees found.', style: secondaryTextStyle())))
                      else
                        ...list.map(_card),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}