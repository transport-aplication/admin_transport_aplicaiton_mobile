import 'dart:convert';

import 'package:admin_transaction_aplication/admin_api.dart';
import 'package:admin_transaction_aplication/editor_screen.dart';
import 'package:admin_transaction_aplication/transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'Formulir jadwal menjaga ID relasi, jam lintas malam, dan desimal tarif',
    (tester) async {
      final schedule = TransportRecord(Resource.jadwal, {
        'id': '20',
        'id_penyedia': '7',
        'id_lokasi_asal': '3',
        'id_lokasi_tujuan': null,
        'start_hours': '22:45:00',
        'ended_hours': '03:30:00',
        'tarif_per_km': '1200.00',
      });
      Map<String, dynamic>? submitted;
      final api = AdminApi(
        client: MockClient((r) async {
          Object body = {};
          switch (r.url.path) {
            case '/api/auth/login':
              body = {'access_token': 'token', 'expires_in': 1800};
            case '/api/penyedia':
              body = {
                'data': [
                  {'id': 7, 'nama_penyedia': 'Bus Sumut'},
                ],
              };
            case '/api/lokasi':
              body = {
                'data': [
                  {'id': 3, 'nama_lokasi': 'Terminal A'},
                  {'id': 25, 'nama_lokasi': 'Terminal B'},
                ],
              };
            case '/api/jadwal/20':
              expect(r.method, 'PUT');
              submitted = jsonDecode(r.body);
            default:
              fail('Endpoint tidak sesuai');
          }
          return http.Response(jsonEncode(body), 200);
        }),
      );
      addTearDown(api.dispose);
      await api.login('uji', 'uji');
      await tester.pumpWidget(
        MaterialApp(
          home: EditorScreen(
            api: api,
            resource: Resource.jadwal,
            record: schedule,
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> destination(String name) async {
        final picker = find.byType(DropdownButtonFormField<String>).last;
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        await tester.tap(find.text(name).hitTestable().last);
        await tester.pumpAndSettle();
      }

      Future<void> save() async {
        await tester.ensureVisible(find.text('Simpan'));
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();
      }

      await destination('Terminal A');
      await save();
      expect(find.text('Asal dan tujuan harus berbeda.'), findsOneWidget);
      expect(submitted, isNull);
      await destination('Terminal B');
      final fare = find.widgetWithText(TextFormField, 'Tarif per km (Rp)');
      await tester.ensureVisible(fare);
      await tester.enterText(fare, '1400,25');
      await save();
      expect(submitted, {
        'id_penyedia': 7,
        'id_lokasi_asal': 3,
        'id_lokasi_tujuan': 25,
        'start_hours': '22:45:00',
        'ended_hours': '03:30:00',
        'tarif_per_km': '1400.25',
      });
    },
  );
}
