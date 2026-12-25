import 'package:flutter/material.dart';

import '../../core/theme/game_skin.dart';
import '../../core/theme/game_menu_theme.dart';
import 'menu_motion.dart';

/// A cream menu surface usable on its own or inside the dialog frame.
class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: context.skin.ink,
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: context.skin.accent),
    ),
    padding: const EdgeInsets.all(3),
    child: Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xfffff9e8),
            Color(0xfff6e9cc),
            Color(0xfff6e9cc),
            Color(0xffdbcaab),
          ],
          stops: [0, .018, .97, 1],
        ),
      ),
      child: DefaultTextStyle.merge(
        style: context.skin.body,
        child: IconTheme.merge(
          data: IconThemeData(color: context.skin.ink),
          child: child,
        ),
      ),
    ),
  );
}

/// Keep the close button reachable while long content scrolls independently.
Future<T?> showGamePanel<T>({
  required BuildContext context,
  required String title,
  required String closeLabel,
  required WidgetBuilder builder,
  Widget? summary,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: const Color(0xb5061427),
  transitionDuration: GameMotion.duration(context, GameMotion.panel),
  transitionBuilder: gamePanelTransition,
  pageBuilder: (context, animation, secondary) => Padding(
    padding: MediaQuery.viewInsetsOf(context),
    child: GameDialogFrame(
      title: title,
      closeLabel: closeLabel,
      summary: summary,
      onClose: () => Navigator.of(context).pop(),
      child: Builder(builder: builder),
    ),
  ),
);

Widget gamePanelTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondary,
  Widget child,
) => FadeTransition(
  opacity: animation,
  child: ScaleTransition(
    scale: animation
        .drive(CurveTween(curve: Curves.easeOutBack))
        .drive(Tween(begin: .86, end: 1.0)),
    child: child,
  ),
);

/// A page-backed popup keeps the previous route visible, with its own
/// Scaffold for messages and a dismiss target outside the frame.
class GamePopupPage extends StatelessWidget {
  const GamePopupPage({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    required this.child,
    this.summary,
  });
  final String title, closeLabel;
  final VoidCallback onClose;
  final Widget child;
  final Widget? summary;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onClose,
        ),
        GameDialogFrame(
          title: title,
          closeLabel: closeLabel,
          summary: summary,
          onClose: onClose,
          child: child,
        ),
      ],
    ),
  );
}

class GameDialogFrame extends StatelessWidget {
  const GameDialogFrame({
    super.key,
    required this.title,
    required this.closeLabel,
    required this.onClose,
    required this.child,
    this.summary,
  });
  final String title, closeLabel;
  final VoidCallback onClose;
  final Widget child;
  final Widget? summary;
  @override
  Widget build(BuildContext context) => SafeArea(
    minimum: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
    child: Center(
      child: Material(
        type: MaterialType.transparency,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final titleHeight = (w * .24).clamp(70.0, 94.0);
              final closeSize = (w * .155).clamp(48.0, 62.0);
              final inset = w * .035;
              // Keep the plate and close target inside the hit-test bounds.
              // Only the summary and cream inset scroll on small devices.
              return Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.only(top: titleHeight * .45),
                    child: Container(
                      width: w,
                      padding: EdgeInsets.fromLTRB(
                        inset,
                        titleHeight * .64,
                        inset,
                        inset + 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        color: context.skin.panel,
                        border: Border.all(
                          color: context.skin.border,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: context.skin.ink,
                            offset: const Offset(0, 6),
                          ),
                          const BoxShadow(
                            color: Colors.black54,
                            blurRadius: 15,
                            offset: Offset(0, 11),
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (summary != null)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(5, 4, 5, 10),
                                child: summary!,
                              ),
                            GamePanel(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                16,
                                14,
                                15,
                              ),
                              child: child,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 3,
                    left: w * .08,
                    right: w * .08,
                    height: titleHeight,
                    child: CustomPaint(
                      painter: _TitlePlate(context.skin),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          closeSize * .75,
                          0,
                          closeSize * .75,
                          titleHeight * .08,
                        ),
                        child: Semantics(
                          namesRoute: true,
                          header: true,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              title,
                              style: GameMenuTheme.button(context, 32).copyWith(
                                color: const Color(0xfffff7d6),
                                shadows: [
                                  Shadow(
                                    offset: const Offset(0, 2.6),
                                    color: context.skin.ink,
                                  ),
                                  Shadow(
                                    offset: const Offset(-1, 0),
                                    color: context.skin.ink,
                                  ),
                                  Shadow(
                                    offset: const Offset(1, 0),
                                    color: context.skin.ink,
                                  ),
                                  Shadow(
                                    offset: const Offset(0, -1),
                                    color: context.skin.ink,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: w * .018,
                    child: Tooltip(
                      message: closeLabel,
                      child: GamePressable(
                        onTap: onClose,
                        child: SizedBox.square(
                          dimension: closeSize,
                          child: const CustomPaint(painter: _CloseMedallion()),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _TitlePlate extends CustomPainter {
  const _TitlePlate(this.skin);
  final GameSkin skin;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // A shallow arch above a straight lower edge, inset into a blue bevel.
    Path plate(double d) => Path()
      ..moveTo(d, h * .39)
      ..quadraticBezierTo(d, h * .15 + d, h * .27 + d, h * .10 + d)
      ..quadraticBezierTo(w / 2, -h * .04 + d, w - h * .27 - d, h * .10 + d)
      ..quadraticBezierTo(w - d, h * .15 + d, w - d, h * .39)
      ..lineTo(w - d, h * .66)
      ..quadraticBezierTo(w - d, h * .94 - d, w - h * .27 - d, h * .94 - d)
      ..lineTo(h * .27 + d, h * .94 - d)
      ..quadraticBezierTo(d, h * .94 - d, d, h * .66)
      ..close();
    final outside = plate(0);
    canvas.drawShadow(outside, skin.dark, 5, true);
    canvas.drawPath(
      outside.shift(const Offset(0, 4)),
      Paint()..color = skin.ink,
    );
    void layer(double inset, List<Color> colors) {
      canvas.drawPath(
        plate(inset),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ).createShader(Offset.zero & size),
      );
    }

    layer(0, [skin.secondary.highlight, skin.accent, skin.border]);
    layer(2, [skin.accent, skin.panel]);
    layer(6, [skin.panel, skin.ink]);
    layer(8, [
      skin.secondary.highlight,
      skin.accent,
      skin.secondary.edge,
      skin.border,
    ]);
  }

  @override
  bool shouldRepaint(_TitlePlate oldDelegate) => skin != oldDelegate.skin;
}

class _CloseMedallion extends CustomPainter {
  const _CloseMedallion();
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final bounds = Offset.zero & size;
    canvas.drawCircle(
      center + const Offset(0, 3),
      radius,
      Paint()..color = const Color(0xff78390c),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = GameMenuTheme.goldEdge.createShader(bounds),
    );
    canvas.drawCircle(
      center,
      radius * .87,
      Paint()..color = const Color(0xff930f20),
    );
    canvas.drawCircle(
      center - Offset(0, radius * .05),
      radius * .79,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xffff7772), Color(0xffe63243), Color(0xffb31124)],
        ).createShader(bounds),
    );
    final arm = radius * .29;
    final cross = Path()
      ..moveTo(center.dx - arm, center.dy - arm)
      ..relativeLineTo(2 * arm, 2 * arm)
      ..moveTo(center.dx - arm, center.dy + arm)
      ..relativeLineTo(2 * arm, -2 * arm);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      cross,
      paint
        ..strokeWidth = radius * .32
        ..color = const Color(0xff871328),
    );
    canvas.drawPath(
      cross.shift(const Offset(0, -1)),
      paint
        ..strokeWidth = radius * .23
        ..color = const Color(0xfffff7d7),
    );
  }

  @override
  bool shouldRepaint(_CloseMedallion oldDelegate) => false;
}

class GameProgressBar extends StatelessWidget {
  const GameProgressBar({super.key, required this.value, required this.label})
    : assert(value >= 0 && value <= 1);
  final double value;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value * 100).round()}%',
    child: Container(
      height: 16,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: context.skin.tint,
        border: Border.all(color: context.skin.track),
      ),
      child: FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: value,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: context.skin.surface,
          ),
        ),
      ),
    ),
  );
}
