use std::{env, fs, path::{Path, PathBuf}, process};

fn main() {
    let args: Vec<String> = env::args().collect();
    let root = args.get(1).map(PathBuf::from).unwrap_or_else(|| PathBuf::from("."));
    let manifest = args.get(2).map(PathBuf::from).unwrap_or_else(|| PathBuf::from("loader-manifest.txt"));
    let manifest_path = if manifest.is_absolute() { manifest } else { root.join(manifest) };
    let contents = fs::read_to_string(&manifest_path).unwrap_or_else(|error| {
        eprintln!("loader: cannot read {}: {error}", manifest_path.display());
        process::exit(2);
    });
    let mut missing = Vec::new();
    let mut checked = 0usize;
    for raw in contents.lines() {
        let item = raw.trim();
        if item.is_empty() || item.starts_with('#') { continue; }
        checked += 1;
        let path = root.join(item);
        if !Path::new(&path).is_file() {
            missing.push(item.to_owned());
        }
    }
    if !missing.is_empty() {
        eprintln!("loader: {}/{} required resources are missing:", missing.len(), checked);
        for item in missing { eprintln!(" - {item}"); }
        process::exit(1);
    }
    println!("LuqFootball Rust loader check: {checked} resources ready.");
}
