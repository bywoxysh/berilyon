import 'package:flutter/material.dart';

import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/data_image.dart';

const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

/// Katılım tarihini "12 Eki 2024" biçiminde yazar.
String formatProfileDate(DateTime d) {
  final local = d.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

const _cardTop = Color(0xff1c1349);
const _cardMid = Color(0xff22145e);
const _cardBottom = Color(0xff160d42);
const _cyan = Color(0xff22d3ee);
const _violet = Color(0xff8b5cf6);
const _pink = Color(0xffd946ef);
const _blue = Color(0xff3b82f6);
const _online = Color(0xff22c55e);

/// Yeni profil kartı: cam görünümlü, üstte banner, solda banner'a binen yuvarlak
/// avatar (çevrimiçi noktasıyla), yanında isim hapı; altında [children].
///
/// Düzenleme işlevleri verilirse (kendi profilin) banner'ın sağ üstünde kalem
/// düğmesi ve avatara basınca "değiştir / kaldır" menüsü çıkar.
class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.person,
    this.online = false,
    this.onClose,
    this.onEditBanner,
    this.onRemoveBanner,
    this.onEditAvatar,
    this.onRemoveAvatar,
    this.nameController,
    this.glow = true,
    this.children = const [],
  });

  final Person person;
  final bool online;
  final VoidCallback? onClose;
  final VoidCallback? onEditBanner, onRemoveBanner;
  final VoidCallback? onEditAvatar, onRemoveAvatar;

  /// Verilirse isim hapı doğrudan yazılabilir (kendi profilin).
  final TextEditingController? nameController;

  /// Kartın dışındaki renkli ışıma. Kaydırılan bir alanın içinde (Ayarlar)
  /// kenarda kesilip köşelerde bozuk görünmesin diye orada kapatılır.
  final bool glow;
  final List<Widget> children;

  static const bannerHeight = 150.0;
  static const avatarSize = 128.0;

  @override
  Widget build(BuildContext context) {
    final bannerBytes = decodeDataImage(person.banner);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        boxShadow: !glow
            ? const []
            : [
                BoxShadow(
                  color: _violet.withValues(alpha: 0.4),
                  blurRadius: 60,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: _blue.withValues(alpha: 0.28),
                  blurRadius: 80,
                  offset: const Offset(-24, 30),
                ),
                BoxShadow(
                  color: _pink.withValues(alpha: 0.3),
                  blurRadius: 80,
                  offset: const Offset(28, 30),
                ),
              ],
      ),
      child: Container(
        padding: const EdgeInsets.all(1.6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: 0.9),
              _violet.withValues(alpha: 0.75),
              _blue.withValues(alpha: 0.35),
              _cyan.withValues(alpha: 0.9),
              _pink.withValues(alpha: 0.95),
            ],
            stops: const [0, 0.28, 0.55, 0.8, 1],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(38.4),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_cardTop, _cardMid, _cardBottom],
                stops: [0, 0.55, 1],
              ),
            ),
            child: Stack(
              children: [
                // Alt kısımda parlayan mavi / camgöbeği / pembe geçişler.
                const Positioned.fill(
                  child: IgnorePointer(child: _AuroraBackground()),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(context, bannerBytes),
                    if (children.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      )
                    else
                      const SizedBox(height: 14),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, List<int>? bannerBytes) {
    final editable = onEditAvatar != null;
    return SizedBox(
      height: bannerHeight + avatarSize / 2 + 26,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: bannerHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (bannerBytes != null)
                  BoundedMemoryImage(
                    bytes: decodeDataImage(person.banner)!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    playback: GifPlayback.always,
                    fallback: const _DefaultBanner(),
                  )
                else
                  const _DefaultBanner(),
                // Banner'ın alt kenarında ince ışıklı çizgi.
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ColoredBox(
                    color: Colors.white.withValues(alpha: 0.28),
                    child: const SizedBox(width: double.infinity, height: 1.5),
                  ),
                ),
                if (onClose != null)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _RoundButton(
                        icon: Icons.close,
                        tooltip: 'Kapat',
                        onPressed: onClose!,
                      ),
                    ),
                  ),
                if (onEditBanner != null)
                  Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: _EditMenu(
                        tooltip: 'Banner’ı düzenle',
                        changeLabel: 'Banner’ı değiştir',
                        removeLabel: 'Banner’ı kaldır',
                        onChange: onEditBanner!,
                        onRemove: bannerBytes != null ? onRemoveBanner : null,
                        child: const _RoundButton(
                          icon: Icons.edit,
                          tooltip: 'Banner’ı düzenle',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Banner'a binen avatar + çevrimiçi noktası.
          Positioned(
            left: 22,
            top: bannerHeight - avatarSize / 2,
            child: _EditMenu(
              tooltip: 'Fotoğrafı düzenle',
              changeLabel: 'Fotoğrafı değiştir',
              removeLabel: 'Fotoğrafı kaldır',
              onChange: onEditAvatar,
              onRemove: person.avatar != null ? onRemoveAvatar : null,
              child: _AvatarWithDot(
                person: person,
                online: online,
                editable: editable,
              ),
            ),
          ),
          // İsim hapı: avatarın sağında, bannerın altında.
          Positioned(
            left: 22 + avatarSize + 18,
            right: 20,
            top: bannerHeight + 20,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _NamePill(name: person.name, controller: nameController),
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner seçilmemişken görünen varsayılan banner: solda mor parlama, ortada
/// kenarı ışıklı koyu bir yay, içinde camgöbeği ışık ve sağ altta pembe-beyaz
/// parlayan büyük bir yay.
class _DefaultBanner extends StatelessWidget {
  const _DefaultBanner();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _DefaultBannerPainter(), size: Size.infinite);
}

class _DefaultBannerPainter extends CustomPainter {
  const _DefaultBannerPainter();

  static void _glow(Canvas canvas, Offset c, double r, Color color, double a) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: a),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  static Paint _rim(Color color, double width, double blur) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color
    ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);

    // Zemin: soldan sağa mordan koyu lacivert-indigoya.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xff8b2cf5),
            Color(0xff4b2bd8),
            Color(0xff1d1366),
            Color(0xff150e4f),
          ],
          stops: [0, 0.3, 0.62, 1],
        ).createShader(rect),
    );
    _glow(
      canvas,
      Offset(w * 0.04, h * 0.75),
      w * 0.5,
      const Color(0xffc15cff),
      0.8,
    );

    // Büyük koyu yay: kenarı ışıklı, içi derin lacivert.
    final c1 = Offset(w * 0.72, -h * 0.3);
    final r1 = w * 0.5;
    canvas.drawCircle(
      c1,
      r1,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xff0c0830), Color(0xff1b1262)],
          stops: [0.45, 1],
        ).createShader(Rect.fromCircle(center: c1, radius: r1)),
    );
    canvas.drawCircle(
      c1,
      r1,
      _rim(const Color(0xffd08cff).withValues(alpha: 0.5), 12, 9),
    );
    canvas.drawCircle(
      c1,
      r1,
      _rim(Colors.white.withValues(alpha: 0.55), 1.5, 0),
    );
    // Yayın içinde alttan camgöbeği / mavi ışık.
    _glow(
      canvas,
      Offset(w * 0.5, h * 0.8),
      w * 0.22,
      const Color(0xff22d3ee),
      0.75,
    );
    _glow(
      canvas,
      Offset(w * 0.56, h * 0.7),
      w * 0.3,
      const Color(0xff3b82f6),
      0.4,
    );

    // Sağ alttaki büyük parlak yay: içi pembe-eflatun, kenarı beyaz-pembe.
    final c2 = Offset(w * 1.04, h * 1.55);
    final r2 = w * 0.42;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c2, radius: r2)));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.1, -0.95),
          radius: 0.95,
          colors: [Color(0xffff7ae0), Color(0xffc026d3), Color(0xff6d28d9)],
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: c2, radius: r2)),
    );
    canvas.restore();
    canvas.drawCircle(
      c2,
      r2,
      _rim(const Color(0xffff8ce8).withValues(alpha: 0.7), 14, 10),
    );
    canvas.drawCircle(
      c2,
      r2,
      _rim(Colors.white.withValues(alpha: 0.85), 1.6, 0),
    );
    _glow(
      canvas,
      Offset(w * 0.97, h * 0.92),
      w * 0.16,
      const Color(0xff22d3ee),
      0.7,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Kartın alt kısmındaki renkli aurora: mavi, camgöbeği ve pembe parlamalar ile
/// çapraz bir ışık şeridi.
class _AuroraBackground extends StatelessWidget {
  const _AuroraBackground();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.9, 1.05),
            radius: 0.85,
            colors: [_blue.withValues(alpha: 0.5), _blue.withValues(alpha: 0)],
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.05, 1.12),
            radius: 0.6,
            colors: [_cyan.withValues(alpha: 0.5), _cyan.withValues(alpha: 0)],
          ),
        ),
      ),
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1.0, 0.7),
            radius: 0.95,
            colors: [_pink.withValues(alpha: 0.55), _pink.withValues(alpha: 0)],
          ),
        ),
      ),
      const CustomPaint(painter: _AuroraStreakPainter()),
    ],
  );
}

class _AuroraStreakPainter extends CustomPainter {
  const _AuroraStreakPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final streak = Path()
      ..moveTo(w * 0.1, h * 0.99)
      ..quadraticBezierTo(w * 0.5, h * 0.9, w * 0.97, h * 0.8);
    final shader = LinearGradient(
      colors: [
        _blue.withValues(alpha: 0),
        _cyan.withValues(alpha: 0.85),
        _pink.withValues(alpha: 0.9),
        _pink.withValues(alpha: 0),
      ],
      stops: const [0, 0.35, 0.7, 1],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(
      streak,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawPath(
      streak,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _AvatarWithDot extends StatelessWidget {
  const _AvatarWithDot({
    required this.person,
    required this.online,
    required this.editable,
  });

  final Person person;
  final bool online, editable;

  @override
  Widget build(BuildContext context) {
    const size = ProfileCard.avatarSize;
    return MouseRegion(
      cursor: editable ? SystemMouseCursors.click : MouseCursor.defer,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cardTop,
              border: Border.all(color: _violet, width: 3),
              boxShadow: [
                BoxShadow(
                  color: _violet.withValues(alpha: 0.5),
                  blurRadius: 22,
                ),
              ],
            ),
            child: ClipOval(
              child: Avatar(
                person: person,
                size: size - 14,
                playback: GifPlayback.always,
              ),
            ),
          ),
          if (online)
            Positioned(
              right: 4,
              bottom: 8,
              child: Container(
                key: const ValueKey('profile-online-dot'),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: _online,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardTop, width: 4),
                ),
              ),
            ),
          if (editable)
            Positioned(
              right: 0,
              top: 4,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: _violet,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardTop, width: 2),
                ),
                child: const Icon(
                  Icons.camera_alt_outlined,
                  size: 14,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NamePill extends StatelessWidget {
  const _NamePill({required this.name, this.controller});

  final String name;
  final TextEditingController? controller;

  static const _style = TextStyle(
    color: Colors.white,
    fontSize: 26,
    fontWeight: FontWeight.w800,
    fontStyle: FontStyle.italic,
    letterSpacing: -0.3,
  );

  @override
  Widget build(BuildContext context) {
    final editable = controller;
    return Container(
      padding: const EdgeInsets.all(1.4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.5),
            _violet.withValues(alpha: 0.6),
            _pink.withValues(alpha: 0.5),
          ],
        ),
        boxShadow: [
          BoxShadow(color: _violet.withValues(alpha: 0.35), blurRadius: 18),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28.6),
          color: const Color(0xff241a5c),
        ),
        child: editable == null
            ? Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _style,
              )
            : SizedBox(
                width: 250,
                child: TextField(
                  controller: editable,
                  maxLength: 60,
                  maxLines: 1,
                  style: _style,
                  cursorColor: Colors.white,
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    counterText: '',
                    hintText: 'Görünen ad',
                    hintStyle: TextStyle(
                      color: Colors.white38,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Material(
      color: const Color(0xff1c1349).withValues(alpha: 0.78),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 46,
          child: Icon(icon, color: Colors.white, size: 21),
        ),
      ),
    ),
  );
}

/// Basınca "değiştir / kaldır" menüsü açan sarmalayıcı.
class _EditMenu extends StatelessWidget {
  const _EditMenu({
    required this.tooltip,
    required this.changeLabel,
    required this.removeLabel,
    required this.onChange,
    required this.onRemove,
    required this.child,
  });

  final String tooltip, changeLabel, removeLabel;
  final VoidCallback? onChange, onRemove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final change = onChange;
    if (change == null) return child;
    return PopupMenuButton<String>(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      color: const Color(0xff1c1349),
      onSelected: (v) => v == 'remove' ? onRemove?.call() : change(),
      itemBuilder: (_) => [
        PopupMenuItem(value: 'change', child: Text(changeLabel)),
        if (onRemove != null)
          PopupMenuItem(value: 'remove', child: Text(removeLabel)),
      ],
      child: child,
    );
  }
}

/// Cam görünümlü bölüm kutusu ("Hakkımda" vb.).
class ProfilePanel extends StatelessWidget {
  const ProfilePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(1.2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(25),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.38),
          _violet.withValues(alpha: 0.35),
          _blue.withValues(alpha: 0.5),
          _pink.withValues(alpha: 0.6),
        ],
        stops: const [0, 0.35, 0.7, 1],
      ),
    ),
    child: Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23.8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.1),
            _violet.withValues(alpha: 0.26),
            _blue.withValues(alpha: 0.3),
            _pink.withValues(alpha: 0.32),
          ],
          stops: const [0, 0.35, 0.72, 1],
        ),
      ),
      child: child,
    ),
  );
}

/// "Hakkımda" kutusu: simge, başlık, metin ve isteğe bağlı kalem düğmesi.
class ProfileInfoPanel extends StatelessWidget {
  const ProfileInfoPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.onEdit,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => ProfilePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 22, color: const Color(0xffc4b5fd)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: '$title düzenle',
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
                icon: const Icon(Icons.edit, size: 18, color: Colors.white),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Padding(padding: const EdgeInsets.only(left: 34), child: child),
      ],
    ),
  );
}

/// Küçük bilgi kutusu: simge, etiket ve değer ("Kullanıcı ID", "Katılım Tarihi").
class ProfileStatTile extends StatelessWidget {
  const ProfileStatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
    this.tapTooltip,
  });

  final IconData icon;
  final String label, value;
  final VoidCallback? onTap;
  final String? tapTooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tapTooltip ?? '',
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: ProfilePanel(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 30, color: const Color(0xffa78bfa)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

InputDecoration _bare(String hint) => InputDecoration(
  isDense: true,
  filled: false,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  contentPadding: EdgeInsets.zero,
  counterText: '',
  hintText: hint,
  hintStyle: const TextStyle(color: Colors.white38, fontSize: 15),
);

/// "Hakkımda" gibi yazılabilir kutu: kalem simgesine basınca yazma alanına
/// odaklanır.
class ProfileTextPanel extends StatefulWidget {
  const ProfileTextPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.controller,
    this.hint = '',
    this.maxLength = 500,
  });

  final String title, hint;
  final IconData icon;
  final TextEditingController controller;
  final int maxLength;

  @override
  State<ProfileTextPanel> createState() => _ProfileTextPanelState();
}

class _ProfileTextPanelState extends State<ProfileTextPanel> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ProfileInfoPanel(
    title: widget.title,
    icon: widget.icon,
    onEdit: _focus.requestFocus,
    child: TextField(
      controller: widget.controller,
      focusNode: _focus,
      minLines: 2,
      maxLines: 6,
      maxLength: widget.maxLength,
      cursorColor: Colors.white,
      style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
      decoration: _bare(widget.hint),
    ),
  );
}

/// Etiket kutusu: kullanıcı adı + "#" + 4 haneli numara (yazılabilir).
class ProfileTagPanel extends StatelessWidget {
  const ProfileTagPanel({
    super.key,
    required this.username,
    required this.discriminator,
    this.hint,
  });

  final TextEditingController username, discriminator;
  final String? hint;

  @override
  Widget build(BuildContext context) => ProfilePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.alternate_email, size: 22, color: Color(0xffc4b5fd)),
            SizedBox(width: 12),
            Text(
              'Etiket',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(left: 34),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: username,
                  maxLength: 32,
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: _bare('Kullanıcı adı'),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '#',
                  style: TextStyle(
                    color: Color(0xffa78bfa),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SizedBox(
                width: 64,
                child: TextField(
                  controller: discriminator,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: _bare('0000'),
                ),
              ),
            ],
          ),
        ),
        if (hint != null) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Text(
              hint!,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
