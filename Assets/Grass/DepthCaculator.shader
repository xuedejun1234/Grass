Shader "Unlit/DepthCaculator"
{
    Properties
    {
        [HideInInspector]_MainTex ("Texture", 2D) = "white" {}
    }
    SubShader
    {
        Tags
        {
            "RenderType"="Opaque"
        }
        LOD 100

        Pass
        {
            Cull Off
            ZWrite Off
            Ztest Always

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct v2f
            {
                float2 uv : TEXCOORD0;
                float4 vertex : SV_POSITION;
            };
            Texture2D _MainTex;
            sampler sampler_MainTex;
            float4 _MainTex_TexelSize;

            half CaculatorMipmapDepth(half2 uv)
            {
                float4 depth;
                float offset = _MainTex_TexelSize.x / 2;
                depth.x = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv);
                depth.y = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv + half2(0, offset));
                depth.z =  SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv + half2(offset, 0));
                depth.w = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, uv + half2(offset, offset));
                #if defined(UNITY_REVERSED_Z) //DX11
                    return min(min(depth.x, depth.y), min(depth.z, depth.w));
                #else// OpenGL
                    return max(max(depth.x, depth.y), max(depth.z, depth.w));
                #endif
            }

            v2f vert(appdata v)
            {
                v2f o;
                o.vertex = TransformObjectToHClip(v.vertex.xyz);
                o.uv = v.uv;

                return o;
            }

            half4 frag(v2f i) : SV_Target
            {
                half depth = CaculatorMipmapDepth(i.uv);
                return half4(depth, 0, 0, 1);
            }
            ENDHLSL
        }
    }
}
