use std::process::Command;

#[test]
fn help_lists_subcommands() {
    let out = Command::new(env!("CARGO_BIN_EXE_scaling_sim"))
        .arg("--help")
        .output()
        .unwrap();
    let text = String::from_utf8(out.stdout).unwrap();
    for sub in ["growth", "cycles", "wbe", "city", "firms"] {
        assert!(text.contains(sub), "--help lacks `{sub}`:\n{text}");
    }
}
