#!/bin/bash
# Parches idempotentes sobre el proyecto Unity reconstruido por AssetRipper ($1 = UnityProject, $2 = logs).
set -u
T="$(cd "$(dirname "$0")" && pwd)"
P="$1"; L="${2:-logs}"
mkdir -p "$L"
cd "$P" || exit 1

S=Assets/Scripts
command -v python3 > /dev/null || { apt-get update -qq > /dev/null; apt-get install -y -qq python3 > /dev/null; }

# --- 1. Steam fuera ---
find $S -name 'SteamManager.cs' > "$L/steam-manager-rutas.txt"
python3 - $(cat "$L/steam-manager-rutas.txt") <<'EOF'
import re, sys
def sust(src, nombre):
    out, i, n = [], 0, 0
    while True:
        j = src.find(nombre, i)
        if j < 0: out.append(src[i:]); break
        k = src.find('(', j)
        if k < 0 or src[j+len(nombre):k].strip(): out.append(src[i:j+len(nombre)]); i = j+len(nombre); continue
        d, m = 0, k
        while m < len(src):
            if src[m] == '(': d += 1
            elif src[m] == ')':
                d -= 1
                if d == 0: break
            m += 1
        out.append(src[i:j]); out.append('false'); i = m + 1; n += 1
    return ''.join(out), n
for f in sys.argv[1:]:
    s = open(f, encoding='utf-8-sig').read()
    s, a = sust(s, 'SteamAPI.RestartAppIfNecessary')
    s, b = sust(s, 'SteamAPI.Init')
    s, d = re.subn(r'SteamAPI\.Shutdown\(\)\s*;', ';', s)
    s, c = re.subn(r'Application\.Quit\(\)\s*;', ';', s)
    open(f, 'w', encoding='utf-8').write(s)
    print('[MU-STEAM]', f, 'Restart:', a, 'Init:', b, 'Shutdown:', d, 'Quit:', c)
EOF

# GameSettingsSystem.cs: desactivar Steam en Android (evita Workshop, SteamUGC, SteamUserStats)
python3 - <<'EOF'
f = 'Assets/Scripts/Assembly-CSharp/GameSettingsSystem.cs'
s = open(f, encoding='utf-8-sig').read()
if '#if UNITY_ANDROID' not in s:
    old = 'IsUsingSteam = gameSettings.isUsingSteam;'
    new = '#if UNITY_ANDROID\n\t\tIsUsingSteam = false;\n#else\n\t\tIsUsingSteam = gameSettings.isUsingSteam;\n#endif'
    assert old in s, 'No se encontro IsUsingSteam en GameSettingsSystem.cs'
    open(f, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[MU-STEAM] GameSettingsSystem.IsUsingSteam = false en Android')
else:
    print('[MU-STEAM] GameSettingsSystem ya parcheado')
EOF

# --- 2. Razer Chroma fuera en Android ---
python3 - <<'EOF'
f = 'Assets/Scripts/Assembly-CSharp/JellyChroma.cs'
s = open(f, encoding='utf-8-sig').read()
if '#if UNITY_ANDROID' not in s:
    old = 'public static void Init()\n\t{'
    new = 'public static void Init()\n\t{\n#if UNITY_ANDROID\n\t\tisInit = false;\n\t\tisOptionsEnabled = false;\n\t\treturn;\n#endif'
    assert old in s, 'No se encontro Init() en JellyChroma.cs'
    open(f, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[MU-CHROMA] JellyChroma.Init desactivado en Android')
else:
    print('[MU-CHROMA] JellyChroma ya parcheado')
EOF

# --- 3. Rewired en Android + Menús táctiles + Controles táctiles + Fallback mando Android ---
mkdir -p Assets/Scripts/PortAndroid Assets/Resources/PortTouchUI
cp "$T/PortTouchControls.cs" Assets/Scripts/PortAndroid/PortTouchControls.cs
if [ -d "$T/touch_ui" ]; then
  cp "$T/touch_ui/"*.png Assets/Resources/PortTouchUI/
  echo "[MU-TOUCH] Sprites de plantilla táctil copiados a Assets/Resources/PortTouchUI/ ($(ls Assets/Resources/PortTouchUI/*.png | wc -l) archivos)"
fi
echo "[MU-TOUCH] PortTouchControls.cs instalado en Assets/Scripts/PortAndroid/"

python3 - <<'EOF'
import os, re

# 3a. Rewired/InputManager.cs: DetectPlatform() -> Platform.Android + IL2CPP
f = 'Assets/Scripts/Assembly-CSharp/Rewired/InputManager.cs'
s = open(f, encoding='utf-8-sig').read()
if 'Platform.Android' not in s:
    old = '\t\t\tplatform = Platform.Windows;\n\t\t\tscriptingBackend = ScriptingBackend.Mono;\n\t\t\tscriptingAPILevel = ScriptingAPILevel.Net46;'
    new = (
        '#if UNITY_ANDROID\n'
        '\t\t\tplatform = Platform.Android;\n'
        '\t\t\tscriptingBackend = ScriptingBackend.IL2CPP;\n'
        '\t\t\tscriptingAPILevel = ScriptingAPILevel.Net46;\n'
        '#else\n'
        '\t\t\tplatform = Platform.Windows;\n'
        '\t\t\tscriptingBackend = ScriptingBackend.Mono;\n'
        '\t\t\tscriptingAPILevel = ScriptingAPILevel.Net46;\n'
        '#endif'
    )
    assert old in s, 'No se encontro Platform.Windows en Rewired/InputManager.cs'
    open(f, 'w', encoding='utf-8').write(s.replace(old, new, 1))
    print('[MU-REWIRED] InputManager.DetectPlatform() -> Platform.Android + IL2CPP')
else:
    print('[MU-REWIRED] InputManager.cs ya parcheado')

# 3b. Rewired/Utils/ExternalTools.cs: GetPlatformInitializer() -> null en Android
f2 = 'Assets/Scripts/Assembly-CSharp/Rewired/Utils/ExternalTools.cs'
s2 = open(f2, encoding='utf-8-sig').read()
if '#if UNITY_ANDROID' not in s2:
    old2 = '\t\tpublic object GetPlatformInitializer()\n\t\t{\n\t\t\treturn Main.GetPlatformInitializer();\n\t\t}'
    new2 = (
        '\t\tpublic object GetPlatformInitializer()\n\t\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\t\treturn null;\n'
        '#else\n'
        '\t\t\treturn Main.GetPlatformInitializer();\n'
        '#endif\n'
        '\t\t}'
    )
    assert old2 in s2, 'No se encontro GetPlatformInitializer() en ExternalTools.cs'
    open(f2, 'w', encoding='utf-8').write(s2.replace(old2, new2, 1))
    print('[MU-REWIRED] ExternalTools.GetPlatformInitializer() -> null en Android')
else:
    print('[MU-REWIRED] ExternalTools.cs ya parcheado')

# 3c. Escenas Title.unity y Main.unity: Rewired Android + ControlMapper solo mando (sin teclado/ratón ni conflictos)
for sc in ('Assets/Scenes/Title.unity', 'Assets/Scenes/Main.unity'):
    if not os.path.exists(sc): continue
    txt = open(sc, encoding='utf-8', errors='surrogateescape').read()
    new_txt = txt
    new_txt = new_txt.replace('      alwaysUseUnityInput: 0\n', '      alwaysUseUnityInput: 1\n')
    new_txt = new_txt.replace('      useSteamControllerSupport: 1\n', '      useSteamControllerSupport: 0\n')
    new_txt = new_txt.replace('      useNativeMouse: 1\n', '      useNativeMouse: 0\n')
    new_txt = new_txt.replace('  _showKeyboard: 1\n', '  _showKeyboard: 0\n')
    new_txt = new_txt.replace('  _showMouse: 1\n', '  _showMouse: 0\n')
    new_txt = new_txt.replace('  _allowElementAssignmentConflicts: 1\n', '  _allowElementAssignmentConflicts: 0\n')
    new_txt = new_txt.replace('  _allowElementAssignmentSwap: 0\n', '  _allowElementAssignmentSwap: 1\n')
    if new_txt != txt:
        open(sc, 'w', encoding='utf-8', errors='surrogateescape').write(new_txt)
        print(f'[MU-REWIRED] {sc}: Android UnityInput + ControlMapper solo mando (sin teclado/ratón ni conflictos)')
    else:
        print(f'[MU-REWIRED] {sc} ya configurado')

# 3d. RewiredStandaloneInputModule.cs: procesar toques SIEMPRE (incluso si !ReInput.isReady)
rsim = 'Assets/Scripts/Assembly-CSharp/Rewired/Integration/UnityUI/RewiredStandaloneInputModule.cs'
rs = open(rsim, encoding='utf-8-sig').read()
if 'MU-TOUCH-PATCH' not in rs:
    old_proc = '''\t\tpublic override void Process()
\t\t{
\t\t\tif (!ReInput.isReady || (!m_HasFocus && ShouldIgnoreEventsOnNoFocus()) || !base.enabled || !base.gameObject.activeInHierarchy)
\t\t\t{
\t\t\t\treturn;
\t\t\t}'''
    new_proc = '''\t\tpublic override void Process()
\t\t{
\t\t\t// MU-TOUCH-PATCH: procesar toques siempre aunque ReInput no esté listo
\t\t\tif ((!m_HasFocus && ShouldIgnoreEventsOnNoFocus()) || !base.enabled || !base.gameObject.activeInHierarchy)
\t\t\t{
\t\t\t\treturn;
\t\t\t}
\t\t\tif (!ReInput.isReady)
\t\t\t{
\t\t\t\tProcessTouchEvents();
\t\t\t\treturn;
\t\t\t}'''
    assert old_proc in rs, 'No se encontro Process() en RewiredStandaloneInputModule.cs'
    rs = rs.replace(old_proc, new_proc, 1)
    rs = rs.replace('ReInput.time.unscaledTime', '(ReInput.isReady ? ReInput.time.unscaledTime : (double)Time.unscaledTime)')
    open(rsim, 'w', encoding='utf-8').write(rs)
    print('[MU-TOUCH] RewiredStandaloneInputModule.cs parcheado para toques siempre activos')
else:
    print('[MU-TOUCH] RewiredStandaloneInputModule.cs ya parcheado')

# 3e. MenuView.cs: no bloquear input por SplashScreen.isFinished en Android
mv = 'Assets/Scripts/Assembly-CSharp/MenuView.cs'
mvs = open(mv, encoding='utf-8-sig').read()
if 'MU-SPLASH-PATCH' not in mvs:
    old_mv = '\t\t\treturn !SplashScreen.isFinished;'
    new_mv = '#if UNITY_ANDROID\n\t\t\t// MU-SPLASH-PATCH\n\t\t\treturn false;\n#else\n\t\t\treturn !SplashScreen.isFinished;\n#endif'
    assert old_mv in mvs, 'No se encontro SplashScreen.isFinished en MenuView.cs'
    open(mv, 'w', encoding='utf-8').write(mvs.replace(old_mv, new_mv, 1))
    print('[MU-MENU] MenuView.IsInputDisabled() no bloquea por SplashScreen en Android')
else:
    print('[MU-MENU] MenuView.cs ya parcheado')

# 3f. InputData.cs: combinar Rewired + PortTouchControls (táctil + mando Android nativo) con null-safety
idp = 'Assets/Scripts/Assembly-CSharp/InputData.cs'
ids = open(idp, encoding='utf-8-sig').read()
if 'PortTouchControls' not in ids:
    old_any = '''\t\t\tif (!rewiredPlayer.GetButtonDown(11) && !rewiredPlayer.GetButtonDown(13))
\t\t\t{
\t\t\t\treturn rewiredPlayer.GetButtonDown(12);
\t\t\t}
\t\t\treturn true;'''
    new_any = '''\t\t\tif (GetButtonDown(11) || GetButtonDown(13) || GetButtonDown(12))
\t\t\t{
\t\t\t\treturn true;
\t\t\t}
\t\t\treturn false;'''
    assert old_any in ids, 'No se encontro AnyUIButtonDown en InputData.cs'
    ids = ids.replace(old_any, new_any, 1)

    old_btns = '''\tinternal bool GetButtonDown(int i)
\t{
\t\treturn rewiredPlayer.GetButtonDown(i);
\t}

\tinternal bool GetButtonDownNegative(int i)
\t{
\t\treturn rewiredPlayer.GetNegativeButtonDown(i);
\t}

\tinternal bool GetButtonUp(int i)
\t{
\t\treturn rewiredPlayer.GetButtonUp(i);
\t}

\tinternal bool GetButtonHeld(int i)
\t{
\t\treturn rewiredPlayer.GetButton(i);
\t}

\tinternal bool GetButtonHeldNegative(int i)
\t{
\t\treturn rewiredPlayer.GetNegativeButton(i);
\t}'''
    new_btns = '''\tinternal bool GetButtonDown(int i)
\t{
\t\treturn (rewiredPlayer != null && rewiredPlayer.GetButtonDown(i)) || PortTouchControls.GetButtonDown(i);
\t}

\tinternal bool GetButtonDownNegative(int i)
\t{
\t\treturn rewiredPlayer != null && rewiredPlayer.GetNegativeButtonDown(i);
\t}

\tinternal bool GetButtonUp(int i)
\t{
\t\treturn (rewiredPlayer != null && rewiredPlayer.GetButtonUp(i)) || PortTouchControls.GetButtonUp(i);
\t}

\tinternal bool GetButtonHeld(int i)
\t{
\t\treturn (rewiredPlayer != null && rewiredPlayer.GetButton(i)) || PortTouchControls.GetButtonHeld(i);
\t}

\tinternal bool GetButtonHeldNegative(int i)
\t{
\t\treturn rewiredPlayer != null && rewiredPlayer.GetNegativeButton(i);
\t}'''
    assert old_btns in ids, 'No se encontro bloque GetButton en InputData.cs'
    ids = ids.replace(old_btns, new_btns, 1)
    open(idp, 'w', encoding='utf-8').write(ids)
    print('[MU-INPUT] InputData.cs conectado a PortTouchControls (táctil + mando Android) con null-safety')

# Asegurar que GetButtonDownNegative / GetButtonHeldNegative también lean PortTouchControls (UI 15/16)
ids2 = open(idp, encoding='utf-8-sig').read()
if 'PortTouchControls.GetButtonDownNegative(i)' not in ids2:
    ids2 = ids2.replace(
        'return rewiredPlayer != null && rewiredPlayer.GetNegativeButtonDown(i);',
        'return (rewiredPlayer != null && rewiredPlayer.GetNegativeButtonDown(i)) || PortTouchControls.GetButtonDownNegative(i);'
    )
    ids2 = ids2.replace(
        'return rewiredPlayer != null && rewiredPlayer.GetNegativeButton(i);',
        'return (rewiredPlayer != null && rewiredPlayer.GetNegativeButton(i)) || PortTouchControls.GetButtonHeldNegative(i);'
    )
    open(idp, 'w', encoding='utf-8').write(ids2)
    print('[MU-INPUT] InputData.cs conectado a GetButtonDownNegative/HeldNegative (navegación UI 15/16)')
else:
    print('[MU-INPUT] InputData.cs negative buttons ya parcheados')

# 3h. SoundManager.cs: salida directa sin AudioMixer en Android (evita DSP roto de AssetRipper) + volumen por software
smp = 'Assets/Scripts/Assembly-CSharp/SoundManager.cs'
sms = open(smp, encoding='utf-8-sig').read()
if 'MU-AUDIO-BYPASS' not in sms:
    sms = sms.replace(
        'ambienceSource.outputAudioMixerGroup = proxy.audioMixerGroup;',
        '#if !UNITY_ANDROID\n\t\tambienceSource.outputAudioMixerGroup = proxy.audioMixerGroup;\n#endif // MU-AUDIO-BYPASS'
    )
    sms = sms.replace(
        'audioSource.outputAudioMixerGroup = proxy2.audioMixerGroup;',
        '#if !UNITY_ANDROID\n\t\t\taudioSource.outputAudioMixerGroup = proxy2.audioMixerGroup;\n#endif'
    )
    sms = sms.replace(
        'audioSource.outputAudioMixerGroup = audioGroupProxy.audioMixerGroup;',
        '#if !UNITY_ANDROID\n\t\taudioSource.outputAudioMixerGroup = audioGroupProxy.audioMixerGroup;\n#endif'
    )
    sms = sms.replace(
        'sfxSource.outputAudioMixerGroup = proxy.audioMixerGroup;',
        '#if UNITY_ANDROID\n\t\t\tsfxSource.outputAudioMixerGroup = null;\n\t\t\tsfxSource.volume *= OptionsData.SfxVolume;\n#else\n\t\t\tsfxSource.outputAudioMixerGroup = proxy.audioMixerGroup;\n#endif'
    )
    sms = sms.replace(
        'currentSource.volume = ((!isFading) ? 1 : 0);',
        'currentSource.volume = ((!isFading) ? OptionsData.MusicVolume : 0f);'
    )
    sms = sms.replace(
        'currentSource.volume = 1f;',
        'currentSource.volume = OptionsData.MusicVolume;'
    )
    open(smp, 'w', encoding='utf-8').write(sms)
    print('[MU-AUDIO] SoundManager.cs parcheado con salida directa Android (sin AudioMixer corrupto)')
else:
    print('[MU-AUDIO] SoundManager.cs ya parcheado')

# 3g. InputSystem.cs: null-safety de Rewired + ejes de PortTouchControls (táctil + mando Android)
isp = 'Assets/Scripts/Assembly-CSharp/InputSystem.cs'
iss = open(isp, encoding='utf-8-sig').read()
if 'PortTouchControls' not in iss:
    iss = iss.replace(
        '\t\trewiredPlayer = ReInput.players.GetPlayer(0);',
        '\t\trewiredPlayer = (ReInput.isReady && ReInput.players != null) ? ReInput.players.GetPlayer(0) : null;'
    )
    old_upd = '''\t\tHorizontalAxis = rewiredPlayer.GetAxisRaw(1);
\t\tVerticalAxis = rewiredPlayer.GetAxisRaw(2);
\t\tinputData.moveInput.x = HorizontalAxis;
\t\tinputData.moveInput.y = VerticalAxis;
\t\tinputData.cameraInput.x = rewiredPlayer.GetAxis(19);
\t\tinputData.cameraInput.y = rewiredPlayer.GetAxis(20);'''
    new_upd = '''\t\tif (rewiredPlayer == null && ReInput.isReady && ReInput.players != null)
\t\t{
\t\t\trewiredPlayer = ReInput.players.GetPlayer(0);
\t\t\tinputData.rewiredPlayer = rewiredPlayer;
\t\t}
\t\tfloat rwH = (rewiredPlayer != null) ? rewiredPlayer.GetAxisRaw(1) : 0f;
\t\tfloat rwV = (rewiredPlayer != null) ? rewiredPlayer.GetAxisRaw(2) : 0f;
\t\tVector2 gpMove = PortTouchControls.GamepadMoveVector;
\t\tVector2 touchMove = PortTouchControls.MoveVector;
\t\tHorizontalAxis = Mathf.Abs(rwH) > 0.05f ? rwH : (Mathf.Abs(gpMove.x) > 0.05f ? gpMove.x : touchMove.x);
\t\tVerticalAxis = Mathf.Abs(rwV) > 0.05f ? rwV : (Mathf.Abs(gpMove.y) > 0.05f ? gpMove.y : touchMove.y);
\t\tinputData.moveInput.x = HorizontalAxis;
\t\tinputData.moveInput.y = VerticalAxis;
\t\tinputData.cameraInput.x = (rewiredPlayer != null) ? rewiredPlayer.GetAxis(19) : 0f;
\t\tinputData.cameraInput.y = (rewiredPlayer != null) ? rewiredPlayer.GetAxis(20) : 0f;'''
    assert old_upd in iss, 'No se encontro bloque ejes en InputSystem.cs'
    iss = iss.replace(old_upd, new_upd, 1)

    iss = iss.replace(
        '\t\tfloat num = (rewiredPlayer.GetButton(7) ? 1 : 0);',
        '\t\tfloat num = (((rewiredPlayer != null && rewiredPlayer.GetButton(7)) || PortTouchControls.GetButtonHeld(7)) ? 1 : 0);'
    )
    iss = iss.replace(
        '\t\tController lastActiveController = rewiredPlayer.controllers.GetLastActiveController();',
        '\t\tController lastActiveController = (rewiredPlayer != null) ? rewiredPlayer.controllers.GetLastActiveController() : null;\n\t\tif (PortTouchControls.AnyGamepadActivityThisFrame) { IsControllerUseDetected = true; }'
    )
    iss = iss.replace(
        '\t\trewiredPlayer.controllers.maps.RemoveMap(',
        '\t\tif (rewiredPlayer != null) rewiredPlayer.controllers.maps.RemoveMap('
    )
    open(isp, 'w', encoding='utf-8').write(iss)
    print('[MU-INPUT] InputSystem.cs conectado a PortTouchControls (táctil + mando Android) con null-safety')
else:
    print('[MU-INPUT] InputSystem.cs ya parcheado')

# 3g2. InputSystem.cs: corregir bug isDashDown |= (quedaba pegado), vibración nativa Android y saneado conflicto L1/Dash
iss2 = open(isp, encoding='utf-8-sig').read()
changed_is2 = False
if 'inputData.isDashHeld |= flag;' in iss2:
    iss2 = iss2.replace(
        '\t\tinputData.isDashHeld |= flag;\n'
        '\t\tinputData.isDashDown |= !isDashAxisPreviouslyHeld & flag;\n'
        '\t\tinputData.isDashUp |= isDashAxisPreviouslyHeld && !flag;',
        '\t\tinputData.isDashHeld = flag;\n'
        '\t\tinputData.isDashDown = !isDashAxisPreviouslyHeld && flag;\n'
        '\t\tinputData.isDashUp = isDashAxisPreviouslyHeld && !flag;'
    )
    changed_is2 = True
    print('[MU-INPUT] InputSystem.cs: corregido bug isDashHeld/Down/Up |= -> =')

if 'TriggerAndroidVibration' not in iss2:
    old_vib = '''\tpublic void Vibrate(float leftMotor, float rightMotor, float duration)
\t{
\t\tif (!IsUsingGamepad() || !isRumbleEnabled || rewiredPlayer == null || currentJoystickId == -12239480)
\t\t{
\t\t\treturn;
\t\t}'''
    new_vib = '''\tpublic void Vibrate(float leftMotor, float rightMotor, float duration)
\t{
#if UNITY_ANDROID
\t\tif (!isRumbleEnabled)
\t\t{
\t\t\treturn;
\t\t}
\t\tfloat strength = Mathf.Clamp01(Mathf.Max(leftMotor, rightMotor));
\t\tif (strength > 0.01f)
\t\t{
\t\t\tlong ms = (long)Mathf.Clamp(duration * 1000f, 30f, 800f);
\t\t\tint amp = Mathf.Clamp(Mathf.RoundToInt(strength * 255f), 40, 255);
\t\t\tPortTouchControls.TriggerAndroidVibration(ms, amp);
\t\t}
\t\treturn;
#endif
\t\tif (!IsUsingGamepad() || !isRumbleEnabled || rewiredPlayer == null || currentJoystickId == -12239480)
\t\t{
\t\t\treturn;
\t\t}'''
    assert old_vib in iss2, 'No se encontro Vibrate() en InputSystem.cs'
    iss2 = iss2.replace(old_vib, new_vib, 1)
    changed_is2 = True
    print('[MU-VIB] InputSystem.Vibrate() conectado a vibración nativa Android')

if 'SanitizeAndroidDashConflict' not in iss2:
    old_start_end = '\t\tCrouchSens = PlayerPrefs.GetFloat("CrouchSensKey", 0.5f);\n\t}'
    new_start_end = (
        '\t\tCrouchSens = PlayerPrefs.GetFloat("CrouchSensKey", 0.5f);\n'
        '#if UNITY_ANDROID\n'
        '\t\tSanitizeAndroidDashConflict();\n'
        '#endif\n'
        '\t}\n\n'
        '\tpublic void SanitizeAndroidDashConflict()\n'
        '\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\tif (rewiredPlayer == null) return;\n'
        '\t\t// En Android con mando físico, desactivar el mapa de teclado Default para evitar teclas fantasma (ej. LeftShift -> Dash)\n'
        '\t\tif (rewiredPlayer.controllers.Joysticks.Count > 0)\n'
        '\t\t{\n'
        '\t\t\trewiredPlayer.controllers.maps.SetMapsEnabled(false, ControllerType.Keyboard, "Default");\n'
        '\t\t}\n'
        '\t\t// Eliminar cualquier conflicto guardado donde Dash (7) comparta botón físico con Sub Attack (5)\n'
        '\t\tbool dirty = false;\n'
        '\t\tforeach (Joystick joy in rewiredPlayer.controllers.Joysticks)\n'
        '\t\t{\n'
        '\t\t\tforeach (ControllerMap map in rewiredPlayer.controllers.maps.GetMaps(ControllerType.Joystick, joy.id))\n'
        '\t\t\t{\n'
        '\t\t\t\tif (map.categoryId != 0) continue;\n'
        '\t\t\t\tvar subIds = new System.Collections.Generic.HashSet<int>();\n'
        '\t\t\t\tforeach (ActionElementMap aem in map.AllMaps)\n'
        '\t\t\t\t{\n'
        '\t\t\t\t\tif (aem.actionId == 5) subIds.Add(aem.elementIdentifierId);\n'
        '\t\t\t\t}\n'
        '\t\t\t\tvar toRemove = new System.Collections.Generic.List<int>();\n'
        '\t\t\t\tforeach (ActionElementMap aem in map.AllMaps)\n'
        '\t\t\t\t{\n'
        '\t\t\t\t\tif (aem.actionId == 7 && subIds.Contains(aem.elementIdentifierId)) toRemove.Add(aem.id);\n'
        '\t\t\t\t}\n'
        '\t\t\t\tforeach (int id in toRemove)\n'
        '\t\t\t\t{\n'
        '\t\t\t\t\tmap.DeleteElementMap(id);\n'
        '\t\t\t\t\tdirty = true;\n'
        '\t\t\t\t}\n'
        '\t\t\t}\n'
        '\t\t}\n'
        '\t\tif (dirty && ReInput.userDataStore != null) ReInput.userDataStore.Save();\n'
        '#endif\n'
        '\t}'
    )
    assert old_start_end in iss2, 'No se encontro fin de Start() en InputSystem.cs'
    iss2 = iss2.replace(old_start_end, new_start_end, 1)
    changed_is2 = True
    print('[MU-INPUT] InputSystem.cs: añadido SanitizeAndroidDashConflict()')

if changed_is2:
    open(isp, 'w', encoding='utf-8').write(iss2)

# 3i. ControlMapperView.cs: ocultar teclado/ratón en Android + refrescar glifos al cerrar (OnDone)
cmv = 'Assets/Scripts/Assembly-CSharp/ControlMapperView.cs'
cmvs = open(cmv, encoding='utf-8-sig').read()
if 'MU-CM-ANDROID' not in cmvs:
    cmvs = cmvs.replace(
        '\t\tcontrolMapper.Open();',
        '#if UNITY_ANDROID\n\t\t// MU-CM-ANDROID: solo mando en Android\n\t\tcontrolMapper.showKeyboard = false;\n\t\tcontrolMapper.showMouse = false;\n#endif\n\t\tcontrolMapper.Open();',
        1
    )
    cmvs = cmvs.replace(
        '\tpublic void OnDone()\n\t{\n\t\tRemove();\n\t}',
        '\tpublic void OnDone()\n\t{\n\t\tInputSystem inp = D.TryGet<InputSystem>();\n\t\tif (inp != null)\n\t\t{\n\t\t\tinp.SanitizeAndroidDashConflict();\n\t\t\tinp.UpdateInputScheme(true);\n\t\t}\n\t\tRemove();\n\t}',
        1
    )
    open(cmv, 'w', encoding='utf-8').write(cmvs)
    print('[MU-INPUT] ControlMapperView.cs: oculto teclado/ratón en Android + refresco inmediato de glifos en OnDone()')
else:
    print('[MU-INPUT] ControlMapperView.cs ya parcheado')

# 3j. GlyphDatabase.cs: iconos dinámicos para StandardizedGamepad (Button 1=A, Button 2=B, Button 3=X, Button 4=Y) y Unknown Controller
gdb = 'Assets/Scripts/Assembly-CSharp/GlyphDatabase.cs'
gdbs = open(gdb, encoding='utf-8-sig').read()
if 'MU-GLYPH-ANDROID' not in gdbs:
    old_gd_init = '''\t\tforeach (GlyphMapping joystickGlyph in joystickGlyphs)
\t\t{
\t\t\tjoystickDictionary.Add(joystickGlyph.actionName, flag ? joystickGlyph.switchSprite : joystickGlyph.sprite);
\t\t}'''
    new_gd_init = '''\t\tforeach (GlyphMapping joystickGlyph in joystickGlyphs)
\t\t{
\t\t\tjoystickDictionary.Add(joystickGlyph.actionName, flag ? joystickGlyph.switchSprite : joystickGlyph.sprite);
\t\t}
\t\t// MU-GLYPH-ANDROID: alias para StandardizedGamepad (Button 1=A, Button 2=B, Button 3=X, Button 4=Y) y GamepadTemplate
\t\tAction<string, string> addAlias = (alias, src) => {
\t\t\tif (!joystickDictionary.ContainsKey(alias) && joystickDictionary.ContainsKey(src))
\t\t\t\tjoystickDictionary.Add(alias, joystickDictionary[src]);
\t\t};
\t\taddAlias("Button 1", "A");
\t\taddAlias("Button 2", "B");
\t\taddAlias("Button 3", "X");
\t\taddAlias("Button 4", "Y");
\t\taddAlias("Action Bottom Row 1", "A");
\t\taddAlias("Action Bottom Row 2", "B");
\t\taddAlias("Action Top Row 1", "X");
\t\taddAlias("Action Top Row 2", "Y");
\t\taddAlias("Left Shoulder 1", "Left Shoulder");
\t\taddAlias("Right Shoulder 1", "Right Shoulder");
\t\taddAlias("Left Shoulder 2", "Left Trigger");
\t\taddAlias("Right Shoulder 2", "Right Trigger");
\t\taddAlias("Menu", "Start");
\t\taddAlias("Center 2", "Start");'''
    assert old_gd_init in gdbs, 'No se encontro joystickGlyphs en GlyphDatabase.cs'
    gdbs = gdbs.replace(old_gd_init, new_gd_init, 1)

    old_cg = '''\t\t\t\tglyphData.inputDescription = item.elementIdentifierName;
\t\t\t\tif (inputDictionary.ContainsKey(item.elementIdentifierName))
\t\t\t\t{
\t\t\t\t\tglyphData.sprite = inputDictionary[item.elementIdentifierName];
\t\t\t\t}'''
    new_cg = '''\t\t\t\tstring elemName = item.elementIdentifierName;
\t\t\t\tglyphData.inputDescription = elemName;
\t\t\t\tif (rewiredController != null && rewiredController.name == "Unknown Controller")
\t\t\t\t{
\t\t\t\t\tswitch (elemName)
\t\t\t\t\t{
\t\t\t\t\tcase "Button 0": elemName = "A"; break;
\t\t\t\t\tcase "Button 1": elemName = "B"; break;
\t\t\t\t\tcase "Button 2": elemName = "X"; break;
\t\t\t\t\tcase "Button 3": elemName = "Y"; break;
\t\t\t\t\tcase "Button 4": elemName = "Left Shoulder"; break;
\t\t\t\t\tcase "Button 5": elemName = "Right Shoulder"; break;
\t\t\t\t\tcase "Button 6": elemName = "Left Trigger"; break;
\t\t\t\t\tcase "Button 7": elemName = "Right Trigger"; break;
\t\t\t\t\t}
\t\t\t\t}
\t\t\t\tif (inputDictionary.ContainsKey(elemName))
\t\t\t\t{
\t\t\t\t\tglyphData.sprite = inputDictionary[elemName];
\t\t\t\t}'''
    assert old_cg in gdbs, 'No se encontro CreateGlyph lookup en GlyphDatabase.cs'
    gdbs = gdbs.replace(old_cg, new_cg, 1)
    open(gdb, 'w', encoding='utf-8').write(gdbs)
    print('[MU-GLYPH] GlyphDatabase.cs parcheado para glifos dinámicos de botones Android (Button 1=A, Button 2=B, ...)')
else:
    print('[MU-GLYPH] GlyphDatabase.cs ya parcheado')

# 3k. BuildOverlay.cs: ocultar texto de versión BUILD-000207-SW en esquina superior derecha en Android
bov = 'Assets/Scripts/Assembly-CSharp/BuildOverlay.cs'
bovs = open(bov, encoding='utf-8-sig').read()
if 'MU-HIDE-BUILD-OVERLAY' not in bovs:
    old_bov = '\tprivate void Awake()\n\t{'
    new_bov = '\tprivate void Awake()\n\t{\n#if UNITY_ANDROID\n\t\t// MU-HIDE-BUILD-OVERLAY\n\t\tObject.Destroy(base.gameObject);\n\t\treturn;\n#endif'
    assert old_bov in bovs, 'No se encontro Awake() en BuildOverlay.cs'
    open(bov, 'w', encoding='utf-8').write(bovs.replace(old_bov, new_bov, 1))
    print('[MU-UI] BuildOverlay.cs: oculto texto BUILD-... en Android')
else:
    print('[MU-UI] BuildOverlay.cs ya parcheado')
EOF

# --- 4. Localización Android (CRÍTICO: StreamingAssets está en ZIP!) + Audio + Addressables -> SceneManager ---
mkdir -p Assets/Resources
if [ -f "Assets/StreamingAssets/strings - 1.tsv" ]; then
  cp "Assets/StreamingAssets/strings - 1.tsv" Assets/Resources/strings_tsv.txt
  echo "[MU-LOC] strings - 1.tsv copiado a Assets/Resources/strings_tsv.txt"
elif [ -f "/tmp/metalunit_pc/MetalUnit_Data/StreamingAssets/strings - 1.tsv" ]; then
  cp "/tmp/metalunit_pc/MetalUnit_Data/StreamingAssets/strings - 1.tsv" Assets/Resources/strings_tsv.txt
  echo "[MU-LOC] strings - 1.tsv copiado desde /tmp/metalunit_pc a Assets/Resources/strings_tsv.txt"
fi
if [ ! -s Assets/Resources/strings_tsv.txt ]; then
  echo "[MU-LOC] ERROR CRÍTICO: falta Assets/Resources/strings_tsv.txt!" >&2
  exit 1
fi

# 4.0a Personalizar textos de Opciones de Vídeo en Android para todos los 9 idiomas (ko, en, ja, zh-cn, zh-tw, ru, de, fr, es)
python3 - <<'EOF'
p = 'Assets/Resources/strings_tsv.txt'
lines = open(p, encoding='utf-8-sig').read().splitlines()
# Columnas: 0=Key, 1=Category, 2=Notes, 3=Date, 4=Korean, 5=English, 6=Japanese, 7=Chinese(S), 8=Chinese(T), 9=Russian, 10=DE, 11=French, 12=Spanish
overrides = {
    'options_fullscreen_text': [
        '전체 화면', 'Fullscreen', 'フルスクリーン', '全屏', '全螢幕',
        'Полный экран', 'Vollbild', 'Plein écran', 'Pantalla completa'
    ],
    'resolution_options_text': [
        '프레임 속도', 'Frame Rate', 'フレームレート', '帧率', '幀率',
        'Частота кадров', 'Bildrate', 'Images par sec.', 'Tasa de FPS'
    ],
    'camera_shake_ui_option': [
        '화면 진동 효과', 'Camera Shake', 'カメラ振動', '镜头震动', '鏡頭震動',
        'Тряска камеры', 'Kamerawackeln', 'Secousse caméra', 'Vibración cámara'
    ],
    'vsync_options_text': [
        '필터', 'Filter', 'フィルター', '滤镜', '濾鏡',
        'Фильтр', 'Filter', 'Filtre', 'Filtro'
    ],
    'razer_chroma_ui_option': [
        '색상', 'Colors', 'カラー', '色彩', '色彩',
        'Цвета', 'Farben', 'Couleurs', 'Colores'
    ],
    'infinite_mp_assist': [
        '무한 마스터 포인트', 'Unlocked Armory', 'ロック解除された武器庫', '无限精通点数(MP)', '無限精通點數(MP)',
        'Разблокированная оружейная', 'Freischaltung der Waffenkammer', 'Armurerie Débloquée', 'Armería desbloqueada'
    ],
}
updated = 0
out = []
for line in lines:
    cols = line.split('\t')
    if cols and cols[0] in overrides and len(cols) >= 13:
        cols[4:13] = overrides[cols[0]]
        line = '\t'.join(cols)
        updated += 1
    out.append(line)
open(p, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print(f'[MU-LOC] Opciones de vídeo actualizadas en los 9 idiomas ({updated} claves)')
EOF

python3 - <<'EOF'
# 4.0 Localization.cs: en Android File.Exists(streamingAssetsPath/...) siempre devuelve false y
# static Localization() lanzaba NullReferenceException -> TypeInitializationException en MenuController.Awake()!
loc = 'Assets/Scripts/Assembly-CSharp/Localization.cs'
ls = open(loc, encoding='utf-8-sig').read()
if 'MU-LOC-PATCH' not in ls:
    old_imp = '''\tprivate static void ImportSpreadsheet()
\t{
\t\tif (File.Exists(CsvPath))
\t\t{
\t\t\tcsvLines = File.ReadAllLines(CsvPath);
\t\t\tif (firstLoad)
\t\t\t{
\t\t\t\tfirstLoad = false;
\t\t\t\tLog.Debug(string.Format("Loaded {0} with {1} entries.", "strings - 1.tsv", csvLines.Length));
\t\t\t}
\t\t}
\t\telse
\t\t{
\t\t\tLog.Warning("Cannot find CSV file.");
\t\t}
\t}'''
    new_imp = '''\tprivate static void ImportSpreadsheet()
\t{
\t\t// MU-LOC-PATCH: en Android StreamingAssets está dentro del APK; cargar desde Resources/strings_tsv.txt
\t\tif (File.Exists(CsvPath))
\t\t{
\t\t\tcsvLines = File.ReadAllLines(CsvPath);
\t\t}
\t\telse
\t\t{
\t\t\tTextAsset ta = Resources.Load<TextAsset>("strings_tsv");
\t\t\tif (ta != null)
\t\t\t{
\t\t\t\tcsvLines = ta.text.Split(new string[] { "\\r\\n", "\\n" }, StringSplitOptions.RemoveEmptyEntries);
\t\t\t}
\t\t\telse
\t\t\t{
\t\t\t\tLog.Warning("Cannot find CSV file in StreamingAssets or Resources/strings_tsv.");
\t\t\t\tcsvLines = new string[0];
\t\t\t}
\t\t}
\t\tif (firstLoad && csvLines != null)
\t\t{
\t\t\tfirstLoad = false;
\t\t\tLog.Debug(string.Format("Loaded {0} with {1} entries.", "strings - 1.tsv", csvLines.Length));
\t\t}
\t}'''
    assert old_imp in ls, 'No se encontro ImportSpreadsheet() en Localization.cs'
    ls = ls.replace(old_imp, new_imp, 1)
    ls = ls.replace(
        '\t\tstring[] array = csvLines;\n\t\tforeach (string input in array)',
        '\t\tstring[] array = csvLines ?? new string[0];\n\t\tforeach (string input in array)'
    )
    ls = ls.replace(
        '\t\t\tcurrentLanguage.Add(array2[0], array2[num]);',
        '\t\t\tif (array2.Length > num && !currentLanguage.ContainsKey(array2[0])) currentLanguage.Add(array2[0], array2[num]);'
    )
    open(loc, 'w', encoding='utf-8').write(ls)
    print('[MU-LOC] Localization.cs parcheado para cargar strings_tsv desde Resources en Android')
else:
    print('[MU-LOC] Localization.cs ya parcheado')

# 4.0b LogSystem.cs: usar persistentDataPath en vez de streamingAssetsPath
lg = 'Assets/Scripts/Assembly-CSharp/LogSystem.cs'
lgs = open(lg, encoding='utf-8-sig').read()
if 'streamingAssetsPath' in lgs:
    open(lg, 'w', encoding='utf-8').write(lgs.replace('Application.streamingAssetsPath', 'Application.persistentDataPath'))
    print('[MU-LOG] LogSystem.cs -> persistentDataPath')

# 4.0c Workshop Android: usar persistentDataPath + crear carpetas automáticamente (evita DirectoryNotFoundException que bloqueaba salir!)
import os
ws_path_files = [
    'Assets/Scripts/Assembly-CSharp/WorkshopMenuView.cs',
    'Assets/Scripts/Assembly-CSharp/WorkshopItemCreateView.cs',
    'Assets/Scripts/Assembly-CSharp/WorkshopFalconCreateView.cs',
    'Assets/Scripts/Assembly-CSharp/WorkshopItemImageView.cs',
    'Assets/Scripts/Assembly-CSharp/WorkshopFalconImageView.cs',
]
n_ws = 0
for wf in ws_path_files:
    if not os.path.exists(wf): continue
    ws = open(wf, encoding='utf-8-sig').read()
    if 'Application.streamingAssetsPath' in ws:
        ws = ws.replace('Application.streamingAssetsPath', 'Application.persistentDataPath')
        open(wf, 'w', encoding='utf-8').write(ws)
        n_ws += 1
if n_ws:
    print(f'[MU-WORKSHOP] {n_ws} scripts Workshop redirigidos a Application.persistentDataPath')

for bf, expr in [
    ('Assets/Scripts/Assembly-CSharp/WorkshopItemBrowseView.cs', 'WorkshopItemCreateView.WorkshopDataItemSkinPath'),
    ('Assets/Scripts/Assembly-CSharp/WorkshopFalconBrowseView.cs', 'GetWorkshopDataFolderPath()'),
]:
    if not os.path.exists(bf): continue
    bs = open(bf, encoding='utf-8-sig').read()
    if 'Directory.CreateDirectory(' not in bs:
        old1 = f'folders.AddRange(Directory.GetDirectories({expr}));'
        new1 = f'Directory.CreateDirectory({expr});\n\t\tfolders.AddRange(Directory.GetDirectories({expr}));'
        old2 = f'list.AddRange(Directory.GetDirectories({expr}));'
        new2 = f'Directory.CreateDirectory({expr});\n\t\tlist.AddRange(Directory.GetDirectories({expr}));'
        bs = bs.replace(old1, new1).replace(old2, new2)
        open(bf, 'w', encoding='utf-8').write(bs)
        print(f'[MU-WORKSHOP] {os.path.basename(bf)}: creación automática de carpetas de mods locales (evita bloqueo al salir)')

biv = 'Assets/Scripts/Assembly-CSharp/WorkshopBaseImageView.cs'
if os.path.exists(biv):
    bivs = open(biv, encoding='utf-8-sig').read()
    if 'Directory.CreateDirectory(GetFolderPath())' not in bivs:
        bivs = bivs.replace(
            'string[] files = Directory.GetFiles(GetFolderPath(), "*.png");',
            'Directory.CreateDirectory(GetFolderPath());\n\t\tstring[] files = Directory.GetFiles(GetFolderPath(), "*.png");'
        )
        open(biv, 'w', encoding='utf-8').write(bivs)
        print('[MU-WORKSHOP] WorkshopBaseImageView.cs: creación automática de carpeta MySkins')
EOF

# Copiar icono recortado full-bleed para la APK
if [ -f "$T/app_icon.png" ]; then
  mkdir -p Assets/PortAndroid
  cp "$T/app_icon.png" Assets/PortAndroid/app_icon.png
  echo "[MU-ICON] app_icon.png copiado a Assets/PortAndroid/app_icon.png"
fi

# Usar el mixer REAL (guid d7e82bacf2895954dabacd5137af2f9b, usado por SoundDatabase, Title y Main)
if [ -f Assets/AudioMixerController/MusicAudioMixer.mixer ]; then
  rm -f Assets/Resources/MusicAudioMixer.mixer Assets/Resources/MusicAudioMixer.mixer.meta
  mv Assets/AudioMixerController/MusicAudioMixer.mixer Assets/Resources/MusicAudioMixer.mixer
  [ -f Assets/AudioMixerController/MusicAudioMixer.mixer.meta ] && mv Assets/AudioMixerController/MusicAudioMixer.mixer.meta Assets/Resources/MusicAudioMixer.mixer.meta
  echo "[MU-AUDIO] MusicAudioMixer.mixer REAL (d7e82bac...) movido a Assets/Resources/ preservando GUID"
fi
rm -f Assets/Sound/AudioMixers/MusicAudioMixer.mixer Assets/Sound/AudioMixers/MusicAudioMixer.mixer.meta

python3 - <<'EOF'
import os, re

# 4a. Desofuscar los 5 m_ExposedParameters de MusicAudioMixer.mixer (AssetRipper les puso nombres aleatorios)
mx = 'Assets/Resources/MusicAudioMixer.mixer'
if os.path.exists(mx):
    s = open(mx, encoding='utf-8', errors='surrogateescape').read()
    # Map by GUID (invariante) -> nombre real que buscan SoundDataObject y AudioMixerController
    guid_to_name = {
        'e06aec86afa23a045914210e27512a2e': 'MasterVolume',
        '0acd384782d41fe4eaafc896a1715b59': 'SfxVolume',
        '0fb6cce9b8546a54b9046e1e9516b9a4': 'MusicVolume',
        '2fb568aa086a03848b12a244b1c455a3': 'CinematicVolume',
        '21f9373275f761c4faad0adaffdf8c05': 'MusicLowpass',
    }
    ns = s
    for g, real_name in guid_to_name.items():
        ns = re.sub(r'(- guid: ' + g + r'\n\s+name: )(\S+)', r'\1' + real_name, ns)
    if ns != s:
        tmp = mx + '.tmp'
        open(tmp, 'w', encoding='utf-8', errors='surrogateescape').write(ns)
        os.replace(tmp, mx)
        print('[MU-AUDIO] Parámetros expuestos de MusicAudioMixer renombrados (MasterVolume, SfxVolume, MusicVolume, CinematicVolume, MusicLowpass)')
    else:
        print('[MU-AUDIO] MusicAudioMixer parámetros expuestos ya correctos')

# 4b. Title.unity: habilitar componente MusicPlayer (&6050 en GO 3) que tenía m_Enabled: 0
t = 'Assets/Scenes/Title.unity'
if os.path.exists(t):
    ts = open(t, encoding='utf-8', errors='surrogateescape').read()
    old_mp = '  m_GameObject: {fileID: 3}\n  m_Enabled: 0\n  m_EditorHideFlags: 0\n  m_Script: {fileID: 11500000, guid: f4ecc36b301d98bef0e82c016c08c7c0, type: 3}'
    new_mp = '  m_GameObject: {fileID: 3}\n  m_Enabled: 1\n  m_EditorHideFlags: 0\n  m_Script: {fileID: 11500000, guid: f4ecc36b301d98bef0e82c016c08c7c0, type: 3}'
    if old_mp in ts:
        open(t, 'w', encoding='utf-8', errors='surrogateescape').write(ts.replace(old_mp, new_mp, 1))
        print('[MU-AUDIO] Title.unity: MusicPlayer (&6050) habilitado (m_Enabled: 1)')
    else:
        print('[MU-AUDIO] Title.unity: MusicPlayer ya habilitado')

# 4c. AudioMixerController.cs -> Resources.Load<AudioMixer>("MusicAudioMixer")
f = 'Assets/Scripts/Assembly-CSharp/AudioMixerController.cs'
s = open(f, encoding='utf-8-sig').read()
if 'Resources.Load<AudioMixer>' not in s:
    new_src = '''using UnityEngine;
using UnityEngine.Audio;

public class AudioMixerController : MonoBehaviour
{
	private AudioMixer audioMixer;

	private void Start()
	{
		audioMixer = Resources.Load<AudioMixer>("MusicAudioMixer");
		if (audioMixer == null)
		{
			Debug.LogWarning("[MU-AUDIO] MusicAudioMixer no encontrado en Resources");
		}
	}

	private void Update()
	{
		if (!(audioMixer == null))
		{
			audioMixer.SetFloat("MasterVolume", FloatToVolume(OptionsData.MasterVolume));
			audioMixer.SetFloat("SfxVolume", FloatToVolume(OptionsData.SfxVolume));
			audioMixer.SetFloat("MusicVolume", FloatToVolume(OptionsData.MusicVolume));
			audioMixer.SetFloat("CinematicVolume", FloatToVolume(OptionsData.MasterVolume));
		}
	}

	private float FloatToVolume(float sliderValue)
	{
		return Mathf.Log10(Mathf.Max(sliderValue, 0.0001f)) * 20f;
	}
}
'''
    open(f, 'w', encoding='utf-8').write(new_src)
    print('[MU-AUDIO] AudioMixerController.cs parcheado a Resources.Load')
else:
    print('[MU-AUDIO] AudioMixerController.cs ya parcheado')

# 4d. GameDirector.cs -> SceneManager en vez de Addressables
g = 'Assets/Scripts/Assembly-CSharp/GameDirector.cs'
gs = open(g, encoding='utf-8-sig').read()
if 'UnityEngine.AddressableAssets' in gs:
    gs = gs.replace('using UnityEngine.AddressableAssets;\n', '')
    gs = gs.replace('using UnityEngine.ResourceManagement.AsyncOperations;\n', '')
    gs = gs.replace('using UnityEngine.ResourceManagement.ResourceProviders;\n', '')
    gs = gs.replace(
        'private AsyncOperationHandle<SceneInstance> loadedSceneHandle;',
        'private string loadedSceneName;'
    )
    gs = gs.replace(
        '\t\tAddressables.DownloadDependencies(CurrentLevel);\n\t\tloadedSceneHandle = Addressables.LoadScene(CurrentLevel, LoadSceneMode.Additive);',
        '\t\tloadedSceneName = CurrentLevel;\n\t\tSceneManager.LoadSceneAsync(CurrentLevel, LoadSceneMode.Additive);'
    )
    gs = gs.replace(
        '\t\tAddressables.DownloadDependenciesAsync("chapter" + chapter);',
        '\t\t// Escenas ya incluidas en BuildSettings (carga nativa con SceneManager)'
    )
    old_block = '''\t\tif (nextLevel == titleLevelName || nextLevel == "Continue")
\t\t{
\t\t\tgameMenuController.CloseAll();
\t\t\tif (loadedSceneHandle.IsValid())
\t\t\t{
\t\t\t\tAsyncOperationHandle<SceneInstance> asyncOperationHandle = Addressables.UnloadSceneAsync(loadedSceneHandle);
\t\t\t\tasyncOperationHandle.Completed += LoadSceneNonAdditive;
\t\t\t}
\t\t\telse
\t\t\t{
\t\t\t\tAddressables.LoadSceneAsync(nextLevel);
\t\t\t}
\t\t\treturn;
\t\t}
\t\tPreLevelTransition(CurrentLevelInfo);
\t\tif (IsFlaggedToClearShops)
\t\t{
\t\t\tIsFlaggedToClearShops = false;
\t\t\tinventory.ClearSavedShops();
\t\t}
\t\tif (loadedSceneHandle.IsValid())
\t\t{
\t\t\tAsyncOperationHandle<SceneInstance> asyncOperationHandle2 = Addressables.UnloadSceneAsync(loadedSceneHandle);
\t\t\tasyncOperationHandle2.Completed += UnloadHandle_Completed;
\t\t}
\t}

\tprivate void LoadSceneNonAdditive(AsyncOperationHandle<SceneInstance> obj)
\t{
\t\tAddressables.LoadSceneAsync(nextLevel);
\t}

\tprivate void UnloadHandle_Completed(AsyncOperationHandle<SceneInstance> obj)
\t{
\t\tloadedSceneHandle = Addressables.LoadSceneAsync(nextLevel, LoadSceneMode.Additive);
\t\tCurrentLevel = nextLevel;
\t\tnextLevel = "";
\t}'''

    new_block = '''\t\tif (nextLevel == titleLevelName || nextLevel == "Continue")
\t\t{
\t\t\tgameMenuController.CloseAll();
\t\t\tif (!string.IsNullOrEmpty(loadedSceneName) && SceneManager.GetSceneByName(loadedSceneName).isLoaded)
\t\t\t{
\t\t\t\tstring toUnload = loadedSceneName;
\t\t\t\tloadedSceneName = null;
\t\t\t\tAsyncOperation asyncOperation = SceneManager.UnloadSceneAsync(toUnload);
\t\t\t\tif (asyncOperation != null) asyncOperation.completed += LoadSceneNonAdditive;
\t\t\t\telse SceneManager.LoadSceneAsync(nextLevel);
\t\t\t}
\t\t\telse
\t\t\t{
\t\t\t\tloadedSceneName = null;
\t\t\t\tSceneManager.LoadSceneAsync(nextLevel);
\t\t\t}
\t\t\treturn;
\t\t}
\t\tPreLevelTransition(CurrentLevelInfo);
\t\tif (IsFlaggedToClearShops)
\t\t{
\t\t\tIsFlaggedToClearShops = false;
\t\t\tinventory.ClearSavedShops();
\t\t}
\t\tif (!string.IsNullOrEmpty(loadedSceneName) && SceneManager.GetSceneByName(loadedSceneName).isLoaded)
\t\t{
\t\t\tstring toUnload2 = loadedSceneName;
\t\t\tloadedSceneName = null;
\t\t\tAsyncOperation asyncOperation2 = SceneManager.UnloadSceneAsync(toUnload2);
\t\t\tif (asyncOperation2 != null) asyncOperation2.completed += UnloadHandle_Completed;
\t\t\telse UnloadHandle_Completed(null);
\t\t}
\t\telse
\t\t{
\t\t\tUnloadHandle_Completed(null);
\t\t}
\t}

\tprivate void LoadSceneNonAdditive(AsyncOperation obj)
\t{
\t\tSceneManager.LoadSceneAsync(nextLevel);
\t}

\tprivate void UnloadHandle_Completed(AsyncOperation obj)
\t{
\t\tloadedSceneName = nextLevel;
\t\tSceneManager.LoadSceneAsync(nextLevel, LoadSceneMode.Additive);
\t\tCurrentLevel = nextLevel;
\t\tnextLevel = "";
\t}'''

    assert old_block in gs, 'No se encontro el bloque de transicion de escenas en GameDirector.cs'
    gs = gs.replace(old_block, new_block, 1)
    assert 'Addressables' not in gs, 'Quedan referencias a Addressables en GameDirector.cs'
    open(g, 'w', encoding='utf-8').write(gs)
    print('[MU-SCENES] GameDirector.cs migrado de Addressables a SceneManager')
else:
    print('[MU-SCENES] GameDirector.cs ya parcheado')
EOF

# --- 5. Vídeo, FPS (60/120) y relación de aspecto en Android (4:3, 16:9, 20:9... sin letterboxing por defecto) ---
python3 - <<'EOF'
import os, collections

# 5a. JellyMultipleChoices.cs: método SetChoices() para cambiar dinámicamente las opciones (60/120 FPS en Android)
jmc = 'Assets/Scripts/Assembly-CSharp/JellyMultipleChoices.cs'
jmcs = open(jmc, encoding='utf-8-sig').read()
if 'public void SetChoices(' not in jmcs:
    old_jmc = '\tpublic void SetChoice(int index)\n\t{'
    new_jmc = (
        '\tpublic void SetChoices(string[] newChoices, bool localize = false)\n'
        '\t{\n'
        '\t\tchoices = newChoices;\n'
        '\t\tlocalizeChoices = localize;\n'
        '\t\tdefaultChoice = 0;\n'
        '\t\tif (currentChoice < 0 || currentChoice >= choices.Length)\n'
        '\t\t{\n'
        '\t\t\tcurrentChoice = 0;\n'
        '\t\t}\n'
        '\t\tif (this.text != null && choices != null && choices.Length > 0)\n'
        '\t\t{\n'
        '\t\t\tstring t = choices[currentChoice];\n'
        '\t\t\tthis.text.text = (localizeChoices ? Localization.GetString(t) : t);\n'
        '\t\t}\n'
        '\t}\n\n'
        '\tpublic void SetChoice(int index)\n\t{'
    )
    assert old_jmc in jmcs, 'No se encontro SetChoice(int) en JellyMultipleChoices.cs'
    open(jmc, 'w', encoding='utf-8').write(jmcs.replace(old_jmc, new_jmc, 1))
    print('[MU-VIDEO] JellyMultipleChoices.SetChoices añadido')
else:
    print('[MU-VIDEO] JellyMultipleChoices.cs ya parcheado')

# 5b. VideoMenuView.cs: anular cambio de ventana PC, migrar letterboxing y desbloquear 60/120 FPS en Android
f = 'Assets/Scripts/Assembly-CSharp/VideoMenuView.cs'
s = open(f, encoding='utf-8-sig').read()
if '#if UNITY_ANDROID' not in s:
    old = '\tprivate void ApplyWindowSettings(bool isFullscreen, int width, int height)\n\t{'
    new = '\tprivate void ApplyWindowSettings(bool isFullscreen, int width, int height)\n\t{\n#if UNITY_ANDROID\n\t\treturn;\n#endif'
    assert old in s, 'No se encontro ApplyWindowSettings en VideoMenuView.cs'
    s = s.replace(old, new, 1)
    print('[MU-VIDEO] VideoMenuView.ApplyWindowSettings anulado en Android')
if 'AndroidLetterboxMigratedV1' not in s:
    old_lb = '\t\tif (JellyPrefs.HasKey("OptionsLetterboxingKey"))'
    new_lb = (
        '#if UNITY_ANDROID\n'
        '\t\tif (!JellyPrefs.HasKey("AndroidLetterboxMigratedV1"))\n'
        '\t\t{\n'
        '\t\t\tJellyPrefs.SetInt("AndroidLetterboxMigratedV1", 1);\n'
        '\t\t\tJellyPrefs.SetInt("OptionsLetterboxingKey", 0);\n'
        '\t\t}\n'
        '#endif\n'
        '\t\tif (JellyPrefs.HasKey("OptionsLetterboxingKey"))'
    )
    assert old_lb in s, 'No se encontro OptionsLetterboxingKey en VideoMenuView.cs'
    s = s.replace(old_lb, new_lb, 1)
    print('[MU-VIDEO] VideoMenuView.cs: migración única a pantalla completa (sin letterboxing 16:9 forzado en 4:3)')
if 'OptionsAndroidTargetFpsKey' not in s:
    old_const = '\tpublic const string OptionsVSyncCountKey = "OptionsVSyncCountKey";'
    new_const = (
        '\tpublic const string OptionsTargetFpsKey = "OptionsAndroidTargetFpsKey";\n\n'
        '\tpublic static int TargetFps { get; private set; } = 60;\n\n'
        '\tprivate int chosenFps = 60;\n\n'
        '\tprivate int prevFps = 60;\n\n'
        '\tpublic static void ApplyAndroidFps()\n'
        '\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\tQualitySettings.vSyncCount = 0;\n'
        '\t\tApplication.targetFrameRate = TargetFps;\n'
        '#endif\n'
        '\t}\n\n'
        '\tprivate void SetupAndroidFpsChoices()\n'
        '\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\tif (resolutionChoices != null)\n'
        '\t\t{\n'
        '\t\t\tresolutionChoices.SetChoices(new string[] { "60 FPS", "120 FPS" }, false);\n'
        '\t\t}\n'
        '#endif\n'
        '\t}\n\n'
        '\tpublic const string OptionsVSyncCountKey = "OptionsVSyncCountKey";'
    )
    assert old_const in s, 'No se encontro OptionsVSyncCountKey en VideoMenuView.cs'
    s = s.replace(old_const, new_const, 1)

    old_awake = '\t\tjellyMultipleChoices2.OnChoice = (Action<string, int>)Delegate.Combine(jellyMultipleChoices2.OnChoice, new Action<string, int>(OnResolutionChoice));\n\t}'
    new_awake = '\t\tjellyMultipleChoices2.OnChoice = (Action<string, int>)Delegate.Combine(jellyMultipleChoices2.OnChoice, new Action<string, int>(OnResolutionChoice));\n\t\tSetupAndroidFpsChoices();\n\t}'
    assert old_awake in s, 'No se encontro Awake() en VideoMenuView.cs'
    s = s.replace(old_awake, new_awake, 1)

    old_res = (
        '\tprivate void OnResolutionChoice(string resolution, int index)\n'
        '\t{\n'
        '\t\tstring[] array = resolution.Split(\'x\');\n'
        '\t\tchosenWidth = int.Parse(array[0]);\n'
        '\t\tchosenHeight = int.Parse(array[1]);\n'
        '\t\tLog.Verbose(string.Format("Choice: w = {0}, h = {1}", chosenWidth, chosenHeight));\n'
        '\t}'
    )
    new_res = (
        '\tprivate void OnResolutionChoice(string resolution, int index)\n'
        '\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\tchosenFps = (index == 1) ? 120 : 60;\n'
        '#else\n'
        '\t\tstring[] array = resolution.Split(\'x\');\n'
        '\t\tchosenWidth = int.Parse(array[0]);\n'
        '\t\tchosenHeight = int.Parse(array[1]);\n'
        '\t\tLog.Verbose(string.Format("Choice: w = {0}, h = {1}", chosenWidth, chosenHeight));\n'
        '#endif\n'
        '\t}'
    )
    assert old_res in s, 'No se encontro OnResolutionChoice() en VideoMenuView.cs'
    s = s.replace(old_res, new_res, 1)

    old_init = '\t\tresolutionChoices.SetChoice(chosenWidth + "x" + chosenHeight);'
    new_init = (
        '#if UNITY_ANDROID\n'
        '\t\tSetupAndroidFpsChoices();\n'
        '\t\tchosenFps = TargetFps;\n'
        '\t\tresolutionChoices.SetChoice(TargetFps >= 120 ? 1 : 0);\n'
        '#else\n'
        '\t\tresolutionChoices.SetChoice(chosenWidth + "x" + chosenHeight);\n'
        '#endif'
    )
    assert old_init in s, 'No se encontro resolutionChoices.SetChoice en VideoMenuView.cs'
    s = s.replace(old_init, new_init, 1)

    old_apply = (
        '\t\tprevVSyncCount = QualitySettings.vSyncCount;\n'
        '\t\tApplyWindowSettings(isFullscreenCache, chosenWidth, chosenHeight);\n'
        '\t\tQualitySettings.vSyncCount = (vsyncToggle.IsOn ? 1 : 0);'
    )
    new_apply = (
        '\t\tprevVSyncCount = QualitySettings.vSyncCount;\n'
        '\t\tprevLetterboxing = CameraAdapter.IsLetterboxing;\n'
        '\t\tprevCameraShake = PlayerCamera.IsShakeEnabled;\n'
        '\t\tprevRazerChroma = JellyChroma.isOptionsEnabled;\n'
        '\t\tprevFps = TargetFps;\n'
        '\t\tApplyWindowSettings(isFullscreenCache, chosenWidth, chosenHeight);\n'
        '#if UNITY_ANDROID\n'
        '\t\tTargetFps = chosenFps;\n'
        '\t\tApplyAndroidFps();\n'
        '#else\n'
        '\t\tQualitySettings.vSyncCount = (vsyncToggle.IsOn ? 1 : 0);\n'
        '#endif'
    )
    assert old_apply in s, 'No se encontro bloque ApplySettings en VideoMenuView.cs'
    s = s.replace(old_apply, new_apply, 1)

    old_conf_ok = '\t\tif (value)\n\t\t{\n\t\t\tJellyPrefs.SetInt("OptionsVSyncCountKey", QualitySettings.vSyncCount);'
    new_conf_ok = (
        '\t\tif (value)\n'
        '\t\t{\n'
        '#if UNITY_ANDROID\n'
        '\t\t\tJellyPrefs.SetInt(OptionsTargetFpsKey, TargetFps);\n'
        '\t\t\tApplyAndroidFps();\n'
        '#endif\n'
        '\t\t\tJellyPrefs.SetInt("OptionsVSyncCountKey", QualitySettings.vSyncCount);'
    )
    assert old_conf_ok in s, 'No se encontro VideoConfirmHandler(true) en VideoMenuView.cs'
    s = s.replace(old_conf_ok, new_conf_ok, 1)

    old_conf_no = (
        '\t\t\tApplyWindowSettings(prevIsFullscreenCache, prevWidth, prevHeight);\n'
        '\t\t\tQualitySettings.vSyncCount = prevVSyncCount;'
    )
    new_conf_no = (
        '\t\t\tApplyWindowSettings(prevIsFullscreenCache, prevWidth, prevHeight);\n'
        '#if UNITY_ANDROID\n'
        '\t\t\tTargetFps = prevFps;\n'
        '\t\t\tApplyAndroidFps();\n'
        '#else\n'
        '\t\t\tQualitySettings.vSyncCount = prevVSyncCount;\n'
        '#endif'
    )
    assert old_conf_no in s, 'No se encontro VideoConfirmHandler(false) en VideoMenuView.cs'
    s = s.replace(old_conf_no, new_conf_no, 1)

    s = s.replace('\tinternal static void InitSettingsFromPrefs()', '\tpublic static void InitSettingsFromPrefs()', 1)

    old_prefs_end = (
        '\t\tif (JellyPrefs.HasKey("OptionsRazerChromaKey"))\n'
        '\t\t{\n'
        '\t\t\tJellyChroma.isOptionsEnabled = JellyPrefs.GetInt("OptionsRazerChromaKey") == 1;\n'
        '\t\t}\n'
        '\t\telse\n'
        '\t\t{\n'
        '\t\t\tJellyPrefs.SetInt("OptionsRazerChromaKey", JellyChroma.isOptionsEnabled ? 1 : 0);\n'
        '\t\t}\n'
        '\t}'
    )
    new_prefs_end = (
        '\t\tif (JellyPrefs.HasKey("OptionsRazerChromaKey"))\n'
        '\t\t{\n'
        '\t\t\tJellyChroma.isOptionsEnabled = JellyPrefs.GetInt("OptionsRazerChromaKey") == 1;\n'
        '\t\t}\n'
        '\t\telse\n'
        '\t\t{\n'
        '\t\t\tJellyPrefs.SetInt("OptionsRazerChromaKey", JellyChroma.isOptionsEnabled ? 1 : 0);\n'
        '\t\t}\n'
        '#if UNITY_ANDROID\n'
        '\t\tif (JellyPrefs.HasKey(OptionsTargetFpsKey))\n'
        '\t\t{\n'
        '\t\t\tint savedFps = JellyPrefs.GetInt(OptionsTargetFpsKey);\n'
        '\t\t\tTargetFps = (savedFps == 120) ? 120 : 60;\n'
        '\t\t}\n'
        '\t\telse\n'
        '\t\t{\n'
        '\t\t\tTargetFps = 60;\n'
        '\t\t\tJellyPrefs.SetInt(OptionsTargetFpsKey, TargetFps);\n'
        '\t\t}\n'
        '\t\tApplyAndroidFps();\n'
        '#endif\n'
        '\t}'
    )
    assert old_prefs_end in s, 'No se encontro fin de InitSettingsFromPrefs en VideoMenuView.cs'
    s = s.replace(old_prefs_end, new_prefs_end, 1)
    print('[MU-VIDEO] VideoMenuView.cs: desbloqueo 60 FPS por defecto + selector 60/120 FPS en Opciones -> Vídeo')
else:
    print('[MU-VIDEO] VideoMenuView.cs FPS ya parcheado')
open(f, 'w', encoding='utf-8').write(s)

# 5c. CameraAdapter.cs: desactivar letterboxing por defecto en Android (4:3, 16:10, 20:9 a pantalla completa)
ca = 'Assets/Scripts/Assembly-CSharp/CameraAdapter.cs'
cas = open(ca, encoding='utf-8-sig').read()
if 'MU-ASPECT-PATCH' not in cas:
    old_ca = '\tpublic static bool IsLetterboxing { get; set; } = true;'
    new_ca = '#if UNITY_ANDROID\n\t// MU-ASPECT-PATCH: pantalla completa nativa por defecto en Android (4:3, 16:9, etc.)\n\tpublic static bool IsLetterboxing { get; set; } = false;\n#else\n\tpublic static bool IsLetterboxing { get; set; } = true;\n#endif'
    assert old_ca in cas, 'No se encontro IsLetterboxing en CameraAdapter.cs'
    open(ca, 'w', encoding='utf-8').write(cas.replace(old_ca, new_ca, 1))
    print('[MU-VIDEO] CameraAdapter.IsLetterboxing = false por defecto en Android')
else:
    print('[MU-VIDEO] CameraAdapter.cs ya parcheado')

# 5d. PlayerCamera.cs: sincronizar aspect de BloomCamera con MainCamera para que el bloom encaje en 4:3 y ultrawide
pc = 'Assets/Scripts/Assembly-CSharp/PlayerCamera.cs'
pcs = open(pc, encoding='utf-8-sig').read()
if 'MU-BLOOM-ASPECT' not in pcs:
    old_pc = '\t\t\tif (camera.gameObject.activeInHierarchy)\n\t\t\t{\n\t\t\t\tcamera.orthographicSize = this.camera.orthographicSize;\n\t\t\t}'
    new_pc = (
        '\t\t\tif (camera.gameObject.activeInHierarchy)\n'
        '\t\t\t{\n'
        '\t\t\t\tcamera.orthographicSize = this.camera.orthographicSize;\n'
        '\t\t\t\t// MU-BLOOM-ASPECT: alinear BloomCamera (RT 16:9) con la relación de aspecto real (4:3, etc.)\n'
        '\t\t\t\tif (camera.targetTexture != null && this.camera != null) camera.aspect = this.camera.aspect;\n'
        '\t\t\t}'
    )
    assert old_pc in pcs, 'No se encontro UpdateOrthograpicSize en PlayerCamera.cs'
    open(pc, 'w', encoding='utf-8').write(pcs.replace(old_pc, new_pc, 1))
    print('[MU-VIDEO] PlayerCamera.cs: BloomCamera.aspect sincronizado con MainCamera')
else:
    print('[MU-VIDEO] PlayerCamera.cs ya parcheado')

# 5e. Resolver colisiones de mayúsculas/minúsculas en Assets/ (evita 2 errores de Unity al importar shieldEffect/thunder)
n_col = 0
for root, _, files in os.walk('Assets'):
    by_low = collections.defaultdict(list)
    for fn in files:
        if fn.endswith('.meta'): continue
        by_low[fn.lower()].append(fn)
    for low, names in by_low.items():
        if len(names) <= 1: continue
        # Mantener el primero ordenado (mayúscula primero en ASCII) y renombrar los demás preservando su .meta/GUID
        names.sort()
        for dup in names[1:]:
            stem, ext = os.path.splitext(dup)
            new_name = f'{stem}_lc{ext}'
            src = os.path.join(root, dup)
            dst = os.path.join(root, new_name)
            if os.path.exists(src) and not os.path.exists(dst):
                os.rename(src, dst)
                if os.path.exists(src + '.meta'):
                    os.rename(src + '.meta', dst + '.meta')
                n_col += 1
                print(f'[MU-ASSETS] Colisión de casing resuelta: {src} -> {dst}')
if n_col == 0:
    print('[MU-ASSETS] Sin colisiones de mayúsculas/minúsculas en Assets/')
EOF

# --- 6. Limpiar ETC1_EXTERNAL_ALPHA en materiales sin _AlphaTex (sin comerse saltos de línea!) ---
python3 - <<'EOF'
import os, re
n_etc = 0
n_fix = 0
for root, _, files in os.walk('Assets'):
    for fn in files:
        if not fn.endswith('.mat'): continue
        p = os.path.join(root, fn)
        txt = open(p, encoding='utf-8', errors='ignore').read()
        new = txt
        # Reparar YAML corrupto si una ejecución anterior se comió el salto de línea tras m_ShaderKeywords:
        if 'm_ShaderKeywords: m_LightmapFlags:' in new:
            new = new.replace('m_ShaderKeywords: m_LightmapFlags:', 'm_ShaderKeywords: \n  m_LightmapFlags:')
            n_fix += 1
        if 'ETC1_EXTERNAL_ALPHA' in new and '_AlphaTex' not in new:
            new2 = re.sub(r'\bETC1_EXTERNAL_ALPHA\b[ \t]*', '', new)
            if new2 != new:
                new = new2
                n_etc += 1
        if new != txt:
            open(p, 'w', encoding='utf-8').write(new)
print(f'[MU-MAT] YAML reparado en {n_fix} materiales; ETC1_EXTERNAL_ALPHA eliminado de {n_etc} materiales')
EOF

# --- 7. Limpieza de archivos Windows/Addressables/Chroma ---
rm -rf Assets/StreamingAssets/aa Assets/StreamingAssets/aa.meta
rm -f Assets/StreamingAssets/*.chroma Assets/StreamingAssets/*.chroma.meta
find Assets/Plugins \( -name 'Unity.Addressables.dll*' -o -name 'Unity.ResourceManager.dll*' -o -name 'Unity.ScriptableBuildPipeline.dll*' \) -delete

# --- 8. Paquetes oficiales de Unity 2021.3 ---
M=Packages/manifest.json
for pk in '"com.unity.ugui": "1.0.0"' '"com.unity.timeline": "1.6.5"'; do
  n=$(echo "$pk" | cut -d'"' -f2)
  grep -q "\"$n\"" $M || sed -i "s|\"dependencies\": {|\"dependencies\": {\n    $pk,|" $M
done

pkg() {
  [ -d "Packages/$1" ] && { echo "paquete $1 ya incrustado"; return 0; }
  mkdir -p "Packages/$1" && curl -sSfL "https://download.packages.unity.com/$1/-/$1-$2.tgz" | tar xz -C "Packages/$1" --strip-components=1 && echo "paquete $1 $2 incrustado"
}

if find Assets -name Unity.TextMeshPro.dll | grep -q .; then
  pkg com.unity.textmeshpro 3.0.6
  python3 - <<'EOF'
import glob, os, tarfile
ups = [p for p in glob.glob('Packages/com.unity.textmeshpro/**/*.unitypackage', recursive=True) if 'Essential' in p]
out = 'Assets/TextMesh Pro Shaders'; n = 0
if ups:
    t = tarfile.open(ups[0]); files = {m.name.lstrip('./'): m for m in t.getmembers() if m.isfile()}
    for k in files:
        if not k.endswith('/pathname'): continue
        g = k.rsplit('/', 1)[0]; path = t.extractfile(files[k]).read().decode('utf-8', 'ignore').splitlines()[0]
        if not path.endswith(('.shader', '.cginc')) or g + '/asset' not in files: continue
        os.makedirs(out, exist_ok=True); b = os.path.basename(path)
        open(os.path.join(out, b), 'wb').write(t.extractfile(files[g + '/asset']).read())
        if g + '/asset.meta' in files: open(os.path.join(out, b + '.meta'), 'wb').write(t.extractfile(files[g + '/asset.meta']).read())
        n += 1
print('shaders de TMP extraídos:', n)
EOF
  python3 "$T/remap.py" . Unity.TextMeshPro.dll Packages/com.unity.textmeshpro "Assets/TextMesh Pro Shaders"
fi

if find Assets -name Unity.Postprocessing.Runtime.dll | grep -q .; then
  pkg com.unity.postprocessing 3.2.2
  python3 "$T/remap.py" . Unity.Postprocessing.Runtime.dll Packages/com.unity.postprocessing
fi

# 8b. Remapear PostProcessResources.asset roto de AssetRipper -> oficial de Packages/com.unity.postprocessing
# y desactivar finalBlitToCameraTarget (1 -> 0) en todas las escenas (bug conocido de PostProcessing v2 en
# Built-in RP + Android OpenGL ES 3 que deja MainCamera en pantalla negra mientras la UI/minimapa sí se ven)
python3 - <<'EOF'
import os, re

NEW_GUID = 'd82512f9c8e5d4a4d938b575d47f88d4'
# Descubrir dinámicamente cualquier GUID de PostProcessResources.asset ripeado por AssetRipper
old_guids = set([
    'c700c98791023d84180b470225996c8b',
    'ccf62a796125def44af270f86885fe0f',
])
for root, _, files in os.walk('Assets'):
    for fn in files:
        if fn == 'PostProcessResources.asset.meta':
            mt = open(os.path.join(root, fn), encoding='utf-8', errors='ignore').read()
            mg = re.search(r'^guid:\s*([0-9a-f]{32})', mt, re.M)
            if mg and mg.group(1) != NEW_GUID:
                old_guids.add(mg.group(1))
print(f'[MU-POSTFX] GUIDs de PostProcessResources a remapear: {sorted(old_guids)}')

n_res = 0
n_blit = 0
for root, _, files in os.walk('Assets'):
    for fn in files:
        if not fn.endswith(('.unity', '.prefab', '.asset')):
            continue
        p = os.path.join(root, fn)
        txt = open(p, encoding='utf-8', errors='surrogateescape').read()
        ntxt = txt
        for og in old_guids:
            if og in ntxt:
                ntxt = ntxt.replace(og, NEW_GUID)
        if ntxt != txt:
            n_res += 1
        if 'finalBlitToCameraTarget: 1' in ntxt:
            ntxt = ntxt.replace('finalBlitToCameraTarget: 1', 'finalBlitToCameraTarget: 0')
            n_blit += 1
        if ntxt != txt:
            open(p, 'w', encoding='utf-8', errors='surrogateescape').write(ntxt)
print(f'[MU-POSTFX] PostProcessResources remapeado en {n_res} archivos; finalBlitToCameraTarget=0 en {n_blit} archivos')

# 8c. TitleMenuController.cs: usar Time.unscaledDeltaTime en forceLoadTimer
# (cuando Time.timeScale == 0 al arrancar, el menú principal se quedaba sin fondo ni música)
tmc = 'Assets/Scripts/Assembly-CSharp/TitleMenuController.cs'
if os.path.exists(tmc):
    s = open(tmc, encoding='utf-8-sig').read()
    old = 'forceLoadTimer -= Time.deltaTime;'
    new = 'forceLoadTimer -= Time.unscaledDeltaTime;'
    if old in s:
        open(tmc, 'w', encoding='utf-8').write(s.replace(old, new, 1))
        print('[MU-TITLE] TitleMenuController.forceLoadTimer -> Time.unscaledDeltaTime')
    else:
        print('[MU-TITLE] TitleMenuController ya parcheado')
EOF
rm -rf Assets/Packages/com.unity.postprocessing Assets/Packages/com.unity.postprocessing.meta
rm -f Assets/MonoBehaviour/PostProcessResources.asset Assets/MonoBehaviour/PostProcessResources.asset.meta

find Assets \( -name 'Unity.TextMeshPro.Editor.dll*' -o -name 'Unity.Postprocessing.Editor.dll*' -o -name 'Unity.RenderPipelines.*.dll*' \) -print -delete

python3 - "$M" <<'EOF'
import json, sys
m = json.load(open(sys.argv[1])); d = m.get('dependencies', {})
for k in [k for k in d if k.startswith(('com.unity.render-pipelines', 'com.unity.textmeshpro', 'com.unity.postprocessing', 'com.unity.addressables'))]:
    print('fuera del manifest:', k, d.pop(k))
json.dump(m, open(sys.argv[1], 'w'), indent=2)
EOF

# --- 9. Reconstrucción 1:1 de shaders propios para OpenGL ES 3 (idempotente) ---
if [ -f "$T/fix_shaders.py" ]; then
  python3 "$T/fix_shaders.py" "$P"
fi

# --- 10. Extras nativos (Filtros, Colores, Trucos, Export/Import SAF), DLC Comunidad + Fix Sprites Tiled/Sliced ---
mkdir -p Assets/Resources Assets/Plugins/Android Assets/Scripts/PortAndroid
cp "$T/MetalUnitPortPostFX.shader" Assets/Resources/MetalUnitPortPostFX.shader
cp "$T/SaveSafBridge.java" Assets/Plugins/Android/SaveSafBridge.java
cp "$T/PortExtras.cs" Assets/Scripts/PortAndroid/PortExtras.cs
echo "[MU-EXTRAS] MetalUnitPortPostFX.shader, SaveSafBridge.java y PortExtras.cs copiados"

python3 - <<'EOF'
import os, re, struct

# 10a. Reparar TODOS los sprites mono-textura Tiled/Sliced recortados por AssetRipper (ej. gp_props_plant_front, gp_props_ruin_front, gp_props_snow_tree_front...)
# Causa raíz de las bandas/sombras negras horizontales en el bosque (y futuros niveles):
# AssetRipper redujo m_Rect al tight-mesh bbox (~47.95px en vez de 64px) y desplazó m_Offset,
# provocando que Unity 2021 SpriteRenderer::RenderTiled repita una 2ª fila vertical de raíces negras flotando sobre el juego.
def png_size(p):
    with open(p, 'rb') as f:
        hdr = f.read(24)
    if hdr[:8] == b'\x89PNG\r\n\x1a\n':
        return struct.unpack('>II', hdr[16:24])
    return None

def fmt_num(v):
    if abs(v - round(v)) < 1e-5:
        return str(int(round(v)))
    return f'{v:.6g}'

root = 'Assets'
tiled_guids = set()
re_sp = re.compile(r'm_Sprite: \{fileID: 21300000, guid: ([0-9a-f]{32})')
re_dm = re.compile(r'm_DrawMode: ([12])\b')
for r, _, fs in os.walk(root):
    for fn in fs:
        if not fn.endswith(('.unity', '.prefab')): continue
        txt = open(os.path.join(r, fn), encoding='utf-8', errors='ignore').read()
        if 'm_DrawMode: 1' not in txt and 'm_DrawMode: 2' not in txt: continue
        for blk in txt.split('--- !u!212 ')[1:]:
            end = blk.find('\n--- !u!')
            if end > 0: blk = blk[:end]
            if re_dm.search(blk):
                ms = re_sp.search(blk)
                if ms: tiled_guids.add(ms.group(1))

tex_by_guid = {}
for r, _, fs in os.walk(root):
    for fn in fs:
        if fn.endswith('.png.meta'):
            mp = os.path.join(r, fn)
            mg = re.search(r'^guid:\s*([0-9a-f]{32})', open(mp, encoding='utf-8', errors='ignore').read(), re.M)
            if mg:
                pp = mp[:-5]
                if os.path.exists(pp):
                    sz = png_size(pp)
                    if sz: tex_by_guid[mg.group(1)] = (pp, sz[0], sz[1])

# Contar cuántos sprites .asset usan cada textura para tocar SOLO sprites mono-textura (nunca spritesheets)
tex_ref_count = {}
candidate_sprites = []
for r, _, fs in os.walk(root):
    for fn in fs:
        if not fn.endswith('.asset.meta'): continue
        mp = os.path.join(r, fn)
        mg = re.search(r'^guid:\s*([0-9a-f]{32})', open(mp, encoding='utf-8', errors='ignore').read(), re.M)
        if not mg: continue
        ap = mp[:-5]
        if not os.path.exists(ap): continue
        head = open(ap, encoding='utf-8', errors='ignore').read(1200)
        if '\nSprite:\n' not in head: continue
        txt = open(ap, encoding='utf-8', errors='ignore').read()
        mt = re.search(r'texture: \{fileID: 2800000, guid: ([0-9a-f]{32})', txt)
        if mt:
            tg = mt.group(1)
            tex_ref_count[tg] = tex_ref_count.get(tg, 0) + 1
            if mg.group(1) in tiled_guids:
                candidate_sprites.append((ap, tg))

n_spr_fixed = 0
for ap, tg in candidate_sprites:
    if tex_ref_count.get(tg, 0) != 1:
        continue
    tinfo = tex_by_guid.get(tg)
    if not tinfo: continue
    _, tw, th = tinfo
    txt = open(ap, encoding='utf-8', errors='surrogateescape').read()
    mo = re.search(r'm_Offset: \{x: ([^,]+), y: ([^}]+)\}', txt)
    mr = re.search(r'm_Rect:\s+serializedVersion: 2\s+x: ([^\n]+)\s+y: ([^\n]+)\s+width: ([^\n]+)\s+height: ([^\n]+)', txt)
    mp2u = re.search(r'm_PixelsToUnits: ([^\n]+)', txt)
    muv = re.search(r'uvTransform: \{x: ([^,]+), y: ([^,]+), z: ([^,]+), w: ([^}]+)\}', txt)
    if not (mo and mr and mp2u and muv): continue
    ox, oy = float(mo.group(1)), float(mo.group(2))
    rx, ry, rw, rh = map(float, mr.groups())
    ppu = float(mp2u.group(1))
    ux, uy, uz, uw = map(float, muv.groups())
    if not ((abs(ox) > 1e-4 or abs(oy) > 1e-4) and (rw < tw - 0.5 or rh < th - 0.5)):
        continue
    px, py = uy / tw, uw / th
    if not (-0.01 <= px <= 1.01 and -0.01 <= py <= 1.01):
        continue
    px = max(0.0, min(1.0, px))
    py = max(0.0, min(1.0, py))
    xMin = -px * tw / ppu
    xMax = (1.0 - px) * tw / ppu
    yMin = -py * th / ppu
    yMax = (1.0 - py) * th / ppu
    verts = (
        struct.pack('<fff', xMin, yMax, 0.0) +
        struct.pack('<fff', xMax, yMax, 0.0) +
        struct.pack('<fff', xMin, yMin, 0.0) +
        struct.pack('<fff', xMax, yMin, 0.0) +
        (b'\x00' * 32)
    ).hex()
    ntxt = txt
    ntxt = re.sub(
        r'(  m_Rect:\n    serializedVersion: 2\n    x: )[^\n]+(\n    y: )[^\n]+(\n    width: )[^\n]+(\n    height: )[^\n]+',
        rf'\g<1>0\g<2>0\g<3>{tw}\g<4>{th}', ntxt, count=1
    )
    ntxt = re.sub(r'  m_Offset: \{x: [^,]+, y: [^}]+\}', '  m_Offset: {x: 0, y: 0}', ntxt, count=1)
    ntxt = re.sub(r'  m_Pivot: \{x: [^,]+, y: [^}]+\}', f'  m_Pivot: {{x: {fmt_num(px)}, y: {fmt_num(py)}}}', ntxt, count=1)
    ntxt = re.sub(r'(      indexCount: )\d+', r'\g<1>6', ntxt, count=1)
    ntxt = re.sub(r'(      vertexCount: )\d+', r'\g<1>4', ntxt, count=1)
    ntxt = re.sub(r'    m_IndexBuffer: [0-9a-fA-F]+', '    m_IndexBuffer: 000001000200020001000300', ntxt, count=1)
    ntxt = re.sub(r'(      m_VertexCount: )\d+', r'\g<1>4', ntxt, count=1)
    ntxt = re.sub(r'(      m_DataSize: )\d+', r'\g<1>80', ntxt, count=1)
    ntxt = re.sub(r'(      _typelessdata: )[0-9a-fA-F]+', rf'\g<1>{verts}', ntxt, count=1)
    ntxt = re.sub(
        r'(    textureRect:\n      serializedVersion: 2\n      x: )[^\n]+(\n      y: )[^\n]+(\n      width: )[^\n]+(\n      height: )[^\n]+',
        rf'\g<1>0\g<2>0\g<3>{tw}\g<4>{th}', ntxt, count=1
    )
    ntxt = re.sub(r'    textureRectOffset: \{x: [^,]+, y: [^}]+\}', '    textureRectOffset: {x: 0, y: 0}', ntxt, count=1)
    if ntxt != txt:
        open(ap, 'w', encoding='utf-8', errors='surrogateescape').write(ntxt)
        n_spr_fixed += 1
        print(f'[MU-SPRITE] Restaurado FullRect 1:1 -> {ap} ({tw}x{th}, pivot=({fmt_num(px)},{fmt_num(py)}))')
print(f'[MU-SPRITE] Total sprites Tiled/Sliced reparados: {n_spr_fixed}')

# 10b. Desbloquear DLC de la Comunidad / Armería (AppID 1869080) + habilitar renderizado in-game de Workshop local en Android
u = 'Assets/Scripts/Assembly-CSharp/Util.cs'
us = open(u, encoding='utf-8-sig').read()
if 'MU-DLC-ANDROID' not in us:
    old = '\tinternal static bool IsDlcInstalled(int DLCAppID)\n\t{'
    new = '\tinternal static bool IsDlcInstalled(int DLCAppID)\n\t{\n#if UNITY_ANDROID\n\t\t// MU-DLC-ANDROID: DLC incluido en los datos del juego\n\t\treturn true;\n#endif'
    assert old in us, 'No se encontro IsDlcInstalled en Util.cs'
    open(u, 'w', encoding='utf-8').write(us.replace(old, new, 1))
    print('[MU-DLC] Util.IsDlcInstalled -> true en Android')
else:
    print('[MU-DLC] Util.cs ya parcheado')

bs = 'Assets/Scripts/Assembly-CSharp/BlackSmithData.cs'
bss = open(bs, encoding='utf-8-sig').read()
if 'MU-DLC-ANDROID' not in bss:
    old = '''\t\tif (itemInfoResult.DLCAppId > 0)
\t\t{
\t\t\tif (!SteamManager.Initialized)
\t\t\t{
\t\t\t\tLog.Debug(string.Format("Hiding item {0}, Steam not initialized", itemInfoResult.id));
\t\t\t\treturn false;
\t\t\t}
\t\t\tif (!SteamApps.BIsDlcInstalled((AppId_t)(uint)itemInfoResult.DLCAppId))
\t\t\t{
\t\t\t\tLog.Debug(string.Format("Hiding item {0}, DLC not installed", itemInfoResult.id));
\t\t\t\treturn false;
\t\t\t}
\t\t}'''
    new = '#if !UNITY_ANDROID\n\t\t// MU-DLC-ANDROID\n' + old + '\n#endif'
    assert old in bss, 'No se encontro bloque DLCAppId en BlackSmithData.cs'
    open(bs, 'w', encoding='utf-8').write(bss.replace(old, new, 1))
    print('[MU-DLC] BlackSmithData.IsVisible -> DLC visible en Android')
else:
    print('[MU-DLC] BlackSmithData.cs ya parcheado')

iid = 'Assets/Scripts/Assembly-CSharp/ItemInfoData.cs'
iids = open(iid, encoding='utf-8-sig').read()
if 'MU-WS-ANDROID' not in iids:
    old = '''\tinternal bool HasWorkshopData()
\t{
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\treturn false;
\t\t}
\t\treturn workshopItemData != null;
\t}

\tinternal void SetWorkshopData(WorkshopItemData data)
\t{
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\tClearWorkshopData();
\t\t}
\t\telse
\t\t{
\t\t\tworkshopItemData = data;
\t\t}
\t}'''
    new = '''\tinternal bool HasWorkshopData()
\t{
#if !UNITY_ANDROID
\t\t// MU-WS-ANDROID: permitir skins Workshop locales en Android sin Steam
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\treturn false;
\t\t}
#endif
\t\treturn workshopItemData != null;
\t}

\tinternal void SetWorkshopData(WorkshopItemData data)
\t{
#if UNITY_ANDROID
\t\tworkshopItemData = data;
#else
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\tClearWorkshopData();
\t\t}
\t\telse
\t\t{
\t\t\tworkshopItemData = data;
\t\t}
#endif
\t}'''
    assert old in iids, 'No se encontro HasWorkshopData/SetWorkshopData en ItemInfoData.cs'
    open(iid, 'w', encoding='utf-8').write(iids.replace(old, new, 1))
    print('[MU-WORKSHOP] ItemInfoData: skins locales habilitadas in-game en Android')
else:
    print('[MU-WORKSHOP] ItemInfoData.cs ya parcheado')

sdb = 'Assets/Scripts/Assembly-CSharp/SkinDatabase.cs'
sdbs = open(sdb, encoding='utf-8-sig').read()
if 'MU-WS-ANDROID' not in sdbs:
    old = '''\tinternal WorkshopFalconData GetFalconData()
\t{
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\treturn null;
\t\t}
\t\treturn currentFalconData;
\t}'''
    new = '''\tinternal WorkshopFalconData GetFalconData()
\t{
#if !UNITY_ANDROID
\t\t// MU-WS-ANDROID
\t\tif (!GameSettingsSystem.IsUsingSteam)
\t\t{
\t\t\treturn null;
\t\t}
#endif
\t\treturn currentFalconData;
\t}'''
    assert old in sdbs, 'No se encontro GetFalconData en SkinDatabase.cs'
    open(sdb, 'w', encoding='utf-8').write(sdbs.replace(old, new, 1))
    print('[MU-WORKSHOP] SkinDatabase.GetFalconData habilitado en Android')
else:
    print('[MU-WORKSHOP] SkinDatabase.cs ya parcheado')

# 10c. JellyMultipleChoices.cs: helpers de navegación dinámica para menús nativos
jmc = 'Assets/Scripts/Assembly-CSharp/JellyMultipleChoices.cs'
jmcs = open(jmc, encoding='utf-8-sig').read()
if 'public void SetNavigation(' not in jmcs:
    old = '\tpublic void SetChoice(int index)\n\t{'
    new = (
        '\tpublic void SetNavigation(JellyWidget up, JellyWidget down)\n'
        '\t{\n'
        '\t\tnextUp = up;\n'
        '\t\tnextDown = down;\n'
        '\t}\n\n'
        '\tpublic void SetNextUp(JellyWidget up) { nextUp = up; }\n\n'
        '\tpublic void SetNextDown(JellyWidget down) { nextDown = down; }\n\n'
        '\tpublic JellyWidget GetNextDown() { return nextDown; }\n\n'
        '\tpublic void SetChoice(int index)\n\t{'
    )
    assert old in jmcs, 'No se encontro SetChoice(int) en JellyMultipleChoices.cs'
    open(jmc, 'w', encoding='utf-8').write(jmcs.replace(old, new, 1))
    print('[MU-EXTRAS] JellyMultipleChoices: añadidos helpers SetNavigation/SetNextDown/GetNextDown')
else:
    print('[MU-EXTRAS] JellyMultipleChoices helpers ya presentes')

# 10d. VideoMenuView.cs: integrar Filtro (fila VSync) y Colores (fila RazerChroma) nativos con vista previa en vivo
vmv = 'Assets/Scripts/Assembly-CSharp/VideoMenuView.cs'
vmvs = open(vmv, encoding='utf-8-sig').read()
if 'MU-PORT-VIDEO-EXTRAS' not in vmvs:
    old_f = '\tprivate int prevFps = 60;'
    new_f = (
        '\tprivate int prevFps = 60;\n\n'
        '\t// MU-PORT-VIDEO-EXTRAS: selectores nativos de Filtro (en fila VSync) y Colores (en fila RazerChroma)\n'
        '\tprivate JellyMultipleChoices filterChoices;\n'
        '\tprivate JellyMultipleChoices colorChoices;\n'
        '\tprivate int prevFilter;\n'
        '\tprivate int prevColor;\n'
        '\tprivate bool confirmedPortVideo;'
    )
    assert old_f in vmvs, 'No se encontro prevFps en VideoMenuView.cs'
    vmvs = vmvs.replace(old_f, new_f, 1)

    old_init = '''\tpublic override void Init(MenuController menuController, InputSystem inputSystem)
\t{
\t\tbase.Init(menuController, inputSystem);
\t\tgenericConfirmView = menuController.Find<GenericConfirmView>();
\t}'''
    new_init = '''\tprivate JellyMultipleChoices CreatePortChoiceInRow(JellyToggle oldToggle, string goName, Action<string, int> handler)
\t{
\t\tif (oldToggle == null || resolutionChoices == null) return null;
\t\tTransform row = oldToggle.transform.parent;
\t\tGameObject clone = UnityEngine.Object.Instantiate(resolutionChoices.gameObject, row);
\t\tclone.name = goName;
\t\tRectTransform srcRt = resolutionChoices.GetComponent<RectTransform>();
\t\tRectTransform dstRt = clone.GetComponent<RectTransform>();
\t\tif (srcRt != null && dstRt != null)
\t\t{
\t\t\tdstRt.anchorMin = srcRt.anchorMin;
\t\t\tdstRt.anchorMax = srcRt.anchorMax;
\t\t\tdstRt.pivot = srcRt.pivot;
\t\t\tdstRt.anchoredPosition = srcRt.anchoredPosition;
\t\t\tdstRt.sizeDelta = srcRt.sizeDelta;
\t\t\tdstRt.localScale = srcRt.localScale;
\t\t}
\t\tJellyMultipleChoices jmc = clone.GetComponent<JellyMultipleChoices>();
\t\tjmc.OnChoice = handler;
\t\tjmc.OnFinalize = null;
\t\toldToggle.gameObject.SetActive(false);
\t\treturn jmc;
\t}

\tprivate void OnFilterChoice(string choice, int index)
\t{
\t\tPortPrefs.FilterIndex = index;
\t}

\tprivate void OnColorChoice(string choice, int index)
\t{
\t\tPortPrefs.ColorIndex = index;
\t}

\tpublic override void Init(MenuController menuController, InputSystem inputSystem)
\t{
#if UNITY_ANDROID
\t\tif (filterChoices == null && vsyncToggle != null && resolutionChoices != null)
\t\t{
\t\t\tfilterChoices = CreatePortChoiceInRow(vsyncToggle, "FilterChoices", OnFilterChoice);
\t\t\tcolorChoices = CreatePortChoiceInRow(razerChromaToggle, "ColorChoices", OnColorChoice);
\t\t\tJellyButton applyBtn = null;
\t\t\tJellyButton cancelBtn = null;
\t\t\tJellyButton[] btns = GetComponentsInChildren<JellyButton>(true);
\t\t\tfor (int i = 0; i < btns.Length; i++)
\t\t\t{
\t\t\t\tif (btns[i].gameObject.name == "ApplyButton") applyBtn = btns[i];
\t\t\t\telse if (btns[i].gameObject.name == "CancelButton") cancelBtn = btns[i];
\t\t\t}
\t\t\tJellyWidget bottomTarget = (applyBtn != null) ? (JellyWidget)applyBtn : razerChromaToggle.nextDown;
\t\t\tif (filterChoices != null)
\t\t\t{
\t\t\t\tresolutionChoices.SetNextDown(filterChoices);
\t\t\t\tfilterChoices.SetNavigation(resolutionChoices, letterboxingToggle);
\t\t\t\tif (letterboxingToggle != null) letterboxingToggle.nextUp = filterChoices;
\t\t\t}
\t\t\tif (colorChoices != null)
\t\t\t{
\t\t\t\tif (cameraShakeToggle != null) cameraShakeToggle.nextDown = colorChoices;
\t\t\t\tcolorChoices.SetNavigation(cameraShakeToggle, bottomTarget);
\t\t\t\tif (applyBtn != null) applyBtn.nextUp = colorChoices;
\t\t\t\tif (cancelBtn != null) cancelBtn.nextUp = colorChoices;
\t\t\t}
\t\t}
#endif
\t\tbase.Init(menuController, inputSystem);
\t\tgenericConfirmView = menuController.Find<GenericConfirmView>();
\t}'''
    assert old_init in vmvs, 'No se encontro Init() en VideoMenuView.cs'
    vmvs = vmvs.replace(old_init, new_init, 1)

    old_show = '''\tpublic override void Show()
\t{
\t\tbase.Show();
\t\tInitSettings(Screen.fullScreen, Screen.width, Screen.height, QualitySettings.vSyncCount, CameraAdapter.IsLetterboxing, PlayerCamera.IsShakeEnabled, JellyChroma.isOptionsEnabled);
\t}'''
    new_show = '''\tpublic override void Show()
\t{
\t\tprevFilter = PortPrefs.FilterIndex;
\t\tprevColor = PortPrefs.ColorIndex;
\t\tconfirmedPortVideo = false;
\t\tbase.Show();
\t\tInitSettings(Screen.fullScreen, Screen.width, Screen.height, QualitySettings.vSyncCount, CameraAdapter.IsLetterboxing, PlayerCamera.IsShakeEnabled, JellyChroma.isOptionsEnabled);
\t}'''
    assert old_show in vmvs, 'No se encontro Show() en VideoMenuView.cs'
    vmvs = vmvs.replace(old_show, new_show, 1)

    old_loc = '\t\traazerChromaToggle.IsOn = isRazerChromaEnabled;'
    old_loc = '\t\trazerChromaToggle.IsOn = isRazerChromaEnabled;\n\t\tLocalize();'
    new_loc = (
        '\t\trazerChromaToggle.IsOn = isRazerChromaEnabled;\n'
        '#if UNITY_ANDROID\n'
        '\t\tif (filterChoices != null)\n'
        '\t\t{\n'
        '\t\t\tfilterChoices.SetChoices(PortLoc.GetFilterNames(), false);\n'
        '\t\t\tfilterChoices.SetChoice(PortPrefs.FilterIndex);\n'
        '\t\t}\n'
        '\t\tif (colorChoices != null)\n'
        '\t\t{\n'
        '\t\t\tcolorChoices.SetChoices(PortLoc.GetColorNames(), false);\n'
        '\t\t\tcolorChoices.SetChoice(PortPrefs.ColorIndex);\n'
        '\t\t}\n'
        '#endif\n'
        '\t\tLocalize();'
    )
    assert old_loc in vmvs, 'No se encontro razerChromaToggle.IsOn en VideoMenuView.cs'
    vmvs = vmvs.replace(old_loc, new_loc, 1)

    old_ok = '\t\t\tif (!JellyChroma.isOptionsEnabled)\n\t\t\t{\n\t\t\t\tJellyChroma.Clear();\n\t\t\t}\n\t\t\tRemove();'
    new_ok = '\t\t\tif (!JellyChroma.isOptionsEnabled)\n\t\t\t{\n\t\t\t\tJellyChroma.Clear();\n\t\t\t}\n\t\t\tconfirmedPortVideo = true;\n\t\t\tprevFilter = PortPrefs.FilterIndex;\n\t\t\tprevColor = PortPrefs.ColorIndex;\n\t\t\tRemove();'
    assert old_ok in vmvs, 'No se encontro Remove() en VideoConfirmHandler(true)'
    vmvs = vmvs.replace(old_ok, new_ok, 1)

    old_no = '\t\t\tCameraAdapter.IsLetterboxing = prevLetterboxing;'
    new_no = '\t\t\tCameraAdapter.IsLetterboxing = prevLetterboxing;\n#if UNITY_ANDROID\n\t\t\tPortPrefs.FilterIndex = prevFilter;\n\t\t\tPortPrefs.ColorIndex = prevColor;\n#endif'
    assert old_no in vmvs, 'No se encontro VideoConfirmHandler(false) en VideoMenuView.cs'
    vmvs = vmvs.replace(old_no, new_no, 1)

    old_cancel = '''\tpublic void CancelSettings()
\t{
\t\tRemove();
\t}'''
    new_cancel = '''\tpublic void CancelSettings()
\t{
#if UNITY_ANDROID
\t\tPortPrefs.FilterIndex = prevFilter;
\t\tPortPrefs.ColorIndex = prevColor;
#endif
\t\tRemove();
\t}

\tinternal override void Hide()
\t{
#if UNITY_ANDROID
\t\tif (!confirmedPortVideo)
\t\t{
\t\t\tPortPrefs.FilterIndex = prevFilter;
\t\t\tPortPrefs.ColorIndex = prevColor;
\t\t}
#endif
\t\tbase.Hide();
\t}'''
    assert old_cancel in vmvs, 'No se encontro CancelSettings() en VideoMenuView.cs'
    vmvs = vmvs.replace(old_cancel, new_cancel, 1)

    open(vmv, 'w', encoding='utf-8').write(vmvs)
    print('[MU-EXTRAS] VideoMenuView.cs: integrados Filtro (6) y Colores (6) con vista previa en vivo')
else:
    print('[MU-EXTRAS] VideoMenuView.cs extras ya presentes')

# 10e. GameplayMenuView.cs: mantener el menú original limpio (el juego ya incluye Modo Asistencia nativo)
gmv = 'Assets/Scripts/Assembly-CSharp/GameplayMenuView.cs'
gmvs = open(gmv, encoding='utf-8-sig').read()
if 'MU-PORT-CHEATS-MENU' in gmvs:
    orig_gmv = '''using System;
using System.Collections.Generic;
using UnityEngine;

public class GameplayMenuView : MenuView
{
\t[SerializeField]
\tprivate JellyToggle cameraLockToggle;

\t[SerializeField]
\tprivate JellyToggle autoEquipToggle;

\t[SerializeField]
\tprivate JellyToggle skipUltimateToggle;

\t[SerializeField]
\tprivate JellyToggle skipMapTransitionToggle;

\t[SerializeField]
\tprivate JellyToggle controllerRumble;

\t[SerializeField]
\tprivate JellyToggle performanceDisplay;

\t[SerializeField]
\tprivate JellyMultipleChoices crouchSensChoices;

\tprivate void Awake()
\t{
\t\tJellyMultipleChoices jellyMultipleChoices = crouchSensChoices;
\t\tjellyMultipleChoices.OnChoice = (Action<string, int>)Delegate.Combine(jellyMultipleChoices.OnChoice, new Action<string, int>(OnCrouchSensChoice));
\t}

\tprivate void OnCrouchSensChoice(string sens, int index)
\t{
\t\tInputSystem.CrouchSens = float.Parse(sens);
\t\tPlayerPrefs.SetFloat("CrouchSensKey", InputSystem.CrouchSens);
\t}

\tpublic override void Show()
\t{
\t\tif (settingsWidgets == null)
\t\t{
\t\t\tsettingsWidgets = new List<JellyWidget>
\t\t\t{
\t\t\t\tcameraLockToggle.InitSettings(SettingsKey.GameplayCameraLockKey, false),
\t\t\t\tautoEquipToggle.InitSettings(SettingsKey.GameplayAutoEquipKey, false),
\t\t\t\tskipUltimateToggle.InitSettings(SettingsKey.GameplaySkipUltimateKey, false),
\t\t\t\tskipMapTransitionToggle.InitSettings(SettingsKey.GameplaySkipMapTransitionKey, false),
\t\t\t\tcontrollerRumble.InitSettings(SettingsKey.GameplayControllerRumbleKey, true),
\t\t\t\tperformanceDisplay.InitSettings(SettingsKey.PerformanceOverlayKey, false)
\t\t\t};
\t\t}
\t\tCacheAllSettings();
\t\tbase.Show();
\t}

\tpublic void OnApply()
\t{
\t\tApplyAllSettings();
\t\tRemove();
\t}

\tpublic void OnCancel()
\t{
\t\tResetAllSettings();
\t\tRemove();
\t}
}
'''
    open(gmv, 'w', encoding='utf-8').write(orig_gmv)
    print('[MU-EXTRAS] GameplayMenuView.cs restaurado al original (sin trucos duplicados)')

# 10f. SaveSystem.cs, BackupButton.cs y BackupMenuView.cs: Exportar/Importar partida (.jly) vía SAF
ss = 'Assets/Scripts/Assembly-CSharp/SaveSystem.cs'
sss = open(ss, encoding='utf-8-sig').read()
if 'private static string SavePath' in sss:
    open(ss, 'w', encoding='utf-8').write(sss.replace('private static string SavePath', 'public static string SavePath', 1))
    print('[MU-SAF] SaveSystem.SavePath hecho public')

bb = 'Assets/Scripts/Assembly-CSharp/BackupButton.cs'
bbs = open(bb, encoding='utf-8-sig').read()
if 'internal void ShowCustom(' not in bbs:
    old = '\tinternal void Hide()\n\t{'
    new = (
        '\tinternal void ShowCustom(string tag, string label)\n'
        '\t{\n'
        '\t\tthis.path = tag;\n'
        '\t\tbuttonLabel.text = label;\n'
        '\t\tbase.gameObject.SetActive(true);\n'
        '\t}\n\n'
        '\tinternal void Hide()\n\t{'
    )
    assert old in bbs, 'No se encontro Hide() en BackupButton.cs'
    open(bb, 'w', encoding='utf-8').write(bbs.replace(old, new, 1))
    print('[MU-SAF] BackupButton.ShowCustom añadido')

bmv = 'Assets/Scripts/Assembly-CSharp/BackupMenuView.cs'
bmvs = open(bmv, encoding='utf-8-sig').read()
if 'MU-PORT-SAF-BACKUP' not in bmvs:
    new_bmv = '''using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

// MU-PORT-SAF-BACKUP: Exportar e Importar partida (.jly) vía Android SAF en el menú nativo de Copias de Seguridad
public class BackupMenuView : MenuView
{
\tprivate const string TAG_EXPORT = "__PORT_EXPORT__";
\tprivate const string TAG_IMPORT = "__PORT_IMPORT__";

\t[SerializeField]
\tprivate GameObject scrollMoreUp;

\t[SerializeField]
\tprivate GameObject scrollMoreDown;

\t[SerializeField]
\tprivate List<BackupButton> rows = new List<BackupButton>();

\tprivate string[] allBackupFiles;

\tprivate int scrollValue;

\tprivate Text headerText;

\tpublic override void Init(MenuController menuController, InputSystem inputSystem)
\t{
\t\tbase.Init(menuController, inputSystem);
\t\tTransform t = base.transform.Find("Panel/Please");
\t\tif (t != null) headerText = t.GetComponent<Text>();
\t\tfor (int i = 0; i < rows.Count; i++)
\t\t{
\t\t\trows[i].Menu = this;
\t\t}
\t\tRelinkActiveRows(rows.Count);
\t}

\tprivate void RelinkActiveRows(int activeCount)
\t{
\t\tif (activeCount <= 0) return;
\t\tint n = Mathf.Min(activeCount, rows.Count);
\t\tfor (int i = 0; i < n; i++)
\t\t{
\t\t\trows[i].nextDown = rows[(i + 1) % n];
\t\t\trows[i].nextUp = rows[(i - 1 + n) % n];
\t\t}
\t}

\tprivate void SetHeaderStatus(string msg)
\t{
\t\tif (headerText != null && !string.IsNullOrEmpty(msg))
\t\t{
\t\t\theaderText.text = msg;
\t\t}
\t}

\tpublic override void Show()
\t{
\t\tbase.Show();
\t\tif (headerText != null)
\t\t{
\t\t\tTextLocalizer tl = headerText.GetComponent<TextLocalizer>();
\t\t\tif (tl != null) tl.Localize();
\t\t}
\t\tallBackupFiles = SaveSystem.GetAllBackupFiles() ?? new string[0];
\t\tSetDataInRows();
\t}

\tprivate void SetDataInRows()
\t{
#if UNITY_ANDROID
\t\tint offset = 0;
\t\tif (rows.Count > 0)
\t\t{
\t\t\trows[0].ShowCustom(TAG_EXPORT, PortLoc.T("SAVE_EXPORT"));
\t\t\toffset = 1;
\t\t}
\t\tif (rows.Count > 1)
\t\t{
\t\t\trows[1].ShowCustom(TAG_IMPORT, PortLoc.T("SAVE_IMPORT"));
\t\t\toffset = 2;
\t\t}
\t\tint activeCount = offset;
\t\tfor (int i = offset; i < rows.Count; i++)
\t\t{
\t\t\tint bi = i - offset;
\t\t\tif (bi < allBackupFiles.Length)
\t\t\t{
\t\t\t\tint num = allBackupFiles.Length - 1 - bi;
\t\t\t\trows[i].Show(allBackupFiles[num]);
\t\t\t\tactiveCount++;
\t\t\t}
\t\t\telse
\t\t\t{
\t\t\t\trows[i].Hide();
\t\t\t}
\t\t}
\t\tRelinkActiveRows(activeCount);
#else
\t\tfor (int i = 0; i < rows.Count; i++)
\t\t{
\t\t\tif (i < allBackupFiles.Length)
\t\t\t{
\t\t\t\tint num = allBackupFiles.Length - 1 - i;
\t\t\t\trows[i].Show(allBackupFiles[num]);
\t\t\t}
\t\t\telse
\t\t\t{
\t\t\t\trows[i].Hide();
\t\t\t}
\t\t}
#endif
\t}

\tinternal void OnButtonClick(string path)
\t{
#if UNITY_ANDROID
\t\tif (path == TAG_EXPORT)
\t\t{
\t\t\tPortExtrasRunner.ExportSave(SetHeaderStatus);
\t\t\treturn;
\t\t}
\t\tif (path == TAG_IMPORT)
\t\t{
\t\t\tPortExtrasRunner.ImportSave(SetHeaderStatus);
\t\t\treturn;
\t\t}
#endif
\t\tSaveSystem.RestoreWithCurrentSave(path);
\t}
}
'''
    open(bmv, 'w', encoding='utf-8').write(new_bmv)
    print('[MU-SAF] BackupMenuView.cs: añadidos Exportar/Importar partida (.jly) + navegación cíclica segura')
else:
    print('[MU-SAF] BackupMenuView.cs ya parcheado')

# 10g. Limpiar antiguos trucos personalizados si estaban en caché (el juego ya trae Modo Asistencia nativo)
pl = 'Assets/Scripts/Assembly-CSharp/Player.cs'
pls = open(pl, encoding='utf-8-sig').read()
if 'MU-CHEAT-GOD' in pls:
    old_god = (
        '\n\t\t// MU-CHEAT-GOD\n'
        '\t\tif (PortPrefs.CheatGodMode)\n'
        '\t\t{\n'
        '\t\t\tif (GetCurrentHp() < GetMaxHp()) FullHeal();\n'
        '\t\t\treturn 0;\n'
        '\t\t}'
    )
    pls = pls.replace(old_god, '', 1)
    open(pl, 'w', encoding='utf-8').write(pls)
    print('[MU-CHEATS] Player.cs restaurado (sin MU-CHEAT-GOD)')

ic = 'Assets/Scripts/Assembly-CSharp/ItemController.cs'
ics = open(ic, encoding='utf-8-sig').read()
if 'MU-CHEAT-AMMO-V2' in ics:
    ics = (ics
        .replace('\n\t\t// MU-CHEAT-AMMO-V2\n\t\tif (PortPrefs.CheatInfiniteAmmo && owner == player && currentCooldown > 0.06f) { currentCooldown = 0.06f; }', '', 1)
        .replace('if (BulletReloadTime >= 1f || SaveSystem.CurrentSave.assistModeNoReload || (PortPrefs.CheatInfiniteAmmo && owner == player))', 'if (BulletReloadTime >= 1f || SaveSystem.CurrentSave.assistModeNoReload)', 1)
        .replace('if (!owner.IsUltimateReady() && !(PortPrefs.CheatInfiniteAmmo && owner == player))', 'if (!owner.IsUltimateReady())', 1)
        .replace('if (!(PortPrefs.CheatInfiniteAmmo && owner == player)) { owner.IncrementUltimate(-1000f); }', 'owner.IncrementUltimate(-1000f);', 1)
        .replace('if (WrappedItem.CalculateBulletClipCount() > 0 && !(PortPrefs.CheatInfiniteAmmo && owner == player))', 'if (WrappedItem.CalculateBulletClipCount() > 0)', 1)
        .replace('\t\tif (PortPrefs.CheatInfiniteAmmo && owner == player) return 0f;\n\t\treturn currentCooldown / CalculateCooldown();', '\t\treturn currentCooldown / CalculateCooldown();', 1)
        .replace('currentCooldown = (PortPrefs.CheatInfiniteAmmo && owner == player) ? Mathf.Min(CalculateCooldown(), 0.06f) : CalculateCooldown();', 'currentCooldown = CalculateCooldown();', 1)
    )
    open(ic, 'w', encoding='utf-8').write(ics)
    print('[MU-CHEATS] ItemController.cs restaurado (sin MU-CHEAT-AMMO-V2)')

invp = 'Assets/Scripts/Assembly-CSharp/Inventory.cs'
invs = open(invp, encoding='utf-8-sig').read()
if 'MU-GODMODE-POTION' in invs:
    invs = invs.replace(
        '\t\t// MU-GODMODE-POTION: permitir usar poción con vida llena si Vida infinita está activa (evita softlock en tutorial)\n\t\tif (player.IsSpecialInvincible || (itemWrapper.Data.hpRestoreValue > 0 && (!player.IsHpFull() || PortPrefs.CheatGodMode)))',
        '\t\tif (player.IsSpecialInvincible || (itemWrapper.Data.hpRestoreValue > 0 && !player.IsHpFull()))',
        1
    )
    open(invp, 'w', encoding='utf-8').write(invs)
    print('[MU-CHEATS] Inventory.cs restaurado')

tpip = 'Assets/Scripts/Assembly-CSharp/TutorialPotionInfoPanel.cs'
tpis = open(tpip, encoding='utf-8-sig').read()
if 'MU-GODMODE-TUTORIAL' in tpis:
    tpis = tpis.replace(
        '\t\t// MU-GODMODE-TUTORIAL: disparar tutorial de poción también con Vida infinita\n\t\tif (item != null && item.itemType == ItemType.Consumable && (!player.IsHpFull() || PortPrefs.CheatGodMode))',
        '\t\tif (item != null && item.itemType == ItemType.Consumable && !player.IsHpFull())',
        1
    )
    open(tpip, 'w', encoding='utf-8').write(tpis)
    print('[MU-CHEATS] TutorialPotionInfoPanel.cs restaurado')

# 10h. Android siempre en esquema mando (sin iconos PC Space/Esc en modo táctil)
isp2 = 'Assets/Scripts/Assembly-CSharp/InputSystem.cs'
is2s = open(isp2, encoding='utf-8-sig').read()
if 'MU-ANDROID-FORCE-GAMEPAD' not in is2s:
    old_uis = '\t\tpreviousController = lastActiveController;\n\t\tCursor.visible = !IsControllerUseDetected;'
    new_uis = (
        '#if UNITY_ANDROID\n'
        '\t\t// MU-ANDROID-FORCE-GAMEPAD: en Android (mando físico o táctil Xbox) nunca mostrar iconos de teclado PC (Space/Esc)\n'
        '\t\tif (!IsControllerUseDetected)\n'
        '\t\t{\n'
        '\t\t\tIsControllerUseDetected = true;\n'
        '\t\t\traiseInputSchemeChange(this);\n'
        '\t\t}\n'
        '#endif\n'
        '\t\tpreviousController = lastActiveController;\n'
        '\t\tCursor.visible = !IsControllerUseDetected;'
    )
    assert old_uis in is2s, 'No se encontro final de UpdateInputScheme en InputSystem.cs'
    open(isp2, 'w', encoding='utf-8').write(is2s.replace(old_uis, new_uis, 1))
    print('[MU-INPUT] InputSystem.UpdateInputScheme: forzado esquema mando en Android (sin iconos PC)')
else:
    print('[MU-INPUT] InputSystem.cs MU-ANDROID-FORCE-GAMEPAD ya aplicado')

gdb2 = 'Assets/Scripts/Assembly-CSharp/GlyphDatabase.cs'
gd2s = open(gdb2, encoding='utf-8-sig').read()
if 'MU-GLYPH-TOUCH-FALLBACK' not in gd2s:
    old_gg = '\t\tController lastActiveController = RewiredPlayer.controllers.GetLastActiveController();'
    new_gg = (
        '#if UNITY_ANDROID\n'
        '\t\t// MU-GLYPH-TOUCH-FALLBACK: sin mando físico (modo táctil), devolver siempre glifos Xbox y nunca teclado PC (Space/Esc)\n'
        '\t\tif (RewiredPlayer.controllers.Joysticks.Count <= 0)\n'
        '\t\t{\n'
        '\t\t\tInit();\n'
        '\t\t\tGlyphData touchGlyph = new GlyphData();\n'
        '\t\t\ttouchGlyph.isKeyboard = false;\n'
        '\t\t\ttouchGlyph.isDisplayingText = false;\n'
        '\t\t\tif (joystickFallbackDictionary.ContainsKey(inputName))\n'
        '\t\t\t\ttouchGlyph.sprite = joystickFallbackDictionary[inputName];\n'
        '\t\t\telse if (joystickFallbackDictionary.ContainsKey(text))\n'
        '\t\t\t\ttouchGlyph.sprite = joystickFallbackDictionary[text];\n'
        '\t\t\tif (touchGlyph.sprite != null) return touchGlyph;\n'
        '\t\t}\n'
        '#endif\n'
        '\t\tController lastActiveController = RewiredPlayer.controllers.GetLastActiveController();'
    )
    assert old_gg in gd2s, 'No se encontro GetLastActiveController en GlyphDatabase.cs'
    open(gdb2, 'w', encoding='utf-8').write(gd2s.replace(old_gg, new_gg, 1))
    print('[MU-GLYPH] GlyphDatabase.GetGlyph: glifos Xbox en modo táctil Android (sin fallback teclado PC)')
else:
    print('[MU-GLYPH] GlyphDatabase.cs MU-GLYPH-TOUCH-FALLBACK ya aplicado')
EOF

echo "parches aplicados correctamente"
