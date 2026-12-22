import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nb_utils/nb_utils.dart';

import '../../../api/core_apis.dart';
import '../../../utils/app_common.dart';
import '../../../utils/colors.dart';
import '../../../utils/common_base.dart';
import 'incidence_screen.dart';

class AddIncidenceSheet extends StatefulWidget {
  const AddIncidenceSheet({super.key});

  @override
  State<AddIncidenceSheet> createState() => _AddIncidenceSheetState();
}

class _AddIncidenceSheetState extends State<AddIncidenceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCont = TextEditingController();
  final _emailCont = TextEditingController();
  final _phoneCont = TextEditingController();
  final _descCont = TextEditingController();
  String _countryCode = '';
  File? _image;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _emailCont.text = loginUserData.value.email;
    // Stored numbers look like "+code number"; only prefill when they do.
    final match = RegExp(r'^(\+\d+)\s+(.+)$').firstMatch(loginUserData.value.mobile.trim());
    if (match != null) {
      _countryCode = match.group(1)!;
      _phoneCont.text = match.group(2)!;
    }
  }

  @override
  void dispose() {
    _titleCont.dispose();
    _emailCont.dispose();
    _phoneCont.dispose();
    _descCont.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1800, maxHeight: 1800);
    if (picked != null && mounted) setState(() => _image = File(picked.path));
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_countryCode.isEmpty) {
      toast(IncidenceStrings.selectCountryCode);
      return;
    }
    setState(() => _submitting = true);
    var ok = false;
    try {
      ok = await CoreServiceApis.saveIncidence(
        request: {
          'title': _titleCont.text.trim(),
          'description': _descCont.text.trim(),
          'email': _emailCont.text.trim(),
          'country_code': _countryCode,
          'phone': _phoneCont.text.trim(),
        },
        file: _image,
      );
    } catch (e) {
      toast(e.toString());
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) Get.back(result: true);
  }

  InputDecoration _dec(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());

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
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(IncidenceStrings.addTitle, style: boldTextStyle(size: 18)).expand(),
                    IconButton(onPressed: () => Get.back(), icon: const Icon(Icons.close)),
                  ],
                ),
                12.height,
                TextFormField(
                  controller: _titleCont,
                  decoration: _dec(IncidenceStrings.fieldTitle),
                  validator: (v) => (v ?? '').trim().isEmpty ? IncidenceStrings.required : null,
                ),
                12.height,
                TextFormField(
                  controller: _emailCont,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _dec(IncidenceStrings.fieldEmail),
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return IncidenceStrings.required;
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)) return IncidenceStrings.invalidEmail;
                    return null;
                  },
                ),
                12.height,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => pickCountry(context, onSelect: (c) => setState(() => _countryCode = '+${c.phoneCode}')),
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border.all(color: theme.dividerColor),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(_countryCode.isEmpty ? '+' : _countryCode, style: primaryTextStyle()),
                      ),
                    ),
                    8.width,
                    Expanded(
                      child: TextFormField(
                        controller: _phoneCont,
                        keyboardType: TextInputType.phone,
                        decoration: _dec(IncidenceStrings.fieldPhone),
                        validator: (v) => (v ?? '').trim().isEmpty ? IncidenceStrings.required : null,
                      ),
                    ),
                  ],
                ),
                12.height,
                TextFormField(
                  controller: _descCont,
                  maxLines: 4,
                  maxLength: 250,
                  decoration: _dec(IncidenceStrings.fieldDescription),
                  validator: (v) => (v ?? '').trim().isEmpty ? IncidenceStrings.required : null,
                ),
                8.height,
                OutlinedButton.icon(
                  onPressed: _submitting ? null : _pickImage,
                  icon: const Icon(Icons.attach_file),
                  label: Text(_image == null ? IncidenceStrings.attachImage : _image!.path.split(Platform.pathSeparator).last),
                ),
                16.height,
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
                      : const Text(IncidenceStrings.submit),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}