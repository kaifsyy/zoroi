struct VertexOutput
{
    float4 position : SV_Position;
};

struct PushConstants
{
    float2 position;
    float2 size;
    float4 color;
};

[[vk::push_constant]]
PushConstants pc;

[shader("vertex")]
VertexOutput vertexMain(uint vertexID : SV_VertexID)
{
    float2 vertices[6] = {
        float2(0.0, 0.0),
        float2(1.0, 0.0),
        float2(1.0, 1.0),

        float2(0.0, 0.0),
        float2(1.0, 1.0),
        float2(0.0, 1.0)
    };

    float2 vertex = vertices[vertexID];

    VertexOutput output;
    output.position = float4(
        pc.position + vertex * pc.size,
        0.0,
        1.0
    );

    return output;
}
