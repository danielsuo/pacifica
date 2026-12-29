//! Strict ELF32 ARM `PT_LOAD` -> UF2 converter and verifier for the stock
//! Seeed XIAO `nRF52840` Adafruit nRF52 bootloader with SoftDevice `S140 v7.3.0`.
//!
//! Enforces that generated and verified `.uf2` images:
//! - Use UF2 family ID `0xADA52840` (`UF2_FLAG_FAMILY_ID_PRESENT = 0x00002000`).
//! - Start at `0x0002_7000` and stay strictly within `[0x0002_7000, 0x000E_D000)`,
//!   never overwriting MBR/SoftDevice (`0x0000_0000..0x0002_7000`) or
//!   InternalFS/bootloader (`0x000E_D000..0x0010_0000`).
//! - Carry a valid Cortex-M4 vector table at `0x0002_7000` (initial SP in
//!   application SRAM, Thumb-mode reset vector inside the application image).

#![forbid(unsafe_code)]
#![deny(clippy::all)]

use sha2::{Digest, Sha256};

pub const UF2_MAGIC_START0: u32 = 0x0A32_4655; // "UF2\n"
pub const UF2_MAGIC_START1: u32 = 0x9E5D_5157;
pub const UF2_MAGIC_END: u32 = 0x0AB1_6F30;
pub const UF2_FLAG_FAMILY_ID_PRESENT: u32 = 0x0000_2000;
pub const UF2_FAMILY_NRF52840: u32 = 0xADA5_2840;
pub const UF2_BLOCK_SIZE: usize = 512;
pub const UF2_PAYLOAD_SIZE: usize = 256;
pub const UF2_DATA_OFFSET: usize = 32;
pub const UF2_DATA_END: usize = 508;

/// Stock Seeed XIAO nRF52840 (`S140 v7.3.0`) application flash bounds.
/// Matches `nrf52840_s140_v7.ld`: `ORIGIN = 0x27000, LENGTH = 0xED000 - 0x27000`.
pub const APP_FLASH_START: u32 = 0x0002_7000;
pub const APP_FLASH_END: u32 = 0x000E_D000;
pub const SRAM_START: u32 = 0x2000_0000;
pub const APP_RAM_START: u32 = 0x2001_0000;
pub const APP_RAM_END: u32 = 0x2004_0000;

const ELF_MAGIC: [u8; 4] = [0x7F, b'E', b'L', b'F'];
const ELFCLASS32: u8 = 1;
const ELFDATA2LSB: u8 = 1;
const ET_EXEC: u16 = 2;
const EM_ARM: u16 = 40;
const PT_LOAD: u32 = 1;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Uf2Report {
    pub num_blocks: u32,
    pub start_addr: u32,
    pub end_addr: u32,
    pub payload_bytes: usize,
    pub family_id: u32,
    pub initial_sp: u32,
    pub reset_vector: u32,
    pub payload_sha256_hex: String,
    pub uf2_sha256_hex: String,
}

fn read_u16(buf: &[u8], off: usize) -> Result<u16, String> {
    let s = buf
        .get(off..off + 2)
        .ok_or_else(|| format!("unexpected EOF reading u16 at offset {off}"))?;
    Ok(u16::from_le_bytes([s[0], s[1]]))
}

fn read_u32(buf: &[u8], off: usize) -> Result<u32, String> {
    let s = buf
        .get(off..off + 4)
        .ok_or_else(|| format!("unexpected EOF reading u32 at offset {off}"))?;
    Ok(u32::from_le_bytes([s[0], s[1], s[2], s[3]]))
}

fn sha256_hex(data: &[u8]) -> String {
    let digest = Sha256::digest(data);
    let mut out = String::with_capacity(64);
    for b in digest {
        use core::fmt::Write;
        let _ = write!(out, "{b:02x}");
    }
    out
}

/// Extracts a flat, `0xFF`-gap-filled flash image starting at `APP_FLASH_START`
/// from all non-empty `PT_LOAD` segments (using physical load address `p_paddr`).
pub fn extract_flash_image(elf: &[u8]) -> Result<Vec<u8>, String> {
    if elf.len() < 52 || elf[0..4] != ELF_MAGIC {
        return Err("not a valid ELF file".into());
    }
    if elf[4] != ELFCLASS32 || elf[5] != ELFDATA2LSB {
        return Err("expected 32-bit little-endian ELF".into());
    }
    let e_type = read_u16(elf, 16)?;
    let e_machine = read_u16(elf, 18)?;
    if e_type != ET_EXEC || e_machine != EM_ARM {
        return Err(format!(
            "expected ARM ET_EXEC ELF (got type={e_type}, machine={e_machine})"
        ));
    }

    let e_phoff = read_u32(elf, 28)? as usize;
    let e_phentsize = read_u16(elf, 42)? as usize;
    let e_phnum = read_u16(elf, 44)? as usize;
    if e_phentsize < 32 {
        return Err(format!("invalid e_phentsize: {e_phentsize}"));
    }

    let mut segments: Vec<(u32, &[u8])> = Vec::new();
    let mut max_end = APP_FLASH_START;

    for i in 0..e_phnum {
        let base = e_phoff
            .checked_add(i * e_phentsize)
            .ok_or("program header offset overflow")?;
        let p_type = read_u32(elf, base)?;
        if p_type != PT_LOAD {
            continue;
        }
        let p_offset = read_u32(elf, base + 4)? as usize;
        let p_vaddr = read_u32(elf, base + 8)?;
        let p_paddr = read_u32(elf, base + 12)?;
        let p_filesz = read_u32(elf, base + 16)?;
        let p_memsz = read_u32(elf, base + 20)?;
        if p_memsz > 0 {
            let v_end = p_vaddr
                .checked_add(p_memsz)
                .ok_or("PT_LOAD virtual address overflow")?;
            if p_vaddr < APP_RAM_START && v_end > SRAM_START {
                return Err(format!(
                    "PT_LOAD segment vaddr [{p_vaddr:#010x}, {v_end:#010x}) overlaps reserved \
                     S140 v7.3.0 RAM [{SRAM_START:#010x}, {APP_RAM_START:#010x})"
                ));
            }
        }
        if p_filesz == 0 {
            continue;
        }
        let seg_end = p_paddr
            .checked_add(p_filesz)
            .ok_or("PT_LOAD address overflow")?;
        if p_paddr < APP_FLASH_START || seg_end > APP_FLASH_END {
            return Err(format!(
                "PT_LOAD segment [{p_paddr:#010x}, {seg_end:#010x}) is outside safe \
                 S140 v7.3.0 app flash [{APP_FLASH_START:#010x}, {APP_FLASH_END:#010x})"
            ));
        }
        let file_end = p_offset
            .checked_add(p_filesz as usize)
            .ok_or("PT_LOAD file offset overflow")?;
        let bytes = elf.get(p_offset..file_end).ok_or_else(|| {
            format!("PT_LOAD segment file range [{p_offset}, {file_end}) exceeds ELF size")
        })?;
        max_end = max_end.max(seg_end);
        segments.push((p_paddr, bytes));
    }

    if segments.is_empty() {
        return Err("ELF contains no non-empty PT_LOAD segments".into());
    }

    segments.sort_by_key(|(addr, _)| *addr);
    if segments[0].0 != APP_FLASH_START {
        return Err(format!(
            "first PT_LOAD segment starts at {:#010x}, expected {APP_FLASH_START:#010x}",
            segments[0].0
        ));
    }

    let total_len = (max_end - APP_FLASH_START) as usize;
    let mut image = vec![0xFFu8; total_len];
    let mut prev_end = APP_FLASH_START;
    for (addr, bytes) in segments {
        if addr < prev_end {
            return Err(format!(
                "overlapping PT_LOAD segment at {addr:#010x} (prev_end={prev_end:#010x})"
            ));
        }
        let off = (addr - APP_FLASH_START) as usize;
        image[off..off + bytes.len()].copy_from_slice(bytes);
        prev_end = addr + bytes.len() as u32;
    }

    Ok(image)
}

/// Converts a flat application flash image (origin `APP_FLASH_START`) into UF2.
pub fn bin_to_uf2(image: &[u8]) -> Result<Vec<u8>, String> {
    if image.len() < 8 {
        return Err("flash image too small to contain Cortex-M vector table".into());
    }
    let num_blocks_usize = image.len().div_ceil(UF2_PAYLOAD_SIZE);
    let padded_len = num_blocks_usize * UF2_PAYLOAD_SIZE;
    let max_len = (APP_FLASH_END - APP_FLASH_START) as usize;
    if padded_len > max_len {
        return Err(format!(
            "padded image ({padded_len} B) exceeds app flash capacity ({max_len} B)"
        ));
    }
    let num_blocks = num_blocks_usize as u32;
    let mut uf2 = vec![0u8; num_blocks_usize * UF2_BLOCK_SIZE];

    for (idx, chunk) in image.chunks(UF2_PAYLOAD_SIZE).enumerate() {
        let block_no = idx as u32;
        let target_addr = APP_FLASH_START + block_no * (UF2_PAYLOAD_SIZE as u32);
        let blk = &mut uf2[idx * UF2_BLOCK_SIZE..(idx + 1) * UF2_BLOCK_SIZE];

        blk[0..4].copy_from_slice(&UF2_MAGIC_START0.to_le_bytes());
        blk[4..8].copy_from_slice(&UF2_MAGIC_START1.to_le_bytes());
        blk[8..12].copy_from_slice(&UF2_FLAG_FAMILY_ID_PRESENT.to_le_bytes());
        blk[12..16].copy_from_slice(&target_addr.to_le_bytes());
        blk[16..20].copy_from_slice(&(UF2_PAYLOAD_SIZE as u32).to_le_bytes());
        blk[20..24].copy_from_slice(&block_no.to_le_bytes());
        blk[24..28].copy_from_slice(&num_blocks.to_le_bytes());
        blk[28..32].copy_from_slice(&UF2_FAMILY_NRF52840.to_le_bytes());

        // Fill unused tail of the final 256-byte flash chunk with erased 0xFF;
        // bytes [288..508) remain 0x00 per UF2 convention.
        blk[UF2_DATA_OFFSET..UF2_DATA_OFFSET + UF2_PAYLOAD_SIZE].fill(0xFF);
        blk[UF2_DATA_OFFSET..UF2_DATA_OFFSET + chunk.len()].copy_from_slice(chunk);

        blk[UF2_DATA_END..UF2_BLOCK_SIZE].copy_from_slice(&UF2_MAGIC_END.to_le_bytes());
    }

    Ok(uf2)
}

/// Converts an ELF32 ARM binary to UF2 and verifies the output immediately.
pub fn elf_to_uf2(elf: &[u8]) -> Result<(Vec<u8>, Uf2Report), String> {
    let image = extract_flash_image(elf)?;
    let uf2 = bin_to_uf2(&image)?;
    let report = verify_uf2(&uf2)?;
    Ok((uf2, report))
}

/// Strictly validates every 512-byte UF2 block and the Cortex-M vector table.
pub fn verify_uf2(uf2: &[u8]) -> Result<Uf2Report, String> {
    if uf2.is_empty() || !uf2.len().is_multiple_of(UF2_BLOCK_SIZE) {
        return Err(format!(
            "UF2 size ({} B) must be a non-zero multiple of {UF2_BLOCK_SIZE}",
            uf2.len()
        ));
    }
    let expected_blocks = (uf2.len() / UF2_BLOCK_SIZE) as u32;
    let mut payload = Vec::with_capacity(expected_blocks as usize * UF2_PAYLOAD_SIZE);

    for i in 0..expected_blocks {
        let blk = &uf2[i as usize * UF2_BLOCK_SIZE..(i as usize + 1) * UF2_BLOCK_SIZE];
        let m0 = read_u32(blk, 0)?;
        let m1 = read_u32(blk, 4)?;
        let flags = read_u32(blk, 8)?;
        let addr = read_u32(blk, 12)?;
        let size = read_u32(blk, 16)?;
        let block_no = read_u32(blk, 20)?;
        let num_blocks = read_u32(blk, 24)?;
        let family_id = read_u32(blk, 28)?;
        let mend = read_u32(blk, UF2_DATA_END)?;

        if m0 != UF2_MAGIC_START0 || m1 != UF2_MAGIC_START1 || mend != UF2_MAGIC_END {
            return Err(format!("block {i}: invalid UF2 magic numbers"));
        }
        if flags != UF2_FLAG_FAMILY_ID_PRESENT {
            return Err(format!(
                "block {i}: unexpected flags {flags:#010x} (expected {UF2_FLAG_FAMILY_ID_PRESENT:#010x})"
            ));
        }
        if family_id != UF2_FAMILY_NRF52840 {
            return Err(format!(
                "block {i}: wrong family ID {family_id:#010x} (expected {UF2_FAMILY_NRF52840:#010x})"
            ));
        }
        if size as usize != UF2_PAYLOAD_SIZE {
            return Err(format!(
                "block {i}: unexpected payload size {size} (expected {UF2_PAYLOAD_SIZE})"
            ));
        }
        if block_no != i || num_blocks != expected_blocks {
            return Err(format!(
                "block {i}: bad numbering {block_no}/{num_blocks} (expected {i}/{expected_blocks})"
            ));
        }
        let expected_addr = APP_FLASH_START
            .checked_add(i * UF2_PAYLOAD_SIZE as u32)
            .ok_or("target address overflow")?;
        if addr != expected_addr || addr + size > APP_FLASH_END {
            return Err(format!(
                "block {i}: invalid target address {addr:#010x} (expected {expected_addr:#010x}, end <= {APP_FLASH_END:#010x})"
            ));
        }
        if blk[UF2_DATA_OFFSET + UF2_PAYLOAD_SIZE..UF2_DATA_END]
            .iter()
            .any(|&b| b != 0)
        {
            return Err(format!("block {i}: non-zero padding bytes after payload"));
        }
        payload.extend_from_slice(&blk[UF2_DATA_OFFSET..UF2_DATA_OFFSET + UF2_PAYLOAD_SIZE]);
    }

    let end_addr = APP_FLASH_START + payload.len() as u32;
    let initial_sp = read_u32(&payload, 0)?;
    let reset_vector = read_u32(&payload, 4)?;

    if !(APP_RAM_START..=APP_RAM_END).contains(&initial_sp) || !initial_sp.is_multiple_of(8) {
        return Err(format!(
            "invalid initial SP {initial_sp:#010x} (expected 8-byte-aligned in [{APP_RAM_START:#010x}, {APP_RAM_END:#010x}])"
        ));
    }
    if (reset_vector & 1) != 1 {
        return Err(format!(
            "reset vector {reset_vector:#010x} missing Thumb bit (bit 0)"
        ));
    }
    let reset_addr = reset_vector & !1;
    if reset_addr < APP_FLASH_START + 8 || reset_addr >= end_addr {
        return Err(format!(
            "reset vector {reset_vector:#010x} outside image [{APP_FLASH_START:#010x}, {end_addr:#010x})"
        ));
    }

    Ok(Uf2Report {
        num_blocks: expected_blocks,
        start_addr: APP_FLASH_START,
        end_addr,
        payload_bytes: payload.len(),
        family_id: UF2_FAMILY_NRF52840,
        initial_sp,
        reset_vector,
        payload_sha256_hex: sha256_hex(&payload),
        uf2_sha256_hex: sha256_hex(uf2),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn make_elf(segments: &[(u32, u32, &[u8])]) -> Vec<u8> {
        let phoff = 52usize;
        let phentsize = 32usize;
        let data_start = phoff + segments.len() * phentsize;
        let mut elf = vec![0u8; data_start];
        elf[0..4].copy_from_slice(&ELF_MAGIC);
        elf[4] = ELFCLASS32;
        elf[5] = ELFDATA2LSB;
        elf[16..18].copy_from_slice(&ET_EXEC.to_le_bytes());
        elf[18..20].copy_from_slice(&EM_ARM.to_le_bytes());
        elf[28..32].copy_from_slice(&(phoff as u32).to_le_bytes());
        elf[42..44].copy_from_slice(&(phentsize as u16).to_le_bytes());
        elf[44..46].copy_from_slice(&(segments.len() as u16).to_le_bytes());

        for (i, (vaddr, paddr, bytes)) in segments.iter().enumerate() {
            let off = elf.len() as u32;
            elf.extend_from_slice(bytes);
            let base = phoff + i * phentsize;
            elf[base..base + 4].copy_from_slice(&PT_LOAD.to_le_bytes());
            elf[base + 4..base + 8].copy_from_slice(&off.to_le_bytes());
            elf[base + 8..base + 12].copy_from_slice(&vaddr.to_le_bytes());
            elf[base + 12..base + 16].copy_from_slice(&paddr.to_le_bytes());
            elf[base + 16..base + 20].copy_from_slice(&(bytes.len() as u32).to_le_bytes());
            elf[base + 20..base + 24].copy_from_slice(&(bytes.len() as u32).to_le_bytes());
        }
        elf
    }

    #[test]
    fn converts_and_verifies_valid_elf_using_paddr() {
        let mut text = vec![0x00u8; 200];
        text[0..4].copy_from_slice(&0x2004_0000u32.to_le_bytes());
        text[4..8].copy_from_slice(&0x0002_7041u32.to_le_bytes());
        let data = [0xDE, 0xAD, 0xBE, 0xEF];
        // .data has vaddr in RAM, paddr in flash at 0x27100.
        let elf = make_elf(&[
            (0x0002_7000, 0x0002_7000, &text),
            (0x2001_0000, 0x0002_7100, &data),
            (0x2001_0004, 0x2001_0004, &[]), // .bss (p_filesz = 0) ignored
        ]);

        let (uf2, report) = elf_to_uf2(&elf).unwrap();
        assert_eq!(report.num_blocks, 2);
        assert_eq!(report.start_addr, 0x0002_7000);
        assert_eq!(report.end_addr, 0x0002_7200);
        assert_eq!(report.family_id, UF2_FAMILY_NRF52840);
        assert_eq!(report.initial_sp, 0x2004_0000);
        assert_eq!(report.reset_vector, 0x0002_7041);
        // Gap byte is 0xFF and .data landed at block 1 offset 0.
        assert_eq!(uf2[UF2_DATA_OFFSET + 200], 0xFF);
        assert_eq!(
            &uf2[UF2_BLOCK_SIZE + UF2_DATA_OFFSET..UF2_BLOCK_SIZE + UF2_DATA_OFFSET + 4],
            &data
        );
    }

    #[test]
    fn rejects_softdevice_and_bootloader_overwrites() {
        let mut text = vec![0u8; 64];
        text[0..4].copy_from_slice(&0x2004_0000u32.to_le_bytes());
        text[4..8].copy_from_slice(&0x0002_7011u32.to_le_bytes());

        let sd_elf = make_elf(&[(0x0002_6000, 0x0002_6000, &text)]);
        assert!(elf_to_uf2(&sd_elf).is_err());

        let bl_elf = make_elf(&[
            (0x0002_7000, 0x0002_7000, &text),
            (0x000E_CFF0, 0x000E_CFF0, &[1u8; 32]),
        ]);
        assert!(elf_to_uf2(&bl_elf).is_err());

        // .data placed inside the 64 KiB SoftDevice RAM reservation is rejected.
        let sd_ram_elf = make_elf(&[
            (0x0002_7000, 0x0002_7000, &text),
            (0x2000_8000, 0x0002_7100, &[1u8; 4]),
        ]);
        assert!(elf_to_uf2(&sd_ram_elf).is_err());
    }

    #[test]
    fn rejects_corrupted_family_id_and_bad_magic() {
        let mut text = vec![0u8; 64];
        text[0..4].copy_from_slice(&0x2004_0000u32.to_le_bytes());
        text[4..8].copy_from_slice(&0x0002_7011u32.to_le_bytes());
        let (mut uf2, _) = elf_to_uf2(&make_elf(&[(0x0002_7000, 0x0002_7000, &text)])).unwrap();

        uf2[28] ^= 0x01;
        assert!(verify_uf2(&uf2).is_err());
        uf2[28] ^= 0x01;

        uf2[511] ^= 0x01;
        assert!(verify_uf2(&uf2).is_err());
    }
}
