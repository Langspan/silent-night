shader_type spatial;
varying vec3 p;
uniform float shade=1.;
instance uniform vec2 gait = vec2(0.0);
mat2 bend(float angle) {
    return mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
}
// The fore knee folds back and the hind hock folds forward during recovery.
void vertex(){
    p=VERTEX;
    if (gait.y > 0. && p.y < .83) {
        float hind=step(0.,p.z);
        float phase=gait.x+sign(p.x)*.58+hind*2.52;
        float hip=mix(-.35,.443,hind);
        vec2 joint=vec2(.42,hip+mix(-.008,.13,hind));
        vec2 root=vec2(.835,hip);
        mat2 fold=bend(gait.y*mix(-1.09,.89,hind)*(.5+.5*sin(phase))*(1.-smoothstep(.37,.5,p.y)));
        mat2 sweep=bend(gait.y*(.73*cos(phase)+mix(.19,-.19,hind))*(1.-smoothstep(.64,.83,p.y)));
        VERTEX.yz=root+sweep*(joint+fold*(p.yz-joint)-root);
        NORMAL.yz=sweep*fold*NORMAL.yz;
    }
}
void fragment(){
    float glaze=step(.68,COLOR.r)*step(.31,COLOR.g)*(1.-step(.172,COLOR.b));
    float grain=sin(975.*p.x+89.*p.y+45.*sin(p.z*36.))*sin(541.*p.z+99.*p.y);
    vec3 paint=COLOR.rgb*(.94+grain*.09);
    paint*=mix(shade,1.,smoothstep(.35,.88,COLOR.r));
    ROUGHNESS=.82-glaze*.56;
    METALLIC=glaze*.46;
    ALBEDO=paint;
    EMISSION=paint*vec3(.023,.026,.04);
    AO=.64+.36*smoothstep(.08,.85,p.y);
    RIM=.23;
    RIM_TINT=.65;
}
