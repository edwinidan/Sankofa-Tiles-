// Bake the ceramic and inlay materials once so gameplay only decodes normal PNGs.
import 'dart:io';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import 'package:sankofa_tiles/core/constants/tile_data.dart';

import 'package:sankofa_tiles/core/theme/tile_style.dart';

const width = 432;
const height = 576;

img.Image load(String path) => img.decodePng(File(path).readAsBytesSync())!;
void save(String directory, String id, img.Image tile) =>
    File('$directory/$id.png').writeAsBytesSync(
      img.encodePng(
        img.copyResize(
          tile,
          width: 324,
          height: 432,
          interpolation: img.Interpolation.average,
        ),
      ),
    );

img.Image material(String name) {
  final source = load('tool/$name.png');
  final surface = img.copyResize(
    img.copyCrop(source, x: 23, y: 48, width: 1040, height: 1356),
    width: 376,
    height: 490,
    interpolation: img.Interpolation.average,
  );
  final sprite = img.Image(width: width, height: height, numChannels: 4);
  return img.compositeImage(sprite, surface, dstX: 35, dstY: 42);
}

void render(TileStyle style) {
  final ivory = style == TileStyle.ivory;
  final directory = 'assets/tiles/${style.directory}';
  Directory(directory).createSync(recursive: true);
  stdout.writeln('Rendering ${kAllTiles.length} designs');
  final jade = ivory ? null : material('royal_jade/jade');
  final ceramic = material('${style.directory}/ceramic');
  save(directory, 'back', jade ?? ceramic);
  for (final def in kAllTiles) {
    // The frozen collection order keeps each matching pair the same colour.
    final ink = const [
      (4, 100, 53),
      (9, 72, 172),
      (175, 14, 22),
    ][kTileIds.indexOf(def.id) % 3];
    final face = ceramic.clone();
    final art = img.copyResize(
      load(def.assetPath!),
      width: 398,
      height: 530,
      interpolation: img.Interpolation.linear,
    );
    // The dark engraved areas carry the symbol. Exclude the painted sides
    // and keep the portrait's continuous tones instead of a binary silhouette.
    final portrait = def.isHeritage;
    final left = portrait ? 45 : 40;
    final right = portrait ? 342 : 351;
    final top = portrait ? 49 : 56;
    final bottom = portrait ? 439 : 447;
    double mask(int x, int y) {
      if (x < left || x >= right || y < top || y >= bottom) return 0;
      if (!portrait &&
          math.pow(math.max(0, (x - 195).abs() - 121), 2) +
                  math.pow(math.max(0, (y - 251).abs() - 162), 2) >
              33 * 33) {
        return 0;
      }
      final pixel = art.getPixel(x, y);
      return ((portrait ? (223 - pixel.r) / 115 : (206 - pixel.r) / 50).clamp(
        0,
        1,
      )).toDouble();
    }

    for (int y = top; y < bottom; y++) {
      for (int x = left; x < right; x++) {
        final alpha = mask(x, y);
        final dx = x + 22, dy = y + 27;
        final paper = ceramic.getPixel(dx, dy);
        final grain = jade?.getPixel(x, y);
        final source = art.getPixel(x, y);
        final light = (source.r / 105).clamp(.25, 1.25);
        final bevel =
            (mask(x - 1, y - 2) - mask(x + 1, y + 2)) * (portrait ? 4 : 19);
        final green = ((grain?.g ?? 0) * .63 + 52) * light;
        final enamel = portrait ? light : .12 + light * .91;
        int mix(num a, num b) =>
            (a * (1 - alpha) + b * alpha + bevel).round().clamp(0, 255);
        face.setPixelRgba(
          dx,
          dy,
          mix(paper.r, ivory ? ink.$1 * enamel : grain!.r * .35),
          mix(paper.g, ivory ? ink.$2 * enamel : green),
          mix(paper.b, ivory ? ink.$3 * enamel : green * .59),
          paper.a,
        );
      }
    }
    save(directory, def.id, face);
  }
}
