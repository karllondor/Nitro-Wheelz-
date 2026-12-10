extends RefCounted
## Engine-only differences against QA v0.1.69. null restores the source default.
const PATCHES := {
    "a86_kaiju": {
        "low_voice": {
            "level": 2.75,
            "jet": 28,
            "muffle_size": 1.2,
            "pipe": 3.5,
            "ring": 1.2,
            "bass": 0.4,
            "body": 0.25,
            "ticks": 1.3,
            "_why": "Synth 2.0 low voice: a big V8 muffler (larger chambers, lower colour); stronger pipe / tail ring keep the cross-plane burble (between-firing harmonics measured against a real warm cross-plane V8 idle). v4: its firing note already sits on the muffler boom, so less boom (bass) and pipe body than an I4 (real V8 idles: 91-96 % below 150 Hz, 3-6 % at 150-400 Hz; more body would lift a firing harmonic over the cross-plane burble); louder valve ticks over a quieter jet, the lifter tick on top of the rumble (the real clips' 2.5-6 kHz band is impulsive); level 3.2 -> 2.75 keeps the idle peaks under 0.5"
        }
    },
    "a86_kitsune": {
        "low_voice": {
            "muffle_size": 0.85,
            "_why": "Synth 2.0 low voice: muffler chamber size (x the base lengths) gives this car its own exhaust colour"
        }
    },
    "e30_blessed": {
        "low_voice": {
            "level": 2.15,
            "jet": 23,
            "muffle_size": 1.12,
            "bass": 0.8,
            "_why": "Synth 2.0 low voice: muffler chamber size (x the base lengths) gives this car its own exhaust colour. v4: a little less boom (bass), the I6 firing note sits closer to it than an I4 idle"
        }
    },
    "lada_13b": {
        "low_voice": {
            "muffle_size": 0.9,
            "_why": "Synth 2.0 low voice: muffler chamber size (x the base lengths) gives this car its own exhaust colour"
        },
        "bank_lag_m": 0.08
    },
    "lada_n20": {
        "low_voice": {
            "muffle_size": 0.95,
            "_why": "Synth 2.0 low voice: muffler chamber size (x the base lengths) gives this car its own exhaust colour"
        }
    },
    "ryu32_v8": {
        "low_voice": {
            "level": 2.95,
            "jet": 26,
            "muffle_size": 1.3,
            "pipe": 3.5,
            "ring": 1.2,
            "bass": 0.4,
            "body": 0.25,
            "ticks": 1.3,
            "_why": "Synth 2.0 low voice: a big V8 muffler (larger chambers, lower colour); stronger pipe / tail ring keep the cross-plane burble (between-firing harmonics measured against a real warm cross-plane V8 idle). v4: its firing note already sits on the muffler boom, so less boom (bass) and pipe body than an I4 (real V8 idles: 91-96 % below 150 Hz, 3-6 % at 150-400 Hz; more body would lift a firing harmonic over the cross-plane burble); louder valve ticks over a quieter jet, the lifter tick on top of the rumble (the real clips' 2.5-6 kHz band is impulsive)"
        },
        "jet": null
    }
}
