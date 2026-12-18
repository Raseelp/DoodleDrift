# Engine sounds

Each garage car has its own engine sound, rendered with Engine Simulator
(engine-sim-community 0.3.0, MIT licence: `ENGINE-SIM-LICENSE.txt`, from
https://github.com/kadaxo/engine-sim-community-ultimate, release v0.3.0, Windows zip SHA256
33d990ebf9b2436b36ec5ce27116da7937e77b44ba5576c342b57d779423ec80).

- `make_engines.py <sim folder> [cars]` writes the nine engines (`mr/`) and renders their loops.
  - Each engine starts from one bundled with the simulator, and gets the turbo its real car has:
    - R34: `custom/nissan_rb26dett_i6.mr` plus twin turbos.
    - S14: `custom/sr20de.mr` plus a single turbo (SR20DET).
    - Evo: `kaii/evo_4g63.mr` plus a TD05-style turbo with an external wastegate.
    - Polestar: the same 4G63 base, with a refined turbo and a recirculating valve.
    - Mustang GT: `atg-video-2/07_gm_ls.mr` (a big cross-plane V8 standing in for the Coyote 5.0).
    - Shelby GT500: `forced-induction/gm_ls_supercharged.mr` (the same V8, supercharged).
    - Datsun 240K: `bmw/M52B28.mr` (a straight six standing in for the L-series).
    - Doro (pickup): `chevrolet/chev_truck_454.mr` (a big-block truck V8, lazy and low; rendered to 6500 rpm).
    - Hayate (buggy): `atg-video-1/05_honda_vtec.mr` (the Honda B18C VTEC four, high-revving; rendered to 8000 rpm).
  - It renders loops at full throttle and with the throttle shut, every 1000 rpm, heard from behind.
- `install_sounds.py <render folder> [cars]` copies the loops into `sounds/engines/<car>/` and levels them:
  - full throttle at -10 dB RMS, throttle shut at -16 dB, idle at -14 dB;
  - the Polestar's electric motor whine is laid over its loops.

The simulator itself is not part of the project: download it again to re-render.

Engine starts (the starter cranking, then catching): rendered with `--clips startup --starter-rpm 250` (the 4G63s with `--crank-throttle 0.15`), cut with `install_starts.py` into `sounds/engines/<car>/start.wav`.
