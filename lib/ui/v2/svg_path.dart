import 'dart:ui';

final RegExp _token = RegExp(r'[A-Za-z]|-?\d*\.?\d+');

/// Bentuk gambar dari mockup (perintah `M L H V Q C Z`, dan `q` relatif).
Path svgPath(String d) {
  final tokens = [for (final m in _token.allMatches(d)) m[0]!];
  final path = Path();
  var i = 0, x = 0.0, y = 0.0;
  var command = '';
  double next() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp('[A-Za-z]').hasMatch(tokens[i])) command = tokens[i++];
    switch (command) {
      case 'M':
        path.moveTo(x = next(), y = next());
        command = 'L';
      case 'L':
        path.lineTo(x = next(), y = next());
      case 'H':
        path.lineTo(x = next(), y);
      case 'V':
        path.lineTo(x, y = next());
      case 'Q':
        path.quadraticBezierTo(next(), next(), x = next(), y = next());
      case 'q':
        final cx = x + next(), cy = y + next();
        path.quadraticBezierTo(cx, cy, x += next(), y += next());
      case 'C':
        path.cubicTo(next(), next(), next(), next(), x = next(), y = next());
      case 'Z':
        path.close();
      default:
        throw FormatException('Perintah path tak dikenal: $command', d);
    }
  }
  return path;
}
