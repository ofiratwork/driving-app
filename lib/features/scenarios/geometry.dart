import 'dart:math' as math;

/// A point in scenario world units (the world is 400 units wide, y grows down).
class Vec {
  const Vec(this.x, this.y);
  final double x;
  final double y;

  double distanceTo(Vec o) => math.sqrt((x - o.x) * (x - o.x) + (y - o.y) * (y - o.y));

  static Vec fromJson(Object? j) {
    final l = j! as List;
    return Vec((l[0] as num).toDouble(), (l[1] as num).toDouble());
  }

  @override
  String toString() => 'Vec($x, $y)';
}

/// Position and heading (radians, 0 = pointing right, clockwise because y is down).
class Pose {
  const Pose(this.x, this.y, this.angle);
  final double x;
  final double y;
  final double angle;
  Vec get pos => Vec(x, y);
}

/// A polyline that a car or pedestrian follows, measured by arc length.
class PathGeom {
  PathGeom(this.points) : assert(points.length >= 2) {
    _cum = [0];
    for (var i = 1; i < points.length; i++) {
      _cum.add(_cum[i - 1] + points[i].distanceTo(points[i - 1]));
    }
  }

  final List<Vec> points;
  late final List<double> _cum;

  double get length => _cum.last;

  /// Builds a path from JSON segments: `{"p":[x,y]}` adds a point and
  /// `{"arc":[cx,cy,r,a0,a1,stepDeg]}` adds points along a circular arc (degrees).
  factory PathGeom.fromJson(List<dynamic> segments) {
    final pts = <Vec>[];
    for (final s in segments) {
      final m = s as Map<String, dynamic>;
      if (m.containsKey('p')) {
        pts.add(Vec.fromJson(m['p']));
      } else if (m.containsKey('arc')) {
        final a = (m['arc'] as List).map((e) => (e as num).toDouble()).toList();
        pts.addAll(arc(a[0], a[1], a[2], a[3], a[4], a[5]));
      } else {
        throw FormatException('Unknown path segment: $m');
      }
    }
    return PathGeom(pts);
  }

  static List<Vec> arc(double cx, double cy, double r, double a0, double a1, double step) {
    final n = ((a1 - a0).abs() / step.abs()).ceil();
    return [
      for (var i = 0; i <= n; i++)
        Vec(
          cx + r * math.cos((a0 + (a1 - a0) * i / n) * math.pi / 180),
          cy + r * math.sin((a0 + (a1 - a0) * i / n) * math.pi / 180),
        ),
    ];
  }

  Pose at(double s) {
    s = s.clamp(0, length);
    var i = 1;
    while (i < _cum.length - 1 && _cum[i] < s) {
      i++;
    }
    final a = points[i - 1], b = points[i];
    final seg = (_cum[i] - _cum[i - 1]) == 0 ? 1 : _cum[i] - _cum[i - 1];
    final t = (s - _cum[i - 1]) / seg;
    return Pose(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, math.atan2(b.y - a.y, b.x - a.x));
  }

  /// Arc length of the path point closest to [p] (1-unit resolution).
  double nearest(Vec p) {
    var best = 0.0, bd = double.infinity;
    for (var s = 0.0; s <= length; s += 1) {
      final d = at(s).pos.distanceTo(p);
      if (d < bd) {
        bd = d;
        best = s;
      }
    }
    return best;
  }

  /// Fraction 0..1 of the path closest to [p].
  double fractionNear(Vec p) => length == 0 ? 0 : nearest(p) / length;
}
