// Run with flutter test tool/render_icons.dart to refresh platform branding.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:field_journal/core/theme.dart';
import 'package:field_journal/core/widgets/artwork.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Render app artwork', () async {
    Future<void> render(
      String path,
      int size,
      CustomPainter painter, {
      double scale = .77,
    }) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(paper, BlendMode.src);
      final margin = size * (1 - scale) / 2;
      canvas.translate(margin, margin);
      painter.paint(canvas, Size.square(size * scale));
      final picture = recorder.endRecording();
      final image = await picture.toImage(size, size);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(path).create(recursive: true);
      await File(path).writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }

    for (final (suffix, dimension) in [
      ('mdpi', 48),
      ('hdpi', 72),
      ('xhdpi', 96),
      ('xxhdpi', 144),
      ('xxxhdpi', 192),
    ]) {
      await render(
        'android/app/src/main/res/mipmap-$suffix/ic_launcher.png',
        dimension,
        const Mark(),
      );
    }
    for (final dimension in [192, 512]) {
      await render('web/icons/Icon-$dimension.png', dimension, const Mark());
      await render(
        'web/icons/Icon-maskable-$dimension.png',
        dimension,
        const Mark(),
        scale: .68,
      );
    }
    await render('web/favicon.png', 48, const Mark(), scale: .96);
    await render('assets/shopfront.png', 480, const StoreArt(1), scale: 1);
  });
}
