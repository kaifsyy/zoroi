struct PushConstants
{
    float2 position;
    float2 size;
    float4 color;
};

[[vk::push_constant]]
PushConstants pc;

[shader("fragment")]
float4 fragmentMain() : SV_Target
{
    return pc.color;
}
