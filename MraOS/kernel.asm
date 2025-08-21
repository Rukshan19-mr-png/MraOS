; ==================================================================
; MraOS -- A 16-bit Operating System Kernel
; Inspired by MikeOS. Thanks to the MikeOS Developers.
; Created by Maleesha Rukshan.
; ==================================================================
    BITS 16
    ORG 0000h

entry_point:
    mov ax, cs
    mov ds, ax
    mov es, ax
    call initialize_display
    mov si, msg_welcome
    call print_string
    call print_line_feed
cli_main_loop:
    call print_line_feed
    mov si, msg_prompt
    call print_string
    mov di, buffer_input
    call read_user_input
    ; --- Command Router ---
    mov si, buffer_input
    mov di, cmd_info
    call compare_strings
    je execute_info
    mov si, buffer_input
    mov di, cmd_help
    call compare_strings
    je execute_help
    mov si, buffer_input
    mov di, cmd_clear
    call compare_strings
    je execute_clear
    mov si, msg_unknown_cmd
    call print_line_feed
    call print_string
    jmp cli_main_loop

execute_info:
    call display_hardware_details
    jmp cli_main_loop

execute_help:
    call print_line_feed
    mov si, msg_help_content
    call print_string
    call print_line_feed
    jmp cli_main_loop

execute_clear:
    call initialize_display
    jmp cli_main_loop

; ==================================================================
; SYSTEM INFORMATION DISPLAY
; ==================================================================
display_hardware_details:
    pusha
    call print_line_feed
    call query_memory
    call query_processor
    call query_storage
    call query_mouse_device
    call query_serial_interfaces
    call query_cpu_capabilities
    popa
    ret

; --- Individual Detection Routines ---
query_memory:
    ; --- Conventional Memory ---
    mov si, txt_mem_base
    call print_string
    int 12h
    mov [kilobytes_base_mem], ax
    call print_number
    call print_k_unit
    ; --- Extended Memory (1M - 16M) ---
    mov si, txt_mem_ext
    call print_string
    mov ah, 0x88
    int 0x15
    mov [kilobytes_ext_mem], ax
    call print_number
    call print_k_unit
    ; --- Extended Memory (Above 16M) ---
    mov si, txt_mem_ext2
    call print_string
    mov ax, 0xE801
    int 0x15
    jc .skip_e801_support
    mov [units_16k_ext2_mem], cx
    mov [units_64k_ext2_mem], dx
    ; Convert 64KB units to MB (DX / 16)
    xor dx, dx ; mov dx, 0
    mov ax, [units_64k_ext2_mem]
    mov cx, 16
    div cx
    mov [megabytes_ext2_mem], ax
    call print_number
    call print_M_unit
    jmp .calculate_total
    .skip_e801_support:
        mov si, str_unsupported
        call print_string
        mov word [megabytes_ext2_mem], 0
    .calculate_total:
        mov si, txt_mem_total
        call print_string
        ; Calculate total KB using 32-bit registers
        xor eax, eax ; mov eax, 0
        movzx ebx, word [kilobytes_base_mem]
        add eax, ebx
        movzx ebx, word [kilobytes_ext_mem]
        add eax, ebx
        ; Convert megabytes_ext2_mem to KB and add
        movzx ebx, word [megabytes_ext2_mem]
        mov ecx, 1024
        imul ebx, ecx
        add eax, ebx
        ; Convert total KB to MB for display
        xor edx, edx ; mov edx, 0
        mov ecx, 1024
        div ecx
        call print_number
        call print_M_unit
        ret

query_processor:
    ; --- CPU Manufacturer ---
    mov si, txt_cpu_vendor
    call print_string
    xor eax, eax ; mov eax, 0
    cpuid
    mov [str_cpu_manufacturer+0], ebx
    mov [str_cpu_manufacturer+4], edx
    mov [str_cpu_manufacturer+8], ecx
    mov si, str_cpu_manufacturer
    call print_string
    call print_line_feed
    ; --- CPU Model String ---
    mov si, txt_cpu_desc
    call print_string
    mov eax, 0x80000002
    cpuid
    mov [str_cpu_model+0], eax
    mov [str_cpu_model+4], ebx
    mov [str_cpu_model+8], ecx
    mov [str_cpu_model+12], edx
    mov eax, 0x80000003
    cpuid
    mov [str_cpu_model+16], eax
    mov [str_cpu_model+20], ebx
    mov [str_cpu_model+24], ecx
    mov [str_cpu_model+28], edx
    mov eax, 0x80000004
    cpuid
    mov [str_cpu_model+32], eax
    mov [str_cpu_model+36], ebx
    mov [str_cpu_model+40], ecx
    mov [str_cpu_model+44], edx
    mov si, str_cpu_model
    call print_string
    call print_line_feed
    ret

query_storage:
    mov si, txt_hdd
    call print_string
    push es
    mov ax, 0x0040
    mov es, ax
    mov al, [es:0x0075]
    xor ah, ah ; mov ah, 0
    pop es
    call print_number
    call print_line_feed
    ret

query_mouse_device:
    mov si, txt_mouse
    call print_string
    xor ax, ax ; mov ax, 0
    int 0x33
    cmp ax, 0
    je .mouse_not_found
    mov si, str_mouse_present
    call print_string
    jmp .mouse_check_finished
    .mouse_not_found:
        mov si, str_mouse_absent
        call print_string
    .mouse_check_finished:
        call print_line_feed
        ret

query_serial_interfaces:
    mov si, txt_serial_count
    call print_string
    push es
    mov ax, 0x0040
    mov es, ax
    xor cx, cx ; mov cx, 0
    xor si, si ; mov si, 0
    .scan_ports:
        mov dx, [es:si]
        test dx, dx ; cmp dx, 0
        jz .next_serial_port
        inc cx
    .next_serial_port:
        add si, 2
        cmp si, 8
        jne .scan_ports
        mov ax, cx
        call print_number
        call print_line_feed
        mov si, txt_serial_addr
        call print_string
        mov ax, [es:0]
        pop es
        call print_number
        call print_line_feed
        ret

query_cpu_capabilities:
    mov si, txt_features
    call print_string
    mov eax, 1
    cpuid
    mov [flags_cpu_features], edx
    test edx, 1 << 0
    jz .fpu_not_available
    mov si, feature_fpu
    call print_string
    .fpu_not_available:
        test edx, 1 << 23
        jz .mmx_not_available
        mov si, feature_mmx
        call print_string
    .mmx_not_available:
        test edx, 1 << 25
        jz .sse_not_available
        mov si, feature_sse
        call print_string
    .sse_not_available:
        test edx, 1 << 26
        jz .sse2_not_available
        mov si, feature_sse2
        call print_string
    .sse2_not_available:
        call print_line_feed
        ret

; ==================================================================
; UTILITY & CORE FUNCTIONS
; ==================================================================
print_string:
    mov ah, 0Eh
    .output_chars:
        lodsb
        test al, al ; cmp al, 0
        jz .output_finished
        int 10h
        jmp .output_chars
    .output_finished:
        ret

print_line_feed:
    push ax
    mov ah, 0Eh
    mov al, 0Dh
    int 10h
    mov al, 0Ah
    int 10h
    pop ax
    ret

print_k_unit:
    pusha
    mov si, suffix_k
    call print_string
    call print_line_feed
    popa
    ret

print_M_unit:
    pusha
    mov si, suffix_M
    call print_string
    call print_line_feed
    popa
    ret

read_user_input:
    pusha
    mov bx, di
    .input_chars:
        mov ah, 00h
        int 16h
        cmp al, 0Dh
        je .input_finished
        cmp al, 08h
        je .handle_backspace_key
        mov [di], al
        mov ah, 0Eh
        int 10h
        inc di
        jmp .input_chars
    .handle_backspace_key:
        cmp di, bx
        je .input_chars
        dec di
        mov byte [di], 0
        mov ah, 0Eh
        mov al, 08h
        int 10h
        mov al, ' '
        int 10h
        mov al, 08h
        int 10h
        jmp .input_chars
    .input_finished:
        mov byte [di], 0
        popa
        ret

compare_strings:
    pusha
    .compare_chars:
        mov al, [si]
        mov ah, [di]
        cmp al, ah
        jne .strings_not_equal
        test al, al ; cmp al, 0
        jz .strings_equal
        inc si
        inc di
        jmp .compare_chars
    .strings_not_equal:
        popa
        cmp ax, bx
        ret
    .strings_equal:
        popa
        cmp ax, ax
        ret

print_number:
    pusha
    xor cx, cx ; mov cx, 0
    mov ebx, 10
    .divide_number:
        xor edx, edx ; mov edx, 0
        div ebx
        push edx
        inc cx
        test eax, eax ; cmp eax, 0
        jnz .divide_number
    .output_digits:
        pop eax
        add al, '0'
        mov ah, 0Eh
        int 10h
        loop .output_digits
        popa
        ret

initialize_display:
    pusha
    mov ah, 0x00
    mov al, 0x03
    int 10h
    popa
    ret

; ==================================================================
; DATA SECTION
; ==================================================================
msg_welcome         db 'Welcome to MraOS by Maleesha Rukshan!', 0
msg_prompt          db 'MraOS :) >> ', 0
msg_unknown_cmd     db 'Unknown command', 0
cmd_info            db 'info', 0
cmd_help            db 'help', 0
cmd_clear           db 'clear', 0
msg_help_content    db 'info - Hardware Information', 0Dh, 0Ah, 'clear - Clear Screen', 0Dh, 0Ah, 0
txt_mem_base        db 'Base Memory size: ', 0
txt_mem_ext         db 'Extended memory between (1M - 16M): ', 0
txt_mem_ext2        db 'Extended memory above 16M: ', 0
txt_mem_total       db 'Total memory: ', 0
txt_cpu_vendor      db 'CPU Vendor: ', 0
txt_cpu_desc        db 'CPU description: ', 0
txt_hdd             db 'Number of hard drives: ', 0
txt_mouse           db 'Mouse Status: ', 0
txt_serial_count    db 'Number of serial port: ', 0
txt_serial_addr     db 'Base I/O address for serial port 1: ', 0
txt_features        db 'CPU Features: ', 0
str_mouse_present   db 'The Mouse Found', 0
str_mouse_absent    db 'Not Found', 0
str_unsupported     db 'Not Supported', 0
suffix_k            db 'k', 0
suffix_M            db 'M', 0
feature_fpu         db 'FPU ', 0
feature_mmx         db 'MMX ', 0
feature_sse         db 'SSE ', 0
feature_sse2        db 'SSE2 ', 0
buffer_input        times 64 db 0
str_cpu_manufacturer times 13 db 0
str_cpu_model       times 49 db 0
kilobytes_base_mem  dw 0
kilobytes_ext_mem   dw 0
units_16k_ext2_mem  dw 0
units_64k_ext2_mem  dw 0
megabytes_ext2_mem  dw 0
flags_cpu_features  dd 0
; ==================================================================
; KERNEL END
; ==================================================================