import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/api/core_apis.dart';
import 'package:kivicare_clinic_admin/screens/appointment/model/appointments_res_model.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:kivicare_clinic_admin/utils/common_base.dart';

class RescheduleAppointmentSheet extends StatefulWidget {
  final AppointmentData appointment;
  final VoidCallback onRescheduled;

  const RescheduleAppointmentSheet({
    super.key,
    required this.appointment,
    required this.onRescheduled,
  });

  @override
  State<RescheduleAppointmentSheet> createState() => _RescheduleAppointmentSheetState();
}

class _RescheduleAppointmentSheetState extends State<RescheduleAppointmentSheet> {
  late DateTime _date;
  List<String> _slots = [];
  String _selectedSlot = '';
  String _slotsMessage = '';
  bool _loadingSlots = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final parsed = DateTime.tryParse(widget.appointment.appointmentDate.validate());
    if (parsed != null) {
      final parsedDay = DateTime(parsed.year, parsed.month, parsed.day);
      _date = parsedDay.isBefore(today) ? today : parsedDay;
    } else {
      _date = today;
    }
    _loadSlots();
  }

  String _fmt(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _date = picked);
      _loadSlots();
    }
  }

  Future<void> _loadSlots() async {
    setState(() {
      _loadingSlots = true;
      _selectedSlot = '';
      _slotsMessage = '';
      _slots = [];
    });
    try {
      final RxList<String> result = <String>[].obs;
      await CoreServiceApis.getTimeSlots(
        slots: result,
        date: _fmt(_date),
        clinicId: widget.appointment.clinicId,
        doctorId: widget.appointment.doctorId,
        serviceId: widget.appointment.serviceId,
      );
      if (!mounted) return;
      setState(() => _slots = result.toList());
    } catch (e) {
      if (!mounted) return;
      setState(() => _slotsMessage = e.toString());
    } finally {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  Future<void> _save() async {
    if (_selectedSlot.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final res = await CoreServiceApis.rescheduleBooking(
        request: {
          'appointment_id': widget.appointment.id,
          'appointment_date': _fmt(_date),
          'appointment_time': _selectedSlot,
        },
      );
      if (!mounted) return;
      toast(res.message.isNotEmpty ? res.message : 'Appointment rescheduled');
      Get.back();
      widget.onRescheduled();
    } catch (e) {
      toast(e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Reschedule Appointment', style: boldTextStyle(size: 18)),
              8.height,
              Text(
                'Current: ${widget.appointment.appointmentDate} ${widget.appointment.appointmentTime}',
                style: secondaryTextStyle(size: 12),
              ),
              16.height,
              Text('New date', style: boldTextStyle(size: 14)),
              8.height,
              InkWell(
                onTap: _pickDate,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: appColorPrimary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today, size: 18, color: appColorPrimary),
                      10.width,
                      Text(_fmt(_date), style: primaryTextStyle(size: 14)),
                    ],
                  ),
                ),
              ),
              16.height,
              Text('Available time slots', style: boldTextStyle(size: 14)),
              8.height,
              if (_loadingSlots)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_slots.isEmpty)
                Text(
                  _slotsMessage.isNotEmpty ? _slotsMessage : 'No slots available for this date.',
                  style: secondaryTextStyle(size: 13),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _slots.map((slot) {
                    final selected = slot == _selectedSlot;
                    return ChoiceChip(
                      label: Text(
                        slot.format24HourtoAMPM.isNotEmpty ? slot.format24HourtoAMPM : slot,
                        style: TextStyle(color: selected ? Colors.white : appColorPrimary, fontSize: 13),
                      ),
                      selected: selected,
                      selectedColor: appColorPrimary,
                      backgroundColor: context.scaffoldBackgroundColor,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _selectedSlot = slot),
                    );
                  }).toList(),
                ),
              20.height,
              Row(
                children: [
                  AppButton(
                    height: 46,
                    padding: EdgeInsets.zero,
                    color: Colors.transparent,
                    elevation: 0,
                    shapeBorder: RoundedRectangleBorder(
                      borderRadius: radius(8),
                      side: BorderSide(color: appColorPrimary),
                    ),
                    text: 'Cancel',
                    textStyle: boldTextStyle(color: appColorPrimary, size: 14),
                    onTap: () => Get.back(),
                  ).expand(),
                  12.width,
                  AppButton(
                    height: 46,
                    padding: EdgeInsets.zero,
                    color: appColorPrimary,
                    elevation: 0,
                    shapeBorder: RoundedRectangleBorder(borderRadius: radius(8)),
                    text: _saving ? 'Saving...' : 'Reschedule',
                    textStyle: boldTextStyle(color: Colors.white, size: 14),
                    onTap: (_selectedSlot.isEmpty || _saving) ? null : _save,
                  ).expand(),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}