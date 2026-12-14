#version 300 es
precision highp float;
precision highp int;

uniform vec2 resolution;
out vec4 fragColor;

// Each cell is a complete character. Coordinates are in a 128-unit square,
// with the origin on its top edge and positive y towards the feet.
vec4 paint;
float aa;
float pen;
// At registration the page supplies a fresh unsigned seed before compilation.
#ifndef COHORT_SEED
#define COHORT_SEED 0u
#endif
uint key;
const vec3 ink = vec3(0.045, 0.081, 0.117);
const vec3 cream = vec3(1.0, 0.978, 0.84);

float pick(uint n) {
    uint v = (key + n * 9513u) * 747796405u + 2891336453u;
    v = ((v >> ((v >> 28u) + 4u)) ^ v) * 277803737u;
    return float((v >> 22u) ^ v) / 4294967296.0;
}

vec3 dye(float x) {
    const vec3 dyes[16] = vec3[](
        vec3(0.94,0.16,0.20),vec3(1.00,0.49,0.08),
        vec3(1.00,0.79,0.14),vec3(0.48,0.78,0.16),
        vec3(0.09,0.62,0.28),vec3(0.00,0.70,0.56),
        vec3(0.05,0.75,0.91),vec3(0.14,0.52,0.95),
        vec3(0.15,0.26,0.66),vec3(0.51,0.25,0.79),
        vec3(0.69,0.43,0.96),vec3(0.98,0.44,0.71),
        vec3(0.95,0.16,0.50),vec3(0.09,0.14,0.23),
        vec3(0.02,0.49,0.45),vec3(0.96,0.30,0.10));
    return dyes[int(fract(x)*16.0)];
}
vec3 complexion(float x) {
    const vec3 skins[10] = vec3[](
        vec3(1.0,0.77,0.46),vec3(1.0,0.81,0.63),vec3(0.99,0.69,0.35),
        vec3(0.81,0.49,0.25),vec3(0.60,0.34,0.20),vec3(0.45,0.25,0.16),
        vec3(0.93,0.63,0.40),vec3(0.78,0.89,0.54),vec3(0.78,0.66,0.99),
        vec3(0.60,0.86,0.97));
    return skins[min(int(x*10.0),9)];
}

float oval(vec2 q, vec2 r) { return (length(q / r) - 1.0) * min(r.x,r.y); }
float line(vec2 p, vec2 a, vec2 b) {
    vec2 d=b-a;
    return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}
float cover(float d) { return 1.0-smoothstep(-aa,aa,d); }
void fill(float d,vec3 color) {
    float a=cover(d);
    paint = mix(paint,vec4(color,1.),a);
}
void shape(float d,vec3 color) {
    fill(d-pen,ink);
    fill(d+pen,color);
}
vec2 turn(vec2 p,float angle) {
    float c=cos(angle),s=sin(angle);
    return mat2(c,-s,s,c)*p;
}

void legs(vec2 p, vec3 pants, vec3 shoes, float stepSize, float side) {
    vec2 q = vec2(p.x*side,p.y);
    vec2 hip = vec2(8.,96.);
    vec2 heel = vec2(11.+stepSize*10.,115.-stepSize*7.);
    vec2 toe = heel + vec2(6.,.7-stepSize*3.);
    shape(line(q,hip,heel-vec2(0.,5.))-6.4,pants);
    shape(line(q,heel-vec2(0.,1.),toe)-5.65,shoes);
}
void arm(vec2 p,vec3 shirt,vec3 mitten,float side,float up) {
    vec2 q = vec2(p.x*side,p.y);
    vec2 shoulder = vec2(15.,79.);
    vec2 elbow = shoulder+vec2(10.-min(0.,up)*8.,up*5.);
    vec2 wrist = elbow+vec2(8.-up*4.,up*9.);
    vec2 axis = normalize(wrist-elbow);
    float sleeve = min(line(q,shoulder,elbow),line(q,elbow,wrist))-5.8;
    shape(sleeve,shirt);
    vec2 palm = q-wrist-axis*4.;
    vec2 glove = vec2(dot(palm,axis),dot(palm,vec2(-axis.y,axis.x)));
    shape(oval(glove,vec2(7.1,6.45)),mitten);
    shape(max(abs(glove.x+5.8)-1.95,abs(glove.y)-5.45),cream);
}
void tunic(vec2 p,vec3 shirt,vec3 trim) {
    vec2 t=p-vec2(0.,85.);
    float seam=abs(t.x)-17.-0.17*t.y;
    float hem=t.y-15.+0.004*t.x*t.x;
    float coat=max(max(seam,hem),-t.y-15.);
    float style=pick(19u);
    vec3 cloth=mix(shirt,shirt*0.77,smoothstep(6.,17.,t.x));
    if (style<0.25) {
        float wave=abs(mod(hem+4.0,8.)-4.)-1.65;
        cloth=mix(cloth,trim,cover(wave));
    } else if(style<0.48) {
        cloth=mix(cloth,trim,cover(length(mod(t+vec2(5,5),10.)-5.)-1.9));
    } else if(style<0.73) {
        vec2 s=t-vec2(0,2);
        float a=atan(s.x,s.y+0.001);
        float star=length(s)-5.4+2.0*cos(5.*a);
        cloth=mix(cloth,cream,cover(star));
    } else {
        cloth=mix(cloth,ink,cover(abs(hem+5.5)-2.2));
        cloth=mix(cloth,vec3(1.,.74,.09),cover(max(abs(t.x)-3.3,abs(t.y-9.5)-2.8)));
    }
    shape(coat,cloth);
}

void face(vec2 p,vec3 skin,vec3 hat,vec3 stripe,vec3 bobble) {
    vec2 q=vec2(abs(p.x),p.y);
    // Swept ear tips and a soft shadow just under the brim.
    float ear=max(max(-q.y-6.+0.14*(q.x-36.),q.y-7.+0.60*(q.x-24.)),max(20.-q.x,q.x-40.));
    shape(ear,mix(skin,vec3(1.,.38,.21),.15));
    vec3 base=mix(skin,skin*vec3(.87,.8,.77),smoothstep(12.,21.,p.y));
    shape(oval(p,vec2(25.7,21.1)),base);
    fill(oval(q-vec2(16.,6.4),vec2(4.,2.4)),mix(base,vec3(.99,.31,.22),.38));
    float eyeX=9.3+pick(34u)*2.4;
    vec2 eye=q-vec2(eyeX,1.5);
    bool happy=pick(11u)<.16 || (p.x>0. && pick(25u)<.11);
    if (happy) {
        fill(max(abs(eye.x)-2.7,abs(eye.y+.75-.24*eye.x*eye.x)-1.25),ink);
    } else {
        fill(oval(eye,vec2(2.15,2.65)),ink);
        fill(length(eye-vec2(-.55,-.85))-.65,cream);
    }
    if(pick(38u)<.10){
        fill(abs(length(eye)-6.25)-.93,ink);
        fill(max(q.x-3.9,abs(q.y-1.4)-1.),ink);
    }
    float smile=pick(13u);
    float mouth=length(vec2(q.x,q.y-3.))-7.2;
    if (smile < .38) {
        fill(max(mouth,6.-q.y),ink);
        fill(max(mouth+1.2,oval(p-vec2(0.,10.2),vec2(4.3,2.1))),vec3(1.,.47,.46));
    } else {
        float curve=abs(mouth)-1.24;
        fill(min(max(max(curve,6.-q.y),q.x-5.45),length(q-vec2(5.45,7.7))-1.23),ink);
    }
    // The cap is cut from one curved piece, including its drooping tip.
    float brim=-10.2+0.0102*p.x*p.x;
    float edge=mix(-14.,brim,smoothstep(-42.,-29.,p.x));
    float top=oval(p-vec2(-10.5,-16.),vec2(38.8,35.8));
    float fold=oval(vec2(p.x+35.,min(0.,p.y+14.)),vec2(9.1,11.5));
    float cap=max(max(top,-fold),p.y-edge);
    vec2 h=p-vec2(-1.,-7.);
    float band=p.y-brim;
    float motif=pick(21u);
    float thread=band;
    if(motif<.36)thread=h.x-.014*h.y*h.y+.17*h.y;
    else if(motif<.56)thread=band+.63*h.x;
    else if(motif<.68)thread=band+3.6*sin(.26*h.x);
    float period=13.+8.*pick(22u);
    float colorBand=cover(abs(mod(thread+period*.53,period)-period*.5)-period*.21);
    vec3 cloth=mix(hat,stripe,colorBand);
    cloth=mix(cloth,hat,cover(-band-9.));
    cloth=mix(cloth,stripe,cover(-band-6.));
    cloth*=1.-.16*smoothstep(9.,25.,p.x);
    cloth=mix(cloth,cream,.24*cover(abs(top+5.)-1.8)*cover(p.x+15.));
    shape(cap,cloth);
    vec2 ball=p-vec2(-46.,-14.4);
    shape(length(ball)-5.9,bobble);
    fill(length(ball+vec2(1.35,1.5))-1.48,cream);
}

void main() {
    vec2 grid=gl_FragCoord.xy/resolution*vec2(16.,9.);
    key=(uint(floor(grid.x))+16u*uint(floor(grid.y))+1u) ^ COHORT_SEED;
    vec2 p=vec2(fract(grid.x)-.5,1.-fract(grid.y))*128.;
    aa=clamp(0.68*2048./resolution.x,.31,1.42);
    pen=1.38;
    paint=vec4(0.);
    // Keep the first cell of the spare row for the brand and empty board.
    if (grid.y >= 8. && grid.x < 1.) {
        vec2 q = turn((p-vec2(4.,80.))*.79,-.11);
        face(q,vec3(1.,.81,.53),vec3(.015,.56,.46),cream,vec3(1.,.69,.12));
        fragColor=paint;
        return;
    }
    float hue=pick(1u);
    vec3 hat=dye(hue);
    vec3 stripe=pick(2u)<.32 ? cream : dye(hue+.22+.56*pick(3u));
    vec3 shirt=pick(4u)<.36 ? hat : dye(pick(5u));
    vec3 pants=mix(dye(pick(7u)),ink,.35);
    vec3 skin=complexion(pick(6u));
    vec3 shoes=pick(24u)<.35 ? skin : pants*.86;
    if(pick(8u)<.5)p.x=-p.x;
    float walk=pick(9u);
    float pose=pick(27u);
    vec2 body=turn(p-vec2(0.,86.),(pick(23u)-.5)*.21)+vec2(0.,86.);
    if(p.y>42.) {
        legs(body,pants,shoes,walk<.6?.1:1.,-1.);
        legs(body,pants,shoes,walk<.35?.9:.11,1.);
        arm(body,shirt,hat,-1.,pose<.23?-.32:.77);
        arm(body,shirt,hat,1.,pose<.55?-.96:pose<.8?.17:.83);
        tunic(body,shirt,stripe);
    }
    vec2 head=turn(p-vec2(1.5,56.),-.12-.16*pick(12u));
    if(p.y<84.)face(head,skin,hat,stripe,pick(29u)<.4 ? stripe : hat);
    fragColor=paint;
}
