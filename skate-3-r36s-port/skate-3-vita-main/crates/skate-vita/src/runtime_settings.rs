use std::sync::OnceLock;

pub const SETTINGS_PATH: &str = "settings.txt";
pub const DEFAULT_SETTINGS_FILE: &str = if cfg!(feature = "r36s") {
    include_str!("../../../portmaster/skate3/settings.txt")
} else {
    "# Skate 3 runtime settings\nresolution_scale = 1.0\nfps_cap = 0\n"
};

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RuntimeSettings {
    /// Multiplier for 3D scene pixel dimensions (clamped to 0.25..=1.0; default 1.0).
    pub resolution_scale: f32,
    /// Target FPS cap (0 = uncapped; e.g. 30 for a ~33.33 ms frame budget).
    pub fps_cap: u32,
    /// Show the world at a steadied clock, so uneven frame times move things evenly (default off).
    pub smooth_time: bool,
    /// Wait for the screen when showing each frame (default on). Off lets frames through at uneven moments.
    pub vsync: bool,
    /// Cheaper texture filtering: the nearest mip level, not a blend of two (default off).
    pub cheap_filter: bool,
    /// Half precision colour maths in the world shaders (default off).
    pub low_precision: bool,
    /// Largest texture levels left out of big textures, 0 to 2 (default 0).
    pub texture_skip_mips: u32,
}

impl Default for RuntimeSettings {
    fn default() -> Self {
        Self {
            resolution_scale: 1.0,
            fps_cap: 0,
            smooth_time: false,
            vsync: true,
            cheap_filter: false,
            low_precision: false,
            texture_skip_mips: 0,
        }
    }
}

pub fn parse_settings(text: &str) -> RuntimeSettings {
    let mut cfg = RuntimeSettings::default();
    for raw_line in text.lines() {
        let line = raw_line.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        let Some((key, val)) = line.split_once('=') else {
            continue;
        };
        let key = key.trim().to_ascii_lowercase();
        let val = val.trim();
        match key.as_str() {
            "resolution_scale" | "render_scale" | "res_scale" => {
                if let Ok(s) = val.parse::<f32>() {
                    if s.is_finite() {
                        cfg.resolution_scale = s.clamp(0.25, 1.0);
                    }
                }
            }
            "fps_cap" | "frame_cap" | "max_fps" => {
                if let Ok(cap) = val.parse::<u32>() {
                    cfg.fps_cap = cap.min(240);
                }
            }
            "smooth_time" => cfg.smooth_time = matches!(val, "1" | "true" | "on" | "yes"),
            "vsync" | "v-sync" => cfg.vsync = !matches!(val.to_ascii_lowercase().as_str(), "0" | "false" | "off" | "no"),
            "texture_filter" => cfg.cheap_filter = matches!(val.to_ascii_lowercase().as_str(), "fast" | "bilinear" | "cheap"),
            "shader_precision" => cfg.low_precision = matches!(val.to_ascii_lowercase().as_str(), "low" | "half" | "fast"),
            "texture_skip_mips" => {
                if let Ok(n) = val.parse::<u32>() {
                    cfg.texture_skip_mips = n.min(2);
                }
            }
            _ => {}
        }
    }
    cfg
}

#[cfg(feature = "r36s")]
fn has_button_sections(text: &str) -> bool {
    text.lines().any(|line| {
        let line = line.trim();
        line.eq_ignore_ascii_case("[gameplay]") || line.eq_ignore_ascii_case("[menu]")
    })
}

#[cfg(feature = "r36s")]
fn with_render_setting(buttons: &str, scale: f32, fps_cap: u32) -> String {
    format!(
        "{}\n\n# ======================================================================\n#  3D RENDER RESOLUTION & FRAME CAP\n# ======================================================================\n#  Lower values render the 3D scene smaller, then stretch it to the screen.\n#  resolution_scale range: 0.25 to 1.0. Out-of-range numbers are clamped.\n#  fps_cap: 0 = uncapped, or e.g. 30 to pace to ~33.33 ms per frame.\nresolution_scale = {:.2}\nfps_cap = {}\n",
        buttons.trim_end(),
        scale,
        fps_cap
    )
}


pub fn current() -> RuntimeSettings {
    static CFG: OnceLock<RuntimeSettings> = OnceLock::new();
    *CFG.get_or_init(|| match std::fs::read_to_string(SETTINGS_PATH) {
        Ok(text) => {
            let parsed = parse_settings(&text);
            println!(
                "settings.txt: resolution_scale={:.2}; fps_cap={}; smooth_time={}; vsync={}; texture_filter={}; shader_precision={}; texture_skip_mips={}",
                parsed.resolution_scale, parsed.fps_cap, parsed.smooth_time, parsed.vsync,
                if parsed.cheap_filter { "fast" } else { "full" }, if parsed.low_precision { "low" } else { "full" }, parsed.texture_skip_mips
            );
            parsed
        }
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => {
            let _ = std::fs::write(SETTINGS_PATH, DEFAULT_SETTINGS_FILE);
            let def = RuntimeSettings::default();
            println!(
                "settings.txt: wrote default (resolution_scale={:.2}; fps_cap={})",
                def.resolution_scale, def.fps_cap
            );
            def
        },
        Err(_) => RuntimeSettings::default(),
    })
}
