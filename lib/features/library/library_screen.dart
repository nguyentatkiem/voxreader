import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/models/collection_models.dart';
import '../../core/models/document_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/book_cover_art.dart';
import '../connectors/web_parser/share_intent_service.dart';
import '../reader/reader_screen.dart';
import '../voices/voice_manager_screen.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final ShareIntentService _shareIntentService = ShareIntentService();
  final TextEditingController _searchController = TextEditingController();

  bool _isImporting = false;
  bool _isGridView = true;
  String _selectedCategory = BookCategories.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _shareIntentService.listen(onUrlReceived: _importSharedUrl);
  }

  @override
  void dispose() {
    _shareIntentService.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _importSharedUrl(String url) async {
    if (!mounted || _isImporting) return;
    setState(() => _isImporting = true);
    try {
      final doc = await ref.read(libraryProvider.notifier).importWebUrl(url);
      if (mounted) _openReader(doc);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không tải được link chia sẻ: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _handleImportFile() async {
    setState(() => _isImporting = true);
    try {
      final doc = await ref.read(libraryProvider.notifier).importFile();
      if (doc != null && mounted) _openReader(doc);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể nhập file: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  Future<void> _showImportWebDialog() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.pureWhite,
        title: const Text('Đọc bài viết từ Web'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            hintText: 'https://vnexpress.net/...',
            labelText: 'Dán đường dẫn (URL)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Tải & Đọc'),
          ),
        ],
      ),
    );

    if (url == null || url.isEmpty) return;

    setState(() => _isImporting = true);
    try {
      final doc = await ref.read(libraryProvider.notifier).importWebUrl(url);
      if (mounted) _openReader(doc);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không tải được bài viết: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _showAddSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.pureWhite,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Thêm nguồn đọc mới',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.activeHighlightBg,
                  child: Icon(Icons.menu_book_rounded, color: AppTheme.primaryBlue),
                ),
                title: const Text(
                  'Nhập sách / tài liệu / ảnh OCR',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('EPUB, PDF (kể cả scan), TXT, JPG/PNG'),
                onTap: () {
                  Navigator.pop(ctx);
                  _handleImportFile();
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppTheme.activeHighlightBg,
                  child: Icon(Icons.language_rounded, color: AppTheme.primaryBlue),
                ),
                title: const Text(
                  'Nhập đường link bài báo Web',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Tự động lọc sạch quảng cáo & menu'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showImportWebDialog();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCategoryPicker(BookDocument doc) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.pureWhite,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chọn danh mục cho "${doc.title}"',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: BookCategories.defaults.map((cat) {
                  final selected = doc.category == cat;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    onSelected: (_) async {
                      await ref
                          .read(libraryProvider.notifier)
                          .updateCategory(doc.id, cat);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddToCollectionSheet(BookDocument doc) async {
    final collections = await AppDatabase.instance.getAllCollections();
    final currentIds = await AppDatabase.instance.getCollectionIdsForBook(doc.id);
    if (!mounted) return;

    final selectedIds = Set<String>.from(currentIds);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.pureWhite,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Thêm vào Bộ sưu tập',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (collections.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Chưa có bộ sưu tập nào. Hãy tạo ở tab Bộ sưu tập.'),
                  )
                else
                  ...collections.map((col) {
                    final checked = selectedIds.contains(col.id);
                    return CheckboxListTile(
                      value: checked,
                      activeColor: AppTheme.primaryBlue,
                      title: Text(
                        col.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${col.bookCount} cuốn sách'),
                      onChanged: (val) async {
                        if (val == true) {
                          selectedIds.add(col.id);
                          await ref
                              .read(collectionsProvider.notifier)
                              .addBook(col.id, doc.id);
                        } else {
                          selectedIds.remove(col.id);
                          await ref
                              .read(collectionsProvider.notifier)
                              .removeBook(col.id, doc.id);
                        }
                        setModalState(() {});
                      },
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openReader(BookDocument doc, {bool autoPlay = false}) async {
    await ref.read(readerAudioProvider.notifier).openDocument(doc);
    if (autoPlay) {
      await ref.read(readerAudioProvider.notifier).play();
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ReaderScreen()),
    );
    ref.read(libraryProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final libraryAsync = ref.watch(libraryProvider);
    final activeVoice = ref.watch(readerAudioProvider).activeVoice;
    final nanoDownload = ref.watch(vieNeuNanoDownloadProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                gradient: AppTheme.heroGradient,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(
                Icons.headphones_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            const Text('VoxReader'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _isGridView ? 'Xem dạng danh sách' : 'Xem dạng lưới bìa',
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
              color: AppTheme.primaryBlue,
            ),
            onPressed: () => setState(() => _isGridView = !_isGridView),
          ),
          IconButton(
            tooltip: 'Chọn giọng đọc',
            icon: const Icon(
              Icons.graphic_eq_rounded,
              color: AppTheme.primaryBlue,
            ),
            onPressed: () {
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
      body: Column(
        children: [
          if (_isImporting)
            const LinearProgressIndicator(
              color: AppTheme.primaryBlue,
              backgroundColor: AppTheme.activeHighlightBg,
            ),
          if (nanoDownload.isDownloading)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                color: AppTheme.activeHighlightBg,
                border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nanoDownload.statusText.isNotEmpty
                              ? nanoDownload.statusText
                              : 'Đang tự động tải 11 giọng Việt Offline...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                      ),
                      Text(
                        '${(nanoDownload.progress * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: nanoDownload.progress,
                      minHeight: 4,
                      backgroundColor: Colors.white,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: libraryAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Lỗi tải tủ sách: $err')),
              data: (allDocs) {
                final filteredDocs = allDocs.where((doc) {
                  final matchesCat =
                      _selectedCategory == BookCategories.all ||
                          doc.category == _selectedCategory;
                  final q = _searchQuery.toLowerCase();
                  final matchesQuery = q.isEmpty ||
                      doc.title.toLowerCase().contains(q) ||
                      doc.author.toLowerCase().contains(q);
                  return matchesCat && matchesQuery;
                }).toList();

                final heroBook = allDocs.isNotEmpty ? allDocs.first : null;
                final categories = [
                  BookCategories.all,
                  ...BookCategories.defaults,
                ];

                return RefreshIndicator(
                  onRefresh: () => ref.read(libraryProvider.notifier).refresh(),
                  child: CustomScrollView(
                    slivers: [
                      // --- HERO CONTINUE LISTENING CARD ---
                      if (heroBook != null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: _ContinueListeningHero(
                              book: heroBook,
                              voiceName: activeVoice.name,
                              onOpen: () => _openReader(heroBook),
                              onQuickPlay: () =>
                                  _openReader(heroBook, autoPlay: true),
                            ),
                          ),
                        ),

                      // --- SEARCH BAR ---
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) => setState(() => _searchQuery = v),
                            decoration: InputDecoration(
                              hintText: 'Tìm tên sách, tác giả...',
                              hintStyle: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 14,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: AppTheme.primaryBlue,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: AppTheme.pureWhite,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide:
                                    const BorderSide(color: AppTheme.cardBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppTheme.primaryBlue,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // --- CATEGORY FILTER CHIPS ---
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 46,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: categories.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, idx) {
                              final cat = categories[idx];
                              final selected = _selectedCategory == cat;
                              return ChoiceChip(
                                label: Text(cat),
                                selected: selected,
                                showCheckmark: false,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : AppTheme.textPrimary,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                                onSelected: (_) =>
                                    setState(() => _selectedCategory = cat),
                              );
                            },
                          ),
                        ),
                      ),

                      // --- SECTION HEADER ---
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedCategory == BookCategories.all
                                    ? 'Tất cả sách (${filteredDocs.length})'
                                    : '$_selectedCategory (${filteredDocs.length})',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // --- EMPTY STATE OR GRID / LIST ---
                      if (filteredDocs.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyStateIllustration(
                            title: 'Chưa có sách trong danh mục này',
                            subtitle:
                                'Bấm nút "+ Thêm sách" để nhập file EPUB, PDF, TXT, ảnh OCR hoặc dán đường link bài báo Web.',
                            action: FilledButton.icon(
                              onPressed: _showAddSourceSheet,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Thêm sách ngay'),
                            ),
                          ),
                        )
                      else if (_isGridView)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: 0.70,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final doc = filteredDocs[index];
                                return _BookGridCard(
                                  doc: doc,
                                  onTap: () => _openReader(doc),
                                  onCategory: () => _showCategoryPicker(doc),
                                  onCollection: () =>
                                      _showAddToCollectionSheet(doc),
                                  onDelete: () => ref
                                      .read(libraryProvider.notifier)
                                      .deleteDocument(doc.id),
                                );
                              },
                              childCount: filteredDocs.length,
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                          sliver: SliverList.separated(
                            itemCount: filteredDocs.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final doc = filteredDocs[index];
                              return _BookListCard(
                                doc: doc,
                                onTap: () => _openReader(doc),
                                onCategory: () => _showCategoryPicker(doc),
                                onCollection: () =>
                                    _showAddToCollectionSheet(doc),
                                onDelete: () => ref
                                    .read(libraryProvider.notifier)
                                    .deleteDocument(doc.id),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isImporting ? null : _showAddSourceSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Thêm sách',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _ContinueListeningHero extends StatelessWidget {
  final BookDocument book;
  final String voiceName;
  final VoidCallback onOpen;
  final VoidCallback onQuickPlay;

  const _ContinueListeningHero({
    required this.book,
    required this.voiceName,
    required this.onOpen,
    required this.onQuickPlay,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (book.progressPercent * 100).round();

    return Container(
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'TIẾP TỤC NGHE',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.graphic_eq_rounded,
                    color: Colors.white.withValues(alpha: 0.9),
                    size: 16,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      voiceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 58,
                    height: 78,
                    child: BookCoverArt(
                      seed: book.id,
                      badgeText: book.sourceType.label,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${book.author} • ${book.category}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onQuickPlay,
                      child: const Padding(
                        padding: EdgeInsets.all(13),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: AppTheme.primaryBlue,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: book.progressPercent,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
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

class _BookGridCard extends StatelessWidget {
  final BookDocument doc;
  final VoidCallback onTap;
  final VoidCallback onCategory;
  final VoidCallback onCollection;
  final VoidCallback onDelete;

  const _BookGridCard({
    required this.doc,
    required this.onTap,
    required this.onCategory,
    required this.onCollection,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (doc.progressPercent * 100).round();

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.pureWhite,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Illustrated Blue-White Book Cover
            Expanded(
              flex: 5,
              child: BookCoverArt(
                seed: doc.id,
                badgeText: doc.sourceType.label,
                title: doc.title,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(17),
                ),
                topRightAction: SizedBox(
                  width: 28,
                  height: 28,
                  child: PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    icon: const Icon(
                      Icons.more_vert_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    onSelected: (v) {
                      if (v == 'category') onCategory();
                      if (v == 'collection') onCollection();
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'category',
                        child: Text('Đổi danh mục sách'),
                      ),
                      PopupMenuItem(
                        value: 'collection',
                        child: Text('Thêm vào Bộ sưu tập'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Xóa khỏi tủ sách'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Metadata footer
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    doc.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.primaryBlue,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: doc.progressPercent,
                            minHeight: 4,
                            backgroundColor: AppTheme.activeHighlightBg,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$percent%',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookListCard extends StatelessWidget {
  final BookDocument doc;
  final VoidCallback onTap;
  final VoidCallback onCategory;
  final VoidCallback onCollection;
  final VoidCallback onDelete;

  const _BookListCard({
    required this.doc,
    required this.onTap,
    required this.onCategory,
    required this.onCollection,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (doc.progressPercent * 100).round();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 50,
                height: 68,
                child: BookCoverArt(
                  seed: doc.id,
                  badgeText: doc.sourceType.label,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${doc.author} • ${doc.category}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: doc.progressPercent,
                              minHeight: 5,
                              backgroundColor: AppTheme.activeHighlightBg,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$percent%',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'category') onCategory();
                  if (v == 'collection') onCollection();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'category',
                    child: Text('Đổi danh mục sách'),
                  ),
                  PopupMenuItem(
                    value: 'collection',
                    child: Text('Thêm vào Bộ sưu tập'),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Xóa khỏi tủ sách'),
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
