import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:kivicare_clinic_admin/utils/common_base.dart';
import '../../../components/app_scaffold.dart';
import '../../../main.dart';
import 'soap_controller.dart';
import '../../../utils/app_common.dart';
import '../../../utils/constants.dart';
import '../../doctor/speech/speak_button.dart';
import '../../doctor/speech/dictate_button.dart';

class SOAPScreen extends StatelessWidget {
  SOAPScreen({super.key});
  final SOAPController sOAPController = Get.put(SOAPController());

  /// Text that the speaker button reads: only the SOAP sections that have content.
  String _soapText() {
    final parts = <String>[];
    void add(String label, String text) {
      final t = text.trim();
      if (t.isNotEmpty) parts.add('$label. $t');
    }

    add(locale.value.subjective, sOAPController.subjectiveCont.text);
    add(locale.value.objective, sOAPController.objectiveCont.text);
    add(locale.value.assessment, sOAPController.assessmentCont.text);
    add(locale.value.plan, sOAPController.planCont.text);
    return parts.join('. ');
  }
  @override
  Widget build(BuildContext context) {
    return AppScaffoldNew(
      appBartitleText: "SOAP",
      isBlurBackgroundinLoader: true,
      isLoading: sOAPController.isLoading,
      appBarVerticalSize: Get.height * 0.12,
      actions: [
        if (loginUserData.value.userRole.contains(EmployeeKeyConst.doctor))
          SpeakButton(ownerId: 'soap', textBuilder: _soapText),
      ],
      body: Form(
        key: sOAPController.clinicalDetailsFormKey,
        child: AnimatedScrollView(
          mainAxisSize: MainAxisSize.min,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          children: [
            Text(
              "* ${locale.value.noteTheAcronymSoapStandsForSubjectiveObjectiv}",
              style: secondaryTextStyle(color: appColorSecondary, size: 11, fontStyle: FontStyle.italic),
            ),
            Stack(
  children: [
    AppTextField(
              title: locale.value.subjective,
              titleTextStyle: boldTextStyle(),
              textStyle: primaryTextStyle(size: 12),
              controller: sOAPController.subjectiveCont,
              textFieldType: TextFieldType.MULTILINE,
              minLines: 4,
              enabled: sOAPController.encounterData.value.status,
              readOnly: !sOAPController.encounterData.value.status,
              decoration: inputDecoration(
                context,
                fillColor: context.cardColor,
                filled: true,
                hintText: "",
              ),
            ),
    Positioned(
      right: 6,
      bottom: 6,
      child: DictateButton(
        ownerId: 'soap-subjective',
        controller: sOAPController.subjectiveCont,
        enabled: loginUserData.value.userRole.contains(EmployeeKeyConst.doctor) && sOAPController.encounterData.value.status,
      ),
    ),
  ],
).paddingTop(16),
            Stack(
  children: [
    AppTextField(
              title: locale.value.objective,
              titleTextStyle: boldTextStyle(),
              textStyle: primaryTextStyle(size: 12),
              controller: sOAPController.objectiveCont,
              textFieldType: TextFieldType.MULTILINE,
              minLines: 4,
              enabled: sOAPController.encounterData.value.status,
              readOnly: !sOAPController.encounterData.value.status,
              decoration: inputDecoration(
                context,
                fillColor: context.cardColor,
                filled: true,
                hintText: "",
              ),
            ),
    Positioned(
      right: 6,
      bottom: 6,
      child: DictateButton(
        ownerId: 'soap-objective',
        controller: sOAPController.objectiveCont,
        enabled: loginUserData.value.userRole.contains(EmployeeKeyConst.doctor) && sOAPController.encounterData.value.status,
      ),
    ),
  ],
).paddingTop(16),
            Stack(
  children: [
    AppTextField(
              title: locale.value.assessment,
              titleTextStyle: boldTextStyle(),
              textStyle: primaryTextStyle(size: 12),
              controller: sOAPController.assessmentCont,
              textFieldType: TextFieldType.MULTILINE,
              minLines: 4,
              enabled: sOAPController.encounterData.value.status,
              readOnly: !sOAPController.encounterData.value.status,
              decoration: inputDecoration(
                context,
                fillColor: context.cardColor,
                filled: true,
                hintText: "",
              ),
            ),
    Positioned(
      right: 6,
      bottom: 6,
      child: DictateButton(
        ownerId: 'soap-assessment',
        controller: sOAPController.assessmentCont,
        enabled: loginUserData.value.userRole.contains(EmployeeKeyConst.doctor) && sOAPController.encounterData.value.status,
      ),
    ),
  ],
).paddingTop(16),
            Stack(
  children: [
    AppTextField(
              title: locale.value.plan,
              textStyle: primaryTextStyle(size: 12),
              controller: sOAPController.planCont,
              textFieldType: TextFieldType.MULTILINE,
              minLines: 4,
              enabled: sOAPController.encounterData.value.status,
              readOnly: !sOAPController.encounterData.value.status,
              decoration: inputDecoration(
                context,
                fillColor: context.cardColor,
                filled: true,
                hintText: "",
              ),
            ),
    Positioned(
      right: 6,
      bottom: 6,
      child: DictateButton(
        ownerId: 'soap-plan',
        controller: sOAPController.planCont,
        enabled: loginUserData.value.userRole.contains(EmployeeKeyConst.doctor) && sOAPController.encounterData.value.status,
      ),
    ),
  ],
).paddingTop(16),
            54.height,
          ],
        ),
      ),
      widgetsStackedOverBody: [
        Positioned(
          bottom: 16,
          height: 50,
          width: Get.width,
          child: AppButton(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            width: Get.width,
            text: locale.value.save,
            color: appColorSecondary,
            textStyle: appButtonTextStyleWhite,
            shapeBorder: RoundedRectangleBorder(borderRadius: radius(defaultAppButtonRadius / 2)),
            onTap: () {
              if (sOAPController.clinicalDetailsFormKey.currentState!.validate()) {
                sOAPController.saveSOAP();
              }
            },
          ).visible(sOAPController.encounterData.value.status),
        ),
      ],
    );
  }
}
