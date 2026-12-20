import 'package:kivicare_clinic_admin/components/app_scaffold.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/network/network_utils.dart';
import 'package:kivicare_clinic_admin/screens/Encounter/model/encounters_list_model.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';

/// All SOAP / progress notes of one encounter (SOAP 1, 2, ...).
/// Laravel API: GET get-soap/{encounter} (returns "notes"),
///              POST save-soap/{encounter} with note_id (edit) or new_note (add).
Future<Map<String, dynamic>> _soapRequest(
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
  final okHttp = res.statusCode >= 200 && res.statusCode < 300;
  if (!okHttp || (method != HttpMethodType.GET && body['status'] != true)) {
    final msg = body['message'];
    throw (msg is String && msg.isNotEmpty) ? msg : 'Something went wrong';
  }
  return body;
}

String _txt(dynamic v) => v == null ? '' : '$v';

class SoapNotesScreen extends StatefulWidget {
  const SoapNotesScreen({super.key});

  @override
  State<SoapNotesScreen> createState() => _SoapNotesScreenState();
}

class _SoapNotesScreenState extends State<SoapNotesScreen> {
  late final EncounterElement _encounter;
  bool _loading = true;
  bool _saving = false;
  String _error = '';
  List<Map<String, dynamic>> _notes = [];

  @override
  void initState() {
    super.initState();
    _encounter = Get.arguments is EncounterElement ? Get.arguments as EncounterElement : EncounterElement();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final body = await _soapRequest('get-soap/${_encounter.id}');
      final list = body['notes'] is List ? body['notes'] as List : [];
      if (!mounted) return;
      setState(() {
        _notes = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openEditor({Map<String, dynamic>? note}) async {
    if (_saving) return;
    final title = note == null ? (_notes.isEmpty ? 'Add SOAP note' : 'Add follow-up note') : _txt(note['title']);
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _NoteEditor(title: title, note: note),
    );
    if (result == null) return;

    final request = <String, dynamic>{
      ...result,
      'appointment_id': _encounter.appointmentId,
      'patient_id': _encounter.userId,
    };
    if (note != null) {
      request['note_id'] = note['id'];
    } else {
      request['new_note'] = true;
    }

    setState(() => _saving = true);
    try {
      final body = await _soapRequest('save-soap/${_encounter.id}', method: HttpMethodType.POST, request: request);
      toast(_txt(body['message']).isEmpty ? 'Saved' : _txt(body['message']));
      await _load();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _section(String label, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: boldTextStyle(size: 12, color: appColorPrimary)),
          2.height,
          Text(text.isEmpty ? '-' : text, style: primaryTextStyle(size: 13)),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(_txt(n['title']).isEmpty ? 'SOAP' : _txt(n['title']), style: boldTextStyle(size: 15))),
              TextButton(
                onPressed: _saving ? null : () => _openEditor(note: n),
                child: const Text('Edit'),
              ),
            ],
          ),
          if (_txt(n['recorded_at']).isNotEmpty) Text(_txt(n['recorded_at']), style: secondaryTextStyle(size: 11)),
          _section('Subjective', _txt(n['subjective'])),
          _section('Objective', _txt(n['objective'])),
          _section('Assessment', _txt(n['assessment'])),
          _section('Plan', _txt(n['plan'])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: 'SOAP Notes',
      appBarVerticalSize: Get.height * 0.12,
      hasLeadingWidget: true,
      body: Scaffold(
        backgroundColor: Colors.transparent,
        floatingActionButton: _loading || _error.isNotEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: appColorPrimary,
              foregroundColor: Colors.white,
              onPressed: _saving ? null : () => _openEditor(),
              icon: const Icon(Icons.add),
              label: Text(_notes.isEmpty ? 'Add SOAP note' : 'Add follow-up'),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                children: [
                  if (_error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Center(child: Text(_error, style: secondaryTextStyle(), textAlign: TextAlign.center)),
                    )
                  else if (_notes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 40),
                      child: Center(child: Text('No SOAP notes yet for this encounter.', style: secondaryTextStyle())),
                    )
                  else
                    ..._notes.map(_card),
                ],
              ),
            ),
          ),
    );
  }
}

class _NoteEditor extends StatefulWidget {
  final String title;
  final Map<String, dynamic>? note;

  const _NoteEditor({required this.title, this.note});

  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final TextEditingController _s;
  late final TextEditingController _o;
  late final TextEditingController _a;
  late final TextEditingController _p;

  @override
  void initState() {
    super.initState();
    final n = widget.note;
    _s = TextEditingController(text: n == null ? '' : _txt(n['subjective']));
    _o = TextEditingController(text: n == null ? '' : _txt(n['objective']));
    _a = TextEditingController(text: n == null ? '' : _txt(n['assessment']));
    _p = TextEditingController(text: n == null ? '' : _txt(n['plan']));
  }

  @override
  void dispose() {
    _s.dispose();
    _o.dispose();
    _a.dispose();
    _p.dispose();
    super.dispose();
  }

  Widget _field(String label, TextEditingController c) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        minLines: 2,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  void _save() {
    final result = <String, String>{
      'subjective': _s.text.trim(),
      'objective': _o.text.trim(),
      'assessment': _a.text.trim(),
      'plan': _p.text.trim(),
    };
    if (result.values.every((v) => v.isEmpty)) {
      toast('Write something in at least one field.');
      return;
    }
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title.isEmpty ? 'SOAP note' : widget.title, style: boldTextStyle(size: 18)),
              14.height,
              _field('Subjective', _s),
              _field('Objective', _o),
              _field('Assessment', _a),
              _field('Plan', _p),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
                  ),
                  12.width,
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                      onPressed: _save,
                      child: const Text('Save'),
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