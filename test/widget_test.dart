import 'dart:convert';

import 'package:admin_transaction_aplication/admin_api.dart';
import 'package:admin_transaction_aplication/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Admin masuk, menambah, mengubah, dan menghapus moda di ponsel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final modes = <Map<String, dynamic>>[];
    final api = AdminApi(
      client: MockClient((request) async {
        final path = request.url.path;
        Object body;
        if (path == '/api/auth/login') {
          body = {'access_token': 'sesi-tes', 'expires_in': 1800};
        } else if (request.method == 'GET') {
          body = {'data': path == '/api/moda' ? modes : []};
        } else {
          expect(request.headers['Authorization'], 'Bearer sesi-tes');
          switch (request.method) {
            case 'POST':
              expect(path, '/api/moda');
              modes.add({'id': 4, ...jsonDecode(request.body) as Map});
            case 'PUT':
              expect(path, '/api/moda/4');
              modes.single.addAll(
                Map<String, dynamic>.from(jsonDecode(request.body) as Map),
              );
            case 'DELETE':
              expect(path, '/api/moda/4');
              modes.clear();
            default:
              fail('Metode tidak sesuai');
          }
          body = {'status': 'success'};
        }
        return http.Response(jsonEncode(body), 200);
      }),
    );
    addTearDown(api.dispose);
    await tester.pumpWidget(AdminApp(api: api));
    await tester.enterText(find.byType(TextFormField).first, 'operator');
    await tester.enterText(find.byType(TextFormField).last, 'uji');
    final passwordField = find.byType(EditableText).last;
    expect(tester.widget<EditableText>(passwordField).obscureText, isTrue);
    await tester.tap(find.byIcon(Icons.visibility_off_outlined));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordField).obscureText, isFalse);
    expect(tester.widget<EditableText>(passwordField).controller.text, 'uji');
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(tester.widget<EditableText>(passwordField).obscureText, isTrue);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Moda'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada data moda'), findsOneWidget);
    await tester.tap(find.text('Tambah moda'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Gunakan 2 sampai 50 karakter.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Bus');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bus'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Bus listrik');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tindakan untuk Bus listrik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus moda?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(modes, hasLength(1));
    await tester.tap(find.byTooltip('Tindakan untuk Bus listrik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada data moda'), findsOneWidget);
    await tester.tap(find.byTooltip('Keluar (operator)'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);
  });
}
