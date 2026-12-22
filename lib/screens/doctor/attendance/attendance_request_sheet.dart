import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';

import '../../../utils/colors.dart';
import 'attendance_api.dart';
import 'attendance_models.dart';

class AttendanceRequestSheet extends StatefulWidget {
  final int clinicId;
  final String sessionType;
  final int sessionId;
  final String workDate; // yyyy-MM-dd
  final String title;

  const AttendanceRequestSheet({
    super.key,
    required this.clinicId,
    required this.sessionType,
    required this.sessionId,
    required this.workDate,
    required this.title,
  });

  @override
  State<AttendanceRequestSheet> createState() => _AttendanceRequestSheetState();
}

class _AttendanceRequestSheetState extends State<AttendanceRequestSheet> {
  final _reasonCont = TextEditingController();
  String _mark = 'present';
  TimeOfDay? _in;
  TimeOfDay? _out;
  bool _submitting = false;

  @override
  void dispose() {
    _reasonCont.dispose();
    super.dispose();
  }

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pick(bool isIn) async {
    final t = await showTimePicker(
      context: context,
      initialTime: (isIn ? _in : _out) ?? const TimeOfDay(hour: 9, minute: 0),
      helpText: AttendanceStrings.pickTime,
    );
    if (t == null || !mounted) return;
    setState(() {
      if (isIn) {
        _in = t;
      } else {
        _out = t;
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_mark == 'present' && _in == null) {
      toast(AttendanceStrings.needCheckIn);
      return;
    }
    final reason = _reasonCont.text.trim();
    if (reason.length < 3) {
      toast(AttendanceStrings.needReason);
      return;
    }
    setState(() => _submitting = true);
    var ok = false;
    try {
      final msg = await AttendanceApi.submitRequest(
        clinicId: widget.clinicId,
        sessionType: widget.sessionType,
        sessionId: widget.sessionId,
        workDate: widget.workDate,
        mark: _mark,
        checkIn: _mark == 'present' && _in != null ? _fmt(_in!) : null,
        checkOut: _mark == 'present' && _out != null ? _fmt(_out!) : null,
        reason: reason,
      );
      toast(msg);
      ok = true;
    } catch (e) {
      toast(e.toString());
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) Get.back(result: true);
  }

  Widget _timeField(String label, TimeOfDay? value, bool isIn) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        onTap: _submitting ? null : () => _pick(isIn),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: theme.dividerColor), borderRadius: BorderRadius.circular(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: secondaryTextStyle(size: 12)),
              4.height,
              Text(value == null ? '--:--' : _fmt(value), style: boldTextStyle(size: 16)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(AttendanceStrings.requestTitle, style: boldTextStyle(size: 18)).expand(),
                  IconButton(onPressed: () => Get.back(), icon: const Icon(Icons.close)),
                ],
              ),
              4.height,
              Text(widget.title, style: boldTextStyle(size: 14)),
              4.height,
              Text(AttendanceStrings.requestInfo, style: secondaryTextStyle(size: 12)),
              16.height,
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text(AttendanceStrings.typeWorked),
                    selected: _mark == 'present',
                    onSelected: _submitting ? null : (_) => setState(() => _mark = 'present'),
                  ),
                  ChoiceChip(
                    label: const Text(AttendanceStrings.typeLeave),
                    selected: _mark == 'leave',
                    onSelected: _submitting ? null : (_) => setState(() => _mark = 'leave'),
                  ),
                ],
              ),
              if (_mark == 'present') ...[
                12.height,
                Row(
                  children: [
                    _timeField(AttendanceStrings.fieldIn, _in, true),
                    12.width,
                    _timeField(AttendanceStrings.fieldOut, _out, false),
                  ],
                ),
              ],
              12.height,
              TextField(
                controller: _reasonCont,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: AttendanceStrings.fieldReason,
                  hintText: AttendanceStrings.reasonHint,
                  border: OutlineInputBorder(),
                ),
              ),
              8.height,
              ElevatedButton(
                onPressed: _submitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: appColorPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _submitting
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text(AttendanceStrings.submit),
              ),
            ],
          ),
        ),
      ),
    );
  }
}