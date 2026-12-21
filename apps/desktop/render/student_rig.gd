extends Skeleton3D

# Meshes are authored in figure space. Convert a target to a local pose
# and remove the global rest offset when driving a rigid mesh or sleeve.
enum Joint { ROOT, NECK, HEAD, UPPER, FOREARM, HAND, CUFF }
const SKULL_BASE := Vector3(0,4.24,.08)

func bind_joints(neck: Vector3, shoulder: Vector3, elbow: Vector3, wrist: Vector3) -> void:
	var pivots := [Vector3.ZERO,neck,SKULL_BASE,shoulder,elbow,wrist,wrist]
	var parents := [-1,Joint.ROOT,Joint.NECK,Joint.ROOT,Joint.UPPER,Joint.FOREARM,Joint.FOREARM]
	for label in Joint.keys():
		var index := add_bone(label)
		var parent: int = parents[index]
		if parent >= 0:
			set_bone_parent(index,parent)
			set_bone_rest(index,Transform3D(Basis.IDENTITY,pivots[index]-pivots[parent]))
	reset_bone_poses()

func drive(index: int, target: Transform3D) -> Transform3D:
	var rest := get_bone_global_rest(index)
	var parent := get_bone_parent(index)
	set_bone_pose(index,get_bone_global_pose(parent).affine_inverse()*target*rest)
	return get_bone_global_pose(index)*rest.affine_inverse()
