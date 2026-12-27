/* Extend 01C's GLX attachment observer for an isolated one-race process.
 * Count real draw submissions to its square directional depth attachment.
 * Each record ends when Godot unbinds that draw FBO (one cascade pass).
 */
#define glXGetProcAddressARB allocation_lookup
#include "../v0164-task01c-evidence/observe_gl.c"
#undef glXGetProcAddressARB

static unsigned draw_fbo, atlas_fbo;
static unsigned calls, other_modes;
static unsigned long long triangles;

static void count_draw(unsigned mode, int vertices, int instances) {
    if (!atlas_fbo || atlas_fbo != draw_fbo)
        return;
    ++calls;
    if (mode == 0x0004) /* GL_TRIANGLES */
        triangles += (unsigned long long)(vertices / 3) * instances;
    else
        ++other_modes;
}

static void bind_fbo(unsigned target, unsigned fbo) {
    static void (*bind)(unsigned, unsigned);
    if (!bind)
        bind = (void *)driver_lookup((const unsigned char *)"glBindFramebuffer");
    if (target == 0x8D40 || target == 0x8CA9) { /* FRAMEBUFFER or DRAW_FRAMEBUFFER */
        if (draw_fbo == atlas_fbo && fbo != draw_fbo && calls) {
            fprintf(stderr, "ATLAS_PASS fbo=%u draws=%u triangles=%llu other=%u\n",
                    draw_fbo, calls, triangles, other_modes);
            calls = other_modes = 0;
            triangles = 0;
        }
        draw_fbo = fbo;
    }
    bind(target, fbo);
}

static void attach_texture(unsigned target, unsigned attachment, unsigned kind,
                           unsigned texture, int level) {
    observe_attachment(target, attachment, kind, texture, level);
    if (attachment != 0x8D00 || kind != 0x0DE1 || !texture || level)
        return;
    void (*get)(unsigned, int *) = (void *)driver_lookup((const unsigned char *)"glGetIntegerv");
    void (*size)(unsigned, int, unsigned, int *) = (void *)driver_lookup((const unsigned char *)"glGetTexLevelParameteriv");
    int bound = 0, w = 0, h = 0;
    get(0x8069, &bound);
    if ((unsigned)bound != texture)
        return;
    size(kind, level, 0x1000, &w);
    size(kind, level, 0x1001, &h);
    if (w == h && w >= 4096)
        atlas_fbo = draw_fbo;
}

static void (*draw_elements)(unsigned, int, unsigned, const void *);
static void elements(unsigned mode, int count, unsigned type, const void *ptr) {
    count_draw(mode, count, 1);
    draw_elements(mode, count, type, ptr);
}
static void (*draw_arrays)(unsigned, int, int);
static void arrays(unsigned mode, int first, int count) {
    count_draw(mode, count, 1);
    draw_arrays(mode, first, count);
}
static void (*draw_elements_instanced)(unsigned, int, unsigned, const void *, int);
static void elements_instanced(unsigned mode, int count, unsigned type, const void *ptr, int n) {
    count_draw(mode, count, n);
    draw_elements_instanced(mode, count, type, ptr, n);
}
static void (*draw_arrays_instanced)(unsigned, int, int, int);
static void arrays_instanced(unsigned mode, int first, int count, int n) {
    count_draw(mode, count, n);
    draw_arrays_instanced(mode, first, count, n);
}

Proc glXGetProcAddressARB(const unsigned char *name) {
    Proc original = allocation_lookup(name);
    if (!original)
        return NULL;
    if (!strcmp((const char *)name, "glBindFramebuffer")) return (Proc)bind_fbo;
    if (!strcmp((const char *)name, "glFramebufferTexture2D")) return (Proc)attach_texture;
    if (!strcmp((const char *)name, "glDrawElements")) {
        draw_elements = (void *)original;
        return (Proc)elements;
    }
    if (!strcmp((const char *)name, "glDrawArrays")) {
        draw_arrays = (void *)original;
        return (Proc)arrays;
    }
    if (!strcmp((const char *)name, "glDrawElementsInstanced")) {
        draw_elements_instanced = (void *)original;
        return (Proc)elements_instanced;
    }
    if (!strcmp((const char *)name, "glDrawArraysInstanced")) {
        draw_arrays_instanced = (void *)original;
        return (Proc)arrays_instanced;
    }
    return original;
}
