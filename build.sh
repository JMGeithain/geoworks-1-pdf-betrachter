#!/bin/sh
# Baut PDFCORE.GEO und PDFVIEW.GEO mit dem SDK pcgeos-1-sdk-v2
# (https://github.com/dnesbitt142/pcgeos-1-sdk-v2). Aufruf:
#   SDK=/pfad/zu/pcgeos-1-sdk-v2 ./build.sh
# Ergebnis in out/geo: PDFCORE.GEO (-> GEOWORKS\SYSTEM), PDFVIEW.GEO (-> WORLD)
# und die englische Fassung "PDF Viewer" PDFVIEWE.GEO (-> WORLD)
set -e
cd "$(dirname "$0")"
HERE=$(pwd)
SDK=${SDK:-$HERE/../pcgeos-1-sdk-v2}
export SDK
# 0. Programm einmal vorab bauen: die Bibliothek uebernimmt daraus das
#    Kernel-Protokoll (--kernel-reference build/pdfview/pdfview.geo)
[ -f "$SDK/build/pdfview/pdfview.geo" ] || (cd "$SDK" && perl sdk.pl build --project "$HERE/app")
# 1. Bibliothek: C-Quellen fuer Open Watcom aufbereiten (Tabellen/Strings ins
#    Segment PDFTABS), bauen, auf DS-Zugriffe pruefen
mkdir -p build
python3 tools/mkwatcom.py
cp build/pdfcore_w.c core/pdfint.h core/pdfcore.h lib/
(cd "$SDK" && perl sdk.pl build --project "$HERE/lib" --kernel-reference build/pdfview/pdfview.geo)
"$SDK/.sdk-local/toolchains/watcom/binl64/wdis" "$SDK/build/pdfcore/00-pdfcore_w.obj" > build/pdfcore.asm
sh tools/checkseg.sh build/pdfcore.asm
# 2. Programm (NASM) bauen und Symbol/Menues/Druckobjekte einsetzen
#    Hilfefenster: Text und Formatlaeufe (Chunks 0x5E/0x62 wie in icon/postbuild.pl)
python3 tools/gen_helptext.py 5e 62
(cd "$SDK" && perl sdk.pl build --project "$HERE/app")
mkdir -p out/geo
# INFO_W/INFO_H (letzte zwei Zahlen) muessen zu app/info.inc passen
perl icon/postbuild.pl "$SDK/build/pdfview/pdfview.geo" out/geo/PDFVIEW.GEO icon 640 460 420 252
cp "$SDK/build/pdfcore/pdfcore.geo" out/geo/PDFCORE.GEO
# 3. Englische Fassung "PDF Viewer": gleiche Quellen mit %define LANG_EN,
#    eigener Name/Token, englische Hilfe und Menues (PDF_LANG=en)
rm -rf build/app_en && cp -r app build/app_en
echo '%define LANG_EN' > build/app_en/lang.inc
sed -e 's/"name": "pdfview"/"name": "pdfviewe"/' -e 's/"long_name": "PDF Betrachter"/"long_name": "PDF Viewer"/' \
    -e 's/"token": "PDFV"/"token": "PDFE"/' app/project.json > build/app_en/project.json
python3 tools/gen_helptext.py 5e 62 en
(cd "$SDK" && perl sdk.pl build --project "$HERE/build/app_en")
PDF_LANG=en perl icon/postbuild.pl "$SDK/build/pdfviewe/pdfviewe.geo" out/geo/PDFVIEWE.GEO icon 640 460 420 252
python3 tools/gen_helptext.py 5e 62
ls -l out/geo
