//! The Vita's system keyboard has no equivalent on the R36S: the text prompts (park names, replay names) are
//! cancelled at once, so the game falls back to its default names.
#[derive(Default)]
pub struct Keyboard {
    open: bool,
}
impl Keyboard {
    pub fn new() -> Self {
        Self::default()
    }
    pub fn open(&mut self, _title: &str, _max_len: usize) -> bool {
        self.open = true;
        true
    }
    pub fn open_with(&mut self, _title: &str, _text: &str, _max_len: usize) -> bool {
        self.open = true;
        true
    }
    pub fn running(&self) -> bool {
        self.open
    }
    /// `Some(None)`: cancelled.
    pub fn poll(&mut self) -> Option<Option<String>> {
        if self.open {
            self.open = false;
            Some(None)
        } else {
            None
        }
    }
}
