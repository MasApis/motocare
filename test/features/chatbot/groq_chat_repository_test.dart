import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/core/chat_prompt_builder.dart';
import 'package:motocare/core/vehicle_components.dart';
import 'package:motocare/features/chatbot/repositories/chat_repository.dart';

const _endpoint = 'https://motocare-chat.contoh.workers.dev/chat';

Future<String> _send(
  GroqChatRepository repo, {
  List<({String role, String text})> history = const [],
  String userMessage = 'Motor saya bunyi aneh',
}) {
  return repo.sendMessage(
    vehicleName: 'Vario Harian',
    brand: 'Honda',
    model: 'Vario 160',
    currentKm: 1200,
    components: const [],
    history: history,
    userMessage: userMessage,
  );
}

void main() {
  group('GroqChatRepository Unit Tests', () {
    test(
      'Melempar ChatException ramah jika URL perantara belum diatur',
      () async {
        final repo = GroqChatRepository(endpoint: '   ');

        await expectLater(
          _send(repo),
          throwsA(
            isA<ChatException>().having(
              (e) => e.userFriendlyMessage,
              'userFriendlyMessage',
              contains('Layanan MotoAI belum siap'),
            ),
          ),
        );
      },
    );

    test(
      'Mengirim ke URL perantara tanpa header Authorization dan tanpa kunci',
      () async {
        final client = _ScriptedHttpClient(
          responses: [
            const _FakeResponseData(200, '{"reply":"Jawaban dari perantara"}'),
          ],
        );
        final repo = GroqChatRepository(
          endpoint: _endpoint,
          httpClient: client,
        );
        final components = [
          ComponentContextSummary.fromKm(
            type: ComponentType.engineOil,
            intervalKm: 2000,
            lastServiceKm: 0,
            currentKm: 1200,
          ),
        ];

        final result = await repo.sendMessage(
          vehicleName: 'Vario Harian',
          brand: 'Honda',
          model: 'Vario 160',
          currentKm: 1200,
          components: components,
          history: const [
            (role: 'user', text: 'Halo'),
            (role: 'assistant', text: 'Halo juga'),
          ],
          userMessage: 'Motor saya bunyi aneh',
        );

        expect(result, 'Jawaban dari perantara');
        expect(client.requestUri, Uri.parse(_endpoint));
        final headers = client.lastHeaders.keys
            .map((k) => k.toLowerCase())
            .toList();
        expect(headers, isNot(contains('authorization')));
        expect(client.lastBody, isNot(contains('gsk_')));
        expect(client.lastBody, isNot(contains('Authorization')));

        final body = jsonDecode(client.lastBody) as Map<String, dynamic>;
        expect(body['vehicle'], {
          'name': 'Vario Harian',
          'brand': 'Honda',
          'model': 'Vario 160',
          'currentKm': 1200,
        });
        expect(body['components'], [
          {
            'type': 'engine_oil',
            'remainingKm': 800,
            'healthPercent': 40,
            'statusLabel': 'Belum perlu diganti',
          },
        ]);

        final messages = body['messages'] as List<dynamic>;
        expect(messages, hasLength(3));
        expect(
          messages.any((m) => (m as Map<String, dynamic>)['role'] == 'system'),
          isFalse,
        );
        expect(messages.last, {
          'role': 'user',
          'content': 'Motor saya bunyi aneh',
        });
      },
    );

    test('Mendukung payload dengan karakter Unicode (bullet •, emotikon) via utf8.encode', () async {
      final client = _ScriptedHttpClient(
        responses: [
          const _FakeResponseData(200, '{"reply":"Respon aman dari AI"}'),
        ],
      );
      final repo = GroqChatRepository(endpoint: _endpoint, httpClient: client);

      final result = await _send(
        repo,
        userMessage: 'Keluhan tarikan gredek • CVT 🛵',
      );

      expect(result, 'Respon aman dari AI');
      expect(client.lastBody, contains('Keluhan tarikan gredek • CVT 🛵'));
    });

    test('Menolak balasan tanpa isi reply yang valid', () async {
      final client = _ScriptedHttpClient(
        responses: [const _FakeResponseData(200, '{"reply":"   "}')],
      );
      final repo = GroqChatRepository(endpoint: _endpoint, httpClient: client);

      await expectLater(_send(repo), throwsA(isA<ChatException>()));
    });

    test('mengirim maksimal 10 pesan percakapan termasuk pesan baru', () async {
      final client = _ScriptedHttpClient(
        responses: [const _FakeResponseData(200, '{"reply":"Jawaban"}')],
      );
      final repo = GroqChatRepository(endpoint: _endpoint, httpClient: client);
      final history = [
        for (var i = 0; i < 12; i++)
          (role: i.isEven ? 'user' : 'assistant', text: 'Pesan $i'),
      ];

      await _send(repo, history: history, userMessage: 'Pesan baru');

      final body = jsonDecode(client.lastBody) as Map<String, dynamic>;
      final messages = (body['messages'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .toList();
      expect(messages, hasLength(10));
      expect(messages.map((m) => m['content']).toList(), [
        for (var i = 3; i < 12; i++) 'Pesan $i',
        'Pesan baru',
      ]);
      expect(messages.where((m) => m['role'] == 'model'), isEmpty);
      expect(messages.any((m) => m['role'] == 'assistant'), isTrue);
      expect(messages.last, {'role': 'user', 'content': 'Pesan baru'});
    });

    final statusCases = <({int status, String body, String expected})>[
      (
        status: 400,
        body: '{"error":"invalid_request","message":"Permintaan tidak valid."}',
        expected: 'belum bisa membalas',
      ),
      (
        status: 401,
        body: '{"error":"ai_unavailable"}',
        expected: 'tidak tersedia',
      ),
      (
        status: 429,
        body: '{"error":"rate_limited","message":"Terlalu banyak permintaan."}',
        expected: 'Batas penggunaan gratis',
      ),
      (
        status: 500,
        body: '{"error":"ai_unavailable"}',
        expected: 'gangguan sementara',
      ),
    ];

    for (final c in statusCases) {
      test('memetakan HTTP ${c.status} ke pesan ramah', () async {
        final client = _ScriptedHttpClient(
          responses: [_FakeResponseData(c.status, c.body)],
        );
        final repo = GroqChatRepository(
          endpoint: _endpoint,
          httpClient: client,
        );

        await expectLater(
          _send(repo),
          throwsA(
            isA<ChatException>().having(
              (e) => e.userFriendlyMessage,
              'userFriendlyMessage',
              contains(c.expected),
            ),
          ),
        );
      });
    }

    test('memetakan gangguan koneksi ke pesan ramah', () async {
      final client = _ScriptedHttpClient(
        responses: const [],
        error: const SocketException('connection failed'),
      );
      final repo = GroqChatRepository(endpoint: _endpoint, httpClient: client);

      await expectLater(
        _send(repo),
        throwsA(
          isA<ChatException>().having(
            (e) => e.userFriendlyMessage,
            'userFriendlyMessage',
            contains('Koneksi internet terputus'),
          ),
        ),
      );
    });
  });
}

class _FakeResponseData {
  const _FakeResponseData(this.statusCode, this.body);

  final int statusCode;
  final String body;
}

class _ScriptedHttpClient implements HttpClient {
  _ScriptedHttpClient({required List<_FakeResponseData> responses, this.error})
    : _responses = [...responses];

  final List<_FakeResponseData> _responses;
  final Object? error;
  Uri? requestUri;
  Map<String, String> lastHeaders = {};
  String lastBody = '';

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    requestUri = url;
    if (error != null) throw error!;
    final response = _responses.removeAt(0);
    return _ScriptedHttpClientRequest(
      onClose: (headers, body) {
        lastHeaders = headers;
        lastBody = body;
        return _ScriptedHttpClientResponse(response);
      },
    );
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ScriptedHttpClientRequest implements HttpClientRequest {
  _ScriptedHttpClientRequest({required this.onClose});

  final HttpClientResponse Function(Map<String, String> headers, String body)
  onClose;
  final List<int> _bytes = [];
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) {
    _bytes.addAll(data);
  }

  @override
  Future<HttpClientResponse> close() async {
    return onClose(_headers.values, utf8.decode(_bytes));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ScriptedHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _ScriptedHttpClientResponse(this._data);

  final _FakeResponseData _data;

  @override
  int get statusCode => _data.statusCode;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream.value(utf8.encode(_data.body)).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, String> values = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value.toString();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
