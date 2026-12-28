// Godot bindings: LabAudio owns the graph, LabStream plays it through an AudioStreamPlayer.
#include "engine.hpp"

#include <godot_cpp/classes/audio_frame.hpp>
#include <godot_cpp/classes/audio_stream.hpp>
#include <godot_cpp/classes/audio_stream_playback_resampled.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

static std::string text(const String &value) { return std::string(value.utf8().get_data()); }

class LabAudio : public RefCounted {
	GDCLASS(LabAudio, RefCounted)
	std::unordered_map<int, std::shared_ptr<lab::Buffer>> buffers;
	Dictionary targets; // "id.param" -> last requested value, for inspection and tests.
	int next_buffer = 1;
	static void remember(Dictionary &into, int id, const String &name, double value) { into[String::num_int64(id) + "." + name] = value; }

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("create_node", "kind", "type", "channels"), &LabAudio::create_node, DEFVAL(""), DEFVAL(2));
		ClassDB::bind_method(D_METHOD("free_node", "id"), &LabAudio::free_node);
		ClassDB::bind_method(D_METHOD("connect_nodes", "from", "to", "output", "input"), &LabAudio::connect_nodes, DEFVAL(0), DEFVAL(0));
		ClassDB::bind_method(D_METHOD("disconnect_nodes", "from", "to"), &LabAudio::disconnect_nodes);
		ClassDB::bind_method(D_METHOD("set_param", "id", "name", "value", "time_constant"), &LabAudio::set_param, DEFVAL(0.0));
		ClassDB::bind_method(D_METHOD("ramp_param", "id", "name", "value", "seconds"), &LabAudio::ramp_param);
		ClassDB::bind_method(D_METHOD("get_param", "id", "name"), &LabAudio::get_param);
		ClassDB::bind_method(D_METHOD("set_coefficients", "id", "b", "a"), &LabAudio::set_coefficients);
		ClassDB::bind_method(D_METHOD("set_limit_curve", "id", "limit"), &LabAudio::set_limit_curve);
		ClassDB::bind_method(D_METHOD("set_saturation_curve", "id", "drive", "asymmetry", "oversample"), &LabAudio::set_saturation_curve);
		ClassDB::bind_method(D_METHOD("set_room", "id", "decay"), &LabAudio::set_room);
		ClassDB::bind_method(D_METHOD("load_audio", "bytes"), &LabAudio::load_audio);
		ClassDB::bind_method(D_METHOD("audio_duration", "buffer"), &LabAudio::audio_duration);
		ClassDB::bind_method(D_METHOD("free_audio", "buffer"), &LabAudio::free_audio);
		ClassDB::bind_method(D_METHOD("play", "id", "buffer", "position", "loop", "rate"), &LabAudio::play, DEFVAL(0.0), DEFVAL(false), DEFVAL(1.0));
		ClassDB::bind_method(D_METHOD("stop", "id"), &LabAudio::stop);
		ClassDB::bind_method(D_METHOD("note", "id", "wave", "frequency", "seconds", "level"), &LabAudio::note);
		ClassDB::bind_method(D_METHOD("position", "id"), &LabAudio::position);
		ClassDB::bind_method(D_METHOD("finished", "id"), &LabAudio::finished);
		ClassDB::bind_method(D_METHOD("level", "id"), &LabAudio::level);
		ClassDB::bind_method(D_METHOD("start", "id", "frequency", "sweep"), &LabAudio::start, DEFVAL(0.0), DEFVAL(0.0));
		ClassDB::bind_method(D_METHOD("push", "id", "frames"), &LabAudio::push);
		ClassDB::bind_method(D_METHOD("spectrum", "id", "smoothing"), &LabAudio::spectrum, DEFVAL(0.8));
		ClassDB::bind_method(D_METHOD("correlation", "left", "right"), &LabAudio::correlation);
		ClassDB::bind_method(D_METHOD("audio_channels", "buffer"), &LabAudio::audio_channels);
		ClassDB::bind_method(D_METHOD("render", "frames"), &LabAudio::render);
	}

public:
	std::shared_ptr<lab::Engine> engine = std::make_shared<lab::Engine>();
	int create_node(const String &kind, const String &type, int channels) { return engine->create(text(kind), text(type), channels); }
	void free_node(int id) { engine->destroy(id); }
	void connect_nodes(int from, int to, int output, int input) { engine->connect(from, to, output, input); }
	void disconnect_nodes(int from, int to) { engine->disconnect(from, to); }
	void set_param(int id, const String &name, double value, double tau) { remember(targets, id, name, value); engine->set_param(id, text(name), value, tau); }
	void ramp_param(int id, const String &name, double value, double seconds) { remember(targets, id, name, value); engine->ramp_param(id, text(name), value, seconds); }
	Variant get_param(int id, const String &name) const { return targets.get(String::num_int64(id) + "." + name, Variant()); }
	void set_coefficients(int id, const PackedFloat64Array &b, const PackedFloat64Array &a) { engine->set_coefficients(id, { b.ptr(), b.ptr() + b.size() }, { a.ptr(), a.ptr() + a.size() }); }
	void set_limit_curve(int id, double limit) { engine->set_curve(id, lab::Engine::limit_curve(limit), true); }
	void set_saturation_curve(int id, double drive, double asymmetry, bool oversample) { engine->set_curve(id, lab::Engine::saturation_curve(drive, asymmetry), oversample); }
	void set_room(int id, double decay) { engine->set_impulse(id, lab::Engine::room_impulse(decay)); }
	int load_audio(const PackedByteArray &bytes) {
		auto buffer = lab::Engine::decode(bytes.ptr(), size_t(bytes.size()));
		if (!buffer) return 0;
		buffers[next_buffer] = buffer;
		return next_buffer++;
	}
	double audio_duration(int buffer) const { auto found = buffers.find(buffer); return found == buffers.end() ? 0 : found->second->duration(); }
	void free_audio(int buffer) { buffers.erase(buffer); }
	void play(int id, int buffer, double position, bool loop, double rate) { if (auto found = buffers.find(buffer); found != buffers.end()) engine->play(id, found->second, position, loop, rate); }
	void stop(int id) { engine->stop(id); }
	void note(int id, const String &wave, double frequency, double seconds, double level) { engine->note(id, text(wave), frequency, seconds, level); }
	double position(int id) { return engine->position(id); }
	bool finished(int id) { return engine->finished(id); }
	Vector2 level(int id) { float rms = 0, peak = 0; engine->level(id, rms, peak); return Vector2(rms, peak); }
	void start(int id, double frequency, double sweep) { engine->start(id, frequency, sweep); }
	void push(int id, const PackedVector2Array &frames) {
		const float *samples = reinterpret_cast<const float *>(frames.ptr());
		engine->push(id, { samples, samples + 2 * frames.size() });
	}
	PackedFloat32Array spectrum(int id, double smoothing) {
		const auto values = engine->spectrum(id, smoothing);
		PackedFloat32Array out;
		out.resize(int64_t(values.size()));
		std::copy(values.begin(), values.end(), out.ptrw());
		return out;
	}
	double correlation(int left, int right) { return engine->correlation(left, right); }
	int audio_channels(int buffer) const { auto found = buffers.find(buffer); return found == buffers.end() ? 0 : found->second->mono ? 1 : 2; }
	PackedFloat32Array render(int frames) { PackedFloat32Array out; out.resize(frames * 2); engine->render(out.ptrw(), frames); return out; }
};

class LabPlayback : public AudioStreamPlaybackResampled {
	GDCLASS(LabPlayback, AudioStreamPlaybackResampled)
	bool active = false;

protected:
	static void _bind_methods() {}

public:
	std::shared_ptr<lab::Engine> engine;
	void _start(double) override { active = true; begin_resample(); }
	void _stop() override { active = false; }
	bool _is_playing() const override { return active; }
	int32_t _get_loop_count() const override { return 0; }
	double _get_playback_position() const override { return 0; }
	void _seek(double) override {}
	float _get_stream_sampling_rate() const override { return float(lab::kRate); }
	int32_t _mix_resampled(AudioFrame *frames, int32_t count) override {
		static_assert(sizeof(AudioFrame) == 2 * sizeof(float));
		if (!engine) return 0;
		engine->render(reinterpret_cast<float *>(frames), count);
		return count;
	}
};

class LabStream : public AudioStream {
	GDCLASS(LabStream, AudioStream)
	Ref<LabAudio> audio;

protected:
	static void _bind_methods() { ClassDB::bind_method(D_METHOD("set_audio", "audio"), &LabStream::set_audio); }

public:
	void set_audio(const Ref<LabAudio> &value) { audio = value; }
	Ref<AudioStreamPlayback> _instantiate_playback() const override {
		Ref<LabPlayback> playback;
		playback.instantiate();
		if (audio.is_valid()) playback->engine = audio->engine;
		return playback;
	}
	String _get_stream_name() const override { return "Audio Lab"; }
	double _get_length() const override { return 0; }
	bool _is_monophonic() const override { return true; }
};

static void initialize(ModuleInitializationLevel level) {
	if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
	GDREGISTER_CLASS(LabAudio);
	GDREGISTER_CLASS(LabPlayback);
	GDREGISTER_CLASS(LabStream);
}
static void terminate(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT audiolab_init(GDExtensionInterfaceGetProcAddress address, GDExtensionClassLibraryPtr library, GDExtensionInitialization *initialization) {
	GDExtensionBinding::InitObject init(address, library, initialization);
	init.register_initializer(initialize);
	init.register_terminator(terminate);
	init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init.init();
}

#ifdef __linux__
// Zig links shared objects without the usual start files, so nothing runs the static destructors
// when Godot unloads the library, and the process would call them later in unmapped memory.
extern "C" void *__dso_handle;
extern "C" void __cxa_finalize(void *);
__attribute__((destructor)) static void finalize_library() { __cxa_finalize(&__dso_handle); }
#endif
