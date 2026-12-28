// Audio file decoding: MP3, FLAC, WAV and Ogg Vorbis, converted to 48 kHz like decodeAudioData does.
#include "engine.hpp"

#include <algorithm>
#include <cmath>
#include <cstring>

#define DR_MP3_IMPLEMENTATION
#define DR_FLAC_IMPLEMENTATION
#define DR_WAV_IMPLEMENTATION
#define DR_MP3_NO_STDIO
#define DR_FLAC_NO_STDIO
#define DR_WAV_NO_STDIO
#include "../thirdparty/dr_flac.h"
#include "../thirdparty/dr_mp3.h"
#include "../thirdparty/dr_wav.h"
#define STB_VORBIS_NO_STDIO
#define STB_VORBIS_NO_PUSHDATA_API
#include "../thirdparty/stb_vorbis.c"

namespace lab {

static std::vector<float> resample(const float *source, size_t frames, int stride, double from) {
	std::vector<float> out;
	if (from == kRate) {
		out.resize(frames);
		for (size_t i = 0; i < frames; i++) out[i] = source[i * stride];
		return out;
	}
	constexpr int half = 24, phases = 512;
	const double ratio = from / kRate, cutoff = std::min(1.0, kRate / from) * 0.97, pi = 3.14159265358979323846;
	std::vector<float> kernel((phases + 1) * half * 2);
	for (int p = 0; p <= phases; p++) for (int k = 0; k < half * 2; k++) {
		const double x = k - half + 1 - double(p) / phases, w = x / half;
		const double sinc = x == 0 ? cutoff : std::sin(pi * x * cutoff) / (pi * x);
		kernel[p * half * 2 + k] = std::abs(w) >= 1 ? 0.f : float(sinc * (0.42 + 0.5 * std::cos(pi * w) + 0.08 * std::cos(2 * pi * w)));
	}
	out.resize(size_t(frames / ratio));
	for (size_t i = 0; i < out.size(); i++) {
		const double position = i * ratio;
		const int64_t index = int64_t(position);
		const float *taps = &kernel[int((position - index) * phases + 0.5) * half * 2];
		float sum = 0;
		for (int k = 0; k < half * 2; k++) {
			const int64_t at = index + k - half + 1;
			if (at >= 0 && at < int64_t(frames)) sum += source[at * stride] * taps[k];
		}
		out[i] = sum;
	}
	return out;
}

std::shared_ptr<Buffer> Engine::decode(const uint8_t *data, size_t size) {
	float *samples = nullptr;
	unsigned channels = 0, rate = 0;
	uint64_t frames = 0;
	void (*release)(void *) = nullptr;
	std::vector<float> owned;
	if (size < 12) return nullptr;
	if (!std::memcmp(data, "RIFF", 4) || !std::memcmp(data, "RF64", 4)) {
		drwav_uint64 count = 0;
		samples = drwav_open_memory_and_read_pcm_frames_f32(data, size, &channels, &rate, &count, nullptr);
		frames = count; release = [](void *p) { drwav_free(p, nullptr); };
	} else if (!std::memcmp(data, "OggS", 4)) {
		int error = 0;
		if (stb_vorbis *file = stb_vorbis_open_memory(data, int(size), &error, nullptr)) {
			const stb_vorbis_info info = stb_vorbis_get_info(file);
			channels = info.channels; rate = info.sample_rate;
			owned.resize(size_t(stb_vorbis_stream_length_in_samples(file)) * channels);
			frames = stb_vorbis_get_samples_float_interleaved(file, channels, owned.data(), int(owned.size()));
			samples = owned.data();
			stb_vorbis_close(file);
		}
	} else {
		drflac_uint64 count = 0;
		samples = drflac_open_memory_and_read_pcm_frames_f32(data, size, &channels, &rate, &count, nullptr);
		frames = count; release = [](void *p) { drflac_free(p, nullptr); };
		if (!samples) {
			drmp3_config config = {};
			drmp3_uint64 total = 0;
			samples = drmp3_open_memory_and_read_pcm_frames_f32(data, size, &config, &total, nullptr);
			channels = config.channels; rate = config.sampleRate; frames = total; release = [](void *p) { drmp3_free(p, nullptr); };
		}
	}
	if (!samples || !frames || !channels || !rate) { if (samples && release) release(samples); return nullptr; }
	auto buffer = std::make_shared<Buffer>();
	buffer->mono = channels == 1;
	buffer->left = resample(samples, size_t(frames), int(channels), rate);
	if (channels > 1) buffer->right = resample(samples + 1, size_t(frames), int(channels), rate);
	if (release) release(samples);
	return buffer;
}

} // namespace lab
