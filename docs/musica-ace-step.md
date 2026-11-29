# Música del juego con ACE-Step 1.5

ACE-Step 1.5 (https://github.com/ace-step/ACE-Step-1.5, licencia MIT) genera canciones a partir de
una descripción ("caption") y una letra con etiquetas de estructura. Úsalo en tu PC (interfaz
Gradio) o en la web gratuita oficial que enlaza su GitHub.

## Cómo generarlas
1. Pega el **Caption** de la pista en el campo de descripción (en inglés funciona mejor).
2. En **Lyrics** pega la estructura indicada (solo etiquetas: la música es instrumental, con coro
   sin palabras).
3. Pon la **duración** y el **BPM** indicados.
4. Genera 2–4 versiones y quédate con la mejor.
5. En **Audio Format** elige **mp3** (ACE-Step no guarda en .ogg). Guárdala con el nombre
   indicado (`combate.mp3`, `jefe.mp3`…) y pásamela (o ponla en `assets/music/`).

Su aviso pide comprobar que el resultado no se parezca demasiado a una canción existente.

---

## 1. `combate.mp3` — oleadas 1 a 9 (en bucle)
- **Duración:** 180 s · **BPM:** 140 · **Tonalidad:** D minor
- **Caption:**
  > Epic dark fantasy battle music for a holy knight fighting a demon horde in a burning gothic
  > castle. Driving orchestral percussion, taiko and war drums, fast staccato low strings, heroic
  > brass stabs, wordless Latin-style choir, cathedral pipe organ accents, intense and relentless,
  > cinematic, instrumental, seamless loop
- **Lyrics:**
  ```
  [Intro]
  [Instrumental]
  [Build]
  [Instrumental]
  [Climax]
  [Instrumental]
  [Instrumental]
  [Outro]
  ```

## 2. `jefe.mp3` — oleada 10: el Señor de las Sombras (en bucle)
- **Duración:** 180 s · **BPM:** 150 · **Tonalidad:** C minor
- **Caption:**
  > Apocalyptic boss battle music, demonic lord rising under a blood red moon. Massive dark choir
  > chanting, thunderous pipe organ, heavy orchestral hits, pounding war drums, dissonant brass,
  > aggressive tremolo strings, epic and terrifying, hellish atmosphere, cinematic, instrumental,
  > seamless loop
- **Lyrics:**
  ```
  [Intro]
  [Instrumental]
  [Build]
  [Instrumental]
  [Climax]
  [Instrumental]
  [Climax]
  [Instrumental]
  ```

## 3. `victoria.mp3` — al ganar
- **Duración:** 40 s · **BPM:** 90 · **Tonalidad:** D major
- **Caption:**
  > Triumphant holy victory fanfare after defeating the demon lord. Radiant brass fanfare, soaring
  > strings, angelic choir, church bells, warm and glorious, dawn breaking, cinematic, instrumental
- **Lyrics:**
  ```
  [Intro]
  [Instrumental]
  [Outro]
  ```

## 4. `derrota.mp3` — al morir
- **Duración:** 30 s · **BPM:** 60 · **Tonalidad:** D minor
- **Caption:**
  > Somber requiem for a fallen holy knight. Slow mournful solo cello, distant wordless choir,
  > soft low organ, tolling funeral bell, sorrowful and quiet, dark fantasy, instrumental
- **Lyrics:**
  ```
  [Intro]
  [Instrumental]
  [Outro]
  ```

---

## En el juego
`scripts/game/music_manager.gd` reproduce `assets/music/<pista>.mp3` (o .ogg / .wav) con fundidos: combate en las
oleadas 1–9, jefe en la 10, y victoria o derrota al terminar. Si falta un archivo, esa pista no
suena y el juego sigue igual.
