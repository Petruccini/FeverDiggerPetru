# Digger Fever

A 2D mining/exploration game built with Godot 4. Play as a small astronaut who travels the galaxy aboard a spaceship, landing on alien planets and descending into their depths inside a drill capsule to extract resources.

## Concept

The player controls an astronaut on an interplanetary journey. Upon reaching a planet, they board a drill capsule and dig downward through layers of terrain — grass, dirt, stone, and ore deposits — collecting materials that grow rarer and more valuable the deeper they go.

## Gameplay Loop

1. **Travel** — Pilot the spaceship between planets across the galaxy
2. **Land** — Touch down on a new planet and prepare the drill capsule
3. **Dig** — Descend into the planet, breaking tiles and collecting materials
4. **Resurface** — Return to your spaceship and spend your resources

## Tech Stack

- **Engine:** Godot 4.7 (GDScript 2.0)
- **Renderer:** GL Compatibility (D3D12 on Windows)
- **Stretch mode:** canvas_items / expand

## Project Structure

```
digger-fever-alpha/
├── project.godot
├── scenes/
│   └── main/Main.tscn         # Entry scene: WorldGrid + Camera2D
├── scripts/
│   ├── autoloads/
│   │   └── GameManager.gd     # Singleton: score, depth, signals
│   ├── main/
│   │   └── Main.gd            # Camera pan/zoom, click-to-break input
│   └── world/
│       └── WorldGrid.gd       # Grid data + _draw() tile renderer
├── assets/
│   └── textures/              # Placeholder, WIP
└── docs/
    └── ai-context/            # AI assistant context files
```

## World / Tile System

The planet surface is represented as a 2D grid (`WorldGrid`):

| Tile Type       | Notes                   |
|-----------------|-------------------------|
| AIR             | Empty space             |
| GRASS           | Surface layer           |
| DIRT            | Shallow underground     |
| EXCAVATED_TILES | Earth digged and darker |
| STONE           | Mid-depth layer         |
| COAL            | Common ore              |
| IRON_ORE        | Mid-tier ore            |
| GOLD_ORE        | Rare ore, deeper layers |
| BEDROCK         | Indestructible floor    |

## Development Status

Alpha — core grid rendering and tile-breaking mechanics are in place. Spaceship travel, drill capsule physics, and inventory systems are planned.

## Getting Started

1. Clone the repository
2. Open `project.godot` in Godot 4.7+
3. Press **F5** to run

## License

TBD
