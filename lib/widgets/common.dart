import 'package:flutter/material.dart';
import '../services/shop_service.dart';
import '../theme.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? color;
  final double radius;
  const AppCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.radius = 18,
  });
  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    return Material(
      color: color ?? C.card,
      borderRadius: br,
      child: InkWell(
        onTap: onTap,
        borderRadius: br,
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: br,
            border: Border.all(color: C.line),
          ),
          child: child,
        ),
      ),
    );
  }
}

class WhiteButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final Widget? icon;
  final bool loading;
  const WhiteButton(this.label, this.onTap, {this.icon, this.loading = false});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFEDEDED),
          foregroundColor: Colors.black,
          disabledBackgroundColor: const Color(0xFF9A9A9A),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        child: loading
            ? const SizedBox(
                width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[icon!, const SizedBox(width: 10)],
                Text(label),
              ]),
      ),
    );
  }
}

class DarkButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  const DarkButton(this.label, this.onTap, {this.icon, this.height = 50});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: C.card2,
          foregroundColor: C.ink,
          elevation: 0,
          side: const BorderSide(color: C.line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 10)],
          Text(label),
        ]),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  final String title;
  final bool back;
  final Widget? trailing;
  final Widget? titleIcon;
  const TopBar(this.title, {this.back = true, this.trailing, this.titleIcon});
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(alignment: Alignment.center, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          if (titleIcon != null) ...[titleIcon!, const SizedBox(width: 8)],
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ]),
        if (back)
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: const Icon(Icons.chevron_left_rounded, size: 30),
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
        if (trailing != null) Align(alignment: Alignment.centerRight, child: trailing),
      ]),
    );
  }
}

class Avatar extends StatelessWidget {
  final String name;
  final String? photo;
  final double size;
  final Object? frame; // do'kondagi ramka id'si (yoki null)
  const Avatar(this.name, {this.photo, this.size = 44, this.frame});

  Widget _base(double s, {bool border = true}) {
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    return Container(
      width: s,
      height: s,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: border ? Border.all(color: Colors.white24, width: 1.5) : null,
        gradient: const LinearGradient(
          colors: [Color(0xFF3A3A40), Color(0xFF17171A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        image: (photo != null && photo!.isNotEmpty)
            ? DecorationImage(image: NetworkImage(photo!), fit: BoxFit.cover)
            : null,
      ),
      alignment: Alignment.center,
      child: (photo != null && photo!.isNotEmpty)
          ? null
          : Text(letter, style: TextStyle(fontSize: s * .42, fontWeight: FontWeight.w800)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = ShopService.of('frame', frame);
    if (f == null) return _base(size);
    final ring = (size * .07).clamp(2.0, 5.0);
    final c1 = f.c1!, c2 = f.c2 ?? f.c1!;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(colors: [c1, c2, c1]),
      ),
      child: Container(
        padding: EdgeInsets.all(ring * .6),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: C.bg),
        child: _base(size - ring * 3.2, border: false),
      ),
    );
  }
}

class Crown extends StatelessWidget {
  final double size;
  final Color color;
  const Crown({this.size = 48, this.color = C.ink});
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.workspace_premium_rounded, size: size, color: color);
}

/// Vaqt tanlash: 0 = vaqtsiz, qolganlari millisekundda.
const kTimeOptions = [0, 180000, 300000, 600000];

class TimeChips extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const TimeChips({required this.value, required this.onChanged});
  static String label(int ms) => ms == 0 ? 'Vaqtsiz' : '${ms ~/ 60000} daq';
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (int i = 0; i < kTimeOptions.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () => onChanged(kTimeOptions[i]),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: value == kTimeOptions[i] ? C.ink : C.card2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: C.line),
              ),
              child: Text(label(kTimeOptions[i]),
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: value == kTimeOptions[i] ? Colors.black : C.ink)),
            ),
          ),
        ),
      ],
    ]);
  }
}
