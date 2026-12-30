import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'package:flame/game.dart';

import 'scenario.dart';
import 'scenario_engine.dart';

/// Flame game that advances a [ScenarioEngine] and draws it top-down.
class ScenarioGame extends Game {
  ScenarioGame(this.engine);

  final ScenarioEngine engine;
  double _time = 0;

  static const double worldWidth = 400;
  static const _grass = Color(0xffa9b98f);

  @override
  Color backgroundColor() => _grass;

  @override
  void update(double dt) {
    _time += dt;
    engine.tick(math.min(dt, 0.05));
  }

  @override
  void render(Canvas canvas) {
    final w = size.x, h = size.y;
    if (w <= 0 || h <= 0) return;
    final sc = w / worldWidth, vh = h / sc;
    final s = engine.scenario;
    final p = engine.player;
    var cy = p.y - vh * 0.12;
    final lo = s.minY + vh / 2, hi = s.maxY - vh / 2;
    cy = lo <= hi ? cy.clamp(lo, hi) : (s.minY + s.maxY) / 2;

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));
    canvas.scale(sc);
    canvas.translate(0, -(cy - vh / 2));
    MapPainter.paint(canvas, s.map, engine.lights);

    final focus = engine.focus;
    for (final a in engine.agents.values) {
      if (!a.visible) continue;
      final q = a.pose;
      if (identical(a, focus)) {
        final r = 26 + 4 * math.sin(_time * 6);
        canvas.drawCircle(Offset(q.x, q.y), r,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = const Color(0xffffc21a));
      }
      switch (a.def.kind) {
        case AgentKind.car:
          _car(canvas, q.x, q.y, q.angle, Color(a.def.color), siren: a.def.siren);
        case AgentKind.bus:
          _bus(canvas, q.x, q.y, q.angle, Color(a.def.color));
        case AgentKind.ped:
          _ped(canvas, q.x, q.y, q.angle, Color(a.def.color), a.walking ? _time : 0);
        case AgentKind.ball:
          canvas.drawCircle(Offset(q.x + 1.5, q.y + 1.5), 5, Paint()..color = const Color(0x40000000));
          canvas.drawCircle(Offset(q.x, q.y), 5, Paint()..color = Color(a.def.color));
          canvas.drawCircle(Offset(q.x - 1.5, q.y - 1.5), 1.8, Paint()..color = const Color(0x99ffffff));
      }
    }
    _car(canvas, p.x, p.y, p.angle, const Color(0xffff5a36), blink: engine.blinking, me: true);
    final b = engine.burst;
    if (b != null) _burst(canvas, b.pos.x, b.pos.y, b.t);
    canvas.restore();
  }

  RRect _rr(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  void _car(Canvas c, double x, double y, double a, Color col, {Blink? blink, bool me = false, bool siren = false}) {
    c.save();
    c.translate(x, y);
    c.rotate(a);
    c.drawRRect(_rr(-15, -7, 32, 18, 5), Paint()..color = const Color(0x40000000));
    c.drawRRect(_rr(-16, -8.5, 32, 17, 5), Paint()..color = col);
    final glass = Paint()..color = const Color(0xd9141e2d);
    c.drawRRect(_rr(3, -6.5, 7, 13, 2), glass);
    c.drawRRect(_rr(-12, -6, 5, 12, 2), glass);
    c.drawRRect(_rr(-6, -6, 8, 12, 2), Paint()..color = const Color(0x59ffffff));
    final head = Paint()..color = const Color(0xfffff6c8);
    c.drawRect(const Rect.fromLTWH(14, -7, 2.5, 3.5), head);
    c.drawRect(const Rect.fromLTWH(14, 3.5, 2.5, 3.5), head);
    final tail = Paint()..color = const Color(0xffb3121a);
    c.drawRect(const Rect.fromLTWH(-16.5, -7, 2, 3.5), tail);
    c.drawRect(const Rect.fromLTWH(-16.5, 3.5, 2, 3.5), tail);
    // Indicators: in the car's local frame +y is its right side (y grows down).
    if (blink != null && math.sin(_time * 12) > 0) {
      final amber = Paint()..color = const Color(0xffffab00);
      final side = blink == Blink.right ? 8.0 : -8.0;
      c.drawCircle(Offset(14, side), 3.2, amber);
      c.drawCircle(Offset(-14, side), 3.2, amber);
    }
    if (siren) {
      final on = math.sin(_time * 14) > 0;
      c.drawRect(const Rect.fromLTWH(-3, -7, 4, 6), Paint()..color = on ? const Color(0xff1e6bff) : const Color(0xff0b2a66));
      c.drawRect(const Rect.fromLTWH(-3, 1, 4, 6), Paint()..color = on ? const Color(0xff66110f) : const Color(0xffff2a1f));
    }
    if (me) {
      c.drawRRect(
          _rr(-16, -8.5, 32, 17, 5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xffffffff));
    }
    c.restore();
  }

  void _bus(Canvas c, double x, double y, double a, Color col) {
    c.save();
    c.translate(x, y);
    c.rotate(a);
    c.drawRRect(_rr(-25, -8, 52, 20, 4), Paint()..color = const Color(0x40000000));
    c.drawRRect(_rr(-26, -10, 52, 20, 4), Paint()..color = col);
    c.drawRRect(_rr(16, -8, 8, 16, 2), Paint()..color = const Color(0xd9141e2d));
    c.drawRect(const Rect.fromLTWH(-22, -7, 34, 14), Paint()..color = const Color(0x33ffffff));
    final head = Paint()..color = const Color(0xfffff6c8);
    c.drawRect(const Rect.fromLTWH(24.5, -9, 2, 4), head);
    c.drawRect(const Rect.fromLTWH(24.5, 5, 2, 4), head);
    c.restore();
  }

  void _ped(Canvas c, double x, double y, double a, Color col, double t) {
    c.save();
    c.translate(x, y);
    c.rotate(a);
    final sw = t > 0 ? math.sin(t * 10) * 4 : 0.0;
    final shoe = Paint()..color = const Color(0xff2b2b2b);
    c.drawRect(Rect.fromLTWH(sw - 2, -5, 5, 3), shoe);
    c.drawRect(Rect.fromLTWH(-sw - 2, 2, 5, 3), shoe);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 9, height: 14), Paint()..color = col);
    c.drawCircle(Offset.zero, 3.6, Paint()..color = const Color(0xffe9b98f));
    c.drawArc(Rect.fromCircle(center: const Offset(-1, 0), radius: 3.6), math.pi / 2, math.pi, true,
        Paint()..color = const Color(0xff3a2a1e));
    c.restore();
  }

  void _burst(Canvas c, double x, double y, double t) {
    final s = math.min(1.0, t * 4) * (1 + .1 * math.sin(t * 20));
    c.save();
    c.translate(x, y);
    c.scale(s);
    for (final (r, col) in [(30.0, const Color(0xffe2242b)), (19.0, const Color(0xffffc21a))]) {
      final path = Path();
      for (var i = 0; i < 16; i++) {
        final rad = i.isOdd ? r * .5 : r, an = i * math.pi / 8;
        i == 0 ? path.moveTo(math.cos(an) * rad, math.sin(an) * rad) : path.lineTo(math.cos(an) * rad, math.sin(an) * rad);
      }
      path.close();
      c.drawPath(path, Paint()..color = col);
    }
    c.restore();
  }
}

/// Draws the static map primitives of a scenario.
class MapPainter {
  static const _white = Color(0xfff4f4f4);

  static void paint(Canvas c, List<MapShape> shapes, [Map<String, LightState> lights = const {}]) {
    for (final m in shapes) {
      switch (m.type) {
        case 'rect':
          c.drawRect(Rect.fromLTWH(m.n('x'), m.n('y'), m.n('w'), m.n('h')), Paint()..color = Color(m.color('c')!));
        case 'circle':
          final o = Offset(m.n('x'), m.n('y'));
          c.drawCircle(o, m.n('r'), Paint()..color = Color(m.color('c')!));
          final stroke = m.color('stroke');
          if (stroke != null) {
            c.drawCircle(
                o,
                m.n('r'),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = m.n('sw', 2)
                  ..color = Color(stroke));
          }
        case 'building':
          final x = m.n('x'), y = m.n('y'), w = m.n('w'), h = m.n('h');
          c.drawRect(Rect.fromLTWH(x + 5, y + 5, w, h), Paint()..color = const Color(0x2e000000));
          c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = Color(m.color('c')!));
          c.drawRect(Rect.fromLTWH(x + 6, y + 6, w - 12, 6), Paint()..color = const Color(0x40ffffff));
        case 'tree':
          final x = m.n('x'), y = m.n('y'), r = m.n('r');
          c.drawCircle(Offset(x + 3, y + 3), r, Paint()..color = const Color(0x26000000));
          c.drawCircle(Offset(x, y), r, Paint()..color = const Color(0xff5c8a3e));
          c.drawCircle(Offset(x - r * .25, y - r * .25), r * .55, Paint()..color = const Color(0xff6fa04b));
        case 'dashes':
          _dashes(c, Offset(m.n('x1'), m.n('y1')), Offset(m.n('x2'), m.n('y2')));
        case 'zebra':
          final x = m.n('x'), y = m.n('y'), w = m.n('w'), h = m.n('h');
          final p = Paint()..color = _white;
          if (m.flag('vertical')) {
            for (var yy = y + 2; yy < y + h; yy += 8) {
              c.drawRect(Rect.fromLTWH(x, yy, w, 4.5), p);
            }
          } else {
            for (var xx = x + 2; xx < x + w; xx += 8) {
              c.drawRect(Rect.fromLTWH(xx, y, 4.5, h), p);
            }
          }
        case 'yieldTeeth':
          final y = m.n('y'), dir = m.n('dir', 1);
          final p = Paint()..color = _white;
          for (var x = m.n('x1') + 1; x < m.n('x2') - 3; x += 7) {
            c.drawPath(
                Path()
                  ..moveTo(x, y)
                  ..lineTo(x + 5, y)
                  ..lineTo(x + 2.5, y + dir * 6)
                  ..close(),
                p);
          }
        case 'yieldSign':
          c.save();
          c.translate(m.n('x'), m.n('y'));
          c.drawRect(const Rect.fromLTWH(-1, 0, 2, 10), Paint()..color = const Color(0xff666666));
          c.drawPath(
              Path()
                ..moveTo(-9, -8)
                ..lineTo(9, -8)
                ..lineTo(0, 8)
                ..close(),
              Paint()..color = const Color(0xffe2242b));
          c.drawPath(
              Path()
                ..moveTo(-5, -5.5)
                ..lineTo(5, -5.5)
                ..lineTo(0, 3.5)
                ..close(),
              Paint()..color = const Color(0xffffffff));
          c.restore();
        case 'line':
          c.drawLine(
              Offset(m.n('x1'), m.n('y1')),
              Offset(m.n('x2'), m.n('y2')),
              Paint()
                ..strokeWidth = m.n('w', 2)
                ..color = Color(m.color('c') ?? 0xfff4f4f4));
        case 'stopSign':
          c.save();
          c.translate(m.n('x'), m.n('y'));
          c.drawRect(const Rect.fromLTWH(-1, 0, 2, 12), Paint()..color = const Color(0xff666666));
          final oct = Path();
          for (var i = 0; i < 8; i++) {
            final an = math.pi / 8 + i * math.pi / 4;
            final pt = Offset(math.cos(an) * 10, math.sin(an) * 10);
            i == 0 ? oct.moveTo(pt.dx, pt.dy) : oct.lineTo(pt.dx, pt.dy);
          }
          oct.close();
          c.drawPath(oct, Paint()..color = const Color(0xffffffff));
          c.save();
          c.scale(.85);
          c.drawPath(oct, Paint()..color = const Color(0xffe2242b));
          c.restore();
          // Israeli sign 302 shows a raised white hand, not a word.
          final white = Paint()..color = const Color(0xffffffff);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-3.2, -1.2, 6.4, 5.4), const Radius.circular(1.6)), white);
          for (final (x, top) in const [(-2.9, -4.6), (-1.35, -5.6), (0.2, -5.4), (1.75, -4.4)]) {
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, top, 1.3, -top), const Radius.circular(.65)), white);
          }
          c.save();
          c.translate(-3.0, 1.6);
          c.rotate(0.7);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-0.65, -3.2, 1.3, 3.4), const Radius.circular(.65)), white);
          c.restore();
          c.restore();
        case 'light':
          final state = lights[m.props['id']] ?? LightState.red;
          c.save();
          c.translate(m.n('x'), m.n('y'));
          c.rotate(m.n('rot') * math.pi / 180);
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -16, 12, 32), const Radius.circular(3)),
              Paint()..color = const Color(0xff1b1f24));
          const dim = [Color(0xff4a1414), Color(0xff4a3a10), Color(0xff123a1c)];
          const lit = [Color(0xffff3b30), Color(0xffffc21a), Color(0xff2bd45a)];
          for (var i = 0; i < 3; i++) {
            c.drawCircle(Offset(0, -10 + i * 10.0), 3.8, Paint()..color = state.index == i ? lit[i] : dim[i]);
          }
          c.restore();
        default:
          throw FormatException('Unknown map shape: ${m.type}');
      }
    }
  }

  static void _dashes(Canvas c, Offset a, Offset b) {
    final p = Paint()
      ..color = _white
      ..strokeWidth = 2;
    final len = (b - a).distance;
    if (len == 0) return;
    final dir = (b - a) / len;
    for (var d = 0.0; d < len; d += 24) {
      c.drawLine(a + dir * d, a + dir * math.min(d + 12, len), p);
    }
  }
}
