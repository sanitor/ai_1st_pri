extends RefCounted

const F := preload("fixture.gd")
const ACTIONS := ["working", "waiting_user", "idle", "completed", "failed"]

# Bake two-link planar IK into rotation keys. The palm stays upright.
func library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for action in ACTIONS:
		var clip := Animation.new()
		clip.length = 2.0
		clip.loop_mode = Animation.LOOP_LINEAR
		for bone in ["Head", "Arm", "Forearm", "Palm"]:
			var track := clip.add_track(Animation.TYPE_POSITION_3D if bone == "Head" else Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("Skeleton3D:" + bone))
		for i in 61:
			var t := i / 30.0
			var wave := sin(PI*t)
			var head := F.HEAD + Vector3.UP*0.025*wave
			var hand := Vector3(-0.55, 0.18, 0.42)
			match action:
				"working":
					hand = Vector3(0.14*sin(TAU*t), -F.TIP.y, 0.42)
				"waiting_user":
					head.x -= 0.07
					hand = head + F.CHEEK + Vector3.BACK*F.HAND_RADIUS
				"completed":
					hand = Vector3(-0.66+0.12*wave, 1.53, 0.42)
				"failed":
					head.y -= 0.19
					hand.x += 0.21
			var d := hand - F.SHOULDER
			assert(d.length() <= 2*F.LENGTH)
			var bend := acos(d.length() / (2*F.LENGTH))
			if d.y > 0:
				bend = -bend
			var angle := atan2(d.y,d.x) - bend
			clip.position_track_insert_key(0,t,head)
			clip.rotation_track_insert_key(1,t,Quaternion(Vector3.BACK,angle))
			clip.rotation_track_insert_key(2,t,Quaternion(Vector3.BACK,2*bend))
			clip.rotation_track_insert_key(3,t,Quaternion(Vector3.BACK,-angle-2*bend))
		lib.add_animation(action,clip)
	return lib
