// Real-time audio graph with the processing rules of the Web Audio API, which the original
// Audio Lab was tuned against. Pure C++: nothing here depends on Godot.
#pragma once
#include <atomic>
#include <cstdint>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <unordered_map>
#include <vector>

namespace lab {

constexpr int kBlock = 128;
constexpr double kRate = 48000.0;

struct Buffer { // Two planar channels; the simulator never needs more.
	std::vector<float> left, right;
	bool mono = true;
	double duration() const { return left.size() / kRate; }
};

struct Signal {
	float data[2][kBlock] = {};
	int channels = 1;
	bool silent = true;
	void clear() { std::fill(&data[0][0], &data[0][0] + 2 * kBlock, 0.f); channels = 1; silent = true; }
};

struct Param {
	double value = 0, target = 0, rate = 0, step = 0;
	int ramp = 0;
	void set(double v) { value = target = v; rate = 0; ramp = 0; }
	void approach(double v, double tau);
	void line(double v, double seconds);
	bool moving() const { return ramp > 0 || value != target; }
	double next();
};

class Node {
public:
	int id = 0;
	std::vector<Signal> inputs{ 1 }, outputs{ 1 };
	struct Edge { Node *from; int output, input; };
	std::vector<Edge> edges;
	virtual ~Node() = default;
	virtual Param *param(const std::string &) { return nullptr; }
	virtual void process() = 0;
	virtual void reset() {}
	virtual int tail_blocks() const { return 0; }
	virtual bool generates() const { return false; }
	int quiet = 1 << 20;
	int mark = 0;
};

class Engine {
public:
	Engine();
	~Engine();
	// Called by the control thread. Structural changes are queued and applied between blocks.
	int create(const std::string &kind, const std::string &type, int channels);
	void destroy(int id);
	void connect(int from, int to, int output, int input);
	void disconnect(int from, int to);
	void set_param(int id, const std::string &name, double value, double tau);
	void ramp_param(int id, const std::string &name, double value, double seconds);
	void set_coefficients(int id, std::vector<double> b, std::vector<double> a);
	void set_curve(int id, std::vector<float> curve, bool oversample);
	void set_impulse(int id, std::shared_ptr<Buffer> impulse);
	void play(int id, std::shared_ptr<Buffer> buffer, double position, bool loop, double rate);
	void stop(int id);
	void note(int id, const std::string &wave, double frequency, double seconds, double level);
	double position(int id);
	bool finished(int id);
	void level(int id, float &rms, float &peak);
	// Steady generators: a sine (or a repeating logarithmic sweep when "sweep" is above zero) and noise.
	void start(int id, double frequency, double sweep);
	void push(int id, std::vector<float> interleaved); // Sound captured from an input of the computer.
	std::vector<float> spectrum(int id, double smoothing); // Decibels of 1024 bands, as an AnalyserNode gives.
	float correlation(int left, int right); // -1 to 1, or 2 when there is no signal.

	// Called by the audio thread (or by an offline render).
	void render(float *interleaved, int frames);

	static std::vector<float> limit_curve(double limit);
	static std::vector<float> saturation_curve(double drive, double bias);
	static std::shared_ptr<Buffer> room_impulse(double decay);
	static std::shared_ptr<Buffer> decode(const uint8_t *data, size_t size);

private:
	struct Shared { // Read by the control thread while the audio thread writes.
		std::atomic<double> position{ 0 };
		std::atomic<bool> finished{ false };
		std::vector<float> ring = std::vector<float>(2048, 0.f);
		std::atomic<uint32_t> head{ 0 };
	};
	friend class Player;
	friend class Tone;
	friend class Analyser;
	using Command = std::function<void()>;
	void post(Command command);
	void sort();
	void visit(Node *node);
	void block();

	std::mutex lock;
	std::vector<Command> pending, running;
	std::unordered_map<int, std::unique_ptr<Node>> nodes;
	std::unordered_map<int, std::shared_ptr<Shared>> shared;
	std::unordered_map<int, std::vector<float>> smoothed; // Control thread only.
	std::vector<Node *> order;
	bool dirty = true;
	int next_id = 1, pass = 0, offset = kBlock;
	Node *output = nullptr;
};

} // namespace lab
