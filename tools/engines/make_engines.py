"""The garage cars' engines for Engine Simulator (engine-sim-community 0.3.0, MIT), and the render of their
sound loops. Each engine starts from one bundled with the simulator (credited below) and gets the turbo
its real car has. Usage:

    python tools/engines/make_engines.py <path to the unzipped engine-sim-community folder>

Writes the engine files into <sim>/assets/engines/doodle/ (and keeps copies here), then renders each one with
engine-sim-export into <sim>/../doodle_render/<car>/.
"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))

# car: (source engine file, new name, turbo block or None, render rpm max)
TURBOS = {
    # Nissan RB26DETT: two small turbos side by side (twin T25s), an aftermarket blow-off (the film car)
    'r34': ('custom/nissan_rb26dett_i6.mr', 'Nissan RB26DETT (twin turbo)', '''
    engine.add_forced_induction(
        turbocharger(
            arrangement: "twin",
            compressor_diameter: 46 * units.mm,
            compressor_flow: 0.14 * units.kg / units.sec,
            turbine_ar: 0.64,
            bearings: "ball",
            boost: 70 * units.kPa,
            blowoff_valve: true,
            blowoff_type: "atmospheric",
            boost_control: "electronic",
            wastegate: "internal",
            whistle_pitch: 1.15,
            compressor_inlet: "open",
            intercooler_effectiveness: 0.7,
            charge_volume: 6.0 * units.L
        )
    )
''', 8000),
    # Nissan SR20DET: one T28, a drift car's open filter and loud blow-off
    's14': ('custom/sr20de.mr', 'Nissan SR20DET (turbo)', '''
    engine.add_forced_induction(
        turbocharger(
            arrangement: "single",
            compressor_diameter: 48 * units.mm,
            compressor_flow: 0.19 * units.kg / units.sec,
            turbine_ar: 0.64,
            bearings: "journal",
            boost: 60 * units.kPa,
            blowoff_valve: true,
            blowoff_type: "atmospheric",
            boost_control: "spring",
            wastegate: "internal",
            whistle_pitch: 1.25,
            compressor_inlet: "open",
            intercooler_effectiveness: 0.65,
            charge_volume: 4.5 * units.L
        )
    )
''', 7000),
    # Mitsubishi 4G63T: a TD05 on a rally-bred engine (a silenced inlet: open or airbox, it hissed over the engine)
    'evo': ('kaii/evo_4g63.mr', 'Mitsubishi 4G63T (turbo)', '''
    engine.add_forced_induction(
        turbocharger(
            arrangement: "single",
            compressor_diameter: 52 * units.mm,
            compressor_flow: 0.24 * units.kg / units.sec,
            turbine_ar: 0.7,
            bearings: "journal",
            boost: 100 * units.kPa,
            blowoff_valve: true,
            blowoff_type: "atmospheric",
            boost_control: "electronic",
            wastegate: "internal",
            whistle_pitch: 1.0,
            compressor_inlet: "silenced",
            intercooler_effectiveness: 0.7,
            charge_volume: 5.0 * units.L
        )
    )
''', 7500),
    # Volvo Polestar 1's petrol half: a refined 2.0 turbo four, factory airbox, soft recirculating valve
    # (its electric whine is laid over the loops afterwards: tools/engines/hybrid_whine.py)
    'polestar': ('kaii/evo_4g63.mr', 'Polestar 1 (2.0 turbo four, hybrid)', '''
    engine.add_forced_induction(
        turbocharger(
            arrangement: "single",
            compressor_diameter: 50 * units.mm,
            compressor_flow: 0.22 * units.kg / units.sec,
            turbine_ar: 0.55,
            bearings: "ball",
            boost: 90 * units.kPa,
            blowoff_valve: true,
            blowoff_type: "recirculating",
            boost_control: "electronic",
            wastegate: "internal",
            wastegate_off_boost: "open",
            whistle_pitch: 0.9,
            compressor_inlet: "silenced",
            intercooler_effectiveness: 0.75,
            charge_volume: 5.0 * units.L
        )
    )
''', 6500),
    # Ford Mustang GT (drift build): a big naturally aspirated cross-plane V8, the LS standing in for the Coyote
    'mustang': ('atg-video-2/07_gm_ls.mr', 'Ford 5.0 V8 (Mustang GT)', None, 6500),
    # Shelby GT500: the supercharged V8
    'shelby': ('forced-induction/gm_ls_supercharged.mr', 'Ford 5.8 supercharged V8 (Shelby GT500)', None, 6500),
    # Datsun 240K GT: a carburettor-era straight six (the M52's six standing in for the L-series)
    'datsun': ('bmw/M52B28.mr', 'Nissan L-series straight six (240K GT)', None, 6500),
    # Doro (pickup): a work truck's big-block V8, lazy and low (a long-stroke 7.4 truck engine, not the LS)
    'pickup': ('chevrolet/chev_truck_454.mr', 'Chevrolet 454 big-block truck V8 (Doro)', None, 6500),
    # Hayate (buggy): a light racer's high-revving naturally aspirated four (VTEC, 8400 rpm redline)
    'buggy': ('atg-video-1/05_honda_vtec.mr', 'Honda B18C VTEC four (Hayate)', None, 8000),
}


# Further changes to the bundled engines, per car (find, replace). The 4G63's exhaust was set barely audible
# (0.05), so once levelled the turbo's air noise was turned up with it: a hiss on the Evo and the Polestar.
# The engines' own noise is turned down as the RB26 has it (an unset engine has it at full).
TWEAKS = {
    'evo': [('audio_volume: 0.5 * 0.1,', 'audio_volume: 1.5,'),
            ('name: "Mitsubishi 4G63 EVO Tune",', 'name: "Mitsubishi 4G63 EVO Tune",\n        jitter: 0.3,\n        noise: 0.1,'),
            # (a muffler as the Supra's: the bundled one let the turbo's air through at high revs)
            ('sound-library/smooth/smooth_35.wav', '../es/sound-library/new/mild_exhaust.wav')],
    'polestar': [('audio_volume: 0.5 * 0.1,', 'audio_volume: 1.0,'),
                 ('name: "Mitsubishi 4G63 EVO Tune",', 'name: "Mitsubishi 4G63 EVO Tune",\n        jitter: 0.2,\n        noise: 0.05,')],
    'datsun': [('name: "BMW M52B28",', 'name: "BMW M52B28",\n        jitter: 0.3,\n        noise: 0.1,')],
}


def build(sim):
    src_root = os.path.join(sim, 'assets', 'engines')
    out_dir = os.path.join(src_root, 'doodle')
    os.makedirs(out_dir, exist_ok=True)
    os.makedirs(os.path.join(HERE, 'mr'), exist_ok=True)
    made = {}
    for car, (src, name, turbo, rpm_max) in TURBOS.items():
        text = open(os.path.join(src_root, src), encoding='utf-8').read()
        if turbo:
            marker = '    function timing_curve('
            i = text.index(marker)
            text = text[:i] + '    // Forced induction (added for Doodle Drift)' + turbo + '\n' + text[i:]
        for a, b in TWEAKS.get(car, []):
            n = text.count(a)
            assert n >= 1, (car, a)
            text = text.replace(a, b)
        # (the sound library paths are relative to the engine's folder: the same depth, so they still work)
        path = os.path.join(out_dir, car + '.mr')
        open(path, 'w', encoding='utf-8').write(
            '// Doodle Drift: %s, from engine-sim-community\'s %s (MIT).\n' % (name or 'as bundled', src) + text)
        shutil.copy(path, os.path.join(HERE, 'mr', car + '.mr'))
        made[car] = (path, rpm_max)
    return made


def render(sim, made, only=None):
    exe = os.path.join(sim, 'engine-sim-export.exe')
    out = os.path.join(os.path.dirname(sim), 'doodle_render')
    for car, (path, rpm_max) in made.items():
        if only and car not in only:
            continue
        cmd = [exe, '--script', path, '--out', os.path.join(out, car), '--clips', 'idle,onload,offload',
               '--rpm-min', '1000', '--rpm-max', str(rpm_max), '--rpm-step', '1000', '--formats', 'wav',
               '--wav-bits', '16', '--listener', 'behind', '--loop-length', '3.0', '--normalize', 'set']
        print(car, '...', flush=True)
        r = subprocess.run(cmd, cwd=sim, capture_output=True, text=True)
        print(r.stdout[-600:], r.stderr[-400:])


if __name__ == '__main__':
    sim = sys.argv[1]
    made = build(sim)
    render(sim, made, sys.argv[2:] or None)
