import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../utils/colors.dart';
import 'dictation_service.dart';

/// A small microphone button that writes what the doctor says into [controller].
class DictateButton extends StatefulWidget {
  final String ownerId;
  final TextEditingController controller;
  final bool enabled;

  const DictateButton({super.key, required this.ownerId, required this.controller, this.enabled = true});

  @override
  State<DictateButton> createState() => _DictateButtonState();
}

class _DictateButtonState extends State<DictateButton> {
  @override
  void dispose() {
    final svc = DictationService.instance;
    if (svc.owner.value == widget.ownerId) svc.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    final svc = DictationService.instance;
    return Obx(() {
      final active = svc.listening.value && svc.owner.value == widget.ownerId;
      return Tooltip(
        message: active ? 'Stop' : 'Speak to type',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            if (active) {
              svc.stop();
            } else {
              svc.start(ownerId: widget.ownerId, controller: widget.controller);
            }
          },
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: active ? Colors.red : appColorPrimary),
            child: Icon(active ? Icons.stop : Icons.mic, color: Colors.white, size: 20),
          ),
        ),
      );
    });
  }
}