//! CPU time and memory of every process on this PC, in one system call.
//!
//! Tools that open each process first can't read services and elevated programs without administrator
//! rights and report them as using nothing. `NtQuerySystemInformation` is what Task Manager relies on,
//! and it covers all of them.

use crate::scan::RawProc;
use std::ffi::c_void;

const SYSTEM_PROCESS_INFORMATION: u32 = 5;
const STATUS_INFO_LENGTH_MISMATCH: i32 = 0xC000_0004_u32 as i32;
/// Seconds between 1601, where Windows starts counting, and 1970.
const EPOCH_OFFSET_SECS: u64 = 11_644_473_600;

#[link(name = "ntdll")]
extern "system" {
    fn NtQuerySystemInformation(class: u32, info: *mut c_void, len: u32, needed: *mut u32) -> i32;
}

/// The start of SYSTEM_PROCESS_INFORMATION, up to the last field used here.
#[repr(C)]
#[derive(Clone, Copy)]
struct ProcessInformation {
    next_entry_offset: u32,
    number_of_threads: u32,
    working_set_private_size: i64,
    hard_fault_count: u32,
    threads_high_watermark: u32,
    cycle_time: u64,
    create_time: i64,
    user_time: i64,
    kernel_time: i64,
    name_length: u16,
    name_maximum_length: u16,
    name: *const u16,
    base_priority: i32,
    pid: usize,
    parent_pid: usize,
    handle_count: u32,
    session_id: u32,
    unique_process_key: usize,
    peak_virtual_size: usize,
    virtual_size: usize,
    page_fault_count: u32,
    peak_working_set_size: usize,
    working_set_size: usize,
}

/// Returns the processes and the CPU time spent idle, in 100 ns units.
pub fn processes() -> Result<(Vec<RawProc>, u64), String> {
    // u64 elements keep the buffer aligned for the structure above.
    let mut buf: Vec<u64> = vec![0; 128 * 1024];
    let len = loop {
        let bytes = (buf.len() * 8) as u32;
        let mut needed = 0u32;
        // SAFETY: the pointer and length describe `buf`, which outlives the call.
        let status = unsafe { NtQuerySystemInformation(SYSTEM_PROCESS_INFORMATION, buf.as_mut_ptr().cast(), bytes, &mut needed) };
        match status {
            0 => break needed as usize,
            // More processes may start between the calls, so leave some room.
            STATUS_INFO_LENGTH_MISMATCH if buf.len() < 16 << 20 => buf.resize((needed as usize / 8 + 8192).max(buf.len() * 2), 0),
            s => return Err(format!("Could not read the process list (0x{s:08X}).")),
        }
    };

    let base = buf.as_ptr().cast::<u8>();
    let range = base as usize..base as usize + len;
    let (mut out, mut idle, mut offset) = (Vec::new(), 0, 0usize);
    while offset + size_of::<ProcessInformation>() <= len {
        // SAFETY: the bounds were just checked, and Windows wrote an entry at every offset it links to.
        let p = unsafe { base.add(offset).cast::<ProcessInformation>().read_unaligned() };
        let time = (p.kernel_time + p.user_time).max(0) as u64;
        if p.pid == 0 {
            idle = time;
        } else {
            let units = p.name_length as usize / 2;
            let start = p.name as usize;
            let name = if units > 0 && range.contains(&start) && start + units * 2 <= range.end {
                // SAFETY: the name lies inside `buf`, as checked on the line above.
                String::from_utf16_lossy(unsafe { std::slice::from_raw_parts(p.name, units) })
            } else {
                "System".into()
            };
            out.push(RawProc {
                pid: p.pid as u32,
                ppid: p.parent_pid as u32,
                name,
                cpu_time: time,
                memory: p.working_set_size as u64,
                start_time: (p.create_time.max(0) as u64 / 10_000_000).saturating_sub(EPOCH_OFFSET_SECS),
                ..Default::default()
            });
        }
        if p.next_entry_offset == 0 { break; }
        offset += p.next_entry_offset as usize;
    }
    Ok((out, idle))
}

#[cfg(test)]
mod tests {
    #[test]
    fn reads_every_process_without_special_rights() {
        let (procs, idle) = super::processes().unwrap();
        assert!(idle > 0);
        let me = procs.iter().find(|p| p.pid == std::process::id()).expect("this test is listed");
        let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_secs();
        assert!(me.name.to_lowercase().contains("pcosmos") && now.abs_diff(me.start_time) < 600);
        // A protected system process that normal users can't open.
        let csrss = procs.iter().find(|p| p.name.eq_ignore_ascii_case("csrss.exe")).unwrap();
        assert!(csrss.memory > 0 && csrss.cpu_time > 0);
    }
}
