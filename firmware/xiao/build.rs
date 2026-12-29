use std::env;
use std::fmt::Write as _;
use std::fs;
use std::path::PathBuf;

/// Public synthetic PSKs from `protocol/test_vectors.json`. Rejected unless
/// `PACIFICA_ALLOW_TEST_PSK=1` is explicitly set.
const PUBLIC_TEST_PSKS: [&str; 2] = [
    "000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f",
    "6f9c2a41d83b70e5124a8f09c36e5b7d91a04c2e87f31b65d40e92c83a715f0b",
];

fn parse_psk_hex(raw: &str) -> Result<[u8; 32], String> {
    let trimmed = raw.trim();
    if trimmed.len() != 64 || !trimmed.bytes().all(|b| b.is_ascii_hexdigit()) {
        return Err(format!(
            "PSK must be exactly 64 ASCII hex characters (32 bytes), got {} bytes",
            trimmed.len()
        ));
    }
    let mut bytes = [0u8; 32];
    for (i, slot) in bytes.iter_mut().enumerate() {
        *slot = u8::from_str_radix(&trimmed[2 * i..2 * i + 2], 16)
            .map_err(|_| format!("invalid hex byte at index {i}"))?;
    }

    if bytes.iter().all(|&b| b == 0x00) || bytes.iter().all(|&b| b == 0xFF) {
        return Err("refusing trivial all-zero or all-0xFF PSK".into());
    }

    let lower = trimmed.to_ascii_lowercase();
    if PUBLIC_TEST_PSKS.contains(&lower.as_str()) {
        if env::var("PACIFICA_ALLOW_TEST_PSK").as_deref() == Ok("1") {
            println!(
                "cargo:warning=BUILDING WITH A PUBLIC TEST-VECTOR PSK! NEVER FLASH ONTO A VEHICLE!"
            );
        } else {
            return Err(
                "refusing public test-vector PSK from protocol/test_vectors.json; \
                 generate a unique key with `openssl rand -hex 32` \
                 (or set PACIFICA_ALLOW_TEST_PSK=1 for bench testing only)"
                    .into(),
            );
        }
    }

    Ok(bytes)
}

fn load_psk() -> Result<Option<[u8; 32]>, String> {
    let env_hex = env::var("PACIFICA_PSK_HEX")
        .ok()
        .filter(|s| !s.trim().is_empty());
    let env_file = env::var("PACIFICA_PSK_FILE")
        .ok()
        .filter(|s| !s.trim().is_empty());

    match (env_hex, env_file) {
        (Some(_), Some(_)) => {
            Err("set only one of PACIFICA_PSK_HEX or PACIFICA_PSK_FILE, not both".into())
        }
        (Some(hex), None) => parse_psk_hex(&hex).map(Some),
        (None, Some(path)) => {
            println!("cargo:rerun-if-changed={path}");
            let contents =
                fs::read_to_string(&path).map_err(|e| format!("read PACIFICA_PSK_FILE: {e}"))?;
            parse_psk_hex(&contents).map(Some)
        }
        (None, None) => {
            if env::var_os("CARGO_FEATURE_ALLOW_UNPROVISIONED").is_some() {
                println!(
                    "cargo:warning=Building UNPROVISIONED PacificaKey firmware: \
                     all BLE commands will fail closed with ERR_UNPROVISIONED (0x09). \
                     Set PACIFICA_PSK_FILE or PACIFICA_PSK_HEX before flashing a vehicle."
                );
                Ok(None)
            } else {
                Err("no PSK configured. Generate a unique 32-byte key:\n  \
                     umask 077 && openssl rand -hex 32 > key.psk\n  \
                     PACIFICA_PSK_FILE=$PWD/key.psk cargo build --release -p pacifica-xiao --target thumbv7em-none-eabihf\n\
                     (Or pass --features allow-unprovisioned for a fail-closed, key-less CI build.)"
                    .into())
            }
        }
    }
}

fn load_d1_vf_mv() -> Result<u16, String> {
    match env::var("PACIFICA_D1_VF_MV") {
        Err(env::VarError::NotPresent) => Ok(0),
        Err(e) => Err(format!("invalid PACIFICA_D1_VF_MV: {e}")),
        Ok(s) if s.trim().is_empty() => Ok(0),
        Ok(s) => {
            let mv: u16 = s.trim().parse().map_err(|_| {
                format!("PACIFICA_D1_VF_MV must be an integer in 0..=1000, got {s}")
            })?;
            if mv > 1_000 {
                return Err(format!("PACIFICA_D1_VF_MV ({mv} mV) exceeds 1000 mV"));
            }
            Ok(mv)
        }
    }
}

fn main() {
    println!("cargo:rerun-if-changed=memory.x");
    println!("cargo:rerun-if-env-changed=PACIFICA_PSK_HEX");
    println!("cargo:rerun-if-env-changed=PACIFICA_PSK_FILE");
    println!("cargo:rerun-if-env-changed=PACIFICA_ALLOW_TEST_PSK");
    println!("cargo:rerun-if-env-changed=PACIFICA_D1_VF_MV");

    let out_dir = PathBuf::from(env::var_os("OUT_DIR").expect("OUT_DIR set by cargo"));
    fs::write(out_dir.join("memory.x"), include_bytes!("memory.x")).expect("write memory.x");
    println!("cargo:rustc-link-search={}", out_dir.display());
    println!("cargo:rustc-link-arg-bins=--nmagic");
    println!("cargo:rustc-link-arg-bins=-Tlink.x");

    let psk = load_psk().unwrap_or_else(|e| panic!("{e}"));
    let d1_vf_mv = load_d1_vf_mv().unwrap_or_else(|e| panic!("{e}"));

    let mut generated = String::new();
    match psk {
        Some(bytes) => {
            generated.push_str("pub const PROVISIONED_PSK: Option<[u8; 32]> = Some([");
            for b in bytes {
                let _ = write!(generated, "0x{b:02x}, ");
            }
            generated.push_str("]);\n");
        }
        None => {
            generated.push_str("pub const PROVISIONED_PSK: Option<[u8; 32]> = None;\n");
        }
    }
    let _ = writeln!(generated, "pub const D1_VF_OFFSET_MV: u16 = {d1_vf_mv};");
    fs::write(out_dir.join("provisioning.rs"), generated).expect("write provisioning.rs");
}
