import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qori_app/data/api_client.dart';

/// Waking the sleeping server: one `/health` call beside the API, and real
/// requests sent meanwhile wait for it instead of timing out.
void main() {
  test('wake asks /health beside the API, once while it is out', () async {
    final asked = <String>[];
    final up = Completer<void>();
    final api = ApiClient(
      baseUrl: 'https://api.example.com/v1',
      tokens: MemoryTokenStore(),
      client: MockClient((request) async {
        asked.add(request.url.toString());
        await up.future;
        return http.Response('{"ok": true}', 200);
      }),
    );
    final first = api.wake();
    final second = api.wake();
    up.complete();
    await Future.wait([first, second]);
    expect(asked, ['https://api.example.com/health']);
  });

  test('a request sent while the server wakes waits for it, past the usual timeout', () async {
    final asked = <String>[];
    final up = Completer<void>();
    final api = ApiClient(
      baseUrl: 'https://api.example.com/v1',
      tokens: MemoryTokenStore(),
      timeout: const Duration(milliseconds: 50),
      client: MockClient((request) async {
        asked.add(request.url.path);
        if (request.url.path == '/health') await up.future;
        return http.Response('{"exists": false}', 200);
      }),
    );
    unawaited(api.wake());
    final check = api.post('/auth/email/check', {'email': 'a@b.co'});
    await Future<void>.delayed(const Duration(milliseconds: 120)); // longer than timeout
    expect(asked, ['/health']);
    up.complete();
    expect(await check, {'exists': false});
    expect(asked, ['/health', '/v1/auth/email/check']);
    expect(api.online.value, isTrue);
  });

  test('a failed wake is quiet and leaves the online state alone', () async {
    final api = ApiClient(
      baseUrl: 'https://api.example.com/v1',
      tokens: MemoryTokenStore(),
      client: MockClient((request) async => throw http.ClientException('no network')),
    );
    await api.wake();
    expect(api.online.value, isTrue);
  });
}
