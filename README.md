# Metal Unit — Port no oficial para Android (Launcher sin copyright)

Port no oficial de **Metal Unit** (JellySnow Studio / NEOWIZ) para dispositivos y consolas Android (**arm64-v8a**, IL2CPP, OpenGL ES 3).

> **Aviso legal:** **Este repositorio y la APK launcher NO contienen ningún archivo con copyright del juego** (sin texturas, sprites, música, efectos de sonido ni fuentes originales). Para jugar necesitas tu propia copia legal de **Metal Unit** en **Steam (Windows)**.
>
> Juego original: **JellySnow Studio** (publicado por **NEOWIZ**). Port Android: **Juanmote**. Proyecto comunitario no afiliado a los autores originales.

---

## Características del port Android (`v1.0.2`)

- **Paridad gráfica 1:1 con PC (Steam)**:
  - Reconstrucción 1:1 de todos los shaders propios de PC (DXBC → `HLSLcc` → OpenGL ES 3): agua del bosque, alerta roja, siluetas, balanceo de vegetación, hologramas, portales, etc.
  - Reparados los sprites `Tiled`/`Sliced` de paralaje a FullRect 1:1 y materiales con `ETC1_EXTERNAL_ALPHA`.
  - Soporte nativo y autoajuste de interfaz (`CanvasScaler Expand` + `resizeableActivity`) para cualquier relación de aspecto (**16:9, 20:9, 4:3, 8:7, 3:2, 1:1**) sin franjas negras ni recortes (`Letterboxing` desactivado por defecto).
- **Rendimiento y vídeo**:
  - Selector de **60 FPS / 120 FPS** en *Opciones → Vídeo*.
  - **6 Filtros de imagen** (*Nítido, Nítido suav., Suave, Scanlines, CRT, CRT curvo*) y **6 Perfiles de color** (*Original, TV antigua, Vívido, Noche, Sepia, Pantalla verde*) integrados en *Opciones → Vídeo* con vista previa en vivo en los 9 idiomas del juego.
- **Controles físicos y táctiles**:
  - **Mando físico (Odin, Retroid, Xbox, DualSense, 8BitDo, etc.)** vía Rewired nativo en Android + vibración háptica nativa (motor interno y mando externo) + iconos Xbox dinámicos al remapear botones.
  - **Controles táctiles con plantilla sci-fi**: arrancan ocultos, **solo se activan al tocar la pantalla** y se **desactivan al instante** al detectar cualquier pulsación o eje del mando físico. Botones semitransparentes en reposo que se dibujan completos al pulsarlos; en la cruceta solo se iluminan las direcciones tocadas (incluye diagonales). Editor visual de posición y tamaño desde el botón `TÁCTIL` en menús/pausa.
  - **Navegación táctil directa en menús** + táctiles activos en diálogos, cinemáticas y tutoriales.
- **Extras, DLC y partidas**:
  - **Exportar e Importar partida guardada (`.jly`)** mediante el selector nativo de Android (SAF) en *Opciones → Copias de seguridad*.
  - **DLC Comunidad / Armería** desbloqueado y **Workshop local in-game** (skins personalizadas desde `Android/data/com.juanmote.metalunit/files/WorkshopData/ItemSkins/` y `.../FalconSkins/`).
  - **Modo Asistencia nativo** corregido en español (`#NAME?` → `Armería desbloqueada`).

---

## Cómo instalar y jugar (Launcher + copia de Steam)

### Paso 1 — Copiar los archivos de tu copia de Steam al dispositivo Android
1. En **Steam** (PC): clic derecho en **Metal Unit** → *Administrar* → *Ver archivos locales*.
2. Copia la carpeta **`MetalUnit_Data`** (o solo los **30 archivos exactos** listados abajo manteniendo la misma estructura de subcarpetas) a tu dispositivo Android — puede estar tanto en la **memoria interna** como en una **tarjeta SD externa**.

### Paso 2 — Instalar y configurar el Launcher (solo la primera vez)
1. Instala **`MetalUnit-v1.0.2-launcher.apk`** (49 MB, requiere Android 7.0+ / API 24, `arm64-v8a`).
2. Abre **Metal Unit**. La primera vez aparecerá la pantalla de configuración.
3. Pulsa **«Seleccionar carpeta del juego»** y elige la carpeta del juego o directamente **`MetalUnit_Data`** (en memoria interna o SD externa).
4. El launcher desempaquetará los recursos necesarios de tu copia de Steam, verificará los CRC32 y generará el archivo OBB local en `Android/obb/com.juanmote.metalunit/`.
5. ¡Listo! A partir de ese momento el juego arrancará directamente (puedes borrar la copia temporal de `MetalUnit_Data` si quieres liberar espacio una vez generada la OBB).

> **Espacio libre necesario durante la primera configuración:** ~1,5 GB libres en almacenamiento interno (la OBB final ocupa ~1,2 GB).

---

## Archivos exactos necesarios de Steam (`MetalUnit_Data`)

Si prefieres no copiar la carpeta `MetalUnit_Data` completa, estos son los **30 archivos exactos** (más `globalgamemanagers` como archivo marcador de carpeta si seleccionas `MetalUnit_Data` directamente) que utiliza el launcher para la variante **`steam-win` (Steam Windows)**:

### 1. Raíz de `MetalUnit_Data/` (8 archivos + marcador)
| Archivo | Tamaño exacto (bytes) | Notas |
|---|---:|---|
| `MetalUnit_Data/globalgamemanagers` | *(marcador)* | Usado para reconocer la carpeta si la eliges directamente |
| `MetalUnit_Data/globalgamemanagers.assets.resS` | 3 806 244 | Texturas globales |
| `MetalUnit_Data/sharedassets0.assets` | 16 862 896 | Fuentes y texturas embebidas (escena 0) |
| `MetalUnit_Data/sharedassets0.assets.resS` | 101 845 516 | Texturas compartidas (escena 0) |
| `MetalUnit_Data/sharedassets0.resource` | 48 265 600 | Audio y música (escena 0) |
| `MetalUnit_Data/sharedassets1.assets` | 9 313 296 | Fuentes y texturas embebidas (escena 1) |
| `MetalUnit_Data/sharedassets1.assets.resS` | 98 966 216 | Texturas compartidas (escena 1) |
| `MetalUnit_Data/sharedassets1.resource` | 6 906 624 | Audio y efectos (escena 1) |
| `MetalUnit_Data/sharedassets2.resource` | 611 136 | Audio (escena 2) |

### 2. Bundles Addressables en `MetalUnit_Data/StreamingAssets/aa/StandaloneWindows64/` (22 archivos)
| Archivo | Tamaño exacto (bytes) |
|---|---:|
| `chapter1(tutorial)_scenes_all.bundle` | 56 380 382 |
| `chapter2(forestia)_scenes_all.bundle` | 138 848 264 |
| `chapter3(snowland)_scenes_all.bundle` | 129 237 158 |
| `chapter4(deeplava)_scenes_all.bundle` | 101 763 149 |
| `chapter5(end)_scenes_all.bundle` | 48 384 354 |
| `common(all)_scenes_armoryroom.bundle` | 5 194 393 |
| `common(all)_scenes_hq_deeplava.bundle` | 2 034 927 |
| `common(all)_scenes_joannaroom.bundle` | 639 724 |
| `common(all)_scenes_museum.bundle` | 8 019 662 |
| `common(all)_scenes_sc_mobility_challenge.bundle` | 1 043 440 |
| `common(all)_scenes_sc_rogue_camp_deeplava.bundle` | 921 328 |
| `common(all)_scenes_sc_rogue_camp_nest.bundle` | 2 453 698 |
| `common(all)_scenes_sc_rogue_rescue_blacksmith.bundle` | 945 009 |
| `common(all)_scenes_timetravel.bundle` | 5 365 320 |
| `common(all)_scenes_tombofthewarrior.bundle` | 4 127 961 |
| `common(all)_scenes_vr_room.bundle` | 6 901 239 |
| `common(all)_scenes_yunaroom.bundle` | 794 636 |
| `common(all)_scenes_yunasecret.bundle` | 2 614 917 |
| `defaultlocalgroup_assets_laserflyerattack_hw.bundle` | 12 393 |
| `defaultlocalgroup_assets_noranganimator_hw.bundle` | 13 205 |
| `duplicateassetisolation_assets_all.bundle` | 133 973 455 |
| `textures_assets_all.bundle` | 199 474 589 |

> **Nota:** No necesitas copiar `Managed/`, `Plugins/`, `MonoBleedingEdge/` ni el resto de bundles que no aparecen en esta lista, aunque copiar la carpeta `MetalUnit_Data` entera tal cual de Steam funciona igualmente sin problema.

---

## Arquitectura técnica del Launcher sin copyright (`tools/generica/`)

1. **Split Binary de Unity (`METALUNIT_GENERIC=1`)**: `BuildAndroid.cs` aplica los formatos de textura de PC (`tools/generica/texformats.tsv`), añade una escena `0` vacía (`MetalUnitBoot.cs` → `SceneManager.LoadScene("Title")`) y compila en modo `useAPKExpansionFiles = true` generando una APK base (~26 MB) + `MetalUnit.main.obb` (~214 MB).
2. **Generación del molde y manifiesto (`tools/generica/make_generic.py`)**:
   - Pone a cero en el molde todas las texturas (`3 728`), todos los audios (`2 518` — 100 %) y todas las fuentes (`10` — 100 %) provenientes del juego.
   - Genera `assets/metalunit/manifest-steam-win.txt` con las instrucciones de copia / decodificación DXT1-DXT5 y los CRC32 exactos de cada entrada.
3. **Reconstrucción en el dispositivo (`MetalUnitSetupActivity.java`, `MetalUnitObbBuilder.java`, `MetalUnitBundle.java`)**:
   - Pide permiso SAF con `ACTION_OPEN_DOCUMENT_TREE` + `SHOW_ADVANCED=true` (memoria interna y tarjeta SD externa).
   - Descomprime en caché los 22 bundles UnityFS (LZ4), reconstruye la OBB alineada a 16 bytes verificando cada CRC32 y lanza `UnityPlayerActivity`.
4. **Verificación automática en PC (`tools/generica/ObbTest.java`)**:
   ```bash
   javac -d /tmp/obbtest tools/generica/MetalUnitBundle.java tools/generica/MetalUnitObbBuilder.java tools/generica/ObbTest.java
   java -cp /tmp/obbtest ObbTest MetalUnit-v1.0.2-launcher.apk steam-win "/ruta/a/MetalUnit_Data" /tmp/test.obb
   ```

---

## Cómo compilar desde cero

1. Extrae tu copia legal de PC (`MetalUnit_Data`) con **AssetRipper 2.0.0** en `/tmp/metalunit_work/UnityProject`.
2. Compila en Docker (`unityci/editor:ubuntu-2021.3.45f1-android-3`) con `METALUNIT_GENERIC=1`:
   ```bash
   METALUNIT_GENERIC=1 APK_VERSION=220 APK_VERSION_NAME=1.0 \
     UNITY_EMAIL=... UNITY_PASSWORD=... MOD_KEYSTORE_B64=... MOD_KEYSTORE_PASSWORD=... \
     bash tools/local-build.sh
   ```
3. Genera la APK launcher sin copyright y fírmala con `zipalign` + `apksigner`:
   ```bash
   python3 tools/generica/make_generic.py \
     /tmp/metalunit_work/build/MetalUnit.apk \
     /tmp/metalunit_work/build/MetalUnit.main.obb \
     /tmp/metalunit_work/build/MetalUnit-generic-unsigned.apk \
     steam-win=/ruta/a/MetalUnit_Data
   ```

Más detalles técnicos del desarrollo en [ESTADO.md](ESTADO.md).
