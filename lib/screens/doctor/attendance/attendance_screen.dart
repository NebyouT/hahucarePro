import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:kivicare_clinic_admin/main.dart';
import 'package:nb_utils/nb_utils.dart';

import '../../../components/app_scaffold.dart';
import '../../../utils/empty_error_state_widget.dart';
import 'attendance_api.dart';
import 'attendance_models.dart';
import 'attendance_request_sheet.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

String _statusLabel(String s) {
  switch (s) {
    case 'COMPLETED':
      return 'Completed';
    case 'CHECKED_IN':
      return 'Checked in';
    case 'MISSED_CHECKOUT':
      return 'Missed check-out';
    case 'ABSENT':
      return 'Absent';
    case 'EXCUSED':
      return 'Excused';
    case 'OFF':
      return 'Off';
    case 'PENDING':
      return 'Pending';
    case 'NOT_CHECKED_IN':
      return 'Not checked in';
    case 'ENDED':
      return 'Ended';
    default:
      return s;
  }
}

Color _statusColor(String s) {
  switch (s) {
    case 'COMPLETED':
      return Colors.green;
    case 'CHECKED_IN':
      return Colors.blue;
    case 'MISSED_CHECKOUT':
    case 'PENDING':
      return Colors.orange;
    case 'ABSENT':
      return Colors.red;
    default:
      return Colors.grey;
  }
}

String _hm(int minutes) => '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';

String _clock(String? iso) {
  if (iso == null || iso.isEmpty) return '—';
  // e.g. 2026-12-12T09:05:00+03:00 -> 09:05 (the server's own clock, no timezone conversion)
  return iso.length >= 16 ? iso.substring(11, 16) : iso;
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  AttendanceToday? _today;
  AttendanceMine? _mine;
  bool _loading = true;
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _msg(Object e) {
    if (e is AttendanceApiException) return e.message;
    if (e is TimeoutException) return AttendanceStrings.locationTimeout;
    return e.toString();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = '';
      });
    }
    try {
      final today = await AttendanceApi.today();
      final mine = await AttendanceApi.mine();
      if (!mounted) return;
      setState(() {
        _today = today;
        _mine = mine;
      });
    } catch (e) {
      if (!mounted) return;
      if (_today == null) {
        setState(() => _error = _msg(e));
      } else {
        toast(_msg(e));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Position> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const AttendanceApiException('GPS_OFF', AttendanceStrings.gpsOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const AttendanceApiException('PERMISSION', AttendanceStrings.permissionDenied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const AttendanceApiException('PERMISSION', AttendanceStrings.permissionForever);
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
    );
  }

  Future<void> _punch(TodaySession s, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pos = await _currentPosition();
      final message = await AttendanceApi.punch(
        action: action,
        session: s,
        lat: pos.latitude,
        lng: pos.longitude,
        isMock: pos.isMocked,
        accuracyM: pos.accuracy,
      );
      toast(message);
    } catch (e) {
      toast(_msg(e));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load(silent: true);
  }

  Future<void> _toggle(TodaySession s, bool enabled) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await AttendanceApi.toggle(sessionId: s.sessionId, sessionType: s.sessionType, enabled: enabled);
    } catch (e) {
      toast(_msg(e));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load(silent: true);
  }

  Future<void> _openRequest({
    required int clinicId,
    required String sessionType,
    required int sessionId,
    required String workDate,
    required String title,
  }) async {
    final sent = await Get.bottomSheet<bool>(
      AttendanceRequestSheet(clinicId: clinicId, sessionType: sessionType, sessionId: sessionId, workDate: workDate, title: title),
      isScrollControlled: true,
    );
    if (sent == true) _load(silent: true);
  }

  String _todayDate() {
    final n = DateTime.now();
    return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  bool _canRequestRow(AttendanceRow r) {
    if (r.status != 'ABSENT' && r.status != 'PENDING') return false;
    final d = DateTime.tryParse(r.date);
    if (d == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return !d.isBefore(today.subtract(const Duration(days: 14))) && d.isBefore(today.add(const Duration(days: 1)));
  }

  Widget _chip(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(_statusLabel(status), style: boldTextStyle(size: 12, color: color)),
    );
  }

  BoxDecoration _cardDecoration() {
    final theme = Theme.of(context);
    return BoxDecoration(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: theme.dividerColor),
    );
  }

  Widget _statCard(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: _cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: secondaryTextStyle(size: 11)),
            6.height,
            Text(value, style: boldTextStyle(size: 16)),
          ],
        ),
      ),
    );
  }

  Widget _stats(AttendanceMine mine) {
    final eff = mine.totals.efficiency;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${mine.from}  →  ${mine.to}', style: secondaryTextStyle(size: 12)),
        8.height,
        Row(
          children: [
            _statCard(AttendanceStrings.actualTime, _hm(mine.totals.actualMinutes)),
            8.width,
            _statCard(AttendanceStrings.lostTime, _hm(mine.totals.lostMinutes)),
            8.width,
            _statCard(AttendanceStrings.efficiency, eff == null ? '—' : '$eff%'),
          ],
        ),
      ],
    );
  }

  Widget _sessionCard(TodaySession s) {
    final fullTime = s.employmentType == 'FULL_TIME';
    final verification = s.verification;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(s.clinicName, style: boldTextStyle(size: 15))),
              _chip(verification == 'pending' ? 'PENDING' : s.status),
            ],
          ),
          4.height,
          Text(
            '${s.scheduledStart}–${s.scheduledEnd}${s.employmentType.isEmpty ? '' : ' · ${fullTime ? 'Full-time' : 'Part-time'}'}',
            style: secondaryTextStyle(size: 13),
          ),
          if (s.checkInAt != null || s.checkOutAt != null) ...[
            8.height,
            Text('In ${_clock(s.checkInAt)}   ·   Out ${_clock(s.checkOutAt)}', style: primaryTextStyle(size: 13)),
          ],
          if (!s.attendanceEnabled) ...[
            8.height,
            const Text(AttendanceStrings.attendanceOff),
          ],
          if (s.attendanceEnabled && !s.locationSet) ...[
            8.height,
            Text(AttendanceStrings.locationNotSet, style: secondaryTextStyle(size: 12)),
          ],
          if (verification == 'pending') ...[
            8.height,
            Text(AttendanceStrings.waitingVerification, style: secondaryTextStyle(size: 12)),
          ],
          if (s.rejectedReason != null && s.rejectedReason!.isNotEmpty) ...[
            8.height,
            Text('${AttendanceStrings.rejectedPrefix}${s.rejectedReason}', style: boldTextStyle(size: 12, color: Colors.red)),
          ],
          12.height,
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (s.canCheckIn)
                ElevatedButton.icon(
                  onPressed: _busy ? null : () => _punch(s, 'CHECK_IN'),
                  icon: const Icon(Icons.login, size: 18),
                  label: const Text(AttendanceStrings.checkIn),
                ),
              if (s.canCheckOut)
                ElevatedButton.icon(
                  onPressed: _busy ? null : () => _punch(s, 'CHECK_OUT'),
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text(AttendanceStrings.checkOut),
                ),
              if (s.canRequest)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _openRequest(
                            clinicId: s.clinicId,
                            sessionType: s.sessionType,
                            sessionId: s.sessionId,
                            workDate: _todayDate(),
                            title: '${s.clinicName} · ${s.scheduledStart}–${s.scheduledEnd}',
                          ),
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: const Text(AttendanceStrings.sendRequest),
                ),
            ],
          ),
          if (s.employmentType.isNotEmpty && !fullTime)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(AttendanceStrings.attendanceOn),
              value: s.attendanceEnabled,
              onChanged: _busy ? null : (v) => _toggle(s, v),
            ),
        ],
      ),
    );
  }

  Widget _rowCard(AttendanceRow r) {
    final extra = <String>[];
    if (r.note != null && r.note!.isNotEmpty) extra.add(r.note!);
    if (r.reason != null && r.reason!.isNotEmpty) extra.add('Reason: ${r.reason}');
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(r.date, style: boldTextStyle(size: 14))),
              _chip(r.status),
            ],
          ),
          4.height,
          Text('${r.clinic} · ${r.scheduled}', style: secondaryTextStyle(size: 12)),
          6.height,
          Text(
            'In ${r.checkIn ?? '—'}   Out ${r.checkOut ?? '—'}   Actual ${_hm(r.actual)}   Lost ${_hm(r.lost)}',
            style: primaryTextStyle(size: 12),
          ),
          for (final line in extra) ...[
            4.height,
            Text(line, style: secondaryTextStyle(size: 12)),
          ],
          if (_canRequestRow(r)) ...[
            8.height,
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _openRequest(
                          clinicId: r.clinicId,
                          sessionType: r.sessionType,
                          sessionId: r.sessionId,
                          workDate: r.date,
                          title: '${r.clinic} · ${r.date} · ${r.scheduled}',
                        ),
                icon: const Icon(Icons.send_outlined, size: 18),
                label: const Text(AttendanceStrings.sendRequest),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _today == null) return const Center(child: CircularProgressIndicator());
    if (_error.isNotEmpty && _today == null) {
      return NoDataWidget(
        title: _error,
        retryText: locale.value.reload,
        imageWidget: const ErrorStateWidget(),
        onRetry: () => _load(),
      );
    }
    final today = _today;
    final mine = _mine;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (_busy) const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator()),
          if (mine != null) ...[
            _stats(mine),
            20.height,
          ],
          Text(AttendanceStrings.todaySection, style: boldTextStyle(size: 16)),
          10.height,
          if (today == null || today.sessions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(AttendanceStrings.noSessionToday, style: secondaryTextStyle()),
            )
          else
            ...today.sessions.map(_sessionCard),
          10.height,
          Text(AttendanceStrings.historySection, style: boldTextStyle(size: 16)),
          10.height,
          if (mine == null || mine.rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(AttendanceStrings.noHistory, style: secondaryTextStyle()),
            )
          else
            ...mine.rows.map(_rowCard),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: AttendanceStrings.title,
      appBarVerticalSize: Get.height * 0.12,
      body: _body(),
    );
  }
}