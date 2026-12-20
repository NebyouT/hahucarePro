import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/api/core_apis.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/clinic/model/clinics_res_model.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// Clinic admin: all patient reviews for the doctors of one of their clinics.
/// Laravel API: GET get-rating?clinic_id=..&per_page=..&page=..
class ClinicReviewsScreen extends StatefulWidget {
  const ClinicReviewsScreen({super.key});

  @override
  State<ClinicReviewsScreen> createState() => _ClinicReviewsScreenState();
}

class _ClinicReviewsScreenState extends State<ClinicReviewsScreen> {
  static const int _perPage = 15;

  final ScrollController _scroll = ScrollController();
  List<ClinicData> _clinics = [];
  int? _clinicId;
  List<Map<String, dynamic>> _reviews = [];
  int _page = 1;
  bool _lastPage = false;
  bool _loadingClinics = true;
  bool _loading = false;
  bool _loadingMore = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
        _loadMore();
      }
    });
    _init();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final list = <ClinicData>[];
      await CoreServiceApis.getClinicList(clinicList: list, perPage: 100);
      if (!mounted) return;
      setState(() {
        _clinics = list;
        _clinicId = list.isNotEmpty ? list.first.id : null;
      });
      if (_clinicId != null) await _loadFirst();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loadingClinics = false);
    }
  }

  Future<List<Map<String, dynamic>>> _fetch(int page) async {
    final res = await handleResponse(await buildHttpResponse('get-rating?clinic_id=$_clinicId&per_page=$_perPage&page=$page'));
    final data = res is Map ? res['data'] : null;
    final list = data is List ? data : [];
    return list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _loadFirst() async {
    if (_clinicId == null) return;
    setState(() {
      _loading = true;
      _error = '';
      _page = 1;
      _lastPage = false;
      _reviews = [];
    });
    try {
      final items = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _reviews = items;
        _lastPage = items.length < _perPage;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _lastPage || _clinicId == null) return;
    setState(() => _loadingMore = true);
    try {
      final items = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _page += 1;
        _reviews.addAll(items);
        _lastPage = items.length < _perPage;
      });
    } catch (e) {
      if (mounted) toast(e.toString());
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  double _ratingOf(Map<String, dynamic> r) {
    final v = r['rating'];
    if (v is num) return v.toDouble();
    return double.tryParse('$v') ?? 0;
  }

  String _text(dynamic v) => v == null ? '' : '$v';

  Widget _stars(double rating) {
    final full = rating.round().clamp(0, 5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) => Icon(i < full ? Icons.star_rounded : Icons.star_outline_rounded, size: 16, color: Colors.amber)),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final name = _text(r['username']).isEmpty ? 'Patient' : _text(r['username']);
    final image = _text(r['profile_image']);
    final title = _text(r['title']);
    final msg = _text(r['review_msg']);
    final service = _text(r['service_name']);
    final created = _text(r['created_at']);
    final date = created.length >= 10 ? created.substring(0, 10) : created;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: appColorPrimary.withValues(alpha: 0.12),
                backgroundImage: image.isNotEmpty ? NetworkImage(image) : null,
                onBackgroundImageError: image.isNotEmpty ? (_, __) {} : null,
                child: image.isEmpty ? Text(name.substring(0, 1).toUpperCase(), style: boldTextStyle(color: appColorPrimary)) : null,
              ),
              12.width,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: boldTextStyle(size: 14)),
                    2.height,
                    Text(date, style: secondaryTextStyle(size: 11)),
                  ],
                ),
              ),
              _stars(_ratingOf(r)),
            ],
          ),
          if (service.isNotEmpty) ...[
            8.height,
            Text(service, style: secondaryTextStyle(size: 12)),
          ],
          if (title.isNotEmpty) ...[
            8.height,
            Text(title, style: boldTextStyle(size: 13)),
          ],
          if (msg.isNotEmpty) ...[
            4.height,
            Text(msg, style: primaryTextStyle(size: 13)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double average = 0;
    if (_reviews.isNotEmpty) {
      average = _reviews.map(_ratingOf).reduce((a, b) => a + b) / _reviews.length;
    }

    Widget body;
    if (_loadingClinics) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_clinics.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error.isNotEmpty ? _error : 'No clinics found.', style: secondaryTextStyle(), textAlign: TextAlign.center),
        ),
      );
    } else {
      body = Column(
        children: [
          if (_clinics.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: DropdownButton<int>(
                isExpanded: true,
                value: _clinicId,
                items: _clinics.map((c) => DropdownMenuItem<int>(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _clinicId = v);
                  _loadFirst();
                },
              ),
            ),
          if (_reviews.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 22),
                  6.width,
                  Text(average.toStringAsFixed(1), style: boldTextStyle(size: 18)),
                  8.width,
                  Text('average of ${_reviews.length} loaded review(s)', style: secondaryTextStyle(size: 12)),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadFirst,
                    child: ListView(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        if (_error.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)),
                          )
                        else if (_reviews.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 40),
                            child: Center(child: Text('No reviews yet for this clinic.', style: secondaryTextStyle())),
                          )
                        else
                          ..._reviews.map(_card),
                        if (_loadingMore)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      );
    }

    return AppScaffoldNew(
      appBartitleText: 'Reviews',
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      body: body,
    );
  }
}