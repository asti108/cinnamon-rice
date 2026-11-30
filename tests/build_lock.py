#!/usr/bin/python3
"""Build lock = runtime packages + what compiling Quickshell needs (by conda metadata),
without Qt's LLVM/clang (only used by Qt's own doc/translation tools).
usage: build_lock.py ENV FULL_BUILD_LOCK RUNTIME_LOCK OUT"""
import glob, json, os, re, sys
ENV, FULL, RT, OUT = sys.argv[1:5]
meta = {json.load(open(f))["name"]: json.load(open(f)) for f in glob.glob(os.path.join(ENV, "conda-meta/*.json"))}
SKIP = re.compile(r"^(libllvm\d+|libclang.*|llvm.*)$")
def closure(roots):
    seen, st = set(), list(roots)
    while st:
        n = st.pop()
        if n in seen or n not in meta or SKIP.match(n):
            continue
        seen.add(n)
        st += [d.split()[0] for d in meta[n].get("depends", [])]
    return seen
name_of = lambda l: re.sub(r"-[^-]+-[^-]+\.(conda|tar\.bz2)$", "", l.rsplit("/", 1)[1].split("#")[0])
rt = {name_of(l) for l in open(RT) if l.startswith("http")}
keep = rt | closure(["qt6-main", "cxx-compiler", "c-compiler", "cmake", "ninja", "pkg-config", "cli11", "spirv-tools", "libdrm",
                     "libxcb", "xcb-util-cursor", "libgl-devel", "libegl-devel", "libopengl-devel", "libglx-devel"])
lines = open(FULL).read().splitlines()
out = [l for l in lines if not l.startswith("http") or name_of(l) in keep]
open(OUT, "w").write("\n".join(out) + "\n")
print(f"build packages: {sum(1 for l in out if l.startswith('http'))} of {sum(1 for l in lines if l.startswith('http'))}")
