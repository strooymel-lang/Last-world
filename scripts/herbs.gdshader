shader_type canvas_item;
void vertex() {
    float phase = TIME * 2.1 + floor(VERTEX.x / 96.0) * 0.87;
    VERTEX.x += (1.0 - UV.y) * (sin(phase) + 0.35 * sin(phase * 2.3));
}
