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
