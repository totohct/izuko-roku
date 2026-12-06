use std::collections::HashMap;
use std::ffi::{c_char, c_void, CStr, CString};
use std::path::{Path, PathBuf};
use std::sync::{Mutex, OnceLock};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CudaProbedDevice {
    pub index: u32,
    pub name: String,
    pub vram_mb: u64,
    pub major: Option<i32>,
    pub minor: Option<i32>,
    pub arch: Option<String>,
    pub runtime_version: Option<String>,
    pub compute_supported: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HipProbedDevice {
    pub index: u32,
    pub name: String,
    pub vram_mb: u64,
    pub arch: Option<String>,
    pub runtime_version: Option<String>,
    pub compute_supported: bool,
    pub hsa_override_gfx_version: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct HipComputeVerification {
    pub device_index: u32,
    pub arch: Option<String>,
    pub code_bytes: usize,
    pub output_samples: usize,
}

#[derive(Debug, Clone)]
pub struct NvidiaSmiRow {
    pub index: u32,
    pub name: String,
    pub vram_mb: u64,
    pub compute_cap: Option<(i32, i32)>,
    pub driver_version: Option<String>,
}

#[derive(Debug, Clone)]
pub struct HipCliDeviceInfo {
    pub index: u32,
    pub name: String,
    pub vram_mb: u64,
    pub arch: Option<String>,
}

fn is_software_renderer_name(name: &str) -> bool {
    let low = name.to_lowercase();
    low.contains("llvmpipe")
        || low.contains("microsoft basic render")
        || low.contains("swiftshader")
        || low.contains("software rasterizer")
}

pub fn run_cmd_stdout_stderr(program: &str, args: &[&str]) -> Option<(String, String)> {
    let mut cmd = std::process::Command::new(program);
    cmd.args(args);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        cmd.creation_flags(0x08000000);
    }
    let out = cmd.output().ok()?;
    Some((
        String::from_utf8_lossy(&out.stdout).to_string(),
        String::from_utf8_lossy(&out.stderr).to_string(),
    ))
}

// ---------------------------------------------------------------------------
// Dynamic Library Loader (Win32 LoadLibraryExW / Unix dlopen)
// ---------------------------------------------------------------------------

struct DynLib {
    handle: *mut c_void,
}

unsafe impl Send for DynLib {}
unsafe impl Sync for DynLib {}

impl Drop for DynLib {
    fn drop(&mut self) {
        if !self.handle.is_null() {
            unsafe {
                #[cfg(windows)]
                {
                    FreeLibrary(self.handle);
                }
                #[cfg(unix)]
                {
                    dlclose(self.handle);
                }
            }
            self.handle = std::ptr::null_mut();
        }
    }
}

#[cfg(windows)]
#[link(name = "kernel32")]
extern "system" {
    fn LoadLibraryW(lpLibFileName: *const u16) -> *mut c_void;
    fn LoadLibraryExW(lpLibFileName: *const u16, hFile: *mut c_void, dwFlags: u32) -> *mut c_void;
    fn GetProcAddress(hModule: *mut c_void, lpProcName: *const u8) -> *mut c_void;
    fn FreeLibrary(hLibModule: *mut c_void) -> i32;
}

#[cfg(unix)]
#[cfg_attr(not(target_os = "macos"), link(name = "dl"))]
extern "C" {
    fn dlopen(filename: *const c_char, flags: i32) -> *mut c_void;
    fn dlsym(handle: *mut c_void, symbol: *const c_char) -> *mut c_void;
    fn dlclose(handle: *mut c_void) -> i32;
}

impl DynLib {
    fn open(candidate: &str) -> Option<Self> {
        #[cfg(windows)]
        {
            use std::os::windows::ffi::OsStrExt;
            const LOAD_WITH_ALTERED_SEARCH_PATH: u32 = 0x00000008;
            let wide: Vec<u16> = std::ffi::OsStr::new(candidate)
                .encode_wide()
                .chain(std::iter::once(0))
                .collect();
            let has_sep = candidate.contains('\\') || candidate.contains('/');
            let handle = unsafe {
                if has_sep {
                    let h = LoadLibraryExW(
                        wide.as_ptr(),
                        std::ptr::null_mut(),
                        LOAD_WITH_ALTERED_SEARCH_PATH,
                    );
                    if h.is_null() {
                        LoadLibraryW(wide.as_ptr())
                    } else {
                        h
                    }
                } else {
                    LoadLibraryW(wide.as_ptr())
                }
            };
            if handle.is_null() {
                None
            } else {
                Some(Self { handle })
            }
        }
        #[cfg(unix)]
        {
            const RTLD_NOW: i32 = 2;
            let cstr = CString::new(candidate).ok()?;
            let handle = unsafe { dlopen(cstr.as_ptr(), RTLD_NOW) };
            if handle.is_null() {
                None
            } else {
                Some(Self { handle })
            }
        }
    }

    fn open_any(candidates: &[String]) -> Option<Self> {
        for cand in candidates {
            if let Some(lib) = Self::open(cand) {
                return Some(lib);
            }
        }
        None
    }

    unsafe fn symbol<T: Copy>(&self, name: &str) -> Option<T> {
        if std::mem::size_of::<T>() != std::mem::size_of::<*mut c_void>() {
            return None;
        }
        let cname = CString::new(name).ok()?;
        #[cfg(windows)]
        let ptr = GetProcAddress(self.handle, cname.as_ptr() as *const u8);
        #[cfg(unix)]
        let ptr = dlsym(self.handle, cname.as_ptr());
        if ptr.is_null() {
            None
        } else {
            Some(std::mem::transmute_copy(&ptr))
        }
    }
}

// ---------------------------------------------------------------------------
// CUDA Architecture & Driver Support Helpers
// ---------------------------------------------------------------------------

pub fn parse_compute_cap(s: &str) -> Option<(i32, i32)> {
    let trimmed = s.trim();
    let (maj_s, min_s) = trimmed.split_once('.')?;
    let major = maj_s.trim().parse::<i32>().ok()?;
    let minor = min_s.trim().parse::<i32>().ok()?;
    if major >= 0 && minor >= 0 {
        Some((major, minor))
    } else {
        None
    }
}

pub fn format_cuda_arch(major: i32, minor: i32) -> String {
    format!("sm_{major}{minor}")
}

pub fn format_cuda_version(ver: i32) -> String {
    let major = ver / 1000;
    let minor = (ver % 1000) / 10;
    format!("{major}.{minor}")
}

pub fn is_cuda_driver_supported(cuda_api_ver: Option<i32>, display_driver: Option<&str>) -> bool {
    if let Some(v) = cuda_api_ver {
        // CUDA 11.0+ is encoded as >= 11000
        return v >= 11000;
    }
    if let Some(drv) = display_driver {
        if let Some(maj_s) = drv.trim().split('.').next() {
            if let Ok(maj) = maj_s.parse::<u32>() {
                // R450+ drivers introduced CUDA 11.0 support
                return maj >= 450;
            }
        }
    }
    true
}

pub fn is_cuda_compute_supported(
    major: i32,
    minor: i32,
    cuda_api_ver: Option<i32>,
    display_driver: Option<&str>,
) -> bool {
    let cc_ok = major > 5 || (major == 5 && minor >= 0);
    cc_ok && is_cuda_driver_supported(cuda_api_ver, display_driver)
}

pub fn parse_nvidia_smi_detailed(text: &str) -> Vec<NvidiaSmiRow> {
    let mut out = Vec::new();
    for line in text.lines() {
        let parts: Vec<&str> = line.split(',').map(|s| s.trim()).collect();
        if parts.len() >= 3 {
            if let (Ok(idx), Ok(vram_mb)) = (parts[0].parse::<u32>(), parts[2].parse::<u64>()) {
                let name = parts[1].to_string();
                if name.is_empty() || is_software_renderer_name(&name) {
                    continue;
                }
                let compute_cap = parts.get(3).and_then(|s| parse_compute_cap(s));
                let driver_version = parts
                    .get(4)
                    .map(|s| s.trim().to_string())
                    .filter(|s| !s.is_empty());
                out.push(NvidiaSmiRow {
                    index: idx,
                    name,
                    vram_mb,
                    compute_cap,
                    driver_version,
                });
            }
        }
    }
    out
}

fn find_nvidia_smi_bins() -> Vec<String> {
    let mut bins = vec!["nvidia-smi".to_string()];
    #[cfg(windows)]
    {
        bins.push(r"C:\Windows\System32\nvidia-smi.exe".to_string());
        bins.push(r"C:\Program Files\NVIDIA Corporation\NVSMI\nvidia-smi.exe".to_string());
        if let Ok(pf) = std::env::var("ProgramFiles") {
            bins.push(format!(r"{pf}\NVIDIA Corporation\NVSMI\nvidia-smi.exe"));
        }
    }
    #[cfg(not(windows))]
    {
        bins.push("/usr/bin/nvidia-smi".to_string());
        bins.push("/usr/local/bin/nvidia-smi".to_string());
    }
    bins
}

fn probe_cuda_driver_api() -> (Option<i32>, Vec<CudaProbedDevice>) {
    let mut lib_candidates = Vec::new();
    #[cfg(windows)]
    {
        lib_candidates.push("nvcuda.dll".to_string());
        lib_candidates.push(r"C:\Windows\System32\nvcuda.dll".to_string());
    }
    #[cfg(not(windows))]
    {
        lib_candidates.push("libcuda.so.1".to_string());
        lib_candidates.push("libcuda.so".to_string());
        lib_candidates.push("/usr/lib/x86_64-linux-gnu/libcuda.so.1".to_string());
        lib_candidates.push("/usr/lib64/libcuda.so.1".to_string());
    }

    let Some(lib) = DynLib::open_any(&lib_candidates) else {
        return (None, Vec::new());
    };

    type FnCuInit = unsafe extern "C" fn(u32) -> i32;
    type FnCuDriverGetVersion = unsafe extern "C" fn(*mut i32) -> i32;
    type FnCuDeviceGetCount = unsafe extern "C" fn(*mut i32) -> i32;
    type FnCuDeviceGet = unsafe extern "C" fn(*mut i32, i32) -> i32;
    type FnCuDeviceGetName = unsafe extern "C" fn(*mut c_char, i32, i32) -> i32;
    type FnCuDeviceTotalMemV2 = unsafe extern "C" fn(*mut usize, i32) -> i32;
    type FnCuDeviceGetAttribute = unsafe extern "C" fn(*mut i32, i32, i32) -> i32;

    const CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR: i32 = 75;
    const CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR: i32 = 76;

    unsafe {
        let Some(cu_init) = lib.symbol::<FnCuInit>("cuInit") else {
            return (None, Vec::new());
        };
        if cu_init(0) != 0 {
            return (None, Vec::new());
        }

        let mut driver_ver: i32 = 0;
        let driver_ver_opt = if let Some(cu_drv) = lib.symbol::<FnCuDriverGetVersion>("cuDriverGetVersion") {
            if cu_drv(&mut driver_ver) == 0 && driver_ver > 0 {
                Some(driver_ver)
            } else {
                None
            }
        } else {
            None
        };

        let mut devs = Vec::new();
        let Some(cu_count) = lib.symbol::<FnCuDeviceGetCount>("cuDeviceGetCount") else {
            return (driver_ver_opt, devs);
        };
        let Some(cu_get) = lib.symbol::<FnCuDeviceGet>("cuDeviceGet") else {
            return (driver_ver_opt, devs);
        };
        let Some(cu_name) = lib.symbol::<FnCuDeviceGetName>("cuDeviceGetName") else {
            return (driver_ver_opt, devs);
        };
        let cu_mem = lib
            .symbol::<FnCuDeviceTotalMemV2>("cuDeviceTotalMem_v2")
            .or_else(|| lib.symbol::<FnCuDeviceTotalMemV2>("cuDeviceTotalMem"));
        let cu_attr = lib.symbol::<FnCuDeviceGetAttribute>("cuDeviceGetAttribute");

        let mut count: i32 = 0;
        if cu_count(&mut count) != 0 || count <= 0 {
            return (driver_ver_opt, devs);
        }

        let runtime_str = driver_ver_opt.map(format_cuda_version);
        for ordinal in 0..count {
            let mut dev: i32 = 0;
            if cu_get(&mut dev, ordinal) != 0 {
                continue;
            }
            let mut name_buf = [0u8; 256];
            if cu_name(name_buf.as_mut_ptr() as *mut c_char, name_buf.len() as i32, dev) != 0 {
                continue;
            }
            let name = CStr::from_ptr(name_buf.as_ptr() as *const c_char)
                .to_string_lossy()
                .trim()
                .to_string();
            if name.is_empty() || is_software_renderer_name(&name) {
                continue;
            }
            let mut mem_bytes: usize = 0;
            if let Some(mem_fn) = cu_mem {
                let _ = mem_fn(&mut mem_bytes, dev);
            }
            let vram_mb = (mem_bytes as u64) / (1024 * 1024);

            let (major, minor) = if let Some(attr_fn) = cu_attr {
                let mut maj: i32 = 0;
                let mut min: i32 = 0;
                let ok_maj = attr_fn(&mut maj, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MAJOR, dev) == 0;
                let ok_min = attr_fn(&mut min, CU_DEVICE_ATTRIBUTE_COMPUTE_CAPABILITY_MINOR, dev) == 0;
                if ok_maj && ok_min {
                    (Some(maj), Some(min))
                } else {
                    (None, None)
                }
            } else {
                (None, None)
            };

            let arch = match (major, minor) {
                (Some(maj), Some(min)) => Some(format_cuda_arch(maj, min)),
                _ => None,
            };
            let compute_supported = match (major, minor) {
                (Some(maj), Some(min)) => is_cuda_compute_supported(maj, min, driver_ver_opt, None),
                _ => is_cuda_driver_supported(driver_ver_opt, None),
            };

            devs.push(CudaProbedDevice {
                index: ordinal as u32,
                name,
                vram_mb,
                major,
                minor,
                arch,
                runtime_version: runtime_str.clone(),
                compute_supported,
            });
        }

        (driver_ver_opt, devs)
    }
}

pub fn probe_cuda_devices() -> Vec<CudaProbedDevice> {
    let (cuda_api_ver, native_devs) = probe_cuda_driver_api();

    let mut smi_rows: Vec<NvidiaSmiRow> = Vec::new();
    for bin in find_nvidia_smi_bins() {
        if let Some((stdout, _)) = run_cmd_stdout_stderr(
            &bin,
            &[
                "--query-gpu=index,name,memory.total,compute_cap,driver_version",
                "--format=csv,noheader,nounits",
            ],
        ) {
            let parsed = parse_nvidia_smi_detailed(&stdout);
            if !parsed.is_empty() {
                smi_rows = parsed;
                break;
            }
        }
    }

    if !smi_rows.is_empty() {
        return smi_rows
            .into_iter()
            .map(|row| {
                let native_match = native_devs.iter().find(|n| n.index == row.index);
                let (major, minor) = match row.compute_cap {
                    Some((maj, min)) => (Some(maj), Some(min)),
                    None => (
                        native_match.and_then(|n| n.major),
                        native_match.and_then(|n| n.minor),
                    ),
                };
                let arch = match (major, minor) {
                    (Some(maj), Some(min)) => Some(format_cuda_arch(maj, min)),
                    _ => None,
                };
                let compute_supported = match (major, minor) {
                    (Some(maj), Some(min)) => is_cuda_compute_supported(
                        maj,
                        min,
                        cuda_api_ver,
                        row.driver_version.as_deref(),
                    ),
                    _ => is_cuda_driver_supported(cuda_api_ver, row.driver_version.as_deref()),
                };
                let runtime_version = cuda_api_ver
                    .map(format_cuda_version)
                    .or(row.driver_version);
                CudaProbedDevice {
                    index: row.index,
                    name: row.name,
                    vram_mb: row.vram_mb,
                    major,
                    minor,
                    arch,
                    runtime_version,
                    compute_supported,
                }
            })
            .collect();
    }

    native_devs
}

// ---------------------------------------------------------------------------
// HIP / ROCm Architecture & Runtime Helpers
// ---------------------------------------------------------------------------

pub fn normalize_gfx_arch(raw: &str) -> Option<String> {
    let trimmed = raw.trim().to_lowercase();
    let base = trimmed.split(':').next()?.trim();
    if base.starts_with("gfx") && base.len() >= 6 {
        Some(base.to_string())
    } else {
        None
    }
}

pub fn evaluate_hip_arch(raw_arch: &str) -> (Option<String>, bool, Option<String>) {
    let Some(arch) = normalize_gfx_arch(raw_arch) else {
        return (None, false, None);
    };
    let (supported, hsa_override) = match arch.as_str() {
        // GCN5 / Vega / CDNA
        "gfx900" | "gfx902" | "gfx906" | "gfx908" | "gfx90a" | "gfx90c" | "gfx940" | "gfx941"
        | "gfx942" | "gfx950" => (true, None),
        // RDNA1
        "gfx1010" | "gfx1011" | "gfx1012" => (true, Some("10.3.0".to_string())),
        // RDNA2
        "gfx1030" => (true, None),
        "gfx1031" | "gfx1032" | "gfx1033" | "gfx1034" | "gfx1035" | "gfx1036" => {
            (true, Some("10.3.0".to_string()))
        }
        // RDNA3
        "gfx1100" => (true, None),
        "gfx1101" | "gfx1102" | "gfx1103" => (true, Some("11.0.0".to_string())),
        // RDNA3.5
        "gfx1150" | "gfx1151" | "gfx1152" | "gfx1153" => (true, None),
        // RDNA4
        "gfx1200" | "gfx1201" => (true, None),
        _ => {
            // Gracefully reject pre-GCN5 (gfx8xx, gfx7xx, gfx6xx)
            let suffix = &arch[3..];
            if suffix.starts_with('6') || suffix.starts_with('7') || suffix.starts_with('8') {
                (false, None)
            } else if suffix.starts_with("9")
                || suffix.starts_with("10")
                || suffix.starts_with("11")
                || suffix.starts_with("12")
                || suffix.starts_with("13")
            {
                (true, None)
            } else {
                (false, None)
            }
        }
    };
    (Some(arch), supported, hsa_override)
}

pub fn format_hip_version(ver: i32) -> String {
    if ver <= 0 {
        return String::new();
    }
    if ver >= 10_000_000 {
        let major = ver / 10_000_000;
        let minor = (ver / 100_000) % 100;
        format!("{major}.{minor}")
    } else if ver >= 1000 {
        let major = ver / 1000;
        let minor = (ver / 10) % 100;
        format!("{major}.{minor}")
    } else {
        let major = ver / 100;
        let minor = ver % 100;
        format!("{major}.{minor}")
    }
}

pub fn is_hip_version_supported(ver: i32) -> bool {
    if ver <= 0 {
        return false;
    }
    let major = if ver >= 10_000_000 {
        ver / 10_000_000
    } else if ver >= 1000 {
        ver / 1000
    } else {
        ver / 100
    };
    major >= 5
}

#[allow(dead_code)]
pub fn gfx_target_version_to_arch(val: u64) -> Option<String> {
    if val == 0 {
        return None;
    }
    let major = val / 10000;
    let minor = (val / 100) % 100;
    let stepping = val % 100;
    Some(format!("gfx{major}{minor}{stepping:x}"))
}

fn collect_rocm_roots() -> Vec<PathBuf> {
    let mut roots: Vec<PathBuf> = Vec::new();
    for env_var in ["ROCM_PATH", "HIP_PATH"] {
        if let Ok(val) = std::env::var(env_var) {
            let p = PathBuf::from(val);
            if p.exists() && !roots.contains(&p) {
                roots.push(p);
            }
        }
    }
    #[cfg(windows)]
    {
        let base = Path::new(r"C:\Program Files\AMD\ROCm");
        if let Ok(entries) = std::fs::read_dir(base) {
            let mut dirs: Vec<PathBuf> = entries
                .flatten()
                .map(|e| e.path())
                .filter(|p| p.is_dir())
                .collect();
            dirs.sort();
            dirs.reverse();
            for d in dirs {
                if !roots.contains(&d) {
                    roots.push(d);
                }
            }
        }
    }
    #[cfg(not(windows))]
    {
        let opt = PathBuf::from("/opt/rocm");
        if opt.exists() && !roots.contains(&opt) {
            roots.push(opt);
        }
        if let Ok(entries) = std::fs::read_dir("/opt") {
            let mut dirs: Vec<PathBuf> = entries
                .flatten()
                .map(|e| e.path())
                .filter(|p| {
                    p.is_dir()
                        && p.file_name()
                            .and_then(|n| n.to_str())
                            .map(|s| s.starts_with("rocm-"))
                            .unwrap_or(false)
                })
                .collect();
            dirs.sort();
            dirs.reverse();
            for d in dirs {
                if !roots.contains(&d) {
                    roots.push(d);
                }
            }
        }
    }
    roots
}

fn find_amdhip_dll_candidates() -> Vec<String> {
    let mut out = Vec::new();
    let roots = collect_rocm_roots();
    #[cfg(windows)]
    {
        for root in &roots {
            let bin = root.join("bin");
            for dll in ["amdhip64_7.dll", "amdhip64_6.dll", "amdhip64.dll"] {
                let cand = bin.join(dll);
                if cand.exists() {
                    out.push(cand.to_string_lossy().to_string());
                }
            }
        }
        for dll in ["amdhip64_7.dll", "amdhip64_6.dll", "amdhip64.dll"] {
            out.push(dll.to_string());
            out.push(format!(r"C:\Windows\System32\{dll}"));
        }
    }
    #[cfg(not(windows))]
    {
        for root in &roots {
            let lib = root.join("lib");
            for so in ["libamdhip64.so.7", "libamdhip64.so.6", "libamdhip64.so"] {
                let cand = lib.join(so);
                if cand.exists() {
                    out.push(cand.to_string_lossy().to_string());
                }
            }
        }
        for so in ["libamdhip64.so.7", "libamdhip64.so.6", "libamdhip64.so"] {
            out.push(so.to_string());
        }
    }
    out
}

fn find_hiprtc_dll_candidates() -> Vec<String> {
    let mut out = Vec::new();
    let roots = collect_rocm_roots();
    #[cfg(windows)]
    {
        for root in &roots {
            let bin = root.join("bin");
            if let Ok(entries) = std::fs::read_dir(&bin) {
                let mut matches: Vec<PathBuf> = entries
                    .flatten()
                    .map(|e| e.path())
                    .filter(|p| {
                        p.file_name()
                            .and_then(|n| n.to_str())
                            .map(|s| {
                                let low = s.to_lowercase();
                                low.starts_with("hiprtc")
                                    && !low.contains("builtins")
                                    && low.ends_with(".dll")
                            })
                            .unwrap_or(false)
                    })
                    .collect();
                matches.sort();
                matches.reverse();
                for m in matches {
                    out.push(m.to_string_lossy().to_string());
                }
            }
        }
        for dll in ["hiprtc0702.dll", "hiprtc0604.dll", "hiprtc0602.dll", "hiprtc.dll"] {
            out.push(dll.to_string());
        }
    }
    #[cfg(not(windows))]
    {
        for root in &roots {
            let lib = root.join("lib");
            for so in ["libhiprtc.so.7", "libhiprtc.so.6", "libhiprtc.so"] {
                let cand = lib.join(so);
                if cand.exists() {
                    out.push(cand.to_string_lossy().to_string());
                }
            }
        }
        for so in ["libhiprtc.so.7", "libhiprtc.so.6", "libhiprtc.so"] {
            out.push(so.to_string());
        }
    }
    out
}

fn find_rocm_tool_bins(tool_name: &str) -> Vec<String> {
    let mut out = vec![tool_name.to_string()];
    let roots = collect_rocm_roots();
    #[cfg(windows)]
    {
        let exe = if tool_name.ends_with(".exe") {
            tool_name.to_string()
        } else {
            format!("{tool_name}.exe")
        };
        for root in roots {
            let p = root.join("bin").join(&exe);
            if p.exists() {
                out.push(p.to_string_lossy().to_string());
            }
        }
    }
    #[cfg(not(windows))]
    {
        for root in roots {
            let p = root.join("bin").join(tool_name);
            if p.exists() {
                out.push(p.to_string_lossy().to_string());
            }
        }
    }
    out
}

pub fn parse_hip_info_detailed(text: &str) -> Vec<HipCliDeviceInfo> {
    let mut res = Vec::new();
    let dev_re = regex::Regex::new(r"device#\s*(\d+)").ok();
    let mem_re = regex::Regex::new(r"([\d.]+)\s*(GB|GiB|MB|MiB|bytes|B)?").ok();
    let mut cur_idx: Option<u32> = None;
    let mut cur_name: Option<String> = None;
    let mut cur_vram_mb: Option<u64> = None;
    let mut cur_arch: Option<String> = None;

    let flush = |idx: Option<u32>,
                 name: Option<String>,
                 vram: Option<u64>,
                 arch: Option<String>,
                 out: &mut Vec<HipCliDeviceInfo>| {
        if let (Some(i), Some(n)) = (idx, name) {
            if !n.is_empty() && !is_software_renderer_name(&n) {
                out.push(HipCliDeviceInfo {
                    index: i,
                    name: n,
                    vram_mb: vram.unwrap_or(0),
                    arch,
                });
            }
        }
    };

    for line in text.lines() {
        let t = line.trim();
        if let Some(ref rx) = dev_re {
            if let Some(cap) = rx.captures(t) {
                flush(
                    cur_idx.take(),
                    cur_name.take(),
                    cur_vram_mb.take(),
                    cur_arch.take(),
                    &mut res,
                );
                cur_idx = cap[1].parse::<u32>().ok();
                continue;
            }
        }
        if cur_idx.is_some() {
            if let Some(rest) = t.strip_prefix("Name:") {
                cur_name = Some(rest.trim().to_string());
            } else if let Some(rest) = t.strip_prefix("gcnArchName:") {
                cur_arch = normalize_gfx_arch(rest);
            } else if let Some(rest) = t.strip_prefix("totalGlobalMem:") {
                if let Some(ref rx) = mem_re {
                    if let Some(cap) = rx.captures(rest.trim()) {
                        if let Ok(val) = cap[1].parse::<f64>() {
                            let unit = cap.get(2).map(|m| m.as_str()).unwrap_or("");
                            let mb = match unit {
                                "GB" | "GiB" => (val * 1024.0).round() as u64,
                                "MB" | "MiB" => val.round() as u64,
                                _ if val >= 1_048_576.0 => (val / (1024.0 * 1024.0)).round() as u64,
                                _ => val.round() as u64,
                            };
                            cur_vram_mb = Some(mb);
                        }
                    }
                }
            }
        }
    }
    flush(cur_idx, cur_name, cur_vram_mb, cur_arch, &mut res);
    res
}

pub fn parse_rocminfo_output(text: &str) -> Vec<HipCliDeviceInfo> {
    let mut out = Vec::new();
    let mut is_gpu = false;
    let mut name = String::new();
    let mut marketing = String::new();
    let mut arch: Option<String> = None;
    let mut idx = 0u32;

    let flush = |is_gpu: bool,
                 name: &str,
                 marketing: &str,
                 arch: Option<String>,
                 idx: &mut u32,
                 out: &mut Vec<HipCliDeviceInfo>| {
        if !is_gpu {
            return;
        }
        let chosen = if !marketing.trim().is_empty() {
            marketing.trim().to_string()
        } else {
            name.trim().to_string()
        };
        if !chosen.is_empty() && !is_software_renderer_name(&chosen) {
            out.push(HipCliDeviceInfo {
                index: *idx,
                name: chosen,
                vram_mb: 0,
                arch,
            });
            *idx += 1;
        }
    };

    for line in text.lines() {
        let t = line.trim();
        if t.starts_with("Agent ") {
            flush(is_gpu, &name, &marketing, arch.take(), &mut idx, &mut out);
            is_gpu = false;
            name.clear();
            marketing.clear();
            continue;
        }
        if let Some(rest) = t.strip_prefix("Device Type:") {
            is_gpu = rest.trim().eq_ignore_ascii_case("GPU");
        } else if let Some(rest) = t.strip_prefix("Marketing Name:") {
            marketing = rest.trim().to_string();
        } else if let Some(rest) = t.strip_prefix("Name:") {
            let val = rest.trim();
            if let Some(gfx) = normalize_gfx_arch(val) {
                arch = Some(gfx);
            } else if name.is_empty() {
                name = val.to_string();
            }
        }
    }
    flush(is_gpu, &name, &marketing, arch, &mut idx, &mut out);
    out
}

pub fn parse_rocm_json_detailed(text: &str) -> Vec<HipCliDeviceInfo> {
    let Ok(val) = serde_json::from_str::<serde_json::Value>(text.trim()) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    let items: Vec<(&serde_json::Value, usize)> = if let Some(arr) = val.as_array() {
        arr.iter().enumerate().map(|(i, v)| (v, i)).collect()
    } else if let Some(arr) = val.get("gpu_data").and_then(|v| v.as_array()) {
        arr.iter().enumerate().map(|(i, v)| (v, i)).collect()
    } else if let Some(obj) = val.as_object() {
        obj.values().enumerate().map(|(i, v)| (v, i)).collect()
    } else {
        Vec::new()
    };

    for (entry, fallback_idx) in items {
        let idx = entry
            .get("gpu")
            .and_then(|v| v.as_u64())
            .map(|v| v as u32)
            .unwrap_or(fallback_idx as u32);

        let name = entry
            .pointer("/asic/market_name")
            .or_else(|| entry.pointer("/asic/asic_name"))
            .or_else(|| entry.get("Card Series"))
            .or_else(|| entry.get("Card Model"))
            .or_else(|| entry.get("Product Name"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .trim()
            .to_string();

        let arch = entry
            .pointer("/asic/target_graphics_version")
            .or_else(|| entry.pointer("/asic/gfx_version"))
            .or_else(|| entry.get("GFX Version"))
            .and_then(|v| v.as_str())
            .and_then(normalize_gfx_arch);

        let vram_mb = if let Some(mb_val) = entry.pointer("/vram/size/value").and_then(|v| v.as_u64()) {
            let unit = entry
                .pointer("/vram/size/unit")
                .and_then(|v| v.as_str())
                .unwrap_or("MB");
            match unit {
                "GB" | "GiB" => mb_val * 1024,
                "B" | "bytes" => mb_val / (1024 * 1024),
                _ => mb_val,
            }
        } else if let Some(bytes_str) = entry.get("VRAM Total Memory (B)").and_then(|v| v.as_str()) {
            bytes_str.parse::<u64>().unwrap_or(0) / (1024 * 1024)
        } else if let Some(bytes) = entry.get("VRAM Total Memory (B)").and_then(|v| v.as_u64()) {
            bytes / (1024 * 1024)
        } else {
            0
        };

        if !name.is_empty() && !is_software_renderer_name(&name) {
            out.push(HipCliDeviceInfo {
                index: idx,
                name,
                vram_mb,
                arch,
            });
        }
    }
    out
}

fn probe_hip_native_runtime() -> (Option<i32>, Vec<(u32, String, u64)>) {
    let candidates = find_amdhip_dll_candidates();
    let Some(lib) = DynLib::open_any(&candidates) else {
        return (None, Vec::new());
    };

    type FnHipRuntimeGetVersion = unsafe extern "C" fn(*mut i32) -> i32;
    type FnHipDriverGetVersion = unsafe extern "C" fn(*mut i32) -> i32;
    type FnHipGetDeviceCount = unsafe extern "C" fn(*mut i32) -> i32;
    type FnHipDeviceGetName = unsafe extern "C" fn(*mut c_char, i32, i32) -> i32;
    type FnHipDeviceTotalMem = unsafe extern "C" fn(*mut usize, i32) -> i32;
    type FnHipDeviceGetAttribute = unsafe extern "C" fn(*mut i32, i32, i32) -> i32;

    unsafe {
        let mut runtime_ver: i32 = 0;
        let runtime_ver_opt =
            if let Some(fn_rt) = lib.symbol::<FnHipRuntimeGetVersion>("hipRuntimeGetVersion") {
                if fn_rt(&mut runtime_ver) == 0 && runtime_ver > 0 {
                    Some(runtime_ver)
                } else {
                    None
                }
            } else if let Some(fn_drv) = lib.symbol::<FnHipDriverGetVersion>("hipDriverGetVersion") {
                if fn_drv(&mut runtime_ver) == 0 && runtime_ver > 0 {
                    Some(runtime_ver)
                } else {
                    None
                }
            } else {
                None
            };

        let Some(fn_count) = lib.symbol::<FnHipGetDeviceCount>("hipGetDeviceCount") else {
            return (runtime_ver_opt, Vec::new());
        };
        let mut count: i32 = 0;
        if fn_count(&mut count) != 0 || count <= 0 {
            return (runtime_ver_opt, Vec::new());
        }

        let fn_name = lib.symbol::<FnHipDeviceGetName>("hipDeviceGetName");
        let fn_mem = lib.symbol::<FnHipDeviceTotalMem>("hipDeviceTotalMem");
        let fn_attr = lib.symbol::<FnHipDeviceGetAttribute>("hipDeviceGetAttribute");

        let mut devs = Vec::new();
        for idx in 0..count {
            let mut name = String::new();
            if let Some(get_name) = fn_name {
                let mut buf = [0u8; 256];
                if get_name(buf.as_mut_ptr() as *mut c_char, buf.len() as i32, idx) == 0 {
                    name = CStr::from_ptr(buf.as_ptr() as *const c_char)
                        .to_string_lossy()
                        .trim()
                        .to_string();
                }
            }
            let mut bytes: usize = 0;
            if let Some(get_mem) = fn_mem {
                let _ = get_mem(&mut bytes, idx);
            }
            if let Some(get_attr) = fn_attr {
                // Query integrated flag (16) safely without relying on hipDeviceProp_t struct layout
                let mut _integrated: i32 = 0;
                let _ = get_attr(&mut _integrated, 16, idx);
            }
            if !name.is_empty() && !is_software_renderer_name(&name) {
                devs.push((idx as u32, name, (bytes as u64) / (1024 * 1024)));
            }
        }
        (runtime_ver_opt, devs)
    }
}

fn probe_hip_cli_and_sysfs() -> Vec<HipCliDeviceInfo> {
    let mut merged: Vec<HipCliDeviceInfo> = Vec::new();

    for bin in find_rocm_tool_bins("hipInfo") {
        if let Some((stdout, stderr)) = run_cmd_stdout_stderr(&bin, &[]) {
            let parsed = parse_hip_info_detailed(&format!("{stdout}\n{stderr}"));
            if !parsed.is_empty() {
                merged = parsed;
                break;
            }
        }
    }

    // Try rocminfo if arch is missing or merged is empty
    let need_rocminfo = merged.is_empty() || merged.iter().any(|d| d.arch.is_none());
    if need_rocminfo {
        for bin in find_rocm_tool_bins("rocminfo") {
            if let Some((stdout, _)) = run_cmd_stdout_stderr(&bin, &[]) {
                let parsed = parse_rocminfo_output(&stdout);
                if !parsed.is_empty() {
                    if merged.is_empty() {
                        merged = parsed;
                    } else {
                        for item in parsed {
                            if let Some(existing) = merged.iter_mut().find(|m| m.index == item.index) {
                                if existing.arch.is_none() {
                                    existing.arch = item.arch;
                                }
                            }
                        }
                    }
                    break;
                }
            }
        }
    }

    if merged.is_empty() {
        for (bin, args) in [
            ("amd-smi", &["static", "--asic", "--vram", "--json"][..]),
            ("rocm-smi", &["--showproductname", "--showmeminfo", "vram", "--json"][..]),
        ] {
            for cand in find_rocm_tool_bins(bin) {
                if let Some((stdout, _)) = run_cmd_stdout_stderr(&cand, args) {
                    let parsed = parse_rocm_json_detailed(&stdout);
                    if !parsed.is_empty() {
                        merged = parsed;
                        break;
                    }
                }
            }
            if !merged.is_empty() {
                break;
            }
        }
    }

    #[cfg(target_os = "linux")]
    if Path::new("/dev/kfd").exists() {
        let mut kfd_arches: Vec<String> = Vec::new();
        if let Ok(nodes) = std::fs::read_dir("/sys/class/kfd/kfd/topology/nodes") {
            let mut node_dirs: Vec<PathBuf> = nodes.flatten().map(|e| e.path()).collect();
            node_dirs.sort();
            for node in node_dirs {
                if let Ok(props) = std::fs::read_to_string(node.join("properties")) {
                    let mut gfx_val: Option<u64> = None;
                    let mut simd_count: u64 = 0;
                    for line in props.lines() {
                        if let Some((k, v)) = line.split_once(' ') {
                            if k == "gfx_target_version" {
                                gfx_val = v.trim().parse::<u64>().ok();
                            } else if k == "simd_count" {
                                simd_count = v.trim().parse::<u64>().unwrap_or(0);
                            }
                        }
                    }
                    if simd_count > 0 {
                        if let Some(arch) = gfx_val.and_then(gfx_target_version_to_arch) {
                            kfd_arches.push(arch);
                        }
                    }
                }
            }
        }

        if merged.is_empty() {
            let mut idx = 0u32;
            if let Ok(entries) = std::fs::read_dir("/sys/class/drm") {
                for entry in entries.flatten() {
                    let fname = entry.file_name().to_string_lossy().to_string();
                    if !fname.starts_with("card") || fname.contains('-') {
                        continue;
                    }
                    let dev_dir = entry.path().join("device");
                    let vendor = std::fs::read_to_string(dev_dir.join("vendor")).unwrap_or_default();
                    if vendor.trim().eq_ignore_ascii_case("0x1002") {
                        let vram_bytes = std::fs::read_to_string(dev_dir.join("mem_info_vram_total"))
                            .ok()
                            .and_then(|s| s.trim().parse::<u64>().ok())
                            .unwrap_or(0);
                        let name = std::fs::read_to_string(dev_dir.join("product_name"))
                            .ok()
                            .map(|s| s.trim().to_string())
                            .filter(|s| !s.is_empty())
                            .unwrap_or_else(|| format!("AMD Radeon GPU ({fname})"));
                        let arch = kfd_arches.get(idx as usize).cloned();
                        merged.push(HipCliDeviceInfo {
                            index: idx,
                            name,
                            vram_mb: vram_bytes / (1024 * 1024),
                            arch,
                        });
                        idx += 1;
                    }
                }
            }
        } else {
            for item in &mut merged {
                if item.arch.is_none() {
                    item.arch = kfd_arches.get(item.index as usize).cloned();
                }
            }
        }
    }

    merged
}

pub fn probe_hip_devices() -> Vec<HipProbedDevice> {
    let (runtime_ver_opt, native_devs) = probe_hip_native_runtime();
    let cli_devs = probe_hip_cli_and_sysfs();

    let runtime_version_str = runtime_ver_opt
        .map(format_hip_version)
        .filter(|s| !s.is_empty());
    let runtime_ok = runtime_ver_opt
        .map(is_hip_version_supported)
        .unwrap_or(true);

    let mut out = Vec::new();
    if !native_devs.is_empty() {
        for (idx, name, vram_mb) in native_devs {
            let cli_match = cli_devs.iter().find(|c| c.index == idx);
            let arch_raw = cli_match.and_then(|c| c.arch.as_deref());
            let (arch, arch_supported, hsa_override) = match arch_raw {
                Some(a) => evaluate_hip_arch(a),
                None => (None, true, None),
            };
            let best_vram = cli_match
                .map(|c| c.vram_mb.max(vram_mb))
                .unwrap_or(vram_mb);
            out.push(HipProbedDevice {
                index: idx,
                name,
                vram_mb: best_vram,
                arch,
                runtime_version: runtime_version_str.clone(),
                compute_supported: runtime_ok && arch_supported,
                hsa_override_gfx_version: hsa_override,
            });
        }
    } else if !cli_devs.is_empty() {
        for cli in cli_devs {
            let (arch, arch_supported, hsa_override) = match cli.arch.as_deref() {
                Some(a) => evaluate_hip_arch(a),
                None => (None, true, None),
            };
            out.push(HipProbedDevice {
                index: cli.index,
                name: cli.name,
                vram_mb: cli.vram_mb,
                arch,
                runtime_version: runtime_version_str.clone(),
                compute_supported: runtime_ok && arch_supported,
                hsa_override_gfx_version: hsa_override,
            });
        }
    }
    out
}

// ---------------------------------------------------------------------------
// HIPRTC Contrast-Adaptive Upscaler JIT Compilation & Execution Verification
// ---------------------------------------------------------------------------

const HIP_CAS_UPSCALE_KERNEL: &str = r#"
extern "C" __global__ void izuko_cas_upscale_u8(
    const unsigned char* __restrict__ src,
    unsigned char* __restrict__ dst,
    int src_w, int src_h, int dst_w, int dst_h, float sharpness)
{
    int x = (int)(blockIdx.x * blockDim.x + threadIdx.x);
    int y = (int)(blockIdx.y * blockDim.y + threadIdx.y);
    if (x >= dst_w || y >= dst_h) return;
    float sx = ((float)x + 0.5f) * ((float)src_w / (float)dst_w) - 0.5f;
    float sy = ((float)y + 0.5f) * ((float)src_h / (float)dst_h) - 0.5f;
    int ix = sx < 0.0f ? 0 : (sx >= (float)(src_w - 1) ? src_w - 1 : (int)sx);
    int iy = sy < 0.0f ? 0 : (sy >= (float)(src_h - 1) ? src_h - 1 : (int)sy);
    int ix1 = (ix + 1 < src_w) ? (ix + 1) : ix;
    int iy1 = (iy + 1 < src_h) ? (iy + 1) : iy;
    float fx = sx - (float)ix; if (fx < 0.0f) fx = 0.0f; if (fx > 1.0f) fx = 1.0f;
    float fy = sy - (float)iy; if (fy < 0.0f) fy = 0.0f; if (fy > 1.0f) fy = 1.0f;
    float c00 = (float)src[iy * src_w + ix];
    float c10 = (float)src[iy * src_w + ix1];
    float c01 = (float)src[iy1 * src_w + ix];
    float c11 = (float)src[iy1 * src_w + ix1];
    float base = c00 * (1.0f - fx) * (1.0f - fy) + c10 * fx * (1.0f - fy)
               + c01 * (1.0f - fx) * fy + c11 * fx * fy;
    int xm = ix > 0 ? ix - 1 : ix;
    int ym = iy > 0 ? iy - 1 : iy;
    float l = (float)src[iy * src_w + xm];
    float r = c10;
    float u = (float)src[ym * src_w + ix];
    float d = c01;
    float mn = fminf(fminf(c00, l), fminf(r, fminf(u, d)));
    float mx = fmaxf(fmaxf(c00, l), fmaxf(r, fmaxf(u, d)));
    float amp = sqrtf(fminf(mn, 255.0f - mx) / fmaxf(mx, 1.0f));
    float w = -amp * (0.125f + 0.075f * sharpness);
    float cas = (base + w * (l + r + u + d)) / (1.0f + 4.0f * w);
    int outv = (int)(cas + 0.5f);
    if (outv < 0) outv = 0;
    if (outv > 255) outv = 255;
    dst[y * dst_w + x] = (unsigned char)outv;
}
"#;

static HIPRTC_CACHE: OnceLock<Mutex<HashMap<String, HipComputeVerification>>> = OnceLock::new();

pub fn verify_hiprtc_cas_kernel(
    device_index: u32,
    gcn_arch: Option<&str>,
    hsa_override: Option<&str>,
) -> Result<HipComputeVerification, String> {
    let cache_key = format!(
        "{}:{}",
        device_index,
        gcn_arch.unwrap_or("default")
    );
    let cache = HIPRTC_CACHE.get_or_init(|| Mutex::new(HashMap::new()));
    if let Ok(guard) = cache.lock() {
        if let Some(hit) = guard.get(&cache_key) {
            return Ok(hit.clone());
        }
    }

    if let Some(ovr) = hsa_override {
        if std::env::var_os("HSA_OVERRIDE_GFX_VERSION").is_none() {
            std::env::set_var("HSA_OVERRIDE_GFX_VERSION", ovr);
        }
    }

    let hip_lib = DynLib::open_any(&find_amdhip_dll_candidates())
        .ok_or_else(|| "amdhip64 shared library not found".to_string())?;
    let rtc_lib = DynLib::open_any(&find_hiprtc_dll_candidates())
        .ok_or_else(|| "hiprtc shared library not found".to_string())?;

    type FnHiprtcCreateProgram = unsafe extern "C" fn(
        *mut *mut c_void,
        *const c_char,
        *const c_char,
        i32,
        *const *const c_char,
        *const *const c_char,
    ) -> i32;
    type FnHiprtcCompileProgram =
        unsafe extern "C" fn(*mut c_void, i32, *const *const c_char) -> i32;
    type FnHiprtcGetProgramLogSize = unsafe extern "C" fn(*mut c_void, *mut usize) -> i32;
    type FnHiprtcGetProgramLog = unsafe extern "C" fn(*mut c_void, *mut c_char) -> i32;
    type FnHiprtcGetCodeSize = unsafe extern "C" fn(*mut c_void, *mut usize) -> i32;
    type FnHiprtcGetCode = unsafe extern "C" fn(*mut c_void, *mut c_char) -> i32;
    type FnHiprtcDestroyProgram = unsafe extern "C" fn(*mut *mut c_void) -> i32;

    type FnHipInit = unsafe extern "C" fn(u32) -> i32;
    type FnHipSetDevice = unsafe extern "C" fn(i32) -> i32;
    type FnHipMalloc = unsafe extern "C" fn(*mut *mut c_void, usize) -> i32;
    type FnHipFree = unsafe extern "C" fn(*mut c_void) -> i32;
    type FnHipMemcpy = unsafe extern "C" fn(*mut c_void, *const c_void, usize, i32) -> i32;
    type FnHipModuleLoadData = unsafe extern "C" fn(*mut *mut c_void, *const c_void) -> i32;
    type FnHipModuleUnload = unsafe extern "C" fn(*mut c_void) -> i32;
    type FnHipModuleGetFunction =
        unsafe extern "C" fn(*mut *mut c_void, *mut c_void, *const c_char) -> i32;
    type FnHipModuleLaunchKernel = unsafe extern "C" fn(
        *mut c_void,
        u32,
        u32,
        u32,
        u32,
        u32,
        u32,
        u32,
        *mut c_void,
        *mut *mut c_void,
        *mut *mut c_void,
    ) -> i32;
    type FnHipDeviceSynchronize = unsafe extern "C" fn() -> i32;

    unsafe {
        let rtc_create = rtc_lib
            .symbol::<FnHiprtcCreateProgram>("hiprtcCreateProgram")
            .ok_or("Missing hiprtcCreateProgram")?;
        let rtc_compile = rtc_lib
            .symbol::<FnHiprtcCompileProgram>("hiprtcCompileProgram")
            .ok_or("Missing hiprtcCompileProgram")?;
        let rtc_log_size = rtc_lib.symbol::<FnHiprtcGetProgramLogSize>("hiprtcGetProgramLogSize");
        let rtc_log = rtc_lib.symbol::<FnHiprtcGetProgramLog>("hiprtcGetProgramLog");
        let rtc_code_size = rtc_lib
            .symbol::<FnHiprtcGetCodeSize>("hiprtcGetCodeSize")
            .ok_or("Missing hiprtcGetCodeSize")?;
        let rtc_code = rtc_lib
            .symbol::<FnHiprtcGetCode>("hiprtcGetCode")
            .ok_or("Missing hiprtcGetCode")?;
        let rtc_destroy = rtc_lib.symbol::<FnHiprtcDestroyProgram>("hiprtcDestroyProgram");

        let hip_init = hip_lib
            .symbol::<FnHipInit>("hipInit")
            .ok_or("Missing hipInit")?;
        let hip_set_dev = hip_lib
            .symbol::<FnHipSetDevice>("hipSetDevice")
            .ok_or("Missing hipSetDevice")?;
        let hip_malloc = hip_lib
            .symbol::<FnHipMalloc>("hipMalloc")
            .ok_or("Missing hipMalloc")?;
        let hip_free = hip_lib
            .symbol::<FnHipFree>("hipFree")
            .ok_or("Missing hipFree")?;
        let hip_memcpy = hip_lib
            .symbol::<FnHipMemcpy>("hipMemcpy")
            .ok_or("Missing hipMemcpy")?;
        let hip_mod_load = hip_lib
            .symbol::<FnHipModuleLoadData>("hipModuleLoadData")
            .ok_or("Missing hipModuleLoadData")?;
        let hip_mod_unload = hip_lib.symbol::<FnHipModuleUnload>("hipModuleUnload");
        let hip_mod_func = hip_lib
            .symbol::<FnHipModuleGetFunction>("hipModuleGetFunction")
            .ok_or("Missing hipModuleGetFunction")?;
        let hip_launch = hip_lib
            .symbol::<FnHipModuleLaunchKernel>("hipModuleLaunchKernel")
            .ok_or("Missing hipModuleLaunchKernel")?;
        let hip_sync = hip_lib
            .symbol::<FnHipDeviceSynchronize>("hipDeviceSynchronize")
            .ok_or("Missing hipDeviceSynchronize")?;

        let rc_init = hip_init(0);
        if rc_init != 0 {
            return Err(format!("hipInit failed with code {rc_init}"));
        }
        let rc_dev = hip_set_dev(device_index as i32);
        if rc_dev != 0 {
            return Err(format!("hipSetDevice({device_index}) failed with code {rc_dev}"));
        }

        let src_c = CString::new(HIP_CAS_UPSCALE_KERNEL).map_err(|e| e.to_string())?;
        let name_c = CString::new("izuko_cas.hip").map_err(|e| e.to_string())?;
        let mut prog: *mut c_void = std::ptr::null_mut();
        let rc_create = rtc_create(
            &mut prog,
            src_c.as_ptr(),
            name_c.as_ptr(),
            0,
            std::ptr::null(),
            std::ptr::null(),
        );
        if rc_create != 0 || prog.is_null() {
            return Err(format!("hiprtcCreateProgram failed with code {rc_create}"));
        }

        let arch_opt = gcn_arch
            .and_then(normalize_gfx_arch)
            .and_then(|a| CString::new(format!("--offload-arch={a}")).ok());
        let opt_ptrs: Vec<*const c_char> = arch_opt.iter().map(|c| c.as_ptr()).collect();
        let mut rc_compile = rtc_compile(
            prog,
            opt_ptrs.len() as i32,
            if opt_ptrs.is_empty() {
                std::ptr::null()
            } else {
                opt_ptrs.as_ptr()
            },
        );
        if rc_compile != 0 && !opt_ptrs.is_empty() {
            rc_compile = rtc_compile(prog, 0, std::ptr::null());
        }
        if rc_compile != 0 {
            let mut log_str = String::new();
            if let (Some(get_sz), Some(get_lg)) = (rtc_log_size, rtc_log) {
                let mut sz: usize = 0;
                if get_sz(prog, &mut sz) == 0 && sz > 1 {
                    let mut buf = vec![0u8; sz];
                    if get_lg(prog, buf.as_mut_ptr() as *mut c_char) == 0 {
                        log_str = String::from_utf8_lossy(&buf).to_string();
                    }
                }
            }
            if let Some(destroy) = rtc_destroy {
                let _ = destroy(&mut prog);
            }
            return Err(format!(
                "hiprtcCompileProgram failed ({rc_compile}): {}",
                log_str.trim()
            ));
        }

        let mut code_size: usize = 0;
        let rc_sz = rtc_code_size(prog, &mut code_size);
        if rc_sz != 0 || code_size == 0 {
            if let Some(destroy) = rtc_destroy {
                let _ = destroy(&mut prog);
            }
            return Err(format!("hiprtcGetCodeSize failed ({rc_sz})"));
        }
        let mut code_buf = vec![0u8; code_size];
        let rc_code = rtc_code(prog, code_buf.as_mut_ptr() as *mut c_char);
        if let Some(destroy) = rtc_destroy {
            let _ = destroy(&mut prog);
        }
        if rc_code != 0 {
            return Err(format!("hiprtcGetCode failed ({rc_code})"));
        }

        let mut module: *mut c_void = std::ptr::null_mut();
        let rc_mod = hip_mod_load(&mut module, code_buf.as_ptr() as *const c_void);
        if rc_mod != 0 || module.is_null() {
            return Err(format!("hipModuleLoadData failed ({rc_mod})"));
        }

        let fn_c = CString::new("izuko_cas_upscale_u8").map_err(|e| e.to_string())?;
        let mut func: *mut c_void = std::ptr::null_mut();
        let rc_fn = hip_mod_func(&mut func, module, fn_c.as_ptr());
        if rc_fn != 0 || func.is_null() {
            if let Some(unload) = hip_mod_unload {
                let _ = unload(module);
            }
            return Err(format!("hipModuleGetFunction failed ({rc_fn})"));
        }

        // Run a real 16x16 -> 32x32 contrast-adaptive upscale verification on GPU
        let src_w: i32 = 16;
        let src_h: i32 = 16;
        let dst_w: i32 = 32;
        let dst_h: i32 = 32;
        let sharpness: f32 = 0.65;
        let mut src_host = vec![0u8; (src_w * src_h) as usize];
        for y in 0..src_h {
            for x in 0..src_w {
                src_host[(y * src_w + x) as usize] = if ((x + y) % 2) == 0 { 40 } else { 210 };
            }
        }
        let mut dst_host = vec![0u8; (dst_w * dst_h) as usize];

        let mut d_src: *mut c_void = std::ptr::null_mut();
        let mut d_dst: *mut c_void = std::ptr::null_mut();
        let rc_m1 = hip_malloc(&mut d_src, src_host.len());
        let rc_m2 = hip_malloc(&mut d_dst, dst_host.len());
        if rc_m1 != 0 || rc_m2 != 0 || d_src.is_null() || d_dst.is_null() {
            if !d_src.is_null() {
                let _ = hip_free(d_src);
            }
            if !d_dst.is_null() {
                let _ = hip_free(d_dst);
            }
            if let Some(unload) = hip_mod_unload {
                let _ = unload(module);
            }
            return Err(format!("hipMalloc failed ({rc_m1}, {rc_m2})"));
        }

        const HIP_MEMCPY_HOST_TO_DEVICE: i32 = 1;
        const HIP_MEMCPY_DEVICE_TO_HOST: i32 = 2;

        let rc_h2d = hip_memcpy(
            d_src,
            src_host.as_ptr() as *const c_void,
            src_host.len(),
            HIP_MEMCPY_HOST_TO_DEVICE,
        );
        let mut s_w = src_w;
        let mut s_h = src_h;
        let mut d_w = dst_w;
        let mut d_h = dst_h;
        let mut sharp = sharpness;
        let mut kernel_params: [*mut c_void; 7] = [
            (&mut d_src as *mut *mut c_void) as *mut c_void,
            (&mut d_dst as *mut *mut c_void) as *mut c_void,
            (&mut s_w as *mut i32) as *mut c_void,
            (&mut s_h as *mut i32) as *mut c_void,
            (&mut d_w as *mut i32) as *mut c_void,
            (&mut d_h as *mut i32) as *mut c_void,
            (&mut sharp as *mut f32) as *mut c_void,
        ];

        let rc_launch = if rc_h2d == 0 {
            hip_launch(
                func,
                ((dst_w as u32) + 15) / 16,
                ((dst_h as u32) + 15) / 16,
                1,
                16,
                16,
                1,
                0,
                std::ptr::null_mut(),
                kernel_params.as_mut_ptr(),
                std::ptr::null_mut(),
            )
        } else {
            rc_h2d
        };
        let rc_sync = if rc_launch == 0 { hip_sync() } else { rc_launch };
        let rc_d2h = if rc_sync == 0 {
            hip_memcpy(
                dst_host.as_mut_ptr() as *mut c_void,
                d_dst,
                dst_host.len(),
                HIP_MEMCPY_DEVICE_TO_HOST,
            )
        } else {
            rc_sync
        };

        let _ = hip_free(d_src);
        let _ = hip_free(d_dst);
        if let Some(unload) = hip_mod_unload {
            let _ = unload(module);
        }

        if rc_d2h != 0 {
            return Err(format!("HIP CAS kernel execution failed ({rc_d2h})"));
        }
        let non_zero = dst_host.iter().filter(|&&b| b > 0).count();
        if non_zero == 0 {
            return Err("HIP CAS kernel produced all-zero output".to_string());
        }

        let verified = HipComputeVerification {
            device_index,
            arch: gcn_arch.map(String::from),
            code_bytes: code_size,
            output_samples: non_zero,
        };
        if let Ok(mut guard) = cache.lock() {
            guard.insert(cache_key, verified.clone());
        }
        Ok(verified)
    }
}
