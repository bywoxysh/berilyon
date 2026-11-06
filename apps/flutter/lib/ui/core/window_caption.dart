import 'package:flutter/material.dart';

import '../../data/services/window/window_service.dart';

/// Başlık çubuğunu hangi katmanın çizdiğini bildirir: ana sayfa kendi üst
/// çubuğunu başlık olarak kullanırken `true` olur, o zaman ince şerit gizlenir.
final ValueNotifier<bool> pageOwnsCaption = ValueNotifier<bool>(false);

const _hover = Color(0x24ffffff);
const _closeHover = Color(0xffe81123);

/// Küçült / büyüt / kapat düğmeleri (Windows görünümü).
class WindowControls extends StatefulWidget {
  const WindowControls({
    super.key,
    this.height = 32,
    this.buttonWidth = 46,
    this.window,
  });

  final double height, buttonWidth;
  final WindowService? window;

  @override
  State<WindowControls> createState() => _WindowControlsState();
}

class _WindowControlsState extends State<WindowControls>
    with WidgetsBindingObserver {
  late final WindowService _window = widget.window ?? WindowService();
  bool _maximized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _refresh();

  Future<void> _refresh() async {
    final value = await _window.isMaximized();
    if (mounted && value != _maximized) setState(() => _maximized = value);
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Button(
        height: widget.height,
        width: widget.buttonWidth,
        tooltip: 'Küçült',
        icon: Icons.remove_rounded,
        onTap: _window.minimize,
      ),
      _Button(
        height: widget.height,
        width: widget.buttonWidth,
        tooltip: _maximized ? 'Önceki boyut' : 'Büyüt',
        icon: _maximized
            ? Icons.filter_none_rounded
            : Icons.crop_square_rounded,
        iconSize: _maximized ? 13 : 15,
        onTap: () async {
          await _window.toggleMaximize();
          await _refresh();
        },
      ),
      _Button(
        height: widget.height,
        width: widget.buttonWidth,
        tooltip: 'Kapat',
        icon: Icons.close_rounded,
        hover: _closeHover,
        onTap: _window.close,
      ),
    ],
  );
}

class _Button extends StatefulWidget {
  const _Button({
    required this.height,
    required this.width,
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconSize = 16,
    this.hover = _hover,
  });

  final double height, width, iconSize;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final Color hover;

  @override
  State<_Button> createState() => _ButtonState();
}

class _ButtonState extends State<_Button> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _over = true),
    onExit: (_) => setState(() => _over = false),
    child: Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          width: widget.width,
          height: widget.height,
          color: _over ? widget.hover : Colors.transparent,
          alignment: Alignment.center,
          child: Icon(widget.icon, size: widget.iconSize, color: Colors.white),
        ),
      ),
    ),
  );
}

/// Üzerine basıp sürükleyince pencereyi taşır, çift tıklayınca büyütür.
class WindowDragArea extends StatelessWidget {
  const WindowDragArea({super.key, required this.child, this.window});

  final Widget child;
  final WindowService? window;

  @override
  Widget build(BuildContext context) {
    final service = window ?? WindowService();
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: (_) => service.startDrag(),
      onDoubleTap: service.toggleMaximize,
      child: child,
    );
  }
}

/// Ana sayfa dışındaki ekranlarda görünen ince başlık şeridi.
class WindowStrip extends StatelessWidget {
  const WindowStrip({super.key, this.window});

  final WindowService? window;

  @override
  Widget build(BuildContext context) => Container(
    height: 32,
    color: const Color(0xff110e24),
    child: Row(
      children: [
        Expanded(
          child: WindowDragArea(
            window: window,
            child: Row(
              children: [
                const SizedBox(width: 10),
                ClipOval(
                  child: Image.asset(
                    'assets/branding/qubecord-fox-logo.png',
                    width: 20,
                    height: 20,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const SizedBox(width: 20, height: 20),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'QubeCord',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
        WindowControls(window: window),
      ],
    ),
  );
}
