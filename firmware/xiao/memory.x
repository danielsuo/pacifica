MEMORY
{
  /*
   * Stock Seeed XIAO nRF52840 (Adafruit nRF52 Bootloader + SoftDevice S140 v7.3.0)
   * Matches Seeed Adafruit_nRF52_Arduino cores/nRF5/linker/nrf52840_s140_v7.ld:
   *   0x00000000..0x00001000 : MBR (4 KiB)                 -- DO NOT TOUCH
   *   0x00001000..0x00027000 : SoftDevice S140 v7.3.0      -- DO NOT TOUCH
   *   0x00027000..0x000ED000 : Application (792 KiB / 811,008 B)
   *   0x000ED000..0x000F4000 : InternalFS / reserved       -- DO NOT TOUCH
   *   0x000F4000..0x00100000 : Bootloader + MBR/BL params  -- DO NOT TOUCH
   */
  FLASH : ORIGIN = 0x00027000, LENGTH = 0x000ED000 - 0x00027000

  /*
   * Reserve 32 KiB (0x20000000..0x20008000) for SoftDevice S140 v7.3.0
   * (1 peripheral link, ATT_MTU = 256, HVN queue = 6, 4 VS UUID slots),
   * leaving 224 KiB for the application.
   */
  RAM : ORIGIN = 0x20008000, LENGTH = 0x20040000 - 0x20008000
}
