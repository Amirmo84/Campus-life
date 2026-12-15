import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Motion tokens. Movement runs on springs, not fixed-length curves, so an
/// animation can be grabbed mid-flight and carries on from where it is, at
/// the speed it had. Springs are given as a response time and a bounce:
/// bounce 0 is critically damped (no overshoot), the default for UI; a little
/// bounce only follows a gesture that carried momentum (a flick or a throw).
abstract final class Springs {
  /// Moving or resizing something (Apple: damping 1.0, response ≈ 0.35 s).
  static final move = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 350),
  );

  /// Settling after a flick or a drag release (damping ≈ 0.8).
  static final momentum = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 400),
    bounce: 0.2,
  );

  /// Press-down: quick, so a touch registers at once.
  static final press = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 160),
  );

  /// Release: a touch slower, with a hint of give.
  static final release = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 380),
    bounce: 0.12,
  );
}

/// A [Curve] traced from a spring released at rest, for implicit animations
/// (AnimatedContainer, AnimatedSwitcher) that take a curve. Gesture-driven
/// motion should drive a controller with a [SpringSimulation] instead, so
/// it keeps the finger's velocity.
class SpringCurve extends Curve {
  SpringCurve(this.spring, {this.duration = const Duration(milliseconds: 600)})
    : _sim = SpringSimulation(spring, 0, 1, 0);

  final SpringDescription spring;

  /// Must match the animation's duration; the spring is sampled across it.
  final Duration duration;
  final SpringSimulation _sim;

  @override
  double transformInternal(double t) =>
      _sim.x(t * duration.inMicroseconds / Duration.microsecondsPerSecond);
}

abstract final class Motion {
  /// Durations for the few transitions that stay time-based (cross-fades).
  static const fast = Duration(milliseconds: 160);
  static const normal = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);

  /// Whether to replace slides, scales and springs with plain fades.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// Whether translucent materials should be solid (accessibility contrast).
  static bool solidMaterials(BuildContext context) =>
      MediaQuery.maybeHighContrastOf(context) ?? false;
}
