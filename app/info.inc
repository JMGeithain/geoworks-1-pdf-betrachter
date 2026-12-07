; ----------------------------------------------------------------------
; "Info über PDF-Betrachter" - the dialog of the BeispielApp (version 2.4):
; a GenSummons (built by icon/postbuild.pl) holding a GenView of fixed size
; INFO_W x INFO_H, its output is our process. On its exposure the process
; draws name, version, the JME logo, what the program can do and the
; copyright, every line centred with the Berkeley character widths.
; Close: OK button (state 0x80 closes, message 0x0C04 reports it), Enter,
; or ESC (moniker byte 0xFE marks the cancel button; kbd_char also
; dismisses on ESC while the dialog is open).
;
; GEOS character set: 0x8A a-umlaut, 0x9A o-umlaut, 0x9F u-umlaut,
; 0xA9 copyright sign
; ----------------------------------------------------------------------
%define INFO_W    420       ; drawing area in the dialog (also in build.sh)
%define INFO_H    252
%define INF_FONT  0x0202    ; Berkeley
%define INF_BG    7         ; dialog grey (Motif)
%define INF_LOGO_Y 56       ; top of the logo

; Datei > Info über PDF-Betrachter
menu_info:
 mov word [V_INFO],1
 mov ax,0x4197                    ; MSG_GEN_INTERACTION_INITIATE
 jmp short inf_msg

; OK in the info dialog (closes by itself through state 0x80)
info_ok:
 mov word [V_INFO],0
 retf

; ESC while the info dialog is open (from kbd_char)
info_esc:
 mov word [V_INFO],0
 mov ax,0x419a                    ; MSG_GEN_INTERACTION_DISMISS
inf_msg:
 push bx
 push si
 push di
 push ax
 mov bx,3                         ; interface block
 KCALL 150                        ; GeodeGetResourceHandle
 pop ax
 mov si,D_INFO
 mov di,0x80c0
 KCALL 169                        ; ObjMessage
 pop di
 pop si
 pop bx
 retf

; view_exposed for a window that is not the main view: CX = window.
; CF set if it was the info view (and it is drawn now).
info_exposed:
 cmp word [V_INFO],1
 jne .no
 cmp word [V_WIN],0
 je .no
 cmp cx,[V_WIN]
 je .no
 mov di,cx
 KCALL 211                        ; GrCreateState
 KCALL 446                        ; GrBeginUpdate
 call paint_info
 KCALL 447                        ; GrEndUpdate
 KCALL 212                        ; GrDestroyState
 stc
 ret
.no:
 clc
 ret

; DI = gstate of the info view
paint_info:
 push di
 KCALL 440                        ; GrGetWinBounds -> AX BX CX DX
 pop di
 push ax                          ; draw relative to the visible corner
 push bx
 mov si,ax
 or si,bx
 jz .t0
 mov dx,ax
 xor cx,cx
 xor ax,ax
 push di
 KCALL 310                        ; GrApplyTranslation
 pop di
.t0:
 pop bx
 pop ax
 mov al,INF_BG
 call set_area
 xor ax,ax
 xor bx,bx
 mov cx,INFO_W+16
 mov dx,INFO_H+16
 call fill
 xor ax,ax
 call set_tcol
 mov si,t_infolines
.line:
 mov al,[cs:si]                   ; size, 0 = end
 or al,al
 jz .logo
 xor ah,ah
 call inf_font
 mov bx,[cs:si+1]                 ; y
 add si,3
 call inf_center
.skip:
 inc si
 cmp byte [cs:si-1],0
 jne .skip
 jmp .line
.logo:
 mov ax,(INFO_W-72)/2             ; JME logo 72 x 72
 mov bx,INF_LOGO_Y
 push di
 push ds
 push cs
 pop ds
 mov si,logo_bmp
 xor dx,dx                        ; no callback
 xor cx,cx
 KCALL 326                        ; GrDrawBitmap
 pop ds
 pop di
 ret

; AX = point size (9 10 12 14 18), plain style; sets V_IWTAB
inf_font:
 push si
 push di
 mov bx,bw9
 cmp ax,10
 jb .t
 mov bx,bw10
 cmp ax,12
 jb .t
 mov bx,bw12
 cmp ax,14
 jb .t
 mov bx,bw14
 cmp ax,18
 jb .t
 mov bx,bw18
.t:
 mov [V_IWTAB],bx
 mov dx,ax
 mov cx,INF_FONT
 xor ah,ah
 KCALL 366                        ; GrSetFont
 pop di
 push di
 xor al,al
 mov ah,0xff
 KCALL 362                        ; GrSetTextStyle: all styles off
 pop di
 pop si
 ret

; CS:SI NUL text, centred in the line at y = BX
inf_center:
 push bx
 xor dx,dx                        ; width in pixels
 push si
.w:
 mov al,[cs:si]
 or al,al
 jz .e
 inc si
 sub al,0x20
 jb .w
 xor ah,ah
 mov bx,ax
 add bx,[V_IWTAB]
 mov al,[cs:bx]
 add dx,ax
 jmp .w
.e:
 pop si
 pop bx
 mov ax,INFO_W
 sub ax,dx
 sar ax,1
 jns .x
 xor ax,ax
.x:
 push di
 push si
 push ds
 push cs
 pop ds
 xor cx,cx
 KCALL 330                        ; GrDrawText
 pop ds
 pop si
 pop di
 ret

; size, y (word), text, NUL ... 0
%ifdef LANG_EN
t_infolines:
 db 18
 dw 6
 db 'PDF Viewer',0
 db 12
 dw 34
 db 'Version 1.0 for GeoWorks Ensemble 1.*',0
 db 10
 dw 136
 db 'Shows PDF files (PDF 1.0 to 1.7) with text, lines,',0
 db 10
 dw 150
 db 'areas, curves and images (also JPEG and transparency).',0
 db 10
 dw 164
 db 'In true colour with 64K/TrueColor drivers, else 16 colours.',0
 db 10
 dw 178
 db 'Written with the pcgeos-1-sdk-v2 (NASM and Open Watcom).',0
 db 10
 dw 192
 db 'Test files from the FreeGEOS PDF viewer by Jirka Kunze.',0
 db 12
 dw 212
 db '2026 ',0xa9,' by M',0x9a,'llerjaner',0
 db 12
 dw 230
 db 'Johannes M',0x9a,'ller, Syhra',0
%else
t_infolines:
 db 18
 dw 6
 db 'PDF-Betrachter',0
 db 12
 dw 34
 db 'Version 1.0 f',0x9f,'r GeoWorks Ensemble 1.*',0
 db 10
 dw 136
 db 'Zeigt PDF-Dateien (PDF 1.0 bis 1.7) mit Text, Linien,',0
 db 10
 dw 150
 db 'Fl',0x8a,'chen, Kurven und Bildern (auch JPEG und Transparenz).',0
 db 10
 dw 164
 db 'Mit 64K-/TrueColor-Treibern in Echtfarben, sonst 16 Farben.',0
 db 10
 dw 178
 db 'Geschrieben mit dem pcgeos-1-sdk-v2 (NASM und Open Watcom).',0
 db 10
 dw 192
 db 'Testdateien aus dem FreeGEOS-PDF-Betrachter von Jirka Kunze.',0
 db 12
 dw 212
 db '2026 ',0xa9,' by M',0x9a,'llerjaner',0
 db 12
 dw 230
 db 'Johannes M',0x9a,'ller, Syhra',0
%endif
 db 0

%include "berkwidth.inc"
%include "logo.inc"
