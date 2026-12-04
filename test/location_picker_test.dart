import 'dart:async';
import 'dart:convert';

import 'package:admin_transaction_aplication/admin_api.dart';
import 'package:admin_transaction_aplication/editor_screen.dart';
import 'package:admin_transaction_aplication/transport.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

class TestGps extends GeolocatorPlatform {
  LocationPermission permission = LocationPermission.denied;
  late final position = Completer<Position>();
  int requests = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.whileInUse;
  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) {
    requests++;
    return position.future;
  }

  void fix() => position.complete(
    Position(
      latitude: 3.61345678,
      longitude: 98.70345678,
      timestamp: DateTime(2026),
      accuracy: 5,
      altitude: 1,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 1,
    ),
  );
}

void main() {
  final location = TransportRecord(Resource.lokasi, {
    'id': 12,
    'nama_lokasi': 'Terminal uji',
    'tipe_lokasi': 'terminal',
    'latitude': '3.51000001',
    'longitude': '98.61000001',
  });

  late TestGps gps;
  late GeolocatorPlatform previousGps;
  late AdminApi api;
  Map<String, dynamic>? submitted;
  setUp(() async {
    previousGps = GeolocatorPlatform.instance;
    gps = TestGps();
    GeolocatorPlatform.instance = gps;
    submitted = null;
    api = AdminApi(
      client: MockClient((r) async {
        if (r.url.path == '/api/auth/login') {
          return http.Response('{"access_token":"uji","expires_in":1800}', 200);
        }
        expect(r.url.path, '/api/lokasi');
        expect(r.method, 'POST');
        submitted = jsonDecode(r.body);
        return http.Response('{"status":"success"}', 201);
      }),
    );
    await api.login('uji', 'uji');
  });
  tearDown(() {
    GeolocatorPlatform.instance = previousGps;
    api.dispose();
  });

  Future<void> open(WidgetTester tester, {TransportRecord? record}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await http.runWithClient(
      () async {
        await tester.pumpWidget(
          MaterialApp(
            home: EditorScreen(
              api: api,
              resource: Resource.lokasi,
              record: record,
            ),
          ),
        );
        await tester.pumpAndSettle();
      },
      () => MockClient(
        (_) async => http.Response.bytes(
          TileProvider.transparentImage,
          200,
          headers: {'content-type': 'image/png'},
        ),
      ),
    );
  }

  String value(WidgetTester tester, String label) => tester
      .widget<TextFormField>(find.widgetWithText(TextFormField, label))
      .controller!
      .text;

  testWidgets(
    'Ketuk peta dan geser pin mengisi koordinat yang dikirim saat Simpan',
    (tester) async {
      await open(tester);
      expect(value(tester, 'Lintang'), isEmpty);
      expect(gps.requests, 0);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nama lokasi'),
        'Terminal uji',
      );
      await tester.tap(find.byType(FlutterMap));
      await tester.pumpAndSettle();
      final firstLongitude = value(tester, 'Bujur');
      expect(double.parse(firstLongitude), closeTo(98.6722, 0.01));
      await tester.timedDrag(
        find.byIcon(Icons.location_on),
        const Offset(52, 18),
        const Duration(milliseconds: 350),
      );
      await tester.pumpAndSettle();
      final longitude = value(tester, 'Bujur');
      final latitude = value(tester, 'Lintang');
      expect(
        double.parse(longitude),
        greaterThan(double.parse(firstLongitude)),
      );
      await tester.ensureVisible(find.text('Simpan'));
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(submitted, containsPair('longitude', longitude));
      expect(submitted, containsPair('latitude', latitude));
    },
  );

  testWidgets(
    'Ubah lokasi menampilkan koordinat tersimpan dan GPS menggantinya setelah izin diberikan',
    (tester) async {
      await open(tester, record: location);
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers
            .single
            .point
            .latitude,
        3.51000001,
      );
      await tester.tap(find.text('Pakai GPS saya'));
      await tester.pump();
      expect(gps.requests, 1);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan'))
            .onPressed,
        isNull,
      );
      gps.fix();
      await tester.pumpAndSettle();
      expect(value(tester, 'Lintang'), '3.6134568');
      expect(value(tester, 'Bujur'), '98.7034568');
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer))
            .markers
            .single
            .point
            .longitude,
        closeTo(98.7034568, 0.0000001),
      );
    },
  );

  testWidgets('GPS yang ditolak atau terlambat mempertahankan input manual', (
    tester,
  ) async {
    gps.permission = LocationPermission.deniedForever;
    await open(tester, record: location);
    await tester.tap(find.text('Pakai GPS saya'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Buka pengaturan aplikasi'), findsOneWidget);
    expect(value(tester, 'Lintang'), '3.51000001');
    expect(gps.requests, 0);
    gps.permission = LocationPermission.whileInUse;
    await tester.tap(find.text('Pakai GPS saya'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Lintang'),
      '3,75',
    );
    gps.fix();
    await tester.pumpAndSettle();
    expect(value(tester, 'Lintang'), '3,75');
    expect(
      tester
          .widget<MarkerLayer>(find.byType(MarkerLayer))
          .markers
          .single
          .point
          .latitude,
      3.75,
    );
  });
}
