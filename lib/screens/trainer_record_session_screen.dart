import 'package:flutter/material.dart';
import '../data/trainer_session_store.dart';
import '../services/sync_helpers.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../l10n/app_strings.dart';

const List<String> trainerSessionCategories = [
  'Obedience',
  'Behaviour',
  'Agility',
  'Conditioning',
  'Socialisation',
  'Assessment',
];

/// Records a training session for one client's dog. Unlike the screen this
/// replaced, saving here actually stores the session (in
/// [TrainerSessionStore]), so it shows up in that client's session records.
class TrainerRecordSessionScreen extends StatefulWidget {
  final String clientId;
  final String clientName;
  final String dogId;
  final String dogName;
  final String? initialActivityName;
  final String? initialCategory;

  const TrainerRecordSessionScreen({
    super.key,
    required this.clientId,
    required this.clientName,
    required this.dogId,
    required this.dogName,
    this.initialActivityName,
    this.initialCategory,
  });

  @override
  State<TrainerRecordSessionScreen> createState() => _TrainerRecordSessionScreenState();
}

class _TrainerRecordSessionScreenState extends State<TrainerRecordSessionScreen> {
  static Color get _bg => AppColors.backgroundObsidian;
  static Color get _cardBg => AppColors.cardsCarbon;
  static Color get _forest => AppColors.primaryForestGreen;
  static Color get _textPrimary => AppColors.primaryTextOffWhite;
  static Color get _textSecondary => AppColors.secondaryTextStoneGrey;
  static Color get _border => AppColors.cardBorder;
  static Color get _destructive => AppColors.errorDestructive;

  late final _activityName = TextEditingController(text: widget.initialActivityName ?? '');
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  late String _category = widget.initialCategory ?? trainerSessionCategories.first;
  bool _homework = false;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _activityName.dispose();
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _activityName.text.trim();
    final minutes = int.tryParse(_duration.text.trim());
    if (name.isEmpty) {
      setState(() => _error = 'Enter what this session covered.');
      return;
    }
    if (minutes == null || minutes <= 0) {
      setState(() => _error = 'Enter a duration in minutes.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    TrainerSessionStore.add(TrainerSessionRecord(
      id: newSyncUuid(),
      clientId: widget.clientId,
      clientName: widget.clientName,
      dogId: widget.dogId,
      dogName: widget.dogName,
      category: _category,
      activityName: name,
      durationMinutes: minutes,
      notes: _notes.text.trim(),
      date: DateTime.now(),
      homework: _homework,
    ));
    if (!mounted) return;
    AppSnackbar.show(
      context,
      message: 'Session saved: $name ($minutes min)',
      type: SnackbarType.success,
    );
    Navigator.pop(context, true);
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _textSecondary, fontFamily: 'Inter'),
        filled: true,
        fillColor: _cardBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: _forest, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: _textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: UText('Record Session', style: TextStyle(color: _textPrimary, fontFamily: 'Inter', fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            UText(
              '${widget.clientName} · ${widget.dogName}',
              style: TextStyle(color: _textSecondary, fontSize: 14, fontFamily: 'Inter'),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _activityName,
              style: TextStyle(color: _textPrimary, fontFamily: 'Inter'),
              decoration: _decoration('What this session covered'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _category,
              dropdownColor: _cardBg,
              style: TextStyle(color: _textPrimary, fontFamily: 'Inter'),
              decoration: _decoration('Category'),
              items: trainerSessionCategories
                  .map((c) => DropdownMenuItem(value: c, child: UText(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              style: TextStyle(color: _textPrimary, fontFamily: 'Inter'),
              decoration: _decoration('Duration (minutes)'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _notes,
              maxLines: 4,
              style: TextStyle(color: _textPrimary, fontFamily: 'Inter'),
              decoration: _decoration('Notes (optional)'),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _homework,
              onChanged: (v) => setState(() => _homework = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: _forest,
              title: UText('Homework assigned', style: TextStyle(color: _textPrimary, fontFamily: 'Inter')),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              UText(_error!, style: TextStyle(color: _destructive, fontFamily: 'Inter', fontSize: 13)),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forest,
                  foregroundColor: _textPrimary,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: UText('Save Session', style: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
