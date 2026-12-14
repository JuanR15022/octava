# Muestras de enseñanza de OCTAVA 0.8.0

Las frases están escritas para quien ya sabe mover las piezas y quiere entender el propósito de la jugada. Se comprueba que la posición sostenga la explicación, que la respuesta del rival sea legal y que el consejo indique algo que el jugador pueda buscar en el tablero.

## Revisión de una partida real

Las 66 medias jugadas de la partida terminada del 11 de diciembre se analizaron con Stockfish 19 a 24.000 nodos por posición. Estas diez muestras cubren desarrollo, una respuesta defensiva, pérdida material, enroque y mate. El número de la izquierda indica el orden de la muestra.

| # | Jugada | Frase del juego | Juicio |
|---|---|---|---|
| 1 | 1.e4 | Con e4 luchas por el centro y liberas el alfil. Si el rival juega e5, con Cf3 amenazas ganar el peón. | Nombra una pieza liberada y enlaza el plan a una respuesta concreta. |
| 2 | 2.f3 | Tras f3, el rival puede responder con e5. Era mejor exd5. Con ella luchas por el centro. | La alternativa captura el peón que llegó al centro. La variante muestra que las negras pueden ocuparlo con su segundo peón si se juega f3. |
| 3 | 4.g3 | Con g3 liberas el alfil. Si el rival juega Ac5, con Ch3 desarrollas el caballo. | El avance libera la diagonal del alfil de rey. La frase deja una continuación que se puede probar. |
| 4 | 5…dxe4 | Con dxe4 luchas por el centro. Si el rival juega Cc3, con Cgf6 defiendes el peón, que estaba en peligro. | Identifica el propósito del caballo. La distinción entre ambos caballos importa porque los dos pueden ir a f6. |
| 5 | 9.e5 | Con e5 amenazas ganar el caballo y luchas por el centro. Si el rival juega Cd5, con Ce2 desarrollas el caballo. | El peón de e5 ataca al caballo en f6. La respuesta muestra cómo el rival puede salvarlo. |
| 6 | 13.Ad3 | Tras Ad3, el rival responde Cc5 y gana material (1 a su favor). Era mejor Cc3. Con ella desarrollas el caballo y luchas por el centro. | El caballo entra en c5 atacando al alfil. La pérdida de material se concreta en la variante después de retirar el alfil. |
| 7 | 16.O-O | Tras O-O, el rival responde Cxb3+ y gana material (7 a su favor). Era mejor Cc3. Con ella ganas 2 puntos de material en esta línea. | Enrocar deja la secuencia de jaque y captura de torre. La frase corregida conserva el coste observado y el porqué de la alternativa en tres frases. |
| 8 | 17…Cxa1 | Con Cxa1 te llevas una torre, que estaba sin defensa. Si el rival juega Ae4, puedes seguir con O-O-O. | El tablero muestra la torre de a1 desprotegida. La continuación enseña qué puede hacer luego el bando que la tomó. |
| 9 | 32…Td1+ | Con Td1+ fuerzas el mate en 2 jugadas: haga lo que haga el rival, no tiene defensa. | En el cálculo a dos, la dama blanca puede interponerse en e1 y la torre la toma con mate. |
| 10 | 33…Txe1# | Con Txe1# das jaque mate. El rival no puede mover su rey a salvo, bloquear el jaque ni capturar la pieza que lo da. | Expone las tres defensas que se pueden buscar para comprobar el mate en el tablero. |

## Aperturas

Stockfish 19 comprobó **223 medias jugadas** de 16 fichas, con línea principal y alternativa. Para cada posición se comparó la búsqueda libre con la misma búsqueda forzando la jugada de la ficha, a 32.000 nodos. La mayor diferencia observada fue de **33 centipeones**, en …Ae7 de la Catalana. Las cifras de abajo se leen desde el bando que mueve. Los nombres y ECO salen del catálogo abierto. La selección cubre las familias que aparecen en la sección de aperturas populares consultada. [Catálogo de Lichess, CC0](https://github.com/lichess-org/chess-openings) · [Aperturas populares de Chess.com](https://www.chess.com/openings)

| # | Apertura | Frase del juego | Ficha / primera opción · juicio |
|---|---|---|---|
| 11 | Gambito de dama | Con c4 atacas el peón de dama. Si el rival lo acepta, puedes ocupar el centro mientras preparas la recuperación del peón. | +23 / +23. Explica qué gana el jugador a cambio de ofrecer el peón. |
| 12 | Gambito de dama aceptado | Con Axc4 recuperas el peón, desarrollas el alfil y despejas el camino del rey para enrocar. | +29 / +29. La recuperación aprovecha un turno de desarrollo. |
| 13 | Gambito de dama rehusado | Con Ag5 atacas el caballo que sostiene el peón de dama. Si se aparta, el alfil puede atacar la dama. | +25 / +26. Conecta la clavada con la disputa por el centro. |
| 14 | Española | Con Ab5 atacas el caballo que defiende el peón central. Mientras el rival decide cómo protegerlo, puedes preparar el enroque. | +35 / +35. El objetivo es el defensor del peón de e5. |
| 15 | Italiana | Con Ac4 apuntas al peón cercano al rey que solo defiende su rey. También despejas el camino del enroque. | +20 / +35. Combina una amenaza visible con el objetivo inmediato de desarrollar. |
| 16 | Siciliana Najdorf | Con a6 controlas la casilla de salto del caballo de dama blanco en ese flanco. También preparas el avance del peón vecino para ganar espacio. | −31 / −31. Permite buscar b5 en el tablero como casilla de control y como ruptura futura. |
| 17 | Siciliana Alapin | Con c3 apoyas el próximo avance de tu peón de dama. Así puedes disputar el centro aunque el rival cambie allí. | +21 / +38. Anticipa por qué puede entrar d4 en una variante donde los peones cambian pronto. |
| 18 | Caro-Kann | Con Af5 sacas el alfil antes de que tu propio peón de rey cierre su diagonal. Así mantienes una pieza activa fuera de la cadena. | −33 / −33. El jugador puede identificar de inmediato qué peón bloquearía al alfil. |
| 19 | Londres | Con Af4 sacas el alfil antes de jugar el peón de rey. Así puedes reforzar el centro sin encerrar esa pieza. | +13 / +17. Relaciona el orden de jugadas con el espacio que conserva el alfil. |
| 20 | Catalana | Con Ag2 colocas el alfil en una diagonal larga hacia el centro y el flanco de dama. Su presión aumenta cuando se despeja el centro. | +21 / +21. La importancia del alfil se entiende incluso antes de recuperar el peón. |

## Finales y lecciones

| # | Ejercicio | Frase del juego | Juicio |
|---|---|---|---|
| 21 | Mate con dos torres, paso 2 | Alterna las torres como peldaños de una escalera. Si el rey se acerca a una de ellas, muévela al otro extremo sin soltar el corte. | La imagen de la escalera ayuda a recordar el orden. El segundo consejo responde al intento natural de acercarse a una torre. |
| 22 | Rey y peón, paso 3 | Imagina un cuadrado con un lado desde el peón hasta la última fila. Si el rey rival está dentro o puede entrar en su turno, alcanza al peón si nadie lo bloquea. Si el peón puede salir dos casillas, dibuja el cuadrado una fila por delante. | La regla permite decidir en el tablero e incluye el avance inicial doble. |
| 23 | Ruptura de peones, paso 2 | Si captura, avanza tu peón del lado contrario. Cuando ese peón atraiga la última captura, libera el que dejaste en el otro extremo. | En el ejercicio ambos lados son simétricos. La frase sirve con cualquiera de las dos primeras capturas. |
| 24 | Lucena, paso 2 | Prepara la torre en la cuarta fila para construir el puente. Empieza a sacar tu rey de la casilla de coronación y mantenlo cerca del peón. | Fija el objetivo antes de la serie de jaques. El paso siguiente muestra para qué servía colocar la torre ahí. |
| 25 | Philidor, paso 3 | Entonces retira la torre para dar jaques por detrás. Conserva distancia entre la torre y el rey que quieres hostigar. | «Entonces» sigue al avance del peón a sexta. El momento de cambiar de defensa queda definido por lo que acaba de jugar el rival. |
| 26 | Mate con dos alfiles, paso 2 | Trae tu rey y avanza la barrera cuando esté protegida. Trabaja hacia un borde y después hacia una esquina. | La barrera de alfiles y el apoyo del rey dan un objetivo intermedio visible antes del mate. |
| 27 | Enroque en la lección de apertura | Enrocar aparta tu rey del centro. Si las negras desarrollan el caballo, puedes llevar tu torre al centro para sostener el peón que ese caballo ataca. | La línea enroque, …Cf6 y Te1 es legal y explica la intervención de la torre tras el cambio de posición. |
| 28 | Defensa del pasillo, intento alternativo | Tu torre puede entrar en la última fila, pero la torre rival puede capturarla. Antes de entrar, comprueba quién controla la casilla de llegada. | La demostración reproduce Ta8 y …Txa8. Corregí una versión que llamaba jaque a Ta8 cuando la otra torre interrumpe la línea. |
| 29 | Horquilla de caballo | El caballo da jaque y ataca la torre a la vez. Tras el movimiento del rey, puedes tomar la torre. | Cc7+, …Rd7 y Cxa8 muestra ambos objetivos. El otro jaque de caballo deja la torre a salvo. |
| 30 | Clavada de alfil | El alfil apunta al rey a través de la torre. La torre no puede salir de la diagonal mientras el rey siga detrás. Si el rey se aparta como en la línea, puedes tomar la torre. | La continuación Ab5, …Rd8 y Axc6 ilustra la clavada. La frase condiciona la captura a lo que hace el defensor. |
