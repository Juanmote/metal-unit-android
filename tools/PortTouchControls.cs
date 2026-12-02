using System;
using System.Collections.Generic;
using Rewired;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.SceneManagement;

/// <summary>
/// Controles táctiles nativos con plantilla sci-fi (cruceta + botones A/B/X/Y/L1/L2/R1/R2/START)
/// mapeados 1:1 al esquema oficial Xbox de Metal Unit:
///   A=Saltar/Confirmar(0,13), B=Interactuar/Cancelar(8,12), X=Disparo(3), Y=Espada/Ayuda(4,21),
///   L1=Sub-arma/TabIzq(5,22), L2=Poción(18), R1=Definitiva/TabDer(6,23), R2=Dash(7), START=Pausa/Saltar(11)
/// + activación al tocar pantalla y desactivación inmediata al detectar control físico
/// + transparencia en reposo y dibujado completo al pulsar (y por dirección en la cruceta)
/// + visibles y activos también en diálogos, cinemáticas y popups de tutorial
/// + clic táctil directo en menús + editor visual.
/// </summary>
public class PortTouchControls : MonoBehaviour
{
    public static PortTouchControls Instance { get; private set; }

    public static Vector2 MoveVector { get; private set; }
    public static Vector2 GamepadMoveVector { get; private set; }
    public static bool IsEditorOpen { get; private set; }
    public static bool AnyGamepadActivityThisFrame { get; private set; }

    // Visibilidad: 0 = Auto (activar al tocar / desactivar con mando), 1 = Siempre, 2 = Desactivado
    private const string PrefMode = "MU_TouchMode";
    private const string PrefLayoutPrefix = "MU_TouchV2_";

    // Transparencia en reposo (0..1) y al pulsar (1.0 = completo)
    private const float IdleAlpha = 0.26f;
    private const float ActiveAlpha = 1.0f;

    private static readonly Dictionary<int, bool> _held = new Dictionary<int, bool>();
    private static readonly Dictionary<int, bool> _down = new Dictionary<int, bool>();
    private static readonly Dictionary<int, bool> _up = new Dictionary<int, bool>();

    private static readonly Dictionary<int, bool> _gpHeld = new Dictionary<int, bool>();
    private static readonly Dictionary<int, bool> _gpDown = new Dictionary<int, bool>();
    private static readonly Dictionary<int, bool> _gpUp = new Dictionary<int, bool>();

    private static readonly Dictionary<int, bool> _gpNegHeld = new Dictionary<int, bool>();
    private static readonly Dictionary<int, bool> _gpNegDown = new Dictionary<int, bool>();

    private static readonly int[] AllActions = { 0, 3, 4, 5, 6, 7, 8, 11, 12, 13, 15, 16, 18, 21, 22, 23 };

    // Auto-repetición para navegación de menús (ejes UI 15=horizontal_ui, 16=vertical_ui)
    private float _navRepeatTimerX;
    private float _navRepeatTimerY;
    private int _prevNavDirX;
    private int _prevNavDirY;
    private const float NavInitialDelay = 0.35f;
    private const float NavRepeatInterval = 0.14f;

    // Seguimiento de tap en menús (para disparar IPointerClickHandler directamente sin depender de Rewired)
    private int _menuTapFingerId = -1;
    private Vector2 _menuTapStartPos;
    private readonly List<RaycastResult> _raycastResults = new List<RaycastResult>();

    // Baseline de ejes Rewired por joystick para evitar falsos positivos de gatillos en reposo (-1.0)
    private static readonly Dictionary<int, float[]> _lastJoyAxes = new Dictionary<int, float[]>();

    private class ControlDef
    {
        public string Id;
        public string Label;
        public string TexName;
        public int ActionId;     // -1 para cruceta
        public int AltActionId;  // Acción secundaria (p. ej. A=0+13, B=8+12, Y=4+21, L1=5+22, R1=6+23)
        public float DefX, DefY, DefSize;
        public float X, Y, Size;
        public bool IsDpad;
    }

    private readonly List<ControlDef> _controls = new List<ControlDef>();
    private int _mode;
    private bool _touchActive; // Empieza en false: solo se activa al tocar la pantalla

    // Estado de la cruceta (D-pad)
    private int _dpadFingerId = -1;
    private bool _dpadUp;
    private bool _dpadDown;
    private bool _dpadLeft;
    private bool _dpadRight;

    // Editor visual
    private int _selectedIdx = -1;
    private int _dragFingerId = -1;
    private readonly Dictionary<string, Vector3> _backupLayout = new Dictionary<string, Vector3>();
    private EventSystem _disabledEventSystem;

    // Texturas de la plantilla (Resources/PortTouchUI/) y fallback
    private static readonly Dictionary<string, Texture2D> _textures = new Dictionary<string, Texture2D>();
    private static Texture2D _dpadBaseTex;
    private static Texture2D _dpadUpTex;
    private static Texture2D _dpadDownTex;
    private static Texture2D _dpadLeftTex;
    private static Texture2D _dpadRightTex;
    private static Texture2D _solidTex;
    private static Texture2D _circleTex;
    private static GUIStyle _labelStyle;
    private static GUIStyle _smallLabelStyle;
    private static bool _texturesLoaded;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    private static void Bootstrap()
    {
        VideoMenuView.InitSettingsFromPrefs();
        if (Instance != null) return;
        GameObject go = new GameObject("PortTouchControls");
        DontDestroyOnLoad(go);
        go.AddComponent<PortTouchControls>();
    }

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }
        Instance = this;
        DontDestroyOnLoad(gameObject);

        foreach (int a in AllActions)
        {
            _held[a] = _down[a] = _up[a] = false;
            _gpHeld[a] = _gpDown[a] = _gpUp[a] = false;
            _gpNegHeld[a] = _gpNegDown[a] = false;
        }

        InitDefaultControls();
        LoadPrefs();

        // Siempre empieza desactivado hasta que el usuario toque la pantalla
        _touchActive = false;
        Input.simulateMouseWithTouches = false;

        SceneManager.sceneLoaded += OnSceneLoaded;
        VideoMenuView.ApplyAndroidFps();
        BypassSceneAudioMixers();
    }

    private void OnDestroy()
    {
        SceneManager.sceneLoaded -= OnSceneLoaded;
    }

    private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        VideoMenuView.ApplyAndroidFps();
        BypassSceneAudioMixers();
    }

    /// <summary>
    /// En Android, el AudioMixer reconstruido por AssetRipper puede silenciar la salida DSP.
    /// Desconectamos outputAudioMixerGroup en todos los AudioSource de la escena para salida directa.
    /// </summary>
    private static void BypassSceneAudioMixers()
    {
        AudioListener.volume = OptionsData.MasterVolume;
        AudioSource[] sources = FindObjectsOfType<AudioSource>(true);
        for (int i = 0; i < sources.Length; i++)
        {
            if (sources[i] != null && sources[i].outputAudioMixerGroup != null)
            {
                sources[i].outputAudioMixerGroup = null;
            }
        }
    }

    private static float _lastVibrateTime = -10f;
#if UNITY_ANDROID && !UNITY_EDITOR
    private static AndroidJavaObject _androidVibrator;
    private static int _androidSdkInt = -1;
#endif

    /// <summary>
    /// Vibración nativa en Android (motor interno de consola/móvil + vibrador de mando externo si existe).
    /// </summary>
    public static void TriggerAndroidVibration(long milliseconds, int amplitude)
    {
        if (milliseconds <= 0 || amplitude <= 0) return;
        float now = Time.unscaledTime;
        if (now - _lastVibrateTime < 0.035f) return;
        _lastVibrateTime = now;
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            if (_androidSdkInt < 0)
            {
                using (AndroidJavaClass ver = new AndroidJavaClass("android.os.Build$VERSION"))
                {
                    _androidSdkInt = ver.GetStatic<int>("SDK_INT");
                }
            }
            if (_androidVibrator == null)
            {
                using (AndroidJavaClass unityPlayer = new AndroidJavaClass("com.unity3d.player.UnityPlayer"))
                using (AndroidJavaObject activity = unityPlayer.GetStatic<AndroidJavaObject>("currentActivity"))
                {
                    if (activity != null)
                    {
                        _androidVibrator = activity.Call<AndroidJavaObject>("getSystemService", "vibrator");
                    }
                }
            }
            AndroidJavaObject effect = null;
            if (_androidSdkInt >= 26)
            {
                using (AndroidJavaClass veClass = new AndroidJavaClass("android.os.VibrationEffect"))
                {
                    effect = veClass.CallStatic<AndroidJavaObject>("createOneShot", milliseconds, Mathf.Clamp(amplitude, 1, 255));
                }
            }

            bool vibratedExternal = false;
            try
            {
                using (AndroidJavaClass inputDevClass = new AndroidJavaClass("android.view.InputDevice"))
                {
                    int[] ids = inputDevClass.CallStatic<int[]>("getDeviceIds");
                    if (ids != null)
                    {
                        for (int i = 0; i < ids.Length; i++)
                        {
                            using (AndroidJavaObject dev = inputDevClass.CallStatic<AndroidJavaObject>("getDevice", ids[i]))
                            {
                                if (dev == null) continue;
                                int sources = dev.Call<int>("getSources");
                                // SOURCE_GAMEPAD (0x401) | SOURCE_JOYSTICK (0x1000010)
                                if ((sources & 0x00000401) == 0 && (sources & 0x01000010) == 0) continue;
                                using (AndroidJavaObject devVib = dev.Call<AndroidJavaObject>("getVibrator"))
                                {
                                    if (devVib != null && devVib.Call<bool>("hasVibrator"))
                                    {
                                        if (effect != null) devVib.Call("vibrate", effect);
                                        else devVib.Call("vibrate", milliseconds);
                                        vibratedExternal = true;
                                    }
                                }
                            }
                        }
                    }
                }
            }
            catch { }

            if (!vibratedExternal && _androidVibrator != null && _androidVibrator.Call<bool>("hasVibrator"))
            {
                if (effect != null) _androidVibrator.Call("vibrate", effect);
                else _androidVibrator.Call("vibrate", milliseconds);
            }

            if (effect != null) effect.Dispose();
        }
        catch
        {
            // También asegura que Unity incluya android.permission.VIBRATE en AndroidManifest.xml
            Handheld.Vibrate();
        }
#endif
    }

    private void InitDefaultControls()
    {
        _controls.Clear();
        // Mapeo 1:1 oficial Xbox de Metal Unit (Title.unity Rewired GamepadTemplate):
        // Izquierda: Cruceta + L1 (Sub-arma / Tab Izq) + L2 (Poción)
        _controls.Add(new ControlDef { Id = "DPAD",  Label = "",      TexName = "dpad_base",  ActionId = -1, AltActionId = -1, DefX = 0.135f, DefY = 0.72f, DefSize = 0.35f, IsDpad = true });
        _controls.Add(new ControlDef { Id = "L1",    Label = "L1",    TexName = "btn_l1",     ActionId = 5,  AltActionId = 22, DefX = 0.085f, DefY = 0.14f, DefSize = 0.085f });
        _controls.Add(new ControlDef { Id = "L2",    Label = "L2",    TexName = "btn_l2",     ActionId = 18, AltActionId = -1, DefX = 0.085f, DefY = 0.27f, DefSize = 0.105f });

        // Centro superior: START (Pausa / Saltar diálogo o cinemática)
        _controls.Add(new ControlDef { Id = "START", Label = "START", TexName = "btn_start",  ActionId = 11, AltActionId = -1, DefX = 0.50f,  DefY = 0.08f, DefSize = 0.085f });

        // Derecha superior: R1 (Definitiva / Tab Der) + R2 (Dash / Impulso)
        _controls.Add(new ControlDef { Id = "R1",    Label = "R1",    TexName = "btn_r1",     ActionId = 6,  AltActionId = 23, DefX = 0.915f, DefY = 0.14f, DefSize = 0.085f });
        _controls.Add(new ControlDef { Id = "R2",    Label = "R2",    TexName = "btn_r2",     ActionId = 7,  AltActionId = -1, DefX = 0.915f, DefY = 0.27f, DefSize = 0.105f });

        // Derecha inferior: diamante Xbox oficial (Y arriba=Espada/Ayuda, X izq=Disparo, B der=Interactuar/Cancelar, A abajo=Saltar/Confirmar)
        _controls.Add(new ControlDef { Id = "BTN_Y", Label = "Y",     TexName = "btn_y",      ActionId = 4,  AltActionId = 21, DefX = 0.855f, DefY = 0.53f,  DefSize = 0.145f });
        _controls.Add(new ControlDef { Id = "BTN_X", Label = "X",     TexName = "btn_x",      ActionId = 3,  AltActionId = -1, DefX = 0.775f, DefY = 0.675f, DefSize = 0.145f });
        _controls.Add(new ControlDef { Id = "BTN_B", Label = "B",     TexName = "btn_b",      ActionId = 8,  AltActionId = 12, DefX = 0.935f, DefY = 0.675f, DefSize = 0.145f });
        _controls.Add(new ControlDef { Id = "BTN_A", Label = "A",     TexName = "btn_a",      ActionId = 0,  AltActionId = 13, DefX = 0.855f, DefY = 0.82f,  DefSize = 0.145f });

        foreach (var c in _controls)
        {
            c.X = c.DefX;
            c.Y = c.DefY;
            c.Size = c.DefSize;
        }
    }

    private void LoadPrefs()
    {
        _mode = PlayerPrefs.GetInt(PrefMode, 0);
        foreach (var c in _controls)
        {
            c.X = PlayerPrefs.GetFloat(PrefLayoutPrefix + c.Id + "_X", c.DefX);
            c.Y = PlayerPrefs.GetFloat(PrefLayoutPrefix + c.Id + "_Y", c.DefY);
            c.Size = PlayerPrefs.GetFloat(PrefLayoutPrefix + c.Id + "_S", c.DefSize);
        }
    }

    private void SavePrefs()
    {
        PlayerPrefs.SetInt(PrefMode, _mode);
        foreach (var c in _controls)
        {
            PlayerPrefs.SetFloat(PrefLayoutPrefix + c.Id + "_X", c.X);
            PlayerPrefs.SetFloat(PrefLayoutPrefix + c.Id + "_Y", c.Y);
            PlayerPrefs.SetFloat(PrefLayoutPrefix + c.Id + "_S", c.Size);
        }
        PlayerPrefs.Save();
    }

    public static bool GetButtonDown(int actionId)
    {
        bool a = _down.TryGetValue(actionId, out bool v1) && v1;
        bool b = _gpDown.TryGetValue(actionId, out bool v2) && v2;
        return a || b;
    }

    public static bool GetButtonHeld(int actionId)
    {
        bool a = _held.TryGetValue(actionId, out bool v1) && v1;
        bool b = _gpHeld.TryGetValue(actionId, out bool v2) && v2;
        return a || b;
    }

    public static bool GetButtonUp(int actionId)
    {
        bool a = _up.TryGetValue(actionId, out bool v1) && v1;
        bool b = _gpUp.TryGetValue(actionId, out bool v2) && v2;
        return a || b;
    }

    public static bool GetButtonDownNegative(int actionId)
    {
        return _gpNegDown.TryGetValue(actionId, out bool v) && v;
    }

    public static bool GetButtonHeldNegative(int actionId)
    {
        return _gpNegHeld.TryGetValue(actionId, out bool v) && v;
    }

    /// <summary>
    /// Devuelve true SOLO en pantallas de menú reales (Título, Pausa, Opciones, Inventario, Tienda,
    /// elecciones de diálogo). Devuelve false durante gameplay, diálogos de texto, cinemáticas,
    /// pausa de curación del tutorial y popups ItemTutorialView para que los controles táctiles
    /// sigan visibles y permitan avanzar sin quedar atrapado.
    /// </summary>
    private bool IsFullScreenMenuOpen()
    {
        string sc = SceneManager.GetActiveScene().name;
        if (sc == "Title" || sc == "Continue") return true;

        GameMenuController gmc = D.TryGet<GameMenuController>();
        if (gmc != null && gmc.activeViews != null && gmc.activeViews.Count > 0)
        {
            MenuView top = gmc.activeViews[gmc.activeViews.Count - 1];
            // ItemTutorialView se cierra pulsando A/X/Y: mantener táctil activo
            if (top is ItemTutorialView) return false;
            return true;
        }

        return false;
    }

    private bool ShouldShowTouchHUD()
    {
        if (IsEditorOpen) return true;
        if (IsFullScreenMenuOpen()) return false;
        if (_mode == 2) return false;
        if (_mode == 1) return true;
        return _touchActive;
    }

    private bool ShouldShowMenuEditButton()
    {
        if (IsEditorOpen || !IsFullScreenMenuOpen()) return false;
        if (_mode == 2) return false;
        if (_mode == 1) return true;
        return _touchActive;
    }

    private void Update()
    {
        Input.simulateMouseWithTouches = false;
        AudioListener.volume = OptionsData.MasterVolume;

        // 1. Detectar actividad real del mando físico (Rewired o fallback nativo Android) + navegación de menús
        UpdateNativeAndroidGamepad();

        // 2. Editor visual abierto
        if (IsEditorOpen)
        {
            ClearTouchStates();
            UpdateEditorTouches();
            return;
        }

        // 3. Activación al tocar pantalla / desactivación inmediata al detectar control físico
        if (AnyGamepadActivityThisFrame)
        {
            if (_mode == 0) _touchActive = false;
        }
        else if (Input.touchCount > 0 && _mode == 0)
        {
            _touchActive = true;
        }

        // 4. En menús reales: botón TÁCTIL (si táctil activo) y clic táctil directo sobre JellyWidget/UI
        if (IsFullScreenMenuOpen())
        {
            ClearTouchStates();
            ProcessDirectMenuTouches();
            return;
        }

        // 5. En gameplay, diálogos, cinemáticas y tutoriales: leer controles táctiles si están activos
        if (!ShouldShowTouchHUD())
        {
            ClearTouchStates();
            return;
        }

        UpdateGameplayTouches();
    }

    /// <summary>
    /// Dispara IPointerClickHandler directamente sobre la UI al tocar la pantalla en menús,
    /// sin depender de RewiredStandaloneInputModule ni de simulateMouseWithTouches.
    /// </summary>
    private void ProcessDirectMenuTouches()
    {
        if (Input.touchCount == 0)
        {
            _menuTapFingerId = -1;
            return;
        }

        bool showEdit = ShouldShowMenuEditButton();
        Rect editBtn = GetMenuEditButtonRect();

        for (int i = 0; i < Input.touchCount; i++)
        {
            Touch t = Input.GetTouch(i);
            Vector2 guiPos = new Vector2(t.position.x, Screen.height - t.position.y);

            if (t.phase == TouchPhase.Began)
            {
                if (showEdit && editBtn.Contains(guiPos))
                {
                    OpenEditor();
                    _menuTapFingerId = -1;
                    return;
                }
                if (_menuTapFingerId < 0)
                {
                    _menuTapFingerId = t.fingerId;
                    _menuTapStartPos = t.position;
                }
            }
            else if (t.fingerId == _menuTapFingerId && t.phase == TouchPhase.Ended)
            {
                _menuTapFingerId = -1;
                if (Vector2.Distance(t.position, _menuTapStartPos) <= Screen.height * 0.08f)
                {
                    DispatchUiClickAt(t.position);
                }
            }
            else if (t.fingerId == _menuTapFingerId && t.phase == TouchPhase.Canceled)
            {
                _menuTapFingerId = -1;
            }
        }
    }

    private void DispatchUiClickAt(Vector2 screenPos)
    {
        EventSystem es = EventSystem.current;
        if (es == null) return;

        PointerEventData ped = new PointerEventData(es)
        {
            position = screenPos,
            button = PointerEventData.InputButton.Left,
            clickCount = 1
        };

        _raycastResults.Clear();
        es.RaycastAll(ped, _raycastResults);

        for (int i = 0; i < _raycastResults.Count; i++)
        {
            GameObject go = _raycastResults[i].gameObject;
            if (go == null) continue;

            // Primero buscar JellyWidget en la jerarquía
            JellyWidget jw = go.GetComponentInParent<JellyWidget>();
            if (jw != null && jw.gameObject.activeInHierarchy && !jw.IsFunctionallyDisabled)
            {
                jw.OnPointerClick(ped);
                return;
            }

            // Si no es JellyWidget, intentar cualquier IPointerClickHandler estándar de Unity UI
            GameObject handler = ExecuteEvents.GetEventHandler<IPointerClickHandler>(go);
            if (handler != null)
            {
                ExecuteEvents.Execute(handler, ped, ExecuteEvents.pointerClickHandler);
                return;
            }
        }
    }

    private void ClearTouchStates()
    {
        MoveVector = Vector2.zero;
        _dpadFingerId = -1;
        _dpadUp = _dpadDown = _dpadLeft = _dpadRight = false;
        foreach (int a in AllActions)
        {
            _up[a] = _held[a];
            _down[a] = false;
            _held[a] = false;
        }
    }

    private static float SafeAxis(string name)
    {
        try { return Input.GetAxisRaw(name); }
        catch { return 0f; }
    }

    /// <summary>
    /// Detecta actividad real de un mando físico en Rewired sin dispararse con gatillos en reposo (-1.0f).
    /// </summary>
    private static bool DetectRewiredGamepadActivity()
    {
        if (!ReInput.isReady || ReInput.controllers == null) return false;
        IList<Joystick> joys = ReInput.controllers.Joysticks;
        if (joys == null || joys.Count == 0) return false;

        bool active = false;
        for (int i = 0; i < joys.Count; i++)
        {
            Joystick j = joys[i];
            if (j == null) continue;
            if (j.GetAnyButton()) active = true;

            int axisCount = j.axisCount;
            if (!_lastJoyAxes.TryGetValue(j.id, out float[] prev) || prev.Length != axisCount)
            {
                prev = new float[axisCount];
                for (int a = 0; a < axisCount; a++) prev[a] = j.GetAxis(a);
                _lastJoyAxes[j.id] = prev;
                continue;
            }

            for (int a = 0; a < axisCount; a++)
            {
                float cur = j.GetAxis(a);
                if (Mathf.Abs(cur - prev[a]) > 0.18f)
                {
                    active = true;
                }
                prev[a] = cur;
            }
        }
        return active;
    }

    private void UpdateNativeAndroidGamepad()
    {
        AnyGamepadActivityThisFrame = false;

        // Si Rewired ya gestiona un mando físico, delegar 100% en Rewired para evitar
        // doble disparo / cursor ultrarrápido en menús, pero detectar su actividad real para ocultar táctil.
        bool rewiredHasGamepad = ReInput.isReady && ReInput.controllers != null && ReInput.controllers.joystickCount > 0;
        if (rewiredHasGamepad)
        {
            if (DetectRewiredGamepadActivity())
            {
                AnyGamepadActivityThisFrame = true;
            }

            GamepadMoveVector = Vector2.zero;
            _prevNavDirX = 0;
            _prevNavDirY = 0;
            foreach (int a in AllActions)
            {
                if (a == 12) continue;
                _gpDown[a] = false;
                _gpHeld[a] = false;
                _gpUp[a] = false;
                _gpNegDown[a] = false;
                _gpNegHeld[a] = false;
            }
            SetGamepadAction(12, Input.GetKey(KeyCode.Escape));
            return;
        }

        // Fallback solo cuando Rewired no detecta ningún mando:
        // Stick izquierdo (1/2) + D-pad HAT (7/8); evitar ejes 5/6 (R-stick/gatillos en Android)
        float lx = SafeAxis("Joy1Axis1");
        float ly = -SafeAxis("Joy1Axis2");
        float dx = SafeAxis("Joy1Axis7");
        float dy = -SafeAxis("Joy1Axis8");

        float mx = Mathf.Abs(dx) > 0.5f ? dx : (Mathf.Abs(lx) > 0.5f ? lx : 0f);
        float my = Mathf.Abs(dy) > 0.5f ? dy : (Mathf.Abs(ly) > 0.5f ? ly : 0f);

        // D-pad como teclas de flecha (algunos mandos Android mapean D-pad a Up/Down/Left/Right)
        if (Mathf.Abs(mx) < 0.1f)
        {
            if (Input.GetKey(KeyCode.LeftArrow) || Input.GetKey(KeyCode.A)) mx = -1f;
            else if (Input.GetKey(KeyCode.RightArrow) || Input.GetKey(KeyCode.D)) mx = 1f;
        }
        if (Mathf.Abs(my) < 0.1f)
        {
            if (Input.GetKey(KeyCode.UpArrow) || Input.GetKey(KeyCode.W)) my = 1f;
            else if (Input.GetKey(KeyCode.DownArrow) || Input.GetKey(KeyCode.S)) my = -1f;
        }

        GamepadMoveVector = new Vector2(Mathf.Clamp(mx, -1f, 1f), Mathf.Clamp(my, -1f, 1f));
        if (GamepadMoveVector.sqrMagnitude > 0.04f) AnyGamepadActivityThisFrame = true;

        // Navegación discreta de menús (ID 15 = horizontal_ui, ID 16 = vertical_ui) con auto-repetición
        int dirX = mx > 0.55f ? 1 : (mx < -0.55f ? -1 : 0);
        int dirY = my > 0.55f ? 1 : (my < -0.55f ? -1 : 0);

        bool pulseRight = false, pulseLeft = false;
        if (dirX != 0)
        {
            if (dirX != _prevNavDirX)
            {
                _navRepeatTimerX = NavInitialDelay;
                pulseRight = dirX > 0;
                pulseLeft = dirX < 0;
            }
            else
            {
                _navRepeatTimerX -= Time.unscaledDeltaTime;
                if (_navRepeatTimerX <= 0f)
                {
                    _navRepeatTimerX = NavRepeatInterval;
                    pulseRight = dirX > 0;
                    pulseLeft = dirX < 0;
                }
            }
        }
        _prevNavDirX = dirX;

        bool pulseUp = false, pulseDown = false;
        if (dirY != 0)
        {
            if (dirY != _prevNavDirY)
            {
                _navRepeatTimerY = NavInitialDelay;
                pulseUp = dirY > 0;
                pulseDown = dirY < 0;
            }
            else
            {
                _navRepeatTimerY -= Time.unscaledDeltaTime;
                if (_navRepeatTimerY <= 0f)
                {
                    _navRepeatTimerY = NavRepeatInterval;
                    pulseUp = dirY > 0;
                    pulseDown = dirY < 0;
                }
            }
        }
        _prevNavDirY = dirY;

        _gpDown[15] = pulseRight;
        _gpHeld[15] = dirX > 0;
        _gpUp[15] = false;
        _gpNegDown[15] = pulseLeft;
        _gpNegHeld[15] = dirX < 0;

        _gpDown[16] = pulseUp;
        _gpHeld[16] = dirY > 0;
        _gpUp[16] = false;
        _gpNegDown[16] = pulseDown;
        _gpNegHeld[16] = dirY < 0;

        // Gatillos analógicos Android
        bool l2 = SafeAxis("Joy1Axis12") > 0.5f || SafeAxis("Joy1Axis10") > 0.5f;
        bool r2 = SafeAxis("Joy1Axis13") > 0.5f || SafeAxis("Joy1Axis11") > 0.5f;

        // Botones estándar Android HID (mapeo oficial Xbox de Metal Unit)
        bool bA = Input.GetKey(KeyCode.JoystickButton0) || Input.GetKey(KeyCode.Return) || Input.GetKey(KeyCode.Space);
        bool bB = Input.GetKey(KeyCode.JoystickButton1);
        bool bX = Input.GetKey(KeyCode.JoystickButton2);
        bool bY = Input.GetKey(KeyCode.JoystickButton3);
        bool bLB = Input.GetKey(KeyCode.JoystickButton4);
        bool bRB = Input.GetKey(KeyCode.JoystickButton5);
        bool bStart = Input.GetKey(KeyCode.JoystickButton7) || Input.GetKey(KeyCode.JoystickButton10);
        bool bBack = Input.GetKey(KeyCode.JoystickButton6) || Input.GetKey(KeyCode.JoystickButton11);
        bool bL3 = Input.GetKey(KeyCode.JoystickButton8);
        bool bR3 = Input.GetKey(KeyCode.JoystickButton9);
        bool bEsc = Input.GetKey(KeyCode.Escape);

        if (Input.GetKey(KeyCode.JoystickButton0) || bB || bX || bY || bLB || bRB || bStart || bBack || bL3 || bR3 || l2 || r2)
        {
            AnyGamepadActivityThisFrame = true;
        }

        SetGamepadAction(0,  bA);                 // Jump (A)
        SetGamepadAction(13, bA);                 // Confirm UI (A)
        SetGamepadAction(8,  bB || bR3);          // Interact (B)
        SetGamepadAction(12, bB || bEsc);         // Cancel UI / Android Back (B)
        SetGamepadAction(3,  bX);                 // Ranged Attack (X)
        SetGamepadAction(4,  bY);                 // Melee Attack (Y)
        SetGamepadAction(21, bY || bBack);        // Help UI (Y)
        SetGamepadAction(5,  bLB);                // Sub Attack (L1)
        SetGamepadAction(22, bLB);                // Tab Left (L1)
        SetGamepadAction(6,  bRB);                // Ultimate Attack (R1)
        SetGamepadAction(23, bRB);                // Tab Right (R1)
        SetGamepadAction(18, l2 || bL3);          // Potion (L2)
        SetGamepadAction(7,  r2);                 // Dash (R2)
        SetGamepadAction(11, bStart);             // Start / Pause UI
    }

    private void SetGamepadAction(int actionId, bool isNowHeld)
    {
        bool was = _gpHeld[actionId];
        _gpDown[actionId] = isNowHeld && !was;
        _gpUp[actionId] = !isNowHeld && was;
        _gpHeld[actionId] = isNowHeld;
    }

    private Rect GetControlRect(ControlDef c)
    {
        float h = c.Size * Screen.height;
        float aspect = 1f;
        Texture2D tex = GetControlTexture(c);
        if (tex != null && tex.height > 0)
        {
            aspect = (float)tex.width / tex.height;
        }
        float w = h * aspect;
        float cx = c.X * Screen.width;
        float cy = c.Y * Screen.height;
        return new Rect(cx - w * 0.5f, cy - h * 0.5f, w, h);
    }

    private void UpdateDpadFromPoint(Vector2 p, Vector2 center, float radius)
    {
        Vector2 delta = p - center;
        float dist = delta.magnitude;
        if (dist <= radius * 0.16f)
        {
            _dpadUp = _dpadDown = _dpadLeft = _dpadRight = false;
            return;
        }
        Vector2 dir = delta / dist;
        // GUI Y crece hacia abajo: arriba es dir.y < 0, abajo es dir.y > 0
        // Umbral 0.3827 = cos(67.5°): 8 direcciones limpias (45° cardinales + 45° diagonales)
        _dpadRight = dir.x > 0.3827f;
        _dpadLeft  = dir.x < -0.3827f;
        _dpadUp    = -dir.y > 0.3827f;
        _dpadDown  = -dir.y < -0.3827f;
    }

    private void UpdateGameplayTouches()
    {
        var nextHeld = new Dictionary<int, bool>();
        foreach (int a in AllActions) nextHeld[a] = false;

        ControlDef dpad = _controls[0];
        Rect dpadRect = GetControlRect(dpad);
        Vector2 dpadCenter = dpadRect.center;
        float dpadRadius = dpadRect.width * 0.5f;

        bool dpadStillActive = false;
        _dpadUp = _dpadDown = _dpadLeft = _dpadRight = false;

        for (int i = 0; i < Input.touchCount; i++)
        {
            Touch t = Input.GetTouch(i);
            Vector2 p = new Vector2(t.position.x, Screen.height - t.position.y);

            if (t.fingerId == _dpadFingerId)
            {
                if (t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled)
                {
                    _dpadFingerId = -1;
                }
                else
                {
                    dpadStillActive = true;
                    UpdateDpadFromPoint(p, dpadCenter, dpadRadius);
                }
                continue;
            }

            if (t.phase == TouchPhase.Began && _dpadFingerId < 0)
            {
                if (Vector2.Distance(p, dpadCenter) <= dpadRadius * 1.18f)
                {
                    _dpadFingerId = t.fingerId;
                    dpadStillActive = true;
                    UpdateDpadFromPoint(p, dpadCenter, dpadRadius);
                    continue;
                }
            }

            if (t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled) continue;

            for (int b = 1; b < _controls.Count; b++)
            {
                ControlDef c = _controls[b];
                Rect r = GetControlRect(c);
                // Margen generoso del 12% para pulsaciones cómodas en pantalla táctil
                float padX = r.width * 0.12f;
                float padY = r.height * 0.12f;
                Rect hit = new Rect(r.x - padX, r.y - padY, r.width + padX * 2f, r.height + padY * 2f);
                if (hit.Contains(p))
                {
                    if (c.ActionId >= 0) nextHeld[c.ActionId] = true;
                    if (c.AltActionId >= 0) nextHeld[c.AltActionId] = true;
                }
            }
        }

        if (!dpadStillActive)
        {
            _dpadFingerId = -1;
            _dpadUp = _dpadDown = _dpadLeft = _dpadRight = false;
            MoveVector = Vector2.zero;
        }
        else
        {
            float mx = (_dpadRight ? 1f : 0f) - (_dpadLeft ? 1f : 0f);
            float my = (_dpadUp ? 1f : 0f) - (_dpadDown ? 1f : 0f);
            MoveVector = new Vector2(mx, my);
        }

        foreach (int a in AllActions)
        {
            bool now = nextHeld[a];
            bool was = _held[a];
            _down[a] = now && !was;
            _up[a] = !now && was;
            _held[a] = now;
        }
    }

    // --- Editor visual de distribución ---
    public void OpenEditor()
    {
        if (IsEditorOpen) return;
        IsEditorOpen = true;
        _selectedIdx = -1;
        _dragFingerId = -1;
        _backupLayout.Clear();
        foreach (var c in _controls)
            _backupLayout[c.Id] = new Vector3(c.X, c.Y, c.Size);

        _disabledEventSystem = EventSystem.current;
        if (_disabledEventSystem != null) _disabledEventSystem.enabled = false;
    }

    private void CloseEditor(bool save)
    {
        if (!save)
        {
            foreach (var c in _controls)
            {
                if (_backupLayout.TryGetValue(c.Id, out Vector3 v))
                {
                    c.X = v.x; c.Y = v.y; c.Size = v.z;
                }
            }
        }
        else
        {
            SavePrefs();
        }
        IsEditorOpen = false;
        _dragFingerId = -1;
        if (_disabledEventSystem != null)
        {
            _disabledEventSystem.enabled = true;
            _disabledEventSystem = null;
        }
    }

    private Rect[] GetEditorBarRects()
    {
        float bw = Mathf.Min(150f, Screen.width * 0.13f);
        float bh = Mathf.Max(48f, Screen.height * 0.08f);
        float gap = 10f;
        int count = 6;
        float totalW = count * bw + (count - 1) * gap;
        float x0 = (Screen.width - totalW) * 0.5f;
        float y0 = 14f;
        Rect[] r = new Rect[count];
        for (int i = 0; i < count; i++)
            r[i] = new Rect(x0 + i * (bw + gap), y0, bw, bh);
        return r;
    }

    private Rect GetMenuEditButtonRect()
    {
        float w = Mathf.Max(110f, Screen.width * 0.09f);
        float h = Mathf.Max(38f, Screen.height * 0.06f);
        return new Rect(Screen.width - w - 14f, 12f, w, h);
    }

    private void UpdateEditorTouches()
    {
        if (Input.GetKeyDown(KeyCode.Escape))
        {
            CloseEditor(false);
            return;
        }

        Rect[] bar = GetEditorBarRects();
        for (int i = 0; i < Input.touchCount; i++)
        {
            Touch t = Input.GetTouch(i);
            Vector2 p = new Vector2(t.position.x, Screen.height - t.position.y);

            if (t.phase == TouchPhase.Began)
            {
                if (bar[0].Contains(p))
                {
                    if (_selectedIdx >= 0)
                        _controls[_selectedIdx].Size = Mathf.Clamp(_controls[_selectedIdx].Size - 0.015f, 0.055f, 0.45f);
                    continue;
                }
                if (bar[1].Contains(p))
                {
                    if (_selectedIdx >= 0)
                        _controls[_selectedIdx].Size = Mathf.Clamp(_controls[_selectedIdx].Size + 0.015f, 0.055f, 0.45f);
                    continue;
                }
                if (bar[2].Contains(p))
                {
                    _mode = (_mode + 1) % 3;
                    continue;
                }
                if (bar[3].Contains(p))
                {
                    foreach (var c in _controls) { c.X = c.DefX; c.Y = c.DefY; c.Size = c.DefSize; }
                    continue;
                }
                if (bar[4].Contains(p))
                {
                    CloseEditor(false);
                    return;
                }
                if (bar[5].Contains(p))
                {
                    CloseEditor(true);
                    return;
                }

                int best = -1;
                float bestDist = float.MaxValue;
                for (int k = 0; k < _controls.Count; k++)
                {
                    Rect r = GetControlRect(_controls[k]);
                    Rect hit = new Rect(r.x - 10f, r.y - 10f, r.width + 20f, r.height + 20f);
                    if (hit.Contains(p))
                    {
                        float d = Vector2.Distance(p, r.center);
                        if (d < bestDist)
                        {
                            bestDist = d;
                            best = k;
                        }
                    }
                }
                if (best >= 0)
                {
                    _selectedIdx = best;
                    _dragFingerId = t.fingerId;
                }
            }
            else if (t.fingerId == _dragFingerId)
            {
                if (t.phase == TouchPhase.Ended || t.phase == TouchPhase.Canceled)
                {
                    _dragFingerId = -1;
                }
                else if (_selectedIdx >= 0)
                {
                    _controls[_selectedIdx].X = Mathf.Clamp(p.x / Screen.width, 0.04f, 0.96f);
                    _controls[_selectedIdx].Y = Mathf.Clamp(p.y / Screen.height, 0.08f, 0.94f);
                }
            }
        }
    }

    private static void LoadTemplateTextures()
    {
        if (_texturesLoaded) return;
        _texturesLoaded = true;

        string[] names = { "dpad_base", "dpad_up", "dpad_down", "dpad_left", "dpad_right", "btn_a", "btn_b", "btn_x", "btn_y", "btn_l1", "btn_l2", "btn_r1", "btn_r2", "btn_start", "btn_select" };
        for (int i = 0; i < names.Length; i++)
        {
            Texture2D t = Resources.Load<Texture2D>("PortTouchUI/" + names[i]);
            if (t != null) _textures[names[i]] = t;
        }

        _textures.TryGetValue("dpad_base", out _dpadBaseTex);
        _textures.TryGetValue("dpad_up", out _dpadUpTex);
        _textures.TryGetValue("dpad_down", out _dpadDownTex);
        _textures.TryGetValue("dpad_left", out _dpadLeftTex);
        _textures.TryGetValue("dpad_right", out _dpadRightTex);
    }

    private static Texture2D GetControlTexture(ControlDef c)
    {
        LoadTemplateTextures();
        if (c != null && !string.IsNullOrEmpty(c.TexName) && _textures.TryGetValue(c.TexName, out Texture2D t))
        {
            return t;
        }
        return null;
    }

    private static void EnsureGuiAssets()
    {
        LoadTemplateTextures();

        if (_solidTex == null)
        {
            _solidTex = new Texture2D(1, 1, TextureFormat.RGBA32, false);
            _solidTex.SetPixel(0, 0, Color.white);
            _solidTex.Apply();
        }
        if (_circleTex == null) _circleTex = MakeCircleTex(64);

        if (_labelStyle == null)
        {
            _labelStyle = new GUIStyle(GUI.skin.label);
            _labelStyle.alignment = TextAnchor.MiddleCenter;
            _labelStyle.fontStyle = FontStyle.Bold;
            _labelStyle.normal.textColor = Color.white;
        }
        if (_smallLabelStyle == null)
        {
            _smallLabelStyle = new GUIStyle(_labelStyle);
        }
    }

    private static Texture2D MakeCircleTex(int size)
    {
        Texture2D tex = new Texture2D(size, size, TextureFormat.RGBA32, false);
        float c = (size - 1) * 0.5f;
        float r = c - 1f;
        for (int y = 0; y < size; y++)
        {
            for (int x = 0; x < size; x++)
            {
                float d = Vector2.Distance(new Vector2(x, y), new Vector2(c, c));
                float a = (d <= r) ? ((d > r - 2.5f) ? 1f : 0.45f) : 0f;
                tex.SetPixel(x, y, new Color(1f, 1f, 1f, a));
            }
        }
        tex.Apply();
        return tex;
    }

    private void OnGUI()
    {
        EnsureGuiAssets();

        if (ShouldShowMenuEditButton())
        {
            Rect eb = GetMenuEditButtonRect();
            GUI.color = new Color(0.1f, 0.14f, 0.20f, 0.72f);
            GUI.DrawTexture(eb, _solidTex);
            GUI.color = Color.white;
            _smallLabelStyle.fontSize = Mathf.Max(14, Mathf.RoundToInt(Screen.height * 0.022f));
            GUI.Label(eb, "TÁCTIL", _smallLabelStyle);
            return;
        }

        if (!ShouldShowTouchHUD()) return;

        if (IsEditorOpen)
        {
            GUI.color = new Color(0f, 0f, 0f, 0.65f);
            GUI.DrawTexture(new Rect(0, 0, Screen.width, Screen.height), _solidTex);
            GUI.color = new Color(1f, 1f, 1f, 0.08f);
            for (int gx = 1; gx < 12; gx++)
                GUI.DrawTexture(new Rect(Screen.width * gx / 12f, 0, 1, Screen.height), _solidTex);
            for (int gy = 1; gy < 8; gy++)
                GUI.DrawTexture(new Rect(0, Screen.height * gy / 8f, Screen.width, 1), _solidTex);
        }

        for (int i = 0; i < _controls.Count; i++)
        {
            ControlDef c = _controls[i];
            Rect rect = GetControlRect(c);
            Texture2D tex = GetControlTexture(c);

            if (c.IsDpad)
            {
                // Cruceta: base siempre semitransparente en reposo; al tocar, solo se dibujan completas las direcciones activas
                float baseAlpha = IsEditorOpen ? (i == _selectedIdx ? 1.0f : 0.75f) : IdleAlpha;
                Color baseTint = (IsEditorOpen && i == _selectedIdx) ? new Color(1f, 0.95f, 0.45f, baseAlpha) : new Color(1f, 1f, 1f, baseAlpha);
                GUI.color = baseTint;
                GUI.DrawTexture(rect, _dpadBaseTex != null ? _dpadBaseTex : _circleTex, ScaleMode.StretchToFill);

                if (!IsEditorOpen)
                {
                    GUI.color = new Color(1f, 1f, 1f, ActiveAlpha);
                    if (_dpadUp && _dpadUpTex != null)       GUI.DrawTexture(rect, _dpadUpTex, ScaleMode.StretchToFill);
                    if (_dpadDown && _dpadDownTex != null)   GUI.DrawTexture(rect, _dpadDownTex, ScaleMode.StretchToFill);
                    if (_dpadLeft && _dpadLeftTex != null)   GUI.DrawTexture(rect, _dpadLeftTex, ScaleMode.StretchToFill);
                    if (_dpadRight && _dpadRightTex != null) GUI.DrawTexture(rect, _dpadRightTex, ScaleMode.StretchToFill);
                }
            }
            else
            {
                bool active = (_held.TryGetValue(c.ActionId, out bool h) && h) ||
                              (c.AltActionId >= 0 && _held.TryGetValue(c.AltActionId, out bool h2) && h2);
                float alpha = IsEditorOpen ? (i == _selectedIdx ? 1.0f : 0.78f) : (active ? ActiveAlpha : IdleAlpha);
                Color tint = (IsEditorOpen && i == _selectedIdx) ? new Color(1f, 0.95f, 0.45f, alpha) : new Color(1f, 1f, 1f, alpha);

                GUI.color = tint;
                if (tex != null)
                {
                    GUI.DrawTexture(rect, tex, ScaleMode.StretchToFill);
                }
                else
                {
                    GUI.DrawTexture(rect, _circleTex);
                    GUI.color = new Color(1f, 1f, 1f, alpha);
                    _labelStyle.fontSize = Mathf.Max(14, Mathf.RoundToInt(rect.height * 0.35f));
                    GUI.Label(rect, c.Label, _labelStyle);
                }
            }
        }

        if (IsEditorOpen)
        {
            Rect[] bar = GetEditorBarRects();
            string modeTxt = _mode == 0 ? "AUTO" : (_mode == 1 ? "SIEMPRE" : "OFF");
            string[] labels = { "TAM -", "TAM +", modeTxt, "RESET", "CANCEL", "GUARDAR" };
            Color[] colors =
            {
                new Color(0.25f, 0.35f, 0.50f, 0.92f),
                new Color(0.25f, 0.35f, 0.50f, 0.92f),
                new Color(0.35f, 0.28f, 0.55f, 0.92f),
                new Color(0.55f, 0.35f, 0.15f, 0.92f),
                new Color(0.65f, 0.20f, 0.20f, 0.92f),
                new Color(0.18f, 0.60f, 0.28f, 0.95f)
            };
            _smallLabelStyle.fontSize = Mathf.Max(15, Mathf.RoundToInt(Screen.height * 0.024f));
            for (int i = 0; i < bar.Length; i++)
            {
                GUI.color = colors[i];
                GUI.DrawTexture(bar[i], _solidTex);
                GUI.color = Color.white;
                GUI.Label(bar[i], labels[i], _smallLabelStyle);
            }
        }

        GUI.color = Color.white;
    }
}
