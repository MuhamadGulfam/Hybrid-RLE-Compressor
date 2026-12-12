TITLE CSC321 Final Project - Hybrid RLE Text File Compressor
; Course  : CSC321 Microprocessor and Assembly Language
; Project : Hybrid RLE compression of .txt files
; Name    :
; Reg No  :
;
; How the compressed file is stored:
;   - the file starts with the 4 bytes "RLE1" so we can check it later
;   - a run of 3 or more same bytes is stored as 3 bytes: 0FFh, byte, count
;   - a byte equal to 0FFh is always stored as a packet, so it can never be
;     mixed up with the marker
;   - runs of 1 or 2 bytes are copied as they are

INCLUDE Irvine32.inc

BUFFER_SIZE   = 50000
COMP_BUF_SIZE = BUFFER_SIZE * 2 + 16    ; worst case plus the 4 byte header
MARKER_BYTE   = 0FFh

.data
    ; file names (260 = windows MAX_PATH)
    inFilename      BYTE 260 DUP(0)
    outFilename     BYTE 260 DUP(0)
    fileHandle      HANDLE ?
    rleExt          BYTE ".rle", 0
    restoredExt     BYTE "_restored.txt", 0

    ; the three buffers
    inputBuffer     BYTE BUFFER_SIZE DUP(0)
    compBuffer      BYTE COMP_BUF_SIZE DUP(0)
    decompBuffer    BYTE BUFFER_SIZE DUP(0)

    ; sizes of the current run of the program
    origSize        DWORD 0
    compSize        DWORD 0
    rleReadSize     DWORD 0         ; bytes of compressed data to decompress
    decompSize      DWORD 0
    lastSavedScaled DWORD 0         ; saved percent * 100 (50 = 0.50%)
    freqTable       DWORD 256 DUP(0)

    ; totals for the session summary
    sessRuns        DWORD 0
    sessOrigTotal   DWORD 0
    sessCompTotal   DWORD 0

    ; test cases for the test suite
    tc1             BYTE "AAAAABBBCC", 0
    tc2             BYTE "AAAAAAAAAAAAAAAAAAAA", 0
    tc3             BYTE "ABCDE", 0
    tc4             BYTE "A", 0
    tc5             BYTE "AAAABBBBCCCCDDDD", 0

    ; menu and messages
    menuText        BYTE "==================================================", 13, 10
                    BYTE "       HYBRID RLE COMPRESSION ENGINE       ", 13, 10
                    BYTE "==================================================", 13, 10
                    BYTE "  1. Load & Compress Any .TXT File", 13, 10
                    BYTE "  2. Run 5-Case Automated Test Suite", 13, 10
                    BYTE "  3. Decompress Any .RLE File", 13, 10
                    BYTE "  4. Display Compression Statistics & Grade", 13, 10
                    BYTE "  5. Display Character Frequency", 13, 10
                    BYTE "  6. Exit & Show Session Summary", 13, 10
                    BYTE "--------------------------------------------------", 13, 10
                    BYTE "Enter your choice (1-6): ", 0

    askTxtMsg       BYTE 13, 10, "Enter .txt filename or full path: ", 0
    askRleMsg       BYTE 13, 10, "Enter .rle filename or full path: ", 0
    errFileMsg      BYTE "[Error] File not found, unreadable, or empty!", 13, 10, 0
    errSaveMsg      BYTE "[Error] Could not write output file (check path or permissions)!", 13, 10, 0
    errHeaderMsg    BYTE "[Error] Invalid file! Missing 'RLE1' compressed signature.", 13, 10, 0
    errNoDataMsg    BYTE "[Warning] Please compress a .txt file first (Option 1 or 2).", 13, 10, 0
    warnTruncMsg    BYTE "[Warning] File reached 50,000-byte limit; only first 50 KB loaded.", 13, 10, 0

    compOkMsg1      BYTE 13, 10, "[Success] Compressed file saved as: ", 0
    previewMsg      BYTE "Compressed Data Preview: ", 0
    decompOkMsg1    BYTE 13, 10, "[Success] Restored file saved as  : ", 0
    decompInfoMsg   BYTE "[Info] Decompressed ", 0
    decompBytesMsg  BYTE " bytes cleanly from disk.", 13, 10, 0
    verifyOkMsg     BYTE "[Verification] PASSED: Round-trip data matches byte-for-byte!", 13, 10, 0
    verifyFailMsg   BYTE "[Verification] FAILED: Data mismatch found!", 13, 10, 0

    ; test suite labels
    suiteHdr        BYTE 13, 10, "--- 5-CASE AUTOMATED TEST SUITE (HYBRID RLE) ---", 13, 10, 0
    tcLbl1          BYTE "Case 1 (Normal Mixed)    : ", 0
    tcLbl2          BYTE "Case 2 (High Repetition) : ", 0
    tcLbl3          BYTE "Case 3 (No Repeat/Worst) : ", 0
    tcLbl4          BYTE "Case 4 (Single Char)     : ", 0
    tcLbl5          BYTE "Case 5 (Equal Runs)      : ", 0
    tcArrow         BYTE " bytes -> ", 0
    tcEnd           BYTE " bytes | ", 0

    ; statistics labels
    statHdr         BYTE 13, 10, "----------- COMPRESSION STATISTICS -----------", 13, 10, 0
    lblOrig         BYTE "Original Size     : ", 0
    lblComp         BYTE " bytes", 13, 10, "Compressed Size   : ", 0
    lblSaved        BYTE " bytes (includes 4-byte RLE1 header)", 13, 10, "Space Saved       : ", 0
    lblNoSave       BYTE "0.00% (No reduction)", 13, 10, 0
    lblRatio        BYTE "Compression Ratio : ", 0
    lblRatioEnd     BYTE " : 1", 13, 10, 0
    lblGrade        BYTE "Efficiency Grade  : ", 0
    grdExc          BYTE "EXCELLENT (>= 75.00%)", 13, 10, 0
    grdGood         BYTE "GOOD (>= 50.00%)", 13, 10, 0
    grdFair         BYTE "FAIR (>= 25.00%)", 13, 10, 0
    grdPoor         BYTE "POOR (> 0.00%)", 13, 10, 0
    grdNone         BYTE "NONE (0.00% saved)", 13, 10, 0

    ; frequency and session summary labels
    freqHdr         BYTE 13, 10, "----------- CHARACTER FREQUENCY --------------", 13, 10, 0
    lblNull         BYTE "[NULL]  : ", 0
    lblTab          BYTE "[TAB]   : ", 0
    lblEnter        BYTE "[ENTER] : ", 0
    lblSpace        BYTE "[SPACE] : ", 0
    lblOther        BYTE "[OTHER] : ", 0
    lblSep          BYTE "       : ", 0

    sessHdr         BYTE 13, 10, "================ SESSION SUMMARY ================", 13, 10, 0
    lblSessRuns     BYTE "Total Compressions Run : ", 0
    lblSessOrig     BYTE "Total Input Processed  : ", 0
    lblSessComp     BYTE " bytes", 13, 10, "Total Compressed Out   : ", 0
    lblSessEnd      BYTE " bytes", 13, 10, "=================================================", 13, 10, 0

.code
;---------------------------------------------------------
main PROC
MenuLoop:
    call Clrscr
    mov edx, OFFSET menuText
    call WriteString
    call ReadInt                    ; choice comes back in eax

    .IF eax == 1
        call CompressOption
    .ELSEIF eax == 2
        call RunAutoTestSuite
    .ELSEIF eax == 3
        call DecompressOption
    .ELSEIF eax == 4
        call StatsOption
    .ELSEIF eax == 5
        call FreqOption
    .ELSEIF eax == 6
        call PrintSessionSummary
        exit
    .ELSE
        jmp MenuLoop                ; wrong number, show the menu again
    .ENDIF

    call Crlf
    call WaitMsg
    jmp MenuLoop
main ENDP

;---------------------------------------------------------
; Option 1: read a .txt file, compress it, save <name>.rle
; and check that decompressing gives the same data back
;---------------------------------------------------------
CompressOption PROC
    mov edx, OFFSET askTxtMsg
    call WriteString
    mov edx, OFFSET inFilename
    mov ecx, SIZEOF inFilename - 1
    call ReadString

    mov edx, OFFSET inFilename
    call OpenInputFile
    .IF eax == INVALID_HANDLE_VALUE
        mov edx, OFFSET errFileMsg
        call WriteString
        ret
    .ENDIF
    mov fileHandle, eax
    call ClearAll                   ; old data is cleared only after the new file opened

    mov edx, OFFSET inputBuffer     ; eax still has the file handle for ReadFromFile
    mov ecx, BUFFER_SIZE
    call ReadFromFile
    jc CompReadFailed               ; carry flag = read error
    mov origSize, eax

    mov eax, fileHandle
    call CloseFile

    .IF origSize == 0
        mov edx, OFFSET errFileMsg
        call WriteString
        ret
    .ENDIF

    .IF origSize >= BUFFER_SIZE     ; buffer is full, file may be bigger
        mov edx, OFFSET warnTruncMsg
        call WriteString
    .ENDIF

    call CompressRLE
    call UpdateSessionStats

    call BuildRleFilename
    mov edx, OFFSET outFilename
    mov esi, OFFSET compBuffer
    mov ecx, compSize
    call SaveToFile
    .IF eax == 0
        mov edx, OFFSET errSaveMsg
        call WriteString
        ret
    .ENDIF

    mov edx, OFFSET compOkMsg1
    call WriteString
    mov edx, OFFSET outFilename
    call WriteString
    call Crlf
    call ShowPreview

    ; decompress what we just made and compare with the original
    mov eax, compSize
    mov rleReadSize, eax
    call DecompressRLE
    call VerifyBuffers
    ret

CompReadFailed:
    mov eax, fileHandle
    call CloseFile
    mov edx, OFFSET errFileMsg
    call WriteString
    ret
CompressOption ENDP

;---------------------------------------------------------
; Option 3: read a .rle file and save <name>_restored.txt
; (uses rleReadSize so the stats of option 1 are not lost)
;---------------------------------------------------------
DecompressOption PROC
    mov decompSize, 0
    mov rleReadSize, 0

    mov edx, OFFSET askRleMsg
    call WriteString
    mov edx, OFFSET inFilename
    mov ecx, SIZEOF inFilename - 1
    call ReadString

    mov edx, OFFSET inFilename
    call OpenInputFile
    .IF eax == INVALID_HANDLE_VALUE
        mov edx, OFFSET errFileMsg
        call WriteString
        ret
    .ENDIF
    mov fileHandle, eax

    mov edi, OFFSET compBuffer      ; clear the old compressed data first
    mov ecx, COMP_BUF_SIZE
    call ClearBuffer

    mov edx, OFFSET compBuffer      ; eax still has the file handle for ReadFromFile
    mov ecx, COMP_BUF_SIZE
    call ReadFromFile
    jc DecompReadFailed
    mov rleReadSize, eax

    mov eax, fileHandle
    call CloseFile

    ; check the 4 byte signature "RLE1"
    .IF rleReadSize < 4
        jmp DecompBadHeader
    .ENDIF
    cmp BYTE PTR compBuffer[0], 'R'
    jne DecompBadHeader
    cmp BYTE PTR compBuffer[1], 'L'
    jne DecompBadHeader
    cmp BYTE PTR compBuffer[2], 'E'
    jne DecompBadHeader
    cmp BYTE PTR compBuffer[3], '1'
    jne DecompBadHeader

    call DecompressRLE

    call BuildRestoredFilename
    mov edx, OFFSET outFilename
    mov esi, OFFSET decompBuffer
    mov ecx, decompSize
    call SaveToFile
    .IF eax == 0
        mov edx, OFFSET errSaveMsg
        call WriteString
        ret
    .ENDIF

    mov edx, OFFSET decompOkMsg1
    call WriteString
    mov edx, OFFSET outFilename
    call WriteString
    call Crlf

    mov edx, OFFSET decompInfoMsg
    call WriteString
    mov eax, decompSize
    call WriteDec
    mov edx, OFFSET decompBytesMsg
    call WriteString
    ret

DecompReadFailed:
    mov eax, fileHandle
    call CloseFile
    mov edx, OFFSET errFileMsg
    call WriteString
    ret

DecompBadHeader:
    mov edx, OFFSET errHeaderMsg
    call WriteString
    ret
DecompressOption ENDP

;---------------------------------------------------------
; Option 4 and 5 just check that some file was compressed
;---------------------------------------------------------
StatsOption PROC
    .IF origSize == 0
        mov edx, OFFSET errNoDataMsg
        call WriteString
        ret
    .ENDIF
    call DisplayStatistics
    ret
StatsOption ENDP

FreqOption PROC
    .IF origSize == 0
        mov edx, OFFSET errNoDataMsg
        call WriteString
        ret
    .ENDIF
    call DisplayFrequency
    ret
FreqOption ENDP

;---------------------------------------------------------
; CompressRLE  (written by hand)
; Input : inputBuffer, origSize
; Output: compBuffer, compSize
; esi = read position, edi = write position
; ecx = bytes left to read, ebx = bytes written so far
; edx = length of the run we are looking at (max 255)
;---------------------------------------------------------
CompressRLE PROC
    mov esi, OFFSET inputBuffer
    mov edi, OFFSET compBuffer
    mov ecx, origSize
    cmp ecx, 0
    je EmptyComp

    ; write the signature "RLE1"
    mov BYTE PTR [edi], 'R'
    mov BYTE PTR [edi + 1], 'L'
    mov BYTE PTR [edi + 2], 'E'
    mov BYTE PTR [edi + 3], '1'
    add edi, 4
    mov ebx, 4

OuterC:
    mov al, [esi]                   ; current byte
    mov edx, 1                      ; run length so far
InnerC:
    cmp edx, ecx                    ; no more bytes in the input
    je DecideWrite
    cmp edx, 255                    ; count must fit in one byte
    je DecideWrite
    cmp al, [esi + edx]             ; is the next byte the same?
    jne DecideWrite
    inc edx
    jmp InnerC

DecideWrite:
    cmp al, MARKER_BYTE             ; 0FFh must always be a packet
    je WritePacket
    cmp edx, 3                      ; runs of 3 or more are a packet
    jae WritePacket

    mov [edi], al                   ; short run: copy only one byte
    inc edi
    inc ebx
    inc esi
    dec ecx
    jnz OuterC
    jmp DoneComp

WritePacket:
    mov BYTE PTR [edi], MARKER_BYTE
    mov [edi + 1], al
    mov [edi + 2], dl
    add edi, 3
    add ebx, 3
    add esi, edx                    ; skip the whole run
    sub ecx, edx
    jnz OuterC

DoneComp:
    mov compSize, ebx
    ret

EmptyComp:
    mov compSize, 0
    ret
CompressRLE ENDP

;---------------------------------------------------------
; DecompressRLE  (written by hand)
; Input : compBuffer, rleReadSize
; Output: decompBuffer, decompSize
; esi = read position, edi = write position
; ebx = compressed bytes left, edx = bytes written
;---------------------------------------------------------
DecompressRLE PROC
    mov esi, OFFSET compBuffer
    add esi, 4                      ; skip the header
    mov edi, OFFSET decompBuffer
    mov ebx, rleReadSize
    sub ebx, 4
    mov edx, 0
    cmp ebx, 0
    jle DoneDecomp

OuterD:
    mov al, [esi]
    cmp al, MARKER_BYTE
    je ExpandRun

    cmp edx, BUFFER_SIZE            ; do not go past the buffer
    jae DoneDecomp
    mov [edi], al                   ; normal byte, copy it
    inc edi
    inc edx
    inc esi
    dec ebx
    jg OuterD
    jmp DoneDecomp

ExpandRun:
    cmp ebx, 3                      ; a packet needs 3 bytes
    jb DoneDecomp
    mov al, [esi + 1]               ; the byte
    movzx ecx, BYTE PTR [esi + 2]   ; how many times
    cmp ecx, 0
    je NextPacket

ExpandLoop:
    cmp edx, BUFFER_SIZE
    jae DoneDecomp
    mov [edi], al
    inc edi
    inc edx
    loop ExpandLoop

NextPacket:
    add esi, 3
    sub ebx, 3
    jg OuterD

DoneDecomp:
    mov decompSize, edx
    ret
DecompressRLE ENDP

;---------------------------------------------------------
; VerifyBuffers  (written by hand)
; compares inputBuffer with decompBuffer byte by byte
;---------------------------------------------------------
VerifyBuffers PROC
    mov eax, origSize
    cmp eax, decompSize             ; sizes must be equal first
    jne BadMatch

    mov esi, OFFSET inputBuffer
    mov edi, OFFSET decompBuffer
    mov ecx, origSize

CheckLoop:
    mov al, [esi]
    cmp al, [edi]
    jne BadMatch
    inc esi
    inc edi
    loop CheckLoop

    mov edx, OFFSET verifyOkMsg
    call WriteString
    ret

BadMatch:
    mov edx, OFFSET verifyFailMsg
    call WriteString
    ret
VerifyBuffers ENDP

;---------------------------------------------------------
; DisplayStatistics
; space saved is printed with 2 decimals, so it is kept as
; percent * 100 (example: 7500 means 75.00%)
;---------------------------------------------------------
DisplayStatistics PROC
    mov lastSavedScaled, 0
    mov edx, OFFSET statHdr
    call WriteString

    mov edx, OFFSET lblOrig
    call WriteString
    mov eax, origSize
    call WriteDec

    mov edx, OFFSET lblComp
    call WriteString
    mov eax, compSize
    call WriteDec

    mov edx, OFFSET lblSaved
    call WriteString

    cmp compSize, 0
    je DoneStats

    mov eax, origSize
    cmp eax, compSize
    jbe NoSave                      ; file did not get smaller

    sub eax, compSize               ; bytes saved
    mov ebx, 10000
    mul ebx
    div origSize                    ; eax = saved * 10000 / original
    mov lastSavedScaled, eax

    call PrintDec2
    mov al, '%'
    call WriteChar
    call Crlf
    jmp DoRatio

NoSave:
    mov edx, OFFSET lblNoSave
    call WriteString

DoRatio:
    mov edx, OFFSET lblRatio
    call WriteString
    mov eax, origSize
    mov ebx, 100
    mul ebx
    div compSize                    ; ratio * 100
    call PrintDec2
    mov edx, OFFSET lblRatioEnd
    call WriteString

    mov edx, OFFSET lblGrade
    call WriteString
    mov eax, lastSavedScaled
    .IF eax >= 7500
        mov edx, OFFSET grdExc
    .ELSEIF eax >= 5000
        mov edx, OFFSET grdGood
    .ELSEIF eax >= 2500
        mov edx, OFFSET grdFair
    .ELSEIF eax >= 1
        mov edx, OFFSET grdPoor
    .ELSE
        mov edx, OFFSET grdNone
    .ENDIF
    call WriteString

DoneStats:
    ret
DisplayStatistics ENDP

;---------------------------------------------------------
; DisplayFrequency
; freqTable has one counter for each of the 256 byte values
;---------------------------------------------------------
DisplayFrequency PROC
    mov edi, OFFSET freqTable       ; set all counters to zero
    mov ecx, SIZEOF freqTable
    call ClearBuffer

    mov esi, OFFSET inputBuffer     ; count every byte of the file
    mov ecx, origSize
TallyFreq:
    movzx eax, BYTE PTR [esi]
    inc freqTable[eax * 4]
    inc esi
    loop TallyFreq

    mov edx, OFFSET freqHdr
    call WriteString

    mov ebx, 0                      ; ebx = byte value 0 to 255
ShowFreq:
    mov eax, freqTable[ebx * 4]
    cmp eax, 0
    je NextChar                     ; this byte never came
    cmp bl, 13
    je NextChar                     ; skip CR, only LF is shown as [ENTER]

    call PrintCharLabel
    mov eax, freqTable[ebx * 4]
    call WriteDec
    call Crlf

NextChar:
    inc ebx
    cmp ebx, 256
    jl ShowFreq
    ret
DisplayFrequency ENDP

;---------------------------------------------------------
; PrintCharLabel
; prints the name of the byte in bl (or the character itself)
;---------------------------------------------------------
PrintCharLabel PROC
    .IF bl == 0
        mov edx, OFFSET lblNull
    .ELSEIF bl == 9
        mov edx, OFFSET lblTab
    .ELSEIF bl == 10
        mov edx, OFFSET lblEnter
    .ELSEIF bl == 32
        mov edx, OFFSET lblSpace
    .ELSEIF bl < 32 || bl >= 127
        mov edx, OFFSET lblOther
    .ELSE
        mov al, bl                  ; normal character, print it
        call WriteChar
        mov edx, OFFSET lblSep
    .ENDIF
    call WriteString
    ret
PrintCharLabel ENDP

;---------------------------------------------------------
; File name helpers
; FindBaseEnd copies inFilename to outFilename (Str_copy from
; the library) and then looks for the last dot. A dot before
; the last slash belongs to a folder name, so it is ignored.
; Returns edi = place where the new extension should start.
;---------------------------------------------------------
FindBaseEnd PROC
    INVOKE Str_copy, ADDR inFilename, ADDR outFilename

    mov edi, OFFSET outFilename
    mov ebx, 0                      ; ebx = address of last dot, 0 if none
ScanLoop:
    mov al, [edi]
    cmp al, 0
    je ScanDone
    cmp al, '\'
    je SawSlash
    cmp al, '/'
    je SawSlash
    cmp al, '.'
    jne ScanNext
    mov ebx, edi                    ; remember this dot
    jmp ScanNext
SawSlash:
    mov ebx, 0                      ; dot was inside a folder name
ScanNext:
    inc edi
    jmp ScanLoop

ScanDone:
    .IF ebx != 0
        mov edi, ebx                ; cut the name at the last dot
    .ENDIF
    ret
FindBaseEnd ENDP

BuildRleFilename PROC
    call FindBaseEnd
    INVOKE Str_copy, OFFSET rleExt, edi
    ret
BuildRleFilename ENDP

BuildRestoredFilename PROC
    call FindBaseEnd
    INVOKE Str_copy, OFFSET restoredExt, edi
    ret
BuildRestoredFilename ENDP

;---------------------------------------------------------
; Test suite. Each case is copied to inputBuffer, compressed,
; decompressed and then verified.
;---------------------------------------------------------
RunAutoTestSuite PROC
    mov edx, OFFSET suiteHdr
    call WriteString

    mov edx, OFFSET tcLbl1
    mov esi, OFFSET tc1
    mov ecx, LENGTHOF tc1 - 1       ; minus 1 for the zero at the end
    call ExecuteSingleTest

    mov edx, OFFSET tcLbl2
    mov esi, OFFSET tc2
    mov ecx, LENGTHOF tc2 - 1
    call ExecuteSingleTest

    mov edx, OFFSET tcLbl3
    mov esi, OFFSET tc3
    mov ecx, LENGTHOF tc3 - 1
    call ExecuteSingleTest

    mov edx, OFFSET tcLbl4
    mov esi, OFFSET tc4
    mov ecx, LENGTHOF tc4 - 1
    call ExecuteSingleTest

    mov edx, OFFSET tcLbl5
    mov esi, OFFSET tc5
    mov ecx, LENGTHOF tc5 - 1
    call ExecuteSingleTest
    ret
RunAutoTestSuite ENDP

; edx = label text, esi = test string, ecx = its length
ExecuteSingleTest PROC
    call WriteString                ; print the case label
    call ClearAll

    mov origSize, ecx
    mov edi, OFFSET inputBuffer
    cld
    rep movsb                       ; copy test string to inputBuffer

    call CompressRLE
    call UpdateSessionStats
    mov eax, compSize
    mov rleReadSize, eax
    call DecompressRLE

    mov eax, origSize
    call WriteDec
    mov edx, OFFSET tcArrow
    call WriteString
    mov eax, compSize
    call WriteDec
    mov edx, OFFSET tcEnd
    call WriteString
    call VerifyBuffers
    ret
ExecuteSingleTest ENDP

;---------------------------------------------------------
; Session totals
;---------------------------------------------------------
UpdateSessionStats PROC
    inc sessRuns
    mov eax, origSize
    add sessOrigTotal, eax
    mov eax, compSize
    add sessCompTotal, eax
    ret
UpdateSessionStats ENDP

PrintSessionSummary PROC
    mov edx, OFFSET sessHdr
    call WriteString

    mov edx, OFFSET lblSessRuns
    call WriteString
    mov eax, sessRuns
    call WriteDec
    call Crlf

    mov edx, OFFSET lblSessOrig
    call WriteString
    mov eax, sessOrigTotal
    call WriteDec

    mov edx, OFFSET lblSessComp
    call WriteString
    mov eax, sessCompTotal
    call WriteDec

    mov edx, OFFSET lblSessEnd
    call WriteString
    ret
PrintSessionSummary ENDP

;---------------------------------------------------------
; ClearBuffer: edi = start address, ecx = number of bytes
; fills the memory with zero
;---------------------------------------------------------
ClearBuffer PROC USES eax ecx edi
    cld
    mov al, 0
    rep stosb
    ret
ClearBuffer ENDP

; resets the sizes and clears the input and output buffers
ClearAll PROC USES ecx edi
    mov origSize, 0
    mov compSize, 0
    mov rleReadSize, 0
    mov decompSize, 0

    mov edi, OFFSET inputBuffer
    mov ecx, BUFFER_SIZE
    call ClearBuffer

    mov edi, OFFSET decompBuffer
    mov ecx, BUFFER_SIZE
    call ClearBuffer
    ret
ClearAll ENDP

;---------------------------------------------------------
; PrintDec2  (written by hand)
; eax holds a number multiplied by 100, prints it like 12.34
;---------------------------------------------------------
PrintDec2 PROC
    mov edx, 0
    mov ebx, 100
    div ebx                         ; eax = whole part, edx = two decimals
    call WriteDec
    mov al, '.'
    call WriteChar
    cmp edx, 10
    jae ShowRem
    mov al, '0'                     ; decimals below 10 need a leading zero
    call WriteChar
ShowRem:
    mov eax, edx
    call WriteDec
    ret
PrintDec2 ENDP

;---------------------------------------------------------
; ShowPreview: prints the first 24 bytes of compressed data
; a packet is shown like  Ax5  which means A repeated 5 times
;---------------------------------------------------------
ShowPreview PROC
    mov edx, OFFSET previewMsg
    call WriteString
    mov esi, OFFSET compBuffer
    add esi, 4                      ; skip the header
    mov ecx, compSize
    sub ecx, 4
    cmp ecx, 24
    jbe PrevLoop
    mov ecx, 24
PrevLoop:
    cmp ecx, 0
    jle PrevDone
    mov al, [esi]
    cmp al, MARKER_BYTE
    je PrevPacket

    call PrintSafeChar
    mov al, ' '
    call WriteChar
    inc esi
    dec ecx
    jmp PrevLoop

PrevPacket:
    mov al, [esi + 1]
    call PrintSafeChar
    mov al, 'x'
    call WriteChar
    movzx eax, BYTE PTR [esi + 2]
    call WriteDec
    mov al, ' '
    call WriteChar
    add esi, 3
    sub ecx, 3
    jmp PrevLoop

PrevDone:
    call Crlf
    ret
ShowPreview ENDP

; prints al, but shows a dot for CR, LF, TAB and other control bytes
PrintSafeChar PROC
    .IF al < 32
        mov al, '.'
    .ENDIF
    call WriteChar
    ret
PrintSafeChar ENDP

;---------------------------------------------------------
; SaveToFile
; edx = file name, esi = buffer, ecx = number of bytes
; returns eax = 1 if saved, 0 if the file could not be made
;---------------------------------------------------------
SaveToFile PROC
    push ecx                        ; CreateOutputFile can change ecx
    call CreateOutputFile
    pop ecx
    cmp eax, INVALID_HANDLE_VALUE
    je SaveErr

    mov fileHandle, eax
    mov edx, esi
    call WriteToFile                ; writes ecx bytes from edx

    mov eax, fileHandle
    call CloseFile
    mov eax, 1
    ret

SaveErr:
    mov eax, 0
    ret
SaveToFile ENDP

END main
