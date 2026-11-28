;
; traffic-light-simulator.asm
;
; Created: 11/24/2026 11:16:30
; Author : Mike Collison, Lance Vixler, and Sahar Holmes
; Desc   : Two lanes of traffic; red, yellow, and green lights; independent crosswalk signals.
; ----------------------------------------------------------------------

.equ var_timer_seconds = 0x0100                   ; Address of variable timer_seconds
.equ timestamp_green1 = 0                         ; First set of green lights 
.equ timestamp_yellow1 = 10                       ; Swaps to yellow
.equ timestamp_red1 = 12                          ; Swaps to red
.equ timestamp_green2 = 13                        ; Second set of green lights
.equ timestamp_yellow2 = 23                       ; Swaps to yellow
.equ timestamp_red2 = 25                          ; Swaps to red
.equ timestamp_reset = 26                         ; Timer resets after this number of seconds

; Pins
; ----------------------------------------------------------------------
;
; Green Light Set 1           =         PC0, PB3
; Yellow Light Set 1          =         PC1, PB4
; Red Light Set 1             =         PC2, PB6
; Green Light Set 2           =         PC3, PB1
; Yellow Light Set 2          =         PC4, PB0
; Red Light Set 2             =         PC5, PB2
;
; Left Button                 =         PD2
; Left Crosswalk Red Light    =         PD5
; Left Crosswalk Orange Light =         PD4
;
; Right Button                =         PD3
; Right Crosswalk Red Light   =         PD6
; Right Crosswalk Orange Light=         PD7
;
; ----------------------------------------------------------------------

; Vector Table
; ----------------------------------------------------------------------
.org 0x0000                                       ; Reset vector
          jmp       main
.org INT0addr                                     ; Left crosswalk button
          jmp       btn_left 
.org INT1addr                                     ; Right crosswalk button
          jmp       btn_right
.org OC1Aaddr                                     ; Timer/Counter1 Compare Match A
          jmp       t1_ctc_isr                    
.org INT_VECTORS_SIZE                             ; End vector table
; ----------------------------------------------------------------------

main:
          ; Setup stack pointer
          ldi       r16,high(RAMEND)              ; Set high word of stack pointer to ram end
          out       SPH,r16
          ldi       r16,low(RAMEND)               ; Set low word of stack pointer to ram end
          out       SPL,r16

          call      input_setup                   ; Setup crosswalk buttons
          call      output_setup                  ; Setup output ports for traffic lights
          call      timer1_setup                  ; Enable timer1 in ctc mode

          clr       r16                           ; Set r16=0
          sts       var_timer_seconds,r16         ; Init var_timer_seconds to 0
          sei                                     ; Enable global interrupts
end_main:
          rjmp      end_main

; ----------------------------------------------------------------------
input_setup:
          cbi       DDRB,DDB4                     ; Make left crosswalk btn input
          sbi       PORTB,PD4                     ; Pull-up
 
          cbi       DDRB,DDB3                     ; Make right crosswalk btn input
          sbi       PORTB,PD3                     ; Pull-up

          sbi       EIMSK,INT0                    ; Left crosswalk btn interrupt
          sbi       EIMSK,INT1                    ; Right crosswalk btn interrupt

          ldi       r16,0b11                      ; INT0 rising edge trigger
          ori       r16,(1<<ISC11)                ; INT1 falling edge trigger
          sts       EICRA,r16
          ret

; ----------------------------------------------------------------------
output_setup:
          sbi       DDRC,DDC2                     ; Make PC2 output
          cbi       PORTC,PC2 

          sbi       DDRC,DDC1                     ; Make PC1 output
          cbi       PORTC,PC1

          sbi       DDRC,DDC0                     ; Make PC0 output
          cbi       PORTC,PC0
          ret

; ----------------------------------------------------------------------
timer1_setup:
          ; Start counter at zero
          clr       r16
          sts       TCNT1H,r16
          sts       TCNT1L,r16
          
          ; Count up to match value
          ldi       r16,HIGH(62499)               ; Value needed for one second
          sts       OCR1AH,r16
          ldi       r16,low(62499)
          sts       OCR1AL,r16

          clr       r16                           ; Set to ctc mode
          sts       TCCR1A,r16

          ldi       r16,(1<<WGM12)|(1<<CS12)      ; Set ctc mode with clk/256
          sts       TCCR1B,r16                    ; Clock is started
          
          ldi       r16,(1<<OCIE1A)
          sts       TIMSK1,r16                    ; Enable CTC interrupts

          ret                                     ; Return for timer1_setup

; ----------------------------------------------------------------------
update_timer:
          in        r16,SREG                      ; Save flags since they are altered below
          push      r16                           ; Push flags to stack

          lds       r16,var_timer_seconds         ; Load current value of timer to r16
          inc       r16                           ; r16++
          cpi       r16,timestamp_reset           ; Compare r16 with timer length
          brlo      update_timer_skip_reset       ; Skip if var_timer_seconds < timestamp_reset
          clr       r16                           ; Set r16 = 0
update_timer_skip_reset:        
          sts       var_timer_seconds,r16         ; Store new value of var_timer_seconds to SRAM

          pop       r16                           ; Pop old flags stored on stack
          out       SREG,r16                      ; Restore flags
          ret

; ----------------------------------------------------------------------
btn_left:
          reti                                    ; Left crosswalk button

; ----------------------------------------------------------------------
btn_right:
          reti                                    ; Right crosswalk button

; ----------------------------------------------------------------------
update_lights:
          in        r16,SREG                      ; Save flags since they are altered below
          push      r16                           ; Push flags to stack

update_lights_green1:
          
update_lights_yellow1:

update_lights_red1:

update_lights_green2:

update_lights_yellow2:

update_lights_red2:

          ; Makes lights blink, simply for testing
          sbi       PINC,PC2
          sbi       PINC,PC1
          sbi       PINC,PC0

          pop       r16                           ; Pop old flags stored on stack
          out       SREG,r16                      ; Restore flags
          ret

; ----------------------------------------------------------------------
t1_ctc_isr:                                       ; Occurs every one second
          push      r16                           ; Save r16 on stack (used inside functions below)
          call      update_timer                  
          call      update_lights
          pop       r16                           ; Restore r16
          reti                                    