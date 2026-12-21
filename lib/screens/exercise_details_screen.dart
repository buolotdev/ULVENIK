import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../data/skill_library.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/skill_parts.dart';
import 'training_session_screen.dart';
import 'edit_exercise_screen.dart';
import 'skill_details_screen.dart';
import '../l10n/app_strings.dart';
import 'training_screen.dart';

class ExerciseDetailsScreen extends StatefulWidget {
  final String exerciseName;
  final String skillName;
  final String dogName;

  const ExerciseDetailsScreen({
    super.key,
    this.exerciseName = '',
    this.skillName = '',
    this.dogName = '',
  });

  @override
  State<ExerciseDetailsScreen> createState() => _ExerciseDetailsScreenState();
}

class _ExerciseDetailsScreenState extends State<ExerciseDetailsScreen> {
  late String _name = widget.exerciseName;
  String get _key => SkillLibrary.exerciseKey(widget.skillName, _name, widget.dogName);

  Future<void> _archive(bool archive) async {
    if (archive &&
        !await confirmSkillAction(context,
            title: 'Archive Exercise?',
            message:
                'Archiving this exercise will hide it from your active exercise list. Your training history and progress will be retained, and you can restore the exercise at any time.',
            action: 'Archive Exercise')) {
      return;
    }
    SkillLibrary.update(_key, archived: archive);
    if (!mounted) return;
    AppSnackbar.show(context,
        message: archive ? 'Exercise archived' : 'Exercise restored', type: SnackbarType.success);
    if (archive) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await confirmSkillAction(context,
        title: 'Delete Exercise?',
        message:
            'This exercise will be permanently deleted and cannot be restored. Previous training sessions and historical progress will be retained.',
        action: 'Delete Exercise',
        destructive: true,
        deleted: 'The exercise with its description, notes and photo',
        retained: 'Past session records, their media, goals and historical statistics');
    if (!ok || !mounted) return;
    final name = _name;
    Navigator.pop(context);
    AppSnackbar.show(context, message: 'Exercise deleted', type: SnackbarType.success);
    SkillLibrary.deleteExercise(widget.skillName, name, widget.dogName);
  }

  Future<void> _edit() async {
    final renamed = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => EditExerciseScreen(
          exerciseName: _name,
          skillName: widget.skillName,
          dogName: widget.dogName,
        ),
      ),
    );
    if (renamed != null && mounted) setState(() => _name = renamed);
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: UlvenikIcon(UlvenikIcons.edit, color: AppColors.primaryTextOffWhite),
                title: UText('Edit Exercise', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  _edit();
                },
              ),
              ListTile(
                leading: Icon(Icons.archive_outlined, color: AppColors.primaryForestGreen),
                title: UText(SkillLibrary.info(_key).archived ? 'Restore Exercise' : 'Archive Exercise',
                    style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  _archive(!SkillLibrary.info(_key).archived);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline, color: AppColors.destructiveText),
                title: UText('Delete Exercise', style: TextStyle(color: AppColors.destructiveText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _delete();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundObsidian,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.primaryForestGreen),
          onPressed: () => Navigator.pop(context),
        ),
        title: UText(
          'Exercise Details',
          style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
            onPressed: _showMoreMenu,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge(
            [TrainingSessionStore.skillCatalogNotifier, TrainingSessionStore.sessionsNotifier]),
        builder: (context, _) {
          final info = SkillLibrary.info(_key);
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHero(),
                _buildNameDescription(info.description),
                if (info.archived)
                  Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: emptyCard('Archived')),
                _buildRecordButton(),
                const SizedBox(height: 24),
                _buildSkillHierarchy(),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LinkedGoals(dogName: widget.dogName, name: _name, title: 'Active Goal'),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    sectionTitle('Notes'),
                    const SizedBox(height: 8),
                    InkWell(onTap: _edit, child: emptyCard(info.notes.isEmpty ? 'Add notes...' : info.notes)),
                  ]),
                ),
                const SizedBox(height: 24),
                _buildRecentSessions(),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Cover ───────────────────────────────────────────────────────────────
  Widget _buildHero() {
    return SizedBox(
      height: 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (SkillLibrary.exerciseImage(widget.skillName, _name, widget.dogName) case final image?)
            Image(image: image, fit: BoxFit.cover)
          else
            ColoredBox(color: AppColors.cardsCarbon),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.backgroundObsidian.withValues(alpha: 0.0),
                  AppColors.backgroundObsidian.withValues(alpha: 0.6),
                  AppColors.backgroundObsidian,
                ],
                stops: const [0.0, 0.7, 1.0],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNameDescription(String description) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            _name,
            style: TextStyle(
              color: AppColors.primaryTextOffWhite,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 8),
            UText(
              description,
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45),
            ),
          ],
        ],
      ),
    );
  }

  // ── Record Session (single button) ──────────────────────────────────────
  Widget _buildRecordButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: () => openNewTrainingSession(context,
              dogName: widget.dogName, skill: widget.skillName, exercise: _name),
          icon: const UlvenikIcon(UlvenikIcons.recordSession, size: 20),
          label: const UText('Record Session', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryForestGreen,
            foregroundColor: AppColors.onForestGreen,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }

  // ── Linked Skill ────────────────────────────────────────────────────────
  Widget _buildSkillHierarchy() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'Linked Skill',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SkillDetailsScreen(skillName: widget.skillName, dogName: widget.dogName),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardsCarbon,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(11),
                      child: UlvenikIcon(UlvenikIcons.skills, color: AppColors.secondarySage),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UText(
                          widget.skillName,
                          style: TextStyle(
                              color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        UText(
                          'View ${widget.skillName}',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Recent Sessions ─────────────────────────────────────────────────────
  Widget _buildRecentSessions() {
    final sessions = SkillLibrary.sessions(widget.dogName, widget.skillName, _name);
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        sectionTitle('Recent Sessions'),
        const SizedBox(height: 12),
        if (sessions.isEmpty) emptyCard('No sessions recorded yet.'),
        for (final x in sessions.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => TrainingSessionScreen(session: x))),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: skillCardDecoration(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  UText(x.title,
                      style: TextStyle(
                          color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  UText('${x.date.day} ${months[x.date.month - 1]} ${x.date.year} · ${x.durationMinutes}m',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
                ]),
              ),
            ),
          ),
        if (sessions.isNotEmpty)
          Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TrainingScreen(initialDogName: widget.dogName, initialQuery: _name))),
              child: const UText('View All Sessions'),
            ),
          ),
      ]),
    );
  }
}
