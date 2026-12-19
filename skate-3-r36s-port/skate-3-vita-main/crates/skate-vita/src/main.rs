/// The game's data folder: the Vita's memory card path, or `skatevita/` next to the binary on the R36S (the
/// PortMaster launcher runs the game from the port folder).
#[cfg(not(feature = "r36s"))]
macro_rules! data {
    ($s:literal) => {
        concat!("ux0:data/SKATEVITA", $s)
    };
}
#[cfg(feature = "r36s")]
macro_rules! data {
    ($s:literal) => {
        concat!("skatevita", $s)
    };
}

#[cfg(any(target_os = "vita", feature = "r36s"))]
mod app;
#[cfg(all(any(target_os = "vita", feature = "r36s"), feature = "replay"))]
mod autoplay;
#[cfg(all(any(target_os = "vita", feature = "r36s"), feature = "soak"))]
mod soak;
#[cfg(all(any(target_os = "vita", feature = "r36s"), feature = "stream-bench"))]
mod stream_bench;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod lab;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod packs;
mod dropper;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod parks;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod fe_menus;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod retail_hud;
mod alloc;
mod audio;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod retail_audio;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod district_stream;
mod memory_budget;
mod hud;
mod menu;
mod button_icons;
mod replay_camera;
mod session_replay;
mod world_replay;
mod teleporters;
mod teleporter_icons;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod called_trails;
#[cfg(any(target_os = "vita", feature = "r36s"))]
mod colour_grade;
mod settings;
mod runtime_settings;
mod career;
mod progression;
mod skaters;
mod cac_preview;
mod cas_look;
mod vita_menus;
mod trick_demo;
mod skin;
#[cfg(feature = "stage-profile")]
mod span_profile;

/// Small blocks are cached per thread: no lock on the hot path (see `alloc.rs`).
#[cfg(target_os = "vita")]
#[global_allocator]
static ALLOC: alloc::Cached = alloc::Cached;

#[cfg(target_os = "vita")]
use vita_newlib_shims as _;

// Memory layout. Stack, newlib heap and sceLibc heap all live in MAIN.
#[cfg(target_os = "vita")]
#[used]
#[unsafe(export_name = "sceUserMainThreadStackSize")]
pub static STACK: u32 = 2 * 1024 * 1024;
#[cfg(target_os = "vita")]
#[used]
#[unsafe(export_name = "_newlib_heap_size_user")]
pub static HEAP: u32 = 310 * 1024 * 1024;
#[cfg(target_os = "vita")]
#[used]
#[unsafe(export_name = "sceLibcHeapSize")]
pub static LIBC: u32 = 8 * 1024 * 1024;

#[cfg(any(target_os = "vita", feature = "r36s"))]
fn main() {
    // The 3D view of the live simulation, with the input lab one chord away,
    // and the game loop.
    #[cfg(feature = "stage-profile")]
    span_profile::install();
    app::run();
}

#[cfg(not(any(target_os = "vita", feature = "r36s")))]
fn main() {
    println!(
        "skate vita {}: this binary runs on the PS Vita; build it with `cargo vita build vpk -- --release`",
        env!("CARGO_PKG_VERSION")
    );
}
