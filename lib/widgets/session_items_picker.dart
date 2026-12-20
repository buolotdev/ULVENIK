import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'ulvenik_icon.dart';
import '../data/item_library.dart';
import '../screens/training_screen.dart';
import '../l10n/app_strings.dart';

enum SessionItemKind { rewards, equipment }

/// User-created Rewards and Equipment libraries shared by Training and S&C
/// recording (Training Remaining Screens v34, Bottom Nav Training p6).
class SessionItemLibrary {
  SessionItemLibrary._();

  static LibraryKind _k(SessionItemKind k) =>
      k == SessionItemKind.rewards ? LibraryKind.rewards : LibraryKind.equipment;

  /// The user's saved, active items (nothing is preloaded).
  static List<String> of(SessionItemKind k) => ItemLibraryStore.instance.names(_k(k));

  static String add(SessionItemKind k, String name) => ItemLibraryStore.instance.addByName(_k(k), name).name;
}

extension SessionItemKindX on SessionItemKind {
  String get title => this == SessionItemKind.rewards ? 'Rewards' : 'Equipment';
  String get icon => this == SessionItemKind.rewards ? UlvenikIcons.rewards : UlvenikIcons.equipment;
  String get usedTitle => this == SessionItemKind.rewards ? 'Rewards Used' : 'Equipment Used';
}

/// Opens the bottom sheet: select several saved items and add a new item
/// in the same sheet. Returns the new selection, or null if dismissed.
Future<List<String>?> showSessionItemsPicker(
  BuildContext context, {
  required SessionItemKind kind,
  required List<String> selected,
  ValueChanged<List<String>>? onEdited,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.cardsCarbon,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _SessionItemsSheet(
      kind: kind,
      initialSelected: selected,
      onEdited: onEdited,
    ),
  );
}

class _SessionItemsSheet extends StatefulWidget {
  final SessionItemKind kind;
  final List<String> initialSelected;

  /// Called when a saved item is renamed or deleted, even if the sheet is
  /// then dismissed.
  final ValueChanged<List<String>>? onEdited;

  const _SessionItemsSheet({
    required this.kind,
    required this.initialSelected,
    this.onEdited,
  });

  @override
  State<_SessionItemsSheet> createState() => _SessionItemsSheetState();
}

class _SessionItemsSheetState extends State<_SessionItemsSheet> {
  late final List<String> _draft;
  late final TextEditingController _addCtrl;

  @override
  void initState() {
    super.initState();
    _draft = [...widget.initialSelected];
    _addCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _addCtrl.dispose();
    super.dispose();
  }

  void _addItem() {
    final name = _addCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() {
      final item = SessionItemLibrary.add(widget.kind, name);
      if (!_draft.contains(item)) _draft.add(item);
      _addCtrl.clear();
    });
  }

  late List<String> _original = widget.initialSelected;

  LibraryKind get _libraryKind => widget.kind == SessionItemKind.rewards
      ? LibraryKind.rewards
      : LibraryKind.equipment;

  LibraryItem? _find(String name) => ItemLibraryStore.instance
      .items(_libraryKind)
      .where((i) => i.name == name)
      .firstOrNull;

  Future<void> _rename(String old) async {
    final ctrl = TextEditingController(text: old);
    final name = (await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cardsCarbon,
        title: UText('Edit ${widget.kind.title}',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: AppColors.primaryTextOffWhite),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const UText('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, ctrl.text),
              child: const UText('Save')),
        ],
      ),
    ))
        ?.trim();
    final item = _find(old);
    if (!mounted || item == null || name == null || name.isEmpty || name == old) {
      return;
    }
    if (SessionItemLibrary.of(widget.kind)
        .any((n) => n != old && n.toLowerCase() == name.toLowerCase())) {
      return;
    }
    item.name = name;
    ItemLibraryStore.instance.save(_libraryKind, item);
    TrainingSessionStore.renameItem(
        reward: widget.kind == SessionItemKind.rewards, from: old, to: name);
    setState(() {
      final i = _draft.indexOf(old);
      if (i >= 0) _draft[i] = name;
    });
    _original = [for (final x in _original) x == old ? name : x];
    widget.onEdited?.call(_original);
  }

  Future<void> _delete(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: AppColors.cardsCarbon,
        title: UText('Delete “$name”?',
            style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18)),
        content: UText(
            'It is removed from your saved list. Past sessions keep it.',
            style: TextStyle(color: AppColors.secondaryTextStoneGrey)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const UText('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const UText('Delete')),
        ],
      ),
    );
    final item = _find(name);
    if (ok != true || !mounted || item == null) return;
    ItemLibraryStore.instance.setArchived(_libraryKind, item, true);
    setState(() => _draft.remove(name));
    _original = [..._original]..remove(name);
    widget.onEdited?.call(_original);
  }

  @override
  Widget build(BuildContext context) {
    final library = SessionItemLibrary.of(widget.kind);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxH = MediaQuery.sizeOf(context).height * 0.8;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              Row(children: [
                UlvenikIcon(widget.kind.icon, size: 22, color: AppColors.secondarySage),
                const SizedBox(width: 10),
                UText(
                  widget.kind.title,
                  style: TextStyle(
                    color: AppColors.primaryTextOffWhite,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ]),
              const SizedBox(height: 4),
              UText(
                'Optional. Add or select the ${widget.kind.title.toLowerCase()} used during this session.',
                style: TextStyle(
                  color: AppColors.secondaryTextStoneGrey,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 12),
              for (final item in library)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.primaryForestGreen,
                  value: _draft.contains(item),
                  title: Row(children: [
                    Expanded(
                      child: UText(item,
                          style: TextStyle(color: AppColors.primaryTextOffWhite)),
                    ),
                    IconButton(
                      tooltip: 'Edit',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.edit_outlined,
                          size: 18, color: AppColors.secondaryTextStoneGrey),
                      onPressed: () => _rename(item),
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.delete_outline,
                          size: 18, color: AppColors.secondaryTextStoneGrey),
                      onPressed: () => _delete(item),
                    ),
                  ]),
                  onChanged: (v) => setState(
                    () => v == true ? _draft.add(item) : _draft.remove(item),
                  ),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _addCtrl,
                    onSubmitted: (_) => _addItem(),
                    style: TextStyle(color: AppColors.primaryTextOffWhite),
                    decoration: InputDecoration(
                      hintText: widget.kind == SessionItemKind.rewards
                          ? 'Add a reward'
                          : 'Add equipment',
                      filled: true,
                      fillColor: AppColors.backgroundObsidian,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _addItem,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryTextOffWhite,
                      side: BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const UText('Add'),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(_draft),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryForestGreen,
                    foregroundColor: AppColors.onForestGreen,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: UText(_draft.isEmpty ? 'Done' : 'Done (${_draft.length})'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Form row used in Record Session / Record S&C Session.
class SessionItemsField extends StatelessWidget {
  final SessionItemKind kind;
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  const SessionItemsField({
    super.key,
    required this.kind,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardsCarbon,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final r = await showSessionItemsPicker(
            context,
            kind: kind,
            selected: selected,
            onEdited: onChanged,
          );
          if (r != null) onChanged(r);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(children: [
            UlvenikIcon(kind.icon, size: 22, color: AppColors.secondarySage),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UText(
                    '${kind.title} (optional)',
                    style: TextStyle(
                      color: AppColors.secondaryTextStoneGrey,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  UText(
                    selected.isEmpty ? 'None selected' : selected.join(', '),
                    style: TextStyle(
                      color: selected.isEmpty
                          ? AppColors.secondaryTextStoneGrey
                          : AppColors.primaryTextOffWhite,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: AppColors.secondaryTextStoneGrey),
          ]),
        ),
      ),
    );
  }
}
