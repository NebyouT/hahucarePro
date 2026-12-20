import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// Add / edit a patient (clinic admin). Uses the Laravel routes that are
/// currently commented out in Modules/Customer/routes/api.php:
///   POST add-Patient, GET edit-patient/{id}, POST update-patient/{id}
/// Rules copied from Modules/Customer/Http/Requests/CustomerRequest.php.
Future<Map<String, dynamic>> _patientCall(
  String endpoint, {
  HttpMethodType method = HttpMethodType.GET,
  Map? request,
}) async {
  final res = await buildHttpResponse(endpoint, method: method, request: request);
  Map<String, dynamic> body = {};
  try {
    final decoded = jsonDecode(res.body.trim());
    if (decoded is Map) body = Map<String, dynamic>.from(decoded);
  } catch (_) {}
  if (res.statusCode == 404 || res.statusCode == 405) {
    throw 'Adding and editing patients is not available on the server yet.';
  }
  if (res.statusCode == 422 && body['errors'] is Map) {
    for (final v in (body['errors'] as Map).values) {
      if (v is List && v.isNotEmpty) throw '${v.first}';
    }
  }
  final okHttp = res.statusCode >= 200 && res.statusCode < 300;
  final okBody = body['status'] == true || body['status'] == 'success';
  if (!okHttp || !okBody) {
    final msg = body['message'];
    throw (msg is String && msg.isNotEmpty) ? msg : 'Something went wrong';
  }
  return body;
}

String _s(dynamic v) => v == null ? '' : '$v';

class PatientFormScreen extends StatefulWidget {
  final int? patientId;

  const PatientFormScreen({super.key, this.patientId});

  @override
  State<PatientFormScreen> createState() => _PatientFormScreenState();
}

class _PatientFormScreenState extends State<PatientFormScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _gender = 'male';
  bool _showPassword = false;
  bool _loading = false;
  bool _saving = false;
  String _loadError = '';

  bool get _isEdit => widget.patientId != null;

  static final RegExp _mobileRule = RegExp(r'^(\+251)?\s*0?9(?:\d\s*){8}$');

  @override
  void initState() {
    super.initState();
    if (_isEdit) _loadPatient();
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _mobile, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPatient() async {
    setState(() {
      _loading = true;
      _loadError = '';
    });
    try {
      final body = await _patientCall('edit-patient/${widget.patientId}');
      final d = body['data'] is Map ? Map<String, dynamic>.from(body['data'] as Map) : <String, dynamic>{};
      if (!mounted) return;
      setState(() {
        _first.text = _s(d['first_name']);
        _last.text = _s(d['last_name']);
        _email.text = _s(d['email']);
        _mobile.text = _s(d['mobile']);
        final g = _s(d['gender']).toLowerCase();
        if (['male', 'female', 'other'].contains(g)) _gender = g;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _validate() {
    if (_first.text.trim().isEmpty) return 'First name is required.';
    if (_last.text.trim().isEmpty) return 'Last name is required.';
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) return 'Enter a valid email.';
    if (!_mobileRule.hasMatch(_mobile.text.trim())) return 'Mobile must look like +251 9XXXXXXXX or 09XXXXXXXX.';
    if (!_isEdit) {
      final p = _password.text;
      if (p.length < 8 || p.length > 14) return 'Password must be 8 to 14 characters.';
      if (!RegExp(r'[a-z]').hasMatch(p) || !RegExp(r'[A-Z]').hasMatch(p) || !RegExp(r'[0-9]').hasMatch(p) || !RegExp(r'[@$!%*#?&]').hasMatch(p)) {
        return 'Password needs a lowercase letter, an uppercase letter, a number and one of @ \$ ! % * # ? &';
      }
      if (_confirm.text != p) return 'Confirm password must match the password.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    final error = _validate();
    if (error != null) {
      toast(error);
      return;
    }
    final request = <String, dynamic>{
      'first_name': _first.text.trim(),
      'last_name': _last.text.trim(),
      'email': _email.text.trim(),
      'mobile': _mobile.text.trim(),
      'gender': _gender,
    };
    setState(() => _saving = true);
    try {
      Map<String, dynamic> body;
      if (_isEdit) {
        // The server validates "update" rules only for PUT/PATCH, so spoof PUT.
        request['_method'] = 'PUT';
        body = await _patientCall('update-patient/${widget.patientId}', method: HttpMethodType.POST, request: request);
      } else {
        request['password'] = _password.text;
        request['confirm_password'] = _confirm.text;
        body = await _patientCall('add-Patient', method: HttpMethodType.POST, request: request);
      }
      toast(_s(body['message']).isEmpty ? 'Saved' : _s(body['message']));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController c, {TextInputType? type, bool obscure = false, Widget? suffix, List<String>? hints}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: type,
        obscureText: obscure,
        autocorrect: false,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), suffixIcon: suffix),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_loadError.isNotEmpty) {
      body = Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_loadError, style: secondaryTextStyle(), textAlign: TextAlign.center)));
    } else {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field('First name *', _first),
          _field('Last name *', _last),
          _field('Email *', _email, type: TextInputType.emailAddress),
          _field('Mobile * (+251 9... or 09...)', _mobile, type: TextInputType.phone),
          Text('Gender', style: boldTextStyle(size: 13)),
          8.height,
          Wrap(
            spacing: 8,
            children: [
              for (final g in const {'male': 'Male', 'female': 'Female', 'other': 'Other'}.entries)
                ChoiceChip(
                  label: Text(g.value, style: TextStyle(fontSize: 13, color: _gender == g.key ? Colors.white : appColorPrimary)),
                  selected: _gender == g.key,
                  selectedColor: appColorPrimary,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _gender = g.key),
                ),
            ],
          ),
          16.height,
          if (!_isEdit) ...[
            _field(
              'Password * (8-14 characters)',
              _password,
              obscure: !_showPassword,
              suffix: IconButton(icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _showPassword = !_showPassword)),
            ),
            _field('Confirm password *', _confirm, obscure: !_showPassword),
          ],
          8.height,
          SizedBox(
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : (_isEdit ? 'Update patient' : 'Add patient')),
            ),
          ),
        ],
      );
    }
    return AppScaffoldNew(appBartitleText: _isEdit ? 'Edit Patient' : 'Add Patient', appBarVerticalSize: Get.height * 0.12, hasLeadingWidget: true, body: body);
  }
}