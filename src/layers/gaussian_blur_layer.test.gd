extends GutTest

var _layer: GaussianBlurLayer


func before_each() -> void:
	_layer = GaussianBlurLayer.new()
	add_child_autofree(_layer)


func test_defaults() -> void:
	assert_eq(_layer.name, &"GaussianBlur")
	assert_almost_eq(float(_layer.get_param(&"sigma")), 1.0, 0.0001)


func test_outer_params_are_sigma_only() -> void:
	assert_eq(_layer.params.size(), 1)
	var sigma := _layer.params[0]
	assert_eq(sigma.name, &"sigma")
	assert_eq(sigma.type, LayerParam.Type.FLOAT)
	assert_almost_eq(sigma.min_value, 0.0, 0.0001)
	assert_almost_eq(sigma.max_value, 10.0, 0.0001)
	assert_almost_eq(sigma.step, 0.05, 0.0001)
	assert_false(sigma.label.is_empty())


func test_two_axis_passes() -> void:
	var passes := _layer.get_passes()
	assert_eq(passes.size(), 2)
	for pass_layer in passes:
		assert_eq(pass_layer.shader, GaussianBlurLayer.SHADER)
		assert_eq(pass_layer.params[0], _layer.params[0])
		assert_eq(pass_layer.params[1].type, LayerParam.Type.ENUM)
		assert_eq(pass_layer.params[1].options.size(), 2)
	assert_eq(passes[0].get_param(&"axis"), GaussianBlurLayer.Axis.HORIZONTAL)
	assert_eq(passes[1].get_param(&"axis"), GaussianBlurLayer.Axis.VERTICAL)


func test_sigma_shared_and_clamped() -> void:
	_layer.set_param(&"sigma", 50.0)
	assert_almost_eq(float(_layer.get_param(&"sigma")), 10.0, 0.0001)
	_layer.set_param(&"sigma", 2.5)
	for pass_layer in _layer.get_passes():
		assert_almost_eq(float(pass_layer.get_param(&"sigma")), 2.5, 0.0001)
		assert_almost_eq(
			float(pass_layer.get_layer_material().get_shader_parameter(&"sigma")), 2.5, 0.0001
		)
	assert_eq(_layer.get_passes()[0].get_param(&"axis"), GaussianBlurLayer.Axis.HORIZONTAL)
	assert_eq(_layer.get_passes()[1].get_param(&"axis"), GaussianBlurLayer.Axis.VERTICAL)


func test_axis_reaches_shader() -> void:
	var passes := _layer.get_passes()
	assert_eq(passes[0].get_layer_material().get_shader_parameter(&"axis"), 0)
	assert_eq(passes[1].get_layer_material().get_shader_parameter(&"axis"), 1)
