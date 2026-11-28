import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

class ImageTools {
  static const ui.Color _bg = ui.Color(0xFFF1F1F1);

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static Future<Uint8List> _png(ui.Picture pic, int w, int h) async {
    final img = await pic.toImage(w, h);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (data == null) throw StateError('No pude codificar la imagen');
    return data.buffer.asUint8List();
  }

  static Future<Uint8List> cropGarmentTile(
    Uint8List photo,
    List<int> box, {
    int outW = 640,
    int outH = 800,
    double pad = 0.04,
  }) async {
    final src = await _decode(photo);
    try {
      final w = src.width.toDouble();
      final h = src.height.toDouble();
      double n(int v) => v.clamp(0, 1000).toDouble() / 1000.0;
      var y0 = n(box[0]) * h, x0 = n(box[1]) * w, y1 = n(box[2]) * h, x1 = n(box[3]) * w;
      if (y1 < y0) {
        final t = y0;
        y0 = y1;
        y1 = t;
      }
      if (x1 < x0) {
        final t = x0;
        x0 = x1;
        x1 = t;
      }

      final mx = (x1 - x0) * pad, my = (y1 - y0) * pad;
      x0 = math.max(0, x0 - mx);
      y0 = math.max(0, y0 - my);
      x1 = math.min(w, x1 + mx);
      y1 = math.min(h, y1 + my);

      if ((x1 - x0) < w * 0.05 || (y1 - y0) < h * 0.05) {
        x0 = 0;
        y0 = 0;
        x1 = w;
        y1 = h;
      }
      final srcRect = ui.Rect.fromLTRB(x0, y0, x1, y1);
      final availW = outW * (1 - 2 * pad);
      final availH = outH * (1 - 2 * pad);
      final scale = math.min(2.0, math.min(availW / srcRect.width, availH / srcRect.height));
      final dw = srcRect.width * scale, dh = srcRect.height * scale;
      final dst = ui.Rect.fromLTWH((outW - dw) / 2, (outH - dh) / 2, dw, dh);

      final rec = ui.PictureRecorder();
      final canvas = ui.Canvas(rec);
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()), ui.Paint()..color = _bg);
      canvas.drawImageRect(src, srcRect, dst, ui.Paint()..filterQuality = ui.FilterQuality.high);
      return await _png(rec.endRecording(), outW, outH);
    } finally {
      src.dispose();
    }
  }

  static Future<Uint8List> composeBoard(List<Uint8List> images, {int w = 900, int h = 1200}) async {
    if (images.isEmpty) throw ArgumentError('No hay imágenes para el tablero');
    final n = images.length;
    final cols = n == 1 ? 1 : (n <= 4 ? 2 : 3);
    final rows = (n / cols).ceil();
    const pad = 36.0, gap = 24.0, inner = 18.0;
    final cellW = (w - 2 * pad - (cols - 1) * gap) / cols;
    final cellH = (h - 2 * pad - (rows - 1) * gap) / rows;

    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = _bg);
    final white = ui.Paint()..color = const ui.Color(0xFFFFFFFF);

    for (var i = 0; i < n; i++) {
      final row = i ~/ cols;
      final col = i % cols;
      final inRow = (row == rows - 1) ? n - row * cols : cols;
      final rowW = inRow * cellW + (inRow - 1) * gap;
      final x = (w - rowW) / 2 + col * (cellW + gap);
      final y = pad + row * (cellH + gap);
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(x, y, cellW, cellH), const ui.Radius.circular(28)),
        white,
      );
      ui.Image? img;
      try {
        img = await _decode(images[i]);
        final s = math.min((cellW - 2 * inner) / img.width, (cellH - 2 * inner) / img.height);
        final dw = img.width * s, dh = img.height * s;
        canvas.drawImageRect(
          img,
          ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          ui.Rect.fromLTWH(x + (cellW - dw) / 2, y + (cellH - dh) / 2, dw, dh),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
      } catch (_) {

      } finally {
        img?.dispose();
      }
    }
    return _png(rec.endRecording(), w, h);
  }
}
