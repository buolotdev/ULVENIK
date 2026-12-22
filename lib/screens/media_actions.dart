import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../data/media_store.dart';
import '../theme/app_colors.dart';
import '../widgets/custom_snackbar.dart';
import '../widgets/health_ui.dart';
import '../l10n/app_strings.dart';

/// "Add to Collection" sheet: pick one or more personal collections (or create
/// one) and update collection memberships without copying any files.
Future<bool> showAddToCollectionSheet(BuildContext context, String dog, List<MediaItem> items) async {
  final store = MediaStore.instance;
  final cols = store.collections(dog);
  final initial = <String>{
    for (final c in cols)
      if (items.isNotEmpty && items.every((i) => i.collectionIds.contains(c.id))) c.id,
  };
  final chosen = await showModalBottomSheet<Set<String>>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.cardsCarbon,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _AddToCollectionSheet(dog: dog, initialSelected: initial),
  );
  if (chosen != null) {
    final allCols = store.collections(dog);
    for (final c in allCols) {
      if (chosen.contains(c.id)) {
        store.addToCollection(items, c.id);
      } else if (initial.contains(c.id)) {
        for (final item in items) {
          store.removeFromCollection(item, c.id);
        }
      }
    }
    if (context.mounted) {
      AppSnackbar.show(context, message: 'Collections updated', type: SnackbarType.success);
    }
    return true;
  }
  return false;
}

class _AddToCollectionSheet extends StatefulWidget {
  final String dog;
  final Set<String> initialSelected;
  const _AddToCollectionSheet({required this.dog, this.initialSelected = const {}});

  @override
  State<_AddToCollectionSheet> createState() => _AddToCollectionSheetState();
}

class _AddToCollectionSheetState extends State<_AddToCollectionSheet> {
  final TextEditingController _nameCtrl = TextEditingController();
  late final Set<String> _chosen = {...widget.initialSelected};

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = MediaStore.instance;
    final cols = store.collections(widget.dog);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            children: [
              UText('Add to Collection',
                  style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              for (final c in cols)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primaryForestGreen,
                  checkColor: AppColors.primaryTextOffWhite,
                  title: UText(c.name, style: TextStyle(color: AppColors.primaryTextOffWhite)),
                  value: _chosen.contains(c.id),
                  onChanged: (v) => setState(() => v == true ? _chosen.add(c.id) : _chosen.remove(c.id)),
                ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    style: TextStyle(color: AppColors.primaryTextOffWhite, fontSize: 14.5),
                    decoration: healthDecoration('New collection name'),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () {
                    final n = _nameCtrl.text.trim();
                    if (n.isEmpty) return;
                    final c = store.createCollection(widget.dog, n);
                    _nameCtrl.clear();
                    setState(() => _chosen.add(c.id));
                  },
                  child: UText('Create',
                      style: TextStyle(color: AppColors.primaryForestGreen, fontWeight: FontWeight.w600)),
                ),
              ]),
              const SizedBox(height: 14),
              PrimaryButton(
                label: widget.initialSelected.isEmpty ? 'Add' : 'Save',
                onPressed: () => Navigator.pop(context, _chosen),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saves each file to a location the user picks. The saved file is the same
/// document, byte for byte.
Future<void> downloadItems(BuildContext context, List<MediaItem> items) async {
  var saved = 0;
  for (final i in items) {
    if (i.path == null) continue;
    try {
      final bytes = await File(i.path!).readAsBytes();
      final r = await FilePicker.saveFile(fileName: i.name, bytes: bytes);
      if (r != null) saved++;
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.show(context, message: 'Couldn’t save ${i.name}.', type: SnackbarType.error);
      }
    }
  }
  if (context.mounted && saved > 0) {
    AppSnackbar.show(context,
        message: saved == 1 ? 'File saved' : '$saved files saved', type: SnackbarType.success);
  }
}

/// Delete confirmation; warns when files are attached to records.
Future<bool> confirmDeleteMedia(BuildContext context, List<MediaItem> items) {
  final linked = items.where((i) => i.links.isNotEmpty).length;
  final inCol = items.where((i) => i.collectionIds.isNotEmpty).length;
  final one = items.length == 1;
  final msg = (linked > 0 || inCol > 0)
      ? (one
          ? 'Deleting this file removes it permanently from your Media Library, all collections, and any linked records (without deleting the records themselves). This can’t be undone.'
          : 'Deleting ${items.length} files removes them permanently from your Media Library, all collections, and any linked records (without deleting the records themselves). This can’t be undone.')
      : (one
          ? 'This file will be permanently deleted from your Media Library and any collections.'
          : '${items.length} files will be permanently deleted from your Media Library and any collections.');
  return confirmDelete(context, title: one ? 'Delete media?' : 'Delete ${items.length} files?', message: msg);
}
