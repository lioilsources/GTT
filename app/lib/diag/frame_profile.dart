import 'dart:math' as math;
import 'dart:typed_data';

/// Parts of a game frame (specs/diag.md v2 "Rozpis snímku"), in the order of the spec table.
enum FrameSection {
  input,
  box2d,
  traffic,
  trams,
  drive,
  police,
  hooks,
  coop,
  camera,
  stream,
  peds,
  hud,
  world2d,
  world3d,
  overlays,
}

/// Main isolate CPU time per frame by [FrameSection]: a moving average (EMA) and the maximum of the
/// last window. Times go in as microseconds; nothing is allocated per frame.
class FrameProfile {
  FrameProfile({this.ema = 0.05, this.windowS = 2.0});

  /// EMA weight of a new frame (`diag.perf_ema`) and the max window (`diag.perf_window_s`).
  double ema;
  double windowS;

  static final int _n = FrameSection.values.length;

  /// Microseconds of the frame being measured.
  final Int64List _cur = Int64List(_n);

  /// EMA and window max in ms, per section.
  final Float64List avgMs = Float64List(_n);
  final Float64List maxMs = Float64List(_n);
  final Float64List _winMax = Float64List(_n);

  /// The real frame interval (dt before any cut), ms.
  double frameAvgMs = 0, frameMaxMs = 0;
  double _frameWin = 0;

  /// Fixed physics steps per frame and the Box2D sub-steps used.
  double stepsAvg = 0;
  int stepsMax = 0, _stepsWin = 0, substeps = 0;

  /// Flutter's own frame timing (specs/diag.md v2 "UI a raster"), ms.
  double uiAvgMs = 0, uiMaxMs = 0, rasterAvgMs = 0, rasterMaxMs = 0;
  double _uiWin = 0, _rasterWin = 0;

  /// Share of one core the radio synthesis takes (0..1), null = the radio is not running.
  double? radioLoad;

  double _clock = 0;
  bool _first = true;
  final Stopwatch _sw = Stopwatch()..start();

  /// Microseconds since an arbitrary start; pair with [add].
  int now() => _sw.elapsedMicroseconds;

  /// Adds [us] microseconds to [s] in the current frame.
  void add(FrameSection s, int us) => _cur[s.index] += us;

  /// Microseconds of [s] in the current frame so far.
  int cur(FrameSection s) => _cur[s.index];

  /// Adds the time since [since] (a value of [now]) to [s] and returns the new now.
  int lap(FrameSection s, int since) {
    final t = _sw.elapsedMicroseconds;
    _cur[s.index] += t - since;
    return t;
  }

  /// Closes a frame: [dtS] is the real interval since the previous one, [steps] the physics steps it
  /// ran. Called at the start of the next update, so the frame includes its render.
  void endFrame(double dtS, int steps, int substeps) {
    final a = _first ? 1.0 : ema;
    _first = false;
    for (var i = 0; i < _n; i++) {
      final ms = _cur[i] / 1000;
      avgMs[i] += (ms - avgMs[i]) * a;
      if (ms > _winMax[i]) _winMax[i] = ms;
      _cur[i] = 0;
    }
    final fms = dtS * 1000;
    frameAvgMs += (fms - frameAvgMs) * a;
    _frameWin = math.max(_frameWin, fms);
    stepsAvg += (steps - stepsAvg) * a;
    _stepsWin = math.max(_stepsWin, steps);
    this.substeps = substeps;
    _clock += dtS;
    if (_clock >= windowS) _roll();
  }

  /// Drops the frame being measured (a paused frame).
  void discard() => _cur.fillRange(0, _n, 0);

  /// One Flutter frame timing ([FrameTiming] build and raster durations), ms.
  void flutterFrame(double uiMs, double rasterMs) {
    uiAvgMs += (uiMs - uiAvgMs) * ema;
    rasterAvgMs += (rasterMs - rasterAvgMs) * ema;
    _uiWin = math.max(_uiWin, uiMs);
    _rasterWin = math.max(_rasterWin, rasterMs);
  }

  void _roll() {
    _clock = 0;
    for (var i = 0; i < _n; i++) {
      maxMs[i] = _winMax[i];
      _winMax[i] = 0;
    }
    frameMaxMs = _frameWin;
    stepsMax = _stepsWin;
    uiMaxMs = _uiWin;
    rasterMaxMs = _rasterWin;
    _frameWin = 0;
    _stepsWin = 0;
    _uiWin = 0;
    _rasterWin = 0;
  }

  /// Sections by average, most expensive first.
  List<FrameSection> ranked() =>
      List.of(FrameSection.values)..sort((a, b) => avgMs[b.index].compareTo(avgMs[a.index]));

  /// The sum of the section averages (the measured part of a frame), ms.
  double get measuredMs {
    var s = 0.0;
    for (final v in avgMs) {
      s += v;
    }
    return s;
  }
}
