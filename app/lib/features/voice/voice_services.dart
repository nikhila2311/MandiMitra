/// Platform pieces of the voice assistant behind small interfaces, so widget
/// tests replace them: speech-to-text, text-to-speech, and the voice-intent call.
library;

import 'dart:async';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'voice_models.dart';

// ------------------------------------------------------------------ speech to text

enum SttStart { ok, denied, unavailable }

/// Why listening ended without words.
enum SttError { noSpeech, network, other }

abstract class SpeechInput {
  /// Asks for the microphone the first time (Android dialog) and prepares the recogniser.
  Future<SttStart> start({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SttError e) onError,
    required void Function() onDone,
  });
  Future<void> stop();
  Future<void> cancel();
}

class DeviceSpeechInput implements SpeechInput {
  final _stt = SpeechToText();
  void Function(SttError)? _onError;
  void Function()? _onDone;
  bool _ready = false;

  @override
  Future<SttStart> start({
    required String localeId,
    required void Function(String words, bool isFinal) onResult,
    required void Function(SttError e) onError,
    required void Function() onDone,
  }) async {
    _onError = onError;
    _onDone = onDone;
    if (!_ready) {
      _ready = await _stt.initialize(onError: _error, onStatus: _status);
      if (!_ready) return await _stt.hasPermission ? SttStart.unavailable : SttStart.denied;
    }
    if (!await _stt.hasPermission) return SttStart.denied;
    await _stt.listen(
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
      ),
    );
    return SttStart.ok;
  }

  void _error(SpeechRecognitionError e) {
    final m = e.errorMsg;
    _onError?.call(m.contains('no_match') || m.contains('speech_timeout')
        ? SttError.noSpeech
        : (m.contains('network') || m.contains('server') ? SttError.network : SttError.other));
  }

  void _status(String s) {
    if (s == SpeechToText.doneStatus) _onDone?.call();
  }

  @override
  Future<void> stop() => _stt.stop();

  @override
  Future<void> cancel() => _stt.cancel();
}

final speechInputProvider = Provider<SpeechInput>((ref) => DeviceSpeechInput());

// ------------------------------------------------------------------ text to speech

abstract class VoiceTts {
  /// False when the phone has no voice for [lang] ('te' / 'en'): show text only.
  Future<bool> available(String lang);
  /// Speaks [text] with a [lang] voice; throws if that voice can't be selected
  /// (never falls back to another language's voice).
  Future<void> speak(String text, String lang);
  Future<void> stop();

  /// Opens the phone's text-to-speech settings / voice download screen.
  Future<void> openSettings();
}

const _system = MethodChannel('mandimitra/system');

class DeviceTts implements VoiceTts {
  final _tts = FlutterTts();

  static String _code(String lang) => lang == 'te' ? 'te-IN' : 'en-IN';

  @override
  Future<bool> available(String lang) async {
    try {
      final ok = await _tts.isLanguageAvailable(_code(lang));
      if (ok != true) return false;
      // Android: the language can be "available" without its voice data downloaded
      final installed = await _tts.isLanguageInstalled(_code(lang));
      return installed != false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> speak(String text, String lang) async {
    await _tts.stop();
    final ok = await _tts.setLanguage(_code(lang));
    if (ok != 1 && ok != true) throw StateError('no ${_code(lang)} voice');
    await _tts.setSpeechRate(0.45);
    await _tts.speak(text);
  }

  @override
  Future<void> stop() async => _tts.stop();

  @override
  Future<void> openSettings() async {
    try {
      await _system.invokeMethod<bool>('openTtsSettings');
    } catch (_) {/* not Android */}
  }
}

final voiceTtsProvider = Provider<VoiceTts>((ref) => DeviceTts());

// ------------------------------------------------------------------ understanding (server)

abstract class VoiceIntentRepository {
  /// Null on any failure (offline, timeout, rate limit, model error).
  Future<VoiceQuery?> understand({required String transcript, required String language, required List<String> crops});
}

class SupabaseVoiceIntentRepository implements VoiceIntentRepository {
  SupabaseVoiceIntentRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<VoiceQuery?> understand({
    required String transcript,
    required String language,
    required List<String> crops,
  }) async {
    try {
      final r = await _db.functions
          .invoke('voice-intent', body: {'transcript': transcript, 'language': language, 'crops': crops})
          .timeout(kVoiceIntentTimeout);
      final body = r.data;
      return body is Map<String, dynamic> ? VoiceQuery.fromServer(body) : null;
    } catch (_) {
      return null;
    }
  }
}

final voiceIntentRepositoryProvider =
    Provider<VoiceIntentRepository>((ref) => SupabaseVoiceIntentRepository(Supabase.instance.client));

/// How long the app waits for voice-intent before using the local parser's result.
const kVoiceIntentTimeout = Duration(seconds: 4);

/// Server text limit (same as the Edge Function).
const kMaxTranscript = 300;
