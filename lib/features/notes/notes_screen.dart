import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/app_database.dart';
import '../../core/models/annotation_models.dart';
import '../../core/models/document_models.dart';
import '../../core/providers.dart';

enum _NoteFilter { all, bookmarks, withNotes }

class NotesScreen extends ConsumerStatefulWidget {
  final BookDocument document;
  final List<BookChapter> chapters;

  const NotesScreen({
    super.key,
    required this.document,
    required this.chapters,
  });

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  List<BookAnnotation> _annotations = [];
  bool _loading = true;
  _NoteFilter _filter = _NoteFilter.all;

  @override
  void initState() {
    super.initState();
    _loadAnnotations();
  }

  Future<void> _loadAnnotations() async {
    final items =
        await AppDatabase.instance.getAnnotationsForDocument(widget.document.id);
    if (mounted) {
      setState(() {
        _annotations = items;
        _loading = false;
      });
    }
  }

  List<BookAnnotation> get _filteredAnnotations {
    switch (_filter) {
      case _NoteFilter.all:
        return _annotations;
      case _NoteFilter.bookmarks:
        return _annotations.where((a) => a.isBookmark).toList();
      case _NoteFilter.withNotes:
        return _annotations.where((a) => a.noteText.trim().isNotEmpty).toList();
    }
  }

  String _buildMarkdown() {
    return MarkdownNoteExporter.export(
      document: widget.document,
      chapters: widget.chapters,
      annotations: _annotations,
    );
  }

  Future<void> _copyMarkdown() async {
    await Clipboard.setData(ClipboardData(text: _buildMarkdown()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã sao chép toàn bộ ghi chú dạng Markdown')),
      );
    }
  }

  Future<void> _shareMarkdown() async {
    await Share.share(
      _buildMarkdown(),
      subject: 'Ghi chú sách: ${widget.document.title}',
    );
  }

  Future<void> _deleteItem(BookAnnotation item) async {
    await ref.read(readerAudioProvider.notifier).deleteSentenceAnnotation(item);
    await _loadAnnotations();
  }

  @override
  Widget build(BuildContext context) {
    final chapterMap = {
      for (final ch in widget.chapters) ch.chapterIndex: ch.title,
    };
    final visibleItems = _filteredAnnotations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ghi chú & Đánh dấu'),
        actions: [
          IconButton(
            tooltip: 'Sao chép Markdown',
            icon: const Icon(Icons.copy_all_outlined),
            onPressed: _annotations.isEmpty ? null : _copyMarkdown,
          ),
          IconButton(
            tooltip: 'Xuất / Chia sẻ Markdown',
            icon: const Icon(Icons.ios_share),
            onPressed: _annotations.isEmpty ? null : _shareMarkdown,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('Tất cả (${_annotations.length})'),
                        selected: _filter == _NoteFilter.all,
                        onSelected: (_) =>
                            setState(() => _filter = _NoteFilter.all),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Bookmark'),
                        selected: _filter == _NoteFilter.bookmarks,
                        onSelected: (_) =>
                            setState(() => _filter = _NoteFilter.bookmarks),
                      ),
                      const SizedBox(width: 8),
                      FilterChip(
                        label: const Text('Có ghi chú'),
                        selected: _filter == _NoteFilter.withNotes,
                        onSelected: (_) =>
                            setState(() => _filter = _NoteFilter.withNotes),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: visibleItems.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'Chưa có highlight hay ghi chú nào.\nHãy nhấn giữ vào một câu khi đọc hoặc bấm nút Bookmark khi đang nghe.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: visibleItems.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final item = visibleItems[idx];
                            final chapterTitle = chapterMap[item.chapterIndex] ??
                                'Chương ${item.chapterIndex + 1}';

                            return Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant,
                                ),
                              ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  await ref
                                      .read(readerAudioProvider.notifier)
                                      .jumpToLocation(
                                        chapterIndex: item.chapterIndex,
                                        sentenceIndex: item.sentenceIndex,
                                      );
                                  if (context.mounted) {
                                    Navigator.pop(context);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 12,
                                            height: 12,
                                            decoration: BoxDecoration(
                                              color: Color(item.color.argb),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.black26,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '$chapterTitle • Câu #${item.sentenceIndex + 1}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ),
                                          if (item.isBookmark)
                                            Icon(
                                              Icons.bookmark,
                                              size: 16,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .primary,
                                            ),
                                          IconButton(
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                            ),
                                            onPressed: () => _deleteItem(item),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.only(left: 10),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            left: BorderSide(
                                              color: Color(item.color.argb),
                                              width: 3,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          item.quoteText,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                      if (item.noteText.trim().isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          item.noteText,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                          ),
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
              ],
            ),
    );
  }
}
