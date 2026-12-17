import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/models/collection_models.dart';
import '../../core/models/document_models.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/book_cover_art.dart';
import '../reader/reader_screen.dart';

IconData collectionIconFromName(String name) {
  switch (name) {
    case 'favorite':
      return Icons.favorite_rounded;
    case 'bedtime':
      return Icons.bedtime_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'work':
      return Icons.work_rounded;
    case 'headphones':
      return Icons.headphones_rounded;
    case 'star':
      return Icons.star_rounded;
    default:
      return Icons.collections_bookmark_rounded;
  }
}

class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  Future<void> _showCreateCollectionDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    var selectedIcon = 'folder';
    var selectedColor = 0xFF1565C0;

    const iconOptions = [
      'folder',
      'favorite',
      'bedtime',
      'school',
      'work',
      'headphones',
      'star',
    ];
    const colorOptions = [
      0xFF1565C0,
      0xFF0277BD,
      0xFF1E88E5,
      0xFF00838F,
      0xFF283593,
      0xFF0D47A1,
    ];

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: AppTheme.pureWhite,
          title: const Text(
            'Tạo Bộ sưu tập mới',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Tên bộ sưu tập',
                    hintText: 'VD: Sách kinh doanh hay',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Mô tả ngắn (tuỳ chọn)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Biểu tượng:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: iconOptions.map((ic) {
                    final selected = selectedIcon == ic;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setModalState(() => selectedIcon = ic),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppTheme.activeHighlightBg
                              : AppTheme.softIceBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? AppTheme.primaryBlue
                                : AppTheme.cardBorder,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Icon(
                          collectionIconFromName(ic),
                          size: 20,
                          color: selected
                              ? AppTheme.primaryBlue
                              : AppTheme.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Tông màu xanh:',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: colorOptions.map((hex) {
                    final selected = selectedColor == hex;
                    return GestureDetector(
                      onTap: () => setModalState(() => selectedColor = hex),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? Colors.black87 : Colors.white,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (nameController.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Tạo mới'),
            ),
          ],
        ),
      ),
    );

    if (created == true && nameController.text.trim().isNotEmpty) {
      await ref.read(collectionsProvider.notifier).createCollection(
            name: nameController.text.trim(),
            description: descController.text.trim(),
            iconName: selectedIcon,
            colorArgb: selectedColor,
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collectionsAsync = ref.watch(collectionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bộ sưu tập'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _showCreateCollectionDialog(context, ref),
              icon: const Icon(Icons.create_new_folder_outlined, size: 18),
              label: const Text('Tạo mới'),
            ),
          ),
        ],
      ),
      body: collectionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Lỗi tải bộ sưu tập: $err')),
        data: (collections) {
          if (collections.isEmpty) {
            return EmptyStateIllustration(
              title: 'Chưa có bộ sưu tập nào',
              subtitle:
                  'Tạo bộ sưu tập để gom các cuốn sách yêu thích theo chủ đề riêng của bạn.',
              action: FilledButton.icon(
                onPressed: () => _showCreateCollectionDialog(context, ref),
                icon: const Icon(Icons.add),
                label: const Text('Tạo Bộ sưu tập'),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.read(collectionsProvider.notifier).refresh(),
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                childAspectRatio: 0.80,
              ),
              itemCount: collections.length,
              itemBuilder: (context, index) {
                final col = collections[index];
                final accent = Color(col.colorArgb);
                return Container(
                  decoration: BoxDecoration(
                    color: AppTheme.pureWhite,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.cardBorder),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryBlue.withValues(alpha: 0.07),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              CollectionDetailScreen(collection: col),
                        ),
                      );
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Illustrated Blue header banner
                        SizedBox(
                          height: 92,
                          width: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              BookCoverArt(
                                seed: col.id,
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
                                    onSelected: (val) {
                                      if (val == 'delete') {
                                        ref
                                            .read(collectionsProvider.notifier)
                                            .deleteCollection(col.id);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Xóa bộ sưu tập'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 12,
                                bottom: 10,
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.94),
                                    borderRadius: BorderRadius.circular(11),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Colors.black26,
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    collectionIconFromName(col.iconName),
                                    color: accent,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  col.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (col.description.isNotEmpty)
                                  Text(
                                    col.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.activeHighlightBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '${col.bookCount} cuốn sách',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class CollectionDetailScreen extends ConsumerStatefulWidget {
  final BookCollection collection;

  const CollectionDetailScreen({super.key, required this.collection});

  @override
  ConsumerState<CollectionDetailScreen> createState() =>
      _CollectionDetailScreenState();
}

class _CollectionDetailScreenState
    extends ConsumerState<CollectionDetailScreen> {
  List<BookDocument> _books = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBooks();
  }

  Future<void> _loadBooks() async {
    final books =
        await AppDatabase.instance.getBooksInCollection(widget.collection.id);
    if (mounted) {
      setState(() {
        _books = books;
        _loading = false;
      });
    }
  }

  Future<void> _openBook(BookDocument doc) async {
    await ref.read(readerAudioProvider.notifier).openDocument(doc);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ReaderScreen()),
    );
    await _loadBooks();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.collection.name),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _books.isEmpty
              ? const EmptyStateIllustration(
                  title: 'Bộ sưu tập đang trống',
                  subtitle:
                      'Bấm nút ⋮ trên một cuốn sách ở Tủ sách rồi chọn "Thêm vào Bộ sưu tập" để gom sách vào đây.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _books.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, idx) {
                    final doc = _books[idx];
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        leading: SizedBox(
                          width: 46,
                          height: 60,
                          child: BookCoverArt(
                            seed: doc.id,
                            badgeText: doc.sourceType.label,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        title: Text(
                          doc.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${doc.category} • ${doc.author}'),
                        trailing: IconButton(
                          tooltip: 'Gỡ khỏi bộ sưu tập',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: () async {
                            await ref
                                .read(collectionsProvider.notifier)
                                .removeBook(widget.collection.id, doc.id);
                            await _loadBooks();
                          },
                        ),
                        onTap: () => _openBook(doc),
                      ),
                    );
                  },
                ),
    );
  }
}
