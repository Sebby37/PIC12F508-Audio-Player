; MCU Config
processor 12f508
radix dec
include "p12f508.inc"
__CONFIG _OSC_IntRC & _WDT_OFF & _CP_OFF & _MCLRE_OFF

; Variables
SAMPLE_NEXT  equ 0x7
SAMPLE_FULL  equ 0x8
SAMPLE       equ 0x9
COUNTER_LOW  equ 0xA
COUNTER_HIGH equ 0xB
CONST_ONE    equ 0xC  ; This literally exists entirely because there's no increment or add literal instructions
                      ; ALSO WHY DID I SET THIS TO REG 0x1, THATS TMR0 THAT COULD HAVE BEEN BREAKING STUFF!!!!!

; Pins
SDA     equ GP0  ; Connect to EEPROM SDA. Is pin 0 so I can rotate it into carry for a 2 cycle pin read
SCL     equ GP1  ; Connect to EEPROM SCL
Speaker equ GP2  ; Connect to speaker (amplifier)
Button  equ GP3  ; Connect to button which is tied to gnd. Wake-up on change button, on input-only pin
AmpSW   equ GP4  ; Connect to amplifier shutdown pin. Shutdown control (active low, so pull down for shutdown)
DbgLED  equ GP5  ; Connect to an LED, used as a debug test pin to test when its on/off

; General Constants
PWM_TRIS equ B'00001001' ; TRIS values for the PWM cycling (SDA is input)
CMD_TRIS equ B'00001000' ; TRIS values for sending commands to the EEPROM (SDA is output)
ME_OPTIONS equ B'00000000' ; OPTION values (all 0, but I'm not gonna clrf in case I wanna change anything)

; Macros
pwm_cycle macro
    ; 3-cycle PWM handler
    decf    SAMPLE,f
    btfsc   STATUS,Z
        bcf GPIO,Speaker
endm

eeprom_pulse_scl macro
    bsf     GPIO,SCL
    bcf     GPIO,SCL
endm

eeprom_read_bit macro
    ; My magnum opus, a 2-cycle SDA read
    rrf     GPIO,w          ; Get SDA into the Carry bit (store result in W so we don't mess GPIO up)
    rlf     SAMPLE_NEXT,f   ; Rotate the Carry bit (SDA) into the next sample
endm

eeprom_control_r macro
    bsf     GPIO,SDA ; 1
    eeprom_pulse_scl
    bcf     GPIO,SDA ; 0
    eeprom_pulse_scl
    bsf     GPIO,SDA ; 1
    eeprom_pulse_scl
    bcf     GPIO,SDA ; 0
    eeprom_pulse_scl
    nop
    
    eeprom_pulse_scl ; 0
    nop
    eeprom_pulse_scl ; 0
    nop
    eeprom_pulse_scl ; 0
    
    bsf     GPIO,SDA ; 1
    eeprom_pulse_scl
endm

eeprom_control_w macro
    bsf     GPIO,SDA ; 1
    eeprom_pulse_scl
    bcf     GPIO,SDA ; 0
    eeprom_pulse_scl
    bsf     GPIO,SDA ; 1
    eeprom_pulse_scl
    bcf     GPIO,SDA ; 0
    eeprom_pulse_scl
    nop
    
    eeprom_pulse_scl ; 0
    nop
    eeprom_pulse_scl ; 0
    nop
    eeprom_pulse_scl ; 0
    nop
    
    eeprom_pulse_scl ; 0
endm

eeprom_send_00000000 macro
    bcf     GPIO,SDA
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
    nop
    eeprom_pulse_scl
endm

eeprom_wait_ack macro
    movlw   PWM_TRIS
    tris    GPIO
    bsf     GPIO,SCL  ; We don't actually check to make sure it's a valid Ack, because I can't be bothered lmao
    movlw   CMD_TRIS  ; I cheat by just giving it an extra cycle and hoping for an Ack
    bcf     GPIO,SCL
    tris    GPIO    
endm

;
; ====== SETUP ====== ;
;

; First 256 instruction space used for setup/setdown, as call/ret works here
    org 0x000

; Variable setup
movwf   OSCCAL       ; Store the calibration value (comes in w on startup)
clrf    SAMPLE_NEXT
clrf    SAMPLE_FULL
clrf    SAMPLE
clrf    COUNTER_LOW
;movlw   0x80
;movwf   COUNTER_HIGH ; Set COUNTER_HIGH to 0x80 so it overflows after counting 0x7F times
movlw   0x01
movwf   CONST_ONE

; Setting the counter such that it overflows the moment we reach the end of the sample
movlw	0x00;0x13
movwf   COUNTER_LOW
movlw   0x9d;0xc7;0xce;0x4e
movwf   COUNTER_HIGH

movlw   ME_OPTIONS   ; Configure options
option

movlw   CMD_TRIS
tris    GPIO         ; Set the TRIS configuration
bsf	GPIO,DbgLED  ; Turn on Debug LED


; Start bit
bsf     GPIO,SDA  ; Set SDA high while SCL low
bsf     GPIO,SCL  ; Set SCL high
bcf     GPIO,SDA  ; Set SDA low while SDA high, indicating start bit
bcf     GPIO,SCL  ; Set SCL low, start bit complete!

; Send write control word and set the eeprom's address to 0000_0000
eeprom_control_w
eeprom_wait_ack
eeprom_send_00000000
eeprom_wait_ack
eeprom_send_00000000
eeprom_wait_ack

; Send another start bit
bsf     GPIO,SDA  ; Set both SDA and SCL high
bsf     GPIO,SCL
bcf     GPIO,SDA  ; Set SDA low while SCL is high
bcf     GPIO,SCL  ; Set SCL low now, we gots a start bit!

; Send read control word
eeprom_control_r
eeprom_wait_ack

; Setup GPIO pins to be ready for The Loop(TM)
movlw   PWM_TRIS
tris    GPIO
bcf     GPIO,SCL  ; Make sure SCL is set low
bsf     GPIO,Speaker  ; Speaker must start high
bsf     GPIO,AmpSW    ; Disable shutdown on amplifier (as late as possible to minimize current draw)
goto    PWM_LOOP  ; It begins...

;
; ====== SHUTDOWN SEQUENCE ====== ;
;

; PWM is done, we done enumerating! Cleanup time
SETDOWN:

bcf     GPIO,AmpSW  ; Enable shutdown on amplifier (as early as possible to minimize current draw)

; First need to pulse in the "last" (well I guess first) bit so I can NAck and stop the transmission
; This is because an Ack is sent on the final bit, so we need to pretend like we still want another bit
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl
nop
eeprom_pulse_scl ; NAck pulse

; Now send the stop bit
movlw   CMD_TRIS  ; Set SDA as an outpit
tris    GPIO
bcf     GPIO,SDA  ; Set SDA low before pulse
bsf     GPIO,SCL  ; Set SCL high
bsf     GPIO,SDA  ; Set SDA high during SCL high, initiating a stop condition

; Wait for the button to be unpressed (low, because internal pullups set it high)
WAIT_BUTTON_UNPRESS:
    btfss   GPIO,Button
    goto    WAIT_BUTTON_UNPRESS

; Sleep time, congrats 12f508 because we done!
bcf	GPIO,DbgLED  ; Turn off Debug LED
sleep

;
; ====== The Loop(TM) ====== ;
;

; Last 256 instruction space used for the unrolled loop
    org 0x100
PWM_LOOP:

; Cycle 1 - Pulse bit 7
pwm_cycle
eeprom_pulse_scl
; Cycle 2 - Read bit 7
pwm_cycle
eeprom_read_bit
; Cycle 3 - Pulse bit 6
pwm_cycle
eeprom_pulse_scl
; Cycle 4 - Read bit 6
pwm_cycle
eeprom_read_bit
; Cycle 5 - Pulse bit 5
pwm_cycle
eeprom_pulse_scl
; Cycle 6 - Read bit 5
pwm_cycle
eeprom_read_bit
; Cycle 7 - Pulse bit 4
pwm_cycle
eeprom_pulse_scl
; Cycle 8 - Read bit 4
pwm_cycle
eeprom_read_bit
; Cycle 9 - Pulse bit 3
pwm_cycle
eeprom_pulse_scl
; Cycle 10 - Read bit 3
pwm_cycle
eeprom_read_bit
; Cycle 11 - Pulse bit 2
pwm_cycle
eeprom_pulse_scl
; Cycle 12 - Read bit 2
pwm_cycle
eeprom_read_bit
; Cycle 13
pwm_cycle
nop
nop
; Cycle 14 - Swap SAMPLE_FULL nibbles, increment it
pwm_cycle
swapf   SAMPLE_FULL,f
incf    SAMPLE_FULL,f
; Cycle 15 - Load SAMPLE_FULL into W, &=0x0F to get lower nibble
pwm_cycle
movf    SAMPLE_FULL,w
andlw   0x0F
; Cycle 16 - Set speaker high, move W into SAMPLE (DONE LAST)
pwm_cycle
bsf     GPIO,Speaker
movwf   SAMPLE
; -- Sample 1 done, sample 2 time --
; Cycle 17 - Pulse bit 1
pwm_cycle
eeprom_pulse_scl
; Cycle 18 - Read bit 1
pwm_cycle
eeprom_read_bit
; Cycle 19 - Pulse bit 0
pwm_cycle
eeprom_pulse_scl
; Cycle 20 - Read bit 0
pwm_cycle
eeprom_read_bit
; Cycle 21 - Begin ACK: Set SDA as output and load into TRIS
pwm_cycle
movlw   CMD_TRIS
tris    GPIO
; Cycle 22 - Pull SDA low, NOP (not much to do here otherwise)
pwm_cycle
bcf     GPIO,SDA
nop
; Cycle 23 - Pulse SCL
pwm_cycle
eeprom_pulse_scl
; Cycle 24 - End ACK: Set SDA as input and load into TRIS
pwm_cycle
movlw   PWM_TRIS
tris    GPIO
; Cycle 25
pwm_cycle
nop
nop
; Cycle 26
pwm_cycle
nop
nop
; Cycle 27
pwm_cycle
nop
nop
; Cycle 28
pwm_cycle
nop
nop
; Cycle 29
pwm_cycle
nop
nop
; Cycle 30 - Load SAMPLE_NEXT into W, move into SAMPLE_FULL
pwm_cycle
movf    SAMPLE_NEXT,w
movwf   SAMPLE_FULL
; Cycle 31 - W&=0x0F to get lower nibble, increment by 1 with the entire constant variable!
pwm_cycle
andlw   0x0F
addwf   CONST_ONE,w  ; Ahahaha, workarounds for the win! Who needs addlw/incw instructions?????
; Cycle 32 - Set Speaker high, move W into SAMPLE (DONE LAST AGAIN)
pwm_cycle
bsf     GPIO,Speaker
movwf   SAMPLE

; ===== SAMPLE 2 DONE, RESTART LOOP ===== ;
; This saddens me, since its a bit of code that I sadly cannot cram into the PWM loop
incfsz  COUNTER_LOW,f  ; Increment low counter
    goto PWM_LOOP
incfsz  COUNTER_HIGH,f ; Increment high counter on low overflow
    goto PWM_LOOP
goto SETDOWN  ; We done if high counter overflows

    end