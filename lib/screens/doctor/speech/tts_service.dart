import 'dart:async';
import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';
import 'package:nb_utils/nb_utils.dart';

enum TtsStatus { idle, speaking, paused }

/// One shared text-to-speech engine for the whole app, so two speech
/// sessions can never overlap.
class TtsService {
  TtsService._();

  static final TtsService instance = TtsService._();

  final FlutterTts _tts = FlutterTts();
  final Rx<TtsStatus> status = TtsStatus.idle.obs;

  /// Which button started the current session (null when idle).
  final RxnString owner = RxnString();

  bool _ready = false;
  bool _switching = false;
  String _text = '';

  Future<void> _init() async {
    if (_ready) return;
    _tts.setStartHandler(() => status.value = TtsStatus.speaking);
    _tts.setCompletionHandler(_finish);
    _tts.setCancelHandler(() {
      if (!_switching) _finish();
    });
    _tts.setPauseHandler(() => status.value = TtsStatus.paused);
    _tts.setContinueHandler(() => status.value = TtsStatus.speaking);
    _tts.setErrorHandler((message) {
      _finish();
      toast('Speech error: $message');
    });
    try {
      final available = await _tts.isLanguageAvailable('en-US');
      if (available == true || available == 1) await _tts.setLanguage('en-US');
    } catch (_) {}
    try {
      await _tts.setSpeechRate(0.45);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      if (Platform.isIOS) {
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [
            IosTextToSpeechAudioCategoryOptions.allowBluetooth,
            IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          ],
        );
      }
    } catch (_) {}
    _ready = true;
  }

  void _finish() {
    status.value = TtsStatus.idle;
    owner.value = null;
    _text = '';
  }

  Future<void> speak(String text, {required String ownerId}) async {
    final clean = text.trim();
    if (clean.isEmpty) {
      toast('There is no text to read.');
      return;
    }
    try {
      await _init();
      if (status.value != TtsStatus.idle || owner.value != null) {
        // Cancel the running session first so two voices never overlap.
        _switching = true;
        await _tts.stop();
        await Future.delayed(const Duration(milliseconds: 200));
        _switching = false;
      }
      _text = clean;
      owner.value = ownerId;
      status.value = TtsStatus.speaking;
      final result = await _tts.speak(clean);
      if (result != 1) {
        _finish();
        toast('Speech could not start. Check that a text-to-speech engine is installed on this device.');
      }
    } catch (e) {
      _switching = false;
      _finish();
      toast('Speech error: $e');
    }
  }

  Future<void> pause() async {
    if (status.value != TtsStatus.speaking) return;
    try {
      await _tts.pause();
      await Future.delayed(const Duration(milliseconds: 700));
      if (status.value == TtsStatus.speaking) {
        // The engine did not report a pause (not supported on this device).
        await stop();
        toast('Pause is not supported on this device. Speech was stopped.');
      }
    } catch (_) {
      await stop();
      toast('Pause is not supported on this device. Speech was stopped.');
    }
  }

  /// flutter_tts continues a paused utterance when the same text is spoken again.
  Future<void> resume() async {
    if (status.value != TtsStatus.paused || _text.isEmpty) return;
    try {
      status.value = TtsStatus.speaking;
      final result = await _tts.speak(_text);
      if (result != 1) {
        _finish();
        toast('Speech could not resume.');
      }
    } catch (e) {
      _finish();
      toast('Speech error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _finish();
  }
}