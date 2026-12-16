import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/chat_prompt_builder.dart';
import '../../../core/vehicle_components.dart';
import '../../auth/providers/auth_providers.dart';
import '../../vehicles/data/models/vehicle_component_model.dart';
import '../../vehicles/providers/vehicle_providers.dart';
import '../data/chat_repository.dart';
import '../data/models/chat_message_model.dart';
import 'api_key_providers.dart';

/// Provider instance repository chatbot (default menggunakan Groq API).
///
/// Kunci diambil dari pengaturan pengguna di perangkat; berubah saat kunci
/// disimpan atau dihapus sehingga repository ikut dibuat ulang.
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final key = ref.watch(apiKeyProvider.select((state) => state.key)) ?? '';
  return GroqChatRepository(apiKey: key);
});

/// State untuk sesi obrolan chatbot
class ChatState {
  const ChatState({
    this.messages = const [],
    this.isLoading = false,
    this.validationError,
  });

  final List<ChatMessage> messages;
  final bool isLoading;
  final String? validationError;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isLoading,
    String? validationError,
    bool clearValidationError = false,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      validationError: clearValidationError
          ? null
          : (validationError ?? this.validationError),
    );
  }
}

/// Notifier pengelola riwayat pesan sesi memori chatbot (F7)
class ChatNotifier extends Notifier<ChatState> {
  int _sessionToken = 0;

  @override
  ChatState build() {
    _sessionToken++;
    ref.watch(authStateProvider);
    return const ChatState();
  }

  /// Membersihkan riwayat chat sesi ini
  void clearHistory() {
    _sessionToken++;
    state = const ChatState();
  }

  /// Mengirim pertanyaan pengguna ke AI
  Future<void> sendMessage(String text) async {
    if (state.isLoading) return;
    final validation = ChatPromptBuilder.validateUserMessage(text);
    if (validation != null) {
      state = state.copyWith(validationError: validation);
      return;
    }

    final trimmedText = text.trim();
    final userMessageId = DateTime.now().millisecondsSinceEpoch.toString();
    final sessionToken = _sessionToken;

    final userMessage = ChatMessage(
      id: userMessageId,
      text: trimmedText,
      isUser: true,
      timestamp: DateTime.now(),
      status: ChatMessageStatus.sent,
    );

    // Tambahkan pesan user ke antrian chat
    state = state.copyWith(
      messages: [...state.messages, userMessage],
      isLoading: true,
      clearValidationError: true,
    );

    try {
      // Dapatkan konteks motor aktif saat ini
      final activeVehicle = ref.read(selectedVehicleProvider);
      final vehicleName = activeVehicle?.name ?? 'Motor Saya';
      final brand = activeVehicle?.brand ?? 'Motor';
      final model = activeVehicle?.model ?? 'Matic';
      final currentKm = activeVehicle?.currentKm ?? 0;

      // Dapatkan data komponen motor aktif bila ada
      List<ComponentContextSummary> componentSummaries = [];
      if (activeVehicle != null) {
        final components = await _loadComponents(activeVehicle.id);
        if (sessionToken != _sessionToken) return;

        componentSummaries = ComponentType.values.map((type) {
          final comp = components.where((c) => c.type == type).firstOrNull;
          return ComponentContextSummary.fromKm(
            type: type,
            intervalKm: comp?.intervalKm ?? DefaultIntervals.forType(type),
            lastServiceKm: comp?.lastServiceKm,
            currentKm: currentKm,
          );
        }).toList();
      }

      final systemInstruction = ChatPromptBuilder.buildSystemInstruction(
        vehicleName: vehicleName,
        brand: brand,
        model: model,
        currentKm: currentKm,
        components: componentSummaries,
      );

      // Siapkan riwayat obrolan sesi ini; pemangkasan 10 pesan dilakukan repository.
      final history = state.messages
          .where((m) => m.id != userMessageId && m.status == ChatMessageStatus.sent)
          .map((m) => (role: m.isUser ? 'user' : 'assistant', text: m.text))
          .toList();

      final chatRepo = ref.read(chatRepositoryProvider);
      final responseText = await chatRepo.sendMessage(
        systemInstruction: systemInstruction,
        history: history,
        userMessage: trimmedText,
      );
      if (sessionToken != _sessionToken) return;

      final aiMessage = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        text: ChatPromptBuilder.cleanResponseText(responseText),
        isUser: false,
        timestamp: DateTime.now(),
        status: ChatMessageStatus.sent,
      );

      state = state.copyWith(
        messages: [...state.messages, aiMessage],
        isLoading: false,
      );
    } on ChatException catch (e) {
      if (sessionToken != _sessionToken) return;
      final errorMessage = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        text: e.userFriendlyMessage,
        isUser: false,
        timestamp: DateTime.now(),
        status: ChatMessageStatus.error,
      );

      state = state.copyWith(
        messages: [...state.messages, errorMessage],
        isLoading: false,
      );
    } catch (_) {
      if (sessionToken != _sessionToken) return;
      final errorMessage = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        text:
            'Terjadi kendala saat menghubungi asisten MotoAI. Silakan periksa koneksi internet Anda dan coba lagi.',
        isUser: false,
        timestamp: DateTime.now(),
        status: ChatMessageStatus.error,
      );

      state = state.copyWith(
        messages: [...state.messages, errorMessage],
        isLoading: false,
      );
    }
  }

  Future<List<VehicleComponent>> _loadComponents(String vehicleId) async {
    final provider = vehicleComponentsStreamProvider(vehicleId);
    final subscription = ref.listen(provider, (_, _) {});
    try {
      return await ref.read(provider.future);
    } finally {
      subscription.close();
    }
  }
}

/// Provider state obrolan chatbot
final chatNotifierProvider =
    NotifierProvider<ChatNotifier, ChatState>(ChatNotifier.new);
