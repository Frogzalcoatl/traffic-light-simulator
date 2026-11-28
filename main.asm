;
; traffic-light-simulator.asm
;
; Created: 11/24/2026 11:16:30
; Author : Mike Collison, Lance Vixler, and Sahar Holmes
; Desc   : Two lanes of traffic; red, yellow, and green lights; independent crosswalk signals.
; ----------------------------------------------------------------------

.equ var_timer_seconds = 0x0100                   ; Address of variable timer_seconds
.equ var_left_pressed = 0x0101                    ; Address of variable left_pressed
.equ var_right_pressed = 0x0102                   ; Address of variable right_pressed

.equ timestamp_green1 = 0                         ; ON ->  Green Lights 1   and   Red Lights 2
.equ timestamp_yellow1 = 5                        ; ON -> Yellow Lights 1   and   Red Lights 2
.equ timestamp_red1 = 7                           ; ON ->    Red Lights 1   and   Red Lights 2
.equ timestamp_green2 = 10                        ; ON ->  Green Lights 2   and   Red Lights 1
.equ timestamp_yellow2 = 15                       ; ON -> Yellow Lights 2   and   Red Lights 1
.equ timestamp_red2 = 17                          ; ON ->    Red Lights 2   and   Red Lights 1
.equ timestamp_reset = 20                         ; Reset timer

; Pins
; ----------------------------------------------------------------------
;
; Green Lights 1              =         PC0
; Yellow Lights 1             =         PC1
; Red Lights 1                =         PC2
; Green Lights 2              =         PC3
; Yellow Lights 2             =         PC4
; Red Lights 2                =         PC5
;
; Left Crosswalk Button       =         PD2
; Left Crosswalk Red Light    =         PD5
; Left Crosswalk Orange Light =         PD4
;
; Right Crosswalk Button      =         PD3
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
          call      update_traffic_lights                 ; Set initial state of lights
          sei                                     ; Enable global interrupts
end_main:
          rjmp      end_main                      ; Infinite loop, awaiting interrupts

; ----------------------------------------------------------------------
input_setup:
          ; Left Crosswalk Button
          cbi       DDRB,DDB4                     ; Input
          sbi       PORTB,PD4                     ; Pull-up
 
          ; Right Crosswalk Button
          cbi       DDRB,DDB3                     ; Input
          sbi       PORTB,PD3                     ; Pull-up

          sbi       EIMSK,INT0                    ; Left crosswalk btn interrupt
          sbi       EIMSK,INT1                    ; Right crosswalk btn interrupt

          ldi       r16,0b11                      ; INT0 rising edge trigger
          ori       r16,(1<<ISC11)                ; INT1 falling edge trigger
          sts       EICRA,r16
          ret                                     ; Return from input setup

; ----------------------------------------------------------------------
output_setup:
          ; Set all light ports to output mode
          ; Green Light Set 1
          sbi       DDRC,DDC0
          cbi       PORTC,PC0
          sbi       DDRB,DDB3
          cbi       PORTB,PB3

          ; Yellow Light Set 1
          sbi       DDRC,DDC1
          cbi       PORTC,PC1
          sbi       DDRB,DDB4
          cbi       PORTB,PB4

          ; Red Light Set 1
          sbi       DDRC,DDC2
          cbi       PORTC,PC2

          ; Green Light Set 2
          sbi       DDRC,DDC3
          cbi       PORTC,PC3
          sbi       DDRB,DDB1
          cbi       PORTB,PB1

          ; Yellow Light Set 2
          sbi       DDRC,DDC4
          cbi       PORTC,PC4
          sbi       DDRB,DDB0
          cbi       PORTB,PB0

          ; Red Light Set 2
          sbi       DDRC,DDC5
          cbi       PORTC,PC5
          sbi       DDRB,DDB2
          cbi       PORTB,PB2

          ; Left Crosswalk Red Light
          sbi       DDRD,DDD5
          cbi       PORTD,PD5

          ; Left Crosswalk Orange Light
          sbi       DDRD,DDD4
          cbi       PORTD,PD4

          ; Right Crosswalk Red Light
          sbi       DDRD,DDD6
          cbi       PORTD,PD6

          ; Right Crosswalk Orange Light
          sbi       DDRD,DDD7
          cbi       PORTD,PD7

          ret                                     ; Return from output_setup

; ----------------------------------------------------------------------
timer1_setup:
          ; Start counter at zero
          clr       r16
          sts       TCNT1H,r16
          sts       TCNT1L,r16
          
          ; Count up to match value
          ldi       r16,HIGH(62499)               ; Value needed to set to one second
          sts       OCR1AH,r16
          ldi       r16,low(62499)
          sts       OCR1AL,r16

          clr       r16                           ; Set to ctc mode
          sts       TCCR1A,r16

          ldi       r16,(1<<WGM12)|(1<<CS12)      ; Set ctc mode with clk/256
          sts       TCCR1B,r16                    ; Clock is started
          
          ldi       r16,(1<<OCIE1A)
          sts       TIMSK1,r16                    ; Enable CTC interrupts

          ret                                     ; Return from timer1_setup

; ----------------------------------------------------------------------
update_timer_seconds:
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
          ret                                     ; Return from update_timer

; ----------------------------------------------------------------------
btn_left:
          ldi       r16,1
          sts       var_left_pressed,r16
          reti                                    ; Return from btn_left

; ----------------------------------------------------------------------
btn_right:
          ldi       r16,1
          sts       var_right_pressed,r16
          reti                                    ; Return from btn_right

; ----------------------------------------------------------------------
clear_crosswalk_lights:
          cbi       PORTD,PD5
          cbi       PORTD,PD4
          cbi       PORTD,PD6
          cbi       PORTD,PD7
          ret

; ----------------------------------------------------------------------
clear_traffic_lights:
          ; Turns all lights off
          cbi       PORTC,PC0
          cbi       PORTC,PC1
          cbi       PORTC,PC2
          cbi       PORTC,PC3
          cbi       PORTC,PC4
          cbi       PORTC,PC5
          cbi       PORTB,PB0
          cbi       PORTB,PB1
          cbi       PORTB,PB2
          cbi       PORTB,PB3
          cbi       PORTB,PB4
          ret                                     ; Return from clear_lights  

; ----------------------------------------------------------------------
update_crosswalk:
; ----------------------------------------------------------------------
update_traffic_lights:
          in        r16,SREG                      ; Save flags since they are altered below
          push      r16                           ; Push flags to stack
          lds       r16,var_timer_seconds         ; Get current value of var_timer_seconds

          cpi       r16,timestamp_green1          ; if (timer_seconds == timestamp_green1)
          breq      update_lights_green1          ; Skip to update_lights_green1

          cpi       r16,timestamp_yellow1         ; if (timer_seconds == timestamp_yellow1)
          breq      update_lights_yellow1         ; Skip to update_lights_yellow1

          cpi       r16,timestamp_red1            ; if (timer_seconds == timestamp_red1)
          breq      update_lights_allred          ; Skip to update_lights_allred

          cpi       r16,timestamp_green2          ; if (timer_seconds == timestamp_green2)
          breq      update_lights_green2          ; Skip to update_lights_green2

          cpi       r16,timestamp_yellow2         ; if (timer_seconds == timestamp_yellow2)
          breq      update_lights_yellow2         ; Skip to update_lights_yellow2

          cpi       r16,timestamp_red2            ; if (timer_seconds == timestamp_red2)
          breq      update_lights_allred          ; Skip to update_lights_allred

          rjmp      update_lights_ret             ; else -> skip to return

update_lights_green1:
          call      clear_traffic_lights
          ; Turn on green1
          sbi       PINC,PC0
          sbi       PINB,PB3
          ; Turn on red2
          sbi       PINC,PC5
          sbi       PINB,PB2                       
          rjmp      update_lights_ret             ; Skip to end of func

update_lights_yellow1:
          call      clear_traffic_lights
          ; Turn on yellow1
          sbi       PINC,PC1
          sbi       PINB,PB4
          ; Turn on red2
          sbi       PINC,PC5
          sbi       PINB,PB2        
          rjmp      update_lights_ret             ; Skip to end of func

update_lights_green2:
          call      clear_traffic_lights
          ; Turn on green2
          sbi       PINC,PC3
          sbi       PINB,PB1
          ; Turn on red1
          sbi       PINC,PC2
          sbi       PINB,PB5
          rjmp      update_lights_ret             ; Skip to end of func

update_lights_yellow2:
          call      clear_traffic_lights
          ; Turn on yellow2
          sbi       PINC,PC4
          sbi       PINB,PB0
          ; Turn on red1
          sbi       PINC,PC2
          sbi       PINB,PB5
          rjmp      update_lights_ret             ; Skip to end of func

update_lights_allred:
          call      clear_traffic_lights
          ; Turn on red1
          sbi       PINC,PC2
          sbi       PINB,PB5
          ; Turn on red2
          sbi       PINC,PC5
          sbi       PINB,PB2 
          rjmp      update_lights_ret             ; Skip to end of func

update_lights_ret:
          pop       r16                           ; Pop old flags stored on stack
          out       SREG,r16                      ; Restore flags
          ret

; ----------------------------------------------------------------------
t1_ctc_isr:                                       ; Occurs every one second
          push      r16                           ; Save r16 on stack (used inside functions below)
          call      update_timer_seconds                  
          call      update_traffic_lights
          pop       r16                           ; Restore r16
          reti                                    