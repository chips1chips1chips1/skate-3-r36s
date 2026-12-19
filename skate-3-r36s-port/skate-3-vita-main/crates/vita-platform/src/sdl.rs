//! The few SDL2 entry points the R36S build uses, declared by hand (as `vgl.rs` does for vitaGL), so the
//! build needs no `sdl2` crate and links the SDL2 that PortMaster provides.
#![allow(non_camel_case_types, non_snake_case, dead_code)]
use core::ffi::{c_char, c_int, c_void};

pub const SDL_INIT_AUDIO: u32 = 0x0000_0010;
pub const SDL_INIT_VIDEO: u32 = 0x0000_0020;
pub const SDL_INIT_JOYSTICK: u32 = 0x0000_0200;
pub const SDL_INIT_GAMECONTROLLER: u32 = 0x0000_2000;

pub const SDL_GL_RED_SIZE: c_int = 0;
pub const SDL_GL_GREEN_SIZE: c_int = 1;
pub const SDL_GL_BLUE_SIZE: c_int = 2;
pub const SDL_GL_DEPTH_SIZE: c_int = 6;
pub const SDL_GL_STENCIL_SIZE: c_int = 7;
pub const SDL_GL_CONTEXT_MAJOR_VERSION: c_int = 17;
pub const SDL_GL_CONTEXT_MINOR_VERSION: c_int = 18;
pub const SDL_GL_CONTEXT_PROFILE_MASK: c_int = 21;
pub const SDL_GL_CONTEXT_PROFILE_ES: c_int = 0x0004;

pub const SDL_WINDOW_FULLSCREEN: u32 = 0x0000_0001;
pub const SDL_WINDOW_OPENGL: u32 = 0x0000_0002;
pub const SDL_WINDOW_SHOWN: u32 = 0x0000_0004;
pub const SDL_WINDOWPOS_UNDEFINED: c_int = 0x1FFF_0000;

pub const SDL_QUIT: u32 = 0x100;
pub const AUDIO_S16SYS: u16 = 0x8010;

/// `SDL_GameControllerButton`
pub mod button {
    pub const A: i32 = 0;
    pub const B: i32 = 1;
    pub const X: i32 = 2;
    pub const Y: i32 = 3;
    pub const BACK: i32 = 4;
    pub const START: i32 = 6;
    pub const LEFTSTICK: i32 = 7;
    pub const RIGHTSTICK: i32 = 8;
    pub const LEFTSHOULDER: i32 = 9;
    pub const RIGHTSHOULDER: i32 = 10;
    pub const DPAD_UP: i32 = 11;
    pub const DPAD_DOWN: i32 = 12;
    pub const DPAD_LEFT: i32 = 13;
    pub const DPAD_RIGHT: i32 = 14;
}
/// `SDL_GameControllerAxis`
pub mod axis {
    pub const LEFTX: i32 = 0;
    pub const LEFTY: i32 = 1;
    pub const RIGHTX: i32 = 2;
    pub const RIGHTY: i32 = 3;
    pub const TRIGGERLEFT: i32 = 4;
    pub const TRIGGERRIGHT: i32 = 5;
}

pub type AudioCallback = unsafe extern "C" fn(userdata: *mut c_void, stream: *mut u8, len: c_int);

#[repr(C)]
pub struct SDL_AudioSpec {
    pub freq: c_int,
    pub format: u16,
    pub channels: u8,
    pub silence: u8,
    pub samples: u16,
    pub padding: u16,
    pub size: u32,
    pub callback: Option<AudioCallback>,
    pub userdata: *mut c_void,
}

/// Starts SDL subsystems one caller at a time. SDL2's start-up is not thread-safe, and two threads start it at once:
/// the main thread starts video while the sim thread starts the game controller. On Linux both paths load libudev
/// through `SDL_UDEV_Init`, which publishes its state before the library's functions are resolved, so the thread that
/// comes second can call a null function pointer (a crash at address 0 right after launch, seen on the RG34XX SP).
/// Every `SDL_Init` / `SDL_InitSubSystem` call goes through here.
pub fn init_subsystem(flags: u32) -> c_int {
    static LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());
    let _one_at_a_time = LOCK.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    unsafe { SDL_InitSubSystem(flags) }
}

#[link(name = "SDL2")]
unsafe extern "C" {
    pub fn SDL_Init(flags: u32) -> c_int;
    pub fn SDL_InitSubSystem(flags: u32) -> c_int;
    pub fn SDL_Quit();
    pub fn SDL_GetError() -> *const c_char;
    pub fn SDL_SetHint(name: *const c_char, value: *const c_char) -> c_int;
    pub fn SDL_ShowCursor(toggle: c_int) -> c_int;
    pub fn SDL_PumpEvents();
    /// `event` is an `SDL_Event` (56 bytes); its first u32 is the type.
    pub fn SDL_PollEvent(event: *mut [u8; 56]) -> c_int;

    pub fn SDL_GL_SetAttribute(attr: c_int, value: c_int) -> c_int;
    pub fn SDL_CreateWindow(title: *const c_char, x: c_int, y: c_int, w: c_int, h: c_int, flags: u32) -> *mut c_void;
    pub fn SDL_GL_CreateContext(window: *mut c_void) -> *mut c_void;
    pub fn SDL_GL_MakeCurrent(window: *mut c_void, context: *mut c_void) -> c_int;
    pub fn SDL_GL_SetSwapInterval(interval: c_int) -> c_int;
    pub fn SDL_GL_SwapWindow(window: *mut c_void);
    pub fn SDL_GL_GetDrawableSize(window: *mut c_void, w: *mut c_int, h: *mut c_int);

    pub fn SDL_NumJoysticks() -> c_int;
    pub fn SDL_IsGameController(index: c_int) -> c_int;
    pub fn SDL_GameControllerOpen(index: c_int) -> *mut c_void;
    pub fn SDL_GameControllerUpdate();
    /// The controller's mapping string (SDL allocates it; we read it once and keep it).
    pub fn SDL_GameControllerGetButton(controller: *mut c_void, button: c_int) -> u8;
    pub fn SDL_GameControllerGetAxis(controller: *mut c_void, axis: c_int) -> i16;

    pub fn SDL_OpenAudioDevice(
        device: *const c_char,
        iscapture: c_int,
        desired: *const SDL_AudioSpec,
        obtained: *mut SDL_AudioSpec,
        allowed_changes: c_int,
    ) -> u32;
    pub fn SDL_PauseAudioDevice(dev: u32, pause_on: c_int);
}

/// The last SDL error as a string.
pub fn error() -> String {
    unsafe { std::ffi::CStr::from_ptr(SDL_GetError()).to_string_lossy().into_owned() }
}
