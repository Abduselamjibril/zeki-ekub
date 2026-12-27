import 'package:flutter/material.dart';

class ZekiLogo extends StatelessWidget {
  const ZekiLogo({super.key, this.size = 76});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF148763), Color(0xFF0A523B)],
        ),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.24),
          width: (size * 0.03).clamp(1.0, 2.5),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF084C36).withValues(alpha: 0.35),
            blurRadius: size * 0.22,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _WalletZPainter(),
      ),
    );
  }
}

class _WalletZPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Gold card / inner slip peeking above the wallet
    final cardPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF8CB5C), Color(0xFFE59E1A)],
      ).createShader(Rect.fromLTWH(w * 0.22, h * 0.16, w * 0.56, h * 0.28));

    final cardPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.22, h * 0.18, w * 0.52, h * 0.22),
          Radius.circular(w * 0.07),
        ),
      );
    canvas.drawPath(cardPath, cardPaint);

    // Subtle shadow under wallet body
    final shadowPaint = Paint()
      ..color = const Color(0xFF042B1E).withValues(alpha: 0.28)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03);
    final walletRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.17, h * 0.28, w * 0.65, h * 0.52),
      Radius.circular(w * 0.12),
    );
    canvas.drawRRect(walletRect.shift(Offset(0, h * 0.025)), shadowPaint);

    // Crisp filled white wallet body
    final walletPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawRRect(walletRect, walletPaint);

    // Bold emerald 'Z' inside the wallet
    final zPaint = Paint()
      ..color = const Color(0xFF0A5C42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.088
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final zPath = Path()
      ..moveTo(w * 0.30, h * 0.42)
      ..lineTo(w * 0.54, h * 0.42)
      ..lineTo(w * 0.30, h * 0.66)
      ..lineTo(w * 0.54, h * 0.66);
    canvas.drawPath(zPath, zPaint);

    // Gold clasp tab on the right side
    final claspRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.63, h * 0.46, w * 0.22, h * 0.16),
      Radius.circular(w * 0.08),
    );
    final claspPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF8CB5C), Color(0xFFE09612)],
      ).createShader(claspRect.outerRect);
    canvas.drawRRect(claspRect, claspPaint);

    // Snap dot on clasp
    final dotPaint = Paint()
      ..color = const Color(0xFF0A5C42)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(w * 0.71, h * 0.54), w * 0.032, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
