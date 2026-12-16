//! The R36S (aarch64 Linux, SDL2) behind the same API as the Vita's `vita` module: pad polling, audio output,
//! thread placement and memory figures. The handheld has no touch panels and no stick clicks, so the Vita's
//! touch zones are replaced as follows (see `controls.rs` for the mapping that consumes this):
//!
//! | R36S | Reported as |
//! |---|---|
//! | L1 / R1 | `L1` / `R1` (LB / RB) |
//! | L2 / R2 | `LTRIGGER` / `RTRIGGER` (LT / RT) |
//! | Select + L1 / Select + R1 | `L3` / `R3` (the bail chord needs LT + RT + L3 + R3) |
use crate::controls::{self, Area, Pad, Settings, Touch, sce};
use crate::sdl::{self, *};
use skate_core::input::xbox::XboxState;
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
        SDL_InitSubSystem(SDL_INIT_JOYSTICK | SDL_INIT_GAMECONTROLLER);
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

/// The pad alone: SDL's controller state in the Vita's `SceCtrlData` layout.
pub fn pad() -> Pad {
    let c = controller();
    if c.is_null() {
        return Pad::default();
    }
    unsafe {
        SDL_GameControllerUpdate();
        let held = |b: i32| SDL_GameControllerGetButton(c, b) != 0;
        let stick = |a: i32| ((i32::from(SDL_GameControllerGetAxis(c, a)) >> 8) + 128).clamp(0, 255) as u8;
        let trigger = |a: i32| SDL_GameControllerGetAxis(c, a) > 8000;
        let chord = held(button::BACK);
        let mut buttons = 0u32;
        let mut set = |on: bool, bit: u32| {
            if on {
                buttons |= bit;
            }
        };
        set(held(button::A), sce::CROSS);
        set(held(button::B), sce::CIRCLE);
        set(held(button::X), sce::SQUARE);
        set(held(button::Y), sce::TRIANGLE);
        set(held(button::START), sce::START);
        set(held(button::DPAD_UP), sce::UP);
        set(held(button::DPAD_DOWN), sce::DOWN);
        set(held(button::DPAD_LEFT), sce::LEFT);
        set(held(button::DPAD_RIGHT), sce::RIGHT);
        // Select alone is Select; Select + a shoulder is a stick click (the device has none).
        set(chord && !held(button::LEFTSHOULDER) && !held(button::RIGHTSHOULDER), sce::SELECT);
        set(chord && held(button::LEFTSHOULDER), sce::L3);
        set(chord && held(button::RIGHTSHOULDER), sce::R3);
        set(!chord && held(button::LEFTSHOULDER), sce::L1);
        set(!chord && held(button::RIGHTSHOULDER), sce::R1);
        // Real stick clicks, where a controller has them.
        set(held(button::LEFTSTICK), sce::L3);
        set(held(button::RIGHTSTICK), sce::R3);
        // L2 / R2 are analog triggers on some devices, buttons on the R36S (reported as a full axis).
        set(trigger(axis::TRIGGERLEFT), sce::LTRIGGER);
        set(trigger(axis::TRIGGERRIGHT), sce::RTRIGGER);
        Pad {
            buttons,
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
        if SDL_InitSubSystem(SDL_INIT_AUDIO) != 0 {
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
