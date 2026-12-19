//! The R36S (aarch64 Linux, SDL2) behind the same API as the Vita's `vita` module: pad polling, audio output,
//! thread placement and memory figures. The handheld has no touch panels and no stick clicks, so the Vita's
//! touch zones are replaced as follows (see `controls.rs` for the mapping that consumes this):
//!
//! The default layout (every button mapping editable in the player's `settings.txt`, see `layout.rs`): L1 / R1 are LB / RB,
//! L2 / R2 are LT / RT, and Select + L1 / Select + R1 are L3 / R3 (the bail chord needs LT + RT + L3 + R3).
use crate::controls::{self, Area, Pad, Settings, Touch, sce};
use crate::sdl::{self, *};
use skate_core::input::xbox::XboxState;
use crate::layout::{self, Layout, Phys, Section};
use std::sync::atomic::AtomicU8;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicPtr, Ordering};

/// Most touches either panel reports at once (kept for API parity; this device reports none).
pub const MAX_TOUCHES: usize = 8;

/// One input sample: the pad (and, on the Vita, the touches).
#[derive(Clone, Copy, Debug)]
pub struct Sample {
    pub pad: Pad,
    pub front: [Touch; MAX_TOUCHES],
    pub front_count: usize,
    pub rear: [Touch; MAX_TOUCHES],
    pub rear_count: usize,
}
impl Sample {
    pub fn front(&self) -> &[Touch] {
        &self.front[..self.front_count]
    }
    pub fn rear(&self) -> &[Touch] {
        &self.rear[..self.rear_count]
    }
}

static CONTROLLER: AtomicPtr<core::ffi::c_void> = AtomicPtr::new(core::ptr::null_mut());

/// Opens the first game controller (PortMaster's launch script exports `SDL_GAMECONTROLLERCONFIG`).
fn controller() -> *mut core::ffi::c_void {
    let current = CONTROLLER.load(Ordering::Acquire);
    if !current.is_null() {
        return current;
    }
    unsafe {
        sdl::init_subsystem(SDL_INIT_JOYSTICK | SDL_INIT_GAMECONTROLLER);
        for index in 0..SDL_NumJoysticks() {
            if SDL_IsGameController(index) != 0 {
                let c = SDL_GameControllerOpen(index);
                if !c.is_null() {
                    CONTROLLER.store(c, Ordering::Release);
                    return c;
                }
            }
        }
    }
    core::ptr::null_mut()
}

/// The player's combined button and render settings file, next to the binary in the port folder.
pub const CONTROLS_PATH: &str = "settings.txt";

static LAYOUT: OnceLock<Layout> = OnceLock::new();
static ACTIVE_SECTION: AtomicU8 = AtomicU8::new(0);

pub fn set_layout_section(section: Section) {
    let code = match section {
        Section::Gameplay => 0,
        Section::Menu => 1,
    };
    ACTIVE_SECTION.store(code, Ordering::Release);
}

fn active_section() -> Section {
    match ACTIVE_SECTION.load(Ordering::Acquire) {
        1 => Section::Menu,
        _ => Section::Gameplay,
    }
}

/// The layout: `settings.txt` if it is there (a line that cannot be used is skipped and logged). Only when there is
/// no file is the default written; a file that cannot be read is left alone.
fn layout() -> &'static Layout {
    LAYOUT.get_or_init(|| {
        let folder = std::env::current_dir().map(|d| d.display().to_string()).unwrap_or_default();
        let text = match std::fs::read(CONTROLS_PATH) {
            Ok(bytes) => {
                println!("controls: layout read from {folder}/{CONTROLS_PATH}");
                layout::decode(&bytes)
            }
            Err(e) => {
                if e.kind() == std::io::ErrorKind::NotFound {
                    match std::fs::write(CONTROLS_PATH, layout::DEFAULT_FILE) {
                        Ok(()) => println!("controls: wrote the default layout to {folder}/{CONTROLS_PATH}"),
                        Err(e) => println!("controls: could not write {CONTROLS_PATH}: {e}"),
                    }
                } else {
                    println!("controls: could not read {CONTROLS_PATH}: {e} (using the default, file left alone)");
                }
                // The same layout as the written file, so the first start plays like every later one.
                layout::DEFAULT_FILE.to_owned()
            }
        };
        let (layout, warnings) = Layout::parse(&text);
        for warning in warnings {
            println!("controls: {CONTROLS_PATH} {warning} (skipped)");
        }
        layout
    })
}

/// The pad alone: SDL's controller state in the Vita's `SceCtrlData` layout, through the player's button layout.
pub fn pad() -> Pad {
    let layout = layout();
    let c = controller();
    if c.is_null() {
        return Pad::default();
    }
    unsafe {
        SDL_GameControllerUpdate();
        let held = |b: i32| SDL_GameControllerGetButton(c, b) != 0;
        let stick = |a: i32| ((i32::from(SDL_GameControllerGetAxis(c, a)) >> 8) + 128).clamp(0, 255) as u8;
        // L2 / R2 are analog triggers on some devices, buttons on the R36S (reported as a full axis).
        let trigger = |a: i32| SDL_GameControllerGetAxis(c, a) > 8000;
        let mut down = [false; layout::COUNT];
        for (phys, on) in [
            (Phys::A, held(button::A)),
            (Phys::B, held(button::B)),
            (Phys::X, held(button::X)),
            (Phys::Y, held(button::Y)),
            (Phys::L1, held(button::LEFTSHOULDER)),
            (Phys::R1, held(button::RIGHTSHOULDER)),
            (Phys::L2, trigger(axis::TRIGGERLEFT)),
            (Phys::R2, trigger(axis::TRIGGERRIGHT)),
            (Phys::Start, held(button::START)),
            (Phys::Select, held(button::BACK)),
            (Phys::Up, held(button::DPAD_UP)),
            (Phys::Down, held(button::DPAD_DOWN)),
            (Phys::Left, held(button::DPAD_LEFT)),
            (Phys::Right, held(button::DPAD_RIGHT)),
            (Phys::L3, held(button::LEFTSTICK)),
            (Phys::R3, held(button::RIGHTSTICK)),
        ] {
            down[phys as usize] = on;
        }
        Pad {
            buttons: layout.apply(active_section(), &down),
            lx: stick(axis::LEFTX),
            ly: stick(axis::LEFTY),
            rx: stick(axis::RIGHTX),
            ry: stick(axis::RIGHTY),
        }
    }
}

/// Pad input for the controls mapping.
pub struct Input {
    pub front_area: Area,
    pub rear_area: Area,
}
impl Input {
    pub fn new() -> Self {
        controller();
        layout(); // reads (or writes) settings.txt now, so the player has the file after the first start
        let area = Area { min_x: 0, min_y: 0, max_x: 1, max_y: 1 };
        Self { front_area: area, rear_area: area }
    }

    /// The latest pad state (non-blocking; call once per sim tick).
    pub fn poll(&self) -> Sample {
        Sample {
            pad: pad(),
            front: [Touch { x: 0, y: 0 }; MAX_TOUCHES],
            front_count: 0,
            rear: [Touch { x: 0, y: 0 }; MAX_TOUCHES],
            rear_count: 0,
        }
    }

    /// The controls mapping of a sample.
    pub fn xbox(&self, sample: &Sample, settings: &Settings) -> XboxState {
        controls::map(sample.pad, sample.front(), self.front_area, sample.rear(), self.rear_area, settings)
    }
}
impl Default for Input {
    fn default() -> Self {
        Self::new()
    }
}

/// The Vita's benchmark clocks have no equivalent here: the governor decides. Returns zeros.
pub fn set_clocks() -> [i32; 4] {
    [0; 4]
}

unsafe extern "C" {
    fn sched_setaffinity(pid: i32, size: usize, mask: *const u64) -> i32;
}

fn affinity(mask: u64) -> i32 {
    unsafe { sched_setaffinity(0, 8, &mask) }
}

/// Pins the calling thread to one core (the R36S has four; the Vita's 0-2 map straight on).
pub fn pin_current_thread(core: u32) -> i32 {
    affinity(1u64 << (core & 3))
}

/// Lets the calling thread run on any of `cores`.
pub fn allow_current_thread_on(cores: &[u32]) -> i32 {
    affinity(cores.iter().fold(0u64, |m, &c| m | 1u64 << (c & 3)))
}

/// The Vita's 64-191 priority scale does not exist here; threads keep the default priority.
pub fn set_current_thread_priority(_priority: i32) -> i32 {
    0
}

/// Nothing to reset: PortMaster's launcher keeps the screen on.
pub fn keep_awake() {}

/// The Vita's FPSCR (0 = IEEE mode); there is nothing to read on aarch64 Linux.
pub fn fpscr() -> u32 {
    0
}

/// Audio output frames per buffer (5.3 ms at 48 kHz).
pub const AUDIO_FRAMES: usize = 256;
pub const AUDIO_RATE: u32 = 48_000;

type Fill = Box<dyn FnMut(&mut [i16]) + Send>;

unsafe extern "C" fn audio_callback(userdata: *mut core::ffi::c_void, stream: *mut u8, len: i32) {
    let fill = unsafe { &mut *(userdata as *mut Fill) };
    let samples = unsafe { core::slice::from_raw_parts_mut(stream.cast::<i16>(), len as usize / 2) };
    // `fill` writes AUDIO_FRAMES stereo frames per call; SDL may ask for a multiple.
    for chunk in samples.chunks_mut(AUDIO_FRAMES * 2) {
        if chunk.len() == AUDIO_FRAMES * 2 {
            fill(chunk);
        } else {
            let mut tmp = [0i16; AUDIO_FRAMES * 2];
            fill(&mut tmp);
            chunk.copy_from_slice(&tmp[..chunk.len()]);
        }
    }
}

/// Starts audio: 48 kHz stereo 16-bit through SDL; `fill` writes `AUDIO_FRAMES` interleaved stereo frames per
/// call. Returns false if the device did not open.
pub fn start_audio(fill: impl FnMut(&mut [i16]) + Send + 'static) -> bool {
    unsafe {
        if sdl::init_subsystem(SDL_INIT_AUDIO) != 0 {
            println!("SDL audio init failed: {}", sdl::error());
            return false;
        }
        // Leaked on purpose: the callback runs for the life of the process.
        let state: *mut Fill = Box::into_raw(Box::new(Box::new(fill) as Fill));
        let desired = SDL_AudioSpec {
            freq: AUDIO_RATE as i32,
            format: AUDIO_S16SYS,
            channels: 2,
            silence: 0,
            samples: AUDIO_FRAMES as u16 * 2,
            padding: 0,
            size: 0,
            callback: Some(audio_callback),
            userdata: state.cast(),
        };
        let mut obtained: SDL_AudioSpec = core::mem::zeroed();
        let dev = SDL_OpenAudioDevice(core::ptr::null(), 0, &desired, &mut obtained, 0);
        if dev == 0 {
            println!("SDL_OpenAudioDevice failed: {}", sdl::error());
            return false;
        }
        SDL_PauseAudioDevice(dev, 0);
        true
    }
}

/// Memory figures from /proc: (bytes in use, arena size, bytes free, free chunks).
pub fn heap_detail() -> (usize, usize, usize, usize) {
    let kb = |text: &str, key: &str| {
        text.lines()
            .find(|l| l.starts_with(key))
            .and_then(|l| l.split_whitespace().nth(1))
            .and_then(|v| v.parse::<usize>().ok())
            .unwrap_or(0)
            * 1024
    };
    let status = std::fs::read_to_string("/proc/self/status").unwrap_or_default();
    let info = std::fs::read_to_string("/proc/meminfo").unwrap_or_default();
    let rss = kb(&status, "VmRSS:");
    (rss, rss, kb(&info, "MemAvailable:"), 0)
}

/// (bytes in use, arena size) of this process.
pub fn heap() -> (usize, usize) {
    let (used, arena, _, _) = heap_detail();
    (used, arena)
}

/// The system's available memory: (RAM, 0, 0) (the Vita's CDRAM and contiguous pools do not exist here).
pub fn free_memory() -> (usize, usize, usize) {
    (heap_detail().2, 0, 0)
}
