import 'package:flutter/material.dart';
import '../data/health_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_chart.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import '../l10n/app_strings.dart';

const _bcsGuide = <int, String>{
  1: 'Emaciated — ribs, spine and hip bones clearly visible; no body fat.',
  2: 'Very thin — ribs and spine easily visible; minimal fat.',
  3: 'Thin — ribs easily felt with no fat cover; waist and abdominal tuck obvious.',
  4: 'Slightly lean — ribs easily felt with a thin fat cover; waist clearly visible.',
  5: 'Ideal — ribs felt without excess fat; waist visible from above; abdomen tucked.',
  6: 'Slightly heavy — ribs felt with slight excess fat; waist barely visible.',
  7: 'Heavy — ribs hard to feel under thick fat; waist not visible.',
  8: 'Overweight — ribs cannot be felt; fat deposits on back and tail base.',
  9: 'Obese — heavy fat deposits over chest, spine and tail base; abdomen distended.',
};

/// Body Condition Records: owner-assigned 1–9 score, educational guide,
/// dated history, 1–9 chart with the same four date filters. The app never
/// scores the dog from its weight.
class BodyConditionScreen extends StatefulWidget {
  final String dogName;
  const BodyConditionScreen({super.key, required this.dogName});

  @override
  State<BodyConditionScreen> createState() => _BodyConditionScreenState();
}

class _BodyConditionScreenState extends State<BodyConditionScreen> {
  final _store = HealthStore.instance;
  String _filter = 'Lifetime';

  @override
  void initState() {
    super.initState();
    _store.addListener(_refresh);
  }

  @override
  void dispose() {
    _store.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _openForm([BcsEntry? e]) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _BcsForm(dogName: widget.dogName, entry: e)),
      );

  Future<void> _delete(BcsEntry e) async {
    final ok = await confirmDelete(context,
        title: 'Delete body condition record?', message: 'This body condition record will be permanently deleted.');
    if (!ok || !mounted) return;
    _store.deleteBcs(widget.dogName, e.id);
    AppSnackbar.show(context, message: 'Body condition record deleted', type: SnackbarType.success);
  }

  void _showGuide() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.75,
          maxChildSize: 0.92,
          builder: (_, sc) => ListView(
            controller: sc,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              Row(children: [
                bcsDogIcon(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: UText('Body Condition Score Guide',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                ),
                IconButton(
                  tooltip: AppStrings.tr('Close'),
                  onPressed: () => Navigator.pop(ctx),
                  icon: Icon(Icons.close, color: AppColors.secondaryTextStoneGrey),
                ),
              ]),
              const SizedBox(height: 6),
              UText(
                  'WSAVA 9-point educational guide: 1–3 Under Ideal · 4–5 Ideal · 6–9 Over Ideal. Not a clinical diagnosis.',
                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, height: 1.4)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _BcsDiagramCard(label: 'Side Profile (4–5 Ideal)', isOverhead: false),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _BcsDiagramCard(label: 'Overhead View (4–5 Ideal)', isOverhead: true),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              for (final group in [
                ('Under Ideal (1–3)', [1, 2, 3]),
                ('Ideal (4–5)', [4, 5]),
                ('Over Ideal (6–9)', [6, 7, 8, 9]),
              ]) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: UText(group.$1,
                      style: TextStyle(
                          color: group.$1.startsWith('Ideal') ? kHealthGreen : AppColors.secondarySage,
                          fontSize: 13,
                          fontWeight: FontWeight.w700)),
                ),
                for (final k in group.$2)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: (k == 4 || k == 5)
                              ? AppColors.primaryForestGreen
                              : AppColors.backgroundObsidian,
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: UText('$k',
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: UText(_bcsGuide[k] ?? '',
                            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13.5, height: 1.4)),
                      ),
                    ]),
                  ),
              ],
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final all = _store.bcs(widget.dogName);
    final latest = all.isEmpty ? null : all.first;
    final pts = filterTrend([for (final b in all) TrendPoint(b.date, b.score.toDouble())], _filter);
    String deltaText = '';
    if (all.length > 1) {
      final d = all[0].score - all[1].score;
      deltaText = d == 0 ? ' · No change' : ' · ${d > 0 ? '+$d' : '−${d.abs()}'} since last entry';
    }

    return HealthScaffold(
      title: 'Body Condition',
      actions: [
        IconButton(
          tooltip: AppStrings.tr('Score guide'),
          icon: Icon(Icons.info_outline, color: AppColors.secondaryTextStoneGrey),
          onPressed: _showGuide,
        ),
      ],
      bottom: all.isEmpty
          ? null
          : PrimaryButton(label: 'Add Body Condition Record', icon: UlvenikIcons.add, onPressed: _openForm),
      body: all.isEmpty
          ? Center(
              child: EmptyState(
                icon: Icons.accessibility_new_outlined,
                iconWidget: bcsDogIcon(size: 32),
                title: 'No Body Condition Records Yet',
                message: 'Add your dog’s first body condition score to track changes over time.',
                actionLabel: 'Add Body Condition Record',
                onAction: _openForm,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                HealthCard(
                  onTap: _showGuide,
                  child: Row(children: [
                    bcsDogIcon(size: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        UText('Latest Body Condition Score',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                        UText('${latest!.score} / 9',
                            style: TextStyle(
                                color: AppColors.primaryTextOffWhite, fontSize: 26, fontWeight: FontWeight.w700)),
                        UText('Recorded ${fmtDate(latest.date)}$deltaText',
                            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 18),
                const SectionLabel('Body Condition History'),
                TrendFilterBar(value: _filter, onChanged: (v) => setState(() => _filter = v)),
                const SizedBox(height: 12),
                HealthCard(
                  padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                  child: SizedBox(
                    height: 200,
                    child: pts.isEmpty
                        ? Center(
                            child: UText('No scores recorded in this period.',
                                style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)))
                        : TrendChart(
                            points: pts,
                            minY: 1,
                            maxY: 9,
                            wholeNumbers: true,
                            intervalY: 1,
                            idealMinY: 4,
                            idealMaxY: 5,
                            format: (v) => '${v.round()}',
                          ),
                  ),
                ),
                const SizedBox(height: 22),
                const SectionLabel('History'),
                for (final b in all) ...[
                  HealthCard(
                    onTap: () => _openForm(b),
                    padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          UText('${b.score} / 9',
                              style: TextStyle(
                                  color: AppColors.primaryTextOffWhite, fontSize: 16, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          UText(fmtDate(b.date),
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                          if (b.notes.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: UText(b.notes,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                            ),
                        ]),
                      ),
                      RecordMenu(onEdit: () => _openForm(b), onDelete: () => _delete(b)),
                    ]),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

class _BcsForm extends StatefulWidget {
  final String dogName;
  final BcsEntry? entry;
  const _BcsForm({required this.dogName, this.entry});

  @override
  State<_BcsForm> createState() => _BcsFormState();
}

class _BcsFormState extends State<_BcsForm> {
  late int? _score = widget.entry?.score;
  late DateTime _date = widget.entry?.date ?? DateTime.now();
  late final _notes = TextEditingController(text: widget.entry?.notes ?? '');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _save() {
    if (_saving) return;
    if (_score == null) {
      setState(() => _error = 'Please choose a score from 1 to 9.');
      return;
    }
    _saving = true;
    final store = HealthStore.instance;
    store.saveBcs(
      widget.dogName,
      BcsEntry(id: widget.entry?.id ?? store.newId(), date: _date, score: _score!, notes: _notes.text.trim()),
    );
    AppSnackbar.show(context, message: 'Body condition record saved', type: SnackbarType.success);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return HealthScaffold(
      title: widget.entry == null ? 'Add Body Condition Record' : 'Edit Body Condition Record',
      bottom: PrimaryButton(label: 'Save Body Condition Record', icon: UlvenikIcons.save, onPressed: _save),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              const Expanded(child: FieldLabel('Score', required: true)),
              TextButton.icon(
                onPressed: () {
                  final parent = context.findAncestorStateOfType<_BodyConditionScreenState>();
                  if (parent != null) {
                    parent._showGuide();
                  } else {
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: AppColors.cardsCarbon,
                      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                      builder: (ctx) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                          children: [
                            Row(children: [
                              bcsDogIcon(size: 26),
                              const SizedBox(width: 10),
                              Expanded(
                                child: UText('Body Condition Score Guide',
                                    style: TextStyle(
                                        color: AppColors.primaryTextOffWhite, fontSize: 17, fontWeight: FontWeight.w600)),
                              ),
                              IconButton(
                                onPressed: () => Navigator.pop(ctx),
                                icon: Icon(Icons.close, color: AppColors.secondaryTextStoneGrey),
                              ),
                            ]),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(child: _BcsDiagramCard(label: 'Side Profile (4–5 Ideal)', isOverhead: false)),
                                const SizedBox(width: 10),
                                Expanded(child: _BcsDiagramCard(label: 'Overhead View (4–5 Ideal)', isOverhead: true)),
                              ],
                            ),
                            const SizedBox(height: 12),
                            for (final k in _bcsGuide.keys)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: UText('$k/9 — ${_bcsGuide[k]}',
                                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 13)),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                },
                icon: Icon(Icons.info_outline, size: 17, color: kHealthGreen),
                label: UText('Score Guide', style: TextStyle(color: kHealthGreen, fontSize: 13)),
              ),
            ],
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.1,
            children: [
              for (var i = 1; i <= 9; i++)
                GestureDetector(
                  onTap: () => setState(() {
                    _score = i;
                    _error = null;
                  }),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _score == i ? AppColors.primaryForestGreen : AppColors.cardsCarbon,
                      border: Border.all(color: _score == i ? AppColors.primaryForestGreen : AppColors.cardBorder),
                    ),
                    child: UText('$i / 9',
                        style: TextStyle(
                            color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          UText(
            _score == null ? 'Tap a number. 4–5 out of 9 is generally considered ideal.' : _bcsGuide[_score!]!,
            style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13, height: 1.4),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: UText(_error!, style: TextStyle(color: AppColors.destructiveText, fontSize: 12.5)),
            ),
          const FieldLabel('Date', required: true),
          DateField(value: _date, onChanged: (d) => setState(() => _date = d), allowFuture: false),
          const FieldLabel('Notes'),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Add notes...'),
          ),
        ],
      ),
    );
  }
}

class _BcsDiagramCard extends StatelessWidget {
  final String label;
  final bool isOverhead;
  const _BcsDiagramCard({required this.label, required this.isOverhead});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.backgroundObsidian,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 54,
            width: double.infinity,
            child: CustomPaint(painter: _BcsSilhouettePainter(isOverhead: isOverhead)),
          ),
          const SizedBox(height: 6),
          UText(label,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 11.5)),
        ],
      ),
    );
  }
}

class _BcsSilhouettePainter extends CustomPainter {
  final bool isOverhead;
  const _BcsSilhouettePainter({required this.isOverhead});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = kHealthGreen
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;
    if (isOverhead) {
      // Top-down canine torso showing ideal waist tuck between ribs and hips
      final path = Path()
        ..moveTo(w * 0.12, h * 0.50)
        ..quadraticBezierTo(w * 0.22, h * 0.30, w * 0.35, h * 0.24)
        ..quadraticBezierTo(w * 0.50, h * 0.22, w * 0.62, h * 0.34)
        ..quadraticBezierTo(w * 0.72, h * 0.30, w * 0.82, h * 0.34)
        ..quadraticBezierTo(w * 0.90, h * 0.42, w * 0.90, h * 0.50)
        ..quadraticBezierTo(w * 0.90, h * 0.58, w * 0.82, h * 0.66)
        ..quadraticBezierTo(w * 0.72, h * 0.70, w * 0.62, h * 0.66)
        ..quadraticBezierTo(w * 0.50, h * 0.78, w * 0.35, h * 0.76)
        ..quadraticBezierTo(w * 0.22, h * 0.70, w * 0.12, h * 0.50);
      canvas.drawPath(path, p);
    } else {
      // Side profile showing chest depth and abdominal tuck
      final path = Path()
        ..moveTo(w * 0.14, h * 0.34)
        ..lineTo(w * 0.24, h * 0.26)
        ..lineTo(w * 0.30, h * 0.40)
        ..quadraticBezierTo(w * 0.52, h * 0.36, w * 0.74, h * 0.40)
        ..lineTo(w * 0.88, h * 0.30)
        ..moveTo(w * 0.24, h * 0.46)
        ..lineTo(w * 0.24, h * 0.84)
        ..moveTo(w * 0.30, h * 0.68)
        ..quadraticBezierTo(w * 0.52, h * 0.72, w * 0.70, h * 0.56)
        ..lineTo(w * 0.74, h * 0.84)
        ..moveTo(w * 0.80, h * 0.58)
        ..lineTo(w * 0.84, h * 0.84);
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(covariant _BcsSilhouettePainter oldDelegate) => oldDelegate.isOverhead != isOverhead;
}
