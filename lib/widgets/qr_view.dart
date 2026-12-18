import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

import '../theme/app_theme.dart';

class QrView extends StatelessWidget {
  const QrView({
    super.key,
    required this.data,
    this.size = 168,
    this.color = AppColors.ink,
  });

  final String data;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final image = QrImage(
      QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: CustomPaint(painter: _QrPainter(image, color)),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image, this.color);

  final QrImage image;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const quiet = 4;
    final total = image.moduleCount + quiet * 2;
    final module = size.width / total;
    final paint = Paint()..color = color;
    for (var row = 0; row < image.moduleCount; row++) {
      for (var col = 0; col < image.moduleCount; col++) {
        if (!image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            (col + quiet) * module,
            (row + quiet) * module,
            module + 0.5,
            module + 0.5,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.color != color;
}
