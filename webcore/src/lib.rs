//! Simulation core for the web app, exported to JS through wasm-bindgen.
use wasm_bindgen::prelude::*;

/// Smoke export: the crate version.
#[wasm_bindgen]
pub fn version() -> String {
    env!("CARGO_PKG_VERSION").to_string()
}
