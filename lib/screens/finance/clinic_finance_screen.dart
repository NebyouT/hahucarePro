import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/utils/app_common.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// Clinic Finance (clinic admin). Expects the server endpoint:
///   GET clinic-finance?from=YYYY-MM-DD&to=YYYY-MM-DD&clinic_id=
/// returning { status:true, data:{ clinic:{id,name}, clinics:[{id,name}], deal, from, to,
///   online:{count,cancelled,collected,refunded,penalties,clinic_share,hahucare_share},
///   offline:{count,collected,owed_to_hahucare,clinic_keeps},
///   balance:{incentives_net,net_due_from_clinic,received_from_clinic,paid_to_clinic,balance,receivable,payable},
///   rows:[{paid_at,appointment_id,patient,service,channel,method,status,listing_price,clinic_base,
///          tier_charge,payable_to_clinic,receivable_from_clinic,refund_amount,penalty_amount}] } }
/// (the same data ClinicFinanceController::data() builds for the web page).
Future<Map<String, dynamic>> _financeCall(String endpoint) async {
  final res = await buildHttpResponse(endpoint);
  Map<String, dynamic> body = {};
  try {
    final decoded = jsonDecode(res.body.trim());
    if (decoded is Map) body = Map<String, dynamic>.from(decoded);
  } catch (_) {}
  if (res.statusCode == 404) throw 'Clinic Finance is not available on the server yet.';
  final okHttp = res.statusCode >= 200 && res.statusCode < 300;
  final okBody = body['status'] == true || body['status'] == 'success';
  if (!okHttp || !okBody) {
    final msg = body['message'];
    throw (msg is String && msg.isNotEmpty) ? msg : 'Something went wrong';
  }
  return body;
}

String _v(dynamic v) => v == null ? '' : '$v';

double _d(dynamic v) => v is num ? v.toDouble() : (double.tryParse('$v') ?? 0);

String _money(dynamic v) => '${appCurrency.value.currencySymbol}${_d(v).toStringAsFixed(2)}';

String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class ClinicFinanceScreen extends StatefulWidget {
  const ClinicFinanceScreen({super.key});

  @override
  State<ClinicFinanceScreen> createState() => _ClinicFinanceScreenState();
}

class _ClinicFinanceScreenState extends State<ClinicFinanceScreen> {
  late DateTimeRange _range;
  int _clinicId = 0;
  bool _loading = true;
  String _error = '';
  String _deal = '';
  List<Map<String, dynamic>> _clinics = [];
  Map<String, dynamic> _online = {};
  Map<String, dynamic> _offline = {};
  Map<String, dynamic> _balance = {};
  List<Map<String, dynamic>> _rows = [];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(start: DateTime(now.year, now.month, 1), end: DateTime(now.year, now.month, now.day));
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      var url = 'clinic-finance?from=${_day(_range.start)}&to=${_day(_range.end)}';
      if (_clinicId > 0) url += '&clinic_id=$_clinicId';
      final body = await _financeCall(url);
      final data = _map(body['data']);
      final clinics = data['clinics'] is List ? (data['clinics'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      final rows = data['rows'] is List ? (data['rows'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
      final clinic = _map(data['clinic']);
      if (!mounted) return;
      setState(() {
        _clinics = clinics;
        if (_clinicId == 0 && clinic['id'] != null) _clinicId = int.tryParse('${clinic['id']}') ?? 0;
        _deal = _v(data['deal']);
        _online = _map(data['online']);
        _offline = _map(data['offline']);
        _balance = _map(data['balance']);
        _rows = rows;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _load();
    }
  }

  Widget _stat(String label, String value, {Color? color}) {
    return Container(
      width: 112,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        children: [
          Text(value, style: boldTextStyle(size: 14, color: color), textAlign: TextAlign.center),
          2.height,
          Text(label, style: secondaryTextStyle(size: 11), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children, {String? hint}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        20.height,
        Text(title, style: boldTextStyle(size: 15)),
        if (hint != null) Text(hint, style: secondaryTextStyle(size: 11)).paddingTop(2),
        10.height,
        Wrap(spacing: 8, runSpacing: 8, children: children),
      ],
    );
  }

  Widget _kv(String label, String value, {Color? color}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: secondaryTextStyle(size: 11)),
          2.height,
          Text(value, style: boldTextStyle(size: 13, color: color)),
        ],
      ),
    );
  }

  Widget _rowCard(Map<String, dynamic> r) {
    final online = _v(r['channel']).toLowerCase() == 'online';
    final cancelled = _v(r['status']).toLowerCase() == 'cancelled';
    final listing = _d(r['listing_price']);
    final share = online ? _d(r['payable_to_clinic']) : listing - _d(r['receivable_from_clinic']);
    final refund = _d(r['refund_amount']);
    final penalty = _d(r['penalty_amount']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(_v(r['patient']).isEmpty ? 'Patient' : _v(r['patient']), style: boldTextStyle(size: 14))),
              _badge(online ? 'Online' : 'Reception', online ? Colors.blue : Colors.teal),
              6.width,
              _badge(cancelled ? 'Cancelled' : 'Paid', cancelled ? Colors.red : Colors.green),
            ],
          ),
          2.height,
          Text('${_v(r['paid_at'])}   ·   Booking #${_v(r['appointment_id'])}   ·   ${_v(r['method'])}', style: secondaryTextStyle(size: 11)),
          if (_v(r['service']).isNotEmpty) Text(_v(r['service']), style: primaryTextStyle(size: 12)).paddingTop(4),
          10.height,
          Row(
            children: [
              _kv('Patient paid', _money(listing)),
              _kv('Clinic share', _money(share), color: Colors.green),
              _kv('Owes HahuCare', _money(r['receivable_from_clinic']), color: Colors.orange),
            ],
          ),
          if (refund > 0 || penalty > 0) ...[
            8.height,
            Row(
              children: [
                _kv('Refunded', _money(refund), color: Colors.red),
                _kv('Penalty', _money(penalty), color: Colors.red),
                const Expanded(child: SizedBox.shrink()),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: 'Clinic Finance',
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      actions: [IconButton(onPressed: _pickRange, icon: const Icon(Icons.date_range, color: Colors.white))],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)),
                    )
                  else ...[
                    Text('${_day(_range.start)}  to  ${_day(_range.end)}', style: secondaryTextStyle(size: 12)),
                    if (_deal.isNotEmpty) Text('Deal: $_deal', style: secondaryTextStyle(size: 12)).paddingTop(2),
                    if (_clinics.length > 1)
                      DropdownButton<int>(
                        isExpanded: true,
                        value: _clinics.any((c) => int.tryParse('${c['id']}') == _clinicId) ? _clinicId : null,
                        items: _clinics.map((c) => DropdownMenuItem<int>(value: int.tryParse('${c['id']}') ?? 0, child: Text(_v(c['name']), overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _clinicId = v);
                          _load();
                        },
                      ),
                    _section('Online bookings', [
                      _stat('Bookings', _v(_online['count'])),
                      _stat('Cancelled', _v(_online['cancelled']), color: Colors.red),
                      _stat('Collected', _money(_online['collected'])),
                      _stat('Refunded', _money(_online['refunded']), color: Colors.red),
                      _stat('Penalties', _money(_online['penalties']), color: Colors.orange),
                      _stat('Clinic share', _money(_online['clinic_share']), color: Colors.green),
                      _stat('HahuCare share', _money(_online['hahucare_share']), color: Colors.blue),
                    ], hint: 'Collected by HahuCare'),
                    _section('Reception bookings', [
                      _stat('Bookings', _v(_offline['count'])),
                      _stat('Collected', _money(_offline['collected'])),
                      _stat('Owed to HahuCare', _money(_offline['owed_to_hahucare']), color: Colors.orange),
                      _stat('Clinic keeps', _money(_offline['clinic_keeps']), color: Colors.green),
                    ], hint: 'Collected by the clinic'),
                    _section('Balance with HahuCare', [
                      _stat('Staff incentives', _money(_balance['incentives_net'])),
                      _stat('Net due', _money(_balance['net_due_from_clinic'])),
                      _stat('Received from clinic', _money(_balance['received_from_clinic'])),
                      _stat('Paid to clinic', _money(_balance['paid_to_clinic'])),
                      _stat('Balance', _money(_balance['balance']), color: _d(_balance['balance']) >= 0 ? Colors.orange : Colors.green),
                    ], hint: 'Positive: the clinic pays HahuCare. Negative: HahuCare pays the clinic.'),
                    20.height,
                    Text('Payments (${_rows.length})', style: boldTextStyle(size: 15)),
                    10.height,
                    if (_rows.isEmpty) Text('No payments in this period.', style: secondaryTextStyle()) else ..._rows.take(300).map(_rowCard),
                    if (_rows.length > 300) Text('Showing the first 300 payments. Choose a shorter period.', style: secondaryTextStyle(size: 11)),
                  ],
                ],
              ),
            ),
    );
  }
}