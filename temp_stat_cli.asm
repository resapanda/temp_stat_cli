TITLE Intern Error Corrector     (Proj6_baninh.asm)

; Author: Haruka Banin
; Last Modified: 06/07/2025
; OSU email address: baninh@oregonstate.edu
; Course number/section:   CS271 Section 400
; Project Number: Project 6                Due Date: 06/08/2025
; Description: Read a delimited file, parse the temps in file, and print out a reversed version.

INCLUDE Irvine32.inc

; macros

; ---------------------------------------------------------------------------------
; Name: mGetString
;
; Macro that prints a prompt, and gets user input 
;
; Preconditions:
;
; Receives:
; promptOffset = prompt address
;
; returns:
; userInput stored at userInputOffset
; userInputLen = len of user input
; 
; ---------------------------------------------------------------------------------
mGetString MACRO promptOffset, userInputOffset, userInputLen
	PUSH	EDX
	PUSH	ECX

; write prompt to console
	mDisplayString	promptOffset

; read string from user and store it in userInput
	MOV		EDX, userInputOffset
	MOV		ECX, MAX_INPUT_LEN
	CALL	ReadString 
	MOV		userInputLen, EAX
	CALL	CrlF

	POP		ECX
	POP		EDX
ENDM


; ---------------------------------------------------------------------------------
; Name: mDisplayString
;
; Macro that prints a string to console
;
; Preconditions:
;
; Receives:
; stringOffset = string address
;
; returns:
; ---------------------------------------------------------------------------------
mDisplayString MACRO stringOffset
	PUSH	EDX

	MOV		EDX, stringOffset
	CALL	WriteString

	POP		EDX
ENDM


; ---------------------------------------------------------------------------------
; Name: mDisplayChar
;
; Macro that prints an ASCII-formatted character
;
; Preconditions:
;
; Receives:
; char = immediate, constant, or register
;
; returns:
; ---------------------------------------------------------------------------------
mDisplayChar MACRO char
	PUSH	EAX

	MOV		AL, char
	CALL	WriteChar

	POP		EAX
ENDM

; constants
TEMPS_PER_DAY = 24
DELIMITER = ','
MAX_INPUT_LEN = 100

.data
explanation		BYTE "Welcome to the intern error-corrector! I'll read a ','-delimited file storing a series of "
				BYTE "temperature values. The file must be ASCII-formatted. I'll then reverse the ordering and "
				BYTE "provide the corrected temperature ordering as a printout!",0
prompt			BYTE "Enter the name of the file to be read: ",0
userInput		BYTE MAX_INPUT_LEN DUP(0)		
userInputLen	DWORD ?
; fileBuffer has TEMPS_PER_DAY temps w/ each temp being up to 4 characters long (e.g. '-100') with a single character delimiter
fileBuffer		BYTE 5 * TEMPS_PER_DAY + 1 DUP(?)
fileBufferLen	DWORD LENGTHOF fileBuffer
fileOpenErr		BYTE "Error trying to open file: ",0
tempArray		SDWORD TEMPS_PER_DAY DUP(?)
tempArrayLast	DWORD TEMPS_PER_DAY * SIZEOF SDWORD - SIZEOF SDWORD
outputHeading	BYTE "Here's the corrected temperature order!",0
goodbye			BYTE "Hope that helps resolve the issue, goodbye!",0

.code
main PROC
; print explanation
	mDisplayString OFFSET explanation
	CALL	CrlF

; get input file name from user
	mGetString OFFSET prompt, OFFSET userInput, userInputLen
	
; open input file provided by user
	MOV		EDX, OFFSET userInput
	CALL	OpenInputFile
	CMP		EAX, INVALID_HANDLE_VALUE
	JE		_fileOpenError

; read from file into fileBuffer
	MOV		EDX, OFFSET fileBuffer ; points to buffer
	MOV		ECX, fileBufferLen ; max bytes to read
	CALL	ReadFromFile ; read the file

; close file
	CALL CloseFile
		
; parse fileBuffer into tempArray
	PUSH OFFSET fileBuffer
	PUSH OFFSET tempArray
	CALL parseTempsFromString

; print reverse of temps array
	mDisplayString OFFSET outputHeading
	CALL CrlF
	PUSH OFFSET tempArray
	PUSH tempArrayLast
	CALL writeTempsReverse
	CALL CrlF
	CALL CrlF

; print goodbye
	mDisplayString OFFSET goodbye
	CALL CrlF
	JMP _end

; prints file
_fileOpenError:
	mDisplayString OFFSET fileOpenErr
	
_end:
	Invoke ExitProcess,0	; exit to operating system
main ENDP


; ---------------------------------------------------------------------------------
; Name: parseTempsFromString
;
; parse temps from fileBuffer into tempArray
;
; Preconditions:
;	[EBP+36] = OFFSET fileBuffer
;	[EBP+32]  = OFFSET tempArray
; Postconditions: 
; Receives: fileBuffer reference
; Returns: tempArray reference
; ---------------------------------------------------------------------------------
parseTempsFromString PROC USES ESI EDI EBX EDX EAX ECX
	PUSH	EBP
	MOV		EBP, ESP

; ESI - fileBuffer ref, EDI - tempArray ref, ECX - how many temps we'll be parsing from the file
	MOV		ESI, [EBP + 36]
	MOV		EDI, [EBP + 32]
	MOV		ECX, TEMPS_PER_DAY
	CLD

_loopParse:
; EAX - holds current char, EDX - accumulator, EBX - keeps track of sign. Reset all registers
	MOV		EAX, 0
	MOV		EDX, 0
	MOV		EBX, 1

; parse character
_parseChar:
	LODSB
	CMP		AL, DELIMITER
	JE		_finishParsingNum
	CMP		AL, '-'
	JE		_parseMinus

; parses the next digit in string - convert ascii char to number and do EDX *= 10 + that number
_parseDigit:
	SUB		AL, 48	; convert ascii char to number by subtracting by 48
	PUSH	EAX		; store parsed number temporarily while we multiply EDX by 10
	PUSH	EBX		; store +/- sign temporarily - use EBX to store 10 so we can multiply by 10
	MOV		EBX, 10
	MOV		EAX, EDX
	MUL		EBX
	MOV		EDX, EAX
	POP		EBX
	POP		EAX
	ADD		EDX, EAX
	JMP		_parseChar

; parses minus - sets EBX to -1
_parseMinus:
	MOV		EBX, -1
	JMP		_parseChar

; invert final parsed number if it is negative
_finishParsingNum:
	CMP		EBX, -1
	JE		_negateNum
	JMP		_storeParsedNum
	
; negates fully parsed num
_negateNum:
	NEG		EDX

; stores fully parsed num and loops
_storeParsedNum:
	MOV		EAX, EDX
	STOSD
	LOOP	_loopParse
	
	POP		EBP
	RET		32
parseTempsFromString ENDP


; ---------------------------------------------------------------------------------
; Name: writeTempsReverse
;
; Prints temperatures in tempArray in reverse order to console
;
; Preconditions:
;	[EBP+36]  = OFFSET tempArray
;	[EBP+32]  = tempArrayLast
; Postconditions: prints reversed tempArray to console
; Receives: tempArray reference, tempArrayLast val
; Returns:
; ---------------------------------------------------------------------------------
writeTempsReverse PROC USES ESI EDI EDX EAX ECX EBX
	PUSH	EBP
	MOV		EBP, ESP
	
; ESI - tempArray, start at end of temp array by adding tempArrayLast to address
	MOV		ESI, [EBP + 36]
	ADD		ESI, [EBP + 32]
	MOV		ECX, TEMPS_PER_DAY
	STD

; print a number each iteration
_loopArr:
	LODSD

; display sign based on num
	CMP		EAX, 0
	JGE		_printPlus
	CMP		EAX, 0
	JL		_printMinus
_printPlus:
	mDisplayChar '+'
	JMP		_printSignEnd
_printMinus:
	mDisplayChar '-'
	NEG		EAX ; '-' has been printed - treat number as positive when dividing
_printSignEnd:

; use stack to print largest digit first - push remainder to stack each time and keep track in EDI
	MOV		EDI, 0
_divideNum:
	MOV		EDX, 0
	MOV		EBX, 10
	DIV		EBX
	PUSH	EDX  ; push remainder to stack
	INC		EDI  ; keep track of how many times we've pushed remainders to stack
	CMP		EAX, 0  ; keep dividing by 10 until we get 0
	JE		_printDigits
	JMP		_divideNum

; print all digits by popping EDI times off of the stack to reverse digits. Convert number to ascii and 
; display char using macro. 
_printDigits:
	POP		EAX
	ADD		EAX, 48  ; get digit back into ascii form
	mDisplayChar AL
	DEC		EDI
	CMP		EDI, 0
	JNE		_printDigits
	
; done printing temp - print delimiter and loop
	mDisplayChar DELIMITER
	LOOP	_loopArr
	
	POP		EBP
	RET		32
writeTempsReverse ENDP

END main