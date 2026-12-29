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
   * Reserve 64 KiB (0x20000000..0x20010000) for SoftDevice S140 v7.3.0
   * (4 concurrent peripheral links, event_length = 6, ATT_MTU = 256,
   * HVN queue = 6, 4 VS UUID slots, default 1408 B attr table), leaving
   * 192 KiB for the application.
   *
   * Sizing note: upstream nrf-softdevice's 6-link S140 v7.3.0 example
   * (event_length = 24, ATT_MTU = 256, hvn_tx_queue_size = 1) requires
   * 31,496 B (0x20007B08); raising hvn_tx_queue_size to 6 across 4 links
   * adds ~10 KiB of TX buffer headroom (pushing past 32 KiB / 0x20008000),
   * while remaining well below both this 64 KiB reservation and S140's
   * 64 KiB dynamic-RAM limit (ble.h).
   */
  RAM : ORIGIN = 0x20010000, LENGTH = 0x20040000 - 0x20010000
}
