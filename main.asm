;
; traffic_light_controller_project_final.asm
;
; Created: 11/24/2026 11:16:30
; Author : Mike Collison, Lance Vixler, and Sahar Holmes
; Desc   : Two lanes of traffic; red, yellow, and green lights; independent crosswalk signals.
; ----------------------------------------------------------------------
;
;
; Pins
;
; ----------------------------------------------------------------------
;
; Green Lights 1                        =         PC0
; Yellow Lights 1                       =         PC1
; Red Lights 1                          =         PC2
; Green Lights 2                        =         PC3
; Yellow Lights 2                       =         PC4
; Red Lights 2                          =         PC5
;
; Left Crosswalk Button                 =         PD2
; Right Crosswalk Button                =         PD3
;
; Left Crosswalk Red Light              =         PD4
; Left Crosswalk Blue Light             =         PD5
;
; Right Crosswalk Red Light             =         PD6
; Right Crosswalk Blue Light            =         PD7
;
; ----------------------------------------------------------------------
;
;
; Variables
;
; ----------------------------------------------------------------------

.equ var_timer_seconds = 0x0100                   ; [int]     Address of variable timer_seconds
.equ var_crosswalk1 = 0x0101                      ; [boolean] Address of variable crosswalk1 (left crosswalk)
.equ var_crosswalk2 = 0x0102                      ; [boolean] Address of variable crosswalk2 (right crosswalk)

                                                  ; Turned on:
.equ timestamp_green1 = 0                         ; Green Lights 1 and Red Lights 2
.equ timestamp_yellow1 = 5                        ; Yellow Lights 1 and Red Lights 2
.equ timestamp_red1 = 7                           ; Red Lights 1 and Red Lights 2
.equ timestamp_green2 = 10                        ; Green Lights 2 and Red Lights 1
.equ timestamp_yellow2 = 15                       ; Yellow Lights 2 and Red Lights 1
.equ timestamp_red2 = 17                          ; Red Lights 2 and Red Lights 1
.equ timestamp_reset = 20                         ; Reset timer

; ----------------------------------------------------------------------


; Vector Table
;
; ----------------------------------------------------------------------

.org 0x0000                                       ; Reset vector
          jmp       main

.org INT0addr                                     ; Left crosswalk button
          jmp       btn_left_isr 

.org INT1addr                                     ; Right crosswalk button
          jmp       btn_right_isr

.org OC1Aaddr                                     ; Timer/Counter1 Compare Match A
          jmp       t1_ctc_isr                    

.org INT_VECTORS_SIZE                             ; End vector table

; ----------------------------------------------------------------------

main:
          ; Setup stack pointer

          ldi       r16, high(RAMEND)             ; Load high word of RAMEND to r16
          out       SPH, r16                      ; Set high word of stack pointer to value in r16
          ldi       r16, low(RAMEND)              ; Load low word of RAMEND to r16
          out       SPL, r16                      ; Set low word of stack pointer to value in r16

          call      input_setup                   ; Setup crosswalk buttons
          call      output_setup                  ; Setup output ports for traffic lights
          call      timer1_setup                  ; Enable timer1 in ctc mode

          clr       r16                           ; Set r16=0
          sts       var_timer_seconds, r16        ; Init var_timer_seconds to 0
          sts       var_crosswalk1, r16           ; Init var_crosswalk1 to 0
          sts       var_crosswalk2, r16           ; Init var_crosswalk2 to 0
          call      update_traffic_lights         ; Set initial state of traffic lights
          sei                                     ; Enable global interrupts

end_main:

          rjmp      end_main                      ; Infinite loop, awaiting interrupts

; ----------------------------------------------------------------------

input_setup:

          ; Left Crosswalk Button

          cbi       DDRD, DDD2                    ; Input
          sbi       PORTD, PD2                    ; Pull-up
 
          ; Right Crosswalk Button

          cbi       DDRD, DDD3                    ; Input
          sbi       PORTD, PD3                    ; Pull-up

          sbi       EIMSK, INT0                   ; Left crosswalk btn interrupt
          sbi       EIMSK, INT1                   ; Right crosswalk btn interrupt

          ldi       r16, 0b11                     ; INT0 rising edge trigger
          ori       r16, (1<<ISC11)               ; INT1 falling edge trigger
          sts       EICRA, r16
          ret                                     ; Return from input setup

; ----------------------------------------------------------------------

output_setup:

          ; Set all light ports to output mode
          ; Green Lights 1

          sbi       DDRC, DDC0
          cbi       PORTC, PC0

          ; Yellow Lights 1

          sbi       DDRC, DDC1
          cbi       PORTC, PC1

          ; Red Lights 1

          sbi       DDRC, DDC2
          cbi       PORTC, PC2

          ; Green Lights 2

          sbi       DDRC, DDC3
          cbi       PORTC, PC3

          ; Yellow Lights 2

          sbi       DDRC, DDC4
          cbi       PORTC, PC4

          ; Red Lights 2

          sbi       DDRC, DDC5
          cbi       PORTC, PC5

          ; Crosswalk1 Red Light

          sbi       DDRD, DDD4
          cbi       PORTD, PD4

          ; Crosswalk1 Blue Light

          sbi       DDRD, DDD5
          cbi       PORTD, PD5

          ; Crosswalk2 Red Light

          sbi       DDRD, DDD6
          cbi       PORTD, PD6

          ; Crosswalk2 Blue Light

          sbi       DDRD, DDD7
          cbi       PORTD, PD7

          ret                                     ; Return from output_setup

; ----------------------------------------------------------------------

timer1_setup:

          ; Start counter at zero

          clr       r16
          sts       TCNT1H, r16
          sts       TCNT1L, r16
          
          ; Count up to match value

          ldi       r16, HIGH(62499)              ; Value needed to set timer to one second
          sts       OCR1AH, r16

          ldi       r16, low(62499)
          sts       OCR1AL, r16

          clr       r16                           ; Set to ctc mode
          sts       TCCR1A, r16

          ldi       r16, (1<<WGM12)|(1<<CS12)     ; Set ctc mode with clk/256
          sts       TCCR1B, r16                   ; Clock is started
          
          ldi       r16, (1<<OCIE1A)
          sts       TIMSK1, r16                   ; Enable CTC interrupts

          ret                                     ; Return from timer1_setup

; ----------------------------------------------------------------------

update_timer_seconds:

          lds       r16, var_timer_seconds        ; Load current value of timer to r16
          inc       r16                           ; r16++
          cpi       r16, timestamp_reset          ; Compare r16 with timer length
          brlo      update_timer_skip_reset       ; Skip next line if var_timer_seconds < timestamp_reset
          clr       r16                           ; Set r16 = 0

update_timer_skip_reset:

          sts       var_timer_seconds, r16        ; Store new value of var_timer_seconds to SRAM
          ret                                     ; Return from update_timer_seconds

; ----------------------------------------------------------------------

check_crosswalk1:

          lds       r16, var_crosswalk1           ; Load value of var_crosswalk1 to r16
          tst       r16                           ; Check whether r16 is 0 (0 = false, not 0 = true)
          breq      check_crosswalk1_ret          ; Return if button has not been pressed

          cbi       PORTD, PD4                    ; Red light off

          cbi       PORTD, PD5                    ; Reset blue light
          sbi       PIND, PD5                     ; Blue light on

check_crosswalk1_ret:

          clr       r16                           ; Set r16=0
          sts       var_crosswalk1, r16           ; Set var_crosswalk1=0 (false)                      
          ret                                     ; Return from check_crosswalk1

; ----------------------------------------------------------------------

check_crosswalk2:

          lds       r16, var_crosswalk2           ; Load value of var_crosswalk2 to r16
          tst       r16                           ; Check whether r16 is 0 (0 = false, not 0 = true)
          breq      check_crosswalk2_ret          ; Return if button has not been pressed

          cbi       PORTD, PD6                    ; Red light off

          cbi       PORTD, PD7                    ; Reset blue light
          sbi       PIND, PD7                     ; Blue light on

check_crosswalk2_ret:

          clr       r16                           ; Set r16=0
          sts       var_crosswalk2, r16           ; Set var_crosswalk2=0 (false)                      
          ret                                     ; Return from check_crosswalk2

; ----------------------------------------------------------------------

reset_crosswalks:

          ; crosswalk1

          cbi       PORTD, PD4                    ; Reset red light
          sbi       PIND, PD4                     ; Red light on
          cbi       PORTD, PD5                    ; Blue light off

          ; crosswalk2

          cbi       PORTD, PD6                    ; Reset red light
          sbi       PIND, PD6                     ; Red light on
          cbi       PORTD, PD7                    ; Blue light off

          ret                                     ; Return from reset_crosswalks

; ----------------------------------------------------------------------

clear_traffic_lights:

          ; Turns all lights off

          cbi       PORTC, PC0
          cbi       PORTC, PC1
          cbi       PORTC, PC2
          cbi       PORTC, PC3
          cbi       PORTC, PC4
          cbi       PORTC, PC5
          cbi       PORTB, PB0
          cbi       PORTB, PB1
          cbi       PORTB, PB2
          cbi       PORTB, PB3
          cbi       PORTB, PB4
          ret                                     ; Return from clear_traffic_lights  

; ----------------------------------------------------------------------

update_traffic_lights:

          lds       r16, var_timer_seconds        ; Get current value of var_timer_seconds

          cpi       r16, timestamp_green1         ; if (timer_seconds == timestamp_green1)
          breq      update_lights_green1          ; Skip to update_lights_green1

          cpi       r16, timestamp_yellow1        ; if (timer_seconds == timestamp_yellow1)
          breq      update_lights_yellow1         ; Skip to update_lights_yellow1

          cpi       r16, timestamp_red1           ; if (timer_seconds == timestamp_red1)
          breq      update_lights_allred          ; Skip to update_lights_allred

          cpi       r16, timestamp_green2         ; if (timer_seconds == timestamp_green2)
          breq      update_lights_green2          ; Skip to update_lights_green2

          cpi       r16, timestamp_yellow2        ; if (timer_seconds == timestamp_yellow2)
          breq      update_lights_yellow2         ; Skip to update_lights_yellow2

          cpi       r16, timestamp_red2           ; if (timer_seconds == timestamp_red2)
          breq      update_lights_allred          ; Skip to update_lights_allred

          rjmp      update_lights_ret             ; else -> skip to return

update_lights_green1:

          call      clear_traffic_lights          ; Turn off all traffic lights
          sbi       PINC, PC0                     ; Turn on green1
          sbi       PINC, PC5                     ; Turn on red2
          call      reset_crosswalks              ; Reset crosswalk lights
          call      check_crosswalk1              ; Set crosswalk 1 to go if button has been pressed
          rjmp      update_lights_ret             ; Skip to return

update_lights_yellow1:

          call      clear_traffic_lights          ; Turn off all traffic lights
          sbi       PINC, PC1                     ; Turn on yellow1
          sbi       PINC, PC5                     ; Turn on red2       
          rjmp      update_lights_ret             ; Skip to return

update_lights_green2:

          call      clear_traffic_lights          ; Turn off all traffic lights
          sbi       PINC, PC3                     ; Turn on green2
          sbi       PINC, PC2                     ; Turn on red1
          call      reset_crosswalks              ; Reset crosswalk lights
          call      check_crosswalk2              ; Set crosswalk 2 to go if button has been pressed
          rjmp      update_lights_ret             ; Skip to return

update_lights_yellow2:

          call      clear_traffic_lights          ; Turn off all traffic lights
          sbi       PINC, PC4                     ; Turn on yellow2
          sbi       PINC, PC2                     ; Turn on red1
          rjmp      update_lights_ret             ; Skip to return

update_lights_allred:

          call      clear_traffic_lights
          sbi       PINC, PC2                     ; Turn on red1
          sbi       PINC, PC5                     ; Turn on red2
          call      reset_crosswalks              ; Reset crosswalk lights
          rjmp      update_lights_ret             ; Skip to return

update_lights_ret:

          ret

; ----------------------------------------------------------------------

t1_ctc_isr:                                       ; Occurs every one second

          push      r16                           ; Save r16 on stack (used inside functions below)
          in        r16, SREG                     ; Save flags since they are altered below
          push      r16                           ; Push flags to stack
          call      update_timer_seconds          ; Updates value of var_timer_seconds        
          call      update_traffic_lights         ; Updates state of lights based on var_timer_seconds
          pop       r16                           ; Pop flags
          out       SREG, r16                     ; Restore flags
          pop       r16                           ; Restore r16
          reti                       

; ----------------------------------------------------------------------

btn_left_isr:

          ldi       r16, 1                        ; Load 1 to r16
          sts       var_crosswalk1, r16           ; var_crosswalk1 = 1 (true)
          reti                                    ; Return from btn_left_isr

; ----------------------------------------------------------------------

btn_right_isr:

          ldi       r16, 1                        ; Load 1 to r16
          sts       var_crosswalk2, r16           ; var_crosswalk2 = 1 (true)
          reti                                    ; Return from btn_right_isr    