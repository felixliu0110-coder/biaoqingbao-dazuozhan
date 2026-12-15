extends SceneTree

var _passed := 0
var _failed := 0
var _applause_events: Array[int] = []
var _bowed_events: Array[int] = []
var _curtain_open_events := 0
var _hesitation_events := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/encounters/scare_camp_graybox.tscn") as PackedScene
	_expect(is_instance_valid(packed), "scare camp graybox scene loads")
	if not is_instance_valid(packed):
		_finish()
		return
	var world := Node3D.new()
	root.add_child(world)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3(0, 0, 0)
	world.add_child(player)
	var expression := ExpressionSystem.new()
	expression.name = "ExpressionSystem"
	world.add_child(expression)
	var level_flow := LevelFlow.new()
	level_flow.name = "LevelFlow"
	world.add_child(level_flow)
	var camp := packed.instantiate() as ScareCampEncounter
	camp.player_path = NodePath("../Player")
	camp.expression_system_path = NodePath("../ExpressionSystem")
	camp.level_flow_path = NodePath("../LevelFlow")
	world.add_child(camp)
	camp.applause_misread.connect(func(count: int): _applause_events.append(count))
	camp.performer_bowed.connect(func(index: int): _bowed_events.append(index))
	camp.curtain_opened.connect(func(): _curtain_open_events += 1)
	camp.troupe_hesitated.connect(func(): _hesitation_events += 1)
	await process_frame

	var performers := camp.get_node("Performers")
	_expect(performers.get_child_count() == 3, "the troupe contains one leader and two followers")
	for performer in performers.get_children():
		for side in ["LeftArm", "RightArm"]:
			var hand := performer.get_node_or_null("BodyPivot/%s/Hand" % side) as MeshInstance3D
			_expect(is_instance_valid(hand),
				"%s has a hand mesh attached to %s" % [performer.name, side])
			if is_instance_valid(hand):
				var finger_count := hand.get_children().filter(
					func(child: Node) -> bool: return child is MeshInstance3D
				).size()
				_expect(finger_count == 5,
					"%s %s hand has four fingers and an opposing thumb, not a featureless sphere" % [performer.name, side])
				for finger in hand.get_children():
					if finger is MeshInstance3D:
						var finger_capsule := finger.mesh as CapsuleMesh
						_expect(finger_capsule != null and finger_capsule.radius <= 0.03,
							"%s %s fingers remain visually separated" % [performer.name, side])
	var curtain_pivot := camp.get_node("ExitCurtain/CurtainPivot") as Node3D
	var curtain_closed_y := curtain_pivot.position.y
	var curtain_collision := camp.get_node("ExitCurtain/CurtainPivot/GateBody/CollisionShape3D") as CollisionShape3D
	var leader_body := camp.get_node("Performers/ScareLeader/BodyPivot") as Node3D
	var follower_one_body := camp.get_node("Performers/MimicOne/BodyPivot") as Node3D
	var follower_two_body := camp.get_node("Performers/MimicTwo/BodyPivot") as Node3D

	expression.pulse_released.emit(&"skeptic:1:1", &"skeptic", 1, "player")
	_expect(camp.get_applause_count() == 0, "non-laugh expressions do not count as applause")
	var leader_left_hand := leader_body.get_node("LeftArm/Hand") as MeshInstance3D
	var leader_right_hand := leader_body.get_node("RightArm/Hand") as MeshInstance3D
	var leader_left_hand_before := leader_left_hand.global_position
	var leader_right_hand_before := leader_right_hand.global_position
	expression.pulse_released.emit(&"laugh:1:2", &"laugh", 2, "player")
	_expect(camp.get_applause_count() == 1 and camp.has_misread_laughter(),
		"the troupe mistakes the first laugh pulse for applause")
	await create_timer(0.32).timeout
	_expect(leader_left_hand.global_position.distance_to(leader_left_hand_before) > 0.08,
		"the leader's left hand physically follows the bowing arm")
	_expect(leader_right_hand.global_position.distance_to(leader_right_hand_before) > 0.08,
		"the leader's right hand physically follows the bowing arm")
	await create_timer(camp.bow_duration - 0.32 + 0.12).timeout
	_expect(_bowed_events == [0], "the leader bows first in response to the supposed applause")
	_expect(level_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_OBSERVED_APPLAUSE_MISREAD),
		"the first completed bow records that the troupe has mistaken the laugh for applause")
	_expect(leader_body.rotation.x > 0.5, "the leader visibly performs a forward bow")
	_expect(absf(follower_one_body.rotation.x) < 0.05 and absf(follower_two_body.rotation.x) < 0.05,
		"the followers do not all move at once; the reaction is staged one performer at a time")
	var follower_one_left_hand := follower_one_body.get_node("LeftArm/Hand") as MeshInstance3D
	var follower_one_right_hand := follower_one_body.get_node("RightArm/Hand") as MeshInstance3D
	var follower_one_left_before := follower_one_left_hand.global_position
	var follower_one_right_before := follower_one_right_hand.global_position
	var follower_one := camp.get_node("Performers/MimicOne") as Node3D
	var follower_one_yaw_before_pause := follower_one.rotation.y
	await create_timer(1.55).timeout
	_expect(_hesitation_events == 1,
		"when the audience pauses, the next performer checks with the leader instead of silently waiting")
	_expect(absf(wrapf(follower_one.rotation.y - follower_one_yaw_before_pause, -PI, PI)) > 0.08,
		"the hesitant follower visibly glances toward the leader during the awkward pause")
	_expect(camp.get_applause_count() == 1,
		"the awkward pause is a free character beat and does not consume or invent an applause pulse")
	await create_timer(3.4).timeout
	_expect(absf(wrapf(follower_one.rotation.y - follower_one_yaw_before_pause, -PI, PI)) < 0.04,
		"after the awkward glance, the follower naturally returns to its stage-facing pose")
	_expect(_hesitation_events == 1,
		"one audience pause produces one hesitation beat rather than looping indefinitely")
	expression.pulse_released.emit(&"laugh:2:3", &"laugh", 3, "player")
	await create_timer(0.32).timeout
	_expect(follower_one_left_hand.global_position.distance_to(follower_one_left_before) > 0.06,
		"the first follower's left hand follows its hesitant bow")
	_expect(follower_one_right_hand.global_position.distance_to(follower_one_right_before) > 0.06,
		"the first follower's right hand follows its hesitant bow")
	await create_timer(camp.bow_duration - 0.32 + 0.12).timeout
	_expect(_bowed_events == [0, 1], "the second laugh makes the first follower join the bow")
	_expect(follower_one_body.rotation.x > 0.3 and follower_one_body.rotation.x < 0.5,
		"the first follower performs a cautious half-bow rather than copying the leader")
	var follower_two_left_hand := follower_two_body.get_node("LeftArm/Hand") as MeshInstance3D
	var follower_two_right_hand := follower_two_body.get_node("RightArm/Hand") as MeshInstance3D
	var follower_two_left_before := follower_two_left_hand.global_position
	var follower_two_right_before := follower_two_right_hand.global_position
	expression.pulse_released.emit(&"laugh:3:4", &"laugh", 4, "player")
	await create_timer(0.32).timeout
	_expect(follower_two_left_hand.global_position.distance_to(follower_two_left_before) > 0.08,
		"the final performer's left hand follows its exaggerated bow")
	_expect(follower_two_right_hand.global_position.distance_to(follower_two_right_before) > 0.08,
		"the final performer's right hand follows its exaggerated bow")
	await create_timer(camp.bow_duration - 0.32 + camp.curtain_duration + 0.25).timeout
	_expect(_bowed_events == [0, 1, 2], "the third laugh completes the troupe's three-person bow")
	_expect(follower_two_body.rotation.x > leader_body.rotation.x,
		"the last follower overdoes the bow with a deeper forward lean")
	var leader_left := (camp.get_node("Performers/ScareLeader/BodyPivot/LeftArm") as Node3D).rotation.z
	var second_left := (camp.get_node("Performers/MimicTwo/BodyPivot/LeftArm") as Node3D).rotation.z
	_expect(absf(leader_left - second_left) > 0.5,
		"the final performer has a different arm flourish from the leader")
	_expect(camp.is_curtain_fully_open() and _curtain_open_events == 1,
		"the curtain lifts only after all three performers have bowed")
	_expect(curtain_collision.disabled, "the opened curtain no longer blocks the exit")
	_expect(curtain_pivot.position.y >= curtain_closed_y + 2.5,
		"the exit curtain physically rises above the passage instead of swinging sideways")
	_expect(camp.get_applause_count() == 3, "the applause gag is bounded and does not count extra pulses forever")
	player.position = Vector3(30, 0, 0)
	expression.pulse_released.emit(&"laugh:4:5", &"laugh", 5, "player")
	_expect(camp.get_applause_count() == 3, "laughs outside the camp do not trigger the troupe")
	camp.queue_free()
	world.queue_free()
	await process_frame

	var rapid_world := Node3D.new()
	root.add_child(rapid_world)
	var rapid_player := Node3D.new()
	rapid_player.name = "Player"
	rapid_world.add_child(rapid_player)
	var rapid_expression := ExpressionSystem.new()
	rapid_expression.name = "ExpressionSystem"
	rapid_world.add_child(rapid_expression)
	var rapid_camp := packed.instantiate() as ScareCampEncounter
	rapid_camp.player_path = NodePath("../Player")
	rapid_camp.expression_system_path = NodePath("../ExpressionSystem")
	rapid_world.add_child(rapid_camp)
	var rapid_bows: Array[int] = []
	rapid_camp.performer_bowed.connect(func(index: int): rapid_bows.append(index))
	await process_frame
	for index in range(3):
		rapid_expression.pulse_released.emit(StringName("rapid_laugh_%d" % index), &"laugh", index + 1, "player")
	_expect(rapid_camp.get_applause_count() == 3,
		"three quick laughs are queued without requiring the player to wait between performances")
	await create_timer(rapid_camp.bow_duration * 3.0 + rapid_camp.curtain_duration + 0.3).timeout
	_expect(rapid_bows == [0, 1, 2],
		"the queued rapid laughs still produce three distinct bows in the intended order")
	_expect(rapid_camp.is_curtain_fully_open(),
		"the exit opens after the queued performance sequence completes")

	var learned_world := Node3D.new()
	root.add_child(learned_world)
	var learned_player := Node3D.new()
	learned_player.name = "Player"
	learned_world.add_child(learned_player)
	var learned_expression := ExpressionSystem.new()
	learned_expression.name = "ExpressionSystem"
	learned_world.add_child(learned_expression)
	var learned_flow := LevelFlow.new()
	learned_flow.name = "LevelFlow"
	learned_world.add_child(learned_flow)
	await process_frame
	learned_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_RECIPROCAL_ECHO)
	var learned_camp := packed.instantiate() as ScareCampEncounter
	learned_camp.player_path = NodePath("../Player")
	learned_camp.expression_system_path = NodePath("../ExpressionSystem")
	learned_camp.level_flow_path = NodePath("../LevelFlow")
	learned_world.add_child(learned_camp)
	await process_frame
	var learned_follower := learned_camp.get_node("Performers/MimicOne") as Node3D
	var learned_leader_body := learned_camp.get_node("Performers/ScareLeader/BodyPivot") as Node3D
	var learned_yaw_before := learned_follower.rotation.y
	learned_expression.pulse_released.emit(&"learned_laugh", &"laugh", 1, "player")
	await create_timer(learned_camp.bow_duration + 0.18).timeout
	learned_expression.pulse_released.emit(&"learned_second_laugh", &"laugh", 2, "player")
	await create_timer(0.18).timeout
	_expect(learned_camp._reciprocal_confirmation_waiting,
		"the follower pauses for confirmation because the player previously observed reciprocal response in the forest")
	_expect(absf(wrapf(learned_follower.rotation.y - learned_yaw_before, -PI, PI)) > 0.08,
		"the follower turns toward the leader to check the response instead of blindly copying the next bow")
	_expect(absf(learned_leader_body.rotation.z) > 0.04,
		"the leader answers the follower's question with a distinct nod instead of treating it as a command")
	await create_timer(0.9).timeout
	_expect(absf(learned_leader_body.rotation.z) < 0.02,
		"the leader's acknowledgement settles before the follower begins its own performance")
	_expect(learned_camp._bows_started == 2 and learned_camp._active_performer == 1,
		"after checking the leader, the follower continues the performance")
	await create_timer(learned_camp.bow_duration + 0.12).timeout
	var learned_final_follower := learned_camp.get_node("Performers/MimicTwo") as Node3D
	var learned_previous_body := learned_camp.get_node("Performers/MimicOne/BodyPivot") as Node3D
	var final_yaw_before := learned_final_follower.rotation.y
	learned_expression.pulse_released.emit(&"learned_third_laugh", &"laugh", 3, "player")
	await create_timer(0.18).timeout
	_expect(learned_camp._final_confirmation_waiting,
		"the final performer checks the cautious follower instead of treating the leader as the only source of truth")
	_expect(absf(wrapf(learned_final_follower.rotation.y - final_yaw_before, -PI, PI)) > 0.08,
		"the final performer visibly turns toward the previous performer's distinct style")
	_expect(absf(learned_previous_body.rotation.z) > 0.03,
		"the cautious follower answers the final performer's question with its own small acknowledgement")
	await create_timer(0.8).timeout
	_expect(learned_camp._bows_started == 3 and learned_camp._active_performer == 2,
		"the final performer begins its exaggerated bow only after receiving the previous performer's acknowledgement")
	learned_world.queue_free()
	await process_frame

	# The village's shared correction is a separate route into the same lesson:
	# the troupe should check one another rather than mechanically repeat the lead.
	var village_world := Node3D.new()
	root.add_child(village_world)
	var village_player := Node3D.new()
	village_player.name = "Player"
	village_world.add_child(village_player)
	var village_expression := ExpressionSystem.new()
	village_expression.name = "ExpressionSystem"
	village_world.add_child(village_expression)
	var village_flow := LevelFlow.new()
	village_flow.name = "LevelFlow"
	village_world.add_child(village_flow)
	await process_frame
	village_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_SHARED_CORRECTION)
	var village_camp := packed.instantiate() as ScareCampEncounter
	village_camp.player_path = NodePath("../Player")
	village_camp.expression_system_path = NodePath("../ExpressionSystem")
	village_camp.level_flow_path = NodePath("../LevelFlow")
	village_world.add_child(village_camp)
	await process_frame
	var village_follower := village_camp.get_node("Performers/MimicOne") as Node3D
	var village_leader_body := village_camp.get_node("Performers/ScareLeader/BodyPivot") as Node3D
	var village_yaw_before := village_follower.rotation.y
	village_expression.pulse_released.emit(&"village_laugh_one", &"laugh", 1, "player")
	await create_timer(village_camp.bow_duration + 0.18).timeout
	village_expression.pulse_released.emit(&"village_laugh_two", &"laugh", 2, "player")
	await create_timer(0.18).timeout
	_expect(village_camp._reciprocal_confirmation_waiting,
		"the village's observed shared correction teaches the camp troupe to check a partner before repeating")
	_expect(absf(wrapf(village_follower.rotation.y - village_yaw_before, -PI, PI)) > 0.08,
		"the camp follower looks to the leader after learning from the villagers' mutual correction")
	_expect(absf(village_leader_body.rotation.z) > 0.04,
		"the camp leader answers the follower's check with a distinct acknowledgement")
	village_world.queue_free()
	await process_frame

	# Connecting the stale forest echo to the camp's false applause creates
	# a real alternate exit: the troupe stops after the first proven misread.
	var pattern_world := Node3D.new()
	root.add_child(pattern_world)
	var pattern_player := Node3D.new()
	pattern_player.name = "Player"
	pattern_world.add_child(pattern_player)
	var pattern_expression := ExpressionSystem.new()
	pattern_expression.name = "ExpressionSystem"
	pattern_world.add_child(pattern_expression)
	var pattern_flow := LevelFlow.new()
	pattern_flow.name = "LevelFlow"
	pattern_world.add_child(pattern_flow)
	await process_frame
	pattern_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	var pattern_camp := packed.instantiate() as ScareCampEncounter
	pattern_camp.player_path = NodePath("../Player")
	pattern_camp.expression_system_path = NodePath("../ExpressionSystem")
	pattern_camp.level_flow_path = NodePath("../LevelFlow")
	pattern_world.add_child(pattern_camp)
	var pattern_bows: Array[int] = []
	pattern_camp.performer_bowed.connect(func(index: int): pattern_bows.append(index))
	await process_frame
	pattern_expression.pulse_released.emit(&"pattern_laugh_once", &"laugh", 1, "player")
	await create_timer(pattern_camp.bow_duration + pattern_camp.curtain_duration + 0.25).timeout
	_expect(pattern_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN),
		"the camp's first real misread connects with the previously observed stale forest echo")
	_expect(pattern_camp._misread_pattern_connected,
		"the encounter consumes the derived cross-area milestone")
	_expect(pattern_bows == [0] and pattern_camp.get_bowed_performer_count() == 1,
		"the learned route requires one witnessed bow rather than replaying all three bows")
	_expect(pattern_camp.is_curtain_fully_open(),
		"the physical exit opens after the connected pattern is proven, creating an alternate encounter solution")
	pattern_world.queue_free()
	await process_frame

	# Learning the canopy pause gives the player a new, timing-sensitive
	# intervention: challenge the false-applause assumption during the troupe's
	# actual hesitation, after the first bow but before the next performer acts.
	var pause_world := Node3D.new()
	root.add_child(pause_world)
	var pause_player := Node3D.new()
	pause_player.name = "Player"
	pause_world.add_child(pause_player)
	var pause_expression := ExpressionSystem.new()
	pause_expression.name = "ExpressionSystem"
	pause_world.add_child(pause_expression)
	var pause_flow := LevelFlow.new()
	pause_flow.name = "LevelFlow"
	pause_world.add_child(pause_flow)
	await process_frame
	pause_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_CANOPY_PAUSE_SIGNAL)
	var pause_camp := packed.instantiate() as ScareCampEncounter
	pause_camp.player_path = NodePath("../Player")
	pause_camp.expression_system_path = NodePath("../ExpressionSystem")
	pause_camp.level_flow_path = NodePath("../LevelFlow")
	pause_world.add_child(pause_camp)
	await process_frame
	pause_expression.pulse_released.emit(&"early_skeptic", &"skeptic", 1, "player")
	_expect(not pause_camp._pause_misread_corrected,
		"the learned pause route cannot be triggered before the troupe has entered its real hesitation")
	pause_expression.pulse_released.emit(&"pause_route_laugh", &"laugh", 2, "player")
	await create_timer(pause_camp.bow_duration + 1.55).timeout
	_expect(pause_camp._hesitation_active and pause_camp._bows_started == 1,
		"the troupe reaches a genuine post-bow pause before the second performer acts")
	pause_expression.pulse_released.emit(&"pause_route_skeptic", &"skeptic", 3, "player")
	_expect(pause_camp._pause_misread_corrected,
		"skepticism during the real pause corrects the troupe's false-applause assumption")
	await create_timer(0.85).timeout
	var pause_leader_body := pause_camp.get_node("Performers/ScareLeader/BodyPivot") as Node3D
	var pause_follower := pause_camp.get_node("Performers/MimicOne") as Node3D
	_expect(pause_leader_body.rotation.x < 0.0,
		"the leader visibly rises out of the mistaken bow after the assumption is challenged")
	_expect(absf(pause_follower.rotation.y) > 0.08,
		"the follower turns toward the player instead of blindly continuing the stage routine")
	await create_timer(pause_camp.curtain_duration + 0.2).timeout
	_expect(pause_camp.is_curtain_fully_open() and pause_camp.get_bowed_performer_count() == 1,
		"the corrected pause opens the exit after one witnessed bow without forcing the remaining bows")
	_expect(pause_camp.get_applause_count() == 1,
		"correcting the misread does not fabricate extra applause or consume another laugh")
	pause_world.queue_free()
	await process_frame

	# The player may connect the two experiences only after leaving the camp.
	# The still-present encounter must react to the newly derived milestone.
	var late_world := Node3D.new()
	root.add_child(late_world)
	var late_player := Node3D.new()
	late_player.name = "Player"
	late_world.add_child(late_player)
	var late_expression := ExpressionSystem.new()
	late_expression.name = "ExpressionSystem"
	late_world.add_child(late_expression)
	var late_flow := LevelFlow.new()
	late_flow.name = "LevelFlow"
	late_world.add_child(late_flow)
	await process_frame
	var late_camp := packed.instantiate() as ScareCampEncounter
	late_camp.player_path = NodePath("../Player")
	late_camp.expression_system_path = NodePath("../ExpressionSystem")
	late_camp.level_flow_path = NodePath("../LevelFlow")
	late_world.add_child(late_camp)
	await process_frame
	late_expression.pulse_released.emit(&"late_pattern_laugh", &"laugh", 1, "player")
	await create_timer(late_camp.bow_duration + 0.1).timeout
	_expect(not late_camp.is_curtain_open(),
		"without the connected pattern the camp keeps its normal three-bow exit requirement")
	late_flow.confirm_milestone(LevelFlow.MILESTONE_OBSERVED_STALE_ECHO)
	await create_timer(late_camp.curtain_duration + 0.2).timeout
	_expect(late_flow.get_progress_snapshot().has_milestone(LevelFlow.MILESTONE_CONNECTED_MISREAD_PATTERN),
		"learning the stale echo after the first bow derives the same cross-area pattern")
	_expect(late_camp.is_curtain_fully_open(),
		"the active camp encounter opens its exit when the player connects the pattern later")
	_expect(late_camp.get_bowed_performer_count() == 1,
		"late pattern recognition does not force the remaining performers through redundant bows")
	late_world.queue_free()
	await process_frame
	_finish()


func _expect(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", message)
	else:
		_failed += 1
		push_error("FAIL: " + message)


func _finish() -> void:
	print("Scare camp encounter tests: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
