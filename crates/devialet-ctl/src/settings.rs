//! `devialet-ctl settings <file> [key=value | key?=value ...]`: saves the widget's
//! settings. The widget reads its file with Qt but does not write it with
//! Qt, which deletes every comment on each save (docs/DESIGN.md §4).
//!
//! Only the lines of the given keys change; `?=` only adds a missing key, as in
//! a makefile. Also puts the explanation of the
//! settings that are only set by hand (`HIDDEN`) into the file if it is not
//! there. A file that needs no change is not written.
//!
//! The rules for reading a line are Qt's (QSettings, INI format): the last of
//! several lines with the same key counts, `;` starts a comment, also after a
//! value, and quotes can hold a `;`. A line with a `#` in front is no comment
//! to Qt, but it sets nothing that anybody reads.

use std::fs;
use std::io::{ErrorKind, Write};
use std::path::{Path, PathBuf};

/// Its first line is how the block is found again. The accents are each
/// palette's `themeAccent`, and README.md shows the same lines.
const HIDDEN: &str = "\
# Two extras that are only set here, by hand. Remove the # in front of a
# setting to use it, then restart Plasma:
# systemctl --user restart plasma-plasmashell.service

# The volume OSD's own theme: light, dark, glass or frosted.
# Default: not set, the OSD follows the flyout's theme.
#osdTheme=glass

# The accent color of each theme: a color code such as #7FB8A4, or one of
# steel-blue (#688AA8), periwinkle (#7688C8) and dusty-rose (#C9708C).
# These are the defaults:
#accentLight=#688AA8
#accentDark=#F1CD9E
#accentGlass=#F1CD9E
#accentFrosted=#F1CD9E";

pub fn run(args: &[String]) -> Result<(), String> {
    let (path, pairs) = args.split_first().ok_or("settings: no file given")?;
    let changes = pairs.iter().map(|p| parse_pair(p)).collect::<Result<Vec<_>, _>>()?;
    save(Path::new(path), &changes).map_err(|e| format!("could not save {path}: {e}"))
}

/// The key keeps the `?` of `?=`.
fn parse_pair(pair: &str) -> Result<(&str, &str), String> {
    let name = |key: &str| key.strip_suffix('?').unwrap_or(key).to_string();
    match pair.split_once('=').map(|(k, v)| (k, name(k), v)) {
        Some((given, key, value)) if !key.is_empty() && key.bytes().all(|b| b.is_ascii_alphanumeric()) => Ok((given, value)),
        _ => Err(format!("settings: expected key=value, got {pair:?}")),
    }
}

/// The new text replaces the old file in one step, so that a crash or a full
/// disk leaves the old one.
fn save(path: &Path, changes: &[(&str, &str)]) -> std::io::Result<()> {
    // The file may be a link into somebody's dotfiles.
    let path = fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf());
    let old = match fs::read(&path) {
        Ok(bytes) => Some(String::from_utf8_lossy(&bytes).into_owned()),
        Err(e) if e.kind() == ErrorKind::NotFound => None,
        Err(e) => return Err(e),
    };
    let new = updated(old.as_deref().unwrap_or(""), changes);
    if old.as_deref() == Some(new.as_str()) {
        return Ok(());
    }

    let permissions = old.map(|_| fs::metadata(&path)).transpose()?.map(|m| m.permissions());
    if permissions.as_ref().is_some_and(|p| p.readonly()) {
        return Err(std::io::Error::new(ErrorKind::PermissionDenied, "the file is read-only"));
    }
    if let Some(folder) = path.parent() {
        fs::create_dir_all(folder)?;
    }
    let mut name = path.clone().into_os_string();
    name.push(format!(".{}.tmp", std::process::id()));
    let temporary = PathBuf::from(name);
    let written = (|| {
        let mut file = fs::File::create(&temporary)?;
        if let Some(p) = permissions {
            file.set_permissions(p)?;
        }
        file.write_all(new.as_bytes())?;
        file.sync_all()?;
        fs::rename(&temporary, &path)
    })();
    if written.is_err() {
        let _ = fs::remove_file(&temporary);
    }
    written
}

fn updated(text: &str, changes: &[(&str, &str)]) -> String {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let mut lines: Vec<String> = text.lines().map(closed).collect();
    for (key, value) in changes {
        let name = key.strip_suffix('?').unwrap_or(key);
        if name == *key || find(&lines, name).is_none() {
            set(&mut lines, name, &encoded(value));
        }
    }
    add_hidden(&mut lines);
    lines.join("\n") + "\n"
}

fn set(lines: &mut Vec<String>, key: &str, value: &str) {
    if let Some(i) = find(lines, key) {
        // Spaces and a comment around the value stay.
        let line = &lines[i];
        let start = line.find('=').map_or(line.len(), |at| at + 1);
        let to = start + line[start..scan(line).end].trim_end().len();
        let from = to - line[start..to].trim_start().len();
        if &line[from..to] != value {
            lines[i] = format!("{}{value}{}", &line[..from], &line[to..]);
        }
        return;
    }
    // Above the explanation, which stays last.
    let section = general(lines);
    let end = (section.0..section.1).find(|&i| is_hidden_start(&lines[i])).unwrap_or(section.1);
    let at = after_text(lines, section.0, end);
    lines.insert(at, format!("{key}={value}"));
}

fn add_hidden(lines: &mut Vec<String>) {
    if lines.iter().any(|l| is_hidden_start(l)) {
        return;
    }
    let block: Vec<String> = HIDDEN
        .lines()
        // No example for a setting that is already in use.
        .filter(|l| !l.strip_prefix('#').and_then(key_of).is_some_and(|key| find(lines, key).is_some()))
        .map(String::from)
        .collect();
    let section = general(lines);
    let at = after_text(lines, section.0, section.1);
    lines.splice(at..at, std::iter::once(String::new()).chain(block));
}

fn is_hidden_start(line: &str) -> bool {
    HIDDEN.lines().next() == Some(line.trim())
}

/// The last line that sets `key`.
fn find(lines: &[String], key: &str) -> Option<usize> {
    let mut inside = true; // Lines above the first header count as [General].
    let mut found = None;
    for (i, line) in lines.iter().enumerate() {
        if let Some(name) = section_of(line) {
            inside = name.eq_ignore_ascii_case("General");
        } else if inside && key_of(line) == Some(key) {
            found = Some(i);
        }
    }
    found
}

/// The lines below the [General] header, up to the next one. Adds the header
/// if there is none.
fn general(lines: &mut Vec<String>) -> (usize, usize) {
    let header = lines.iter().position(|l| section_of(l).is_some_and(|name| name.eq_ignore_ascii_case("General")));
    let start = header.unwrap_or_else(|| {
        lines.push("[General]".into());
        lines.len() - 1
    }) + 1;
    let end = lines[start..].iter().position(|l| section_of(l).is_some()).map_or(lines.len(), |n| start + n);
    (start, end)
}

/// Behind the last line with something in it.
fn after_text(lines: &[String], start: usize, end: usize) -> usize {
    (start..end).rev().find(|&i| !lines[i].trim().is_empty()).map_or(start, |i| i + 1)
}

fn section_of(line: &str) -> Option<&str> {
    let name = line.trim().strip_prefix('[')?;
    Some(name.split(']').next().unwrap_or(name).trim())
}

fn key_of(line: &str) -> Option<&str> {
    let line = &line[..scan(line).end];
    line.split_once('=').map(|(key, _)| key.trim())
}

struct Scan {
    /// Where the comment starts, or the end of the line.
    end: usize,
    in_quotes: bool,
    /// Ends in a backslash that would join the next line to this one.
    joins: bool,
}

fn scan(line: &str) -> Scan {
    let mut in_quotes = false;
    let mut escaped = false;
    for (i, c) in line.char_indices() {
        match c {
            _ if escaped => escaped = false,
            '\\' => escaped = true,
            '"' => in_quotes = !in_quotes,
            ';' if !in_quotes => return Scan { end: i, in_quotes, joins: false },
            _ => {}
        }
    }
    Scan { end: line.len(), in_quotes, joins: escaped }
}

/// To Qt a line with a missing quote goes on to the next quote or the end of
/// the file, and hides every setting in between.
fn closed(line: &str) -> String {
    let scan = scan(line);
    let mut line = line.to_string();
    if scan.joins {
        line.pop();
    }
    if scan.in_quotes {
        line.push('"');
    }
    line
}

/// The value as Qt writes it.
fn encoded(value: &str) -> String {
    let quoted = value.trim() != value || value.contains([',', ';', '=', '"']);
    let mut out = String::new();
    if value.starts_with('@') {
        out.push('@');
    }
    let mut after_code = false;
    for c in value.chars() {
        // A digit right after a \x code would count as part of it.
        let code = c.is_ascii_control() || (after_code && c.is_ascii_hexdigit());
        match c {
            '"' | '\\' => out.extend(['\\', c]),
            _ if code => out.push_str(&format!("\\x{:x}", c as u32)),
            _ => out.push(c),
        }
        after_code = code;
    }
    if quoted {
        format!("\"{out}\"")
    } else {
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::{symlink, PermissionsExt};

    /// Without the explanation, which its own tests cover.
    fn changed(text: &str, changes: &[(&str, &str)]) -> String {
        let new = updated(text, changes);
        assert_eq!(updated(&new, changes), new, "a second save changes nothing");
        new.replace(&format!("\n{HIDDEN}\n"), "")
    }

    #[test]
    fn only_the_changed_value_changes() {
        let text = "; mine\n# also mine\n[General]\n\n; the look\ntheme = dark  ; for now\nhardLimitDb=-10\n\n[Other]\ntheme=x\n";
        let new = changed(text, &[("theme", "light"), ("hardLimitDb", "-10")]);
        assert_eq!(new, text.replace("theme = dark", "theme = light"));
    }

    #[test]
    fn new_keys_go_to_the_end_of_general_above_the_explanation() {
        assert_eq!(changed("[General]\na=1\n\n[Other]\nb=2\n", &[("c", "3")]), "[General]\na=1\nc=3\n\n[Other]\nb=2\n");
        let new = updated("", &[("a", "1")]);
        assert_eq!(new, format!("[General]\na=1\n\n{HIDDEN}\n"));
        assert_eq!(updated(&new, &[("b", "2")]), format!("[General]\na=1\nb=2\n\n{HIDDEN}\n"));
    }

    #[test]
    fn a_missing_or_broken_general_header() {
        assert_eq!(changed("a=1\n", &[("a", "2")]), "a=2\n[General]\n");
        assert_eq!(changed("[Old]\na=1\n", &[("a", "2")]), "[Old]\na=1\n[General]\na=2\n");
        assert_eq!(changed("[General\n}{ hello\n", &[("a", "2")]), "[General\n}{ hello\na=2\n");
    }

    #[test]
    fn the_last_of_several_lines_counts() {
        assert_eq!(
            changed("[General]\na=1\na=2\n;a=3\n#a=4\n", &[("a", "5")]),
            "[General]\na=1\na=5\n;a=3\n#a=4\n"
        );
    }

    #[test]
    fn empty_values() {
        assert_eq!(changed("[General]\na=\nb = ; none\n", &[("a", "1"), ("b", "2")]), "[General]\na=1\nb =2 ; none\n");
        assert_eq!(changed("[General]\na=1 ; one\n", &[("a", "")]), "[General]\na= ; one\n");
    }

    #[test]
    fn a_missing_quote_hides_no_other_setting() {
        assert_eq!(
            changed("[General]\nsound=\"glass\nx=a\\\ntheme=dark\n", &[("theme", "light")]),
            "[General]\nsound=\"glass\"\nx=a\ntheme=light\n"
        );
    }

    #[test]
    fn a_missing_key_is_added_and_a_hidden_one_kept() {
        assert_eq!(
            changed("[General]\n# my 5\" speaker\na=1\n", &[("a?", "2"), ("b?", "3")]),
            "[General]\n# my 5\" speaker\"\na=1\nb=3\n"
        );
    }

    #[test]
    fn values_are_written_as_qt_does() {
        assert_eq!(encoded("/tmp/a b.oga"), "/tmp/a b.oga");
        assert_eq!(encoded("/tmp/å, b;c=\"d\".oga"), "\"/tmp/å, b;c=\\\"d\\\".oga\"");
        assert_eq!(encoded("/a\\b"), "/a\\\\b");
        assert_eq!(encoded("/a\nbz"), "/a\\xa\\x62z");
        assert_eq!(encoded("@a"), "@@a");
        // A ; or " inside the quotes is no comment and no end.
        let line = format!("[General]\nf={} ; note\n", encoded("/a;b\"c"));
        assert_eq!(changed(&line, &[("f", "/d")]), "[General]\nf=/d ; note\n");
    }

    #[test]
    fn the_explanation_is_added_once_and_leaves_used_settings_alone() {
        let new = updated("[General]\nosdTheme=dark\naccentGlass=#123456\n", &[]);
        assert!(new.starts_with("[General]\nosdTheme=dark\naccentGlass=#123456\n\n# Two extras"), "{new}");
        assert!(!new.contains("#osdTheme=") && !new.contains("#accentGlass="), "{new}");
        assert!(new.contains("#accentDark=#F1CD9E\n"), "{new}");
        // Used by removing the # in place.
        let used = updated("", &[]).replace("#osdTheme=glass", "osdTheme=glass");
        assert_eq!(updated(&used, &[]), used);
    }

    #[test]
    fn the_explanation_names_the_real_default_accents() {
        for (theme, palette) in [
            ("Light", include_str!("../../../plasmoid/contents/ui/FlyoutPaletteLight.qml")),
            ("Dark", include_str!("../../../plasmoid/contents/ui/FlyoutPaletteDark.qml")),
            ("Glass", include_str!("../../../plasmoid/contents/ui/FlyoutPaletteGlass.qml")),
            ("Frosted", include_str!("../../../plasmoid/contents/ui/FlyoutPaletteFrosted.qml")),
        ] {
            let accent = palette.split("themeAccent: \"").nth(1).and_then(|s| s.split('"').next()).unwrap();
            assert!(HIDDEN.contains(&format!("#accent{theme}={}", accent.to_uppercase())), "{theme} is {accent}");
        }
    }

    #[test]
    fn bad_arguments() {
        for bad in ["theme", "=x", "?=x", "a b=1", "[a]=1"] {
            assert!(parse_pair(bad).is_err(), "{bad}");
        }
        assert_eq!(parse_pair("f=/a=b"), Ok(("f", "/a=b")));
        assert_eq!(parse_pair("f?=1"), Ok(("f?", "1")));
        assert!(run(&[]).is_err());
    }

    fn folder(name: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!("devialet-ctl-{}-{name}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn saving_keeps_links_and_permissions_and_leaves_nothing_behind() {
        let dir = folder("link");
        fs::write(dir.join("real.conf"), "[General]\na=1\n").unwrap();
        fs::set_permissions(dir.join("real.conf"), fs::Permissions::from_mode(0o600)).unwrap();
        symlink(dir.join("real.conf"), dir.join("link.conf")).unwrap();
        save(&dir.join("link.conf"), &[("a", "2")]).unwrap();
        assert!(fs::symlink_metadata(dir.join("link.conf")).unwrap().is_symlink());
        assert!(fs::read_to_string(dir.join("real.conf")).unwrap().starts_with("[General]\na=2\n"));
        assert_eq!(fs::metadata(dir.join("real.conf")).unwrap().permissions().mode() & 0o777, 0o600);
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 2);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_new_file_gets_its_folder_and_an_unchanged_one_is_not_written() {
        let dir = folder("new");
        let path = dir.join("config/a.conf");
        save(&path, &[("a", "1")]).unwrap();
        let before = fs::metadata(&path).unwrap().modified().unwrap();
        std::thread::sleep(std::time::Duration::from_millis(20));
        save(&path, &[("a", "1")]).unwrap();
        assert_eq!(fs::metadata(&path).unwrap().modified().unwrap(), before);
        fs::remove_dir_all(dir).unwrap();
    }

    #[test]
    fn a_failed_save_leaves_the_old_file() {
        let dir = folder("fail");
        let path = dir.join("a.conf");
        fs::write(&path, "[General]\na=1\n").unwrap();
        fs::set_permissions(&path, fs::Permissions::from_mode(0o444)).unwrap();
        assert!(save(&path, &[("a", "2")]).is_err());
        assert_eq!(fs::read_to_string(&path).unwrap(), "[General]\na=1\n");
        assert_eq!(fs::read_dir(&dir).unwrap().count(), 1);
        fs::remove_dir_all(dir).unwrap();
    }
}
