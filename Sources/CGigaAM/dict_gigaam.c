#include "dict_gigaam.h"
#include <c-api.h>
#include <string.h>

const SherpaOnnxOfflineRecognizer *dg_init(const char *model, const char *tokens) {
    SherpaOnnxOfflineRecognizerConfig config = {0};
    config.feat_config.sample_rate = 16000;
    config.feat_config.feature_dim = 64;
    config.model_config.nemo_ctc.model = model;
    config.model_config.tokens = tokens;
    config.model_config.num_threads = 3;
    config.model_config.provider = "cpu";
    config.decoding_method = "greedy_search";
    return SherpaOnnxCreateOfflineRecognizer(&config);
}

void dg_free(const SherpaOnnxOfflineRecognizer *recognizer) {
    SherpaOnnxDestroyOfflineRecognizer(recognizer);
}

char *dg_transcribe(const SherpaOnnxOfflineRecognizer *recognizer,
                    const float *samples, int32_t count) {
    const SherpaOnnxOfflineStream *stream = SherpaOnnxCreateOfflineStream(recognizer);
    if (!stream) return NULL;
    SherpaOnnxAcceptWaveformOffline(stream, 16000, samples, count);
    SherpaOnnxDecodeOfflineStream(recognizer, stream);
    const SherpaOnnxOfflineRecognizerResult *result = SherpaOnnxGetOfflineStreamResult(stream);
    char *text = result && result->text ? strdup(result->text) : NULL;
    if (result) SherpaOnnxDestroyOfflineRecognizerResult(result);
    SherpaOnnxDestroyOfflineStream(stream);
    return text;
}
