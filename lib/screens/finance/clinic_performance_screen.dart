import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/api/core_apis.dart';
import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:kivicare_clinic_admin/screens/appointment/model/appointments_res_model.dart';
import 'package:kivicare_clinic_admin/utils/app_common.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:kivicare_clinic_admin/utils/constants.dart';

/// Top Clinics and Payment History (like the web dashboard tables), built from the
/// existing appointment-list API (status=checkout). The server already limits the
/// list to the logged-in clinic admin's clinics.
String _day(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _money(num v) => '${appCurrency.value.currencySymbol}${v.toStringAsFixed(2)}';

class _ClinicStat {
  final String name;
  int count = 0;
  num total = 0;
  num paid = 0;
  _ClinicStat(this.name);
}

class ClinicPerformanceScreen extends StatefulWidget {
  const ClinicPerformanceScreen({super.key});

  @override
  State<ClinicPerformanceScreen> createState() => _ClinicPerformanceScreenState();
}

class _ClinicPerformanceScreenState extends State<ClinicPerformanceScreen> {
  static const int _perPage = 50;
  static const int _maxPages = 40;

  late DateTimeRange _range;
  bool _loading = true;
  bool _capped = false;
  String _error = '';
  List<AppointmentData> _rows = [];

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
      final list = <AppointmentData>[];
      var page = 1;
      var last = false;
      while (!last && page <= _maxPages) {
        await CoreServiceApis.getAppointmentList(
          firstDate: _day(_range.start),
          lastDate: _day(_range.end),
          page: page,
          filterByStatus: StatusConst.checkout,
          clinicId: null,
          paymentStatus: '',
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

  List<_ClinicStat> get _clinics {
    final map = <String, _ClinicStat>{};
    for (final a in _rows) {
      final key = a.clinicName.isEmpty ? 'Clinic' : a.clinicName;
      final s = map.putIfAbsent(key, () => _ClinicStat(key));
      s.count++;
      s.total += a.totalAmount;
      if (a.paymentStatus == PaymentStatus.PAID) s.paid += a.totalAmount;
    }
    final list = map.values.toList();
    list.sort((a, b) => b.total.compareTo(a.total));
    return list;
  }

  List<AppointmentData> get _payments {
    final paid = _rows.where((a) => a.paymentStatus == PaymentStatus.PAID).toList();
    final dates = paid.map((a) => DateTime.tryParse(a.appointmentDate)).toList();
    if (paid.isNotEmpty && !dates.contains(null)) {
      final idx = List<int>.generate(paid.length, (i) => i);
      idx.sort((x, y) => dates[y]!.compareTo(dates[x]!));
      return idx.map((i) => paid[i]).toList();
    }
    return paid;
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

  Widget _clinicCard(int rank, _ClinicStat s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          CircleAvatar(radius: 16, backgroundColor: appColorPrimary.withValues(alpha: 0.12), child: Text('$rank', style: boldTextStyle(size: 13, color: appColorPrimary))),
          12.width,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: boldTextStyle(size: 14)),
                8.height,
                Row(
                  children: [
                    _kv('Appointments', '${s.count}'),
                    _kv('Total', _money(s.total), color: Colors.green),
                    _kv('Paid', _money(s.paid), color: Colors.blue),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentCard(AppointmentData a) {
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
              Text(_money(a.totalAmount), style: boldTextStyle(size: 14, color: Colors.green)),
            ],
          ),
          2.height,
          Text('${a.appointmentDate}  ${a.appointmentTime}'.trim(), style: secondaryTextStyle(size: 11)),
          6.height,
          Text('${a.clinicName}  ·  ${a.doctorName}', style: primaryTextStyle(size: 12)),
          if (a.serviceName.isNotEmpty) Text(a.serviceName, style: secondaryTextStyle(size: 12)),
        ],
      ),
    );
  }

  Widget _list(List<Widget> items, String emptyText) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text('${_day(_range.start)}  to  ${_day(_range.end)}', style: secondaryTextStyle(size: 12)),
          if (_capped) Text('Showing the first ${_rows.length} appointments. Choose a shorter period for exact totals.', style: secondaryTextStyle(size: 11)).paddingTop(4),
          12.height,
          if (_error.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)))
          else if (items.isEmpty)
            Padding(padding: const EdgeInsets.only(top: 30), child: Center(child: Text(emptyText, style: secondaryTextStyle())))
          else
            ...items,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final clinics = _clinics;
    final payments = _payments;
    return DefaultTabController(
      length: 2,
      child: AppScaffoldNew(
        appBartitleText: 'Top Clinics & Payments',
        appBarVerticalSize: Get.height * 0.12,
        hasLeadingWidget: true,
        actions: [IconButton(onPressed: _pickRange, icon: const Icon(Icons.date_range, color: Colors.white))],
        body: Column(
          children: [
            TabBar(
              labelColor: appColorPrimary,
              unselectedLabelColor: Colors.grey,
              indicatorColor: appColorPrimary,
              tabs: const [Tab(text: 'Top Clinics'), Tab(text: 'Payment History')],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        _list([for (var i = 0; i < clinics.length; i++) _clinicCard(i + 1, clinics[i])], 'No completed appointments in this period.'),
                        _list(payments.take(200).map(_paymentCard).toList(), 'No paid appointments in this period.'),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}