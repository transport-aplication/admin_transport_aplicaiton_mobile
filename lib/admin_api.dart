import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'transport.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class AdminApi extends ChangeNotifier {
  AdminApi({
    http.Client? client,
    this.baseUrl = const String.fromEnvironment(
      'TRANSPORT_BASE_URL',
      defaultValue: 'https://transport-aplication.wrldapp.xyz',
    ),
    this.publicKey = const String.fromEnvironment(
      'TRANSPORT_PUBLIC_KEY',
      defaultValue: 'public-transport-read-2026',
    ),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final String publicKey;
  String? _token;
  Timer? _expiry;
  bool get signedIn => _token != null;
  bool expired = false;
  String username = '';

  Future<void> login(String name, String password) async {
    final result = await _request(
      'POST',
      'auth/login',
      body: {'username': name.trim(), 'password': password},
    );
    final token = result['access_token'];
    final lifetime = result['expires_in'];
    if (token is! String ||
        token.isEmpty ||
        lifetime is! int ||
        lifetime <= 0) {
      throw const ApiFailure('Respons login dari server tidak lengkap.');
    }
    _token = token;
    username = name.trim();
    expired = false;
    _expiry?.cancel();
    _expiry = Timer(
      Duration(seconds: lifetime),
      () => logout(expiredSession: true),
    );
    notifyListeners();
  }

  void logout({bool expiredSession = false}) {
    _expiry?.cancel();
    _token = null;
    username = '';
    expired = expiredSession;
    notifyListeners();
  }

  Future<List<TransportRecord>> list(Resource resource) async {
    final result = await _request('GET', resource.name);
    final rows = result['data'];
    if (rows is List) {
      try {
        return rows.map((row) {
          if (row is! Map<String, dynamic>) throw const FormatException();
          return TransportRecord(resource, row);
        }).toList();
      } on FormatException {
        throw const ApiFailure('Isi daftar dari server tidak sesuai.');
      }
    }
    throw const ApiFailure('Daftar data tidak ditemukan pada respons server.');
  }

  Future<void> save(
    Resource resource,
    Map<String, dynamic> fields, {
    String? id,
  }) async {
    await _request(
      id == null ? 'POST' : 'PUT',
      id == null ? resource.name : '${resource.name}/$id',
      body: fields,
      write: true,
    );
  }

  Future<void> remove(TransportRecord row) async {
    await _request('DELETE', '${row.resource.name}/${row.id}', write: true);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool write = false,
  }) async {
    final token = _token;
    if (write && token == null) {
      throw const ApiFailure('Masuk kembali untuk mengubah data.');
    }
    final url = Uri.tryParse(
      "${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/api/$path",
    );
    if (url == null ||
        !['https', 'http'].contains(url.scheme) ||
        url.host.isEmpty) {
      throw const ApiFailure('Periksa konfigurasi TRANSPORT_BASE_URL.');
    }
    final request = http.Request(method, url)..followRedirects = false;
    request.headers.addAll({
      'Accept': 'application/json',
      if (method == 'GET') 'X-API-KEY': publicKey,
      if (write) 'Authorization': 'Bearer $token',
    });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    try {
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 18));
      if (response.statusCode == 401 && write && token == _token) {
        logout(expiredSession: true);
        throw const ApiFailure('Sesi berakhir. Silakan masuk kembali.');
      }
      Map<String, dynamic>? payload;
      try {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is Map<String, dynamic>) payload = decoded;
      } on FormatException {
        // Server atau proxy dapat mengirim halaman HTML ketika layanan gagal.
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401 && method == 'GET') {
          throw const ApiFailure(
            'Kunci baca ditolak. Periksa TRANSPORT_PUBLIC_KEY.',
          );
        }
        final detail = payload?['messages'] ?? payload?['message'];
        final message = detail is Map
            ? detail.values.whereType<String>().join('\n')
            : detail;
        // Production database failures may include raw driver diagnostics.
        if (message is String &&
            message.isNotEmpty &&
            response.statusCode < 500) {
          throw ApiFailure(message);
        }
        throw ApiFailure(
          'Server gagal memproses permintaan (HTTP ${response.statusCode}).',
        );
      }
      if (method == 'DELETE' && response.statusCode == 204) return {};
      if (payload == null) {
        throw const ApiFailure('Respons server bukan data JSON yang sesuai.');
      }
      return payload;
    } on TimeoutException {
      throw ApiFailure(
        write
            ? 'Waktu tunggu habis. Periksa daftar sebelum mengulangi perubahan.'
            : 'Waktu tunggu habis. Coba lagi.',
      );
    } on IOException {
      throw const ApiFailure(
        'Tidak dapat terhubung. Periksa jaringan dan alamat server.',
      );
    } on http.ClientException {
      throw const ApiFailure(
        'Koneksi ke server terganggu. Periksa jaringan dan muat ulang data.',
      );
    }
  }

  @override
  void dispose() {
    _expiry?.cancel();
    _client.close();
    super.dispose();
  }
}
