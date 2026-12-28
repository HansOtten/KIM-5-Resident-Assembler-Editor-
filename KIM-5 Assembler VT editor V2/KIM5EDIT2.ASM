;*****************************************************************
;
;  KIM5EDIT2 - the KIM-5 Resident Assembler with the full screen
;              editor KIMEDIT, for the KIM-1, VT100, 80 x 24
;
;  New in version 2
;    The listing of L shows the value of forward references
;    #<NAME and #>NAME are allowed when NAME is defined further on
;
;  One program: menu, assembler and editor. No ROM is needed.
;  Load at $5000, start: 5000 G from the KIM monitor, TTY mode.
;  The menu:
;    E   edit the text, ^Q in the editor comes back to the menu
;    A   assemble, print only the lines with errors
;    L   assemble with listing and symbol table. The text is assembled
;        twice: first silent, then with the listing, so that also the
;        operands of forward references are listed with their value
;    Q   to the KIM monitor
;  The Break key stops the assembler.
;
;  Memory
;    $5000 K5ORG   this program, KIMEDIT is the last part of it
;    EDLAST        symbol table, up to CLPBEG
;    CLPBEG        cut and paste area
;    TXTBEG        the text, up to TXTLIM
;    program       $0200-$4FFF where there is RAM
;
;  The source is that of KIM-5, with these differences
;    Line numbers are not needed, lines are counted from 1. A number
;    at the begin of a line is accepted and then used.
;    Lower case counts as upper case, except between quotes and in
;    comments.
;    .END is not needed, the end of the text is enough.
;    A line has at most 71 characters. More is allowed in a comment,
;    the rest is not listed. Otherwise there is a message.
;  Assembling stops before the program is stored in page zero from
;  $43, in the stack from $0180 or in $5000-$DFFF.
;  After assembling, names that are used but not defined are shown.
;  In the listing the operand of such a name is **.
;
;  Build: ptasm -65 -x3 -g1 -s -l "KIM5EDIT2.ASM" "KIM5EDIT2.pap"  "KIM5EDIT2.lst" "KIM5EDIT2.sym"
;
;*****************************************************************
;
;  Settings
;
K5ORG   .EQU    $5000        ;start of this program
CLPBEG  .EQU    $8800        ;cut and paste area
CLPLIM  .EQU    $9000        ;last byte + 1
TXTBEG  .EQU    $9000        ;text area, first byte
TXTLIM  .EQU    $E000        ;last byte + 1
INSLIN  .EQU    0            ;editor: how Return moves the rows below
                             ;0: print them again, always works, slow
                             ;1: ESC [1L, all newer terminals
                             ;2: ESC M, a real VT100
EDZP    .EQU    $D4          ;editor: page zero, 18 bytes, is restored
;
;  KIM-1
;
SBD     .EQU    $1742        ;bit 0 = 0 suppresses the echo
KIMGET  .EQU    $1E5A        ;read a character
KIMPUT  .EQU    $1EA0        ;print a character
KIMMON  .EQU    $1C4F        ;start of the monitor
K5SAD   .EQU    $1740        ;bit 7 = 0: Break
SRC     .EQU    $D7          ;next source character
LINMAX  .EQU    71           ;longest source line
;
;  Page zero and constants of KIM-5. 16 bit values are stored high
;  byte first unless marked (lo,hi)
;
INL     .EQU    $F8             ;KIM INPUT BUFFER LOW
INH     .EQU    $F9             ;KIM INPUT BUFFER HIGH
BLANK   .EQU    $20             ;SPACE
SEMI    .EQU    $3B             ;SEMICOLON, START OF COMMENT
QUOTE   .EQU    $27             ;APOSTROPHE
NOPOPC  .EQU    $EA             ;NOP OPCODE
SYMTBL  .EQU    $45             ;POINTER INTO SYMBOL TABLE (lo,hi)
PNT1    .EQU    $47             ;POINTER INTO MNEMONIC TABLE (lo,hi)
TBLPTR  .EQU    $49             ;POINTER INTO DIRECTIVE TABLE (lo,hi)
COLCNT  .EQU    $4B             ;COLUMN COUNT OF LISTING LINE
LINEH   .EQU    $4C             ;SOURCE LINE NUMBER, BCD
LINEL   .EQU    $4D
NOSYM   .EQU    $4E             ;NUMBER OF SYMBOLS IN SYMBOL TABLE
LERCT   .EQU    $50             ;ERROR COUNT, BCD
IPC     .EQU    $52             ;LOCATION COUNTER (lo,hi)
IFLAGS  .EQU    $54             ;.OPT FLAGS: 80 NOGEN 40 SYM 20 TAB 10 ERR 04 LIST
IFLAG2  .EQU    $55             ;EXPRESSION FLAGS: 01 SIGN 08 OVERFLOW
ICOLP   .EQU    $56             ;COLUMN POINTER INTO ICRD
ICSB    .EQU    $57             ;START OF FIELD
ICSE    .EQU    $58             ;END OF FIELD
ICSL    .EQU    $59             ;LENGTH OF FIELD
ILSST   .EQU    $5A             ;SAVED COLUMN
IEXP    .EQU    $5B             ;VALUE OF EXPRESSION
ISTCOL  .EQU    $5D             ;COLUMN OF STATEMENT (AFTER LINE NUMBER)
IMAXCL  .EQU    $5E             ;LAST COLUMN OF LINE
JLABL   .EQU    $5F             ;<>0: LINE HAS A LABEL
JEQU    .EQU    $60             ;<>0: LINE IS AN EQUATE OR ORIGIN
JDSIZ   .EQU    $61             ;.BYTE (1) OR .WORD (2)
LSTFLG  .EQU    $62             ;<>0: SOURCE OF LINE IS LISTED
ISYM    .EQU    $63             ;SYMBOL, BLANK FILLED
TOPPNT  .EQU    $69             ;SYMBOL COUNTER IN SEARCH
KLEN    .EQU    $6B             ;LENGTH OF STR TO PACK
KBASE   .EQU    $6C             ;BASE OF # TO EVAL
KOP     .EQU    $6D             ;NXT OPER FOR EVAL
KLOW    .EQU    $6E             ;<>0: LOW BYTE (<) OF TERM
KHIGH   .EQU    $6F             ;<>0: HIGH BYTE (>) OF TERM
KNVAL   .EQU    $70             ;INTERMED VAL IN EVAL
RETURN  .EQU    $72             ;RTN CODE FROM EVAL: FF OK, 00 UNDEFINED, 01 ERROR
JOPBAS  .EQU    $73             ;BASE OPCODE
JOPTEM  .EQU    $74             ;OPCODE TEMPLATE
JOPLEN  .EQU    $75             ;OPERAND LENGTH
JOPTYP  .EQU    $76             ;OPERAND TYPE
JNOPV   .EQU    $77             ;<>0: NO OPERAND VALUE (FORWARD REFERENCE)
KSAVX   .EQU    $78             ;START COLUMN OF TERM
KCOL    .EQU    $79             ;COLUMN POINTER IN EVAL
IERR    .EQU    $7A             ;ERROR NUMBER
TEMP    .EQU    $7B             ;TEMPORARY, ALSO POINTER (lo,hi)
FWDLNK  .EQU    $7D             ;NEXT LINK IN FORWARD REFERENCE CHAIN
LTAB    .EQU    $7F             ;LISTING: BYTES, ERROR COLUMN, PC (lo,hi), ERROR
ICRD    .EQU    $84             ;LINE BUFFER, ASSEMBLER AND EDITOR
STSAVE  .EQU    $DF             ;SYMBOL TABLE BEGIN (lo,hi), SET BY USER
ISYEND  .EQU    $E1             ;SYMBOL TABLE END (lo,hi), SET BY USER
;
        .ORG    K5ORG
;
; --------------------------------------------------------------
;  Menu. Also after assembling
; --------------------------------------------------------------
K5MENU  LDX     #$FF
        TXS
        CLD
        LDA     #K5ORG&$FF   ;the editor does not save in here
        STA     CHKTAB
        LDA     #K5ORG/256
        STA     CHKTAB+1
        LDA     #TXTLIM&$FF
        STA     CHKTAB+2
        LDA     #TXTLIM/256
        STA     CHKTAB+3
        LDA     #K5TMEN&$FF
        LDX     #K5TMEN/256
        JSR     PRSTR
        JSR     KGET
        CMP     #$20
        BCC     K5MENU
        JSR     KPUT
        AND     #$DF         ;upper case
        CMP     #'E'
        BNE     K5ME1
        LDA     #$01         ;edit the text in memory
        JSR     EDITS
        JMP     K5MENU
K5ME1   LDX     #$E4         ;.OPT NOGEN,SYM,TAB,LIST
        CMP     #'L'
        BEQ     K5ASM
        LDX     #$B0         ;.OPT NOGEN,TAB,ERR
        CMP     #'A'
        BEQ     K5ASM
        CMP     #'Q'
        BNE     K5MENU
        JSR     K5CRLF
        JMP     KIMMON
;
; --------------------------------------------------------------
;  K5ASM   assemble the text. X = IFLAGS
; --------------------------------------------------------------
;
;  K5PASS  $00: A, one run
;          $01: L, first run, prints nothing. The program is complete in
;               memory after it
;          $80: L, second run, with the listing. It takes the same
;               decisions as the first run, but leaves the operands of
;               forward references in memory as they are
; --------------------------------------------------------------
K5ASM   STX     K5FLG
        LDY     #$00
        TXA
        AND     #$04         ;.OPT LIST: two runs
        BEQ     K5AS1
        INY
K5AS1   STY     K5PASS
        LDA     #$00
        STA     NOSYM
        STA     NOSYM+1
        JSR     K5INI
        LDA     #EDLAST&$FF  ;symbol table
        STA     STSAVE
        LDA     #EDLAST/256
        STA     STSAVE+1
        SEC                  ;the last symbol takes 8 bytes
        LDA     CLPB
        SBC     #$07
        STA     ISYEND
        LDA     CLPB+1
        SBC     #$00
        STA     ISYEND+1
        LDA     K5SAD        ;no Break test if the input is low now
        STA     K5BRK
        JMP     ASMCON
;
;  K5INI   begin of a run
K5INI   LDA     K5FLG
        STA     IFLAGS
        LDA     #$00
        STA     LINEH
        STA     LINEL
        STA     LERCT
        STA     LERCT+1
        STA     IPC          ;PC = $0200
        LDA     #$02
        STA     IPC+1
        LDA     TXTB
        STA     SRC
        LDA     TXTB+1
        STA     SRC+1
        RTS
;
;  K5RUN2  the first run of L is ready, start the second. All symbols
;          stay in the table, bit 7 of the second character marks them
;          as not defined yet in this run: NFIND then gives V=1, as for
;          an undefined symbol. NSERT removes the mark
K5RUN2  LDA     STSAVE
        STA     SYMTBL
        LDA     STSAVE+1
        STA     SYMTBL+1
        LDA     NOSYM+1      ;number of symbols
        STA     K5NUM
        LDA     NOSYM
        STA     K5NUM+1
        LDY     #$01
K5RU1   LDA     K5NUM
        ORA     K5NUM+1
        BEQ     K5RU4
        LDA     (SYMTBL),Y
        ORA     #$80
        STA     (SYMTBL),Y
        CLC
        LDA     SYMTBL
        ADC     #$08
        STA     SYMTBL
        BCC     K5RU2
        INC     SYMTBL+1
K5RU2   LDA     K5NUM
        BNE     K5RU3
        DEC     K5NUM+1
K5RU3   DEC     K5NUM
        JMP     K5RU1
K5RU4   LDA     #$80
        STA     K5PASS
        JSR     K5INI
        JMP     PASS1
;
;  K5FWD   list an instruction with a forward reference in the second
;          run. The operand in memory has its value already
K5FWD   LDA     IPC
        STA     TEMP
        LDA     IPC+1
        STA     TEMP+1
        LDA     KLOW         ;#< and #> always fit
        ORA     KHIGH
        BEQ     K5FW0
        LDA     #$00
        BEQ     K5FWL
K5FW0   JSR     FIXCHK       ;A = error or 0
;
;  K5FWL   end of the line, A = error or 0, and the length as in the
;          first run
K5FWL   LDX     JOPTEM
        LDY     #$03         ;3 bytes, a branch 2
        CPX     #$0E
        BNE     K5FW1
        DEY
K5FW1   JMP     ERRCOL
;
; --------------------------------------------------------------
;  K5LINE  next source line in ICRD, ends with CR,
;          X = length with the CR
;    K5QUO   0: not in quotes, 1: in a string, $80: character after
;            #', $40: a quote may follow it
;    K5CMT   <>0: in the comment
;    K5EQU   <>0: there is a = in the line, so it stores nothing
;    K5LEN   length without comment and trailing spaces
;    K5LONG  <>0: text after the last column is lost
; --------------------------------------------------------------
K5LINE  LDX     #$00
        STX     K5QUO
        STX     K5CMT
        STX     K5EQU
        STX     K5LEN
        STX     K5LONG
        LDA     K5PASS       ;first run prints nothing: test Break here
        CMP     #$01
        BNE     K5LI0
        JSR     K5TST
K5LI0   JSR     K5CHR
        BCC     K5LI2
K5LI1   LDA     K5TEND,X     ;end of the text: .END
        STA     ICRD,X
        INX
        CPX     #K5TENE-K5TEND
        BNE     K5LI1
        RTS
K5LI2   CMP     #$0D
        BNE     K5LI2A
        JMP     K5LI14
K5LI2A  CMP     #$0A         ;no line feeds
        BNE     K5LI2B
        JMP     K5LI13
K5LI2B  CMP     #$20         ;control characters as a space
        BCC     K5LI3
        CMP     #$7F
        BCC     K5LI4
K5LI3   LDA     #' '
K5LI4   LDY     K5CMT
        BNE     K5LI11
        LDY     K5QUO
        BEQ     K5LI7
        BMI     K5LI6
        CMP     #$27
        BEQ     K5LI5        ;end of the string
        CPY     #$40
        BNE     K5LI9
        LDY     #$00         ;no quote after #'c
        STY     K5QUO
        BEQ     K5LI7
K5LI5   LDY     #$00
        STY     K5QUO
        BEQ     K5LI10
K5LI6   LDY     #$40         ;the c of #'c
        STY     K5QUO
        BNE     K5LI9
K5LI7   CMP     #$3B         ;outside quotes
        BNE     K5LI8
        STA     K5CMT
        BEQ     K5LI11
K5LI8   CMP     #'='
        BNE     K5LI8A
        STA     K5EQU
K5LI8A  CMP     #$27
        BNE     K5LI8C
        LDY     ICRD-1,X     ;after a # there is only one character
        CPY     #'#'
        BEQ     K5LI8B
        LDY     #$01
        STY     K5QUO
        BNE     K5LI10
K5LI8B  LDY     #$80
        STY     K5QUO
        BNE     K5LI10
K5LI8C  JSR     K5UP
        JMP     K5LI10
K5LI9
K5LI10  CMP     #' '
        BEQ     K5LI11
        CPX     #LINMAX
        BCC     K5LI10A
        STA     K5LONG
        BCS     K5LI13
K5LI10A INX
        STX     K5LEN
        DEX
K5LI11  CPX     #LINMAX
        BCS     K5LI13
        STA     ICRD,X
        INX
K5LI13  JSR     K5CHR
        BCS     K5LI14       ;last line without CR
        JMP     K5LI2
K5LI14  LDA     #$0D
        STA     ICRD,X
        INX
        STX     K5X
        LDA     K5LONG
        BEQ     K5LI15
        LDA     K5PASS       ;not in the first run of L
        CMP     #$01
        BEQ     K5LI15
        LDA     #K5TLNG&$FF  ;too long, counts as an error
        LDX     #K5TLNG/256
        JSR     K5MSG
        SED
        CLC
        LDA     LERCT+1
        ADC     #$01
        STA     LERCT+1
        LDA     LERCT
        ADC     #$00
        STA     LERCT
        CLD
K5LI15  JSR     K5CHK
        LDX     K5X
        RTS
;
;  K5CHR   next character of the text in A. C=1 at the end. Keeps X
K5CHR   LDA     SRC
        CMP     TXTE
        LDA     SRC+1
        SBC     TXTE+1
        BCS     K5CH2
        LDY     #$00
        LDA     (SRC),Y
        BEQ     K5CH2
        INC     SRC
        BNE     K5CH1
        INC     SRC+1
K5CH1   CLC
        RTS
K5CH2   SEC
        RTS
;
;  K5UP    a-z to A-Z
K5UP    CMP     #'a'
        BCC     K5UP1
        CMP     #'z'+1
        BCS     K5UP1
        AND     #$DF
K5UP1   RTS
;
; --------------------------------------------------------------
;  K5CHK   stop if the line in ICRD can store in memory that is in
;          use. A line gives at most as many bytes as it has
;          characters. Lines with = and .END store nothing
; --------------------------------------------------------------
K5CHK   LDA     K5LEN
        BEQ     K5CK9
        LDA     K5EQU
        BNE     K5CK9
        CLC                  ;K5END = last byte + 1
        LDA     IPC
        ADC     K5LEN
        STA     K5END
        LDA     IPC+1
        ADC     #$00
        STA     K5END+1
        LDX     #K5RNGE-K5RNG-4
K5CK1   LDA     IPC          ;begins after it?
        CMP     K5RNG+2,X
        LDA     IPC+1
        SBC     K5RNG+3,X
        BCS     K5CK2
        LDA     K5RNG,X      ;ends before it?
        CMP     K5END
        LDA     K5RNG+1,X
        SBC     K5END+1
        BCC     K5CK3
K5CK2   DEX
        DEX
        DEX
        DEX
        BPL     K5CK1
K5CK9   RTS
K5CK3   LDX     #$FF
K5CK4   INX                  ;.END?
        LDA     ICRD,X
        CMP     #' '
        BEQ     K5CK4
        CMP     #'.'
        BNE     K5CK5
        LDA     ICRD+1,X
        CMP     #'E'
        BEQ     K5CK9
K5CK5   LDA     #K5TMEM&$FF
        LDX     #K5TMEM/256
        JSR     K5MSG
        JMP     K5MENU
;
;  memory in use, begin and end + 1
K5RNG   .WORD   $0043,$0100  ;KIM-5 and the monitor
        .WORD   $0180,$0200  ;stack
        .WORD   K5ORG,TXTLIM
K5RNGE
;
;  K5MSG   print message A, X. $01 in it is the number of this line,
;          $02 is IPC
K5MSG   PHA
        SED
        SEC
        LDA     LINEH+1
        ADC     #$00
        STA     K5NUM
        LDA     LINEH
        ADC     #$00
        STA     K5NUM+1
        CLD
        PLA
        STA     K5MS1+1
        STX     K5MS1+2
        LDY     #$00
K5MS1   LDA     $FFFF,Y
        BEQ     K5MS5
        CMP     #$02
        BCC     K5MS2
        BEQ     K5MS3
        JSR     KPUT
        JMP     K5MS4
K5MS2   LDA     K5NUM+1
        JSR     PRBYT
        LDA     K5NUM
        JMP     K5MS3A
K5MS3   LDA     IPC+1
        JSR     PRBYT
        LDA     IPC
K5MS3A  JSR     PRBYT
K5MS4   INY
        BNE     K5MS1
K5MS5   RTS
;
; --------------------------------------------------------------
;  K5OUT   print A for the assembler, stop at Break
;  K5TST   stop at Break. Keeps A, X, Y
;  K5CRLF  new line
; --------------------------------------------------------------
K5OUT   JSR     K5TST
        JMP     KPUT
K5TST   BIT     K5BRK
        BPL     K5OU1
        BIT     K5SAD
        BPL     K5BREA
K5OU1   RTS
K5CRLF  LDA     #$0D
        JSR     KPUT
        LDA     #$0A
        JMP     KPUT
;
K5BREA  LDX     #$00         ;wait until Break is up for 0.2 s
        LDY     #$50
K5BR1   BIT     K5SAD
        BPL     K5BREA
        DEX
        BNE     K5BR1
        DEY
        BNE     K5BR1
        LDA     #K5TBRK&$FF
        LDX     #K5TBRK/256
        JSR     PRSTR
        JMP     K5MENU
;
; --------------------------------------------------------------
;  K5DONE  the assembler is ready. Show the undefined names
; --------------------------------------------------------------
K5DONE  LDX     #$FF
        TXS
        CLD
        INX
        STX     K5CNT        ;number of names printed
        LDA     SYMTBL       ;symbol table full: stopped, many names
        CMP     ISYEND       ;are not defined yet
        LDA     SYMTBL+1
        SBC     ISYEND+1
        BCS     K5DO9
        LDA     STSAVE
        STA     SRC
        LDA     STSAVE+1
        STA     SRC+1
K5DO1   LDA     NOSYM
        ORA     NOSYM+1
        BEQ     K5DO9
        LDY     #$00
        LDA     (SRC),Y
        BPL     K5DO5
        LDA     K5CNT
        BNE     K5DO2
        LDA     #K5TUND&$FF
        LDX     #K5TUND/256
        JSR     PRSTR
K5DO2   LDA     K5CNT        ;8 names on a line
        AND     #$07
        BNE     K5DO3
        JSR     K5CRLF
K5DO3   INC     K5CNT
        LDY     #$00
K5DO4   LDA     (SRC),Y
        AND     #$7F
        JSR     KPUT
        INY
        CPY     #$06
        BNE     K5DO4
        LDA     #' '
        JSR     KPUT
        JSR     KPUT
K5DO5   CLC
        LDA     SRC
        ADC     #$08
        STA     SRC
        BCC     K5DO6
        INC     SRC+1
K5DO6   LDA     NOSYM+1
        BNE     K5DO7
        DEC     NOSYM
K5DO7   DEC     NOSYM+1
        JMP     K5DO1
K5DO9   JMP     K5MENU
;
; --------------------------------------------------------------
;  Texts
; --------------------------------------------------------------
K5TMEN  .BYTE   $0D,$0A
        .TEXT   "KIM-5  E = edit  A = assemble  L = list  Q = quit ? "
        .BYTE   $00
K5TLNG  .TEXT   "***LINE "
        .BYTE   $01
        .TEXT   " IS TOO LONG"
        .BYTE   $0D,$0A,$00
K5TMEM  .BYTE   $0D,$0A
        .TEXT   "***STOPPED AT LINE "
        .BYTE   $01
        .TEXT   ", NO MEMORY FOR THE PROGRAM AT "
        .BYTE   $02,$0D,$0A,$00
K5TBRK  .BYTE   $0D,$0A
        .TEXT   "BREAK"
        .BYTE   $0D,$0A,$00
K5TUND  .TEXT   "UNDEFINED:"
        .BYTE   $00
K5TEND  .BYTE   " .END",$0D
K5TENE
;
;  Variables
;
K5QUO   .BYTE   0
K5CMT   .BYTE   0
K5EQU   .BYTE   0
K5LEN   .BYTE   0
K5LONG  .BYTE   0
K5X     .BYTE   0
K5BRK   .BYTE   0
K5CNT   .BYTE   0
K5PASS  .BYTE   0
K5FLG   .BYTE   0
K5END   .WORD   0
K5NUM   .WORD   0
;
; **************************************************************
;
;  KIM-5 Resident Assembler, MOS Technology 1977
;
;  This is the assembler part of KIM5FIX.ASM, the corrected version
;  of the ROMs. See there for the fixes, marked FIX. Changed here:
;    the source line comes from K5LINE, output goes to K5OUT and at
;    the end it goes to K5DONE: no vectors in page zero
;    the parts for source from its line editor or tape are gone
;    two digits of a line number go into INL, INH in XPACK
;    .OPT LIST from the menu gives two runs, see K5PASS
;    #< and #> of a forward reference, see MRKOPC
;
;  Undefined symbols have bit 7 set in the first name byte and as
;  value the address of the last instruction that refers to them.
;  The operand of each such instruction holds the address of the
;  previous one ($FFFF ends the chain), a branch the distance to it
;  (0 ends it). FIXFWD fills them in when the label is defined.
;
; **************************************************************
ASMCON  CLD
        JSR     XCRLF           ;NEW LINE (*)
        LDX     #MSGASM-MSGS    ;"KIMASM" (*)
        JSR     MSG
        JSR     CRLF2
        LDX     #MSGHDR-MSGS    ;"LINE # LOC CODE LINE" (*)
        JSR     MSG
        JSR     CRLF2
PASS1   LDX     #$FF
        TXS
        JSR     ASLINE          ;ASSEMBLE A LINE (*)
        JMP     PASS1           ;AND THE NEXT (*)
;
;--------------------------------------------------------------
; ASLINE assemble one source line
;--------------------------------------------------------------
ASLINE  LDA     #$00
        LDX     #$0D            ;CLEAR IFLAG2..ISYM (*)
ASLI1   STA     IFLAG2,X
        DEX
        BPL     ASLI1
        JSR     XGETLN          ;GET A LINE INTO ICRD, X = LENGTH+2 (*)
        DEX
        DEX
        STX     IMAXCL          ;LAST COLUMN (*)
        SED                     ;COUNT LINES IN BCD (*)
        CLC
        LDA     LINEL
        ADC     #$01
        STA     LINEL
        LDA     LINEH
        ADC     #$00
        STA     LINEH
        CLD
        JSR     NFNDNB          ;ANYTHING ON THE LINE? (*)
        BCS     STMT            ;YES (*)
;empty or comment line: list it without code (*)
NOCODE  LDY     #$00
LSTCOD  LDX     #$00            ;LIST LINE, Y BYTES, NO ERROR (*)
        TXA
        JMP     LSTERR
;a statement: line number, label, opcode (*)
STMT    LDY     #$00            ;READ THE LINE NUMBER, IF ANY (*)
        STY     INL
        STY     INH
STMT1   JSR     NUMRC           ;DIGIT? (*)
        BCC     STMT2
        JSR     XPACK           ;PACK IT INTO INL/INH (*)
        JSR     INCCOL
        JSR     SETLNO          ;ISTCOL, LINEH/L FROM INL/INH (*)
        BCS     NOCODE
        INY
        CPY     #$04            ;UP TO 4 DIGITS (*)
        BCC     STMT1
STMT2   JSR     NFNDNB
        BCC     NOCODE
STMT3   LDA     ICRD,X
        CMP     #SEMI
        BEQ     NOCODE          ;COMMENT LINE (*)
        JSR     NFNDEN
        BCS     H1
;error with 3 bytes, error column at ICSB (*)
ERRA3   LDA     #$03            ;ERROR #3, ILLEGAL OR MISSING OPCODE (*)
ERRY3   LDY     #$03            ;3 BYTES (*)
ERRCOL  LDX     ICSB            ;ERROR COLUMN (*)
        JMP     LSTERR
H1      LDX     ICSB
        LDA     ICRD,X
        CMP     #'.'
        BNE     H8841           ;NOT ASSEM DIRECT
        JMP     DIRECT
H8841   CMP     #'*'
        BNE     H8832           ;NOT AN ORG
        JMP     ORIGIN
H8832   LDY     ICSL
        CPY     #$07
        BCC     H76
        LDA     #$09            ;ERROR #9, LABEL LONGER THAN 6 (*)
ERRL3   LDY     #$03
        JMP     LSTERR
H76     STY     KLEN            ;LENGTH OF SYMBOL
        JSR     CONSYM          ;CONSTRUCT THE SYMBOL
        BCS     LABOP           ;NO ERRORS IN CONSYM
        LDA     #$10            ;ERROR #10, NOT ALPHANUMERIC (*)
        BNE     ERRL3
LABOP   LDA     ICSL            ;3 LETTERS: A MNEMONIC? (*)
        CMP     #$03
        BNE     LABEL
        JSR     NOPFND
        BCC     LABEL
        JMP     INSTR
LABEL   LDA     JLABL           ;SECOND LABEL? (*)
        BNE     ERRA3
        INC     JLABL           ;FLAG LABEL (*)
        LDX     ICOLP
        JSR     NALPH           ;FIRST CHARACTER A LETTER? (*)
        BCS     H91
        LDA     #$08            ;ERROR #8, NOT ALPHABETIC (*)
        BNE     ERRL3
H91     LDA     ISYM+1
        CMP     #BLANK
        BNE     H91X
        LDA     ISYM
        CMP     #'A'
        BEQ     LABE1
        CMP     #'X'
        BEQ     LABE1
        CMP     #'Y'
        BEQ     LABE1
        CMP     #'S'
        BEQ     LABE1
        CMP     #'P'
        BNE     H91X
LABE1   LDA     #$20            ;ERROR #20, RESERVED LABEL (*)
        JMP     ERRL3
H91X    STX     ILSST           ;SAVE PARMS FOR EQU
        LDX     #$00            ;SAVE THE SYMBOL
H8845   LDA     ISYM,X
        PHA
        INX
        CPX     #$06
        BNE     H8845
        LDA     ICSL            ;SAVE ICSL
        PHA
        LDX     ICSE            ;SKIP THE LABEL (*)
        INX
        STX     ICOLP
        JSR     NFNDNB
        BCC     H120            ;ONLY BLANKS FOUND
        LDA     ICRD,X
        CMP     #'='
        BEQ     EQUATE
H120    JSR     NFIND
        BCC     MULD1
        LDA     KNVAL           ;IS THE NEW VALUE THE SAME AS THE OLD VALUE ?
        CMP     IPC+1
        BNE     MULDEF
        LDA     KNVAL+1
        CMP     IPC
        BEQ     MULD2
MULDEF  LDY     #$03            ;ERROR #2, LABEL PREVIOUSLY DEFINED (*)
        JMP     EQUL2
MULD1   LDA     IPC+1
        STA     KNVAL
        LDA     IPC
        STA     KNVAL+1
        JSR     NSERT           ;INSERT LABEL WITH VALUE = PC (*)
MULD2   LDX     ICSB
        CPX     ILSST           ;LABEL ONLY LINE? (*)
        BEQ     MULD3
        JMP     STMT3           ;NO, ASSEMBLE THE REST (*)
MULD3   JMP     NOCODE          ;YES, DONE (*)
;'*' at start of field: *=expression (*)
ORIGIN  INC     JEQU            ;FLAG EQUATE/ORIGIN (*)
        INC     ICOLP
        STX     ILSST
        JSR     NFNDNB
        BCS     ORIG1
        JMP     ERROFF
ORIG1   LDA     ICRD,X
        CMP     #'='
        BEQ     EQUATE
        LDA     #$22            ;ERROR #22, NOT '=' AFTER '*' (*)
        JMP     ERRL3
;'=': equate or origin (*)
EQUATE  INC     JEQU
        JSR     INCCOL
        STX     ICOLP
        BCC     EQUA1
        JMP     ERROFF
EQUA1   JSR     NFNDNB
        BCS     EQUA2
        LDY     #$00
        JMP     INST2
EQUA2   JSR     EVAL            ;EVALUATE THE EXPRESSION (*)
        LDA     RETURN
        BMI     EQUA4
        BNE     EQUA3
        LDA     #$11            ;ERROR #11, FORWARD REFERENCE (*)
        JMP     ERRKCL
EQUA3   LDA     #$13            ;ERROR #13, INVALID EXPRESSION (*)
        JMP     ERRKCL
EQUA4   LDA     IFLAG2          ;FIX 2: OVERFLOW (* / + -)?
        AND     #$08
        BEQ     EQUA5
        LDA     #$04            ;ERROR #4
        JMP     ERRKCL
EQUA5   LDA     JEQU            ;LABEL = EXPRESSION? (*)
        CMP     #$01
        BEQ     EQULAB
        LDA     #$01            ;*=: NEGATIVE? (*)
        AND     IFLAG2
        BEQ     H150
        LDX     ICSB
        LDA     #$21            ;ERROR #21, PC NEGATIVE, RESET TO 0 (*)
        LDY     #$00
        JSR     LSTLIN
        LDX     #$00
        STX     IPC
        STX     IPC+1
        JMP     ENDLN           ;LINE DONE (*)
H150    LDX     #$00
        TXA
        TAY
        JSR     LSTLIN
        LDA     IEXP            ;IPC = IEXP
        STA     IPC+1
        LDA     IEXP+1
        STA     IPC
        JMP     ENDLN
EQULAB  PLA                     ;LABEL = VALUE: RESTORE THE LABEL (*)
        STA     ICSL            ;RESTORE LENGTH
        LDX     #$05
H8846   PLA
        STA     ISYM,X
        DEX
        BPL     H8846
        JSR     NFIND
        BCC     EQUL3
        LDA     KNVAL           ;SEE IF VALUE IS THE SAME
        CMP     IEXP
        BNE     EQUL1
        LDA     KNVAL+1
        CMP     IEXP+1
        BEQ     EQUL4           ;OK
EQUL1   LDY     #$00            ;ERROR #2 (*)
EQUL2   LDA     #$02
        LDX     ILSST
        JMP     LSTERR
EQUL3   LDA     IEXP
        STA     KNVAL
        LDA     IEXP+1
        STA     KNVAL+1
        JSR     NSERT
EQUL4   JMP     NOCODE
;a directive, '.' followed by 3 significant letters (*)
DIRECT  LDX     ICSB            ;SKIP THE PERIOD (*)
        INX
        LDA     TABPTR+2
        STA     TBLPTR
        LDA     TABPTR+3
        STA     TBLPTR+1
        LDA     #$03            ;DIRECTIVES HAVE 3 SIGNIFICANT LETTERS (*)
        STA     KLEN
        JSR     CONSYM
        DEX
DIRE1   JSR     INCCOL
        BCS     DIRE2
        LDA     ICRD,X
        CMP     #BLANK
        BNE     DIRE1
DIRE2   STX     ICOLP
        BCS     H8835
DIRE3   LDY     #$00            ;ERROR #14, UNDEFINED DIRECTIVE (*)
        LDA     #$14
        JMP     ERRCOL
H8835   LDX     #$13            ;20 DIRECTIVES AND .OPT OPTIONS (*)
H9938   LDY     #$02            ;OFFSET TO CHARS
H9939   LDA     ISYM,Y          ;CHR FROM SYMBOL
        CMP     (TBLPTR),Y      ;CHAR IN TABLE
        BNE     H9940
        DEY
        BPL     H9939           ;NOT DONE YET
        TXA
        ASL     A               ;*2 FOR ADDR TABLE INDEX
        TAX
        LDA     ASMJMP,X        ;LOW BYTE ADDR
        STA     TBLPTR
        LDA     ASMJMP+1,X      ;HIGH BYTE ADDR
        STA     TBLPTR+1
        LDA     IFLAGS          ;.OPT FLGS
        JMP     (TBLPTR)        ;=>DIRECTIVE PROCESS
H9940   LDA     TBLPTR          ;LOW ADDR
        CLC
        ADC     #$03            ;OFFSET TO NEXT DIRECTIVE
        STA     TBLPTR
        BCC     H9938A
        INC     TBLPTR+1
H9938A  DEX
        BPL     H9938           ;MORE DIRECTIVES
        BMI     DIRE3
;
;--------------------------------------------------------------
; .BYTE / .WORD expression,... ; .BYTE also 'string'
;--------------------------------------------------------------
DBYTE   LDY     #$01            ;1 BYTE PER EXPRESSION (*)
        BNE     DWOR1
DWORD   LDY     #$02            ;2 BYTES PER EXPRESSION (*)
DWOR1   STY     JDSIZ
        JSR     NFNDNB
        BCS     DBYT1
        JMP     INST2           ;ERROR #7, NO OPERAND (*)
DBYT1   JSR     EVAL            ;EVALUATE NEXT EXPRESSION (*)
        LDA     RETURN
        BEQ     DBYT9           ;UNDEFINED: ERROR #6 (*)
        BPL     DBYT10          ;ERROR: MAYBE A STRING (*)
        LDX     JDSIZ
        CPX     #$03            ;FIX 4: .DBYTE: HIGH BYTE FIRST
        BNE     DBYW
        LDY     #$00
        LDA     IEXP
        STA     (IPC),Y
        INY
        LDA     IEXP+1
        STA     (IPC),Y
        JMP     DBYT4
DBYW    LDY     #$00
        LDA     IEXP+1          ;STORE LOW BYTE (*)
        STA     (IPC),Y
        CPX     #$02
        BNE     DBYT4
        LDA     IEXP            ;.WORD: HIGH BYTE (*)
        INY
        STA     (IPC),Y
DBYT4   LDA     IFLAG2
        AND     #$09
        BNE     DBYT5
        CPX     #$01
        BNE     DBYT6
        LDA     IEXP
        BEQ     DBYT6
DBYT5   JSR     DSIZE           ;ERROR #4, ADDRESS NOT VALID (*)
        LDA     #$04
        LDX     ICSB
        JMP     DBYT3
DBYT6   JSR     DSIZE           ;FIX 4: Y = 1 OR 2
DBYT2   LDA     #$00
DBYT3   JSR     LSTLIN          ;LIST THE LINE (*)
DBYT7   JSR     NFNCMP          ;NEXT ',' (*)
        BCS     DBYT8
        JMP     ENDLN
DBYT8   CMP     #','
        BNE     DBYT7
        JSR     INCCOL
        STX     ICOLP
        JSR     NFNDNB
        BCS     DBYT1
        JMP     ERROFF
DBYT9   LDA     #$06            ;ERROR #6, FORWARD REFERENCE IN .BYTE/.WORD (*)
        JMP     DBYT12
DBYT10  LDA     ICRD,X          ;A STRING ' ? (*)
        CMP     #QUOTE
        BNE     DBYT11
        CPX     ICSB
        BNE     DBYT11
        LDY     JDSIZ           ;ONLY IN .BYTE (*)
        CPY     #$01
        BEQ     DBYT13
DBYT11  LDA     #$13            ;ERROR #13 (*)
DBYT12  JSR     DSIZE           ;FIX 4: Y = 1 OR 2
        LDX     KCOL
        JMP     DBYT3
DBYT13  STX     ICOLP
        LDY     #$00
DBYT14  LDX     ICOLP
        JSR     INCCOL
        STX     ICOLP
        BCC     DBYT15
        JMP     ERROF2
DBYT15  LDA     ICRD,X          ;CLOSING QUOTE? (*)
        CMP     #QUOTE
        BNE     DBYT16
        LDX     ICOLP
        JSR     INCCOL
        STX     ICOLP
        BCS     DBYT2
        LDA     ICRD,X
        CMP     #QUOTE
        BNE     DBYT2
DBYT16  CMP     #BLANK          ;CONTROL CHARACTERS (*)
        BCC     DBYT17
        CMP     #$7F            ;FIX 6: LOWER CASE IS ALLOWED, WAS $60
        BCC     DBYT18
DBYT17  LDA     #$00            ;BECOME 0 (*)
DBYT18  STA     (IPC),Y
        INY
        JMP     DBYT14
;
;--------------------------------------------------------------
; .OPT option,option,...  first 3 letters are significant
;--------------------------------------------------------------
DOPT    JSR     NFNDNB
        BCS     H8837           ;A NONBLANK FOUND
        JMP     NOCODE
H8837   LDX     ICSB            ;GET START OF PARM
        LDA     #$03            ;3 IS LENGTH OF PARM
        STA     KLEN            ;STORE FOR CONSYM
        JSR     CONSYM          ;CONSTRUCT THE PARM
        BCS     DOPT1
        JMP     DIRE3
DOPT1   LDA     TABPTR+4        ;OPTION TABLE (*)
        STA     TBLPTR
        LDA     TABPTR+5
        STA     TBLPTR+1
        LDX     #$0C            ;13 OPTIONS (*)
        JMP     H9938
;option routines, A = IFLAGS (*)
OGEN    AND     #$7F
        JMP     ONOL1
ONOGEN  ORA     #$80
        JMP     ONOL1
OSYM    ORA     #$40
        JMP     ONOL1
ONOSYM  AND     #$BF
        JMP     ONOL1
OERR    ORA     #$10
        JMP     ONOL1
ONOERR  AND     #$EF
        JMP     ONOL1
OTAB    ORA     #$20
        JMP     ONOL1
ONOTAB  AND     #$DF
        JMP     ONOL1
OLIST   ORA     #$04
        JMP     ONOL1
ONOLST  AND     #$FB
ONOL1   STA     IFLAGS
OSKIP   JSR     NFNCMP
        BCS     H8843
OSKI1   JMP     NOCODE
H8843   LDA     ICRD,X
        CMP     #','
        BNE     OSKI1
        INX                     ;SKIP TO NEXT COLUMN
        STX     ICOLP
        JMP     DOPT
;
;--------------------------------------------------------------
; INSTR  machine instruction, JOPBAS/JOPTEM from the table
;--------------------------------------------------------------
INSTR   LDA     #$00
        STA     JOPTYP
        STA     JOPLEN
        STA     JNOPV
        LDY     #$00
        LDA     JOPBAS          ;STORE BASE OPCODE (*)
        STA     (IPC),Y
        LDA     JOPTEM
        CMP     #$14            ;TEMPLATE $14: IMPLIED (*)
        BNE     INST1
H459    LDY     #$01            ;1 BYTE (*)
        JMP     LSTCOD
INST1   LDA     ICSE
        STA     ICOLP
        INC     ICOLP
        JSR     NFNDNB          ;FIND OPERAND (*)
        BCS     INST3
        LDY     #$03            ;ERROR #7, NO OPERAND (*)
INST2   LDA     #$07
        LDX     ICSE
        JMP     LSTERR
INST3   LDA     ICRD,X
        CMP     #SEMI           ;COMMENT (*)
        BNE     H9934
ERROFF  LDY     #$03
ERROF2  LDA     #$07
        JMP     ERRCOL
H9934   CMP     #'A'
        BNE     H39             ;NOT ACCUMULATOR MODE
        CPX     IMAXCL          ;SEE IF OFF END
        BEQ     H9965
        LDY     ICRD+1,X        ;AFTER THE 'A'
        CPY     #BLANK
        BNE     H39             ;NOT .A MODE
H9965   LDY     JOPTEM          ;.A MODE - PROCESS
        LDA     KLTBL-1,Y
        BMI     ERRO1
        CLC
        ADC     JOPBAS          ;COMPUTE REAL OPCODE
        LDY     #$00
        STA     (IPC),Y
        JMP     H459
ERRO1   LDA     #$05            ;ERROR #5, ACCUMULATOR MODE NOT ALLOWED (*)
        JMP     ERRY3
H39     CMP     #'#'            ;CHECK FOR IMMEDIATE MODE
        BNE     H24             ;NOT IMMEDIATE
        LDA     #$0A            ;OPCODE TYPE
        JMP     H831
H24     CMP     #'('            ;CHECK FOR INDIRECT MODE
        BNE     ERRO2
        LDA     #$05            ;SET OPTYPE
H831    STA     JOPTYP
        INC     ICSB
        JSR     INCCOL
        BCC     ERRO2
        JMP     ERROFF
ERRO2   JSR     EVAL            ;EVALUATE THE OPERAND (*)
        LDA     RETURN
        BMI     H20             ;FORWARD REFERENCE (*)
        BEQ     H202
        LDA     JOPTYP
        CMP     #$0A
        BEQ     CHARIM
ERR13   LDA     #$13            ;ERROR #13 (*)
ERRKCL  LDX     KCOL
        JMP     ERRL3
CHARIM  LDA     ICRD,X          ;#'c: CHARACTER CONSTANT (*)
        CMP     #QUOTE
        BNE     ERR13
        JSR     INCCOL
        BCC     H457
        JMP     ERROFF
H457    LDA     ICRD,X
        CMP     #BLANK
        BCC     XXXF1
        CMP     #$7F            ;FIX 6: WAS $60
        BCC     XXXF2
XXXF1   LDA     #$00
XXXF2   STA     IEXP+1
        JSR     INCCOL
        BCS     H20
        LDA     ICRD,X
        CMP     #BLANK
        BEQ     H20
        CMP     #QUOTE
        BEQ     H20
        INC     KCOL
        INC     KCOL
        BNE     ERR13
H202    INC     JNOPV           ;NO OPERAND VAL
        LDA     #$02            ;ASSUMED LENGTH
        STA     JOPLEN          ;OPERAND LENGTH
H20     JSR     NFNCMP          ;COMMA OR PAREN
        BCC     H500            ;NO INDEXING
        LDA     ICRD,X          ;GET CHARACTER
        CMP     #')'
        BNE     CHAR1           ;NO
        INC     JOPTYP          ;RIGHT PAREN - ADD TO OPTYPE
        INC     JOPTYP
        LDA     JOPBAS          ;JUMP INSTR. TEST
        CMP     #$4C            ;JUMP INSTR
        BEQ     H140            ;YES
        JSR     INCCOL
        BCC     CHAR1
        JMP     ERROFF
CHAR1   LDA     ICRD,X
        CMP     #','
        BNE     H203
        LDA     JOPBAS
        CMP     #$4C
        BNE     CHAR2
H960    LDA     #$18            ;ERROR #18, ILLEGAL OPERAND TYPE (*)
        JMP     ERRY3
CHAR2   JSR     INCCOL
        BCC     H203
        JMP     ERROFF
H203    LDA     ICRD,X          ;CHECK FOR INDEX REGISTER X
        CMP     #'X'
        BNE     H25             ;NO
        INC     JOPTYP          ;AN X-ADD 1 TO OPTYPE
        JMP     OPMODE
H25     CMP     #'Y'            ;CHECK FOR INDEX REG Y
        BEQ     H27             ;YES
        LDA     #$12            ;ERROR #12, INVALID INDEX (*)
        JMP     ERRL3
H27     INC     JOPTYP          ;INDEX REG Y-ADD 2 TO OPTYPE
        INC     JOPTYP
        BNE     OPMODE
H500    LDA     JOPBAS          ;IF A JUMP INSTRUCTION CHECK
        CMP     #$4C
        BNE     OPMODE
H140    LDA     JOPTYP
        BNE     CHAR4
CHAR3   LDY     #$02            ;JMP: 2 BYTE OPERAND (*)
        STY     JOPLEN
        JMP     STOINS
CHAR4   CMP     #$07            ;(abs) ? (*)
        BNE     H960
        LDA     #$20
        JSR     INCCOL
        BCS     CHAR3
        LDY     ICRD,X
        CPY     #BLANK
        BEQ     CHAR3
        BNE     H960
;operand mode: page zero or absolute, relative for branches (*)
OPMODE  LDA     JNOPV           ;FORWARD REFERENCE: 2 BYTES (*)
        BNE     OPMO4
        LDA     #$02
        STA     JOPLEN
        LDA     JOPTEM          ;TEMPLATE $0E: BRANCH (*)
        CMP     #$0E
        BNE     OPMO2
        LDA     IPC
        STA     TEMP
        LDA     IPC+1
        STA     TEMP+1
        JSR     RELADR          ;COMPUTE OFFSET (*)
        BCS     OPMO1
        LDA     #$17            ;ERROR #17, BRANCH OUT OF RANGE (*)
        JMP     ERRY3
OPMO1   LDA     #$00
        STA     IEXP
OPMO2   LDA     JOPTYP          ;INDIRECT MODES? (*)
        CMP     #$06
        BCC     OPMO3
        CMP     #$0A
        BCS     OPMO3
        JSR     ZPCHK           ;OPERAND IN PAGE ZERO? (*)
        BCS     OPMO3
        LDA     #$19            ;ERROR #19, INDIRECT NOT IN PAGE ZERO (*)
        JMP     ERRKCL
OPMO3   LDA     IEXP
        BNE     OPMO4
        LDA     #$01
        STA     JOPLEN
        LDA     JOPTYP
        CLC
        ADC     #$02
        STA     JOPTYP
H50     CMP     #13             ;MAX ADDR MODE
        BCC     H45             ;YES...OPER VALID OPCODE
        LDA     #$15            ;ERROR #15, INVALID OPERAND FOR PAGE ZERO MODE (*)
        JMP     ERRY3
OPMO4   LDA     JOPTYP
        CLC
        ADC     #$0D
        STA     JOPTYP
H47     CMP     #$10            ;OVER 15 COULD BE BAD
        BCS     H49             ;BAD-MIGHT BE A PAGE 0
H45     TAY                     ;FIRST SUBSCRIPT
        DEY
        LDA     KLUDG,Y
        CLC
        ADC     JOPTEM          ;SECOND SUBSCRIPT
        TAY                     ;OPCODE BASE INCREMENT
        LDA     KLTBL,Y
        BPL     STOINS          ;POS OPERAND TYPE VALID
H49     LDA     JNOPV           ;AN OPERAND VALUE
        BEQ     H48             ;YES
        LDA     JOPLEN          ;NO OPERAND VAL-TRY 1 BYTE INSTR
        CMP     #$02
        BEQ     OPMO5
        JMP     H960
OPMO5   DEC     JOPLEN
        LDA     JOPTYP
        SEC
        SBC     #$0B
        STA     JOPTYP          ;NEW OP TYPE
        JMP     H50
H48     LDA     JOPLEN          ;HAD AN OPERAND VALUE
        CMP     #$01            ;1 BYTE LONG
        BEQ     H207            ;YES...TRY 2 BYTES
        JMP     H960
H207    INC     JOPLEN          ;OP LENGTH TO 2
        LDA     JOPTYP
        CLC
        ADC     #$0B
        STA     JOPTYP
        JMP     H47
;store the instruction, check the operand value (*)
STOINS  CLC
        ADC     JOPBAS          ;KLUDGE+BASE OPCODE
        LDY     #$00
        STA     (IPC),Y         ;STORE THE OPCODE (*)
        LDA     JNOPV           ;FORWARD REFERENCE? (*)
        BNE     STOI5
        INY
        LDA     IEXP+1
        STA     (IPC),Y         ;OPERAND LOW BYTE (*)
        INY
        LDA     JOPLEN
        CMP     #$01
        BEQ     STOI1
        LDA     IEXP
        STA     (IPC),Y         ;OPERAND HIGH BYTE (*)
STOI1   LDA     #$09            ;OVERFLOW OR SIGN? (*)
        AND     IFLAG2
        BEQ     STOI3
STOI2   LDY     JOPLEN
        INY
        LDA     #$04            ;ERROR #4, ADDRESS NOT VALID (*)
        JMP     ERRCOL
STOI3   LDA     JOPLEN
        CMP     #$01
        BNE     STOI4
        LDA     IEXP
        BNE     STOI2
STOI4   LDY     JOPLEN
        INY
        JMP     LSTCOD
STOI5   LDA     KLOW            ;< OR > OF A FORWARD REFERENCE?
        ORA     KHIGH
        BEQ     STOI8
        LDA     JOPTYP          ;$0C: IMMEDIATE
        CMP     #$0C
        BEQ     STOI8
        LDA     #$11            ;ERROR #11, ONLY POSSIBLE AS #< AND #>
        JMP     K5FWL
STOI8   LDA     K5PASS          ;SECOND RUN: THE VALUE IS KNOWN
        BPL     STOI7
        LDY     #$00
        LDA     (SYMTBL),Y      ;BIT 7: NEVER DEFINED, LIST '**'
        BMI     STOI7
        JMP     K5FWD
STOI7   LDA     JOPTEM          ;FIX 1: FORWARD BRANCH 2 BYTES
        CMP     #$0E
        BNE     STOI6
        LDA     #$01
        LDY     #$02
        JMP     LSTERR
STOI6   LDA     KLOW
        ORA     KHIGH
        BNE     STOI9
        LDA     #$01            ;3 BYTES, LIST WITH '**'
        JMP     ERRL3
STOI9   LDA     #$01            ;#< OR #>: LIST FIRST, THEN MARK IT
        LDY     #$03
        JSR     LSTLIN
        LDA     K5PASS          ;SECOND RUN: NEVER DEFINED, NO MARK
        BMI     STOI10
        JSR     MRKOPC
STOI10  JMP     ENDLN
;
;--------------------------------------------------------------
; LSTERR list the line with code A (error), Y bytes,
; X error column; ENDLN reset the stack, next line
;--------------------------------------------------------------
LSTERR  JSR     LSTLIN
ENDLN   LDX     #$FD
        TXS
        RTS
;
;SETLNO  X = start of statement, line number from INL/INH
SETLNO  STX     ISTCOL
        STX     ICOLP
        LDA     INH
        STA     LINEH
        LDA     INL
        STA     LINEL
        RTS
;
;INCCOL  next column, C=1 when past the end of the line
INCCOL  INX
        CPX     IMAXCL
        BNE     INCC1
        CLC
INCC1   RTS
;
;ZPCHK   C=1 if IEXP is a page zero address below $FF
ZPCHK   LDA     IEXP
        BEQ     ZPCH2
ZPCH1   CLC
        RTS
ZPCH2   LDA     IEXP+1
        CMP     #$FF
        BEQ     ZPCH1
        SEC
        RTS
;
;RELADR  IEXP = IEXP - (TEMP+2), C=1 if it fits a branch
RELADR  CLC                     ;RELATIVE ADR- CHK VALIDITY. ADJUST
        LDA     TEMP
        ADC     #$02
        STA     FWDLNK+1
        LDA     TEMP+1
        ADC     #$00
        STA     FWDLNK
        SEC
        LDA     IEXP+1
        SBC     FWDLNK+1
        STA     IEXP+1
        TAY
        LDA     IEXP
        SBC     FWDLNK
        STA     IEXP
        BNE     RELA2
        TYA
        BMI     RELA3
RELA1   SEC
        RTS
RELA2   CMP     #$FF
        BNE     RELA3
        TYA
        BMI     RELA1
RELA3   CLC
        RTS
;
;NFNDNB  find the next nonblank from ICOLP, C=1: found at ICSB
NFNDNB  LDA     IMAXCL
        BMI     NFND2
        LDX     ICOLP           ;COLUMN POINTER
J10     CPX     IMAXCL          ;END OF CARD
        BEQ     J15             ;COL. POINTER GOOD
        BCS     NFND2
J15     LDA     ICRD,X          ;NEXT CHARACTER
        CMP     #BLANK
        BEQ     NFND1
        STX     ICSB            ;RESTORE COL. POINTER
        SEC
        RTS
NFND1   INX
        STX     ICOLP
        JMP     J10
NFND2   CLC
        RTS
;
;NFNDEN  find the end of the field (blank, = or ;), C=1 ok
NFNDEN  LDY     #$00
        STY     ICSL
        LDX     ICOLP           ;CURRENT COLUMN POINTER
I10     CPX     IMAXCL          ;IN RANGE
        BEQ     I15             ;POINTER GOOD
        BCS     I30             ;BAD POINTER
I15     LDA     ICRD,X          ;NEXT CHARACTER
        CMP     #BLANK          ;A BLANK
        BEQ     I20             ;YES, A BLANK
        CMP     #'='
        BEQ     I20             ;YES, EQUALS SIGN
        CMP     #SEMI
        BNE     I40
I20     CPY     #$00
        BNE     I60
I25     DEX
        STX     ICSE            ;END OF STRING PNTR
        SEC
        RTS
I30     CPY     #$00
        BEQ     I25
        CLC
        RTS
I40     CMP     #QUOTE          ;APPOSTROPHE
        BNE     I60             ;NO
        INY
        CPY     #$02
        BNE     I60
        LDY     #$00            ;RESET TEMP
I60     INX                     ;COL. POINTER
        INC     ICSL
        JMP     I10
;
;NFNCMP  find the next comma or right paren, C=1 found
NFNCMP  LDX     ICOLP           ;COL. POINTER
K40     CPX     IMAXCL          ;OUT OF RANGE?
        BEQ     K45             ;YES
        BCS     NFNC2
K45     LDA     ICRD,X          ;NEXT CHARACTER
        CMP     #QUOTE          ;BEGINNING OF A STRING? (APPOSTROPHE)
        BNE     K20
NFNC1   JSR     INCCOL
        STX     ICOLP
        BCS     NFNC2
        LDA     ICRD,X          ;NEW CHARACTER
        CMP     #QUOTE          ;CLOSING QUOTE (APPOSTROPHE)
        BNE     NFNC1
        INX                     ;COL. POINTER
        STX     ICOLP
        JMP     K40
K20     LDA     ICRD,X          ;ANOTHER CHAR
        CMP     #BLANK
        BEQ     NFNC2
        CMP     #')'
        BEQ     NFNC3
        CMP     #','
        BEQ     NFNC3
        INX
        STX     ICOLP
        JMP     K40
NFNC2   CLC
NFNC3   RTS
;
;ALNUM   C=1 if ICRD,X is a letter or digit
ALNUM   JSR     NALPH
        BCC     NUMRC
        RTS
;NALPH   C=1 if ICRD,X is a letter
NALPH   LDA     ICRD,X          ;CHAR TO TEST
        CMP     #'A'
        BCC     NALP1
        CMP     #'Z'+1
        BCC     NALP2
        CLC
NALP1   RTS
NALP2   SEC
        RTS
;NUMRC   C=1 if A is a digit
NUMRC   LDA     ICRD,X          ;CHAR TO TEST
        CMP     #'0'
        BCC     NUMR1
        CMP     #'9'+1          ;'9' + 1
        BCC     NUMR2
        CLC
NUMR1   RTS
NUMR2   SEC
        RTS
;
;CONSYM  symbol of KLEN characters from ICRD,X into ISYM,
;blank filled; C=0 if not alphanumeric
CONSYM  LDY     #$FF
CONS1   INY
        CPY     #$06
        BEQ     CONS2
        CPY     KLEN
        BCS     CONS4
        JSR     ALNUM
        BCS     CONS3
        CLC
CONS2   RTS
CONS3   LDA     ICRD,X
        STA     ISYM,Y
        INX
        BCS     CONS1
CONS4   LDA     #$20
        STA     ISYM,Y
        BCS     CONS1
;
;--------------------------------------------------------------
; EVAL   evaluate the expression at ICRD,X into IEXP.
; Terms: number ($ hex, @ octal, % binary, decimal), symbol,
; * (PC), 'c; each term may have < (low) or > (high) byte;
; operators only + and -, evaluated left to right.
; RETURN = FF ok, 00 undefined (forward reference), 01 error
;--------------------------------------------------------------
EVAL    LDA     #$00
        STA     KLOW            ;FIX 3: CLEAR < AND > ONCE
        STA     KHIGH
        STA     IEXP
        STA     IEXP+1
        LDA     #$01            ;ASSUME ERROR (*)
        STA     RETURN
        LDA     #$FE            ;CLEAR SIGN (*)
        AND     IFLAG2
        STA     IFLAG2
        STX     KCOL
        STX     KSAVX
        JSR     ENDTST          ;END OF EXPRESSION ALREADY? (*)
        BCC     EVAL1
        RTS
EVAL1   LDY     #'+'            ;FIRST OPERATOR '+', OR LEADING '-' (*)
        CMP     #'-'
        BNE     EVTE1
        LDY     #'-'
EVTERM  JSR     INCCOL
        BCC     EVTE1
        RTS
EVTE1   STY     KOP             ;OPERATOR OF THIS TERM (*)
        STX     KCOL
        JSR     ENDTST
        BCC     EVTE2
        RTS
EVTE2   CMP     #'<'
        BNE     EVTE3
        INC     KLOW
        JMP     EVT1
EVTE3   CMP     #'>'
        BNE     EVT2
        INC     KHIGH
EVT1    JSR     INCCOL
        BCC     EVT2
        RTS
EVT2    STX     KCOL
        JSR     NUMRC           ;DIGIT: DECIMAL (*)
        BCC     D25             ;NO...NOT BASE 10
        LDY     #$0A            ;BASE 10
        JMP     D55
D25     CMP     #'$'            ;HEX?
        BNE     D30             ;NO...NOT BASE 16
        LDY     #$10            ;BASE 16
        JMP     D50
D30     CMP     #'@'            ;OCTAL?
        BNE     D35             ;NO...NOT BASE 8
        LDY     #$08            ;BASE 8
        JMP     D50
D35     CMP     #'%'            ;BINARY?
        BNE     EVT3
        LDY     #$02            ;BASE 2
        JMP     D50
EVT3    JSR     NALPH           ;LETTER: SYMBOL (*)
        BCC     EVT11
        JSR     SYMLEN          ;LENGTH OF SYMBOL (*)
        CMP     #$07
        BCC     EVT4
        RTS
EVT4    JSR     CONSYM
        JSR     NFIND           ;LOOK IT UP (*)
        BCC     EVT5
        JMP     D60
EVT5    BVS     EVT6            ;UNDEFINED? (*)
        JSR     NEWFWD          ;NOT IN TABLE: INSERT AS UNDEFINED (*)
EVT6    LDA     JDSIZ           ;FORWARD REFERENCE IN .BYTE/.WORD (*)
        BNE     EVT8
        LDA     JEQU            ;OR = AND *= ? (*)
        BNE     EVT8
        LDA     IEXP+1          ;ONLY ONE TERM ALLOWED (*)
        BNE     EVT10
        LDA     IEXP
        BNE     EVT10
        LDA     KOP             ;ONLY AS '+' TERM (*)
        CMP     #'+'
        BNE     EVT9
        STX     KCOL
        DEX
        JSR     INCCOL
        BCS     EVT7
        JSR     ENDTST
        BCC     EVT10
EVT7    JSR     ADDREF          ;LINK THIS INSTRUCTION INTO THE CHAIN (*)
EVT8    JMP     EVUND
EVT9    LDX     KSAVX
        STX     KCOL
EVT10   RTS
EVT11   CMP     #'*'            ;'*' : PC (*)
        BEQ     EVT12
        RTS
EVT12   LDA     IPC
        STA     KNVAL+1
        LDA     IPC+1
        STA     KNVAL
        INX
        JMP     D60
D50     JSR     INCCOL
        BCC     EVT13
        RTS
EVT13   STX     KCOL
        JSR     ALNUM
        BCS     D55
        RTS
D55     STY     KBASE
        JSR     SYMLEN
        JSR     NUMBER
        BCS     D60
        RTS
;FIX 3: < and > are applied in EVOK, not per term
D60
XXXU    LDA     KOP             ;GET THE OPERATION
        CMP     #'+'            ;AN ADD?
        BNE     D65             ;NO...
        LDA     IEXP+1          ;LOW BYTE OF EXPR
        CLC
        ADC     KNVAL+1         ;LOW BYTE OF NUMBER
        STA     IEXP+1
        LDA     IEXP
        ADC     KNVAL           ;HI BYTE OF NUMBER
        STA     IEXP
        LDA     #$00
        ROL     A
        TAY
        LDA     #$01
        AND     IFLAG2
        ASL     A
        STA     TEMP
        LDA     #$02
        AND     IFLAG2
        EOR     TEMP
        BNE     XXXV
        TYA
        BNE     XXXU1
        JMP     D70
XXXU1   LDA     #$08
        ORA     IFLAG2
        STA     IFLAG2
        JMP     D70
XXXV    TYA
        BEQ     XXXW2
        LDA     #$FE
        AND     IFLAG2
        STA     IFLAG2
        JMP     D70
XXXW2   LDA     #$01
        ORA     IFLAG2
        STA     IFLAG2
        JMP     D70             ;CONTINUE
D65     CMP     #'-'            ;A SUBTRACT
        BEQ     XXXU2
        CMP     #'*'            ;FIX 2: MULTIPLY
        BNE     D66
        JMP     XMUL
D66     CMP     #'/'            ;FIX 2: DIVIDE
        BNE     D67
        JMP     XDIV
D67     LDX     KSAVX           ;NONE OF THESE: END
        STX     KCOL
        RTS
        RTS
XXXU2   LDA     IEXP+1          ;GET LOW BYTE
        SEC
        SBC     KNVAL+1         ;LOW BYTE
        STA     IEXP+1
        LDA     IEXP            ;HIGH BYTE
        SBC     KNVAL           ;HIGH BYTE
        STA     IEXP
        LDA     #$00
        ROL     A
        TAY
        LDA     #$01
        AND     IFLAG2
        ASL     A
        STA     TEMP
        LDA     #$02
        AND     IFLAG2
        EOR     TEMP
        BNE     XXXX
        TYA
        BEQ     XXXY
        LDA     #$FE
        AND     IFLAG2
        STA     IFLAG2
        JMP     D70
XXXY    LDA     #$01
        ORA     IFLAG2
        STA     IFLAG2
        JMP     D70
XXXX    STY     TEMP
        LDA     #$01
        AND     IFLAG2
        EOR     TEMP
        BEQ     D70
        LDA     #$08
        ORA     IFLAG2
        STA     IFLAG2
D70     CPX     IMAXCL          ;START NEXT FIELD
        BEQ     D71             ;NOT END OF CARD
        BPL     EVOK
D71     JSR     ENDTST          ;END EXPRESSION?
        BCS     EVOK
        LDY     ICRD,X          ;(OPERATION)
        STX     KSAVX
        JMP     EVTERM
EVOK    LDA     KLOW            ;FIX 3: < : LOW BYTE OF THE EXPRESSION
        BEQ     EVOK1
        LDA     #$00
        STA     IEXP
        BEQ     EVOK2
EVOK1   LDA     KHIGH           ;> : HIGH BYTE
        BEQ     EVOK3
        LDA     IEXP
        STA     IEXP+1
        LDA     #$00
        STA     IEXP
EVOK2   LDA     #$F6            ;A BYTE: NO SIGN, NO OVERFLOW
        AND     IFLAG2
        STA     IFLAG2
EVOK3   LDA     #$FF            ;RETURN FF: OK
        STA     RETURN
        RTS
EVUND   LDA     #$00            ;RETURN 0: UNDEFINED (*)
        STA     RETURN
        RTS
;
;SYMLEN  KLEN = length of the symbol/number at KCOL
SYMLEN  JSR     INCCOL
        BCS     SYML1
        JSR     ALNUM
        BCS     SYMLEN
SYML1   TXA
        SEC
        SBC     KCOL
        STA     KLEN
        LDX     KCOL
        RTS
;
;ENDTST  C=1 if ICRD,X ends the expression (blank , ) ;)
ENDTST  LDA     ICRD,X
        CMP     #BLANK
        BEQ     DD10
        CMP     #','
        BEQ     DD10
        CMP     #')'
        BEQ     DD10
        CMP     #SEMI
        BEQ     DD10
        CLC                     ;CHARACTERS NOT FOUND
DD10    RTS
;
;NUMBER  convert KLEN digits in base KBASE to KNVAL, C=1 ok
NUMBER  LDA     #$00
        STA     KNVAL           ;VALUE OF NUMBER IS 0
        STA     KNVAL+1
E10     LDA     ICRD,X          ;CHARACTER
        JSR     NUMRC           ;SEE IF NUMERIC
        BCC     NUMB1
        SEC
        SBC     #$30
        JMP     E30
NUMB1   JSR     NALPH
        BCC     E40
        SEC
        SBC     #$37            ;ALPHA--REMOVE ZONE
E30     CMP     KBASE           ;BASE VALID
        BCC     E50             ;YES...VALID
E40     CLC                     ;INVALID BASE
        RTS
E50     STA     COLCNT
        TXA
        PHA                     ;PUT POINTER ON STACK
        LDY     KBASE           ;BASE
        CPY     #$02            ;BINARY?
        BNE     NUMB2
        LDX     #$01            ;BINARY...1 SHIFT
        JMP     E90
NUMB2   CPY     #$08
        BNE     NUMB3
        LDX     #$03
        JMP     E90
NUMB3   CPY     #$10
        BNE     E80
        LDX     #$04
        JMP     E90
E80     CPY     #$0A            ;DECIMAL
        BNE     E40             ;NO... BASE IS INVALID
        LDA     KNVAL
        STA     TEMP
        LDA     KNVAL+1
        STA     TEMP+1
        LDX     #$03            ;DECIMAL--3 + 1 SHIFTS
E90     ASL     KNVAL+1         ;LOW ORDER BITS
        ROL     KNVAL           ;HIGH ORDER BITS
        BCC     E100            ;NOT OVERFLOW
        LDA     IFLAG2
        ORA     #$08
        STA     IFLAG2
E100    DEX                     ;SHIFT COUNTER
        BNE     E90             ;CONTINUE
        CPY     #$0A            ;DECIMAL
        BNE     E120            ;NO...
        ASL     TEMP+1          ;DECIMAL DOES ANOTHER
        ROL     TEMP
        BCC     E115            ;DID NOT OVERFLOW
        LDA     IFLAG2
        ORA     #$08
        STA     IFLAG2
E115    LDA     KNVAL+1         ;ADD TO FINISH
        CLC
        ADC     TEMP+1
        STA     KNVAL+1
        LDA     KNVAL
        ADC     TEMP
        STA     KNVAL
        BCC     E120            ;OVERFLOW?
        LDA     IFLAG2
        ORA     #$08
        STA     IFLAG2
E120    LDA     COLCNT
        CLC
        ADC     KNVAL+1
        STA     KNVAL+1
        LDA     KNVAL
        ADC     #$00
        STA     KNVAL
        BCC     E130
        LDA     IFLAG2
        ORA     #$08
        STA     IFLAG2
E130    PLA
        TAX
        INX
        DEC     KLEN            ;LENGTH OF NUMBER
        BEQ     E140            ;DONE
        JMP     E10
E140    SEC                     ;SUCCESS
        RTS
;
;--------------------------------------------------------------
; NFIND  find ISYM in the symbol table: C=1 found, value in
; KNVAL; V=1 symbol is undefined (bit 7 of first byte set)
; SYMTBL points to the entry or the free entry after the table
;--------------------------------------------------------------
NFIND   LDA     STSAVE
        STA     SYMTBL
        LDA     STSAVE+1
        STA     SYMTBL+1
        LDA     #$01
        STA     TOPPNT+1
        LDA     #$00
        STA     TOPPNT
L13D5   CLV
        LDA     TOPPNT
        CMP     NOSYM
        BCC     L13D1
        BNE     L13D4
        LDA     TOPPNT+1
        CMP     NOSYM+1
        BEQ     L13D1
        BCS     L13D4
L13D1   LDY     #$05
L13D2   LDA     (SYMTBL),Y
        BPL     L13D3
        AND     #$7F
        BIT     KLUDG           ;SET V: UNDEFINED (*)
L13D3   CMP     ISYM,Y
        BNE     L13D6
        DEY
        BPL     L13D2
        LDY     #$06
        LDA     (SYMTBL),Y
        STA     KNVAL
        INY
        LDA     (SYMTBL),Y
        STA     KNVAL+1
        BVS     L13D4           ;UNDEFINED: NOT FOUND (*)
        RTS
L13D4   CLC
        RTS
L13D6   LDA     SYMTBL
        CLC
        ADC     #$08
        STA     SYMTBL
        BCC     L13D7
        INC     SYMTBL+1
L13D7   INC     TOPPNT+1
        BNE     L13D5
        INC     TOPPNT
        JMP     L13D5
;
;--------------------------------------------------------------
; NSERT  enter ISYM with value KNVAL at SYMTBL; if V=1 the
; symbol was undefined: fill in its forward references first
;--------------------------------------------------------------
NSERT   LDA     SYMTBL+1        ;ROOM IN THE TABLE? (*)
        CMP     ISYEND+1
        BCC     NSER1
        BNE     SYMOVF
        LDA     SYMTBL
        CMP     ISYEND
        BCS     SYMOVF
NSER1   LDY     #$05
NSER2   LDA     ISYM,Y
        STA     (SYMTBL),Y
        DEY
        BPL     NSER2
        BVC     NSER3
        JSR     FIXFWD          ;FILL IN THE FORWARD REFERENCES (*)
        BIT     KLUDG           ;SET V AGAIN (*)
NSER3   LDY     #$06
        LDA     KNVAL
        STA     (SYMTBL),Y
        INY
        LDA     KNVAL+1
        STA     (SYMTBL),Y
        BVS     NSER4           ;OLD SYMBOL: NOT COUNTED AGAIN (*)
        INC     NOSYM+1
        BNE     NSER4
        INC     NOSYM
NSER4   RTS
SYMOVF  LDX     #MSGOVF-MSGS    ;"SYMBOL TABLE OVERFLOW" (*)
        JSR     MSG
        JSR     XCRLF
        JMP     XDONE
;
;NOPFND  find the 3 letter mnemonic ISYM: C=1 found,
;JOPTEM and JOPBAS set
NOPFND  LDA     TABPTR
        STA     PNT1
        LDA     TABPTR+1
        STA     PNT1+1
        LDX     #$00
XXXE3   LDY     #$02
XXXE2   LDA     ISYM,Y
        CMP     (PNT1),Y
        BNE     XXXE1
        DEY
        BPL     XXXE2
        LDA     KTMPL,X         ;TEMPLATE
        STA     JOPTEM
        LDA     KCODE,X         ;BASE OPCODE
        STA     JOPBAS
        RTS
XXXE1   LDA     PNT1
        CLC
        ADC     #$03
        STA     PNT1
        BCC     XXXE4
        INC     PNT1+1
XXXE4   INX
        CPX     #$39            ;56 MNEMONICS (*)
        BMI     XXXE3
        CLC                     ;OPCODE NOT FOUND
        RTS
;
;NEWFWD  insert ISYM as undefined: value $FFFF, bit 7 set
NEWFWD  LDA     #$FF
        STA     KNVAL
        STA     KNVAL+1
        LDA     ISYM
        ORA     #$80
        STA     ISYM
        JMP     NSERT
;
;ADDREF  link this instruction into the forward reference
;chain: its operand = old chain head, symbol value = PC
ADDREF  LDA     K5PASS          ;SECOND RUN: OPERAND IS FILLED IN ALREADY
        BPL     ADDR0
        RTS
ADDR0   LDA     JOPTEM          ;FIX 1: A BRANCH?
        CMP     #$0E
        BNE     ADDR1
        JMP     ADDBR
ADDR1   LDY     #$01
        LDA     KNVAL
        STA     (IPC),Y
        INY
        LDA     KNVAL+1
        STA     (IPC),Y
ADDHD   LDY     #$06            ;SYMBOL VALUE = PC (CHAIN HEAD)
        LDA     IPC
        STA     (SYMTBL),Y
        INY
        LDA     IPC+1
        STA     (SYMTBL),Y
        RTS
;
;--------------------------------------------------------------
; FIXFWD fill in all forward references to a label: follow
; the chain from the symbol value; branches get the offset
; and a NOP, other instructions the 2 byte value
;--------------------------------------------------------------
FIXFWD  LDA     K5PASS          ;SECOND RUN: ALREADY DONE
        BPL     FIXF0
        RTS
FIXF0   LDY     #$06
        LDA     (SYMTBL),Y
        STA     FWDLNK
        INY
        LDA     (SYMTBL),Y
        STA     FWDLNK+1
FIXF1   LDA     FWDLNK          ;END OF CHAIN ($FFFF)? (*)
        CMP     #$FF
        BNE     FIXF2
        LDA     FWDLNK+1
        CMP     #$FF
        BNE     FIXF2
        RTS
FIXF2   LDA     FWDLNK          ;TEMP -> INSTRUCTION (*)
        STA     TEMP
        LDA     FWDLNK+1
        STA     TEMP+1
        JSR     FIXLH           ;#< OR #>?
        BCS     FIXBR
        JSR     FIXCHK
        BCS     FIXABS
        TAX                     ;AN ERROR?
        BEQ     FIXBR
        JSR     ERRPC
FIXBR   JMP     FIXBRN          ;FIX 1: BRANCH, 1 BYTE
FIXABS  LDA     KNVAL           ;VALUE LOW IN BYTE 1, HIGH IN BYTE 2 (*)
        STA     IEXP+1
        LDA     KNVAL+1
        STA     IEXP
FIXSTO  LDY     #$02
FIXS1   LDA     (TEMP),Y
        STA     FWDLNK-1,Y      ;SAVE NEXT LINK (*)
        LDA     IEXP-1,Y
        STA     (TEMP),Y
        DEY
        BNE     FIXS1
        JMP     FIXF1           ;NEXT IN CHAIN (*)
;
;MRKOPC  mark the opcode of an immediate instruction with #< or #> of
;a forward reference, until FIXFWD fills in the value. The marked
;opcodes have bits 0 and 1 set, no 6502 instruction has that:
;xxx00000 -> xxx00011, xxx00010 -> xxx00111, xxx01001 -> xxx01011,
;and bit 4 is set for #>. LTAB+2 is the address of the instruction
MRKOPC  LDY     #$00
        LDX     #$03
        LDA     (LTAB+2),Y
        LSR     A
        BCC     MRKO1
        DEX                     ;xxx01001: $02
        BNE     MRKO2
MRKO1   LSR     A
        BCC     MRKO2
        LDX     #$05            ;xxx00010: $05
MRKO2   TXA
        ORA     (LTAB+2),Y
        LDX     KHIGH
        BEQ     MRKO3
        ORA     #$10
MRKO3   STA     (LTAB+2),Y
        RTS
;
;FIXLH   a marked instruction at TEMP? No: C=0. Yes: C=1, opcode
;restored, IEXP+1 = low or high byte of KNVAL
FIXLH   LDY     #$00
        LDA     (TEMP),Y
        AND     #$03
        CMP     #$03
        BNE     FIXL3
        LDX     KNVAL+1         ;#<
        LDA     (TEMP),Y
        AND     #$10
        BEQ     FIXL1
        LDX     KNVAL           ;#>
FIXL1   STX     IEXP+1
        LDA     (TEMP),Y
        AND     #$0C
        LSR     A
        LSR     A
        TAX
        LDA     (TEMP),Y
        AND     #$EF
        EOR     FIXLT,X
        STA     (TEMP),Y
        SEC
        RTS
FIXL3   CLC
        RTS
FIXLT   .BYTE   $03,$05,$02
;
;FIXCHK  the instruction at TEMP gets the value KNVAL. C=1: a 2 byte
;address. C=0: 1 byte, IEXP+1, and A = error number or 0
FIXCHK  LDA     KNVAL           ;VALUE, FOR RELADR (*)
        STA     IEXP
        LDA     KNVAL+1
        STA     IEXP+1
        LDY     #$00
        LDA     (TEMP),Y        ;OPCODE (*)
        CMP     #$20            ;JSR: ABSOLUTE (*)
        BEQ     FIXC7
        AND     #$0F            ;xxxx0000 AND BIT 4: A BRANCH (*)
        BNE     FIXC3
        LDA     (TEMP),Y
        AND     #$10
        BEQ     FIXC5
        JSR     RELADR
        BCS     FIXC6
        LDA     #$17            ;ERROR #17 (*)
        CLC
        RTS
FIXC3   CMP     #$01            ;(zp),Y AND (zp,X)
        BNE     FIXC4
        JSR     ZPCHK
        BCS     FIXC6
        LDA     #$19            ;ERROR #19 (*)
        CLC
        RTS
FIXC4   CMP     #$09            ;IMMEDIATE, OR ABSOLUTE,Y
        BCC     FIXC5
        BNE     FIXC7
        LDA     (TEMP),Y
        AND     #$10
        BNE     FIXC7
FIXC5   LDA     KNVAL
        BEQ     FIXC6
        LDA     #$04            ;ERROR #4 (*)
        CLC
        RTS
FIXC6   LDA     #$00
        CLC
        RTS
FIXC7   LDA     #$00
        SEC
        RTS
;
;--------------------------------------------------------------
; LSTLIN end of a line: A = error (1: forward reference),
; Y = number of bytes, X = error column. PC = PC + Y; list the
; line if .OPT LIST, errors if .OPT ERRORS or LIST
;--------------------------------------------------------------
LSTLIN  PHA
        STY     LTAB
        STX     LTAB+1
        LDA     IPC
        STA     LTAB+2
        LDA     IPC+1
        STA     LTAB+3
        PLA
        STA     LTAB+4
        TYA                     ;NEXT PC (*)
        CLC
        ADC     IPC
        STA     IPC
        BCC     LSTL1
        INC     IPC+1
LSTL1   LDA     K5PASS          ;FIRST RUN OF L: NO LISTING, NO ERRORS
        CMP     #$01
        BEQ     LSTL2
        LDA     LTAB+4          ;AN ERROR? (*)
        CMP     #$02
        BCS     LSTL3
        LDA     #$04            ;.OPT LIST? (*)
        AND     IFLAGS
        BEQ     LSTL2
        JMP     PRTLIN
LSTL2   RTS
LSTL3   STA     IERR
        LDA     #$14            ;.OPT ERRORS OR LIST? (*)
        AND     IFLAGS
        BEQ     LSTL2
        JSR     PRTLIN          ;LIST THE LINE AND THE ERROR (*)
        JMP     ERRLIN
;
;--------------------------------------------------------------
; PRSYM  print the symbol table, 4 symbols per line;
; undefined symbols show **** as value
;--------------------------------------------------------------
PRSYM   LDA     STSAVE
        STA     SYMTBL
        LDA     STSAVE+1
        STA     SYMTBL+1
        LDA     #$01
        STA     TOPPNT+1
        LDA     #$00
        STA     TOPPNT
        STA     KLEN
PRSY1   CLV
        LDA     TOPPNT
        CMP     NOSYM
        BEQ     PRSY3
        BCC     PRSY4
PRSY2   RTS
PRSY3   LDA     TOPPNT+1
        CMP     NOSYM+1
        BEQ     PRSY4
        BCS     PRSY2
PRSY4   JSR     OUTCL1
        LDY     #$00
PRSY5   LDA     (SYMTBL),Y
        BPL     PRSY6
        AND     #$7F
        BIT     KLUDG
PRSY6   JSR     XOUTCH
        INY
        CPY     #$06
        BNE     PRSY5
        JSR     OUTCL2
        BVC     PRSY7
        LDY     #$04
        JSR     STARS
        JMP     PRSY8
PRSY7   LDA     (SYMTBL),Y
        JSR     XHEX
        INY
        LDA     (SYMTBL),Y
        JSR     XHEX
PRSY8   INC     KLEN
        LDA     KLEN
        CMP     #$04
        BEQ     R44
        JSR     OUTCL4
        JMP     PRSY9
R44     LDA     #$00
        STA     KLEN
        JSR     XCRLF
PRSY9   LDA     SYMTBL
        CLC
        ADC     #$08
        STA     SYMTBL
        BCC     PRSY10
        INC     SYMTBL+1
PRSY10  INC     TOPPNT+1
        BNE     PRSY1
        INC     TOPPNT
        JMP     PRSY1
STARS   LDA     #$2A            ;PRINT Y STARS (*)
        JSR     OUTCOL
        DEY
        BNE     STARS
        RTS
;
;--------------------------------------------------------------
; DEND   .END: errors, symbol table, END OF ASSEMBLY, exit
;--------------------------------------------------------------
DEND    LDA     K5PASS          ;FIRST RUN OF L? NOW THE SECOND
        CMP     #$01
        BNE     DEND0
        JMP     K5RUN2
DEND0   LDX     #$00
        TXA
        TAY
        JSR     LSTLIN
        JSR     CRLF4
        LDX     #MSGERR-MSGS    ;"ERRORS = " (*)
        JSR     MSG
        LDA     LERCT
        JSR     XHEX
        LDA     LERCT+1
        JSR     XHEX
        JSR     CRLF4
        LDA     #$40            ;.OPT SYMBOLS? (*)
        AND     IFLAGS
        BEQ     DEND1
        LDX     #MSGSYM-MSGS
        JSR     MSG
        JSR     CRLF2
        JSR     PRSYM
        JSR     CRLF4
DEND1   LDX     #MSGEND-MSGS
        JSR     MSG
        JSR     XCRLF
        JMP     XDONE           ;BACK TO THE EDITOR EXIT (*)
;
;--------------------------------------------------------------
; PRTLIN print a listing line: line number, PC, up to three
; bytes, the source; more bytes on following lines
; (.OPT GEN) or not (NOGEN)
;--------------------------------------------------------------
PRTLIN  LDA     LTAB+2
        STA     IPC
        LDA     LTAB+3
        STA     IPC+1
        LDA     LTAB
Q5      PHA
        LDA     #$00
        STA     COLCNT
        JSR     OUTCL1
        LDA     LINEH
        JSR     NUMC2
        LDA     LINEL
        JSR     NUMC2
        JSR     OUTCL2
        LDA     IPC+1
        JSR     NUMC2
        LDA     IPC
        JSR     NUMC2
        JSR     OUTCL2
        PLA
        TAX
        CMP     #$04
        BCC     PRTL1
        LDX     #$02
        SEC
        SBC     #$02
        JMP     PRTL2
PRTL1   LDA     #$00
PRTL2   PHA
PRTL3   DEX
        BMI     PRTL6
        LDY     #$00
        LDA     (IPC),Y
        PHA
        LDA     LTAB+4          ;FORWARD REFERENCE: '**' FOR THE OPERAND (*)
        CMP     #$01
        BNE     PRTL4
        INX                     ;FIX 1: FIRST BYTE OF THE LINE?
        CPX     LTAB
        DEX
        BCS     PRTL4
        LDY     #$02
        JSR     STARS
        PLA
        JMP     PRTL5
PRTL4   PLA
        JSR     NUMC2
PRTL5   JSR     OUTCL1
        INC     IPC
        BNE     PRTL3
        INC     IPC+1
        JMP     PRTL3
PRTL6   LDA     LSTFLG          ;SOURCE ALREADY LISTED? (*)
        BNE     PRTL10
        LDX     IMAXCL
        BMI     PRTL10
PRTL7   JSR     OUTCL1
        LDY     COLCNT
        CPY     #$19            ;TO COLUMN 25 (*)
        BNE     PRTL7
        LDA     LTAB+4
        CMP     #$02
        BCS     PRTL8
        LDA     IFLAGS          ;.OPT TAB? (*)
        AND     #$20
        BNE     PRTL9
PRTL8   JSR     PRTSRC
        BCS     PRTL10
PRTL9   JSR     PRTTAB
PRTL10  JSR     XCRLF
        INC     LSTFLG
        PLA
        BEQ     PRTL12          ;MORE BYTES: .OPT GEN? (*)
        TAX
        LDA     #$80
        AND     IFLAGS
        BNE     PRTL11
        TXA
        JMP     Q5
PRTL11  CLC
        TXA
        ADC     IPC
        STA     IPC
        BCC     PRTL12
        INC     IPC+1
PRTL12  RTS
;
;PRTSRC print the source line as it is
PRTSRC  LDX     #$FF
PRTS1   JSR     INCCOL
        BCS     PRTS3
PRTS2   LDA     ICRD,X
        JSR     XOUTCH
        JMP     PRTS1
PRTS3   RTS
;
;PRTTAB print the source line formatted: opcode at column
;32, operand after it, comment at column 48
PRTTAB  LDX     ISTCOL
        STX     ICOLP
        JSR     NFNDNB
        BCC     PRTT4
        CMP     #SEMI
        BEQ     PRTS2
        LDY     JLABL
        BEQ     PRTT2
PRTT1   JSR     OUTCOL
        JSR     INCCOL
        BCS     PRTT4
        JSR     ALNUM
        BCS     PRTT1
        STX     ICOLP
        JSR     NFNDNB
        BCC     PRTT4
PRTT2   JSR     OUTCL1
        LDA     COLCNT
        CMP     #32
        BCC     PRTT2
PRTT3   LDA     ICRD,X
        CMP     #BLANK
        BEQ     PRTT5
        CMP     #SEMI
        BEQ     PRTT7
        JSR     OUTCOL
        JSR     INCCOL
        BCC     PRTT3
PRTT4   RTS
PRTT5   STX     ICOLP
        JSR     OUTCL1
        JSR     NFNDNB
        BCC     PRTT4
PRTT6   LDA     ICRD,X
        CMP     #SEMI
        BEQ     PRTT7
        JSR     OUTCOL
        JSR     INCCOL
        BCC     PRTT6
        RTS
PRTT7   JSR     OUTCL1
        LDA     COLCNT
        CMP     #48
        BCC     PRTT7
        JMP     PRTS2
;
;ERRLIN print the error line with an up arrow at the column
ERRLIN  JSR     PRERR
        LDX     #$0A
ERRL1   JSR     OUTCL1
        DEX
        BNE     ERRL1
        LDX     LTAB+1
P45     DEX
        BMI     ERRL2
        JSR     OUTCL1
        JMP     P45
ERRL2   LDA     #$5E
        JSR     XOUTCH
        JMP     XCRLF
;
;ERRPC  error found in a forward reference: error and PC
ERRPC   STA     IERR
        LDA     K5PASS          ;L: THE SECOND RUN GIVES THIS ERROR
        CMP     #$01
        BEQ     ERRP1
        JSR     PRERR
        LDX     #MSGPC-MSGS
        JSR     MSG
        LDA     TEMP+1
        JSR     XHEX
        LDA     TEMP
        JSR     XHEX
        JMP     XCRLF
ERRP1   RTS
;
;PRERR  print "**ERROR # nn", count the error (BCD)
PRERR   LDX     #MSGER-MSGS
        JSR     MSG
        LDA     IERR
        JSR     XHEX
        SED
        CLC
        LDA     LERCT+1
        ADC     #$01
        STA     LERCT+1
        LDA     LERCT
        ADC     #$00
        STA     LERCT
        CLD
        JMP     OUTCL2
;
;MSG    print message MSGS+X up to the '%'
MSG     LDA     MSGS,X
        CMP     #'%'
        BEQ     MSG1
        JSR     XOUTCH
        INX
        BNE     MSG
MSG1    RTS
NUMC2   INC     COLCNT          ;PRINT A IN HEX, COUNT COLUMNS (*)
        INC     COLCNT
        JMP     XHEX
OUTCL4  JSR     OUTCL1
OUTCL3  JSR     OUTCL1
OUTCL2  JSR     OUTCL1
OUTCL1  LDA     #$20            ;ONE BLANK (*)
OUTCOL  INC     COLCNT          ;PRINT A, COUNT COLUMN (*)
        JMP     XOUTCH
CRLF4   JSR     XCRLF
        JSR     XCRLF
CRLF2   JSR     XCRLF
        JMP     XCRLF
;
;--------------------------------------------------------------
; TABLES
; ASMJMP routines for the options (index 0-12) and the
; directives (13-19), in reverse order of OPTTAB/DIRTAB
;--------------------------------------------------------------
ASMJMP  .WORD   ONOLST          ;NOLIST
        .WORD   OLIST           ;LIST
        .WORD   ONOTAB          ;NOTAB
        .WORD   OTAB            ;TAB
        .WORD   ONOERR          ;NOERRORS
        .WORD   OERR            ;ERRORS
        .WORD   OSKIP           ;COUNT (IGNORED)
        .WORD   OSKIP           ;CNT (IGNORED)
        .WORD   OSKIP           ;NOCOUNT (IGNORED)
        .WORD   ONOSYM          ;NOSYMBOLS
        .WORD   OSYM            ;SYMBOLS
        .WORD   ONOGEN          ;NOGENERATE
        .WORD   OGEN            ;GENERATE
        .WORD   DOPT            ;.OPT
        .WORD   DEND            ;.END
        .WORD   NOCODE          ;.PAGE (IGNORED)
        .WORD   NOCODE          ;.SKIP (IGNORED)
        .WORD   DDBYT           ;.DBYTE (FIX 4)
        .WORD   DWORD           ;.WORD
        .WORD   DBYTE           ;.BYTE
;directive names, first 3 letters
DIRTAB  .TEXT   "BYT"
        .TEXT   "WOR"
        .TEXT   "DBY"
        .TEXT   "SKI"
        .TEXT   "PAG"
        .TEXT   "END"
        .TEXT   "OPT"
;.OPT options, first 3 letters
OPTTAB  .TEXT   "GEN"
        .TEXT   "NOG"
        .TEXT   "SYM"
        .TEXT   "NOS"
        .TEXT   "NOC"
        .TEXT   "CNT"
        .TEXT   "COU"
        .TEXT   "ERR"
        .TEXT   "NOE"
        .TEXT   "TAB"
        .TEXT   "NOT"
        .TEXT   "LIS"
        .TEXT   "NOL"
;mnemonics, alphabetical, 56 x 3 letters
MNETAB  .TEXT   "ADC"
        .TEXT   "AND"
        .TEXT   "ASL"
        .TEXT   "BCC"
        .TEXT   "BCS"
        .TEXT   "BEQ"
        .TEXT   "BIT"
        .TEXT   "BMI"
        .TEXT   "BNE"
        .TEXT   "BPL"
        .TEXT   "BRK"
        .TEXT   "BVC"
        .TEXT   "BVS"
        .TEXT   "CLC"
        .TEXT   "CLD"
        .TEXT   "CLI"
        .TEXT   "CLV"
        .TEXT   "CMP"
        .TEXT   "CPX"
        .TEXT   "CPY"
        .TEXT   "DEC"
        .TEXT   "DEX"
        .TEXT   "DEY"
        .TEXT   "EOR"
        .TEXT   "INC"
        .TEXT   "INX"
        .TEXT   "INY"
        .TEXT   "JMP"
        .TEXT   "JSR"
        .TEXT   "LDA"
        .TEXT   "LDX"
        .TEXT   "LDY"
        .TEXT   "LSR"
        .TEXT   "NOP"
        .TEXT   "ORA"
        .TEXT   "PHA"
        .TEXT   "PHP"
        .TEXT   "PLA"
        .TEXT   "PLP"
        .TEXT   "ROL"
        .TEXT   "ROR"
        .TEXT   "RTI"
        .TEXT   "RTS"
        .TEXT   "SBC"
        .TEXT   "SEC"
        .TEXT   "SED"
        .TEXT   "SEI"
        .TEXT   "STA"
        .TEXT   "STX"
        .TEXT   "STY"
        .TEXT   "TAX"
        .TEXT   "TAY"
        .TEXT   "TSX"
        .TEXT   "TXA"
        .TEXT   "TXS"
        .TEXT   "TYA"
;
;KLUDG  start of each operand type in KLTBL (index JOPTYP-1);
;its first byte $FF is also used with BIT to set V
KLUDG   .BYTE   $FF,$0D,$1B,$29,$37,$45,$53,$61,$6F,$7D,$8B,$99,$A7,$B5,$C3
;KLTBL  opcode increment per operand type and template,
;$FF = not allowed
KLTBL   .BYTE   $FF,$FF,$FF,$FF,$04,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $04,$04,$FF,$FF,$00,$04,$00,$04,$00,$00,$04,$00,$FF,$00
        .BYTE   $14,$14,$FF,$FF,$10,$FF,$FF,$14,$FF,$10,$FF,$10,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$10,$FF,$14,$FF,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $00,$00,$20,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $10,$10,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF
        .BYTE   $08,$FF,$FF,$FF,$FF,$00,$FF,$00,$FF,$FF,$00,$FF,$FF,$FF
        .BYTE   $0C,$0C,$00,$00,$08,$0C,$08,$0C,$08,$08,$0C,$08,$FF,$FF
        .BYTE   $1C,$1C,$FF,$FF,$18,$FF,$FF,$1C,$FF,$FF,$FF,$18,$FF,$FF
        .BYTE   $18,$18,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$FF,$1C,$FF,$FF,$FF
;KTMPL  template per mnemonic
KTMPL   .BYTE   $01,$01,$05,$0E,$0E,$0E,$07,$0E,$0E,$0E,$14,$0E,$0E,$14
        .BYTE   $14,$14,$14,$01,$06,$06,$0C,$14,$14,$01,$0C,$14,$14,$03
        .BYTE   $04,$01,$0B,$08,$05,$14,$01,$14,$14,$14,$14,$05,$05,$14
        .BYTE   $14,$01,$14,$14,$14,$02,$09,$0A,$14,$14,$14,$14,$14,$14
;KCODE  base opcode per mnemonic
KCODE   .BYTE   $61,$21,$06,$90,$B0,$F0,$24,$30,$D0,$10,$00,$50,$70,$18
        .BYTE   $D8,$58,$B8,$C1,$E0,$C0,$C6,$CA,$88,$41,$E6,$E8,$C8,$4C
        .BYTE   $20,$A1,$A2,$A0,$46,$EA,$01,$48,$08,$68,$28,$26,$66,$40
        .BYTE   $60,$E1,$38,$F8,$78,$81,$86,$84,$AA,$A8,$BA,$8A,$9A,$98
;pointers to the name tables
TABPTR  .WORD   MNETAB
        .WORD   DIRTAB
        .WORD   OPTTAB
;
;messages, ended by '%'
MSGASM
MSGS    .TEXT   "KIMASM%"
MSGER   .TEXT   "***ERROR # %"
MSGPC   .TEXT   "PC = %"
MSGHDR  .TEXT   "LINE # LOC     "
        .TEXT   "CODE      LINE%"
MSGOVF  .TEXT   "SYMBOL TABLE OVERFLOW%"
MSGERR  .TEXT   "ERRORS = %"
MSGEND  .TEXT   "END OF ASSEMBLY%"
MSGSYM  .TEXT   "SYMBOL TABLE%"
;
;--------------------------------------------------------------
; Links to the menu part. A, X, Y and the flags are kept: PRSYM
; needs V after printing
;--------------------------------------------------------------
XDONE   JMP     K5DONE
XGETLN  JMP     K5LINE
XOUTCH  PHP
        JSR     K5OUT
        PLP
        RTS
XHEX    PHP                     ;PRINT A IN HEX
        PHA
        JSR     PRBYT
        PLA
        PLP
        RTS
XCRLF   PHP
        PHA
        JSR     K5CRLF
        PLA
        PLP
        RTS
XPACK   ASL     INL             ;DIGIT A INTO INL/INH
        ROL     INH
        ASL     INL
        ROL     INH
        ASL     INL
        ROL     INH
        ASL     INL
        ROL     INH
        AND     #$0F
        ORA     INL
        STA     INL
        RTS
;
;XMUL    FIX 2: IEXP = IEXP * KNVAL, overflow sets IFLAG2 bit 3
XMUL    LDA     #$00
        STA     TEMP            ;PRODUCT LOW
        STA     TEMP+1          ;PRODUCT HIGH
        LDY     #16
XMUL1   LSR     KNVAL           ;NEXT MULTIPLIER BIT
        ROR     KNVAL+1
        BCC     XMUL2
        CLC
        LDA     TEMP
        ADC     IEXP+1
        STA     TEMP
        LDA     TEMP+1
        ADC     IEXP
        STA     TEMP+1
        BCS     XOVF1
XMUL2   ASL     IEXP+1          ;MULTIPLICAND * 2
        ROL     IEXP
        BCC     XMUL3
        LDA     KNVAL           ;BIT LOST: OVERFLOW IF MORE TO ADD
        ORA     KNVAL+1
        BNE     XOVF1
XMUL3   DEY
        BNE     XMUL1
        LDA     TEMP
        STA     IEXP+1
        LDA     TEMP+1
        STA     IEXP
        JMP     D70
XOVF1   JMP     XOVF
;
;--------------------------------------------------------------
; ADDBR  FIX 1: link a forward branch (2 bytes) into the chain.
; KNVAL = chain head (lo,hi), $FFFF if empty. Byte 1 of the branch
; = signed distance to the previous reference, 0 = end of chain.
; A previous reference more than 128 bytes back: the branch is put
; at the end of the chain. X is kept (column in EVAL).
;--------------------------------------------------------------
ADDBR   LDY     #$01
        LDA     KNVAL
        AND     KNVAL+1
        CMP     #$FF
        BEQ     ADDB2           ;FIRST REFERENCE
        SEC                     ;DISTANCE = HEAD - PC
        LDA     KNVAL
        SBC     IPC
        PHA
        LDA     KNVAL+1
        SBC     IPC+1
        CMP     #$FF
        BNE     ADDB1           ;TOO FAR
        PLA
        BPL     ADDB3           ;TOO FAR (-1..-128 ONLY)
        STA     (IPC),Y         ;LINK = DISTANCE
        JMP     ADDHD           ;NEW HEAD = PC
ADDB1   PLA
ADDB3   LDA     #$00            ;THIS BRANCH ENDS THE CHAIN
        STA     (IPC),Y
        LDA     KNVAL           ;FIND THE LAST REFERENCE
        STA     TEMP
        LDA     KNVAL+1
        STA     TEMP+1
ADDB4   JSR     NEXTEL
        BCC     ADDB5
        LDA     FWDLNK
        STA     TEMP
        LDA     FWDLNK+1
        STA     TEMP+1
        JMP     ADDB4
ADDB5   LDY     #$00            ;LINK IT TO THIS BRANCH
        LDA     (TEMP),Y
        AND     #$1F
        CMP     #$10
        BNE     ADDB6
        SEC                     ;A BRANCH: DISTANCE 1..127
        LDA     IPC
        SBC     TEMP
        PHA
        LDA     IPC+1
        SBC     TEMP+1
        BNE     ADDB7           ;OUT OF RANGE ANYWAY, NOT LINKED
        PLA
        BMI     ADDB8           ;(ERROR #17 COMES WITH THE OLD BRANCH)
        INY
        STA     (TEMP),Y
        RTS
ADDB6   INY                     ;OTHER: 2 BYTE ADDRESS
        LDA     IPC
        STA     (TEMP),Y
        INY
        LDA     IPC+1
        STA     (TEMP),Y
        RTS
ADDB7   PLA
ADDB8   RTS
ADDB2   LDA     #$00            ;END OF CHAIN
        STA     (IPC),Y
        JMP     ADDHD
;
;NEXTEL  FIX 1: TEMP -> reference; FWDLNK = next reference, C=1;
;C=0 at the end of the chain. X is kept.
NEXTEL  LDY     #$00
        LDA     (TEMP),Y
        AND     #$1F
        CMP     #$10            ;A BRANCH?
        BNE     NEXT2
        INY
        LDA     (TEMP),Y        ;SIGNED DISTANCE
        BEQ     NEXT3           ;0: END
        PHA
        CLC
        ADC     TEMP
        STA     FWDLNK
        PLA
        AND     #$80
        BEQ     NEXT1
        LDA     #$FF
NEXT1   ADC     TEMP+1
        STA     FWDLNK+1
        SEC
        RTS
NEXT2   INY                     ;2 BYTE LINK
        LDA     (TEMP),Y
        STA     FWDLNK
        INY
        LDA     (TEMP),Y
        STA     FWDLNK+1
        AND     FWDLNK
        CMP     #$FF
        BNE     NEXT4
NEXT3   CLC
        RTS
NEXT4   SEC
        RTS
;
;FIXBRN  FIX 1: fill in a forward branch: offset in byte 1, follow
;the chain. FIX 7: also a 1 byte operand, that gets a NOP in byte 2
FIXBRN  JSR     NEXTEL          ;NEXT REFERENCE FIRST
        PHP
        LDY     #$01
        LDA     IEXP+1          ;OFFSET
        STA     (TEMP),Y
        DEY                     ;FIX 7: A BRANCH HAS NO THIRD BYTE
        LDA     (TEMP),Y
        AND     #$1F
        CMP     #$10
        BEQ     FIXBN2
        LDY     #$02
        LDA     #NOPOPC
        STA     (TEMP),Y
FIXBN2  PLP
        BCS     FIXBN1
        RTS                     ;END OF CHAIN
FIXBN1  JMP     FIXF1
;
;XDIV    FIX 2: IEXP = IEXP / KNVAL, unsigned; /0 sets overflow
XDIV    LDA     KNVAL
        ORA     KNVAL+1
        BEQ     XOVF
        LDA     #$00
        STA     TEMP            ;REMAINDER LOW
        STA     TEMP+1          ;REMAINDER HIGH
        LDY     #16
XDIV1   ASL     IEXP+1          ;SHIFT DIVIDEND INTO REMAINDER
        ROL     IEXP
        ROL     TEMP
        ROL     TEMP+1
        SEC
        LDA     TEMP
        SBC     KNVAL+1
        PHA
        LDA     TEMP+1
        SBC     KNVAL
        BCC     XDIV2
        STA     TEMP+1
        PLA
        STA     TEMP
        INC     IEXP+1          ;QUOTIENT BIT
        BCS     XDIV3
XDIV2   PLA
XDIV3   DEY
        BNE     XDIV1
        JMP     D70
XOVF    LDA     IFLAG2          ;OVERFLOW: ERROR #4 LATER
        ORA     #$08
        STA     IFLAG2
        JMP     D70
;
;DDBYT   FIX 4: .DBYTE, JDSIZ = 3
DDBYT   LDY     #$03
        JMP     DWOR1
;DSIZE   FIX 4: Y = number of bytes per expression (1 or 2)
DSIZE   LDY     JDSIZ
        CPY     #$03
        BNE     DSIZ1
        DEY
DSIZ1   RTS
;
;*****************************************************************
;
;  KIMEDIT - full screen text editor, VT100, 80 x 24
;
;  The same as KIMEDIT.ASM, which can also be used in other programs,
;  except ^W: that one saves to another address.
;  EDITS is called from the menu with A = 1.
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
;    ^W            save: store the text in the text area, no question
;    ^O            load (open) a text from another place in memory
;    ^L            go to a line, asks for the number. Only Return: draw
;                  the screen
;    ^Q            quit
;  The cursor keys may send VT100 codes (ESC [ A) or the WordStar
;  codes ^E ^X ^S ^D, like the console of the KIM-1 Simulator.
;  Lines can be 240 characters, the screen moves sideways.
;  In a question Return is ready, ^C stops.
;
;*****************************************************************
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
EDORG   .EQU    $            ;start of the editor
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
;  Save: store the text in the text area. Load from memory
; --------------------------------------------------------------
CSAVE   JSR     DROPSL
        LDA     GAPLO        ;remember the cursor
        STA     SAVPOS
        LDA     GAPLO+1
        STA     SAVPOS+1
        JSR     TOBOT        ;close the gap: the text is in one piece
        LDY     #$00
        TYA
        STA     (GAPLO),Y
        LDA     GAPLO
        STA     SAVEND
        LDA     GAPLO+1
        STA     SAVEND+1
        SEC                  ;length of the text after the cursor
        SBC     SAVPOS+1
        TAX
        LDA     GAPLO
        SEC
        SBC     SAVPOS
        STA     CNT
        BCS     CSAV1
        DEX
CSAV1   STX     CNT+1
        JSR     ROOM         ;does it fit in the gap?
        BCS     CSAV2        ;no: the cursor stays at the end
        JSR     TOPOS        ;back, the stored text is not changed
CSAV2   LDA     #MSAVED&$FF
        LDX     #MSAVED/256
        JMP     MSGOUT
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
MLOAD   .TEXT   "Load from address (Return = "
        .BYTE   $03
        .TEXT   "):"
        .BYTE   $00
MSAVED  .TEXT   "Saved "
        .BYTE   $01,'-',$04,$00
MLOADD  .TEXT   "Loaded "
        .BYTE   $03,'-',$04,$00
MBADAD  .TEXT   "This address is not possible"
        .BYTE   $00
MNOTXT  .TEXT   "No text there, or too large"
        .BYTE   $00
;
; --------------------------------------------------------------
;  Variables
; --------------------------------------------------------------
SAVADR  .WORD   $0000        ;last address of load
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
