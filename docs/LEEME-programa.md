# OCTAVA

Ajedrez de escritorio para Windows. Abre `Octava.exe`: no hay que instalar nada.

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
