import '../widgets/action_menu.dart';
import '../widgets/record_session_route.dart';
import '../services/plan.dart';
import 'package:flutter/material.dart';
import '../data/skill_library.dart';
import '../data/health_store.dart';
import '../data/sample_data.dart';
import '../data/sc_store.dart';
import '../data/sport_store.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import '../widgets/ulvenik_icon.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/photo_picker.dart';
import '../theme/app_colors.dart';
import 'skills_list_screen.dart';
import 'goals_list_screen.dart';
import 'statistics_tab.dart';
import 'training_screen.dart';
import 'training_session_screen.dart';
import 'global_calendar_screen.dart';
import 'health_tab.dart';
import 'sc_tab.dart';
import 'dog_media_library.dart';
import 'sport_screens.dart';
import 'cover_photo_editor_screen.dart';
import '../l10n/app_strings.dart';

enum _FocusKind { training, sc, health }

enum _FocusState { scheduled, completed, given, notGiven }

class _FocusItem {
  final String? id;
  final _FocusKind kind;
  final String title;
  final TimeOfDay? time;
  final String? details; // prescribed details for health items
  _FocusState state;
  _FocusItem(this.kind, this.title, {this.id, this.time, this.details, this.state = _FocusState.scheduled});
}

class _Draft {
  final String title;
  final String type; // Training / S&C / Sport
  final DateTime savedAt;
  final TrainingSession? session;
  const _Draft(this.title, this.type, this.savedAt, {this.session});
}

class _UpcomingItem {
  final String? id;
  final String? healthDog;
  String title;
  final String category; // Training / S&C / Health / Sport
  DateTime when;
  _UpcomingItem(this.title, this.category, this.when, {this.id, this.healthDog});
}

/// Individual dog profile (Individual Dog Overview handover).
///
/// Full-width cover photo with name, breed, age and sex over a gradient and a
/// discreet Edit pencil; three equal stat cards below the cover (Sessions,
/// Total Time, Active Goals); tabs Overview | Training | S&C | Sport (Sport
/// Pack only) | Health | Media. Overview: Today's Focus, Continue (hidden
/// with no drafts) and Upcoming.
class DogProfileScreen extends StatefulWidget {
  final String? dogName;
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;

  /// Tab to open first, e.g. 'S&C' from the Training Sessions shortcut.
  final String initialTab;

  const DogProfileScreen({super.key, this.dogName, bool? hasSportPack, this.initialTab = 'Overview'}) : _hasSportPack = hasSportPack;

  @override
  State<DogProfileScreen> createState() => _DogProfileScreenState();
}

class _DogProfileScreenState extends State<DogProfileScreen> with SingleTickerProviderStateMixin {
  late final DogInfo _dog = SampleData.dogNamed(
    widget.dogName ?? (SampleData.myDogs.isNotEmpty ? SampleData.myDogs.first.name : 'Murphy'),
  );
  late final TabController _tabController;
  late final List<String> _tabs = [
    'Overview', 'Training', 'S&C', if (widget.hasSportPack) 'Sport', 'Health', 'Media',
  ];

  bool _hasData = true; // demo toggle: double-tap the dog's name
  CoverCrop get _coverCrop => CoverCrop(scale: _dog.coverCrop.scale, dx: _dog.coverCrop.dx, dy: _dog.coverCrop.dy);

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  final Set<String> _sessionDoneHealthIds = {};
  final Set<String> _sessionSkippedHealthIds = {};
  final Set<String> _dismissedUpcomingKeys = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: _tabs.indexOf(widget.initialTab).clamp(0, _tabs.length - 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Helpers ─────────────────────────────────────────────────────────────
  String _two(int n) => n.toString().padLeft(2, '0');
  String _hm(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}';
  String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';
  String _savedAgo(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'Saved just now';
    if (diff.inMinutes < 60) return 'Saved ${diff.inMinutes} min ago';
    if (diff.inHours < 24) return 'Saved ${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Saved yesterday';
    return 'Saved ${d.day} ${_months[d.month - 1]}';
  }

  String _iconFor(String category) => switch (category) {
        'Training' => UlvenikIcons.training,
        'S&C' => UlvenikIcons.strengthConditioning,
        'Health' => UlvenikIcons.health,
        _ => UlvenikIcons.calendar,
      };

  int get _activeGoals => GoalsStore.instance.goalsFor(_dog.name).where((g) => g.status == GoalStatus.active).length;

  int get _liveTrainingSessionsCount {
    if (!_hasData) return 0;
    return TrainingSessionStore.sessionsNotifier.value
        .where((s) => s.dogName == _dog.name && s.status != SessionStatus.draft && !s.isSportSession)
        .length;
  }

  int get _liveSessionsCount {
    if (!_hasData) return 0;
    final scCount = SCStore.instance.sessions(_dog.name).length;
    final sportInTrainingCount = TrainingSessionStore.sessionsNotifier.value
        .where((s) => s.dogName == _dog.name && s.status != SessionStatus.draft && s.isSportSession)
        .length;
    final sportCount = SportStore.instance.sessions(_dog.name).length;
    return _liveTrainingSessionsCount + scCount + sportInTrainingCount + sportCount;
  }

  int get _liveTotalMinutes {
    if (!_hasData) return 0;
    final trMins = TrainingSessionStore.sessionsNotifier.value
        .where((s) => s.dogName == _dog.name && s.status != SessionStatus.draft)
        .fold<int>(0, (sum, s) => sum + (s.durationMinutes ?? 0));
    final scMins = SCStore.instance
        .sessions(_dog.name)
        .fold<int>(0, (sum, s) => sum + (s.durationMinutes ?? 0));
    final spMins = SportStore.instance
        .sessions(_dog.name)
        .fold<int>(0, (sum, s) => sum + (s.durationMinutes ?? 0));
    return trMins + scMins + spMins;
  }

  String get _totalTime {
    final m = _liveTotalMinutes;
    if (m == 0) return '0h';
    final h = m ~/ 60;
    final r = m % 60;
    return r == 0 ? '${h}h' : '${h}h ${r}m';
  }

  void _push(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {}); // refresh counts (goals, etc.) changed on the pushed screen
  }

  void _goToTab(String name) {
    final i = _tabs.indexOf(name);
    if (i >= 0) _tabController.animateTo(i);
  }

  // ── Header actions ──────────────────────────────────────────────────────
  Future<void> _editCover() async {
    if (_dog.photoProvider == null) {
      final path = await pickPhotoPath(context);
      if (path == null || !mounted) return;
      DogsStore.instance.setPhoto(_dog, path);
      setState(() {});
    }
    final source = _dog.photoProvider!;
    final result = await Navigator.push<CoverCrop>(
      context,
      MaterialPageRoute(
        builder: (_) => CoverPhotoEditorScreen(
          image: source,
          dogName: _dog.name,
          initial: _coverCrop,
        ),
      ),
    );
    if (result != null && mounted) {
      DogsStore.instance.setCoverCrop(_dog, DogCoverCrop(scale: result.scale, dx: result.dx, dy: result.dy));
      setState(() {});
      AppSnackbar.show(context, message: 'Cover photo updated', type: SnackbarType.success);
    }
  }

  void _editDogDetails() {
    final nameCtrl = TextEditingController(text: _dog.name);
    final breedCtrl = TextEditingController(text: _dog.breed);
    final ageCtrl = TextEditingController(text: _dog.age);
    String sex = _dog.sex;
    String repStatus = _dog.reproductiveStatus;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundObsidian,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      UText(
                        'Edit Dog Details',
                        style: TextStyle(
                          color: AppColors.primaryTextOffWhite,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: AppColors.secondaryTextStoneGrey),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  UText('Dog Name', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.cardsCarbon,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  UText('Breed', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: breedCtrl,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.cardsCarbon,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  UText('Age', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: ageCtrl,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: AppColors.cardsCarbon,
                      hintText: AppStrings.tr('e.g. 2 yrs'),
                      hintStyle: TextStyle(color: AppColors.secondaryTextStoneGrey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: AppColors.cardBorder)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  UText('Sex', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final s in const ['Male', 'Female'])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheetState(() => sex = s),
                            child: Container(
                              height: 44,
                              margin: EdgeInsets.only(right: s == 'Male' ? 8 : 0, left: s == 'Female' ? 8 : 0),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: sex == s ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: sex == s ? AppColors.primaryForestGreen : AppColors.cardBorder),
                              ),
                              child: UText(
                                s,
                                style: TextStyle(
                                  color: sex == s ? AppColors.onForestGreen : AppColors.secondaryTextStoneGrey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  UText('Reproductive Status',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final rs in ['Intact', sex.toLowerCase() == 'male' ? 'Neutered' : 'Spayed', 'Unknown'])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheetState(() => repStatus = rs),
                            child: Container(
                              height: 40,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: repStatus == rs ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: repStatus == rs ? AppColors.primaryForestGreen : AppColors.cardBorder),
                              ),
                              child: UText(
                                rs,
                                style: TextStyle(
                                  color: repStatus == rs ? AppColors.onForestGreen : AppColors.secondaryTextStoneGrey,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        final newName = nameCtrl.text.trim();
                        final newBreed = breedCtrl.text.trim();
                        final newAge = ageCtrl.text.trim();
                        if (newName.isEmpty) return;
                        DogsStore.instance.updateDog(
                          _dog,
                          name: newName,
                          breed: newBreed.isEmpty ? 'Mixed Breed' : newBreed,
                          age: newAge.isEmpty ? '2 yrs' : newAge,
                          sex: sex,
                        );
                        DogsStore.instance.setReproductiveStatus(
                          newName,
                          repStatus,
                          date: repStatus == 'Unknown' ? null : DateTime.now(),
                        );
                        Navigator.pop(ctx);
                        setState(() {});
                        AppSnackbar.show(context, message: 'Dog details updated', type: SnackbarType.success);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryForestGreen,
                        foregroundColor: AppColors.onForestGreen,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const UText('Save Changes', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openProfileMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.edit, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Edit Dog Details', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              subtitle: UText('Change name, breed, age, and sex',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              onTap: () {
                Navigator.pop(ctx);
                _editDogDetails();
              },
            ),
            ListTile(
              leading: UlvenikIcon(UlvenikIcons.play, size: 22, color: AppColors.primaryTextOffWhite),
              title: UText('Edit Cover Photo', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              subtitle: UText('Update cover photo and repositioning',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
              onTap: () {
                Navigator.pop(ctx);
                _editCover();
              },
            ),
            ListTile(
              leading: const SizedBox(width: 22),
              title: UText('Archive Dog', style: TextStyle(color: AppColors.primaryTextOffWhite)),
              onTap: () {
                Navigator.pop(ctx);
                _confirm(
                  title: 'Archive ${_dog.name}?',
                  message: '${_dog.name} will be hidden from your active dogs. All records are kept.',
                  action: 'Archive Dog',
                  destructive: false,
                  onConfirm: () {
                    DogsStore.instance.setArchived(_dog, true);
                    Navigator.pop(context);
                  },
                );
              },
            ),
            ListTile(
              leading: const SizedBox(width: 22),
              title: UText('Delete Dog', style: TextStyle(color: AppColors.destructiveText)),
              onTap: () {
                Navigator.pop(ctx);
                _confirm(
                  title: 'Delete ${_dog.name}?',
                  message: 'This permanently deletes ${_dog.name}\'s profile. This cannot be undone.',
                  action: 'Delete Dog',
                  destructive: true,
                  onConfirm: () {
                    DogsStore.instance.delete(_dog.id);
                    Navigator.pop(context);
                  },
                );
              },
            ),
          ]),
        ),
      ),
    );
  }

  void _confirm({
    required String title,
    required String message,
    required String action,
    required bool destructive,
    required VoidCallback onConfirm,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            UText(title,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            UText(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14, height: 1.45)),
            const SizedBox(height: 22),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onConfirm();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: destructive ? const Color(0xD98B3A3A) : AppColors.primaryForestGreen,
                  foregroundColor: AppColors.primaryTextOffWhite,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: UText(action, style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 50,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(ctx),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryTextOffWhite,
                  side: BorderSide(color: AppColors.cardBorder),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const UText('Cancel'),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundObsidian,
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          _buildCover(),
          SliverToBoxAdapter(child: _buildStatCards()),
          SliverOverlapAbsorber(
            handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
            sliver: SliverPersistentHeader(
              pinned: true,
              delegate: _StickyTabBarDelegate(tabBar: _buildTabBar()),
            ),
          ),
        ],
        body: Builder(
          builder: (ctx) {
            final handle = NestedScrollView.sliverOverlapAbsorberHandleFor(ctx);
            return ListenableBuilder(
              listenable: handle,
              builder: (_, child) => Padding(
                padding: EdgeInsets.only(top: (handle.layoutExtent ?? 0.0).clamp(0.0, 200.0)),
                child: child,
              ),
              child: TabBarView(
                controller: _tabController,
                children: [
                  for (final t in _tabs)
                    switch (t) {
                      'Overview' => _buildOverview(),
                      'Training' => _buildTrainingTab(),
                      'S&C' => _buildStrengthConditioningTab(),
                      'Sport' => _buildSportTab(),
                      'Health' => _buildHealthTab(),
                      _ => _buildMediaTab(),
                    },
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: const UlvenikBottomNav(activeTab: UlvenikNavTab.dogs),
    );
  }

  Widget _buildCover() {
    final placeholder = Container(
      color: AppColors.surfaceElevated,
      alignment: Alignment.center,
      child: UlvenikIcon(UlvenikIcons.dogs, size: 56, color: AppColors.secondarySage),
    );
    return SliverAppBar(
      expandedHeight: 240,
      pinned: true,
      backgroundColor: AppColors.backgroundObsidian,
      surfaceTintColor: Colors.transparent,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: Material(
          color: const Color(0x88121212),
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: AppStrings.tr('Back'),
            padding: EdgeInsets.zero,
            icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.onForestGreen, size: 20),
            onPressed: () => Navigator.maybePop(context),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
          child: Material(
            color: const Color(0x88121212),
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: AppStrings.tr('Profile options'),
              padding: EdgeInsets.zero,
              icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.onForestGreen, size: 20),
              onPressed: _openProfileMenu,
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.pin,
        background: ListenableBuilder(
          listenable: DogsStore.instance,
          builder: (context, _) => Stack(fit: StackFit.expand, children: [
            CroppedCover(
              image: _dog.photoProvider,
              crop: _coverCrop,
              placeholder: placeholder,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.35, 0.65, 1.0],
                  colors: [Color(0x66121212), Colors.transparent, Color(0x80121212), Color(0xD9121212)],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 64,
              bottom: 16,
              child: GestureDetector(
                onDoubleTap: () => setState(() => _hasData = !_hasData),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  UText(_dog.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.onForestGreen, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
                  const SizedBox(height: 2),
                  UText(_dog.details, style: const TextStyle(color: Color(0xFFD5DAD7), fontSize: 14)),
                ]),
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: Material(
                color: const Color(0x99121212),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: AppStrings.tr('Edit cover photo'),
                  onPressed: _editCover,
                  icon: UlvenikIcon(UlvenikIcons.edit, size: 18, color: AppColors.primaryTextOffWhite),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Listenable get _liveStoreListenable => Listenable.merge([
        TrainingSessionStore.sessionsNotifier,
        SCStore.instance,
        SportStore.instance,
        HealthStore.instance,
        GoalsStore.instance,
        DogsStore.instance,
      ]);

  Widget _buildStatCards() {
    return ListenableBuilder(
      listenable: _liveStoreListenable,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _StatCard(
                icon: UlvenikIcons.recordSession,
                value: '$_liveSessionsCount',
                label: 'Sessions',
                onTap: () => _push(TrainingScreen(initialDogName: _dog.name)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                icon: UlvenikIcons.trainingTime,
                value: _totalTime,
                label: 'Total Time',
                onTap: () => _goToTab('Training'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                icon: UlvenikIcons.goals,
                value: '${_hasData ? _activeGoals : 0}',
                label: 'Active Goals',
                onTap: () => _push(GoalsListScreen(dogName: _dog.name, initialFilter: GoalStatus.active)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, right: 2),
            child: IconButton(
              tooltip: AppStrings.tr('Back'),
              icon: UlvenikIcon(UlvenikIcons.back, color: AppColors.primaryTextOffWhite, size: 20),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
          Expanded(
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              indicatorColor: AppColors.primaryForestGreen,
              indicatorWeight: 2.5,
              labelColor: AppColors.primaryTextOffWhite,
              unselectedLabelColor: AppColors.secondaryTextStoneGrey,
              labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              unselectedLabelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400),
              dividerColor: Colors.transparent,
              tabs: [
                for (final t in _tabs)
                  Tab(
                    icon: t == 'Sport'
                        ? const Icon(Icons.emoji_events_outlined, size: 18)
                        : UlvenikIcon(
                      switch (t) {
                        'Overview' => UlvenikIcons.dogs,
                        'Training' => UlvenikIcons.training,
                        'S&C' => UlvenikIcons.strengthConditioning,
                        'Health' => UlvenikIcons.health,
                        _ => UlvenikIcons.play,
                      },
                      size: 18,
                    ),
                    text: t,
                    iconMargin: const EdgeInsets.only(bottom: 2),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Overview ────────────────────────────────────────────────────────────
  Widget _buildOverview() {
    return ListenableBuilder(
      listenable: _liveStoreListenable,
      builder: (context, _) => _buildOverviewBody(TrainingSessionStore.sessionsNotifier.value),
    );
  }

  Widget _buildOverviewBody(List<TrainingSession> sessions) {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);

    final focus = <_FocusItem>[];
    if (_hasData) {
      for (final r in HealthStore.instance.reminders(_dog.name)) {
        if (DateUtils.isSameDay(r.due, today)) {
          final state = (r.completed || _sessionDoneHealthIds.contains(r.id))
              ? _FocusState.given
              : _sessionSkippedHealthIds.contains(r.id)
                  ? _FocusState.notGiven
                  : _FocusState.scheduled;
          focus.add(_FocusItem(
            _FocusKind.health,
            r.title,
            id: r.id,
            time: r.hasTime ? TimeOfDay.fromDateTime(r.due) : null,
            details: r.notes.isNotEmpty ? r.notes : null,
            state: state,
          ));
        }
      }
      for (final s in sessions) {
        if (s.dogName == _dog.name &&
            s.status != SessionStatus.draft &&
            !s.isSportSession &&
            DateUtils.isSameDay(s.date, today)) {
          focus.add(_FocusItem(
            _FocusKind.training,
            s.title,
            time: s.startTime,
            state: _FocusState.completed,
          ));
        }
      }
      for (final s in SCStore.instance.sessions(_dog.name)) {
        if (DateUtils.isSameDay(s.at, today)) {
          focus.add(_FocusItem(
            _FocusKind.sc,
            s.name,
            time: TimeOfDay.fromDateTime(s.at),
            state: _FocusState.completed,
          ));
        }
      }
    }

    final drafts = _hasData
        ? [
            for (final s in sessions)
              if (s.dogName == _dog.name && s.status == SessionStatus.draft)
                _Draft(s.title, 'Training', s.savedAt ?? s.date, session: s),
          ]
        : <_Draft>[];

    final upcoming = <_UpcomingItem>[];
    if (_hasData) {
      for (final r in HealthStore.instance.upcoming(_dog.name)) {
        final key = 'h:${r.id}';
        if (!DateUtils.isSameDay(r.due, today) && !_dismissedUpcomingKeys.contains(key)) {
          upcoming.add(_UpcomingItem(r.title, 'Health', r.due, id: r.id, healthDog: _dog.name));
        }
      }
      for (final c in SportStore.instance.competitions(_dog.name)) {
        final key = 'c:${c.id}';
        if (c.date.isAfter(now) &&
            c.status.toLowerCase() == 'upcoming' &&
            !_dismissedUpcomingKeys.contains(key)) {
          upcoming.add(_UpcomingItem(c.name, 'Sport', c.date, id: c.id));
        }
      }
      upcoming.sort((a, b) => a.when.compareTo(b.when));
    }

    focus.sort((a, b) {
      if (a.time == null && b.time == null) return 0;
      if (a.time == null) return 1;
      if (b.time == null) return -1;
      return (a.time!.hour * 60 + a.time!.minute).compareTo(b.time!.hour * 60 + b.time!.minute);
    });

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: [
        const _SectionTitle("Today's Focus"),
        if (focus.isEmpty)
          const _EmptyBox(icon: UlvenikIcons.calendar, message: 'Nothing scheduled for today')
        else
          _Group(children: [for (final f in focus) _buildFocusRow(f)]),

        if (drafts.isNotEmpty) ...[
          const SizedBox(height: 28),
          _SectionTitle('Continue',
              trailing: drafts.length > 3 ? _LinkButton(label: 'View All', onTap: () => _showAllDrafts(drafts)) : null),
          for (final d in drafts.take(3)) ...[
            _buildDraftCard(d),
            const SizedBox(height: 10),
          ],
        ],

        const SizedBox(height: 28),
        _SectionTitle('Upcoming',
            trailing: _LinkButton(label: 'View All', onTap: () => _push(const GlobalCalendarScreen()))),
        if (upcoming.isEmpty)
          const _EmptyBox(icon: UlvenikIcons.calendar, message: 'No upcoming activities')
        else
          _Group(children: [for (final u in upcoming.take(3)) _buildUpcomingRow(u)]),
      ],
    );
  }

  Widget _buildFocusRow(_FocusItem f) {
    final category = switch (f.kind) {
      _FocusKind.training => 'Training',
      _FocusKind.sc => 'S&C',
      _FocusKind.health => 'Health',
    };
    // Recorded sessions were not necessarily scheduled: show their time only.
    final when = f.kind == _FocusKind.health
        ? (f.time == null ? 'Due Today' : 'Due ${_hm(f.time!)}')
        : f.state == _FocusState.completed
        ? (f.time == null ? 'Today' : _hm(f.time!))
        : (f.time == null ? 'Scheduled Today' : 'Scheduled ${_hm(f.time!)}');

    Widget trailing;
    switch (f.state) {
      case _FocusState.completed:
      case _FocusState.given:
        trailing = Row(mainAxisSize: MainAxisSize.min, children: [
          UText(f.state == _FocusState.given ? 'Given' : 'Completed',
              style: const TextStyle(color: Color(0xFF6FBF8E), fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          const UlvenikIcon(UlvenikIcons.completed, size: 18, color: Color(0xFF6FBF8E)),
        ]);
      case _FocusState.notGiven:
        trailing = UText('Not Given', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13));
      case _FocusState.scheduled:
        trailing = _SmallButton(
          label: f.kind == _FocusKind.health ? 'Log' : 'Start',
          onTap: () => _actOnFocus(f),
        );
    }

    return InkWell(
      onTap: () => _actOnFocus(f),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          _IconTile(icon: _iconFor(category)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(f.title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              UText('$category · $when', style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ]),
          ),
          const SizedBox(width: 8),
          trailing,
        ]),
      ),
    );
  }

  void _actOnFocus(_FocusItem f) {
    switch (f.kind) {
      case _FocusKind.health:
        _openHealthLog(f);
      case _FocusKind.training:
        if (f.state == _FocusState.completed) {
          _push(const TrainingScreen());
        } else {
          openNewTrainingSession(context, dogName: _dog.name);
        }
      case _FocusKind.sc:
        openRecordSession(context, type: 'sc', dog: _dog.name);
    }
  }

  Future<void> _openHealthLog(_FocusItem f) async {
    final given = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _HealthFocusLogSheet(
        item: f,
        dogName: _dog.name,
        initialTimeText: _hm(TimeOfDay.now()),
      ),
    );
    if (!mounted || given == null) return;
    setState(() {
      f.state = given ? _FocusState.given : _FocusState.notGiven;
      if (f.id != null) {
        if (given) {
          _sessionDoneHealthIds.add(f.id!);
          _sessionSkippedHealthIds.remove(f.id!);
        } else {
          _sessionSkippedHealthIds.add(f.id!);
          _sessionDoneHealthIds.remove(f.id!);
        }
      }
    });
    AppSnackbar.show(context,
        message: given ? 'Logged as given' : 'Logged as not given', type: SnackbarType.success);
  }

  Widget _buildDraftCard(_Draft d) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            UText(d.title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            UText('${d.type} · ${_savedAgo(d.savedAt)}',
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
          ]),
        ),
        TextButton.icon(
          onPressed: () => _resume(d),
          icon: UlvenikIcon(UlvenikIcons.play, size: 20, color: AppColors.primaryTextOffWhite),
          label: UText('Resume', style: TextStyle(color: AppColors.primaryTextOffWhite, fontWeight: FontWeight.w600)),
          style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
        ),
      ]),
    );
  }

  void _resume(_Draft d) {
    if (d.type == 'S&C') {
      openRecordSession(context, type: 'sc', dog: _dog.name);
      return;
    }
    if (d.session != null) {
      _push(TrainingSessionScreen(session: d.session!));
      return;
    }
    _push(TrainingSessionScreen(
      session: TrainingSession(
        id: 'draft_${d.savedAt.millisecondsSinceEpoch}',
        dogName: _dog.name,
        dogInitial: _dog.name[0],
        dogCategory: _dog.isClient ? 'Client Dogs' : 'My Dogs',
        title: d.title,
        dateLabel: _savedAgo(d.savedAt),
        date: d.savedAt,
        startTime: TimeOfDay.fromDateTime(d.savedAt),
        status: SessionStatus.draft,
        recordedSkills: const [],
        notes: '',
        dogColor: AppColors.secondarySage,
      ),
    ));
  }

  void _showAllDrafts(List<_Draft> drafts) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.backgroundObsidian,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              UText('All Drafts',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              for (final d in drafts) ...[_buildDraftCard(d), const SizedBox(height: 10)],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUpcomingRow(_UpcomingItem u) {
    return InkWell(
      onTap: () => _openUpcoming(u),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          SizedBox(
            width: 40,
            child: Column(children: [
              UText('${u.when.day}',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
              UText(_months[u.when.month - 1],
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
            ]),
          ),
          Container(width: 1, height: 34, color: AppColors.cardBorder, margin: const EdgeInsets.symmetric(horizontal: 12)),
          UlvenikIcon(_iconFor(u.category), size: 18, color: AppColors.secondaryTextStoneGrey),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              UText(u.title, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14, fontWeight: FontWeight.w500)),
              UText('${u.category} · ${_hm(TimeOfDay.fromDateTime(u.when))}',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
            ]),
          ),
          UlvenikIcon(UlvenikIcons.details, size: 18, color: AppColors.secondaryTextStoneGrey),
        ]),
      ),
    );
  }

  void _openUpcoming(_UpcomingItem u) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardsCarbon,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: UText(u.title,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              ),
              PopupMenuButton<String>(
                tooltip: AppStrings.tr('More actions'),
                color: AppColors.backgroundObsidian,
                icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
                onSelected: (v) {
                  Navigator.pop(ctx);
                  switch (v) {
                    case 'edit':
                      _editUpcoming(u);
                    case 'reschedule':
                      _rescheduleUpcoming(u);
                    case 'cancel':
                      _cancelUpcoming(u);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: UText('Edit', style: TextStyle(color: AppColors.primaryTextOffWhite))),
                  PopupMenuItem(
                      value: 'reschedule', child: UText('Reschedule', style: TextStyle(color: AppColors.primaryTextOffWhite))),
                  PopupMenuItem(value: 'cancel', child: UText('Cancel', style: TextStyle(color: AppColors.destructiveText))),
                ],
              ),
            ]),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _detailRow('Dog', _dog.name),
                _detailRow('Category', u.category),
                _detailRow('Date', _date(u.when)),
                _detailRow('Time', _hm(TimeOfDay.fromDateTime(u.when))),
                if (u.category != 'Health') ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        u.category == 'Training'
                            ? openNewTrainingSession(context, dogName: _dog.name)
                            : openRecordSession(context, type: 'sc', dog: _dog.name);
                      },
                      icon: const UlvenikIcon(UlvenikIcons.recordSession, size: 20),
                      label: const UText('Start Session', style: TextStyle(fontWeight: FontWeight.w600)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryForestGreen,
                        foregroundColor: AppColors.onForestGreen,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(width: 90, child: UText(label, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14))),
          Expanded(child: UText(value, style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14))),
        ]),
      );

  Future<void> _editUpcoming(_UpcomingItem u) async {
    final nextTitle = await showDialog<String>(
      context: context,
      builder: (_) => _EditUpcomingDialog(initialTitle: u.title),
    );
    if (nextTitle != null && nextTitle.isNotEmpty && mounted) {
      setState(() => u.title = nextTitle);
    }
  }

  Future<void> _rescheduleUpcoming(_UpcomingItem u) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: u.when.isBefore(now) ? now : u.when,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 5),
    );
    if (d == null || !mounted) return;
    final t = await pickTime24(context, TimeOfDay.fromDateTime(u.when));
    if (t == null || !mounted) return;
    setState(() => u.when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
    AppSnackbar.show(context, message: 'Rescheduled to ${_date(u.when)}, ${_hm(t)}', type: SnackbarType.success);
  }

  void _cancelUpcoming(_UpcomingItem u) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardsCarbon,
        title: UText('Cancel this activity?', style: TextStyle(color: AppColors.primaryTextOffWhite)),
        content: UText('"${u.title}" will be removed from your schedule. Completed records are not affected.',
            style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const UText('Keep')),
          TextButton(
            onPressed: () {
              if (u.healthDog != null && u.id != null) {
                HealthStore.instance.deleteReminder(u.healthDog!, u.id!);
              } else if (u.id != null) {
                setState(() => _dismissedUpcomingKeys.add('${u.category == 'Sport' ? 'c' : 'h'}:${u.id}'));
              }
              Navigator.pop(ctx);
            },
            child: UText('Cancel Activity', style: TextStyle(color: AppColors.destructiveText)),
          ),
        ],
      ),
    );
  }

  // ── Other tabs (reviewed in their own sections) ─────────────────────────
  Widget _card({required String title, required String subtitle, required String icon, required List<Widget> actions, Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: UText(title,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          trailing ?? UlvenikIcon(icon, size: 20, color: AppColors.secondarySage),
        ]),
        const SizedBox(height: 8),
        UText(subtitle, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
        const SizedBox(height: 16),
        ...actions,
      ]),
    );
  }

  ButtonStyle get _primaryStyle => ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryForestGreen,
        foregroundColor: AppColors.onForestGreen,
        minimumSize: const Size(double.infinity, 46),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      );

  Widget _buildSkillsTile() {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _push(SkillsListScreen(dogName: _dog.name, breed: _dog.breed, hasData: _hasData)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(border: Border.all(color: AppColors.cardBorder), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primaryForestGreen.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: UlvenikIcon(UlvenikIcons.skills, size: 20, color: AppColors.primaryTextOffWhite),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                UText('Skills & Exercises',
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                ValueListenableBuilder<List<SkillCatalogEntry>>(
                  valueListenable: TrainingSessionStore.skillCatalogNotifier,
                  builder: (context, _, _) {
                    final catalog = TrainingSessionStore.catalogForDog(_dog.name);
                    final text = catalog.isEmpty
                        ? 'No skills yet'
                        : () {
                            final skillCount = catalog.length;
                            final exCount = catalog.fold<int>(0, (s, e) => s + SkillLibrary.exercises(e.skillName, _dog.name).length);
                            return '$skillCount ${skillCount == 1 ? 'skill' : 'skills'} · $exCount ${exCount == 1 ? 'exercise' : 'exercises'}';
                          }();
                    return UText(
                      text,
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5),
                    );
                  },
                ),
              ]),
            ),
            UlvenikIcon(UlvenikIcons.details, color: AppColors.secondaryTextStoneGrey),
          ]),
        ),
      ),
    );
  }

  Widget _buildTrainingTab() {
    return ListenableBuilder(
      listenable: _liveStoreListenable,
      builder: (context, _) {
        final trCount = _liveTrainingSessionsCount;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            _buildSkillsTile(),
            const SizedBox(height: 16),
            _card(
              title: 'Training Sessions',
              subtitle: '$trCount ${trCount == 1 ? 'session' : 'sessions'} recorded',
              icon: UlvenikIcons.training,
              trailing: TextButton(
                onPressed: () => _push(TrainingScreen(initialDogName: _dog.name, excludeSport: true)),
                child: const UText('View Sessions'),
              ),
              actions: [
                ElevatedButton.icon(
                  onPressed: () => openNewTrainingSession(context, dogName: _dog.name),
                  icon: const UlvenikIcon(UlvenikIcons.recordSession, size: 18),
                  label: const UText('Record Session'),
                  style: _primaryStyle,
                ),
              ],
            ),
            const SizedBox(height: 16),
            StatisticsTab(hasData: _hasData && trCount > 0, dogName: _dog.name),
          ],
        );
      },
    );
  }

  Widget _buildStrengthConditioningTab() => SCTab(dogName: _dog.name);

  Widget _buildHealthTab() => HealthTab(dogName: _dog.name);

  Widget _buildSportTab() => SportTab(dogName: _dog.name);

  Widget _buildMediaTab() => DogMediaLibrary(dogName: _dog.name);
}

// ── Pieces ────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  final VoidCallback onTap;
  const _StatCard({required this.icon, required this.value, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$label: $value',
      child: Material(
        color: AppColors.cardsCarbon,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.cardBorder)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              UlvenikIcon(icon, size: 22, color: AppColors.secondarySage),
              const SizedBox(height: 8),
              UText(value,
                  maxLines: 1,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              UText(label,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const _SectionTitle(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SizedBox(
        height: 40,
        child: Row(children: [
          Expanded(
            child: UText(text,
                style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          ?trailing,
        ]),
      ),
    );
  }
}

class _LinkButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _LinkButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: AppColors.primaryTextOffWhite.withValues(alpha: 0.85)),
        child: UText(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      );
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.cardsCarbon,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(color: AppColors.cardBorder, height: 1),
            children[i],
          ],
        ]),
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final String icon;
  final String message;
  const _EmptyBox({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        decoration: BoxDecoration(
          color: AppColors.cardsCarbon,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(children: [
          UlvenikIcon(icon, size: 26, color: AppColors.secondarySage),
          const SizedBox(height: 10),
          UText(message, style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
        ]),
      );
}

class _IconTile extends StatelessWidget {
  final String icon;
  const _IconTile({required this.icon});

  @override
  Widget build(BuildContext context) => Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primaryForestGreen.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(10),
        ),
        child: UlvenikIcon(icon, size: 19, color: AppColors.primaryTextOffWhite),
      );
}

class _SmallButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SmallButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 36,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primaryTextOffWhite,
            side: BorderSide(color: AppColors.primaryForestGreen),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: const Size(64, 36),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: UText(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      );
}

class _Toggle extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Toggle({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryForestGreen : AppColors.backgroundObsidian,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.primaryForestGreen : AppColors.cardBorder),
          ),
          child: UText(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? AppColors.primaryTextOffWhite : AppColors.secondaryTextStoneGrey,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              )),
        ),
      );
}

class _StickyTabBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget tabBar;
  const _StickyTabBarDelegate({required this.tabBar});

  @override
  double get minExtent => 60;

  @override
  double get maxExtent => 60;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => tabBar;

  @override
  bool shouldRebuild(_StickyTabBarDelegate oldDelegate) => oldDelegate.tabBar != tabBar;
}

class _HealthFocusLogSheet extends StatefulWidget {
  final _FocusItem item;
  final String dogName;
  final String initialTimeText;
  const _HealthFocusLogSheet({
    required this.item,
    required this.dogName,
    required this.initialTimeText,
  });

  @override
  State<_HealthFocusLogSheet> createState() => _HealthFocusLogSheetState();
}

class _HealthFocusLogSheetState extends State<_HealthFocusLogSheet> {
  late bool _given;
  late TimeOfDay _time;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    _given = widget.item.state != _FocusState.notGiven;
    _time = TimeOfDay.now();
    _notes = TextEditingController();
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  String _fmtTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final f = widget.item;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              UText(f.title,
                  style: TextStyle(
                      color: AppColors.primaryTextOffWhite,
                      fontSize: 18,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              UText(
                [
                  widget.dogName,
                  if (f.details != null) f.details!,
                  if (f.time != null) 'Due ${_fmtTime(f.time!)}',
                ].join(' · '),
                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                    child: _Toggle(
                        label: 'Given',
                        selected: _given,
                        onTap: () => setState(() => _given = true))),
                const SizedBox(width: 10),
                Expanded(
                    child: _Toggle(
                        label: 'Skipped / Not Given',
                        selected: !_given,
                        onTap: () => setState(() => _given = false))),
              ]),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final t = await pickTime24(context, _time);
                  if (t != null && mounted) setState(() => _time = t);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                      color: AppColors.backgroundObsidian,
                      borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Expanded(
                        child: UText('Actual time',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey))),
                    UText(_fmtTime(_time),
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                maxLines: 3,
                minLines: 2,
                style: TextStyle(color: AppColors.primaryTextOffWhite),
                decoration: InputDecoration(
                  hintText: _given ? 'Notes (optional)' : 'Reason or notes (optional)',
                  filled: true,
                  fillColor: AppColors.backgroundObsidian,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, _given),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const UText('Save', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditUpcomingDialog extends StatefulWidget {
  final String initialTitle;
  const _EditUpcomingDialog({required this.initialTitle});

  @override
  State<_EditUpcomingDialog> createState() => _EditUpcomingDialogState();
}

class _EditUpcomingDialogState extends State<_EditUpcomingDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardsCarbon,
      title: UText('Edit', style: TextStyle(color: AppColors.primaryTextOffWhite)),
      content: TextField(
        controller: _ctrl,
        style: TextStyle(color: AppColors.primaryTextOffWhite),
        decoration: InputDecoration(labelText: AppStrings.tr('Activity name')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const UText('Cancel')),
        TextButton(
          onPressed: () {
            final t = _ctrl.text.trim();
            Navigator.pop(context, t.isEmpty ? null : t);
          },
          child: const UText('Save'),
        ),
      ],
    );
  }
}
