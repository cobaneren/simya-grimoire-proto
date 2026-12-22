# Simya Grimoire (Prototype)

A small Godot 4.8 (GDScript) landscape bullet-heaven roguelite prototype built to test whether **spell synthesis** is fun.

## Current Status
- **Step 1 — Movement & Enemies**
  - Landscape arena (`1280×720`) with grid floor and boundary walls
  - Player walking only (no dash): WASD / Arrow keys on PC, virtual joystick on mobile
  - 8 slow weak respawning enemies + 1 tanky enemy
  - `DEBUG: +1 Level` button stub in the top-right corner

## Android Debug APK
Every push to `main` runs the headless smoke test, builds a debug APK with **Godot 4.8-stable** via GitHub Actions, increments `version/code` using `github.run_number`, signs with the fixed debug keystore stored in GitHub Actions secrets, and publishes a **new GitHub Release** with a unique tag (`v0.1.<run_number>`) for easy updates via Obtainium.
