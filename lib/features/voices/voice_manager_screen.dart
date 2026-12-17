import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/tts/voice_pack.dart';

class VoiceManagerScreen extends ConsumerStatefulWidget {
  const VoiceManagerScreen({super.key});

  @override
  ConsumerState<VoiceManagerScreen> createState() => _VoiceManagerScreenState();
}

class _VoiceManagerScreenState extends ConsumerState<VoiceManagerScreen> {
  final TextEditingController _serverUrlController = TextEditingController();
  final Map<String, bool> _installedMap = {};
  final Map<String, double> _downloadProgress = {};
  final Map<String, String> _downloadStatus = {};

  List<VoicePack> _vieNeuVoices = [];
  bool _loadingVieNeu = true;
  String? _vieNeuError;
  bool _loadingOffline = true;

  @override
  void initState() {
    super.initState();
    _initAll();
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _initAll() async {
    final vieNeu = ref.read(vieNeuTtsEngineProvider);
    _serverUrlController.text = await vieNeu.getServerUrl();
    await Future.wait([
      _refreshVieNeuVoices(),
      _refreshInstallStatus(),
    ]);
  }

  Future<void> _refreshVieNeuVoices() async {
    setState(() {
      _loadingVieNeu = true;
      _vieNeuError = null;
    });
    final vieNeu = ref.read(vieNeuTtsEngineProvider);
    final url = _serverUrlController.text.trim();
    await vieNeu.setServerUrl(url);

    try {
      final voices = await vieNeu.fetchVoices(url);
      if (mounted) {
        setState(() {
          _vieNeuVoices = voices;
          _loadingVieNeu = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _vieNeuVoices = [];
          _loadingVieNeu = false;
          _vieNeuError =
              'Chưa kết nối được VieNeu Server ($url). Hãy chắc chắn iPhone & Mac chung Wi-Fi.';
        });
      }
    }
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
      await ref.read(readerAudioProvider.notifier).setActiveVoice(pack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã tải và chọn giọng: ${pack.name}')),
        );
      }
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
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho Giọng Đọc'),
        actions: [
          IconButton(
            tooltip: 'Tải lại danh sách VieNeu',
            icon: const Icon(Icons.refresh),
            onPressed: _refreshVieNeuVoices,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- SECTION 1: VIENEU-TTS V3 TURBO (MAC SERVER) ---
          Row(
            children: [
              Icon(Icons.auto_awesome, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'VieNeu-TTS v3 Turbo (Giọng hay trên Mac)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (!_loadingVieNeu && _vieNeuVoices.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_vieNeuVoices.length} giọng',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _serverUrlController,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: 'Địa chỉ VieNeu Server',
                    hintText: 'http://192.168.0.177:8000',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _loadingVieNeu ? null : _refreshVieNeuVoices,
                child: const Text('Kết nối'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loadingVieNeu)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_vieNeuError != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _vieNeuError!,
                style: TextStyle(fontSize: 13, color: colorScheme.error),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _vieNeuVoices.map((pack) {
                final isActive = activeVoice.id == pack.id;
                return ChoiceChip(
                  avatar: Icon(
                    isActive ? Icons.check_circle : Icons.record_voice_over,
                    size: 16,
                  ),
                  label: Text(pack.remoteVoiceName ?? pack.name),
                  selected: isActive,
                  onSelected: (_) => _selectVoice(pack),
                );
              }).toList(),
            ),

          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 12),

          // --- SECTION 2: OFFLINE ON-DEVICE VOICES ---
          const Text(
            'Giọng Offline ngay trên iPhone (không cần Wi-Fi)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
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
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isActive
                          ? colorScheme.primary
                          : colorScheme.outlineVariant,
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
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    pack.description,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colorScheme.onSurfaceVariant,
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
