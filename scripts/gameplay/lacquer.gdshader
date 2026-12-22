shader_type spatial;
varying vec3 local;
void vertex() {
    local=VERTEX;
}
void fragment() {
    vec3 p=local*1000.;
    float detail=1.-smoothstep(.55,2.8,length(fwidth(p)));
    float grain=sin(p.x*.76+1.6*sin(p.y*.08)+p.z*.5);
    float marks=sin(dot(floor(p*1.5),vec3(81.1,7.3,9.7)));
    float fleck=smoothstep(.92,1.,marks)*smoothstep(.93,1.,grain)*detail;
    float gold=step(.32,COLOR.r)*step(.18,COLOR.g)*(1.-step(.16,COLOR.b));
    vec3 paint=mix(COLOR.rgb,vec3(.27,.123,.053),fleck*.8);
    ALBEDO=paint*(.973+(.048*grain+.052*marks)*detail);
    ROUGHNESS=.50-.235*gold+detail*.052*grain;
    METALLIC=.69*gold;
    CLEARCOAT=mix(.32,.12,gold);
    CLEARCOAT_ROUGHNESS=.28;
    EMISSION=paint*vec3(.026,.021,.019);
    RIM=.08+.09*gold;
    RIM_TINT=.57;
}
