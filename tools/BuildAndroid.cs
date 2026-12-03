// Script de compilación para Android de Metal Unit (lo llama la CI de GitLab, .gitlab-ci.yml).
// Vale para Unity 2018.4 y para versiones más nuevas (lo que no existe en 2018 va entre #if).
using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.Rendering;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;

public static class BuildAndroid
{
    const string BootScene = "Assets/PortAndroid/MetalUnitBoot.unity";

    static void MakeBootScene()
    {
        Directory.CreateDirectory(Path.GetDirectoryName(BootScene));
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var cam = new GameObject("Camera").AddComponent<Camera>();
        cam.clearFlags = CameraClearFlags.SolidColor;
        cam.backgroundColor = Color.black;
        Type boot = AppDomain.CurrentDomain.GetAssemblies().Select(a => a.GetType("MetalUnitBoot")).FirstOrDefault(t => t != null);
        if (boot == null) throw new Exception("No se encuentra MetalUnitBoot");
        new GameObject("MetalUnitBoot").AddComponent(boot);
        EditorSceneManager.SaveScene(scene, BootScene);
        AssetDatabase.Refresh();
        Debug.Log("[MU] Escena de arranque MetalUnitBoot creada");
    }

    static void ApplyPcTextureFormats()
    {
        string[] candidates = new[]
        {
            "/tools/generica/texformats.tsv",
            Path.GetFullPath(Path.Combine(Application.dataPath, "../../tools/generica/texformats.tsv")),
            Path.GetFullPath(Path.Combine(Application.dataPath, "../texformats.tsv"))
        };
        string tsv = candidates.FirstOrDefault(File.Exists);
        if (string.IsNullOrEmpty(tsv))
        {
            Debug.LogWarning("[MU] No se encuentra texformats.tsv");
            return;
        }
        int n = 0;
        AssetDatabase.StartAssetEditing();
        try
        {
            foreach (string line in File.ReadAllLines(tsv))
            {
                if (line.Length == 0 || line[0] == '#') continue;
                string[] p = line.Split('\t');
                if (p.Length < 3) continue;
                var imp = AssetImporter.GetAtPath(p[0]) as TextureImporter;
                if (imp == null) continue;
                var fmt = (TextureImporterFormat)Enum.Parse(typeof(TextureImporterFormat), p[1]);
                var ps = imp.GetPlatformTextureSettings("Android");
                bool wantMip = p[2] == "1";
                if (ps.overridden && ps.format == fmt && ps.maxTextureSize == 8192 &&
                    ps.textureCompression == TextureImporterCompression.Uncompressed &&
                    imp.mipmapEnabled == wantMip && imp.npotScale == TextureImporterNPOTScale.None)
                {
                    n++;
                    continue;
                }
                ps.overridden = true;
                ps.format = fmt;
                ps.maxTextureSize = 8192;
                ps.textureCompression = TextureImporterCompression.Uncompressed;
                imp.SetPlatformTextureSettings(ps);
                imp.mipmapEnabled = wantMip;
                imp.npotScale = TextureImporterNPOTScale.None;
                imp.SaveAndReimport();
                n++;
            }
        }
        finally
        {
            AssetDatabase.StopAssetEditing();
        }
        AssetDatabase.Refresh();
        Debug.Log("[MU] Formatos de PC aplicados a " + n + " texturas");
    }

    public static void Build()
    {
        try
        {
            EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android);
            Debug.Log("[MU] Unity " + Application.unityVersion + " | empresa '" + PlayerSettings.companyName + "' | producto '" + PlayerSettings.productName + "'");
            PlayerSettings.SetApplicationIdentifier(BuildTargetGroup.Android, "com.juanmote.metalunit");
            string ver = Environment.GetEnvironmentVariable("APK_VERSION") ?? "1";
            int code; if (!int.TryParse(ver, out code)) code = 1;
            string verName = Environment.GetEnvironmentVariable("APK_VERSION_NAME");
            PlayerSettings.bundleVersion = string.IsNullOrEmpty(verName) ? "0.1." + code : verName;
            PlayerSettings.Android.bundleVersionCode = code;

            PlayerSettings.SetScriptingBackend(BuildTargetGroup.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.SetApiCompatibilityLevel(BuildTargetGroup.Android, ApiCompatibilityLevel.NET_4_6);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARM64;
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel24;
            PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto;
            PlayerSettings.SetUseDefaultGraphicsAPIs(BuildTarget.Android, false);
            PlayerSettings.SetGraphicsAPIs(BuildTarget.Android, new[] { GraphicsDeviceType.OpenGLES3 });
            PlayerSettings.colorSpace = ColorSpace.Gamma;
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
            PlayerSettings.allowedAutorotateToPortrait = false;
            PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;
            PlayerSettings.Android.androidIsGame = true;
            PlayerSettings.Android.androidTVCompatibility = true;
            PlayerSettings.Android.startInFullscreen = true;
#if UNITY_2019_2_OR_NEWER
            PlayerSettings.Android.renderOutsideSafeArea = true;
            PlayerSettings.Android.optimizedFramePacing = true;
#endif
            PlayerSettings.SplashScreen.show = false;
            // El cursor del juego no es válido para Unity y, sin pantalla (CI), Unity se cae al final de la build
            // al regenerarlo (Cursors::GenerateCursor). En Android no hay cursor de ratón del sistema.
            PlayerSettings.defaultCursor = null;
            PlayerSettings.SetStackTraceLogType(LogType.Log, StackTraceLogType.None);
            PlayerSettings.SetStackTraceLogType(LogType.Warning, StackTraceLogType.None);
            EditorUserBuildSettings.buildAppBundle = false;

            // Icono personalizado full-bleed (Legacy, Round y Adaptive)
            string iconPath = "Assets/PortAndroid/app_icon.png";
            if (File.Exists(Path.Combine(Directory.GetCurrentDirectory(), iconPath)))
            {
                AssetDatabase.ImportAsset(iconPath, ImportAssetOptions.ForceSynchronousImport);
                TextureImporter ti = AssetImporter.GetAtPath(iconPath) as TextureImporter;
                if (ti != null)
                {
                    ti.textureType = TextureImporterType.Default;
                    ti.npotScale = TextureImporterNPOTScale.None;
                    ti.mipmapEnabled = false;
                    ti.isReadable = true;
                    ti.textureCompression = TextureImporterCompression.Uncompressed;
                    ti.SaveAndReimport();
                }
                Texture2D iconTex = AssetDatabase.LoadAssetAtPath<Texture2D>(iconPath);
                if (iconTex != null)
                {
                    PlayerSettings.SetIconsForTargetGroup(BuildTargetGroup.Unknown, new[] { iconTex });
                    PlayerSettings.SetIconsForTargetGroup(BuildTargetGroup.Android, new[] { iconTex });
#if UNITY_2019_1_OR_NEWER
                    foreach (var kind in new[] { UnityEditor.Android.AndroidPlatformIconKind.Legacy, UnityEditor.Android.AndroidPlatformIconKind.Round })
                    {
                        var icons = PlayerSettings.GetPlatformIcons(BuildTargetGroup.Android, kind);
                        for (int k = 0; k < icons.Length; k++) icons[k].SetTexture(iconTex);
                        PlayerSettings.SetPlatformIcons(BuildTargetGroup.Android, kind, icons);
                    }
                    var adaptive = PlayerSettings.GetPlatformIcons(BuildTargetGroup.Android, UnityEditor.Android.AndroidPlatformIconKind.Adaptive);
                    for (int k = 0; k < adaptive.Length; k++)
                    {
                        adaptive[k].SetTextures(new[] { iconTex, iconTex });
                    }
                    PlayerSettings.SetPlatformIcons(BuildTargetGroup.Android, UnityEditor.Android.AndroidPlatformIconKind.Adaptive, adaptive);
#endif
                    Debug.Log("[MU] Icono full-bleed aplicado (Legacy + Round + Adaptive): " + iconPath);
                }
            }

            // Copiar TierSettings desde Standalone (PC) a Android para paridad visual 1:1
            foreach (GraphicsTier tier in new[] { GraphicsTier.Tier1, GraphicsTier.Tier2, GraphicsTier.Tier3 })
            {
                TierSettings pcTs = EditorGraphicsSettings.GetTierSettings(BuildTargetGroup.Standalone, tier);
                EditorGraphicsSettings.SetTierSettings(BuildTargetGroup.Android, tier, pcTs);
            }
            Debug.Log("[MU] TierSettings copiados de Standalone a Android");

            // Firma con la clave que prepara la CI / build local
            string ks = Environment.GetEnvironmentVariable("ANDROID_KEYSTORE_PATH");
            string kp = Environment.GetEnvironmentVariable("ANDROID_KEYSTORE_PASS");
            string ka = Environment.GetEnvironmentVariable("ANDROID_KEY_ALIAS");
            if (!string.IsNullOrEmpty(ks) && File.Exists(ks) && !string.IsNullOrEmpty(kp) && !string.IsNullOrEmpty(ka))
            {
                PlayerSettings.Android.keystoreName = ks;
                PlayerSettings.Android.keystorePass = kp;
                PlayerSettings.Android.keyaliasName = ka;
                PlayerSettings.Android.keyaliasPass = kp;
#if UNITY_2019_1_OR_NEWER
                PlayerSettings.Android.useCustomKeystore = true;
#endif
                Debug.Log("[MU] Firmando con keystore propio (alias " + ka + ")");
            }
            else Debug.LogWarning("[MU] Sin keystore: firma de depuración");

            // El LWRP del juego (2018) no carga en Unity 2021 (TypeLoadException RenderPipelineAsset).
            // Se usa el render clásico (Built-in) + PostProcessing 3.2.2 + shaders propios reconstruidos 1:1.
#if UNITY_2019_3_OR_NEWER
            GraphicsSettings.renderPipelineAsset = null;
            int q0 = QualitySettings.GetQualityLevel();
            for (int i = 0; i < QualitySettings.names.Length; i++) { QualitySettings.SetQualityLevel(i, false); QualitySettings.renderPipeline = null; }
            QualitySettings.SetQualityLevel(q0, false);
            AssetDatabase.SaveAssets();
            Debug.Log("[MU] Render pipeline quitado (render clásico)");
#endif

            // Incluir Title, Main, Continue al principio + TODAS las escenas de niveles (antes en Addressables)
            var coreScenes = new[] { "Assets/Scenes/Title.unity", "Assets/Scenes/Main.unity", "Assets/Scenes/Continue.unity" }
                .Where(File.Exists).ToList();
            var levelScenes = AssetDatabase.FindAssets("t:Scene", new[] { "Assets/Scenes" })
                .Select(AssetDatabase.GUIDToAssetPath)
                .Where(p => p.EndsWith(".unity", StringComparison.OrdinalIgnoreCase) && !coreScenes.Contains(p))
                .OrderBy(p => p, StringComparer.Ordinal)
                .ToList();
            string[] scenes = coreScenes.Concat(levelScenes).ToArray();
            bool generic = Environment.GetEnvironmentVariable("METALUNIT_GENERIC") == "1";
            PlayerSettings.Android.useAPKExpansionFiles = generic;
            if (generic)
            {
                ApplyPcTextureFormats();
                MakeBootScene();
                scenes = new[] { BootScene }.Concat(scenes).ToArray();
                Debug.Log("[MU] Modo APK genérica (split binary APK + OBB)");
            }
            EditorBuildSettings.scenes = scenes.Select(p => new EditorBuildSettingsScene(p, true)).ToArray();
            Debug.Log("[MU] Escenas totales: " + scenes.Length + " (core=" + coreScenes.Count + ", niveles=" + levelScenes.Count + ")");
            string outPath = Path.GetFullPath(Path.Combine(Application.dataPath, "../../build/MetalUnit.apk"));
            Directory.CreateDirectory(Path.GetDirectoryName(outPath));
            AssetDatabase.SaveAssets();
            BuildOptions buildOpts = generic ? BuildOptions.None : BuildOptions.CompressWithLz4HC;
            BuildReport r = BuildPipeline.BuildPlayer(scenes, outPath, BuildTarget.Android, buildOpts);
            Debug.Log("[MU] Resultado: " + r.summary.result + " errores=" + r.summary.totalErrors + " tamaño=" + r.summary.totalSize);
            foreach (var st in r.steps)
                foreach (var m in st.messages)
                    if (m.type == LogType.Error || m.type == LogType.Exception)
                    {
                        string c = (m.content ?? "").Replace("\r", "").Replace("\n", " | ");
                        Debug.Log("[MU-ERR] " + st.name + ": " + (c.Length > 400 ? c.Substring(0, 400) : c));
                    }
            EditorApplication.Exit(r.summary.result == BuildResult.Succeeded ? 0 : 1);
        }
        catch (Exception e)
        {
            Debug.LogError("[MU] Excepción: " + e);
            EditorApplication.Exit(1);
        }
    }
}

public class MetalUnitGradleManifestPostProcessor : UnityEditor.Android.IPostGenerateGradleAndroidProject
{
    public int callbackOrder { get { return 999; } }

    public void OnPostGenerateGradleAndroidProject(string path)
    {
        string[] manifests = new[]
        {
            Path.Combine(path, "src/main/AndroidManifest.xml"),
            Path.Combine(path, "../launcher/src/main/AndroidManifest.xml")
        };
        foreach (string mf in manifests)
        {
            if (!File.Exists(mf)) continue;
            string txt = File.ReadAllText(mf);
            string orig = txt;
            txt = txt.Replace("android:resizeableActivity=\"false\"", "android:resizeableActivity=\"true\"");
            txt = txt.Replace("android:screenOrientation=\"landscape\"", "android:screenOrientation=\"sensorLandscape\"");
            if (txt != orig)
            {
                File.WriteAllText(mf, txt);
                Debug.Log("[MU-MANIFEST] Patched resizeableActivity=true in " + mf);
            }
        }
    }
}
