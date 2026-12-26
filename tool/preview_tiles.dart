import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:sankofa_tiles/core/constants/tile_data.dart';

void preview(String directory) {
  final slug = directory.replaceAll('_', '-');
  Directory('output/$slug').createSync(recursive: true);
  const columns = 11;
  final rows = (kAdinkraTileIds.length / columns).ceil();
  final sheet = img.Image(width: columns * 100, height: (rows + 1) * 133);
  img.fill(sheet, color: img.ColorRgb8(9, 80, 69));
  void draw(String id, int x, int y) {
    final sprite = img.decodePng(
      File('assets/tiles/$directory/$id.png').readAsBytesSync(),
    )!;
    img.compositeImage(
      sheet,
      img.copyResize(
        sprite,
        width: 100,
        height: 133,
        interpolation: img.Interpolation.average,
      ),
      dstX: x * 100,
      dstY: y * 133,
    );
  }

  for (final (i, id) in kAdinkraTileIds.indexed) {
    draw(id, i % columns, i ~/ columns);
  }
  for (final (i, tile) in kHeritageTiles.indexed) {
    draw(tile.id, i, rows);
  }
  draw('back', columns - 1, rows);
  File('output/$slug/$slug-review.png').writeAsBytesSync(img.encodePng(sheet));
}
