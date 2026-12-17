import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/tts/voice_pack.dart';

class VoiceManagerScreen extends ConsumerStatefulWidget {
  const VoiceManagerScreen({super.key});

  @override
  ConsumerState<VoiceManagerScreen> createState() => _VoiceManagerScreenState();
}

class _VoiceManagerScreenState extends ConsumerState<VoiceManagerScreen> {
  final Map<String, bool> _installedMap = {};
  final Map<String, double> _downloadProgress = {};
  final Map<String, String> _downloadStatus = {};
  bool _loadingOffline = true;

  @override
  void initState() {
    super.initState();
    _refreshInstallStatus();
  }

  Future<void> _refreshInstallStatus() async {
    final manager = ref.read(voicePackManagerProvider);
    final result = <String, bool>{};
    for (final pack in VoiceCatalog.all) {
      result[pack.id] = await manager.isInstalled(pack);
    }
    if (mounted) {
      setState(() {
        _installedMap
          ..clear()
          ..addAll(result);
        _loadingOffline = false;
      });
    }
  }

  Future<void> _downloadVoice(VoicePack pack) async {
    final manager = ref.read(voicePackManagerProvider);
    setState(() {
      _downloadProgress[pack.id] = 0.01;
      _downloadStatus[pack.id] = 'Đang bắt đầu...';
    });

    try {
      await manager.downloadVoicePack(
        pack,
        onProgress: (progress, status) {
          if (mounted) {
            setState(() {
              _downloadProgress[pack.id] = progress;
              _downloadStatus[pack.id] = status;
            });
          }
        },
      );
      await _refreshInstallStatus();
      await _selectVoice(pack);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi tải giọng đọc: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _downloadProgress.remove(pack.id);
          _downloadStatus.remove(pack.id);
        });
      }
    }
  }

  Future<void> _deleteVoice(VoicePack pack) async {
    await ref.read(voicePackManagerProvider).deleteVoicePack(pack);
    await _refreshInstallStatus();
    if (ref.read(readerAudioProvider).activeVoice.id == pack.id) {
      await ref
          .read(readerAudioProvider.notifier)
          .setActiveVoice(VoiceCatalog.all.first);
    }
  }

  Future<void> _selectVoice(VoicePack pack) async {
    await ref.read(readerAudioProvider.notifier).setActiveVoice(pack);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Đã đổi sang giọng: ${pack.name}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeVoice = ref.watch(readerAudioProvider).activeVoice;
    final nanoState = ref.watch(vieNeuNanoDownloadProvider);
    final nanoNotifier = ref.read(vieNeuNanoDownloadProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho Giọng Đọc Offline'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          // --- SECTION 1: VIENEU-TTS V3 NANO (100% OFFLINE AUTO-DOWNLOAD) ---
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
                        'OFFLINE 100% TRÊN ĐIỆN THOẠI',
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
                      IconButton(
                        tooltip: 'Xóa model để giải phóng ~269 MB',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                        ),
                        onPressed: nanoNotifier.deleteModel,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'VieNeu AI — 11 Giọng Tiếng Việt',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tự động tải 1 lần khi mở app, sau đó đọc hoàn toàn offline không cần Internet.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                if (nanoState.isLoading)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (nanoState.isDownloading) ...[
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
                ] else if (!nanoState.isInstalled) ...[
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
                        'Tải lại gói 11 giọng VieNeu (~269 MB)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ] else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: nanoState.voices.map((pack) {
                      final isActive = activeVoice.id == pack.id;
                      return ChoiceChip(
                        avatar: Icon(
                          isActive
                              ? Icons.check_circle
                              : Icons.record_voice_over_rounded,
                          size: 16,
                          color:
                              isActive ? Colors.white : AppTheme.primaryBlue,
                        ),
                        label: Text(pack.remoteVoiceName ?? pack.name),
                        selected: isActive,
                        selectedColor: AppTheme.deepNavy,
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: isActive ? Colors.white : AppTheme.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        onSelected: (_) => _selectVoice(pack),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // --- SECTION 2: OTHER OFFLINE VOICES (OS + PIPER + KOKORO) ---
          const Text(
            'Giọng Offline bổ sung (Piper & Kokoro)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          if (_loadingOffline)
            const Center(child: CircularProgressIndicator())
          else
            ...VoiceCatalog.all.map((pack) {
              final isInstalled = _installedMap[pack.id] ?? false;
              final isActive = activeVoice.id == pack.id;
              final progress = _downloadProgress[pack.id];
              final statusText = _downloadStatus[pack.id];

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isActive
                          ? AppTheme.primaryBlue
                          : AppTheme.cardBorder,
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pack.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    pack.description,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (progress != null)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            else if (isInstalled)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (!pack.isBuiltIn)
                                    IconButton(
                                      tooltip: 'Xóa gói giọng',
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () => _deleteVoice(pack),
                                    ),
                                  FilledButton.tonal(
                                    onPressed: isActive
                                        ? null
                                        : () => _selectVoice(pack),
                                    child: Text(isActive ? 'Đang dùng' : 'Chọn'),
                                  ),
                                ],
                              )
                            else
                              FilledButton.icon(
                                onPressed: () => _downloadVoice(pack),
                                icon: const Icon(Icons.download, size: 18),
                                label: Text('${pack.sizeMb} MB'),
                              ),
                          ],
                        ),
                        if (progress != null) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(value: progress),
                          const SizedBox(height: 4),
                          Text(
                            statusText ?? '',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
