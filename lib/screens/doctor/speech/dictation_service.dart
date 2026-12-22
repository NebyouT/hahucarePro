import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'tts_service.dart';

/// One shared speech-to-text engine: the doctor speaks, the words are written into a text field.
/// Only one dictation session can run at a time.
class DictationService {
  DictationService._();

  static final DictationService instance = DictationService._();

  final SpeechToText _stt = SpeechToText();
  final RxBool listening = false.obs;

  /// Which button started the current session (null when idle).
  final RxnString owner = RxnString();

  bool _ready = false;
  TextEditingController? _controller;
  String _base = '';

  Future<bool> _init() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(onStatus: _onStatus, onError: _onError);
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') _reset();
  }

  void _onError(SpeechRecognitionError error) {
    _reset();
    final msg = error.errorMsg;
    if (msg == 'error_no_match' || msg == 'error_speech_timeout') {
      toast('No speech was detected. Tap the microphone and try again.');
    } else if (msg == 'error_permission') {
      toast('Microphone permission is required for voice input.');
    } else {
      toast('Voice input error: $msg');
    }
  }

  void _reset() {
    listening.value = false;
    owner.value = null;
  }

  void _onResult(SpeechRecognitionResult result) {
    final c = _controller;
    if (c == null) return;
    final words = result.recognizedWords.trim();
    final sep = (_base.isEmpty || _base.endsWith(' ') || _base.endsWith('\n')) ? '' : ' ';
    final text = words.isEmpty ? _base : '$_base$sep$words';
    c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  Future<void> start({required String ownerId, required TextEditingController controller}) async {
    // Never listen while the app is reading aloud, and never run two sessions at once.
    await TtsService.instance.stop();
    if (listening.value) {
      try {
        await _stt.stop();
      } catch (_) {}
      _reset();
      await Future.delayed(const Duration(milliseconds: 300));
    }
    if (!await _init()) {
      toast('Voice input is not available. Allow the microphone permission and make sure speech recognition is installed on this device.');
      return;
    }
    _controller = controller;
    _base = controller.text;
    owner.value = ownerId;
    listening.value = true;
    try {
      await _stt.listen(
        onResult: _onResult,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          listenFor: const Duration(minutes: 2),
          pauseFor: const Duration(seconds: 6),
        ),
      );
    } catch (e) {
      _reset();
      toast('Voice input error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _stt.stop();
    } catch (_) {}
    _reset();
  }
}