import 'package:material_ui/material_ui.dart';

import 'admin_api.dart';
import 'location_picker.dart';
import 'presentation.dart';
import 'transport.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.api,
    required this.resource,
    this.record,
  });
  final AdminApi api;
  final Resource resource;
  final TransportRecord? record;
  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final form = GlobalKey<FormState>();
  final inputs = <String, TextEditingController>{};
  final selections = <String, String>{};
  late Future<Map<Resource, List<TransportRecord>>> references =
      loadReferences();
  String? error;
  bool saving = false;
  bool locating = false;

  Future<Map<Resource, List<TransportRecord>>> loadReferences() async {
    final entries = await Future.wait(
      widget.resource.references.map(
        (r) async => MapEntry(r, await widget.api.list(r)),
      ),
    );
    return Map.fromEntries(entries);
  }

  @override
  void dispose() {
    for (final controller in inputs.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController input(String key) => inputs.putIfAbsent(
    key,
    () => TextEditingController(text: widget.record?.value(key)),
  );
  String selection(String key) =>
      selections[key] ?? widget.record?.value(key) ?? '';

  Widget nameInput(String key, String label, int max) => TextFormField(
    controller: input(key),
    decoration: InputDecoration(labelText: label),
    textCapitalization: TextCapitalization.words,
    textInputAction: TextInputAction.next,
    validator: (text) {
      final length = (text ?? '').trim().runes.length;
      return length < 2 || length > max
          ? 'Gunakan 2 sampai $max karakter.'
          : null;
    },
  );

  Widget numberInput(String key, String label, {bool optional = false}) {
    final isFare = key == 'tarif_per_km';
    final bound = key == 'latitude' ? 90 : 180;
    return TextFormField(
      controller: input(key),
      decoration: InputDecoration(
        labelText: label,
        hintText: isFare
            ? 'Contoh 1250,50'
            : key == 'latitude'
            ? 'Contoh 3,5952'
            : 'Contoh 98,6722',
      ),
      keyboardType: TextInputType.numberWithOptions(
        decimal: true,
        signed: !isFare,
      ),
      textInputAction: TextInputAction.next,
      validator: (text) {
        final value = (text ?? '').trim().replaceAll(',', '.');
        if (value.isEmpty) return optional ? null : 'Kolom ini wajib diisi.';
        if (!RegExp(r'^[+-]?\d+(\.\d+)?$').hasMatch(value)) {
          return 'Masukkan angka tanpa pemisah ribuan.';
        }
        final number = double.tryParse(value);
        if (number == null || !number.isFinite) return 'Angka tidak valid.';
        final fraction = value.contains('.') ? value.split('.').last.length : 0;
        if (isFare) {
          return number <= 0 || number >= 1e10 || fraction > 2
              ? 'Isi tarif positif, maksimal 10 digit dan 2 desimal.'
              : null;
        }
        return number.abs() > bound || fraction > 8
            ? 'Rentang −$bound hingga $bound, maksimal 8 desimal.'
            : null;
      },
    );
  }

  Widget timeInput(String key, String label) {
    final controller = input(key);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.datetime,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'HH:mm',
        suffixIcon: IconButton(
          tooltip: 'Pilih ${label.toLowerCase()}',
          icon: const Icon(Icons.schedule),
          onPressed: () async {
            final parts = controller.text.split(':');
            final hour = int.tryParse(parts.first) ?? 0;
            final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
            final result = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(
                hour: hour.clamp(0, 23),
                minute: minute.clamp(0, 59),
              ),
              helpText: label,
              cancelText: 'Batal',
              confirmText: 'Pilih',
              hourLabelText: 'Jam',
              minuteLabelText: 'Menit',
              builder: (ctx, child) => MediaQuery(
                data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
                child: child!,
              ),
            );
            if (result != null && mounted) {
              controller.text =
                  '${result.hour.toString().padLeft(2, '0')}:${result.minute.toString().padLeft(2, '0')}';
            }
          },
        ),
      ),
      validator: (v) =>
          RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d{1,6})?)?$')
              .hasMatch(v?.trim() ?? '')
          ? null
          : 'Gunakan format 24 jam, misalnya 08:30.',
    );
  }

  Widget choice(
    String key,
    String label,
    Map<String, String> options, {
    bool optional = false,
    String initial = '',
  }) {
    final current = selections[key] ?? widget.record?.value(key) ?? initial;
    final value = options.containsKey(current) ? current : '';
    return DropdownButtonFormField<String>(
      initialValue: value.isEmpty && !optional ? null : value,
      isExpanded: true,
      menuMaxHeight: 360,
      decoration: InputDecoration(labelText: label),
      items: [
        if (optional)
          const DropdownMenuItem(value: '', child: Text('Belum ditentukan')),
        for (final option in options.entries)
          DropdownMenuItem(
            value: option.key,
            child: Text(option.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => selections[key] = v ?? ''),
      validator: (v) {
        if (!optional && (v == null || v.isEmpty)) {
          return 'Pilih ${label.toLowerCase()}.';
        }
        if (key == 'id_lokasi_tujuan' &&
            v != null &&
            v.isNotEmpty &&
            v == selection('id_lokasi_asal')) {
          return 'Asal dan tujuan harus berbeda.';
        }
        return null;
      },
      onSaved: (v) => selections[key] = v ?? '',
    );
  }

  List<Widget> fields(Map<Resource, List<TransportRecord>> refs) {
    Map<String, String> options(Resource r) => {
      for (final row in refs[r]!) row.id: row.title,
    };
    switch (widget.resource) {
      case Resource.moda:
        return [nameInput('jenis', 'Nama moda', 50)];
      case Resource.lokasi:
        return [
          nameInput('nama_lokasi', 'Nama lokasi', 100),
          choice('tipe_lokasi', 'Tipe lokasi', {
            for (final type in locationTypes) type: capitalize(type),
          }, initial: 'terminal'),
          LocationPicker(
            latitude: input('latitude'),
            longitude: input('longitude'),
            onLocating: (busy) => setState(() => locating = busy),
          ),
          numberInput('latitude', 'Lintang'),
          numberInput('longitude', 'Bujur'),
        ];
      case Resource.penyedia:
        return [
          nameInput('nama_penyedia', 'Nama penyedia', 150),
          choice('id_transport', 'Moda transportasi', options(Resource.moda)),
          numberInput('latitude', 'Lintang (opsional)', optional: true),
          numberInput('longitude', 'Bujur (opsional)', optional: true),
        ];
      case Resource.jadwal:
        return [
          choice('id_penyedia', 'Penyedia layanan', options(Resource.penyedia)),
          choice(
            'id_lokasi_asal',
            'Lokasi asal (opsional)',
            options(Resource.lokasi),
            optional: true,
          ),
          choice(
            'id_lokasi_tujuan',
            'Lokasi tujuan (opsional)',
            options(Resource.lokasi),
            optional: true,
          ),
          timeInput('start_hours', 'Mulai berlaku'),
          timeInput('ended_hours', 'Akhir berlaku'),
          numberInput('tarif_per_km', 'Tarif per km (Rp)'),
        ];
    }
  }

  Future<void> submit() async {
    if (saving || locating || !form.currentState!.validate()) return;
    form.currentState!.save();
    FocusScope.of(context).unfocus();
    final body = <String, dynamic>{};
    for (final entry in inputs.entries) {
      var value = entry.value.text.trim();
      if (['latitude', 'longitude', 'tarif_per_km'].contains(entry.key)) {
        value = value.replaceAll(',', '.');
      }
      if (entry.key.endsWith('_hours') && value.length == 5) {
        value = '$value:00';
      }
      body[entry.key] = value.isEmpty ? null : value;
    }
    for (final entry in selections.entries) {
      body[entry.key] = entry.key.startsWith('id_')
          ? int.tryParse(entry.value)
          : entry.value;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.api.save(widget.resource, body, id: widget.record?.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.record == null ? 'Tambah' : 'Ubah'} ${widget.resource.name}',
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<Map<Resource, List<TransportRecord>>>(
          future: references,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return LoadError(
                snap.error.toString(),
                () => setState(() {
                  references = loadReferences();
                }),
              );
            }
            final refs = snap.requireData;
            final missing = switch (widget.resource) {
              Resource.jadwal when refs[Resource.penyedia]!.isEmpty =>
                Resource.penyedia,
              Resource.penyedia when refs[Resource.moda]!.isEmpty =>
                Resource.moda,
              _ => null,
            };
            if (missing != null) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Notice(
                        'Tambahkan data ${missing.name} melalui tab ${missing.label} terlebih dahulu.',
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Kembali ke daftar'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Form(
                  key: form,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: const Color(0xffd5eae4),
                            foregroundColor: teal,
                            child: Icon(widget.resource.icon),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.record?.title ?? widget.resource.heading,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 20,
                                color: navy,
                              ),
                            ),
                          ),
                          if (widget.record != null)
                            Text('#${widget.record!.id}'),
                        ],
                      ),
                      const SizedBox(height: 22),
                      AbsorbPointer(
                        absorbing: saving,
                        child: Column(
                          children: [
                            for (final field in fields(refs))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: field,
                              ),
                          ],
                        ),
                      ),
                      if (error != null) ...[
                        Notice(error!),
                        const SizedBox(height: 12),
                      ],
                      FilledButton.icon(
                        onPressed: saving || locating ? null : submit,
                        icon: const Icon(Icons.check),
                        label: Text(saving ? 'Menyimpan…' : 'Simpan'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
