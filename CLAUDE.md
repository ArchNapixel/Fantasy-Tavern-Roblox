# Fantasy Tavern (Roblox)

High-fantasy tavern game. Rojo project: `src/server`, `src/client`, `src/shared`. See [ROADMAP.md](ROADMAP.md) for what's planned.

## Workflow

1. **Plan first, wait for approval.** For every task I give, write a plan and stop. Do not edit files, run builds, or start the work until I approve.
2. **Improve the idea.** While planning, always look for ways to make the idea better (gameplay, polish, performance, simpler approach, missing edge cases) and put those suggestions in the proposal, clearly marked as optional additions so I can accept or drop them.
3. **Suggest a commit after the work, never before.** Once a change is finished, end with a suggested commit message. Do not mention or propose commits while planning or starting. Only run `git commit` if I ask. Never push.
4. **Keep the roadmap current.** After finishing a roadmap item, tick it in ROADMAP.md.

## Style

- The look is high fantasy: arcane glow, stone, marble, gold, violet/cyan magic. Avoid cozy-rustic or generic-village styling.
- Luau, strict-friendly types where cheap. World is built by code in `Map.luau`.
