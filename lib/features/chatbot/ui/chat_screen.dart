import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_shapes.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import '../providers/api_key_providers.dart';
import '../providers/chat_providers.dart';
import '../providers/connection_providers.dart';
import 'widgets/api_key_dialog.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_input_bar.dart';

/// Layar Chatbot Diagnosa (F7) sesuai docs/design/chat_bot_ai_asisten_motor/
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.showBackButton = false,
  });

  final bool showBackButton;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Periksa koneksi saat layar dibuka; status awal "Memeriksa".
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(connectionStatusProvider.notifier).refresh();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatNotifierProvider);
    final connectionStatus = ref.watch(connectionStatusProvider);
    final apiKeyState = ref.watch(apiKeyProvider);
    final activeVehicle = ref.watch(selectedVehicleProvider);
    final vehicleDisplayName = activeVehicle?.displayName ?? 'Motor Matic';

    // Perbarui status koneksi setiap kali kirim pesan mulai/selesai,
    // supaya badge ikut berubah saat internet mati di tengah obrolan.
    ref.listen<ChatState>(chatNotifierProvider, (previous, next) {
      if (previous?.isLoading != next.isLoading) {
        ref.read(connectionStatusProvider.notifier).refresh();
      }
    });

    // Auto-scroll saat ada pesan baru atau loading
    ref.listen<ChatState>(chatNotifierProvider, (previous, next) {
      if (previous?.messages.length != next.messages.length ||
          previous?.isLoading != next.isLoading) {
        _scrollToBottom();
      }
    });

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        automaticallyImplyLeading: widget.showBackButton,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.primaryFixed,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Symbols.smart_toy,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'MotoAI',
                        style: AppTypography.headlineSm(),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: switch (connectionStatus) {
                            ConnectionStatus.online => AppColors.statusSafeBg,
                            ConnectionStatus.offline =>
                              AppColors.statusCriticalBg,
                            ConnectionStatus.checking =>
                              AppColors.surfaceContainerLow,
                          },
                          borderRadius: AppShapes.roundedFull,
                        ),
                        child: Text(
                          switch (connectionStatus) {
                            ConnectionStatus.online => 'Internet tersambung',
                            ConnectionStatus.offline => 'Internet terputus',
                            ConnectionStatus.checking => 'Memeriksa',
                          },
                          style: AppTypography.labelCaps(
                            color: switch (connectionStatus) {
                              ConnectionStatus.online =>
                                AppColors.statusSafeText,
                              ConnectionStatus.offline =>
                                AppColors.statusCriticalText,
                              ConnectionStatus.checking =>
                                AppColors.onSurfaceVariant,
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Spesialis $vehicleDisplayName',
                    style: AppTypography.bodySm(
                      color: AppColors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Symbols.key),
            tooltip: 'Atur kode akses AI',
            onPressed: () => ApiKeyDialog.show(context),
          ),
          if (chatState.messages.isNotEmpty)
            IconButton(
              icon: const Icon(Symbols.refresh),
              tooltip: 'Mulai Obrolan Baru',
              onPressed: chatState.isLoading
                  ? null
                  : () {
                      ref.read(chatNotifierProvider.notifier).clearHistory();
                    },
            ),
        ],
      ),
      body: Column(
        children: [
          // Banner motor aktif
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            color: AppColors.surfaceContainerLow,
            child: Row(
              children: [
                const Icon(
                  Symbols.two_wheeler,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Motor yang dibahas: $vehicleDisplayName - ${activeVehicle?.currentKm ?? 0} km',
                    style: AppTypography.labelMd(color: AppColors.onSurface),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // Pesan validasi jika ada
          if (chatState.validationError != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              color: AppColors.errorContainer,
              child: Row(
                children: [
                  const Icon(Symbols.error, size: 16, color: AppColors.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      chatState.validationError!,
                      style: AppTypography.bodySm(color: AppColors.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),

          // Daftar Pesan
          Expanded(
            child: apiKeyState.status == ApiKeyStatus.checking
                ? const Center(child: CircularProgressIndicator())
                : apiKeyState.status == ApiKeyStatus.missing
                    ? _buildMissingKeyState()
                    : chatState.messages.isEmpty
                        ? _buildEmptyState(vehicleDisplayName)
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                              horizontal: AppSpacing.xs,
                            ),
                            itemCount: chatState.messages.length +
                                (chatState.isLoading ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index < chatState.messages.length) {
                                return ChatBubble(
                                  message: chatState.messages[index],
                                );
                              }
                              // Indikator Loading / Mengetik
                              return _buildLoadingBubble();
                            },
                          ),
          ),

          // Input Bar Bawah (disembunyikan selama kunci belum siap)
          if (apiKeyState.status == ApiKeyStatus.ready)
            ChatInputBar(
              isLoading: chatState.isLoading,
              onSend: (text) {
                ref.read(chatNotifierProvider.notifier).sendMessage(text);
              },
            ),
        ],
      ),
    );
  }

  /// Tampilan saat pengguna belum mengatur kunci API di perangkat.
  Widget _buildMissingKeyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Symbols.key,
              size: 36,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Chat AI butuh kunci API',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Kode akses untuk memakai layanan AI. Pemakaian mengurangi batas gratis akun Groq Anda. Simpan kode ini dan jangan bagikan; kode hanya disimpan di HP ini.',
            style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            text: 'Atur Kunci API',
            icon: const Icon(Symbols.key, size: 20),
            onPressed: () => ApiKeyDialog.show(context),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Langkah: buka console.groq.com/keys, masuk ke akun Groq, pilih "Create API Key", salin kode, lalu kembali ke aplikasi dan tempel melalui "Atur Kunci API". Jangan bagikan kode ini.',
            style: AppTypography.bodySm(color: AppColors.outline),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Tampilan pengantar awal sebelum ada obrolan
  Widget _buildEmptyState(String vehicleDisplayName) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 24),
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Symbols.smart_toy,
              size: 40,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Selamat Datang di MotoAI!',
            style: AppTypography.headlineSm(),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Saya siap membantu mendiagnosis keluhan motor matic $vehicleDisplayName Anda.',
            style: AppTypography.bodyMd(color: AppColors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: AppShapes.roundedDefault,
              border: Border.all(color: AppColors.borderSlate),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Symbols.lightbulb,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Contoh Pertanyaan:',
                      style: AppTypography.labelMd(color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _buildExampleChip(
                  'Motor bergetar atau tersendat saat mulai berjalan (sering disebut gredek).',
                ),
                _buildExampleChip(
                  'Ada suara decit di area CVT saat motor melaju.',
                ),
                _buildExampleChip(
                  'Kapan motor perlu servis menyeluruh, termasuk pemeriksaan CVT dan rem?',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExampleChip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: InkWell(
        onTap: () {
          ref.read(chatNotifierProvider.notifier).sendMessage(text);
        },
        borderRadius: AppShapes.roundedSm,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: AppShapes.roundedSm,
          ),
          child: Row(
            children: [
              const Icon(
                Symbols.arrow_forward_ios,
                size: 12,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: AppTypography.bodySm(color: AppColors.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Bubble animasi indikator mengetik / menganalisis
  Widget _buildLoadingBubble() {
    return Container(
      margin: const EdgeInsets.symmetric(
        vertical: AppSpacing.xs,
        horizontal: AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(top: 2, right: AppSpacing.xs),
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Symbols.smart_toy,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLowest,
              borderRadius: AppShapes.roundedDefault,
              border: Border.all(color: AppColors.borderSlate),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'MotoAI sedang menganalisis...',
                  style: AppTypography.bodySm(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
