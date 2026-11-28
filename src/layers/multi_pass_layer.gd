class_name MultiPassLayer
extends Layer
## A layer made of several hidden render passes chained one after another.
##
## Subclasses override [method _build_passes] and return fully configured inner [Layer]s. The
## passes live in an internal [LayerStack], so they are chained, resized and flushed in order
## exactly like top-level layers. From the outside this is one layer: one [member input_tex]
## (fed to the first pass), one output ([method get_output] is the last pass's output) and one
## param list.
##
## The outer viewport never renders ([constant SubViewport.UPDATE_DISABLED]).
## [method request_update] requests the first pass only; the inner stack cascades to the rest,
## and [signal Layer.output_changed] is forwarded from the last pass, so downstream layers
## render after the final pass.
##
## Outer [member params] are the user-facing list. Values are forwarded by name to every pass
## that declares a param of the same name; passes may also declare private params that are not
## in the outer list. Share the same [LayerParam] resources between the outer list and the
## passes so clamping is identical. [member Layer.enabled] is propagated to every pass.

var _inner := LayerStack.new()
var _passes: Array[Layer] = []


func _init() -> void:
	super()
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_inner.name = &"Passes"
	add_child(_inner, false, Node.INTERNAL_MODE_FRONT)
	_passes = _build_passes()
	for pass_layer in _passes:
		pass_layer.enabled = enabled
		_inner.add_layer(pass_layer)
	if not _passes.is_empty():
		_passes[-1].output_changed.connect(_on_last_pass_output_changed)
	_inner.source_texture = input_tex
	_push_params()


## The inner passes, in order.
func get_passes() -> Array[Layer]:
	return _passes.duplicate()


## The internal stack holding the passes.
func get_pass_stack() -> LayerStack:
	return _inner


func set_param(param_name: StringName, value: Variant) -> void:
	super(param_name, value)
	_forward_param(param_name)


## Requests the first pass only; the inner stack queues the others in order. Without passes,
## the input is passed through and [signal Layer.output_changed] fires directly.
func request_update() -> void:
	if _passes.is_empty():
		output_changed.emit()
		return
	_passes[0].request_update()


func refresh_size() -> void:
	super()
	for pass_layer in _passes:
		pass_layer.refresh_size()


func sync_params() -> void:
	super()
	_push_params()


func get_output() -> Texture2D:
	return _passes[-1].get_output() if not _passes.is_empty() else input_tex


## Returns the configured inner passes. Called once, from [method _init]; any outer
## [member params] the passes share must exist by then (e.g. as member initializers).
func _build_passes() -> Array[Layer]:
	return []


func _apply_shader() -> void:
	super()
	for pass_layer in _passes:
		pass_layer.enabled = enabled


func _on_input_set() -> void:
	_inner.source_texture = input_tex


func _push_params() -> void:
	for param in params:
		if param:
			_forward_param(param.name)


func _forward_param(param_name: StringName) -> void:
	if not _values.has(param_name):
		return
	var value: Variant = _values[param_name]
	for pass_layer in _passes:
		if _declares(pass_layer, param_name):
			pass_layer.set_param(param_name, value)


func _declares(pass_layer: Layer, param_name: StringName) -> bool:
	for param in pass_layer.params:
		if param and param.name == param_name:
			return true
	return false


func _on_last_pass_output_changed() -> void:
	output_changed.emit()
