class_name GaussianBlurLayer
extends MultiPassLayer
## Separable Gaussian blur: a horizontal pass followed by a vertical pass, sharing one sigma.

enum Axis { HORIZONTAL, VERTICAL }

const SHADER := preload("res://src/shaders/gaussian_blur.gdshader")

var _sigma := _sigma_param()


func _init() -> void:
	super()
	name = &"GaussianBlur"
	params = [_sigma]


func _build_passes() -> Array[Layer]:
	return [_make_pass(&"Horizontal", Axis.HORIZONTAL), _make_pass(&"Vertical", Axis.VERTICAL)]


func _make_pass(pass_name: StringName, axis: Axis) -> Layer:
	var pass_layer := Layer.new()
	pass_layer.name = pass_name
	pass_layer.shader = SHADER
	pass_layer.params = [_sigma, _axis_param(axis)]
	return pass_layer


static func _sigma_param() -> LayerParam:
	var param := LayerParam.new()
	param.name = &"sigma"
	param.type = LayerParam.Type.FLOAT
	param.label = "Sigma"
	param.min_value = 0.0
	param.max_value = 10.0
	param.step = 0.05
	param.default_value = 1.0
	return param


static func _axis_param(axis: Axis) -> LayerParam:
	var param := LayerParam.new()
	param.name = &"axis"
	param.type = LayerParam.Type.ENUM
	param.label = "Axis"
	param.options = PackedStringArray(["Horizontal", "Vertical"])
	param.default_value = axis
	return param
