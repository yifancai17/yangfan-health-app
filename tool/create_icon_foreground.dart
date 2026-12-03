// Generates app_icon_foreground.png with safe zone padding for adaptive icons.
// The content is scaled to 66% of the canvas (the adaptive icon safe zone),
// centered on a transparent 1024x1024 background.
//
// Run with: dart run tool/create_icon_foreground.dart

import 'dart:io';
import 'package:image/image.dart' as img;

void main() async {
  const int canvasSize = 1024;
  // Safe zone = 66% of canvas — content must stay within this to avoid cropping
  const int contentSize = 675; // 1024 * 0.66 ≈ 675
  const int offset = (canvasSize - contentSize) ~/ 2; // ~174px each side

  final sourceFile = File('assets/images/app_icon.png');
  if (!await sourceFile.exists()) {
    print('ERROR: assets/images/app_icon.png not found');
    exit(1);
  }

  final sourceBytes = await sourceFile.readAsBytes();
  final source = img.decodeImage(sourceBytes);
  if (source == null) {
    print('ERROR: Could not decode app_icon.png');
    exit(1);
  }

  // Scale source to fit within safe zone
  final scaled = img.copyResize(
    source,
    width: contentSize,
    height: contentSize,
    interpolation: img.Interpolation.cubic,
  );

  // Create transparent canvas
  final canvas = img.Image(width: canvasSize, height: canvasSize);
  img.fill(canvas, color: img.ColorRgba8(0, 0, 0, 0));

  // Paste scaled image centered on canvas
  img.compositeImage(canvas, scaled, dstX: offset, dstY: offset);

  // Save
  final outFile = File('assets/images/app_icon_foreground.png');
  await outFile.writeAsBytes(img.encodePng(canvas));

  print('✓ Generated assets/images/app_icon_foreground.png');
  print('  Canvas: ${canvasSize}x$canvasSize');
  print('  Content: ${contentSize}x$contentSize at offset ($offset, $offset)');
}
