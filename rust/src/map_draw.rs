//! The map tiles as Term draws them (MapLayer.draw_tiles): the colour of each tile under
//! the light on it, from memory or by starlight out of sight, with gas, tints and travel
//! exclusions on it, drawn into a canvas item in one call. The arithmetic follows the
//! GDScript it replaced step by step: a GDScript float is an f64 and a Color or a Vector3
//! holds f32, so a picture of the map stays the same to the pixel.

use std::collections::HashMap;

use godot::classes::{Font, RenderingServer, Texture2D};
use godot::global::HorizontalAlignment;
use godot::prelude::*;

/// Term.CELL, Term.BIG and Term.SIZE.
const CELL: Vector2 = Vector2::new(32.0, 40.0);
const BIG: i32 = 48;
const SIZE: i32 = 32;

/// A glyph with the font size Term.draw_glyph draws it at and its width there.
#[derive(Clone)]
struct Glyph {
    text: GString,
    px: i32,
    w: f32,
}

/// A glyph and its colours, as the Palette writes one: [glyph, foreground, background].
#[derive(Clone)]
struct Spec {
    glyph: Glyph,
    fg: Color,
    bg: Option<Color>,
}

/// The tables of Palette, Tiles and Light that do not change, given once (`setup`).
struct Look {
    font: Gd<Font>,
    tiles: Vec<Spec>,
    fierce: Vec<u8>,
    dither: Vec<Gd<Texture2D>>,
    grain: Vec<f32>,
    gas_color: Vec<Color>,
    gas_alpha: Vec<f64>,
    body: Spec,
    burning: Spec,
    fierce_burning: Spec,
    hot: Spec,
    zone_mark: Glyph,
    night: Vector3,
    night_radius: i32,
    starlight: Color,
    memory_fg: Color,
    memory_bg: Color,
    below: Color,
    zone: Color,
    lantern: u8,
    sky: u8,
    black: Color,
}

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub struct MapDraw {
    look: Option<Look>,
    /// Glyphs of what lies on tiles, measured once.
    glyphs: HashMap<String, Glyph>,
}

fn key(name: &str) -> Variant {
    StringName::from(name).to_variant()
}

fn get<T: FromGodot>(d: &VarDictionary, name: &str) -> T {
    d.get_or_nil(&key(name)).to::<T>()
}

fn measure(font: &Gd<Font>, text: GString) -> Glyph {
    let px = if text.chars().first().is_some_and(|c| (*c as u32) < 0x1100) {
        BIG
    } else {
        SIZE
    };
    let w = font
        .get_string_size_ex(&text)
        .alignment(HorizontalAlignment::LEFT)
        .width(-1.0)
        .font_size(px)
        .done()
        .x;
    Glyph { text, px, w }
}

fn spec(font: &Gd<Font>, v: &Variant) -> Spec {
    let a = v.to::<VarArray>();
    Spec {
        glyph: measure(font, a.at(0).to::<GString>()),
        fg: a.at(1).to::<Color>(),
        bg: a.get(2).map(|c| c.to::<Color>()),
    }
}

/// Color * float, alpha too.
fn mul(c: Color, k: f32) -> Color {
    Color::from_rgba(c.r * k, c.g * k, c.b * k, c.a * k)
}

fn add(c: Color, d: Color) -> Color {
    Color::from_rgba(c.r + d.r, c.g + d.g, c.b + d.b, c.a + d.a)
}

/// Color.lerp, alpha too.
fn lerp(c: Color, to: Color, k: f32) -> Color {
    let f = |a: f32, b: f32| a + (b - a) * k;
    Color::from_rgba(f(c.r, to.r), f(c.g, to.g), f(c.b, to.b), f(c.a, to.a))
}

fn opaque(c: Color) -> Color {
    Color::from_rgba(c.r, c.g, c.b, 1.0)
}

/// MapLayer._lit: c under light l, never darker than `floor` of itself.
fn lit(c: Color, l: Vector3, floor: f64) -> Color {
    let f = |c: f32, l: f32| (c as f64 * (floor + l as f64).clamp(0.0, 1.6)) as f32;
    Color::from_rgba(f(c.r, l.x), f(c.g, l.y), f(c.b, l.z), 1.0)
}

/// MapLayer.flicker for fire.
fn flicker(sway: f64, phase: f64) -> f64 {
    0.78 + 0.14 * (sway * 9.3 + phase).sin() + 0.08 * (sway * 23.0 + phase).sin()
}

/// The tiles named by the keys of `d` (Vector2i), as a mask of `len` bytes, `width` a row.
fn mask(d: &VarDictionary, len: usize, width: i32) -> Vec<bool> {
    let mut out = vec![false; len];
    for k in d.keys_array().iter_shared() {
        if let Some(i) = index(k.to::<Vector2i>(), len, width) {
            out[i] = true;
        }
    }
    out
}

fn index(p: Vector2i, len: usize, width: i32) -> Option<usize> {
    let i = (p.y * width + p.x) as usize;
    (p.x >= 0 && p.x < width && p.y >= 0 && i < len).then_some(i)
}

#[godot_api]
impl MapDraw {
    /// The smallest rectangle of tiles that holds every tile whose bytes in `a` and `b` are
    /// both 1, `width` tiles a row; empty when there is none.
    #[func]
    fn bounds(a: PackedByteArray, b: PackedByteArray, width: i32) -> Rect2i {
        let (mut from, mut to) = (Vector2i::MAX, Vector2i::MIN);
        for (i, (x, y)) in a.as_slice().iter().zip(b.as_slice()).enumerate() {
            if *x == 1 && *y == 1 {
                let p = Vector2i::new(i as i32 % width, i as i32 / width);
                from = from.coord_min(p);
                to = to.coord_max(p);
            }
        }
        if from.x > to.x {
            return Rect2i::default();
        }
        Rect2i::from_position_end(from, to + Vector2i::ONE)
    }

    /// Takes the tables `draw` draws by: {font, tiles (tile -> [glyph, fg, bg]), fierce,
    /// dither (tile -> the texture of it in the storey below), grain (one factor a tile),
    /// gas_color (kind -> Color), gas_alpha (amount -> tint), body, burning, fierce_burning,
    /// hot, zone_mark, night, night_radius, starlight, memory_fg, memory_bg, below, zone,
    /// lantern, sky, black}.
    #[func]
    fn setup(&mut self, look: VarDictionary) {
        let font = get::<Gd<Font>>(&look, "font");
        let tiles = get::<VarArray>(&look, "tiles")
            .iter_shared()
            .map(|v| spec(&font, &v))
            .collect();
        self.look = Some(Look {
            tiles,
            fierce: get::<PackedByteArray>(&look, "fierce").to_vec(),
            dither: get::<VarArray>(&look, "dither")
                .iter_shared()
                .map(|v| v.to::<Gd<Texture2D>>())
                .collect(),
            grain: get::<PackedFloat32Array>(&look, "grain").to_vec(),
            gas_color: get::<PackedColorArray>(&look, "gas_color").to_vec(),
            gas_alpha: get::<PackedFloat64Array>(&look, "gas_alpha").to_vec(),
            body: spec(&font, &look.get_or_nil(&key("body"))),
            burning: spec(&font, &look.get_or_nil(&key("burning"))),
            fierce_burning: spec(&font, &look.get_or_nil(&key("fierce_burning"))),
            hot: spec(&font, &look.get_or_nil(&key("hot"))),
            zone_mark: measure(&font, get::<GString>(&look, "zone_mark")),
            night: get(&look, "night"),
            night_radius: get(&look, "night_radius"),
            starlight: get(&look, "starlight"),
            memory_fg: get(&look, "memory_fg"),
            memory_bg: get(&look, "memory_bg"),
            below: get(&look, "below"),
            zone: get(&look, "zone"),
            lantern: get::<i32>(&look, "lantern") as u8,
            sky: get::<i32>(&look, "sky") as u8,
            black: get(&look, "black"),
            font,
        });
        self.glyphs.clear();
    }

    /// Draws into the canvas item `canvas` every tile of the map area that Miho knows (any
    /// tile when not `known_only`). When `region` (in tiles) has an area, it draws only the
    /// tiles in it, on black over what was drawn before. {canvas, width, tiles, known, vis,
    /// dim, known_only, cam, view, side, me, light, sway, below, items, bodies, burning, hot,
    /// gas, tints, zone, centres, region}.
    #[func]
    fn draw(&mut self, o: VarDictionary) {
        let Some(look) = self.look.as_ref() else {
            return;
        };
        let canvas = get::<Rid>(&o, "canvas");
        let width = get::<i32>(&o, "width");
        let tiles = get::<PackedByteArray>(&o, "tiles");
        let tiles = tiles.as_slice();
        let len = tiles.len();
        let (known, vis, dim) = (
            get::<PackedByteArray>(&o, "known"),
            get::<PackedByteArray>(&o, "vis"),
            get::<PackedByteArray>(&o, "dim"),
        );
        let (known, vis, dim) = (known.as_slice(), vis.as_slice(), dim.as_slice());
        let known_only = get::<bool>(&o, "known_only");
        let cam = get::<Vector2i>(&o, "cam");
        let view = get::<Vector2i>(&o, "view");
        let side = get::<Vector2i>(&o, "side");
        let me = get::<Vector2i>(&o, "me");
        let light = get::<PackedVector3Array>(&o, "light");
        let light = light.as_slice();
        let sway = get::<f64>(&o, "sway");
        let below = get::<PackedByteArray>(&o, "below");
        let below = below.as_slice();
        let region = get::<Rect2i>(&o, "region");
        let whole = region.area() == 0;
        let mut items: Vec<Option<Spec>> = vec![None; len];
        for (k, v) in get::<VarDictionary>(&o, "items").iter_shared() {
            if let Some(i) = index(k.to::<Vector2i>(), len, width) {
                let a = v.to::<VarArray>();
                let text = a.at(0).to::<GString>();
                let glyph = self
                    .glyphs
                    .entry(text.to_string())
                    .or_insert_with(|| measure(&look.font, text))
                    .clone();
                items[i] = Some(Spec {
                    glyph,
                    fg: a.at(1).to::<Color>(),
                    bg: a.get(2).map(|c| c.to::<Color>()),
                });
            }
        }
        let mut bodies = vec![false; len];
        for p in get::<VarArray>(&o, "bodies").iter_shared() {
            if let Some(i) = index(p.to::<Vector2i>(), len, width) {
                bodies[i] = true;
            }
        }
        let burning = mask(&get(&o, "burning"), len, width);
        let hot = mask(&get(&o, "hot"), len, width);
        let zone = mask(&get(&o, "zone"), len, width);
        let centres = mask(&get(&o, "centres"), len, width);
        let mut gas: Vec<Option<Vector2i>> = vec![None; len];
        for (k, v) in get::<VarDictionary>(&o, "gas").iter_shared() {
            if let Some(i) = index(k.to::<Vector2i>(), len, width) {
                gas[i] = Some(v.to::<Vector2i>());
            }
        }
        let mut tints = vec![Color::from_rgba(0.0, 0.0, 0.0, 0.0); len];
        for (k, v) in get::<VarDictionary>(&o, "tints").iter_shared() {
            if let Some(i) = index(k.to::<Vector2i>(), len, width) {
                tints[i] = v.to::<Color>();
            }
        }
        let mut rs = RenderingServer::singleton();
        let outline = Color::from_rgba(look.zone.r, look.zone.g, look.zone.b, 0.7);
        for i in 0..len {
            let p = Vector2i::new(i as i32 % width, i as i32 / width);
            let c = p - cam;
            let in_view = c.x >= 0 && c.y >= 0 && c.x < view.x && c.y < view.y;
            let cell = Vector2::new((side.x + c.x) as f32, (side.y + c.y) as f32);
            let at = cell * CELL;
            if !in_view || !whole && !region.contains_point(p) {
                continue;
            }
            if !whole {
                rs.canvas_item_add_rect(canvas, Rect2::new(at, CELL), look.black);
            }
            if known[i] == 0 && vis[i] == 0 && known_only {
                continue;
            }
            let seen = vis[i] == 1;
            let tile = tiles[i];
            let base = &look.tiles[tile as usize];
            let mut glyph = &base.glyph;
            let mut fg = base.fg;
            let mut bg = base.bg.unwrap_or(fg);
            if bodies[i] {
                glyph = &look.body.glyph;
                fg = look.body.fg;
            }
            let item = items[i].as_ref();
            let backed = item.is_some_and(|s| s.bg.is_some());
            if let Some(s) = item {
                glyph = &s.glyph;
                fg = s.fg;
                bg = s.bg.unwrap_or(bg);
            }
            let fire = seen && burning[i];
            if fire {
                let k = flicker(sway, i as f64 * 1.7);
                let flame = if look.fierce[tile as usize] == 1 {
                    &look.fierce_burning
                } else {
                    &look.burning
                };
                glyph = &flame.glyph;
                fg = opaque(mul(flame.fg, (0.7 + 0.4 * k) as f32));
                bg = opaque(mul(flame.bg.unwrap_or(flame.fg), k as f32));
            }
            let hot_here = !fire && seen && hot[i];
            if hot_here {
                glyph = &look.hot.glyph;
                fg = look.hot.fg;
                bg = look.hot.bg.unwrap_or(fg);
            }
            let l0 = light.get(i).copied().unwrap_or(Vector3::ZERO);
            if seen {
                let mut l = l0;
                let d = (p.x - me.x).abs().max((p.y - me.y).abs());
                if d <= look.night_radius {
                    l += look.night * (1.0 - d as f64 / 3.0) as f32;
                }
                if tile != look.lantern && tile != look.sky && !fire && !hot_here && !backed {
                    fg = lit(fg, l, 0.18);
                    bg = add(lit(bg, l, 0.0), mul(Color::from_rgb(l.x, l.y, l.z), 0.06));
                }
            } else if dim[i] == 1 {
                fg = add(mul(fg, 0.3), look.starlight);
                bg = match item.and_then(|s| s.bg) {
                    Some(b) => opaque(mul(b, 0.5)),
                    None => add(mul(bg, 0.22), mul(look.starlight, 0.4)),
                };
            } else {
                let v = 0.2126f32 * fg.r + 0.7152f32 * fg.g + 0.0722f32 * fg.b;
                match item.filter(|_| backed) {
                    Some(s) => {
                        fg = opaque(mul(s.fg, 0.6));
                        bg = opaque(mul(s.bg.unwrap_or(s.fg), 0.5));
                    }
                    None => {
                        fg = mul(look.memory_fg, (0.6 + v as f64 * 0.6) as f32);
                        bg = look.memory_bg;
                    }
                }
            }
            let sunk = tile == look.sky && below.len() > i && below[i] != look.sky;
            let mut text = (!sunk).then_some(glyph);
            if seen && let Some(g) = gas[i] {
                let level = (l0.x as f64).max(l0.y as f64).max(l0.z as f64).max(0.0);
                let glow = (0.35 + level).clamp(0.35, 1.0);
                let tint = opaque(mul(look.gas_color[g.x as usize], glow as f32));
                let k = look.gas_alpha[(g.y.max(0) as usize).min(look.gas_alpha.len() - 1)];
                bg = lerp(bg, tint, k as f32);
                fg = lerp(fg, tint, (k * 0.5) as f32);
            }
            let grain = look.grain[i];
            fg = mul(fg, grain);
            bg = mul(bg, grain);
            let tint = tints[i];
            bg = lerp(bg, opaque(tint), tint.a);
            if zone[i] {
                bg = lerp(bg, look.zone, 0.18);
            }
            if centres[i] {
                text = Some(&look.zone_mark);
                fg = look.zone;
            }
            rs.canvas_item_add_rect(canvas, Rect2::new(at, CELL), bg);
            if sunk {
                look.dither[below[i] as usize]
                    .draw_ex(canvas, at)
                    .modulate(look.below)
                    .done();
            }
            if let Some(glyph) = text {
                let px = glyph.px as f64;
                let to = Vector2::new(
                    ((CELL.x as f64 - glyph.w as f64) / 2.0) as f32,
                    ((CELL.y as f64 - px) / 2.0 + px * 0.75) as f32,
                );
                look.font
                    .draw_string_ex(canvas, (at + to).round(), &glyph.text)
                    .alignment(HorizontalAlignment::LEFT)
                    .width(-1.0)
                    .font_size(glyph.px)
                    .modulate(fg)
                    .done();
            }
            if zone[i] {
                let corner = [
                    at,
                    at + Vector2::new(CELL.x, 0.0),
                    at + CELL,
                    at + Vector2::new(0.0, CELL.y),
                ];
                for (dx, dy, a, b) in [(0, -1, 0, 1), (1, 0, 1, 2), (0, 1, 3, 2), (-1, 0, 0, 3)] {
                    if !index(p + Vector2i::new(dx, dy), len, width).is_some_and(|n| zone[n]) {
                        rs.canvas_item_add_line_ex(canvas, corner[a], corner[b], outline)
                            .width(2.0)
                            .done();
                    }
                }
            }
        }
    }
}
