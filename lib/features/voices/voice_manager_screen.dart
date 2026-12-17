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
  final TextEditingController _serverUrlController = TextEditingController();
  final Map<String, bool> _installedMap = {};
  final Map<String, double> _downloadProgress = {};
  final Map<String, String> _downloadStatus = {};

  // VieNeu v3 Nano (100% Offline On-Device, 11 voices)
  List<VoicePack> _nanoVoices = [];
  bool _nanoInstalled = false;
  bool _loadingNano = true;
  double? _nanoDownloadProgress;
  String? _nanoDownloadStatus;

  // VieNeu v3 Turbo (Optional Mac LAN Server, 25 voices)
  List<VoicePack> _vieNeuVoices = [];
  bool _loadingVieNeu = false;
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
      _refreshNanoStatus(),
      _refreshInstallStatus(),
      _refreshVieNeuVoices(),
    ]);
  }

  Future<void> _refreshNanoStatus() async {
    final nano = ref.read(vieNeuNanoEngineProvider);
    final installed = await nano.isModelInstalled();
    final voices = await nano.loadPresetVoicePacks();
    if (mounted) {
      setState(() {
        _nanoInstalled = installed;
        _nanoVoices = voices;
        _loadingNano = false;
      });
    }
  }

  Future<void> _downloadNanoModel() async {
    final nano = ref.read(vieNeuNanoEngineProvider);
    setState(() {
      _nanoDownloadProgress = 0.01;
      _nanoDownloadStatus = 'Đang kết nối HuggingFace...';
    });

    try {
      await nano.downloadModel(
        onProgress: (progress, status) {
          if (mounted) {
            setState(() {
              _nanoDownloadProgress = progress;
              _nanoDownloadStatus = status;
            });
          }
        },
      );
      await _refreshNanoStatus();
      if (_nanoVoices.isNotEmpty) {
        final defaultVoice = _nanoVoices.firstWhere(
          (v) => v.remoteVoiceName == 'Mai Anh',
          orElse: () => _nanoVoices.first,
        );
        await _selectVoice(defaultVoice);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi tải VieNeu Nano: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _nanoDownloadProgress = null;
          _nanoDownloadStatus = null;
        });
      }
    }
  }

  Future<void> _deleteNanoModel() async {
    await ref.read(vieNeuNanoEngineProvider).deleteModel();
    await _refreshNanoStatus();
    if (ref.read(readerAudioProvider).activeVoice.isVieNeuNano) {
      await ref
          .read(readerAudioProvider.notifier)
          .setActiveVoice(VoiceCatalog.all.first);
    }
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
          _vieNeuError = 'Chưa kết nối máy chủ LAN ($url).';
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho Giọng Đọc AI'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          // --- SECTION 1: VIENEU-TTS V3 NANO (100% OFFLINE ON-DEVICE) ---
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
                    if (_nanoInstalled)
                      IconButton(
                        tooltip: 'Xóa model để giải phóng ~269 MB',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                        ),
                        onPressed: _deleteNanoModel,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'VieNeu-TTS v3 Nano (11 Giọng Việt AI)',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tải 1 lần (~269 MB) dùng mãi mãi không cần mạng hay máy chủ. Chạy trực tiếp trên chip điện thoại.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                if (_loadingNano)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (_nanoDownloadProgress != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: _nanoDownloadProgress,
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.25),
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _nanoDownloadStatus ?? 'Đang tải...',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ] else if (!_nanoInstalled)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.primaryBlue,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: _downloadNanoModel,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text(
                        'Tải gói 11 giọng VieNeu Offline (~269 MB)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _nanoVoices.map((pack) {
                      final isActive = activeVoice.id == pack.id;
                      return ChoiceChip(
                        avatar: Icon(
                          isActive
                              ? Icons.check_circle
                              : Icons.record_voice_over_rounded,
                          size: 16,
                          color: isActive
                              ? Colors.white
                              : AppTheme.primaryBlue,
                        ),
                        label: Text(pack.remoteVoiceName ?? pack.name),
                        selected: isActive,
                        selectedColor: AppTheme.deepNavy,
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: isActive
                              ? Colors.white
                              : AppTheme.textPrimary,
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
            'Giọng Offline gọn nhẹ khác (Piper & Kokoro)',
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

          const SizedBox(height: 12),

          // --- SECTION 3: OPTIONAL VIENEU LAN SERVER (ADVANCED) ---
          Card(
            child: ExpansionTile(
              leading: const Icon(
                Icons.lan_outlined,
                color: AppTheme.primaryBlue,
              ),
              title: const Text(
                'VieNeu-TTS v3 Turbo Server (Tuỳ chọn Wi-Fi)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                _vieNeuVoices.isNotEmpty
                    ? 'Đã kết nối (${_vieNeuVoices.length} giọng 48 kHz)'
                    : 'Kết nối máy chủ VieNeu riêng trên máy tính',
                style: const TextStyle(fontSize: 12),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _serverUrlController,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Địa chỉ Server',
                          isDense: true,
                          border: OutlineInputBorder(),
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
                const SizedBox(height: 10),
                if (_loadingVieNeu)
                  const Center(child: CircularProgressIndicator())
                else if (_vieNeuError != null)
                  Text(
                    _vieNeuError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _vieNeuVoices.map((pack) {
                      final isActive = activeVoice.id == pack.id;
                      return ChoiceChip(
                        label: Text(pack.remoteVoiceName ?? pack.name),
                        selected: isActive,
                        onSelected: (_) => _selectVoice(pack),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
