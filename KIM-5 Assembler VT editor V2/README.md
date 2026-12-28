# KIM5EDIT2

Full screen editor and assembler for the KIM-1

Write, assemble and run 6502 programs on the KIM-1 itself. KIM5EDIT2 is one program with the full screen editor KIMEDIT and the assembler of KIM-5, the Resident Assembler of MOS Technology (1977). The KIM-5 ROMs are not needed.

## New in version 2

- The listing of `L` shows the real values of names that are defined further on. In version 1 these were `**`.
- `#<NAME` and `#>NAME` can be used before `NAME` is defined. In version 1, `#<` gave error 04 and `#>` could give a wrong value without an error.
![screenshot](KIM-5editorVTv2.jpg) 

## Files

| File | What it is |
|---|---|
| `KIM5EDIT2.BIN` | the program, load at `$5000` |
| `KIM5EDIT2.ASM` | the source: menu, assembler and editor |

## What you need

- A KIM-1, clone or the KIM-1 Simulator, with RAM from `$2000` to `$DFFF`
- A VT100 compatible terminal, 80 x 24, on the TTY interface

## Start

1. Load `KIM5EDIT2.BIN` at `$5000`.
2. In the KIM monitor type `5000` space `G`. The menu appears:

| Key | What it does |
|---|---|
| `E` | edit the text |
| `A` | assemble, show only the lines with errors |
| `L` | assemble with listing and symbol table |
| `Q` | back to the KIM monitor |

The first time, press `E` and then `^N` and `Y` in the editor, to start with an empty text. After `Q`, start again with `5000 G`; your text is still there. The Break key stops the assembler.

## Your first program

Press `E` and type this:

```
; HELLO FOR THE KIM-1
 *=$2000
OUTCH = $1EA0
START LDX #0
LOOP LDA TEXT,X
 BEQ DONE
 STX SAVEX
 JSR OUTCH
 LDX SAVEX
 INX
 BNE LOOP
DONE JMP $1C4F
SAVEX *=*+1
TEXT .BYTE $0D,$0A,'Hello KIM-1',0
```

Press `^Q`, then `A`. It must say `ERRORS = 0000`. Press `Q` and run the program with `2000` space `G`.

To see the code too, press `L` in the menu instead of `A`:

```
LINE # LOC     CODE      LINE

 0001  0200              ; HELLO FOR THE KIM-1
 0002  0200                     *=$2000
 0003  2000              OUTCH  = $1EA0
 0004  2000  A2 00       START  LDX #0
 0005  2002  BD 17 20    LOOP   LDA TEXT,X
 0006  2005  F0 0C              BEQ DONE
 0007  2007  8E 16 20           STX SAVEX
 0008  200A  20 A0 1E           JSR OUTCH
 0009  200D  AE 16 20           LDX SAVEX
 0010  2010  E8                 INX
 0011  2011  D0 EF              BNE LOOP
 0012  2013  4C 4F 1C    DONE   JMP $1C4F
 0013  2016              SAVEX  *=*+1
 0014  2017  0D          TEXT   .BYTE $0D,$0A,'Hello KIM-1',0
 0014  2018  0A
 0014  2019  48 65
 0014  2024  00
 0015  2025                     .END

ERRORS = 0000

SYMBOL TABLE

 OUTCH   1EA0     START   2000     LOOP    2002     TEXT    2017
 DONE    2013     SAVEX   2016

END OF ASSEMBLY
```

`L` assembles the text twice. The first time it prints nothing, so after the header you have to wait a moment; the second time it makes the listing. `**` in the listing of `L` is a name that is not defined anywhere. `A` assembles once and is faster; the code in memory is the same. A long `.BYTE` line shows only its first and last bytes; `.OPT GEN` shows them all.

## The editor

`^A` means Ctrl-A.

| Key | What it does |
|---|---|
| Arrows, or `^E` `^X` `^S` `^D` | up, down, left, right |
| Home, End, or `^A` `^Z` | begin, end of the line |
| PgUp, PgDn, or `^U` `^P` | page up, down |
| `^T` `^Y` | begin, end of the text |
| Backspace, Del | delete before, under the cursor |
| Ins, or `^J` | insert or overwrite: `INS` or `OVR` on the last row |
| `^B`, then move | select; `^B` again stops |
| `^C` `^K` `^V` | copy, cut, paste |
| `^F` `^G` | find, find next |
| `^R` | replace, from the cursor to the end |
| `^W` | save: store the text in the text area at `$9000`, no question |
| `^O` | load a text from another address in memory, replaces the text |
| `^N` | new text |
| `^L` | go to a line, asks for the number; only Return draws the screen again |
| `^Q` | back to the menu, stores the text too |

In a question, Return is ready and `^C` stops.

## The assembler

A line is: `LABEL OPCODE OPERAND ;comment`. Line numbers are not needed.

| Directive | What it does |
|---|---|
| `*=$2000` | start address, `$0200` if there is none |
| `*=*+10` | reserve 10 bytes |
| `NAME=$1234` | give a name a value |
| `.BYTE 1,$0D,'TEXT'` | bytes and strings |
| `.WORD $1234,NAME` | 16 bit values, low byte first |
| `.DBYTE $1234` | 16 bit values, high byte first |
| `.OPT GEN` | list all bytes. Also `NOGEN`, `LIST`, `NOLIST`, `SYM`, `NOSYM`, `ERR`, `NOERR`, `TAB`, `NOTAB` |
| `.END` | end, not required |

- Names have at most 6 characters. `A`, `X`, `Y`, `S` and `P` are reserved.
- Numbers: `$1F` hexadecimal, `31` decimal, `@17` octal, `%101` binary, `#'A` a character.
- Expressions with `+ - * /`, from left to right. `*` is the current address. `<` and `>` take the low or high byte of the whole expression.
- A name that is defined further on can be used alone, `LDA TEXT,X`, or as `LDA #<TEXT` and `LDA #>TEXT`. For all other uses, such as `LDA TEXT+1`, `LDA <TEXT` or `.WORD TEXT`, put the definition first.
- Define page zero names and constants at the top, before you use them. Otherwise the instruction takes 3 bytes instead of 2: `LDA ZP` becomes absolute, and `LDA #NAME` and `LDA (ZP),Y` get a `NOP` (`$EA`) behind them. `LDA #<TEXT` before `TEXT` also gets this `NOP`.
- Lower case is allowed. It counts as upper case, except between quotes and in comments.
- A line has at most 71 characters; what is longer in a comment is not listed.

The line number in an error counts from the begin of the text. To go there, press `E` in the menu, then `^L`, type the number and press Return. The error numbers mean:

| Error | Meaning |
|---|---|
| 02 | label defined twice |
| 03 | unknown or missing opcode |
| 04 | value too large, or overflow |
| 05 | `A` not possible here |
| 06, 11 | name must be defined first |
| 07 | operand missing |
| 08, 10 | label must start with a letter, only letters and digits |
| 09 | label longer than 6 characters |
| 12 | index must be `X` or `Y` |
| 13 | error in the expression |
| 14 | unknown directive |
| 15, 18 | addressing mode not possible |
| 17 | branch too far |
| 19 | indirect address not in page zero |
| 20 | reserved name |
| 21 | address below 0 |
| 22 | `=` missing after `*` |

Names that are used but not defined anywhere do not count as an error. They are shown after `UNDEFINED:`, so look for that too.

## Memory

| Address | What is there |
|---|---|
| `$0200`-`$13FF` | free, if you have RAM there |
| `$2000`-`$4FFF` | free, for programs and texts to load with `^O` |
| `$5000`-`$795F` | KIM5EDIT2: menu, assembler and editor |
| `$7960`-`$87FF` | symbol table, 468 names |
| `$8800`-`$8FFF` | cut and paste buffer |
| `$9000`-`$DFFF` | the text, 20K |
| `$E000` and up | not used |

While assembling, page zero `$43`-`$E2` is in use. Your program may use it when it runs, but it can't put bytes in `$43`-`$FF` or in the stack from `$0180` during assembly. Names for these addresses are no problem. The assembler stops with `NO MEMORY FOR THE PROGRAM` when your program would come in memory that is in use. It looks at the length of the line, so it can stop a few bytes early.

## Save on tape or disk

1. In the editor press `^W`. It shows where the text is, such as `Saved 9000-90C2`. The last byte is a `$00` and belongs to the file.
2. Go to the KIM monitor with `^Q` and `Q`, and save that part of memory as you always do.

To get it back, load it at `$9000`, start with `5000 G` and press `E`.

- Did you type more after `^W`? Press `^W` or `^Q` again before you save the memory. While you edit, the text is not in one piece.
- With a large text, over 10K, the cursor can move to the end after `^W`.
- A text file from a PC, with CR or CR LF, can be used too. Load it at a free address, for example `$2000`, with a `$00` behind it. Then press `^O` in the editor and type `2000`. This also removes the line feeds.

## Tips

- The KIM-1 cannot receive while it sends. Do not type too fast at a low baud rate, and use a delay for each character and line when you paste text.
- A crash of your program can damage the text. Save it on tape or disk before you run something new; `^W` alone is not enough.
- Texts of the old KIM-5 line editor have another format and can't be used.

## Build it yourself

Assemble with [PTASM](https://github.com/HansOtten/ptasm):

```
ptasm -65 -x3 -g1 -s -l "KIM5EDIT2.ASM" "KIM5EDIT2.pap"  "KIM5EDIT2.lst" "KIM5EDIT2.sym"
```

For other memory, change the addresses at the top of `KIM5EDIT2.ASM`: the start of the program, the cut and paste buffer and the text. The symbol table takes the space between the program and the cut and paste buffer.

## Where it comes from

- **KIM-5** is the Resident Assembler/Editor that MOS Technology sold in ROM for the KIM-1 in 1977. The assembler in KIM5EDIT2 is its assembler part, with errors corrected: forward branches take 2 bytes, `*` and `/` work in expressions, `<` and `>` work on the whole expression, `.DBYTE` works, lower case in strings is kept, the listing shows the values of forward references, and `#<` and `#>` work with names that are defined further on. The line editor of KIM-5 is not included.
- **KIMEDIT** is a general full screen editor for KIM-1 programs. It is also available as a separate source, `KIMEDIT.ASM`. There `^W` asks for an address.
