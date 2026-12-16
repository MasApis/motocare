import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motocare/features/chatbot/data/chat_repository.dart';

void main() {
  group('GroqChatRepository Unit Tests', () {
    test('Melempar ChatException ramah jika kunci API belum diatur', () async {
      final repo = GroqChatRepository(apiKey: '');

      expect(
        () => repo.sendMessage(
          systemInstruction: 'Anda adalah mekanik',
          history: [],
          userMessage: 'Motor saya bunyi aneh',
        ),
        throwsA(
          isA<ChatException>().having(
            (e) => e.userFriendlyMessage,
            'userFriendlyMessage',
            contains('Kode akses AI Groq belum diatur'),
          ),
        ),
      );
    });

    test('Melempar ChatException jika API key hanya berisi spasi kosong', () async {
      final repo = GroqChatRepository(apiKey: '   ');

      expect(
        () => repo.sendMessage(
          systemInstruction: 'Anda adalah mekanik',
          history: [],
          userMessage: 'Motor saya bunyi aneh',
        ),
        throwsA(
          isA<ChatException>().having(
            (e) => e.userFriendlyMessage,
            'userFriendlyMessage',
            contains('Kode akses AI Groq belum diatur'),
          ),
        ),
      );
    });

    test('Mendukung payload dengan karakter Unicode (bullet •, emotikon) via utf8.encode', () async {
      // Menyiapkan mock request & response
      final fakeRequest = _FakeHttpClientRequest();
      final fakeClient = _FakeHttpClient(fakeRequest);

      final repo = GroqChatRepository(
        apiKey: 'gsk_test_valid_key',
        httpClient: fakeClient,
      );

      final result = await repo.sendMessage(
        systemInstruction: '• Poin analisa motor 🛵',
        history: [],
        userMessage: 'Keluhan tarikan gredek • CVT',
      );

      expect(result, 'Respon aman dari AI');
      // Memastikan request body di-encode sebagai byte utf8 tanpa melempar ArgumentError
      expect(fakeRequest.writtenBytes, isNotEmpty);
    });

    test('mencoba model cadangan saat HTTP 400 model_decommissioned', () async {
      final client = _ScriptedHttpClient(
        chatResponses: [
          const _FakeResponseData(
            400,
            '{"error":{"code":"model_decommissioned","message":"Model decommissioned"}}',
          ),
          const _FakeResponseData(
            200,
            '{"choices":[{"message":{"content":"Jawaban cadangan"}}]}',
          ),
        ],
        modelResponses: [
          const _FakeResponseData(
            200,
            '{"data":[{"id":"openai/gpt-oss-120b"},{"id":"openai/gpt-oss-20b"}]}',
          ),
        ],
      );
      final repo = GroqChatRepository(
        apiKey: 'gsk_test_valid_key',
        modelName: 'openai/gpt-oss-120b',
        httpClient: client,
      );

      final result = await repo.sendMessage(
        systemInstruction: 'Anda adalah mekanik',
        history: [],
        userMessage: 'Motor saya bunyi aneh',
      );

      expect(result, 'Jawaban cadangan');
      expect(client.chatRequestBodies, hasLength(2));
      expect(client.chatRequestBodies.first, contains('"model":"openai/gpt-oss-120b"'));
      expect(client.chatRequestBodies.last, contains('"model":"openai/gpt-oss-20b"'));
      expect(client.modelRequestCount, 1);
    });

    test('mengingat model pengganti untuk pesan berikutnya', () async {
      final client = _ScriptedHttpClient(
        chatResponses: [
          const _FakeResponseData(
            400,
            '{"error":{"code":"model_decommissioned","message":"Model decommissioned"}}',
          ),
          const _FakeResponseData(
            200,
            '{"choices":[{"message":{"content":"Jawaban pertama"}}]}',
          ),
          const _FakeResponseData(
            200,
            '{"choices":[{"message":{"content":"Jawaban kedua"}}]}',
          ),
        ],
        modelResponses: [
          const _FakeResponseData(200, '{"data":[{"id":"openai/gpt-oss-20b"}]}'),
        ],
      );
      final repo = GroqChatRepository(
        apiKey: 'gsk_test_valid_key',
        modelName: 'openai/gpt-oss-120b',
        httpClient: client,
      );

      await repo.sendMessage(
        systemInstruction: 'Anda adalah mekanik',
        history: [],
        userMessage: 'Pertama',
      );
      final second = await repo.sendMessage(
        systemInstruction: 'Anda adalah mekanik',
        history: [],
        userMessage: 'Kedua',
      );

      expect(second, 'Jawaban kedua');
      expect(client.modelRequestCount, 1);
      expect(client.chatRequestBodies, hasLength(3));
      expect(client.chatRequestBodies[2], contains('"model":"openai/gpt-oss-20b"'));
    });
  });
}

class _FakeResponseData {
  const _FakeResponseData(this.statusCode, this.body);

  final int statusCode;
  final String body;
}

class _ScriptedHttpClient implements HttpClient {
  _ScriptedHttpClient({
    required List<_FakeResponseData> chatResponses,
    required List<_FakeResponseData> modelResponses,
  })  : _chatResponses = [...chatResponses],
        _modelResponses = [...modelResponses];

  final List<_FakeResponseData> _chatResponses;
  final List<_FakeResponseData> _modelResponses;
  final List<String> chatRequestBodies = [];
  int modelRequestCount = 0;

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    final response = _chatResponses.removeAt(0);
    return _ScriptedHttpClientRequest(
      onClose: (body) {
        chatRequestBodies.add(body);
        return _ScriptedHttpClientResponse(response);
      },
    );
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    modelRequestCount++;
    final response = _modelResponses.removeAt(0);
    return _ScriptedHttpClientRequest(
      onClose: (_) => _ScriptedHttpClientResponse(response),
    );
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ScriptedHttpClientRequest implements HttpClientRequest {
  _ScriptedHttpClientRequest({required this.onClose});

  final HttpClientResponse Function(String body) onClose;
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
    return onClose(utf8.decode(_bytes));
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

class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.request);
  final _FakeHttpClientRequest request;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #postUrl) {
      return Future.value(request);
    }
    return super.noSuchMethod(invocation);
  }
}

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, Object> _headers = {};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers[name] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final List<int> writtenBytes = [];
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();

  @override
  HttpHeaders get headers => _headers;

  @override
  void add(List<int> data) {
    writtenBytes.addAll(data);
  }

  @override
  Future<HttpClientResponse> close() {
    return Future.value(_FakeHttpClientResponse());
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final jsonResponse = '{"choices":[{"message":{"content":"Respon aman dari AI"}}]}';
    return Stream.value(utf8.encode(jsonResponse)).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
