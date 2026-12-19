// Single-window M7.9 probe. Use Godot's own HWND and input loop.
#include <windows.h>
#include <initializer_list>
#include "gdextension_interface.h"

namespace {
HDC dc;
HBITMAP bitmap;
HGDIOBJ original;
unsigned char *pixels;
SIZE size;

void release_surface() {
    if (original) SelectObject(dc, original);
    if (bitmap) DeleteObject(bitmap);
    if (dc) DeleteDC(dc);
    dc = nullptr;
    bitmap = nullptr;
    original = nullptr;
    pixels = nullptr;
}

int present(HWND window, int w, int h, const unsigned char *src) {
    DWORD pid = 0;
    if (GetWindowThreadProcessId(window, &pid) != GetCurrentThreadId() ||
        pid != GetCurrentProcessId()) return ERROR_INVALID_WINDOW_HANDLE;
    if (!pixels || size.cx != w || size.cy != h) {
        release_surface();
        size = {w,h};
        BITMAPINFO info{};
        auto &b = info.bmiHeader;
        b.biSize = sizeof(b);
        b.biWidth = w;
        b.biHeight = -h;
        b.biPlanes = 1;
        b.biBitCount = 32;
        dc = CreateCompatibleDC(nullptr);
        if (!dc) return ERROR_NOT_ENOUGH_MEMORY;
        bitmap = CreateDIBSection(dc, &info, DIB_RGB_COLORS,
                                  reinterpret_cast<void **>(&pixels), nullptr, 0);
        if (!bitmap) return ERROR_NOT_ENOUGH_MEMORY;
        original = SelectObject(dc, bitmap);
        if (!original) {
            release_surface();
            return ERROR_INVALID_HANDLE;
        }
    }
    auto style = GetWindowLongPtrW(window, GWL_EXSTYLE);
    if (!(style & WS_EX_LAYERED))
        SetWindowLongPtrW(window, GWL_EXSTYLE, style | WS_EX_LAYERED);
    // Godot viewport -> top-down premultiplied BGRA. Keep the established
    // alpha threshold so faint floor shadows don't intercept clicks.
    for (int i = 0; i < w*h*4; i += 4) {
        unsigned a = src[i+3] < 32 ? 0 : src[i+3];
        pixels[i]   = (src[i+2]*a+127)/255;
        pixels[i+1] = (src[i+1]*a+127)/255;
        pixels[i+2] = (src[i]*a+127)/255;
        pixels[i+3] = a;
    }
    POINT zero{};
    BLENDFUNCTION blend{AC_SRC_OVER,0,255,AC_SRC_ALPHA};
    if (!UpdateLayeredWindow(window,nullptr,nullptr,&size,dc,&zero,0,&blend,ULW_ALPHA)) {
        DWORD err = GetLastError();
        return err ? err : ERROR_GEN_FAILURE;
    }
    return 0;
}

GDExtensionInterfaceGetProcAddress api;
GDExtensionClassLibraryPtr library;
#define GET(type, name) reinterpret_cast<GDExtensionInterface##type>(api(name))
constexpr auto integer = GDEXTENSION_VARIANT_TYPE_INT;
constexpr auto bytes = GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY;
void *klass, *parent, *method, *empty;
void call(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *args,
          GDExtensionInt n, GDExtensionVariantPtr result, GDExtensionCallError *err) {
    int64_t code = ERROR_INVALID_PARAMETER;
    const auto type = GET(VariantGetType,"variant_get_type");
    if (n == 5 && type(args[4]) == integer && type(args[0]) == integer && type(args[1]) == integer &&
            type(args[2]) == integer && type(args[3]) == bytes) {
        const auto convert = GET(GetVariantToTypeConstructor,"get_variant_to_type_constructor");
        int64_t values[3];
        for (int i = 0; i < 3; ++i) convert(integer)(&values[i],const_cast<void *>(args[i]));
        auto w = values[1], h = values[2];
        if (w > 0 && h > 0 && w <= 8192 && h <= 8192) {
            alignas(8) unsigned char last[64], array[32];
            GDExtensionBool valid = 0, oob = 0;
            GET(VariantGetIndexed,"variant_get_indexed")(args[3],w*h*4-1,last,&valid,&oob);
            GET(VariantDestroy,"variant_destroy")(last);
            if (valid && !oob) {
                convert(bytes)(array,const_cast<void *>(args[3]));
                auto data = GET(PackedByteArrayOperatorIndexConst,"packed_byte_array_operator_index_const")(array,0);
                if (data) code = present(reinterpret_cast<HWND>(values[0]),int(w),int(h),data);
                int64_t audit = 0;
                convert(integer)(&audit,const_cast<void *>(args[4]));
                if (!code && audit) {
                    // Negative values carry an audit checksum, positive values are Win32 errors.
                    uint32_t sum = 2166136261u;
                    for (int64_t i = 0; i < w*h*4; ++i) sum = (sum ^ pixels[i])*16777619u;
                    code = -1-int64_t(sum);
                }
                GET(VariantGetPtrDestructor,"variant_get_ptr_destructor")(bytes)(array);
            }
        }
    }
    GET(GetVariantFromTypeConstructor,"get_variant_from_type_constructor")(integer)(result,&code);
    err->error = GDEXTENSION_CALL_OK;
}

void initialize(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    auto name = GET(StringNameNewWithLatin1Chars,"string_name_new_with_latin1_chars");
    name(&klass,"M7Layered",false);
    name(&parent,"Object",false);
    name(&method,"present",false);
    name(&empty,"",false);
    GDExtensionClassCreationInfo5 info{};
    info.is_abstract = info.is_exposed = true;
    GET(ClassdbRegisterExtensionClass5,"classdb_register_extension_class5")(library,&klass,&parent,&info);
    void *blank = nullptr;
    GDExtensionPropertyInfo ret{integer,&empty,&empty,0,&blank,6};
    GDExtensionPropertyInfo arguments[] = {ret,ret,ret,ret,ret};
    arguments[3].type = bytes;
    GDExtensionClassMethodArgumentMetadata meta[5]{};
    GDExtensionClassMethodInfo m{};
    m.name = &method;
    m.method_flags = GDEXTENSION_METHOD_FLAG_STATIC | GDEXTENSION_METHOD_FLAG_NORMAL;
    m.call_func = call;
    m.has_return_value = true;
    m.return_value_info = &ret;
    m.argument_count = 5;
    m.arguments_info = arguments;
    m.arguments_metadata = meta;
    GET(ClassdbRegisterExtensionClassMethod,"classdb_register_extension_class_method")(library,&klass,&m);
}
void finish(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    release_surface();
    GET(ClassdbUnregisterExtensionClass,"classdb_unregister_extension_class")(library,&klass);
    auto drop = GET(VariantGetPtrDestructor,"variant_get_ptr_destructor")(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    for (auto p : {&klass,&parent,&method,&empty}) drop(p);
}
}

extern "C" __declspec(dllexport) GDExtensionBool layered_init(
    GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib,
    GDExtensionInitialization *init) {
    api = get;
    library = lib;
    init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    init->initialize = initialize;
    init->deinitialize = finish;
    return true;
}
