;*****************************************************************
;
;  KIM-5 RESIDENT ASSEMBLER / TEXT EDITOR
;
;  *** CORRECTED VERSION, NOT THE ORIGINAL ROMS ***
;  See "Fixes" below; the original is KIM5.ASM. All entry points
;  ($E000, $E011, $F100, $F103, $F14D, $F617, $F6BA) are kept.
;
;  Fixes (marked FIX in the source):
;  1 Forward branches take 2 bytes, no NOP. A forward branch links
;    to the previous reference with a signed 8 bit distance, 0 ends
;    the chain; if that reference is more than 128 bytes back the
;    branch is added at the end of the chain instead (ADDBR, NEXTEL).
;  2 Multiplication * and division / in expressions (16 bit,
;    unsigned, left to right; overflow or /0 gives error #4).
;  3 < and > take the low or high byte of the whole expression:
;    #<LABEL-1 works. NOTE: #>LABEL+1 is now >(LABEL+1), was
;    (>LABEL)+1.
;  4 .DBYTE generates the bytes, high byte first (was ignored).
;  5 Editor: at most 68 characters per typed line. A longer line
;    with a line number of less than 4 digits overflowed the line
;    buffer when the number was made 4 digits; its CR was lost
;    and the editor hung searching for it.
;  6 Lower case and { | } ~ in .BYTE 'string' and #'c are kept, they
;    became $00.
;  7 #NAME, (NAME,X) and (NAME),Y with a forward reference get a NOP
;    as third byte again, as in the original. After fix 1 a part of
;    the chain was left there.
;  Overflow in an equate or origin (* / + -) now gives error #4.
;  Not changed: .PAGE and .SKIP are still ignored; the editor tape
;  dump (ctrl-T) is correct: KIM DUMPT wants EA = last address + 1,
;  the $1F end of text byte is saved and is needed on reload.
;  The leftover bytes and the unused Hypertape copy are replaced
;  by the new code.
;
;  MOS Technology 1977, ROMs 6540-007 ($E000), 6540-008 ($E800),
;  6540-009 ($F000). Code lives at $E000-$F7FF.
;
;  Reconstructed from the ROM dumps. Labels taken from the
;  Commodore Resident Assembler sources (PET/TED/AIM-65,
;  pagetable.com cbmsrc) where the code is the same, otherwise
;  new; all labels are at most 6 characters, as in the original.
;  Line comments marked (*) are new; the other line comments of
;  the code come from those sources, for identical code. Block
;  comments, equates and table comments are new.
;  Assembles with TASM32/ptasm to a binary identical with the ROMs.
;
;  Entry points (MOS KIM Assembler Manual / Text Editor Manual):
;    E000  assembler, new assembly       E011  continue assembly
;    F100  editor, set I/O vectors      F103  editor, keep vectors
;    F14D  editor command input
;
;  The assembler is a one pass version of the MOS Resident
;  Assembler. A forward reference is allowed only as a single
;  symbol in an instruction operand. Undefined symbols get bit 7
;  set in the first name byte and as value the address of the
;  last instruction that refers to them; the operand bytes of
;  each such instruction hold the address of the previous one
;  ($FFFF ends the chain). When the label is defined the chain is
;  followed and the operands are filled in (FIXFWD). Therefore a
;  forward referenced instruction always takes 3 bytes: a forward
;  branch gets a NOP ($EA) as third byte.
;
;  Error numbers are hexadecimal, printed as "**ERROR # nn".
;
;  Build: ptasm -65 -b KIM5FIX.ASM KIM5FIX.BIN
;
;*****************************************************************
;
; KIM-1 monitor (6530-002/003) addresses
;
SAD     .EQU    $1740           ;6530 A DATA (bit 7: TTY input)
SBD     .EQU    $1742           ;6530 B DATA (bit 5: reader control)
SAL     .EQU    $17F5           ;TAPE START ADDRESS LOW
SAH     .EQU    $17F6           ;TAPE START ADDRESS HIGH
EAL     .EQU    $17F7           ;TAPE END ADDRESS (+1) LOW
EAH     .EQU    $17F8           ;TAPE END ADDRESS (+1) HIGH
ID      .EQU    $17F9           ;TAPE ID
DUMPT   .EQU    $1800           ;DUMP MEMORY TO TAPE
SAVE    .EQU    $1C00           ;KIM ENTRY, SAVE+$14 = ENTER KIM KEEPING REGISTERS
CRLF    .EQU    $1E2F           ;PRINT CR LF
GETCH   .EQU    $1E5A           ;GET CHARACTER FROM TTY
OUTCH   .EQU    $1EA0           ;PRINT CHARACTER ON TTY
PACK    .EQU    $1FAC           ;PACK HEX CHARACTER INTO INL/INH
INL     .EQU    $F8             ;KIM INPUT BUFFER LOW
INH     .EQU    $F9             ;KIM INPUT BUFFER HIGH
;
; Characters
;
CR      .EQU    $0D             ;CARRIAGE RETURN
EOTCH   .EQU    $1F             ;END OF TEXT MARK IN TEXT FILE
BLANK   .EQU    $20             ;SPACE
SEMI    .EQU    $3B             ;SEMICOLON, START OF COMMENT
QUOTE   .EQU    $27             ;APOSTROPHE
NOPOPC  .EQU    $EA             ;NOP OPCODE
;
; Page zero. The assembler and editor use $43 and up; 16 bit
; values of the assembler are stored high byte first unless
; marked (lo,hi).
;
SAVA    .EQU    $43             ;A SAVED BY THE I/O ROUTINES
SAVP    .EQU    $44             ;P SAVED BY THE I/O ROUTINES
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
ECNT    .EQU    $CC             ;EDITOR: COUNT, INCREMENT, CHARACTER
PROMPT  .EQU    $CD             ;EDITOR PROMPT CHARACTER (0 = NONE)
ELNUM   .EQU    $CE             ;EDITOR: LINE NUMBER OR LINE COUNT, BCD
ETMP    .EQU    $D0             ;EDITOR TEMPORARY
SAVX    .EQU    $D1             ;X SAVED BY THE I/O ROUTINES
SAVY    .EQU    $D2             ;Y SAVED BY THE I/O ROUTINES
ELEN    .EQU    $D3             ;LENGTH OF LINE IN ICRD (+1)
ELEN2   .EQU    $D4             ;EDITOR: LENGTH, OFFSET
EDIST   .EQU    $D5             ;EDITOR: DISTANCE TO MOVE TEXT
ETXT    .EQU    $D6             ;<>0: TEXT FILE NOT EMPTY
EPNT    .EQU    $D7             ;EDITOR POINTER (lo,hi)
TXTPNT  .EQU    $D9             ;POINTER INTO TEXT FILE (lo,hi)
OT      .EQU    $DB             ;BEGINNING OF TEXT (lo,hi)
EOT     .EQU    $DD             ;END OF TEXT, THE $1F (lo,hi)
STSAVE  .EQU    $DF             ;SYMBOL TABLE BEGIN (lo,hi), SET BY USER
ISYEND  .EQU    $E1             ;SYMBOL TABLE END (lo,hi), SET BY USER
INSRC   .EQU    $E3             ;GET SOURCE LINE VECTOR: RDMEM OR GETLIN
INPUT   .EQU    $E5             ;INPUT CHARACTER VECTOR
OUTPUT  .EQU    $E7             ;OUTPUT CHARACTER VECTOR
ENDLIN  .EQU    $E9             ;CR/LF VECTOR
LINK    .EQU    $EB             ;EXIT COMMAND VECTOR
USRCMD  .EQU    $ED             ;USER COMMAND X VECTOR

        .ORG    $E000
;
;--------------------------------------------------------------
; ASSEM  ($E000) start a new assembly: clear line number,
; symbol and error counts, PC = $0200, .OPT flags default
; ASMCON ($E011) continue with the next source file, the
; symbol table is kept (manual: assembling in pieces)
;--------------------------------------------------------------
ASSEM   LDA     #$00            ;CLEAR LINEH..IPC (*)
        LDX     #$06
ASSE1   STA     LINEH,X
        DEX
        BPL     ASSE1
        LDA     #$02            ;PC = $0200 (*)
        STA     IPC+1
        LDA     #$E4            ;NOGEN SYM TAB LIST (*)
        STA     IFLAGS
ASMCON  CLD
        JSR     XCRLF           ;NEW LINE (*)
        LDX     #MSGASM-MSGS    ;"KIMASM" (*)
        JSR     MSG
        JSR     CRLF2
        LDX     #MSGHDR-MSGS    ;"LINE # LOC CODE LINE" (*)
        JSR     MSG
        JSR     CRLF2
        JSR     XREWND          ;SOURCE POINTER TO START OF TEXT (*)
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
        JSR     MEMSRC          ;SOURCE IN MEMORY? (*)
        BCS     ASLI2           ;YES, LINE NUMBER IS IN THE TEXT (*)
        SED                     ;NO: COUNT LINES IN BCD (*)
        LDA     LINEL
        ADC     #$01
        STA     LINEL
        LDA     LINEH
        ADC     #$00
        STA     LINEH
        CLD
ASLI2   JSR     NFNDNB          ;ANYTHING ON THE LINE? (*)
        BCS     STMT            ;YES (*)
;empty or comment line: list it without code (*)
NOCODE  LDY     #$00
LSTCOD  LDX     #$00            ;LIST LINE, Y BYTES, NO ERROR (*)
        TXA
        JMP     LSTERR
;a statement: line number (paper tape), label, opcode (*)
STMT    JSR     MEMSRC          ;SOURCE IN MEMORY? (*)
        BCS     STMT3           ;YES (*)
        LDY     #$00            ;NO: READ THE LINE NUMBER (*)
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
STOI5   LDA     JOPTEM          ;FIX 1: FORWARD BRANCH 2 BYTES
        CMP     #$0E
        BNE     STOI6
        LDA     #$01
        LDY     #$02
        JMP     LSTERR
STOI6   LDA     #$01            ;3 BYTES, LIST WITH '**'
        JMP     ERRL3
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
;MEMSRC  C=1 if the source is read from memory (INSRC = RDMEM)
MEMSRC  LDA     INSRC
        CMP     #RDMEM&$FF
        BNE     MEMS1
        LDA     INSRC+1
        CMP     #RDMEM/256
        BEQ     MEMS2
MEMS1   CLC
        RTS
MEMS2   SEC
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
ADDREF  LDA     JOPTEM          ;FIX 1: A BRANCH?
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
FIXFWD  LDY     #$06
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
        LDA     KNVAL           ;ITS ADDRESS AS PC FOR RELADR (*)
        STA     IEXP
        LDA     KNVAL+1
        STA     IEXP+1
        LDY     #$00
        LDA     (TEMP),Y        ;OPCODE (*)
        CMP     #$20            ;JSR: ABSOLUTE (*)
        BEQ     FIXABS
        AND     #$0F            ;xxxx0000 AND BIT 4: A BRANCH (*)
        BNE     FIXF3
        LDA     (TEMP),Y
        AND     #$10
        BEQ     FIXF5
        JSR     RELADR
        BCS     FIXBR
        LDA     #$17            ;ERROR #17 (*)
        JSR     ERRPC
        JMP     FIXBR
FIXF3   CMP     #$01            ;IMMEDIATE (*)
        BNE     FIXF4
        JSR     ZPCHK
        BCS     FIXBR
        LDA     #$19            ;ERROR #19 (*)
        JSR     ERRPC
        JMP     FIXBR
FIXF4   CMP     #$09            ;(zp),Y AND (zp,X) (*)
        BCC     FIXF5
        BNE     FIXABS
        LDA     (TEMP),Y
        AND     #$10
        BNE     FIXABS
FIXF5   LDA     KNVAL
        BEQ     FIXBR
        LDA     #$04            ;ERROR #4 (*)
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
LSTL1   LDA     LTAB+4          ;AN ERROR? (*)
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
DEND    LDX     #$00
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
        JSR     PRERR
        LDX     #MSGPC-MSGS
        JSR     MSG
        LDA     TEMP+1
        JSR     XHEX
        LDA     TEMP
        JSR     XHEX
        JMP     XCRLF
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
; RDMEM  get the next source line from the editor text file
; at TXTPNT into ICRD (the default INSRC); the end of the
; text without .END ends the assembly
;--------------------------------------------------------------
RDMEM   LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BNE     RDME1
        JMP     XDONE
RDME1   STA     LINEH           ;LINE NUMBER, BCD (*)
        INY
        LDA     (TXTPNT),Y
        STA     LINEL
        JSR     XLNLEN          ;Y = LENGTH OF LINE (*)
        TYA
        TAX
        DEX
RDME2   LDA     (TXTPNT),Y
        STA     ICRD-2,Y
        DEY
        CPY     #$02
        BCS     RDME2
        JMP     XNXTLN          ;TXTPNT TO NEXT LINE (*)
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
;---- third ROM, 6540-009, starts here ($F000) ----
ROM009  .TEXT   "CODE      LINE%"
MSGOVF  .TEXT   "SYMBOL TABLE OVERFLOW%"
MSGERR  .TEXT   "ERRORS = %"
MSGEND  .TEXT   "END OF ASSEMBLY%"
MSGSYM  .TEXT   "SYMBOL TABLE%"
;
;--------------------------------------------------------------
; links from the assembler to the editor and the I/O
;--------------------------------------------------------------
XDONE   JMP     ECMD            ;END: EXIT THROUGH LINK (*)
XREWND  JMP     TOPTXT          ;TXTPNT TO START OF TEXT (*)
XNXTLN  JMP     NXTLIN          ;TXTPNT TO NEXT LINE (*)
XLNLEN  JMP     LINLEN          ;Y = OFFSET OF CR IN LINE (*)
XOUTCH  JMP     OUTCHR          ;PRINT A (*)
XPACK   JMP     PACKCH          ;PACK HEX DIGIT A INTO INL/INH (*)
XHEX    JMP     OUTHEX          ;PRINT A IN HEX (*)
XCRLF   JMP     NEWLN           ;CR LF (*)
XGETLN  JMP     (INSRC)         ;GET A SOURCE LINE INTO ICRD (*)
;
;FIX: new code (1), was unused leftover bytes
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
        .FILL   $F100-$,$FF     ;FREE
;
;**************************************************************
;
; KIM TEXT EDITOR
;
; Text file: each line is a 2 byte BCD line number, the text
; and a CR; the file ends with $1F. OT and EOT point to the
; start and to the $1F.
;
;**************************************************************
;
; EDIT ($F100) set the I/O vectors, EDITV ($F103) keep them;
; prompt off. BASEQ: ask BASE= and N OR O?
;--------------------------------------------------------------
EDIT    JSR     SETVEC
EDITV   LDA     #$00
        STA     PROMPT          ;NO PROMPT CHARACTER (*)
BASEQ   CLD
        JSR     NEWLN
        LDX     #MBASE-EMSGS    ;"BASE=" (*)
        JSR     EMSG
        LDX     #$00
        JSR     GETLIN          ;READ A LINE (*)
        LDX     #$00
BASE1   LDA     ICRD,X
        JSR     PACKCH          ;4 HEX DIGITS INTO INL/INH (*)
        CMP     #$00
        BNE     BASEQ
        INX
        CPX     #$04
        BNE     BASE1
        LDA     INL             ;OT = BASE (*)
        STA     OT
        LDA     INH
        STA     OT+1
        JSR     TOPTXT
NORO    LDX     #MNORO-EMSGS    ;"N OR O?" (*)
        JSR     EMSG
        LDX     #$00
        JSR     GETLIN
        LDA     ICRD
        CMP     #'N'
        BEQ     NEWTXT
        CMP     #'O'
        BNE     NORO
        JSR     COUNT           ;OLD: FIND END, COUNT LINES (*)
        JSR     SCMD            ;PRINT THE STATUS (*)
        JSR     TOPTXT
;
;--------------------------------------------------------------
; COMAND editor command input (manual: F14D)
;--------------------------------------------------------------
COMAND  LDA     PROMPT
        BEQ     COMA2           ;PROMPT CHARACTER? (*)
        JSR     OUTCHR
COMA2   LDX     #$00
        JSR     GETLIN
        LDA     ICRD
        CMP     #'0'
        BMI     COMA3
        CMP     #'9'+1
        BMI     JEPN1           ;A DIGIT: LINE ENTRY (*)
COMA3   LDY     #$00
COMA1   LDA     CMDTAB,Y
        CMP     #$FF            ;END OF TABLE? (*)
        BEQ     BADCOM
        CMP     ICRD
        BEQ     BADC1
        INY
        JMP     COMA1
NEWTXT  LDY     #$00            ;NEW FILE: TEXT IS EMPTY (*)
        STY     ETXT
        LDA     #EOTCH
        STA     (TXTPNT),Y
        JMP     COMAND
BADCOM  LDX     #MBADC-EMSGS    ;"BAD COM" (*)
        JSR     EMSG
        JMP     COMAND
BADC1   TYA                     ;TABLE INDEX * 2 (*)
        ASL     A
        TAY
        LDA     CMDJMP,Y
        STA     EPNT
        LDA     CMDJMP+1,Y
        STA     EPNT+1
        JSR     JEPNT
        JMP     COMAND
JEPNT   JMP     (EPNT)          ;TO THE COMMAND (*)
JEPN1   JSR     LINENT
        JMP     COMAND
;commands and their routines
CMDTAB  .BYTE   $50,$46,$53,$52,$51,$45,$3F,$58
        .BYTE   $41,$0B,$14,$54,$2A,$FF
CMDJMP  .WORD   PCMD            ;P PRINT
        .WORD   FCMD            ;F FIND
        .WORD   SCMD            ;S STATUS
        .WORD   RCMD            ;R RESEQUENCE
        .WORD   BASEQ           ;Q QUERY BASE
        .WORD   ECMD            ;E EXIT
        .WORD   QCMD            ;? PROMPT
        .WORD   XCMD            ;X USER COMMAND
        .WORD   ACMD            ;A ASSEMBLE
        .WORD   CTLK            ;CTRL-K KIM
        .WORD   CTLT            ;CTRL-T AUDIO TAPE
        .WORD   TCMD            ;T PAPER TAPE
        .WORD   STAR            ;* (IGNORED)
;
;TCMD   T: paper tape, nulls, all text (P A), nulls
TCMD    JSR     NULLS
        LDA     #'A'
        STA     ICRD+2          ;MAKE IT "P A" (*)
        JSR     PCMD
NULLS   LDX     #$14            ;20 NULLS (*)
        LDA     #$00
NULL1   JSR     OUTCHR
        DEX
        BNE     NULL1
STAR    RTS                     ;* COMMAND: NOTHING (*)
;
;CTLT   ctrl-T id: dump the text to audio tape with KIM DUMPT,
;SA = OT, EA = EOT+1 (the $1F is saved too)
CTLT    LDA     ICRD+1          ;TWO DECIMAL DIGITS ID (*)
        CMP     #CR
        BEQ     CTLT3
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        STA     ID
        LDA     ICRD+2
        CMP     #CR
        BEQ     CTLT3
        AND     #$0F
        ORA     ID
        STA     ID
        LDX     #$03            ;SAL..EAH = OT, EOT (*)
CTLT1   LDA     OT,X
        STA     SAL,X
        DEX
        BPL     CTLT1
        INC     EAL             ;EA = EOT+1 (*)
        BNE     CTLT2
        INC     EAH
CTLT2   JMP     DUMPT
CTLT3   JMP     BADCM2
CTLK    LDX     #$FF            ;CTRL-K: TO KIM (*)
        TXS
        JMP     SAVE+$14
ACMD    LDA     #RDMEM&$FF      ;A: SOURCE FROM MEMORY (*)
        STA     INSRC
        LDA     #RDMEM/256
        STA     INSRC+1
        PLA
        PLA
        JMP     ASSEM           ;START THE ASSEMBLER (*)
XCMD    JMP     (USRCMD)        ;X: USER COMMAND (*)
QCMD    LDA     ICRD+1          ;?x: PROMPT CHARACTER, ? IF NONE (*)
        CMP     #CR
        BEQ     QCMD1
        STA     PROMPT
        RTS
QCMD1   LDA     #'?'
        STA     PROMPT
        RTS
ECMD    LDX     #$FF            ;E: EXIT THROUGH LINK (*)
        TXS
        JMP     JLINK
;
;RCMD   R: resequence by 5, at most 1999 lines
RCMD    JSR     COUNT
        LDA     ELNUM           ;2000 LINES OR MORE? (*)
        CMP     #$20
        BPL     CTLT3
        JSR     TOPTXT
        LDA     #$00
        STA     ELNUM
        STA     ELNUM+1
        LDA     #$05
        STA     ECNT
RCMD1   LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BEQ     RCMD2
        JSR     ADDNUM
        LDA     ELNUM
        STA     (TXTPNT),Y
        INY
        LDA     ELNUM+1
        STA     (TXTPNT),Y
        JSR     NXTLIN
        JMP     RCMD1
RCMD2   RTS
;
;ADDNUM ELNUM = ELNUM + ECNT, BCD
ADDNUM  SED
        CLC
        LDA     ELNUM+1
        ADC     ECNT
        STA     ELNUM+1
        BCC     ADDN1
        LDA     ELNUM
        ADC     #$00
        STA     ELNUM
ADDN1   CLD
        RTS
;
;FCMD   F xyz: print all lines containing xyz
FCMD    LDA     ICRD+1
        CMP     #BLANK
        BNE     FCMD5
        LDA     #$0D            ;SEARCH STRING ENDS WITH CR (*)
        STA     ECNT
        LDX     #$02
        STX     ELEN
        JSR     FNDCHR
        CPY     #$00
        BEQ     FCMD5
        STY     ELEN2
        JSR     TOPTXT
        LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BEQ     FCMD4
        JSR     FNDSTR
        BEQ     FCMD3
FCMD1   JSR     NXTLIN
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BEQ     FCMD4
        JSR     FNDSTR
        BNE     FCMD1
        JSR     LINBEG
FCMD2   JSR     PRTLN
        JMP     FCMD1
FCMD3   JSR     TOPTXT
        JMP     FCMD2
FCMD4   LDX     #MET-EMSGS
        JMP     FCMD6
FCMD5   LDX     #MBADC-EMSGS
FCMD6   JMP     EMSG
;
;SCMD   S: print OT, EOT and the number of lines (decimal)
SCMD    LDA     OT+1
        JSR     OUTHEX
        LDA     OT
        JSR     OUTHEX
        JSR     OUTSP
        LDA     EOT+1
        JSR     OUTHEX
        LDA     EOT
        JSR     OUTHEX
        JSR     OUTSP
        JSR     COUNT
        LDA     ELNUM
        JSR     OUTHEX
        LDA     ELNUM+1
        JSR     OUTHEX
        JMP     NEWLN
;
;--------------------------------------------------------------
; LINENT a line starting with a number: insert, replace or
; (number only) delete the line
;--------------------------------------------------------------
LINENT  JSR     FIXNUM          ;MAKE IT 4 DIGITS (*)
        LDA     #$04
        STA     ECNT
        JSR     CHKNUM          ;CHECK AND PACK THE NUMBER (*)
        CMP     #$00
        BNE     LINE5
        JSR     TOPTXT
        LDA     ETXT            ;EMPTY FILE? (*)
        BEQ     LINE2
LINE1   JSR     CMPLIN
        BEQ     COUN4           ;SAME NUMBER: REPLACE (*)
        BCS     COUN3           ;HIGHER: GO ON (*)
        LDA     ELEN
        CMP     #$05
        BEQ     LINE5
        SEC
        SBC     #$02
        STA     EDIST
        LDY     #$00
        LDA     (TXTPNT),Y
        STA     ETMP
        LDA     #$0F            ;$0F MARKS THE PLACE (*)
        STA     (TXTPNT),Y
        LDA     EOT
        STA     EPNT
        LDA     EOT+1
        STA     EPNT+1
        JSR     MOVUP           ;OPEN A GAP (*)
        LDA     ETMP
        STA     (EPNT),Y
        JSR     PUTLIN
        JMP     COUN9
LINE2   INC     ETXT
        LDA     ELEN
        CMP     #$05
        BEQ     COUN2
LINE3   JSR     PUTLIN
        INY
        LDA     #$1F
        STA     (TXTPNT),Y
        JSR     NXTLIN
LINE4   LDA     TXTPNT
        STA     EOT
        LDA     TXTPNT+1
        STA     EOT+1
LINE5   RTS
;
;COUNT  count the lines into ELNUM, EOT = the $1F
COUNT   LDA     #$00
        STA     ELNUM
        STA     ELNUM+1
        JSR     TOPTXT
        LDA     #$01
        STA     ECNT
COUN1   LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BEQ     LINE4
        JSR     ADDNUM
        JSR     NXTLIN
        JMP     COUN1
COUN2   DEC     ETXT
        RTS
COUN3   JSR     NXTLIN
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BNE     LINE1
        LDA     ELEN
        CMP     #$05
        BEQ     LINE5
        JMP     LINE3
COUN4   JSR     LINLEN
        LDA     ELEN
        CMP     #$05
        BEQ     COUN7
        DEY
        STY     EDIST
        LDA     ELEN
        SEC
        SBC     #$04
        STA     ELEN2
        SBC     EDIST
        BCS     COUN8
        SEC
        LDA     EDIST
        SBC     ELEN2
        STA     EDIST
        CLC
        LDA     ELEN2
        ADC     TXTPNT
        STA     EPNT
        LDA     TXTPNT+1
        BCC     COUN5
        ADC     #$00
COUN5   STA     EPNT+1
        JSR     MOVDN
        JSR     PUTLIN
COUN6   LDA     EPNT
        STA     EOT
        LDA     EPNT+1
        STA     EOT+1
        RTS
COUN7   INY
        STY     EDIST
        LDA     TXTPNT
        STA     EPNT
        LDA     TXTPNT+1
        STA     EPNT+1
        JSR     MOVDN
        JMP     COUN6
COUN8   STA     EDIST
        LDY     #$02
        LDA     #$0F
        STA     (TXTPNT),Y
        LDA     EOT
        STA     EPNT
        LDA     EOT+1
        STA     EPNT+1
        JSR     MOVUP
        JSR     PUTLIN
COUN9   CLC
        LDA     EDIST
        ADC     EOT
        STA     EOT
        BCC     COUN10
        INC     EOT+1
COUN10  RTS
;
;PCMD   P A: print all, P n: print from line n
PCMD    JSR     TOPTXT
        LDX     #$02
        LDA     ICRD,X
        CMP     #'A'
        BEQ     PCMD3
        CMP     #'0'
        BMI     BADCM2
        CMP     #'9'+1
        BPL     BADCM2
        LDA     #ICRD+2
        STA     EPNT
        JSR     FIXN1
        LDA     #$06
        STA     ECNT
        LDX     #$02
        JSR     CHKN1
        CMP     #$00
        BNE     COUN10
PCMD1   LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BEQ     PCMD4
        JSR     CMPLIN
        BEQ     PCMD3
        BCC     PCMD3
        JSR     NXTLIN
        JMP     PCMD1
PCMD2   JSR     PRTLN
        JSR     NXTLIN
PCMD3   LDY     #$00
        LDA     (TXTPNT),Y
        CMP     #EOTCH
        BNE     PCMD2
PCMD4   LDX     #MET-EMSGS
        JMP     EMSG
BADCM2  LDX     #MBADC-EMSGS
        JSR     EMSG
        RTS
;
;--------------------------------------------------------------
; GETLIN read a line into ICRD (also the paper tape INSRC):
; DC1 and reader on, skip leading NUL, blank and LF; DEL is
; ignored, CTRL-X restarts, _ or BS deletes; at most 71
; characters; ends with CR, ELEN = length; DC3, reader off
;--------------------------------------------------------------
GETLIN  LDA     #$07            ;PB5 LOW: READER ON (*)
        STA     SBD
        LDA     #$11            ;DC1 (*)
        JSR     OUTCHR
GETL1   LDX     #$00
GETL2   JSR     INCHR
        CMP     #$00
        BEQ     GETL2
        CMP     #BLANK
        BEQ     GETL2
        CMP     #$0A
        BEQ     GETL2
        BNE     GETL6
GETL3   STA     ICRD,X
        INX
        CPX     #$44            ;FIX 5: 68 CHARACTERS, ROOM FOR 4 DIGITS
        BNE     GETL5
GETL4   JSR     INCHR
        CMP     #CR
        BNE     GETL4
        BEQ     GETL10
GETL5   JSR     INCHR
GETL6   CMP     #$7F
        BEQ     GETL5
        CMP     #$18            ;CTRL-X: CANCEL LINE (*)
        BNE     GETL7
        JSR     NEWLN
        JMP     GETL1
GETL7   CMP     #$5F            ;_ OR BACKSPACE (*)
        BEQ     GETL8
        CMP     #$08
        BNE     GETL9
GETL8   CPX     #$00
        BEQ     GETL5
        DEX
        BPL     GETL5
GETL9   CMP     #CR
        BNE     GETL3
GETL10  STA     ICRD,X
        INX
        STX     ELEN
        LDA     #$27            ;PB5 HIGH: READER OFF (*)
        STA     SBD
        LDA     #$13            ;DC3 (*)
        JSR     OUTCHR
        JMP     NEWLN
;
;CMPLIN compare line number at TXTPNT with INH/INL:
;Z=1 equal, C=1 and A=1 text line is higher
CMPLIN  SEC
        LDY     #$01
        LDA     (TXTPNT),Y
        SBC     INL
        DEY
        LDA     (TXTPNT),Y
        SBC     INH
        BCC     CMPL1
        BNE     CMPL2
        INY
        LDA     (TXTPNT),Y
        CMP     INL
        BNE     CMPL2
        RTS
CMPL1   LDA     #$01
        SEC
        RTS
CMPL2   CLC
        RTS
;
;PUTLIN store line number and ICRD+4.. at TXTPNT
PUTLIN  LDY     #$00
        LDA     INH
        STA     (TXTPNT),Y
        INY
        LDA     INL
        STA     (TXTPNT),Y
        LDX     #$04
PUTL1   INY
        LDA     ICRD,X
        STA     (TXTPNT),Y
        INX
        CPX     ELEN
        BNE     PUTL1
PUTL2   RTS
;
;PRTLN  print the line at TXTPNT
PRTLN   LDY     #$00
        LDA     (TXTPNT),Y
        JSR     OUTHEX
        INY
        LDA     (TXTPNT),Y
        JSR     OUTHEX
PRTL13  INY
        LDA     (TXTPNT),Y
        CMP     #CR
        BEQ     PRTL14
        JSR     OUTCHR
        JMP     PRTL13
PRTL14  JMP     NEWLN
;
;CHKNUM check ECNT digits in ICRD,X and pack them in INL/INH
CHKNUM  LDX     #$00
CHKN1   LDA     ICRD,X
        CMP     #'9'+1
        BPL     BADNUM
        JSR     PACKCH
        CMP     #$00
        BNE     BADNUM
        INX
        CPX     ECNT
        BNE     CHKN1
        RTS
BADNUM  LDX     #MBADN-EMSGS    ;"BAD NUM." (*)
        JMP     EMSG
;
;EMSG   print message EMSGS+X; $FF ends it, CR ends with CR LF
EMSG1   JSR     OUTCHR
EMSG    LDA     EMSGS,X
        CMP     #CR
        BEQ     PRTL14
        CMP     #$FF
        BEQ     PUTL2
        INX
        BNE     EMSG1
;editor messages
MBADC
EMSGS   .TEXT   "BAD COM"
        .BYTE   $0D
MET     .TEXT   "*ET"
        .BYTE   $0D
MBASE   .TEXT   "BASE="
        .BYTE   $FF
MNORO   .TEXT   "N OR O?"
        .BYTE   $FF
MBADN   .TEXT   "BAD NUM."
        .BYTE   $0D
;
;FNDSTR search ICRD (from ELEN, ELEN2 chars) in the line at
;TXTPNT: A = 0 found
FNDSTR  LDX     ELEN
        LDY     #$00
FNDS1   LDA     (TXTPNT),Y
        CMP     #CR
        BEQ     FNDS2
        CMP     ICRD,X
        BEQ     FNDS3
        JSR     INCPNT
        JMP     FNDSTR
FNDS2   LDA     #$01
        RTS
FNDS3   INX
        INY
        CPY     ELEN2
        BNE     FNDS1
        LDA     #$00
        RTS
;
;FIXNUM make the line number in ICRD (or at EPNT) 4 digits,
;inserting leading zeros
FIXNUM  LDA     #ICRD
        STA     EPNT
FIXN1   LDA     #$00
        STA     EPNT+1
        LDY     #$FF
FIXN2   INY
        LDA     (EPNT),Y
        CMP     #'0'
        BMI     FIXN3
        CMP     #'9'+1
        BMI     FIXN2
FIXN3   CPY     #$04
        BPL     FIXN5
        DEY
        LDA     NZTAB,Y
        STA     ETMP
        LDY     ELEN
        CLC
        ADC     ELEN
        TAX
        STA     ELEN
        DEY
        STY     ELNUM
        DEX
        STX     ELNUM+1
        JSR     SHFTR
        LDY     ETMP
        LDA     #$30
FIXN4   DEY
        STA     (EPNT),Y
        BNE     FIXN4
FIXN5   RTS
NZTAB   .BYTE   $03,$02,$01
SHFTR   LDY     ELNUM           ;SHIFT THE BUFFER RIGHT (*)
        LDA     (EPNT),Y
        LDY     ELNUM+1
        STA     (EPNT),Y
        DEC     ELNUM+1
        DEC     ELNUM
        BPL     SHFTR
        RTS
;
;text pointer routines
TOPTXT  LDA     OT              ;TXTPNT = OT (*)
        STA     TXTPNT
        LDA     OT+1
        STA     TXTPNT+1
        RTS
INCPNT  INC     TXTPNT
        BNE     INCP1
        INC     TXTPNT+1
INCP1   RTS
DECPNT  LDA     TXTPNT
        BNE     DECP1
        DEC     TXTPNT+1
DECP1   DEC     TXTPNT
        RTS
NXTLIN  LDY     #$00            ;TXTPNT PAST THE NEXT CR (*)
NXTL1   LDA     (TXTPNT),Y
        CMP     #CR
        BEQ     NXTL2
        JSR     INCPNT
        JMP     NXTL1
NXTL2   JSR     INCPNT
        RTS
LINBEG  LDY     #$00            ;TXTPNT BACK TO START OF LINE (*)
LINB1   LDA     (TXTPNT),Y
        CMP     #CR
        BEQ     NXTL2
        JSR     DECPNT
        JMP     LINB1
LINLEN  LDY     #$FF            ;Y = OFFSET OF THE CR (*)
LINL1   INY
        LDA     (TXTPNT),Y
        CMP     #CR
        BNE     LINL1
        RTS
FNDCHR  LDY     #$00            ;FIND ECNT IN ICRD,X: Y = COUNT, FF IF CR (*)
FNDC1   LDA     ICRD,X
        CMP     ECNT
        BEQ     USRDEF
        CMP     #CR
        BEQ     FNDC2
        INY
        INX
        JMP     FNDC1
FNDC2   LDY     #$FF
USRDEF  RTS                     ;DEFAULT USER COMMAND (*)
MOVDN   LDY     EDIST           ;CLOSE A GAP: MOVE TEXT DOWN BY EDIST (*)
        LDA     (EPNT),Y
        LDY     #$00
        STA     (EPNT),Y
        CMP     #EOTCH
        BEQ     USRDEF
        INC     EPNT
        BNE     MOVDN
        INC     EPNT+1
        JMP     MOVDN
MOVUP   LDY     #$00            ;OPEN A GAP: MOVE TEXT UP BY EDIST TO THE $0F (*)
        LDA     (EPNT),Y
        LDY     EDIST
        STA     (EPNT),Y
        CMP     #$0F
        BEQ     USRDEF
        LDA     EPNT
        BNE     MOVU1
        DEC     EPNT+1
MOVU1   DEC     EPNT
        JMP     MOVUP
;
;I/O through the vectors, registers are kept
SAVREG  STA     SAVA
        PHP
        PLA
        STA     SAVP
        LDA     SAVA
        STY     SAVY
        STX     SAVX
        RTS
OUTSP   LDA     #BLANK
OUTCHR  JSR     SAVREG
        JSR     JOUTPT
RESREG  LDA     SAVP
        PHA
        PLP
        LDA     SAVA
RESR1   LDY     SAVY
        LDX     SAVX
        RTS
PACKCH  JSR     SAVREG
        JSR     PACK
        JMP     RESR1
INCHR   STY     SAVY
        JSR     JINPUT
        LDY     SAVY
        RTS
OUTHEX  JSR     SAVREG
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     OUTNIB
OUTNIB  AND     #$0F
        CMP     #$0A
        CLC
        BMI     OUTN1
        ADC     #$07
OUTN1   ADC     #$30
        JSR     JOUTPT
        JMP     RESREG
NEWLN   JSR     SAVREG
        JSR     JENDLN
        JMP     RESREG
JINPUT  JMP     (INPUT)
JOUTPT  JMP     (OUTPUT)
JENDLN  JMP     (ENDLIN)
JLINK   JMP     (LINK)
SETVEC  LDX     #$09            ;SET THE DEFAULT VECTORS (*)
SETV1   LDA     VECTAB,X
        STA     INPUT,X
        DEX
        BPL     SETV1
        RTS
VECTAB  .WORD   GETCH           ;INPUT
        .WORD   OUTBRK          ;OUTPUT
        .WORD   CRLF            ;ENDLIN
        .WORD   SAVE+$14        ;LINK
        .WORD   USRDEF          ;USRCMD
;
;OUTBRK output A; if the BREAK key (TTY input low) is down,
;wait for its release and go to COMAND (manual: OUTPUT)
OUTBRK  PHA
        CMP     #$13            ;DC3 ALWAYS (*)
        BEQ     OUTB2
        LDA     SBD
        AND     #$DF
        STA     SBD
        LDA     SAD             ;TTY INPUT LOW = BREAK? (*)
        BMI     OUTB2
OUTB1   LDA     SAD
        BPL     OUTB1
        LDA     #$FF            ;RUBOUT (*)
        JSR     OUTCH
        LDX     #$FF
        TXS
        JSR     CRLF
        JMP     COMAND
OUTB2   PLA
        JMP     OUTCH
;
;FIX: new code (2), was leftover bytes and an unused Hypertape copy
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
        .FILL   $F800-$,$FF     ;FREE
        .END
