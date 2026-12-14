# OCTAVA

Ajedrez de escritorio para Windows: clásico a la vista, con alma en los detalles, hecho para aprender.
«Todo peón llega.»

## Descargar y jugar

Descarga la última versión en **[Releases](https://github.com/JuanR15022/octava/releases/latest)** (Octava, carpeta en .zip).
Windows 10/11, sin instalar nada y sin internet.

Proyecto de Juan José Restrepo, hecho con asistentes de IA (Claude, Codex y Gemini) bajo su dirección.
Código bajo licencia MIT; las voces y los recursos de terceros tienen sus propias condiciones (ver `LICENSE` y `CREDITS.md`).


- Plan completo y decisiones: [docs/PLAN.md](docs/PLAN.md)
- En qué va: [docs/PROGRESO.md](docs/PROGRESO.md)
- Reglas para las IA que programan aquí: [AGENTS.md](AGENTS.md)
- Créditos y licencias: [CREDITS.md](CREDITS.md)

## Preparar y comprobar
```bash
bash tools/preparar.sh          # enlaza Godot 4.7.2 desde ../vector-zero
bash tools/instalar_motores.sh  # descarga Stockfish 19 a motores/stockfish/bin
bash tools/check.sh             # importación + pruebas (unos 30 s)
bash tools/check.sh --largo     # perft profundo y 300 partidas contra Stockfish (unos 5 min)
```
