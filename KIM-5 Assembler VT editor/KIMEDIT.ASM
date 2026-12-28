;*****************************************************************
;
;  KIMEDIT - full screen text editor for the KIM-1, VT100, 80 x 24
;
;  A general module: start it from the KIM monitor, or call it as
;  a subroutine from another program.
;
;  Start from the monitor (TTY mode)
;    EDORG+0   new text
;    EDORG+3   edit the text that is in the text area
;  Subroutine
;    EDORG+6   JSR with A = 0: new text, A = 1: text in the area.
;              Returns after ^Q, TXTEN is the address of the end.
;              Page zero used by the editor is saved and restored.
;
;  The text: ASCII, each line ends with CR ($0D), after the last
;  character there is a $00. It starts at TXTB. While editing the
;  text has a gap at the cursor, after ^Q it is in one piece.
;
;  Keys (change them in KEYTAB)
;    arrows  ^E ^X ^S ^D   up, down, left, right
;    Home End      ^A ^Z   begin, end of line
;    PgUp PgDn     ^U ^P   page up, down
;    Ctrl-Home Ctrl-End ^T ^Y   begin, end of the text
;    Backspace     ^H      delete before the cursor
;    Del                   delete under the cursor
;    Ins           ^J      insert or overwrite, INS or OVR is on the
;                          last row. Return, Tab and paste always insert
;    Tab                   spaces up to the next multiple of 8
;    ^B            mark: start selecting with the cursor keys, again:
;                  stop. Shift with a cursor key also selects
;    ^C ^K ^V      copy, cut, paste
;    ^F ^G ^R      find, find next, replace
;    ^N            new text
;    ^W ^O         save (write) to memory, load (open) from memory
;    ^L            go to a line, asks for the number. Only Return: draw
;                  the screen
;    ^Q            quit
;  The cursor keys may send VT100 codes (ESC [ A) or the WordStar
;  codes ^E ^X ^S ^D, like the console of the KIM-1 Simulator.
;  Lines can be 240 characters, the screen moves sideways.
;  In a question Return is ready, ^C stops.
;
;  Build: ptasm -65 -b kimedit.asm kimedit.bin
;  Or include it in another program. That defines EDSETS and gives
;  the five addresses below itself, as in KIM5EDIT.ASM.
;
;*****************************************************************
;
;  Settings
;
#IFNDEF EDSETS
#IFDEF RAPEDIT
EDORG   .EQU    $5A00        ;for RAPEDIT: ptasm option -dRAPEDIT
CLPBEG  .EQU    $7800
CLPLIM  .EQU    $8000
TXTBEG  .EQU    $8000
TXTLIM  .EQU    $E000
#ELSE
EDORG   .EQU    $2A00        ;start of the editor
CLPBEG  .EQU    $4800        ;cut and paste area
CLPLIM  .EQU    $5000        ;last byte + 1
TXTBEG  .EQU    $5000        ;text area, first byte
TXTLIM  .EQU    $D000        ;last byte + 1 (end of RAM + 1)
#ENDIF
#ENDIF
INSLIN  .EQU    0            ;how Return moves the rows below down
                             ;0: print them again, always works, slow
                             ;1: ESC [1L, all newer terminals
                             ;2: ESC M, a real VT100
EDZP    .EQU    $D4          ;page zero, 18 bytes, is restored
;
;  KIM-1
;
SBD     .EQU    $1742        ;bit 0 = 0 suppresses the echo
KIMGET  .EQU    $1E5A        ;read a character
KIMPUT  .EQU    $1EA0        ;print a character
KIMMON  .EQU    $1C4F        ;start of the monitor
;
;  Page zero
;
GAPLO   .EQU    EDZP         ;cursor: first free byte of the gap
GAPHI   .EQU    EDZP+2       ;first character after the gap
PTR     .EQU    EDZP+4       ;address of a character
LPTR    .EQU    EDZP+6       ;its address as if the gap is not there
SELLO   .EQU    EDZP+8       ;selection, as LPTR
SELHI   .EQU    EDZP+10      ;selection end + 1
TMP     .EQU    EDZP+12
CNT     .EQU    EDZP+14
DST     .EQU    EDZP+16
ZPLEN   .EQU    18
;
TXROWS  .EQU    23           ;lines of text on the screen
WIDTH   .EQU    79           ;columns used
MAXCOL  .EQU    240          ;longest line that can be typed
INMAX   .EQU    30           ;longest answer to a question
;
;  Key codes of GETKEY, above ASCII
;
KUP     .EQU    $80
KDOWN   .EQU    $81
KRIGHT  .EQU    $82
KLEFT   .EQU    $83
KHOME   .EQU    $84
KEND    .EQU    $85
KPGUP   .EQU    $86
KPGDN   .EQU    $87
KDEL    .EQU    $88
KTOP    .EQU    $89
KBOT    .EQU    $8A
KINS    .EQU    $8B
;
        .ORG    EDORG
;
        JMP     EDNEW        ;new text
        JMP     EDOLD        ;text in memory
        JMP     EDITS        ;subroutine
;
;  Changed by the calling program if needed. These 6 words are also
;  the table of CHKADR
;
CHKTAB  .WORD   EDORG,EDLAST ;the editor itself, do not change
TXTB    .WORD   TXTBEG       ;text area
TXTE    .WORD   TXTLIM
CLPB    .WORD   CLPBEG       ;cut and paste area
CLPE    .WORD   CLPLIM
TXTEN   .WORD   TXTBEG       ;out: address of the $00 after the text
KGET    JMP     KIMIN        ;read a character, no echo, keeps X, Y
KPUT    JMP     KIMOUT       ;print a character, keeps A, X, Y
;
; --------------------------------------------------------------
;  Started from the monitor
; --------------------------------------------------------------
EDNEW   LDA     #$00
        BEQ     EDST1
EDOLD   LDA     #$01
EDST1   LDX     #$FF
        TXS
        JSR     EDITS
        LDA     #MTEXT&$FF   ;print where the text is
        LDX     #MTEXT/256
        JSR     PRSTR
        JMP     KIMMON
;
; --------------------------------------------------------------
;  KIMIN   read a character in A without echo
;  KIMOUT  print A
;  The routines of the KIM change Y
; --------------------------------------------------------------
KIMIN   TYA
        PHA
        TXA
        PHA
        LDA     SBD          ;echo off
        AND     #$FE
        STA     SBD
        JSR     KIMGET
        AND     #$7F
        STA     IOSAV
        LDA     SBD          ;echo on
        ORA     #$01
        STA     SBD
        JMP     IORET
KIMOUT  STA     IOSAV
        TYA
        PHA
        TXA
        PHA
        LDA     IOSAV
        JSR     KIMPUT
IORET   PLA
        TAX
        PLA
        TAY
        LDA     IOSAV
        RTS
;
; --------------------------------------------------------------
;  EDITS   the editor. A = 0: new text, else the text in memory
; --------------------------------------------------------------
EDITS   CLD
        PHA
        LDX     #ZPLEN-1     ;save page zero
EDSAV   LDA     EDZP,X
        STA     ZPSAV,X
        DEX
        BPL     EDSAV
        LDA     #$00         ;clear the variables
        LDX     #VAREND-VARS-1
EDCLR   STA     VARS,X
        DEX
        BPL     EDCLR
        JSR     CLEAR        ;empty text
        JSR     SCRINI
        PLA
        BEQ     EDMAIN
        JSR     OPNOLD       ;text in memory
        BCC     EDMAIN
        LDA     #MNONE&$FF
        LDX     #MNONE/256
        JSR     MSGOUT
EDMAIN  JSR     UPDATE       ;screen up to date
        LDA     KEY
        STA     LASTK
        JSR     GETKEY
        STA     KEY
        LDA     MSGF         ;a message is replaced after a key
        BEQ     EDM1
        LDA     #$02
        STA     MSGF
EDM1    LDA     ROW
        STA     OLDROW
        LDA     ROW+1
        STA     OLDROW+1
        JSR     DOKEY
        LDA     QUITF
        BEQ     EDMAIN
;
        JSR     TOBOT        ;close the gap
        LDY     #$00
        TYA
        STA     (GAPLO),Y
        LDA     GAPLO
        STA     TXTEN
        LDA     GAPLO+1
        STA     TXTEN+1
        LDA     #SEXIT&$FF   ;normal screen
        LDX     #SEXIT/256
        JSR     PRSTR
        LDX     #ZPLEN-1     ;restore page zero
EDRES   LDA     ZPSAV,X
        STA     EDZP,X
        DEX
        BPL     EDRES
        RTS
;
; --------------------------------------------------------------
;  DOKEY   execute KEY
; --------------------------------------------------------------
DOKEY   LDA     KEY
        BMI     DOK1
        CMP     #$7F
        BEQ     DOK1
        CMP     #$20
        BCC     DOK1
        JMP     INSCH        ;a character
DOK1    LDX     #$00
DOK2    LDY     KEYTAB,X
        BEQ     DOK4         ;end of the table
        TYA
        CMP     KEY
        BEQ     DOK3
        INX
        INX
        INX
        BNE     DOK2
DOK3    LDA     KEYTAB+1,X
        STA     TMP
        LDA     KEYTAB+2,X
        STA     TMP+1
        JMP     (TMP)
DOK4    RTS
;
;  key, routine
;
KEYTAB  .BYTE   KUP
        .WORD   CUP
        .BYTE   $05          ;^E
        .WORD   CUP
        .BYTE   KDOWN
        .WORD   CDOWN
        .BYTE   $18          ;^X
        .WORD   CDOWN
        .BYTE   KLEFT
        .WORD   CLEFT
        .BYTE   $13          ;^S
        .WORD   CLEFT
        .BYTE   KRIGHT
        .WORD   CRIGHT
        .BYTE   $04          ;^D
        .WORD   CRIGHT
        .BYTE   KHOME
        .WORD   CHOME
        .BYTE   $01          ;^A
        .WORD   CHOME
        .BYTE   KEND
        .WORD   CEND
        .BYTE   $1A          ;^Z
        .WORD   CEND
        .BYTE   KPGUP
        .WORD   CPGUP
        .BYTE   $15          ;^U
        .WORD   CPGUP
        .BYTE   KPGDN
        .WORD   CPGDN
        .BYTE   $10          ;^P
        .WORD   CPGDN
        .BYTE   KTOP
        .WORD   CTOP
        .BYTE   $14          ;^T
        .WORD   CTOP
        .BYTE   KBOT
        .WORD   CBOT
        .BYTE   $19          ;^Y
        .WORD   CBOT
        .BYTE   $08          ;^H
        .WORD   CBS
        .BYTE   $7F          ;Backspace on many terminals
        .WORD   CBS
        .BYTE   KDEL
        .WORD   CDEL
        .BYTE   KINS
        .WORD   COVER
        .BYTE   $0A          ;^J
        .WORD   COVER
        .BYTE   $0D          ;Return
        .WORD   CENTER
        .BYTE   $09          ;Tab
        .WORD   CTAB
        .BYTE   $02          ;^B
        .WORD   CMARK
        .BYTE   $03          ;^C
        .WORD   CCOPY
        .BYTE   $0B          ;^K
        .WORD   CCUT
        .BYTE   $16          ;^V
        .WORD   CPASTE
        .BYTE   $06          ;^F
        .WORD   CFIND
        .BYTE   $07          ;^G
        .WORD   CNEXT
        .BYTE   $12          ;^R
        .WORD   CREPL
        .BYTE   $0E          ;^N
        .WORD   CNEW
        .BYTE   $17          ;^W
        .WORD   CSAVE
        .BYTE   $0F          ;^O
        .WORD   CLOAD
        .BYTE   $0C          ;^L
        .WORD   CLINE
        .BYTE   $11          ;^Q
        .WORD   CQUIT
        .BYTE   $00          ;end, room for 85 keys
;
; --------------------------------------------------------------
;  GETKEY  read a key in A. Cursor keys are ESC [ or ESC O, up to
;          two numbers and a letter or ~. SHIFT <> 0 with Shift
; --------------------------------------------------------------
GETKEY  LDA     #$00
        STA     SHIFT
        STA     PAR1
        STA     PAR2
        JSR     KGET
        CMP     #$1B
        BEQ     GETK0
        RTS
GETK0   JSR     KGET
        CMP     #'['
        BEQ     GETK1
        CMP     #'O'
        BNE     GETKEY       ;unknown, ignore
GETK1   JSR     KGET
        CMP     #$3B         ;second number
        BNE     GETK2
        LDA     PAR2
        STA     PAR1
        LDA     #$00
        STA     PAR2
        INC     SHIFT        ;two numbers
        BNE     GETK1
GETK2   CMP     #'0'
        BCC     GETKEY
        CMP     #':'
        BCS     GETK3
        AND     #$0F
        LDX     PAR2
        BEQ     GETKD
        LDA     #$09         ;two digits: function keys, not used
GETKD   STA     PAR2
        BPL     GETK1
GETK3   STA     KEY
        LDX     SHIFT        ;one number: PAR2 to PAR1
        BNE     GETK4
        LDA     PAR2
        STA     PAR1
        STX     PAR2
GETK4   LDA     PAR2         ;2 = Shift, 5 = Ctrl, 6 = both
        LDY     #$00
        CMP     #$02
        BEQ     GETK5
        CMP     #$06
        BNE     GETK6
GETK5   INY
GETK6   STY     SHIFT
        LDX     #GETKTE-GETKTB-2
        LDA     KEY
        CMP     #'~'
        BNE     GETK7
        LDA     PAR1         ;ESC [ number ~
GETK7   CMP     GETKTB,X
        BEQ     GETK8
        DEX
        DEX
        BPL     GETK7
        JMP     GETKEY       ;unknown, ignore
GETK8   LDA     PAR2
        CMP     #$05         ;Ctrl
        LDA     GETKTB+1,X
        BCC     GETK9
        CMP     #KHOME
        BEQ     GETKC
        CMP     #KEND
        BNE     GETK9
GETKC   CLC                  ;KHOME, KEND to KTOP, KBOT
        ADC     #KTOP-KHOME
GETK9   RTS
GETKTB  .BYTE   'A',KUP,'B',KDOWN,'C',KRIGHT,'D',KLEFT
        .BYTE   'H',KHOME,'F',KEND
        .BYTE   1,KHOME,7,KHOME,4,KEND,8,KEND
        .BYTE   2,KINS,3,KDEL,5,KPGUP,6,KPGDN
GETKTE
;
; --------------------------------------------------------------
;  Text. The cursor is at the gap, so moving the cursor moves
;  characters over the gap.
;
;  FWD     move over the next character, in A. C=1 at the end
;  BACK    move back over a character, in A. C=1 at the begin
;  Both keep X and count lines in ROW
; --------------------------------------------------------------
FWD     JSR     ATEND
        BCS     FWD3
        LDY     #$00
        LDA     (GAPHI),Y
        STA     (GAPLO),Y
        INC     GAPHI
        BNE     FWD1
        INC     GAPHI+1
FWD1    JSR     INCLO
        CMP     #$0D
        BNE     FWD2
        INC     ROW
        BNE     FWD2
        INC     ROW+1
FWD2    CLC
FWD3    RTS
;
BACK    JSR     DELLO
        BCS     BACK2
        PHA
        LDA     GAPHI
        BNE     BACK1
        DEC     GAPHI+1
BACK1   DEC     GAPHI
        PLA
        STA     (GAPHI),Y
BACK2   RTS
;
;  DELLO   delete the character before the cursor, returns it in
;          A, Y = 0. C=1 at the begin
DELLO   LDA     GAPLO
        CMP     TXTB
        BNE     DELL1
        LDA     GAPLO+1
        CMP     TXTB+1
        BEQ     DELL4        ;C=1
DELL1   LDA     GAPLO
        BNE     DELL2
        DEC     GAPLO+1
DELL2   DEC     GAPLO
        LDY     #$00
        LDA     (GAPLO),Y
        CMP     #$0D
        BNE     DELL3
        PHA
        LDA     ROW
        BNE     DELL5
        DEC     ROW+1
DELL5   DEC     ROW
        PLA
DELL3   CLC
DELL4   RTS
;
INCLO   INC     GAPLO
        BNE     INCLO1
        INC     GAPLO+1
INCLO1  RTS
;
;  PUTTXT  insert A before the cursor. C=1 if the text is full.
;          One byte stays free for the $00 at the end. Keeps X
PUTTXT  PHA
        SEC
        LDA     GAPHI
        SBC     GAPLO
        TAY
        LDA     GAPHI+1
        SBC     GAPLO+1
        BNE     PUTT1
        CPY     #$02
        BCS     PUTT1
        PLA
        SEC
        RTS
PUTT1   PLA
        LDY     #$00
        STA     (GAPLO),Y
        JSR     INCLO
        CMP     #$0D
        BNE     PUTT2
        INC     ROW
        BNE     PUTT2
        INC     ROW+1
PUTT2   CLC
        RTS
;
;  ATEND   C=1 if the cursor is at the end of the text
;  ATEOL   C=1 if it is at the end of a line. Both keep X
ATEND   LDA     GAPHI
        CMP     TXTE
        BNE     ATEND1
        LDA     GAPHI+1
        CMP     TXTE+1
        BEQ     ATEND2       ;C=1
ATEND1  CLC
ATEND2  RTS
ATEOL   JSR     ATEND
        BCS     ATEOL1
        LDY     #$00
        LDA     (GAPHI),Y
        CMP     #$0D
        BEQ     ATEOL1       ;C=1
        CLC
ATEOL1  RTS
;
;  TOTOP, TOBOT, TOPOS  move the cursor to the begin, to the end or
;          to position SAVPOS (as LPTR). Faster than FWD and BACK
TOPOS   LDA     GAPLO
        CMP     SAVPOS
        LDA     GAPLO+1
        SBC     SAVPOS+1
        BCC     TOPOS1       ;forward
        LDA     SAVPOS
        LDX     SAVPOS+1
        JMP     MOVBCK
TOPOS1  LDA     SAVPOS       ;add the gap
        ADC     GAPHI        ;C = 0
        TAY
        LDA     SAVPOS+1
        ADC     GAPHI+1
        TAX
        TYA
        SEC
        SBC     GAPLO
        TAY
        TXA
        SBC     GAPLO+1
        TAX
        TYA
        JMP     MOVFWD
TOBOT   LDA     TXTE
        LDX     TXTE+1
;
;  MOVFWD  forward until GAPHI = A, X
MOVFWD  STA     LIMIT
        STX     LIMIT+1
        LDY     #$00
MOVF1   LDA     GAPHI
        CMP     LIMIT
        BNE     MOVF2
        LDA     GAPHI+1
        CMP     LIMIT+1
        BEQ     MOVF9
MOVF2   LDA     (GAPHI),Y
        STA     (GAPLO),Y
        CMP     #$0D
        BEQ     MOVF5
MOVF3   INC     GAPHI
        BNE     MOVF4
        INC     GAPHI+1
MOVF4   INC     GAPLO
        BNE     MOVF1
        INC     GAPLO+1
        BNE     MOVF1
MOVF5   INC     ROW
        BNE     MOVF3
        INC     ROW+1
        JMP     MOVF3
MOVF9   RTS
;
TOTOP   LDA     TXTB
        LDX     TXTB+1
;
;  MOVBCK  back until GAPLO = A, X
MOVBCK  STA     LIMIT
        STX     LIMIT+1
        LDY     #$00
MOVB1   LDA     GAPLO
        CMP     LIMIT
        BNE     MOVB2
        LDA     GAPLO+1
        CMP     LIMIT+1
        BEQ     MOVF9
        LDA     GAPLO
MOVB2   TAX                  ;low byte
        BNE     MOVB3
        DEC     GAPLO+1
MOVB3   DEC     GAPLO
        LDA     GAPHI
        BNE     MOVB4
        DEC     GAPHI+1
MOVB4   DEC     GAPHI
        LDA     (GAPLO),Y
        STA     (GAPHI),Y
        CMP     #$0D
        BNE     MOVB1
        LDA     ROW
        BNE     MOVB5
        DEC     ROW+1
MOVB5   DEC     ROW
        JMP     MOVB1
;
;  CLEAR   make the text empty
CLEAR   LDA     TXTB
        STA     GAPLO
        LDA     TXTB+1
        STA     GAPLO+1
        LDA     TXTE
        STA     GAPHI
        LDA     TXTE+1
        STA     GAPHI+1
        LDA     #$00
        STA     ROW
        STA     ROW+1
        STA     MARKON
        LDA     #$01
        STA     FULL
        RTS
;
;  OPNOLD  find the $00 after the text in the text area, cursor
;          to the begin. C=1 and an empty text if there is none
OPNOLD  LDA     TXTB
        STA     PTR
        LDA     TXTB+1
        STA     PTR+1
        LDY     #$00
OPN1    LDA     PTR
        CMP     TXTE
        BNE     OPN2
        LDA     PTR+1
        CMP     TXTE+1
        BEQ     OPN4         ;C=1
OPN2    LDA     (PTR),Y
        BEQ     OPN3
        JSR     INCPTR
        JMP     OPN1
OPN3    LDA     PTR
        STA     GAPLO
        LDA     PTR+1
        STA     GAPLO+1
        JSR     TOTOP
        LDA     #$00
        STA     ROW
        STA     ROW+1
        CLC
OPN4    RTS
;
INCPTR  INC     PTR
        BNE     INCP1
        INC     PTR+1
INCP1   RTS
;
;  GETP    next character of the text at PTR in A, skips the gap.
;          C=1 at the end of the text. Keeps X
GETP    LDA     PTR
        CMP     GAPLO
        BNE     GETP1
        LDA     PTR+1
        CMP     GAPLO+1
        BNE     GETP1
        LDA     GAPHI
        STA     PTR
        LDA     GAPHI+1
        STA     PTR+1
GETP1   LDA     PTR
        CMP     TXTE
        BNE     GETP2
        LDA     PTR+1
        CMP     TXTE+1
        BEQ     GETP3        ;C=1
GETP2   LDY     #$00
        LDA     (PTR),Y
        JSR     INCPTR
        INC     LPTR
        BNE     GETP4
        INC     LPTR+1
GETP4   CLC
GETP3   RTS
;
;  PTRCUR  PTR, LPTR = cursor
PTRCUR  LDA     GAPLO
        STA     PTR
        STA     LPTR
        LDA     GAPLO+1
        STA     PTR+1
        STA     LPTR+1
        RTS
;
;  PTRBCK  PTR, LPTR one back, before the gap only. Character in A,
;          C=1 at the begin. Keeps X
PTRBCK  LDA     PTR
        CMP     TXTB
        BNE     PTRB1
        LDA     PTR+1
        CMP     TXTB+1
        BEQ     PTRB3        ;C=1
PTRB1   LDA     PTR
        BNE     PTRB2
        DEC     PTR+1
        DEC     LPTR+1
PTRB2   DEC     PTR
        DEC     LPTR
        LDY     #$00
        LDA     (PTR),Y
        CLC
PTRB3   RTS
;
;  CALCOL  COL = column of the cursor (at most MAXCOL)
;          PTR = begin of the line. C=1 if it is the first line
CALCOL  JSR     PTRCUR
        LDX     #$00
CALC1   JSR     PTRBCK
        BCS     CALC3
        CMP     #$0D
        BEQ     CALC2
        CPX     #MAXCOL
        BEQ     CALC1
        INX
        BNE     CALC1
CALC2   JSR     INCPTR
        CLC
CALC3   STX     COL
        RTS
;
;  LINABV  A = number of lines above the cursor line, at most A
LINABV  STA     CNT
        JSR     PTRCUR
        LDX     #$00
LINA1   CPX     CNT
        BEQ     LINA2
        JSR     PTRBCK
        BCS     LINA2
        CMP     #$0D
        BNE     LINA1
        INX
        BNE     LINA1
LINA2   TXA
        RTS
;
; --------------------------------------------------------------
;  Screen
;
;  PRSTR   print the string at A (low), X (high), ended by $00
;          $01-$04 in it print an address: TXTB, TXTEN, SAVADR,
;          SAVEND
; --------------------------------------------------------------
PRSTR   STA     PRSLD+1      ;no page zero: also used after EDRES
        STX     PRSLD+2
        TYA
        PHA
        LDY     #$00
PRSLD   LDA     $FFFF,Y
        BEQ     PRS9
        CMP     #$05
        BCC     PRS2
        JSR     KPUT
PRS1    INY
        BNE     PRSLD
PRS9    PLA
        TAY
        RTS
PRS2    ASL     A            ;address
        TAX
        LDA     PRSADR-2,X
        STA     PRSHI+1
        LDA     PRSADR-1,X
        STA     PRSHI+2
        LDX     #$01
        JSR     PRSHI
        DEX
        JSR     PRSHI
        JMP     PRS1
PRSHI   LDA     $FFFF,X
PRBYT   PHA                  ;print A as two hex digits
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     PRSNIB
        PLA
        AND     #$0F
PRSNIB  CMP     #$0A
        BCC     PRSN1
        ADC     #$06         ;C = 1
PRSN1   ADC     #$30
        JMP     KPUT
PRSADR  .WORD   TXTB,TXTEN,SAVADR,SAVEND
;
;  ESCAP   print ESC [
ESCAP   LDA     #$1B
        JSR     KPUT
        LDA     #'['
        JMP     KPUT
;
;  ESCK    clear up to the end of the line
ESCK    JSR     ESCAP
        LDA     #'K'
        JMP     KPUT
;
;  GOTO    cursor to row A, column X (from 0)
GOTO    PHA
        JSR     ESCAP
        PLA
        JSR     DECOUT
        LDA     #$3B
        JSR     KPUT
        TXA
        JSR     DECOUT
        LDA     #'H'
        JMP     KPUT
;
;  DECOUT  print A+1 decimal, 1-99. Keeps X
DECOUT  CLC
        ADC     #$01
        LDY     #'0'-1
        SEC
DECO1   INY
        SBC     #10
        BCS     DECO1
        ADC     #10+'0'
        CPY     #'0'
        BEQ     DECO2
        PHA
        TYA
        JSR     KPUT
        PLA
DECO2   JMP     KPUT
;
;  GOCUR   screen cursor to the text cursor
GOCUR   SEC
        LDA     COL
        SBC     LEFTC
        TAX
        LDA     ROW
        JMP     GOTO
;
;  REGION  scroll the rows A-TXROWS only. NOREG all text rows
REGION  PHA
        JSR     ESCAP
        PLA
        JSR     DECOUT
        LDA     #SREG&$FF
        LDX     #SREG/256
        JMP     PRSTR
NOREG   LDA     #$00
        BEQ     REGION
;
;  SETREV  reverse video on (A<>0) or off, if it is not already.
;          Keeps X
SETREV  CMP     REVON
        BEQ     SETR2
        STA     REVON
        JSR     ESCAP
        LDA     REVON
        BEQ     SETR1
        LDA     #'7'
        JSR     KPUT
SETR1   LDA     #'m'
        JMP     KPUT
SETR2   RTS
;
;  SCRINI  prepare the screen
SCRINI  LDA     #SINIT&$FF
        LDX     #SINIT/256
        JSR     PRSTR
        LDA     #$00
        STA     REVON
        JSR     NOREG
;
;  STATUS  help on the last row
STATUS  LDX     #$02         ;INS or OVR in the text
        LDA     OVERF
        BEQ     STAT1
        LDX     #$05
STAT1   LDY     #$02
STAT2   LDA     MINSOV,X
        STA     MHELPM,Y
        DEX
        DEY
        BPL     STAT2
        LDA     #MHELP&$FF
        LDX     #MHELP/256
        JSR     MSGOUT
        LDA     #$00
        STA     MSGF
        RTS
;
;  MSGOUT  print string A, X on the last row
MSGOUT  PHA
        TXA
        PHA
        LDA     #TXROWS
        LDX     #$00
        JSR     GOTO
        LDA     #$01
        STA     MSGF
        JSR     SETREV
        PLA
        TAX
        PLA
        JSR     PRSTR
        LDA     #$00
        STA     NOGO
        JSR     SETREV
        JMP     ESCK
;
;  SETSEL  SELLO, SELHI = selection. Nothing: both 0
SETSEL  LDA     #$00
        STA     SELLO
        STA     SELLO+1
        STA     SELHI
        STA     SELHI+1
        LDA     MARKON
        BEQ     SETS2
        LDA     MARK         ;MARK before the cursor?
        CMP     GAPLO
        LDA     MARK+1
        SBC     GAPLO+1
        BCS     SETS1
        LDA     MARK
        STA     SELLO
        LDA     MARK+1
        STA     SELLO+1
        LDA     GAPLO
        STA     SELHI
        LDA     GAPLO+1
        STA     SELHI+1
        RTS
SETS1   LDA     GAPLO
        STA     SELLO
        LDA     GAPLO+1
        STA     SELLO+1
        LDA     MARK
        STA     SELHI
        LDA     MARK+1
        STA     SELHI+1
SETS2   RTS
;
;  INSEL   A = 1 if LPTR is in the selection, else 0. Keeps X
INSEL   LDA     LPTR
        CMP     SELLO
        LDA     LPTR+1
        SBC     SELLO+1
        BCC     INSEL1       ;before it
        LDA     LPTR
        CMP     SELHI
        LDA     LPTR+1
        SBC     SELHI+1
        BCS     INSEL1       ;after it
        LDA     #$01
        RTS
INSEL1  LDA     #$00
        RTS
;
;  DRWLIN  print the line at PTR, from its begin, on the screen row
;          of the cursor
;  DRWRST  X = column of PTR: print the rest of the line. C=1 if
;          nothing was printed
DRWLIN  LDX     #$00
DRWRST  LDA     #$00
        STA     DRAWN
DRWL1   JSR     INSEL
        STA     TMP
        JSR     GETP
        BCS     DRWL8        ;end of the text
        STA     TMP+1
        CPX     #$FF         ;more than 255 columns
        BEQ     DRWL3
        TXA                  ;in the window?
        SEC
        SBC     LEFTC
        BCC     DRWL3
        CMP     #WIDTH
        BCS     DRWL3
        LDA     TMP
        JSR     SETREV
        LDA     TMP+1
        CMP     #$0D
        BEQ     DRWL4
        CMP     #$20         ;control characters as a dot
        BCC     DRWL5
        CMP     #$7F
        BCC     DRWL6
DRWL5   LDA     #'.'
DRWL6   JSR     KPUT
        STA     DRAWN
DRWL3   LDA     TMP+1
        CMP     #$0D
        BEQ     DRWL8
        CPX     #$FF
        BEQ     DRWL1
        INX
        BNE     DRWL1
DRWL4   LDA     TMP          ;selected CR: reverse space
        BEQ     DRWL8
        LDA     #' '
        JSR     KPUT
        STA     DRAWN
DRWL8   LDA     #$00
        JSR     SETREV
        JSR     ESCK
        CLC
        LDA     DRAWN
        BNE     DRWL9
        SEC
DRWL9   RTS
;
;  SEEK    PTR = begin of the line on screen row A
SEEK    STA     TMP
        JSR     PTRCUR
        LDA     ROW
        SEC
        SBC     TMP
        BCC     SEEK3        ;below the cursor
        TAX
        INX                  ;number of CRs to find
SEEK1   JSR     PTRBCK
        BCS     SEEK9
        CMP     #$0D
        BNE     SEEK1
        DEX
        BNE     SEEK1
        JSR     INCPTR
        INC     LPTR
        BNE     SEEK9
        INC     LPTR+1
SEEK9   RTS
SEEK3   EOR     #$FF         ;TMP - ROW
        TAX
        INX
SEEK4   JSR     GETP
        BCS     SEEK9
        CMP     #$0D
        BNE     SEEK4
        DEX
        BNE     SEEK4
        RTS
;
;  DRWROW  print the screen rows A up to and including X
DRWROW  STA     DROW
        STX     DLAST
        JSR     SETSEL
        LDA     DROW
        JSR     SEEK
        LDA     DROW
        LDX     #$00
        JSR     GOTO
DRWR1   JSR     DRWLIN
        LDA     DROW
        CMP     DLAST
        BCS     DRWR2
        INC     DROW
        LDA     #$0D         ;next row
        JSR     KPUT
        LDA     #$0A
        JSR     KPUT
        BNE     DRWR1
DRWR2   LDA     #$00
        STA     NOGO
        RTS
;
;  CLIP    signed row A (low), X (high) to a row on the screen in A
CLIP    CPX     #$00
        BMI     CLIP1
        BNE     CLIP2
        CMP     #TXROWS
        BCC     CLIP3
CLIP2   LDA     #TXROWS-1
CLIP3   RTS
CLIP1   LDA     #$00
        RTS
;
;  DRWRNG  print the rows between row A, X (signed) and the cursor
DRWRNG  JSR     CLIP
        PHA
        LDA     ROW
        LDX     ROW+1
        JSR     CLIP
        STA     TMP
        PLA
        CMP     TMP
        BCS     DRWN1
        LDX     TMP
        JMP     DRWROW
DRWN1   TAX
        LDA     TMP
        JMP     DRWROW
;
;  SETROW  the cursor line comes on row A: ROW, MROW and OLDROW
;          change with the screen
SETROW  SEC
        SBC     ROW
        STA     TMP
        LDA     #$00
        SBC     ROW+1
        STA     TMP+1
        LDX     #$04
SETRW1  CLC
        LDA     ROW,X
        ADC     TMP
        STA     ROW,X
        LDA     ROW+1,X
        ADC     TMP+1
        STA     ROW+1,X
        DEX
        DEX
        BPL     SETRW1
        RTS
;
; --------------------------------------------------------------
;  UPDATE  bring the screen up to date after a command
;    FULL   <>0: all rows
;    BELOW  <>0: from the cursor row to the end
;    LINEF  <>0: the cursor row
;    MARKON <>0: the rows between the old and the new cursor row
;    NOGO   <>0: the screen cursor is already right
; --------------------------------------------------------------
UPDATE  JSR     CALCOL
        LDA     COL          ;in the window?
        SEC
        SBC     LEFTC
        BCC     UPD1
        CMP     #WIDTH
        BCC     UPD3
UPD1    LDA     COL          ;no, other LEFTC
        CMP     #WIDTH
        BCS     UPD2
        LDA     #40          ;gives 0
UPD2    SEC
        SBC     #40
        STA     LEFTC
        LDA     #$01
        STA     FULL
UPD3    LDA     ROW+1        ;row on the screen?
        BMI     UPD5
        BNE     UPD6
        LDA     ROW
        CMP     #TXROWS
        BCC     UPD7
        BNE     UPD6
        LDA     FULL
        BNE     UPD6
        LDA     #TXROWS-1    ;one below: scroll up
        LDX     #$00
        JSR     GOTO
        LDA     #$0A         ;LF: the console of the KIM-1 Simulator
        JSR     KPUT         ;ignores the region in ESC D
        LDA     #TXROWS-1
UPD4    STA     TMP1
        JSR     SETROW
        LDA     TMP1
        TAX
        JSR     DRWROW
        JMP     UPD8
UPD5    AND     ROW          ;one above: scroll down
        CMP     #$FF
        BNE     UPD6
        LDA     FULL
        BNE     UPD6
        LDX     #$00
        JSR     GOTO0
        LDA     #'M'
        JSR     ESCCH
        LDA     #$00
        BEQ     UPD4
UPD6    LDA     #TXROWS/2    ;far away: cursor in the middle
        BNE     UPD6A
UPD7    LDA     FULL
        BEQ     UPD8
        LDA     ROW
UPD6A   JSR     LINABV
        JSR     SETROW
        LDA     #$00
        LDX     #TXROWS-1
        BNE     UPD10
UPD8    LDA     BELOW
        BEQ     UPD9
        LDA     ROW
        LDX     #TXROWS-1
        BNE     UPD10
UPD9    LDA     MARKON
        BEQ     UPD9A
        LDA     SELDON       ;already done by CLEFT, CRIGHT?
        BNE     UPD11
        LDA     OLDROW
        LDX     OLDROW+1
        JSR     DRWRNG
        JMP     UPD11
UPD9A   LDA     LINEF
        BEQ     UPD11
        LDA     ROW
        TAX
UPD10   JSR     DRWROW
UPD11   LDA     KEEPG        ;column for up and down
        BNE     UPD12
        LDA     COL
        STA     GOAL
UPD12   LDA     MSGF         ;help back
        CMP     #$02
        BNE     UPD13
        JSR     STATUS
UPD13   LDA     NOGO
        BNE     UPD14
        JSR     GOCUR
UPD14   LDA     #$00
        STA     FULL
        STA     BELOW
        STA     LINEF
        STA     SELDON
        STA     KEEPG
        STA     NOGO
        RTS
;
GOTO0   LDA     #$00
        JMP     GOTO
;
;  ESCCH   print ESC and A
ESCCH   PHA
        LDA     #$1B
        JSR     KPUT
        PLA
        JMP     KPUT
;
BEEP    LDA     #$07
        JMP     KPUT
;
; --------------------------------------------------------------
;  Commands that move the cursor
;
;  PREMOV  Shift starts a selection. A cursor key without Shift
;          ends a selection that was made with Shift
; --------------------------------------------------------------
PREMOV  LDA     SHIFT
        BEQ     PREM1
        LDA     MARKON
        BNE     PREM2
        LDA     #$01
        STA     SHSEL
        JMP     SETMRK
PREM1   LDA     MARKON
        BEQ     PREM2
        LDA     SHSEL
        BEQ     PREM2
        JMP     DROPSL
PREM2   RTS
;
SETMRK  LDA     GAPLO
        STA     MARK
        LDA     GAPLO+1
        STA     MARK+1
        LDA     ROW
        STA     MROW
        LDA     ROW+1
        STA     MROW+1
        LDA     #$01
        STA     MARKON
        RTS
;
;  DROPSL  end the selection, print its rows normal
DROPSL  LDA     MARKON
        BEQ     DROPS1
        LDA     #$00
        STA     MARKON
        LDA     MROW
        LDX     MROW+1
        JSR     DRWRNG
        JMP     GOCUR
DROPS1  RTS
;
CLEFT   JSR     PREMOV
        JSR     BACK
        BCS     CLEFT9
        CMP     #$0D
        BEQ     CLEFT9
        LDX     MARKON       ;selecting: print this character again
        BEQ     CLEFT9
        LDA     COL
        CMP     #MAXCOL
        BCS     CLEFT9
        CMP     LEFTC
        BEQ     CLEFT9       ;C=1 or equal: window moves
        JSR     SETSEL
        JSR     PTRCUR
        DEC     COL          ;no backspace: some terminals erase
        JSR     GOCUR
        JSR     ONECHR
        JSR     GOCUR
CLEFT8  LDA     #$01
        STA     SELDON
        STA     NOGO
CLEFT9  RTS
;
CRIGHT  LDA     COL
        STA     TMP1
        JSR     PREMOV
        JSR     FWD
        BCS     CLEFT9
        CMP     #$0D
        BEQ     CLEFT9
        LDX     MARKON
        BEQ     CLEFT9
        LDA     TMP1
        CMP     #MAXCOL-1
        BCS     CLEFT9
        SEC
        SBC     LEFTC
        CMP     #WIDTH-1
        BCS     CLEFT9       ;window moves
        JSR     SETSEL
        JSR     PTRCUR
        JSR     PTRBCK
        JSR     ONECHR
        JMP     CLEFT8
;
;  ONECHR  print the character at PTR as it is in the selection
ONECHR  JSR     INSEL
        JSR     SETREV
        JSR     GETP
        CMP     #$20
        BCC     ONEC1
        CMP     #$7F
        BCC     ONEC2
ONEC1   LDA     #'.'
ONEC2   JSR     KPUT
        LDA     #$00
        JMP     SETREV
;
CHOME   JSR     PREMOV
CHOME1  JSR     BACK
        BCS     CHOME2
        CMP     #$0D
        BNE     CHOME1
        JMP     FWD
CHOME2  RTS
;
CEND    JSR     PREMOV
CEND1   JSR     ATEOL
        BCS     CHOME2
        JSR     FWD
        JMP     CEND1
;
CTOP    JSR     PREMOV
        JMP     TOTOP
CBOT    JSR     PREMOV
        JMP     TOBOT
;
CUP     JSR     PREMOV
        INC     KEEPG
;
;  UP1     one line up. C=1 if this is the first line
UP1     JSR     CALCOL
        BCS     UP1D
UP1A    JSR     BACK
        CMP     #$0D
        BNE     UP1A
        JSR     CALCOL       ;PTR = begin of the line above
        CLC
        LDA     PTR
        ADC     GOAL
        TAY
        LDA     PTR+1
        ADC     #$00
        TAX
        TYA                  ;line shorter than GOAL?
        CMP     GAPLO
        TXA
        SBC     GAPLO+1
        BCS     UP1C
        TYA
        JSR     MOVBCK
UP1C    CLC
UP1D    RTS
;
CDOWN   JSR     PREMOV
        INC     KEEPG
;
;  DN1     one line down. C=1 if this is the last line
DN1     LDA     GAPHI
        STA     PTR
        LDA     GAPHI+1
        STA     PTR+1
DN1A    JSR     GETP1        ;is there a CR?
        BCS     DN1E
        CMP     #$0D
        BNE     DN1A
DN1B    JSR     FWD
        CMP     #$0D
        BNE     DN1B
        LDX     #$00
DN1C    CPX     GOAL
        BCS     DN1D
        JSR     ATEOL
        BCS     DN1D
        JSR     FWD
        INX
        BNE     DN1C
DN1D    CLC
DN1E    RTS
;
CPGUP   LDA     #$00
        BEQ     PAGE
CPGDN   LDA     #$01
PAGE    STA     PGDIR
        JSR     PREMOV
        INC     KEEPG
        LDA     ROW          ;the cursor stays on this row
        STA     PGROW
        LDA     #TXROWS-1
        STA     PGCNT
PAGE1   LDA     PGDIR
        BNE     PAGE2
        JSR     UP1
        JMP     PAGE3
PAGE2   JSR     DN1
PAGE3   BCS     PAGE4
        DEC     PGCNT
        BNE     PAGE1
PAGE4   LDA     PGCNT
        CMP     #TXROWS-1
        BEQ     PAGE5        ;did not move
        LDA     PGROW
        JSR     SETROW
        LDA     #$01
        STA     FULL
PAGE5   RTS
;
CDRAW   JSR     SCRINI
        LDA     #$01
        STA     FULL
        RTS
;
;  CLINE   go to a line, 1 is the first. Only Return: CDRAW
CLINE   JSR     DROPSL
        LDA     #MLINE&$FF
        LDX     #MLINE/256
        JSR     ASK
        BCS     PAGE5
        LDX     INLEN
        BEQ     CDRAW
        CPX     #$05         ;at most 4 digits
        BCS     CLIN9
        LDX     #$00
        STX     CNT
        STX     CNT+1
CLIN1   LDA     INBUF,X      ;CNT = number, BCD
        SEC
        SBC     #'0'
        CMP     #10
        BCS     CLIN9
        LDY     #$04
CLIN2   ASL     CNT
        ROL     CNT+1
        DEY
        BNE     CLIN2
        ORA     CNT
        STA     CNT
        INX
        CPX     INLEN
        BNE     CLIN1
        LDA     GAPLO
        STA     SAVPOS
        LDA     GAPLO+1
        STA     SAVPOS+1
        JSR     TOTOP
        JSR     CLIND        ;line 0 is also the first
        BCC     CLIN8
CLIN3   JSR     CLIND
        BCC     CLIN8
CLIN4   JSR     FWD          ;to the next line
        BCS     CLIN7
        CMP     #$0D
        BNE     CLIN4
        BEQ     CLIN3
CLIN7   JSR     TOPOS        ;no such line, back
CLIN9   JMP     CNEXT9
;
;  CLIND   CNT = CNT - 1, BCD. C=0 if it was 0
CLIND   SED
        SEC
        LDA     CNT
        SBC     #$01
        STA     CNT
        LDA     CNT+1
        SBC     #$00
        STA     CNT+1
        CLD
CLIN8   RTS
;
CQUIT   LDA     #$01
        STA     QUITF
        RTS
;
; --------------------------------------------------------------
;  Commands that change the text
; --------------------------------------------------------------
INSCH   JSR     DROPSL
        LDA     COL
        CMP     #MAXCOL
        BCS     INSCH8
        LDA     OVERF        ;overwrite: remove the next character
        BEQ     INSCH1
        JSR     ATEOL
        BCS     INSCH1       ;not at the end of the line
        INC     GAPHI
        BNE     INSCH1
        INC     GAPHI+1
INSCH1  LDA     KEY
        JSR     PUTTXT
        BCS     INSFUL
        SEC
        LDA     COL
        SBC     LEFTC
        INC     COL
        CMP     #WIDTH-1
        BCS     INSCH9       ;the window moves
        LDA     KEY
        JSR     KPUT
        LDA     OVERF
        BNE     INSCH7
        JSR     ATEOL
        BCS     INSCH7       ;at the end of the line
;
;  RESTLN  print the text behind the cursor again
RESTLN  LDA     COL
        CMP     #MAXCOL
        BCC     RESTL1
        JMP     JOIN2        ;column not known: the whole line
RESTL1  JSR     SETSEL
        JSR     PTRCUR
        LDX     COL
        JSR     DRWRST
        BCS     INSCH7
        JSR     GOCUR        ;back to the cursor
INSCH7  LDA     #$01
        STA     NOGO
INSCH9  RTS
INSCH8  JMP     BEEP
INSFUL  LDA     #MFULL&$FF
        LDX     #MFULL/256
ERRMSG  JSR     MSGOUT
        JMP     BEEP
;
;  COVER   insert or overwrite. A LF after a CR is ignored, that
;          comes from pasted text
COVER   LDA     KEY
        CMP     #$0A
        BNE     COVER1
        LDA     LASTK
        CMP     #$0D
        BEQ     COVER2
COVER1  LDA     OVERF
        EOR     #$01
        STA     OVERF
        JMP     STATUS
COVER2  RTS
;
CTAB    LDA     OVERF        ;always insert
        PHA
        LDA     #$00
        STA     OVERF
        JSR     CTAB0
        PLA
        STA     OVERF
        RTS
CTAB0   LDA     #' '
        STA     KEY
CTAB1   LDA     COL
        CMP     #MAXCOL
        BCS     INSCH9
        JSR     INSCH
        LDA     MSGF         ;full?
        CMP     #$01
        BEQ     INSCH9
        LDA     COL
        AND     #$07
        BNE     CTAB1
        RTS
;
CENTER  JSR     DROPSL
        LDA     #$0D
        JSR     PUTTXT
        BCS     INSFUL
        JSR     ESCK
        LDA     LEFTC
        BNE     CENT2        ;the window moves
        LDA     ROW
        CMP     #TXROWS
        BCS     CENT2        ;UPDATE scrolls
        CMP     #TXROWS-1
        BCS     CENT1        ;last row
#IF INSLIN == 0
        LDA     #$01         ;print from the cursor row
        STA     BELOW
        BNE     CENT2        ;always
#ENDIF
#IF INSLIN == 1
        LDX     #$00         ;move the rows below one down
        JSR     GOTO
        LDA     #SINSL&$FF
        LDX     #SINSL/256
        JSR     PRSTR
#ENDIF
#IF INSLIN == 2
        JSR     REGION       ;move the rows below one down
        LDA     ROW
        LDX     #$00
        JSR     GOTO
        LDA     #'M'
        JSR     ESCCH
        JSR     NOREG
#ENDIF
CENT1   LDA     #$01
        STA     LINEF
CENT2   LDA     #$00
        STA     NOGO
        RTS
;
CBS     LDA     MARKON
        BNE     DELSEL
        JSR     DELLO
        BCS     CBS9
        CMP     #$0D
        BEQ     JOIN
        LDA     COL
        CMP     #MAXCOL
        BCC     CBS1
        JMP     JOIN2        ;print the whole line
CBS1    LDA     LEFTC
        CMP     COL
        BCS     CBS8         ;the window moves
        DEC     COL
        LDA     #$08
        JSR     KPUT
        JMP     RESTLN
CBS9    JMP     BEEP
CBS8    RTS
;
CDEL    LDA     MARKON
        BNE     DELSEL
        JSR     ATEND
        BCS     CBS9
        LDY     #$00
        LDA     (GAPHI),Y
        INC     GAPHI
        BNE     CDEL1
        INC     GAPHI+1
CDEL1   CMP     #$0D
        BEQ     JOIN
        JMP     RESTLN
;
;  JOIN    two lines became one: move the rows below one up
JOIN    LDA     ROW+1
        BMI     JOIN3        ;above the screen
        LDX     ROW
        INX
        CPX     #TXROWS
        BCS     JOIN2        ;no rows below
        CPX     #TXROWS-1
        BCS     JOIN1
        TXA
        JSR     REGION
        LDA     #TXROWS-1
        LDX     #$00
        JSR     GOTO
        LDA     #$0A
        JSR     KPUT
        JSR     NOREG
JOIN1   LDA     #TXROWS-1
        TAX
        JSR     DRWROW
JOIN2   LDA     #$01
        STA     LINEF
        RTS
JOIN3   LDA     #$01
        STA     FULL
        RTS
;
;  DELSEL  delete the selection
DELSEL  JSR     SETSEL
        LDA     #$00
        STA     MARKON
        LDA     SELHI        ;cursor to the end of it
        STA     SAVPOS
        LDA     SELHI+1
        STA     SAVPOS+1
        JSR     TOPOS
DELS1   LDA     GAPLO
        CMP     SELLO
        BNE     DELS2
        LDA     GAPLO+1
        CMP     SELLO+1
        BEQ     DELS3
DELS2   JSR     DELLO
        JMP     DELS1
DELS3   LDA     #$01
        STA     BELOW
        RTS
;
CMARK   LDA     MARKON
        BNE     CMARK1
        STA     SHSEL
        JSR     SETMRK
        LDA     #MMARK&$FF
        LDX     #MMARK/256
        JMP     MSGOUT
CMARK1  JMP     DROPSL
;
;  CCOPY   copy the selection to the cut and paste area
;  CCUT    and delete it
CCOPY   JSR     COPY
        BCS     CCOP1
        JSR     DROPSL
        LDA     #MCOPY&$FF
        LDX     #MCOPY/256
        JMP     MSGOUT
CCUT    JSR     COPY
        BCC     DELSEL
CCOP1   RTS
;
;  COPY    C=1 and a message if it is not possible
COPY    LDA     #MNOSEL&$FF
        LDX     #MNOSEL/256
        LDY     MARKON
        BEQ     COPY9
        JSR     SETSEL
        SEC                  ;length
        LDA     SELHI
        SBC     SELLO
        STA     CNT
        LDA     SELHI+1
        SBC     SELLO+1
        STA     CNT+1
        SEC                  ;room
        LDA     CLPE
        SBC     CLPB
        STA     TMP
        LDA     CLPE+1
        SBC     CLPB+1
        STA     TMP+1
        LDA     TMP
        CMP     CNT
        LDA     TMP+1
        SBC     CNT+1
        BCS     COPY1
        LDA     #MLARGE&$FF
        LDX     #MLARGE/256
COPY9   JSR     ERRMSG
        SEC
        RTS
COPY1   LDA     CNT
        STA     CLPLEN
        LDA     CNT+1
        STA     CLPLEN+1
        LDA     CLPB
        STA     DST
        LDA     CLPB+1
        STA     DST+1
        JSR     PTRSEL       ;PTR = begin of the selection
COPY2   LDA     LPTR
        CMP     SELHI
        BNE     COPY3
        LDA     LPTR+1
        CMP     SELHI+1
        BEQ     COPY4
COPY3   JSR     GETP
        BCS     COPY4
        STA     (DST),Y
        INC     DST
        BNE     COPY2
        INC     DST+1
        BNE     COPY2
COPY4   CLC
        RTS
;
;  PTRSEL  PTR, LPTR = SELLO
PTRSEL  LDA     SELLO
        STA     PTR
        STA     LPTR
        LDA     SELLO+1
        STA     PTR+1
        STA     LPTR+1
        LDA     SELLO        ;behind the cursor: add the gap
        CMP     GAPLO
        LDA     SELLO+1
        SBC     GAPLO+1
        BCC     PTRS1
        CLC
        LDA     PTR
        ADC     GAPHI
        TAX
        LDA     PTR+1
        ADC     GAPHI+1
        TAY
        SEC
        TXA
        SBC     GAPLO
        STA     PTR
        TYA
        SBC     GAPLO+1
        STA     PTR+1
PTRS1   RTS
;
;  CPASTE  insert the cut and paste area at the cursor
CPASTE  JSR     DROPSL
        LDA     CLPLEN
        STA     CNT
        ORA     CLPLEN+1
        BEQ     CPAS5        ;empty
        LDA     CLPLEN+1
        STA     CNT+1
        JSR     ROOM
        BCS     CPAS6
        LDA     CLPB
        STA     DST
        LDA     CLPB+1
        STA     DST+1
        LDA     ROW          ;first changed row
        STA     PGROW
CPAS1   LDY     #$00
        LDA     (DST),Y
        JSR     PUTTXT
        INC     DST
        BNE     CPAS2
        INC     DST+1
CPAS2   LDA     CNT
        BNE     CPAS3
        DEC     CNT+1
CPAS3   DEC     CNT
        LDA     CNT
        ORA     CNT+1
        BNE     CPAS1
        LDA     ROW+1        ;still on the screen?
        BNE     CPAS4
        LDA     ROW
        CMP     #TXROWS
        BCS     CPAS4
        LDA     PGROW        ;print from the first changed row
        LDX     #TXROWS-1
        JMP     DRWROW
CPAS4   LDA     #$01
        STA     FULL
        RTS
CPAS5   JMP     BEEP
CPAS6   JMP     INSFUL
;
;  ROOM    C=1 if there is no room for CNT characters and the $00
ROOM    SEC
        LDA     GAPHI
        SBC     GAPLO
        STA     TMP
        LDA     GAPHI+1
        SBC     GAPLO+1
        STA     TMP+1
        LDA     CNT
        CMP     TMP
        LDA     CNT+1
        SBC     TMP+1
        RTS
;
CNEW    LDA     #MNEW&$FF
        LDX     #MNEW/256
        JSR     MSGOUT
        JSR     GETKEY
        LDX     #$02
        STX     MSGF
        AND     #$DF
        CMP     #'Y'
        BNE     CNEW1
        JMP     CLEAR
CNEW1   RTS
;
; --------------------------------------------------------------
;  Find and replace
; --------------------------------------------------------------
CFIND   JSR     DROPSL
        JSR     ASKFND
        BCS     CNEW1
        LDX     #$00         ;something new: from the cursor
        LDA     INLEN
        BNE     CNEXT1
CNEXT   JSR     DROPSL       ;the same as before:
        LDX     #$01         ;from the next character
CNEXT1  LDA     FNDLEN
        BEQ     CNEXT9
        LDA     GAPLO
        STA     SAVPOS
        LDA     GAPLO+1
        STA     SAVPOS+1
        JSR     SEARCH
        BCC     CNEW1
        JSR     TOTOP        ;not found: again from the begin
        LDX     #$00
        JSR     SEARCH
        BCC     CNEW1
        JSR     TOPOS        ;not found, back
CNEXT9  LDA     #MNOFND&$FF
        LDX     #MNOFND/256
        JMP     ERRMSG
;
;  ASKFND  ask what to find. Return only: the same as before
ASKFND  LDA     #MFIND&$FF
        LDX     #MFIND/256
        JSR     ASK
        BCS     ASKF2
        LDX     INLEN
        BEQ     ASKF2        ;C=0
        STX     FNDLEN
ASKF1   LDA     INBUF-1,X
        STA     FNDBUF-1,X
        DEX
        BNE     ASKF1
        CLC
ASKF2   RTS
;
;  SEARCH  search from X characters after the cursor to the end of
;          the text. C=0: found, the cursor is there
SEARCH  TXA
        CLC
        ADC     GAPHI
        STA     PTR
        LDA     #$00
        ADC     GAPHI+1
        STA     PTR+1
        SEC                  ;last possible place
        LDA     TXTE
        SBC     FNDLEN
        STA     TMP
        LDA     TXTE+1
        SBC     #$00
        STA     TMP+1
SEAR1   LDA     TMP
        CMP     PTR
        LDA     TMP+1
        SBC     PTR+1
        BCC     SEAR5        ;not found
        LDY     #$00
SEAR2   LDA     (PTR),Y
        CMP     FNDBUF,Y
        BNE     SEAR3
        INY
        CPY     FNDLEN
        BNE     SEAR2
        LDA     PTR          ;found, move the cursor
        LDX     PTR+1
        JSR     MOVFWD
        CLC
        RTS
SEAR3   JSR     INCPTR
        JMP     SEAR1
SEAR5   SEC
        RTS
;
;  CREPL   replace from the cursor to the end of the text
CREPL   JSR     DROPSL
        JSR     ASKFND
        BCS     ASKF2
        LDA     FNDLEN
        BNE     CREP0
        JMP     CNEXT9
CREP0   LDA     #MREPL&$FF
        LDX     #MREPL/256
        JSR     ASK
        BCS     ASKF2
        LDA     #$00
        STA     RALL
CREP1   LDX     #$00
CREP2   JSR     SEARCH
        BCS     CREP9        ;no more
        LDA     RALL
        BNE     CREP4
        STA     MSGF         ;A = 0
        JSR     UPDATE       ;show it
        LDA     #MASK&$FF
        LDX     #MASK/256
        JSR     MSGOUT
        JSR     GOCUR
        JSR     GETKEY
        AND     #$DF
        CMP     #'N'
        BNE     CREP3
        LDX     #$01
        BNE     CREP2
CREP3   CMP     #'Y'
        BEQ     CREP4
        CMP     #'A'
        BNE     CREP9
        STA     RALL
CREP4   LDA     INLEN        ;room?
        STA     CNT
        LDA     #$00
        STA     CNT+1
        JSR     ROOM
        BCS     CREP8
        LDA     FNDLEN       ;remove the old text
        CLC
        ADC     GAPHI
        STA     GAPHI
        BCC     CREP5
        INC     GAPHI+1
CREP5   LDX     #$00         ;insert the new text
CREP6   CPX     INLEN
        BEQ     CREP7
        LDA     INBUF,X
        JSR     PUTTXT
        INX
        BNE     CREP6
CREP7   LDA     #$01
        LDX     RALL
        BEQ     CREP7A
        STA     FULL
        BNE     CREP1
CREP7A  LDA     ROW          ;print this line
        TAX
        JSR     DRWROW
        JMP     CREP1
CREP8   JMP     INSFUL
CREP9   LDA     #MDONE&$FF
        LDX     #MDONE/256
        JMP     MSGOUT
;
; --------------------------------------------------------------
;  ASK     print question A, X and read the answer in INBUF, INLEN.
;          C=1 if ^C was typed
; --------------------------------------------------------------
ASK     JSR     MSGOUT
        LDA     #$00
        STA     INLEN
        JSR     ASKPOS
ASK1    JSR     GETKEY
        LDX     #$02
        STX     MSGF
        LDX     INLEN
        CMP     #$0D
        BEQ     ASK8         ;ready
        CMP     #$03
        BEQ     ASK9         ;C=1
        CMP     #$08
        BEQ     ASK3
        CMP     #$7F
        BEQ     ASK3
        BCS     ASK1         ;cursor keys
        CMP     #$20
        BCC     ASK1
        CPX     #INMAX
        BCS     ASK2
        STA     INBUF,X
        INC     INLEN
        JSR     KPUT
        JMP     ASK1
ASK2    JSR     BEEP
        JMP     ASK1
ASK3    TXA                  ;backspace
        BEQ     ASK2
        DEC     INLEN
        LDA     #SBSP&$FF
        LDX     #SBSP/256
        JSR     PRSTR
        JMP     ASK1
ASK8    CLC
ASK9    RTS
;
;  ASKPOS  the answer starts in column 45
ASKPOS  LDA     #TXROWS
        LDX     #44
        JMP     GOTO
;
; --------------------------------------------------------------
;  Save and load in memory
; --------------------------------------------------------------
CSAVE   JSR     DROPSL
        LDA     #MSAVE&$FF
        LDX     #MSAVE/256
        JSR     ASKADR
        BCS     CSAV9
        SEC                  ;length of the text
        LDA     TXTE
        SBC     GAPHI
        STA     CNT
        LDA     TXTE+1
        SBC     GAPHI+1
        STA     CNT+1
        CLC
        LDA     CNT
        ADC     GAPLO
        STA     CNT
        LDA     CNT+1
        ADC     GAPLO+1
        STA     CNT+1
        SEC
        LDA     CNT
        SBC     TXTB
        STA     CNT
        LDA     CNT+1
        SBC     TXTB+1
        STA     CNT+1
        CLC                  ;address of the $00
        LDA     SAVADR
        ADC     CNT
        STA     SAVEND
        LDA     SAVADR+1
        ADC     CNT+1
        STA     SAVEND+1
        BCS     CSAV8        ;above $FFFF
        JSR     CHKADR
        BCS     CSAV8
        LDA     TXTB         ;copy from the begin
        STA     PTR
        LDA     TXTB+1
        STA     PTR+1
CSAV1   JSR     GETP
        BCC     CSAV2
        LDA     #$00         ;end of the text
CSAV2   STA     TMP
        LDY     #$00
        STA     (DST),Y
        CMP     (DST),Y
        BNE     CSAV7        ;no RAM
        INC     DST
        BNE     CSAV3
        INC     DST+1
CSAV3   LDA     TMP
        BNE     CSAV1
        LDA     #MSAVED&$FF
        LDX     #MSAVED/256
        JMP     MSGOUT
CSAV7   LDA     #MNORAM&$FF
        LDX     #MNORAM/256
        JMP     ERRMSG
CSAV8   LDA     #MBADAD&$FF
        LDX     #MBADAD/256
        JMP     ERRMSG
CSAV9   RTS
;
;  CHKADR  C=1 if SAVADR up to SAVEND is in page 0 or 1, or is used
;          by the editor
CHKADR  LDA     SAVADR+1
        CMP     #$02
        BCC     CHKA9
        LDX     #$08         ;editor, text, cut and paste
CHKA1   LDA     SAVEND       ;ends before it?
        CMP     CHKTAB,X
        LDA     SAVEND+1
        SBC     CHKTAB+1,X
        BCC     CHKA2
        LDA     SAVADR       ;begins after it?
        CMP     CHKTAB+2,X
        LDA     SAVADR+1
        SBC     CHKTAB+3,X
        BCC     CHKA9
CHKA2   TXA
        SEC
        SBC     #$04
        TAX
        BPL     CHKA1
        LDA     SAVADR
        STA     DST
        LDA     SAVADR+1
        STA     DST+1
        CLC
        RTS
CHKA9   SEC
        RTS
;
CLOAD   JSR     DROPSL
        LDA     #MLOAD&$FF
        LDX     #MLOAD/256
        JSR     ASKADR
        BCS     CSAV9
        LDA     SAVADR       ;search the $00
        STA     PTR
        LDA     SAVADR+1
        STA     PTR+1
        SEC                  ;largest length
        LDA     TXTE
        SBC     TXTB
        STA     CNT
        LDA     TXTE+1
        SBC     TXTB+1
        STA     CNT+1
CLOA1   LDY     #$00
        LDA     (PTR),Y
        BEQ     CLOA3
        JSR     INCPTR
        LDA     CNT
        BNE     CLOA2
        DEC     CNT+1
CLOA2   DEC     CNT
        LDA     CNT
        ORA     CNT+1
        BNE     CLOA1
        LDA     #MNOTXT&$FF  ;no $00, or too large
        LDX     #MNOTXT/256
        JMP     ERRMSG
CLOA3   LDA     PTR
        STA     SAVEND
        LDA     PTR+1
        STA     SAVEND+1
        JSR     CHKADR
        BCC     CLOA7
        JMP     CSAV8
CLOA7   JSR     CLEAR
CLOA4   LDY     #$00
        LDA     (DST),Y
        BEQ     CLOA6
        CMP     #$0A         ;no line feeds
        BEQ     CLOA5
        JSR     PUTTXT
CLOA5   INC     DST
        BNE     CLOA4
        INC     DST+1
        BNE     CLOA4
CLOA6   JSR     TOTOP
        LDA     #MLOADD&$FF
        LDX     #MLOADD/256
        JMP     MSGOUT
;
;  ASKADR  print question A, X and read a hex address in SAVADR.
;          Return only: the same as before. C=1: stop
ASKADR  JSR     ASK
        BCS     ASKA9
        LDX     #$00
        LDA     INLEN
        BEQ     ASKA8        ;the same address
        STX     DST
        STX     DST+1
ASKA1   LDA     INBUF,X
        CMP     #'$'         ;$ is allowed
        BEQ     ASKA4
        CMP     #'a'
        BCC     ASKA2
        AND     #$DF
ASKA2   SEC
        SBC     #'0'
        CMP     #10
        BCC     ASKA3
        SBC     #7
        CMP     #10
        BCC     ASKA7
        CMP     #16
        BCS     ASKA7
ASKA3   LDY     #$04
ASKA5   ASL     DST
        ROL     DST+1
        DEY
        BNE     ASKA5
        ORA     DST
        STA     DST
ASKA4   INX
        CPX     INLEN
        BNE     ASKA1
        LDA     DST
        STA     SAVADR
        LDA     DST+1
        STA     SAVADR+1
ASKA8   LDA     SAVADR+1     ;none given yet
        BEQ     ASKA7
        CLC
        RTS
ASKA7   LDA     #MBADAD&$FF
        LDX     #MBADAD/256
        JSR     ERRMSG
        SEC
ASKA9   RTS
;
; --------------------------------------------------------------
;  Strings
; --------------------------------------------------------------
SINIT   .BYTE   $1B,'[','m',$1B,'[','2','J',$00
SEXIT   .BYTE   $1B,'[','r',$1B,'[','2','4',$3B,'1','H',$0D,$0A,$00
SREG    .BYTE   $3B,'2','3','r',$00
SINSL   .BYTE   $1B,'[','1','L',$00
SBSP    .BYTE   $08,' ',$08,$00
MTEXT   .TEXT   "Text "
        .BYTE   $01,'-',$02,$0D,$0A,$00
MHELP   .TEXT   "^W Save ^O Load ^F Find ^R Repl ^B Mark ^C Copy "
        .TEXT   "^K Cut ^V Paste ^Q Quit "
MHELPM  .TEXT   "INS"
        .BYTE   $00
MINSOV  .TEXT   "INSOVR"
MNONE   .TEXT   "No text found, this is a new text"
        .BYTE   $00
MFULL   .TEXT   "Memory full"
        .BYTE   $00
MMARK   .TEXT   "Mark set, select with the cursor keys"
        .BYTE   $00
MCOPY   .TEXT   "Copied"
        .BYTE   $00
MNOSEL  .TEXT   "Nothing selected, use ^B"
        .BYTE   $00
MLARGE  .TEXT   "Selection too large"
        .BYTE   $00
MNEW    .TEXT   "Delete the text? Y/N"
        .BYTE   $00
MNOFND  .TEXT   "Not found"
        .BYTE   $00
MFIND   .TEXT   "Find (Return = same as before):"
        .BYTE   $00
MLINE   .TEXT   "Go to line (Return = draw the screen):"
        .BYTE   $00
MREPL   .TEXT   "Replace by:"
        .BYTE   $00
MASK    .TEXT   "Replace? Y = yes  N = no  A = all  Q = stop"
        .BYTE   $00
MDONE   .TEXT   "Ready"
        .BYTE   $00
MSAVE   .TEXT   "Save to address (Return = "
        .BYTE   $03
        .TEXT   "):"
        .BYTE   $00
MLOAD   .TEXT   "Load from address (Return = "
        .BYTE   $03
        .TEXT   "):"
        .BYTE   $00
MSAVED  .TEXT   "Saved "
        .BYTE   $03,'-',$04,$00
MLOADD  .TEXT   "Loaded "
        .BYTE   $03,'-',$04,$00
MNORAM  .TEXT   "No RAM there"
        .BYTE   $00
MBADAD  .TEXT   "This address is not possible"
        .BYTE   $00
MNOTXT  .TEXT   "No text there, or too large"
        .BYTE   $00
;
; --------------------------------------------------------------
;  Variables
; --------------------------------------------------------------
SAVADR  .WORD   $0000        ;last address of save and load
;
VARS                         ;cleared at the start
ROW     .BLOCK  2            ;screen row of the cursor, signed
MROW    .BLOCK  2            ;row of the mark    (in this order,
OLDROW  .BLOCK  2            ;row before the key  see SETROW)
COL     .BLOCK  1            ;column of the cursor in the line
LEFTC   .BLOCK  1            ;first column on the screen
GOAL    .BLOCK  1            ;column for up and down
KEEPG   .BLOCK  1            ;<>0: keep GOAL
FULL    .BLOCK  1            ;see UPDATE
BELOW   .BLOCK  1
LINEF   .BLOCK  1
NOGO    .BLOCK  1
SELDON  .BLOCK  1
MARKON  .BLOCK  1            ;<>0: there is a selection
SHSEL   .BLOCK  1            ;<>0: made with Shift
MARK    .BLOCK  2            ;the other end of it, as LPTR
MSGF    .BLOCK  1            ;1 message on the last row, 2 remove it
QUITF   .BLOCK  1
REVON   .BLOCK  1            ;<>0: screen is in reverse video
KEY     .BLOCK  1            ;the key
LASTK   .BLOCK  1            ;the key before it
OVERF   .BLOCK  1            ;1: overwrite
SHIFT   .BLOCK  1            ;<>0: with Shift
PAR1    .BLOCK  1            ;numbers in a cursor key
PAR2    .BLOCK  1
DRAWN   .BLOCK  1
DROW    .BLOCK  1
DLAST   .BLOCK  1
PGROW   .BLOCK  1
PGCNT   .BLOCK  1
PGDIR   .BLOCK  1
TMP1    .BLOCK  1
RALL    .BLOCK  1            ;<>0: replace all
FNDLEN  .BLOCK  1            ;length of FNDBUF
INLEN   .BLOCK  1            ;length of INBUF
CLPLEN  .BLOCK  2            ;length of the cut text
SAVPOS  .BLOCK  2            ;a position, as LPTR
LIMIT   .BLOCK  2            ;MOVFWD, MOVBCK
SAVEND  .BLOCK  2
VAREND
IOSAV   .BLOCK  1
ZPSAV   .BLOCK  ZPLEN
FNDBUF  .BLOCK  INMAX
INBUF   .BLOCK  INMAX
EDLAST                       ;end of the editor + 1
        .END
