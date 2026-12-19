//! R36S: the 3D scene drawn at a lower resolution (`resolution_scale` in settings.txt), then stretched to fill the
//! screen. The scene goes into an off-screen picture of the smaller size; `resolve` draws it over the whole screen
//! before any interface. If the device cannot make that picture, the scene is drawn at full size instead.
use core::ffi::c_void;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};

use crate::gl::Program;
use crate::vgl::*;

const GL_FRAMEBUFFER: GLenum = 0x8D40;
const GL_RENDERBUFFER: GLenum = 0x8D41;
const GL_COLOR_ATTACHMENT0: GLenum = 0x8CE0;
const GL_DEPTH_ATTACHMENT: GLenum = 0x8D00;
const GL_STENCIL_ATTACHMENT: GLenum = 0x8D20;
const GL_FRAMEBUFFER_COMPLETE: GLenum = 0x8CD5;
const GL_DEPTH_COMPONENT16: GLenum = 0x81A5;
const GL_STENCIL_INDEX8: GLenum = 0x8D48;
const GL_DEPTH24_STENCIL8_OES: GLenum = 0x88F0;
const GL_TRIANGLE_STRIP: GLenum = 0x0005;
const GL_EXTENSIONS: GLenum = 0x1F03;

unsafe extern "C" {
    fn glGenFramebuffers(n: GLsizei, ids: *mut GLuint);
    fn glBindFramebuffer(target: GLenum, framebuffer: GLuint);
    fn glDeleteFramebuffers(n: GLsizei, ids: *const GLuint);
    fn glFramebufferTexture2D(target: GLenum, attachment: GLenum, textarget: GLenum, texture: GLuint, level: GLint);
    fn glGenRenderbuffers(n: GLsizei, ids: *mut GLuint);
    fn glBindRenderbuffer(target: GLenum, renderbuffer: GLuint);
    fn glDeleteRenderbuffers(n: GLsizei, ids: *const GLuint);
    fn glRenderbufferStorage(target: GLenum, format: GLenum, width: GLsizei, height: GLsizei);
    fn glFramebufferRenderbuffer(target: GLenum, attachment: GLenum, rbtarget: GLenum, renderbuffer: GLuint);
    fn glCheckFramebufferStatus(target: GLenum) -> GLenum;
    fn glGetString(name: GLenum) -> *const u8;
}

struct Target {
    fbo: GLuint,
    color: GLuint,
    depth: GLuint,
    stencil: GLuint,
    width: i32,
    height: i32,
}

struct State {
    target: Option<Target>,
    blit: Option<(Program, GLint)>,
}

static STATE: Mutex<State> = Mutex::new(State { target: None, blit: None });
/// The scene was drawn off-screen this frame and still has to be put on the screen.
static PENDING: AtomicBool = AtomicBool::new(false);
/// The device could not make the off-screen picture: the scene is drawn at full size.
static UNSUPPORTED: AtomicBool = AtomicBool::new(false);

pub fn unsupported() -> bool {
    UNSUPPORTED.load(Ordering::Relaxed)
}

fn extensions() -> String {
    unsafe {
        let p = glGetString(GL_EXTENSIONS);
        if p.is_null() { String::new() } else { std::ffi::CStr::from_ptr(p.cast()).to_string_lossy().into_owned() }
    }
}

unsafe fn make(width: i32, height: i32) -> Option<Target> {
    unsafe {
        let (mut fbo, mut color, mut depth, mut stencil) = (0, 0, 0, 0);
        glGenTextures(1, &mut color);
        glActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, color);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA as GLint, width, height, 0, GL_RGBA, GL_UNSIGNED_BYTE, core::ptr::null());
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glGenFramebuffers(1, &mut fbo);
        glBindFramebuffer(GL_FRAMEBUFFER, fbo);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, color, 0);
        // Depth 16 and stencil 8, like the window's own buffer; the packed format if the driver wants that.
        let mut complete = false;
        for packed in [false, true] {
            if packed && !extensions().contains("GL_OES_packed_depth_stencil") {
                break;
            }
            if depth != 0 {
                glDeleteRenderbuffers(1, &depth);
            }
            if stencil != 0 {
                glDeleteRenderbuffers(1, &stencil);
            }
            glGenRenderbuffers(1, &mut depth);
            glBindRenderbuffer(GL_RENDERBUFFER, depth);
            if packed {
                glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH24_STENCIL8_OES, width, height);
                stencil = depth;
                glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, depth);
                glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_STENCIL_ATTACHMENT, GL_RENDERBUFFER, depth);
            } else {
                glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH_COMPONENT16, width, height);
                glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, depth);
                glGenRenderbuffers(1, &mut stencil);
                glBindRenderbuffer(GL_RENDERBUFFER, stencil);
                glRenderbufferStorage(GL_RENDERBUFFER, GL_STENCIL_INDEX8, width, height);
                glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_STENCIL_ATTACHMENT, GL_RENDERBUFFER, stencil);
            }
            if glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE {
                complete = true;
                break;
            }
            if packed {
                stencil = 0;
            }
        }
        glBindFramebuffer(GL_FRAMEBUFFER, 0);
        if !complete {
            glDeleteFramebuffers(1, &fbo);
            glDeleteTextures(1, &color);
            if depth != 0 {
                glDeleteRenderbuffers(1, &depth);
            }
            if stencil != 0 && stencil != depth {
                glDeleteRenderbuffers(1, &stencil);
            }
            return None;
        }
        Some(Target { fbo, color, depth, stencil, width, height })
    }
}

/// Binds the off-screen picture of `width` x `height` for the 3D scene. False: draw to the screen instead.
pub fn begin(width: i32, height: i32) -> bool {
    if unsupported() {
        return false;
    }
    let mut state = STATE.lock().unwrap_or_else(|e| e.into_inner());
    unsafe {
        if state.target.as_ref().is_none_or(|t| (t.width, t.height) != (width, height)) {
            if let Some(old) = state.target.take() {
                glDeleteFramebuffers(1, &old.fbo);
                glDeleteTextures(1, &old.color);
                glDeleteRenderbuffers(1, &old.depth);
                if old.stencil != old.depth {
                    glDeleteRenderbuffers(1, &old.stencil);
                }
            }
            match make(width, height) {
                Some(t) => {
                    println!("resolution_scale: off-screen target {}x{}; stretching to screen", width, height);
                    state.target = Some(t);
                }
                None => {
                    println!("resolution_scale: this device cannot draw the scene off-screen; using full resolution");
                    UNSUPPORTED.store(true, Ordering::Relaxed);
                    return false;
                }
            }
        }
        let t = state.target.as_ref().expect("made above");
        glBindFramebuffer(GL_FRAMEBUFFER, t.fbo);
    }
    PENDING.store(true, Ordering::Relaxed);
    true
}

/// If the scene was drawn off-screen, puts it on the whole screen (`width` x `height` pixels), smoothed.
pub fn resolve(width: i32, height: i32) {
    if !PENDING.swap(false, Ordering::Relaxed) {
        return;
    }
    let mut state = STATE.lock().unwrap_or_else(|e| e.into_inner());
    let Some(color) = state.target.as_ref().map(|t| t.color) else { return };
    if state.blit.is_none() {
        let program = Program::new(
            "scale",
            c"attribute vec2 pos; attribute vec2 uv; varying vec2 v; void main() { v = uv; gl_Position = vec4(pos, 0.0, 1.0); }",
            c"precision mediump float; varying vec2 v; uniform sampler2D tex; void main() { gl_FragColor = vec4(texture2D(tex, v).rgb, 1.0); }",
            &[c"pos", c"uv"],
        );
        let tex = program.uniform(c"tex");
        state.blit = Some((program, tex));
    }
    let (program, tex) = state.blit.as_ref().expect("made above");
    // Corners (x, y) and picture coordinates (u, v) of a strip of two triangles.
    static QUAD: [f32; 16] = [-1.0, -1.0, 0.0, 0.0, 1.0, -1.0, 1.0, 0.0, -1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0];
    unsafe {
        glBindFramebuffer(GL_FRAMEBUFFER, 0);
        glViewport(0, 0, width, height);
        glScissor(0, 0, width, height);
        glDisable(GL_DEPTH_TEST);
        glDisable(GL_CULL_FACE);
        glDisable(GL_BLEND);
        glUseProgram(program.id);
        glActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, color);
        glUniform1i(*tex, 0);
        glBindBuffer(GL_ARRAY_BUFFER, 0);
        for index in 0..6 {
            glDisableVertexAttribArray(index);
        }
        glEnableVertexAttribArray(0);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 16, QUAD.as_ptr().cast::<c_void>());
        glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 16, QUAD.as_ptr().wrapping_add(2).cast::<c_void>());
        glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
        glDisableVertexAttribArray(1);
        glDisableVertexAttribArray(0);
    }
}
