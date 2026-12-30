// Prevents additional console window on Windows in release, DO NOT REMOVE!!
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
  // ssh starts this executable to ask for a password. Answer and exit without opening a window.
  if pcosmos_lib::answer_askpass() {
    return;
  }
  pcosmos_lib::run();
}
