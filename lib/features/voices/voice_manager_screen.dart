import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tts/voice_pack.dart';

class VoiceManagerScreen extends ConsumerWidget {
  const VoiceManagerScreen({super.key});

  Future<void> _selectVoice(
    BuildContext context,
    WidgetRef ref,
    VoicePack pack,
  ) async {
    await ref.read(readerAudioProvider.notifier).setActiveVoice(pack);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Đã chọn giọng đọc: ${pack.voiceName}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeVoice = ref.watch(readerAudioProvider).activeVoice;
    final nanoState = ref.watch(vieNeuNanoDownloadProvider);
    final nanoNotifier = ref.read(vieNeuNanoDownloadProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giọng đọc VieNeu AI'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          // --- HERO STATUS CARD ---
          Container(
            decoration: BoxDecoration(
              gradient: AppTheme.heroGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.22),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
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
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'VIENEU AI • 100% OFFLINE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (nanoState.isInstalled)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Đã sẵn sàng',
                          style: TextStyle(
                            color: AppTheme.primaryBlue,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Đang dùng: ${activeVoice.voiceName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '11 giọng đọc tiếng Việt AI tự nhiên chạy trực tiếp trên điện thoại, không cần kết nối mạng.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                if (nanoState.isDownloading) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: nanoState.progress,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${nanoState.statusText} (${(nanoState.progress * 100).round()}%)',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ] else if (!nanoState.isInstalled && !nanoState.isLoading) ...[
                  const SizedBox(height: 14),
                  if (nanoState.errorMessage != null) ...[
                    Text(
                      nanoState.errorMessage!,
                      style: const TextStyle(
                        color: Color(0xFFFFE082),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.primaryBlue,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: nanoNotifier.downloadModel,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text(
                        'Tải gói 11 giọng VieNeu (~269 MB)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Danh sách giọng VieNeu (${nanoState.voices.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              if (nanoState.isInstalled)
                TextButton.icon(
                  onPressed: nanoNotifier.deleteModel,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Xóa dữ liệu'),
                ),
            ],
          ),
          const SizedBox(height: 10),

          if (nanoState.isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            ...nanoState.voices.map((pack) {
              final isActive = activeVoice.id == pack.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppTheme.activeHighlightBg
                        : AppTheme.pureWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isActive
                          ? AppTheme.primaryBlue
                          : AppTheme.cardBorder,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: isActive
                            ? AppTheme.heroGradient
                            : AppTheme.bookCoverGradient(pack.voiceName),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.record_voice_over_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    title: Text(
                      pack.voiceName,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      pack.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    trailing: isActive
                        ? const Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.primaryBlue,
                            size: 26,
                          )
                        : FilledButton.tonal(
                            onPressed: nanoState.isInstalled
                                ? () => _selectVoice(context, ref, pack)
                                : null,
                            child: const Text('Chọn'),
                          ),
                    onTap: nanoState.isInstalled
                        ? () => _selectVoice(context, ref, pack)
                        : null,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
