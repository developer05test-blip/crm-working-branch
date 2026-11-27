import 'package:flutter/material.dart';

import 'theme.dart';

/// Icon + accent colour for the common three-dot menu actions.
const _kinds = <String, (IconData, Color)>{
  'Followup': (Icons.add_alarm_rounded, Color(0xFF7C5CFC)),
  'Selfie': (Icons.photo_camera_rounded, Color(0xFF0EA5E9)),
  'reopen': (Icons.restart_alt_rounded, Color(0xFF16A34A)),
  'visit': (Icons.place_rounded, Color(0xFFF59E0B)),
  'booking': (Icons.verified_rounded, Color(0xFF16A34A)),
  'edit': (Icons.edit_rounded, Color(0xFF2563EB)),
  'delete': (Icons.delete_rounded, Color(0xFFE11D48)),
  'lead': (Icons.group_add_rounded, Color(0xFF7C5CFC)),
  'print': (Icons.print_rounded, Color(0xFF0EA5E9)),
  'share': (Icons.share_rounded, Color(0xFF2563EB)),
  'locate': (Icons.map_rounded, Color(0xFF16A34A)),
  'inventory': (Icons.inventory_2_rounded, Color(0xFFF59E0B)),
  'toggle': (Icons.power_settings_new_rounded, Color(0xFFF59E0B)),
};

/// A three-dot menu entry: tinted rounded icon chip + label. The icon and colour come
/// from [value] unless given; destructive entries (delete) are tinted red.
PopupMenuEntry<String> fancyMenuItem(
  String value,
  String label, {
  IconData? icon,
  Color? color,
}) {
  final kind = _kinds[value];
  final c = color ?? kind?.$2 ?? Brand.violet;
  final danger = value == 'delete';
  return PopupMenuItem<String>(
    value: value,
    height: 46,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: c.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon ?? kind?.$1 ?? Icons.circle, size: 17, color: c),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: danger ? c : Brand.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
