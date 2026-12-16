//! ETC1 (RGB, 4 bits per pixel) and RGBA4444 encoders for the R36S build, whose Mali GPU cannot read the DXT the
//! Vita uses. ETC1 blocks are valid ETC2 blocks, so the OES_compressed_ETC1_RGB8 texture format, which every Mali
//! GLES2 driver has, reads them. Quality is "good, not great": per block, both orientations (two 2x4 or two 4x2
//! halves), each half's base colour is its average (5 bit differential when the two fit, 4 bit otherwise) and the
//! best of the 8 modifier tables is picked per half by exhaustive search.

const TABLES: [[i32; 2]; 8] = [[2, 8], [5, 17], [9, 29], [13, 42], [18, 60], [24, 80], [33, 106], [47, 183]];

fn expand5(v: i32) -> i32 {
    (v << 3) | (v >> 2)
}
fn expand4(v: i32) -> i32 {
    (v << 4) | v
}

/// One 4x4 block of RGB pixels (row-major, index y * 4 + x), read from `rgba` with the edge pixels repeated past
/// the image (levels smaller than a block).
fn block(rgba: &[u8], w: usize, h: usize, bx: usize, by: usize) -> [[i32; 3]; 16] {
    let mut px = [[0i32; 3]; 16];
    for y in 0..4 {
        for x in 0..4 {
            let sx = (bx * 4 + x).min(w - 1);
            let sy = (by * 4 + y).min(h - 1);
            let i = (sy * w + sx) * 4;
            px[y * 4 + x] = [i32::from(rgba[i]), i32::from(rgba[i + 1]), i32::from(rgba[i + 2])];
        }
    }
    px
}

/// The pixels (indices into the block) of half `half` for the orientation `flip` (0: left / right, 1: top / bottom).
fn half_pixels(flip: usize, half: usize) -> [usize; 8] {
    let mut out = [0usize; 8];
    let mut n = 0;
    for y in 0..4 {
        for x in 0..4 {
            let in_half = if flip == 0 { (x >= 2) as usize } else { (y >= 2) as usize };
            if in_half == half {
                out[n] = y * 4 + x;
                n += 1;
            }
        }
    }
    out
}

fn clamp8(v: i32) -> i32 {
    v.clamp(0, 255)
}

/// The best table and per-pixel indices for one half with base colour `base` (8 bit); returns (error, table, indices).
fn fit_half(px: &[[i32; 3]; 16], pixels: &[usize; 8], base: [i32; 3]) -> (i64, usize, [u8; 8]) {
    let mut best = (i64::MAX, 0usize, [0u8; 8]);
    for (t, table) in TABLES.iter().enumerate() {
        let mods = [table[0], table[1], -table[0], -table[1]];
        let mut total = 0i64;
        let mut idx = [0u8; 8];
        for (k, &p) in pixels.iter().enumerate() {
            let mut pe = i64::MAX;
            for (m, &delta) in mods.iter().enumerate() {
                let mut e = 0i64;
                for c in 0..3 {
                    let d = i64::from(clamp8(base[c] + delta) - px[p][c]);
                    e += d * d;
                }
                if e < pe {
                    pe = e;
                    idx[k] = m as u8;
                }
            }
            total += pe;
        }
        if total < best.0 {
            best = (total, t, idx);
        }
    }
    best
}

fn encode_block(px: &[[i32; 3]; 16]) -> [u8; 8] {
    let mut best: Option<(i64, [u8; 8])> = None;
    for flip in 0..2usize {
        let halves = [half_pixels(flip, 0), half_pixels(flip, 1)];
        let mut avg = [[0i32; 3]; 2];
        for (h, pixels) in halves.iter().enumerate() {
            for c in 0..3 {
                let sum: i32 = pixels.iter().map(|&p| px[p][c]).sum();
                avg[h][c] = (sum + 4) / 8;
            }
        }
        // Differential (5 bit) when the second base is within -4..=3 of the first on every channel.
        let q5 = |v: i32| ((v * 31 + 127) / 255).clamp(0, 31);
        let b5 = [avg[0].map(q5), avg[1].map(q5)];
        let diff_ok = (0..3).all(|c| (-4..=3).contains(&(b5[1][c] - b5[0][c])));
        let (bases, diff): ([[i32; 3]; 2], bool) = if diff_ok {
            ([b5[0].map(expand5), b5[1].map(expand5)], true)
        } else {
            let q4 = |v: i32| ((v * 15 + 127) / 255).clamp(0, 15);
            ([avg[0].map(|v| expand4(q4(v))), avg[1].map(|v| expand4(q4(v)))], false)
        };
        let fit = [fit_half(px, &halves[0], bases[0]), fit_half(px, &halves[1], bases[1])];
        let error = fit[0].0 + fit[1].0;
        if best.is_none_or(|(e, _)| error < e) {
            let mut out = [0u8; 8];
            if diff {
                for c in 0..3 {
                    let d = (b5[1][c] - b5[0][c]) & 7;
                    out[c] = ((b5[0][c] << 3) | d) as u8;
                }
            } else {
                for c in 0..3 {
                    let q4 = |v: i32| ((v * 15 + 127) / 255).clamp(0, 15);
                    out[c] = ((q4(avg[0][c]) << 4) | q4(avg[1][c])) as u8;
                }
            }
            out[3] = ((fit[0].1 << 5) | (fit[1].1 << 2) | ((diff as usize) << 1) | flip) as u8;
            let (mut msb, mut lsb) = (0u16, 0u16);
            for (h, pixels) in halves.iter().enumerate() {
                for (k, &p) in pixels.iter().enumerate() {
                    let (x, y) = (p % 4, p / 4);
                    let bit = (x * 4 + y) as u16; // pixels are numbered down each column
                    let index = fit[h].2[k];
                    msb |= u16::from(index >> 1) << bit;
                    lsb |= u16::from(index & 1) << bit;
                }
            }
            out[4..6].copy_from_slice(&msb.to_be_bytes());
            out[6..8].copy_from_slice(&lsb.to_be_bytes());
            best = Some((error, out));
        }
    }
    best.expect("two orientations were tried").1
}

/// ETC1-encodes one level (`rgba`, `w` x `h`; alpha is ignored): 8 bytes per 4x4 block, blocks row by row.
pub fn encode_etc1(rgba: &[u8], w: usize, h: usize) -> Vec<u8> {
    let (bw, bh) = (w.div_ceil(4), h.div_ceil(4));
    let mut out = Vec::with_capacity(bw * bh * 8);
    for by in 0..bh {
        for bx in 0..bw {
            out.extend_from_slice(&encode_block(&block(rgba, w, h, bx, by)));
        }
    }
    out
}

/// RGBA4444 (GL_UNSIGNED_SHORT_4_4_4_4, little-endian u16 per pixel) for textures that need alpha.
pub fn encode_rgba4(rgba: &[u8]) -> Vec<u8> {
    let q = |v: u8| (u16::from(v) * 15 + 127) / 255;
    rgba.chunks_exact(4)
        .flat_map(|p| ((q(p[0]) << 12) | (q(p[1]) << 8) | (q(p[2]) << 4) | q(p[3])).to_le_bytes())
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Reference decoder written from the format description (a separate code path from the encoder's packing).
    fn decode_block(b: &[u8]) -> [[i32; 3]; 16] {
        let (diff, flip) = (b[3] & 2 != 0, b[3] & 1 != 0);
        let mut base = [[0i32; 3]; 2];
        for c in 0..3 {
            if diff {
                let a = i32::from(b[c] >> 3);
                let d = i32::from(b[c] & 7);
                let d = if d >= 4 { d - 8 } else { d };
                base[0][c] = expand5(a);
                base[1][c] = expand5(a + d);
            } else {
                base[0][c] = expand4(i32::from(b[c] >> 4));
                base[1][c] = expand4(i32::from(b[c] & 15));
            }
        }
        let tables = [usize::from(b[3] >> 5), usize::from((b[3] >> 2) & 7)];
        let msb = u16::from_be_bytes([b[4], b[5]]);
        let lsb = u16::from_be_bytes([b[6], b[7]]);
        let mut out = [[0i32; 3]; 16];
        for x in 0..4usize {
            for y in 0..4usize {
                let half = if flip { (y >= 2) as usize } else { (x >= 2) as usize };
                let bit = x * 4 + y;
                let index = ((msb >> bit) & 1) * 2 + ((lsb >> bit) & 1);
                let t = TABLES[tables[half]];
                let delta = [t[0], t[1], -t[0], -t[1]][index as usize];
                for c in 0..3 {
                    out[y * 4 + x][c] = clamp8(base[half][c] + delta);
                }
            }
        }
        out
    }

    fn psnr(a: &[u8], b: &[u8]) -> f64 {
        let mse: f64 = a.iter().zip(b).map(|(&x, &y)| (f64::from(x) - f64::from(y)).powi(2)).sum::<f64>() / a.len() as f64;
        if mse == 0.0 { 99.0 } else { 10.0 * (255.0f64 * 255.0 / mse).log10() }
    }

    fn roundtrip(rgba: &[u8], w: usize, h: usize) -> f64 {
        let data = encode_etc1(rgba, w, h);
        assert_eq!(data.len(), w.div_ceil(4) * h.div_ceil(4) * 8);
        let (mut src, mut dst) = (Vec::new(), Vec::new());
        for by in 0..h / 4 {
            for bx in 0..w / 4 {
                let px = decode_block(&data[(by * (w / 4) + bx) * 8..][..8]);
                for y in 0..4 {
                    for x in 0..4 {
                        let i = ((by * 4 + y) * w + bx * 4 + x) * 4;
                        src.extend_from_slice(&rgba[i..i + 3]);
                        dst.extend(px[y * 4 + x].iter().map(|&v| v as u8));
                    }
                }
            }
        }
        psnr(&src, &dst)
    }

    #[test]
    fn flat_colours_are_near_exact() {
        let rgba: Vec<u8> = (0..16 * 16).flat_map(|_| [200u8, 100, 50, 255]).collect();
        assert!(roundtrip(&rgba, 16, 16) > 38.0);
    }

    #[test]
    fn gradients_decode_close_to_the_source() {
        let mut rgba = Vec::new();
        for y in 0..64 {
            for x in 0..64 {
                rgba.extend_from_slice(&[(x * 4) as u8, (y * 4) as u8, ((x + y) * 2) as u8, 255]);
            }
        }
        let p = roundtrip(&rgba, 64, 64);
        assert!(p > 32.0, "psnr {p}");
    }

    #[test]
    fn noise_still_round_trips_with_sane_quality() {
        let mut s = 12345u32;
        let rgba: Vec<u8> = (0..32 * 32 * 4)
            .map(|i| {
                s = s.wrapping_mul(1664525).wrapping_add(1013904223);
                if i % 4 == 3 { 255 } else { (s >> 24) as u8 }
            })
            .collect();
        // White noise has no structure to compress: a flat grey block would score about 10.7 dB, ETC1 about 13.
        let p = roundtrip(&rgba, 32, 32);
        assert!(p > 12.0, "psnr {p}");
    }

    #[test]
    fn tiny_levels_pad_to_one_block() {
        assert_eq!(encode_etc1(&[10, 20, 30, 255], 1, 1).len(), 8);
        assert_eq!(encode_etc1(&[0u8; 2 * 2 * 4], 2, 2).len(), 8);
    }

    #[test]
    fn rgba4_packs_two_bytes_per_pixel() {
        assert_eq!(encode_rgba4(&[255, 0, 0, 255]), vec![0x0F, 0xF0]);
    }
}
