import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'glass_surface.dart';
import 'models.dart';
import 'note_widgets.dart';
import 'svg_icons.dart';

class VoiceRecordDialog extends StatefulWidget {
  const VoiceRecordDialog({super.key});
  @override
  State<VoiceRecordDialog> createState() => _VoiceRecordDialogState();
}

class _VoiceRecordDialogState extends State<VoiceRecordDialog> with SingleTickerProviderStateMixin {
  final AudioRecorder _recorder = AudioRecorder();
  final SpeechToText _stt = SpeechToText();
  late final AnimationController _pulse;
  Timer? _timer;
  int _sec = 0;
  String _transcript = '';
  String? _filePath;
  bool _recording = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    _start();
  }

  Future<void> _start() async {
    try {
      if (await _recorder.hasPermission()) {
        final dir = await getApplicationDocumentsDirectory();
        final p = '${dir.path}/note_audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
        _filePath = p;
        await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: p);
        setState(() => _recording = true);
        _timer = Timer.periodic(const Duration(seconds: 1), (_) {
          if (mounted) setState(() => _sec++);
        });
      }
    } catch (_) {}
    try {
      final avail = await _stt.initialize();
      if (avail) {
        await _stt.listen(
          onResult: (r) {
            if (mounted) setState(() => _transcript = r.recognizedWords);
          },
          listenMode: ListenMode.dictation,
        );
      }
    } catch (_) {}
  }

  Future<void> _finish() async {
    _timer?.cancel();
    try {
      if (_stt.isListening) await _stt.stop();
    } catch (_) {}
    String? outPath = _filePath;
    try {
      if (_recording) outPath = await _recorder.stop() ?? _filePath;
    } catch (_) {}
    if (mounted) {
      Navigator.pop(context, (path: outPath, duration: _sec > 0 ? _sec : 1, transcript: _transcript.trim()));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: cs.surfaceContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('OpenNotes Voice', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _finish,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.08).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: 4)],
                  ),
                  child: Center(child: NotesSvg.icon(NotesSvg.mic, size: 36, color: cs.onPrimary)),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _transcript.isEmpty ? '•  •  •' : _transcript,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: cs.onSurface),
            ),
            const SizedBox(height: 10),
            Text('0:${_sec.toString().padLeft(2, '0')} · Tap mic to save', style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}


const MethodChannel _voiceChannel = MethodChannel('org.opennotes/voice');

class _NoteSnap {
  final String title;
  final String body;
  final List<ChecklistItem> checklist;
  final List<String> images;
  final List<DoodleStroke> strokes;
  final String? audioPath;
  _NoteSnap({
    required this.title,
    required this.body,
    required this.checklist,
    required this.images,
    required this.strokes,
    required this.audioPath,
  });
}

class NoteEditorScreen extends StatefulWidget {
  final NoteItem note;
  final NotesStore store;
  final bool openDrawingOnStart;
  final bool openImageOnStart;
  final bool openAudioOnStart;

  const NoteEditorScreen({
    super.key,
    required this.note,
    required this.store,
    this.openDrawingOnStart = false,
    this.openImageOnStart = false,
    this.openAudioOnStart = false,
  });

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late NoteItem _note;
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  final List<_NoteSnap> _undoStack = [];
  final List<_NoteSnap> _redoStack = [];
  bool _showFormatBar = false;
  bool _drawMode = false;
  bool _findMode = false;
  String _findQuery = '';
  String _brushTool = 'pen'; // 'pen', 'marker', 'highlighter', 'eraser'
  Color _brushColor = const Color(0xFFF0BD68);
  double _brushWidth = 4.5;
  double _brushOpacity = 1.0;
  List<Offset> _activeStroke = [];

  @override
  void initState() {
    super.initState();
    _note = widget.note;
    _titleCtrl = TextEditingController(text: _note.title);
    _bodyCtrl = TextEditingController(text: _note.body);
    _recordSnap();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.openDrawingOnStart) setState(() => _drawMode = true);
      if (widget.openImageOnStart) _pickImage(ImageSource.gallery);
      if (widget.openAudioOnStart) _recordVoice();
    });
  }

  @override
  void dispose() {
    _saveNote();
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  void _saveNote() {
    _note.title = _titleCtrl.text;
    _note.body = _bodyCtrl.text;
    if (!_note.isEmpty) {
      widget.store.upsertNote(_note);
    }
  }

  _NoteSnap _captureSnap() => _NoteSnap(
    title: _titleCtrl.text,
    body: _bodyCtrl.text,
    checklist: _note.checklist.map((c) => ChecklistItem(id: c.id, text: c.text, checked: c.checked)).toList(),
    images: List<String>.from(_note.imagePaths),
    strokes: List<DoodleStroke>.from(_note.doodleStrokes),
    audioPath: _note.audioPath,
  );

  void _applySnap(_NoteSnap s) {
    _titleCtrl.text = s.title;
    _bodyCtrl.text = s.body;
    _bodyCtrl.selection = TextSelection.collapsed(offset: _bodyCtrl.text.length);
    _note.title = s.title;
    _note.body = s.body;
    _note.checklist = s.checklist.map((c) => ChecklistItem(id: c.id, text: c.text, checked: c.checked)).toList();
    _note.imagePaths = List<String>.from(s.images);
    _note.doodleStrokes = List<DoodleStroke>.from(s.strokes);
    _note.audioPath = s.audioPath;
    _saveNote();
  }

  void _recordSnap() {
    _undoStack.add(_captureSnap());
    _redoStack.clear();
    if (_undoStack.length > 50) _undoStack.removeAt(0);
  }

  void _undo() {
    if (_undoStack.length > 1) {
      final cur = _undoStack.removeLast();
      _redoStack.add(cur);
      setState(() => _applySnap(_undoStack.last));
    }
  }

  void _redo() {
    if (_redoStack.isNotEmpty) {
      final next = _redoStack.removeLast();
      _undoStack.add(next);
      setState(() => _applySnap(next));
    }
  }

  Future<void> _pickImage(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, imageQuality: 88);
      if (f != null && mounted) {
        setState(() => _note.imagePaths.add(f.path));
        _recordSnap();
        _saveNote();
      }
    } catch (_) {}
  }

  Future<void> _recordVoice() async {
    if (Platform.isAndroid) {
      try {
        final spoken = await _voiceChannel.invokeMethod<String>('systemMic');
        if (spoken != null && spoken.trim().isNotEmpty && mounted) {
          setState(() {
            _bodyCtrl.text = _bodyCtrl.text.isEmpty ? spoken.trim() : '${_bodyCtrl.text}\n${spoken.trim()}';
          });
          _recordSnap();
          _saveNote();
          return;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    final res = await showDialog<({String? path, int duration, String transcript})>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const VoiceRecordDialog(),
    );
    if (res != null && mounted) {
      setState(() {
        if (res.path != null) {
          _note.audioPath = res.path;
          _note.audioDurationSec = res.duration;
        }
        if (res.transcript.isNotEmpty) {
          _bodyCtrl.text = _bodyCtrl.text.isEmpty ? res.transcript : '${_bodyCtrl.text}\n${res.transcript}';
        }
      });
      _recordSnap();
      _saveNote();
    }
  }

  void _openAddSheet() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(leading: NotesSvg.icon(NotesSvg.camera, color: cs.onSurface), title: const Text('Take photo'), onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.camera); }),
            ListTile(leading: NotesSvg.icon(NotesSvg.image, color: cs.onSurface), title: const Text('Add image'), onTap: () { Navigator.pop(ctx); _pickImage(ImageSource.gallery); }),
            ListTile(leading: NotesSvg.icon(NotesSvg.mic, color: cs.onSurface), title: const Text('Recording'), onTap: () { Navigator.pop(ctx); _recordVoice(); }),
            ListTile(leading: NotesSvg.icon(NotesSvg.drawPen, color: cs.onSurface), title: const Text('Drawing (over text)'), onTap: () { Navigator.pop(ctx); setState(() { _drawMode = true; _note.doodleOverText = true; }); }),
            ListTile(leading: NotesSvg.icon(NotesSvg.checkbox, color: cs.onSurface), title: Text(_note.isChecklist ? 'Hide checkboxes' : 'Checkboxes'), onTap: () {
              Navigator.pop(ctx);
              setState(() {
                _note.isChecklist = !_note.isChecklist;
                if (_note.isChecklist && _note.checklist.isEmpty) {
                  final lines = _bodyCtrl.text.split('\n').where((l) => l.trim().isNotEmpty).toList();
                  if (lines.isEmpty) {
                    _note.checklist.add(ChecklistItem(id: '${DateTime.now().microsecondsSinceEpoch}', text: ''));
                  } else {
                    for (final l in lines) {
                      _note.checklist.add(ChecklistItem(id: '${DateTime.now().microsecondsSinceEpoch}_${_note.checklist.length}', text: l));
                    }
                    _bodyCtrl.clear();
                  }
                }
              });
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openPaletteSheet() {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (_, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Color', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 54,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: NotePalette.darkColors.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final sel = _note.colorIndex == i;
                      return GestureDetector(
                        onTap: () { setState(() => _note.colorIndex = i); setSheet(() {}); _saveNote(); },
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: NotePalette.resolve(i, isDark),
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? cs.primary : cs.outlineVariant, width: sel ? 2.4 : 1.2),
                          ),
                          child: i == 0
                              ? Icon(Icons.format_color_reset_outlined, size: 20, color: cs.onSurface)
                              : (sel ? Icon(Icons.check, size: 20, color: cs.primary) : null),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Background', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 60,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: NotePalette.artBackgrounds.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      final art = NotePalette.artBackgrounds[i];
                      final sel = _note.bgArtId == art.id;
                      return GestureDetector(
                        onTap: () { setState(() => _note.bgArtId = art.id); setSheet(() {}); _saveNote(); },
                        child: Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: sel ? cs.primary : cs.outlineVariant, width: sel ? 2.4 : 1.2),
                          ),
                          child: ClipOval(
                            child: art.id.isEmpty
                                ? Icon(Icons.hide_image_outlined, size: 22, color: cs.onSurface)
                                : CustomPaint(painter: NoteArtPainter(artId: art.id, isDark: true)),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openMoreSheet() {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text('Edited ${_note.updatedAt.hour.toString().padLeft(2, '0')}:${_note.updatedAt.minute.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 14, color: cs.onSurfaceVariant)),
            ),
            ListTile(
              leading: NotesSvg.icon(NotesSvg.bellPlus, color: cs.onSurface),
              title: Text(_note.reminderAt == null ? 'Reminder' : 'Reminder set (${_note.reminderAt!.month}/${_note.reminderAt!.day})'),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await showDatePicker(context: context, firstDate: DateTime.now(), lastDate: DateTime(2030), initialDate: DateTime.now().add(const Duration(days: 1)));
                if (picked != null && mounted) { setState(() => _note.reminderAt = picked); _saveNote(); }
              },
            ),
            ListTile(leading: const Icon(Icons.search), title: const Text('Find in note'), onTap: () { Navigator.pop(ctx); setState(() => _findMode = !_findMode); }),
            ListTile(
              leading: NotesSvg.icon(NotesSvg.copy, color: cs.onSurface),
              title: const Text('Make a copy'),
              onTap: () {
                Navigator.pop(ctx);
                widget.store.upsertNote(_note.copyWithNewId());
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Note duplicated')));
              },
            ),
            if (widget.store.enableSharing)
              ListTile(
                leading: NotesSvg.icon(NotesSvg.share, color: cs.onSurface),
                title: const Text('Send'),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Note ready to share')));
                },
              ),
            ListTile(
              leading: NotesSvg.icon(NotesSvg.label, color: cs.onSurface),
              title: const Text('Labels'),
              onTap: () { Navigator.pop(ctx); _openLabelsDialog(); },
            ),
            ListTile(
              leading: NotesSvg.icon(NotesSvg.trash, color: cs.onSurface),
              title: const Text('Delete'),
              onTap: () {
                Navigator.pop(ctx);
                _note.trashed = true;
                _saveNote();
                Navigator.pop(context);
              },
            ),
            ListTile(
              leading: NotesSvg.icon(NotesSvg.help, color: cs.onSurface),
              title: const Text('Help & feedback'),
              onTap: () { Navigator.pop(ctx); },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openLabelsDialog() {
    final addCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, setDlg) => AlertDialog(
          title: const Text('Labels'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: TextField(controller: addCtrl, decoration: const InputDecoration(hintText: 'New label...', isDense: true))),
                    IconButton(
                      icon: const Icon(Icons.add_circle),
                      onPressed: () {
                        final t = addCtrl.text.trim();
                        if (t.isNotEmpty && !widget.store.labels.contains(t)) {
                          widget.store.labels.add(t);
                          _note.labels.add(t);
                          addCtrl.clear();
                          widget.store.save();
                          setState(() {});
                          setDlg(() {});
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final lbl in List<String>.from(widget.store.labels))
                  Row(
                    children: [
                      Checkbox(
                        value: _note.labels.contains(lbl),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) { _note.labels.add(lbl); } else { _note.labels.remove(lbl); }
                          });
                          setDlg(() {});
                          _saveNote();
                        },
                      ),
                      Expanded(child: Text(lbl)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          widget.store.labels.remove(lbl);
                          _note.labels.remove(lbl);
                          widget.store.save();
                          setState(() {});
                          setDlg(() {});
                        },
                      ),
                    ],
                  ),
              ],
            ),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = NotePalette.resolve(_note.colorIndex, isDark);
    final g = widget.store.glassConfig;

    final bodyFontSize = _note.headingLevel == 1 ? 22.0 : _note.headingLevel == 2 ? 18.5 : 15.5;
    final bodyStyle = TextStyle(
      fontSize: bodyFontSize,
      fontWeight: (_note.isBold || _note.headingLevel > 0) ? FontWeight.w700 : FontWeight.w400,
      fontStyle: _note.isItalic ? FontStyle.italic : FontStyle.normal,
      decoration: TextDecoration.combine([
        if (_note.isUnderline) TextDecoration.underline,
        if (_note.isStrikethrough) TextDecoration.lineThrough,
      ]),
    );

    Widget topBtn(String svg, VoidCallback onTap, {bool active = false}) {
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: GlassSurface(
          config: g,
          elementKey: 'viewer',
          borderRadius: BorderRadius.circular(14),
          fallbackColor: active ? cs.secondaryContainer : cs.surfaceContainerHighest,
          fallbackElevation: 0,
          onTap: onTap,
          child: SizedBox(width: 40, height: 40, child: Center(child: NotesSvg.icon(svg, size: 20, color: active ? cs.onSecondaryContainer : cs.onSurface))),
        ),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { _saveNote(); Navigator.pop(context); }),
        actions: [
          topBtn(_note.pinned ? NotesSvg.pinFilled : NotesSvg.pin, () { setState(() => _note.pinned = !_note.pinned); _saveNote(); }, active: _note.pinned),
          topBtn(NotesSvg.personAdd, () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Collaborators saved locally')))),
          topBtn(NotesSvg.archive, () { _note.archived = !_note.archived; _saveNote(); Navigator.pop(context); }, active: _note.archived),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_note.bgArtId.isNotEmpty)
            Positioned.fill(child: CustomPaint(painter: NoteArtPainter(artId: _note.bgArtId, isDark: isDark))),
          Column(
            children: [
              if (_findMode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Find in note...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _findMode = false; _findQuery = ''; })),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _findQuery = v),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  physics: _drawMode ? const NeverScrollableScrollPhysics() : const AlwaysScrollableScrollPhysics(),
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 6, 18, 120),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        if (_note.imagePaths.isNotEmpty) ...[
                          for (final img in _note.imagePaths)
                            if (File(img).existsSync())
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(File(img), fit: BoxFit.cover)),
                              ),
                        ],
                        if (_note.doodleStrokes.isNotEmpty && !_note.doodleOverText)
                          Container(
                            height: 210,
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: CustomPaint(painter: DoodleCanvasPainter(_note.doodleStrokes)),
                            ),
                          ),
                        TextField(
                          controller: _titleCtrl,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                          decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none),
                          onChanged: (_) => _saveNote(),
                        ),
                        if (_note.isChecklist) ...[
                          for (int i = 0; i < _note.checklist.length; i++)
                            Row(
                              children: [
                                Checkbox(
                                  value: _note.checklist[i].checked,
                                  onChanged: (v) {
                                    setState(() {
                                      _note.checklist[i].checked = v == true;
                                      if (widget.store.moveCheckedToBottom) {
                                        _note.checklist.sort((a, b) => (a.checked ? 1 : 0).compareTo(b.checked ? 1 : 0));
                                      }
                                    });
                                    _saveNote();
                                  },
                                ),
                                Expanded(
                                  child: TextFormField(
                                    key: ValueKey(_note.checklist[i].id),
                                    initialValue: _note.checklist[i].text,
                                    style: TextStyle(decoration: _note.checklist[i].checked ? TextDecoration.lineThrough : null),
                                    decoration: const InputDecoration(hintText: 'List item', border: InputBorder.none),
                                    onChanged: (v) { _note.checklist[i].text = v; _saveNote(); },
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () { setState(() => _note.checklist.removeAt(i)); _saveNote(); },
                                ),
                              ],
                            ),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                final item = ChecklistItem(id: '${DateTime.now().microsecondsSinceEpoch}', text: '');
                                if (widget.store.addNewItemsToBottom) {
                                  _note.checklist.add(item);
                                } else {
                                  _note.checklist.insert(0, item);
                                }
                              });
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('List item'),
                          ),
                        ] else
                          TextField(
                            controller: _bodyCtrl,
                            maxLines: null,
                            minLines: 8,
                            style: bodyStyle,
                            decoration: const InputDecoration(hintText: 'Note', border: InputBorder.none),
                            onChanged: (v) { _recordSnap(); _saveNote(); },
                          ),
                        if (_findQuery.isNotEmpty && _bodyCtrl.text.toLowerCase().contains(_findQuery.toLowerCase()))
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text('Found "${_findQuery}" in note', style: TextStyle(fontSize: 12, color: cs.primary, fontWeight: FontWeight.w600)),
                          ),
                        if (_note.audioPath != null && _note.audioPath!.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          SquigglyAudioPlayer(
                            audioPath: _note.audioPath!,
                            durationSec: _note.audioDurationSec,
                            onDelete: () { setState(() { _note.audioPath = null; _note.audioDurationSec = 0; }); _saveNote(); },
                          ),
                        ],
                        if (_note.labels.isNotEmpty || _note.reminderAt != null) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              if (_note.reminderAt != null)
                                Chip(avatar: const Icon(Icons.alarm, size: 16), label: Text('${_note.reminderAt!.month}/${_note.reminderAt!.day}')),
                              for (final l in _note.labels)
                                Chip(label: Text(l)),
                            ],
                          ),
                        ],
                          ],
                        ),
                      ),
                      if (_note.doodleOverText || _drawMode)
                        Positioned.fill(
                          child: IgnorePointer(
                            ignoring: !_drawMode,
                            child: GestureDetector(
                              onPanStart: (d) {
                                if (_brushTool == 'eraser') {
                                  setState(() {
                                    _note.doodleStrokes.removeWhere((s) => s.points.any((pt) => (pt - d.localPosition).distance < 22));
                                  });
                                } else {
                                  setState(() => _activeStroke = [d.localPosition]);
                                }
                              },
                              onPanUpdate: (d) {
                                if (_brushTool == 'eraser') {
                                  setState(() {
                                    _note.doodleStrokes.removeWhere((s) => s.points.any((pt) => (pt - d.localPosition).distance < 22));
                                  });
                                } else {
                                  setState(() => _activeStroke.add(d.localPosition));
                                }
                              },
                              onPanEnd: (_) {
                                if (_brushTool == 'eraser') {
                                  _recordSnap();
                                  _saveNote();
                                } else if (_activeStroke.length > 1) {
                                  setState(() {
                                    _note.doodleStrokes.add(DoodleStroke(
                                      points: List.from(_activeStroke),
                                      colorValue: _brushColor.value,
                                      width: _brushWidth,
                                      opacity: _brushOpacity,
                                    ));
                                    _activeStroke = [];
                                  });
                                  _recordSnap();
                                  _saveNote();
                                }
                              },
                              child: CustomPaint(
                                painter: DoodleCanvasPainter([
                                  ..._note.doodleStrokes,
                                  if (_activeStroke.length > 1)
                                    DoodleStroke(points: _activeStroke, colorValue: _brushColor.value, width: _brushWidth, opacity: _brushOpacity),
                                ]),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_drawMode)
                Container(
                  color: cs.surfaceContainer,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          for (final t in [
                            (id: 'pen', label: 'Pen', w: 3.5, op: 1.0),
                            (id: 'marker', label: 'Marker', w: 9.0, op: 0.92),
                            (id: 'highlighter', label: 'Highlight', w: 18.0, op: 0.36),
                            (id: 'eraser', label: 'Eraser', w: 18.0, op: 1.0),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(t.label, style: const TextStyle(fontSize: 12)),
                                selected: _brushTool == t.id,
                                onSelected: (_) => setState(() {
                                  _brushTool = t.id;
                                  _brushWidth = t.w;
                                  _brushOpacity = t.op;
                                }),
                              ),
                            ),
                          const Spacer(),
                          FilledButton.tonal(onPressed: () => setState(() => _drawMode = false), child: const Text('Done')),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final c in const [Color(0xFFF0BD68), Colors.white, Color(0xFFEF4444), Color(0xFF60A5FA), Color(0xFF34D399), Color(0xFFF472B6), Color(0xFFA78BFA), Colors.black])
                            GestureDetector(
                              onTap: () => setState(() { _brushColor = c; if (_brushTool == 'eraser') _brushTool = 'pen'; }),
                              child: Container(
                                margin: const EdgeInsets.only(right: 7),
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: _brushColor == c ? cs.primary : Colors.grey, width: 2)),
                              ),
                            ),
                          Expanded(child: Slider(value: _brushWidth.clamp(2, 26), min: 2, max: 26, onChanged: (v) => setState(() => _brushWidth = v))),
                          SizedBox(width: 80, child: Slider(value: _brushOpacity.clamp(0.15, 1.0), min: 0.15, max: 1.0, onChanged: (v) => setState(() => _brushOpacity = v))),
                        ],
                      ),
                    ],
                  ),
                ),
              if (_showFormatBar)
                Container(
                  color: cs.surfaceContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ChoiceChip(label: const Text('H1'), selected: _note.headingLevel == 1, onSelected: (_) => setState(() => _note.headingLevel = _note.headingLevel == 1 ? 0 : 1)),
                        const SizedBox(width: 6),
                        ChoiceChip(label: const Text('H2'), selected: _note.headingLevel == 2, onSelected: (_) => setState(() => _note.headingLevel = _note.headingLevel == 2 ? 0 : 2)),
                        const SizedBox(width: 6),
                        ChoiceChip(label: const Text('Aa'), selected: _note.headingLevel == 0, onSelected: (_) => setState(() => _note.headingLevel = 0)),
                        const SizedBox(width: 10),
                        IconButton(icon: const Icon(Icons.format_bold), color: _note.isBold ? cs.primary : null, onPressed: () => setState(() => _note.isBold = !_note.isBold)),
                        IconButton(icon: const Icon(Icons.format_italic), color: _note.isItalic ? cs.primary : null, onPressed: () => setState(() => _note.isItalic = !_note.isItalic)),
                        IconButton(icon: const Icon(Icons.format_underline), color: _note.isUnderline ? cs.primary : null, onPressed: () => setState(() => _note.isUnderline = !_note.isUnderline)),
                        IconButton(icon: const Icon(Icons.strikethrough_s), color: _note.isStrikethrough ? cs.primary : null, onPressed: () => setState(() => _note.isStrikethrough = !_note.isStrikethrough)),
                      ],
                    ),
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                  child: Row(
                    children: [
                      _bottomCircleBtn(g, cs, NotesSvg.addBox, _openAddSheet),
                      const SizedBox(width: 8),
                      _bottomCircleBtn(g, cs, NotesSvg.palette, _openPaletteSheet),
                      const SizedBox(width: 8),
                      _bottomCircleBtn(g, cs, NotesSvg.formatA, () => setState(() => _showFormatBar = !_showFormatBar), active: _showFormatBar),
                      const Spacer(),
                      _bottomCircleBtn(g, cs, NotesSvg.undo, _undo),
                      const SizedBox(width: 8),
                      _bottomCircleBtn(g, cs, NotesSvg.redo, _redo),
                      const SizedBox(width: 8),
                      GlassSurface(
                        config: g,
                        elementKey: 'viewer',
                        isCircle: true,
                        fallbackColor: cs.surfaceContainerHighest,
                        fallbackElevation: 0,
                        onTap: _openMoreSheet,
                        child: const SizedBox(width: 42, height: 42, child: Icon(Icons.more_vert, size: 20)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomCircleBtn(GlassConfig g, ColorScheme cs, String svg, VoidCallback onTap, {bool active = false}) {
    return GlassSurface(
      config: g,
      elementKey: 'viewer',
      isCircle: true,
      fallbackColor: active ? cs.secondaryContainer : cs.surfaceContainerHighest,
      fallbackElevation: 0,
      onTap: onTap,
      child: SizedBox(width: 42, height: 42, child: Center(child: NotesSvg.icon(svg, size: 20, color: active ? cs.onSecondaryContainer : cs.onSurface))),
    );
  }
}
