import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/theme.dart';
import 'lead_card.dart';

/// Bar shown above the lead / visit list while rows are ticked (long-press a card).
/// "X" clears the selection; "Assign (N)" opens the assign sheet for all ticked ids.
/// Shows nothing when no row is selected.
class LeadSelectionBar extends ConsumerWidget {
  const LeadSelectionBar({
    super.key,
    required this.visit,
    required this.onAssigned,
    required this.selectableIds,
  });

  final bool visit;

  /// Ids of the rows of the open tab that can be ticked (for "Select all").
  final List<String> Function() selectableIds;

  /// Called after the rows were assigned, so the list can reload.
  final VoidCallback onAssigned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sel = ref.watch(leadSelectionProvider(visit));
    if (sel.isEmpty) return const SizedBox.shrink();
    void clear() => ref.read(leadSelectionProvider(visit).notifier).state = {};
    final all = selectableIds();
    final allSelected = all.isNotEmpty && all.every(sel.contains);
    void toggleAll() => ref.read(leadSelectionProvider(visit).notifier).state =
        allSelected ? <String>{} : {...sel, ...all};
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: Brand.violet,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: clear,
          ),
          Text(
            '${sel.length} selected',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          if (all.length > 1)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: toggleAll,
              icon: Icon(
                allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
                size: 18,
              ),
              label: Text(allSelected ? 'None' : 'All'),
            ),
          const SizedBox(width: 4),
          // Plain InkWell button: it must not depend on the app's (full-width) FilledButton theme.
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final done = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Brand.card,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(28),
                    ),
                  ),
                  builder: (_) => AssignSheet(ids: sel.join(','), visit: visit),
                );
                if (done == true) {
                  clear();
                  onAssigned();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.person_add_alt_1_rounded,
                      size: 18,
                      color: Brand.violet,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Assign (${sel.length})',
                      style: TextStyle(
                        color: Brand.violet,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
