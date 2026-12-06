# Fase 4: movilidad y progresión entre partidas

Fecha: 2026-12-06 · Pedido del usuario: "continúa con lo que teníamos planeado, sin preguntarme".
Las decisiones de diseño las tomó Claude.

## Movilidad
- **Acometida divina** (sustituye a la voltereta; Ctrl o Mayús): 6 m en 0,22 s, invulnerable,
  atraviesa a los demonios (deja de chocar con su capa) y daña una vez a cada uno que cruza (30 de
  base, con Daño, Crítico, Robo de vida y Fervor), apartándolos hacia un lado. Recarga 1 s (la reduce
  Paso celestial). Una en el aire, recta y sin caer. Deja una estela de luz dorada; aleteo de alas.
  El HUD muestra la recarga debajo de la experiencia.
- **Doble salto**: un salto extra en el aire (4,3 m/s) con aleteo de las alas de luz.
- **Planeo**: manteniendo Espacio mientras se cae, la caída se limita a 1,6 m/s y se va un 15 % más
  rápido. Alas de luz procedurales (`LightWings`: 7 plumas por ala, material aditivo, sin sombras).

## Progresión entre partidas (`MetaProgress`, user://progreso.cfg)
- Al terminar (derrota o victoria) se guardan las almas que sobran + 2 por oleada alcanzada
  (+25 por vencer al Señor de las Sombras). La pantalla final lo muestra.
- **Santuario de la Luz** (pantalla de inicio, también al reiniciar): se gastan las almas en
  bendiciones permanentes y se empieza con "Comenzar la cruzada" (o Intro).

| Bendición | Efecto por nivel | Máx. | Coste |
|---|---|---|---|
| Bendición de vida | +15 de vida máxima | 5 | 20 + 15 por nivel |
| Fervor | +6 % de daño de todas las armas | 5 | 25 + 15 por nivel |
| Paso celestial | −12 % de recarga de la acometida | 3 | 20 + 20 por nivel |
| Reliquia inicial | una reliquia común al azar | 2 | 40 + 40 por nivel |
| Arma inicial | una segunda arma al azar | 1 | 60 |

Las pruebas usan `user://progreso_pruebas.cfg` y saltan el santuario (`Sanctuary.skip`).

## Siguiente (pendiente de la fase)
Segundo mapa (catedral en llamas), jefe intermedio en la oleada 5 y armas nuevas.

## Movimiento menos tosco y juego más lento (pedido del usuario)
"Que el movimiento no sea tosco" (animaciones rígidas) y "la velocidad en general más lenta".
Diagnóstico con una secuencia de fotogramas: giro de 90° en 4 fotogramas, arranque y parada
instantáneos, espada horizontal y fija al correr, y "andar" era la carrera ralentizada (×1,6 a 6,5 m/s).
- Velocidad: caballero 6,5 → 5 m/s; demonios y bolas de fuego un 20 % más lentos; acometida 5 m.
- Animaciones (build_knight.py): andar de verdad (Mixamo "sword and shield walk", 1,44 m/s) remuestreado
  al ciclo de la carrera (0,7 s) y con la misma fase, mezclados en sincronía (`sync`); espada baja e
  inclinada (muñeca a 125°) que se mece con el brazo.
- Godot: la animación sigue a la velocidad suavizada (pasa por andar al arrancar y frenar); fundidos de
  0,22 s; giro suave con tope de 540°/s; aceleración 32 y frenada 38 m/s²; cabeceo al acelerar/frenar
  (máx. 7°) y 18° hacia delante en la acometida; aterrizaje solo en caídas de más de 5,5 m/s.

## Postura de la espada (pedido del usuario)
"Quieto, la espada apoyada en el hombro; al moverse, a dos manos, como si fuera a atacar."
`SwordGrip` (SkeletonModifier3D, IK de dos huesos en los brazos tras la animación):
- Quieto: puño derecho delante del hombro y la hoja hacia atrás (≈24° sobre la horizontal),
  apoyada en la hombrera.
- Moviéndose o en el aire: a dos manos delante del cuerpo, la punta arriba y adelante; la mano
  izquierda coge la empuñadura 10,5 cm bajo la derecha (reflejo de la derecha).
- Las posturas siguen la posición y el giro del pecho, pero solo un 25 % de su inclinación (la
  carrera de Mixamo inclina el pecho casi 50°). Cambio suave entre ambas (6/s); sin efecto al morir.
- Colisión en reposo ("que no atraviese el hombro"): la hoja choca con la armadura del hombro
  (vértices reales de las piezas de los huesos shoulder_R, chest y neck, uno por celda de 1,5 cm,
  ~760 puntos que siguen la animación). La postura apunta un poco por debajo del hombro, como si
  pesara, y la hoja gira sobre el puño lo justo para quedar apoyada encima (margen de 1,6 cm). El
  yelmo (plumas por encima de la hoja) y el halo (luz) no cuentan. Puño a la altura del hombro.
