import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'browser_oauth.dart';
import 'glass_surface.dart';

const String envOAuthClientId = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_ID', defaultValue: '');
const String envOAuthClientSecret = String.fromEnvironment('GOOGLE_OAUTH_CLIENT_SECRET', defaultValue: '');

class ChecklistItem {
  String id;
  String text;
  bool checked;
  ChecklistItem({required this.id, required this.text, this.checked = false});

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'checked': checked};
  factory ChecklistItem.fromJson(Map<String, dynamic> j) => ChecklistItem(
    id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
    text: (j['text'] ?? '').toString(),
    checked: j['checked'] == true,
  );
}

class DoodleStroke {
  final List<Offset> points;
  final int colorValue;
  final double width;
  final double opacity;
  DoodleStroke({required this.points, required this.colorValue, required this.width, required this.opacity});

  Map<String, dynamic> toJson() => {
    'pts': points.map((p) => [p.dx, p.dy]).toList(),
    'c': colorValue,
    'w': width,
    'o': opacity,
  };

  factory DoodleStroke.fromJson(Map<String, dynamic> j) => DoodleStroke(
    points: ((j['pts'] as List?) ?? []).map((e) => Offset((e[0] as num).toDouble(), (e[1] as num).toDouble())).toList(),
    colorValue: (j['c'] as num?)?.toInt() ?? 0xFFF0BD68,
    width: (j['w'] as num?)?.toDouble() ?? 4.0,
    opacity: (j['o'] as num?)?.toDouble() ?? 1.0,
  );
}

class NoteItem {
  String id;
  String title;
  String body;
  bool isChecklist;
  List<ChecklistItem> checklist;
  List<String> imagePaths;
  List<DoodleStroke> doodleStrokes;
  bool doodleOverText;
  String? audioPath;
  int audioDurationSec;
  int colorIndex; // 0 = default
  String bgArtId; // '' = none, 'grocery', 'pencil', 'trees', 'film', 'palm', 'sunset', 'food', 'vinyl', 'beach'
  bool pinned;
  bool archived;
  bool trashed;
  List<String> labels;
  DateTime? reminderAt;
  bool isBold;
  bool isItalic;
  bool isUnderline;
  bool isStrikethrough;
  int headingLevel; // 0 = Normal, 1 = H1, 2 = H2
  DateTime createdAt;
  DateTime updatedAt;

  NoteItem({
    required this.id,
    this.title = '',
    this.body = '',
    this.isChecklist = false,
    List<ChecklistItem>? checklist,
    List<String>? imagePaths,
    List<DoodleStroke>? doodleStrokes,
    this.doodleOverText = false,
    this.audioPath,
    this.audioDurationSec = 0,
    this.colorIndex = 0,
    this.bgArtId = '',
    this.pinned = false,
    this.archived = false,
    this.trashed = false,
    List<String>? labels,
    this.reminderAt,
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.isStrikethrough = false,
    this.headingLevel = 0,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : checklist = checklist ?? [],
        imagePaths = imagePaths ?? [],
        doodleStrokes = doodleStrokes ?? [],
        labels = labels ?? [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get isEmpty =>
      title.trim().isEmpty &&
      body.trim().isEmpty &&
      checklist.every((c) => c.text.trim().isEmpty) &&
      imagePaths.isEmpty &&
      doodleStrokes.isEmpty &&
      (audioPath == null || audioPath!.isEmpty);

  NoteItem copyWithNewId() => NoteItem(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    title: title,
    body: body,
    isChecklist: isChecklist,
    checklist: checklist.map((c) => ChecklistItem(id: '${c.id}_c', text: c.text, checked: c.checked)).toList(),
    imagePaths: List.from(imagePaths),
    doodleStrokes: List.from(doodleStrokes),
    doodleOverText: doodleOverText,
    audioPath: audioPath,
    audioDurationSec: audioDurationSec,
    colorIndex: colorIndex,
    bgArtId: bgArtId,
    pinned: false,
    labels: List.from(labels),
    isBold: isBold,
    isItalic: isItalic,
    isUnderline: isUnderline,
    isStrikethrough: isStrikethrough,
    headingLevel: headingLevel,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'isChecklist': isChecklist,
    'checklist': checklist.map((e) => e.toJson()).toList(),
    'imagePaths': imagePaths,
    'doodleStrokes': doodleStrokes.map((e) => e.toJson()).toList(),
    'doodleOverText': doodleOverText,
    'audioPath': audioPath,
    'audioDurationSec': audioDurationSec,
    'colorIndex': colorIndex,
    'bgArtId': bgArtId,
    'pinned': pinned,
    'archived': archived,
    'trashed': trashed,
    'labels': labels,
    'reminderAt': reminderAt?.toIso8601String(),
    'isBold': isBold,
    'isItalic': isItalic,
    'isUnderline': isUnderline,
    'isStrikethrough': isStrikethrough,
    'headingLevel': headingLevel,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory NoteItem.fromJson(Map<String, dynamic> j) => NoteItem(
    id: (j['id'] ?? DateTime.now().microsecondsSinceEpoch.toString()).toString(),
    title: (j['title'] ?? '').toString(),
    body: (j['body'] ?? '').toString(),
    isChecklist: j['isChecklist'] == true,
    checklist: ((j['checklist'] as List?) ?? []).map((e) => ChecklistItem.fromJson(Map<String, dynamic>.from(e))).toList(),
    imagePaths: ((j['imagePaths'] as List?) ?? []).map((e) => e.toString()).toList(),
    doodleStrokes: ((j['doodleStrokes'] as List?) ?? []).map((e) => DoodleStroke.fromJson(Map<String, dynamic>.from(e))).toList(),
    doodleOverText: j['doodleOverText'] == true,
    audioPath: j['audioPath']?.toString(),
    audioDurationSec: (j['audioDurationSec'] as num?)?.toInt() ?? 0,
    colorIndex: (j['colorIndex'] as num?)?.toInt() ?? 0,
    bgArtId: (j['bgArtId'] ?? '').toString(),
    pinned: j['pinned'] == true,
    archived: j['archived'] == true,
    trashed: j['trashed'] == true,
    labels: ((j['labels'] as List?) ?? []).map((e) => e.toString()).toList(),
    reminderAt: j['reminderAt'] != null ? DateTime.tryParse(j['reminderAt'].toString()) : null,
    isBold: j['isBold'] == true,
    isItalic: j['isItalic'] == true,
    isUnderline: j['isUnderline'] == true,
    isStrikethrough: j['isStrikethrough'] == true,
    headingLevel: (j['headingLevel'] as num?)?.toInt() ?? 0,
    createdAt: DateTime.tryParse((j['createdAt'] ?? '').toString()) ?? DateTime.now(),
    updatedAt: DateTime.tryParse((j['updatedAt'] ?? '').toString()) ?? DateTime.now(),
  );
}

class NotesStore extends ChangeNotifier {
  List<NoteItem> notes = [];
  List<String> labels = [];

  // Display & Keep settings
  bool isGridView = true;
  String sortBy = 'custom'; // 'custom', 'created', 'modified'
  bool addNewItemsToBottom = true;
  bool moveCheckedToBottom = true;
  bool displayRichLinkPreviews = true;
  bool createTextNotesByDefault = false;
  bool enableSharing = true;

  // Theme & Glass settings
  ThemeMode themeMode = ThemeMode.system;
  Color accentColor = const Color(0xFFF0BD68);
  double fontScale = 1.0;
  String bgMode = 'default';
  String liquidEngine = 'vitro';
  String glassBorderStyle = 'ios';
  String glassScope = 'hover';
  Set<String> glassCustomElements = {'hover_nav', 'hover_date', 'appbar', 'viewer'};
  double kyantBlur = 20.0;
  double kyantRefraction = 0.55;
  double kyantDispersion = 0.45;
  double kyantVibrancy = 1.25;
  double kyantHighlight = 0.78;
  double kyantTintOpacity = 0.24;
  String wallpaperPath = '';
  double wallpaperDim = 0.28;

  // OAuth & AI
  String oauthClientId = envOAuthClientId;
  String oauthClientSecret = envOAuthClientSecret;
  GoogleProfile? googleUser;
  String? authError;
  String aiProvider = 'google';
  String aiApiKey = '';

  GlassConfig get glassConfig => GlassConfig(
    bgMode: bgMode,
    liquidEngine: liquidEngine,
    borderStyle: glassBorderStyle,
    scope: glassScope,
    customElements: glassCustomElements,
    kyantBlur: kyantBlur,
    kyantRefraction: kyantRefraction,
    kyantDispersion: kyantDispersion,
    kyantVibrancy: kyantVibrancy,
    kyantHighlight: kyantHighlight,
    kyantTintOpacity: kyantTintOpacity,
  );

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    String? rawNotes;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final dbFile = File('${dir.path}/opennotes_db.json');
      if (dbFile.existsSync()) rawNotes = dbFile.readAsStringSync();
    } catch (_) {}
    rawNotes ??= p.getString('opennotes_items');
    if (rawNotes != null && rawNotes.isNotEmpty) {
      final decoded = jsonDecode(rawNotes) as List;
      notes = decoded.map((e) => NoteItem.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    labels = p.getStringList('opennotes_labels') ?? [];
    isGridView = p.getBool('isGridView') ?? true;
    sortBy = p.getString('sortBy') ?? 'custom';
    addNewItemsToBottom = p.getBool('addNewItemsToBottom') ?? true;
    moveCheckedToBottom = p.getBool('moveCheckedToBottom') ?? true;
    displayRichLinkPreviews = p.getBool('displayRichLinkPreviews') ?? true;
    createTextNotesByDefault = p.getBool('createTextNotesByDefault') ?? false;
    enableSharing = p.getBool('enableSharing') ?? true;

    final tm = p.getString('themeMode') ?? 'system';
    themeMode = tm == 'dark' ? ThemeMode.dark : tm == 'light' ? ThemeMode.light : ThemeMode.system;
    final acc = p.getInt('accentColor');
    if (acc != null) accentColor = Color(acc);
    fontScale = p.getDouble('fontScale') ?? 1.0;

    bgMode = p.getString('bgMode') ?? 'default';
    liquidEngine = p.getString('liquidEngine') ?? 'vitro';
    glassBorderStyle = p.getString('glassBorderStyle') ?? 'ios';
    glassScope = p.getString('glassScope') ?? 'hover';
    glassCustomElements = (p.getStringList('glassCustomElements') ?? ['hover_nav', 'hover_date', 'appbar', 'viewer']).toSet();
    kyantBlur = p.getDouble('kyantBlur') ?? 20.0;
    kyantRefraction = p.getDouble('kyantRefraction') ?? 0.55;
    kyantDispersion = p.getDouble('kyantDispersion') ?? 0.45;
    kyantVibrancy = p.getDouble('kyantVibrancy') ?? 1.25;
    kyantHighlight = p.getDouble('kyantHighlight') ?? 0.78;
    kyantTintOpacity = p.getDouble('kyantTintOpacity') ?? 0.24;
    wallpaperPath = p.getString('wallpaperPath') ?? '';
    wallpaperDim = p.getDouble('wallpaperDim') ?? 0.28;

    aiProvider = p.getString('aiProvider') ?? 'google';
    aiApiKey = p.getString('aiApiKey') ?? '';
    final sid = p.getString('oauthClientId') ?? '';
    final ssec = p.getString('oauthClientSecret') ?? '';
    if (sid.isNotEmpty) oauthClientId = sid;
    if (ssec.isNotEmpty) oauthClientSecret = ssec;
    final uName = p.getString('googleName');
    final uEmail = p.getString('googleEmail');
    if (uName != null && uEmail != null && uEmail.isNotEmpty) {
      googleUser = GoogleProfile(name: uName, email: uEmail, photoUrl: p.getString('googlePhoto'));
    }
    notifyListeners();
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    final encoded = jsonEncode(notes.map((n) => n.toJson()).toList());
    try {
      final dir = await getApplicationDocumentsDirectory();
      File('${dir.path}/opennotes_db.json').writeAsStringSync(encoded);
    } catch (_) {}
    await p.setString('opennotes_items', encoded);
    await p.setStringList('opennotes_labels', labels);
    await p.setBool('isGridView', isGridView);
    await p.setString('sortBy', sortBy);
    await p.setBool('addNewItemsToBottom', addNewItemsToBottom);
    await p.setBool('moveCheckedToBottom', moveCheckedToBottom);
    await p.setBool('displayRichLinkPreviews', displayRichLinkPreviews);
    await p.setBool('createTextNotesByDefault', createTextNotesByDefault);
    await p.setBool('enableSharing', enableSharing);
    await p.setString('themeMode', themeMode == ThemeMode.dark ? 'dark' : themeMode == ThemeMode.light ? 'light' : 'system');
    await p.setInt('accentColor', accentColor.value);
    await p.setDouble('fontScale', fontScale);
    await p.setString('bgMode', bgMode);
    await p.setString('liquidEngine', liquidEngine);
    await p.setString('glassBorderStyle', glassBorderStyle);
    await p.setString('glassScope', glassScope);
    await p.setStringList('glassCustomElements', glassCustomElements.toList());
    await p.setDouble('kyantBlur', kyantBlur);
    await p.setDouble('kyantRefraction', kyantRefraction);
    await p.setDouble('kyantDispersion', kyantDispersion);
    await p.setDouble('kyantVibrancy', kyantVibrancy);
    await p.setDouble('kyantHighlight', kyantHighlight);
    await p.setDouble('kyantTintOpacity', kyantTintOpacity);
    await p.setString('wallpaperPath', wallpaperPath);
    await p.setDouble('wallpaperDim', wallpaperDim);
    await p.setString('aiProvider', aiProvider);
    await p.setString('aiApiKey', aiApiKey);
    await p.setString('oauthClientId', oauthClientId);
    await p.setString('oauthClientSecret', oauthClientSecret);
    if (googleUser != null) {
      await p.setString('googleName', googleUser!.name);
      await p.setString('googleEmail', googleUser!.email);
      if (googleUser!.photoUrl != null) await p.setString('googlePhoto', googleUser!.photoUrl!);
    }
    notifyListeners();
  }

  void upsertNote(NoteItem note) {
    note.updatedAt = DateTime.now();
    final idx = notes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      notes[idx] = note;
    } else {
      notes.insert(0, note);
    }
    save();
  }

  Future<String?> signInBrowser({bool switchAccount = false}) async {
    if (oauthClientId.trim().isEmpty) return 'NEED_CLIENT_ID';
    try {
      authError = null;
      final profile = await BrowserGoogleOAuth.signIn(
        clientId: oauthClientId.trim(),
        clientSecret: oauthClientSecret.trim(),
        forceAccountChooser: switchAccount,
      );
      if (profile != null) {
        googleUser = profile;
        await save();
      }
      notifyListeners();
      return null;
    } catch (e) {
      authError = e.toString();
      notifyListeners();
      return authError;
    }
  }

  Future<void> signOutGoogle() async {
    googleUser = null;
    authError = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('googleName');
    await p.remove('googleEmail');
    await p.remove('googlePhoto');
    notifyListeners();
  }
}
