import 'package:flutter/material.dart';
import '../data/skill_library.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_icon.dart';
import '../l10n/app_strings.dart';
import 'training_screen.dart';

/// Edit Skill: name, description, cover photo and notes. Returns the name.
class EditSkillScreen extends StatefulWidget {
  final String skillName;
  final String dogName;
  const EditSkillScreen({super.key, required this.skillName, required this.dogName});

  @override
  State<EditSkillScreen> createState() => _EditSkillScreenState();
}

class _EditSkillScreenState extends State<EditSkillScreen> {
  late final _key = SkillLibrary.skillKey(widget.skillName, widget.dogName);
  late final _name = TextEditingController(text: widget.skillName);
  late final _description = TextEditingController(text: SkillLibrary.info(_key).description);
  late final _notes = TextEditingController(text: SkillLibrary.info(_key).notes);
  String? _photo;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter a skill name.');
      return;
    }
    final other = SkillLibrary.entry(name, widget.dogName);
    if (normalizeTrainingKey(name) != normalizeTrainingKey(widget.skillName) && other != null) {
      setState(() => _error = 'You already have a skill with this name.');
      return;
    }
    SkillLibrary.update(_key,
        description: _description.text.trim(), notes: _notes.text.trim(), photo: _photo);
    if (name != widget.skillName) {
      TrainingSessionStore.renameSkill(widget.skillName, name);
      SkillLibrary.relinkGoals(widget.dogName, widget.skillName, name);
    }
    AppSnackbar.show(context, message: 'Changes saved', type: SnackbarType.success);
    Navigator.pop(context, name);
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
        child: UText(t,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w600)),
      );

  Widget _field(TextEditingController c, String hint, {int maxLines = 1, String? error}) => TextField(
        controller: c,
        minLines: 1,
        maxLines: maxLines,
        style: TextStyle(color: AppColors.primaryTextOffWhite),
        decoration: InputDecoration(
          hintText: AppStrings.tr(hint),
          errorText: error,
          filled: true,
          fillColor: AppColors.cardsCarbon,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final image = SkillLibrary.image(_photo ?? SkillLibrary.info(_key).photo) ??
        SkillLibrary.dogPhoto(widget.dogName);
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: UText('Edit Skill',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.primaryTextOffWhite),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 40), children: [
        _label('Skill Name'),
        _field(_name, 'Enter skill name', error: _error),
        _label('Description (optional)'),
        _field(_description, 'Add a description', maxLines: 4),
        _label('Cover Photo'),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 140,
            child: image == null
                ? ColoredBox(
                    color: AppColors.cardsCarbon,
                    child: Icon(Icons.photo_camera_outlined, color: AppColors.secondaryTextStoneGrey))
                : Image(image: image, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async {
            final p = await SkillLibrary.pickPhoto(context);
            if (p != null && mounted) setState(() => _photo = p);
          },
          child: const UText('Change Photo'),
        ),
        _label('Skill Notes (optional)'),
        _field(_notes, 'Add notes...', maxLines: 6),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryForestGreen,
            foregroundColor: AppColors.onForestGreen,
            minimumSize: const Size.fromHeight(50),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const UText('Save', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.pop(context), child: const UText('Cancel')),
      ]),
    );
  }
}
