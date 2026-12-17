//! skate vita renderer on vitaGL. vitaGL owns the display; there is
//! no SDL. The pure parts (projection, the Course mesh) build and are tested on the
//! desktop; the GL parts are Vita-only.
/// The shader source named `$n`: Cg for vitaGL, or the GLSL ES that `tools/r36s/cg2gles.py` writes for the R36S.
#[cfg(not(feature = "r36s"))]
macro_rules! shader_text {
    ($n:literal) => {
        include_str!(concat!("../../../shaders/", $n, ".cg"))
    };
}
#[cfg(feature = "r36s")]
macro_rules! shader_text {
    ($n:literal) => {
        include_str!(concat!("../../../shaders_gles/", $n, ".glsl"))
    };
}

pub mod course;
pub mod math;
pub mod spans;
#[cfg(any(target_os = "vita", feature = "r36s"))]
pub mod apt;
#[cfg(any(target_os = "vita", feature = "r36s"))]
pub mod district;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod gl;
#[cfg(any(target_os = "vita", feature = "r36s"))]
pub mod scene;
#[cfg(any(target_os = "vita", feature = "r36s"))]
pub mod ui;
#[cfg(target_os = "vita")]
pub mod vgl;
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
#[path = "vgl_gles.rs"]
pub mod vgl;

/// MAIN memory vitaGL leaves free for everything else. 16 MiB left 10-14 MiB that nothing took (kernel's free size in
/// DownTown, loading and playing): 6 went to the heap, which leaves 4-8.
#[cfg(target_os = "vita")]
const RAM_THRESHOLD: i32 = 10 * 1024 * 1024;

/// Initializes vitaGL (960 × 544, no MSAA, vsync on). Call once before anything else.
#[cfg(target_os = "vita")]
pub fn init() {
    use vgl::*;
    unsafe {
        // Not a success flag: GL_TRUE means a smaller framebuffer than requested.
        if vglInitExtended(0, math::WIDTH, math::HEIGHT, RAM_THRESHOLD, SCE_GXM_MULTISAMPLE_NONE) != GL_FALSE {
            println!("vglInitExtended: fell back to a smaller framebuffer than {}x{}", math::WIDTH, math::HEIGHT);
        }
        vglWaitVblankStart(GL_TRUE);
        glViewport(0, 0, math::WIDTH, math::HEIGHT);
    }
}

/// Shows the frame (waits for vblank); `dialog`: a system dialog (the keyboard) runs and draws over it.
#[cfg(target_os = "vita")]
pub fn swap(dialog: bool) {
    unsafe { vgl::vglSwapBuffers(if dialog { vgl::GL_TRUE } else { vgl::GL_FALSE }) };
}

/// R36S: creates the SDL window and an OpenGL ES 2 context, and letterboxes the 960 x 544 picture (16:9) into
/// whatever the screen is (640 x 480 on the R36S/R36H), rendering at the screen's own resolution.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn init() {
    use std::sync::atomic::Ordering;
    use vgl::*;
    use vita_platform::sdl::*;
    unsafe {
        // SDL_Init(flags) is SDL_InitSubSystem(flags). Through the shared lock: the sim thread may be starting the game
        // controller at this moment (see `init_subsystem`).
        if init_subsystem(SDL_INIT_VIDEO) != 0 {
            panic!("SDL_Init failed: {}", error());
        }
        SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, SDL_GL_CONTEXT_PROFILE_ES);
        SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 2);
        SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 0);
        SDL_GL_SetAttribute(SDL_GL_DEPTH_SIZE, 16);
        SDL_GL_SetAttribute(SDL_GL_STENCIL_SIZE, 8);
        let title = c"Skate 3".as_ptr();
        let window = SDL_CreateWindow(title, SDL_WINDOWPOS_UNDEFINED, SDL_WINDOWPOS_UNDEFINED, 640, 480, SDL_WINDOW_OPENGL | SDL_WINDOW_SHOWN | SDL_WINDOW_FULLSCREEN);
        if window.is_null() {
            panic!("SDL_CreateWindow failed: {}", error());
        }
        let context = SDL_GL_CreateContext(window);
        if context.is_null() {
            panic!("SDL_GL_CreateContext failed: {}", error());
        }
        SDL_ShowCursor(0);
        SDL_GL_SetSwapInterval(1);
        let (mut sw, mut sh) = (640, 480);
        SDL_GL_GetDrawableSize(window, &mut sw, &mut sh);
        // The 3D scene fills the whole screen (4:3 on the R36S's 640 x 480 panel, with a matching projection). The
        // interface keeps the Vita's 960:544 shape, so it stays undistorted: a 16:9 band across the middle.
        let (bw, bh) = (sw, (sw * math::HEIGHT / math::WIDTH).min(sh));
        let (bx, by) = (0, (sh - bh) / 2);
        math::set_aspect(sw as f32 / sh as f32);
        RECTS[0].store(0, Ordering::Relaxed);
        RECTS[1].store(0, Ordering::Relaxed);
        RECTS[2].store(sw, Ordering::Relaxed);
        RECTS[3].store(sh, Ordering::Relaxed);
        RECTS[4].store(bx, Ordering::Relaxed);
        RECTS[5].store(by, Ordering::Relaxed);
        RECTS[6].store(bw, Ordering::Relaxed);
        RECTS[7].store(bh, Ordering::Relaxed);
        glClearColor(0.0, 0.0, 0.0, 1.0);
        for _ in 0..3 {
            glClear(GL_COLOR_BUFFER_BIT);
            SDL_GL_SwapWindow(window);
        }
        WINDOW.store(window, Ordering::Release);
        glEnable(GL_SCISSOR_TEST);
        scene_viewport();
        let (vw, vh, vy) = (bw, bh, by);
        println!("R36S display: {sw}x{sh} screen, 3D full screen, interface {vw}x{vh} at y={vy}");
    }
}

#[cfg(all(feature = "r36s", not(target_os = "vita")))]
static WINDOW: std::sync::atomic::AtomicPtr<core::ffi::c_void> = std::sync::atomic::AtomicPtr::new(core::ptr::null_mut());


/// R36S: [full screen x y w h, interface band x y w h], set by `init`.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
static RECTS: [std::sync::atomic::AtomicI32; 8] = [const { std::sync::atomic::AtomicI32::new(0) }; 8];
/// Whether this frame's buffer has been cleared (by a 3D pass, or by the first interface pass).
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
static CLEARED: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

#[cfg(all(feature = "r36s", not(target_os = "vita")))]
fn use_rect(first: usize) {
    use std::sync::atomic::Ordering::Relaxed;
    let r = |i: usize| RECTS[first + i].load(Relaxed);
    unsafe {
        vgl::glViewport(r(0), r(1), r(2), r(3));
        vgl::glScissor(r(0), r(1), r(2), r(3));
    }
}

/// Call before drawing the 3D scene: the whole screen (R36S); nothing to do on the Vita.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn scene_viewport() {
    CLEARED.store(true, std::sync::atomic::Ordering::Relaxed);
    use_rect(0);
}
/// Call before drawing the interface: the 16:9 band (R36S). A frame with no 3D pass is cleared first, so the
/// bars above and below the band are black rather than stale.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn ui_viewport() {
    if !CLEARED.swap(true, std::sync::atomic::Ordering::Relaxed) {
        use_rect(0);
        unsafe {
            vgl::glClearColor(0.0, 0.0, 0.0, 1.0);
            vgl::glClear(vgl::GL_COLOR_BUFFER_BIT);
        }
    }
    use_rect(4);
}
/// Call before a full-screen overlay (the session-marker return dissolve): the whole screen on the R36S, whatever the
/// frame already drew. It does not touch the frame's cleared flag. Nothing to do on the Vita.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn overlay_viewport() {
    use_rect(0);
}
#[cfg(not(all(feature = "r36s", not(target_os = "vita"))))]
#[inline]
pub fn overlay_viewport() {}
#[cfg(not(all(feature = "r36s", not(target_os = "vita"))))]
#[inline]
pub fn scene_viewport() {}
#[cfg(not(all(feature = "r36s", not(target_os = "vita"))))]
#[inline]
pub fn ui_viewport() {}

/// The size in pixels of the area the 3D scene is drawn into.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn scene_pixels() -> (f32, f32) {
    use std::sync::atomic::Ordering::Relaxed;
    (RECTS[2].load(Relaxed) as f32, RECTS[3].load(Relaxed) as f32)
}
#[cfg(not(all(feature = "r36s", not(target_os = "vita"))))]
pub fn scene_pixels() -> (f32, f32) {
    (math::WIDTH as f32, math::HEIGHT as f32)
}

/// Shows the frame (the swap waits for vblank); `dialog` is the Vita's system keyboard and has no meaning here.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn swap(_dialog: bool) {
    unsafe { vita_platform::sdl::SDL_GL_SwapWindow(WINDOW.load(std::sync::atomic::Ordering::Acquire)) };
    CLEARED.store(false, std::sync::atomic::Ordering::Relaxed);
}

/// Frame read-back (photos, replay thumbnails) is not available in the R36S build.
#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn read_rgba(_rgba: &mut Vec<u8>) -> bool {
    false
}

#[cfg(all(feature = "r36s", not(target_os = "vita")))]
pub fn screenshot_bmp() -> Vec<u8> {
    Vec::new()
}

#[cfg(target_os = "vita")]
/// The frame buffer as RGBA8, opaque (alpha 255), bottom row first (GL's order): `WIDTH` x `HEIGHT`, into `rgba`, which
/// keeps its capacity. False when it has too little and the heap has no block that large: the callers can go without,
/// and aborting is not worth a picture.
pub fn read_rgba(rgba: &mut Vec<u8>) -> bool {
    use vgl::*;
    let (w, h) = (math::WIDTH as usize, math::HEIGHT as usize);
    rgba.clear();
    if rgba.try_reserve_exact(w * h * 4).is_err() {
        return false;
    }
    rgba.resize(w * h * 4, 0u8);
    unsafe { glReadPixels(0, 0, w as GLsizei, h as GLsizei, GL_RGBA, GL_UNSIGNED_BYTE, rgba.as_mut_ptr().cast()) };
    for px in rgba.chunks_exact_mut(4) {
        px[3] = 255;
    }
    true
}

#[cfg(target_os = "vita")]
/// The frame buffer as a 24-bit BMP (what is on screen after the last draw, 960 x 544). Rows are
/// kept in the order GL returns them (bottom row first), which is a BMP's own order.
pub fn screenshot_bmp() -> Vec<u8> {
    use vgl::*;
    let (w, h) = (math::WIDTH as usize, math::HEIGHT as usize);
    let mut rgba = vec![0u8; w * h * 4];
    unsafe { glReadPixels(0, 0, w as GLsizei, h as GLsizei, GL_RGBA, GL_UNSIGNED_BYTE, rgba.as_mut_ptr().cast()) };
    let row = (w * 3 + 3) & !3;
    let size = 54 + row * h;
    let mut out = Vec::with_capacity(size);
    out.extend_from_slice(b"BM");
    out.extend_from_slice(&(size as u32).to_le_bytes());
    out.extend_from_slice(&[0; 4]);
    out.extend_from_slice(&54u32.to_le_bytes());
    out.extend_from_slice(&40u32.to_le_bytes());
    out.extend_from_slice(&(w as i32).to_le_bytes());
    out.extend_from_slice(&(h as i32).to_le_bytes());
    out.extend_from_slice(&1u16.to_le_bytes());
    out.extend_from_slice(&24u16.to_le_bytes());
    out.extend_from_slice(&[0; 24]);
    for y in 0..h {
        let line = &rgba[y * w * 4..(y + 1) * w * 4];
        for px in line.chunks_exact(4) {
            out.extend_from_slice(&[px[2], px[1], px[0]]);
        }
        out.resize(54 + (y + 1) * row, 0);
    }
    out
}
