#ifndef DICT_GIGAAM_H
#define DICT_GIGAAM_H

#include <stdint.h>

struct SherpaOnnxOfflineRecognizer;

const struct SherpaOnnxOfflineRecognizer *dg_init(const char *model, const char *tokens);
void dg_free(const struct SherpaOnnxOfflineRecognizer *recognizer);
char *dg_transcribe(const struct SherpaOnnxOfflineRecognizer *recognizer,
                    const float *samples, int32_t count);

#endif
