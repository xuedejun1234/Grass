using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;

public class GrassGenerator : MonoBehaviour
{
    public Mesh grassMesh;
    public int subMeshIndex = 0;
    public Material grassMaterial;
    public int GrassCountPerRaw = 300;
    public DethTextureGenerator depthTextureGenerator;
    public ComputeShader compute;

    private int m_grassCount;
    private int kernel;
    private Camera mainCamera;
    
    ComputeBuffer argsBuffer;
    private ComputeBuffer grassMatrixBuffer;
    private ComputeBuffer cullResultBuffer;

    private uint[] args = new uint[] { 0, 0, 0, 0, 0 };

    private int cullResultBufferId, vpMatrixId, positionBufferId, hizTextureId;
    
    
    void Start()
    {
        m_grassCount = GrassCountPerRaw * GrassCountPerRaw;
        mainCamera = Camera.main;

        if (grassMesh != null)
        {
            args[0] = grassMesh.GetIndexCount(subMeshIndex);
            args[2] = grassMesh.GetIndexStart(subMeshIndex);
            args[3] = grassMesh.GetBaseVertex(subMeshIndex);
            
        }

        InitComputeBuffer();
        InitComputeShader();
        InitGrassPosition();
        Debug.Log($"草模型局部尺寸 (X, Y, Z): {grassMesh.bounds.size}");
    }

    void InitComputeShader()
    {
        kernel = compute.FindKernel("GrassCulling");
        compute.SetInt("grassCount", m_grassCount);
        compute.SetInt("depthTextureSize", depthTextureGenerator.depthTextureSize);
        compute.SetBool("isOpenGL", Camera.main.projectionMatrix.Equals(GL.GetGPUProjectionMatrix(Camera.main.projectionMatrix, false)));
        compute.SetBuffer(kernel, "grassMatrixBuffer", grassMatrixBuffer);
        Bounds meshBounds = grassMesh.bounds;
        compute.SetVector("boundMin", meshBounds.min);
        compute.SetVector("boundMax", meshBounds.max);
        cullResultBufferId = Shader.PropertyToID("cullResultBuffer");
        vpMatrixId = Shader.PropertyToID("vpMatrix");
        hizTextureId = Shader.PropertyToID("hizTexture");
        positionBufferId = Shader.PropertyToID("positionBuffer");
    }
    
    
    void InitComputeBuffer()
    {
        if (grassMatrixBuffer != null) return;
        argsBuffer = new ComputeBuffer(1, args.Length * sizeof(uint), ComputeBufferType.IndirectArguments);//间接绘制
        argsBuffer.SetData(args);
        grassMatrixBuffer = new ComputeBuffer(m_grassCount, sizeof(float) * 16);//通过索引直接读取
        cullResultBuffer = new ComputeBuffer(m_grassCount, sizeof(float) * 16, ComputeBufferType.Append);//保留结果
    }

    void InitGrassPosition()
    {
        const int padding = 2;
        int width = (100 - padding * 2);
        int widthStart = -width / 2;
        float step = (float)width / GrassCountPerRaw;
        Matrix4x4[] grassMatrix = new Matrix4x4[m_grassCount];
        for (int i = 0; i < GrassCountPerRaw; i++)//规定了世界空间下的位置
        {
            for (int j = 0; j < GrassCountPerRaw; j++)
            {
                float spacing = step;       // 保留你现在的种植间距
                float jitter = spacing * 0.45f; // 每株草可在格子内偏移

                Vector2 xz = new Vector2(
                    widthStart + spacing * i + UnityEngine.Random.Range(-jitter, jitter),
                    widthStart + spacing * j + UnityEngine.Random.Range(-jitter, jitter)
                );
                
                
                
                
                // Vector2 xz = new Vector2(widthStart + step * i * 2, widthStart + step * j * 2);
                Vector3 position = new Vector3(xz.x, GetGroundHeight(xz), xz.y);
                Quaternion rotation = Quaternion.Euler(-90f, UnityEngine.Random.Range(0f, 360f), 0f);

                grassMatrix[i * GrassCountPerRaw + j] = Matrix4x4.TRS(position, rotation, Vector3.one * 50);
                
            }
        }
        grassMatrixBuffer.SetData(grassMatrix);
    }

    float GetGroundHeight(Vector2 xz)
    {
        RaycastHit hit;
        if (Physics.Raycast(new Vector3(xz.x, 10, xz.y), Vector3.down, out hit, 20))
        {
            return hit.point.y;
        }
        return 0;
    }
    
    //每一颗草的位置
    //包围盒的位置
    
    void Update()
    {
        compute.SetTexture(kernel, hizTextureId, depthTextureGenerator.depthTexture);
        compute.SetMatrix(vpMatrixId, GL.GetGPUProjectionMatrix(mainCamera.projectionMatrix, false) * mainCamera.worldToCameraMatrix);
        cullResultBuffer.SetCounterValue(0);
        compute.SetBuffer(kernel, cullResultBufferId, cullResultBuffer);
        compute.Dispatch(kernel, 1 + m_grassCount / 640, 1, 1);//线程组数
        grassMaterial.SetBuffer(positionBufferId, cullResultBuffer);

        //获取实际要渲染的数量
        ComputeBuffer.CopyCount(cullResultBuffer, argsBuffer, sizeof(uint));
        Graphics.DrawMeshInstancedIndirect(grassMesh, subMeshIndex, grassMaterial, new Bounds(Vector3.zero, Vector3.one * 1000f), argsBuffer);
    }

    private void OnDisable()
    {
        grassMatrixBuffer.Release();
        grassMatrixBuffer = null;
        
        cullResultBuffer?.Release();
        cullResultBuffer = null;
        
        argsBuffer?.Release();
        argsBuffer = null;
    }
}
