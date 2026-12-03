using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.Serialization.Formatters.Binary;
using UnityEngine;
using UnityEngine.SceneManagement;

// ============================================================================
// 1. Preferencias persistentes del port Android (Filtros y Colores)
// ============================================================================
public static class PortPrefs
{
    private const string KEY_FILTER = "mu_port_filter";
    private const string KEY_COLOR  = "mu_port_color";

    public static int FilterIndex
    {
        get { return Mathf.Clamp(PlayerPrefs.GetInt(KEY_FILTER, 0), 0, 5); }
        set
        {
            PlayerPrefs.SetInt(KEY_FILTER, Mathf.Clamp(value, 0, 5));
            PlayerPrefs.Save();
            MetalUnitPostFX.RefreshAll();
        }
    }

    public static int ColorIndex
    {
        get { return Mathf.Clamp(PlayerPrefs.GetInt(KEY_COLOR, 0), 0, 5); }
        set
        {
            PlayerPrefs.SetInt(KEY_COLOR, Mathf.Clamp(value, 0, 5));
            PlayerPrefs.Save();
            MetalUnitPostFX.RefreshAll();
        }
    }
}

// ============================================================================
// 2. Localización en los 9 idiomas del juego (ko, en, ja, zh-cn, zh-tw, ru, de, fr, es)
// ============================================================================
public static class PortLoc
{
    private static string Lang()
    {
        try
        {
            string code = Localization.CurrentLanguageCode;
            if (!string.IsNullOrEmpty(code)) return code.ToLowerInvariant();
        }
        catch { }
        return "en";
    }

    public static string[] GetFilterNames()
    {
        return new[] { T("F_0"), T("F_1"), T("F_2"), T("F_3"), T("F_4"), T("F_5") };
    }

    public static string[] GetColorNames()
    {
        return new[] { T("C_0"), T("C_1"), T("C_2"), T("C_3"), T("C_4"), T("C_5") };
    }

    public static string T(string key)
    {
        string l = Lang();
        switch (key)
        {
            case "F_0":
                if (l == "es") return "Nítido";
                if (l == "ko") return "선명하게";
                if (l == "ja") return "シャープ";
                if (l == "zh-cn") return "锐利";
                if (l == "zh-tw") return "銳利";
                if (l == "ru") return "Чёткий";
                if (l == "de") return "Scharf";
                if (l == "fr") return "Net";
                return "Sharp";
            case "F_1":
                if (l == "es") return "Nítido suav.";
                if (l == "ko") return "선명(부드럽게)";
                if (l == "ja") return "シャープ(滑らか)";
                if (l == "zh-cn") return "锐利平滑";
                if (l == "zh-tw") return "銳利平滑";
                if (l == "ru") return "Чёткий сглаж.";
                if (l == "de") return "Scharf gegl.";
                if (l == "fr") return "Net lissé";
                return "Sharp Smooth";
            case "F_2":
                if (l == "es") return "Suave";
                if (l == "ko") return "부드럽게";
                if (l == "ja") return "スムーズ";
                if (l == "zh-cn") return "平滑";
                if (l == "zh-tw") return "平滑";
                if (l == "ru") return "Мягкий";
                if (l == "de") return "Weich";
                if (l == "fr") return "Doux";
                return "Smooth";
            case "F_3":
                if (l == "ko") return "스캔라인";
                if (l == "ja") return "スキャンライン";
                if (l == "zh-cn") return "扫描线";
                if (l == "zh-tw") return "掃描線";
                if (l == "ru") return "Сканлайны";
                return "Scanlines";
            case "F_4":
                if (l == "ru") return "ЭЛТ";
                return "CRT";
            case "F_5":
                if (l == "es") return "CRT curvo";
                if (l == "ko") return "곡면 CRT";
                if (l == "ja") return "曲面CRT";
                if (l == "zh-cn") return "曲面 CRT";
                if (l == "zh-tw") return "曲面 CRT";
                if (l == "ru") return "Изогн. ЭЛТ";
                if (l == "de") return "Gewölbter CRT";
                if (l == "fr") return "CRT incurvé";
                return "Curved CRT";

            case "C_0":
                if (l == "ko") return "원본";
                if (l == "ja") return "オリジナル";
                if (l == "zh-cn") return "原始";
                if (l == "zh-tw") return "原始";
                if (l == "ru") return "Оригинал";
                return "Original";
            case "C_1":
                if (l == "es") return "TV antigua";
                if (l == "ko") return "옛날 TV";
                if (l == "ja") return "古いテレビ";
                if (l == "zh-cn") return "老式电视";
                if (l == "zh-tw") return "老式電視";
                if (l == "ru") return "Старый ТВ";
                if (l == "de") return "Alter TV";
                if (l == "fr") return "Vieille TV";
                return "Old TV";
            case "C_2":
                if (l == "es") return "Vívido";
                if (l == "ko") return "선명";
                if (l == "ja") return "ビビッド";
                if (l == "zh-cn") return "鲜艳";
                if (l == "zh-tw") return "鮮豔";
                if (l == "ru") return "Яркий";
                if (l == "de") return "Lebendig";
                if (l == "fr") return "Vif";
                return "Vivid";
            case "C_3":
                if (l == "es") return "Noche";
                if (l == "ko") return "밤";
                if (l == "ja") return "ナイト";
                if (l == "zh-cn") return "夜晚";
                if (l == "zh-tw") return "夜晚";
                if (l == "ru") return "Ночь";
                if (l == "de") return "Nacht";
                if (l == "fr") return "Nuit";
                return "Night";
            case "C_4":
                if (l == "ko") return "세피아";
                if (l == "ja") return "セピア";
                if (l == "zh-cn") return "怀旧";
                if (l == "zh-tw") return "懷舊";
                if (l == "ru") return "Сепия";
                if (l == "fr") return "Sépia";
                return "Sepia";
            case "C_5":
                if (l == "es") return "Pantalla verde";
                if (l == "ko") return "녹색 화면";
                if (l == "ja") return "グリーン画面";
                if (l == "zh-cn") return "绿色屏幕";
                if (l == "zh-tw") return "綠色螢幕";
                if (l == "ru") return "Зелёный экран";
                if (l == "de") return "Grüner Screen";
                if (l == "fr") return "Écran vert";
                return "Green Screen";

            case "SAVE_EXPORT":
                if (l == "es") return "[ EXPORTAR PARTIDA (.jly) ]";
                if (l == "ko") return "[ 저장 데이터 내보내기 (.jly) ]";
                if (l == "ja") return "[ セーブデータをエクスポート (.jly) ]";
                if (l == "zh-cn") return "[ 导出存档 (.jly) ]";
                if (l == "zh-tw") return "[ 匯出存檔 (.jly) ]";
                if (l == "ru") return "[ ЭКСПОРТ СОХРАНЕНИЯ (.jly) ]";
                if (l == "de") return "[ SPIELSTAND EXPORTIEREN (.jly) ]";
                if (l == "fr") return "[ EXPORTER SAUVEGARDE (.jly) ]";
                return "[ EXPORT SAVE DATA (.jly) ]";
            case "SAVE_IMPORT":
                if (l == "es") return "[ IMPORTAR PARTIDA (.jly) ]";
                if (l == "ko") return "[ 저장 데이터 가져오기 (.jly) ]";
                if (l == "ja") return "[ セーブデータをインポート (.jly) ]";
                if (l == "zh-cn") return "[ 导入存档 (.jly) ]";
                if (l == "zh-tw") return "[ 匯入存檔 (.jly) ]";
                if (l == "ru") return "[ ИМПОРТ СОХРАНЕНИЯ (.jly) ]";
                if (l == "de") return "[ SPIELSTAND IMPORTIEREN (.jly) ]";
                if (l == "fr") return "[ IMPORTER SAUVEGARDE (.jly) ]";
                return "[ IMPORT SAVE DATA (.jly) ]";
            case "SAVE_EXPORT_OK":
                if (l == "es") return "Partida exportada correctamente";
                if (l == "ko") return "저장 데이터를 내보냈습니다";
                if (l == "ja") return "セーブデータをエクスポートしました";
                if (l == "zh-cn") return "存档导出成功";
                if (l == "zh-tw") return "存檔匯出成功";
                if (l == "ru") return "Сохранение экспортировано";
                if (l == "de") return "Spielstand exportiert";
                if (l == "fr") return "Sauvegarde exportée";
                return "Save exported successfully";
            case "SAVE_IMPORT_OK":
                if (l == "es") return "Partida importada. Recargando...";
                if (l == "ko") return "저장 데이터를 가져왔습니다...";
                if (l == "ja") return "セーブデータをインポートしました...";
                if (l == "zh-cn") return "存档导入成功，正在重新加载...";
                if (l == "zh-tw") return "存檔匯入成功，正在重新載入...";
                if (l == "ru") return "Сохранение импортировано...";
                if (l == "de") return "Spielstand importiert...";
                if (l == "fr") return "Sauvegarde importée...";
                return "Save imported. Reloading...";
            case "SAVE_INVALID":
                if (l == "es") return "Error: archivo de partida no válido";
                if (l == "ko") return "오류: 잘못된 저장 파일입니다";
                if (l == "ja") return "エラー: 無効なセーブファイルです";
                if (l == "zh-cn") return "错误: 无效的存档文件";
                if (l == "zh-tw") return "錯誤: 無效的存檔檔案";
                if (l == "ru") return "Ошибка: неверный файл сохранения";
                if (l == "de") return "Fehler: ungültige Speicherdatei";
                if (l == "fr") return "Erreur : fichier de sauvegarde invalide";
                return "Error: invalid save file";
            case "SAVE_ERR":
                if (l == "es") return "Error al acceder al archivo";
                if (l == "ko") return "파일 액세스 오류";
                if (l == "ja") return "ファイルアクセスエラー";
                if (l == "zh-cn") return "文件访问错误";
                if (l == "zh-tw") return "檔案存取錯誤";
                if (l == "ru") return "Ошибка доступа к файлу";
                if (l == "de") return "Dateizugriffsfehler";
                if (l == "fr") return "Erreur d'accès au fichier";
                return "File access error";
        }
        return key;
    }
}

// ============================================================================
// 3. Post-procesado single-pass (6 Filtros + 6 Perfiles de Color)
// ============================================================================
public class MetalUnitPostFX : MonoBehaviour
{
    private static readonly List<MetalUnitPostFX> _instances = new List<MetalUnitPostFX>();
    private static Material _mat;

    private int _filter;
    private int _color;

    private void OnEnable()
    {
        if (!_instances.Contains(this)) _instances.Add(this);
        SyncPrefs();
    }

    private void OnDisable()
    {
        _instances.Remove(this);
    }

    private void SyncPrefs()
    {
        _filter = PortPrefs.FilterIndex;
        _color = PortPrefs.ColorIndex;
    }

    public static void RefreshAll()
    {
        for (int i = 0; i < _instances.Count; i++)
        {
            if (_instances[i] != null) _instances[i].SyncPrefs();
        }
    }

    public static void AttachToMainCameras()
    {
        Camera[] cams = Camera.allCameras;
        for (int i = 0; i < cams.Length; i++)
        {
            Camera cam = cams[i];
            if (cam == null || cam.targetTexture != null) continue;
            string n = cam.gameObject.name.Trim();
            // Aplicar a la cámara principal (Title: "Main Camera", Gameplay: "MainCamera ")
            if (cam == Camera.main || n == "MainCamera" || n == "Main Camera")
            {
                if (cam.GetComponent<MetalUnitPostFX>() == null)
                {
                    cam.gameObject.AddComponent<MetalUnitPostFX>();
                }
            }
        }
        RefreshAll();
    }

    private void OnRenderImage(RenderTexture src, RenderTexture dest)
    {
        if (_filter == 0 && _color == 0)
        {
            Graphics.Blit(src, dest);
            return;
        }
        if (_mat == null)
        {
            Shader sh = Resources.Load<Shader>("MetalUnitPortPostFX");
            if (sh != null)
            {
                _mat = new Material(sh);
                _mat.hideFlags = HideFlags.HideAndDontSave;
            }
        }
        if (_mat == null)
        {
            Graphics.Blit(src, dest);
            return;
        }
        _mat.SetFloat("_Filter", (float)_filter);
        _mat.SetFloat("_ColorMode", (float)_color);
        Graphics.Blit(src, dest, _mat);
    }
}

// ============================================================================
// 4. Runner persistente + auto-ajuste 8:7/4:3/16:9 + puente Android SAF (.jly)
// ============================================================================
public class PortExtrasRunner : MonoBehaviour
{
    public static PortExtrasRunner Instance { get; private set; }
    private static Action<string> _statusCallback;
    private int _lastW;
    private int _lastH;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
    private static void Bootstrap()
    {
        if (Instance != null) return;
        GameObject go = new GameObject("PortExtrasRunner");
        DontDestroyOnLoad(go);
        go.AddComponent<PortExtrasRunner>();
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
        SceneManager.sceneLoaded += OnSceneLoaded;
        MetalUnitPostFX.AttachToMainCameras();
        AdaptCanvasesForAspect();
        _lastW = Screen.width;
        _lastH = Screen.height;
    }

    private void OnDestroy()
    {
        SceneManager.sceneLoaded -= OnSceneLoaded;
    }

    private void Update()
    {
        if (Screen.width != _lastW || Screen.height != _lastH)
        {
            _lastW = Screen.width;
            _lastH = Screen.height;
            AdaptCanvasesForAspect();
        }
    }

    private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        MetalUnitPostFX.AttachToMainCameras();
        AdaptCanvasesForAspect();
    }

    /// <summary>
    /// En pantallas 8:7, 4:3 o 1:1 (más cuadradas que 16:9), CanvasScaler con MatchHeight
    /// recorta los laterales de menús y HUD. ScreenMatchMode.Expand escala para que el 1920x1080
    /// quepa completo en cualquier relación de aspecto (8:7, 4:3, 3:2, 16:9, 20:9).
    /// </summary>
    private static void AdaptCanvasesForAspect()
    {
        UnityEngine.UI.CanvasScaler[] scalers = FindObjectsOfType<UnityEngine.UI.CanvasScaler>(true);
        for (int i = 0; i < scalers.Length; i++)
        {
            UnityEngine.UI.CanvasScaler cs = scalers[i];
            if (cs != null && cs.uiScaleMode == UnityEngine.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize && cs.referenceResolution.x >= 1280f)
            {
                cs.screenMatchMode = UnityEngine.UI.CanvasScaler.ScreenMatchMode.Expand;
            }
        }
    }

    public static void ExportSave(Action<string> onStatus)
    {
        _statusCallback = onStatus;
        try
        {
            SaveSystem.Save();
        }
        catch { }
        string srcPath = SaveSystem.SavePath;
        if (!File.Exists(srcPath))
        {
            if (onStatus != null) onStatus(PortLoc.T("SAVE_ERR"));
            return;
        }
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            using (AndroidJavaClass cls = new AndroidJavaClass("com.juanmote.metalunit.SaveSafBridge"))
            {
                cls.CallStatic("exportSave", srcPath, "metal_unit_save.jly", "PortExtrasRunner");
            }
        }
        catch (Exception e)
        {
            Debug.LogWarning("[MU-SAF] exportSave error: " + e.Message);
            if (onStatus != null) onStatus(PortLoc.T("SAVE_ERR"));
        }
#else
        if (onStatus != null) onStatus(PortLoc.T("SAVE_EXPORT_OK"));
#endif
    }

    public static void ImportSave(Action<string> onStatus)
    {
        _statusCallback = onStatus;
        string tempPath = Path.Combine(Application.temporaryCachePath, "import_data.jly");
#if UNITY_ANDROID && !UNITY_EDITOR
        try
        {
            using (AndroidJavaClass cls = new AndroidJavaClass("com.juanmote.metalunit.SaveSafBridge"))
            {
                cls.CallStatic("importSave", tempPath, "PortExtrasRunner");
            }
        }
        catch (Exception e)
        {
            Debug.LogWarning("[MU-SAF] importSave error: " + e.Message);
            if (onStatus != null) onStatus(PortLoc.T("SAVE_ERR"));
        }
#else
        if (onStatus != null) onStatus(PortLoc.T("SAVE_ERR"));
#endif
    }

    // Invocado desde SaveSafBridge.java vía UnitySendMessage("PortExtrasRunner", "OnSafCallback", msg)
    public void OnSafCallback(string msg)
    {
        if (string.IsNullOrEmpty(msg)) return;
        string[] parts = msg.Split(new[] { '|' }, 2);
        string tag = parts[0];
        string payload = parts.Length > 1 ? parts[1] : "";

        if (tag == "export_ok")
        {
            NotifyStatus(PortLoc.T("SAVE_EXPORT_OK"));
        }
        else if (tag == "export_err")
        {
            NotifyStatus(PortLoc.T("SAVE_ERR"));
        }
        else if (tag == "import_ok")
        {
            HandleImportedFile(payload);
        }
        else if (tag == "import_err")
        {
            NotifyStatus(PortLoc.T("SAVE_ERR"));
        }
    }

    private void HandleImportedFile(string tempPath)
    {
        try
        {
            if (string.IsNullOrEmpty(tempPath) || !File.Exists(tempPath))
            {
                NotifyStatus(PortLoc.T("SAVE_INVALID"));
                return;
            }
            // Validar que realmente es un AllSaveData de Metal Unit antes de sobrescribir
            AllSaveData validated = null;
            using (FileStream fs = File.Open(tempPath, FileMode.Open, FileAccess.Read))
            {
                BinaryFormatter bf = new BinaryFormatter();
                validated = bf.Deserialize(fs) as AllSaveData;
            }
            if (validated == null || validated.slots == null)
            {
                NotifyStatus(PortLoc.T("SAVE_INVALID"));
                return;
            }
            string dest = SaveSystem.SavePath;
            string dir = Path.GetDirectoryName(dest);
            if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
            File.Copy(tempPath, dest, true);
            try { File.Delete(tempPath); } catch { }
            NotifyStatus(PortLoc.T("SAVE_IMPORT_OK"));
            SceneManager.LoadScene("Title");
        }
        catch (Exception ex)
        {
            Debug.LogWarning("[MU-SAF] Import validation failed: " + ex.Message);
            NotifyStatus(PortLoc.T("SAVE_INVALID"));
        }
    }

    private static void NotifyStatus(string text)
    {
        if (_statusCallback != null)
        {
            try { _statusCallback(text); } catch { }
        }
    }
}
