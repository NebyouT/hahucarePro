import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:kivicare_clinic_admin/utils/colors.dart';
import 'package:nb_utils/nb_utils.dart';
import '../components/app_scaffold.dart';
import '../components/loader_widget.dart';
import '../generated/assets.dart';
import 'splash_controller.dart';
import 'package:kivicare_clinic_admin/main.dart';

class SplashScreen extends StatelessWidget {
  final SplashScreenController splashController = Get.put(SplashScreenController());

  SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      hideAppBar: true,
      scaffoldBackgroundColor: context.cardColor,
      body: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            child: Image.asset(
              Assets.assetsAppLogo,
              height: 150,
              fit: BoxFit.fitHeight,
            ),
          ),
          Positioned(
            height: Get.height * 0.3,
            bottom: 0,
            child: Obx(() {
              final error = splashController.errorMessage.value;
              if (error.isEmpty) return const LoaderWidget(loaderColor: appColorPrimary);
              return SizedBox(
                width: Get.width - 48,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load the app. Check your internet connection and try again.',
                        textAlign: TextAlign.center,
                        style: boldTextStyle(size: 14),
                      ),
                      8.height,
                      Text(error, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: secondaryTextStyle(size: 12)),
                      16.height,
                      ElevatedButton(
                        onPressed: splashController.getAppConfigurations,
                        style: ElevatedButton.styleFrom(backgroundColor: appColorPrimary, foregroundColor: Colors.white),
                        child: Text(locale.value.reload),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
