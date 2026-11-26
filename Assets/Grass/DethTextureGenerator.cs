using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

[RequireComponent(typeof(Camera))]
public class DethTextureGenerator : MonoBehaviour
{
    public Shader depthTextureShader;
    private RenderTexture m_depthTexture;
    public RenderTexture depthTexture => m_depthTexture;
    public int m_depthTextureSize = 0;

    public int depthTextureSize
    {
        get
        {
            if (m_depthTextureSize == 0)
                m_depthTextureSize = Mathf.NextPowerOfTwo(Mathf.Max(Screen.width, Screen.height));
            return m_depthTextureSize;
        }
    }

    Material m_depthTextureMaterial;
    private const RenderTextureFormat m_depthTextureFormat = RenderTextureFormat.RHalf;
    private int m_depthTextureShaderID;

    void Start()
    {
        m_depthTextureMaterial = new Material(depthTextureShader);
        Camera.main.depthTextureMode |= DepthTextureMode.Depth;
        m_depthTextureShaderID = Shader.PropertyToID("_CameraDepthTexture");
        InitDepthTexture();
    }

    void InitDepthTexture()
    {
        if (m_depthTexture != null) return;
        m_depthTexture = new RenderTexture(depthTextureSize, depthTextureSize, 0, m_depthTextureFormat);
        m_depthTexture.autoGenerateMips = false;
        m_depthTexture.useMipMap = true;
        m_depthTexture.filterMode = FilterMode.Point;
        m_depthTexture.Create();
    }

    private void OnPostRender()
    {
        int w = m_depthTexture.width;
        int mipmapLevel = 0;
        RenderTexture currentRenderTexture = null;
        RenderTexture preRenderTexture = null;

        while (w > 8)
        {
            currentRenderTexture = RenderTexture.GetTemporary(w, w, 0, m_depthTextureFormat);
            currentRenderTexture.filterMode = FilterMode.Point;
            if (preRenderTexture == null)
            {
                Graphics.Blit(Shader.GetGlobalTexture(m_depthTextureShaderID), currentRenderTexture);
            }
            else
            {
                Graphics.Blit(preRenderTexture, currentRenderTexture, m_depthTextureMaterial);
                RenderTexture.ReleaseTemporary(preRenderTexture);
            }
            Graphics.CopyTexture(currentRenderTexture, 0, 0, m_depthTexture, 0, mipmapLevel);
            preRenderTexture = currentRenderTexture;
            w /= 2;
            mipmapLevel++;
        }
        RenderTexture.ReleaseTemporary(preRenderTexture);
    }

    private void OnDisable()
    {
        m_depthTexture?.Release();
        Destroy(m_depthTexture);
    }
}
