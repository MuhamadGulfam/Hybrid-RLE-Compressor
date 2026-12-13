# Hybrid RLE Text File Compressor (x86 Assembly)

Final project for **CSC321 - Microprocessor and Assembly Language** (COMSATS).

A file compressor written in 32-bit MASM with the Irvine32 library. It reads a text file, compresses it with a hybrid form of Run Length Encoding (RLE), saves a `.rle` file, and can restore the original text from it. After every compression the program decompresses the data in memory and compares it byte by byte with the original, so you can see that nothing was lost.

**Author:** Your Name  
**Reg No:** Your Registration Number

## Features

- Compress any `.txt` file to `<name>.rle`
- Decompress a `.rle` file to `<name>_restored.txt`
- 4-byte `RLE1` signature check, so wrong files are rejected
- Automatic round-trip verification (PASSED / FAILED)
- Built-in test suite with 5 cases
- Statistics: original size, compressed size, space saved, ratio and grade
- Character frequency table
- Session summary on exit
- Error messages for missing files, empty files, bad headers and save problems

## How it works

Plain RLE stores every run as (byte, count). That makes short runs bigger, so this project uses a hybrid version:

| Part | Size | Meaning |
|---|---|---|
| Header | 4 bytes | The text `RLE1` |
| Packet | 3 bytes | `0FFh`, the byte, the count (used for runs of 3 or more, count up to 255) |
| Literal | 1 byte | A normal byte copied as it is (runs of 1 or 2) |

- A byte equal to `0FFh` is always written as a packet, so it can never be confused with the marker.
- Example: `AAAAABBBCC` (10 bytes) becomes `RLE1` + `FF 41 05` + `FF 42 03` + `43 43` = 12 bytes.

## Screenshots

### Main menu
![Main menu](screenshots/01-main-menu.png)

### 5-case test suite
All five cases pass the round-trip check.

![Test suite](screenshots/02-test-suite.png)

### Compressing a file (Option 1)
![Compress file](screenshots/03-compress-file.png)

### Statistics and grade (Option 4)
![Statistics](screenshots/04-statistics.png)

### Decompressing a file (Option 3)
![Decompress file](screenshots/05-decompress-file.png)

### Session summary (Option 6)
![Session summary](screenshots/06-session-summary.png)

### Source code
![Source code, data section](screenshots/07-source-code-data.png)

![Source code, messages](screenshots/08-source-code-messages.png)

## Test results

| Case | Input | Original | Compressed | Verification |
|---|---|---|---|---|
| 1. Normal mixed | AAAAABBBCC | 10 | 12 | PASSED |
| 2. High repetition | 20 times A | 20 | 7 | PASSED |
| 3. No repeat | ABCDE | 5 | 9 | PASSED |
| 4. Single character | A | 1 | 5 | PASSED |
| 5. Equal runs | AAAABBBBCCCCDDDD | 16 | 16 | PASSED |

Small inputs grow a little because every compressed file carries the fixed 4-byte header. RLE only saves space when the data has long repeated runs.

**Sample file run** (`sample/File.txt`):

| Original | Compressed | Space saved | Ratio | Grade |
|---|---|---|---|---|
| 37 bytes | 25 bytes | 32.43% | 1.48 : 1 | FAIR |

## How to build and run

You need Visual Studio with MASM and the Irvine32 library set up for 32-bit (x86) projects, the same way as in the lab manual.

1. Create an empty C++ project in Visual Studio and set the platform to **x86**.
2. Enable **MASM** in Build Customizations.
3. Add `project1.asm` to the Source Files.
4. Make sure the Irvine32 include path and `Irvine32.lib` are set in the project settings.
5. Build and run (Ctrl + F5).

Put the text file you want to compress in the same folder as the program, or type its full path when the program asks.

## Using the program

| Option | What it does |
|---|---|
| 1 | Load a `.txt` file, compress it, save `<name>.rle`, show a preview and verify |
| 2 | Run the 5 built-in test cases |
| 3 | Load a `.rle` file and save `<name>_restored.txt` |
| 4 | Show compression statistics and grade |
| 5 | Show character frequency |
| 6 | Show session summary and exit |

## Project structure

```
CSC321-Hybrid-RLE-Compressor/
  project1.asm        source code
  README.md           this file
  screenshots/        program screenshots
  sample/             File.txt, File.rle, File_restored.txt
```

## Concepts used

- Irvine32 library: console input and output, file open, read, write and close, `Str_copy`
- Procedures with `PROC`, `USES`, `INVOKE`
- `.IF / .ELSEIF / .ELSE` directives
- Arrays and indexed addressing (`freqTable[eax * 4]`)
- Loops, `rep movsb`, `rep stosb`
- Conditional jumps (signed and unsigned)
- `mul` and `div` for percentages with two decimals

Written by hand: `CompressRLE`, `DecompressRLE`, `VerifyBuffers`, the file name builder, the statistics and frequency code, and the preview.

## Limitations

- Only the first 50,000 bytes of a file are processed (a warning is shown)
- A run is limited to 255 bytes per packet
- Ordinary text has few long runs, so it compresses only a little
- No checksum inside the compressed file
=======
# 100 Real-Life Projects Before Degree Ends

**Progress:** `0 / 100` shipped  
**Builder:** Muhammad Gulfam

## What Counts as a "Real-Life Project"
- Solves an actual problem for myself, classmates/clubs, local businesses/community, or a real workflow (not just a tutorial clone).
- Shipped and usable with proof, a demo, a link, or a tangible artifact.
- Scoped across **micro-builds** (1–3 days), **standard builds** (1–2 weeks), and **flagship builds** (3–6 weeks). 

## Project Tracks
1. Campus & Student Life
2. Local Business & Community
3. Personal Productivity & Money
4. Core Field / Technical Depth
5. Open-Source & Micro-Tools

## Proof-of-Ship Format (Every Project)
- **Problem & Who It's For:**
- **What You Built & Stack/Tools Used:**
- **Proof / Link / Demo:**
- **One Lesson Learned:**
>>>>>>> 016b1d21b9fb40ab4623b973ce4afa294917f831
