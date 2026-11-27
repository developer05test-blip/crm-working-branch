import 'package:flutter/material.dart';

import '../../ui/theme.dart';

class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: Brand.heroGradient,
              borderRadius: BorderRadius.circular(28),
            ),
            child: const Icon(
              Icons.construction_rounded,
              color: Colors.white,
              size: 48,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '$title is coming soon',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Brand.ink,
            ),
          ),
        ],
      ),
    ),
  );
}
