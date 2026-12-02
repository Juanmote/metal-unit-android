#!/usr/bin/env python3
"""Reconstrucción 1:1 de todos los shaders propios de Metal Unit para Android (OpenGL ES 3 / Built-in RP).
Idempotente: solo escribe un .shader si su contenido cambia (preserva Library/ShaderCache).
"""
import os, re, sys

HEADER = "// Reconstruido para Android (OpenGL ES 3) - Metal Unit\n"

COMMON_NOISE_AND_HUE = r"""
float mu_hash(float2 p) {
    return frac(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
}
float mu_vnoise(float2 uv) {
    float2 i = floor(uv);
    float2 f = frac(uv);
    f = f * f * (3.0 - 2.0 * f);
    float a = mu_hash(i);
    float b = mu_hash(i + float2(1.0, 0.0));
    float c = mu_hash(i + float2(0.0, 1.0));
    float d = mu_hash(i + float2(1.0, 1.0));
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}
float mu_simple_noise(float2 uv, float scale) {
    float t = 0.0;
    t += mu_vnoise(uv * (scale * 0.25)) * 0.5;
    t += mu_vnoise(uv * (scale * 0.5)) * 0.25;
    t += mu_vnoise(uv * scale) * 0.125;
    return t;
}
float3 mu_hue_deg(float3 rgb, float deg) {
    if (abs(deg) < 0.001) return rgb;
    float4 K = float4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    float4 P = lerp(float4(rgb.bg, K.wz), float4(rgb.gb, K.xy), step(rgb.b, rgb.g));
    float4 Q = lerp(float4(P.xyw, rgb.r), float4(rgb.r, P.yzx), step(P.x, rgb.r));
    float D = Q.x - min(Q.w, Q.y);
    float E = 1e-10;
    float3 hsv = float3(abs(Q.z + (Q.w - Q.y) / (6.0 * D + E)), D / (Q.x + E), Q.x);
    float h = hsv.x + deg / 360.0;
    hsv.x = (h < 0.0) ? (h + 1.0) : ((h > 1.0) ? (h - 1.0) : h);
    float4 K2 = float4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    float3 p = abs(frac(hsv.xxx + K2.xyz) * 6.0 - K2.www);
    return hsv.z * lerp(K2.xxx, saturate(p - K2.xxx), hsv.y);
}
"""

SHADERS = {}

SHADERS["ActorShader"] = HEADER + r'''Shader "ActorShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTexture", 2D) = "white" {}
        _Color ("TintColor", Color) = (1,1,1,1)
        _HitValue ("HitValue", Range(0, 1)) = 0
        _FadeValue ("FadeValue", Range(0, 1)) = 0
        Color_73A2391F ("FadeColor", Color) = (1,1,1,1)
        Vector1_65F07563 ("FadeColorDistance", Float) = 0.1
        Color_500F81B7 ("SlowEffectColor", Color) = (0.3,0.6,1,1)
        _SlowEffectValue ("SlowEffectValue", Float) = 0
        [NoScaleOffset] Texture2D_E166D9C7 ("FreezeTexture", 2D) = "white" {}
        Color_A2F281B ("FreezeEffectColor", Color) = (0.4,0.8,1,1)
        _FreezeEffectValue ("FreezeEffectValue", Range(0, 1)) = 0
        Vector1_6FBF4FD9 ("FreezeEffectSize", Float) = 1
        _StealthThreshold ("StealthEffectThreshold", Float) = 0.5
        _StealthEffectValue ("StealthEffectValue", Range(0, 1)) = 0
        Color_A8D3F63E ("StealthEffectColor", Color) = (0.2,0.4,0.8,1)
        _SimpleFade ("SimpleFade", Range(0, 1)) = 1
        _BurnEffectValue ("BurnEffectValue", Range(0, 1)) = 0
        Color_E048DF69 ("FuryEffectColor", Color) = (1,0.2,0.2,1)
        _FuryEffectValue ("FuryEffectValue", Float) = 0
        Color_B3F290B ("OutlineColor", Color) = (1,1,1,1)
        _OutlineThickness ("OutlineThickness", Float) = 0.01
        _OutlineValue ("OutlineValue", Float) = 0
        _TexSize ("TexSize", Vector) = (64,64,0,0)
        _HueValue ("HueValue", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _HitValue;
            float _FadeValue;
            fixed4 Color_73A2391F;
            float Vector1_65F07563;
            fixed4 Color_500F81B7;
            float _SlowEffectValue;
            sampler2D Texture2D_E166D9C7;
            fixed4 Color_A2F281B;
            float _FreezeEffectValue;
            float Vector1_6FBF4FD9;
            float _StealthThreshold;
            float _StealthEffectValue;
            fixed4 Color_A8D3F63E;
            float _SimpleFade;
            float _BurnEffectValue;
            fixed4 Color_E048DF69;
            float _FuryEffectValue;
            fixed4 Color_B3F290B;
            float _OutlineThickness;
            float _OutlineValue;
            float4 _TexSize;
            float _HueValue;

            struct appdata {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
                fixed4 color : COLOR;
            };
            struct v2f {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                float2 objPos : TEXCOORD1;
                fixed4 color : COLOR;
            };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.objPos = v.vertex.xy;
                o.color = v.color;
                return o;
            }

            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float3 col = mu_hue_deg(tex.rgb, _HueValue) * _Color.rgb * i.color.rgb;

                // Fade dissolve tint
                float fadeDist = max(Vector1_65F07563, 0.0001);
                float fadeCut = (1.0 - _FadeValue) / max(1.0 - Vector1_65F07563, 0.0001);
                float fadeBand = 1.0 - saturate((fadeCut - i.uv.y) / fadeDist);
                col = lerp(col, Color_73A2391F.rgb, fadeBand * step(0.001, _FadeValue));

                // Freeze overlay
                if (_FreezeEffectValue > 0.001) {
                    float fsz = max(Vector1_6FBF4FD9, 0.001);
                    float2 fuv = frac((i.objPos + 1000.0) / fsz);
                    fixed3 ftex = tex2D(Texture2D_E166D9C7, fuv).rgb;
                    float3 fcol = lerp(Color_A2F281B.rgb, col, ftex) + ftex * (_SinTime.w * 0.1 + 0.5);
                    col = lerp(col, saturate(fcol), _FreezeEffectValue);
                }

                // Slow + Fury noise tints
                float3 mult = float3(1.0, 1.0, 1.0);
                if (_SlowEffectValue > 0.001) {
                    float sn = clamp(mu_simple_noise(i.objPos * float2(3.0, 1.0) + float2(0.0, _Time.y * 0.5), 25.0) * 1.5, 0.25, 1.0);
                    mult *= lerp(float3(1,1,1), Color_500F81B7.rgb, sn * _SlowEffectValue);
                }
                if (_FuryEffectValue > 0.001) {
                    float fn = clamp(mu_simple_noise(i.objPos * float2(3.0, 1.0) + float2(0.0, -_Time.y * 1.5), 25.0) * 1.5, 0.25, 1.0);
                    mult *= lerp(float3(1,1,1), Color_E048DF69.rgb, fn * _FuryEffectValue);
                }
                col *= mult;

                // Burn pulse
                if (_BurnEffectValue > 0.001) {
                    float bs = sin(_Time.y * 10.0) + 1.0;
                    float3 burn = (bs * float3(-0.125, 0.125, 0.0) + float3(-0.25, 0.25, 1.0)) * _BurnEffectValue;
                    col = saturate(col - burn);
                }

                // Stealth tint
                col = lerp(col, Color_A8D3F63E.rgb, _StealthEffectValue);

                // Hit flash
                col = lerp(col, float3(1.0, 1.0, 1.0), _HitValue * 0.85);

                // Outline
                if (_OutlineValue > 0.001 && _OutlineThickness > 0.0) {
                    float aspect = (_TexSize.y > 0.001) ? (_TexSize.x / _TexSize.y) : 1.0;
                    float ox = _OutlineThickness;
                    float oy = _OutlineThickness * aspect;
                    float aSum = tex2D(_MainTex, i.uv + float2(ox, 0)).a
                               + tex2D(_MainTex, i.uv - float2(ox, 0)).a
                               + tex2D(_MainTex, i.uv + float2(0, oy)).a
                               + tex2D(_MainTex, i.uv - float2(0, oy)).a;
                    float isEdge = step(0.001, aSum) * step(0.01, 4.0 - aSum);
                    float pulse = (sin(_Time.y * 2.0) + 1.0) * 0.375 + 0.25;
                    col = lerp(col, Color_B3F290B.rgb, isEdge * pulse * _OutlineValue);
                }

                // Alpha (stealth + fade cut + simple fade)
                float lum = (tex.r + tex.g + tex.b) * 0.33333334;
                float stealthA = max(1.0 - _StealthEffectValue, (_StealthThreshold >= lum) ? (1.0 - lum) * 0.5 : 0.0);
                float fadeMask = (fadeCut >= i.uv.y) ? 1.0 : 0.0;
                float alpha = tex.a * i.color.a * _Color.a * stealthA * fadeMask * _SimpleFade * 0.999;
                return fixed4(col, alpha);
            }
            ENDCG
        }
    }
}
'''

SHADERS["TilemapShader"] = HEADER + r'''Shader "TilemapShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        Color_2055982E ("Tint", Color) = (0,1,0,1)
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 Color_2055982E;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                if (tex.a < 0.01) discard;
                return fixed4(Color_2055982E.rgb * i.color.rgb, 0.99 * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["PlantShader"] = HEADER + r'''Shader "PlantShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        Vector1_7993510 ("Amplitude", Range(0, 1)) = 0.1
        Vector1_5FF17837 ("Frequency", Range(0.1, 10)) = 1
        Vector1_18C62FCC ("Curve", Range(1, 10)) = 2
        _Color ("Color", Color) = (1,1,1,1)
        Vector1_3B43654E ("SwapPosition", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float Vector1_7993510;
            float Vector1_5FF17837;
            float Vector1_18C62FCC;
            fixed4 _Color;
            float Vector1_3B43654E;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; float phase : TEXCOORD1; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                float3 wp = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.phase = wp.x - v.vertex.x;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float sway = sin((i.phase + _Time.y) * Vector1_5FF17837);
                float t = saturate(lerp(i.uv.y, 1.0 - i.uv.y, Vector1_3B43654E));
                float bend = pow(max(t, 0.0001), Vector1_18C62FCC);
                float2 uv = float2(i.uv.x + sway * bend * Vector1_7993510, i.uv.y);
                fixed4 tex = tex2D(_MainTex, uv);
                if (tex.a < 0.001) discard;
                return fixed4(tex.rgb * _Color.rgb * i.color.rgb, 0.999 * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["ItemShader"] = HEADER + r'''Shader "ItemShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTexture", 2D) = "white" {}
        _GlowValue ("GlowValue", Range(0, 1)) = 0
        _FadeValue ("FadeValue", Range(0, 1)) = 1
        _PositionValue ("PositionValue", Range(0, 1)) = 0
        _MaxHeight ("MaxHeight", Float) = 1
        _Hue ("Hue", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _GlowValue;
            float _FadeValue;
            float _PositionValue;
            float _MaxHeight;
            float _Hue;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                float4 p = v.vertex;
                float d = _PositionValue - 0.5;
                p.y += (0.25 - d * d) * _MaxHeight * 4.0;
                o.pos = UnityObjectToClipPos(p);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                if (_FadeValue <= 0.001 || _FadeValue * 0.999 - (1.0 - tex.a) < 0.0) discard;
                float3 col = mu_hue_deg(tex.rgb + _GlowValue, _Hue) * i.color.rgb;
                return fixed4(col, _FadeValue * 0.999 * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["EffectShader"] = HEADER + r'''Shader "EffectShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        _Color ("Color", Color) = (1,1,1,1)
        _Alpha ("Alpha", Range(0, 1)) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend One One

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            float _Alpha;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                if (tex.a < 0.001) discard;
                return fixed4(_Color.rgb * _Alpha * i.color.rgb * tex.a, 0.999);
            }
            ENDCG
        }
    }
}
'''

SHADERS["PortraitShader"] = HEADER + r'''Shader "PortraitShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _FadeValue ("FadeValue", Range(0, 1)) = 1
        _RandomSeed ("RandomSeed", Float) = 0
        Vector1_503C70C ("PixelNoiseSize", Float) = 0.05
        Vector1_A351FE18 ("UseAlpha", Float) = 1
        _InjectedTime ("InjectedTime", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _FadeValue;
            float _RandomSeed;
            float Vector1_503C70C;
            float Vector1_A351FE18;
            float _InjectedTime;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float ps = max(Vector1_503C70C, 0.001);
                float tstep = mu_hash(floor(_InjectedTime * 4.0).xx + _RandomSeed);
                float2 q = floor((i.uv + tstep * 100.0) / ps) * ps;
                float n = mu_simple_noise(q, 214.0);
                float mask = step(1.0 - _FadeValue, n);
                float a = (Vector1_A351FE18 > 0.5) ? (tex.a * mask * _FadeValue) : (tex.a * mask);
                return fixed4(tex.rgb * i.color.rgb, a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["RedAlertShader"] = HEADER + r'''Shader "RedAlertShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _FadeValue ("FadeValue", Range(0, 1)) = 1
        _RandomSeed ("RandomSeed", Float) = 0
        Vector1_503C70C ("PixelNoiseSize", Range(0.0, 0.1)) = 0.01
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend One One

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                // Exact PC DXBC formula: pulsing red alarm glow from bottom edge (never samples _MainTex!)
                float yInv = 1.0 - i.uv.y;
                float pulse = _SinTime.w * 0.2 + 0.4;
                float glow = yInv * yInv * pulse;
                return fixed4(glow, 0.0, 0.0, 1.0);
            }
            ENDCG
        }
    }
}
'''

SHADERS["ScrollShader"] = HEADER + r'''Shader "ScrollShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        Vector2_C356412D ("ScrollSpeed", Vector) = (0,0,0,0)
        _InjectedTime ("InjectedTime", Float) = 0
        _IsTimeInjected ("IsTimeInjected", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 Vector2_C356412D;
            float _InjectedTime;
            float _IsTimeInjected;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float t = lerp(_Time.y, _InjectedTime, _IsTimeInjected);
                float2 uv = frac(i.uv + Vector2_C356412D.xy * t);
                fixed4 tex = tex2D(_MainTex, uv);
                if (tex.a < 0.001) discard;
                return fixed4(tex.rgb * i.color.rgb, tex.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["HpShader"] = HEADER + r'''Shader "HpShader"
{
    Properties {}
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            struct appdata { float4 vertex : POSITION; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 objPos : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.objPos = v.vertex.xy;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float2 uv = i.objPos * 0.01 + float2(-_Time.y * 0.1, 0.0);
                float n = mu_simple_noise(uv, 32.0);
                float3 col = float3(0.764151, 0.0, 0.0) - n * 0.5;
                return fixed4(saturate(col), i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["MinimapShader"] = HEADER + r'''Shader "MinimapShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        Vector1_6DB3E218 ("MaskHeight", Range(0, 1)) = 1
        _Stencil ("Stencil", Float) = 0
        _StencilOp ("StencilOp", Float) = 0
        _StencilComp ("StencilComp", Float) = 8
        _StencilWriteMask ("StencilWriteMask", Float) = 255
        _StencilReadMask ("StencilReadMask", Float) = 255
        _ColorMask ("ColorMask", Float) = 15
        Color_DDE0253B ("OutlineColor", Color) = (1,1,1,1)
        Color_3DE4E72F ("InnerColor", Color) = (0.3,0.6,1,1)
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Stencil
        {
            Ref [_Stencil]
            Comp [_StencilComp]
            Pass [_StencilOp]
            ReadMask [_StencilReadMask]
            WriteMask [_StencilWriteMask]
        }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha
        ColorMask [_ColorMask]

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float Vector1_6DB3E218;
            fixed4 Color_DDE0253B;
            fixed4 Color_3DE4E72F;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float3 col = lerp(Color_3DE4E72F.rgb, Color_DDE0253B.rgb, step(0.5, tex.r)) * i.color.rgb;
                float mask = step(i.uv.y, Vector1_6DB3E218);
                return fixed4(col, saturate(tex.a * mask * i.color.a));
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/BloodShader"] = HEADER + r'''Shader "Shader Graphs/BloodShader"
{
    Properties {}
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Back
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float3 worldPos : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float n = mu_simple_noise(i.worldPos.xy, 56.8);
                float3 col = lerp(float3(0.35, 0.0, 0.0), float3(0.75, 0.02, 0.02), n) * i.color.rgb;
                return fixed4(col, i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/UIItemShader"] = HEADER + r'''Shader "Shader Graphs/UIItemShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _Hue ("Hue", Float) = 0
        _Tint ("Tint", Color) = (1,1,1,1)
        _Flash ("Flash", Float) = 0
        _Broken ("Broken", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _Hue;
            fixed4 _Tint;
            float _Flash;
            float _Broken;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float3 col = mu_hue_deg(tex.rgb, _Hue) * _Tint.rgb * i.color.rgb;
                if (_Broken > 0.001) {
                    float g = dot(col, float3(0.299, 0.587, 0.114));
                    float n = mu_simple_noise(i.uv, 18.5);
                    col = lerp(col, float3(g, g, g) * (0.4 + 0.4 * n), saturate(_Broken));
                }
                col = lerp(col, float3(1.0, 1.0, 1.0), saturate(_Flash));
                return fixed4(col, tex.a * _Tint.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/WeaponShader"] = HEADER + r'''Shader "Shader Graphs/WeaponShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        _Shine ("Shine", Range(0, 1)) = 0
        Vector1_C94A7CA3 ("ShakeStrength", Float) = 0
        _IsShaking ("IsShaking", Float) = 0
        _Hue ("Hue", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _Shine;
            float Vector1_C94A7CA3;
            float _IsShaking;
            float _Hue;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                float4 p = v.vertex;
                if (_IsShaking > 0.5) {
                    p.x += sin(_Time.y * 60.0) * Vector1_C94A7CA3 * 0.05;
                }
                o.pos = UnityObjectToClipPos(p);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float3 col = mu_hue_deg(tex.rgb, _Hue) * i.color.rgb;
                col = lerp(col, float3(1.0, 1.0, 1.0), saturate(_Shine));
                return fixed4(col, tex.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/CutsceneShader"] = HEADER + r'''Shader "Shader Graphs/CutsceneShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _Saturation ("Saturation", Float) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _Saturation;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv) * i.color;
                float lum = dot(tex.rgb, float3(0.2126729, 0.7151522, 0.0721750));
                float3 col = lerp(float3(lum, lum, lum), tex.rgb, _Saturation);
                return fixed4(col, tex.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/FixedInteractionShader"] = HEADER + r'''Shader "Shader Graphs/FixedInteractionShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        _FrameCount ("FrameCount", Vector) = (2,3,0,0)
        _Period ("Period", Float) = 8
        _Speed ("Speed", Float) = 0.25
        _Offset ("Offset", Float) = 0
        _RayWidth ("RayWidth", Range(0, 1)) = 0.5
        _RayStrength ("RayStrength", Float) = 1
        _AlphaStrength ("AlphaStrength", Range(0, 1)) = 1
        _BaseShine ("BaseShine", Float) = 0.25
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 _FrameCount;
            float _Period;
            float _Speed;
            float _Offset;
            float _RayWidth;
            float _RayStrength;
            float _AlphaStrength;
            float _BaseShine;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv) * i.color;
                float2 fc = max(_FrameCount.xy, float2(1.0, 1.0));
                float2 cellUv = frac(i.uv * fc);
                float period = max(_Period, 0.1);
                float phase = frac(_Time.y * _Speed + _Offset) * period - period * 0.5;
                float diag = cellUv.x + cellUv.y * 0.5;
                float w = max(1.0 - _RayWidth, 0.05);
                float ray = smoothstep(w, 0.0, abs(diag - phase)) * _RayStrength * _AlphaStrength;
                return fixed4(tex.rgb + _BaseShine * tex.a + ray * tex.a, tex.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/RuinWeaponShader"] = HEADER + r'''Shader "Shader Graphs/RuinWeaponShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _ActiveValue ("ActiveValue", Float) = 0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _ActiveValue;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv) * i.color;
                float3 glow = float3(0.4, 0.8, 1.0) * saturate(_ActiveValue) * 0.6;
                return fixed4(tex.rgb + glow, tex.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/SliceShader"] = HEADER + r'''Shader "Shader Graphs/SliceShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        _IsTopHalf ("IsTopHalf", Float) = 1
        _Corners ("Corners", Vector) = (0,0.5,1,0.5)
        _Fade ("Fade", Float) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _IsTopHalf;
            float4 _Corners;
            float _Fade;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv) * i.color;
                float cutY = lerp(_Corners.y, _Corners.w, i.uv.x);
                float side = (_IsTopHalf > 0.5) ? step(cutY, i.uv.y) : step(i.uv.y, cutY);
                if (side < 0.5) discard;
                return fixed4(tex.rgb, tex.a * saturate(_Fade));
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/WebShader"] = HEADER + r'''Shader "Shader Graphs/WebShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _BurnPoint ("BurnPoint", Vector) = (0.5,0.5,0,0)
        _Progress ("Progress", Range(0, 1)) = 0
        _Spread ("Spread", Float) = 1
        _XTile ("XTile", Float) = 1
        _YTile ("YTile", Float) = 1
        _Spawn ("Spawn", Range(0, 1)) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 _BurnPoint;
            float _Progress;
            float _Spread;
            float _XTile;
            float _YTile;
            float _Spawn;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float2 uv = float2(i.uv.x * max(_XTile, 1.0), i.uv.y * max(_YTile, 1.0));
                fixed4 tex = tex2D(_MainTex, uv) * i.color;
                float d = distance(i.uv, _BurnPoint.xy) + mu_simple_noise(i.uv, 16.0) * 0.25;
                float burnMask = step(_Progress * max(_Spread, 0.5), d);
                float edge = smoothstep(0.08, 0.0, abs(d - _Progress * max(_Spread, 0.5))) * step(0.001, _Progress);
                float3 col = lerp(tex.rgb, float3(1.0, 0.45, 0.1), edge);
                return fixed4(col, tex.a * burnMask * _Spawn);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/WaterShader"] = HEADER + r'''Shader "Shader Graphs/WaterShader"
{
    Properties
    {
        _SineSpeed ("SineSpeed", Float) = 1
        _SineLeagth ("SineLeagth", Float) = 1
        _SineAmp ("SineAmp", Float) = 0.1
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        _Color ("Color", Color) = (1,0.839,0,1)
        Vector1_531CC316 ("WaterSpeed", Float) = 0.1
        _WaterStrenth ("WaterStrenth", Range(0, 2)) = 1
        [NoScaleOffset] _Texture2DAsset_333BEA7A_Out ("Texture2D", 2D) = "white" {}
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Back
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            sampler2D _Texture2DAsset_333BEA7A_Out;
            float _SineSpeed;
            float _SineLeagth;
            float _SineAmp;
            fixed4 _Color;
            float Vector1_531CC316;
            float _WaterStrenth;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                float4 p = v.vertex;
                p.y += sin(p.x * _SineLeagth + _Time.y * _SineSpeed) * _SineAmp;
                o.pos = UnityObjectToClipPos(p);
                o.uv = v.uv;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float2 distUv = float2(i.uv.x + _Time.y * Vector1_531CC316, i.uv.y);
                fixed4 n = tex2D(_Texture2DAsset_333BEA7A_Out, distUv);
                float2 uv = i.uv + (n.rg - 0.5) * (_WaterStrenth * 0.2);
                fixed4 tex = tex2D(_MainTex, uv);
                return fixed4(tex.rgb * _Color.rgb * i.color.rgb, _Color.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/reflectShader"] = HEADER + r'''Shader "Shader Graphs/reflectShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        Vector1_4CC5BCBE ("waterspeed", Float) = 0.1
        Vector2_E41E019E ("StoneTextureTiling", Vector) = (1,1,0,0)
        [NoScaleOffset] Texture2D_1F52C747 ("StoneTexture", 2D) = "white" {}
        Vector1_2A41830B ("reflectionStrenth", Range(0, 2)) = 1
        [NoScaleOffset] _SampleTexture2D_F26FA070_Texture ("Texture2D", 2D) = "white" {}
    }
    SubShader
    {
        Tags { "Queue"="Geometry" "RenderType"="Opaque" "IgnoreProjector"="True" }
        Cull Off
        ZWrite On
        Blend One Zero

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            sampler2D Texture2D_1F52C747;
            sampler2D _SampleTexture2D_F26FA070_Texture;
            float Vector1_4CC5BCBE;
            float4 Vector2_E41E019E;
            float Vector1_2A41830B;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 mainTex = tex2D(_MainTex, i.uv);
                if (mainTex.a < 0.001) discard;
                float shift = _Time.y * Vector1_4CC5BCBE + sin(i.uv.y * 12.0) * 0.05;
                fixed3 stone = tex2D(Texture2D_1F52C747, i.uv * 0.5 + shift).rgb + Vector1_2A41830B * 0.104166664;
                float2 ovUv = (i.uv + float2(0.1728, 0.38)) * float2(0.78125, 0.61728394);
                fixed3 ov = tex2D(_SampleTexture2D_F26FA070_Texture, ovUv).rgb;
                fixed3 blend = lerp(stone, max(stone, ov), 0.42);
                return fixed4(mainTex.rgb * blend * 2.0 * i.color.rgb, 1.0);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/ChromaShader"] = HEADER + r'''Shader "Shader Graphs/ChromaShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        Vector1_7053C2C3 ("RedValue", Range(0, 1)) = 1
        _Alpha ("Alpha", Range(0, 1)) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend One One

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float Vector1_7053C2C3;
            float _Alpha;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float invLum = dot(1.0 - tex.rgb, float3(0.2126729, 0.7151522, 0.0721750));
                float3 tint = float3(invLum * Vector1_7053C2C3, invLum * (1.0 - Vector1_7053C2C3), invLum * (1.0 - Vector1_7053C2C3));
                float a = invLum * tex.a;
                return fixed4(tint * a * _Alpha * i.color.rgb, a * _Alpha * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/DeathShader"] = HEADER + r'''Shader "Shader Graphs/DeathShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        _Fade ("Fade", Range(0, 1)) = 0
        Vector1_334326A5 ("StartOffset", Float) = 0.333
        Color_4E5AA6AF ("Edge Color", Color) = (1,0.2,0.2,1)
        Vector1_CE495E65 ("Edge Width", Float) = 0.01
        Vector1_A0C5103 ("Noise Scale", Float) = 50
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float _Fade;
            float Vector1_334326A5;
            fixed4 Color_4E5AA6AF;
            float Vector1_CE495E65;
            float Vector1_A0C5103;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float n = mu_simple_noise(i.uv, max(Vector1_A0C5103, 1.0));
                float isEdge = step(n, _Fade + Vector1_CE495E65) * step(0.001, _Fade);
                float3 col = (tex.rgb + Color_4E5AA6AF.rgb * isEdge) * i.color.rgb;
                float cut = (_Fade * (_Fade - Vector1_334326A5) + Vector1_334326A5) * 2.0 - 1.0;
                float mask = smoothstep(0.0, 0.5, n - cut);
                return fixed4(col, tex.a * mask * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/Hologram"] = HEADER + r'''Shader "Shader Graphs/Hologram"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
        Color_2FC7DC01 ("Color", Color) = (0.4,0.85,1,1)
        Vector1_85A8F5C2 ("GlitchSpeed", Float) = 1
        Vector1_33FF646C ("GlitchScale", Float) = 10
        Vector1_E5DD881C ("GlitchStrength", Float) = 0.5
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 Color_2FC7DC01;
            float Vector1_85A8F5C2;
            float Vector1_33FF646C;
            float Vector1_E5DD881C;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float gn = mu_vnoise(float2(i.uv.y * Vector1_33FF646C, _Time.y * Vector1_85A8F5C2)) - 0.5;
                float2 uv = i.uv + float2(-0.1, -0.1) * (gn * Vector1_E5DD881C);
                fixed4 tex = tex2D(_MainTex, uv);
                if (tex.a < 0.001) discard;
                return fixed4(Color_2FC7DC01.rgb * tex.rgb * i.color.rgb, tex.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/PortalShader"] = HEADER + r'''Shader "Shader Graphs/PortalShader"
{
    Properties
    {
        Vector1_E107812C ("TwirlStrength", Float) = 10
        Vector1_4DE89E45 ("Scale", Float) = 2.5
        [NoScaleOffset] _MainTex ("Mask", 2D) = "white" {}
        Color_421C3892 ("Color", Color) = (1,0.3,0.9,1)
        Vector1_75342910 ("AmountPower", Float) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
''' + COMMON_NOISE_AND_HUE + r'''
            sampler2D _MainTex;
            float4 _MainTex_ST;
            float Vector1_E107812C;
            float Vector1_4DE89E45;
            fixed4 Color_421C3892;
            float Vector1_75342910;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float2 d = i.uv - 0.5;
                float ang = length(d) * Vector1_E107812C;
                float s = sin(ang), c = cos(ang);
                float2 tuv = float2(c * d.x - s * d.y, s * d.x + c * d.y) + 0.5 + _Time.y * 0.5;
                float n = mu_simple_noise(tuv, max(Vector1_4DE89E45 * 4.0, 1.0));
                float amt = pow(max(n, 0.001), Vector1_75342910);
                fixed4 mask = tex2D(_MainTex, i.uv);
                return fixed4(Color_421C3892.rgb * amt * i.color.rgb, saturate(n * mask.a * i.color.a));
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/PowerLineShader"] = HEADER + r'''Shader "Shader Graphs/PowerLineShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("Texture2D", 2D) = "white" {}
        Vector2_76DE8DD6 ("Direction", Vector) = (1,0,0,0)
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            float4 Vector2_76DE8DD6;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; float2 worldXY : TEXCOORD1; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.worldXY = mul(unity_ObjectToWorld, v.vertex).xy;
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                float w = (sin((dot(i.worldXY, Vector2_76DE8DD6.xy) + _Time.y * 2.0) * 10.0) + 1.0) * 0.5;
                return fixed4(w * i.color.r, 0.0, 0.0, i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/RogueBombShader"] = HEADER + r'''Shader "Shader Graphs/RogueBombShader"
{
    Properties
    {
        [NoScaleOffset] _MainTex ("MainTex", 2D) = "white" {}
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 tex = tex2D(_MainTex, i.uv);
                float flash = (sin(_Time.y * 10.0) + 1.0) * 0.25;
                float3 col = lerp(tex.rgb, float3(1.0, 1.0, 1.0), flash) * i.color.rgb;
                return fixed4(col, tex.a * i.color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Shader Graphs/DebugExplosionShader"] = HEADER + r'''Shader "Shader Graphs/DebugExplosionShader"
{
    Properties
    {
        _Color ("Color", Color) = (1,0.2,0.2,0.35)
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Off
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            fixed4 _Color;
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; };
            v2f vert(appdata v) { v2f o; o.pos = UnityObjectToClipPos(v.vertex); o.uv = v.uv; return o; }
            fixed4 frag(v2f i) : SV_Target {
                float d = length(i.uv - 0.5) * 2.0;
                return fixed4(_Color.rgb, step(d, 1.0) * _Color.a);
            }
            ENDCG
        }
    }
}
'''

SHADERS["Lightweight Render Pipeline/Unlit"] = HEADER + r'''Shader "Lightweight Render Pipeline/Unlit"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _Color ("Color", Color) = (1,1,1,1)
        _Cutoff ("AlphaCutout", Range(0.0, 1.0)) = 0.5
        _SrcBlend ("Src", Float) = 1.0
        _DstBlend ("Dst", Float) = 0.0
        _ZWrite ("ZWrite", Float) = 1.0
        _Cull ("Cull", Float) = 2.0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "IgnoreProjector"="True" }
        Blend [_SrcBlend] [_DstBlend]
        ZWrite [_ZWrite]
        Cull [_Cull]

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                return tex2D(_MainTex, i.uv) * _Color * i.color;
            }
            ENDCG
        }
    }
}
'''

SHADERS["Lightweight Render Pipeline/Particles/Unlit"] = HEADER + r'''Shader "Lightweight Render Pipeline/Particles/Unlit"
{
    Properties
    {
        _MainTex ("Albedo", 2D) = "white" {}
        _Color ("Color", Color) = (1,1,1,1)
        _Cutoff ("Alpha Cutoff", Range(0.0, 1.0)) = 0.5
        _EmissionColor ("Color", Color) = (0,0,0,1)
        _EmissionMap ("Emission", 2D) = "white" {}
        _SrcBlend ("__src", Float) = 5.0
        _DstBlend ("__dst", Float) = 10.0
        _ZWrite ("__zw", Float) = 0.0
        _Cull ("__cull", Float) = 0.0
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "IgnoreProjector"="True" "RenderType"="Transparent" "PreviewType"="Plane" }
        Blend [_SrcBlend] [_DstBlend]
        ZWrite [_ZWrite]
        Cull [_Cull]

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            float4 _MainTex_ST;
            fixed4 _Color;
            fixed4 _EmissionColor;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; fixed4 color : COLOR; };

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = TRANSFORM_TEX(v.uv, _MainTex);
                o.color = v.color;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                fixed4 c = tex2D(_MainTex, i.uv) * _Color * i.color;
                c.rgb += _EmissionColor.rgb * c.a;
                return c;
            }
            ENDCG
        }
    }
}
'''

FOREST_WATER_SHADER = HEADER + r'''Shader "Shader Graphs/WaterShader"
{
    Properties
    {
        [NoScaleOffset] Texture2D_A7CC9A9B ("RenderTexture", 2D) = "white" {}
        Vector1_F928744C ("WaterSpeed", Float) = 0.15
        [NoScaleOffset] Texture2D_200A1412 ("WaterTextureTitling", 2D) = "white" {}
        Vector1_4E2B9A27 ("WaterRefelectStrenth", Range(0, 2)) = 1
    }
    SubShader
    {
        Tags { "Queue"="Transparent" "RenderType"="Transparent" "IgnoreProjector"="True" }
        Cull Back
        ZWrite Off
        Blend SrcAlpha OneMinusSrcAlpha

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            sampler2D Texture2D_A7CC9A9B;
            sampler2D Texture2D_200A1412;
            float Vector1_F928744C;
            float Vector1_4E2B9A27;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; };

            float fw_hash(float2 p) {
                p = frac(p * 0.3183099 + float2(0.71, 0.113));
                p *= 17.0;
                return frac(p.x * p.y * (p.x + p.y));
            }
            float fw_noise(float2 p) {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                float a = fw_hash(i);
                float b = fw_hash(i + float2(1.0, 0.0));
                float c = fw_hash(i + float2(0.0, 1.0));
                float d = fw_hash(i + float2(1.0, 1.0));
                return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
            }

            v2f vert(appdata v) {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.uv;
                return o;
            }
            fixed4 frag(v2f i) : SV_Target {
                // Exact PC DXBC formula for ForestWater/WaterShader (path_id -5271542767631846597):
                // Gradient noise (scale 3.5) + time scroll -> sample WaterTextureTitling -> distort RenderTexture reflection
                float nval = fw_noise(i.uv * 3.5);
                float2 nuv = i.uv + (_Time.y * Vector1_F928744C + nval);
                float disp = saturate(tex2D(Texture2D_200A1412, nuv).r - 0.5) * (Vector1_4E2B9A27 * 0.005);
                float2 ruv = float2(i.uv.x + disp, 1.0 - i.uv.y);
                fixed3 refCol = tex2D(Texture2D_A7CC9A9B, ruv).rgb;
                return fixed4(refCol + fixed3(0.0, 0.3197417, 0.4716981), 0.4);
            }
            ENDCG
        }
    }
}
'''

def main():
    proj = sys.argv[1] if len(sys.argv) > 1 else "."
    assets = os.path.join(proj, "Assets")
    rx = re.compile(r'^\s*Shader\s+"([^"]+)"', re.M)
    written = skipped = unmatched = 0
    for root, _, files in os.walk(assets):
        for fn in files:
            if not fn.endswith(".shader"):
                continue
            p = os.path.join(root, fn)
            txt = open(p, encoding="utf-8", errors="ignore").read()
            m = rx.search(txt)
            if not m:
                continue
            sname = m.group(1)
            norm_p = p.replace("\\", "/")
            if norm_p.endswith("ForestWater/WaterShader.shader"):
                new_txt = FOREST_WATER_SHADER
            elif sname in SHADERS:
                new_txt = SHADERS[sname]
            else:
                new_txt = None
            if new_txt is not None:
                if txt == new_txt:
                    skipped += 1
                else:
                    open(p, "w", encoding="utf-8").write(new_txt)
                    written += 1
            elif "DummyShaderTextExporter" in txt:
                unmatched += 1
                print(f"[MU-SHADER] SIN REEMPLAZO: {sname} ({p})")
    print(f"[MU-SHADER] Reconstruidos: {written} escritos, {skipped} sin cambios (cache intacta), {unmatched} dummy restantes")

if __name__ == "__main__":
    main()
