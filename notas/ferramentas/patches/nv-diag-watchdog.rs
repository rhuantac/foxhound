//! `VICTORY_NO_WATCHDOG=1`: the title's watchdog does not end the run.
//!
//! The title's watchdog thread ends the process on purpose when its main
//! thread has not advanced for about 30 one-second ticks: through its handler
//! (`mov dword ptr [0], imm32` at +0x23cf683) or, with no handler set yet, a
//! fallback right after the call (`mov dword ptr [0], 0; int3` at +0x2215c35).
//! A host stall that long (a slow device creation at start-up, a frame
//! capture that stands still) ends the run there. Build 1.0.2.1 only, each
//! patch over its checked bytes, before any title code runs.

/// First 16 hex digits of the BLAKE3 of the Series X 1.0.2.1 executable.
const BUILD_1_0_2_1: &str = "b99f876b74d4a77f";

/// (rva, the bytes there, the bytes written).
const PATCHES: &[(usize, &[u8], &[u8])] = &[
    // mov rax, [rip + disp32] (the handler pointer) -> jmp +0x18 (the loop's
    // normal continuation, past the call and the fallback fault), then NOPs.
    (0x2215c27, &[0x48, 0x8B, 0x05, 0x1A, 0x07, 0xFA, 0x04], &[0xEB, 0x18, 0x90, 0x90, 0x90, 0x90, 0x90]),
    // The handler's deliberate fault -> an eleven-byte NOP.
    (
        0x23cf683,
        &[0xC7, 0x04, 0x25, 0, 0, 0, 0, 0x21, 0xD4, 0x8B, 0x4D],
        &[0x66, 0x66, 0x2E, 0x0F, 0x1F, 0x84, 0, 0, 0, 0, 0],
    ),
];

fn asked() -> bool {
    std::env::var_os("VICTORY_NO_WATCHDOG").is_some_and(|v| !v.is_empty() && v != "0")
}

/// Applies the patches whose bytes match, if asked and the build is the one.
///
/// # Safety
/// `base` is the mapped image whose original BLAKE3 is `hash`, and no title
/// code is running yet.
pub(crate) unsafe fn disarm(base: usize, hash: &blake3::Hash) {
    use windows_sys::Win32::System::Memory::{PAGE_EXECUTE_READWRITE, VirtualProtect};
    if !asked() || !hash.to_hex().starts_with(BUILD_1_0_2_1) {
        return;
    }
    let mut applied = 0;
    for &(rva, expect, new) in PATCHES {
        let at = (base + rva) as *mut u8;
        let mut old = 0u32;
        // SAFETY: the bytes lie in the mapped image (the build was checked);
        // the page is made writable for the store and put back, and nothing
        // runs there yet.
        unsafe {
            if VirtualProtect(at.cast(), new.len(), PAGE_EXECUTE_READWRITE, &mut old) == 0 {
                continue;
            }
            if std::slice::from_raw_parts(at, expect.len()) == expect {
                std::ptr::copy_nonoverlapping(new.as_ptr(), at, new.len());
                applied += 1;
            }
            VirtualProtect(at.cast(), new.len(), old, &mut old);
        }
    }
    tracing::info!(applied, "title watchdog patches (VICTORY_NO_WATCHDOG)");
}

#[cfg(test)]
mod tests {
    #[test]
    fn patches_replace_exactly_their_bytes() {
        for (_, expect, new) in super::PATCHES {
            assert_eq!(expect.len(), new.len());
        }
    }
}
