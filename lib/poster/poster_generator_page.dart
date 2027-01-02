import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/theme_controller.dart';

/// Renders the approved fixed poster template for one selected program.
/// The template contains the decorative borders and all ten oval frames.
class PosterGeneratorPage extends StatefulWidget {
  final Map<String, dynamic> program;

  const PosterGeneratorPage({super.key, required this.program});

  @override
  State<PosterGeneratorPage> createState() => _PosterGeneratorPageState();
}

class _PosterGeneratorPageState extends State<PosterGeneratorPage> {
  static const _templateAsset = 'assets/poster/poster_template_blank_panel.png';

  final _posterKey = GlobalKey();
  late Future<List<Map<String, dynamic>>> _participantsFuture;
  bool _busy = false;

  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _participantsFuture = _loadParticipants();
  }

  Future<List<Map<String, dynamic>>> _loadParticipants() async {
    final rows = await _supabase.rpc(
      'get_program_poster_participants',
      params: {'p_program_id': widget.program['id']},
    );

    final people = List<Map<String, dynamic>>.from(rows as List);
    people.sort((a, b) {
      final acceptedA = DateTime.tryParse('${a['accepted_at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final acceptedB = DateTime.tryParse('${b['accepted_at'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final byAccepted = acceptedA.compareTo(acceptedB);
      if (byAccepted != 0) return byAccepted;
      return '${a['user_id'] ?? ''}'.compareTo('${b['user_id'] ?? ''}');
    });
    return people;
  }

  String get _programName =>
      '${widget.program['name'] ?? widget.program['program_name'] ?? 'Program'}';

  String get _location => '${widget.program['location'] ?? ''}'.trim();

  String get _date {
    final raw = '${widget.program['program_date'] ?? ''}';
    final parsed = DateTime.tryParse(raw);
    return parsed == null ? raw : DateFormat('dd MMMM yyyy').format(parsed);
  }

  String get _time {
    final raw = '${widget.program['start_time'] ?? ''}';
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return raw;
    }
    final time = TimeOfDay(hour: hour, minute: minute);
    return time.format(context);
  }

  Future<Uint8List> _capturePoster() async {
    final people = await _participantsFuture;
    for (final person in people.take(10)) {
      final avatarUrl = '${person['avatar_url'] ?? ''}'.trim();
      if (avatarUrl.isNotEmpty) {
        try {
          await precacheImage(NetworkImage(avatarUrl), context);
        } catch (_) {
          // The matching empty template slot remains visible if a photo fails.
        }
      }
    }

    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) throw Exception('Poster preview is not ready.');

    final image = await boundary.toImage(pixelRatio: 3.1);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) throw Exception('Could not render the poster image.');
    return byteData.buffer.asUint8List();
  }

  Future<void> _sharePng() async {
    setState(() => _busy = true);
    try {
      final bytes = await _capturePoster();
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: 'image/png',
              name: 'program-poster.png',
            ),
          ],
          fileNameOverrides: ['program-poster.png'],
          text: _programName,
        ),
      );
    } catch (error) {
      _showError('PNG export failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf() async {
    setState(() => _busy = true);
    try {
      final png = await _capturePoster();
      final document = pw.Document();
      final posterImage = pw.MemoryImage(png);
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(
            child: pw.Image(posterImage, fit: pw.BoxFit.contain),
          ),
        ),
      );
      await Printing.sharePdf(
        bytes: await document.save(),
        filename: 'program-poster.pdf',
      );
    } catch (error) {
      _showError('PDF export failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back)),
        title: Row(children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                  color: theme.colorScheme.secondary, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          const Text('Poster Studio'),
          const SizedBox(width: 9),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                  color: theme.colorScheme.secondary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(20)),
              child: Text('മലയാളം',
                  style: TextStyle(
                      color: theme.colorScheme.secondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w700))),
        ]),
        actions: [
          IconButton(
              tooltip: 'Toggle theme',
              onPressed: ThemeController.toggle,
              icon: const Icon(Icons.dark_mode_outlined))
        ],
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _participantsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          if (snapshot.hasError)
            return Center(
                child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Could not load accepted participants.\\n${snapshot.error}',
                        textAlign: TextAlign.center)));
          final participants = snapshot.data ?? const <Map<String, dynamic>>[];
          return Column(children: [
            Expanded(
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    children: [
                  Row(children: [
                    Expanded(
                        child: Text('Poster preview',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700))),
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                            color: theme.colorScheme.secondary
                                .withValues(alpha: .10),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text('${participants.length} accepted',
                            style: TextStyle(
                                color: theme.colorScheme.secondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700))),
                  ]),
                  const SizedBox(height: 10),
                  Text(_programName,
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 14),
                  Center(
                      child: RepaintBoundary(
                          key: _posterKey,
                          child: FittedBox(
                              fit: BoxFit.contain,
                              child: _PosterArtwork(
                                  location: _location,
                                  date: _date,
                                  time: _time,
                                  participants:
                                      participants.take(10).toList())))),
                  const SizedBox(height: 12),
                  Card(
                      child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Row(children: [
                            Icon(Icons.info_outline,
                                color: theme.colorScheme.secondary),
                            const SizedBox(width: 9),
                            Expanded(
                                child: Text(
                                    'The poster uses the selected program details and the first 10 accepted participants.',
                                    style: theme.textTheme.bodySmall)),
                          ]))),
                ])),
            SafeArea(
                top: false,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(children: [
                      Expanded(
                          child: _studioAction(
                              icon: Icons.image_outlined,
                              label: 'Share PNG',
                              color: theme.colorScheme.secondary,
                              onPressed: _busy ? null : _sharePng)),
                      const SizedBox(width: 9),
                      Expanded(
                          child: _studioAction(
                              icon: Icons.picture_as_pdf_outlined,
                              label: 'Share PDF',
                              color: theme.colorScheme.primary,
                              onPressed: _busy ? null : _sharePdf)),
                    ]))),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
          ]);
        },
      ),
      bottomNavigationBar: SafeArea(
          top: false,
          child: NavigationBar(
              height: 62,
              selectedIndex: 3,
              onDestinationSelected: (i) {
                if (i == 0) Navigator.pop(context);
              },
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.hub_outlined), label: 'Hub'),
                NavigationDestination(
                    icon: Icon(Icons.calendar_month_outlined),
                    label: 'Calendar'),
                NavigationDestination(
                    icon: Icon(Icons.add_circle_outline), label: 'Create'),
                NavigationDestination(
                    icon: Icon(Icons.palette), label: 'Poster'),
              ])),
    );
  }

  Widget _studioAction(
          {required IconData icon,
          required String label,
          required Color color,
          required VoidCallback? onPressed}) =>
      FilledButton.tonalIcon(
          onPressed: onPressed,
          icon: Icon(icon, color: color),
          label: Text(label),
          style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48), foregroundColor: color));
}

class _PosterArtwork extends StatelessWidget {
  static const double _canvasWidth = 1296;
  static const double _canvasHeight = 1213;
  static const String _troopName = 'തമ്മയി തിരുവാതിര സംഘം';
  static const String _presentingText = 'അവതരിപ്പിക്കുന്നു';

  final String location;
  final String date;
  final String time;
  final List<Map<String, dynamic>> participants;

  const _PosterArtwork({
    required this.location,
    required this.date,
    required this.time,
    required this.participants,
  });

  // Coordinates are measured against the 1296 x 1213 template image.
  // Each photo is inset from the baked-in gold oval border.
  static const List<Rect> _photoSlots = [
    Rect.fromLTWH(218, 270, 158, 194),
    Rect.fromLTWH(552, 296, 156, 174),
    Rect.fromLTWH(892, 270, 154, 194),
    Rect.fromLTWH(229, 495, 156, 188),
    Rect.fromLTWH(549, 498, 158, 190),
    Rect.fromLTWH(879, 495, 156, 188),
    Rect.fromLTWH(228, 709, 156, 190),
    Rect.fromLTWH(443, 706, 156, 190),
    Rect.fromLTWH(659, 706, 156, 190),
    Rect.fromLTWH(879, 709, 156, 190),
  ];

  static const _malayalamStyle = TextStyle(
    fontFamily: 'Noto Sans Malayalam',
    fontWeight: FontWeight.w800,
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _canvasWidth,
      height: _canvasHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/poster/poster_template_blank_panel.png',
            fit: BoxFit.fill,
          ),
          for (var index = 0;
              index < participants.length && index < 10;
              index++)
            Positioned.fromRect(
              rect: _photoSlots[index],
              child: _ParticipantPhoto(participant: participants[index]),
            ),
          // Green-marked field: program location.
          Positioned(
            left: 190,
            top: 936,
            width: 916,
            height: 42,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  location,
                  maxLines: 1,
                  style: _malayalamStyle.copyWith(
                    color: const Color(0xFFFFF5E8),
                    fontSize: 34,
                  ),
                ),
              ),
            ),
          ),
          // Blue-marked and white-marked fields: fixed troop name and intro.
          Positioned(
            left: 170,
            top: 979,
            width: 956,
            height: 48,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: RichText(
                  textAlign: TextAlign.center,
                  text: const TextSpan(
                    children: [
                      TextSpan(
                        text: _troopName,
                        style: TextStyle(
                          fontFamily: 'Noto Sans Malayalam',
                          color: Color(0xFFFFD82E),
                          fontSize: 34,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      TextSpan(
                        text: '  $_presentingText',
                        style: TextStyle(
                          fontFamily: 'Noto Sans Malayalam',
                          color: Color(0xFFFFF5E8),
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Cover the small remnant of the sample date text, keeping the gold
          // outline visible, then draw the current program date and time.
          Positioned(
            left: 420,
            top: 1092,
            width: 456,
            height: 42,
            child: Container(
              color: const Color(0xFF700B0E),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  [date, time]
                      .where((value) => value.trim().isNotEmpty)
                      .join('  '),
                  maxLines: 1,
                  style: _malayalamStyle.copyWith(
                    color: const Color(0xFFFFF7E8),
                    fontSize: 31,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParticipantPhoto extends StatelessWidget {
  final Map<String, dynamic> participant;

  const _ParticipantPhoto({required this.participant});

  @override
  Widget build(BuildContext context) {
    final avatarUrl = '${participant['avatar_url'] ?? ''}'.trim();
    final fullName = '${participant['full_name'] ?? ''}'.trim();
    final initials = fullName.isEmpty
        ? '?'
        : fullName.characters.take(1).toString().toUpperCase();

    if (avatarUrl.isEmpty) return _placeholder(initials);

    return ClipOval(
      child: Image.network(
        avatarUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _placeholder(initials),
      ),
    );
  }

  Widget _placeholder(String initials) {
    return ClipOval(
      child: Container(
        color: const Color(0xFFEBDDBF),
        alignment: Alignment.center,
        child: Text(
          initials,
          style: const TextStyle(
            color: Color(0xFF650D12),
            fontSize: 48,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
