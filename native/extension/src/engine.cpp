#include "engine.hpp"

#include <algorithm>
#include <cmath>
#include <complex>
#include <cstring>

namespace lab {

namespace {
constexpr double kPi = 3.14159265358979323846;
double to_linear(double db) { return std::pow(10.0, db * 0.05); }
double to_db(double value) { return value > 0 ? 20.0 * std::log10(value) : -1000.0; }
} // namespace

void Param::approach(double v, double tau) {
	if (tau <= 0) return set(v);
	target = v;
	ramp = 0;
	rate = 1.0 - std::exp(-1.0 / (kRate * tau));
}

void Param::line(double v, double seconds) {
	ramp = std::max(1, int(seconds * kRate));
	step = (v - value) / ramp;
	target = v;
}

double Param::next() {
	if (ramp > 0) {
		value = --ramp ? value + step : target;
	} else if (value != target) {
		value += (target - value) * rate;
		if (std::abs(value - target) < 1e-7) value = target;
	}
	return value;
}

// ---------------------------------------------------------------- Nodes

class Gain : public Node {
	Param gain;

public:
	Gain() { gain.set(1); }
	Param *param(const std::string &name) override { return name == "gain" ? &gain : nullptr; }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = in.channels;
		if (!gain.moving()) {
			const float g = float(gain.value);
			for (int c = 0; c < in.channels; c++)
				for (int i = 0; i < kBlock; i++) out.data[c][i] = in.data[c][i] * g;
			out.silent = g == 0.f;
			return;
		}
		for (int i = 0; i < kBlock; i++) {
			const float g = float(gain.next());
			for (int c = 0; c < in.channels; c++) out.data[c][i] = in.data[c][i] * g;
		}
	}
};

// Direct form II transposed; coefficients follow the Web Audio specification.
class Biquad : public Node {
	enum Type { LOWPASS, HIGHPASS, BANDPASS, LOWSHELF, HIGHSHELF, PEAKING } type = LOWPASS;
	Param frequency, q, gain;
	double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, z1[2] = {}, z2[2] = {};
	bool stale = true;

	void update() {
		const double w = 2 * kPi * std::clamp(frequency.value, 0.0, kRate / 2) / kRate, c = std::cos(w), s = std::sin(w);
		const double A = std::pow(10.0, gain.value / 40.0);
		double a0 = 1;
		if (type == LOWPASS || type == HIGHPASS) {
			const double alpha = s / (2 * to_linear(q.value)), sign = type == LOWPASS ? -1 : 1; // Q is in decibels here.
			b0 = b2 = (1 + sign * c) / 2;
			b1 = -sign * (1 + sign * c);
			a0 = 1 + alpha; a1 = -2 * c; a2 = 1 - alpha;
		} else if (type == BANDPASS || type == PEAKING) {
			const double alpha = s / (2 * q.value);
			if (type == BANDPASS) { b0 = alpha; b1 = 0; b2 = -alpha; a0 = 1 + alpha; a2 = 1 - alpha; }
			else { b0 = 1 + alpha * A; b1 = -2 * c; b2 = 1 - alpha * A; a0 = 1 + alpha / A; a2 = 1 - alpha / A; }
			a1 = -2 * c;
		} else {
			const double beta = 2 * std::sqrt(A) * s / std::sqrt(2.0), k = type == LOWSHELF ? 1 : -1;
			b0 = A * ((A + 1) - k * (A - 1) * c + beta);
			b1 = k * 2 * A * ((A - 1) - k * (A + 1) * c);
			b2 = A * ((A + 1) - k * (A - 1) * c - beta);
			a0 = (A + 1) + k * (A - 1) * c + beta;
			a1 = -k * 2 * ((A - 1) + k * (A + 1) * c);
			a2 = (A + 1) + k * (A - 1) * c - beta;
		}
		b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0;
		stale = false;
	}

public:
	explicit Biquad(const std::string &name) {
		static const std::unordered_map<std::string, Type> types{ { "lowpass", LOWPASS }, { "highpass", HIGHPASS }, { "bandpass", BANDPASS }, { "lowshelf", LOWSHELF }, { "highshelf", HIGHSHELF }, { "peaking", PEAKING } };
		if (auto found = types.find(name); found != types.end()) type = found->second;
		frequency.set(350); q.set(1); gain.set(0);
	}
	Param *param(const std::string &name) override {
		stale = true;
		return name == "frequency" ? &frequency : name == "Q" ? &q : name == "gain" ? &gain : nullptr;
	}
	int tail_blocks() const override { return 200; }
	void reset() override { z1[0] = z1[1] = z2[0] = z2[1] = 0; }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = in.channels;
		for (int i = 0; i < kBlock; i++) {
			if (frequency.moving() || q.moving() || gain.moving()) {
				frequency.next(); q.next(); gain.next();
				stale = true;
			}
			if (stale && (i % 8 == 0)) update();
			for (int c = 0; c < in.channels; c++) {
				const double x = in.data[c][i], y = b0 * x + z1[c];
				z1[c] = b1 * x - a1 * y + z2[c];
				z2[c] = b2 * x - a2 * y;
				out.data[c][i] = float(y);
			}
		}
		if (in.channels == 1) { z1[1] = z1[0]; z2[1] = z2[0]; }
	}
};

class Iir : public Node {
public:
	std::vector<double> b{ 1 }, a{ 1 }, z[2];
	int tail_blocks() const override { return 200; }
	void reset() override { for (auto &state : z) std::fill(state.begin(), state.end(), 0.0); }
	void assign(std::vector<double> feedforward, std::vector<double> feedback) {
		const size_t size = std::max(feedforward.size(), feedback.size());
		feedforward.resize(size); feedback.resize(size);
		const double a0 = feedback[0];
		for (auto &v : feedforward) v /= a0;
		for (auto &v : feedback) v /= a0;
		b = std::move(feedforward); a = std::move(feedback);
		for (auto &state : z) state.assign(size, 0.0);
	}
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = in.channels;
		const int order = int(b.size()) - 1;
		for (int c = 0; c < in.channels; c++) for (int i = 0; i < kBlock; i++) {
			const double x = in.data[c][i], y = b[0] * x + (order ? z[c][0] : 0);
			for (int k = 1; k <= order; k++) z[c][k - 1] = b[k] * x - a[k] * y + (k < order ? z[c][k] : 0);
			out.data[c][i] = float(y);
		}
		if (in.channels == 1) z[1] = z[0];
	}
};

// Lookup-table waveshaper. The 2x path uses the same Blackman half-band filters as Chromium.
class Shaper : public Node {
	static constexpr int kTaps = 128;
	std::vector<float> curve;
	bool oversample = false;
	float up[2][kTaps + kBlock] = {}, even[2][kTaps + kBlock] = {}, odd[2][kTaps + kBlock] = {};
	static const float *up_kernel() {
		static const auto kernel = [] {
			std::vector<float> k(kTaps);
			for (int i = 0; i < kTaps; i++) {
				const double s = kPi * (i - (kTaps / 2 - 0.5)), x = (i + 0.5) / kTaps;
				k[i] = float((s == 0 ? 1 : std::sin(s) / s) * (0.42 - 0.5 * std::cos(2 * kPi * x) + 0.08 * std::cos(4 * kPi * x)));
			}
			return k;
		}();
		return kernel.data();
	}
	static const float *down_kernel() { // Odd taps of a 256-point half-band filter.
		static const auto kernel = [] {
			std::vector<float> k(kTaps);
			for (int i = 0; i < kTaps; i++) {
				const int n = 2 * i + 1;
				const double s = 0.5 * kPi * (n - kTaps), x = n / 256.0;
				k[i] = float(0.5 * std::sin(s) / s * (0.42 - 0.5 * std::cos(2 * kPi * x) + 0.08 * std::cos(4 * kPi * x)));
			}
			return k;
		}();
		return kernel.data();
	}
	static float dot(const float *newest, const float *kernel) {
		const float *samples = newest - (kTaps - 1);
		float sum = 0;
		for (int i = 0; i < kTaps; i++) sum += samples[i] * kernel[i]; // Both kernels are symmetric.
		return sum;
	}
	float shape(float x) const {
		const float position = 0.5f * (x + 1) * (curve.size() - 1);
		if (position <= 0) return curve.front();
		if (position >= curve.size() - 1) return curve.back();
		const int index = int(position);
		const float f = position - index;
		return curve[index] * (1 - f) + curve[index + 1] * f;
	}

public:
	void assign(std::vector<float> values, bool twice) { curve = std::move(values); oversample = twice; }
	int tail_blocks() const override { return 3; }
	void reset() override { std::memset(up, 0, sizeof up); std::memset(even, 0, sizeof even); std::memset(odd, 0, sizeof odd); }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = in.channels;
		for (int c = 0; c < in.channels; c++) {
			if (curve.empty()) { std::copy_n(in.data[c], kBlock, out.data[c]); continue; }
			if (!oversample) { for (int i = 0; i < kBlock; i++) out.data[c][i] = shape(in.data[c][i]); continue; }
			float *u = up[c], *e = even[c], *o = odd[c];
			std::memmove(u, u + kBlock, kTaps * sizeof(float)); std::memmove(e, e + kBlock, kTaps * sizeof(float)); std::memmove(o, o + kBlock, kTaps * sizeof(float));
			std::copy_n(in.data[c], kBlock, u + kTaps);
			for (int i = 0; i < kBlock; i++) {
				const int n = kTaps + i;
				e[n] = shape(u[n - kTaps / 2]);
				o[n] = shape(dot(u + n, up_kernel()));
				out.data[c][i] = 0.5f * e[n - kTaps / 2] + dot(o + n - 1, down_kernel());
			}
		}
		if (in.channels == 1 && oversample) { std::memcpy(up[1], up[0], sizeof up[0]); std::memcpy(even[1], even[0], sizeof even[0]); std::memcpy(odd[1], odd[0], sizeof odd[0]); }
	}
};

class Splitter : public Node {
public:
	explicit Splitter(int channels) { outputs.resize(std::max(1, channels)); }
	void process() override {
		for (size_t n = 0; n < outputs.size(); n++) {
			outputs[n].channels = 1;
			if (int(n) < inputs[0].channels) std::copy_n(inputs[0].data[n], kBlock, outputs[n].data[0]);
			else outputs[n].clear();
		}
	}
};

class Merger : public Node {
public:
	Merger() { inputs.resize(2); }
	void process() override {
		Signal &out = outputs[0];
		out.channels = 2;
		for (int n = 0; n < 2; n++) for (int i = 0; i < kBlock; i++)
			out.data[n][i] = inputs[n].channels == 2 ? 0.5f * (inputs[n].data[0][i] + inputs[n].data[1][i]) : inputs[n].data[0][i];
	}
};

class Panner : public Node { // StereoPannerNode's equal-power law.
	Param pan;

public:
	Param *param(const std::string &name) override { return name == "pan" ? &pan : nullptr; }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = 2;
		for (int i = 0; i < kBlock; i++) {
			const double p = std::clamp(pan.next(), -1.0, 1.0);
			if (in.channels == 1) {
				const double angle = (p + 1) * kPi / 4;
				out.data[0][i] = float(in.data[0][i] * std::cos(angle));
				out.data[1][i] = float(in.data[0][i] * std::sin(angle));
			} else {
				const double angle = (p <= 0 ? p + 1 : p) * kPi / 2, l = in.data[0][i], r = in.data[1][i];
				out.data[0][i] = float(p <= 0 ? l + r * std::cos(angle) : l * std::cos(angle));
				out.data[1][i] = float(p <= 0 ? r * std::sin(angle) : r + l * std::sin(angle));
			}
		}
	}
};

class Delay : public Node {
	Param time, wow, flutter; // Seconds of slow and fast speed drift, as in a tape transport.
	double slow = 0, fast = 0;
	std::vector<float> line[2];
	int head = 0;

public:
	Delay() { for (auto &l : line) l.assign(8192, 0.f); }
	Param *param(const std::string &name) override { return name == "delayTime" ? &time : name == "wow" ? &wow : name == "flutter" ? &flutter : nullptr; }
	int tail_blocks() const override { return 64; }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = 2;
		for (int i = 0; i < kBlock; i++, head = (head + 1) & 8191) {
			double seconds = time.next();
			if (wow.moving() || flutter.moving() || wow.value || flutter.value) {
				seconds += wow.next() * std::sin(2 * kPi * slow) + flutter.next() * std::sin(2 * kPi * fast);
				slow = std::fmod(slow + 0.55 / kRate, 1.0);
				fast = std::fmod(fast + 6.3 / kRate, 1.0);
			}
			const double samples = std::clamp(seconds * kRate, 0.0, 8000.0);
			const int whole = int(samples);
			const float f = float(samples - whole);
			for (int c = 0; c < 2; c++) {
				line[c][head] = in.data[in.channels == 2 ? c : 0][i];
				out.data[c][i] = line[c][(head - whole) & 8191] * (1 - f) + line[c][(head - whole - 1) & 8191] * f;
			}
		}
	}
};

// Uniformly partitioned overlap-save convolution (block 128, transform 256).
class Convolver : public Node {
	using Bin = std::complex<float>;
	static constexpr int kSize = 256, kBins = 129;
	std::vector<Bin> impulse[2], history[2];
	float window[2][kSize] = {};
	int parts = 0, head = 0;
	static void transform(Bin *x, bool inverse) {
		static const auto twiddles = [] { std::vector<Bin> t(kSize / 2); for (int i = 0; i < kSize / 2; i++) t[i] = std::polar(1.f, float(-2 * kPi * i / kSize)); return t; }();
		for (int i = 1, j = 0; i < kSize; i++) { int bit = kSize >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) std::swap(x[i], x[j]); }
		for (int len = 2; len <= kSize; len <<= 1) for (int i = 0; i < kSize; i += len) for (int k = 0; k < len / 2; k++) {
			const Bin w = inverse ? std::conj(twiddles[k * kSize / len]) : twiddles[k * kSize / len], odd = x[i + k + len / 2] * w, even = x[i + k];
			x[i + k] = even + odd; x[i + k + len / 2] = even - odd;
		}
	}

public:
	void assign(const Buffer &buffer) {
		const std::vector<float> *source[2] = { &buffer.left, buffer.mono ? &buffer.left : &buffer.right };
		double power = 0;
		for (int c = 0; c < 2; c++) for (float v : *source[c]) power += double(v) * v;
		power = std::max(0.000125, std::sqrt(power / (2.0 * std::max<size_t>(1, buffer.left.size()))));
		const float scale = float(0.00125 / power * 44100.0 / kRate); // Web Audio's equal-power normalization.
		parts = int((buffer.left.size() + kBlock - 1) / kBlock); head = 0;
		for (int c = 0; c < 2; c++) {
			impulse[c].assign(parts * kBins, Bin()); history[c].assign(parts * kBins, Bin());
			for (int p = 0; p < parts; p++) {
				Bin x[kSize] = {};
				for (int i = 0; i < kBlock && size_t(p * kBlock + i) < source[c]->size(); i++) x[i] = (*source[c])[p * kBlock + i] * scale;
				transform(x, false);
				std::copy_n(x, kBins, &impulse[c][p * kBins]);
			}
		}
	}
	int tail_blocks() const override { return parts + 2; }
	void reset() override { for (int c = 0; c < 2; c++) { std::fill(history[c].begin(), history[c].end(), Bin()); std::fill_n(window[c], kSize, 0.f); } }
	void process() override {
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = 2;
		if (!parts) return out.clear();
		head = (head + parts - 1) % parts;
		for (int c = 0; c < 2; c++) {
			std::copy_n(window[c] + kBlock, kBlock, window[c]);
			std::copy_n(in.data[in.channels == 2 ? c : 0], kBlock, window[c] + kBlock);
			Bin x[kSize], sum[kSize] = {};
			for (int i = 0; i < kSize; i++) x[i] = window[c][i];
			transform(x, false);
			std::copy_n(x, kBins, &history[c][head * kBins]);
			for (int p = 0; p < parts; p++) {
				const float *a = reinterpret_cast<const float *>(&history[c][((head + p) % parts) * kBins]), *b = reinterpret_cast<const float *>(&impulse[c][p * kBins]);
				float *s = reinterpret_cast<float *>(sum);
				for (int k = 0; k < kBins * 2; k += 2) { s[k] += a[k] * b[k] - a[k + 1] * b[k + 1]; s[k + 1] += a[k] * b[k + 1] + a[k + 1] * b[k]; }
			}
			for (int k = 1; k < kSize / 2; k++) sum[kSize - k] = std::conj(sum[k]);
			transform(sum, true);
			for (int i = 0; i < kBlock; i++) out.data[c][i] = sum[kBlock + i].real() / kSize;
		}
	}
};

// Port of the behaviour of Chromium's DynamicsCompressor: soft knee, make-up gain, 6 ms look-ahead
// and a program-dependent release.
class Compressor : public Node {
	Param threshold, knee, ratio, attack, release;
	std::vector<float> ahead[2];
	int head = 0;
	double detector = 0, reduction = 1, worst = -1;
	double linear_threshold = 0, knee_threshold = 0, knee_db = 0, knee_out_db = 0, slope = 1, k = 1, master = 1;
	double cached[3] = { 1e9, 0, 0 };

	double curve(double x, double s) const { return x < linear_threshold ? x : linear_threshold + (1 - std::exp(-s * (x - linear_threshold))) / s; }
	double saturate(double x) const { return x < knee_threshold ? curve(x, k) : to_linear(knee_out_db + slope * (to_db(x) - knee_db)); }
	void update() {
		if (cached[0] == threshold.value && cached[1] == knee.value && cached[2] == ratio.value) return;
		cached[0] = threshold.value; cached[1] = knee.value; cached[2] = ratio.value;
		linear_threshold = to_linear(threshold.value);
		slope = 1 / ratio.value;
		knee_db = threshold.value + knee.value;
		knee_threshold = to_linear(knee_db);
		double low = 0.1, high = 10000;
		k = 5;
		for (int i = 0; i < 15; i++) {
			double at = 1;
			if (knee_threshold >= linear_threshold) {
				const double x2 = knee_threshold * 1.001;
				at = (to_db(curve(x2, k)) - to_db(curve(knee_threshold, k))) / (to_db(x2) - knee_db);
			}
			(at < slope ? high : low) = k;
			k = std::sqrt(low * high);
		}
		knee_out_db = to_db(curve(knee_threshold, k));
		master = std::pow(1 / saturate(1), 0.6);
	}

public:
	Compressor() {
		threshold.set(-24); knee.set(30); ratio.set(12); attack.set(0.003); release.set(0.25);
		for (auto &a : ahead) a.assign(1024, 0.f);
	}
	Param *param(const std::string &name) override {
		return name == "threshold" ? &threshold : name == "knee" ? &knee : name == "ratio" ? &ratio : name == "attack" ? &attack : name == "release" ? &release : nullptr;
	}
	int tail_blocks() const override { return 400; }
	void process() override {
		update();
		const Signal &in = inputs[0];
		Signal &out = outputs[0];
		out.channels = 2; // Always stereo, even from a mono input: a panner after it then adds both sides.
		const double attack_frames = std::max(0.001, attack.value) * kRate, r = release.value * kRate;
		const double y1 = r * 0.09, y2 = r * 0.16, y3 = r * 0.42, y4 = r * 0.98;
		const double ka = y1;
		const double kb = -1.5788320352845888 * y1 + 2.3305837032074286 * y2 - 0.9141194204840429 * y3 + 0.1623677525612032 * y4;
		const double kc = 0.5334142869106424 * y1 - 1.272736789213631 * y2 + 0.9258856042207512 * y3 - 0.18656310191776226 * y4;
		const double kd = 0.08783463138207234 * y1 - 0.1694162967925622 * y2 + 0.08588057951595272 * y3 - 0.00429891410546283 * y4;
		const double ke = -0.042416883008123074 * y1 + 0.1115693827987602 * y2 - 0.09764676325265872 * y3 + 0.028494263462021576 * y4;
		const int delay = int(0.006 * kRate);
		for (int start = 0; start < kBlock; start += 32) {
			const double wanted = std::asin(std::clamp(detector, 0.0, 1.0)) / (kPi / 2);
			const bool releasing = wanted > reduction;
			double difference = wanted <= 0 ? (releasing ? -1 : 1) : to_db(reduction / wanted), envelope;
			if (releasing) {
				worst = -1;
				const double x = 0.25 * (std::clamp(difference, -12.0, 0.0) + 12);
				envelope = to_linear(5 / (ka + x * (kb + x * (kc + x * (kd + x * ke)))));
			} else {
				if (worst == -1 || worst < difference) worst = difference;
				envelope = 1 - std::pow(0.25 / std::max(0.5, worst), 1 / attack_frames);
			}
			for (int i = start; i < start + 32; i++, head = (head + 1) & 1023) {
				double level = 0;
				for (int c = 0; c < in.channels; c++) { ahead[c][head] = in.data[c][i]; level = std::max(level, double(std::abs(in.data[c][i]))); }
				if (in.channels == 1) ahead[1][head] = ahead[0][head];
				const double attenuation = level <= 0.0001 ? 1 : saturate(level) / level;
				const double recover = to_linear(std::max(2.0, -to_db(attenuation)) / (0.0025 * kRate)) - 1;
				detector = std::min(1.0, detector + (attenuation - detector) * (attenuation > detector ? recover : 1));
				reduction = std::min(1.0, envelope < 1 ? reduction + (wanted - reduction) * envelope : reduction * envelope);
				const float total = float(master * std::sin(kPi / 2 * reduction));
				for (int c = 0; c < 2; c++) out.data[c][i] = ahead[c][(head - delay) & 1023] * total;
			}
		}
	}
};

class Analyser : public Node {
	std::shared_ptr<Engine::Shared> shared;

public:
	explicit Analyser(std::shared_ptr<Engine::Shared> s) : shared(std::move(s)) {}
	int tail_blocks() const override { return 20; }
	void process() override {
		outputs[0] = inputs[0];
		uint32_t head = shared->head.load(std::memory_order_relaxed);
		const Signal &in = inputs[0];
		for (int i = 0; i < kBlock; i++) shared->ring[head++ & 2047] = in.channels == 2 ? 0.5f * (in.data[0][i] + in.data[1][i]) : in.data[0][i];
		shared->head.store(head, std::memory_order_release);
	}
};

class Player : public Node {
	std::shared_ptr<Engine::Shared> shared;
	std::shared_ptr<Buffer> buffer;
	double cursor = 0, rate = 1;
	bool loop = false, active = false;

public:
	explicit Player(std::shared_ptr<Engine::Shared> s) : shared(std::move(s)) {}
	bool generates() const override { return active; }
	void start(std::shared_ptr<Buffer> b, double position, bool repeat, double speed) {
		buffer = std::move(b); cursor = position * kRate; loop = repeat; rate = speed; active = buffer && !buffer->left.empty();
		shared->finished = false;
	}
	void halt() { active = false; }
	void process() override {
		Signal &out = outputs[0];
		out.clear();
		if (!active) return;
		out.channels = buffer->mono ? 1 : 2; out.silent = false;
		const std::vector<float> *source[2] = { &buffer->left, &buffer->right };
		const int64_t length = int64_t(buffer->left.size());
		for (int i = 0; i < kBlock; i++) {
			if (cursor >= length) { if (loop) cursor = std::fmod(cursor, double(length)); else { active = false; shared->finished = true; break; } }
			const int64_t index = int64_t(cursor), after = index + 1 < length ? index + 1 : loop ? 0 : index;
			const float f = float(cursor - index);
			for (int c = 0; c < out.channels; c++) out.data[c][i] = (*source[c])[index] * (1 - f) + (*source[c])[after] * f;
			cursor += rate;
		}
		shared->position = cursor / kRate;
	}
};

// Short enveloped oscillators: the built-in demonstration melody.
class Notes : public Node {
	struct Voice { const std::vector<float> *table; double phase, step, level, fall; int left; };
	std::vector<Voice> voices;
	static const std::vector<float> &table(const std::string &wave, double frequency) {
		static std::mutex guard;
		static std::unordered_map<std::string, std::vector<float>> cache;
		const int harmonics = wave == "sine" ? 1 : std::max(1, int(kRate / 2 / frequency));
		std::lock_guard<std::mutex> hold(guard);
		auto &values = cache[wave + std::to_string(harmonics)];
		if (!values.empty()) return values;
		const auto series = [&](int count, double phase) {
			double sum = 0;
			for (int n = 1; n <= count; n++) {
				const double b = wave == "sine" ? 1 : wave == "square" ? (n % 2 ? 4 / (kPi * n) : 0) : wave == "sawtooth" ? 2 / (kPi * n) * (n % 2 ? 1 : -1) : 8 / (kPi * kPi * n * n) * std::sin(kPi * n / 2);
				sum += b * std::sin(2 * kPi * n * phase);
			}
			return sum;
		};
		double peak = 0; // Normalized to the peak of the full-bandwidth wave, as browsers do.
		for (int i = 0; i < 4096; i++) peak = std::max(peak, std::abs(series(wave == "sine" ? 1 : 2048, i / 4096.0)));
		values.resize(4097);
		for (int i = 0; i <= 4096; i++) values[i] = float(series(harmonics, i / 4096.0) / peak);
		return values;
	}

public:
	static const std::vector<float> &prepare(const std::string &wave, double frequency) { return table(wave, frequency); }
	bool generates() const override { return !voices.empty(); }
	void add(const std::vector<float> *samples, double frequency, double seconds, double level) {
		const int length = int(seconds * kRate);
		if (voices.size() < 32) voices.push_back({ samples, 0, frequency / kRate, level, std::pow(0.0001 / level, 1.0 / length), length });
	}
	void process() override {
		Signal &out = outputs[0];
		out.clear();
		if (voices.empty()) return;
		out.silent = false;
		for (auto &voice : voices) for (int i = 0; i < kBlock && voice.left > 0; i++, voice.left--) {
			const double position = voice.phase * 4096;
			const int index = int(position);
			const float f = float(position - index);
			out.data[0][i] += float(voice.level) * ((*voice.table)[index] * (1 - f) + (*voice.table)[index + 1] * f);
			voice.level *= voice.fall;
			voice.phase += voice.step; if (voice.phase >= 1) voice.phase -= 1;
		}
		voices.erase(std::remove_if(voices.begin(), voices.end(), [](const Voice &voice) { return voice.left <= 0; }), voices.end());
	}
};

// Sine generator, steady or sweeping from 20 Hz to 20 kHz and starting again.
class Tone : public Node {
	std::shared_ptr<Engine::Shared> shared;
	double phase = 0, frequency = 1000, sweep = 0, elapsed = 0;
	bool active = false;

public:
	explicit Tone(std::shared_ptr<Engine::Shared> s) : shared(std::move(s)) {}
	bool generates() const override { return active; }
	void start(double hertz, double seconds) { frequency = hertz; sweep = seconds; elapsed = phase = 0; active = true; }
	void halt() { active = false; }
	void process() override {
		Signal &out = outputs[0];
		out.clear();
		if (!active) return;
		out.silent = false;
		for (int i = 0; i < kBlock; i++) {
			double hertz = frequency;
			if (sweep > 0) {
				hertz = 20 * std::pow(1000.0, std::min(1.0, elapsed / sweep));
				elapsed += 1 / kRate;
				if (elapsed > sweep + 0.03) elapsed = 0;
			}
			out.data[0][i] = float(std::sin(2 * kPi * phase));
			phase = std::fmod(phase + hertz / kRate, 1.0);
		}
		shared->position = elapsed;
	}
};

// Hiss of tapes, records and empty radio channels, and pink noise for measurements.
class Noise : public Node {
	enum Kind { WHITE, PINK, TAPE, VINYL } kind = WHITE;
	uint32_t seed = 0;
	double soft[2] = {}, pink[7] = {};
	int wait = 0, tick = 0, length = 0; // Dust in the groove.
	double loud = 0, sides[2] = {};
	bool active = false;
	double random() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return seed / 4294967296.0; }
	void rest() { wait = int((0.22 + random() * 1.45) * kRate); }

public:
	Noise(const std::string &name, int id) : kind(name == "pink" ? PINK : name == "tape" ? TAPE : name == "vinyl" ? VINYL : WHITE), seed(2654435761u * uint32_t(id + 1) | 1) {}
	bool generates() const override { return active; }
	void start() { active = true; length = tick = 0; rest(); }
	void halt() { active = false; }
	void process() override {
		Signal &out = outputs[0];
		out.clear();
		if (!active) return;
		out.silent = false;
		out.channels = kind == TAPE || kind == VINYL ? 2 : 1;
		for (int i = 0; i < kBlock; i++) {
			const double white = random() * 2 - 1;
			if (kind == WHITE) { out.data[0][i] = float(white); continue; }
			if (kind == PINK) {
				static const double keep[6] = { 0.99886, 0.99332, 0.969, 0.8665, 0.55, -0.7616 }, add[6] = { 0.0555179, 0.0750759, 0.153852, 0.3104856, 0.5329522, -0.016898 };
				double sum = pink[6] + white * 0.5362;
				for (int k = 0; k < 6; k++) sum += pink[k] = keep[k] * pink[k] + white * add[k];
				pink[6] = white * 0.115926;
				out.data[0][i] = float(sum * 0.11);
				continue;
			}
			const double other = random() * 2 - 1;
			if (kind == TAPE) { out.data[0][i] = float(white * 0.35); out.data[1][i] = float(other * 0.35); continue; }
			soft[0] = 0.6 * soft[0] + 0.4 * white;
			soft[1] = 0.6 * soft[1] + 0.4 * other;
			double click = 0;
			if (tick < length) {
				const double at = double(tick) / length;
				click = loud * (random() * 1.2 - 0.6 + std::sin(tick * 0.8) * 0.35) * std::min(1.0, at * 30) * std::exp(-at * 7);
				if (++tick == length) rest();
			} else if (--wait <= 0) {
				const double angle = ((random() - 0.5) * 0.8 + 1) * kPi / 4;
				tick = 0; length = int((0.0015 + random() * 0.004) * kRate); loud = 0.16 + random() * 0.24;
				sides[0] = std::cos(angle); sides[1] = std::sin(angle);
			}
			for (int c = 0; c < 2; c++) out.data[c][i] = float(soft[c] * 0.2 + click * sides[c]);
		}
	}
};

// Sound that arrives from an input of the computer, with a short reserve against gaps.
class Input : public Node {
	std::vector<float> ring = std::vector<float>(2 * 16384, 0.f);
	uint32_t head = 0, tail = 0;
	bool ready = false;

public:
	bool generates() const override { return head != tail; }
	void push(const std::vector<float> &frames) {
		for (size_t i = 0; i + 1 < frames.size(); i += 2, head++) { ring[2 * (head & 16383)] = frames[i]; ring[2 * (head & 16383) + 1] = frames[i + 1]; }
		if (head - tail > 9600) tail = head - 2400; // Never let the delay build up.
	}
	void process() override {
		Signal &out = outputs[0];
		out.clear();
		if (!ready && head - tail < 1440) return;
		ready = head - tail >= uint32_t(kBlock);
		if (!ready) return;
		out.channels = 2; out.silent = false;
		for (int i = 0; i < kBlock; i++, tail++) for (int c = 0; c < 2; c++) out.data[c][i] = ring[2 * (tail & 16383) + c];
	}
};

// ---------------------------------------------------------------- Engine

Engine::Engine() {
	auto node = std::make_unique<Gain>();
	output = node.get();
	nodes[0] = std::move(node);
}
Engine::~Engine() = default;

void Engine::post(Command command) {
	std::lock_guard<std::mutex> hold(lock);
	pending.push_back(std::move(command));
}

int Engine::create(const std::string &kind, const std::string &type, int channels) {
	const int id = next_id++;
	std::shared_ptr<Shared> state;
	if (kind == "analyser" || kind == "player" || kind == "tone") state = shared[id] = std::make_shared<Shared>();
	Node *node = kind == "gain" ? static_cast<Node *>(new Gain) : kind == "biquad" ? new Biquad(type) : kind == "iir" ? new Iir : kind == "shaper" ? new Shaper
			: kind == "splitter" ? new Splitter(channels) : kind == "merger" ? new Merger : kind == "panner" ? new Panner : kind == "delay" ? new Delay : kind == "convolver" ? new Convolver
			: kind == "compressor" ? new Compressor : kind == "analyser" ? static_cast<Node *>(new Analyser(state)) : kind == "player" ? new Player(state) : kind == "notes" ? static_cast<Node *>(new Notes)
			: kind == "tone" ? new Tone(state) : kind == "noise" ? new Noise(type, id) : kind == "input" ? static_cast<Node *>(new Input) : nullptr;
	if (!node) return -1;
	node->id = id;
	post([this, id, node] { nodes[id].reset(node); dirty = true; });
	return id;
}

void Engine::destroy(int id) {
	shared.erase(id);
	smoothed.erase(id);
	post([this, id] {
		auto found = nodes.find(id);
		if (id == 0 || found == nodes.end()) return;
		for (auto &[_, node] : nodes) node->edges.erase(std::remove_if(node->edges.begin(), node->edges.end(), [&](const Node::Edge &edge) { return edge.from == found->second.get(); }), node->edges.end());
		nodes.erase(found);
		dirty = true;
	});
}

void Engine::connect(int from, int to, int out, int in) {
	post([=, this] {
		auto a = nodes.find(from), b = nodes.find(to);
		if (a == nodes.end() || b == nodes.end() || out >= int(a->second->outputs.size()) || in >= int(b->second->inputs.size())) return;
		for (const auto &edge : b->second->edges) if (edge.from == a->second.get() && edge.output == out && edge.input == in) return;
		b->second->edges.push_back({ a->second.get(), out, in });
		dirty = true;
	});
}

void Engine::disconnect(int from, int to) {
	post([=, this] {
		auto a = nodes.find(from), b = nodes.find(to);
		if (a == nodes.end() || b == nodes.end()) return;
		auto &edges = b->second->edges;
		edges.erase(std::remove_if(edges.begin(), edges.end(), [&](const Node::Edge &edge) { return edge.from == a->second.get(); }), edges.end());
		dirty = true;
	});
}

void Engine::set_param(int id, const std::string &name, double value, double tau) {
	post([=, this] { if (auto found = nodes.find(id); found != nodes.end()) if (Param *param = found->second->param(name)) param->approach(value, tau); });
}
void Engine::ramp_param(int id, const std::string &name, double value, double seconds) {
	post([=, this] { if (auto found = nodes.find(id); found != nodes.end()) if (Param *param = found->second->param(name)) param->line(value, seconds); });
}

#define WITH_NODE(Type, id, body) post([=, this]() mutable { if (auto found = nodes.find(id); found != nodes.end()) if (auto *node = dynamic_cast<Type *>(found->second.get())) { body; } })
void Engine::set_coefficients(int id, std::vector<double> b, std::vector<double> a) { WITH_NODE(Iir, id, node->assign(std::move(b), std::move(a))); }
void Engine::set_curve(int id, std::vector<float> curve, bool oversample) { WITH_NODE(Shaper, id, node->assign(std::move(curve), oversample)); }
void Engine::set_impulse(int id, std::shared_ptr<Buffer> impulse) { WITH_NODE(Convolver, id, node->assign(*impulse)); }
void Engine::stop(int id) {
	post([=, this] {
		auto found = nodes.find(id);
		if (found == nodes.end()) return;
		if (auto *node = dynamic_cast<Player *>(found->second.get())) node->halt();
		if (auto *node = dynamic_cast<Tone *>(found->second.get())) node->halt();
		if (auto *node = dynamic_cast<Noise *>(found->second.get())) node->halt();
	});
}
void Engine::start(int id, double frequency, double sweep) {
	WITH_NODE(Tone, id, node->start(frequency, sweep));
	WITH_NODE(Noise, id, node->start());
}
void Engine::push(int id, std::vector<float> interleaved) { WITH_NODE(Input, id, node->push(interleaved)); }
void Engine::play(int id, std::shared_ptr<Buffer> buffer, double at, bool loop, double rate) {
	if (auto found = shared.find(id); found != shared.end()) { found->second->position = at; found->second->finished = false; }
	WITH_NODE(Player, id, node->start(buffer, at, loop, rate));
}
void Engine::note(int id, const std::string &wave, double frequency, double seconds, double level) {
	const std::vector<float> *samples = &Notes::prepare(wave, frequency); // Built here, never on the audio thread.
	WITH_NODE(Notes, id, node->add(samples, frequency, seconds, level));
}

double Engine::position(int id) { auto found = shared.find(id); return found == shared.end() ? 0 : found->second->position.load(); }
bool Engine::finished(int id) { auto found = shared.find(id); return found != shared.end() && found->second->finished.load(); }
void Engine::level(int id, float &rms, float &peak) {
	rms = peak = 0;
	auto found = shared.find(id);
	if (found == shared.end()) return;
	const uint32_t head = found->second->head.load(std::memory_order_acquire);
	double sum = 0;
	for (uint32_t i = 1; i <= 1024; i++) { const float v = found->second->ring[(head - i) & 2047]; sum += double(v) * v; peak = std::max(peak, std::abs(v)); }
	rms = float(std::sqrt(sum / 1024));
}

std::vector<float> Engine::spectrum(int id, double smoothing) {
	constexpr int size = 2048;
	std::vector<float> result(size / 2, -200.f);
	auto found = shared.find(id);
	if (found == shared.end()) return result;
	auto &before = smoothed[id];
	before.resize(size / 2);
	static const auto window = [] { std::vector<double> w(size); for (int i = 0; i < size; i++) w[i] = 0.42 - 0.5 * std::cos(2 * kPi * i / size) + 0.08 * std::cos(4 * kPi * i / size); return w; }();
	std::vector<std::complex<double>> x(size);
	const uint32_t head = found->second->head.load(std::memory_order_acquire);
	for (int i = 0; i < size; i++) x[i] = found->second->ring[(head + i) & 2047] * window[i];
	for (int i = 1, j = 0; i < size; i++) { int bit = size >> 1; for (; j & bit; bit >>= 1) j ^= bit; j ^= bit; if (i < j) std::swap(x[i], x[j]); }
	for (int length = 2; length <= size; length <<= 1) {
		const std::complex<double> step = std::polar(1.0, -2 * kPi / length);
		for (int i = 0; i < size; i += length) {
			std::complex<double> w = 1;
			for (int k = 0; k < length / 2; k++, w *= step) { const auto odd = x[i + k + length / 2] * w, even = x[i + k]; x[i + k] = even + odd; x[i + k + length / 2] = even - odd; }
		}
	}
	for (int i = 0; i < size / 2; i++) {
		before[i] = float(smoothing * before[i] + (1 - smoothing) * std::abs(x[i]) / size);
		result[i] = float(std::max(-200.0, to_db(before[i])));
	}
	return result;
}

float Engine::correlation(int left, int right) {
	auto a = shared.find(left), b = shared.find(right);
	if (a == shared.end() || b == shared.end()) return 2;
	const uint32_t head = std::min(a->second->head.load(std::memory_order_acquire), b->second->head.load(std::memory_order_acquire));
	double lr = 0, ll = 0, rr = 0;
	for (uint32_t i = 1; i <= 1024; i++) { const double l = a->second->ring[(head - i) & 2047], r = b->second->ring[(head - i) & 2047]; lr += l * r; ll += l * l; rr += r * r; }
	return ll > 1e-7 && rr > 1e-7 ? float(std::clamp(lr / std::sqrt(ll * rr), -1.0, 1.0)) : 2.f;
}

void Engine::visit(Node *node) {
	if (node->mark == pass) return;
	node->mark = pass;
	for (const auto &edge : node->edges) visit(edge.from);
	order.push_back(node);
}

void Engine::sort() {
	order.clear();
	pass++;
	visit(output);
	for (auto &[_, node] : nodes) visit(node.get()); // Meters run even when nothing listens to them.
	dirty = false;
}

void Engine::block() {
	if (lock.try_lock()) { running.swap(pending); lock.unlock(); }
	for (auto &command : running) command();
	running.clear();
	if (dirty) sort();
	for (Node *node : order) {
		for (auto &input : node->inputs) input.clear();
		for (const auto &edge : node->edges) {
			const Signal &from = edge.from->outputs[edge.output];
			Signal &to = node->inputs[edge.input];
			if (from.silent) continue;
			if (to.silent) { to = from; continue; }
			if (from.channels == 2 && to.channels == 1) { std::copy_n(to.data[0], kBlock, to.data[1]); to.channels = 2; }
			for (int c = 0; c < to.channels; c++) for (int i = 0; i < kBlock; i++) to.data[c][i] += from.data[from.channels == 2 ? c : 0][i];
		}
		bool active = node->generates();
		for (const auto &input : node->inputs) active |= !input.silent;
		node->quiet = active ? 0 : node->quiet + 1;
		if (node->quiet > node->tail_blocks()) {
			if (node->quiet == node->tail_blocks() + 1) node->reset();
			for (auto &out : node->outputs) out.clear();
			// Automation keeps advancing while a node is silent.
			for (const char *name : { "gain", "frequency", "delayTime", "wow", "flutter", "pan" }) if (Param *param = node->param(name)) if (param->moving()) for (int i = 0; i < kBlock; i++) param->next();
			continue;
		}
		for (auto &out : node->outputs) out.silent = false;
		node->process();
	}
}

void Engine::render(float *interleaved, int frames) {
	const Signal &out = output->outputs[0];
	for (int i = 0; i < frames; i++) {
		if (offset == kBlock) { block(); offset = 0; }
		interleaved[2 * i] = out.data[0][offset];
		interleaved[2 * i + 1] = out.data[out.channels == 2 ? 1 : 0][offset];
		offset++;
	}
}

std::vector<float> Engine::limit_curve(double limit) {
	std::vector<float> curve(4097);
	const double knee = limit * 0.85, width = std::max(0.0001, limit - knee);
	for (int i = 0; i < 4097; i++) {
		const double x = (i / 4096.0 * 2 - 1) * 4, a = std::abs(x);
		curve[i] = float((x < 0 ? -1 : 1) * (a <= knee ? a : knee + width * std::tanh((a - knee) / width)) / 4);
	}
	return curve;
}

std::vector<float> Engine::saturation_curve(double drive, double bias) {
	std::vector<float> curve(4097);
	const double offset = std::tanh(drive * bias), slope = drive * (1 - offset * offset);
	for (int i = 0; i < 4097; i++) curve[i] = float((std::tanh(drive * ((i / 4096.0 * 2 - 1) * 4 + bias)) - offset) / (slope * 4));
	return curve;
}

std::shared_ptr<Buffer> Engine::room_impulse(double decay) {
	auto buffer = std::make_shared<Buffer>();
	const int length = int(std::ceil(kRate * decay));
	uint32_t seed = 5371;
	buffer->mono = false;
	for (auto *channel : { &buffer->left, &buffer->right }) {
		channel->resize(length);
		for (int i = 0; i < length; i++) { seed = seed * 1664525u + 1013904223u; (*channel)[i] = float((seed / 4294967296.0 * 2 - 1) * std::pow(1 - double(i) / length, 2.5)); }
	}
	return buffer;
}

} // namespace lab
