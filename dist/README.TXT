PDF Viewer for GeoWorks Ensemble 1.* - Version 1.1 (English edition)

Installation (exit GeoWorks properly first):
  PDFCORE.GEO   ->  GEOWORKS\SYSTEM
  PDFVIEWE.GEO  ->  GEOWORKS\WORLD
  TEST.PDF      ->  GEOWORKS\DOCUMENT
  TEST15.PDF    ->  GEOWORKS\DOCUMENT  (same file as PDF 1.5)
  BILDER.PDF    ->  GEOWORKS\DOCUMENT  (four JPEG images, colour and grey)
  BILDER2.PDF   ->  GEOWORKS\DOCUMENT  (JPEG and PNG with transparency)

PDFCORE.GEO is shared with the German edition (PDFVIEW.GEO,
"PDF Betrachter"); both editions can be installed side by side.

File menu: Open (the GeoWorks dialog as in GeoWrite), Close,
  About PDF Viewer. Help menu: PDF Viewer Help.
About and Help close with their button or ESC (About also with Enter).
In the Open dialog: a click selects, a double click or "Open" opens,
Cancel or ESC closes it. It starts in GEOWORKS\DOCUMENT.

Mouse:
  Bar above the page: file, page, zoom and the buttons First, Back,
  Next, Last, - and + (zoom)
  Scroll bars and mouse wheel: as in GeoWrite

Keyboard (keypad):
  9 / 3      previous / next page (also p / n and space)
  7 / 1      first / last page
  + / -      zoom

Edit / Page text shows the text of the current page; Copy and Copy all
put it on the clipboard.

Images: 16 colours (dithered), true colour with 64K/TrueColor drivers,
JPEG, transparency. Progressive and CMYK JPEG still appear as grey
placeholders. PDF 1.5+ files with XRef streams are not supported yet.

Opening PDF files by double click in GeoManager:
  Add to GEOWORKS\GEOS.INI in the section [fileManager]
  (if filenameTokens already exists, only add the line *.PDF):

  [fileManager]
  filenameTokens = {
  *.PDF = "PDFE",0,"PDFE",0
  }

  The first entry is the icon, the second the program that starts.
  PDFVIEWE.GEO must be in WORLD. Then restart GeoWorks. Close the
  PDF Viewer before that.

Note: the Open dialog's own texts (drive, folder list) come from
GeoWorks itself, so on a German GeoWorks they stay German.

2026 (c) by Moellerjaner - Johannes Moeller, Syhra
Written with the pcgeos-1-sdk-v2 (NASM and Open Watcom).
Test files from the FreeGEOS PDF viewer by Jirka Kunze.
