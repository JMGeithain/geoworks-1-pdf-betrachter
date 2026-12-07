#!/usr/bin/perl
# Post-build step for the PDF-Betrachter (pcgeos-1-sdk-v2, ensemble12 backend):
#  * menu "Datei" (GenInteraction + GenTriggers) in the interface block (res 3),
#    built like the menus of the GeoWorks 1.28 Notizblock (NOTEPAD.GEO)
#  * menu "Hilfe" with a real help window (as GeoZeit), text from
#    out/help_*.bin (tools/gen_helptext.py, run from the project folder)
#  * application icon (moniker list + six bitmap resources), like Schnecke
# usage: postbuild.pl in.geo out.geo icon_dir width height
use strict; use warnings;
use lib (($ENV{SDK} || "../pcgeos-1-sdk-v2") . "/tools/lib");
use PCGEOS::Geos1::Format qw(from_bytes);
use PCGEOS::Geos1::Writer qw(build_geode);
use PCGEOS::Ensemble12::Objects qw(object_block text_moniker SAME_BLOCK);
my ($in,$out,$dir,$w,$h,$iw,$ih)=@ARGV; die "usage: postbuild.pl in out icondir w h info_w info_h\n" unless $ih;
sub slurp {open my $f,'<:raw',$_[0] or die "$_[0]: $!"; local $/; <$f>}
sub set16 {my ($r,$at,$v)=@_; substr($$r,$at,2)=pack('v',$v)}
sub base {my ($ord,%o)=@_; pack('v14',0x3000,$ord,0,8,0,0,@{$o{sibling}//[0,0]},@{$o{child}//[0,0]},$o{moniker}//0,$o{accel}//0,$o{hints}//0,$o{states}//0xc000)}
# English version "PDF Viewer": PDF_LANG=en (build.sh) translates the monikers
my %EN=("\x85ffnen..."=>'Open...',"Schlie\xa7en"=>'Close',"Info \x9fber PDF-Betrachter"=>'About PDF Viewer',
  'Erste'=>'First',"Zur\x9fck"=>'Back','Weiter'=>'Next','Letzte'=>'Last','Hilfe'=>'Help',
  'Hilfe zum PDF-Betrachter'=>'PDF Viewer Help','Seite hoch'=>'Page up','Seite runter'=>'Page down',
  'Bearbeiten'=>'Edit',"PDF-Dokument zum \x85ffnen w\x8ahlen"=>'Choose a PDF document to open',
  "\x85ffnen"=>'Open','Abbruch'=>'Cancel','Text der Seite'=>'Page text','Alles kopieren'=>'Copy all',
  'Kopieren'=>'Copy');
my $LANG_EN=($ENV{PDF_LANG}//'') eq 'en';
sub moniker {my ($text,$mn)=@_; if ($LANG_EN) {die "no English text for '$text'\n" unless exists $EN{$text} || $text=~/^[-+]$|^OK$/; $text=$EN{$text}//$text}
  pack('vvCC',1,0,0,$mn//0xff).$text."\0"}
my $g=from_bytes(slurp($in),$in);
my @res=map {{data=>$_->{data},flags=>$_->{flags},relocations=>[map {[$_->{info},$_->{extra},$_->{offset}]} @{$_->{relocations}}]}} @{$g->{resources}};
die "expected the 5 ensemble12 resources\n" unless @res==5;
# the app keeps its variables from DGROUP offset 0xA0 on: the method table
# (0x52 + 6 bytes per method) must end below that
my $nm=ord(substr($res[1]{data},0x46,1));
die "too many methods ($nm): method table would overlap the variables at 0xA0\n" if 0x52+6*$nm>0xA0;
my $title=$g->{long_name}; my $token=pack('H*',substr($g->{token_hex},0,8));

# ---- interface block (resource 3): primary, title, view as the SDK builds them ----
my ($primary_h,$title_h,$view_h,$app_h)=(0x24,0x26,0x28,0x24);
my $primary=base(88,sibling=>[$app_h|1,0x1004],child=>[$view_h,SAME_BLOCK],moniker=>$title_h)."\0" x 5;
set16(\$primary,0x1c,0x22); set16(\$primary,0x1e,0x80);
my $mkview=sub {my $sib=shift; my $v=base(75,sibling=>$sib); $v.="\0" x (71-length($v));
  my %f=(0x20=>1,0x24=>1,0x2a=>15,0x2e=>0x8000,0x32=>$w,0x34=>$h,0x36=>$w,0x38=>$h,0x3a=>10,0x3c=>10,0x3e=>20,0x40=>15,0x44=>0x1000);
  set16(\$v,$_,$f{$_}) for keys %f; substr($v,0x46,1)=pack('C',1); $v};
my $check=object_block(3,{$primary_h=>[$primary,3],$title_h=>[text_moniker($title),2],$view_h=>[$mkview->([$primary_h|1,SAME_BLOCK]),7]},6);
die "interface block differs from the SDK build - layout assumption broken\n" unless $check eq $res[3]{data};

# ---- menus "Datei" and "Hilfe" ----
# Datei: MOTIF.GEO maps hint 0x4047 to "group belongs in the file menu" (as
# 0x4049 does for the window menu of GeoManager). Our group (Oeffnen,
# Schliessen, Info) and the PrintControl of the spool library (import 2,
# Drucken..., Faxen...) both carry it; Motif builds one "Datei" menu from
# them and adds Verlassen. Hilfe: own menu.
# GEOS 1 character set: 0x85 = O-umlaut, 0xA7 = sharp s
# the primary starts with the button bar (0xA4), then the view
my $primary2=$primary; substr($primary2,16,4)=pack('vv',0xa4,SAME_BLOCK);
my %chunks=($primary_h=>[$primary2,3],$title_h=>[text_moniker($title),2]);
my ($fm,$fm_m,$fm_hints)=(0x2a,0x2c,0x2e);
# "Öffnen" goes straight to the open dialog (0x4197 = initiate, chunk 0x88)
my @items=(["\x85ffnen...",0x4197,0x88],["Schlie\xa7en",0x0c01],["Info \x9fber PDF-Betrachter",0x0c03]);
my ($pc_h,$pc_hints)=(0x3c,0x3e);
my ($hm,$hm_m,$hm_hints,$ht,$ht_m)=(0x42,0x44,0x46,0x48,0x4a);
# the page view scrolls itself with the Motif scroll bars, as in GeoDraw:
# attributes 0x2E/0x30 as GeoDraw's view (0xF830 / 0x8080), scroll step 20;
# the process sets the document size (message 0x421F, CX x DX) per page
{ my $v=$mkview->([$fm,SAME_BLOCK]); set16(\$v,0x2e,0xf830); set16(\$v,0x30,0x8080);
  set16(\$v,0x3a,20); set16(\$v,0x3c,20); $chunks{$view_h}=[$v,7]; }
# ---- button bar above the page, as the bars of GeoWrite: status line
# (one-line GenText, not editable: hints 0x4012 / 0x420C as GeoManager's
# info fields) and the buttons; all buttons send 0x0C06 with CX:DX = the
# button, the process tells them apart by the chunk ----
my %T=(bar=>0xa4,st=>0xa6,st_t=>0xa8,st_h=>0xaa);
my @tb=(['Erste',0xac],["Zur\x9fck",0xb0],['Weiter',0xb4],['Letzte',0xb8],['-',0xbc],['+',0xc0]);
# hint 0x402B: children side by side (as the button group of the Viewer's
# tool bar, WORLD\VIEWER.GEO resource 13; 0x402A = one below the other)
$T{bar_h}=0xc4;
$chunks{$T{bar}}=[base(80,sibling=>[$view_h,SAME_BLOCK],child=>[$T{st},SAME_BLOCK],hints=>$T{bar_h}).pack('C',2),3];
$chunks{$T{bar_h}}=[pack('vv',0x402b,4),2];
{ my $t=base(86,sibling=>[$tb[0][1],SAME_BLOCK],hints=>$T{st_h})
    .pack('v',$T{st_t}).pack('H*','00000020000000001a01ffff0000').pack('v',0x0140).pack('H*','0100020f00000000000000');
  die "status text size\n" unless length($t)==57; $chunks{$T{st}}=[$t,7]; }
$chunks{$T{st_t}}=["\0",2];
$chunks{$T{st_h}}=[pack('v4',0x4012,4,0x420c,4),2];
for my $i (0..$#tb) { my ($l,$c)=@{$tb[$i]};
  my $sib=$i<$#tb ? [$tb[$i+1][1],SAME_BLOCK] : [$T{bar}|1,SAME_BLOCK];
  $chunks{$c}=[base(68,sibling=>$sib,moniker=>$c+2).pack('vvv',0,0x1000,0x0c06),7];
  $chunks{$c+2}=[moniker($l,0xff),2]; }
$chunks{$fm}=[base(80,sibling=>[$pc_h,SAME_BLOCK],child=>[0x30,SAME_BLOCK],hints=>$fm_hints).pack('C',2),3];
$chunks{$fm_m}=["\0",2]; $chunks{$fm_hints}=[pack('v8',0x4005,4,0x4047,4,0x4006,4,0x4007,4),2];
for my $i (0..$#items) {
  my ($label,$msg,$dest)=@{$items[$i]}; my $th=0x30+4*$i; my $mh=$th+2;
  my $sib=$i<$#items ? [$th+4,SAME_BLOCK] : [$fm|1,SAME_BLOCK];
  $chunks{$th}=[base(68,sibling=>$sib,moniker=>$mh,states=>0xc004).pack('vvv',($dest ? ($dest,SAME_BLOCK) : (0,0x1000)),$msg),7];   # output = own process or an object here
  $chunks{$mh}=[moniker($label,0),2];
}
# PrintControl like the one of the Notizblock; attributes 0x2c (bit 0x20 =
# "Drucken..." with dialog); it sends 0x0c02 with the print GString to us
my ($em,$em_m,$em_hints)=(0x4e,0x50,0x52);
my $pc=pack('v5',0x3002,1,0,0x0a,0x1f).pack('v10',0,0,$em,SAME_BLOCK,0,0,0,0,$pc_hints,0xc000).pack('C',2)
      .pack("v20",0,0,0x2c,1,1,0,0x7fff,0,0x240,0x2d0,0,0,0,0,0x0c02,1,0,0x1000,0,0x1000);
die "PrintControl size\n" unless length($pc)==71;
$chunks{$pc_h}=[$pc,3]; $chunks{$pc_hints}=[pack('v8',0x4005,4,0x4047,4,0x4006,4,0x4007,4),2];
$chunks{0x40}=["\0",2];
$chunks{$hm}=[base(80,sibling=>[0x74,SAME_BLOCK],child=>[$ht,SAME_BLOCK],moniker=>$hm_m,hints=>$hm_hints).pack('C',2),3];
$chunks{$hm_m}=[moniker('Hilfe',0),2]; $chunks{$hm_hints}=[pack('vv',0x4005,4),2];
# "Hilfe zum PDF-Betrachter": a dialog in the menu (opens by itself), built
# like the help of GeoZeit and "Nacht der Amateure": GenTextDisplay with
# formatted text (tools/gen_helptext.py), buttons Seite hoch / Seite runter
# (messages 0x226B/0x226C to the text) / Schliessen. Motif and CUA draw it
# themselves, with scroll bar and mouse wheel.
my %H=(dlgh=>0x54,text=>0x56,texth=>0x58,txt=>0x5a,crun=>0x5c,cel=>0x5e,prun=>0x60,pel=>0x62,
       bar=>0x64,barh=>0x66,up=>0x68,upm=>0x6a,dn=>0x6c,dnm=>0x6e,cl=>0x70,clm=>0x72);
$chunks{$ht}=[base(80,sibling=>[$hm|1,SAME_BLOCK],child=>[$H{text},SAME_BLOCK],moniker=>$ht_m,hints=>$H{dlgh}).pack('C',0x42),3];
$chunks{$ht_m}=[moniker('Hilfe zum PDF-Betrachter',0),2];
$chunks{$H{dlgh}}=[pack('v8',0x4041,0x10,0x10c7,0x1081,0,0,0x8300,0x8300),2];
$chunks{$H{text}}=[base(85,sibling=>[$H{bar},SAME_BLOCK],hints=>$H{texth}).pack('v10',$H{txt},$H{crun},$H{prun},0,0,0x00c2,0xffff,0,0x01c0,16).pack('CC',0x22,0xc2),3];
$chunks{$H{texth}}=[pack('v4',0x4200,8,0x600f,0),2];
$chunks{$H{$_}}=[slurp("out/help_$_.bin"),2] for qw(txt crun cel prun pel);
$chunks{$H{bar}}=[base(80,sibling=>[$ht|1,SAME_BLOCK],child=>[$H{up},SAME_BLOCK],hints=>$H{barh}).pack('C',0x82),3];
$chunks{$H{barh}}=[pack('vv',0x4042,4),2];
$chunks{$H{up}}=[base(68,sibling=>[$H{dn},SAME_BLOCK],moniker=>$H{upm}).pack('vvv',$H{text},SAME_BLOCK,0x226b),3];
$chunks{$H{upm}}=[moniker('Seite hoch',0xff),2];
$chunks{$H{dn}}=[base(68,sibling=>[$H{cl},SAME_BLOCK],moniker=>$H{dnm}).pack('vvv',$H{text},SAME_BLOCK,0x226c),3];
$chunks{$H{dnm}}=[moniker('Seite runter',0xff),2];
$chunks{$H{cl}}=[base(68,sibling=>[$H{bar}|1,SAME_BLOCK],moniker=>$H{clm},accel=>0x0f1b,states=>0xc080).pack('vvv',0,0,0),3];
$chunks{$H{clm}}=[moniker("Schlie\xa7en",0xfe),2];   # 0xFE = cancel button: ESC closes the help (as in the BeispielApp)
# view: grows with the window (max 10000 like the GeoManager folder views,
# hints 0x4015/0x4014 expand to the parent)
my $vh=0x4c;
{ my $v=$chunks{$view_h}[0]; set16(\$v,0x36,10000); set16(\$v,0x38,10000); set16(\$v,0x18,$vh); $chunks{$view_h}[0]=$v; }
$chunks{$vh}=[pack('v4',0x4015,4,0x4014,4),2];
# menu "Bearbeiten": only the dialog "Text der Seite" (resource 11); Motif
# makes a menu item that opens it, like Disk/Platte -> Diskette kopieren of
# GeoManager
$chunks{$em}=[base(80,sibling=>[$hm,SAME_BLOCK],child=>[0x24,0x100b],moniker=>$em_m,hints=>$em_hints).pack('C',2),3];
$chunks{$em_m}=[moniker('Bearbeiten',0),2]; $chunks{$em_hints}=[pack('vv',0x4005,4),2];
# ---- "Info über PDF-Betrachter" (as the BeispielApp 2.4) ----
# GenSummons (84) in an invisible group (attribute 0x0C) under the primary;
# inside a GenView of fixed size info_w x info_h whose output is the process
# (app/info.inc draws name, version, logo, text, copyright centred) and a
# reply bar with "OK" (default button; state 0x80 closes, message 0x0C04 to
# the process; moniker byte 0xFE = cancel button, so ESC closes; accelerator
# 0x0F1B as well)
my %I=(grp=>0x74,dlg=>0x76,dlg_m=>0x78,dlg_h=>0x7a,view=>0x7c,bar=>0x7e,bar_h=>0x80,ok=>0x82,ok_m=>0x84,ok_h=>0x86);
$chunks{$I{grp}}=[base(80,sibling=>[$primary_h|1,SAME_BLOCK],child=>[$I{dlg},SAME_BLOCK]).pack('C',0x0c),3];
$chunks{$I{dlg}}=[base(84,sibling=>[$I{grp}|1,SAME_BLOCK],child=>[$I{view},SAME_BLOCK],moniker=>$I{dlg_m},hints=>$I{dlg_h}).pack('C12',0x62,(0)x10,0x80),3];
$chunks{$I{dlg_m}}=[moniker("Info \x9fber PDF-Betrachter",0xff),2];
$chunks{$I{dlg_h}}=[pack('v4',0x401d,4,0x402a,4),2];
{ my $v=base(75,sibling=>[$I{bar},SAME_BLOCK]); $v.="\0" x (71-length($v));
  my %f=(0x20=>1,0x24=>1,0x2a=>15,0x2e=>0x8000,0x32=>$iw,0x34=>$ih,0x36=>$iw,0x38=>$ih,0x3a=>10,0x3c=>10,0x3e=>20,0x40=>15,0x44=>0x1000);
  set16(\$v,$_,$f{$_}) for keys %f; substr($v,0x46,1)=pack('C',1); $chunks{$I{view}}=[$v,7]; }
$chunks{$I{bar}}=[base(80,sibling=>[$I{dlg}|1,SAME_BLOCK],child=>[$I{ok},SAME_BLOCK],hints=>$I{bar_h}).pack('C',0x02),3];
$chunks{$I{bar_h}}=[pack('vv',0x4042,4),2];
$chunks{$I{ok}}=[base(68,sibling=>[$I{bar}|1,SAME_BLOCK],moniker=>$I{ok_m},accel=>0x0f1b,hints=>$I{ok_h},states=>0xc080).pack('vvv',0,0x1000,0x0c04),7];
$chunks{$I{ok_m}}=[moniker('OK',0xfe),2];
$chunks{$I{ok_h}}=[pack('vv',0x4003,4),2];
# ---- "PDF-Dokument zum Öffnen wählen": the standard file selector ----
# Laid out as the open dialog of the GeoWorks Viewer (WORLD\VIEWER.GEO,
# resource 26): GenSummons (84, attributes 0x6A ... 0x40) in the invisible
# group, hints 0x4200 / 0x402A / 0x4041 (0x38,0x10); GenGlyph (81) as the
# title line; GenFileSelector (99, 225 bytes, hint 0x401F) with the search
# flags 0xD018 (folders, DOS files, GEOS data files), the file mask *.PDF and
# the action message 0x0C00 to the process; reply bar (attribute 0x82) with
# "Öffnen" (default, 0x0C00 to the process) and "Abbruch" (0xFE = ESC,
# state 0x80 closes)
my %O=(dlg=>0x88,glyph=>0x8a,glyph_m=>0x8c,dlg_h=>0x8e,fs=>0x90,fs_h=>0x92,bar=>0x96,bar_h=>0x98,open=>0x9a,open_m=>0x9c,open_h=>0x9e,cancel=>0xa0,cancel_m=>0xa2);
$chunks{$I{dlg}}[0]=base(84,sibling=>[$O{dlg},SAME_BLOCK],child=>[$I{view},SAME_BLOCK],moniker=>$I{dlg_m},hints=>$I{dlg_h}).pack('C12',0x62,(0)x10,0x80);
$chunks{$O{dlg}}=[base(84,sibling=>[$I{grp}|1,SAME_BLOCK],child=>[$O{glyph},SAME_BLOCK],hints=>$O{dlg_h}).pack('C12',0x6a,(0)x10,0x40),3];
$chunks{$O{dlg_h}}=[pack('v6',0x4200,4,0x402a,4,0x4041,8).pack('v2',0x38,0x10),2];
$chunks{$O{glyph}}=[base(81,sibling=>[$O{fs},SAME_BLOCK],moniker=>$O{glyph_m}).pack('v',0),3];
$chunks{$O{glyph_m}}=[moniker("PDF-Dokument zum \x85ffnen w\x8ahlen",0xff),2];
{ my $f=base(99,sibling=>[$O{bar},SAME_BLOCK],hints=>$O{fs_h}); $f.="\0" x (225-length($f));
  substr($f,0xb6,2)=pack('v',0xd018);              # search flags (as Viewer / Notepad)
  substr($f,0xc8,1)=pack('C',0x31);                 # as in the Viewer
  substr($f,0xc9,6)=pack('vvv',0,0x1000,0x0c00);    # action: process, 0x0C00
  substr($f,0xcf,6)="*.PDF\0";                     # file mask
  $chunks{$O{fs}}=[$f,3]; }
$chunks{$O{fs_h}}=[pack('vv',0x401f,4),2];
$chunks{$O{bar}}=[base(80,sibling=>[$O{dlg}|1,SAME_BLOCK],child=>[$O{open},SAME_BLOCK],hints=>$O{bar_h}).pack('C',0x82),3];
$chunks{$O{bar_h}}=[pack('vv',0x4042,4),2];
$chunks{$O{open}}=[base(68,sibling=>[$O{cancel},SAME_BLOCK],moniker=>$O{open_m},hints=>$O{open_h}).pack('vvv',0,0x1000,0x0c00),7];
$chunks{$O{open_m}}=[moniker("\x85ffnen",0),2];
$chunks{$O{open_h}}=[pack('vv',0x4003,4),2];
$chunks{$O{cancel}}=[base(68,sibling=>[$O{bar}|1,SAME_BLOCK],moniker=>$O{cancel_m},accel=>0x0f1b,states=>0xc080).pack('vvv',0,0,0),7];
$chunks{$O{cancel_m}}=[moniker('Abbruch',0xfe),2];
my $count=(0xc4+2-0x20)/2; $count++ if $count%2;
$res[3]{data}=object_block(3,\%chunks,$count);
my @menu_items=(@items,1,1);

# ---- application block with icon moniker list (resource 4) ----
my $app=pack('v14',0x3000,71,0,8,0,0,0,0,0x24,0x1003,0x2a,0,0,0x4000);
$app.="\0" x (198-length($app));
set16(\$app,28,0x28); substr($app,30,4)=$token; substr($app,197,1)=pack('C',0x80);
my @types=([5,0x20c6],[6,0x20c1],[7,0x10c6],[8,0x10c1],[9,0x20e1],[10,0x10e1]);
my $list=pack('vvv',0x1081,0x26,0x4000); $list.=pack('vvv',$_->[1],0x22,0x1000|$_->[0]) for @types;
$res[4]{data}=object_block(4,{0x24=>[$app,3],0x26=>[text_moniker($title),2],0x28=>[pack('v4',0x24,0x1003,0,0),2],0x2a=>[$list,2]},6);
for my $t (@types) {
  my ($n)=@$t; my $b=object_block($n,{0x22=>[slurp("$dir/mon_$n.bin"),2]},2);
  substr($b,4,2)=pack('v',0xc000); push @res,{data=>$b,flags=>0x1c7a,relocations=>[[0x23,0,0]]};
}
# ---- resource 11: dialog "Text der Seite" ----
# GenInteraction attributes 0x62 = dialog (as the GeoManager dialogs),
# GenText laid out like the text of the Notizblock, reply bar (hint 0x4042)
# with "Alles kopieren" (to us, 0x0c05), "Kopieren" (MSG_COPY 0x011f straight
# to the GenText) and "Schliessen" (attribute 0x80: ends the dialog)
{
  my %d;
  my ($dl,$dl_m,$tx,$tx_t,$tx_h,$rb,$rb_h,$t1,$t1_m,$t1_h,$t2,$t2_m,$t3,$t3_m,$dl_h)=map {0x24+2*$_} 0..14;   # 0x22 stays a data chunk (object_block)
  $d{$dl}=[base(80,sibling=>[$em|1,0x1003],child=>[$tx,SAME_BLOCK],moniker=>$dl_m,hints=>$dl_h).pack('C',0x62),3];
  $d{$dl_m}=[moniker('Text der Seite',0),2];
  $d{$dl_h}=[pack('vv',0x402a,4),2];
  my $text=base(86,sibling=>[$rb,SAME_BLOCK],hints=>$tx_h)
     .pack('v',$tx_t).pack('H*','4000002000000000'.'1a00'.'a861'.'0000'.'4680'.'1000'.'2c80'.'00000000'.'10'.'0000');
  die "GenText size\n" unless length($text)==57;
  $d{$tx}=[$text,7]; $d{$tx_t}=["\0",2];
  $d{$tx_h}=[pack('v8',0x4218,4,0x4012,4,0x4013,4,0x4200,8).pack('v2',0x600f,0),2];
  $d{$rb}=[base(80,sibling=>[$dl|1,SAME_BLOCK],child=>[$t1,SAME_BLOCK],hints=>$rb_h).pack('C',2),3];
  $d{$rb_h}=[pack('vv',0x4042,4),2];
  $d{$t1}=[base(68,sibling=>[$t2,SAME_BLOCK],moniker=>$t1_m,hints=>$t1_h).pack('vvv',0,0x1000,0x0c05),7];
  $d{$t1_m}=[moniker('Alles kopieren',0),2]; $d{$t1_h}=[pack('vv',0x4003,4),2];
  $d{$t2}=[base(68,sibling=>[$t3,SAME_BLOCK],moniker=>$t2_m).pack('vvv',$tx,SAME_BLOCK,0x011f),7];
  $d{$t2_m}=[moniker('Kopieren',0),2];
  $d{$t3}=[base(68,sibling=>[$rb|1,SAME_BLOCK],moniker=>$t3_m,states=>0xc080).pack('vvv',0,0,0),7];
  $d{$t3_m}=[moniker("Schlie\xa7en",0xfe),2];
  my $c=($dl_h+2-0x20)/2; $c++ if $c%2;
  push @res,{data=>object_block(11,\%d,$c),flags=>$res[3]{flags},relocations=>[[0x23,0,0]]};
}
my $new=build_geode(name=>$g->{name},extension=>$g->{extension},long_name=>$title,token=>$token,
  attributes=>$g->{attributes},file_type=>1,release=>$g->{release},protocol=>$g->{protocol},
  kernel_protocol=>$g->{kernel_protocol},udata_size=>$g->{udata_size},resources=>\@res,
  imports=>[(map {{name=>$_->{name},attributes=>$_->{attributes},protocol=>$_->{protocol}}} @{$g->{imports}}),
            {name=>'spool',attributes=>16384,protocol=>[613,0]}],
  process_class=>[1,0x40],application_object=>[4,0x24]);
open my $f,'>:raw',$out or die; print $f $new->{raw}; close $f;
printf "%s: %d bytes, %d resources, menu items %d\n",$out,length($new->{raw}),scalar @res,scalar @menu_items;
