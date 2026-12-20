import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import 'add_client_screen.dart';
import 'client_dog_profile_screen.dart';
import 'client_notes_screen.dart';
import 'client_profile_screen.dart';
import 'clients_page_screen.dart';
import 'create_goal_screen.dart';
import 'edit_client_screen.dart';
import 'global_calendar_screen.dart';
import 'record_session_screen.dart';
import 'trainer_analytics_screen.dart';
import 'trainer_notifications_screen.dart';
import 'trainer_profile_screen.dart';
import 'trainer_workspace_settings_screen.dart';
import '../l10n/app_strings.dart';

class TrainerBusinessProfile {
  final String businessName;
  final String trainerName;
  final String tagline;
  final String credentials;
  final String email;
  final String phone;
  final String website;
  final String location;
  final String bio;
  final List<String> specialisms;
  final bool showLogoOnReports;
  final bool showCredentialsOnPortal;
  final bool allowDirectBookingRequests;

  const TrainerBusinessProfile({
    required this.businessName,
    required this.trainerName,
    required this.tagline,
    required this.credentials,
    required this.email,
    required this.phone,
    required this.website,
    required this.location,
    required this.bio,
    required this.specialisms,
    this.showLogoOnReports = true,
    this.showCredentialsOnPortal = true,
    this.allowDirectBookingRequests = true,
  });

  String get firstName {
    final trimmed = trainerName.trim();
    if (trimmed.isEmpty) return 'Trainer';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  TrainerBusinessProfile copyWith({
    String? businessName,
    String? trainerName,
    String? tagline,
    String? credentials,
    String? email,
    String? phone,
    String? website,
    String? location,
    String? bio,
    List<String>? specialisms,
    bool? showLogoOnReports,
    bool? showCredentialsOnPortal,
    bool? allowDirectBookingRequests,
  }) {
    return TrainerBusinessProfile(
      businessName: businessName ?? this.businessName,
      trainerName: trainerName ?? this.trainerName,
      tagline: tagline ?? this.tagline,
      credentials: credentials ?? this.credentials,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      website: website ?? this.website,
      location: location ?? this.location,
      bio: bio ?? this.bio,
      specialisms: specialisms ?? this.specialisms,
      showLogoOnReports: showLogoOnReports ?? this.showLogoOnReports,
      showCredentialsOnPortal:
          showCredentialsOnPortal ?? this.showCredentialsOnPortal,
      allowDirectBookingRequests:
          allowDirectBookingRequests ?? this.allowDirectBookingRequests,
    );
  }
}

class TrainerClientDog {
  final String id;
  final String name;
  final String breed;
  final String ageLabel;
  final String sexLabel;
  final String weightLabel;
  final String status;
  final String focusArea;
  final int sessionsCompleted;
  final int activeGoals;
  final int homeworkAssigned;
  final double progressRatio;
  final String medicalAlert;
  final List<double> weeklyAdherence;

  const TrainerClientDog({
    required this.id,
    required this.name,
    required this.breed,
    required this.ageLabel,
    this.sexLabel = 'Male · Intact',
    this.weightLabel = '28.4 kg',
    this.status = 'Active',
    this.focusArea = 'Obedience & Recall',
    this.sessionsCompleted = 14,
    this.activeGoals = 3,
    this.homeworkAssigned = 2,
    this.progressRatio = 0.78,
    this.medicalAlert = 'None reported',
    this.weeklyAdherence = const [0.65, 0.80, 0.72, 0.90, 0.85, 0.78, 0.92],
  });

  TrainerClientDog copyWith({
    String? name,
    String? breed,
    String? ageLabel,
    String? sexLabel,
    String? weightLabel,
    String? status,
    String? focusArea,
    int? sessionsCompleted,
    int? activeGoals,
    int? homeworkAssigned,
    double? progressRatio,
    String? medicalAlert,
    List<double>? weeklyAdherence,
  }) {
    return TrainerClientDog(
      id: id,
      name: name ?? this.name,
      breed: breed ?? this.breed,
      ageLabel: ageLabel ?? this.ageLabel,
      sexLabel: sexLabel ?? this.sexLabel,
      weightLabel: weightLabel ?? this.weightLabel,
      status: status ?? this.status,
      focusArea: focusArea ?? this.focusArea,
      sessionsCompleted: sessionsCompleted ?? this.sessionsCompleted,
      activeGoals: activeGoals ?? this.activeGoals,
      homeworkAssigned: homeworkAssigned ?? this.homeworkAssigned,
      progressRatio: progressRatio ?? this.progressRatio,
      medicalAlert: medicalAlert ?? this.medicalAlert,
      weeklyAdherence: weeklyAdherence ?? this.weeklyAdherence,
    );
  }
}

class TrainerClient {
  final String id;
  final String fullName;
  final String email;
  final String phone;
  final String location;
  final String status; // Active, Pending, Paused, Archived
  final String programme;
  final String joinedLabel;
  final String nextSessionLabel;
  final String lastActivityLabel;
  final String internalNotes;
  final bool portalConnected;
  final bool shareSessionSummaries;
  final bool shareHomeworkTasks;
  final bool canViewHealthRecords;
  final int lessonsCompleted;
  final int lessonsRemaining;
  final List<TrainerClientDog> dogs;

  const TrainerClient({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.location,
    required this.status,
    required this.programme,
    required this.joinedLabel,
    required this.nextSessionLabel,
    required this.lastActivityLabel,
    required this.internalNotes,
    this.portalConnected = true,
    this.shareSessionSummaries = true,
    this.shareHomeworkTasks = true,
    this.canViewHealthRecords = false,
    this.lessonsCompleted = 8,
    this.lessonsRemaining = 4,
    required this.dogs,
  });

  String get firstName {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'Client';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'CL';
    if (parts.length == 1) {
      return parts.first
          .substring(0, math.min(2, parts.first.length))
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get dogNamesSummary =>
      dogs.isEmpty ? 'No dogs linked' : dogs.map((d) => d.name).join(', ');

  TrainerClient copyWith({
    String? fullName,
    String? email,
    String? phone,
    String? location,
    String? status,
    String? programme,
    String? joinedLabel,
    String? nextSessionLabel,
    String? lastActivityLabel,
    String? internalNotes,
    bool? portalConnected,
    bool? shareSessionSummaries,
    bool? shareHomeworkTasks,
    bool? canViewHealthRecords,
    int? lessonsCompleted,
    int? lessonsRemaining,
    List<TrainerClientDog>? dogs,
  }) {
    return TrainerClient(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      location: location ?? this.location,
      status: status ?? this.status,
      programme: programme ?? this.programme,
      joinedLabel: joinedLabel ?? this.joinedLabel,
      nextSessionLabel: nextSessionLabel ?? this.nextSessionLabel,
      lastActivityLabel: lastActivityLabel ?? this.lastActivityLabel,
      internalNotes: internalNotes ?? this.internalNotes,
      portalConnected: portalConnected ?? this.portalConnected,
      shareSessionSummaries:
          shareSessionSummaries ?? this.shareSessionSummaries,
      shareHomeworkTasks: shareHomeworkTasks ?? this.shareHomeworkTasks,
      canViewHealthRecords: canViewHealthRecords ?? this.canViewHealthRecords,
      lessonsCompleted: lessonsCompleted ?? this.lessonsCompleted,
      lessonsRemaining: lessonsRemaining ?? this.lessonsRemaining,
      dogs: dogs ?? this.dogs,
    );
  }
}

class TrainerPackStore {
  TrainerPackStore._();

  static final ValueNotifier<TrainerBusinessProfile> businessNotifier =
      ValueNotifier<TrainerBusinessProfile>(
    const TrainerBusinessProfile(
      businessName: '',
      trainerName: '',
      tagline: '',
      credentials: '',
      email: '',
      phone: '',
      website: '',
      location: '',
      bio: '',
      specialisms: [],
    ),
  );

  static final ValueNotifier<List<TrainerClient>> clientsNotifier =
      ValueNotifier<List<TrainerClient>>([]);

  static int get activeClientCount =>
      clientsNotifier.value.where((c) => c.status == 'Active').length;

  static int get activeDogCount => clientsNotifier.value
      .where((c) => c.status == 'Active')
      .fold<int>(0, (sum, c) => sum + c.dogs.length);

  static TrainerClient findClient(String? clientId) {
    final list = clientsNotifier.value;
    if (clientId != null) {
      for (final c in list) {
        if (c.id == clientId) return c;
      }
    }
    if (list.isNotEmpty) return list.first;
    return const TrainerClient(
      id: '',
      fullName: 'Client',
      email: '',
      phone: '',
      location: '',
      status: 'Active',
      programme: '',
      joinedLabel: '',
      nextSessionLabel: '',
      lastActivityLabel: '',
      internalNotes: '',
      lessonsCompleted: 0,
      lessonsRemaining: 0,
      dogs: [],
    );
  }

  static (TrainerClient, TrainerClientDog) findClientAndDog({
    String? clientId,
    String? dogId,
  }) {
    final list = clientsNotifier.value;
    if (dogId != null) {
      for (final c in list) {
        for (final d in c.dogs) {
          if (d.id == dogId) return (c, d);
        }
      }
    }
    final client = findClient(clientId);
    final dog = client.dogs.isNotEmpty
        ? client.dogs.first
        : const TrainerClientDog(
            id: '',
            name: 'Dog',
            breed: '',
            ageLabel: '',
          );
    return (client, dog);
  }

  static void addClient(TrainerClient client) {
    clientsNotifier.value = [client, ...clientsNotifier.value];
  }

  static void updateClient(TrainerClient updated) {
    clientsNotifier.value = [
      for (final existing in clientsNotifier.value)
        if (existing.id == updated.id) updated else existing,
    ];
  }

  static void removeClient(String clientId) {
    clientsNotifier.value =
        clientsNotifier.value.where((c) => c.id != clientId).toList();
  }

  static void updateBusiness(TrainerBusinessProfile updated) {
    businessNotifier.value = updated;
  }
}

class _AttentionItem {
  final String id;
  final String title;
  final String subtitle;
  final String timeAgo;
  final Color dotColor;
  final IconData icon;
  final String clientId;
  final String? dogId;
  final bool opensEditClient;
  bool resolved = false;

  _AttentionItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timeAgo,
    required this.dotColor,
    required this.icon,
    required this.clientId,
    this.dogId,
    this.opensEditClient = false,
  });
}

class _ScheduleLesson {
  final String id;
  final String time;
  final String clientDogTitle;
  final String sessionType;
  final String locationLabel;
  final bool hasLocationPin;
  final String clientId;
  final String dogId;
  String status; // CONFIRMED, UPCOMING, COMPLETED

  _ScheduleLesson({
    required this.id,
    required this.time,
    required this.clientDogTitle,
    required this.sessionType,
    required this.locationLabel,
    required this.hasLocationPin,
    required this.clientId,
    required this.dogId,
    required this.status,
  });
}

class _RecentActivityEntry {
  final String id;
  final String text;
  final String dogName;
  final String timeAgo;
  final bool hasPersonalBestStar;
  final String clientId;
  final String dogId;

  const _RecentActivityEntry({
    required this.id,
    required this.text,
    required this.dogName,
    required this.timeAgo,
    this.hasPersonalBestStar = false,
    required this.clientId,
    required this.dogId,
  });
}

class TrainerDashboardScreen extends StatefulWidget {
  const TrainerDashboardScreen({super.key});

  @override
  State<TrainerDashboardScreen> createState() => _TrainerDashboardScreenState();
}

class _TrainerDashboardScreenState extends State<TrainerDashboardScreen>
    with SingleTickerProviderStateMixin {
  static Color get _bg => AppColors.backgroundObsidian; // #121212
  static Color get _cardBg => AppColors.cardsCarbon; // #1C1C1C
  static Color get _tileBg => AppColors.surfaceElevated;
  static Color get _forest => AppColors.primaryForestGreen; // #2F5D50
  static Color get _mintBright => AppColors.accentMint;
  static Color get _sage => AppColors.secondarySage;
  static Color get _alpineBlue => AppColors.infoAlpineBlue; // #5D8FAF
  static Color get _textPrimary => AppColors.primaryTextOffWhite; // #F5F6F2
  static Color get _textSecondary => AppColors.secondaryTextStoneGrey; // #A7B0AB
  static Color get _border => AppColors.cardBorder; // rgba(255,255,255,0.08)

  late final AnimationController _animController;
  late final Animation<double> _curvedAnim;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  bool _hasUnreadNotifications = false;
  int _hwAssignedCount = 0;
  int _selectedDayIndex = 3; // Thursday

  static const List<String> _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const List<String> _dayFullNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const List<int> _weeklyLessonsByDay = [0, 0, 0, 0, 0, 0, 0];
  static const List<double> _weeklyBarHeights = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];

  final List<_AttentionItem> _attentionItems = [];

  final List<_ScheduleLesson> _todaySchedule = [];

  final List<_RecentActivityEntry> _recentActivity = [];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _curvedAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  int get _pendingReviewsCount =>
      _attentionItems.where((item) => !item.resolved).length;

  void _openWorkspaceSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const TrainerWorkspaceSettingsScreen(),
      ),
    );
  }

  void _openTrainerAnalytics() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const TrainerAnalyticsScreen(),
      ),
    );
  }

  void _openTrainerNotifications() {
    setState(() => _hasUnreadNotifications = false);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const TrainerNotificationsScreen(),
      ),
    );
  }

  void _openTrainerProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const TrainerProfileScreen(),
      ),
    );
  }

  void _openClientsPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ClientsPageScreen(),
      ),
    );
  }

  Future<void> _openAddClient() async {
    final added = await Navigator.of(context).push<TrainerClient>(
      MaterialPageRoute(
        builder: (_) => const AddClientScreen(),
      ),
    );
    if (!mounted || added == null) return;
    setState(() {});
    AppSnackbar.show(
      context,
      title: 'Client Added',
      message: '${added.fullName} is now live in your Trainer Pack.',
      type: SnackbarType.success,
    );
  }

  void _openClientNotes() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ClientNotesScreen(),
      ),
    );
  }

  void _openClientProfile(String clientId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClientProfileScreen(clientId: clientId),
      ),
    );
  }

  void _openClientDogProfile(String clientId, String dogId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClientDogProfileScreen(
          clientId: clientId,
          dogId: dogId,
        ),
      ),
    );
  }

  void _handleAttentionTap(_AttentionItem item) {
    if (item.opensEditClient) {
      Navigator.of(context)
          .push(
        MaterialPageRoute(
          builder: (_) => EditClientScreen(clientId: item.clientId),
        ),
      )
          .then((_) {
        if (mounted) setState(() {});
      });
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                UText(
                  item.title,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  '${item.subtitle} · ${item.timeAgo}',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openClientProfile(item.clientId);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: BorderSide(color: _border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.person_outline, size: 17),
                        label: const UText('Client Profile'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          if (item.dogId != null) {
                            _openClientDogProfile(item.clientId, item.dogId!);
                          } else {
                            _openClientNotes();
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _mintBright,
                          side: BorderSide(color: _forest.withValues(alpha: 0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const UlvenikIcon(UlvenikIcons.dogs, size: 17),
                        label: const UText('Dog Profile'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openClientNotes();
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textSecondary,
                          side: BorderSide(color: _border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.sticky_note_2_outlined, size: 17),
                        label: const UText('Client Notes'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() => item.resolved = !item.resolved);
                          AppSnackbar.show(
                            context,
                            title: item.resolved
                                ? 'Marked Reviewed'
                                : 'Reopened Item',
                            message: item.resolved
                                ? 'Pending review count updated.'
                                : '${item.title} moved back to pending.',
                            type: SnackbarType.success,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: _textPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: UlvenikIcon.fromMaterial(
                          item.resolved
                              ? Icons.replay_rounded
                              : Icons.check_rounded,
                          size: 17,
                        ),
                        label: UText(
                          item.resolved ? 'Reopen' : 'Mark Reviewed',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLessonActionSheet(_ScheduleLesson lesson) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    UText(
                      lesson.time,
                      style: TextStyle(
                        color: _mintBright,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: UText(
                        lesson.clientDogTitle,
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Inter',
                        ),
                      ),
                    ),
                    _buildScheduleStatusPill(lesson.status),
                  ],
                ),
                const SizedBox(height: 6),
                UText(
                  '${lesson.sessionType} · ${lesson.locationLabel}',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 13,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RecordSessionScreen(
                            initialActivityName: lesson.sessionType,
                            initialCategory: 'Obedience',
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _forest,
                      foregroundColor: _textPrimary,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const UlvenikIcon(UlvenikIcons.play, size: 20),
                    label: const UText(
                      'Record Session',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openClientProfile(lesson.clientId);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: BorderSide(color: _border),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const UText('Client Profile'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openClientDogProfile(lesson.clientId, lesson.dogId);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _textPrimary,
                          side: BorderSide(color: _border),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const UText('Dog Profile'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          setState(() {
                            lesson.status = lesson.status == 'CONFIRMED'
                                ? 'COMPLETED'
                                : 'CONFIRMED';
                          });
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _mintBright,
                          side: BorderSide(color: _forest.withValues(alpha: 0.7)),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: UText(
                          lesson.status == 'CONFIRMED' ? 'Complete' : 'Confirm',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showStartLessonPicker() {
    final activeClients = TrainerPackStore.clientsNotifier.value
        .where((c) => c.status == 'Active')
        .take(5)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                UText(
                  'Record Client Session',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 4),
                UText(
                  'Select a client & dog to begin live session recording',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12.5,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 14),
                ...activeClients.map((client) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      Navigator.pop(ctx);
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => RecordSessionScreen(
                            initialActivityName:
                                '${client.firstName} · ${client.dogNamesSummary}',
                            initialCategory: 'Obedience',
                          ),
                        ),
                      );
                    },
                    leading: CircleAvatar(
                      backgroundColor: _forest.withValues(alpha: 0.22),
                      child: UText(
                        client.initials,
                        style: TextStyle(
                          color: _mintBright,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    title: UText(
                      client.fullName,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: UText(
                      '${client.dogNamesSummary} · ${client.programme}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    trailing: UlvenikIcon(UlvenikIcons.play,
                      color: _mintBright,
                      size: 20,
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAssignTaskSheet() {
    final taskCtrl = TextEditingController();
    final clients = TrainerPackStore.clientsNotifier.value;
    TrainerClient selectedClient = clients.first;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.cardBorder,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  UText(
                    'Assign Homework Task',
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Inter',
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: selectedClient.id,
                    dropdownColor: _tileBg,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 14,
                      fontFamily: 'Inter',
                    ),
                    decoration: InputDecoration(
                      labelText: AppStrings.tr('Client & Dog'),
                      labelStyle: TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _tileBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _border),
                      ),
                    ),
                    items: clients.take(6).map((c) {
                      return DropdownMenuItem<String>(
                        value: c.id,
                        child: UText('${c.fullName} (${c.dogNamesSummary})'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val == null) return;
                      setModalState(() {
                        selectedClient = TrainerPackStore.findClient(val);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: taskCtrl,
                    style: TextStyle(color: _textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('e.g. 3× 5-minute long-line whistle recalls'),
                      hintStyle: TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _tileBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        final title = taskCtrl.text.trim().isEmpty
                            ? 'Whistle Recall Homework'
                            : taskCtrl.text.trim();
                        final dog = selectedClient.dogs.isNotEmpty
                            ? selectedClient.dogs.first
                            : const TrainerClientDog(
                                id: 'd_murphy',
                                name: 'Murphy',
                                breed: 'Working Cocker Spaniel',
                                ageLabel: '2 yrs',
                              );
                        Navigator.pop(ctx);
                        setState(() {
                          _hwAssignedCount += 1;
                          _recentActivity.insert(
                            0,
                            _RecentActivityEntry(
                              id: 'act_${DateTime.now().millisecondsSinceEpoch}',
                              text:
                                  'Assigned "$title" to ${selectedClient.firstName}',
                              dogName: dog.name,
                              timeAgo: 'Just now',
                              clientId: selectedClient.id,
                              dogId: dog.id,
                            ),
                          );
                        });
                        AppSnackbar.show(
                          context,
                          title: 'Task Assigned',
                          message:
                              'Sent "$title" to ${selectedClient.fullName}.',
                          type: SnackbarType.success,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forest,
                        foregroundColor: _textPrimary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const UText(
                        'Send Homework to Client',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAllActivitySheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _cardBg,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    UText(
                      'All Client Activity',
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        fontFamily: 'Inter',
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _openClientNotes();
                      },
                      child: UText(
                        'Client Notes →',
                        style: TextStyle(
                          color: _mintBright,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ..._recentActivity.map((entry) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () {
                      Navigator.pop(ctx);
                      _openClientDogProfile(entry.clientId, entry.dogId);
                    },
                    title: UText(
                      entry.text,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: UText(
                      '${entry.dogName} · ${entry.timeAgo}',
                      style: TextStyle(
                        color: _textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    trailing: UlvenikIcon(UlvenikIcons.details,
                      color: _textSecondary,
                      size: 18,
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _bg,
      bottomNavigationBar:
          const UlvenikBottomNav(activeTab: UlvenikNavTab.more),
      body: SafeArea(
        child: ValueListenableBuilder<TrainerBusinessProfile>(
          valueListenable: TrainerPackStore.businessNotifier,
          builder: (context, business, _) {
            return ValueListenableBuilder<List<TrainerClient>>(
              valueListenable: TrainerPackStore.clientsNotifier,
              builder: (context, clients, _) {
                final activeClients =
                    clients.where((c) => c.status == 'Active').length;
                final activeDogs = clients
                    .where((c) => c.status == 'Active')
                    .fold<int>(0, (s, c) => s + c.dogs.length);

                return AnimatedBuilder(
                  animation: _curvedAnim,
                  builder: (context, _) {
                    return Column(
                      children: [
                        _buildAppBar(canPop),
                        Expanded(
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildHeroCard(
                                  business: business,
                                  activeClients: activeClients,
                                  activeDogs: activeDogs,
                                ),
                                const SizedBox(height: 18),
                                _buildInlineSearchBar(),
                                if (_searchQuery.trim().isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  _buildLiveSearchMatches(clients),
                                ],
                                const SizedBox(height: 22),
                                _buildAttentionRequiredSection(),
                                const SizedBox(height: 22),
                                _buildTodaysScheduleSection(),
                                const SizedBox(height: 22),
                                _buildQuickActionsSection(),
                                const SizedBox(height: 22),
                                _buildRecentActivitySection(),
                                const SizedBox(height: 22),
                                _buildBusinessSnapshotSection(
                                  activeClients: activeClients,
                                  activeDogs: activeDogs,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildAppBar(bool canPop) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: _bg,
        border: Border(
          bottom: BorderSide(color: _border, width: 1),
        ),
      ),
      child: Row(
        children: [
          if (canPop) ...[
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: EdgeInsets.only(right: 10),
                child: UlvenikIcon(UlvenikIcons.back,
                  color: _textPrimary,
                  size: 18,
                ),
              ),
            ),
          ],
          Expanded(
            child: UText(
              'Trainer Dashboard',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                fontFamily: 'Inter',
              ),
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Search workspace'),
            visualDensity: VisualDensity.compact,
            onPressed: () {
              _searchFocusNode.requestFocus();
            },
            icon: UlvenikIcon(UlvenikIcons.search,
                color: _textSecondary, size: 22),
          ),
          IconButton(
            tooltip: AppStrings.tr('Analytics'),
            visualDensity: VisualDensity.compact,
            onPressed: _openTrainerAnalytics,
            icon: UlvenikIcon(UlvenikIcons.progress,
              color: _textSecondary,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Notifications'),
            visualDensity: VisualDensity.compact,
            onPressed: _openTrainerNotifications,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                UlvenikIcon(UlvenikIcons.notifications,
                  color: _textSecondary,
                  size: 22,
                ),
                if (_hasUnreadNotifications)
                  Positioned(
                    right: 1,
                    top: 1,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: _forest,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: AppStrings.tr('Workspace Settings'),
            visualDensity: VisualDensity.compact,
            onPressed: _openWorkspaceSettings,
            icon: Icon(Icons.settings_outlined,
              color: _textSecondary,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard({
    required TrainerBusinessProfile business,
    required int activeClients,
    required int activeDogs,
  }) {
    final p = _curvedAnim.value;
    final lessonsToday = (4 * p).round();
    final animClients = (activeClients * p).round();
    final animDogs = (activeDogs * p).round();
    final animReviews = (_pendingReviewsCount * p).round();

    return Container(
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _openTrainerProfile,
                  behavior: HitTestBehavior.opaque,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _forest.withValues(alpha: 0.85),
                            width: 1.2,
                          ),
                        ),
                        child: Icon(Icons.account_circle_outlined,
                          color: _textSecondary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UText(
                              business.businessName,
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 3),
                            UText(
                              business.trainerName,
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w400,
                                fontFamily: 'Inter',
                              ),
                            ),
                            const SizedBox(height: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: _forest.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _forest.withValues(alpha: 0.85),
                                ),
                              ),
                              child: UText(
                                'TRAINER PACK',
                                style: TextStyle(
                                  color: _mintBright,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.65,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _textSecondary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                UText(
                  'Good morning, ${business.firstName}',
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    fontFamily: 'Inter',
                  ),
                ),
              ],
            ),
          ),
          Divider(color: _border, height: 1),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildHeroMetricCell(
                    value: '$lessonsToday',
                    label: 'SESSIONS TODAY',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const GlobalCalendarScreen(),
                        ),
                      );
                    },
                  ),
                ),
                VerticalDivider(color: _border, width: 1),
                Expanded(
                  child: _buildHeroMetricCell(
                    value: '$animClients',
                    label: 'ACTIVE CLIENTS',
                    onTap: _openClientsPage,
                  ),
                ),
              ],
            ),
          ),
          Divider(color: _border, height: 1),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: _buildHeroMetricCell(
                    value: '$animDogs',
                    label: 'CLIENT DOGS',
                    onTap: _openClientsPage,
                  ),
                ),
                VerticalDivider(color: _border, width: 1),
                Expanded(
                  child: _buildHeroMetricCell(
                    value: '$animReviews',
                    label: 'REVIEWS PENDING',
                    onTap: () {
                      if (_attentionItems.isNotEmpty) {
                        _handleAttentionTap(_attentionItems.first);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMetricCell({
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 15, 18, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UText(
              value,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 4),
            UText(
              label,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.55,
                fontFamily: 'Inter',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInlineSearchBar() {
    return Container(
      padding: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: _border, width: 1),
        ),
      ),
      child: Row(
        children: [
          UlvenikIcon(UlvenikIcons.search, color: _textSecondary, size: 19),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (val) => setState(() => _searchQuery = val),
              style: TextStyle(
                color: _textPrimary,
                fontSize: 14,
                fontFamily: 'Inter',
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: AppStrings.tr('Search clients, dogs, records...'),
                hintStyle: TextStyle(
                  color: _textSecondary,
                  fontSize: 14,
                  fontFamily: 'Inter',
                ),
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
                _searchFocusNode.unfocus();
              },
              child: Icon(Icons.close_rounded,
                color: _textSecondary,
                size: 18,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLiveSearchMatches(List<TrainerClient> clients) {
    final q = _searchQuery.trim().toLowerCase();
    final matches = clients.where((c) {
      return c.fullName.toLowerCase().contains(q) ||
          c.programme.toLowerCase().contains(q) ||
          c.dogs.any((d) =>
              d.name.toLowerCase().contains(q) ||
              d.breed.toLowerCase().contains(q));
    }).toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _forest.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UText(
                'CLIENT & DOG MATCHES (${matches.length})',
                style: TextStyle(
                  color: _mintBright,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontFamily: 'Inter',
                ),
              ),
              GestureDetector(
                onTap: _openClientsPage,
                child: UText(
                  'All Clients →',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (matches.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: UText(
                'No matching clients or dogs found.',
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            ...matches.take(4).map((client) {
              return InkWell(
                onTap: () => _openClientProfile(client.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: _forest.withValues(alpha: 0.2),
                        child: UText(
                          client.initials,
                          style: TextStyle(
                            color: _mintBright,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            UText(
                              client.fullName,
                              style: TextStyle(
                                color: _textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            UText(
                              '${client.dogNamesSummary} · ${client.location}',
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _textSecondary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String label) {
    return UText(
      label,
      style: TextStyle(
        color: _textSecondary,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.1,
        fontFamily: 'Inter',
      ),
    );
  }

  Widget _buildAttentionRequiredSection() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _attentionItems.where((item) {
      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.subtitle.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('ATTENTION REQUIRED'),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: filtered.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(16),
                  child: UText(
                    _attentionItems.isEmpty
                        ? 'No items need attention right now.'
                        : 'No attention items match your search.',
                    style: TextStyle(color: _textSecondary, fontSize: 13),
                  ),
                )
              : Column(
                  children: List.generate(filtered.length, (i) {
                    final item = filtered[i];
                    return Column(
                      children: [
                        InkWell(
                          onTap: () => _handleAttentionTap(item),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 15,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: item.resolved
                                        ? _textSecondary.withValues(alpha: 0.35)
                                        : item.dotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                UlvenikIcon.fromMaterial(
                                  item.icon,
                                  color: _textSecondary,
                                  size: 18,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      UText(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: item.resolved
                                              ? _textSecondary
                                              : _textPrimary,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          decoration: item.resolved
                                              ? TextDecoration.lineThrough
                                              : null,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      UText(
                                        item.subtitle,
                                        style: TextStyle(
                                          color: _textSecondary,
                                          fontSize: 12.5,
                                          fontFamily: 'Inter',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                UText(
                                  item.timeAgo,
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 11.5,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                                const SizedBox(width: 2),
                                UlvenikIcon(UlvenikIcons.details,
                                  color: _textSecondary,
                                  size: 16,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (i < filtered.length - 1)
                          Divider(color: _border, height: 1),
                      ],
                    );
                  }),
                ),
        ),
      ],
    );
  }

  Widget _buildTodaysScheduleSection() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _todaySchedule.where((s) {
      if (q.isEmpty) return true;
      return s.clientDogTitle.toLowerCase().contains(q) ||
          s.sessionType.toLowerCase().contains(q) ||
          s.locationLabel.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle("TODAY'S SCHEDULE"),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: UText(
                      _todaySchedule.isEmpty
                          ? 'No sessions scheduled for today.'
                          : 'No sessions match your search.',
                      style: TextStyle(color: _textSecondary, fontSize: 13),
                    ),
                  ),
                )
              else
                ...List.generate(filtered.length, (i) {
                final lesson = filtered[i];
                return Column(
                  children: [
                    InkWell(
                      onTap: () => _showLessonActionSheet(lesson),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 52,
                              child: UText(
                                lesson.time,
                                style: TextStyle(
                                  color: _textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Inter',
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  UText(
                                    lesson.clientDogTitle,
                                    style: TextStyle(
                                      color: _textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  UText(
                                    lesson.sessionType,
                                    style: TextStyle(
                                      color: _textSecondary,
                                      fontSize: 13,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      if (lesson.hasLocationPin) ...[
                                        Icon(Icons.location_on_outlined,
                                          color: _textSecondary,
                                          size: 13.5,
                                        ),
                                        const SizedBox(width: 4),
                                      ],
                                      Expanded(
                                        child: UText(
                                          lesson.locationLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: _textSecondary,
                                            fontSize: 12.5,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _buildScheduleStatusPill(lesson.status),
                          ],
                        ),
                      ),
                    ),
                    Divider(color: _border, height: 1),
                  ],
                );
              }),
              if (filtered.isNotEmpty) Divider(color: _border, height: 1),
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const GlobalCalendarScreen(),
                    ),
                  );
                },
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: UText(
                          'View Full Calendar',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _mintBright,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _mintBright,
                        size: 15,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleStatusPill(String status) {
    final isConfirmed = status == 'CONFIRMED' || status == 'COMPLETED';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isConfirmed
            ? _forest.withValues(alpha: 0.22)
            : AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isConfirmed
              ? _forest.withValues(alpha: 0.85)
              : AppColors.cardBorder,
        ),
      ),
      child: UText(
        status,
        style: TextStyle(
          color: isConfirmed ? _mintBright : _sage,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          fontFamily: 'Inter',
        ),
      ),
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('QUICK ACTIONS'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.person_add_alt_1_outlined,
                        label: 'Add Client',
                        onTap: _openAddClient,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.play_circle_outline_rounded,
                        label: 'Record Session',
                        onTap: _showStartLessonPicker,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.assignment_outlined,
                        label: 'Assign Task',
                        onTap: _showAssignTaskSheet,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.fitness_center_rounded,
                        rotateIcon: true,
                        label: 'Record\nSession',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RecordSessionScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.outlined_flag_rounded,
                        label: 'Create Goal',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const CreateGoalScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildQuickActionTile(
                        icon: Icons.calendar_today_outlined,
                        label: 'Open\nCalendar',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const GlobalCalendarScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool rotateIcon = false,
  }) {
    final iconWidget = UlvenikIcon.fromMaterial(icon, color: _sage, size: 20);
    return Material(
      color: _tileBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              rotateIcon
                  ? Transform.rotate(angle: -math.pi / 4, child: iconWidget)
                  : iconWidget,
              const SizedBox(height: 7),
              UText(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                  color: _textSecondary,
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentActivitySection() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _recentActivity.where((a) {
      if (q.isEmpty) return true;
      return a.text.toLowerCase().contains(q) ||
          a.dogName.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('RECENT ACTIVITY'),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: UText(
                      _recentActivity.isEmpty
                          ? 'No recent client activity yet.'
                          : 'No activity matches your search.',
                      style: TextStyle(color: _textSecondary, fontSize: 13),
                    ),
                  ),
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    children: List.generate(
                      math.min(3, filtered.length),
                      (i) {
                        final entry = filtered[i];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == math.min(3, filtered.length) - 1 ? 0 : 14,
                          ),
                          child: InkWell(
                            onTap: () =>
                                _openClientDogProfile(entry.clientId, entry.dogId),
                            child: Row(
                              children: [
                                Expanded(
                                  child: UText(
                                    entry.text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _tileBg,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AppColors.cardBorder,
                                    ),
                                  ),
                                  child: UText(
                                    entry.dogName,
                                    style: TextStyle(
                                      color: _textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      fontFamily: 'Inter',
                                    ),
                                  ),
                                ),
                                if (entry.hasPersonalBestStar) ...[
                                  const SizedBox(width: 6),
                                  Icon(Icons.star_border_rounded,
                                    color: _forest,
                                    size: 15,
                                  ),
                                ],
                                const SizedBox(width: 10),
                                UText(
                                  entry.timeAgo,
                                  style: TextStyle(
                                    color: _textSecondary,
                                    fontSize: 11.5,
                                    fontFamily: 'Inter',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Divider(color: _border, height: 1),
              ],
              InkWell(
                onTap: _showAllActivitySheet,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: UText(
                          'View All Activity',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _mintBright,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Inter',
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      UlvenikIcon(UlvenikIcons.details,
                        color: _mintBright,
                        size: 15,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBusinessSnapshotSection({
    required int activeClients,
    required int activeDogs,
  }) {
    final p = _curvedAnim.value;
    final totalWeekLessons =
        _weeklyLessonsByDay.fold<int>(0, (sum, n) => sum + n);
    final selectedDayCount = _weeklyLessonsByDay[_selectedDayIndex];
    final rightChartLabel = _selectedDayIndex == 3
        ? 'Current Week: $totalWeekLessons'
        : '${_dayFullNames[_selectedDayIndex]}: $selectedDayCount ${selectedDayCount == 1 ? 'session' : 'sessions'}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('BUSINESS SNAPSHOT'),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Column(
            children: [
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(activeClients * p).round()}',
                        label: 'Active Clients',
                        onTap: _openClientsPage,
                      ),
                    ),
                    VerticalDivider(color: _border, width: 1),
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(activeDogs * p).round()}',
                        label: 'Client Dogs',
                        onTap: _openClientsPage,
                      ),
                    ),
                    VerticalDivider(color: _border, width: 1),
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(totalWeekLessons * p).round()}',
                        label: 'Sessions Week',
                        onTap: _openTrainerAnalytics,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: _border, height: 1),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(_hwAssignedCount * p).round()}',
                        label: 'HW Assigned',
                        onTap: _showAssignTaskSheet,
                      ),
                    ),
                    VerticalDivider(color: _border, width: 1),
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(31 * p).round()}',
                        label: 'Active Goals',
                        onTap: _openWorkspaceSettings,
                      ),
                    ),
                    VerticalDivider(color: _border, width: 1),
                    Expanded(
                      child: _buildSnapshotMetric(
                        value: '${(47 * p).round()}',
                        label: 'Sessions',
                        onTap: _openClientNotes,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: _border, height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: UText(
                            'Weekly Session Volume',
                            style: TextStyle(
                              color: _textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFamily: 'Inter',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => setState(() => _selectedDayIndex = 3),
                          child: UText(
                            rightChartLabel,
                            style: TextStyle(
                              color: _alpineBlue,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Inter',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        void updateDayFromX(double dx) {
                          final idx = ((dx / constraints.maxWidth) * 7)
                              .floor()
                              .clamp(0, 6);
                          if (_selectedDayIndex != idx) {
                            setState(() => _selectedDayIndex = idx);
                          }
                        }

                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (d) => updateDayFromX(d.localPosition.dx),
                          onHorizontalDragUpdate: (d) =>
                              updateDayFromX(d.localPosition.dx),
                          child: SizedBox(
                            height: 62,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: List.generate(7, (i) {
                                final isSelected = i == _selectedDayIndex;
                                final barHeight = math.max(
                                  4.0,
                                  38.0 * _weeklyBarHeights[i] * p,
                                );
                                return Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      right: i == 6 ? 0 : 7,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 200),
                                          height: barHeight,
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? _alpineBlue
                                                : _alpineBlue.withValues(
                                                    alpha: i == 6 ? 0.18 : 0.36,
                                                  ),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                        ),
                                        const SizedBox(height: 7),
                                        UText(
                                          _dayLetters[i],
                                          style: TextStyle(
                                            color: isSelected
                                                ? _textPrimary
                                                : _textSecondary,
                                            fontSize: 11,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            fontFamily: 'Inter',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSnapshotMetric({
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UText(
              value,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(height: 3),
            UText(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w400,
                fontFamily: 'Inter',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
