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
// Work in the undeformed coat so the short guard hairs move with the leg.
float noise(vec3 v) {
    vec3 a=fract(v*.1031);
    a+=dot(a,a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}
float tuft(vec3 x) {
    vec3 c=floor(x);
    vec3 t=fract(x);
    t=t*t*(3.-2.*t);
    return mix(mix(mix(noise(c),noise(c+vec3(1,0,0)),t.x),
        mix(noise(c+vec3(0,1,0)),noise(c+vec3(1,1,0)),t.x),t.y),
        mix(mix(noise(c+vec3(0,0,1)),noise(c+vec3(1,0,1)),t.x),
        mix(noise(c+vec3(0,1,1)),noise(c+vec3(1)),t.x),t.y),t.z);
}
void fragment(){
    float metal=1.-step(.09,abs(COLOR.a-.6));
    float eyes=1.-step(.3,COLOR.a);
    float fur=step(.9,COLOR.a);
    float leather=1.-step(.09,abs(COLOR.a-.4));
    vec3 coat=COLOR.rgb;
    float g=noise(floor(p*350.))-.5;
    float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
    if(fur>.5) {
        vec3 track=vec3(p.x,p.y*.28,p.z+p.y*.42);
        float broad=tuft(track*38.)-.5;
        float hair=(tuft(track*vec3(431.,202.,416.)+broad*2.)-.5)
            *(1.-smoothstep(.003,.012,length(fwidth(p))));
        float cream=smoothstep(.28,.61,coat.g);
        coat*=mix(.94*shade,.78,cream)*(.97+.31*broad+.48*hair);
        coat*=mix(vec3(.76,.65,.53),vec3(1.),smoothstep(.76,1.39,p.y)*cream+1.-cream);
        // Variation of the wool tips along the silhouette.
        NORMAL=normalize(NORMAL+vec3(.052*hair,.105*hair,.04*broad));
    }
    float base=mix(.59,.88,fur);
    base=mix(base,.40,leather);
    base=mix(base,.245,metal);
    ROUGHNESS=mix(base,.13,eyes)+.059*g;
    METALLIC=.78*metal;
    CLEARCOAT=.16*leather+.38*eyes+.19*metal;
    CLEARCOAT_ROUGHNESS=.22;
    ALBEDO=coat*(1.+.055*g);
    EMISSION=coat*(vec3(.012,.017,.025)+metal*.047)+vec3(.06,.085,.115)*edge*eyes;
    AO=.78+.22*smoothstep(.0,.7,p.y);
    RIM=.09+.32*fur+.09*metal;
    RIM_TINT=.72;
}
