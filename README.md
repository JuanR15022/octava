# OCTAVA

Ajedrez de escritorio para Windows: clásico a la vista, con alma en los detalles, hecho para aprender.
«Todo peón llega.» Bots por niveles, rivales con personalidad, aperturas, lecciones, finales, revisión de partidas con
explicaciones y vista 3D opcional.

## Descargar y jugar

1. Baja `Octava-0.8.2-windows.zip` desde **[Releases](https://github.com/JuanR15022/octava/releases/latest)**.
2. Descomprímelo (clic derecho → Extraer todo) y abre `Octava\Octava.exe`. No hay que instalar nada.
- Windows puede mostrar «Windows protegió su PC» porque el archivo no está firmado: pulsa **Más información → Ejecutar de todas formas**.

Windows 10/11 de 64 bits. Funciona sin internet.

Proyecto de Juan José Restrepo, hecho con asistentes de IA (Claude, Codex y Gemini) bajo su dirección.
Código bajo licencia MIT; las voces y los recursos de terceros tienen sus propias condiciones (ver `LICENSE` y `CREDITS.md`).

## Qué hay en esta carpeta
- `Octava.exe` — el programa completo.
- `motores/` — Stockfish y Lc0 con las redes de Maia. Son programas aparte (licencia GPL) que OCTAVA arranca para
  pensar las jugadas de los rivales y revisar tus partidas. Deben quedarse junto al `.exe`. Sin ellos se puede jugar
  entre dos personas, pero no contra el bot.
- `CREDITS.md` y `licencias/` — de quién es cada cosa y con qué licencia. `licencias/FUENTES-GPL.md` dice dónde está
  el código fuente de los motores.

## Para llevarlo a otro PC
Copia la carpeta entera (o el ZIP portable) y abre `Octava.exe`. Windows 10 u 11 de 64 bits.

## Dónde quedan tus cosas
Tus partidas, tu nivel, tu progreso y tus ajustes se guardan en `%APPDATA%\Godot\app_userdata\OCTAVA`, no en esta
carpeta: al copiar el programa a otro PC no viajan con él (cópialos aparte si los quieres llevar).

## Cómo se juega
- **Ratón**: clic en la pieza y clic en la casilla, o arrástrala.
- **Teclado**: flechas para mover el cursor por el tablero, Enter para elegir y soltar, Esc para cancelar.
- **Mando**: cruceta o palanca para el cursor, el botón de aceptar para elegir y soltar, el de cancelar para soltar.
- También puedes escribir la jugada (por ejemplo `Cf3` o `e4`) en la casilla de texto de la partida.

## Voz y conexión
El programa funciona sin internet. Las frases fijas (lo que dicen los rivales, el narrador y las explicaciones de
Aprender) vienen grabadas con voces naturales y suenan en cualquier PC. Lo que cambia en cada partida (los comentarios
de la revisión) usa las voces de Windows; solo si en ese PC existe la variable `ELEVENLABS_API_KEY` usa además ese servicio. «Traer de lichess» (en Mis partidas) sí necesita conexión.

## Los niveles de los rivales
Los números que ves junto a cada rival y cada nivel del bot salen de un torneo de calibración contra Stockfish limitado
(`datos/calibracion.json`). Son de **esa** escala, con su margen de error; no equivalen al Elo de lichess, chess.com ni la FIDE.

## Para desarrolladores

Hecho con Godot 4.7.2. Pon el editor de Godot 4.7.2 en `tools/godot/` y luego:

```bash
bash tools/instalar_motores.sh  # descarga Stockfish 19 y Lc0 con Maia a motores/
bash tools/check.sh             # importación + pruebas (unos 30 s)
bash tools/check.sh --largo     # perft profundo y 300 partidas contra Stockfish (unos 5 min)
bash tools/exportar.sh          # exporta a build/Octava/
```

- Plan y decisiones de diseño: [docs/PLAN.md](docs/PLAN.md)
- Historial de versiones: [docs/PROGRESO.md](docs/PROGRESO.md)
- Créditos y licencias: [CREDITS.md](CREDITS.md)
