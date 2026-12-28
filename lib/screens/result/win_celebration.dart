part of 'result_screen.dart';

class _VictoryEmblem extends StatelessWidget {
  const _VictoryEmblem({
    required this.animation,
    required this.height,
    required this.levelId,
  });
  final Animation<double> animation;
  final double height;
  final int levelId;

  @override
  Widget build(BuildContext context) {
    return _VictoryPop(
      animation: animation,
      start: 0,
      end: .19,
      child: CustomPaint(
        painter: _Sunburst(animation),
        child: Column(
          children: [
            Image.asset(
              'assets/menu/sankofa_victory.png',
              height: height,
              width: height * 2.4,
              excludeFromSemantics: true,
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Level $levelId cleared!',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: height < 60 ? 20 : 28,
                  height: 1.12,
                  color: const Color(0xfffff4b0),
                  shadows: const [
                    Shadow(color: Color(0xff934118), offset: Offset(0, 2)),
                    Shadow(
                      color: Color(0xff301400),
                      offset: Offset(0, 4),
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Sunburst extends CustomPainter {
  _Sunburst(this.animation) : super(repaint: animation);
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final center = Offset(size.width / 2, size.height * .4);
    final r = size.height * 1.5;
    final bounds = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xffffec75), Color(0xaaff9c11), Color(0x00ffad13)],
          stops: [0, .28, 1],
        ).createShader(bounds),
    );
    final paint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xdffffcc5), Color(0x00ffe846)],
      ).createShader(bounds);
    for (int i = 0; i < 20; i++) {
      canvas.drawArc(bounds, i * math.pi / 10 + t * .36, .088, true, paint);
    }
    paint.shader = null;
    for (int i = 0; i < 26; i++) {
      final a = 2.4 * i + t * .3;
      final p =
          center + Offset.fromDirection(a, size.height * (.6 + (i % 7) / 10));
      final k = (1 + math.cos(i * 8 + t * 14)) * 2.5;
      paint.color = const Color(0xfffff6bd);
      canvas.drawOval(
        Rect.fromCenter(center: p, width: k * 2, height: k * .35),
        paint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: p, width: k * .35, height: k * 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Sunburst old) => old.animation != animation;
}

class _RecordTag extends StatelessWidget {
  const _RecordTag();
  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
      gradient: LinearGradient(
        colors: [Color(0xffffa724), Color(0xffffef92), Color(0xffffaa22)],
      ),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    child: const Text(
      'New best combo!',
      style: TextStyle(
        color: Color(0xff663300),
        fontSize: 14,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

class _DayRibbon extends StatelessWidget {
  const _DayRibbon({
    required this.streak,
    required this.animation,
    required this.newDay,
    required this.tight,
  });
  final WinStreak streak;
  final Animation<double> animation;
  final bool newDay, tight;
  static const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final today = streak.lastDay!.weekday;
    final heading = '${streak.days} day streak';
    return _VictoryPop(
      animation: animation,
      start: .58,
      end: .72,
      child: Semantics(
        label:
            '$heading. Best streak ${streak.bestDays} days. Win a level each day.',
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff176453), Color(0xff07342f)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: newDay ? const Color(0xffefc064) : const Color(0x778affdd),
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black38,
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: tight ? 5 : 9,
            ),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: Color(0xffffb535),
                        size: 25,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: FittedBox(
                          alignment: Alignment.centerLeft,
                          fit: BoxFit.scaleDown,
                          child: Text(
                            heading,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: Color(0xffffde72),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 82),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Best  ${streak.bestDays}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xffc5f9e2),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tight ? 3 : 7),
                Row(
                  children: [
                    for (var i = 1; i <= 7; i++)
                      Expanded(
                        child: _WeekdayTile(
                          name: names[i - 1],
                          checked: streak.wonOn(i),
                          today: i == today,
                          animation: animation,
                          reveal: newDay && i == today,
                          tight: tight,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekdayTile extends StatelessWidget {
  const _WeekdayTile({
    required this.name,
    required this.checked,
    required this.today,
    required this.animation,
    required this.reveal,
    required this.tight,
  });
  final String name;
  final bool checked, today, reveal, tight;
  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final size = tight ? 22.0 : 30.0;
    final tile = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: today
              ? const [Color(0xfffffac2), Color(0xffffad19)]
              : checked
              ? const [Color(0xffc5ffba), Color(0xff46d597)]
              : const [Color(0xff0a2829), Color(0xff154239)],
        ),
        boxShadow: [
          BoxShadow(
            color: today ? const Color(0xffbd5c06) : const Color(0xff042321),
            offset: const Offset(0, 2),
          ),
          if (today) const BoxShadow(color: Color(0x88ffce36), blurRadius: 10),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(
        checked ? Icons.check_rounded : Icons.circle,
        size: checked ? size * .82 : 5,
        color: today
            ? const Color(0xff813500)
            : checked
            ? const Color(0xff004737)
            : const Color(0xff608d82),
      ),
    );
    return Semantics(
      label:
          '$name${today ? ", today" : ""}${checked ? ", level cleared" : ""}',
      excludeSemantics: true,
      child: Column(
        children: [
          reveal
              ? _VictoryPop(
                  animation: animation,
                  start: .72,
                  end: .88,
                  child: tile,
                )
              : tile,
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              style: TextStyle(
                fontSize: tight ? 10 : 12,
                fontWeight: FontWeight.w800,
                color: today
                    ? const Color(0xffffdc65)
                    : const Color(0xffd1eee7),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
