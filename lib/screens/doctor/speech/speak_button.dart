import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'dictation_service.dart';
import 'tts_service.dart';

/// A speaker control: tap to read, tap again to pause, tap to resume, stop button while active.
class SpeakButton extends StatefulWidget {
  final String ownerId;
  final String Function() textBuilder;
  final Color color;

  const SpeakButton({super.key, required this.ownerId, required this.textBuilder, this.color = Colors.white});

  @override
  State<SpeakButton> createState() => _SpeakButtonState();
}

class _SpeakButtonState extends State<SpeakButton> {
  @override
  void dispose() {
    final tts = TtsService.instance;
    if (tts.owner.value == widget.ownerId) tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tts = TtsService.instance;
    return Obx(() {
      final mine = tts.owner.value == widget.ownerId;
      final status = mine ? tts.status.value : TtsStatus.idle;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: status == TtsStatus.speaking ? 'Pause' : (status == TtsStatus.paused ? 'Resume' : 'Read aloud'),
            icon: Icon(
              status == TtsStatus.speaking
                  ? Icons.pause_circle_outline
                  : (status == TtsStatus.paused ? Icons.play_circle_outline : Icons.volume_up_outlined),
              color: widget.color,
            ),
            onPressed: () {
              if (status == TtsStatus.speaking) {
                tts.pause();
              } else if (status == TtsStatus.paused) {
                tts.resume();
              } else {
                DictationService.instance.stop();
                tts.speak(widget.textBuilder(), ownerId: widget.ownerId);
              }
            },
          ),
          if (status != TtsStatus.idle)
            IconButton(
              tooltip: 'Stop',
              icon: Icon(Icons.stop_circle_outlined, color: widget.color),
              onPressed: () => tts.stop(),
            ),
        ],
      );
    });
  }
}