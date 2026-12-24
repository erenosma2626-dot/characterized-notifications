#include "COrt.h"
#include "vendor/onnxruntime_c_api.h"
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>

struct cort_session { OrtSession *session; };

static const OrtApi *api;
static OrtEnv *env;

static char *copy(const char *s) {
    size_t n = strlen(s) + 1;
    char *p = malloc(n);
    if (p) memcpy(p, s, n);
    return p;
}

static char *failure(OrtStatus *st) {
    if (!st) return NULL;
    char *m = copy(api->GetErrorMessage(st));
    api->ReleaseStatus(st);
    return m;
}

char *cort_load(const char *path) {
    if (api) return NULL;
    // Resmi ONNX Runtime kullanim kaydini Microsoft'a yollar; DisableTelemetryEvents tek basina yetmiyor.
    // Kutuphane yuklenmeden once kapatilmali.
    setenv("ORT_DISABLE_TELEMETRY", "1", 1);
    void *lib = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!lib) return copy(dlerror());
    const OrtApiBase *(*base)(void) = (const OrtApiBase *(*)(void))dlsym(lib, "OrtGetApiBase");
    if (!base) return copy("OrtGetApiBase bulunamadi");
    const OrtApi *found = base()->GetApi(ORT_API_VERSION);
    if (!found) return copy("ONNX Runtime surumu uyumsuz");
    api = found;
    char *err = failure(api->CreateEnv(ORT_LOGGING_LEVEL_ERROR, "cn", &env));
    if (err) { api = NULL; return err; }
    return failure(api->DisableTelemetryEvents(env));
}

char *cort_open(const char *path, int threads, cort_session **out) {
    if (!api) return copy("ONNX Runtime yuklenmedi");
    OrtSessionOptions *opt = NULL;
    char *err = failure(api->CreateSessionOptions(&opt));
    if (err) return err;
    if (!(err = failure(api->SetIntraOpNumThreads(opt, threads))) &&
        !(err = failure(api->SetSessionGraphOptimizationLevel(opt, ORT_ENABLE_ALL))) &&
        // Bosta donup CPU ve pil harcamasin
        !(err = failure(api->AddSessionConfigEntry(opt, "session.intra_op.allow_spinning", "0")))) {
        OrtSession *s = NULL;
        if (!(err = failure(api->CreateSession(env, path, opt, &s)))) {
            *out = malloc(sizeof(cort_session));
            (*out)->session = s;
        }
    }
    api->ReleaseSessionOptions(opt);
    return err;
}

char *cort_run(cort_session *s, const cort_input *in, size_t n_in, const char *const *out_names, cort_output *out, size_t n_out) {
    OrtMemoryInfo *mem = NULL;
    OrtValue *iv[16] = {0}, *ov[8] = {0};
    const char *names[16];
    char *err = NULL;
    memset(out, 0, n_out * sizeof *out);
    if (n_in > 16 || n_out > 8) return copy("cok fazla tensor");
    if ((err = failure(api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mem)))) return err;
    for (size_t i = 0; i < n_in && !err; i++) {
        int f = in[i].type == CORT_FLOAT;
        names[i] = in[i].name;
        err = failure(api->CreateTensorWithDataAsOrtValue(mem, (void *)in[i].data, in[i].count * (f ? 4 : 8), in[i].shape, in[i].rank,
                                                          f ? ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT : ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64, &iv[i]));
    }
    if (!err) err = failure(api->Run(s->session, NULL, names, (const OrtValue *const *)iv, n_in, out_names, n_out, ov));
    for (size_t i = 0; i < n_out && !err; i++) {
        OrtTensorTypeAndShapeInfo *info = NULL;
        float *data = NULL;
        if ((err = failure(api->GetTensorTypeAndShape(ov[i], &info)))) break;
        if (!(err = failure(api->GetDimensionsCount(info, &out[i].rank))) && out[i].rank > 8) err = copy("boyut sayisi fazla");
        if (!err) err = failure(api->GetDimensions(info, out[i].shape, out[i].rank));
        if (!err) err = failure(api->GetTensorShapeElementCount(info, &out[i].count));
        if (!err) err = failure(api->GetTensorMutableData(ov[i], (void **)&data));
        if (!err) {
            out[i].data = malloc(out[i].count * sizeof(float));
            if (out[i].data) memcpy(out[i].data, data, out[i].count * sizeof(float));
            else err = copy("bellek yetersiz");
        }
        api->ReleaseTensorTypeAndShapeInfo(info);
    }
    for (size_t i = 0; i < n_in; i++) if (iv[i]) api->ReleaseValue(iv[i]);
    for (size_t i = 0; i < n_out; i++) if (ov[i]) api->ReleaseValue(ov[i]);
    api->ReleaseMemoryInfo(mem);
    if (err) for (size_t i = 0; i < n_out; i++) { free(out[i].data); out[i].data = NULL; }
    return err;
}

void cort_close(cort_session *s) {
    if (!s) return;
    api->ReleaseSession(s->session);
    free(s);
}

void cort_free(void *p) { free(p); }
