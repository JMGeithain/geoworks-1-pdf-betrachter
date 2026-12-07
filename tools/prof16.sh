#!/bin/sh
# 8086 profile of the core (needs SDK, python3-unicorn, capstone):
#   SDK=... sh tools/prof16.sh file.pdf [scale256]
set -e
cd "$(dirname "$0")/.."
W=${SDK:-../pcgeos-1-sdk-v2}/.sdk-local/toolchains/watcom
export WATCOM=$W PATH=$W/binl64:$PATH INCLUDE=$W/h
mkdir -p build/prof
python3 tools/mkwatcom.py >/dev/null
cp core/pdfint.h core/pdfcore.h lib/
wcc -q -0 -ms -s -zu -zl -zld -ecc -nt=ALGORITHM -nc=CODE -Dstatic= -i=lib -i=build -fo=build/prof/core.obj build/pdfcore_w.c
printf 'format dos\noption map=build/prof/core.map, nodefaultlibs, quiet\nfile build/prof/core.obj\nname build/prof/core.exe\n' > build/prof/l.lnk
wlink @build/prof/l.lnk 2>&1 | grep -v W10 || true
python3 tools/prof16.py "${1:-dist/TEST.PDF}" ${2:-270}
