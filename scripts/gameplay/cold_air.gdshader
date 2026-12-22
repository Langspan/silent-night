shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
instance uniform float density=0.;
void vertex(){
    mat4 v=mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
    v[0].xyz*=length(MODEL_MATRIX[0].xyz);
    v[1].xyz*=length(MODEL_MATRIX[1].xyz);
    MODELVIEW_MATRIX=VIEW_MATRIX*v;
}
void fragment(){
    vec2 q=(UV-.5)*2.;
    q+=.057*sin(q.yx*12.+TIME*3.)+.065*sin(16.*q.yx-TIME*4.);
    ALPHA=density*(1.-smoothstep(.06,1.,length(q)));
    ALBEDO=vec3(.63,.74,.82);
}
