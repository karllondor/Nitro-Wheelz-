/* Linux GLX capture instrument. See the handoff for the build command.
 * Forward Godot's GL calls; query level zero while its depth attachment is bound.
 * There are no substitute textures, extra allocations or readbacks of pixels.
 */
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

typedef void (*Proc)(void);
typedef Proc (*Lookup)(const unsigned char *);
static Lookup driver_lookup;

static void observe_attachment(unsigned target, unsigned attachment, unsigned textarget,
                               unsigned texture, int level) {
    static void (*attach)(unsigned, unsigned, unsigned, unsigned, int);
    static void (*get_int)(unsigned, int *);
    static void (*get_level)(unsigned, int, unsigned, int *);
    static unsigned (*check_fbo)(unsigned);
    if (!attach) {
        attach = (void *)driver_lookup((const unsigned char *)"glFramebufferTexture2D");
        get_int = (void *)driver_lookup((const unsigned char *)"glGetIntegerv");
        get_level = (void *)driver_lookup((const unsigned char *)"glGetTexLevelParameteriv");
        check_fbo = (void *)driver_lookup((const unsigned char *)"glCheckFramebufferStatus");
    }
    attach(target, attachment, textarget, texture, level);
    if (attachment != 0x8D00 || textarget != 0x0DE1 || !texture || level != 0)
        return; /* GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D */
    int bound = 0, width = 0, height = 0, format = 0, bits = 0;
    get_int(0x8069, &bound); /* GL_TEXTURE_BINDING_2D */
    if ((unsigned)bound != texture)
        return;
    get_level(textarget, level, 0x1000, &width);
    get_level(textarget, level, 0x1001, &height);
    get_level(textarget, level, 0x1003, &format);
    get_level(textarget, level, 0x884A, &bits); /* GL_TEXTURE_DEPTH_SIZE */
    if (width < 2048 || width != height)
        return;
    int max_tex = 0, max_rb = 0, viewport[2] = {0, 0}, fbo = 0;
    get_int(0x0D33, &max_tex);
    get_int(0x84E8, &max_rb);
    get_int(0x0D3A, viewport);
    get_int(0x8CA6, &fbo);
    fprintf(stderr, "ATLAS_GL texture=%u fbo=%d level=%d size=%dx%d format=0x%x "
            "depth_bits=%d fbo_status=0x%x max_texture=%d max_renderbuffer=%d viewport=%dx%d\n",
            texture, fbo, level, width, height, format, bits, check_fbo(target),
            max_tex, max_rb, viewport[0], viewport[1]);
}

static void observe_msaa(unsigned target, int samples, unsigned format, int width, int height) {
    static void (*storage)(unsigned, int, unsigned, int, int);
    static void (*get_parameter)(unsigned, unsigned, int *);
    if (!storage) {
        storage = (void *)driver_lookup((const unsigned char *)"glRenderbufferStorageMultisample");
        get_parameter = (void *)driver_lookup((const unsigned char *)"glGetRenderbufferParameteriv");
    }
    storage(target, samples, format, width, height);
    int observed = 0;
    get_parameter(target, 0x8CAB, &observed); /* GL_RENDERBUFFER_SAMPLES */
    fprintf(stderr, "MSAA_GL size=%dx%d format=0x%x requested=%d observed=%d\n",
            width, height, format, samples, observed);
}

Proc glXGetProcAddressARB(const unsigned char *name) {
    if (!driver_lookup)
        driver_lookup = (Lookup)dlsym(dlopen("libGLX.so.0", RTLD_NOW), "glXGetProcAddressARB");
    if (!strcmp((const char *)name, "glFramebufferTexture2D"))
        return (Proc)observe_attachment;
    if (!strcmp((const char *)name, "glRenderbufferStorageMultisample"))
        return (Proc)observe_msaa;
    return driver_lookup(name);
}
