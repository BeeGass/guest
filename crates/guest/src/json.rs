//! Just enough JSON to answer programs.

use std::fmt::{self, Write};

/// A value, as it is written.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Json {
    /// Nothing is known.
    Nothing,
    /// Yes or no.
    Flag(bool),
    /// A whole number.
    Number(u64),
    /// A text.
    Text(String),
    /// Several values.
    List(Vec<Json>),
    /// Several values with names.
    Object(Vec<(&'static str, Json)>),
}

impl Json {
    /// A text, or nothing.
    #[must_use]
    pub fn text(text: impl fmt::Display) -> Self {
        Self::Text(text.to_string())
    }
}

impl fmt::Display for Json {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Nothing => f.write_str("null"),
            Self::Flag(flag) => write!(f, "{flag}"),
            Self::Number(number) => write!(f, "{number}"),
            Self::Text(text) => quoted(f, text),
            Self::List(values) => {
                f.write_char('[')?;
                for (i, value) in values.iter().enumerate() {
                    write!(f, "{}{value}", if i == 0 { "" } else { "," })?;
                }
                f.write_char(']')
            }
            Self::Object(fields) => {
                f.write_char('{')?;
                for (i, (name, value)) in fields.iter().enumerate() {
                    write!(f, "{}\"{name}\":{value}", if i == 0 { "" } else { "," })?;
                }
                f.write_char('}')
            }
        }
    }
}

fn quoted(f: &mut fmt::Formatter<'_>, text: &str) -> fmt::Result {
    f.write_char('"')?;
    for c in text.chars() {
        match c {
            '"' => f.write_str("\\\"")?,
            '\\' => f.write_str("\\\\")?,
            '\n' => f.write_str("\\n")?,
            '\t' => f.write_str("\\t")?,
            c if c.is_control() => write!(f, "\\u{:04x}", u32::from(c))?,
            c => f.write_char(c)?,
        }
    }
    f.write_char('"')
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn everything_at_once() {
        let value = Json::Object(vec![
            ("name", Json::text("a \"b\" \\ c\n\u{1b}\u{9b}é")),
            ("list", Json::List(vec![Json::Number(1), Json::Flag(false), Json::Nothing])),
            ("empty", Json::Object(vec![])),
        ]);
        assert_eq!(
            value.to_string(),
            r#"{"name":"a \"b\" \\ c\n\u001b\u009bé","list":[1,false,null],"empty":{}}"#
        );
    }
}
