import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'models.dart';

class NotesSettingsScreen extends StatefulWidget {
  final NotesStore store;
  const NotesSettingsScreen({super.key, required this.store});

  @override
  State<NotesSettingsScreen> createState() => _NotesSettingsScreenState();
}

class _NotesSettingsScreenState extends State<NotesSettingsScreen> {
  late final TextEditingController _keyCtrl;

  @override
  void initState() {
    super.initState();
    _keyCtrl = TextEditingController(text: widget.store.aiApiKey);
  }

  Widget _labeledSlider({
    required String title,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
              Text(valueLabel, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
            ],
          ),
        ),
        Slider(value: value, min: min, max: max, divisions: divisions, label: valueLabel, onChanged: onChanged),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.store;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Display options', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Add new items to bottom'), value: s.addNewItemsToBottom, onChanged: (v) { setState(() => s.addNewItemsToBottom = v); s.save(); }),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Move checked items to bottom'), value: s.moveCheckedToBottom, onChanged: (v) { setState(() => s.moveCheckedToBottom = v); s.save(); }),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Display rich link previews'), value: s.displayRichLinkPreviews, onChanged: (v) { setState(() => s.displayRichLinkPreviews = v); s.save(); }),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.system, label: Text('System')),
              ButtonSegment(value: ThemeMode.light, label: Text('Light')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) { setState(() => s.themeMode = v.first); s.save(); },
          ),
          const Divider(height: 28),
          const Text('Note creation', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Create text notes by default'),
            subtitle: const Text('You can always long press to create other note types.'),
            value: s.createTextNotesByDefault,
            onChanged: (v) { setState(() => s.createTextNotesByDefault = v); s.save(); },
          ),
          const Divider(height: 28),
          const Text('Sharing', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Enable sharing'), value: s.enableSharing, onChanged: (v) { setState(() => s.enableSharing = v); s.save(); }),
          const Divider(height: 28),
          const Text('Background & Liquid Glass', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final b in [
                (id: 'default', label: 'Default'),
                (id: 'liquid_glass', label: 'Liquid Glass'),
                (id: 'prismal', label: 'Prismal AGSL'),
                (id: 'glass_blur', label: 'Glass Blur'),
                (id: 'nothing', label: 'Nothing'),
              ])
                AnimatedScale(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  scale: s.bgMode == b.id ? 1.08 : 0.94,
                  child: ChoiceChip(
                    label: Text(b.label),
                    selected: s.bgMode == b.id,
                    onSelected: (_) { setState(() => s.bgMode = b.id); s.save(); },
                  ),
                ),
            ],
          ),
          if (s.bgMode == 'liquid_glass') ...[
            const SizedBox(height: 14),
            Text('Liquid Glass Engine', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final eng in [
                  (id: 'vitro', title: 'Vitro Liquid Glass', sub: 'iOS 26 calibrated rim & tint'),
                  (id: 'kyant', title: 'Kyant Liquid Glass', sub: 'Full shader sliders & tuning'),
                ])
                  Expanded(
                    flex: s.liquidEngine == eng.id ? 13 : 9,
                    child: Padding(
                      padding: EdgeInsets.only(right: eng.id == 'vitro' ? 8 : 0),
                      child: GestureDetector(
                        onTap: () { setState(() => s.liquidEngine = eng.id); s.save(); },
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 220),
                          scale: s.liquidEngine == eng.id ? 1.0 : 0.94,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: EdgeInsets.all(s.liquidEngine == eng.id ? 12 : 9),
                            decoration: BoxDecoration(
                              color: s.liquidEngine == eng.id ? cs.secondaryContainer : cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: s.liquidEngine == eng.id ? cs.primary : Colors.transparent, width: 1.6),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(eng.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text(eng.sub, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (s.liquidEngine == 'kyant') ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: cs.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kyant0 Backdrop Tuning', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    _labeledSlider(title: 'Blur Radius', valueLabel: '${s.kyantBlur.round()}px', value: s.kyantBlur, min: 4, max: 32, divisions: 28, onChanged: (v) { setState(() => s.kyantBlur = v); s.save(); }),
                    _labeledSlider(title: 'Refraction & Lens', valueLabel: '${(s.kyantRefraction * 100).round()}%', value: s.kyantRefraction, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantRefraction = v); s.save(); }),
                    _labeledSlider(title: 'Chromatic Dispersion', valueLabel: '${(s.kyantDispersion * 100).round()}%', value: s.kyantDispersion, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantDispersion = v); s.save(); }),
                    _labeledSlider(title: 'Rim Highlight', valueLabel: '${(s.kyantHighlight * 100).round()}%', value: s.kyantHighlight, min: 0, max: 1, divisions: 20, onChanged: (v) { setState(() => s.kyantHighlight = v); s.save(); }),
                    _labeledSlider(title: 'Surface Tint Opacity', valueLabel: '${(s.kyantTintOpacity * 100).round()}%', value: s.kyantTintOpacity, min: 0, max: 0.6, divisions: 12, onChanged: (v) { setState(() => s.kyantTintOpacity = v); s.save(); }),
                  ],
                ),
              ),
            ],
          ],
          if (s.bgMode != 'default') ...[
            const SizedBox(height: 14),
            Text('Glass Borders', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'ios', label: Text('iOS')),
                ButtonSegment(value: 'default', label: Text('Default')),
              ],
              selected: {s.glassBorderStyle},
              onSelectionChanged: (v) { setState(() => s.glassBorderStyle = v.first); s.save(); },
            ),
            const SizedBox(height: 12),
            Text('Apply Background To', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: cs.primary)),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'hover', label: Text('Hover')),
                ButtonSegment(value: 'all', label: Text('All')),
                ButtonSegment(value: 'custom', label: Text('Custom')),
              ],
              selected: {s.glassScope},
              onSelectionChanged: (v) { setState(() => s.glassScope = v.first); s.save(); },
            ),
          ],
          const Divider(height: 28),
          const Text('Wallpaper', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () async {
                    final f = await ImagePicker().pickImage(source: ImageSource.gallery);
                    if (f != null && mounted) { setState(() => s.wallpaperPath = f.path); s.save(); }
                  },
                  icon: const Icon(Icons.wallpaper),
                  label: Text(s.wallpaperPath.isEmpty ? 'Select Wallpaper' : 'Change Wallpaper'),
                ),
              ),
              if (s.wallpaperPath.isNotEmpty) ...[
                const SizedBox(width: 8),
                OutlinedButton(onPressed: () { setState(() => s.wallpaperPath = ''); s.save(); }, child: const Text('Clear')),
              ],
            ],
          ),
          if (s.wallpaperPath.isNotEmpty)
            _labeledSlider(title: 'Wallpaper Dimming', valueLabel: '${(s.wallpaperDim * 100).round()}%', value: s.wallpaperDim, min: 0.0, max: 0.75, divisions: 15, onChanged: (v) { setState(() => s.wallpaperDim = v); s.save(); }),
          const Divider(height: 28),
          const Text('AI Assistant (Optional API Key)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(controller: _keyCtrl, obscureText: true, decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Gemini / OpenAI / Anthropic API Key'), onChanged: (v) { s.aiApiKey = v.trim(); s.save(); }),
        ],
      ),
    );
  }
}
