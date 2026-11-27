import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/file_opener.dart';
import '../../core/providers.dart';
import '../../core/repositories.dart';
import '../../ui/dialogs.dart';
import '../../ui/form_kit.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../inventory/inventory_units_view.dart';
import '../../core/l10n.dart';

String _s(Object? v) => v?.toString() ?? '';

bool _isImage(Map<String, dynamic> d) {
  final url = _s(d['file_url']).split('?').first.toLowerCase();
  return const ['.jpg', '.jpeg', '.png', '.gif', '.webp'].any(url.endsWith);
}

/// Project detail: gallery, quick actions, details, inventory and personal notes.
class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.project});

  final Map<String, dynamic> project;

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  late Future<Map<String, dynamic>> _detail;
  late Future<List<Map<String, dynamic>>> _docs;

  String get _id => _s(widget.project['project_id']);

  @override
  void initState() {
    super.initState();
    final repo = ref.read(catalogRepositoryProvider);
    _detail = repo.projectDetail(_id);
    _docs = repo.projectDocuments(_id);
  }

  Future<void> _open(String url) async {
    if (url.isEmpty) return;
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _shareDocuments(List<Map<String, dynamic>> docs) async {
    final picked = <String>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Brand.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) => SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: Brand.heroGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.share_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Select documents to share'.tr,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final d in docs)
                      CheckboxListTile(
                        value: picked.contains(_s(d['file_url'])),
                        title: Text(
                          _s(d['doc_type']).isEmpty
                              ? 'Document'
                              : _s(d['doc_type']),
                        ),
                        subtitle: Text(
                          _s(d['file_url']).split('/').last,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onChanged: (v) => setSheet(() {
                          v == true
                              ? picked.add(_s(d['file_url']))
                              : picked.remove(_s(d['file_url']));
                        }),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: GradientButton(
                  label: 'Share'.tr,
                  icon: Icons.share_rounded,
                  onPressed: () => Navigator.pop(context, true),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    if (picked.isEmpty) {
      if (mounted) toast(context, 'Please select document'.tr);
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text: '${_s(widget.project['project_name'])}\n${picked.join('\n')}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _s(widget.project['project_name']);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: _detail,
          builder: (context, snap) {
            final d = {...widget.project, ...(snap.data ?? {})};
            // The header scrolls away so the tab body always has room, even with no data.
            return NestedScrollView(
              headerSliverBuilder: (_, _) => [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _Header(project: d, docsFuture: _docs),
                      _Actions(
                        project: d,
                        docsFuture: _docs,
                        onOpen: _open,
                        onShare: _shareDocuments,
                      ),
                      const PillTabBar(tabs: ['Details', 'Inventory', 'Notes']),
                    ],
                  ),
                ),
              ],
              body: Container(
                color: Brand.surface,
                child: TabBarView(
                  children: [
                    snap.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : _DetailsTab(d: d),
                    InventoryUnitsView(
                      projectId: _id,
                      projectType: _s(d['project_type']),
                      showHeader: false,
                    ),
                    _NotesTab(projectId: _id),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.project, required this.docsFuture});

  final Map<String, dynamic> project;
  final Future<List<Map<String, dynamic>>> docsFuture;

  @override
  Widget build(BuildContext context) {
    final fallback = _s(project['projecturl']);
    return Column(
      children: [
        SizedBox(
          height: 190,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: docsFuture,
            builder: (context, snap) {
              final docs = snap.data ?? const <Map<String, dynamic>>[];
              final images = [
                for (final d in docs)
                  if (_isImage(d)) _s(d['file_url']),
              ];
              // PDFs, videos and any other file sit after the photos as tap-to-open cards.
              final files = [
                for (final d in docs)
                  if (!_isImage(d) && _s(d['file_url']).startsWith('http')) d,
              ];
              if (images.isEmpty && files.isEmpty && fallback.isNotEmpty) {
                images.add(fallback);
              }
              if (images.isEmpty && files.isEmpty) {
                return Container(
                  decoration: BoxDecoration(gradient: Brand.heroGradient),
                  child: const Center(
                    child: Icon(
                      Icons.apartment_rounded,
                      color: Colors.white70,
                      size: 64,
                    ),
                  ),
                );
              }
              return _Gallery(images: images, files: files);
            },
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Brand.card,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: Brand.royal.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _s(project['project_name']),
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: Brand.ink,
                ),
              ),
              if (_s(project['project_type_name']).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: StatusChip(_s(project['project_type_name'])),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _Stat(
                    Icons.check_circle_rounded,
                    '${project['Available'] ?? project['available'] ?? 0}',
                    'Available',
                    Brand.teal,
                  ),
                  const SizedBox(width: 10),
                  _Stat(
                    Icons.bookmark_rounded,
                    '${project['Booked'] ?? project['booked'] ?? 0}',
                    'Booked',
                    Brand.rose,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Photos plus PDF / video cards in one swipeable strip with page dots.
class _Gallery extends ConsumerStatefulWidget {
  const _Gallery({required this.images, required this.files});

  final List<String> images;
  final List<Map<String, dynamic>> files;

  @override
  ConsumerState<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends ConsumerState<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final total = widget.images.length + widget.files.length;
    final base = ref.watch(sessionProvider)?.baseUrl;
    return Stack(
      children: [
        PageView(
          onPageChanged: (i) => setState(() => _page = i),
          children: [
            for (final url in widget.images)
              Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: Brand.surface,
                  child: const Icon(Icons.broken_image_rounded, size: 48),
                ),
              ),
            for (final d in widget.files) _FileCard(doc: d, baseUrl: base),
          ],
        ),
        if (total > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < total; i++)
                  Container(
                    width: i == _page ? 18 : 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(
                        alpha: i == _page ? 0.95 : 0.55,
                      ),
                      borderRadius: BorderRadius.circular(4),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 3),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A non-image project file (PDF, video, ...): tap to open, or download / share.
class _FileCard extends StatelessWidget {
  const _FileCard({required this.doc, required this.baseUrl});

  final Map<String, dynamic> doc;
  final String? baseUrl;

  @override
  Widget build(BuildContext context) {
    final url = _s(doc['file_url']);
    final kind = fileKindOf(url);
    final title = _s(doc['doc_type']).isEmpty
        ? (kind == FileKind.video ? 'Video' : 'Document')
        : _s(doc['doc_type']);
    return InkWell(
      onTap: () => viewFile(context, url, baseUrl: baseUrl),
      child: Container(
        decoration: BoxDecoration(gradient: Brand.heroGradient),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          children: [
            Icon(
              switch (kind) {
                FileKind.pdf => Icons.picture_as_pdf_rounded,
                FileKind.video => Icons.play_circle_fill_rounded,
                _ => Icons.insert_drive_file_rounded,
              },
              color: Colors.white,
              size: 64,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    Uri.decodeComponent(url.split('?').first.split('/').last),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      _CardButton(
                        Icons.open_in_new_rounded,
                        'View',
                        () => viewFile(context, url, baseUrl: baseUrl),
                      ),
                      _CardButton(
                        Icons.download_rounded,
                        'Download',
                        () => downloadFile(
                          context,
                          url,
                          baseUrl: baseUrl,
                          name: title,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon, size: 16),
    label: Text(label.tr),
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Colors.white70),
      visualDensity: VisualDensity.compact,
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.value, this.label, this.color);

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Brand.ink.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.project,
    required this.docsFuture,
    required this.onOpen,
    required this.onShare,
  });

  final Map<String, dynamic> project;
  final Future<List<Map<String, dynamic>>> docsFuture;
  final Future<void> Function(String url) onOpen;
  final Future<void> Function(List<Map<String, dynamic>> docs) onShare;

  @override
  Widget build(BuildContext context) {
    final hasLocation =
        _s(project['latitude']).isNotEmpty &&
        _s(project['longitude']).isNotEmpty;
    final mapUrl = _s(project['map_file_name']);
    final brochure = _s(project['brochure_url']);
    final description = _s(project['project_description']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (description.isNotEmpty)
              _Chip(Icons.info_outline_rounded, 'About', () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Brand.card,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  builder: (_) => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FormSection(
                            title: 'About project'.tr,
                            icon: Icons.info_rounded,
                            children: [
                              Text(
                                description,
                                style: const TextStyle(height: 1.45),
                              ),
                              const SizedBox(height: 12),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            if (hasLocation)
              _Chip(
                Icons.location_on_rounded,
                'Locate',
                () => onOpen(
                  'geo:0,0?q=${project['latitude']},${project['longitude']}',
                ),
              ),
            if (hasLocation)
              _Chip(Icons.share_location_rounded, 'Share location', () {
                SharePlus.instance.share(
                  ShareParams(
                    text:
                        'https://www.google.com/maps/dir//${project['latitude']},${project['longitude']}',
                  ),
                );
              }),
            if (mapUrl.isNotEmpty)
              _Chip(Icons.map_rounded, 'View map', () => onOpen(mapUrl)),
            if (brochure.isNotEmpty)
              _Chip(
                Icons.picture_as_pdf_rounded,
                'Brochure',
                () => onOpen(brochure),
              ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: docsFuture,
              builder: (context, snap) {
                final docs = snap.data ?? const <Map<String, dynamic>>[];
                if (docs.isEmpty) return const SizedBox.shrink();
                return _Chip(Icons.share_rounded, 'Share', () => onShare(docs));
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ActionChip(
      avatar: Icon(icon, size: 18, color: Brand.violet),
      label: Text(
        label,
        style: TextStyle(fontWeight: FontWeight.w700, color: Brand.violet),
      ),
      onPressed: onTap,
      backgroundColor: Brand.violet.withValues(alpha: 0.08),
      side: BorderSide(color: Brand.violet.withValues(alpha: 0.2)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}

class _DetailsTab extends StatelessWidget {
  const _DetailsTab({required this.d});

  final Map<String, dynamic> d;

  List<String> _split(Object? v) =>
      _s(v).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Widget _section(
    String title,
    Widget child, {
    IconData icon = Icons.info_outline_rounded,
    Color? accent,
  }) => FormSection(
    title: title,
    icon: icon,
    accent: accent,
    children: [child, const SizedBox(height: 12)],
  );

  @override
  Widget build(BuildContext context) {
    final amenities = _split(d['amenity']);
    final facings = _split(
      d['Available_Facings'].toString() == 'null'
          ? d['Facings']
          : d['Available_Facings'],
    );
    final bank = <MapEntry<String, String>>[
      MapEntry('Account holder', _s(d['contact_person'])),
      MapEntry('Account no.', _s(d['account_no'])),
      MapEntry('Bank name', _s(d['bank_name'])),
      MapEntry('IFSC code', _s(d['ifsc'])),
      MapEntry('Bank address', _s(d['bank_address'])),
    ].where((e) => e.value.isNotEmpty).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (bank.isNotEmpty)
          _section(
            'Bank details',
            icon: Icons.account_balance_rounded,
            Column(
              children: [
                for (final b in bank)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 110,
                          child: Text(
                            b.key,
                            style: TextStyle(
                              color: Brand.ink.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            b.value,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (_s(d['address']).isNotEmpty)
          _section(
            'Address',
            Text(_s(d['address'])),
            icon: Icons.location_on_rounded,
            accent: Brand.amber,
          ),
        if (facings.isNotEmpty)
          _section(
            'Available facings',
            icon: Icons.explore_rounded,
            accent: Brand.blue,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final f in facings) StatusChip(f)],
            ),
          ),
        if (amenities.isNotEmpty)
          _section(
            'Amenities',
            icon: Icons.pool_rounded,
            accent: Brand.teal,
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final a in amenities)
                  StatusChip(
                    a,
                    bg: Brand.teal.withValues(alpha: 0.14),
                    fg: Brand.teal,
                  ),
              ],
            ),
          ),
        if (bank.isEmpty &&
            _s(d['address']).isEmpty &&
            facings.isEmpty &&
            amenities.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Column(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 40,
                    color: Brand.ink.withValues(alpha: 0.35),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No details yet'.tr,
                    style: TextStyle(color: Brand.ink.withValues(alpha: 0.6)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Personal note per project, kept on this device.
class _NotesTab extends StatefulWidget {
  const _NotesTab({required this.projectId});

  final String projectId;

  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final _controller = TextEditingController();
  String get _key => 'project_note_${widget.projectId}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) _controller.text = p.getString(_key) ?? '';
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, _controller.text);
    if (mounted) toast(context, 'Note saved'.tr);
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      FormSection(
        title: 'Personal note',
        subtitle: 'Saved on this device only',
        icon: Icons.sticky_note_2_rounded,
        accent: Brand.amber,
        children: [
          TextField(
            controller: _controller,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: 'Add personal note here ....'.tr,
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
      GradientButton(
        label: 'Save'.tr,
        icon: Icons.check_rounded,
        onPressed: _save,
      ),
    ],
  );
}
