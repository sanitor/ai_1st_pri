extends SceneTree

# Windows accepts PNG frames in ICO. Xcode compiles the macOS icon separately.
func _initialize() -> void:
	var sizes := [16,20,24,32,40,48,64,96,128,256]
	var svg := FileAccess.get_file_as_string("res://classroom.svg")
	var target := OS.get_cmdline_user_args()[0]
	var icon := FileAccess.open(target,FileAccess.WRITE)
	icon.store_16(0)
	icon.store_16(1)
	icon.store_16(sizes.size())
	var offset := 6+16*sizes.size()
	var frames := []
	var image := Image.new()
	assert(image.load_svg_from_string(svg,4.) == OK)
	for width in sizes:
		var frame := image.duplicate() as Image
		frame.resize(width,width,Image.INTERPOLATE_LANCZOS)
		var data := frame.save_png_to_buffer()
		assert(not data.is_empty() and frame.get_pixel(0,0).a < .1 and frame.get_pixel(width/2,width/2).a > .99)
		icon.store_8(width%256)
		icon.store_8(width%256)
		icon.store_16(0)
		icon.store_16(1)
		icon.store_16(32)
		icon.store_32(data.size())
		icon.store_32(offset)
		offset += data.size()
		frames.append(data)
	for data in frames:
		icon.store_buffer(data)
	icon.close()
	if OS.get_cmdline_user_args().size() > 1:
		var assets := OS.get_cmdline_user_args()[1]
		for size in [44,50,150]:
			var name := "StoreLogo" if size == 50 else "Square%dx%dLogo"%[size,size]
			for scale in [1,2,4]:
				var frame := image.duplicate() as Image
				frame.resize(size*scale,size*scale,Image.INTERPOLATE_LANCZOS)
				var suffix := "" if scale == 1 else ".scale-%d"%(scale*100)
				if frame.save_png(assets.path_join(name+suffix+".png")) != OK:
					quit(1)
					return
	print("PASS Windows icon")
	quit()
