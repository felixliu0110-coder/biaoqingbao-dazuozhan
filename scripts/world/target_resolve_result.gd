extends RefCounted
class_name TargetResolveResult
## 对某个 PulseToken 的一次性解析结果。

enum Outcome {
	RESOLVED,
	FAILED
}

enum FailureCode {
	NONE,
	NO_TARGET,
	OUT_OF_RANGE,
	OCCLUDED,
	UNSUPPORTED,
	TARGET_BUSY
}

var pulse_token: StringName = &""
var outcome: int = Outcome.FAILED
var failure_code: int = FailureCode.NO_TARGET
var target_handle: TargetHandle
var selection_evidence: Dictionary = {}


func _init(
	p_pulse_token: StringName = &"",
	p_outcome: int = Outcome.FAILED,
	p_failure_code: int = FailureCode.NO_TARGET,
	p_target_handle: TargetHandle = null,
	p_selection_evidence: Dictionary = {}
) -> void:
	pulse_token = p_pulse_token
	outcome = p_outcome
	failure_code = p_failure_code
	target_handle = p_target_handle
	selection_evidence = p_selection_evidence.duplicate(true)


func is_resolved() -> bool:
	return outcome == Outcome.RESOLVED and is_instance_valid(target_handle)


func duplicate_result() -> TargetResolveResult:
	var handle_copy: TargetHandle
	if is_instance_valid(target_handle):
		handle_copy = target_handle.duplicate_handle()
	return TargetResolveResult.new(
		pulse_token,
		outcome,
		failure_code,
		handle_copy,
		selection_evidence
	)
