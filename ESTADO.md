# Metal Unit para Android — Proyecto zanjado (`v1.0.2`, 3-dic-2026)

> **Estado**: **PROYECTO ZANJADO Y VERIFICADO EN DISPOSITIVO** (`v1.0.2`, build `222`, Full + Launcher sin copyright).

## Resumen ejecutivo del port
Port completo de **Metal Unit** (PC/Steam → Android `arm64-v8a`, IL2CPP, OpenGL ES 3) con **paridad gráfica 1:1**, soporte de **mandos físicos y controles táctiles sci-fi** (activación automática al tocar pantalla, desactivación instantánea con mando físico, semitransparentes en reposo, operativos en diálogos/tutoriales), **aspect ratio universal** (`16:9`, `20:9`, `4:3`, `8:7`, `3:2`, `1:1`), **60/120 FPS**, **6 filtros + 6 perfiles de color** en los 9 idiomas, **exportación/importación de partidas `.jly` vía SAF**, **DLC Comunidad + Workshop local**, **Modo Asistencia nativo corregido** y **versión Launcher sin copyright** (49 MB, reconstruye la OBB de 1,23 GB al vuelo en streaming con < 1,5 MB de RAM desde los 30 archivos de `MetalUnit_Data` del usuario).

## Repositorios y descargas finales (`v1.0.2`)
- **Repositorio launcher sin copyright**: https://github.com/Juanmote/metal-unit-android
  - **APK launcher (`MetalUnit-v1.0.2-launcher.apk`, 49 MB, `arm64-v8a` IL2CPP, OpenGL ES 3, firmada `v1+v2+v3` con clave `mod`)**:
    - Google Drive: https://drive.google.com/file/d/1BljYpVzGEEpFh6rf-dOHT-uCswdx8ZEL/view (ID `1BljYpVzGEEpFh6rf-dOHT-uCswdx8ZEL`)
    - Telegram (`@JUANMOTEBOT`, 2 partes `.7z` enviadas).
    - **Verificada 100 % en dispositivo y con `java -Xmx64m ObbTest`** contra la copia original de Steam (`OK steam-win 1229623501 bytes`, pico de RAM < 1,5 MB, 0 audios/fuentes con copyright en el molde, 3 728 texturas + 2 518 audios + 10 fuentes extraídos al vuelo desde los 30 archivos de `MetalUnit_Data` en memoria interna o tarjeta SD externa).
- **Repositorio completo (privado)**: https://github.com/Juanmote/metal-unit-android-full
  - **APK completa (`MetalUnit-v1.0.2-full.apk`, 268 MB, `versionCode=222`, firmada con clave `mod`)**:
    - Google Drive: https://drive.google.com/file/d/1WZ_qD9nBxm8umyRbkzMKmUPxINHT3TxG/view (ID `1WZ_qD9nBxm8umyRbkzMKmUPxINHT3TxG`)
    - Telegram (`@JUANMOTEBOT`, 6 partes `.7z` enviadas).
- **Carpeta Google Drive del proyecto**: https://drive.google.com/drive/folders/1Ze8ZyhRVAIl7Q7zwbfwyL7LCGw-bp5Ww
- Compilado localmente en Docker (`unityci/editor:ubuntu-2021.3.45f1-android-3`) con **`Resultado: Succeeded errores=0`**, `Hidden/MetalUnitPortPostFX` compilado, `SaveSafBridge` verificado en `classes.dex` y `android:resizeableActivity=true` verificado con `aapt2` en `UnityPlayerActivity`.

## Resumen de hitos y arreglos completados (v0.2.0 → v1.0.2)

### 0-septies. Fix `OutOfMemoryError` en bundles de 138 MB y fix definitivo `8:7` en Gradle (`v1.0.2`, build `222`)
- **Streaming de bloques sin comprimir en el Launcher (`tools/generica/MetalUnitBundle.java`)**: `chapter2(forestia)_scenes_all.bundle` contiene un bloque sin comprimir de 138,8 MB que provocaba `OutOfMemoryError` en el heap de 256 MB de Android. Cambiado a copia en streaming con buffer fijo de 256 KB y reutilización de buffers LZ4 (verificado con `java -Xmx64m ObbTest` → `OK steam-win 1229623501 bytes`) + `android:largeHeap="true"` en `AndroidManifest.xml`.
- **Fix definitivo `8:7` en `UnityPlayerActivity` (`tools/BuildAndroid.cs`)**: Unity sobreescribía `android:resizeableActivity="false"` en `unityLibrary/src/main/AndroidManifest.xml` al exportar el proyecto Gradle. Añadido `MetalUnitGradleManifestPostProcessor` (`IPostGenerateGradleAndroidProject`) que parchea `android:resizeableActivity="true"` y `sensorLandscape` directamente en el manifest Gradle antes de compilar (verificado con `aapt2 dump xmltree` en ambas APKs `v1.0.2`).

### 0-sexies. Corrección SAF Launcher, autoajuste 8:7 y nomenclatura unificada (`v1.0.1`, build `221`)
- **Reconocimiento robusto de archivos Steam vía SAF (`tools/generica/MetalUnitSetupActivity.java`)**:
  - Limpieza de caché `mListCache` al iniciar cada escaneo; búsqueda recursiva insensible a mayúsculas/minúsculas de `MetalUnit_Data` hasta profundidad 3 (detectando `sharedassets0.assets`, `sharedassets0.assets.resS` o `globalgamemanagers`).
  - Resolución insensible a mayúsculas/minúsculas con rutas alternativas para `.bundle` (`StreamingAssets/aa/StandaloneWindows64/<name>`, `aa/StandaloneWindows64/<name>`, `StandaloneWindows64/<name>`, `StreamingAssets/<name>`, `<name>`).
  - Corrección del chequeo de tamaño SAF (`size > 0 && size != s.size`) para evitar rechazos falsos en proveedores que devuelven tamaño `0` (la integridad sigue verificada byte a byte con CRC32).
- **Autoajuste de interfaz para aspect ratio `8:7` (y `4:3`/`3:2`/`1:1`/`16:9`/`20:9`) (`tools/PortExtras.cs`, `tools/generica/AndroidManifest.xml`, `tools/AndroidManifest-full.xml`)**:
  - `AdaptCanvasesForAspect()` en `PortExtrasRunner` aplica `CanvasScaler.ScreenMatchMode.Expand` a todos los canvas `ScaleWithScreenSize` (`referenceResolution.x >= 1280`) en `Awake()`, `OnSceneLoaded()` y al cambiar `Screen.width`/`Screen.height`, evitando recortes horizontales en pantallas `8:7`.
  - Añadido `android:resizeableActivity="true"` en `<application>` para Launcher y Full.
- **Firma y nomenclatura unificada**: `MetalUnit-v1.0.1-launcher.apk` (firmada `v1+v2+v3` con clave `mod`) y `MetalUnit-v1.0.1-full.apk` (ambas `versionCode=221`, `versionName=1.0.1`).

### 0-quinquies. Launcher sin copyright — Split Binary APK + OBB + SAF (`v1.0`, build `220`)
- **Arquitectura Split Binary (`tools/generica/`)**: `MetalUnitBoot.cs` (escena `0` vacía que carga `"Title"` por nombre), `MetalUnitSetupActivity.java` (selector SAF con `SHOW_ADVANCED=true` para memoria interna y tarjeta SD externa), `MetalUnitObbBuilder.java` (reconstructor OBB zipalign-16 + decodificador DXT1/DXT5 + verificación CRC32) y `MetalUnitBundle.java` / `mu_bundle.py` (desempaquetador UnityFS LZ4 para los 22 bundles Addressables necesarios).
- **Resultados de `make_generic.py` + `ObbTest`**:
  - `MetalUnit-v1.0.1-launcher.apk`: **49 MB** (frente a 268 MB de la Full).
  - Recursos extraídos al vuelo de la copia de Steam del usuario: **3 728 texturas** (`3 220` idénticas + `504` DXT + `4` UI parcheadas), **2 518 audios** (100 %) y **10 fuentes** (100 %).
  - Requiere exactamente **30 archivos** de `MetalUnit_Data` (8 en raíz + 22 `.bundle` en `StreamingAssets/aa/StandaloneWindows64/`, más `globalgamemanagers` como marcador de carpeta).

### 0-quater. Limpieza final pre-launcher: Fix `#NAME?` en Modo Asistencia y retirada de trucos duplicados (v0.2.13)
- **Fix `#NAME?` en Modo Asistencia (`tools/parches.sh` → `strings_tsv.txt`)**: corregida en español la clave `infinite_mp_assist` (`maxMPToggle` / `assistModeMaxMP`, desbloquea requisito de maestría en la Armería), que venía rota de PC como `#NAME?`, a **`Armería desbloqueada`**.
- **Retirada de trucos personalizados duplicados (`tools/parches.sh` + `tools/PortExtras.cs`)**: eliminados los 3 trucos propios añadidos en *Opciones → Jugabilidad* y sus hooks (`Player.cs`, `ItemController.cs`, `Inventory.cs`, `TutorialPotionInfoPanel.cs`, `PortCheats`), dejando el **Modo Asistencia nativo** del juego limpio. Se mantienen intactos **Filtros/Colores (6+6)**, **Exportar/Importar partida (.jly)**, **DLC Comunidad + Workshop local**, **60/120 FPS**, **glifo Xbox siempre en Android** y **controles táctiles sci-fi**.

### 0-ter. Correcciones táctiles, glifos Xbox siempre en Android y fix softlock tutorial (v0.2.12)
- **Mapeo oficial 1:1 Xbox en controles táctiles y fallback HID (`tools/PortTouchControls.cs`)**: `A` = Saltar/Confirmar (`0`/`13`), `B` = Interactuar/Cancelar (`8`/`12`), `X` = Disparo (`3`), `Y` = Espada/Ayuda (`4`/`21`), `L1` = Sub-arma/Tab Izq (`5`/`22`), `L2` = Poción (`18`), `R1` = Definitiva/Tab Der (`6`/`23`), `R2` = Dash (`7`), `START` = Pausa/Saltar (`11`). Detección de actividad de mando físico en Rewired por cambio relativo de ejes (`Δ > 0.18`) para no dispararse con gatillos en reposo (`-1.0`).
- **Táctiles activos en diálogos, cinemáticas y tutoriales (`tools/PortTouchControls.cs`)**: sustituida la comprobación de `Time.timeScale == 0` por `IsFullScreenMenuOpen()` (`GameMenuController.activeViews`, excluyendo `ItemTutorialView`), manteniendo los controles táctiles visibles y operativos para avanzar diálogos/cinemáticas (`A`), saltarlos (`START`) y usar la poción en la pausa de curación del tutorial (`L2`).
- **Sin iconos de teclado PC (`Space`, `Esc`, `Shift`) en modo táctil (`tools/parches.sh` §10h)**: `InputSystem.UpdateInputScheme()` fuerza siempre `IsControllerUseDetected = true` en Android y `GlyphDatabase.GetGlyph()` resuelve los glifos desde `joystickFallbackDictionary` cuando no hay mando físico conectado.
- **Fix softlock fuego/puerta del tutorial con *Vida infinita* (`tools/parches.sh` §10h)**: `Inventory.UseQuickPotion()` y `TutorialPotionInfoPanel.OnItemGet()` permiten usar pociones con la vida al 100 % cuando `PortPrefs.CheatGodMode` está activo para abrir `TutorialDoor(HP)` sin bloqueos.

### 0-bis. Truco Armas sin espera (0 delay) y Controles Táctiles con plantilla sci-fi (v0.2.11)
- **Truco *Armas sin espera* (`tools/parches.sh` §10g + `tools/PortExtras.cs`)**:
  - Parcheado `ItemController.cs` (`ApplyCooldown`, `Update`, `Use`, `GetCooldownRatio`) para eliminar los tiempos de cooldown/espera, recarga (`BulletReloadTime`), consumo de cargador y espera de Definitiva (`Ultimate`) en **todas las armas del jugador** (a distancia, sub-armas, add-ons y definitivas), limitado estrictamente a `owner == player` para no afectar a los enemigos.
  - Etiqueta actualizada en los 9 idiomas (`Truco: Armas sin espera` / `Cheat: No Weapon Delay`, etc.).
- **Controles táctiles nativos con plantilla sci-fi (`tools/PortTouchControls.cs` + `tools/touch_ui/*.png`)**:
  - Extraídos 16 sprites PNG transparentes de la plantilla (`dpad_base`, `dpad_up/down/left/right` alineados píxel a píxel, `btn_a`, `btn_b`, `btn_x`, `btn_y`, `btn_l1`, `btn_l2`, `btn_r1`, `btn_r2`, `btn_start`, `btn_select`, `stick_base`) y empaquetados en `Assets/Resources/PortTouchUI/`.
  - **Activación/desactivación automática real**: arrancan ocultos (`_touchActive = false`), **solo se activan al tocar la pantalla** y se **desactivan inmediatamente al detectar cualquier botón o eje del control físico** (tanto en Rewired como en el fallback HID nativo).
  - **Transparencia y resaltado**: botones semitransparentes en reposo (`alpha = 0.26`) que se dibujan **completos (`alpha = 1.0`) al pulsarlos**; en la **cruceta (D-pad)** la base queda semitransparente y **solo se dibujan completas las direcciones que estés tocando** (incluyendo diagonales).
  - Editor visual accesible desde el botón `TÁCTIL` en menús/pausa cuando el modo táctil está activo (nueva clave de layout `MU_TouchV2_`).

### 0. Fix definitivo sombras negras (bosque y futuros capítulos), DLC Comunidad y Extras Nativos (v0.2.10)
- **Fix definitivo de las bandas/sombras negras horizontales (`tools/parches.sh` §10a)**:
  - Causa raíz exacta (probada matemáticamente contra PC `MetalUnit_Data`): los paralajes del primer plano del bosque (`front_Pallex` / `ffront_Pallex`, `gp_props_plant_front.asset`) se renderizan en modo `SpriteDrawMode.Tiled` con altura `3.77` unidades (PC `64px / 16ppu = 4.00` u → 1 sola fila). AssetRipper 2.0.0 recortó `m_Rect` al tight-mesh bbox (`47.95px = 2.997` u) con `m_Offset != (0, 0)`, haciendo que Unity 2021 repitiera una **2.ª fila vertical** de las raíces negras flotando sobre el personaje.
  - Auditoría completa de las 320 escenas y prefabs: reparados automáticamente a **FullRect 1:1** (mismo formato que `1002.asset`: `m_Rect = (0,0,tw,th)`, `m_Offset = (0,0)`, `m_Pivot = (uvT.y/tw, uvT.w/th)`, 4 vértices exactos) los **13 sprites mono-textura `Tiled`/`Sliced` afectados** en todo el juego (`gp_props_plant_front`, `gp_props_ruin_front`, `gp_props_snow_tree_front`, `gp_props_snow_tree_front2`, `bg_ruinworld_5`, `gp_props_paddy`, `gp_props_gold_pillar`, `gp_props_stone11`, `gp_props_cristal1`, `gp_props_moss_ruin13_moss`, `gp_props_metal_*`), previniendo el fallo también en Ruinas, Nieve y fases avanzadas.
- **DLC Comunidad / Armería (`AppID 1869080`) desbloqueado + Workshop local in-game (`tools/parches.sh` §10b)**:
  - Confirmado que los assets del DLC venían ya incluidos en los archivos de PC; desbloqueado en `Util.IsDlcInstalled()` y `BlackSmithData.IsVisible()`.
  - Corregidos `ItemInfoData.HasWorkshopData()`/`SetWorkshopData()` y `SkinDatabase.GetFalconData()` para que las skins locales de Workshop se rendericen realmente in-game con `IsUsingSteam = false`.
- **Extras nativos integrados en los menús del juego en los 9 idiomas (`tools/MetalUnitPortPostFX.shader`, `tools/PortExtras.cs`, `tools/SaveSafBridge.java`)**:
  - **Filtros (6)** (*Nítido, Nítido suav., Suave, Scanlines, CRT, CRT curvo*) y **Colores (6)** (*Original, TV antigua, Vívido, Noche, Sepia, Pantalla verde*) en *Opciones → Vídeo* (`VideoMenuView`), sustituyendo las filas muertas de PC (`VSync` → `Filtro`, `RazerChroma` → `Colores`), con vista previa en vivo y reversión al cancelar.
  - **Trucos (3)** en *Opciones → Jugabilidad* (`GameplayMenuView`): *Vida infinita* (`Player.OnDamage`), *Munición infinita / sin recarga* (`ItemController`), y *Desbloquear todo* (skins, colección completa de armas/objetos, capítulos y NPCs de modo Rogue en `PortCheats.ApplyUnlockAllNow()`).
  - **Exportar e Importar partida guardada (`data.jly`)** mediante Android SAF nativo (`SaveSafBridge.java`) con validación `BinaryFormatter` de `AllSaveData`, integrados en las 2 primeras filas de *Opciones → Copias de seguridad* (`BackupMenuView`).

### 0a. Agua del bosque 1:1, Workshop local e Icono Full-Bleed (v0.2.9)
- **Sombras negras en el bosque resueltas 1:1 (`tools/fix_shaders.py`)**: el juego tenía **dos** shaders distintos con el mismo nombre `"Shader Graphs/WaterShader"` — el segundo (`Assets/Scripts/Hoon/Shader/ForestWater/WaterShader.shader`, usado en 30+ niveles del bosque) se había sobreescrito con el otro. Decompilado desde `materials_assets_watershader.bundle` (DXBC `path_id -5271542767631846597`) y reconstruido 1:1 (`Texture2D_A7CC9A9B`, `Texture2D_200A1412`, `Vector1_F928744C`, `Vector1_4E2B9A27`, `alpha = 0.4`, `Blend SrcAlpha OneMinusSrcAlpha`).
- **Workshop local habilitado y salida arreglada (`tools/parches.sh`)**: todos los scripts `Workshop*.cs` redirigidos de `Application.streamingAssetsPath` a `Application.persistentDataPath` con `Directory.CreateDirectory(...)` antes de `Directory.GetDirectories`/`GetFiles` (evita el `DirectoryNotFoundException` que dejaba `isProcessingSlots = true` bloqueando el botón de salir). Carpetas de mods locales en Android: `Android/data/com.juanmote.metalunit/files/WorkshopData/ItemSkins/` y `.../FalconSkins/`.
- **Icono full-bleed (`tools/app_icon.png` + `tools/BuildAndroid.cs`)**: recortada la parte superior de la portada (`512×512`, cara de Joanna + casco mecha) y aplicada como icono `Legacy`, `Round` y `Adaptive` en Android.

### 0b. Pulido UI, Controles, Vibración e Iconos Dinámicos (v0.2.8)
- **Opciones de vídeo traducidas en los 9 idiomas (`tools/parches.sh` → `strings_tsv.txt`)**: `options_fullscreen_text` acortado (`Pantalla completa` / `Fullscreen` / etc.) para que no choque con `< >`, `resolution_options_text` cambiado a `Tasa de FPS` / `Frame Rate` / etc., y `camera_shake_ui_option` traducido en todos los idiomas.
- **Ocultado texto de versión `BUILD-000207-SW`**: `BuildOverlay.cs` se destruye en `Awake()` en Android.
- **Fix L1 disparando Impulso (Dash) + Ataque de arma secundaria**: corregido bug `isDashHeld/Down/Up |=` → `=` en `InputSystem.cs`, desactivados conflictos en `ControlMapper` (`_allowElementAssignmentConflicts: 0`, `_allowElementAssignmentSwap: 1`), añadido `SanitizeAndroidDashConflict()` para limpiar conflictos L1/Dash guardados y desactivar mapa de teclado `Default` (ej. `LeftShift`) cuando hay mando conectado.
- **ControlMapper solo mando en Android**: ocultas las columnas de teclado y ratón (`_showKeyboard: 0`, `_showMouse: 0` en `Title.unity`, `Main.unity` y `ControlMapperView.cs`).
- **Vibración nativa Android habilitada**: `InputSystem.Vibrate()` llama a `PortTouchControls.TriggerAndroidVibration(ms, amp)` (`VibrationEffect.createOneShot` API 26+ + `InputDevice.getVibrator()` para mandos externos + fallback `Handheld.Vibrate()` que añade `android.permission.VIBRATE`).
- **Iconos dinámicos al remapear botones**: `GlyphDatabase.cs` mapea `Button 1`→`A`, `Button 2`→`B`, `Button 3`→`X`, `Button 4`→`Y` (y alias `GamepadTemplate` + soporte 0-indexed para `Unknown Controller`), y `ControlMapperView.OnDone()` dispara `UpdateInputScheme(true)` para actualizar al instante `InteractionPromptView` y todo el HUD.

### 1. Gráficos, Shaders 1:1 PC DXBC, FPS y Relación de Aspecto (v0.2.0 → v0.2.7)
- **Pantalla blanca (`#FFFFFF`) en el 2.º nivel (`sc_tutorial_traningRoom1`) y niveles con alerta roja SOLUCIONADA (v0.2.7)**:
  - Causa raíz exacta hallada decompilando el DXBC de PC con `HLSLcc`: `sc_tutorial_traningRoom1` activa `LevelInfo.isShowingRedAlert: 1`, que enciende el overlay fullscreen `CameraCanvas/Content/RedAlert` (detrás del HUD/minimapa) con `m_Sprite: null` (blanco sólido) y `RedAlertShader.mat` (`_MainTex: null`). El `RedAlertShader` anterior sampleaba `_MainTex` y devolvía `fixed4(1,1,1,1)` en modo `Blend One One`, tapando el juego de blanco sólido.
  - Reconstruido 1:1 desde PC DXBC: **no muestrea `_MainTex`** y calcula `glow = (1 - uv.y)^2 * (_SinTime.w * 0.2 + 0.4)` devolviendo `fixed4(glow, 0, 0, 1)` (resplandor rojo pulsante en el borde inferior).
- **Auditoría forense completa de los 29 shaders propios de PC (DXBC → `HLSLcc` → GLES3) en `tools/fix_shaders.py` (v0.2.7)**:
  - Reconstrucción 1:1 exacta de **17 shaders** adicionales/actualizados: `RedAlertShader`, `ItemShader` (arco parabólico en vértice + alfa `_FadeValue * 0.999` + descarte `<= 0.001`), `TilemapShader` (silueta `Color_2055982E` con descarte `< 0.01`), `PlantShader` (balanceo con `Vector1_7993510`/`5FF17837`/`18C62FCC`/`3B43654E`), `FixedInteractionShader` (`_RayWidth`/`_AlphaStrength`), `WaterShader` (propiedades exactas `_SineSpeed`/`_SineLeagth`/`_SineAmp`/`_WaterStrenth`/`_Texture2DAsset_333BEA7A_Out`), `reflectShader` (opaco `Blend One Zero` + `ZWrite On`), y los 6 antiguos stubs `SIMPLE_SG` (`ChromaShader`, `DeathShader`, `Hologram`, `PortalShader`, `PowerLineShader`, `RogueBombShader`) + `DebugExplosionShader`.
  - Auditados `globalgamemanagers` (`PlayerSettings`, `QualitySettings`, `TierSettings` 1/2/3 idénticos a PC), built-in shaders y accesos a disco en C# (`File.Exists`/`streamingAssetsPath`).
- **Desbloqueo de 60 FPS + selector 60 FPS / 120 FPS (v0.2.7)**:
  - En Android, Unity dejaba `Application.targetFrameRate = -1` (limitado a 30 FPS). Ahora `VideoMenuView.cs` (con `JellyMultipleChoices.SetChoices`) fuerza por defecto `QualitySettings.vSyncCount = 0` y **`Application.targetFrameRate = 60`**, añadiendo el selector **`60 FPS` / `120 FPS`** en *Opciones → Vídeo* (persistido en `JellyPrefs` como `OptionsAndroidTargetFpsKey` y reforzado en `PortTouchControls.Bootstrap` y `OnSceneLoaded`).
- **Colisiones de mayúsculas/minúsculas en `Assets/` eliminadas (v0.2.7)**:
  - Renombrados automáticamente en `tools/parches.sh` los 5 duplicados (`shieldEffect*.asset`, `shieldEffect.png`, `thunder.png` → `*_lc`) preservando sus `.meta`/GUID, logrando **0 errores totales** en Unity.
- **Materiales corruptos por `ETC1_EXTERNAL_ALPHA` reparados (v0.2.6)**: Corregido el regex a `[ \t]*` y reparados los 70 `.mat` con YAML roto.
- **Espada rosa fija en el centro de la pantalla eliminada (v0.2.6)**: Confirmado arreglado en dispositivo.
- **Localización blindada (v0.2.6)**: Copia garantizada de `strings - 1.tsv` → `Assets/Resources/strings_tsv.txt` (1 MB) con `exit 1` si falta. Confirmado arreglado en dispositivo.
- **Pantalla negra en gameplay resuelta (v0.2.5)**: `finalBlitToCameraTarget: 1 → 0` en 10 escenas + remapeo dinámico de `PostProcessResources.asset` al oficial `d82512f9c8e5d4a4d938b575d47f88d4`. Confirmado arreglado en dispositivo.
- **Soporte nativo 4:3 (476H) y otras relaciones de aspecto (v0.2.5)**: `CameraAdapter.IsLetterboxing = false` por defecto en Android + migración `AndroidLetterboxMigratedV1` + sincronización `BloomCamera.aspect = MainCamera.aspect` en `PlayerCamera.cs`.

### 2. Controles físicos (Rewired) y Controles Táctiles (`tools/PortTouchControls.cs`)
- **Rewired nativo en Android**: `Rewired/InputManager.cs` (`Platform.Android + IL2CPP`), `ExternalTools.cs` (`null`), `Title.unity` y `Main.unity` (`alwaysUseUnityInput: 1`, `useSteamControllerSupport: 0`, `useNativeMouse: 0`). Confirmado en pruebas con glifos Xbox (`A Confirmar`, `B Regresar`) y control total en menús y gameplay.
- **Cursor ultrarrápido en menús resuelto (v0.2.4)**: Cuando Rewired detecta un mando físico (`ReInput.isReady && ReInput.controllers.joystickCount > 0`), `PortTouchControls.UpdateNativeAndroidGamepad()` se desactiva por completo (manteniendo solo `KeyCode.Escape` → acción `12`) para evitar doble disparo y ejes HID 5/6 fantasma; el fallback HID (solo si Rewired tiene 0 mandos) usa HAT 7/8 y deadzone `0.5f`.
- **Controles táctiles nativos (`tools/PortTouchControls.cs`)**:
  - Stick izquierdo + botones `JUMP`, `ATK`, `GUN`, `DASH`, `SUB`, `ULT`, `USE`, `POT`, `PAUSE`.
  - Visibilidad automática: oculta el HUD táctil y el botón `TÁCTIL` de la esquina superior derecha siempre que haya un mando físico conectado.
  - Editor visual de distribución (arrastrar, redimensionar, guardar/restablecer en `PlayerPrefs`).
  - Clic táctil directo en menús (`EventSystem.current.RaycastAll` → `JellyWidget.OnPointerClick`) + `RewiredStandaloneInputModule.cs` parcheado.

### 3. Audio y Menú Principal
- **Localización Android (bloqueador raíz de v0.2.0–v0.2.2)**: `Localization.cs` fallaba con `TypeInitializationException` al buscar `StreamingAssets/strings - 1.tsv` con `File.Exists`. Copiado a `Assets/Resources/strings_tsv.txt` y cargado con `Resources.Load<TextAsset>("strings_tsv")`.
- **Audio funcionando**: `MusicAudioMixer.mixer` real (`d7e82bac...`) en `Assets/Resources/` con parámetros expuestos desofuscados + bypass directo en Android (`outputAudioMixerGroup = null` en `SoundManager.cs` y `PortTouchControls.cs`) con control de volumen por software (`OptionsData.MasterVolume` / `MusicVolume` / `SfxVolume`) + `MusicPlayer` habilitado en `Title.unity`.
- **Fondo y música en el primer arranque del menú resueltos (v0.2.4)**: `TitleMenuController.cs` usaba `forceLoadTimer -= Time.deltaTime` (bloqueado cuando `Time.timeScale == 0`); cambiado a `Time.unscaledDeltaTime`.

### 4. Escenas, Steam y Sistema
- **Addressables → `SceneManager`**: `GameDirector.cs` migrado a `SceneManager.LoadSceneAsync` / `UnloadSceneAsync`; las **320 escenas** (`Title`, `Main`, `Continue` + 317 niveles) incluidas en `BuildAndroid.cs`.
- **Steam / Razer Chroma / Vídeo / Logs**: `SteamManager.cs`, `GameSettingsSystem.IsUsingSteam = false`, `JellyChroma.Init()` anulados en Android; `VideoMenuView.ApplyWindowSettings` anulado en Android; `LogSystem.cs` redirigido a `Application.persistentDataPath`; `MenuView.cs` sin bloqueo por `SplashScreen.isFinished`.

## Pendiente / Siguientes pruebas
1. **Validar `v0.2.10-216` en dispositivo**:
   - Confirmar que las bandas/sombras negras del bosque han desaparecido por completo (y sin artefactos en Ruinas/Nieve).
   - Confirmar el **DLC Comunidad/Armería** desbloqueado y los extras nativos en menús: **Filtro** y **Colores** (*Opciones → Vídeo*), **Trucos** (*Opciones → Jugabilidad*) y **Exportar/Importar partida (.jly)** (*Opciones → Copias de seguridad*).
2. **Controles táctiles (siguiente fase)**: pulido completo del HUD táctil, botones, editor visual y respuesta en menús/gameplay en móvil sin mando físico.
3. **Pulido final**:
   - Versión **launcher sin copyright (Split Binary APK + OBB + SAF)** cuando el gameplay y los controles táctiles estén validados al 100%, y publicación final en GitHub cuando el usuario confirme.

## Entorno de compilación local (VM)
- Repositorio: `/home/antigravity/Juanmote/metal-unit-android` (commits de desarrollo siempre con `[skip ci]`).
- Script de build incremental: `tools/local-build.sh` (mantiene caché en `/tmp/metalunit_work/UnityProject/Library` y `/tmp/gradle_cache` con mirror Maven en `/tmp/gradle_cache/init.d/mirror.gradle`; firma con clave `mod` y borra el keystore temporal al salir).
- Nota: si la VM se reinicia y se pierde `/tmp`, volver a descargar el juego de Drive (`1Ze8ZyhRVAIl7Q7zwbfwyL7LCGw-bp5Ww`), ripear con AssetRipper 2.0.0 en `/tmp/metalunit_work/UnityProject` y ejecutar `tools/local-build.sh` (que aplica `tools/parches.sh` + `tools/fix_shaders.py` automáticamente).
