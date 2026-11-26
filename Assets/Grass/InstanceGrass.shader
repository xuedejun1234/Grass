Shader "Unlit/InstanceGrass"
{
    Properties
    {
        _MainTex ("Texture", 2D) = "white" {}
        _MaskTex("_MaskTex", 2D) = "white" {}
        _AO("AO", 2D) = "white" {}
        _Metallic("Metallic", Range(0, 1)) = 0
        _Smoothness("Smoothness", Range(0, 1)) = 0
        _NormalMap("_NormalMap", 2D) = "bump" {}
        _ClipThreshold("_ClipThreshold", Range(0, 1)) = 0
        
        
        
        _MBWindDir("_MBWindDir", Range(0, 360)) = 0
        _MBWindDirOffset("_MBWindDirOffset", Range(0, 180)) = 20
        _MBAmplitude("MB Amplitude", Float) = 1.5
        _MBAmplitudeOffset("MB Amplitude Offset", Float) = 2
        _MBFrequency("MB Frequency", Float) = 1.11
        _MBFrequencyOffset("MB Frequency Offset", Float) = 0
        _MBPhase("MB Phase", Float) = 1
        _MBMaxHeight("MB Max Height", Float) = 0.02
        _MBDefaultBending("MB Default Bending", Float) = 0
        
        
        
        [NoScaleOffset]_NoiseTexture("NoiseTexture", 2D) = "bump" {}
        _NoiseTextureTilling("NoiseTextureTilling", Vector) = (1, 1, 1, 1)
        _NoisePannerSpeed("Noise Panner Speed", Vector) = (0.05, 0.03, 0, 0)
        
    }
    SubShader
    {
        Tags
        {
            "RenderPipeline" = "UniversalPipeline"
            "RenderType"="Opaque"
            "Queue"= "Geometry"
        }
        
        Cull Back
        ZWrite On
        
        HLSLINCLUDE
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"  
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            
            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);
            TEXTURE2D(_NoiseTexture);
            SAMPLER(sampler_NoiseTexture);
            
            TEXTURE2D(_AO);
            SAMPLER(sampler_AO);
            
            TEXTURE2D(_NormalMap);
            SAMPLER(sampler_NormalMap);
            
            
            
            TEXTURE2D(_MaskTex);
            SAMPLER(sampler_MaskTex);
            
            CBUFFER_START(UnityPerMaterial)
            
            float4 _MainTex_ST;
            float4 _MaskTex_ST;
            float4 _NoiseTextureTilling;
            float4 _NoisePannerSpeed;
            float _MBWindDir,_MBWindDirOffset;
            float _MBAmplitude,_MBAmplitudeOffset;
            float _MBFrequency, _MBFrequencyOffset;
            float _MBPhase;
            float _MBMaxHeight,_MBDefaultBending;
            float _Metallic, _Smoothness;
            float _ClipThreshold;
            CBUFFER_END
            
            struct appdata
            {
                float4 vertex : POSITION;
                float3 normalOS: NORMAL;
                float2 uv : TEXCOORD0;
                float4 tangentOS : TANGENT;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct DepthVaryings
            {
                float4 positionCS : SV_POSITION;
                float2 clipuv : TEXCOORD0;
            };
            
            #ifdef UNITY_PROCEDURAL_INSTANCING_ENABLED
            StructuredBuffer<float4x4> positionBuffer;
            #endif
            
            float3 RotateAroundAxis(float3 center, float3 original, float3 u, float angle)
			{
				float3 v = original - center;
                float s,c;
                sincos(angle, s, c);
                return center + c*v + (1.0 - c) * u * dot(u,v) + s * cross(u,v);
			}

            void setup(){}
            
            void GetGrassVertex(appdata i, out float3 positionWS, out float3 normalWS, out float3 tangentWS)
            {
                UNITY_SETUP_INSTANCE_ID(i);
                float4x4 objectToWorld = GetObjectToWorldMatrix();
                #ifdef UNITY_PROCEDURAL_INSTANCING_ENABLED
                    objectToWorld = positionBuffer[unity_InstanceID];
                #endif
                
                float3 rootWS = mul(objectToWorld, float4(0, 0, 0, 1)).xyz;
                float2 xz = rootWS.xz;
                
                float2 movingUV = xz * _NoiseTextureTilling.zw + 0.1 * _Time.y * _NoisePannerSpeed.xy;
                float movingNoise = SAMPLE_TEXTURE2D_LOD(_NoiseTexture, sampler_NoiseTexture, movingUV, 0).r;
                
                float staticNoise = SAMPLE_TEXTURE2D_LOD(_NoiseTexture, sampler_NoiseTexture, xz * _NoiseTextureTilling.xy, 0).r;
                
                float direction = radians(-(_MBWindDir + _MBWindDirOffset * (2.0 * movingNoise - 1.0)));
                float3 axisWS = float3(cos(direction), 0, sin(direction));
                float3x3 basis = (float3x3)objectToWorld;
                tangentWS = float4(normalize(mul(basis, i.tangentOS.xyz)),i.tangentOS.w);
                #ifdef UNITY_PROCEDURAL_INSTANCING_ENABLED
                    float3 axisOS = normalize(mul(axisWS, basis));
                normalWS = normalize(mul(basis, i.normalOS));
            #else
                float3 axisOS = TransformWorldToObjectDir(axisWS);
                normalWS = TransformObjectToWorldNormal(i.normalOS);
            #endif
                
                float amplitude = _MBAmplitude + _MBAmplitudeOffset * staticNoise;
                float frequency = _MBFrequency + _MBFrequencyOffset * staticNoise;
                float wave = sin((xz.x + xz.y + _Time.y * frequency) * _MBPhase);
                
                float3 positionOS = i.vertex.xyz;
                
                float y = positionOS.y; // 原来的第一个旋转中心仍然用它
                float distanceFromRoot = length(positionOS);
                float bendWeight = saturate(distanceFromRoot / max(_MBMaxHeight, 0.0001));
                float gust = smoothstep(0.3, 0.7, movingNoise);
                float angle = radians((gust * _MBAmplitude + wave + _MBDefaultBending) * bendWeight);
                // float angle = radians((amplitude * wave + _MBDefaultBending) * bendWeight);

                positionOS = RotateAroundAxis(float3(0, y, 0), positionOS, axisOS, angle);
                positionOS = RotateAroundAxis(float3(0, 0, 0), positionOS, axisOS, angle);
                
                
                // if (y >= 0.01)
                // {
                //     float heightWeight = y / max(_MBMaxHeight, 0.0001);
                //     float angle = radians((amplitude * wave + _MBDefaultBending) * heightWeight);
                //     
                //     positionOS = RotateAroundAxis(float3(0, y, 0), positionOS, axisOS, angle);
                //     positionOS = RotateAroundAxis(float3(0, 0, 0), positionOS, axisOS, angle);
                //     
                // }
                positionWS = mul(objectToWorld, float4(positionOS, 1)).xyz;
                
            }
            
            
        
        ENDHLSL
        
        
        Pass
        {
            Name"ForwardLit"
            Tags{ "LightMode" = "UniversalForwardOnly"}
            
            
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
            #pragma instancing_options procedural:setup
            
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT
            #pragma multi_compile_fog
            
            struct Varyings
            {
                float4 positionCS: SV_POSITION;
                float3 positionWS: TEXCOORD0;
                float3 normalWS : TEXCOORD1;
                float2 uv : TEXCOORD2;
                half4 fogAndVertexLight : TEXCOORD3;
                float4 shadowCoord : TEXCOORD4;
                float2 clipuv : TEXCOORD5;
                float3 tangentWS   : TEXCOORD6;
                float3 bitangentWS : TEXCOORD7;
            };
            
            Varyings vert(appdata i)
            {
                Varyings o =(Varyings)0;
                
                GetGrassVertex(i, o.positionWS, o.normalWS, o.tangentWS);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.uv = TRANSFORM_TEX(i.uv, _MainTex);
                o.clipuv = TRANSFORM_TEX(i.uv, _MaskTex);
                //影子,雾
                o.fogAndVertexLight = half4(ComputeFogFactor(o.positionCS.z), VertexLighting(o.positionWS, o.normalWS));
                #if defined(_MAIN_LIGHT_SHADOWS_SCREEN)
                    o.shadowCoord = ComputeScreenPos(o.positionCS);
                #else
                    o.shadowCoord = TransformWorldToShadowCoord(o.positionWS);
                #endif
                
                return  o;
            }
            
            half4 frag(Varyings i): SV_Target
            {
                float Mask = SAMPLE_TEXTURE2D(_MaskTex, sampler_MaskTex, i.clipuv).a;
                clip(Mask - _ClipThreshold);
                
                half3 normalTS = UnpackNormal(SAMPLE_TEXTURE2D(_NormalMap, sampler_NormalMap, i.uv));
                float3x3 tbn = float3x3(i.tangentWS, i.bitangentWS, i.normalWS);
                
                InputData lighting =(InputData)0;
                lighting.positionWS = i.positionWS;
                lighting.normalWS = normalize(mul(normalTS, tbn));
                lighting.viewDirectionWS = GetWorldSpaceNormalizeViewDir(i.positionWS);
                lighting.shadowCoord = i.shadowCoord;
                lighting.fogCoord = i.fogAndVertexLight.x;
                lighting.vertexLighting = i.fogAndVertexLight.yzw;
                lighting.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(i.positionCS);
                lighting.shadowMask = half4(1, 1, 1, 1);
                
                SurfaceData surface = (SurfaceData)0;
                surface.albedo = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv).rgb;
                surface.metallic = _Metallic;
                surface.smoothness = _Smoothness;
                surface.normalTS = half3(0, 0, 1);
                surface.occlusion = SAMPLE_TEXTURE2D(_AO, sampler_AO, i.uv);
                surface.alpha = 1;
                half4 color = UniversalFragmentPBR(lighting, surface);
                color.rgb = MixFog(color.rgb, lighting.fogCoord);
                
                
                return color;
            }
            
            
            

            ENDHLSL
        }
//影子Pass
        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ColorMask 0

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex ShadowVert
            #pragma fragment DepthFragment
            #pragma multi_compile_instancing
            #pragma instancing_options procedural:setup
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            float3 _LightDirection;
            float3 _LightPosition;

            
            DepthVaryings ShadowVert(appdata input)
            {
                float3 positionWS, normalWS, tangentWS;
                GetGrassVertex(input, positionWS, normalWS, tangentWS);

                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                    float3 lightDirectionWS = normalize(_LightPosition - positionWS);
                #else
                    float3 lightDirectionWS = _LightDirection;
                #endif

                float4 positionCS = TransformWorldToHClip(
                    ApplyShadowBias(positionWS, normalWS, lightDirectionWS));

                #if UNITY_REVERSED_Z
                    positionCS.z = min(positionCS.z, positionCS.w * UNITY_NEAR_CLIP_VALUE);
                #else
                    positionCS.z = max(positionCS.z, positionCS.w * UNITY_NEAR_CLIP_VALUE);
                #endif

                DepthVaryings o;
                o.positionCS = positionCS;
                o.clipuv = TRANSFORM_TEX(input.uv, _MaskTex);
                return o;
            }
            
            half4 DepthFragment(DepthVaryings i): SV_Target
            {
                float Mask = SAMPLE_TEXTURE2D(_MaskTex, sampler_MaskTex, i.clipuv).a;
                clip(Mask - _ClipThreshold);
                return  0;  
            }
        
            
            
            ENDHLSL
        }


        Pass
        {
            Name"DepthOnly"
            Tags{"LightMode" = "DepthOnly"}
            ColorMask 0
            
            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex DepthVert
            #pragma fragment DepthFragment
            #pragma multi_compile_instancing
            #pragma instancing_options procedural:setup
            
            float4 DepthVert(appdata i) : SV_POSITION
            {
                float3 positionWS, normalWS, tangentWS;
                GetGrassVertex(i, positionWS, normalWS, tangentWS);
                return TransformWorldToHClip(positionWS);
            }
            
            half4 DepthFragment(DepthVaryings i): SV_Target
            {
                
                return  0;  
            }
            
            
            
            ENDHLSL
            
        }


    

    }
}