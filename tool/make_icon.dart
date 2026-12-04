// Turns assets/icon/source.webp (logo on a white rounded square with a grey
// frame and shadow) into assets/icon/icon.png: a clean 1024x1024 logo on
// plain white, ready for flutter_launcher_icons.
//
// Run from the project folder:  dart run tool/make_icon.dart
import 'dart:io';
import 'dart:math';

import 'package:image/image.dart' as img;

bool _isWhite(img.Pixel p) => p.r >= 246 && p.g >= 246 && p.b >= 246;

void main() {
  final src =
      img.decodeImage(File('assets/icon/source.webp').readAsBytesSync())!;
  final w = src.width, h = src.height;

  // Edges of the white square: first run of white pixels from each side,
  // along the middle row and column.
  int scan(int start, int step, img.Pixel Function(int) at) {
    var i = start, run = 0;
    while (i >= 0 && i < max(w, h)) {
      run = _isWhite(at(i)) ? run + 1 : 0;
      if (run >= 6) return i - step * 5;
      i += step;
    }
    throw StateError('white area not found');
  }

  final left = scan(0, 1, (x) => src.getPixel(x, h ~/ 2));
  final right = scan(w - 1, -1, (x) => src.getPixel(x, h ~/ 2));
  final top = scan(0, 1, (y) => src.getPixel(w ~/ 2, y));
  final bottom = scan(h - 1, -1, (y) => src.getPixel(w ~/ 2, y));
  stdout.writeln('white square: x $left..$right, y $top..$bottom');

  // Stay a little inside the edge so no grey anti-aliasing is kept.
  const inset = 14;
  final l = left + inset,
      r = right - inset,
      t = top + inset,
      b = bottom - inset;
  final radius = (r - l) * 0.23;

  bool inside(int x, int y) {
    if (x < l || x > r || y < t || y > b) return false;
    final cx = x.clamp(l + radius, r - radius);
    final cy = y.clamp(t + radius, b - radius);
    final dx = x - cx, dy = y - cy;
    return dx * dx + dy * dy <= radius * radius;
  }

  // Square crop around the white area, everything outside it painted white.
  final size = max(r - l, b - t);
  final ox = (l + r - size) ~/ 2, oy = (t + b - size) ~/ 2;
  final out = img.Image(width: size, height: size, numChannels: 3);
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final sx = ox + x, sy = oy + y;
      if (sx >= 0 && sy >= 0 && sx < w && sy < h && inside(sx, sy)) {
        final p = src.getPixel(sx, sy);
        // Off-white / light grey background (incl. faint frame lines) → white.
        final lo = min(p.r, min(p.g, p.b)), hi = max(p.r, max(p.g, p.b));
        if (lo >= 215 && hi - lo <= 16) {
          out.setPixelRgb(x, y, 255, 255, 255);
        } else {
          out.setPixelRgb(x, y, p.r, p.g, p.b);
        }
      } else {
        out.setPixelRgb(x, y, 255, 255, 255);
      }
    }
  }

  // ---- Tight crop around the logo itself (everything that isn't white).
  bool isInk(img.Pixel p) => !(p.r == 255 && p.g == 255 && p.b == 255);
  var minX = size, minY = size, maxX = 0, maxY = 0;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      if (isInk(out.getPixel(x, y))) {
        minX = min(minX, x);
        maxX = max(maxX, x);
        minY = min(minY, y);
        maxY = max(maxY, y);
      }
    }
  }
  final logo = img.copyCrop(out,
      x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1);

  // Farthest logo pixel from the logo's centre: what a circular mask hits first.
  final cx = logo.width / 2, cy = logo.height / 2;
  var reach = 0.0;
  for (var y = 0; y < logo.height; y++) {
    for (var x = 0; x < logo.width; x++) {
      if (isInk(logo.getPixel(x, y))) {
        reach = max(reach, sqrt(pow(x - cx, 2) + pow(y - cy, 2)));
      }
    }
  }
  stdout.writeln('logo ${logo.width}x${logo.height}, reach ${reach.round()}px');

  // ---- icon.png (iOS + old Android): logo on white, 7% margin all round.
  const canvas = 1024;
  final fullScale = canvas * 0.86 / max(logo.width, logo.height);
  File('assets/icon/icon.png')
      .writeAsBytesSync(img.encodePng(_place(logo, fullScale, opaque: true)));

  // ---- icon_foreground.png (Android adaptive icon). Android shows only a
  // circle of radius 33/108 of the canvas on round-mask phones; keep every
  // logo pixel inside radius 0.29 so nothing is clipped on any launcher.
  final fgScale = canvas * 0.29 / reach;
  final fg = _place(logo, fgScale, opaque: false);
  File('assets/icon/icon_foreground.png').writeAsBytesSync(img.encodePng(fg));

  // ---- Preview: the foreground on white under a circle mask.
  final preview = img.Image(width: canvas, height: canvas, numChannels: 4);
  img.fill(preview, color: img.ColorRgba8(0, 0, 0, 0));
  const maskR = canvas * 33 / 108;
  for (var y = 0; y < canvas; y++) {
    for (var x = 0; x < canvas; x++) {
      if (pow(x - canvas / 2, 2) + pow(y - canvas / 2, 2) > maskR * maskR) {
        continue;
      }
      final p = fg.getPixel(x, y);
      final a = p.a / 255;
      preview.setPixelRgba(
          x,
          y,
          (p.r * a + 255 * (1 - a)).round(),
          (p.g * a + 255 * (1 - a)).round(),
          (p.b * a + 255 * (1 - a)).round(),
          255);
    }
  }
  final crop = canvas ~/ 2 - maskR.round();
  File('build/icon_preview_circle.png').writeAsBytesSync(img.encodePng(
      img.copyCrop(preview,
          x: crop,
          y: crop,
          width: (maskR * 2).round(),
          height: (maskR * 2).round())));

  stdout.writeln(
      'wrote icon.png, icon_foreground.png, build/icon_preview_circle.png');
}

/// [logo] scaled by [scale], centred on a 1024 canvas: white or transparent.
img.Image _place(img.Image logo, double scale, {required bool opaque}) {
  final scaled = img.copyResize(logo,
      width: (logo.width * scale).round(),
      height: (logo.height * scale).round(),
      interpolation: img.Interpolation.cubic);
  final canvas = img.Image(width: 1024, height: 1024, numChannels: 4);
  img.fill(canvas,
      color: opaque
          ? img.ColorRgba8(255, 255, 255, 255)
          : img.ColorRgba8(0, 0, 0, 0));
  img.compositeImage(canvas, scaled,
      dstX: (1024 - scaled.width) ~/ 2, dstY: (1024 - scaled.height) ~/ 2);
  if (opaque) return canvas;
  // Transparent foreground: make the logo's white background see-through
  // (the adaptive icon's own background is white anyway).
  for (final p in canvas) {
    if (p.r > 250 && p.g > 250 && p.b > 250) p.a = 0;
  }
  return canvas;
}
