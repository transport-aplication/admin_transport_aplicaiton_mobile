import 'package:material_ui/material_ui.dart';

import 'admin_api.dart';
import 'editor_screen.dart';
import 'presentation.dart';
import 'transport.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.api});
  final AdminApi api;
  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  Resource section = Resource.jadwal;
  late Future<List<TransportRecord>> rows = widget.api.list(section);
  final search = TextEditingController();
  bool deleting = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void switchTo(Resource resource) {
    if (resource == section || deleting) return;
    FocusScope.of(context).unfocus();
    setState(() {
      section = resource;
      search.clear();
      rows = widget.api.list(section);
    });
  }

  Future<void> refresh() async {
    final next = widget.api.list(section);
    setState(() {
      rows = next;
    });
    try {
      await next;
    } on ApiFailure {
      /* FutureBuilder displays the error. */
    }
  }

  void message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> edit([TransportRecord? record]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            EditorScreen(api: widget.api, resource: section, record: record),
      ),
    );
    if (saved == true && mounted) {
      search.clear();
      message('${section.label} berhasil disimpan.');
      await refresh();
    }
  }

  Future<void> remove(TransportRecord row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus ${section.name}?'),
        content: Text(
          row.resource == Resource.penyedia
              ? 'Menghapus “${row.title}” juga menghapus seluruh jadwal milik penyedia ini.'
              : '“${row.title}” akan dihapus dari data transportasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => deleting = true);
    try {
      await widget.api.remove(row);
      if (mounted) message('${section.label} berhasil dihapus.');
    } on ApiFailure catch (e) {
      if (mounted) message(e.message);
    } finally {
      if (mounted) {
        await refresh();
        if (mounted) setState(() => deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Brand(),
      actions: [
        IconButton(
          tooltip: 'Keluar (${widget.api.username})',
          onPressed: deleting ? null : () => widget.api.logout(),
          icon: const Icon(Icons.logout),
        ),
        const SizedBox(width: 6),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: section.index,
      onDestinationSelected: (i) => switchTo(Resource.values[i]),
      destinations: [
        for (final resource in Resource.values)
          NavigationDestination(
            icon: Icon(resource.icon),
            label: resource.label,
          ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: deleting ? null : () => edit(),
      backgroundColor: teal,
      foregroundColor: Colors.white,
      icon: const Icon(Icons.add),
      label: Text('Tambah ${section.name}'),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: FutureBuilder<List<TransportRecord>>(
            future: rows,
            builder: (ctx, snap) {
              final data = snap.data ?? [];
              final ready = snap.connectionState == ConnectionState.done;
              final query = search.text.toLowerCase().trim();
              final filtered = data
                  .where(
                    (row) =>
                        "${row.title} ${row.subtitle} ${row.id} ${row.resource == Resource.jadwal ? '${row.hours} ${row.fare}' : ''}"
                            .toLowerCase()
                            .contains(query),
                  )
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
                      decoration: BoxDecoration(
                        color: navy,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  section.heading,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  ready && !snap.hasError
                                      ? '${data.length} ${section.name} terdaftar'
                                      : 'Data transportasi',
                                  style: const TextStyle(
                                    color: Color(0xffb8d4d0),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Muat ulang',
                            onPressed: ready && !deleting ? refresh : null,
                            icon: const Icon(
                              Icons.refresh,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: TextField(
                      controller: search,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Cari ${section.name}',
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        suffixIcon: search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Hapus pencarian',
                                onPressed: () => setState(search.clear),
                                icon: const Icon(Icons.close),
                              ),
                      ),
                    ),
                  ),
                  if (deleting) const LinearProgressIndicator(),
                  Expanded(
                    child: !ready
                        ? const Center(child: CircularProgressIndicator())
                        : snap.hasError
                        ? LoadError(snap.error.toString(), refresh)
                        : filtered.isEmpty
                        ? Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                16,
                                24,
                                76,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    query.isEmpty
                                        ? section.icon
                                        : Icons.search_off,
                                    size: 38,
                                    color: teal,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    query.isEmpty
                                        ? 'Belum ada data ${section.name}'
                                        : 'Tidak ada hasil untuk “${search.text}”',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: refresh,
                            child: ListView.separated(
                              key: ValueKey(section),
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                14,
                                18,
                                90,
                              ),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, i) => RecordCard(
                                row: filtered[i],
                                enabled: !deleting,
                                edit: () => edit(filtered[i]),
                                remove: () => remove(filtered[i]),
                              ),
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.row,
    required this.enabled,
    required this.edit,
    required this.remove,
  });
  final TransportRecord row;
  final bool enabled;
  final VoidCallback edit, remove;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: line),
    ),
    child: InkWell(
      onTap: enabled ? edit : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(row.resource.icon, color: teal, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(row.subtitle),
                  if (row.resource == Resource.jadwal) ...[
                    const SizedBox(height: 9),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text(row.hours, style: const TextStyle(color: navy)),
                        Text(
                          row.fare,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: teal,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              enabled: enabled,
              tooltip: 'Tindakan untuk ${row.title}',
              onSelected: (v) => v == 'edit' ? edit() : remove(),
              itemBuilder: (ctx) => const [
                PopupMenuItem(value: 'edit', child: Text('Ubah')),
                PopupMenuItem(value: 'remove', child: Text('Hapus')),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
