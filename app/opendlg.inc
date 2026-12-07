; ----------------------------------------------------------------------
; "PDF-Dokument zum Öffnen wählen" - the standard GeoWorks file selector
; (UI class 99, as in the open dialog of GeoWrite / the Viewer), built by
; icon/postbuild.pl in the interface block:
;   GenSummons OD_DLG
;     GenGlyph "PDF-Dokument zum Öffnen wählen"
;     GenFileSelector OD_FS (mask *.PDF, folders, DOS files)
;     reply bar: "Öffnen" (default) and "Abbruch" (ESC)
; Datei / Öffnen sends MSG_GEN_INTERACTION_INITIATE straight to the dialog.
; The selector and the "Öffnen" button both send 0x0C00 to the process:
;   - from the button: CX:DX = the button (block, chunk OD_OPEN), BP = 0
;     -> ask the selector for the current entry (0x4200, CX = 0 -> BP
;        flags) and "open" it (0x421A, CX = flags AND 0x7FF): a folder is
;        entered, a file comes back as below
;   - from the selector: BP = entry flags; 0x2000 = opened (double click or
;     the button above), 0xC000 = not a file (folder, disk)
;     -> 0x4202 path (104 bytes, BP = disk handle), 0x4200 name of the
;        entry (36 bytes; 0x4206 is the volume name), dismiss the dialog and
;        queue 0x0C00 with CX = DX = 0xFFFF to ourselves
;   - CX = DX = 0xFFFF: set the folder, open the file, render
; (messages read from the UI's GenFileSelector method table and from the
; way the GeoWorks Viewer drives its selector)
; ----------------------------------------------------------------------
%define OD_DLG    0x88      ; GenSummons
%define OD_FS     0x90      ; GenFileSelector
%define OD_OPEN   0x9a      ; "Öffnen" button

; BX:SI = object OD_* (SI given); BX = interface block
od_obj:
 push ax
 mov bx,3
 KCALL 150                        ; GeodeGetResourceHandle
 pop ax
 ret

; message AX to the selector, call: CX DX BP arguments -> CX DX BP results
od_fscall:
 push si
 push di
 push bx
 push ax
 push cx
 push dx
 call od_obj
 pop dx
 pop cx
 pop ax
 mov si,OD_FS
 mov di,0x8080                    ; call, fix up DS
 KCALL 169
 pop bx
 pop di
 pop si
 ret

; folder the selector starts in (once, at the start): the folder of a
; document opened from GeoManager, else GEOWORKS\DOCUMENT.
; 0x4203 = set path: CX:DX path (104 bytes, as 0x4202 returns it), BP = disk
; handle (MOTIF.GEO, OLFileSelector handler 31:0247)
od_setpath:
 push bp
 mov es,[V_LSEG]
 cmp byte [es:L_DIRSET],0
 je .doc
 mov dx,L_DIR
 mov bp,[V_DISK]
 jmp short .set
.doc:
 KCALL 73                         ; FilePushDir
 mov ax,0                         ; SP_TOP: the GEOWORKS directory
 KCALL 76                         ; FileSetStandardPath
 push ds
 mov ds,[V_LSEG]
 mov si,L_CUR
 mov byte [si],0
 mov cx,100
 KCALL 75                         ; FileGetCurrentPath DS:SI -> BX disk
 pop ds
 pushf
 push bx
 KCALL 74                         ; FilePopDir
 pop bp
 popf
 jc .r
 mov es,[V_LSEG]
 mov di,L_CUR
.e:
 cmp byte [es:di],0
 je .e2
 inc di
 jmp .e
.e2:
 cmp di,L_CUR
 je .e3
 cmp byte [es:di-1],'\'
 jne .e3
 dec di
.e3:
 mov si,s_docdir                  ; "\DOCUMENT"
.e4:
 mov al,[cs:si]
 stosb
 inc si
 or al,al
 jnz .e4
 mov dx,L_CUR
.set:
 mov cx,[V_LSEG]
 mov ax,0x4203
 call od_fscall
.r:
 pop bp
 ret

; open the dialog (start without a document)
od_initiate:
 push bx
 push si
 push di
 call od_obj
 mov si,OD_DLG
 mov ax,0x4197                    ; MSG_GEN_INTERACTION_INITIATE
 xor di,di                        ; send
 KCALL 169
 pop di
 pop si
 pop bx
 ret

; method 0x0C00
open_sel:
 cmp word [V_INIT],0
 je .r
 cmp cx,0xffff                    ; queued by ourselves: open L_FULL now
 jne .notq
 cmp dx,0xffff
 jne .notq
 jmp .doopen
.notq:
 push cx
 push dx
 call od_obj
 pop dx
 pop cx
 cmp cx,bx                        ; from the "Öffnen" button?
 jne .fromfs
 cmp dx,OD_OPEN
 jne .fromfs
 xor cx,cx
 mov ax,0x4200                    ; current entry -> BP flags
 call od_fscall
 mov cx,bp
 and ch,0x07
 mov ax,0x421a                    ; open it (folder: enter; file: back here)
 call od_fscall
.r:
 retf
.fromfs:
 test bp,0x2000                   ; opened?
 jz .r
 test bp,0xc000                   ; folder or disk: the selector goes there
 jnz .r
 ; folder: L_DIR, disk handle
 mov ax,0x4202
 mov cx,[V_LSEG]
 mov dx,L_DIR
 call od_fscall
 mov [V_DISK],bp
 mov es,[V_LSEG]
 mov byte [es:L_DIR+104],0
 mov byte [es:L_DIRSET],1
 ; name of the selected entry (36 bytes; 0x4206 would be the volume name)
 sub sp,40
 mov ax,0x4200
 mov cx,ss
 mov dx,sp
 call od_fscall
 mov si,sp
 mov byte [ss:si+36],0
 mov es,[V_LSEG]
 mov di,L_FULL
 push ds
 push es
 pop ds
 mov si,L_DIR
 call cat_str
 pop ds
 cmp di,L_FULL
 je .nb
 cmp byte [es:di-1],'\'
 je .nb
 mov al,'\'
 stosb
.nb:
 mov si,sp
.cn:
 mov al,[ss:si]
 or al,al
 jz .ce
 stosb
 inc si
 jmp .cn
.ce:
 mov byte [es:di],0
 add sp,40
 ; close the dialog, then open the file from our own queue: the selector
 ; may be waiting for this handler, so no rendering here (0.18b froze)
 call od_obj
 mov si,OD_DLG
 mov ax,0x419b                    ; dismiss (as the Viewer after opening)
 xor di,di
 KCALL 169
 KCALL 149                        ; GeodeGetProcessHandle -> BX
 mov ax,0x0c00
 mov cx,0xffff
 mov dx,0xffff
 mov di,0x4000                    ; force queue
 KCALL 169
 retf
.doopen:
 ; current folder = the selector's disk and folder
 push ds
 mov bx,[V_DISK]
 mov ds,[V_LSEG]
 mov dx,L_DIR
 KCALL 51                         ; FileSetCurrentPath BX, DS:DX
 pop ds
 ; close the previous document, open the new one
 mov bx,[V_FILE]
 or bx,bx
 jz .open
 mov al,0
 KCALL 54                         ; FileClose
 mov word [V_FILE],0
.open:
 mov es,[V_LSEG]
 call try_open                    ; ES:L_FULL -> AX handle
 jc .err
 mov word [V_MODE],0
 call open_doc
 call repaint
 retf
.err:
 mov word [V_MODE],0
 mov word [V_NPAGES],0
 mov ax,-1
 call set_error
 call repaint
 retf
