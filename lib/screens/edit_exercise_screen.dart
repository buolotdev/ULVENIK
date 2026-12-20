import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../data/skill_library.dart';
import 'training_screen.dart';
import '../l10n/app_strings.dart';

/// Edit Exercise (Training Tab v47): name, optional description, a read-only
/// Linked Skill card, Exercise Photo (replace / use the skill's photo),
/// Notes, and one full-width Save Changes. No tags and no bottom Cancel;
/// the back arrow leaves without applying edits.
class EditExerciseScreen extends StatefulWidget {
  final String exerciseName;
  final String skillName;
  final String dogName;

  const EditExerciseScreen({
    super.key,
    this.exerciseName = '',
    this.skillName = '',
    this.dogName = '',
  });

  @override
  State<EditExerciseScreen> createState() => _EditExerciseScreenState();
}

class _EditExerciseScreenState extends State<EditExerciseScreen> {
  late final TextEditingController _name = TextEditingController(text: widget.exerciseName);
  late final _key = SkillLibrary.exerciseKey(widget.skillName, widget.exerciseName, widget.dogName);
  late final TextEditingController _description =
      TextEditingController(text: SkillLibrary.info(_key).description);
  late final TextEditingController _notes = TextEditingController(text: SkillLibrary.info(_key).notes);
  late String? _photo = SkillLibrary.info(_key).photo;
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Please enter an exercise name.');
      return;
    }
    if (normalizeTrainingKey(name) != normalizeTrainingKey(widget.exerciseName) &&
        SkillLibrary.entry(widget.skillName, widget.dogName)!
            .exercises
            .any((x) => normalizeTrainingKey(x) == normalizeTrainingKey(name))) {
      setState(() => _nameError = 'This skill already has an exercise with this name.');
      return;
    }
    _saving = true;
    SkillLibrary.update(_key,
        description: _description.text.trim(),
        notes: _notes.text.trim(),
        photo: _photo,
        clearPhoto: _photo == null);
    if (name != widget.exerciseName) {
      TrainingSessionStore.renameExercise(widget.skillName, widget.exerciseName, name);
      SkillLibrary.relinkGoals(widget.dogName, widget.exerciseName, name);
    }
    AppSnackbar.show(context, message: 'Changes saved', type: SnackbarType.success);
    Navigator.pop(context, _name.text.trim());
  }

  Widget _label(String t) => UText(t,
      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5, fontWeight: FontWeight.w600));

  Widget _field(TextEditingController c, String hint, {int maxLines = 1, String? error}) => TextField(
        controller: c,
        minLines: 1,
        maxLines: maxLines,
        onChanged: (_) {
          if (_nameError != null) setState(() => _nameError = null);
        },
        style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
          errorText: error,
          errorStyle: TextStyle(color: AppColors.destructiveText, fontSize: 12.5),
          filled: true,
          fillColor: AppColors.cardsCarbon,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.primaryForestGreen)),
          errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF8B3A3A))),
          focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFB04A4A))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: UText('Edit Exercise',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
        leading: IconButton(
          tooltip: AppStrings.tr('Back'),
          icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.secondaryTextStoneGrey),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          _label('Exercise Name'),
          const SizedBox(height: 8),
          _field(_name, 'Enter exercise name...', error: _nameError),
          const SizedBox(height: 22),
          _label('Description (optional)'),
          const SizedBox(height: 8),
          _field(_description, 'Describe how this exercise is performed...', maxLines: 4),
          const SizedBox(height: 22),
          _label('Linked Skill'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(children: [
              UlvenikIcon(UlvenikIcons.skills, size: 20, color: AppColors.secondarySage),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(widget.skillName,
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                  UText('This exercise belongs to ${widget.skillName}.',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          _label('Exercise Photo'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardsCarbon,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: switch ((SkillLibrary.image(_photo) ??
                              SkillLibrary.skillImage(widget.skillName, widget.dogName))) {
                    final image? => Image(image: image, fit: BoxFit.cover),
                    null => ColoredBox(color: AppColors.backgroundObsidian),
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(_photo != null ? 'Custom photo' : 'Using ${widget.skillName}’s photo',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    OutlinedButton(
                      onPressed: () async {
                        final p = await SkillLibrary.pickPhoto(context);
                        if (p != null && mounted) setState(() => _photo = p);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryTextOffWhite,
                        side: BorderSide(color: AppColors.cardBorder),
                        minimumSize: const Size(0, 36),
                      ),
                      child: const UText('Choose Different Photo', style: TextStyle(fontSize: 12.5)),
                    ),
                    if (_photo != null)
                      TextButton(
                        onPressed: () => setState(() => _photo = null),
                        style: TextButton.styleFrom(foregroundColor: AppColors.secondaryTextStoneGrey, minimumSize: const Size(0, 36)),
                        child: const UText('Use Skill Photo', style: TextStyle(fontSize: 12.5)),
                      ),
                  ]),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          _label('Notes'),
          const SizedBox(height: 8),
          _field(_notes, 'Add notes...', maxLines: 5),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _save,
              icon: const UlvenikIcon(UlvenikIcons.save, size: 20),
              label: const UText('Save Changes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryForestGreen,
                foregroundColor: AppColors.onForestGreen,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
