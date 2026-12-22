shader_type spatial;

// Fire the gold decoration into the spinning sphere, under a clear coat.
varying vec3 sphere;
void vertex() {
    sphere = VERTEX;
}
float band(float d, float w, float aa) {
    return 1.0-smoothstep(w-aa,w+aa,abs(d));
}
void fragment() {
    vec3 s=normalize(sphere);
    float a=atan(s.z,s.x+.000001);
    float y=abs(s.y);
    float aa=clamp(length(fwidth(s))*.47,.001,.09);
    float sharp=1.-smoothstep(.02,.078,aa);
    float arc=abs(fract(a*1.2732395+.5)-.5)*.785398;
    vec2 q=vec2(arc,s.y);
    float r=length(q);
    float angle=atan(q.y,q.x+.00001);
    float star=1.-smoothstep(.238-aa*2.,.238+aa*2., r*(1.+1.26*abs(sin(angle*6.))));
    float diamond=1.-smoothstep(.087-aa,.087+aa,(.392699-arc)*1.5+y);
    float border=.377+.032*cos(16.*a);
    float gilt=band(y-border,.021,aa)+band(y-.462,.006,aa)*sharp;
    gilt+=band(y-.80,.015,aa)+band(y-.837,.004,aa)*sharp;
    gilt+=star*sharp+band(r-.255,.004,aa)*sharp;
    gilt=clamp(gilt,0.,1.);
    float pearls=band(y-.574,.041,aa)*band(arc-.19635,.038,aa);
    float ivory=clamp(diamond+band(r,.058,aa)+pearls,0.,1.)*sharp;
    float speckle=fract(52.982*fract(dot(floor(s*236.),vec3(.06711,.00583,.0657))));
    vec3 ruby=mix(vec3(.184,.0018,.007),vec3(.49,.006,.012),smoothstep(.09,.6,y));
    ruby*=1.-.59*smoothstep(.86,.972,s.y);
    vec3 enamel=mix(ruby,vec3(.88,.455,.092),gilt);
    enamel=mix(enamel,vec3(.9,.765,.45),ivory);
    ALBEDO=enamel*(.973+.051*speckle);
    ROUGHNESS=.155+gilt*.113+.023*speckle;
    METALLIC=.28+.46*gilt;
    CLEARCOAT=.86;
    CLEARCOAT_ROUGHNESS=.12;
    // Soft catch lights reflected in curved glass stay fixed in the world.
    vec3 refl=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
    float sky=smoothstep(-.22,.39,refl.y);
    float rim=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
    float high=smoothstep(.885,.993,dot(refl,normalize(vec3(-.53,.77,.68))));
    float edge=band(refl.y-.51,.025,.02)*smoothstep(.15,.84,refl.z);
    EMISSION=enamel*.037+vec3(.49,.64,.9)*(.033*sky+.17*rim*sky+.23*high)
       +vec3(.95,.66,.36)*edge*.23;
}
