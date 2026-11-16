import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../ui/core/theme/berilyon_style.dart';

class SettingSlider extends StatelessWidget {
  const SettingSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.unit = '',
    this.decimals = 0,
  });

  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final int? divisions;
  final String unit;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final shown = value.toStringAsFixed(decimals);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: style.text,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              unit.isEmpty ? shown : '$shown $unit',
              style: TextStyle(
                fontSize: 12,
                color: style.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max).toDouble(),
          min: min,
          max: max,
          divisions: divisions,
          activeColor: style.accent,
          inactiveColor: style.border,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class SettingDropdown<T> extends StatelessWidget {
  const SettingDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: style.text2,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: style.panelAlt,
            border: Border.all(color: style.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            borderRadius: BorderRadius.circular(12),
            dropdownColor: style.panelAlt,
            style: TextStyle(color: style.text, fontSize: 13),
            icon: Icon(Icons.arrow_drop_down, color: style.text2),
            items: [
              for (final entry in options.entries)
                DropdownMenuItem<T>(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ],
    );
  }
}

class SettingCheck extends StatelessWidget {
  const SettingCheck({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: 13, color: style.text),
              ),
            ),
            Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              activeColor: style.accent,
              side: BorderSide(color: style.text2),
            ),
          ],
        ),
      ),
    );
  }
}

class SettingSection extends StatelessWidget {
  const SettingSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: style.text,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: TextStyle(fontSize: 12, color: style.text2)),
        ],
        const SizedBox(height: 14),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          children[i],
        ],
      ],
    );
  }
}

class ColorSettingTile extends StatelessWidget {
  const ColorSettingTile({
    super.key,
    required this.label,
    required this.color,
    required this.onChanged,
  });

  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  void _showPicker(BuildContext context) {
    final box = context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    const margin = 8.0, gap = 4.0;
    var left = origin.dx;
    if (left + _ColorPopup.width > screen.width - margin) {
      left = screen.width - margin - _ColorPopup.width;
    }
    if (left < margin) left = margin;
    var top = origin.dy + box.size.height + gap;
    if (top + _ColorPopup.height > screen.height - margin) {
      top = origin.dy - gap - _ColorPopup.height;
      if (top < margin) top = margin;
    }
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: _ColorPopup(initial: color, onChanged: onChanged),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return InkWell(
      onTap: () => _showPicker(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: style.panelAlt,
          border: Border.all(color: style.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: style.text),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small anchored colour picker: saturation/value square, hue bar and RGB
/// boxes. Every change is applied immediately.
class _ColorPopup extends StatefulWidget {
  const _ColorPopup({required this.initial, required this.onChanged});

  static const width = 236.0;
  static const height = 258.0;

  final Color initial;
  final ValueChanged<Color> onChanged;

  @override
  State<_ColorPopup> createState() => _ColorPopupState();
}

class _ColorPopupState extends State<_ColorPopup> {
  static const _squareHeight = 150.0;
  late double _hue, _saturation, _value;
  final _controllers = List.generate(3, (_) => TextEditingController());
  final _focus = List.generate(3, (_) => FocusNode());

  Color get _color => HSVColor.fromAHSV(1, _hue, _saturation, _value).toColor();

  @override
  void initState() {
    super.initState();
    final hsv = HSVColor.fromColor(widget.initial);
    _hue = hsv.hue;
    _saturation = hsv.saturation;
    _value = hsv.value;
    _syncBoxes();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  List<int> get _rgb {
    final c = _color;
    return [c.r, c.g, c.b].map((v) => (v * 255).round()).toList();
  }

  void _syncBoxes() {
    final rgb = _rgb;
    for (var i = 0; i < 3; i++) {
      if (!_focus[i].hasFocus) _controllers[i].text = '${rgb[i]}';
    }
  }

  void _changed(VoidCallback update) {
    setState(update);
    _syncBoxes();
    widget.onChanged(_color);
  }

  void _pickSquare(Offset p, double width) => _changed(() {
    _saturation = (p.dx / width).clamp(0.0, 1.0);
    _value = 1 - (p.dy / _squareHeight).clamp(0.0, 1.0);
  });

  void _pickHue(double dx, double width) =>
      _changed(() => _hue = (dx / width).clamp(0.0, 1.0) * 360);

  void _typed(int channel, String text) {
    final parsed = int.tryParse(text);
    if (parsed == null) return;
    final rgb = _rgb..[channel] = parsed.clamp(0, 255);
    final hsv = HSVColor.fromColor(Color.fromARGB(255, rgb[0], rgb[1], rgb[2]));
    _changed(() {
      _hue = hsv.hue;
      _saturation = hsv.saturation;
      _value = hsv.value;
    });
  }

  Widget _handle(Color fill, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: fill,
      border: Border.all(color: Colors.white, width: 2),
    ),
  );

  Widget _square() => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      return GestureDetector(
        onPanStart: (d) => _pickSquare(d.localPosition, width),
        onPanUpdate: (d) => _pickSquare(d.localPosition, width),
        onTapDown: (d) => _pickSquare(d.localPosition, width),
        child: SizedBox(
          width: width,
          height: _squareHeight,
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white,
                        HSVColor.fromAHSV(1, _hue, 1, 1).toColor(),
                      ],
                    ),
                  ),
                ),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Colors.black],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _saturation * width - 7,
                top: (1 - _value) * _squareHeight - 7,
                child: _handle(_color, 14),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _hueRow() => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _color,
            border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth;
              return GestureDetector(
                onPanStart: (d) => _pickHue(d.localPosition.dx, width),
                onPanUpdate: (d) => _pickHue(d.localPosition.dx, width),
                onTapDown: (d) => _pickHue(d.localPosition.dx, width),
                child: SizedBox(
                  height: 16,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.centerLeft,
                    children: [
                      Positioned.fill(
                        top: 2,
                        bottom: 2,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient: LinearGradient(
                              colors: [
                                for (var i = 0; i <= 6; i++)
                                  HSVColor.fromAHSV(
                                    1,
                                    i * 60.0,
                                    1,
                                    1,
                                  ).toColor(),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: _hue / 360 * width - 8,
                        child: _handle(
                          HSVColor.fromAHSV(1, _hue, 1, 1).toColor(),
                          16,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );

  Widget _rgbRow(BerilyonStyle style) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              children: [
                TextField(
                  controller: _controllers[i],
                  focusNode: _focus[i],
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 3,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    counterText: '',
                    isDense: true,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.35),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                      borderSide: const BorderSide(color: Colors.white),
                    ),
                  ),
                  onChanged: (t) => _typed(i, t),
                ),
                const SizedBox(height: 2),
                Text(
                  'RGB'[i],
                  style: TextStyle(fontSize: 11, color: style.text2),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      color: const Color(0xff3a3a3a),
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: _ColorPopup.width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [_square(), _hueRow(), _rgbRow(BerilyonStyle.of(context))],
        ),
      ),
    );
  }
}
