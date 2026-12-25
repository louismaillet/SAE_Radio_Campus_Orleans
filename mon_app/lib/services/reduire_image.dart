import 'dart:typed_data';

import 'package:image/image.dart' as img;

// Réduit une photo (1000 px de large maximum) et la convertit en JPG, pour qu'elle reste légère.
// Renvoie null si l'image est illisible.
Uint8List? reduireImage(Uint8List octets) {
  try {
    final lue = img.decodeImage(octets);
    if (lue == null) {
      return null;
    }
    var image = img.bakeOrientation(lue); // photo prise avec le téléphone tourné
    if (image.width > 1000) {
      image = img.copyResize(image, width: 1000, interpolation: img.Interpolation.average);
    }
    if (image.height > 2000) {
      image = img.copyResize(image, height: 2000, interpolation: img.Interpolation.average);
    }
    // Le JPG n'a pas de transparence : on pose l'image sur du blanc.
    final fond = img.Image(width: image.width, height: image.height);
    img.fill(fond, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(fond, image);
    return img.encodeJpg(fond, quality: 80);
  } catch (_) {
    return null;
  }
}
