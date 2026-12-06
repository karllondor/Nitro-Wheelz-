extends RefCounted
class_name NitroEngineStart
## Issue #109 Synth 2.0: engine start-up, OFF -> CRANKING -> CATCH -> RUNNING.
## A run starts with the engine OFF:
## - the engine, exhaust and turbo are silent and the drive torque is zero;
## - tyres, impacts and the UI keep working.
## The first intentional throttle press while the car may move (after any countdown or lesson freeze) ignites it:
## - starter cranking;
## - the first firings catch and follow held throttle; a released pedal has no rev flare;
## - the engine is RUNNING. Forward and reverse drive torque are released only then.
## Releasing the throttle while cranking does not abort and does not launch: the engine catches and idles.
## Later throttle presses never restart it.
## Deterministic: advanced only by the fixed physics tick (no wall clock, no randomness). The total time is the
## same for every car, so a LAN round stays fair; only the sound differs per car (engine.start in the profile).
## There is no stalling and no fuel model.

enum Phase { OFF, CRANKING, CATCH, RUNNING }

## Shared timing (s). CRANKING + CATCH = 0.95 s, inside the owner's 0.7-1.2 s.
const CRANK_S: float = 0.60
const CATCH_S: float = 0.35
const IGNITE_GAS: float = 0.05     # same threshold that starts a solo run clock

var phase: int = Phase.OFF
var t: float = 0.0                 # time spent in the current phase
var ignitions: int = 0             # how often the engine was started (one per fresh run)

func reset() -> void:
    phase = Phase.OFF
    t = 0.0

## Engine already running (garage preview, tests that do not exercise the start, LAN late join).
func force_running() -> void:
    phase = Phase.RUNNING
    t = 0.0

func running() -> bool:
    return phase == Phase.RUNNING

## 0 until RUNNING; the race also gates reverse propulsion and retains service braking.
func torque_gate() -> float:
    return 1.0 if phase == Phase.RUNNING else 0.0

## Progress 0..1 of the current phase (CRANKING / CATCH), 1 otherwise.
func progress() -> float:
    match phase:
        Phase.CRANKING:
            return clampf(t/CRANK_S, 0.0, 1.0)
        Phase.CATCH:
            return clampf(t/CATCH_S, 0.0, 1.0)
    return 1.0

## One fixed physics tick. `gas` is the raw player throttle; `may_move` is false while the car is frozen
## (countdown, lesson schematic, pause): nothing ignites or advances then.
func tick(gas: float, may_move: bool, dt: float) -> int:
    if not may_move:
        return phase
    match phase:
        Phase.OFF:
            if gas > IGNITE_GAS:
                phase = Phase.CRANKING
                t = 0.0
                ignitions += 1
        Phase.CRANKING:
            t += dt
            if t >= CRANK_S:
                phase = Phase.CATCH
                t -= CRANK_S
        Phase.CATCH:
            t += dt
            if t >= CATCH_S:
                phase = Phase.RUNNING
                t = 0.0
    return phase

static func phase_name(p: int) -> String:
    return ["OFF", "CRANKING", "CATCH", "RUNNING"][clampi(p, 0, 3)]
