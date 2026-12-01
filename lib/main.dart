import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass_surface.dart';
import 'models.dart';
import 'note_editor.dart';
import 'note_widgets.dart';
import 'settings_screen.dart';
import 'svg_icons.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  ));
  runApp(const OpenNotesApp());
}

class OpenNotesApp extends StatefulWidget {
  const OpenNotesApp({super.key});
  @override
  State<OpenNotesApp> createState() => _OpenNotesAppState();
}

class _OpenNotesAppState extends State<OpenNotesApp> {
  final NotesStore store = NotesStore();

  @override
  void initState() {
    super.initState();
    store.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, __) {
        final darkScheme = ColorScheme.dark(
          primary: store.accentColor,
          onPrimary: const Color(0xFF1A1108),
          secondary: store.accentColor,
          onSecondary: const Color(0xFF1A1108),
          secondaryContainer: const Color(0xFF664300),
          onSecondaryContainer: const Color(0xFFFCE2C0),
          surface: const Color(0xFF1A1108),
          surfaceContainer: const Color(0xFF241A10),
          surfaceContainerHighest: const Color(0xFF2F251A),
          onSurface: const Color(0xFFEFE3D6),
          onSurfaceVariant: const Color(0xFFCBBBA9),
          outlineVariant: const Color(0xFF473A2C),
        );

        final lightAccent = store.accentColor == const Color(0xFFF0BD68) ? const Color(0xFF9A5B13) : store.accentColor;
        final lightScheme = ColorScheme.light(
          primary: lightAccent,
          onPrimary: Colors.white,
          secondary: lightAccent,
          onSecondary: Colors.white,
          secondaryContainer: const Color(0xFFFCE8D2),
          onSecondaryContainer: const Color(0xFF3E260B),
          surface: const Color(0xFFFFFFFF),
          surfaceContainer: const Color(0xFFFDF8F2),
          surfaceContainerHighest: const Color(0xFFF4ECE2),
          onSurface: const Color(0xFF1F1B16),
          onSurfaceVariant: const Color(0xFF6B5D4F),
          outlineVariant: const Color(0xFFDCD2C6),
        );

        return MaterialApp(
          title: 'OpenNotes',
          debugShowCheckedModeBanner: false,
          themeMode: store.themeMode,
          theme: ThemeData(useMaterial3: true, colorScheme: lightScheme, scaffoldBackgroundColor: lightScheme.surface),
          darkTheme: ThemeData(useMaterial3: true, colorScheme: darkScheme, scaffoldBackgroundColor: darkScheme.surface),
          home: NotesHomeScreen(store: store),
        );
      },
    );
  }
}

class NotesHomeScreen extends StatefulWidget {
  final NotesStore store;
  const NotesHomeScreen({super.key, required this.store});
  @override
  State<NotesHomeScreen> createState() => _NotesHomeScreenState();
}

class _NotesHomeScreenState extends State<NotesHomeScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String _section = 'notes'; // 'notes', 'reminders', 'archive', 'trash', or 'label:<name>'
  String _searchQuery = '';
  bool _fabOpen = false;

  List<NoteItem> get _filteredNotes {
    final q = _searchQuery.trim().toLowerCase();
    var list = widget.store.notes.where((n) {
      if (_section == 'trash') return n.trashed;
      if (n.trashed) return false;
      if (_section == 'archive') return n.archived;
      if (n.archived) return false;
      if (_section == 'reminders') return n.reminderAt != null;
      if (_section.startsWith('label:')) {
        final lbl = _section.substring(6);
        return n.labels.contains(lbl);
      }
      return true;
    }).where((n) {
      if (q.isEmpty) return true;
      return n.title.toLowerCase().contains(q) ||
          n.body.toLowerCase().contains(q) ||
          n.checklist.any((c) => c.text.toLowerCase().contains(q)) ||
          n.labels.any((l) => l.toLowerCase().contains(q));
    }).toList();

    if (widget.store.sortBy == 'created') {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else if (widget.store.sortBy == 'modified') {
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    list.sort((a, b) => (b.pinned ? 1 : 0).compareTo(a.pinned ? 1 : 0));
    return list;
  }

  void _openEditor(NoteItem note, {bool draw = false, bool img = false, bool audio = false}) {
    setState(() => _fabOpen = false);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditorScreen(
          note: note,
          store: widget.store,
          openDrawingOnStart: draw,
          openImageOnStart: img,
          openAudioOnStart: audio,
        ),
      ),
    );
  }

  void _createNew({bool isList = false, bool draw = false, bool img = false, bool audio = false}) {
    final n = NoteItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      isChecklist: isList,
      checklist: isList ? [ChecklistItem(id: '${DateTime.now().microsecondsSinceEpoch}_0', text: '')] : [],
      doodleOverText: draw,
    );
    _openEditor(n, draw: draw, img: img, audio: audio);
  }

  void _openSortSheet() {
    final cs = Theme.of(context).colorScheme;
    final s = widget.store;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 8, bottom: 12),
                child: Text('Sort by', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
              for (final opt in [
                (id: 'custom', label: 'Custom (Default)'),
                (id: 'created', label: 'Date created'),
                (id: 'modified', label: 'Date modified'),
              ])
                GestureDetector(
                  onTap: () { s.sortBy = opt.id; s.save(); Navigator.pop(ctx); },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: s.sortBy == opt.id ? cs.secondaryContainer.withValues(alpha: 0.55) : Colors.transparent,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      children: [
                        SizedBox(width: 28, child: s.sortBy == opt.id ? Icon(Icons.check, size: 20, color: cs.primary) : null),
                        Text(opt.label, style: TextStyle(fontSize: 16, fontWeight: s.sortBy == opt.id ? FontWeight.w600 : FontWeight.w400)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAccountSheet() {
    final cs = Theme.of(context).colorScheme;
    final s = widget.store;
    showModalBottomSheet(
      context: context,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: cs.secondaryContainer,
                  backgroundImage: s.googleUser?.photoUrl != null ? NetworkImage(s.googleUser!.photoUrl!) : null,
                  child: s.googleUser?.photoUrl == null ? Text((s.googleUser?.name ?? 'O')[0].toUpperCase()) : null,
                ),
                title: Text(s.googleUser?.name ?? 'Local OpenNotes'),
                subtitle: Text(s.googleUser?.email ?? 'Signed out · Tap below to sign in'),
              ),
              const SizedBox(height: 10),
              if (s.googleUser == null)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final err = await s.signInBrowser();
                      if (err != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                      }
                    },
                    child: const Text('Sign in with Google'),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(onPressed: () { s.signOutGoogle(); Navigator.pop(ctx); }, child: const Text('Sign out')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCreateLabelDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create new label'),
        content: TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Label name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isNotEmpty && !widget.store.labels.contains(t)) {
                widget.store.labels.add(t);
                widget.store.save();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem(ColorScheme cs, String id, String svg, String title, {VoidCallback? customTap}) {
    final sel = _section == id;
    return Padding(
      padding: const EdgeInsets.only(right: 12, bottom: 2),
      child: Material(
        color: sel ? cs.secondaryContainer : Colors.transparent,
        borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
        child: InkWell(
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
          onTap: customTap ?? () {
            setState(() => _section = id);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: Row(
              children: [
                NotesSvg.icon(svg, size: 22, color: sel ? cs.onSecondaryContainer : cs.onSurface),
                const SizedBox(width: 16),
                Text(title, style: TextStyle(fontSize: 15, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, color: sel ? cs.onSecondaryContainer : cs.onSurface)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoteCard(ColorScheme cs, bool isDark, NoteItem n) {
    final cardColor = NotePalette.resolve(n.colorIndex, isDark);
    return GestureDetector(
      onTap: () => _openEditor(n),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cs.outlineVariant, width: 1.0),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13.5),
          child: Stack(
            children: [
              if (n.bgArtId.isNotEmpty)
                Positioned.fill(child: CustomPaint(painter: NoteArtPainter(artId: n.bgArtId, isDark: isDark))),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (n.imagePaths.isNotEmpty && File(n.imagePaths.first).existsSync())
                    Image.file(File(n.imagePaths.first), width: double.infinity, height: 150, fit: BoxFit.cover),
                  if (n.doodleStrokes.isNotEmpty)
                    Container(
                      height: 110,
                      width: double.infinity,
                      color: n.doodleOverText ? Colors.transparent : Colors.white,
                      child: CustomPaint(painter: DoodleCanvasPainter(n.doodleStrokes)),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (n.title.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(n.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600)),
                          ),
                        if (n.isChecklist) ...[
                          for (final c in n.checklist.take(8))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(c.checked ? Icons.check_box_outlined : Icons.check_box_outline_blank, size: 17, color: cs.onSurfaceVariant),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      c.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 14, decoration: c.checked ? TextDecoration.lineThrough : null),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (n.checklist.length > 8) Text('...', style: TextStyle(color: cs.onSurfaceVariant)),
                        ] else if (n.body.isNotEmpty)
                          Text(n.body, maxLines: 8, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, height: 1.35)),
                        if (n.audioPath != null && n.audioPath!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SquigglyAudioPlayer(audioPath: n.audioPath!, durationSec: n.audioDurationSec, compact: true),
                        ],
                        if (n.labels.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final l in n.labels.take(3))
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(color: cs.surfaceContainerHighest.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(10)),
                                  child: Text(l, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMasonry(ColorScheme cs, bool isDark, List<NoteItem> items) {
    final left = <NoteItem>[];
    final right = <NoteItem>[];
    for (int i = 0; i < items.length; i++) {
      if (i.isEven) { left.add(items[i]); } else { right.add(items[i]); }
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: [for (final n in left) _buildNoteCard(cs, isDark, n)])),
        const SizedBox(width: 10),
        Expanded(child: Column(children: [for (final n in right) _buildNoteCard(cs, isDark, n)])),
      ],
    );
  }

  Widget _speedDialPill(ColorScheme cs, String svg, String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        elevation: 6,
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(28),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                NotesSvg.icon(svg, size: 20, color: cs.onSecondaryContainer),
                const SizedBox(width: 12),
                Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: cs.onSecondaryContainer)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final s = widget.store;
    final g = s.glassConfig;
    final items = _filteredNotes;

    return Scaffold(
      key: _scaffoldKey,
      drawer: Drawer(
        backgroundColor: cs.surface,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 12),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: Text('OpenNotes', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
              ),
              _drawerItem(cs, 'notes', NotesSvg.bulb, 'Notes'),
              _drawerItem(cs, 'reminders', NotesSvg.bell, 'Reminders'),
              const Divider(height: 20),
              for (final lbl in s.labels)
                _drawerItem(cs, 'label:$lbl', NotesSvg.label, lbl),
              _drawerItem(cs, 'new_label', NotesSvg.addBox, 'Create new label', customTap: () { Navigator.pop(context); _openCreateLabelDialog(); }),
              const Divider(height: 20),
              _drawerItem(cs, 'archive', NotesSvg.archive, 'Archive'),
              _drawerItem(cs, 'trash', NotesSvg.trash, 'Trash'),
              _drawerItem(cs, 'settings', NotesSvg.settings, 'Settings', customTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => NotesSettingsScreen(store: s)));
              }),
              _drawerItem(cs, 'help', NotesSvg.help, 'Help & feedback', customTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('OpenNotes v1.0.0 · Open Source')));
              }),
            ],
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (s.wallpaperPath.isNotEmpty && File(s.wallpaperPath).existsSync())
            Positioned.fill(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(File(s.wallpaperPath), fit: BoxFit.cover),
                  Container(color: cs.surface.withValues(alpha: s.wallpaperDim)),
                ],
              ),
            ),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Upper Search Bar (Hamburger + Search pill + Grid/List morph + Sort + Google Avatar)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.menu, size: 24),
                        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      ),
                      Expanded(
                        child: GlassSurface(
                          config: g,
                          elementKey: 'appbar',
                          borderRadius: BorderRadius.circular(28),
                          fallbackColor: cs.surfaceContainerHighest,
                          fallbackElevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  decoration: const InputDecoration(hintText: 'Search OpenNotes', border: InputBorder.none, isDense: true),
                                  onChanged: (v) => setState(() => _searchQuery = v),
                                ),
                              ),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                onPressed: () { s.isGridView = !s.isGridView; s.save(); },
                                icon: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: FadeTransition(opacity: anim, child: child)),
                                  child: KeyedSubtree(
                                    key: ValueKey(s.isGridView),
                                    child: NotesSvg.icon(s.isGridView ? NotesSvg.viewList : NotesSvg.viewGrid, size: 21, color: cs.onSurfaceVariant),
                                  ),
                                ),
                              ),
                              IconButton(
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(6),
                                onPressed: _openSortSheet,
                                icon: NotesSvg.icon(NotesSvg.sortArrows, size: 21, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _openAccountSheet,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335)]),
                          ),
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: cs.secondaryContainer,
                            backgroundImage: s.googleUser?.photoUrl != null ? NetworkImage(s.googleUser!.photoUrl!) : null,
                            child: s.googleUser?.photoUrl == null
                                ? Text((s.googleUser?.name ?? 'O')[0].toUpperCase(), style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: cs.onSecondaryContainer))
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              NotesSvg.icon(NotesSvg.bulb, size: 54, color: cs.onSurfaceVariant.withValues(alpha: 0.45)),
                              const SizedBox(height: 12),
                              Text('Notes you add appear here', style: TextStyle(fontSize: 15, color: cs.onSurfaceVariant)),
                            ],
                          ),
                        )
                      : ListView(
                          padding: EdgeInsets.fromLTRB(12, 4, 12, MediaQuery.of(context).padding.bottom + 96),
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 240),
                              child: s.isGridView
                                  ? KeyedSubtree(key: const ValueKey('grid'), child: _buildMasonry(cs, isDark, items))
                                  : KeyedSubtree(key: const ValueKey('list'), child: Column(children: [for (final n in items) _buildNoteCard(cs, isDark, n)])),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          // Dimmed scrim when Speed-Dial FAB is open
          if (_fabOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => setState(() => _fabOpen = false),
                child: Container(color: Colors.black.withValues(alpha: 0.52)),
              ),
            ),
          // Expandable Speed-Dial FAB
          Positioned(
            right: 18,
            bottom: MediaQuery.of(context).padding.bottom + 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_fabOpen) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      elevation: 6,
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _createNew(audio: true),
                        child: SizedBox(width: 48, height: 48, child: Center(child: NotesSvg.icon(NotesSvg.aiVoice, size: 22, color: cs.onPrimary))),
                      ),
                    ),
                  ),
                  _speedDialPill(cs, NotesSvg.image, 'Image', () => _createNew(img: true)),
                  _speedDialPill(cs, NotesSvg.drawPen, 'Drawing', () => _createNew(draw: true)),
                  _speedDialPill(cs, NotesSvg.mic, 'Audio', () => _createNew(audio: true)),
                  _speedDialPill(cs, NotesSvg.checkbox, 'List', () => _createNew(isList: true)),
                  _speedDialPill(cs, NotesSvg.textTT, 'Text', () => _createNew()),
                ],
                GestureDetector(
                  onLongPress: () => setState(() => _fabOpen = true),
                  child: GlassSurface(
                    config: g,
                    elementKey: 'hover_nav',
                    isCircle: _fabOpen,
                    borderRadius: BorderRadius.circular(18),
                    fallbackColor: _fabOpen ? cs.primary : cs.secondaryContainer,
                    fallbackElevation: 8,
                    onTap: () {
                      if (!_fabOpen && s.createTextNotesByDefault) {
                        _createNew();
                      } else {
                        setState(() => _fabOpen = !_fabOpen);
                      }
                    },
                    child: SizedBox(
                      width: 58,
                      height: 58,
                      child: AnimatedRotation(
                        duration: const Duration(milliseconds: 220),
                        turns: _fabOpen ? 0.125 : 0,
                        child: Icon(Icons.add, size: 28, color: _fabOpen ? cs.onPrimary : cs.onSecondaryContainer),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
