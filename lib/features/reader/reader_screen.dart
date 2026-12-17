import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/reader_audio_controller.dart';
import '../../core/models/annotation_models.dart';
import '../../core/models/document_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/translation/offline_translation_service.dart';
import '../notes/notes_screen.dart';
import '../voices/voice_manager_screen.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final Map<int, GlobalKey> _sentenceKeys = {};
  double _fontSize = 18;

  void _scrollToActiveSentence(int sentenceIndex) {
    final key = _sentenceKeys[sentenceIndex];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
        alignment: 0.35,
      );
    }
  }

  Future<void> _handleQuickBookmark() async {
    final saved =
        await ref.read(readerAudioProvider.notifier).quickBookmarkCurrentSentence();
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Đã đánh dấu câu #${saved.sentenceIndex + 1}'),
        ),
      );
    }
  }

  void _showTranslationSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final playback = ref.watch(readerAudioProvider);
            final controller = ref.read(readerAudioProvider.notifier);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Dịch thuật Offline (ML Kit)',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Chế độ Song ngữ'),
                      subtitle: const Text(
                        'Hiển thị bản dịch ngay bên dưới từng câu gốc',
                      ),
                      value: playback.bilingualMode,
                      onChanged: (_) => controller.toggleBilingualMode(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Đọc bằng giọng bản dịch'),
                      subtitle: const Text(
                        'Tự động đọc nội dung đã dịch thay vì văn bản gốc',
                      ),
                      value: playback.speakTranslation,
                      onChanged: (_) => controller.toggleSpeakTranslation(),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ngôn ngữ đích:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: OfflineTranslationService.supportedLanguages
                          .map((lang) {
                        final selected =
                            playback.targetTranslationLang == lang.code;
                        return ChoiceChip(
                          label: Text(lang.label),
                          selected: selected,
                          onSelected: (_) =>
                              controller.setTargetTranslationLang(lang.code),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSentenceActionSheet({
    required BookSentence sentence,
    BookAnnotation? existingAnnotation,
  }) {
    var selectedColor = existingAnnotation?.color ?? HighlightColor.yellow;
    final noteController = TextEditingController(
      text: existingAnnotation?.noteText ?? '',
    );
    String? translatedPreview =
        ref.read(readerAudioProvider).chapterTranslations[sentence.sentenceIndex];
    var isTranslating = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sentence.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text(
                          'Màu highlight:',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 12),
                        ...HighlightColor.values.map((color) {
                          final selected = selectedColor == color;
                          return Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: GestureDetector(
                              onTap: () =>
                                  setModalState(() => selectedColor = color),
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: Color(color.argb),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: selected
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.black26,
                                    width: selected ? 3 : 1,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: noteController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Ghi chú cho câu này',
                        hintText: 'Viết ý tưởng hoặc bản dịch của bạn...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (translatedPreview != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .secondaryContainer
                              .withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              translatedPreview!,
                              style: const TextStyle(fontSize: 14),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () {
                                  noteController.text =
                                      noteController.text.trim().isEmpty
                                          ? translatedPreview!
                                          : '${noteController.text.trim()}\n$translatedPreview';
                                },
                                child: const Text('Chép vào ghi chú'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: isTranslating
                              ? null
                              : () async {
                                  setModalState(() => isTranslating = true);
                                  try {
                                    final result = await ref
                                        .read(readerAudioProvider.notifier)
                                        .translateSentence(sentence);
                                    setModalState(
                                      () => translatedPreview = result,
                                    );
                                  } catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text('Lỗi dịch: $e')),
                                      );
                                    }
                                  } finally {
                                    setModalState(() => isTranslating = false);
                                  }
                                },
                          icon: isTranslating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.translate, size: 18),
                          label: const Text('Dịch câu này'),
                        ),
                        const Spacer(),
                        if (existingAnnotation != null)
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(readerAudioProvider.notifier)
                                  .deleteSentenceAnnotation(existingAnnotation);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: const Text('Xóa'),
                          ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            await ref
                                .read(readerAudioProvider.notifier)
                                .saveSentenceAnnotation(
                                  sentence: sentence,
                                  color: selectedColor,
                                  noteText: noteController.text.trim(),
                                );
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Lưu Note'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSpeedSheet(double currentSpeed) {
    const presets = [0.75, 1.0, 1.25, 1.5, 2.0, 2.5];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return Consumer(
          builder: (context, ref, _) {
            final speed = ref.watch(readerAudioProvider).speed;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Tốc độ đọc: ${speed.toStringAsFixed(2)}x',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Slider(
                      value: speed,
                      min: 0.5,
                      max: 3.0,
                      divisions: 50,
                      label: '${speed.toStringAsFixed(2)}x',
                      onChanged: (v) =>
                          ref.read(readerAudioProvider.notifier).setSpeed(v),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: presets.map((p) {
                        final selected = (speed - p).abs() < 0.03;
                        return ChoiceChip(
                          label: Text('${p}x'),
                          selected: selected,
                          onSelected: (_) => ref
                              .read(readerAudioProvider.notifier)
                              .setSpeed(p),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSleepTimerSheet() {
    const minutesOptions = [10, 15, 30, 45, 60];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final activeEnd = ref.read(readerAudioProvider).sleepTimerEndsAt;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hẹn giờ tắt (Sleep Timer)',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                if (activeEnd != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Đang hẹn tắt sau ${activeEnd.difference(DateTime.now()).inMinutes.clamp(1, 999)} phút.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...minutesOptions.map(
                      (min) => ActionChip(
                        label: Text('$min phút'),
                        onPressed: () {
                          ref
                              .read(readerAudioProvider.notifier)
                              .setSleepTimer(Duration(minutes: min));
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Sẽ tự động dừng đọc sau $min phút'),
                            ),
                          );
                        },
                      ),
                    ),
                    if (activeEnd != null)
                      ActionChip(
                        label: const Text('Hủy hẹn giờ'),
                        onPressed: () {
                          ref
                              .read(readerAudioProvider.notifier)
                              .setSleepTimer(null);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showChaptersSheet(ReaderPlaybackState playback) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: playback.chapters.length,
          itemBuilder: (context, idx) {
            final ch = playback.chapters[idx];
            final isCurrent = idx == playback.currentChapterIndex;
            return ListTile(
              leading: Icon(
                isCurrent ? Icons.play_arrow : Icons.article_outlined,
                color: isCurrent ? Theme.of(context).colorScheme.primary : null,
              ),
              title: Text(
                ch.title,
                style: TextStyle(
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.normal,
                ),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _sentenceKeys.clear();
                ref.read(readerAudioProvider.notifier).selectChapter(
                      idx,
                      autoPlay: playback.isPlaying,
                    );
              },
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(readerAudioProvider);
    final controller = ref.read(readerAudioProvider.notifier);

    ref.listen<int>(
      readerAudioProvider.select((s) => s.currentSentenceIndex),
      (_, nextIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToActiveSentence(nextIndex);
        });
      },
    );

    final doc = playback.document;
    if (doc == null) {
      return const Scaffold(
        body: Center(child: Text('Chưa chọn tài liệu')),
      );
    }

    final currentChapterTitle = playback.chapters.isNotEmpty
        ? playback.chapters[playback.currentChapterIndex].title
        : doc.title;

    final isCurrentBookmarked = playback
            .chapterAnnotations[playback.currentSentenceIndex]?.isBookmark ??
        false;

    return Scaffold(
      backgroundColor: AppTheme.pureWhite,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              doc.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              currentChapterTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Dịch / Song ngữ',
            icon: Icon(
              Icons.translate,
              color: playback.bilingualMode
                  ? Theme.of(context).colorScheme.primary
                  : null,
            ),
            onPressed: _showTranslationSheet,
          ),
          IconButton(
            tooltip: 'Ghi chú & Đánh dấu',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => NotesScreen(
                    document: doc,
                    chapters: playback.chapters,
                  ),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'font_inc') {
                setState(() => _fontSize = (_fontSize + 2).clamp(14, 30));
              } else if (value == 'font_dec') {
                setState(() => _fontSize = (_fontSize - 2).clamp(14, 30));
              } else if (value == 'chapters') {
                _showChaptersSheet(playback);
              } else if (value == 'sleep_timer') {
                _showSleepTimerSheet();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'sleep_timer',
                child: Text('Hẹn giờ tắt (Sleep Timer)'),
              ),
              const PopupMenuItem(
                value: 'font_inc',
                child: Text('Tăng cỡ chữ (A+)'),
              ),
              const PopupMenuItem(
                value: 'font_dec',
                child: Text('Giảm cỡ chữ (A-)'),
              ),
              if (playback.chapters.length > 1)
                const PopupMenuItem(
                  value: 'chapters',
                  child: Text('Mục lục chương'),
                ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (playback.isTranslating) const LinearProgressIndicator(minHeight: 2),
          if (playback.errorMessage != null)
            MaterialBanner(
              content: Text(playback.errorMessage!),
              actions: [
                TextButton(
                  onPressed: () => controller.pause(),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              itemCount: playback.sentences.length,
              itemBuilder: (context, index) {
                final sentence = playback.sentences[index];
                final isActive = index == playback.currentSentenceIndex;
                final annotation = playback.chapterAnnotations[sentence.sentenceIndex];
                final translatedText = playback.bilingualMode
                    ? playback.chapterTranslations[sentence.sentenceIndex]
                    : null;
                final key = _sentenceKeys.putIfAbsent(index, () => GlobalKey());

                final isNewParagraph = index > 0 &&
                    playback.sentences[index - 1].paragraphIndex !=
                        sentence.paragraphIndex;

                Color bgColor = Colors.transparent;
                if (isActive) {
                  bgColor = AppTheme.activeHighlightBg;
                } else if (annotation != null) {
                  bgColor = Color(annotation.color.argb).withValues(alpha: 0.45);
                }

                return Container(
                  key: key,
                  margin: EdgeInsets.only(top: isNewParagraph ? 16 : 6),
                  child: GestureDetector(
                    onTap: () => controller.jumpToSentence(index, autoPlay: true),
                    onLongPress: () => _showSentenceActionSheet(
                      sentence: sentence,
                      existingAnnotation: annotation,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(10),
                        border: isActive
                            ? const Border(
                                left: BorderSide(
                                  color: AppTheme.primaryBlue,
                                  width: 3.5,
                                ),
                              )
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sentence.text,
                            style: TextStyle(
                              fontSize: _fontSize,
                              height: 1.6,
                              fontWeight:
                                  isActive ? FontWeight.w600 : FontWeight.w400,
                              color: isActive
                                  ? Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer
                                  : Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          if (translatedText != null &&
                              translatedText.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              translatedText,
                              style: TextStyle(
                                fontSize: (_fontSize - 2).clamp(13, 26),
                                height: 1.45,
                                fontStyle: FontStyle.italic,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (annotation != null &&
                              (annotation.noteText.isNotEmpty ||
                                  annotation.isBookmark)) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  annotation.noteText.isNotEmpty
                                      ? Icons.sticky_note_2_outlined
                                      : Icons.bookmark,
                                  size: 14,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    annotation.noteText.isNotEmpty
                                        ? annotation.noteText
                                        : 'Đã đánh dấu',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color:
                                          Theme.of(context).colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          _PlayerControlBar(
            playback: playback,
            isCurrentBookmarked: isCurrentBookmarked,
            onTogglePlay: controller.togglePlayPause,
            onNext: controller.nextSentence,
            onPrev: controller.previousSentence,
            onSpeedTap: () => _showSpeedSheet(playback.speed),
            onQuickBookmark: _handleQuickBookmark,
            onVoiceTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const VoiceManagerScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _PlayerControlBar extends StatelessWidget {
  final ReaderPlaybackState playback;
  final bool isCurrentBookmarked;
  final VoidCallback onTogglePlay;
  final VoidCallback onNext;
  final VoidCallback onPrev;
  final VoidCallback onSpeedTap;
  final VoidCallback onQuickBookmark;
  final VoidCallback onVoiceTap;

  const _PlayerControlBar({
    required this.playback,
    required this.isCurrentBookmarked,
    required this.onTogglePlay,
    required this.onNext,
    required this.onPrev,
    required this.onSpeedTap,
    required this.onQuickBookmark,
    required this.onVoiceTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final progressText = playback.sentences.isEmpty
        ? '0 / 0'
        : 'Câu ${playback.currentSentenceIndex + 1} / ${playback.sentences.length}';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        border: const Border(top: BorderSide(color: AppTheme.cardBorder)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    onTap: onVoiceTap,
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.record_voice_over,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            playback.speakTranslation
                                ? '${playback.activeVoice.name} (Dịch)'
                                : playback.activeVoice.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Text(
                    progressText,
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  OutlinedButton(
                    onPressed: onSpeedTap,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      minimumSize: const Size(64, 40),
                    ),
                    child: Text(
                      '${playback.speed.toStringAsFixed(2)}x',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        iconSize: 32,
                        tooltip: 'Câu trước',
                        onPressed: onPrev,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: onTogglePlay,
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(16),
                        ),
                        child: playback.isSynthesizing
                            ? SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: colorScheme.onPrimary,
                                ),
                              )
                            : Icon(
                                playback.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 30,
                              ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        iconSize: 32,
                        tooltip: 'Câu tiếp theo',
                        onPressed: onNext,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Đánh dấu nhanh câu đang nghe',
                    onPressed: onQuickBookmark,
                    icon: Icon(
                      isCurrentBookmarked
                          ? Icons.bookmark
                          : Icons.bookmark_add_outlined,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
