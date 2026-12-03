import 'dart:convert';

import 'package:admin_transaction_aplication/admin_api.dart';
import 'package:admin_transaction_aplication/transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final resource in Resource.values) {
    test(
      'Kontrak CRUD ${resource.name} memakai kunci baca dan JWT yang sesuai',
      () async {
        final methods = <String>[];
        final api = AdminApi(
          publicKey: 'kunci-baca',
          client: MockClient((r) async {
            methods.add(r.method);
            if (r.url.path == '/api/auth/login') {
              expect(jsonDecode(r.body), {
                'username': 'admin',
                'password': 'uji',
              });
              return http.Response(
                '{"access_token":"token-uji","expires_in":1800}',
                200,
              );
            }
            if (r.method == 'GET') {
              expect(r.url.path, '/api/${resource.name}');
              expect(r.headers['X-API-KEY'], 'kunci-baca');
              expect(r.headers['Authorization'], isNull);
              return http.Response('{"data":[{"id":"12"}]}', 200);
            }
            expect(r.headers['Authorization'], 'Bearer token-uji');
            expect(r.headers['X-API-KEY'], isNull);
            expect(
              r.url.path,
              r.method == 'POST'
                  ? '/api/${resource.name}'
                  : '/api/${resource.name}/12',
            );
            if (r.method != 'DELETE') {
              expect(jsonDecode(r.body), {'field': 'nilai'});
            }
            return http.Response(
              '{"status":"success"}',
              r.method == 'POST' ? 201 : 200,
            );
          }),
        );
        addTearDown(api.dispose);
        await api.login(' admin ', 'uji');
        final row = (await api.list(resource)).single;
        await api.save(resource, {'field': 'nilai'});
        await api.save(resource, {'field': 'nilai'}, id: row.id);
        await api.remove(row);
        expect(methods, ['POST', 'GET', 'POST', 'PUT', 'DELETE']);
      },
    );
  }

  test(
    'Konflik relasi mempertahankan sesi, JWT yang ditolak mengakhiri sesi',
    () async {
      var status = 409;
      final api = AdminApi(
        client: MockClient(
          (r) async => r.url.path.endsWith('/login')
              ? http.Response('{"access_token":"t","expires_in":1800}', 200)
              : http.Response(
                  '{"messages":{"error":"Masih digunakan oleh jadwal."}}',
                  status,
                ),
        ),
      );
      addTearDown(api.dispose);
      await api.login('uji', 'uji');
      final row = TransportRecord(Resource.lokasi, {'id': 1});
      await expectLater(
        api.remove(row),
        throwsA(
          isA<ApiFailure>().having(
            (e) => e.message,
            'pesan',
            contains('jadwal'),
          ),
        ),
      );
      expect(api.signedIn, isTrue);
      status = 401;
      await expectLater(api.remove(row), throwsA(isA<ApiFailure>()));
      expect(api.signedIn, isFalse);
      expect(api.expired, isTrue);
    },
  );
}
