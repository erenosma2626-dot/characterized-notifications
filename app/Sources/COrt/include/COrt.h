#ifndef CORT_H
#define CORT_H
#include <stddef.h>
#include <stdint.h>

// ONNX Runtime'ın C API'sini Swift'e açan ince katman. Kütüphane çalışma anında dlopen ile yüklenir.
typedef struct cort_session cort_session;

typedef enum { CORT_FLOAT = 0, CORT_INT64 = 1 } cort_type;

typedef struct {
    const char *name;
    cort_type type;
    const void *data;
    const int64_t *shape;
    size_t rank;
    size_t count;
} cort_input;

typedef struct {
    float *data;       // cort_free ile bırakılır
    size_t count;
    int64_t shape[8];
    size_t rank;
} cort_output;

// Hepsi başarıda NULL, hatada cort_free ile bırakılacak bir mesaj döndürür.
char *cort_load(const char *library_path);
char *cort_open(const char *model_path, int threads, cort_session **out);
char *cort_run(cort_session *s, const cort_input *in, size_t n_in, const char *const *out_names, cort_output *out, size_t n_out);
void cort_close(cort_session *s);
void cort_free(void *p);
#endif
