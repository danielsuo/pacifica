#![forbid(unsafe_code)]
#![deny(clippy::all)]

use std::{env, fs, process};

use pacifica_uf2::{elf_to_uf2, verify_uf2, Uf2Report};

fn print_report(path: &str, r: &Uf2Report) {
    println!("UF2 OK: {path}");
    println!("  family_id:      {:#010X}", r.family_id);
    println!(
        "  blocks:         {} ({} B UF2, {} B flash payload)",
        r.num_blocks,
        r.num_blocks as usize * pacifica_uf2::UF2_BLOCK_SIZE,
        r.payload_bytes
    );
    println!(
        "  flash_range:    {:#010X}..{:#010X}",
        r.start_addr, r.end_addr
    );
    println!("  initial_sp:     {:#010X}", r.initial_sp);
    println!("  reset_vector:   {:#010X}", r.reset_vector);
    println!("  payload_sha256: {}", r.payload_sha256_hex);
    println!("  uf2_sha256:     {}", r.uf2_sha256_hex);
}

fn run() -> Result<(), String> {
    let args: Vec<String> = env::args().collect();
    match args.as_slice() {
        [_, cmd, elf_path, uf2_path] if cmd == "convert" => {
            let elf = fs::read(elf_path).map_err(|e| format!("read {elf_path}: {e}"))?;
            let (uf2, report) = elf_to_uf2(&elf)?;
            fs::write(uf2_path, &uf2).map_err(|e| format!("write {uf2_path}: {e}"))?;
            print_report(uf2_path, &report);
            Ok(())
        }
        [_, cmd, uf2_path] if cmd == "verify" => {
            let uf2 = fs::read(uf2_path).map_err(|e| format!("read {uf2_path}: {e}"))?;
            let report = verify_uf2(&uf2)?;
            print_report(uf2_path, &report);
            Ok(())
        }
        _ => Err(
            "usage:\n  pacifica-uf2 convert <input.elf> <output.uf2>\n  pacifica-uf2 verify <input.uf2>"
                .into(),
        ),
    }
}

fn main() {
    if let Err(err) = run() {
        eprintln!("error: {err}");
        process::exit(1);
    }
}
