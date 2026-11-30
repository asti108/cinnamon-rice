#!/usr/bin/python3
"""Compute which conda packages the Quickshell runtime really needs (ELF closure).

usage: runtime_closure.py ENV QUICKSHELL_BINARY FULL_RUNTIME_LOCK OUT_LOCK
Follows DT_NEEDED with RUNPATH/RPATH ($ORIGIN aware) from the binary, every Qt plugin and QML
plugin, and the libraries Qt/FFmpeg dlopen() at runtime. Packages that own none of those files
(LLVM/clang for Qt's tools, OpenVINO/Intel drivers for FFmpeg filters, SQL/print plugins...) are
left out of the runtime lock.
"""
import glob, json, os, re, subprocess, sys

ENV, QS, FULL, OUT = sys.argv[1:5]
meta, owner = {}, {}
for f in glob.glob(os.path.join(ENV, "conda-meta/*.json")):
    d = json.load(open(f))
    meta[d["name"]] = d
    for p in d.get("files", []):
        owner[p] = d["name"]

def dyn(path):
    out = subprocess.run(["readelf", "-d", path], capture_output=True, text=True).stdout
    need = re.findall(r"\(NEEDED\).*\[(.+?)\]", out)
    rp = re.findall(r"\((?:RUNPATH|RPATH)\).*\[(.+?)\]", out)
    dirs = []
    for r in rp:
        for d in r.split(":"):
            dirs.append(d.replace("$ORIGIN", os.path.dirname(path)).replace("${ORIGIN}", os.path.dirname(path)))
    return need, dirs

def resolve(so, dirs):
    for d in dirs + [os.path.join(ENV, "lib"), os.path.join(ENV, "lib/pulseaudio")]:
        p = os.path.join(d, so)
        if os.path.exists(p) and os.path.realpath(p).startswith(os.path.realpath(ENV)):
            return p
    return None

starts = [QS]
for pat in ["lib/qt6/plugins/platforms/libqxcb.so", "lib/qt6/plugins/xcbglintegrations/*.so", "lib/qt6/plugins/imageformats/*.so",
            "lib/qt6/plugins/iconengines/*.so", "lib/qt6/plugins/tls/*.so", "lib/qt6/plugins/multimedia/*.so",
            "lib/qt6/plugins/platforminputcontexts/*.so", "lib/qt6/plugins/platformthemes/*.so",
            "lib/qt6/plugins/networkinformation/*.so", "lib/qt6/qml/**/*.so"]:
    starts += glob.glob(os.path.join(ENV, pat), recursive=True)
DLOPEN = ["libdbus-1.so.3", "libssl.so.3", "libcrypto.so.3", "libxcb-cursor.so.0", "libGL.so.1", "libEGL.so.1", "libGLX.so.0",
          "libOpenGL.so.0", "libGLESv2.so.2", "libva.so.2", "libva-drm.so.2", "libva-x11.so.2", "libvdpau.so.1", "libpulse.so.0",
          "libpulse-simple.so.0", "libasound.so.2", "libX11-xcb.so.1", "libXcursor.so.1", "libgbm.so.1", "libdrm.so.2",
          "libvulkan.so.1", "libfontconfig.so.1", "libfreetype.so.6", "libxkbcommon-x11.so.0", "libsecret-1.so.0", "libgtk-3.so.0"]
starts += [p for p in (resolve(s, []) for s in DLOPEN) if p]

seen, missing, stack = set(), set(), list(starts)
while stack:
    p = stack.pop()
    rp = os.path.realpath(p)
    if rp in seen:
        continue
    seen.add(rp)
    need, dirs = dyn(rp)
    for so in need:
        r = resolve(so, dirs)
        if r:
            stack.append(r)
        elif not re.match(r"(libc|libm|libdl|libpthread|librt|ld-linux|libresolv|libutil|libanl)[.-]", so):
            missing.add(so)

keep = {owner[os.path.relpath(p, os.path.realpath(ENV))] for p in seen if os.path.relpath(p, os.path.realpath(ENV)) in owner}
# runtime data that is not an ELF file
keep |= {n for n in meta if n in ("xkeyboard-config", "ca-certificates", "fontconfig", "qt6-main", "qt6-multimedia")
         or n.startswith(("font-ttf-", "fonts-conda-", "libgcc", "libstdcxx", "_openmp_mutex", "libgomp", "libglvnd", "libegl", "libgl",
                          "libopengl", "libglx", "libgles"))}
keep = {n for n in keep if not n.endswith(("-devel", "-devel_linux-64"))}
lines = open(FULL).read().splitlines()
out = []
for l in lines:
    if not l.startswith("http"):
        out.append(l)
        continue
    fn = l.rsplit("/", 1)[1].split("#")[0]
    name = re.sub(r"-[^-]+-[^-]+\.(conda|tar\.bz2)$", "", fn)
    if name in keep:
        out.append(l)
open(OUT, "w").write("\n".join(out) + "\n")
print(f"{len(seen)} ELF files, unresolved outside env (system libs): {sorted(missing)}")
print(f"runtime packages: {sum(1 for l in out if l.startswith('http'))} of {sum(1 for l in lines if l.startswith('http'))}")
