import 'package:flutter/material.dart';
import '../data/item_library.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../widgets/ulvenik_icon.dart';
import '../l10n/app_strings.dart';

String _noun(LibraryKind k) => k == LibraryKind.rewards ? 'reward' : 'equipment';
String _title(LibraryKind k) => k == LibraryKind.rewards ? 'Rewards' : 'Equipment';
String _icon(LibraryKind k) => k == LibraryKind.rewards ? UlvenikIcons.rewards : UlvenikIcons.equipment;

/// Rewards or Equipment library: fully user-defined, the same structure for
/// both, shared by every Training and S&C session form.
class ItemLibraryScreen extends StatefulWidget {
  final LibraryKind kind;
  const ItemLibraryScreen({super.key, required this.kind});

  @override
  State<ItemLibraryScreen> createState() => _ItemLibraryScreenState();
}

class _ItemLibraryScreenState extends State<ItemLibraryScreen> {
  final _store = ItemLibraryStore.instance;
  final _search = TextEditingController();
  bool _archived = false;

  LibraryKind get k => widget.kind;

  @override
  void initState() {
    super.initState();
    _store.addListener(_r);
    _search.addListener(_r);
  }

  @override
  void dispose() {
    _store.removeListener(_r);
    _search.dispose();
    super.dispose();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  void _add([LibraryItem? item]) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => ItemFormScreen(kind: k, item: item)));

  void _menu() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                title: UText(_archived ? 'Show active items' : 'Archived items',
                    style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _archived = !_archived);
                },
              ),
              ListTile(
                title: UText('Manage types', style: TextStyle(color: AppColors.primaryTextOffWhite)),
                onTap: () {
                  Navigator.pop(ctx);
                  _manageTypes();
                },
              ),
            ]),
          ),
        ),
      );

  void _manageTypes() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.cardsCarbon,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => ListenableBuilder(
          listenable: _store,
          builder: (ctx, _) {
            final types = _store.types(k);
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: [
                  UText('Manage types',
                      style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  if (types.isEmpty)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: UText('You haven’t added any types. Types are optional.',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                    ),
                  for (final t in types)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: UText(t, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: AppStrings.tr('Rename'),
                          icon: UlvenikIcon(UlvenikIcons.edit, size: 18, color: AppColors.secondaryTextStoneGrey),
                          onPressed: () async {
                            final n = await showDialog<String>(
                              context: ctx,
                              builder: (_) => _RenameItemTypeDialog(initialValue: t),
                            );
                            if (n != null) _store.renameType(k, t, n);
                          },
                        ),
                        IconButton(
                          tooltip: AppStrings.tr('Remove'),
                          icon: Icon(Icons.close, size: 18, color: AppColors.secondaryTextStoneGrey),
                          onPressed: () async {
                            final ok = await confirmDelete(
                              ctx,
                              title: 'Remove Type?',
                              message: 'Remove "$t" from your ${_noun(k)} types? Existing items keep their tag.',
                            );
                            if (ok) _store.removeType(k, t);
                          },
                        ),
                      ]),
                    ),
                  UText('Removing a type keeps the items that used it.',
                      style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                ]),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final all = _store.items(k, archived: _archived);
    final q = _search.text.trim().toLowerCase();
    final list = all
        .where((i) => q.isEmpty || i.name.toLowerCase().contains(q) || i.type.toLowerCase().contains(q))
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final anyActive = _store.items(k).isNotEmpty;

    return HealthScaffold(
      title: _archived ? 'Archived ${_title(k).toLowerCase()}' : _title(k),
      titleIcon: _icon(k),
      actions: [
        if (!_archived)
          IconButton(
            tooltip: 'Add ${_noun(k)}',
            icon: UlvenikIcon(UlvenikIcons.add, color: AppColors.primaryForestGreen),
            onPressed: _add,
          ),
        IconButton(
          tooltip: AppStrings.tr('More'),
          icon: UlvenikIcon(UlvenikIcons.overflowMenu, color: AppColors.primaryTextOffWhite),
          onPressed: _menu,
        ),
      ],
      body: all.isEmpty && !(_archived && anyActive)
          ? Center(
              child: EmptyState(
                icon: k == LibraryKind.rewards ? Icons.card_giftcard : Icons.construction,
                title: _archived ? 'No archived ${_noun(k)} items' : 'No ${_noun(k)} items yet',
                message: _archived
                    ? 'Items you archive will appear here.'
                    : 'Save ${_noun(k)} to reuse in Training and S&C sessions.',
                actionLabel: _archived ? null : 'Add ${_noun(k)}',
                onAction: _archived ? null : _add,
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                TextField(
                  controller: _search,
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Search ${_title(k).toLowerCase()}...').copyWith(
                    prefixIcon: Padding(
                      padding: EdgeInsets.all(12),
                      child: UlvenikIcon(UlvenikIcons.search, size: 20, color: AppColors.secondaryTextStoneGrey),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                if (list.isEmpty)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: UText('Nothing matches your search.',
                          style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 14)),
                    ),
                  ),
                for (final i in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: HealthCard(
                      onTap: _archived ? null : () => _add(i),
                      padding: const EdgeInsets.fromLTRB(16, 12, 6, 12),
                      child: Row(children: [
                        UlvenikIcon(_icon(k), size: 22, color: AppColors.secondarySage),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            UText(i.name,
                                style: TextStyle(
                                    color: AppColors.primaryTextOffWhite, fontSize: 15, fontWeight: FontWeight.w600)),
                            if (i.type.isNotEmpty)
                              UText(i.type, style: TextStyle(color: AppColors.secondarySage, fontSize: 12.5)),
                            if (i.notes.isNotEmpty)
                              UText(i.notes,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
                          ]),
                        ),
                        TextButton(
                          onPressed: () {
                            final wasArchived = _archived;
                            _store.setArchived(k, i, !wasArchived);
                            if (wasArchived) {
                              AppSnackbar.show(context, message: 'Item restored', type: SnackbarType.success);
                            } else {
                              AppSnackbar.show(
                                context,
                                message: k == LibraryKind.rewards
                                    ? 'Reward archived — Undo'
                                    : 'Equipment archived — Undo',
                                type: SnackbarType.success,
                                actionLabel: 'Undo',
                                onAction: () => _store.setArchived(k, i, false),
                              );
                            }
                          },
                          child: UText(_archived ? 'Restore' : 'Archive',
                              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13)),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Add / Edit a reward or equipment item. Name is required; type and notes are
/// optional and user-defined. Types are never pre-selected.
class ItemFormScreen extends StatefulWidget {
  final LibraryKind kind;
  final LibraryItem? item;
  const ItemFormScreen({super.key, required this.kind, this.item});

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _store = ItemLibraryStore.instance;
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _notes = TextEditingController(text: widget.item?.notes ?? '');
  final _newType = TextEditingController();
  late String _type = widget.item?.type ?? '';
  bool _addingType = false;
  String? _nameError;
  String? _typeError;
  bool _saving = false;

  LibraryKind get k => widget.kind;

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    _newType.dispose();
    super.dispose();
  }

  void _commitType() {
    final t = _newType.text.trim();
    if (t.isEmpty) {
      setState(() => _typeError = 'Enter a type name.');
      return;
    }
    final existing = _store.types(k).where((e) => e.toLowerCase() == t.toLowerCase()).firstOrNull;
    _store.addType(k, existing ?? t);
    setState(() {
      _type = existing ?? t; // an existing type is selected, never duplicated
      _addingType = false;
      _typeError = null;
      _newType.clear();
    });
  }

  void _save() {
    if (_saving) return;
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _nameError = 'Enter a ${_noun(k)} name.');
      return;
    }
    _saving = true;
    final it = widget.item ?? LibraryItem(id: _store.newId(), name: n);
    it
      ..name = n
      ..type = _type
      ..notes = _notes.text.trim();
    _store.save(k, it);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final noun = _noun(k);
    final types = _store.types(k);
    return HealthScaffold(
      title: widget.item == null ? 'Add $noun' : 'Edit $noun',
      titleIcon: _icon(k),
      bottom: Column(mainAxisSize: MainAxisSize.min, children: [
        PrimaryButton(label: 'Save $noun', icon: UlvenikIcons.save, onPressed: _save),
        TextButton(onPressed: () => Navigator.pop(context), child: const UText('Cancel')),
      ]),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          UText('Save ${k == LibraryKind.rewards ? 'rewards' : 'equipment'} to reuse in Training and S&C sessions.',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 13.5, height: 1.4)),
          FieldLabel('${noun[0].toUpperCase()}${noun.substring(1)} name', required: true),
          TextField(
            controller: _name,
            onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null),
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration(
                k == LibraryKind.rewards ? 'Enter reward name' : 'Enter equipment name',
                error: _nameError),
          ),
          const FieldLabel('Type'),
          UText('Select or add a type',
              style: TextStyle(color: AppColors.secondaryTextStoneGrey, fontSize: 12.5)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in types)
              ChoiceChip(
                label: UText(t),
                selected: _type == t,
                onSelected: (v) => setState(() => _type = v ? t : ''),
                showCheckmark: false,
                labelStyle: TextStyle(
                    color: _type == t ? AppColors.primaryTextOffWhite : AppColors.secondaryTextStoneGrey, fontSize: 13),
                backgroundColor: AppColors.cardsCarbon,
                selectedColor: AppColors.primaryForestGreen,
                side: BorderSide(color: AppColors.cardBorder),
              ),
            ActionChip(
              label: const UText('Add type'),
              onPressed: () => setState(() => _addingType = true),
              backgroundColor: AppColors.backgroundObsidian,
              side: BorderSide(color: AppColors.cardBorder),
              labelStyle: TextStyle(color: AppColors.primaryForestGreen, fontSize: 13),
            ),
          ]),
          if (_addingType) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextField(
                  controller: _newType,
                  autofocus: true,
                  onSubmitted: (_) => _commitType(),
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                  decoration: healthDecoration('Enter a type name', error: _typeError),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _commitType,
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTextOffWhite, side: BorderSide(color: AppColors.cardBorder)),
                  child: const UText('Add type'),
                ),
              ),
            ]),
          ],
          const FieldLabel('Notes'),
          TextField(
            controller: _notes,
            minLines: 3,
            maxLines: 5,
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
            decoration: healthDecoration('Add notes'),
          ),
        ],
      ),
    );
  }
}

class _RenameItemTypeDialog extends StatefulWidget {
  final String initialValue;

  const _RenameItemTypeDialog({required this.initialValue});

  @override
  State<_RenameItemTypeDialog> createState() => _RenameItemTypeDialogState();
}

class _RenameItemTypeDialogState extends State<_RenameItemTypeDialog> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardsCarbon,
      title: UText('Rename type', style: TextStyle(color: AppColors.primaryTextOffWhite)),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        style: TextStyle(color: AppColors.primaryTextOffWhite),
        decoration: healthDecoration('Type name'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const UText('Cancel')),
        TextButton(onPressed: () => Navigator.pop(context, _ctrl.text), child: const UText('Save')),
      ],
    );
  }
}
