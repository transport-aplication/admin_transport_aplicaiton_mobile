import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'presentation.dart';

class LocationPicker extends StatefulWidget {
  const LocationPicker({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.onLocating,
  });

  final TextEditingController latitude;
  final TextEditingController longitude;
  final ValueChanged<bool> onLocating;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  static const medan = LatLng(3.5952, 98.6722);
  final map = MapController();
  final mapKey = GlobalKey();
  final tiles = TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    maxNativeZoom: 19,
    userAgentPackageName: 'com.example.admin_transaction_aplication',
  );
  LatLng? point;
  String? gpsError;
  bool writingCoordinates = false;
  Object? gpsRequest;
  late (String, String) previousText;

  (String, String) get coordinates =>
      (widget.latitude.text, widget.longitude.text);

  LatLng? readPoint() {
    final lat = double.tryParse(
      widget.latitude.text.trim().replaceAll(',', '.'),
    );
    final lng = double.tryParse(
      widget.longitude.text.trim().replaceAll(',', '.'),
    );
    if (lat == null ||
        lng == null ||
        !lat.isFinite ||
        !lng.isFinite ||
        lat.abs() > 90 ||
        lng.abs() > 180) {
      return null;
    }
    return LatLng(lat, lng);
  }

  @override
  void initState() {
    super.initState();
    previousText = coordinates;
    point = readPoint();
    widget.latitude.addListener(syncFromFields);
    widget.longitude.addListener(syncFromFields);
  }

  @override
  void dispose() {
    widget.latitude.removeListener(syncFromFields);
    widget.longitude.removeListener(syncFromFields);
    map.dispose();
    super.dispose();
  }

  void endGps() {
    if (gpsRequest == null) return;
    setState(() => gpsRequest = null);
    widget.onLocating(false);
  }

  void syncFromFields() {
    if (writingCoordinates || coordinates == previousText) return;
    previousText = coordinates;
    endGps();
    final next = readPoint();
    setState(() {
      point = next;
      gpsError = null;
    });
    if (next != null) map.move(next, map.camera.zoom);
  }

  void selectPoint(LatLng next, {double? zoom}) {
    endGps();
    writingCoordinates = true;
    widget.latitude.text = next.latitude.toStringAsFixed(7);
    widget.longitude.text = next.longitude.toStringAsFixed(7);
    previousText = coordinates;
    writingCoordinates = false;
    setState(() {
      point = next;
      gpsError = null;
    });
    map.move(next, zoom ?? map.camera.zoom);
  }

  void dropPin(DraggableDetails details) {
    final box = mapKey.currentContext!.findRenderObject()! as RenderBox;
    final tip = box.globalToLocal(details.offset + const Offset(22, 44));
    if (box.size.contains(tip)) selectPoint(map.camera.offsetToCrs(tip));
  }

  Future<void> useGps() async {
    if (gpsRequest != null) return;
    FocusScope.of(context).unfocus();
    final request = Object();
    setState(() {
      gpsRequest = request;
      gpsError = null;
    });
    widget.onLocating(true);
    String? error;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationServiceDisabledException();
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        if (!mounted || gpsRequest != request) return;
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        error = 'Buka pengaturan aplikasi dan izinkan akses lokasi untuk memakai GPS.';
      } else if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        error = 'Izin lokasi diperlukan untuk memakai GPS. Anda juga dapat mengetuk peta.';
      } else if (mounted && gpsRequest == request) {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
        if (mounted && gpsRequest == request) {
          selectPoint(LatLng(position.latitude, position.longitude), zoom: 16);
        }
      }
    } on LocationServiceDisabledException {
      error = 'Aktifkan layanan lokasi di HP, lalu coba lagi.';
    } on TimeoutException {
      error = 'Posisi GPS belum ditemukan. Coba lagi atau ketuk titik di peta.';
    } on Exception {
      error = 'Lokasi belum tersedia. Periksa izin lokasi atau pilih titik di peta.';
    } finally {
      if (mounted && gpsRequest == request) {
        setState(() => gpsError = error);
        endGps();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text('Ketuk peta atau geser pin untuk memilih lokasi.'),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 230,
          child: FlutterMap(
            key: mapKey,
            mapController: map,
            options: MapOptions(
              initialCenter: point ?? medan,
              initialZoom: point == null ? 12 : 15,
              minZoom: 2,
              maxZoom: 19,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onTap: (_, position) => selectPoint(position),
            ),
            children: [
              tiles,
              if (point != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point!,
                      width: 44,
                      height: 44,
                      alignment: Alignment.topCenter,
                      child: Draggable<LatLng>(
                        data: point,
                        maxSimultaneousDrags: 1,
                        hitTestBehavior: HitTestBehavior.opaque,
                        onDragStarted: endGps,
                        onDragEnd: (details) {
                          if (mounted) dropPin(details);
                        },
                        feedback: pin,
                        childWhenDragging: const SizedBox.shrink(),
                        child: pin,
                      ),
                    ),
                  ],
                ),
              const Align(
                alignment: Alignment.bottomRight,
                child: IgnorePointer(
                  child: ColoredBox(
                    color: Colors.white,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 10, color: Colors.black87),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: gpsRequest == null ? useGps : null,
        icon: const Icon(Icons.my_location),
        label: Text(gpsRequest == null ? 'Pakai GPS saya' : 'Mencari lokasi…'),
      ),
      if (gpsError != null) Notice(gpsError!),
    ],
  );

  static const pin = Icon(
    Icons.location_on,
    size: 44,
    color: teal,
    semanticLabel: 'Titik lokasi',
  );
}
