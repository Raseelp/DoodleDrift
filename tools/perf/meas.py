# python meas.py <seconds> <label>: fps histogram from SurfaceFlinger timestats + busiest threads of the game
import subprocess, sys, time, os, re
A = os.path.expandvars(r"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe")
def sh(*c): return subprocess.run([A, "shell"] + list(c), capture_output=True, text=True).stdout
secs = float(sys.argv[1]); label = sys.argv[2]
pid = sh("pidof", "dev.raseel.doodledrift").strip()
sh("dumpsys", "SurfaceFlinger", "--timestats", "-clear", "-enable")
top = subprocess.Popen([A, "shell", "top", "-H", "-b", "-d", str(max(1, int(secs) - 1)), "-n", "2", "-p", pid, "-o", "TID,%CPU,CPU,NAME"], stdout=subprocess.PIPE, text=True)
time.sleep(secs)
out = sh("dumpsys", "SurfaceFlinger", "--timestats", "-dump")
tout = top.communicate()[0]
blocks = out.split("layerName = ")
for b in blocks:
    if b.startswith("SurfaceView[dev.raseel.doodledrift") and "BLAST" in b.split("\n")[0]:
        fps = re.search(r"averageFPS = ([\d.]+)", b).group(1)
        h = re.search(r"present2present histogram is as below:\n(.*)\n", b).group(1)
        hist = {int(k): int(v) for k, v in re.findall(r"(\d+)ms=(\d+)", h) if int(v) > 0}
        p2a = re.search(r"post2acquire histogram is as below:\n(.*)\n", b).group(1)
        p2a = {int(k): int(v) for k, v in re.findall(r"(\d+)ms=(\d+)", p2a) if int(v) > 0}
        tot = sum(hist.values())
        print(f"{label}: avg {fps} fps, frames {tot}; frame gaps(ms:count) {hist}")
        print(f"   GPU-after-post(ms:count) {p2a}")
        break
last = tout.strip().split("\n\n")[-1] if tout else ""
rows = [l for l in tout.splitlines() if re.match(r"\s*\d+\s+[\d.]+\s+\d+\s+", l)]
rows = rows[len(rows)//2:] if rows else []
rows.sort(key=lambda l: -float(l.split()[1]))
print("   threads %CPU:", "; ".join(" ".join(r.split()[1:2] + r.split()[3:]) for r in rows[:7]))
