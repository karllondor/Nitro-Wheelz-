// Observe framebuffer attachments in the browser without modifying shaders.
const proto = WebGL2RenderingContext.prototype;
const cubes = new WeakMap();
let drawFB = null, cubeDraws = 0, draws = 0, attachedFaces = 0;
function wrap(name, before) {
    const original = proto[name];
    proto[name] = function(...args) {
        before.apply(this, args);
        return original.apply(this, args);
    };
}
wrap("bindFramebuffer", function(target, fb) {
    if (target !== this.READ_FRAMEBUFFER) drawFB = fb;
});
wrap("framebufferTexture2D", function(target, attachment, face, texture) {
    if (drawFB && target !== this.READ_FRAMEBUFFER && attachment === this.COLOR_ATTACHMENT0) {
        const cube = texture && face >= this.TEXTURE_CUBE_MAP_POSITIVE_X && face <= this.TEXTURE_CUBE_MAP_NEGATIVE_Z;
        cubes.set(drawFB, !!cube);
        if (cube) attachedFaces++;
    }
});
for (const fn of ["drawArrays","drawElements","drawArraysInstanced","drawElementsInstanced"]) {
    wrap(fn, function() {
        draws++;
        if (drawFB && cubes.get(drawFB)) cubeDraws++;
    });
}
const samples = {};
window.traceMark = mark => {
    samples[mark] = {draws, cubeDraws, attachedFaces};
    console.log("SKY_GL_TRACE " + JSON.stringify({mark, draws, cubeDraws, attachedFaces}));
    if (mark === "recolor") {
        const {warm, moving, recolor} = samples;
        const pass = moving.draws > warm.draws && moving.cubeDraws === warm.cubeDraws
            && moving.attachedFaces === warm.attachedFaces && recolor.cubeDraws > moving.cubeDraws;
        console.log((pass ? "PASS" : "FAIL") + ": WebGL cubemap animation and color control");
    }
};
// Install this file as a page init script before launching the probe scene.
const log = console.log.bind(console);
console.log = (...args) => {
    log(...args);
    const marker = args.map(String).join(" ").match(/RADIANCE (warm|moving|recolor)/);
    if (marker) window.traceMark(marker[1]);
};
