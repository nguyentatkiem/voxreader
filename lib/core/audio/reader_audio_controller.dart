import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../models/annotation_models.dart';
import '../models/document_models.dart';
import '../translation/offline_translation_service.dart';
import '../tts/tts_engine.dart';
import '../tts/vieneu_nano_engine.dart';
import '../tts/vieneu_tts_engine.dart';
import '../tts/voice_pack.dart';
import '../tts/voice_pack_manager.dart';

class ReaderPlaybackState {
  final BookDocument? document;
  final List<BookChapter> chapters;
  final int currentChapterIndex;
  final List<BookSentence> sentences;
  final int currentSentenceIndex;
  final bool isPlaying;
  final bool isSynthesizing;
  final double speed; // 0.5x .. 3.0x
  final VoicePack activeVoice;
  final String? errorMessage;

  // Phase 2: Annotations & Bilingual Translation
  final Map<int, BookAnnotation> chapterAnnotations;
  final bool bilingualMode;
  final bool speakTranslation;
  final String targetTranslationLang;
  final Map<int, String> chapterTranslations;
  final bool isTranslating;

  // Phase 3: Sleep Timer
  final DateTime? sleepTimerEndsAt;

  const ReaderPlaybackState({
    this.document,
    this.chapters = const [],
    this.currentChapterIndex = 0,
    this.sentences = const [],
    this.currentSentenceIndex = 0,
    this.isPlaying = false,
    this.isSynthesizing = false,
    this.speed = 1.0,
    required this.activeVoice,
    this.errorMessage,
    this.chapterAnnotations = const {},
    this.bilingualMode = false,
    this.speakTranslation = false,
    this.targetTranslationLang = 'vi',
    this.chapterTranslations = const {},
    this.isTranslating = false,
    this.sleepTimerEndsAt,
  });

  BookSentence? get currentSentence {
    if (sentences.isEmpty ||
        currentSentenceIndex < 0 ||
        currentSentenceIndex >= sentences.length) {
      return null;
    }
    return sentences[currentSentenceIndex];
  }

  ReaderPlaybackState copyWith({
    BookDocument? document,
    List<BookChapter>? chapters,
    int? currentChapterIndex,
    List<BookSentence>? sentences,
    int? currentSentenceIndex,
    bool? isPlaying,
    bool? isSynthesizing,
    double? speed,
    VoicePack? activeVoice,
    String? errorMessage,
    bool clearError = false,
    Map<int, BookAnnotation>? chapterAnnotations,
    bool? bilingualMode,
    bool? speakTranslation,
    String? targetTranslationLang,
    Map<int, String>? chapterTranslations,
    bool? isTranslating,
    DateTime? sleepTimerEndsAt,
    bool clearSleepTimer = false,
  }) {
    return ReaderPlaybackState(
      document: document ?? this.document,
      chapters: chapters ?? this.chapters,
      currentChapterIndex: currentChapterIndex ?? this.currentChapterIndex,
      sentences: sentences ?? this.sentences,
      currentSentenceIndex: currentSentenceIndex ?? this.currentSentenceIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isSynthesizing: isSynthesizing ?? this.isSynthesizing,
      speed: speed ?? this.speed,
      activeVoice: activeVoice ?? this.activeVoice,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      chapterAnnotations: chapterAnnotations ?? this.chapterAnnotations,
      bilingualMode: bilingualMode ?? this.bilingualMode,
      speakTranslation: speakTranslation ?? this.speakTranslation,
      targetTranslationLang:
          targetTranslationLang ?? this.targetTranslationLang,
      chapterTranslations: chapterTranslations ?? this.chapterTranslations,
      isTranslating: isTranslating ?? this.isTranslating,
      sleepTimerEndsAt:
          clearSleepTimer ? null : (sleepTimerEndsAt ?? this.sleepTimerEndsAt),
    );
  }
}

/// Bridges lock-screen / Bluetooth media buttons to [ReaderAudioController].
class VoxAudioHandler extends BaseAudioHandler {
  Future<void> Function()? onPlayCallback;
  Future<void> Function()? onPauseCallback;
  Future<void> Function()? onSkipNextCallback;
  Future<void> Function()? onSkipPrevCallback;

  void updateNowPlaying({
    required String title,
    required String author,
    required bool playing,
  }) {
    mediaItem.add(
      MediaItem(
        id: title,
        title: title,
        artist: author,
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        processingState: AudioProcessingState.ready,
        playing: playing,
      ),
    );
  }

  @override
  Future<void> play() async => onPlayCallback?.call();

  @override
  Future<void> pause() async => onPauseCallback?.call();

  @override
  Future<void> skipToNext() async => onSkipNextCallback?.call();

  @override
  Future<void> skipToPrevious() async => onSkipPrevCallback?.call();
}

class ReaderAudioController extends StateNotifier<ReaderPlaybackState> {
  static const _speedPrefKey = 'voxreader_playback_speed';
  static const int _preSynthLookahead = 2;

  final AppDatabase _db;
  final VoicePackManager _voiceManager;
  final SherpaPiperTtsEngine _piperEngine;
  final NativeTtsEngine _nativeEngine;
  final VieNeuTtsEngine _vieNeuEngine;
  final VieNeuNanoOfflineEngine _vieNeuNanoEngine;
  final OfflineTranslationService _translator;
  final AudioPlayer _audioPlayer;
  final VoxAudioHandler? _audioHandler;

  StreamSubscription<PlayerState>? _playerSub;
  Timer? _sleepTimer;
  int _playbackSessionToken = 0;

  ReaderAudioController({
    AppDatabase? db,
    VoicePackManager? voiceManager,
    SherpaPiperTtsEngine? piperEngine,
    NativeTtsEngine? nativeEngine,
    VieNeuTtsEngine? vieNeuEngine,
    VieNeuNanoOfflineEngine? vieNeuNanoEngine,
    OfflineTranslationService? translator,
    AudioPlayer? audioPlayer,
    VoxAudioHandler? audioHandler,
  })  : _db = db ?? AppDatabase.instance,
        _voiceManager = voiceManager ?? VoicePackManager(),
        _piperEngine = piperEngine ?? SherpaPiperTtsEngine(),
        _nativeEngine = nativeEngine ?? NativeTtsEngine(),
        _vieNeuEngine = vieNeuEngine ?? VieNeuTtsEngine(),
        _vieNeuNanoEngine = vieNeuNanoEngine ?? VieNeuNanoOfflineEngine(),
        _translator = translator ?? OfflineTranslationService(),
        _audioPlayer = audioPlayer ?? AudioPlayer(),
        _audioHandler = audioHandler,
        super(ReaderPlaybackState(activeVoice: VoiceCatalog.all.first)) {
    _init();
  }

  Future<void> _init() async {
    // Configure OS audio session for spoken audio & background playback
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());

    // Restore saved voice & speed
    final prefs = await SharedPreferences.getInstance();
    final savedSpeed = prefs.getDouble(_speedPrefKey) ?? 1.0;
    final savedVoiceId = await _voiceManager.getActiveVoiceId();
    final voice = VoiceCatalog.byId(savedVoiceId);

    state = state.copyWith(speed: savedSpeed, activeVoice: voice);

    // Wire lock-screen / headset controls
    _audioHandler?.onPlayCallback = play;
    _audioHandler?.onPauseCallback = pause;
    _audioHandler?.onSkipNextCallback = nextSentence;
    _audioHandler?.onSkipPrevCallback = previousSentence;

    // Auto-advance when a synthesized WAV finishes playing
    _playerSub = _audioPlayer.playerStateStream.listen((playerState) {
      if (playerState.processingState == ProcessingState.completed &&
          state.isPlaying) {
        _advanceAfterSentenceCompleted();
      }
    });
  }

  Future<void> openDocument(BookDocument document) async {
    await pause();
    final chapters = await _db.getChapters(document.id);
    final chapterIdx = document.currentChapterIndex.clamp(
      0,
      chapters.isEmpty ? 0 : chapters.length - 1,
    );
    final sentences = await _db.getSentences(document.id, chapterIdx);
    final sentenceIdx = document.currentSentenceIndex.clamp(
      0,
      sentences.isEmpty ? 0 : sentences.length - 1,
    );
    final targetLang = OfflineTranslationService.defaultTargetFor(
      document.language,
    );
    final annotations = await _db.getAnnotationsForChapter(
      document.id,
      chapterIdx,
    );
    final translations = await _db.getChapterTranslations(
      documentId: document.id,
      chapterIndex: chapterIdx,
      targetLang: targetLang,
    );

    state = state.copyWith(
      document: document,
      chapters: chapters,
      currentChapterIndex: chapterIdx,
      sentences: sentences,
      currentSentenceIndex: sentenceIdx,
      chapterAnnotations: annotations,
      targetTranslationLang: targetLang,
      chapterTranslations: translations,
      bilingualMode: false,
      speakTranslation: false,
      isPlaying: false,
      clearError: true,
    );
  }

  Future<void> selectChapter(int chapterIndex, {bool autoPlay = false}) async {
    final doc = state.document;
    if (doc == null) return;
    if (chapterIndex < 0 || chapterIndex >= state.chapters.length) return;

    await pause();
    final sentences = await _db.getSentences(doc.id, chapterIndex);
    final annotations = await _db.getAnnotationsForChapter(
      doc.id,
      chapterIndex,
    );
    final translations = await _db.getChapterTranslations(
      documentId: doc.id,
      chapterIndex: chapterIndex,
      targetLang: state.targetTranslationLang,
    );
    state = state.copyWith(
      currentChapterIndex: chapterIndex,
      sentences: sentences,
      currentSentenceIndex: 0,
      chapterAnnotations: annotations,
      chapterTranslations: translations,
      clearError: true,
    );
    await _saveProgress();

    if (state.bilingualMode) {
      unawaited(translateCurrentChapterInBackground());
    }
    if (autoPlay && sentences.isNotEmpty) {
      await play();
    }
  }

  Future<void> jumpToSentence(int index, {bool autoPlay = true}) async {
    if (index < 0 || index >= state.sentences.length) return;
    final shouldPlay = autoPlay || state.isPlaying;
    await _stopAudioEngines();
    state = state.copyWith(
      currentSentenceIndex: index,
      clearError: true,
    );
    await _saveProgress();

    if (shouldPlay) {
      await play();
    }
  }

  Future<void> setSpeed(double newSpeed) async {
    final clamped = newSpeed.clamp(0.5, 3.0);
    state = state.copyWith(speed: clamped);
    await _audioPlayer.setSpeed(clamped);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_speedPrefKey, clamped);
  }

  Future<void> setActiveVoice(VoicePack pack) async {
    final wasPlaying = state.isPlaying;
    await pause();
    await _voiceManager.setActiveVoiceId(pack.id);
    state = state.copyWith(activeVoice: pack, clearError: true);

    if (wasPlaying) {
      await play();
    }
  }

  Future<void> togglePlayPause() async {
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> play() async {
    final doc = state.document;
    final sentence = state.currentSentence;
    if (doc == null || sentence == null) return;

    final token = ++_playbackSessionToken;
    state = state.copyWith(isPlaying: true, clearError: true);
    _audioHandler?.updateNowPlaying(
      title: doc.title,
      author: doc.author,
      playing: true,
    );

    await _saveProgress();
    await _speakCurrentSentence(token);
  }

  Future<void> pause() async {
    _playbackSessionToken++;
    await _stopAudioEngines();
    state = state.copyWith(isPlaying: false, isSynthesizing: false);
    final doc = state.document;
    if (doc != null) {
      _audioHandler?.updateNowPlaying(
        title: doc.title,
        author: doc.author,
        playing: false,
      );
    }
  }

  Future<void> nextSentence() async {
    if (state.currentSentenceIndex + 1 < state.sentences.length) {
      await jumpToSentence(
        state.currentSentenceIndex + 1,
        autoPlay: state.isPlaying,
      );
    } else if (state.currentChapterIndex + 1 < state.chapters.length) {
      await selectChapter(
        state.currentChapterIndex + 1,
        autoPlay: state.isPlaying,
      );
    }
  }

  Future<void> previousSentence() async {
    if (state.currentSentenceIndex > 0) {
      await jumpToSentence(
        state.currentSentenceIndex - 1,
        autoPlay: state.isPlaying,
      );
    } else if (state.currentChapterIndex > 0) {
      await selectChapter(
        state.currentChapterIndex - 1,
        autoPlay: state.isPlaying,
      );
    }
  }

  // --- Phase 2: Highlight, Quick Bookmark & Note Actions ---

  Future<BookAnnotation?> quickBookmarkCurrentSentence() async {
    final doc = state.document;
    final sentence = state.currentSentence;
    if (doc == null || sentence == null) return null;

    final existing = state.chapterAnnotations[sentence.sentenceIndex];
    final saved = await _db.upsertAnnotation(
      existingId: existing?.id,
      documentId: doc.id,
      chapterIndex: state.currentChapterIndex,
      sentenceIndex: sentence.sentenceIndex,
      quoteText: sentence.text,
      noteText: existing?.noteText ?? '',
      color: existing?.color ?? HighlightColor.yellow,
      isBookmark: true,
    );

    state = state.copyWith(
      chapterAnnotations: {
        ...state.chapterAnnotations,
        sentence.sentenceIndex: saved,
      },
    );
    return saved;
  }

  Future<BookAnnotation?> saveSentenceAnnotation({
    required BookSentence sentence,
    required HighlightColor color,
    required String noteText,
    bool isBookmark = false,
  }) async {
    final doc = state.document;
    if (doc == null) return null;

    final existing = state.chapterAnnotations[sentence.sentenceIndex];
    final saved = await _db.upsertAnnotation(
      existingId: existing?.id,
      documentId: doc.id,
      chapterIndex: sentence.chapterIndex,
      sentenceIndex: sentence.sentenceIndex,
      quoteText: sentence.text,
      noteText: noteText,
      color: color,
      isBookmark: isBookmark || (existing?.isBookmark ?? false),
    );

    state = state.copyWith(
      chapterAnnotations: {
        ...state.chapterAnnotations,
        sentence.sentenceIndex: saved,
      },
    );
    return saved;
  }

  Future<void> deleteSentenceAnnotation(BookAnnotation annotation) async {
    await _db.deleteAnnotation(annotation.id);
    final updated = Map<int, BookAnnotation>.from(state.chapterAnnotations)
      ..remove(annotation.sentenceIndex);
    state = state.copyWith(chapterAnnotations: updated);
  }

  Future<void> jumpToLocation({
    required int chapterIndex,
    required int sentenceIndex,
    bool autoPlay = false,
  }) async {
    if (chapterIndex != state.currentChapterIndex) {
      await selectChapter(chapterIndex, autoPlay: false);
    }
    await jumpToSentence(sentenceIndex, autoPlay: autoPlay);
  }

  // --- Phase 2: Offline Bilingual Translation ---

  Future<void> toggleBilingualMode() async {
    final next = !state.bilingualMode;
    state = state.copyWith(
      bilingualMode: next,
      speakTranslation: next ? state.speakTranslation : false,
      clearError: true,
    );
    if (next) {
      await translateCurrentChapterInBackground();
    }
  }

  Future<void> toggleSpeakTranslation() async {
    final next = !state.speakTranslation;
    state = state.copyWith(
      speakTranslation: next,
      bilingualMode: next ? true : state.bilingualMode,
    );
    if (next) {
      unawaited(translateCurrentChapterInBackground());
    }
  }

  Future<void> setTargetTranslationLang(String langCode) async {
    final doc = state.document;
    if (doc == null) return;
    final cached = await _db.getChapterTranslations(
      documentId: doc.id,
      chapterIndex: state.currentChapterIndex,
      targetLang: langCode,
    );
    state = state.copyWith(
      targetTranslationLang: langCode,
      chapterTranslations: cached,
      clearError: true,
    );
    if (state.bilingualMode) {
      unawaited(translateCurrentChapterInBackground());
    }
  }

  Future<String> translateSentence(BookSentence sentence) async {
    final doc = state.document;
    if (doc == null) return sentence.text;

    final existing = state.chapterTranslations[sentence.sentenceIndex];
    if (existing != null && existing.isNotEmpty) return existing;

    final translated = await _translator.translate(
      text: sentence.text,
      sourceLang: doc.language,
      targetLang: state.targetTranslationLang,
    );

    await _db.saveTranslation(
      documentId: doc.id,
      chapterIndex: sentence.chapterIndex,
      sentenceIndex: sentence.sentenceIndex,
      targetLang: state.targetTranslationLang,
      translatedText: translated,
    );

    if (state.document?.id == doc.id &&
        state.currentChapterIndex == sentence.chapterIndex) {
      state = state.copyWith(
        chapterTranslations: {
          ...state.chapterTranslations,
          sentence.sentenceIndex: translated,
        },
      );
    }
    return translated;
  }

  Future<void> translateCurrentChapterInBackground() async {
    final doc = state.document;
    if (doc == null || state.sentences.isEmpty) return;

    final chapterIdx = state.currentChapterIndex;
    final targetLang = state.targetTranslationLang;
    state = state.copyWith(isTranslating: true, clearError: true);

    try {
      await _translator.ensureModelsDownloaded(
        sourceLang: doc.language,
        targetLang: targetLang,
      );

      for (final sentence in state.sentences) {
        if (!state.bilingualMode ||
            state.document?.id != doc.id ||
            state.currentChapterIndex != chapterIdx ||
            state.targetTranslationLang != targetLang) {
          break;
        }
        if (state.chapterTranslations.containsKey(sentence.sentenceIndex)) {
          continue;
        }
        await translateSentence(sentence);
      }
    } catch (e) {
      state = state.copyWith(errorMessage: 'Lỗi dịch offline: $e');
    } finally {
      state = state.copyWith(isTranslating: false);
    }
  }

  // --- Phase 3: Sleep Timer ---

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    _sleepTimer = null;

    if (duration == null) {
      state = state.copyWith(clearSleepTimer: true);
      return;
    }

    final endsAt = DateTime.now().add(duration);
    state = state.copyWith(sleepTimerEndsAt: endsAt);
    _sleepTimer = Timer(duration, () {
      state = state.copyWith(clearSleepTimer: true);
      unawaited(pause());
    });
  }

  Future<void> _speakCurrentSentence(int token) async {
    final sentence = state.currentSentence;
    if (sentence == null || token != _playbackSessionToken) return;

    final voice = state.activeVoice;

    try {
      var textToSpeak = sentence.text;
      var cacheSuffix = '';
      if (state.speakTranslation) {
        textToSpeak = await translateSentence(sentence);
        cacheSuffix = '_tr_${state.targetTranslationLang}';
      }
      if (token != _playbackSessionToken) return;

      if (voice.isVieNeuNano) {
        state = state.copyWith(isSynthesizing: true);
        final wavPath = await _vieNeuNanoEngine.synthesizeToWav(
          text: textToSpeak,
          voiceName: voice.remoteVoiceName ?? 'Mai Anh',
          cacheKey: '${_cacheKeyFor(voice.id, sentence)}$cacheSuffix',
        );

        if (token != _playbackSessionToken) return;
        state = state.copyWith(isSynthesizing: false);

        await _audioPlayer.setFilePath(wavPath);
        await _audioPlayer.setSpeed(state.speed);
        unawaited(_audioPlayer.play());

        unawaited(_preSynthesizeUpcoming(voice, token));
        return;
      }

      if (voice.isVieNeu) {
        state = state.copyWith(isSynthesizing: true);
        final wavPath = await _vieNeuEngine.synthesizeToWav(
          text: textToSpeak,
          voiceName: voice.remoteVoiceName ?? 'Mai Anh',
          cacheKey: '${_cacheKeyFor(voice.id, sentence)}$cacheSuffix',
        );

        if (token != _playbackSessionToken) return;
        state = state.copyWith(isSynthesizing: false);

        await _audioPlayer.setFilePath(wavPath);
        await _audioPlayer.setSpeed(state.speed);
        unawaited(_audioPlayer.play());

        unawaited(_preSynthesizeUpcoming(voice, token));
        return;
      }

      if (voice.isNeuralOffline) {
        var loaded = false;
        if (voice.engineType == VoiceEngineType.sherpaKokoro) {
          final kokoroPaths = await _voiceManager.resolveKokoroPaths(voice);
          if (kokoroPaths != null) {
            state = state.copyWith(isSynthesizing: true);
            await _piperEngine.loadKokoroVoice(pack: voice, paths: kokoroPaths);
            loaded = true;
          }
        } else {
          final piperPaths = await _voiceManager.resolvePiperPaths(voice);
          if (piperPaths != null) {
            state = state.copyWith(isSynthesizing: true);
            await _piperEngine.loadVoice(pack: voice, paths: piperPaths);
            loaded = true;
          }
        }

        if (loaded) {
          final wavPath = await _piperEngine.synthesizeToWav(
            text: textToSpeak,
            cacheKey: '${_cacheKeyFor(voice.id, sentence)}$cacheSuffix',
            speakerId: voice.defaultSpeakerId,
          );

          if (token != _playbackSessionToken) return;
          state = state.copyWith(isSynthesizing: false);

          await _audioPlayer.setFilePath(wavPath);
          await _audioPlayer.setSpeed(state.speed);
          unawaited(_audioPlayer.play());

          // Pre-synthesize upcoming sentences in the background for gapless reading
          unawaited(_preSynthesizeUpcoming(voice, token));
          return;
        }
      }

      // Fallback to built-in OS Native TTS
      await _nativeEngine.init(
        localeCode: voice.localeCode,
        onComplete: () {
          if (token == _playbackSessionToken && state.isPlaying) {
            _advanceAfterSentenceCompleted();
          }
        },
      );
      if (token != _playbackSessionToken) return;
      await _nativeEngine.speak(textToSpeak, speed: state.speed);
    } catch (e) {
      state = state.copyWith(
        isPlaying: false,
        isSynthesizing: false,
        errorMessage: 'Lỗi phát giọng đọc: $e',
      );
    }
  }

  Future<void> _preSynthesizeUpcoming(VoicePack voice, int token) async {
    for (var offset = 1; offset <= _preSynthLookahead; offset++) {
      if (token != _playbackSessionToken) return;
      final idx = state.currentSentenceIndex + offset;
      if (idx >= state.sentences.length) break;

      final upcoming = state.sentences[idx];
      try {
        var textToSpeak = upcoming.text;
        var cacheSuffix = '';
        if (state.speakTranslation) {
          textToSpeak = await translateSentence(upcoming);
          cacheSuffix = '_tr_${state.targetTranslationLang}';
        }
        if (voice.isVieNeuNano) {
          await _vieNeuNanoEngine.synthesizeToWav(
            text: textToSpeak,
            voiceName: voice.remoteVoiceName ?? 'Mai Anh',
            cacheKey: '${_cacheKeyFor(voice.id, upcoming)}$cacheSuffix',
          );
        } else if (voice.isVieNeu) {
          await _vieNeuEngine.synthesizeToWav(
            text: textToSpeak,
            voiceName: voice.remoteVoiceName ?? 'Mai Anh',
            cacheKey: '${_cacheKeyFor(voice.id, upcoming)}$cacheSuffix',
          );
        } else {
          await _piperEngine.synthesizeToWav(
            text: textToSpeak,
            cacheKey: '${_cacheKeyFor(voice.id, upcoming)}$cacheSuffix',
            speakerId: voice.defaultSpeakerId,
          );
        }
      } catch (_) {
        // Ignore background pre-synth errors; main loop will handle if needed.
      }
    }
  }

  Future<void> _advanceAfterSentenceCompleted() async {
    if (state.currentSentenceIndex + 1 < state.sentences.length) {
      final nextIdx = state.currentSentenceIndex + 1;
      state = state.copyWith(currentSentenceIndex: nextIdx);
      await _saveProgress();
      await _speakCurrentSentence(_playbackSessionToken);
    } else if (state.currentChapterIndex + 1 < state.chapters.length) {
      await selectChapter(state.currentChapterIndex + 1, autoPlay: true);
    } else {
      await pause();
    }
  }

  Future<void> _stopAudioEngines() async {
    await _audioPlayer.stop();
    await _nativeEngine.stop();
  }

  Future<void> _saveProgress() async {
    final doc = state.document;
    if (doc == null) return;
    await _db.updateReadingProgress(
      documentId: doc.id,
      chapterIndex: state.currentChapterIndex,
      sentenceIndex: state.currentSentenceIndex,
    );
  }

  String _cacheKeyFor(String voiceId, BookSentence sentence) {
    return '${voiceId}_${sentence.documentId}_${sentence.chapterIndex}_${sentence.sentenceIndex}';
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _playerSub?.cancel();
    _audioPlayer.dispose();
    _piperEngine.dispose();
    _vieNeuEngine.dispose();
    unawaited(_vieNeuNanoEngine.dispose());
    unawaited(_translator.dispose());
    super.dispose();
  }
}
