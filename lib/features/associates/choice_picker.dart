import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/form_kit.dart';
import '../../ui/sheet_kit.dart';
import '../../ui/theme.dart';
import '../common/modules_repository.dart';
import '../../core/l10n.dart';

/// Read-only field that opens a searchable bottom sheet. When [onSearch] is given the
/// list is fetched from the server as the user types (used for sponsors).
class ChoiceField extends StatelessWidget {
  const ChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onSelected,
    this.onSearch,
    this.enabled = true,
    this.required = false,
    this.icon,
  });

  final String label;
  final String? value;
  final List<Choice> items;
  final ValueChanged<Choice> onSelected;
  final Future<List<Choice>> Function(String text)? onSearch;
  final bool enabled;
  final bool required;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: !enabled
            ? null
            : () async {
                final picked = await showChoiceSheet(
                  context,
                  title: label,
                  items: items,
                  selected: value,
                  onSearch: onSearch,
                );
                if (picked != null) onSelected(picked);
              },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: required ? '$label *' : label,
            prefixIcon: icon == null ? null : Icon(icon, size: 21),
            suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
            enabled: enabled,
          ),
          child: Text(
            (value == null || value!.isEmpty) ? 'Select' : value!,
            style: TextStyle(
              color: (value == null || value!.isEmpty)
                  ? Brand.ink.withValues(alpha: 0.4)
                  : Brand.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the searchable single-select bottom sheet.
Future<Choice?> showChoiceSheet(
  BuildContext context, {
  required String title,
  required List<Choice> items,
  String? selected,
  Future<List<Choice>> Function(String text)? onSearch,
}) => showModalBottomSheet<Choice>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Brand.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (_) => _PickerSheet(
    title: title,
    initial: items,
    onSearch: onSearch,
    selected: selected,
  ),
);

/// Opens a searchable multi-select sheet; returns the chosen ids, or null if dismissed.
Future<Set<String>?> showMultiChoiceSheet(
  BuildContext context, {
  required String title,
  required List<Choice> items,
  required Set<String> selected,
}) => showModalBottomSheet<Set<String>>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Brand.card,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (_) =>
      _MultiPickerSheet(title: title, items: items, selected: selected),
);

/// Compact country-code selector that opens the searchable sheet.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.value, required this.onChanged});

  static const codes = ['+91', '+1', '+44', '+971', '+61', '+65'];

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final shown = codes.contains(value) ? value : '+91';
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () async {
        final picked = await showChoiceSheet(
          context,
          title: 'Country code'.tr,
          items: [for (final c in codes) Choice(c, c)],
          selected: shown,
        );
        if (picked != null) onChanged(picked.id);
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.fromLTRB(14, 16, 0, 16),
          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, size: 20),
          suffixIconConstraints: BoxConstraints(minWidth: 30, minHeight: 30),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(shown, maxLines: 1, style: TextStyle(color: Brand.ink)),
        ),
      ),
    );
  }
}

class _MultiPickerSheet extends StatefulWidget {
  const _MultiPickerSheet({
    required this.title,
    required this.items,
    required this.selected,
  });

  final String title;
  final List<Choice> items;
  final Set<String> selected;

  @override
  State<_MultiPickerSheet> createState() => _MultiPickerSheetState();
}

class _MultiPickerSheetState extends State<_MultiPickerSheet> {
  late final Set<String> _picked = {...widget.selected};
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final shown = widget.items
        .where((c) => _filter.isEmpty || c.name.toLowerCase().contains(_filter))
        .toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            SheetHeader(
              icon: Icons.list_alt_rounded,
              title: 'Select ${widget.title}',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                onChanged: (t) => setState(() => _filter = t.toLowerCase()),
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search'.tr,
                ),
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text('No results'.tr))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) => CheckboxListTile(
                        activeColor: Brand.violet,
                        value: _picked.contains(shown[i].id),
                        title: Text(shown[i].name),
                        onChanged: (v) => setState(() {
                          v == true
                              ? _picked.add(shown[i].id)
                              : _picked.remove(shown[i].id);
                        }),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: GradientButton(
                  label: _picked.isEmpty ? 'Done' : 'Done (${_picked.length})',
                  icon: Icons.check_rounded,
                  onPressed: () => Navigator.pop(context, _picked),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({
    required this.title,
    required this.initial,
    this.onSearch,
    this.selected,
  });

  final String title;
  final String? selected;
  final List<Choice> initial;
  final Future<List<Choice>> Function(String text)? onSearch;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  late List<Choice> _items = widget.initial;
  String _filter = '';
  Timer? _debounce;
  bool _busy = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String text) {
    if (widget.onSearch == null) {
      setState(() => _filter = text.toLowerCase());
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      setState(() => _busy = true);
      try {
        final found = await widget.onSearch!(text);
        if (mounted) setState(() => _items = found);
      } catch (_) {
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final shown = _items
        .where((c) => _filter.isEmpty || c.name.toLowerCase().contains(_filter))
        .toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            SheetHeader(
              icon: Icons.list_alt_rounded,
              title: 'Select ${widget.title}',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: TextField(
                onChanged: _onChanged,
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Search'.tr,
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            Expanded(
              child: shown.isEmpty
                  ? Center(child: Text('No results'.tr))
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final on = shown[i].name == widget.selected;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 22,
                          ),
                          title: Text(
                            shown[i].name,
                            style: TextStyle(
                              fontWeight: on
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: on ? Brand.violet : Brand.ink,
                            ),
                          ),
                          trailing: on
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: Brand.violet,
                                )
                              : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          tileColor: on
                              ? Brand.violet.withValues(alpha: 0.08)
                              : null,
                          onTap: () => Navigator.pop(context, shown[i]),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
