SECTIONS {
  . = 0;
  .text : { *(.text.entry) *(.text .text.*) *(.rodata .rodata.* .data.rel.ro*) *(.data .data.*) *(.bss .bss.* COMMON) }
  /DISCARD/ : { *(.eh_frame*) *(.note*) *(.comment) }
}
