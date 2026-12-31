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

/// Poster renderer for a single selected program.
/// Participant ordering is enforced by the database RPC and re-applied here.
class PosterGeneratorPage extends StatefulWidget {
  final Map<String, dynamic> program;
  const PosterGeneratorPage({super.key, required this.program});

  @override
  State<PosterGeneratorPage> createState() => _PosterGeneratorPageState();
}

class _PosterGeneratorPageState extends State<PosterGeneratorPage> {
  final _posterKey = GlobalKey();
  late Future<List<Map<String, dynamic>>> _participantsFuture;
  bool _busy = false;
  String? _backgroundUrl;

  SupabaseClient get _supabase => Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _participantsFuture = _loadParticipants();
  }

  Future<void> _generateAiBackground() async {
    setState(() => _busy = true);
    try {
      final response = await _supabase.functions.invoke(
        'generate-poster-background',
        body: {'program_id': widget.program['id']},
      );
      final data = response.data;
      if (response.status < 200 || response.status >= 300) {
        throw Exception(data is Map ? (data['error'] ?? 'AI generation failed') : 'AI generation failed');
      }
      if (data is! Map || data['background_url'] == null) {
        throw Exception('Gemini did not return a background URL.');
      }
      if (!mounted) return;
      setState(() => _backgroundUrl = data['background_url'].toString());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('AI background generated successfully.')),
      );
    } catch (e) {
      _showError('AI background generation failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<Map<String, dynamic>>> _loadParticipants() async {
    final rows = await _supabase.rpc(
      'get_program_poster_participants',
      params: {'p_program_id': widget.program['id']},
    );
    final people = List<Map<String, dynamic>>.from(rows as List);
    people.sort((a, b) {
      final aa = DateTime.tryParse('${a['accepted_at'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bb = DateTime.tryParse('${b['accepted_at'] ?? ''}') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final byAccepted = aa.compareTo(bb);
      if (byAccepted != 0) return byAccepted;
      return '${a['user_id'] ?? ''}'.compareTo('${b['user_id'] ?? ''}');
    });
    return people;
  }

  String get _programName => '${widget.program['name'] ?? widget.program['program_name'] ?? 'Program'}';
  String get _location => '${widget.program['location'] ?? ''}'.trim();
  Map<String, dynamic> get _temple =>
      widget.program['temples'] is Map
          ? Map<String, dynamic>.from(widget.program['temples'] as Map)
          : <String, dynamic>{};
  String get _templeName => '${_temple['temple_name'] ?? ''}'.trim();
  String get _lordName => '${_temple['lord_name'] ?? ''}'.trim();
  String get _date {
    final raw = '${widget.program['program_date'] ?? ''}';
    final value = DateTime.tryParse(raw);
    return value == null ? raw : DateFormat('dd MMMM yyyy').format(value);
  }
  String get _time {
    final raw = '${widget.program['start_time'] ?? ''}';
    final parts = raw.split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return raw;
    final t = TimeOfDay(hour: hour, minute: minute);
    return t.format(context);
  }

  Future<Uint8List> _capturePoster() async {
    // Preload remote portraits so the exported image does not capture placeholders
    // merely because a profile image had not completed loading yet.
    final people = await _participantsFuture;
    final generatedBackground = _backgroundUrl;
    if (generatedBackground != null && generatedBackground.isNotEmpty) {
      try {
        await precacheImage(NetworkImage(generatedBackground), context);
      } catch (_) {
        throw Exception('Generated poster background could not be loaded.');
      }
    }
    for (final person in people) {
      final url = '${person['avatar_url'] ?? ''}'.trim();
      if (url.isNotEmpty) {
        try {
          await precacheImage(NetworkImage(url), context);
        } catch (_) {
          // The poster intentionally falls back to initials for unavailable photos.
        }
      }
    }
    await WidgetsBinding.instance.endOfFrame;
    final boundary = _posterKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) throw Exception('Poster preview is not ready.');
    final image = await boundary.toImage(pixelRatio: 3.1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw Exception('Could not render the poster image.');
    return data.buffer.asUint8List();
  }

  Future<void> _sharePng() async {
    setState(() => _busy = true);
    try {
      final bytes = await _capturePoster();
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'program-poster.png')],
        fileNameOverrides: ['program-poster.png'],
        text: _programName,
      ));
    } catch (e) {
      _showError('PNG export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf() async {
    setState(() => _busy = true);
    try {
      final png = await _capturePoster();
      final doc = pw.Document();
      final image = pw.MemoryImage(png);
      doc.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ));
      await Printing.sharePdf(bytes: await doc.save(), filename: 'program-poster.pdf');
    } catch (e) {
      _showError('PDF export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Poster generator')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _participantsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Could not load accepted participants.\n${snapshot.error}', textAlign: TextAlign.center),
            ));
          }
          final people = snapshot.data ?? const <Map<String, dynamic>>[];
          return Column(children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: _posterKey,
                      child: _PosterArtwork(
                        programName: _programName,
                        date: _date,
                        time: _time,
                        location: _location,
                        participants: people,
                        backgroundUrl: _backgroundUrl,
                        templeName: _templeName,
                        lordName: _lordName,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _generateAiBackground,
                        icon: const Icon(Icons.auto_awesome),
                        label: Text(_backgroundUrl == null ? 'Generate Gemini AI Background' : 'Regenerate AI Background'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: _busy ? null : _sharePng,
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Share PNG'),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton.icon(
                    onPressed: _busy ? null : _sharePdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Share PDF'),
                  )),
                    ]),
                  ],
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(minHeight: 2),
          ]);
        },
      ),
    );
  }
}

class _PosterArtwork extends StatelessWidget {
  final String programName;
  final String date;
  final String time;
  final String location;
  final List<Map<String, dynamic>> participants;
  final String? backgroundUrl;
  final String templeName;
  final String lordName;

  const _PosterArtwork({
    required this.programName,
    required this.date,
    required this.time,
    required this.location,
    required this.participants,
    required this.backgroundUrl,
    required this.templeName,
    required this.lordName,
  });

  static const ivory = Color(0xFFFFF7E5);
  static const maroon = Color(0xFF650D12);
  static const gold = Color(0xFFC99A36);
  static const brown = Color(0xFF401A16);

  int get _columns {
    final n = participants.length;
    if (n <= 1) return 1;
    if (n <= 4) return 2;
    if (n <= 9) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    // Fixed A-series portrait aspect ratio. FittedBox scales this same layout for preview.
    return SizedBox(
      width: 794,
      child: AspectRatio(
        aspectRatio: 210 / 297,
        child: Container(
          decoration: BoxDecoration(
            color: ivory,
            image: backgroundUrl == null || backgroundUrl!.isEmpty
                ? null
                : DecorationImage(
                    image: NetworkImage(backgroundUrl!),
                    fit: BoxFit.cover,
                  ),
            border: Border.all(color: maroon, width: 12),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 5))],
          ),
          child: Container(
            margin: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: backgroundUrl == null ? ivory : const Color(0xDFFFF7E5),
              border: Border.all(color: gold, width: 2),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
              child: Column(children: [
                const Text('✦  ❀  ✦  ❀  ✦', style: TextStyle(color: gold, fontSize: 22, letterSpacing: 5)),
                if (templeName.isNotEmpty || lordName.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    [templeName, lordName].where((v) => v.isNotEmpty).join(' • '),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontFamily: 'Noto Sans Malayalam',
                      color: maroon,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(programName,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.visible,
                  style: const TextStyle(fontFamily: 'Noto Sans Malayalam', color: maroon, fontSize: 38, height: 1.2, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                Container(width: 220, height: 2, color: gold),
                const SizedBox(height: 16),
                _metadata(Icons.calendar_month, date),
                const SizedBox(height: 8),
                _metadata(Icons.access_time, time),
                if (location.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _metadata(Icons.location_on_outlined, location),
                ],
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: maroon, borderRadius: BorderRadius.circular(22), border: Border.all(color: gold, width: 3)),
                  child: Text('പങ്കെടുക്കുന്നവർ  •  ${participants.length}', textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'Noto Sans Malayalam', color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
                ),
                const SizedBox(height: 18),
                Expanded(child: participants.isEmpty
                  ? const Center(child: Text('No accepted participants', style: TextStyle(color: brown, fontSize: 18)))
                  : GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: _columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 12,
                        childAspectRatio: participants.length <= 3
                            ? .82
                            : participants.length <= 6
                                ? .95
                                : participants.length <= 12
                                    ? 1.12
                                    : 1.28,
                      ),
                      itemCount: participants.length,
                      itemBuilder: (context, index) => _ParticipantPortrait(participant: participants[index], count: participants.length),
                    )),
                const SizedBox(height: 10),
                Container(height: 3, width: double.infinity, color: gold),
                const SizedBox(height: 9),
                const Text('❀  ✦  ❀', style: TextStyle(color: maroon, fontSize: 22, letterSpacing: 4)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metadata(IconData icon, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [Icon(icon, color: maroon, size: 20), const SizedBox(width: 8), Flexible(
      child: Text(value, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontFamily: 'Noto Sans Malayalam', color: brown, fontSize: 17, fontWeight: FontWeight.w600)),
    )],
  );
}


class _ParticipantPortrait extends StatelessWidget {
  final Map<String, dynamic> participant;
  final int count;

  const _ParticipantPortrait({
    required this.participant,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    final name = '${participant['full_name'] ?? ''}'.trim();
    final avatar = '${participant['avatar_url'] ?? ''}'.trim();

    final initials = name.isEmpty
        ? '?'
        : name.characters.take(1).toString().toUpperCase();

    final portraitHeight = count <= 3
        ? 150.0
        : count <= 6
            ? 105.0
            : count <= 12
                ? 78.0
                : 58.0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          height: portraitHeight,
          width: double.infinity,
          child: CustomPaint(
            painter: _OvalPortraitBorder(),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: ClipOval(
                child: avatar.isEmpty
                    ? _placeholder(initials)
                    : Image.network(
                        avatar,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _placeholder(initials),
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          name.isEmpty ? 'Participant' : name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Noto Sans Malayalam',
            color: _PosterArtwork.brown,
            fontSize: count > 12
                ? 9
                : count > 6
                    ? 10
                    : 12,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
      ],
    );
  }

  Widget _placeholder(String initials) => Container(
        color: const Color(0xFFF1E2C5),
        alignment: Alignment.center,
        child: Text(
          initials,
          style: const TextStyle(
            color: _PosterArtwork.maroon,
            fontSize: 30,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
}

class _OvalPortraitBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _PosterArtwork.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final rect = Offset.zero & size;
    canvas.drawOval(rect.deflate(1.5), paint);
  }

  @override
  bool shouldRepaint(covariant _OvalPortraitBorder oldDelegate) {
    return false;
  }
}
