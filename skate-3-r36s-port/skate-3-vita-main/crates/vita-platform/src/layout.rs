//! The R36S button layout: which console button gives which game button, read from `settings.txt` (the file's own
//! comments are the player's key). Pure logic with no SDL, so it is tested on any machine.
//!
//! Supports `[gameplay]` and `[menu]` sections. Each mapping line is `YOUR BUTTON = GAME BUTTON`, or
//! `HELD+PRESSED = GAME BUTTON` for a combo. The game buttons are the Xbox 360 controller's (what Skate 3 was
//! made for); here they become the Vita's `SceCtrlData` bits, which `controls.rs` maps back to an Xbox state:
//! A = cross, B = circle, X = square, Y = triangle, LB/RB = L1/R1, LT/RT = the triggers.
use crate::controls::sce;

/// Every console button the layout can use.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Phys {
    A,
    B,
    X,
    Y,
    L1,
    R1,
    L2,
    R2,
    Start,
    Select,
    Up,
    Down,
    Left,
    Right,
    L3,
    R3,
}
pub const COUNT: usize = 16;

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Section {
    Gameplay,
    Menu,
}

impl Phys {
    pub const ALL: [Phys; COUNT] = [
        Phys::A,
        Phys::B,
        Phys::X,
        Phys::Y,
        Phys::L1,
        Phys::R1,
        Phys::L2,
        Phys::R2,
        Phys::Start,
        Phys::Select,
        Phys::Up,
        Phys::Down,
        Phys::Left,
        Phys::Right,
        Phys::L3,
        Phys::R3,
    ];

    fn from_name(name: &str) -> Option<Phys> {
        Some(match name {
            "A" => Phys::A,
            "B" => Phys::B,
            "X" => Phys::X,
            "Y" => Phys::Y,
            "L1" => Phys::L1,
            "R1" => Phys::R1,
            "L2" => Phys::L2,
            "R2" => Phys::R2,
            "START" => Phys::Start,
            "SELECT" | "BACK" => Phys::Select,
            "UP" => Phys::Up,
            "DOWN" => Phys::Down,
            "LEFT" => Phys::Left,
            "RIGHT" => Phys::Right,
            "L3" => Phys::L3,
            "R3" => Phys::R3,
            _ => return None,
        })
    }
}

/// A game (Xbox) button's name as the Vita pad bit the rest of the game reads; `NONE` is no bit.
fn game_button(name: &str) -> Option<u32> {
    Some(match name {
        "A" => sce::CROSS,
        "B" => sce::CIRCLE,
        "X" => sce::SQUARE,
        "Y" => sce::TRIANGLE,
        "LB" => sce::L1,
        "RB" => sce::R1,
        "LT" => sce::LTRIGGER,
        "RT" => sce::RTRIGGER,
        "START" => sce::START,
        "BACK" | "SELECT" => sce::SELECT,
        "UP" => sce::UP,
        "DOWN" => sce::DOWN,
        "LEFT" => sce::LEFT,
        "RIGHT" => sce::RIGHT,
        "L3" => sce::L3,
        "R3" => sce::R3,
        "NONE" | "NOTHING" | "OFF" => 0,
        _ => return None,
    })
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ModeLayout {
    /// The pad bits each console button gives on its own, indexed like `Phys::ALL`.
    singles: [u32; COUNT],
    /// Combos: (held, pressed, bits). While both are down, neither gives its single bits.
    chords: Vec<(Phys, Phys, u32)>,
}

impl Default for ModeLayout {
    fn default() -> Self {
        let mut singles = [0u32; COUNT];
        for (phys, bits) in [
            (Phys::A, sce::CROSS),
            (Phys::B, sce::CIRCLE),
            (Phys::X, sce::SQUARE),
            (Phys::Y, sce::TRIANGLE),
            (Phys::L1, sce::L1),
            (Phys::R1, sce::R1),
            (Phys::L2, sce::LTRIGGER),
            (Phys::R2, sce::RTRIGGER),
            (Phys::Start, sce::START),
            (Phys::Select, sce::SELECT),
            (Phys::Up, sce::UP),
            (Phys::Down, sce::DOWN),
            (Phys::Left, sce::LEFT),
            (Phys::Right, sce::RIGHT),
            (Phys::L3, sce::L3),
            (Phys::R3, sce::R3),
        ] {
            singles[phys as usize] = bits;
        }
        Self { singles, chords: vec![(Phys::Select, Phys::L1, sce::L3), (Phys::Select, Phys::R1, sce::R3)] }
    }
}

impl ModeLayout {
    fn apply_line(&mut self, number: usize, line: &str, warnings: &mut Vec<String>) {
        let Some((left, right)) = line.split_once('=') else {
            warnings.push(format!("line {number}: no '=' in \"{line}\""));
            return;
        };
        let (left, right) = (left.trim().to_ascii_uppercase(), right.trim().to_ascii_uppercase());
        let Some(bits) = game_button(&right) else {
            warnings.push(format!("line {number}: \"{right}\" is not a game button"));
            return;
        };
        let keys: Vec<&str> = left.split('+').map(str::trim).collect();
        match keys.as_slice() {
            [one] => match Phys::from_name(one) {
                Some(phys) => self.singles[phys as usize] = bits,
                None => warnings.push(format!("line {number}: \"{one}\" is not a console button")),
            },
            [held, pressed] => match (Phys::from_name(held), Phys::from_name(pressed)) {
                (Some(a), Some(b)) if a != b => {
                    self.chords.retain(|&(x, y, _)| !((x, y) == (a, b) || (x, y) == (b, a)));
                    self.chords.push((a, b, bits));
                }
                (Some(_), Some(_)) => warnings.push(format!("line {number}: a combo needs two different buttons")),
                _ => warnings.push(format!("line {number}: \"{left}\" is not a pair of console buttons")),
            },
            _ => warnings.push(format!("line {number}: \"{left}\": a combo is two buttons joined by +")),
        }
    }

    /// The pad bits for the console buttons held now (indexed like `Phys::ALL`).
    pub fn apply(&self, held: &[bool; COUNT]) -> u32 {
        let mut consumed = [false; COUNT];
        let mut bits = 0;
        for &(a, b, out) in &self.chords {
            if held[a as usize] && held[b as usize] {
                bits |= out;
                consumed[a as usize] = true;
                consumed[b as usize] = true;
            }
        }
        for (i, &down) in held.iter().enumerate() {
            if down && !consumed[i] {
                bits |= self.singles[i];
            }
        }
        bits
    }
}

#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Layout {
    pub gameplay: ModeLayout,
    pub menu: ModeLayout,
}

/// The combined settings file written on first start and shipped with the port.
pub const DEFAULT_FILE: &str = include_str!("../../../portmaster/skate3/settings.txt");

/// The text of a layout file however an editor saved it: UTF-8 with or without a byte order mark, UTF-16 (Notepad's
/// "Unicode"), or an older code page (accented letters in notes are lost; the lines themselves are plain ASCII).
pub fn decode(bytes: &[u8]) -> String {
    let utf16 = |rest: &[u8], read: fn([u8; 2]) -> u16| {
        let units: Vec<u16> = rest.chunks_exact(2).map(|c| read([c[0], c[1]])).collect();
        String::from_utf16_lossy(&units)
    };
    match bytes {
        [0xFF, 0xFE, rest @ ..] => utf16(rest, u16::from_le_bytes),
        [0xFE, 0xFF, rest @ ..] => utf16(rest, u16::from_be_bytes),
        [0xEF, 0xBB, 0xBF, rest @ ..] => String::from_utf8_lossy(rest).into_owned(),
        _ => String::from_utf8_lossy(bytes).into_owned(),
    }
}

impl Layout {
    pub fn for_section(&self, section: Section) -> &ModeLayout {
        match section {
            Section::Gameplay => &self.gameplay,
            Section::Menu => &self.menu,
        }
    }

    pub fn apply(&self, section: Section, held: &[bool; COUNT]) -> u32 {
        self.for_section(section).apply(held)
    }

    /// Reads a layout file with `[gameplay]` and `[menu]` sections on top of the default one: a line the file
    /// leaves out keeps its default. Returns the layout and a message for every line that could not be used.
    pub fn parse(text: &str) -> (Self, Vec<String>) {
        let mut gameplay = ModeLayout::default();
        let mut menu: Option<ModeLayout> = None;
        let mut current = Section::Gameplay;
        let mut saw_menu_section = false;
        let mut warnings = Vec::new();

        for (index, raw) in text.lines().enumerate() {
            let number = index + 1;
            let line = raw.split('#').next().unwrap_or("").trim();
            if line.is_empty() {
                continue;
            }
            if line.starts_with('[') && line.ends_with(']') {
                let sec_name = line[1..line.len() - 1].trim().to_ascii_lowercase();
                match sec_name.as_str() {
                    "gameplay" => current = Section::Gameplay,
                    "menu" => {
                        current = Section::Menu;
                        saw_menu_section = true;
                        if menu.is_none() {
                            menu = Some(gameplay.clone());
                        }
                    }
                    _ => warnings.push(format!("line {number}: unknown section \"[{sec_name}]\"")),
                }
                continue;
            }

            // The shared settings file also contains renderer options; the button parser ignores them.
            if line.split_once('=').is_some_and(|(key, _)| {
                ["resolution_scale", "render_scale", "res_scale", "fps_cap", "frame_cap", "max_fps", "smooth_time", "texture_filter", "shader_precision", "texture_skip_mips"]
                    .iter()
                    .any(|name| key.trim().eq_ignore_ascii_case(name))
            }) {
                continue;
            }

            match current {
                Section::Gameplay => {
                    gameplay.apply_line(number, line, &mut warnings);
                    if !saw_menu_section {
                        menu = Some(gameplay.clone());
                    }
                }
                Section::Menu => {
                    let target = menu.get_or_insert_with(|| gameplay.clone());
                    target.apply_line(number, line, &mut warnings);
                }
            }
        }

        let layout = Layout {
            gameplay,
            menu: menu.unwrap_or_else(ModeLayout::default),
        };
        (layout, warnings)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn held(buttons: &[Phys]) -> [bool; COUNT] {
        let mut h = [false; COUNT];
        for b in buttons {
            h[*b as usize] = true;
        }
        h
    }

    #[test]
    fn a_file_saved_by_any_editor_reads_the_same() {
        let text = "[menu]\r\nA = B\r\n";
        let utf16: Vec<u8> = [0xFF, 0xFE].into_iter().chain(text.encode_utf16().flat_map(u16::to_le_bytes)).collect();
        let marked = [&[0xEF, 0xBB, 0xBF][..], text.as_bytes()].concat();
        let code_page = [&b"# bot\xe3o\r\n"[..], text.as_bytes()].concat();
        for bytes in [utf16, marked, code_page] {
            let (layout, warnings) = Layout::parse(&decode(&bytes));
            assert!(warnings.is_empty(), "{warnings:?}");
            assert_eq!(layout.menu.apply(&held(&[Phys::A])), sce::CIRCLE);
        }
    }

    #[test]
    fn the_shipped_file_is_valid_default_layout() {
        let (layout, warnings) = Layout::parse(DEFAULT_FILE);
        assert!(warnings.is_empty(), "{warnings:?}");
        assert_eq!(
            layout.gameplay.apply(&held(&[Phys::A])),
            sce::CIRCLE,
            "gameplay A maps to Xbox B (CIRCLE)"
        );
        assert_eq!(
            layout.menu.apply(&held(&[Phys::A])),
            sce::CROSS,
            "menu A maps to Xbox A (CROSS)"
        );
    }

    #[test]
    fn default_buttons_map_as_before() {
        let l = ModeLayout::default();
        assert_eq!(l.apply(&held(&[Phys::A])), sce::CROSS);
        assert_eq!(l.apply(&held(&[Phys::B, Phys::Up])), sce::CIRCLE | sce::UP);
        assert_eq!(l.apply(&held(&[Phys::L2, Phys::R2])), sce::LTRIGGER | sce::RTRIGGER);
        assert_eq!(l.apply(&held(&[Phys::Select])), sce::SELECT);
    }

    #[test]
    fn default_combos_make_the_stick_clicks_and_hold_back_the_parts() {
        let l = ModeLayout::default();
        assert_eq!(l.apply(&held(&[Phys::Select, Phys::L1])), sce::L3);
        assert_eq!(l.apply(&held(&[Phys::Select, Phys::R1])), sce::R3);
        assert_eq!(l.apply(&held(&[Phys::Select, Phys::L1, Phys::R1])), sce::L3 | sce::R3);
        // L1 alone is still LB.
        assert_eq!(l.apply(&held(&[Phys::L1])), sce::L1);
    }

    #[test]
    fn swapping_two_buttons_works_and_other_lines_keep_their_defaults() {
        let (l, warnings) = Layout::parse("[gameplay]\na = b\nB = A   # swapped\n");
        assert!(warnings.is_empty());
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::A])), sce::CIRCLE);
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::B])), sce::CROSS);
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::X])), sce::SQUARE);
    }

    #[test]
    fn none_switches_a_button_off_and_a_combo_can_be_replaced_or_removed() {
        let (l, _) = Layout::parse("[gameplay]\nY = NONE\nSELECT+L1 = NONE\nSTART+R2 = LT\n");
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::Y])), 0);
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::Select, Phys::L1])), 0);
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::Start, Phys::R2])), sce::LTRIGGER);
        // The order inside a combo does not matter when replacing it.
        let (l, _) = Layout::parse("[gameplay]\nL1+SELECT = R3\n");
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::Select, Phys::L1])), sce::R3);
    }

    #[test]
    fn bad_lines_are_skipped_with_a_reason() {
        let (l, warnings) = Layout::parse("A = JUMP\nQ = A\nB A\nL1+R1+X = A\nA+A = B\nR1 = RB\n");
        assert_eq!(warnings.len(), 5, "{warnings:?}");
        assert!(warnings.iter().all(|w| w.starts_with("line ")));
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::A])), sce::CROSS, "an unusable line changes nothing");
        assert_eq!(l.apply(Section::Gameplay, &held(&[Phys::R1])), sce::R1);
    }
}
