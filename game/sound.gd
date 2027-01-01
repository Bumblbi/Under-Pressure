extends AudioStreamPlayer
## Short, non-looping mechanical cues. One voice with a hard ceiling, initially silent.
const LEVELS := [0, 15, 30, 50, 75, 100]
const RATE := 22050
var level := 0
var clips: Dictionary = {}

func _ready() -> void:
	var noise := RandomNumberGenerator.new()
	noise.seed = 12
	for cue: String in ["switch","break","warning","pass","paper"]:
		var length := int(RATE * float({"switch":.062,"break":.29,"warning":.32,"pass":.24,"paper":.15}[cue]))
		var data := PackedByteArray()
		data.resize(length * 2)
		var prev := 0.
		for i in length:
			var t := float(i) / RATE
			var x := float(i) / length
			prev = lerpf(prev,noise.randf_range(-1.,1.),.44)
			var sample := 0.
			match cue:
				"switch": sample = (prev + .43*sin(TAU*418.*t))*exp(-5.*x)
				"break": sample = (.5*sin(TAU*(141.-85.*x)*t)+prev)*exp(-4.*x)
				"warning": sample = .5*sin(TAU*322.*t)*pow(sin(TAU*x),2.)
				"pass": sample = .55*sin(TAU*579.*t)*exp(-3.*x)
				"paper": sample = prev*sin(PI*x)*(.55+.35*sin(t*92.))
			var fade := minf(1.,minf(i,length-1-i)/40.)
			data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*fade*12500.))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.data = data
		clips[cue] = wav

func cycle(mute:=false) -> void:
	stop()
	level = 0 if mute else LEVELS[(LEVELS.find(level)+1)%LEVELS.size()]
	if level:
		volume_db = linear_to_db(.6*level/100.)
		cue("switch")

func cue(key:String) -> void:
	if not level: return
	if playing and key=="switch": return
	stream = clips[key]
	play()
