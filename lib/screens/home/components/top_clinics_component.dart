import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:kivicare_clinic_admin/screens/clinic/model/clinics_res_model.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:kivicare_clinic_admin/components/cached_image_widget.dart';
import '../home_controller.dart';

/// Simple "Top Clinics" section for Clinic Admin home.
class TopClinicsComponent extends StatelessWidget {
  const TopClinicsComponent({super.key});

  @override
  Widget build(BuildContext context) {
    final HomeController homeCont = Get.find();

    return Obx(() {
      final List<ClinicData> clinics = homeCont.dashboardData.value.data.clinics;
      if (clinics.isEmpty) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Top Clinics', style: boldTextStyle(size: 16)),
          12.height,
          Container(
            decoration: boxDecorationDefault(color: context.cardColor, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: appColorPrimary.withValues(alpha: 0.08),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 40),
                      Expanded(child: Text('Clinic Name', style: boldTextStyle(size: 12, color: appColorPrimary))),
                      SizedBox(width: 70, child: Text('Doctors', style: boldTextStyle(size: 12, color: appColorPrimary), textAlign: TextAlign.center)),
                      SizedBox(width: 70, child: Text('Services', style: boldTextStyle(size: 12, color: appColorPrimary), textAlign: TextAlign.center)),
                    ],
                  ),
                ),
                // Rows
                ...clinics.take(5).map((c) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: context.dividerColor.withValues(alpha: 0.4))),
                    ),
                    child: Row(
                      children: [
                        CachedImageWidget(
                          url: c.clinicImage.validate(),
                          height: 36,
                          width: 36,
                          fit: BoxFit.cover,
                          circle: true,
                        ),
                        10.width,
                        Expanded(
                          child: Text(
                            c.name.validate().isEmpty ? 'Clinic' : c.name.validate(),
                            style: boldTextStyle(size: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: Text('${c.totalDoctors}', style: primaryTextStyle(size: 13), textAlign: TextAlign.center),
                        ),
                        SizedBox(
                          width: 70,
                          child: Text('${c.totalServices}', style: primaryTextStyle(size: 13), textAlign: TextAlign.center),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ).paddingSymmetric(horizontal: 16);
    });
  }
}