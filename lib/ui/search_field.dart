import 'package:flutter/material.dart';

/// Compact decoration (about 36 px high) for the search box on list screens.
InputDecoration compactSearchDecoration(String hint) => InputDecoration(
  isDense: true,
  hintText: hint,
  hintStyle: const TextStyle(fontSize: 13),
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  prefixIcon: const Icon(Icons.search_rounded, size: 19),
  prefixIconConstraints: const BoxConstraints(minWidth: 38, minHeight: 34),
);

/// Text style that goes with [compactSearchDecoration].
const compactSearchTextStyle = TextStyle(fontSize: 13.5);
