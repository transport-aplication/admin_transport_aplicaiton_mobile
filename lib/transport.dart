import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

enum Resource {
  jadwal('Jadwal', Icons.schedule_outlined, 'Jadwal perjalanan'),
  lokasi('Lokasi', Icons.place_outlined, 'Lokasi transportasi'),
  penyedia('Penyedia', Icons.business_outlined, 'Penyedia layanan'),
  moda('Moda', Icons.directions_bus_outlined, 'Moda transportasi');

  const Resource(this.label, this.icon, this.heading);
  final String label;
  final IconData icon;
  final String heading;

  List<Resource> get references => switch (this) {
    penyedia => [moda],
    jadwal => [penyedia, lokasi],
    _ => [],
  };
}

const locationTypes = ['bandara', 'stasiun', 'terminal', 'halte', 'pelabuhan'];
String capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
final _rupiah = NumberFormat('#,##0.##', 'id_ID');
String formatFare(String value) {
  final amount = num.tryParse(value);
  return amount == null ? '—' : 'Rp ${_rupiah.format(amount)}/km';
}

class TransportRecord {
  TransportRecord(this.resource, this.data) {
    if ((int.tryParse(value('id')) ?? 0) <= 0) {
      throw const FormatException('ID data transportasi tidak valid.');
    }
  }
  final Resource resource;
  final Map<String, dynamic> data;
  String value(String field) => data[field]?.toString() ?? '';
  String get id => value('id');

  String get title => switch (resource) {
    Resource.moda => value('jenis'),
    Resource.lokasi => value('nama_lokasi'),
    Resource.penyedia => value('nama_penyedia'),
    Resource.jadwal =>
      "${data['nama_lokasi_asal'] ?? 'Tanpa asal'} → ${data['nama_lokasi_tujuan'] ?? 'Tanpa tujuan'}",
  };

  String get subtitle => switch (resource) {
    Resource.moda => 'ID moda #$id',
    Resource.lokasi => [
      capitalize(value('tipe_lokasi')),
      [
        value('latitude'),
        value('longitude'),
      ].where((v) => v.isNotEmpty).join(', '),
    ].where((v) => v.isNotEmpty).join(' · '),
    Resource.penyedia => [
      value('jenis_transport'),
      [
        value('latitude'),
        value('longitude'),
      ].where((v) => v.isNotEmpty).join(', '),
    ].where((v) => v.isNotEmpty).join(' · '),
    Resource.jadwal => [
      value('nama_penyedia'),
      value('jenis_transport'),
    ].where((v) => v.isNotEmpty).join(' · '),
  };

  String get hours {
    String clock(String key) {
      final time = value(key);
      return time.length == 8 && time.endsWith(':00')
          ? time.substring(0, 5)
          : time;
    }

    return '${clock('start_hours')} – ${clock('ended_hours')}';
  }

  String get fare => formatFare(value('tarif_per_km'));
}
