import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/api/core_apis.dart';
import 'package:kivicare_clinic_admin/screens/appointment/model/appointments_res_model.dart';
import 'package:kivicare_clinic_admin/screens/clinic/model/clinics_res_model.dart';
import 'package:kivicare_clinic_admin/utils/app_common.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:kivicare_clinic_admin/utils/constants.dart';

/// Clinic admin finance view: completed appointments with amounts and totals.
/// Built only from the existing appointment-list API (status=checkout, first_date,
/// last_date, clinic_id, payment_status), which the server already limits to the
/// logged-in clinic admin's own clinics.
String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _money(num v) => '${appCurrency.value.currencySymbol}${v.toStringAsFixed(2)}';

class AppointmentOverviewScreen extends StatefulWidget {
  const AppointmentOverviewScreen({super.key});

  @override
  State<AppointmentOverviewScreen> createState() => _AppointmentOverviewScreenState();
}

class _AppointmentOverviewScreenState extends State<AppointmentOverviewScreen> {
  static const int _perPage = 50;
  static const int _maxPages = 40;

  late DateTimeRange _range;
  List<ClinicData> _clinics = [];
  int _clinicId = 0;
  String _payment = '';
  bool _loading = true;
  bool _capped = false;
  String _error = '';
  List<AppointmentData> _rows = [];

  static const _payments = <String, String>{
    '': 'All',
    'paid': 'Paid',
    'pending': 'Pending',
  };

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(start: DateTime(now.year, now.month, 1), end: DateTime(now.year, now.month, now.day));
    _init();
  }

  Future<void> _init() async {
    try {
      final list = <ClinicData>[];
      await CoreServiceApis.getClinicList(clinicList: list, perPage: 100);
      if (mounted) setState(() => _clinics = list);
    } catch (_) {
      // clinics are only used for the optional filter
    }
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final list = <AppointmentData>[];
      var page = 1;
      var last = false;
      while (!last && page <= _maxPages) {
        await CoreServiceApis.getAppointmentList(
          firstDate: _day(_range.start),
          lastDate: _day(_range.end),
          page: page,
          filterByStatus: StatusConst.checkout,
          clinicId: _clinicId > 0 ? _clinicId : null,
          paymentStatus: _payment,
          perPage: _perPage,
          appointments: list,
          lastPageCallBack: (isLast) => last = isLast,
        );
        page++;
      }
      if (!mounted) return;
      setState(() {
        _rows = List<AppointmentData>.from(list);
        _capped = !last;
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
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: _range,
    );
    if (picked != null) {
      setState(() => _range = picked);
      _load();
    }
  }

  num get _total => _rows.fold<num>(0, (s, a) => s + a.totalAmount);
  num get _paid => _rows.where((a) => a.paymentStatus == PaymentStatus.PAID).fold<num>(0, (s, a) => s + a.totalAmount);
  num get _pending => _rows.where((a) => a.paymentStatus == PaymentStatus.pending).fold<num>(0, (s, a) => s + a.totalAmount);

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

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${_day(_range.start)}  to  ${_day(_range.end)}', style: secondaryTextStyle(size: 12)),
        10.height,
        if (_clinics.length > 1)
          DropdownButton<int>(
            isExpanded: true,
            value: _clinicId,
            items: [
              const DropdownMenuItem<int>(value: 0, child: Text('All clinics')),
              ..._clinics.map((c) => DropdownMenuItem<int>(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis))),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _clinicId = v);
              _load();
            },
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _payments.entries.map((e) {
              final selected = _payment == e.key;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value, style: TextStyle(fontSize: 13, color: selected ? Colors.white : appColorPrimary)),
                  selected: selected,
                  selectedColor: appColorPrimary,
                  backgroundColor: context.cardColor,
                  showCheckmark: false,
                  onSelected: (_) {
                    if (_payment == e.key) return;
                    setState(() => _payment = e.key);
                    _load();
                  },
                ),
              );
            }).toList(),
          ),
        ),
        14.height,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat('Completed', '${_rows.length}'),
            _stat('Total amount', _money(_total), color: Colors.green),
            _stat('Paid', _money(_paid), color: Colors.blue),
            _stat('Pending', _money(_pending), color: Colors.orange),
          ],
        ),
        if (_capped)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Showing the first ${_rows.length} appointments. Choose a shorter period for exact totals.', style: secondaryTextStyle(size: 11)),
          ),
        16.height,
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

  Widget _card(AppointmentData a) {
    final status = a.paymentStatus;
    final paid = status == PaymentStatus.PAID;
    final badge = status.isEmpty ? '-' : status.replaceAll('_', ' ').capitalizeFirstLetter();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(a.userName.isEmpty ? 'Patient' : a.userName, style: boldTextStyle(size: 14))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (paid ? Colors.green : Colors.orange).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(badge, style: TextStyle(color: paid ? Colors.green : Colors.orange, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          2.height,
          Text('${a.appointmentDate}  ${a.appointmentTime}'.trim(), style: secondaryTextStyle(size: 11)),
          6.height,
          Text('${a.doctorName}  ·  ${a.clinicName}', style: primaryTextStyle(size: 12)),
          if (a.serviceName.isNotEmpty) Text(a.serviceName, style: secondaryTextStyle(size: 12)),
          10.height,
          Row(
            children: [
              _kv('Service amount', _money(a.serviceAmount)),
              _kv('Total amount', _money(a.totalAmount), color: Colors.green),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: 'Appointment Overview',
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      actions: [IconButton(onPressed: _pickRange, icon: const Icon(Icons.date_range, color: Colors.white))],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: _error.isNotEmpty || _rows.isEmpty ? 2 : _rows.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) return _header();
                  if (_error.isNotEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 30),
                      child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)),
                    );
                  }
                  if (_rows.isEmpty) {
                    return Center(child: Text('No completed appointments in this period.', style: secondaryTextStyle()));
                  }
                  return _card(_rows[index - 1]);
                },
              ),
            ),
    );
  }
}