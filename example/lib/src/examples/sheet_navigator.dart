import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:fdr/fdr.dart';
import 'package:material_ui/material_ui.dart';

/// A form in an adaptive sheet. Closing it with unsaved text, also by dragging
/// it down, asks first. Which of the three is shown is plain state.
class SheetNavigator extends StatefulNavigator<Never> {
  @override
  StatefulNavigatorState<SheetNavigator, Never> createState() =>
      _SheetNavigatorState();
}

class _SheetNavigatorState
    extends StatefulNavigatorState<SheetNavigator, Never> {
  String note = '';
  String draft = '';
  bool editing = false;
  bool asking = false;

  void _edit() => setState(() {
    draft = note;
    editing = true;
  });

  void _save() => setState(() {
    note = draft;
    editing = false;
  });

  void _discard() => setState(() {
    editing = false;
    asking = false;
  });

  @override
  List<NavEntry<Never>> build() {
    return [
      NavPage(
        child: NotePage(note: note, onEdit: _edit),
      ),
      if (editing)
        SheetPage(
          onPop: _discard,
          child: PopScope(
            canPop: draft == note,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) setState(() => asking = true);
            },
            child: NoteForm(
              draft: draft,
              onChanged: (text) => setState(() => draft = text),
              onSave: _save,
            ),
          ),
        ),
      if (asking)
        DialogPage(
          onPop: () => setState(() => asking = false),
          child: DiscardDialog(onDiscard: _discard),
        ),
    ];
  }
}

class NotePage extends StatelessWidget {
  const NotePage({super.key, required this.note, required this.onEdit});

  final String note;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Note')),
      body: Center(child: Text(note.isEmpty ? 'No note yet' : note)),
      floatingActionButton: FloatingActionButton(
        onPressed: onEdit,
        child: const Icon(Icons.edit),
      ),
    );
  }
}

class NoteForm extends StatelessWidget {
  const NoteForm({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.onSave,
  });

  final String draft;
  final ValueChanged<String> onChanged;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    // the child of a sheet keeps itself above the keyboard
    return Padding(
      padding:
          const EdgeInsets.all(24) +
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 16,
        children: [
          TextFormField(
            initialValue: draft,
            autofocus: true,
            onChanged: onChanged,
            decoration: const InputDecoration(labelText: 'Your note'),
          ),
          FilledButton(onPressed: onSave, child: const Text('Save')),
        ],
      ),
    );
  }
}

class DiscardDialog extends StatelessWidget {
  const DiscardDialog({super.key, required this.onDiscard});

  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    void keep() => Navigator.pop(context);
    return AlertDialog.adaptive(
      title: const Text('Discard your changes?'),
      actions: switch (Theme.of(context).platform) {
        TargetPlatform.iOS || TargetPlatform.macOS => [
          CupertinoDialogAction(onPressed: keep, child: const Text('Keep')),
          CupertinoDialogAction(
            onPressed: onDiscard,
            isDestructiveAction: true,
            child: const Text('Discard'),
          ),
        ],
        _ => [
          TextButton(onPressed: keep, child: const Text('Keep')),
          TextButton(onPressed: onDiscard, child: const Text('Discard')),
        ],
      },
    );
  }
}
