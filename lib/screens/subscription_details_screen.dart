import '../services/plan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../data/dogs_store.dart';
import '../data/media_store.dart';
import '../data/trainer_store.dart';
import '../services/plan.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_client.dart';
import '../services/auth_session_store.dart';
import '../widgets/ulvenik_icon.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/ulvenik_bottom_nav.dart';
import 'restore_purchases_screen.dart';
import 'contact_support_screen.dart';
import '../l10n/app_strings.dart';

class _AddonPackState {
  final String id;
  final String badgeLabel;
  final String title;
  final String description;
  final IconData icon;
  final List<String> features;
  final bool twoColumnFeatures;
  final String monthlyPriceLabel;
  final String annualPriceLabel;
  bool isActive;
  bool isAnnual;

  _AddonPackState({
    required this.id,
    required this.badgeLabel,
    required this.title,
    required this.description,
    required this.icon,
    required this.features,
    required this.twoColumnFeatures,
    required this.monthlyPriceLabel,
    required this.annualPriceLabel,
    required this.isActive,
    required this.isAnnual,
  });
}

class SubscriptionDetailsScreen extends StatefulWidget {
  final String? subscriptionPlan;
  final bool? _hasTrainerPack;
  bool get hasTrainerPack => _hasTrainerPack ?? Plan.trainer;
  final bool? _hasSportPack;
  bool get hasSportPack => _hasSportPack ?? Plan.sport;

  const SubscriptionDetailsScreen({
    super.key,
    this.subscriptionPlan,
    bool? hasTrainerPack,
    bool? hasSportPack,
  }) : _hasTrainerPack = hasTrainerPack, _hasSportPack = hasSportPack;

  @override
  State<SubscriptionDetailsScreen> createState() =>
      _SubscriptionDetailsScreenState();
}

class _SubscriptionDetailsScreenState extends State<SubscriptionDetailsScreen> {
  static Color get _obsidian => AppColors.backgroundObsidian;
  static Color get _carbon => AppColors.cardsCarbon;
  static Color get _forest => AppColors.primaryForestGreen;
  static Color get _sage => AppColors.secondarySage;
  static const Color _sageMint = Color(0xFFB6CCB5);
  static Color get _offWhite => AppColors.primaryTextOffWhite;
  static Color get _stoneGrey => AppColors.secondaryTextStoneGrey;
  static Color get _cardBorder => AppColors.cardBorder;
  static Color get _destructive => AppColors.errorDestructive;

  final bool _coreActive = true;
  String? _redeemedPromoBanner;

  late final List<_AddonPackState> _packs = [
    _AddonPackState(
      id: 'trainer',
      badgeLabel: 'TRAINER PACK',
      title: 'Trainer Pack',
      description: 'Client management for professional trainers.',
      icon: Icons.work_outline_rounded,
      features: const [
        'Client Management',
        'Shared Dogs',
        'Homework Assignments',
        'Trainer Dashboard',
      ],
      twoColumnFeatures: true,
      monthlyPriceLabel: '£12.99',
      annualPriceLabel: '£129.99',
      isActive: widget.hasTrainerPack,
      isAnnual: false,
    ),
    _AddonPackState(
      id: 'sport',
      badgeLabel: 'SPORT PACK',
      title: 'Sport Pack',
      description: 'Competitions and achievements for sport handlers.',
      icon: Icons.emoji_events_outlined,
      features: const [
        'Custom Sports',
        'Sport Statistics',
        'Competition Records',
        'Achievement Tracking',
      ],
      twoColumnFeatures: true,
      monthlyPriceLabel: '£4.99',
      annualPriceLabel: '£49.99',
      isActive: widget.hasSportPack,
      isAnnual: true,
    ),
  ];

  String get _currentMembershipTitle {
    final override = widget.subscriptionPlan?.trim();
    if (override != null && override.isNotEmpty) return override;
    final hasTrainer =
        _packs.any((p) => p.id == 'trainer' && p.isActive);
    final hasSport =
        _packs.any((p) => p.id == 'sport' && p.isActive);
    if (hasTrainer && hasSport) return 'Core + Sport + Trainer';
    if (hasTrainer) return 'Core + Trainer';
    if (hasSport) return 'Core + Sport';
    return 'Core Membership';
  }

  List<_AddonPackState> get _activePacks =>
      _packs.where((p) => p.isActive).toList();

  List<_AddonPackState> get _availablePacks =>
      _packs.where((p) => !p.isActive).toList();

  @override
  Widget build(BuildContext context) {
    final activePacks = _activePacks;
    final availablePacks = _availablePacks;

    return Scaffold(
      backgroundColor: _obsidian,
      bottomNavigationBar: const UlvenikBottomNav(
        activeTab: UlvenikNavTab.more,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCoreHeroCard(activePacks),
                    const SizedBox(height: 26),
                    _buildSectionHeader('PLANS AND PRICES'),
                    const SizedBox(height: 10),
                    _buildPriceList(),
                    if (_redeemedPromoBanner != null) ...[
                      const SizedBox(height: 12),
                      _buildPromoBanner(_redeemedPromoBanner!),
                    ],
                    if (activePacks.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      _buildSectionHeader('YOUR PACKS'),
                      const SizedBox(height: 10),
                      for (int i = 0; i < activePacks.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _buildActivePackCard(activePacks[i]),
                      ],
                    ],
                    if (availablePacks.isNotEmpty) ...[
                      const SizedBox(height: 26),
                      _buildSectionHeader('ADD TO YOUR MEMBERSHIP'),
                      const SizedBox(height: 10),
                      for (int i = 0; i < availablePacks.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        _buildAvailablePackCard(availablePacks[i]),
                      ],
                    ],
                    const SizedBox(height: 26),
                    _buildSectionHeader('MANAGE'),
                    const SizedBox(height: 10),
                    _buildManageCard(),
                    const SizedBox(height: 26),
                    _buildSectionHeader('QA MEMBERSHIP SWITCHER'),
                    const SizedBox(height: 10),
                    _buildQaMembershipSwitcher(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 16),
      decoration: BoxDecoration(
        color: _obsidian,
        border: Border(
          bottom: BorderSide(color: _cardBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: UlvenikIcon(UlvenikIcons.back,
                color: _stoneGrey,
                size: 24,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: UText(
              'Subscription',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 25,
                fontWeight: FontWeight.w700,
                color: _offWhite,
                letterSpacing: -0.5,
              ),
            ),
          ),
          GestureDetector(
            onTap: _openSubscriptionHelpSheet,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: EdgeInsets.all(6),
              child: Icon(Icons.help_outline_rounded,
                color: _stoneGrey,
                size: 21,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: UText(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: _stoneGrey,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildCoreHeroCard(List<_AddonPackState> activePacks) {
    final statusColor = _coreActive ? _forest : _destructive;
    final statusLabel = _coreActive ? 'ACTIVE' : 'EXPIRING';

    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: UText(
                  _currentMembershipTitle,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: _offWhite,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _buildStatusPill(label: statusLabel, color: statusColor),
            ],
          ),
          const SizedBox(height: 6),
          UText(
            '£7.99 / month',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: _offWhite,
            ),
          ),
          const SizedBox(height: 2),
          UText(
            'Monthly subscription',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: _stoneGrey,
            ),
          ),
          if (activePacks.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pack in activePacks)
                  GestureDetector(
                    onTap: () => _openStoreSubscriptions(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5.5,
                      ),
                      decoration: BoxDecoration(
                        color: _forest.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _forest.withValues(alpha: 0.36),
                          width: 1,
                        ),
                      ),
                      child: UText(
                        pack.badgeLabel,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _forest,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          UText(
            'Renewal date isn’t available in the app yet. Check your app store subscriptions.',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: _stoneGrey,
            ),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: _cardBorder),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: _openStoreSubscriptions,
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: UText(
                    'Manage Subscription',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: _forest,
                    ),
                  ),
                ),
                Icon(Icons.open_in_new_rounded,
                  color: _forest,
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// UK prices: (plan, per month, per year).
  static const _prices = [
    ('Core Membership', '£7.99', '£79.99'),
    ('Core + Sport', '£12.98', '£129.98'),
    ('Core + Trainer', '£20.98', '£209.98'),
    ('Core + Sport + Trainer', '£25.97', '£259.97'),
  ];

  Widget _buildPriceList() {
    final current = _currentMembershipTitle;
    final grey = TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: _stoneGrey, height: 1.4);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final p in _prices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Expanded(
                child: UText(p.$1 == current ? '${p.$1} (your plan)' : p.$1,
                    style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        fontWeight: p.$1 == current ? FontWeight.w700 : FontWeight.w500,
                        color: p.$1 == current ? _sage : _offWhite)),
              ),
              UText('${p.$2} / month\n${p.$3} / year', textAlign: TextAlign.right, style: grey),
            ]),
          ),
        UText(
            'Add-ons: Sport £4.99 / month or £49.99 / year. Trainer £12.99 / month or £129.99 / year.\n'
            'Annual billing saves about 16.6% (two months). 14-day free trial. Prices in GBP.',
            style: grey),
      ]),
    );
  }

  Widget _buildPromoBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: _forest.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _forest.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.local_offer_rounded, color: _forest, size: 17),
          const SizedBox(width: 10),
          Expanded(
            child: UText(
              message,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: _offWhite,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivePackCard(_AddonPackState pack) {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardBorder, width: 1),
                ),
                alignment: Alignment.center,
                child: UlvenikIcon.fromMaterial(pack.icon, color: _stoneGrey, size: 18),
              ),
              _buildStatusPill(label: 'ACTIVE', color: _forest),
            ],
          ),
          const SizedBox(height: 14),
          UText(
            pack.title,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 18.5,
              fontWeight: FontWeight.w700,
              color: _offWhite,
            ),
          ),
          const SizedBox(height: 4),
          UText(
            pack.description,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: _stoneGrey,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          _buildPackFeatureGrid(pack.features, checkColor: _forest),
          const SizedBox(height: 16),
          Container(height: 1, color: _cardBorder),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: UText(
                  'Renewal date not available',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: _stoneGrey,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => _openStoreSubscriptions(),
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UText(
                      'Manage',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: _sageMint,
                      ),
                    ),
                    SizedBox(width: 2),
                    UlvenikIcon(UlvenikIcons.details,
                      color: _stoneGrey,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvailablePackCard(_AddonPackState pack) {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardBorder, width: 1),
                ),
                alignment: Alignment.center,
                child: UlvenikIcon.fromMaterial(pack.icon, color: _stoneGrey, size: 19),
              ),
              const SizedBox(width: 14),
              UText(
                pack.title,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: _offWhite,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          UText(
            pack.description,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              color: _stoneGrey,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          if (pack.twoColumnFeatures)
            _buildPackFeatureGrid(pack.features, checkColor: _sage)
          else
            Column(
              children: [
                for (int i = 0; i < pack.features.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _buildFeatureCheckItem(pack.features[i], checkColor: _sage),
                ],
              ],
            ),
          const SizedBox(height: 16),
          Container(height: 1, color: _cardBorder),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(fontFamily: 'Inter'),
                      children: [
                        TextSpan(
                          text: pack.monthlyPriceLabel,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: _offWhite,
                          ),
                        ),
                        TextSpan(
                          text: AppStrings.tr(' / month'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: _stoneGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  UText(
                    'or ${pack.annualPriceLabel} / year',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 12.5,
                      color: _stoneGrey,
                    ),
                  ),
                ],
              ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _forest,
                  foregroundColor: _offWhite,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 11,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                onPressed: () => _openAddPackSheet(pack),
                child: const UText(
                  'Add Pack',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPackFeatureGrid(
    List<String> features, {
    required Color checkColor,
  }) {
    final rows = <Widget>[];
    for (int i = 0; i < features.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 12));
      final left = features[i];
      final right = i + 1 < features.length ? features[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildFeatureCheckItem(left, checkColor: checkColor),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: right != null
                  ? _buildFeatureCheckItem(right, checkColor: checkColor)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _buildFeatureCheckItem(String text, {required Color checkColor}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.check_rounded,
            color: checkColor,
            size: 15,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: UText(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13.5,
              fontWeight: FontWeight.w400,
              color: _stoneGrey,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusPill({required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: 0.38),
          width: 1,
        ),
      ),
      child: UText(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _buildManageCard() {
    return Container(
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _buildManageRow(
            icon: Icons.sync_rounded,
            title: 'Restore Purchases',
            subtitle: 'Recover a missing subscription',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RestorePurchasesScreen(),
                ),
              );
            },
          ),
          Container(height: 1, color: _cardBorder),
          _buildManageRow(
            icon: Icons.support_agent_rounded,
            title: 'Subscription Support',
            subtitle: 'Get help with billing or packs',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ContactSupportScreen(
                    initialCategory: 'Membership & Billing',
                  ),
                ),
              );
            },
          ),
          Container(height: 1, color: _cardBorder),
          _buildManageRow(
            icon: Icons.local_offer_outlined,
            title: 'Redeem Code',
            subtitle: 'Enter a promotional code',
            onTap: _openRedeemCodeSheet,
          ),
        ],
      ),
    );
  }

  Widget _buildManageRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              UlvenikIcon.fromMaterial(icon, color: _stoneGrey, size: 20),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UText(
                      title,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: _offWhite,
                      ),
                    ),
                    const SizedBox(height: 3),
                    UText(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        color: _stoneGrey,
                      ),
                    ),
                  ],
                ),
              ),
              UlvenikIcon(UlvenikIcons.details,
                color: _stoneGrey.withValues(alpha: 0.65),
                size: 19,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Billing is changed in the app store; the app never pretends to do it.
  Future<void> _openStoreSubscriptions() async {
    final uri = Uri.parse(Theme.of(context).platform == TargetPlatform.iOS
        ? 'https://apps.apple.com/account/subscriptions'
        : 'https://play.google.com/store/account/subscriptions');
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      AppSnackbar.show(context, message: 'Couldn’t open the app store', type: SnackbarType.error);
    }
  }

  Widget _buildCycleOptionCard({
    required String title,
    required String price,
    required String badge,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? _forest.withValues(alpha: 0.16) : _obsidian,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _forest : _cardBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                UText(
                  title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _offWhite,
                  ),
                ),
                UlvenikIcon.fromMaterial(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 16,
                  color: selected ? _forest : _stoneGrey,
                ),
              ],
            ),
            const SizedBox(height: 6),
            UText(
              price,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _offWhite,
              ),
            ),
            const SizedBox(height: 4),
            UText(
              badge,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: _forest,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveStripePriceId(String packId, bool annual) {
    const trainerMonthly = String.fromEnvironment('STRIPE_PRICE_TRAINER_MONTHLY');
    const trainerAnnual = String.fromEnvironment('STRIPE_PRICE_TRAINER_ANNUAL');
    const sportMonthly = String.fromEnvironment('STRIPE_PRICE_SPORT_MONTHLY');
    const sportAnnual = String.fromEnvironment('STRIPE_PRICE_SPORT_ANNUAL');
    final raw = switch ((packId, annual)) {
      ('trainer', false) => trainerMonthly,
      ('trainer', true) => trainerAnnual,
      ('sport', false) => sportMonthly,
      ('sport', true) => sportAnnual,
      _ => '',
    };
    return raw.isNotEmpty ? raw : null;
  }

  void _openAddPackSheet(_AddonPackState pack) {
    // Kept outside the builder: a redraw must not reset the choice.
    bool pickAnnual = false;
    bool isSubmitting = false;
    String? errorText;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSheetHandle(),
                    const SizedBox(height: 16),
                    UText(
                      'Add ${pack.title}',
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: _offWhite,
                      ),
                    ),
                    const SizedBox(height: 4),
                    UText(
                      pack.description,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: _stoneGrey,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _buildCycleOptionCard(
                            title: 'Monthly',
                            price: '${pack.monthlyPriceLabel} / mo',
                            badge: 'BILLED MONTHLY',
                            selected: !pickAnnual,
                            onTap: () =>
                                setSheetState(() => pickAnnual = false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildCycleOptionCard(
                            title: 'Annual',
                            price: '${pack.annualPriceLabel} / yr',
                            badge: 'SAVE ABOUT 16.6%',
                            selected: pickAnnual,
                            onTap: () => setSheetState(() => pickAnnual = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Builder(
                      builder: (_) {
                        final coreMo = 7.99;
                        final otherMo = _packs
                            .where((p) => p.id != pack.id && p.isActive)
                            .fold<double>(
                              0.0,
                              (sum, p) => sum + (p.id == 'trainer' ? 12.99 : 4.99),
                            );
                        final addMo = pack.id == 'trainer' ? 12.99 : 4.99;
                        final addYr = pack.id == 'trainer' ? 129.99 : 49.99;
                        final revisedText = pickAnnual
                            ? 'Revised total: £${(coreMo + otherMo).toStringAsFixed(2)}/mo + £${addYr.toStringAsFixed(2)}/yr'
                            : 'Revised total: £${(coreMo + otherMo + addMo).toStringAsFixed(2)}/mo';
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.backgroundObsidian,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              UText(
                                revisedText,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: _offWhite,
                                ),
                              ),
                              const SizedBox(height: 2),
                              UText(
                                pickAnnual
                                    ? 'Core (£7.99/mo) + ${pack.title} (£${addYr.toStringAsFixed(2)}/yr). Billed immediately via Stripe.'
                                    : 'Core (£7.99/mo) + ${pack.title} (£${addMo.toStringAsFixed(2)}/mo). Billed monthly via Stripe.',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: _stoneGrey,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      UText(
                        errorText!,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: _destructive,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _forest,
                          foregroundColor: _offWhite,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                if (!AuthSessionStore.instance.isAuthenticated) {
                                  setSheetState(() {
                                    errorText =
                                        'Please sign in to your account before subscribing.';
                                  });
                                  return;
                                }

                                setSheetState(() {
                                  isSubmitting = true;
                                  errorText = null;
                                });

                                final tier = pack.id == 'trainer'
                                    ? 'TRAINER_PACK'
                                    : 'SPORT_PACK';
                                final priceId =
                                    _resolveStripePriceId(pack.id, pickAnnual);

                                try {
                                  final res = await UlvenikApiClient.instance
                                      .createStripeCheckout(
                                    tier: tier,
                                    priceId: priceId,
                                  );
                                  final url = res['checkout_url'] as String?;
                                  final uri =
                                      url != null ? Uri.tryParse(url) : null;
                                  if (uri == null ||
                                      !await launchUrl(
                                        uri,
                                        mode: LaunchMode.externalApplication,
                                      )) {
                                    if (sheetCtx.mounted) {
                                      setSheetState(() {
                                        isSubmitting = false;
                                        errorText =
                                            'Unable to open Stripe Checkout URL.';
                                      });
                                    }
                                    return;
                                  }

                                  if (sheetCtx.mounted) {
                                    Navigator.of(sheetCtx).pop();
                                  }
                                  if (mounted) {
                                    AppSnackbar.show(
                                      context,
                                      title: 'Checkout Opened',
                                      message:
                                          'Complete payment in your browser to activate ${pack.title}.',
                                      type: SnackbarType.info,
                                    );
                                  }
                                } on ApiException catch (e) {
                                  if (sheetCtx.mounted) {
                                    setSheetState(() {
                                      isSubmitting = false;
                                      errorText = e.message;
                                    });
                                  }
                                } catch (_) {
                                  if (sheetCtx.mounted) {
                                    setSheetState(() {
                                      isSubmitting = false;
                                      errorText =
                                          'Unable to start checkout right now. Please try again.';
                                    });
                                  }
                                }
                              },
                        child: UText(
                          isSubmitting
                              ? 'Opening Checkout...'
                              : 'Confirm & Add ${pack.title}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openRedeemCodeSheet() {
    final codeCtrl = TextEditingController();

    // Kept outside the builder: a redraw must not reset the choice.
    String? errorText;
    bool isSubmitting = false;
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 14,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSheetHandle(),
                  const SizedBox(height: 16),
                  UText(
                    'Redeem Promotional Code',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _offWhite,
                    ),
                  ),
                  const SizedBox(height: 4),
                  UText(
                    (defaultTargetPlatform == TargetPlatform.iOS ||
                            defaultTargetPlatform == TargetPlatform.macOS)
                        ? 'Enter an Apple App Store or Ulvenik partner promo code (e.g. ULVENIK30).'
                        : 'Enter a Google Play or Ulvenik partner promo code (e.g. ULVENIK30).',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: _stoneGrey,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: codeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _offWhite,
                      letterSpacing: 1.2,
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.tr('ENTER CODE'),
                      hintStyle: TextStyle(
                        fontFamily: 'Inter',
                        color: _stoneGrey.withValues(alpha: 0.6),
                        letterSpacing: 1.0,
                      ),
                      errorText: errorText,
                      filled: true,
                      fillColor: _obsidian,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _cardBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: _forest),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _forest,
                        foregroundColor: _offWhite,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final raw = codeCtrl.text.trim().toUpperCase();
                              if (raw.length < 4) {
                                setSheetState(() {
                                  errorText =
                                      'Please enter a valid 4+ character promotional code.';
                                });
                                return;
                              }
                              if (!AuthSessionStore.instance.isAuthenticated) {
                                setSheetState(() {
                                  errorText =
                                      'Please sign in to your account before redeeming a code.';
                                });
                                return;
                              }

                              setSheetState(() {
                                isSubmitting = true;
                                errorText = null;
                              });

                              try {
                                final res = await UlvenikApiClient.instance
                                    .redeemPromoCode(raw);
                                final redeemedTier = res['tier'] as String?;
                                final expiresAt = res['expires_at'] as String?;
                                final formattedExpiry = expiresAt != null &&
                                        expiresAt.length >= 10
                                    ? expiresAt.substring(0, 10)
                                    : null;

                                if (mounted) {
                                  setState(() {
                                    for (final pack in _packs) {
                                      if ((redeemedTier == 'TRAINER_PACK' &&
                                              pack.id == 'trainer') ||
                                          (redeemedTier == 'SPORT_PACK' &&
                                              pack.id == 'sport')) {
                                        pack.isActive = true;
                                      }
                                    }
                                    _redeemedPromoBanner = formattedExpiry != null
                                        ? 'Promo "$raw" applied · Active until $formattedExpiry'
                                        : 'Promo "$raw" applied';
                                  });
                                }

                                if (sheetCtx.mounted) {
                                  Navigator.of(sheetCtx).pop();
                                }
                                if (mounted) {
                                  AppSnackbar.show(
                                    context,
                                    title: 'Code Redeemed',
                                    message:
                                        'Successfully applied promotional code $raw.',
                                    type: SnackbarType.success,
                                  );
                                }
                              } on ApiException catch (e) {
                                if (sheetCtx.mounted) {
                                  setSheetState(() {
                                    isSubmitting = false;
                                    errorText = e.message;
                                  });
                                }
                              } catch (_) {
                                if (sheetCtx.mounted) {
                                  setSheetState(() {
                                    isSubmitting = false;
                                    errorText =
                                        'Unable to redeem code right now. Please try again.';
                                  });
                                }
                              }
                            },
                      child: UText(
                        isSubmitting ? 'Redeeming...' : 'Redeem Code',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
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

  void _openSubscriptionHelpSheet() {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: _carbon,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _EntitlementQuotaHelpSheet(),
    );
  }

  Widget _buildQaMembershipSwitcher() {
    final options = <(String, List<String>)>[
      ('Core', ['CORE']),
      ('Core + Sport', ['CORE', 'SPORT_PACK']),
      ('Core + Trainer', ['CORE', 'TRAINER_PACK']),
      ('All Combined', ['CORE', 'SPORT_PACK', 'TRAINER_PACK']),
    ];
    final currentLabel = Plan.label == 'Complete' ? 'All Combined' : Plan.label;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _carbon,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UText(
            'Switch membership tier to test feature access and gating.',
            style: TextStyle(fontFamily: 'Inter', fontSize: 12.5, color: _stoneGrey),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final opt in options)
                ChoiceChip(
                  label: UText(opt.$1, style: TextStyle(fontSize: 12.5, color: _offWhite)),
                  selected: currentLabel == opt.$1,
                  selectedColor: _forest,
                  backgroundColor: AppColors.backgroundObsidian,
                  side: BorderSide(color: currentLabel == opt.$1 ? _forest : _cardBorder),
                  onSelected: (_) async {
                    await AuthSessionStore.instance.updateEntitlements(opt.$2);
                    if (!mounted) return;
                    setState(() {
                      for (final p in _packs) {
                        p.isActive = opt.$2.contains(
                          p.id == 'trainer' ? 'TRAINER_PACK' : 'SPORT_PACK',
                        );
                      }
                    });
                    AppSnackbar.show(
                      context,
                      title: 'QA Membership Updated',
                      message: 'Switched test view to ${opt.$1}.',
                      type: SnackbarType.success,
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSheetHandle() {
    return Center(
      child: Container(
        width: 38,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.cardBorder,
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}

class _EntitlementQuotaHelpSheet extends StatefulWidget {
  const _EntitlementQuotaHelpSheet();

  @override
  State<_EntitlementQuotaHelpSheet> createState() =>
      _EntitlementQuotaHelpSheetState();
}

class _EntitlementQuotaHelpSheetState extends State<_EntitlementQuotaHelpSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  int _selectedQuotaIdx = 0;

  List<(String, double?, String, String, String)> _buildLiveQuotas() {
    int mediaCount = 0;
    for (final d in DogsStore.instance.all) {
      mediaCount += MediaStore.instance.items(d.name).length;
    }
    final clientCount = TrainerStore.instance.clients().length;
    final sportActive = Plan.sport;
    final trainerActive = Plan.trainer;
    return [
      (
        'Cloud Media Vault',
        mediaCount == 0 ? 0.0 : (mediaCount / 500).clamp(0.02, 1.0),
        '$mediaCount item${mediaCount == 1 ? '' : 's'}',
        'Included with Core · Synced across devices',
        'Currently storing $mediaCount photo, video, or document item(s) across your dog profiles.',
      ),
      (
        'Client Roster Seats',
        trainerActive ? (clientCount == 0 ? 0.0 : (clientCount / 100).clamp(0.02, 1.0)) : null,
        trainerActive ? '$clientCount active' : 'Not included',
        trainerActive ? 'Unlimited · Trainer Pack active' : 'Not included (requires Trainer Pack)',
        trainerActive
            ? 'Trainer Pack is active with $clientCount client profile(s) in your roster.'
            : 'Enable Trainer Pack (+£12.99/mo) to unlock client rosters, homework, and trainer reports.',
      ),
      (
        'Sport Seasons',
        sportActive ? null : null,
        sportActive ? 'Unlimited' : 'Not included',
        sportActive ? 'Unlimited · Sport Pack active' : 'Not included (requires Sport Pack)',
        sportActive
            ? 'Sport Pack is active: unlimited custom sports, sport sessions, and competition tracking.'
            : 'Enable Sport Pack (+£4.99/mo) to unlock custom sports, sport analytics, and competition results.',
      ),
    ];
  }

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.cardBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            UText(
              'Membership Entitlements & Quotas',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryTextOffWhite,
              ),
            ),
            const SizedBox(height: 4),
            UText(
              'Tap any quota bar below to inspect live usage across your active packs.',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                color: AppColors.secondaryTextStoneGrey,
              ),
            ),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: _animCtrl,
              builder: (context, _) {
                final t = Curves.easeOutCubic.transform(_animCtrl.value);
                final quotas = _buildLiveQuotas();
                final selected = quotas[_selectedQuotaIdx.clamp(0, quotas.length - 1)];
                return Column(
                  children: [
                    for (int i = 0; i < quotas.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () => setState(() => _selectedQuotaIdx = i),
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.backgroundObsidian,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: _selectedQuotaIdx == i
                                  ? AppColors.primaryForestGreen
                                  : AppColors.cardBorder,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  UText(
                                    quotas[i].$1,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryTextOffWhite,
                                    ),
                                  ),
                                  UText(
                                    quotas[i].$3,
                                    style: TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: quotas[i].$3 == 'Not included'
                                          ? AppColors.secondaryTextStoneGrey
                                          : AppColors.primaryForestGreen,
                                    ),
                                  ),
                                ],
                              ),
                              if (quotas[i].$2 != null) ...[
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: quotas[i].$2! * t,
                                    minHeight: 6,
                                    backgroundColor: AppColors.cardBorder,
                                    valueColor: AlwaysStoppedAnimation(
                                      AppColors.primaryForestGreen,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              UText(
                                quotas[i].$4,
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12,
                                  color: AppColors.secondaryTextStoneGrey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundObsidian,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primaryForestGreen.withValues(alpha: 0.45)),
                      ),
                      child: UText(
                        '${selected.$1}: ${selected.$5}',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12.5,
                          color: AppColors.primaryTextOffWhite,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
