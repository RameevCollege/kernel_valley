extends Resource
class_name QuizData

@export var quiz_id: String = ""
@export var terminal_name: String = ""
@export var speaker_name: String = ""
@export var title: String = ""
@export var question_text: String = ""
@export var answers: Array[String] = []
@export var correct_index: int = 0
@export var explanation: String = ""

@export var required_patches: int = 1
@export var credit_reward: int = 8
@export var wave_debuff_on_success: float = 0.8  # 20% weaker
@export var wave_buff_on_failure: float = 1.25  # 25% stronger

@export var unlocks_on_complete: String = ""
@export var biome_index: int = 0
@export var terminal_position: Vector2i = Vector2i(0, 0)

@export var is_logic_gate_puzzle: bool = false
@export var logic_gate_type: String = ""  # AND, OR, NOT, XOR
@export var logic_gate_inputs: Array[bool] = []
@export var logic_gate_expected_output: bool = false

func check_answer(answer_index: int) -> bool:
	return answer_index == correct_index

func get_wave_multiplier_on_success() -> float:
	return wave_debuff_on_success

func get_wave_multiplier_on_failure() -> float:
	return wave_buff_on_failure

func evaluate_logic_gate(input_values: Array[bool]) -> bool:
	if not is_logic_gate_puzzle:
		return false
	
	match logic_gate_type:
		"AND":
			for val in input_values:
				if not val:
					return false
			return true
		"OR":
			for val in input_values:
				if val:
					return true
			return false
		"NOT":
			if input_values.size() > 0:
				return not input_values[0]
			return true
		"XOR":
			var result = false
			for val in input_values:
				result = result != val
			return result
		"NAND":
			for val in input_values:
				if not val:
					return true
			return false
		"NOR":
			for val in input_values:
				if val:
					return false
			return true
	return false