extends SceneTree

func _initialize() -> void:
	var shift := WorkShift.new(0,1)
	var failures := 0
	var count := 0
	for boundary: float in [shift.rules.pass,shift.rules.win]:
		for offset: float in [-0.001,-0.0004,-1e-12,0.0,1e-12,0.0004,0.001]:
			var raw := boundary+offset
			var result := shift.assessment(raw)
			var points := float(result.points.replace(",","."))
			var expected := "ПОБЕДА" if raw >= 0.8 else ("ЧАСТИЧНЫЙ УСПЕХ" if raw >= 0.48 else "ПОРАЖЕНИЕ")
			var ok: bool = result.verdict == expected and (points >= 80) == (raw >= 0.8) and (points >= 48) == (raw >= 0.48)
			print("OK " if ok else "FAIL ",raw," ",result)
			failures += int(not ok)
			count += 1
	print("GRADES checks=",count," failed=",failures)
	quit(int(failures > 0))
