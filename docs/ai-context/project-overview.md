# Digger Fever — Project Overview (AI Context)

> This file provides narrative and design context for AI assistants working on this codebase.

## What is Digger Fever?

Digger Fever is a 2D arcade-style mining game. The player is a small astronaut who travels the galaxy in their spaceship, visiting different planets. Upon landing, they switch to a **drill capsule** — a compact vehicle with a downward-facing drill — and excavate the planet's underground layers to collect valuable materials.

The game blends the classic "dig deeper for better loot" tension (think Motherload, SteamWorld Dig) with a planetary exploration framing that gives each digging session a sense of place and discovery.

---

## Core Fantasy

- The astronaut is small and alone in a vast galaxy — each planet is a self-contained adventure.
- Underground layers feel alive: dirt gives way to stone, stone hides ore veins, and the deeper you go the more valuable (and dangerous) things become.
- The drill capsule is the player's lifeline — running out of fuel or getting trapped means a failed run.

---

## Player Flow

```
Spaceship (galaxy map)
    └── Choose a planet
        └── Land → board drill capsule
            └── Dig down through terrain layers
                ├── Collect COAL, IRON_ORE, GOLD_ORE, etc.
                └── Resurface → back to spaceship
                    └── Spend resources / upgrade
```

---

## World Structure

Each planet generates a 2D tile grid:

- **Surface:** GRASS tiles across the top
- **Shallow:** DIRT layer, occasional COAL
- **Mid-depth:** STONE + IRON_ORE veins
- **Deep:** GOLD_ORE, rare minerals
- **Bottom:** BEDROCK (indestructible)

Broken tiles leave behind `EXCAVATED_TILES` — visually distinct darker cells that mark where the player has already dug. Ore probability scales with depth. The grid is rendered with a single `_draw()` call on a `Node2D` — no per-tile nodes exist at runtime.

---

## Technical Architecture

| Tile Type       | Notes                            |
|-----------------|----------------------------------|
| AIR             | Empty space                      |
| GRASS           | Surface layer                    |
| DIRT            | Shallow underground              |
| EXCAVATED_TILES | Dug-out earth, visually darker   |
| STONE           | Mid-depth layer                  |
| COAL            | Common ore                       |
| IRON_ORE        | Mid-tier ore                     |
| GOLD_ORE        | Rare ore, deeper layers          |
| BEDROCK         | Indestructible floor             |

---

## Technical Architecture

| System | File | Notes |
|---|---|---|
| Tile grid + rendering | `scripts/world/WorldGrid.gd` | `class_name WorldGrid`, `_draw()` renderer |
| Game state / score | `scripts/autoloads/GameManager.gd` | Autoload singleton |
| Camera + input | `scripts/main/Main.gd` | Pan (arrow keys), zoom (scroll), click-to-break |
| Entry scene | `scenes/main/Main.tscn` | Main > WorldGrid + Camera2D |

**Engine:** Godot 4.7, GDScript 2.0
**Renderer:** GL Compatibility (D3D12 on Windows)
**Tile size:** 16 px — Grid default: 80 × 50

---

## Planned Systems (not yet implemented)

- Spaceship / galaxy travel screen
- Drill capsule entity with physics, fuel, and drill strength
- Inventory and resource management
- Planet variety (different biomes, ore tables, hazards)
- Upgrade shop between runs
- Player astronaut character and animations

---

## Design Principles

- **Performance first:** the grid can be large; avoid spawning nodes per tile.
- **Depth as difficulty curve:** loot and danger both scale with how far down the player goes.
- **Short runs, high replayability:** each planet visit should feel like a complete micro-session.
