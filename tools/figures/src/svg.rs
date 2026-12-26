//! Just enough SVG for the figures: shapes, lines and text, for a light and a dark page.

use std::fmt::{self, Display, Write as _};

/// The colours of one kind of page. Those of GitHub's two are the background.
#[derive(Debug)]
pub struct Theme {
    /// How the files are called.
    pub name: &'static str,
    /// The page itself.
    pub page: &'static str,
    /// Text that matters.
    pub ink: &'static str,
    /// Text that explains.
    pub quiet: &'static str,
    /// Lines to read values from.
    pub grid: &'static str,
    /// Lines around things.
    pub edge: &'static str,
    /// Things that are only there.
    pub still: &'static str,
    /// What a figure is about.
    pub blue: &'static str,
    /// The same colour as a surface.
    pub wash: &'static str,
    /// What is closed, or goes wrong.
    pub orange: &'static str,
}

pub const THEMES: [Theme; 2] = [
    Theme {
        name: "light",
        page: "#ffffff",
        ink: "#191919",
        quiet: "#666666",
        grid: "#e7e7e7",
        edge: "#c2c2c2",
        still: "#f1f2f4",
        blue: "#257de0",
        wash: "#dbeafc",
        orange: "#f47230",
    },
    Theme {
        name: "dark",
        page: "#0d1117",
        ink: "#efefef",
        quiet: "#9c9c9c",
        grid: "#262c34",
        edge: "#4b535d",
        still: "#1a2029",
        blue: "#338ced",
        wash: "#142c47",
        orange: "#e76624",
    },
];

const SANS: &str =
    "system-ui, -apple-system, 'Segoe UI', 'Noto Sans', Helvetica, Arial, sans-serif";
const MONO: &str = "ui-monospace, SFMono-Regular, Menlo, Consolas, 'DejaVu Sans Mono', monospace";

/// A length, written with one digit after the point at most.
struct N(f64);

impl Display for N {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let tenths = (self.0 * 10.0).round() / 10.0;
        if tenths.fract() == 0.0 { write!(f, "{tenths:.0}") } else { write!(f, "{tenths:.1}") }
    }
}

/// How a text looks.
#[derive(Debug, Clone, Copy)]
pub struct Font {
    size: f64,
    colour: &'static str,
    bold: bool,
    mono: bool,
    anchor: &'static str,
}

impl Font {
    pub const fn new(size: f64, colour: &'static str) -> Self {
        Self { size, colour, bold: false, mono: false, anchor: "start" }
    }

    pub const fn bold(self) -> Self {
        Self { bold: true, ..self }
    }

    pub const fn mono(self) -> Self {
        Self { mono: true, ..self }
    }

    /// The text has its middle where it is put.
    pub const fn middle(self) -> Self {
        Self { anchor: "middle", ..self }
    }

    /// The text ends where it is put.
    pub const fn end(self) -> Self {
        Self { anchor: "end", ..self }
    }
}

/// A figure for one kind of page.
#[derive(Debug)]
pub struct Picture {
    pub theme: &'static Theme,
    text: String,
}

impl Picture {
    /// An empty figure. `about` is read out to whoever cannot see it.
    pub fn new(
        theme: &'static Theme,
        (width, height): (u32, u32),
        title: &str,
        about: &str,
    ) -> Self {
        let text = format!(
            "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 {width} {height}\" \
             width=\"{width}\" height=\"{height}\" role=\"img\" aria-labelledby=\"t d\" \
             font-family=\"{SANS}\">\n\
             <title id=\"t\">{title}</title>\n<desc id=\"d\">{about}</desc>\n\
             <rect width=\"{width}\" height=\"{height}\" rx=\"6\" fill=\"{}\"/>\n",
            theme.page
        );
        Self { theme, text }
    }

    /// The two lines at the top of a figure.
    pub fn heading(&mut self, title: &str, about: &str) {
        self.text((24.0, 36.0), title, Font::new(18.0, self.theme.ink).bold());
        self.text((24.0, 59.0), about, Font::new(13.0, self.theme.quiet));
    }

    pub fn text(&mut self, (x, y): (f64, f64), text: &str, font: Font) {
        let text = text.replace('&', "&amp;").replace('<', "&lt;");
        let Font { size, colour, bold, mono, anchor } = font;
        let _ = write!(self.text, "<text x=\"{}\" y=\"{}\" font-size=\"{}\"", N(x), N(y), N(size));
        let _ = write!(self.text, " fill=\"{colour}\"");
        if bold {
            self.text.push_str(" font-weight=\"600\"");
        }
        if mono {
            let _ = write!(self.text, " font-family=\"{MONO}\"");
        }
        if anchor != "start" {
            let _ = write!(self.text, " text-anchor=\"{anchor}\"");
        }
        let _ = writeln!(self.text, ">{text}</text>");
    }

    /// A filled box with round corners.
    pub fn block(&mut self, (x, y): (f64, f64), (w, h): (f64, f64), round: f64, fill: &str) {
        let _ = writeln!(
            self.text,
            "<rect x=\"{}\" y=\"{}\" width=\"{}\" height=\"{}\" rx=\"{}\" fill=\"{fill}\"/>",
            N(x),
            N(y),
            N(w),
            N(h),
            N(round)
        );
    }

    /// The edge of a box, solid or in dashes.
    pub fn frame(&mut self, at: (f64, f64), (w, h): (f64, f64), round: f64, line: &Line) {
        let _ = writeln!(
            self.text,
            "<rect x=\"{}\" y=\"{}\" width=\"{}\" height=\"{}\" rx=\"{}\" {line}/>",
            N(at.0),
            N(at.1),
            N(w),
            N(h),
            N(round)
        );
    }

    /// A dot with a ring around it in the colour of the page, so that dots stay apart.
    pub fn dot(&mut self, (x, y): (f64, f64), radius: f64, fill: &str) {
        let _ = writeln!(
            self.text,
            "<circle cx=\"{}\" cy=\"{}\" r=\"{}\" fill=\"{fill}\" stroke=\"{}\" \
             stroke-width=\"2\"/>",
            N(x),
            N(y),
            N(radius + 1.0),
            self.theme.page
        );
    }

    /// A path, in the language of SVG.
    pub fn path(&mut self, path: &str, line: &Line) {
        let _ = writeln!(self.text, "<path d=\"{path}\" {line}/>");
    }

    /// A line through some points.
    pub fn line(&mut self, points: &[(f64, f64)], line: &Line) {
        let mut path = String::new();
        for (i, (x, y)) in points.iter().enumerate() {
            let _ = write!(path, "{}{} {}", if i == 0 { "M" } else { " L" }, N(*x), N(*y));
        }
        self.path(&path, line);
    }

    /// A line from one point to another that ends in a head.
    pub fn arrow(&mut self, from: (f64, f64), to: (f64, f64), line: &Line) {
        let (dx, dy) = (to.0 - from.0, to.1 - from.1);
        let length = dx.hypot(dy);
        let (dx, dy) = (dx / length * 7.0, dy / length * 7.0);
        self.line(&[from, to], line);
        let side = |sign: f64| (to.0 - dx + sign * dy * 0.7, to.1 - dy - sign * dx * 0.7);
        self.line(&[side(1.0), to, side(-1.0)], &Line { dashed: false, ..*line });
    }

    pub fn finish(mut self) -> String {
        self.text.push_str("</svg>\n");
        self.text
    }
}

/// How a line looks.
#[derive(Debug, Clone, Copy)]
pub struct Line {
    pub colour: &'static str,
    pub width: f64,
    pub dashed: bool,
}

impl Line {
    pub const fn new(colour: &'static str, width: f64) -> Self {
        Self { colour, width, dashed: false }
    }

    pub const fn dashed(self) -> Self {
        Self { dashed: true, ..self }
    }
}

impl Display for Line {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "fill=\"none\" stroke=\"{}\" stroke-width=\"{}\" stroke-linecap=\"round\" \
             stroke-linejoin=\"round\"",
            self.colour,
            N(self.width)
        )?;
        if self.dashed { f.write_str(" stroke-dasharray=\"6 4\"") } else { Ok(()) }
    }
}
