import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

import '../../../core/chat_prompt_builder.dart';

/// Abstrak repository untuk komunikasi dengan asisten AI
abstract class ChatRepository {
  /// Mengirim pesan dan konteks motor ke server perantara MotoAI.
  Future<String> sendMessage({
    required String vehicleName,
    required String brand,
    required String model,
    required int currentKm,
    required List<ComponentContextSummary> components,
    required List<({String role, String text})> history,
    required String userMessage,
  });
}

/// Implementasi ChatRepository lewat server perantara (Cloudflare Worker).
///
/// Kunci Groq hanya ada di server; aplikasi cukup tahu alamat perantaranya.
class GroqChatRepository implements ChatRepository {
  GroqChatRepository({
    this.endpoint = const String.fromEnvironment('CHAT_PROXY_URL'),
    this.httpClient,
  });

  final String endpoint;
  final HttpClient? httpClient;

  /// Batas waktu total satu permintaan; mencegah spinner berputar tanpa akhir
  /// saat Wi-Fi tersambung tetapi tidak ada internet.
  static const Duration _requestTimeout = Duration(seconds: 60);

  @override
  Future<String> sendMessage({
    required String vehicleName,
    required String brand,
    required String model,
    required int currentKm,
    required List<ComponentContextSummary> components,
    required List<({String role, String text})> history,
    required String userMessage,
  }) async {
    final cleanEndpoint = endpoint.trim();
    if (cleanEndpoint.isEmpty) {
      throw const ChatException(
        'Layanan MotoAI belum siap. Coba lagi nanti.',
      );
    }

    // Pangkas sekali di sini; batas 10 pesan total termasuk pesan baru.
    final conversation = <({String role, String text})>[
      ...history,
      (role: 'user', text: userMessage),
    ];
    final trimmedConversation = ChatPromptBuilder.trimHistory(conversation);

    final requestBody = jsonEncode({
      'messages': trimmedConversation
          .map((h) => {'role': h.role, 'content': h.text})
          .toList(),
      'vehicle': {
        'name': vehicleName,
        'brand': brand,
        'model': model,
        'currentKm': currentKm,
      },
      'components': components
          .map((c) => {
                'type': c.type,
                'remainingKm': c.remainingKm,
                'healthPercent': c.healthPercent,
                'statusLabel': c.statusLabel,
              })
          .toList(),
    });

    final client = httpClient ?? HttpClient();
    try {
      return await () async {
        final request = await client.postUrl(Uri.parse(cleanEndpoint));
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=utf-8',
        );
        request.add(utf8.encode(requestBody));

        final response = await request.close();
        final responseBody = await response.transform(utf8.decoder).join();

        if (response.statusCode == 200) {
          final data = jsonDecode(responseBody);
          final reply = data is Map<String, dynamic> ? data['reply'] : null;
          if (reply is! String || reply.trim().isEmpty) {
            throw const ChatException(
              'Tidak ada respon dari asisten MotoAI. Silakan coba ajukan pertanyaan kembali.',
            );
          }
          return reply.trim();
        }

        debugPrint('Chat proxy error (${response.statusCode})');

        if (response.statusCode == 401 || response.statusCode == 403) {
          throw const ChatException(
            'Layanan MotoAI sedang tidak tersedia. Coba lagi nanti.',
          );
        }
        if (response.statusCode == 429) {
          throw const ChatException(
            'Batas penggunaan gratis AI tercapai. Coba lagi nanti.',
          );
        }
        if (response.statusCode >= 500) {
          throw const ChatException(
            'Layanan MotoAI sedang mengalami gangguan sementara. Silakan coba sesaat lagi.',
          );
        }

        throw const ChatException(
          'MotoAI belum bisa membalas. Coba lagi nanti.',
        );
      }().timeout(_requestTimeout);
    } on SocketException catch (e) {
      debugPrint('Chat SocketException: $e');
      throw const ChatException(
        'Koneksi internet terputus. Mohon periksa sambungan internet Anda dan coba lagi.',
      );
    } on TimeoutException {
      throw const ChatException(
        'Koneksi terlalu lambat atau tidak tersedia. Periksa internet Anda lalu coba lagi.',
      );
    } catch (e) {
      debugPrint('Chat General Error: $e');
      if (e is ChatException) rethrow;

      final errorStr = e.toString().toLowerCase();
      if (errorStr.contains('network') ||
          errorStr.contains('socket') ||
          errorStr.contains('connection') ||
          errorStr.contains('failed host lookup')) {
        throw const ChatException(
          'Tidak dapat terhubung ke internet. Periksa koneksi data atau Wi-Fi Anda.',
        );
      }

      throw const ChatException(
        'MotoAI belum bisa membalas. Periksa koneksi internet, lalu coba lagi.',
      );
    } finally {
      if (httpClient == null) {
        client.close();
      }
    }
  }
}

/// Exception kustom untuk error chatbot dengan pesan ramah pengguna
class ChatException implements Exception {
  const ChatException(this.userFriendlyMessage);

  final String userFriendlyMessage;

  @override
  String toString() => userFriendlyMessage;
}
