import 'package:material_ui/material_ui.dart';

const navy = Color(0xff152e43);
const teal = Color(0xff006b68);
const paper = Color(0xfff3f6f5);
const line = Color(0xffd4dfdc);

ThemeData adminTheme() {
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: line),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: teal,
      primary: teal,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: navy,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(80, 50),
        shape: shape,
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Color(0xffcae9e1),
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.light = false});
  final bool light;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: light ? const Color(0xffa5e3d0) : teal,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(
            Icons.alt_route_rounded,
            size: 20,
            color: light ? navy : Colors.white,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          'Transportasi Sumut',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: light ? Colors.white : navy,
          ),
        ),
      ),
    ],
  );
}

class RouteArtwork extends CustomPainter {
  const RouteArtwork();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 190, size.height / 130);
    final guide = Paint()
      ..color = const Color(0xff294253)
      ..strokeWidth = 1;
    for (var i = 0.0; i <= 190; i += 16) {
      canvas.drawLine(Offset(i, 0), Offset(i, 130), guide);
      canvas.drawLine(Offset(0, i), Offset(190, i), guide);
    }
    void route(Color color, List<Offset> stops) {
      final rail = Paint()
        ..color = color
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(Path()..addPolygon(stops, false), rail);
      for (final point in stops.skip(1).take(stops.length - 2)) {
        canvas.drawCircle(point, 4.5, Paint()..color = navy);
        canvas.drawCircle(point, 4.5, rail..strokeWidth = 2);
      }
    }

    route(const Color(0xff6bc9b1), const [
      Offset(-5, 105),
      Offset(30, 105),
      Offset(72, 63),
      Offset(120, 63),
      Offset(166, 17),
      Offset(199, 17),
    ]);
    route(const Color(0xffe8b45b), const [
      Offset(16, -5),
      Offset(16, 20),
      Offset(59, 63),
      Offset(88, 63),
      Offset(152, 127),
      Offset(194, 127),
    ]);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RouteArtwork oldDelegate) => false;
}

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffffefdf),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: const TextStyle(color: Color(0xff663919))),
    ),
  );
}

class LoadError extends StatelessWidget {
  const LoadError(this.message, this.retry, {super.key});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, color: teal, size: 36),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}
