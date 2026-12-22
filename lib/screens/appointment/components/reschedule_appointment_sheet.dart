import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:nb_utils/nb_utils.dart';

import '../../../api/core_apis.dart';
import '../../../main.dart';
import '../../../utils/colors.dart';
import '../model/appointments_res_model.dart';

/// English-only strings: no existing locale key for these (adding one means editing every language file).
class RescheduleStrings {
  static const reschedule = 'Reschedule';
  static const currentSchedule = 'Current schedule';
  static const newDate = 'New date';
  static const selectDate = 'Select date';
  static const rescheduled = 'Appointment rescheduled';
}

class RescheduleAppointmentSheet extends StatefulWidget {
  final AppointmentData appointment;
  final VoidCallback onRescheduled;

  const RescheduleAppointmentSheet({super.key, required this.appointment, required this.onRescheduled});

  @override
  State<RescheduleAppointmentSheet> createState() => _RescheduleAppointmentSheetState();
}

class _RescheduleAppointmentSheetState extends State<RescheduleAppointmentSheet> {
  DateTime? _selectedDate;
  String? _selectedSlot;
  List<String> _slots = [];
  String _slotMessage = '';
  bool _isLoadingSlots = false;
  bool _isSubmitting = false;

  String get _dateText => _selectedDate == null ? '' : DateFormat('yyyy-MM-dd').format(_selectedDate!);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
      _selectedSlot = null;
      _slots = [];
      _slotMessage = '';
    });
    await _loadSlots();
  }

  Future<void> _loadSlots() async {
    final requested = _dateText;
    setState(() => _isLoadingSlots = true);
    try {
      final result = await CoreServiceApis.getTimeSlots(
        slots: RxList<String>(),
        date: requested,
        clinicId: widget.appointment.clinicId,
        doctorId: widget.appointment.doctorId,
        serviceId: widget.appointment.serviceId,
      );
      if (!mounted || requested != _dateText) return;
      setState(() {
        _slots = List<String>.from(result);
        _slotMessage = _slots.isEmpty ? locale.value.noTimeSlotsAvailable : '';
      });
    } catch (e) {
      if (!mounted || requested != _dateText) return;
      setState(() {
        _slots = [];
        _slotMessage = e.toString();
      });
    } finally {
      if (mounted && requested == _dateText) setState(() => _isLoadingSlots = false);
    }
  }

  Future<void> _submit() async {
    if (_selectedDate == null || _selectedSlot == null || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final res = await CoreServiceApis.rescheduleBooking(request: {
        'appointment_id': widget.appointment.id,
        'appointment_date': _dateText,
        'appointment_time': _selectedSlot,
      });
      toast(res.message.trim().isEmpty ? RescheduleStrings.rescheduled : res.message.trim());
      Get.back();
      widget.onRescheduled();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canSubmit = _selectedDate != null && _selectedSlot != null && !_isSubmitting;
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
                  Text(RescheduleStrings.reschedule, style: boldTextStyle(size: 18)).expand(),
                  IconButton(onPressed: () => Get.back(), icon: const Icon(Icons.close)),
                ],
              ),
              8.height,
              Text(
                '${RescheduleStrings.currentSchedule}: ${widget.appointment.appointmentDate} ${widget.appointment.appointmentTime}'.trim(),
                style: secondaryTextStyle(),
              ),
              16.height,
              Text(RescheduleStrings.newDate, style: boldTextStyle(size: 14)),
              8.height,
              InkWell(
                onTap: _isSubmitting ? null : _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 18),
                      8.width,
                      Text(_selectedDate == null ? RescheduleStrings.selectDate : _dateText, style: primaryTextStyle()),
                    ],
                  ),
                ),
              ),
              16.height,
              if (_selectedDate != null) ...[
                Text(locale.value.selectTime, style: boldTextStyle(size: 14)),
                8.height,
                if (_isLoadingSlots)
                  const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                else if (_slots.isEmpty)
                  Text(_slotMessage, style: secondaryTextStyle())
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _slots
                        .map((s) => ChoiceChip(
                              label: Text(s),
                              selected: _selectedSlot == s,
                              onSelected: _isSubmitting ? null : (_) => setState(() => _selectedSlot = s),
                            ))
                        .toList(),
                  ),
                16.height,
              ],
              ElevatedButton(
                onPressed: canSubmit ? _submit : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: appColorPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _isSubmitting
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(RescheduleStrings.reschedule),
              ),
            ],
          ),
        ),
      ),
    );
  }
}