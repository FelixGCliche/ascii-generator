extends GutTest

var _layer: TwoPass


class TwoPass:
	extends MultiPassLayer

	var shared := _make_param(&"amount", LayerParam.Type.FLOAT, 0.5)

	func _init() -> void:
		super()
		name = &"TwoPass"
		params = [shared]

	func _build_passes() -> Array[Layer]:
		return [_make_pass(&"A", 0), _make_pass(&"B", 1)]

	func _make_pass(pass_name: StringName, index: int) -> Layer:
		var pass_layer := Layer.new()
		pass_layer.name = pass_name
		var private := _make_param(&"index", LayerParam.Type.ENUM, index)
		private.options = PackedStringArray(["a", "b"])
		pass_layer.params = [shared, private]
		return pass_layer

	static func _make_param(
		param_name: StringName, type: LayerParam.Type, default: Variant
	) -> LayerParam:
		var param := LayerParam.new()
		param.name = param_name
		param.type = type
		param.default_value = default
		return param


func before_each() -> void:
	_layer = TwoPass.new()
	add_child_autofree(_layer)


func _source(w := 16, h := 8) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(w, h, false, Image.FORMAT_RGBA8))


func _passes() -> Array[Layer]:
	return _layer.get_passes()


func test_outer_viewport_never_renders() -> void:
	assert_eq(_layer.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	_layer.request_update()
	_layer.set_param(&"amount", 0.9)
	_layer.input_tex = _source()
	assert_eq(_layer.render_target_update_mode, SubViewport.UPDATE_DISABLED)


func test_passes_are_hidden_children() -> void:
	assert_eq(_passes().size(), 2)
	assert_eq(_layer.get_child_count(), 0)
	assert_eq(_layer.get_pass_stack().get_layers(), _passes())


func test_chain_wiring() -> void:
	var src := _source()
	_layer.input_tex = src
	var passes := _passes()
	assert_eq(passes[0].input_tex, src)
	assert_eq(passes[1].input_tex, passes[0].get_output())
	assert_eq(_layer.get_output(), passes[1].get_output())
	_layer.input_tex = null
	assert_null(passes[0].input_tex)


func test_initial_values_reach_passes() -> void:
	for pass_layer in _passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 0.5, 0.0001)
	assert_eq(_passes()[0].get_param(&"index"), 0)
	assert_eq(_passes()[1].get_param(&"index"), 1)


func test_set_param_forwards_by_name() -> void:
	_layer.set_param(&"amount", 0.25)
	for pass_layer in _passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 0.25, 0.0001)
		assert_almost_eq(
			float(pass_layer.get_layer_material().get_shader_parameter(&"amount")), 0.25, 0.0001
		)
	# Private params stay untouched and are not part of the outer list.
	assert_eq(_passes()[0].get_param(&"index"), 0)
	assert_eq(_passes()[1].get_param(&"index"), 1)
	assert_eq(_layer.params.size(), 1)


func test_reset_forwards() -> void:
	_layer.set_param(&"amount", 0.8)
	_layer.reset_all()
	for pass_layer in _passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 0.5, 0.0001)


func test_clamping_uses_shared_param() -> void:
	_layer.set_param(&"amount", 5.0)
	assert_almost_eq(float(_layer.get_param(&"amount")), 1.0, 0.0001)
	for pass_layer in _passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 1.0, 0.0001)
	# Editing the shared resource re-clamps outer and inner values alike.
	_layer.shared.max_value = 0.4
	assert_almost_eq(float(_layer.get_param(&"amount")), 0.4, 0.0001)
	for pass_layer in _passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 0.4, 0.0001)


func test_enabled_propagates() -> void:
	_layer.enabled = false
	for pass_layer in _passes():
		assert_false(pass_layer.enabled)
		assert_eq(pass_layer.get_layer_material().shader, Layer.PASSTHROUGH_SHADER)
	_layer.enabled = true
	for pass_layer in _passes():
		assert_true(pass_layer.enabled)


func test_request_update_requests_first_pass_only() -> void:
	_layer.input_tex = _source()
	var passes := _passes()
	for i in 3:
		_layer.get_pass_stack()._flush_pending()
	for pass_layer in passes:
		pass_layer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	watch_signals(_layer)
	_layer.request_update()
	assert_eq(passes[0].render_target_update_mode, SubViewport.UPDATE_ONCE)
	assert_eq(passes[1].render_target_update_mode, SubViewport.UPDATE_DISABLED)
	assert_signal_not_emitted(_layer, "output_changed")
	_layer.get_pass_stack()._flush_pending()
	assert_eq(passes[1].render_target_update_mode, SubViewport.UPDATE_ONCE)
	assert_signal_emit_count(_layer, "output_changed", 1)


func test_last_pass_change_emits_output_changed() -> void:
	watch_signals(_layer)
	_passes()[1].request_update()
	assert_signal_emit_count(_layer, "output_changed", 1)
	# The first pass alone does not count as an output change.
	_passes()[0].request_update()
	assert_signal_emit_count(_layer, "output_changed", 1)


func test_size_follows_input_through_passes() -> void:
	_layer.input_tex = _source(40, 20)
	for pass_layer in _passes():
		assert_eq(pass_layer.size, Vector2i(40, 20))
	var image := Image.create(24, 12, false, Image.FORMAT_RGBA8)
	var tex: ImageTexture = _layer.input_tex
	tex.set_image(image)
	for pass_layer in _passes():
		assert_eq(pass_layer.size, Vector2i(24, 12))


func test_works_inside_layer_stack() -> void:
	var stack := LayerStack.new()
	add_child_autofree(stack)
	var src := _source(30, 10)
	stack.source_texture = src
	var before := Layer.new()
	var after := Layer.new()
	stack.add_layer(before)
	var multi := TwoPass.new()
	stack.add_layer(multi)
	watch_signals(stack)
	stack.add_layer(after)
	var passes := multi.get_passes()
	assert_eq(multi.input_tex, before.get_output())
	assert_eq(passes[0].input_tex, before.get_output())
	assert_eq(after.input_tex, passes[1].get_output())
	assert_eq(after.size, Vector2i(30, 10))
	assert_eq(passes[1].size, Vector2i(30, 10))
	assert_signal_emitted_with_parameters(stack, "final_texture_changed", [after.get_output()])
	stack.set_solo(multi)
	assert_eq(stack.get_final_texture(), passes[1].get_output())
	stack.clear_solo()
	# The downstream layer is queued only once the last inner pass changed.
	for i in 4:
		stack._flush_pending()
		multi.get_pass_stack()._flush_pending()
	after.render_target_update_mode = SubViewport.UPDATE_DISABLED
	passes[0].request_update()
	stack._flush_pending()
	assert_eq(after.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	multi.get_pass_stack()._flush_pending()
	stack._flush_pending()
	assert_eq(after.render_target_update_mode, SubViewport.UPDATE_ONCE)


func test_preset_round_trip() -> void:
	var stack := LayerStack.new()
	add_child_autofree(stack)
	var multi := TwoPass.new()
	stack.add_layer(multi)
	multi.set_param(&"amount", 0.75)
	multi.enabled = false
	var data := PresetSerializer.from_json(PresetSerializer.to_json(stack))
	assert_eq(data["layers"].size(), 1)
	assert_eq(data["layers"][0]["params"].keys(), ["amount"])
	multi.reset_all()
	multi.enabled = true
	var report := PresetSerializer.apply(stack, data)
	assert_eq(report["skipped_layers"], [])
	assert_eq(report["skipped_params"], [])
	assert_almost_eq(float(multi.get_param(&"amount")), 0.75, 0.0001)
	assert_false(multi.enabled)
	for pass_layer in multi.get_passes():
		assert_almost_eq(float(pass_layer.get_param(&"amount")), 0.75, 0.0001)
		assert_false(pass_layer.enabled)
