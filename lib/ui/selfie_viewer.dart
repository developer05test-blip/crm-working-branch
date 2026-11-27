import 'package:flutter/material.dart';

import '../core/l10n.dart';

/// Opens [url] full screen. See [showSelfieViewerImage].
Future<void> showSelfieViewer(BuildContext context, String url) =>
    showSelfieViewerImage(context, NetworkImage(url));

/// Full-screen picture viewer with pinch zoom, 90° rotate, and three frames:
/// Full (the whole picture), Square and Circle (centre crop).
Future<void> showSelfieViewerImage(BuildContext context, ImageProvider image) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _SelfieViewer(image: image),
      ),
    );

enum _Frame { full, square, circle }

class _SelfieViewer extends StatefulWidget {
  const _SelfieViewer({required this.image});
  final ImageProvider image;

  @override
  State<_SelfieViewer> createState() => _SelfieViewerState();
}

class _SelfieViewerState extends State<_SelfieViewer> {
  int _turns = 0; // quarter turns
  _Frame _frame = _Frame.full;

  Widget _picture(double side) {
    final broken = const Center(
      child: Icon(Icons.broken_image_rounded, color: Colors.white54, size: 56),
    );
    Widget img(BoxFit fit) => Image(
      image: widget.image,
      fit: fit,
      errorBuilder: (_, _, _) => broken,
    );
    switch (_frame) {
      case _Frame.full:
        return img(BoxFit.contain);
      case _Frame.square:
        return SizedBox(width: side, height: side, child: img(BoxFit.cover));
      case _Frame.circle:
        return ClipOval(
          child: SizedBox(width: side, height: side, child: img(BoxFit.cover)),
        );
    }
  }

  Widget _chip(_Frame f, String label, IconData icon) {
    final on = _frame == f;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        selected: on,
        showCheckmark: false,
        avatar: Icon(icon, size: 18, color: on ? Colors.black : Colors.white70),
        label: Text(label),
        labelStyle: TextStyle(color: on ? Colors.black : Colors.white70),
        backgroundColor: Colors.white12,
        selectedColor: Colors.white,
        side: BorderSide.none,
        onSelected: (_) => setState(() => _frame = f),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final side = MediaQuery.of(context).size.shortestSide - 32;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Selfie'.tr),
        actions: [
          IconButton(
            tooltip: 'Rotate'.tr,
            icon: const Icon(Icons.rotate_right_rounded),
            onPressed: () => setState(() => _turns = (_turns + 1) % 4),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: RotatedBox(quarterTurns: _turns, child: _picture(side)),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _chip(_Frame.full, 'Full'.tr, Icons.fit_screen_rounded),
                  _chip(_Frame.square, 'Square'.tr, Icons.crop_square_rounded),
                  _chip(_Frame.circle, 'Circle'.tr, Icons.circle_outlined),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: ActionChip(
                      avatar: const Icon(
                        Icons.rotate_right_rounded,
                        size: 18,
                        color: Colors.white70,
                      ),
                      label: Text('Rotate'.tr),
                      labelStyle: const TextStyle(color: Colors.white70),
                      backgroundColor: Colors.white12,
                      side: BorderSide.none,
                      onPressed: () =>
                          setState(() => _turns = (_turns + 1) % 4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
